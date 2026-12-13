import 'dart:async';

import 'package:signals/signals.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../domain/feed_filter.dart';
import 'wallpaper_repository.dart';

/// Immutable paginated feed state. Items are deduped by wallpaper ID.
final class FeedState {
  final List<Wallpaper> items;

  final bool loadingFirst;
  final bool loadingMore;

  /// First-load failure; null when content is usable.
  final String? error;

  /// Load-more failure; existing items stay visible.
  final String? paginationError;

  final bool hasMore;

  FeedState({
    Iterable<Wallpaper> items = const [],
    this.loadingFirst = false,
    this.loadingMore = false,
    this.error,
    this.paginationError,
    this.hasMore = true,
  }) : items = List<Wallpaper>.unmodifiable(items);

  FeedState.initialLoading() : this(loadingFirst: true);

  FeedState copyWith({bool? loadingMore, String? paginationError}) => FeedState(
    items: items,
    loadingFirst: loadingFirst,
    loadingMore: loadingMore ?? this.loadingMore,
    error: error,
    paginationError: paginationError ?? this.paginationError,
    hasMore: hasMore,
  );
}

/// Base for paginated feeds. Subclasses provide the search via [buildSpec].
/// Restarts when content policy changes.
abstract class FeedController {
  final WallpaperRepository _repository;

  /// Current reactive state.
  final _state = signal(FeedState());

  /// Current reactive state, exposed without direct write access.
  late final ReadonlySignal<FeedState> state = _state.readonly();

  /// Server seed carried across pages of a random-sorted feed.
  String? _seed;

  /// Last requested page number; reset on [reload].
  int _pagesRequested = 0;

  /// Guards concurrent page loads.
  bool _isRequestInFlight = false;

  // Generation guard: discard responses from superseded generations.
  int _generation = 0;

  bool _isDisposed = false;

  int _policyRevision = 0;

  /// Last successful page load, for [refreshIfStale].
  DateTime? _lastLoadedAt;

  late final EffectCleanup _policyWatch;

  FeedController(this._repository) {
    _policyRevision = _repository.policyRevision.value;
    _policyWatch = effect(() {
      final revision = _repository.policyRevision.value;
      untracked(() {
        if (revision == _policyRevision || _isDisposed) return;
        _policyRevision = revision;
        onPolicyChanged();
      });
    });
  }

  /// Describes the next request from current controller inputs.
  SearchRequestSpec buildSpec();

  /// Default: restart. Empty-surface controllers override to just drop results.
  void onPolicyChanged() {
    unawaited(reload());
  }

