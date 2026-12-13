import 'dart:async';

import 'package:signals/signals.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../../../core/collections/collection_entry.dart';
import '../../../core/domain/feed_filter.dart';
import '../../../core/storage/settings_store.dart';
import '../../../core/wallpaper/feed_controller.dart';
import '../../../shared/utils/wallhaven_color_utils.dart';

/// Owns Search. Typing is debounced into one latest-text request; under
/// two characters with no filter it resets at once. Stale responses are
/// discarded by [FeedController]'s generation guard.
final class SearchController extends FeedController {
  SearchController(super.repository, {this._settingsStore});

  final SettingsStore? _settingsStore;

  /// Live field text; mirrors typing only, never triggers I/O.
  final _queryText = signal('');

  late final ReadonlySignal<String> queryText = _queryText.readonly();

  /// Query committed by submit or a chip change.
  final _committedQuery = signal('');

  /// Selected dominant-color filters.
  final _selectedColors = signal(const <FeedColor>{});

  late final ReadonlySignal<Set<FeedColor>> selectedColors = _selectedColors
      .readonly();

  /// Applied saved colour collection, or null. Shares the single-select
  /// slot with [selectedColors]; pruned when its collection is deleted.
  final _selectedColorCollection = signal<CollectionEntry?>(null);

  late final ReadonlySignal<CollectionEntry?> selectedColorCollection =
      _selectedColorCollection.readonly();

  /// Applied tag collection, or null; pruned when its collection is deleted.
  final _selectedTag = signal<CollectionEntry?>(null);

  late final ReadonlySignal<CollectionEntry?> selectedTag = _selectedTag
      .readonly();

  /// Debounce timer; null when no request is pending.
  Timer? _debounce;

  /// Typed text waiting out the debounce; null when nothing is pending.
  String? _pendingLiveQuery;

  /// Whether a committed search is waiting for its trailing-edge request.
  bool get isDebouncing => _debounce?.isActive ?? false;

  /// Whether any input has been committed; until then the screen is pristine.
  late final hasCommittedInput = computed(
    () =>
        _committedQuery.value.isNotEmpty ||
        _selectedColors.value.isNotEmpty ||
        _selectedColorCollection.value != null ||
        _selectedTag.value != null,
  );

  late final _filter = signal(_restoredFilter());

  late final ReadonlySignal<FeedFilter> filter = _filter.readonly();

  FeedFilter _restoredFilter() {
    final store = _settingsStore;
    if (store == null || !store.rememberFilters) return const FeedFilter();
    return FeedFilter.fromStorageTokens(store.searchFilterTokens) ??
        const FeedFilter();
  }

  Future<void> applyFilter(FeedFilter newFilter) async {
    if (newFilter == _filter.value) return;
    _filter.set(newFilter);
    await _remember(newFilter);
    // Pristine: apply to the next commit instead of refetching.
    if (!hasCommittedInput.peek()) return;
    await reload();
  }

  Future<void> _remember(FeedFilter filter) async {
    final store = _settingsStore;
    if (store == null || !store.rememberFilters) return;
    try {
      await store.setSearchFilterTokens(filter.toStorageTokens());
    } catch (_) {
      // Best effort: the next change retries the write.
    }
  }

  @override
  SearchRequestSpec buildSpec() {
    // A saved tag collection contributes its tag term to the query.
    final applied = _selectedTag.value;
    final tagQuery = applied != null && applied.isTagCollection
        ? applied.query.trim()
        : '';
    final query = [
      _committedQuery.value,
      if (tagQuery.isNotEmpty) tagQuery,
    ].where((queryPart) => queryPart.isNotEmpty).join(' ');

    return SearchRequestSpec(
      query: query,
      colors: {
        for (final color in _selectedColors.value)
          WallhavenColor.values.firstWhere(
            (candidateColor) => candidateColor.hex == color.hex,
          ),
        // Saved colours keep their exact hex, mapped to the nearest
        // Wallhaven colour, as on the collection's own page.
        for (final hex
            in _selectedColorCollection.value?.colors ?? const <String>[])
          if (wallhavenColorForHex(hex)
              case final WallhavenColor wallhavenColor)
            wallhavenColor,
      },
      filter: _filter.value,
    );
  }

  /// Commits the current text and restarts pagination (debounced).
  void submit() {
    _flushPendingQuery();
    _commitChange();
  }

  /// Mirrors field text and schedules its search. Text under two characters
  /// with no filter resets to pristine at once, with no request.
  void setQueryText(String value) {
    _queryText.set(value);
    final trimmed = value.trim();
    final hasFilterInput =
        _selectedColors.value.isNotEmpty ||
        _selectedColorCollection.value != null ||
        _selectedTag.value != null;
    if (trimmed.length < _minLiveQueryLength && !hasFilterInput) {
      _pendingLiveQuery = null;
      _debounce?.cancel();
      _debounce = null;
      _committedQuery.set('');
      reset();
      return;
    }
    _pendingLiveQuery = trimmed;
    _scheduleDebounce();
  }

