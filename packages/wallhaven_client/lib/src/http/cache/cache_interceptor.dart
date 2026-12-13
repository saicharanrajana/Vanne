import 'package:dio/dio.dart';

import '../../config/wallhaven_config.dart';
import 'cache_store.dart';

/// Caches GET responses. Set [optOutExtra] to skip caching one request.
final class CacheInterceptor extends Interceptor {
  /// Extra key disabling caching for one request.
  static const String optOutExtra = 'wallhaven_cache';

  /// Extra key skipping the cache read for one request. The fresh
  /// response is still stored, replacing the stale entry.
  static const String bypassReadExtra = 'wallhaven_cache_bypass_read';

  /// Auth scope captured for this request. Responses are filed under the
  /// scope that sent them, not whoever is signed in when they arrive.
  static const String authScopeExtra = 'wallhaven_auth_scope';

  final CacheStore store;
  final WallhavenConfig config;

  /// Returns "now" — injectable so tests can advance past the TTL.
  final DateTime Function() clock;

  /// Current auth scope token. Responses are cached per token, so accounts
  /// never see each other's payloads.
  final String Function()? authScope;

  CacheInterceptor({
    required this.store,
    required this.config,
    DateTime Function()? clock,
    this.authScope,
  }) : clock = clock ?? DateTime.now;

  /// Used when no [authScope] provider is wired (bare unit tests).
  static const String _unscopedScope = 'unscoped';

  /// Cache key: `<scope> <METHOD> <path>?<sorted encoded query>`.
  /// The API key is never in the key: it is a header, and the scope is an
  /// opaque token, not the key itself.
  String cacheKey(RequestOptions options) {
    _scopeForRequest(options);
    return keyFor(options);
  }

  /// Cache key for a scoped request. [discard] uses it too, so the client
  /// drops exactly the entry the transport wrote.
  static String keyFor(RequestOptions options) {
    final scope = options.extra[authScopeExtra];
    return '${scope is String ? scope : _unscopedScope} ${options.method} '
        '${options.path}?${normalizedQuery(options.queryParameters)}';
  }

  /// Returns — capturing on first use — the auth scope for [options].
  String _scopeForRequest(RequestOptions options) {
    final captured = options.extra[authScopeExtra];
    if (captured is String) return captured;
    final scope = authScope?.call() ?? _unscopedScope;
    options.extra[authScopeExtra] = scope;
    return scope;
  }

  /// Drops the cached response for [options]. Needed when the client rejects
  /// a payload, so retries do not replay it until the TTL ends. Best-effort:
  /// a cache failure must not change the caller's error.
  Future<void> discard(RequestOptions options) async {
    try {
      await store.remove(keyFor(options));
    } catch (_) {
      // Best-effort.
    }
  }

  /// Query as sorted, percent-encoded pairs: order never splits entries,
  /// and different queries never collide (`a=1&b` vs `a=1%26b`).
  static String normalizedQuery(Map<String, Object?> query) {
    final pairs = query.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return pairs
        .map(
          (entry) =>
              '${Uri.encodeQueryComponent(entry.key)}='
              '${Uri.encodeQueryComponent('${entry.value}')}',
        )
        .join('&');
  }

  bool _isCacheable(RequestOptions options) =>
      options.method.toUpperCase() == 'GET' &&
      options.extra[optOutExtra] != true;

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isCacheable(options) || options.extra[bypassReadExtra] == true) {
      handler.next(options);
      return;
    }
    // Capture scope now, so the response is filed under the sender's identity.
    _scopeForRequest(options);
    try {
      final entry = await store.get(cacheKey(options), now: clock());
      if (entry != null) {
        // Serve from cache without hitting the network at all.
        handler.resolve(
          Response<dynamic>(
            data: entry.json,
            statusCode: entry.statusCode,
            requestOptions: options,
          ),
        );
        return;
      }
    } catch (_) {
      // A broken cache must never break requests; fall through to network.
    }
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final options = response.requestOptions;
    if (_isCacheable(options) && response.statusCode == 200) {
      try {
        store.put(
          cacheKey(options),
          CacheEntry(
            statusCode: response.statusCode ?? 200,
            json: response.data,
            expiresAt: clock().add(config.cacheTtl),
          ),
        );
      } catch (_) {
        // Caching is best-effort; ignore store failures.
      }
    }
    handler.next(response);
  }
}
