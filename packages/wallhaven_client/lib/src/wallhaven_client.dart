import 'dart:convert';

import 'package:compute/compute.dart';
import 'package:dio/dio.dart';

import 'auth/api_key_interceptor.dart';
import 'auth/api_key_manager.dart';
import 'auth/authentication_state.dart';
import 'config/wallhaven_config.dart';
import 'domain/domain.dart';
import 'errors/wallhaven_exception.dart';
import 'http/cache/cache_interceptor.dart';
import 'http/cache/cache_store.dart';
import 'http/dio_factory.dart';
import 'http/error_mapper.dart';
import 'http/request_deduper.dart';
import 'models/collection_dto.dart';
import 'models/search_meta_dto.dart';
import 'models/settings_dto.dart';
import 'models/tag_dto.dart';
import 'models/wallpaper_dto.dart';
import 'search/search_request.dart';

/// The Wallhaven API v1 client. The API key is optional (see
/// [ApiKeyManager]). Throws only [WallhavenException] subtypes.
/// Pagination is explicit: callers drive pages via [search]/[nextPage].
final class WallhavenClient {
  final ApiKeyManager apiKeyManager;
  final WallhavenConfig config;
  final CacheStore cacheStore;

  /// Injectable clock, forwarded to rate limiting/caching (tests).
  final DateTime Function() clock;
  late final Dio _httpClient;
  final RequestDeduper _requestDeduper = RequestDeduper();

  /// Creates a client. If [dio] is omitted, one is built from [config].
  /// If [cache] is omitted, one store is shared by [cacheStore] and the
  /// transport, so clearing [cacheStore] clears what the transport cached.
  factory WallhavenClient({
    required ApiKeyManager apiKeyManager,
    WallhavenConfig config = const WallhavenConfig(),
    CacheStore? cache,
    Dio? dio,
    DateTime Function()? clock,
    Future<void> Function(Duration)? delay,
  }) {
    final effectiveClock = clock ?? (() => DateTime.now().toUtc());
    final effectiveCache = cache ?? InMemoryCacheStore();
    return WallhavenClient._(
        apiKeyManager: apiKeyManager,
        config: config,
        cacheStore: effectiveCache,
        clock: effectiveClock,
      )
      .._httpClient =
          dio ??
          buildDio(
            config,
            apiKeyManager: apiKeyManager,
            cacheStore: effectiveCache,
            clock: effectiveClock,
            delay: delay,
          );
  }

  WallhavenClient._({
    required this.apiKeyManager,
    required this.config,
    required this.cacheStore,
    required this.clock,
  });

  AuthenticationState get authState => apiKeyManager.state;

  /// Searches wallpapers: `GET /search`.
  /// Throws [NsfwAuthenticationRequiredException] before sending when
  /// [WallhavenSearchRequest.purity] includes NSFW and there is no API key.
  Future<PaginatedResult<Wallpaper>> search(
    WallhavenSearchRequest request, {
    CancelToken? cancelToken,

    /// Skips the response-cache read so this call hits the network;
    /// the fresh response replaces the cached entry.
    bool forceRefresh = false,
  }) async {
    _assertNsfwAllowed(request.purity);
    final (:body, request: httpRequest) = await _getBody(
      '/search',
      query: request.toQueryParameters(),
      cancelToken: cancelToken,
      forceRefresh: forceRefresh,
    );
    return _decodeAndEvictIfInvalid(
      httpRequest,
      () => _parseListing('/search', body),
    );
  }

  /// Requests the page after [current] using [used].
  /// If [used] has no seed but the server returned one, it is passed on so
  /// random pages do not repeat. Returns [current] if there is no next page.
  Future<PaginatedResult<Wallpaper>> nextPage(
    WallhavenSearchRequest used,
    PaginatedResult<Wallpaper> current, {
    CancelToken? cancelToken,
  }) {
    if (!current.hasNextPage) return Future.value(current);
    final nextRequest = used.withPage(current.currentPage + 1);
    return search(
      // A caller-supplied seed wins; otherwise use the server seed.
      nextRequest.seed != null
          ? nextRequest
          : _withSeed(nextRequest, current.meta.seed),
      cancelToken: cancelToken,
    );
  }