  /// Minimum length for a live text search on its own.
  static const _minLiveQueryLength = 2;

  /// Toggles a colour chip (single-select, debounced).
  void toggleColor(FeedColor color) {
    final current = _selectedColors.peek();
    if (current.contains(color) && _selectedColorCollection.peek() == null) {
      _selectedColors.set(const {});
    } else {
      _selectedColors.set(Set<FeedColor>.unmodifiable({color}));
      // One colour slot: a swatch replaces a saved colour collection.
      _selectedColorCollection.set(null);
    }
    _commitChange();
  }

  /// Toggles a saved colour collection (single-select, debounced).
  void toggleColorCollection(CollectionEntry entry) {
    final current = _selectedColorCollection.peek();
    if (current?.id == entry.id) {
      _selectedColorCollection.set(null);
    } else {
      _selectedColorCollection.set(entry);
      _selectedColors.set(const {});
    }
    _commitChange();
  }

  /// Toggles a tag collection (single-select, debounced).
  void toggleTag(CollectionEntry entry) {
    final current = _selectedTag.peek();
    if (current?.id == entry.id) {
      _selectedTag.set(null);
    } else {
      _selectedTag.set(entry);
    }
    _commitChange();
  }

  /// Drops an applied collection whose row no longer exists, so a filter
  /// never outlives its card. Reloads now (single event, not a burst) only
  /// if another input remains; otherwise resets to pristine.
  void pruneMissingCollections(Iterable<String> savedIds) {
    final ids = savedIds.toSet();
    var changed = false;

    final tag = _selectedTag.peek();
    if (tag != null && !ids.contains(tag.id)) {
      _selectedTag.set(null);
      changed = true;
    }

    final color = _selectedColorCollection.peek();
    if (color != null && !ids.contains(color.id)) {
      _selectedColorCollection.set(null);
      changed = true;
    }

    if (!changed) return;
    // Pending typed text is a real input; commit it first.
    _flushPendingQuery();
    // Drop a queued reload so it cannot fetch the stale spec.
    _debounce?.cancel();
    _debounce = null;
    // [hasCommittedInput] defines whether anything remains to search for.
    if (!hasCommittedInput.peek()) {
      reset();
      return;
    }
    // One event, not a burst: refresh now.
    unawaited(reload());
  }

  /// Debounces reloads into one trailing-edge request. With nothing
  /// committed, drops the window and resets instead of fetching.
  void _commitChange() {
    _flushPendingQuery();
    _debounce?.cancel();
    if (!hasCommittedInput.peek()) {
      _debounce = null;
      reset();
      return;
    }
    _scheduleDebounce();
  }

  /// (Re)starts the debounce window.
  void _scheduleDebounce() {
    _debounce?.cancel();
    _debounce = Timer(_debounceWindow, _onDebounceFired);
  }

  /// Debounce edge: commits pending text and fetches, unless it is already
  /// the committed query (results on screen are already correct).
  void _onDebounceFired() {
    _debounce = null;
    final pending = _pendingLiveQuery;
    _pendingLiveQuery = null;
    if (pending != null) {
      if (pending == _committedQuery.peek()) return;
      _committedQuery.set(pending);
    }
    if (!hasCommittedInput.peek()) {
      reset();
      return;
    }
    unawaited(reload());
  }

  /// Commits pending typed text, so submits and filter taps use it.
  void _flushPendingQuery() {
    final pending = _pendingLiveQuery;
    if (pending == null) return;
    _pendingLiveQuery = null;
    _committedQuery.set(pending);
  }

  /// Quiet refresh on return. Pristine searches have nothing to refresh;
  /// otherwise commit pending text and drop its debounce first.
  @override
  Future<void> refreshIfStale({
    Duration maxAge = const Duration(minutes: 15),
    DateTime? now,
  }) async {
    if (!hasCommittedInput.peek() && _pendingLiveQuery == null) return;
    // First fetch still pending: the scheduled debounce owns it.
    if (state.value.items.isEmpty) return;
    _flushPendingQuery();
    _debounce?.cancel();
    _debounce = null;
    if (!hasCommittedInput.peek()) {
      reset();
      return;
    }
    await super.refreshIfStale(maxAge: maxAge, now: now);
  }

  /// Window that collapses bursts of input into one request.
  static const _debounceWindow = Duration(milliseconds: 350);

  @override
  void onPolicyChanged() {
    // Pristine: reset (invalidates in-flight) instead of refetching.
    if (!hasCommittedInput.peek()) {
      _pendingLiveQuery = null;
      _debounce?.cancel();
      _debounce = null;
      reset();
      return;
    }
    super.onPolicyChanged();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _queryText.dispose();
    _committedQuery.dispose();
    _selectedColors.dispose();
    _selectedColorCollection.dispose();
    _selectedTag.dispose();
    hasCommittedInput.dispose();
    _filter.dispose();
    super.dispose();
  }
}
