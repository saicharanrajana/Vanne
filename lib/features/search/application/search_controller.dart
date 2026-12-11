import 'dart:async';

import 'package:signals/signals.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../../../core/collections/collection_entry.dart';
import '../../../core/domain/feed_filter.dart';
import '../../../core/wallpaper/feed_controller.dart';
import '../../../shared/utils/wallhaven_color_utils.dart';

/// Owns the dedicated Search experience: typed query plus colour and saved
/// collection filters.
///
/// Typing searches live: each keystroke parks the trimmed text as pending
/// and restarts one trailing [Timer]-based debounce, so a burst of input
/// collapses into a single network request for the latest text only.
/// Dropping below two characters (with no colour/tag filter applied)
/// resets to the pristine state immediately instead of waiting out the
/// window, and a debounced text that matches the already-committed query
/// is skipped. The submit key and chip taps flush any pending text and go
/// through the same debounce. Stale responses cannot overwrite newer ones:
/// [FeedController]'s generation guard discards superseded results.
final class SearchController extends FeedController {
  SearchController(super.repository);

  /// Live text-field content — mirrors typing only; never triggers I/O.
  final _queryText = signal('');

  late final ReadonlySignal<String> queryText = _queryText.readonly();

  /// Query actually committed by the user (submit key or chip change).
  final _committedQuery = signal('');

  /// Selected dominant-color filters.
  final _selectedColors = signal(const <FeedColor>{});

  late final ReadonlySignal<Set<FeedColor>> selectedColors = _selectedColors
      .readonly();

  /// Currently applied saved colour collection, or `null` for none.
  ///
  /// Occupies the same single-select slot as [selectedColors]: a saved colour
  /// stands for one colour filter, so picking it replaces a plain swatch and
  /// picking a swatch replaces it. The whole entry is kept so the row can
  /// match the selected card; [pruneMissingCollections] drops it as soon as
  /// its saved collection disappears.
  final _selectedColorCollection = signal<CollectionEntry?>(null);

  late final ReadonlySignal<CollectionEntry?> selectedColorCollection =
      _selectedColorCollection.readonly();

  /// Currently applied tag collection, or `null` for none.
  ///
  /// Single-select like the colour row. The whole entry is kept so the row can
  /// match the selected card; [pruneMissingCollections] drops it as soon as
  /// its saved collection disappears.
  final _selectedTag = signal<CollectionEntry?>(null);

  late final ReadonlySignal<CollectionEntry?> selectedTag = _selectedTag
      .readonly();

  /// Trailing-edge debounce timer; null when no request is pending.
  Timer? _debounce;

  /// Trimmed field text typed since the last commit, waiting for the
  /// debounce window to elapse; null when nothing is pending. Submitting
  /// or tapping a filter flushes it into [_committedQuery] (see
  /// [_flushPendingQuery]) so those searches run against what the field
  /// actually shows.
  String? _pendingLiveQuery;

  /// Whether a committed search is waiting for its trailing-edge request.
  bool get isDebouncing => _debounce?.isActive ?? false;

  /// Whether any input has been committed at least once. Until then the
  /// screen shows its pristine empty state instead of generic feed data.
  late final hasCommittedInput = computed(
    () =>
        _committedQuery.value.isNotEmpty ||
        _selectedColors.value.isNotEmpty ||
        _selectedColorCollection.value != null ||
        _selectedTag.value != null,
  );

  /// Sort/filter for search results (session-only).
  // TODO(settings-persist-filter): Make filter persistence configurable via
  // Settings. Currently session-only (signal local, not persisted). If a
  // global toggle is added it should apply to all locations (Discover,
  // Search, Collections/Filtered).
  final _filter = signal(const FeedFilter());

  late final ReadonlySignal<FeedFilter> filter = _filter.readonly();

  Future<void> applyFilter(FeedFilter newFilter) async {
    if (newFilter == _filter.value) return;
    _filter.set(newFilter);
    // A pristine search shows no results to re-filter; the filter applies to
    // whatever is committed next instead of refetching the generic feed.
    if (!hasCommittedInput.peek()) return;
    await reload();
  }

  @override
  SearchRequestSpec buildSpec() {
    // A saved tag collection contributes the tag it stands for, composed with
    // the typed query the same way genre terms used to be.
    final applied = _selectedTag.value;
    final tagQuery = applied != null && applied.isTagCollection
        ? applied.query.trim()
        : '';
    final query = [
      _committedQuery.value,
      if (tagQuery.isNotEmpty) tagQuery,
    ].where((part) => part.isNotEmpty).join(' ');

    return SearchRequestSpec(
      query: query,
      colors: {
        for (final color in _selectedColors.value)
          WallhavenColor.values.firstWhere((wire) => wire.hex == color.hex),
        // A saved colour collection keeps the exact RGB the user saved, which
        // is usually not one of Wallhaven's documented values. Each hex is
        // mapped to its nearest wire colour, exactly as the collection's own
        // browsing page does, so the filter stays the search that was saved.
        for (final hex
            in _selectedColorCollection.value?.colors ?? const <String>[])
          if (wallhavenColorForHex(hex) case final WallhavenColor wire) wire,
      },
      filter: _filter.value,
    );
  }

  /// Commits the current text and restarts pagination (debounced).
  ///
  /// Submitting an empty field with no filters commits nothing, which returns
  /// the screen to its pristine state without a request.
  void submit() {
    _flushPendingQuery();
    _commitChange();
  }