  /// Fetches wallpaper details including uploader and tags: `GET /w/{id}`.
  Future<Wallpaper> wallpaper(String id, {CancelToken? cancelToken}) async {
    final (:data, request: httpRequest) = await _getEnvelope(
      '/w/$id',
      cancelToken: cancelToken,
    );
    return _decodeAndEvictIfInvalid(httpRequest, () {
      final dto = WallpaperDto.fromJson(_requireJsonObject(data));
      // No id means it cannot be opened or matched, so the response is broken.
      if (dto.id.isEmpty) {
        throw WallhavenInvalidResponseException(
          'Wallpaper payload is missing its "id".',
          uri: _endpointUri('/w/$id'),
        );
      }
      return wallpaperFromDto(dto);
    });
  }

  /// Fetches tag metadata: `GET /tag/{id}`.
  Future<Tag> tag(int id, {CancelToken? cancelToken}) async {
    final (:data, request: httpRequest) = await _getEnvelope(
      '/tag/$id',
      cancelToken: cancelToken,
    );
    return _decodeAndEvictIfInvalid(httpRequest, () {
      final dto = TagDto.fromJson(_requireJsonObject(data));
      // Tag ids are 1-based at the API; 0 means the field was absent/unusable.
      if (dto.id <= 0) {
        throw WallhavenInvalidResponseException(
          'Tag payload is missing its "id".',
          uri: _endpointUri('/tag/$id'),
        );
      }
      return tagFromDto(dto);
    });
  }

  /// Reads authenticated user settings: `GET /settings`. Requires an API key.
  Future<UserSettings> settings({CancelToken? cancelToken}) async {
    if (!apiKeyManager.isAuthenticated) {
      throw const AuthenticationRequiredException();
    }
    final (:data, request: httpRequest) = await _getEnvelope(
      '/settings',
      cancelToken: cancelToken,
    );
    return _decodeAndEvictIfInvalid(
      httpRequest,
      () => userSettingsFromDto(
        UserSettingsDto.fromJson(_requireJsonObject(data)),
      ),
    );
  }

  /// Lists collections. Without [username], lists the signed-in user's
  /// collections and requires an API key; with [username], lists public ones.
  Future<List<WallpaperCollection>> collections({
    String? username,
    CancelToken? cancelToken,
  }) async {
    if (username == null && !apiKeyManager.isAuthenticated) {
      throw const AuthenticationRequiredException();
    }
    final path = username == null ? '/collections' : '/collections/$username';
    final (:data, request: httpRequest) = await _getList(
      path,
      cancelToken: cancelToken,
    );
    return _decodeAndEvictIfInvalid(httpRequest, () {
      final collections = <WallpaperCollection>[];
      for (final item in data) {
        collections.add(_parseCollectionPayload(item, path));
      }
      return collections;
    });
  }

  /// Lists wallpapers in a collection: `GET /collections/{username}/{id}`.
  /// Private collections require owning them.
  Future<PaginatedResult<Wallpaper>> collectionWallpapers({
    required String username,
    required int collectionId,
    Set<WallhavenPurity>? purity,
    int page = 1,
    CancelToken? cancelToken,
  }) async {
    if (purity?.contains(WallhavenPurity.nsfw) ?? false) {
      _assertNsfwAllowed(purity!);
    }
    final query = <String, String>{
      if (purity != null && purity.length != WallhavenPurity.values.length)
        'purity': encodePurities(purity),
      if (page > 1) 'page': '$page',
    };
    final (:body, request: httpRequest) = await _getBody(
      '/collections/$username/$collectionId',
      query: query,
      cancelToken: cancelToken,
    );
    final listingPath = '/collections/$username/$collectionId';
    return _decodeAndEvictIfInvalid(
      httpRequest,
      () => _parseListing(listingPath, body),
    );
  }