  /// Releases reactive resources; safe to call more than once.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _policyWatch();
    _state.dispose();
  }

  /// Starts (or restarts) the feed from page 1.
  Future<void> reload() async {
    if (_isDisposed) return;
    final generation = _beginGeneration();
    _state.set(FeedState.initialLoading());
    await _loadPage(append: false, generation: generation);
  }

  /// Prepends fresh page-1 items if the last load is older than [maxAge].
  /// No-op while loading, when empty/error, or when fresh. [now] is a test seam.
  Future<void> refreshIfStale({
    Duration maxAge = const Duration(minutes: 15),
    DateTime? now,
  }) async {
    if (_isDisposed || _isRequestInFlight) return;
    final current = _state.value;
    if (current.items.isEmpty || current.error != null) return;
    final lastLoadedAt = _lastLoadedAt;
    if (lastLoadedAt != null &&
        (now ?? DateTime.now()).difference(lastLoadedAt) < maxAge) {
      return;
    }

    final generation = _beginGeneration();
    _isRequestInFlight = true;
    try {
      final spec = buildSpec();
      final outcome = await _repository.search(
        query: spec.query,
        colors: spec.colors,
        categories: spec.categories,
        filter: spec.filter,
        page: 1,
      );
      if (_isDisposed || generation != _generation) return;
      _lastLoadedAt = DateTime.now();
      _seed = outcome.page.meta.seed ?? _seed;
      _pagesRequested = 1;
      final seen = <String>{for (final item in current.items) item.id};
      final fresh = <Wallpaper>[
        for (final item in outcome.page.items)
          if (seen.add(item.id)) item,
      ];
      if (fresh.isEmpty) return;
      _state.set(
        FeedState(
          items: [...fresh, ...current.items],
          hasMore:
              current.hasMore ||
              (outcome.page.hasNextPage &&
                  outcome.page.currentPage < outcome.page.lastPage),
        ),
      );
    } catch (_) {
      // Quiet: on-screen content stays as it was.
    } finally {
      if (generation == _generation) _isRequestInFlight = false;
    }
  }

  /// Explicit pull-to-refresh: fetches page 1 and replaces the feed with
  /// it, keeping current items on screen until the result lands (no
  /// skeleton). Unlike [refreshIfStale], already-loaded items that the
  /// fresh page no longer contains are dropped, so reordered feeds
  /// (random, hot) actually change. Nothing to show falls back to
  /// [reload]; a failed fetch keeps the current items.
  Future<void> refresh() async {
    if (_isDisposed) return;
    final current = _state.value;
    if (current.items.isEmpty || current.error != null) {
      await reload();
      return;
    }
    final generation = _beginGeneration();
    _isRequestInFlight = true;
    try {
      final spec = buildSpec();
      final outcome = await _repository.search(
        query: spec.query,
        colors: spec.colors,
        categories: spec.categories,
        filter: spec.filter,
        page: 1,
        // The client caches searches for minutes; a pull must hit the
        // network or it completes instantly with the same page.
        forceRefresh: true,
      );
      if (_isDisposed || generation != _generation) return;
      _lastLoadedAt = DateTime.now();
      _seed = outcome.page.meta.seed ?? _seed;
      _pagesRequested = outcome.page.currentPage;
      final seen = <String>{};
      final fresh = <Wallpaper>[
        for (final item in outcome.page.items)
          if (seen.add(item.id)) item,
      ];
      _state.set(
        FeedState(
          items: fresh,
          hasMore:
              outcome.page.hasNextPage &&
              outcome.page.currentPage < outcome.page.lastPage,
        ),
      );
    } catch (_) {
      // Quiet: on-screen content stays as it was.
    } finally {
      if (generation == _generation) _isRequestInFlight = false;
    }
  }

  /// Drops loaded pages and in-flight responses, without fetching.
  /// Marked exhausted so scrolling cannot trigger a page-1 fetch.
  void reset() {
    if (_isDisposed) return;
    _beginGeneration();
    _state.set(FeedState(hasMore: false));
  }

  /// Starts a new generation; only later requests may publish state.
  int _beginGeneration() {
    _generation++;
    _isRequestInFlight = false;
    _seed = null;
    _pagesRequested = 0;
    return _generation;
  }

  /// Loads the next page when available; no-op while busy or exhausted.
  Future<void> loadMore() async {
    if (_isDisposed) return;
    final current = state.value;
    if (_isRequestInFlight || !current.hasMore || current.loadingFirst) return;
    await _loadPage(append: true, generation: _generation);
  }

  Future<void> _loadPage({
    required bool append,
    required int generation,
  }) async {
    if (_isRequestInFlight || _isDisposed) return;
    _isRequestInFlight = true;
    bool isCurrent() => !_isDisposed && generation == _generation;

    if (append) {
      _state.set(_state.peek().copyWith(loadingMore: true));
    }

    try {
      final spec = buildSpec();
      final outcome = await _repository.search(
        query: spec.query,
        colors: spec.colors,
        categories: spec.categories,
        filter: spec.filter,
        page: append ? _pagesRequested + 1 : 1,
        seed: append ? _seed : null,
      );
      if (!isCurrent()) return; // superseded: drop result
      _lastLoadedAt = DateTime.now();
      _seed = outcome.page.meta.seed ?? _seed;
      _pagesRequested = outcome.page.currentPage;

      // Dedupe by ID only: equality compares mutable metadata, so a re-sent
      // wallpaper would duplicate its grid key/Hero tag. Order is preserved.
      final seen = <String>{for (final item in _state.value.items) item.id};
      final merged = <Wallpaper>[if (append) ..._state.value.items];
      for (final item in outcome.page.items) {
        if (seen.add(item.id)) merged.add(item);
      }

      _state.set(
        FeedState(
          items: merged,
          hasMore:
              outcome.page.hasNextPage &&
              outcome.page.currentPage < outcome.page.lastPage,
        ),
      );
    } on WallhavenUserException catch (error) {
      _fail(error.message, append: append, isCurrent: isCurrent);
    } catch (_) {
      // Unexpected failure: still clear loading and offer retry.
      _fail(_unexpectedMessage, append: append, isCurrent: isCurrent);
    } finally {
      // Only the live generation frees the guard; a late superseded
      // request must not let a second page start.
      if (generation == _generation) _isRequestInFlight = false;
    }
  }

  /// Retries a failed load-more without touching loaded pages.
  Future<void> retryPagination() async {
    if (_isDisposed) return;
    if (_isRequestInFlight || !state.value.hasMore) return;
    await _loadPage(append: true, generation: _generation);
  }

  static const _unexpectedMessage =
      'Something went wrong loading wallpapers. Please try again.';

  /// Publishes a failure, keeping usable content.
  void _fail(
    String message, {
    required bool append,
    required bool Function() isCurrent,
  }) {
    if (!isCurrent()) return;
    if (append) {
      _state.set(
        _state.peek().copyWith(loadingMore: false, paginationError: message),
      );
    } else {
      _state.set(FeedState(error: message));
    }
  }
}

/// Search inputs, resolved at call time so policy changes apply.
final class SearchRequestSpec {
  final String query;
  final Set<WallhavenColor> colors;
  final List<WallhavenCategory> categories;
  final FeedFilter filter;

  const SearchRequestSpec({
    this.query = '',
    this.colors = const {},
    this.categories = const [],
    this.filter = const FeedFilter(),
  });
}