  /// Mirrors the live text-field content and schedules its search.
  ///
  /// Text of two characters or more waits out the trailing debounce, then
  /// commits and fetches once. Shorter text with no colour/tag filter
  /// applied has nothing meaningful to search: the pending window is
  /// dropped and the screen resets to pristine right away instead of
  /// spending a request on a one-character query. With a filter applied
  /// the text rides along with it through the normal debounce.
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

  /// Minimum trimmed length for a live text search on its own.
  static const _minLiveQueryLength = 2;

  /// Toggles a color chip; single-select: tapping a color selects it
  /// exclusively (replacing any previous, including a saved colour
  /// collection), tapping the same again clears.
  /// Filter changes re-run the search (debounced).
  void toggleColor(FeedColor color) {
    final current = _selectedColors.peek();
    if (current.contains(color) && _selectedColorCollection.peek() == null) {
      _selectedColors.set(const {});
    } else {
      _selectedColors.set(Set<FeedColor>.unmodifiable({color}));
      // One colour slot for the whole row: a swatch replaces a saved colour.
      _selectedColorCollection.set(null);
    }
    _commitChange();
  }

  /// Toggles a saved colour collection; single-select like [toggleTag], and it
  /// shares [selectedColors]' slot: picking one replaces a plain swatch, and
  /// picking the selected card again clears the colour filter.
  /// Filter changes re-run the search (debounced).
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

  /// Toggles a tag collection; single-select: tapping a different card
  /// replaces the applied tag, tapping the selected card clears it.
  /// Filter changes re-run the search (debounced).
  void toggleTag(CollectionEntry entry) {
    final current = _selectedTag.peek();
    if (current?.id == entry.id) {
      _selectedTag.set(null);
    } else {
      _selectedTag.set(entry);
    }
    _commitChange();
  }

  /// Drops an applied collection whose saved row no longer exists.
  ///
  /// Called with the ids currently saved, so a filter can never outlive its
  /// card: leaving it set would keep changing the results while the row has
  /// nothing to show or clear. Colour and tag selections are pruned alike.
  /// The refresh is immediate rather than debounced because losing a
  /// collection is a single event, not a burst of input. Results reload only
  /// while another input (typed query, colour or tag) still makes the search
  /// non-empty; otherwise the screen returns to its pristine state without
  /// fetching the generic feed.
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
    // Typed text still in its debounce window is a real input too: commit
    // it before deciding whether anything remains to search for.
    _flushPendingQuery();
    // A reload queued before the prune would fetch the stale spec (or the
    // generic feed once nothing is left), so drop it before deciding.
    _debounce?.cancel();
    _debounce = null;
    // [hasCommittedInput] is the single definition of "this search means
    // something": keeping a tag alive here is what stops a tag+colour search
    // from leaving tag+deleted-colour results on screen and appending tag-only
    // pages under them.
    if (!hasCommittedInput.peek()) {
      reset();
      return;
    }
    // Losing a collection is one event, not a burst of input: refresh now
    // instead of waiting out the debounce window.
    unawaited(reload());
  }

  /// Collapses bursts of reload triggers into one network call: each new
  /// trigger cancels the pending timer and restarts the window; only the
  /// trailing edge fetches. Returns immediately; no value is exposed —
  /// callers observe progress via the feed [state].
  ///
  /// A search with nothing committed has nothing to fetch: the screen is
  /// pristine, so the pending window is dropped and loaded pages (plus any
  /// response still in flight) are discarded instead of spending a request on
  /// the generic feed.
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

  /// (Re)starts the trailing-edge window; its firing commits any pending
  /// live text and reloads (see [_onDebounceFired]).
  void _scheduleDebounce() {
    _debounce?.cancel();
    _debounce = Timer(_debounceWindow, _onDebounceFired);
  }

  /// Trailing edge of the debounce window, shared by live typing and
  /// explicit commits: applies pending text, then fetches — unless the
  /// pending text is the query already on screen, in which case those
  /// results are already correct and refetching would only flash.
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

  /// Moves typed-but-uncommitted text into [_committedQuery] so a submit,
  /// filter tap or prune sees (and searches) what the field shows.
  void _flushPendingQuery() {
    final pending = _pendingLiveQuery;
    if (pending == null) return;
    _pendingLiveQuery = null;
    _committedQuery.set(pending);
  }

  /// Quiet refresh on return, for a search the user is actually running.
  ///
  /// A pristine search shows no results, so there is nothing to refresh.
  /// Otherwise any pending live text is committed first and its debounce
  /// dropped: the quiet fetch below then runs against the text in the
  /// field instead of racing the timer that would reload a moment later.
  @override
  Future<void> refreshIfStale({
    Duration maxAge = const Duration(minutes: 15),
    DateTime? now,
  }) async {
    if (!hasCommittedInput.peek() && _pendingLiveQuery == null) return;
    // Nothing on screen yet (first fetch still pending): the scheduled
    // debounce owns that fetch, and the quiet path would only strand the
    // pending text with no request behind it.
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

  /// Trailing-edge window that collapses bursts of input into one request.
  static const _debounceWindow = Duration(milliseconds: 350);

  @override
  void onPolicyChanged() {
    // Pristine searches show no results, so restarting would only spend a
    // request on the generic feed the user never asked for. [reset] still
    // invalidates a response that was in flight when the policy changed.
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