  /// Closes HTTP and clears the cache.
  void close() {
    _httpClient.close(force: true);
    cacheStore.clear();
  }

  void _assertNsfwAllowed(Set<WallhavenPurity> purity) {
    if (purity.contains(WallhavenPurity.nsfw) &&
        !apiKeyManager.isAuthenticated) {
      // Fail fast: do not spend a request that Wallhaven will reject.
      throw const NsfwAuthenticationRequiredException();
    }
  }

  /// Runs [parse]. If it rejects the payload, drops the cached copy first:
  /// the transport caches a 200 before parsing, so a broken response must
  /// not be replayed from cache on retry.
  Future<T> _decodeAndEvictIfInvalid<T>(
    RequestOptions request,
    T Function() parse,
  ) async {
    try {
      return parse();
    } on WallhavenInvalidResponseException {
      await _discardCachedResponse(request);
      rethrow;
    }
  }

  /// Drops the cached response for [request] via the transport's cache
  /// interceptor (an injected Dio may use a different store than [cacheStore]).
  Future<void> _discardCachedResponse(RequestOptions request) async {
    for (final interceptor in _httpClient.interceptors) {
      if (interceptor is CacheInterceptor) {
        await interceptor.discard(request);
        return;
      }
    }
  }

  /// Performs a GET returning the `{data: ...}` envelope contents.
  Future<({Object? data, RequestOptions request})> _getEnvelope(
    String path, {
    Map<String, String> query = const {},
    CancelToken? cancelToken,
  }) async {
    final (:body, request: httpRequest) = await _getBody(
      path,
      query: query,
      cancelToken: cancelToken,
    );
    if (!body.containsKey('data')) {
      await _discardCachedResponse(httpRequest);
      throw WallhavenInvalidResponseException(
        'Expected a JSON object with a "data" field.',
        uri: _endpointUri(path),
      );
    }
    return (data: body['data'], request: httpRequest);
  }

  /// GET whose envelope data must be a JSON array (collection listings).
  Future<({List<Object?> data, RequestOptions request})> _getList(
    String path, {
    Map<String, String> query = const {},
    CancelToken? cancelToken,
  }) async {
    final (:data, request: httpRequest) = await _getEnvelope(
      path,
      query: query,
      cancelToken: cancelToken,
    );
    if (data is! List<dynamic>) {
      await _discardCachedResponse(httpRequest);
      throw WallhavenInvalidResponseException(
        'Expected a JSON array in "data".',
        uri: _endpointUri(path),
      );
    }
    return (data: List<Object?>.from(data), request: httpRequest);
  }

  /// GET returning the full decoded JSON body map (listing endpoints).
  Future<({Map<String, dynamic> body, RequestOptions request})> _getBody(
    String path, {
    Map<String, String> query = const {},
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) async {
    Object? body;
    final RequestOptions request;
    try {
      final response = await _getDeduped(
        path,
        query,
        cancelToken,
        forceRefresh: forceRefresh,
      );
      request = response.requestOptions;
      body = response.data;
    } on DioException catch (error) {
      throw mapDioError(error, clock: clock);
    } on Exception catch (error) {
      // Only typed errors may escape this client.
      throw WallhavenNetworkException(
        'Request failed: $error',
        uri: _endpointUri(path),
      );
    }
    if (body is String && body.isNotEmpty) {
      // Dio may leave an undecodable body as a string; decode it here (in
      // an isolate) so failures become typed errors.
      try {
        body = await compute<String, Object?>(_decodeJsonBodyInIsolate, body);
      } on FormatException catch (error) {
        await _discardCachedResponse(request);
        throw WallhavenMalformedJsonException(
          error.message,
          uri: _endpointUri(path),
        );
      }
    }
    if (body is! Map<String, dynamic>) {
      await _discardCachedResponse(request);
      throw WallhavenInvalidResponseException(
        'Expected a JSON object body.',
        uri: _endpointUri(path),
      );
    }
    return (body: body, request: request);
  }

  /// Runs a GET, sharing one in-flight call for identical requests.
  /// [Uri.replace] encodes `+` as `%2B` once (a raw `+` breaks `+tag`).
  /// Key/scope are captured now, so request, cache and dedupe key stay matched.
  Future<Response<dynamic>> _getDeduped(
    String path,
    Map<String, String> query,
    CancelToken? cancelToken, {
    bool forceRefresh = false,
  }) {
    final authScope = apiKeyManager.authScope;
    final apiKey = apiKeyManager.apiKey;
    final dedupeKey = '$authScope GET $path?${_sortedEncodedQuery(query)}';
    return _requestDeduper.run(dedupeKey, () {
      final requestUri = Uri.parse('${config.baseUrl}$path')
          .replace(queryParameters: query);
      return _httpClient.getUri(
        requestUri,
        cancelToken: cancelToken,
        options: Options(
          headers: <String, dynamic>{
            if (apiKey != null && apiKey.isNotEmpty)
              ApiKeyInterceptor.headerName: apiKey,
          },
          extra: <String, dynamic>{
            CacheInterceptor.authScopeExtra: authScope,
            if (forceRefresh) CacheInterceptor.bypassReadExtra: true,
            ApiKeyInterceptor.credentialCapturedExtra: true,
          },
        ),
      );
    });
  }

  PaginatedResult<Wallpaper> _parseListing(
    String path,
    Map<String, dynamic> listing,
  ) {
    final metaDto = SearchMetaDto.fromJson(
      _requireJsonObject(listing['meta'] ?? const <String, dynamic>{}),
    );
    final rawItems = listing['data'];
    // Present but not an array is a broken response, not an empty page.
    if (rawItems != null && rawItems is! List<dynamic>) {
      throw WallhavenInvalidResponseException(
        'Expected a JSON array in "data".',
        uri: _endpointUri(path),
      );
    }
    final rawEntries = rawItems as List<dynamic>? ?? const <dynamic>[];
    final items = <Wallpaper>[];
    // Skip bad entries instead of losing the whole page.
    for (final item in rawEntries) {
      if (item is! Map<String, dynamic>) continue;
      final wallpaper = wallpaperFromDto(WallpaperDto.fromJson(item));
      // No id: cannot be matched in the feed or opened. Skip it.
      if (wallpaper.id.isEmpty) continue;
      items.add(wallpaper);
    }
    return PaginatedResult<Wallpaper>(
      items: items,
      meta: searchMetaFromDto(metaDto),
    );
  }

  /// Parses one collection. Unlike listings, a bad entry fails the whole
  /// response instead of being silently dropped.
  WallpaperCollection _parseCollectionPayload(Object? payload, String path) {
    final dto = CollectionDto.fromJson(_requireJsonObject(payload));
    if (dto.id <= 0) {
      throw WallhavenInvalidResponseException(
        'Collection payload is missing its "id".',
        uri: _endpointUri(path),
      );
    }
    return collectionFromDto(dto);
  }

  /// Returns [request] with [seed] applied, or unchanged when [seed] is
  /// null/empty.
  WallhavenSearchRequest _withSeed(
    WallhavenSearchRequest request,
    String? seed,
  ) => seed == null || seed.isEmpty ? request : request.withSeed(seed);

  Uri _endpointUri(String path) => Uri.parse('${config.baseUrl}$path');

  static String _sortedEncodedQuery(Map<String, String> query) =>
      CacheInterceptor.normalizedQuery(query);
}

Map<String, dynamic> _requireJsonObject(Object? value) {
  if (value is Map<String, dynamic>) return value;
  throw const WallhavenInvalidResponseException('Expected a JSON object.');
}

/// Isolate entry point for [compute]; `jsonDecode` does not fit its shape.
Object? _decodeJsonBodyInIsolate(String body) => jsonDecode(body);
