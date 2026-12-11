import 'package:signals/signals.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../../../core/collections/collection_entry.dart';
import '../../../core/collections/collection_identity.dart';
import '../../../core/collections/collection_order.dart';
import '../../../core/collections/collections_repository.dart';
import '../../../core/collections/seed_collections.dart';
import '../../../core/domain/feed_filter.dart';

/// Owns local collections: CRUD, order, and curated protection.
/// Updates signals optimistically, then persists; a failed write rolls
/// back only what that call changed.
final class CollectionsController {
  CollectionsController(this._repository);

  final CollectionsRepository _repository;

  final _entries = signal<Map<String, CollectionEntry>>(
    <String, CollectionEntry>{},
  );

  final _order = signal<List<String>>(const <String>[]);

  /// Bumped on each order change so a failing older write cannot roll
  /// back a newer order.
  int _orderRevision = 0;

  /// Last order confirmed by storage; optimistic edits are not a rollback target.
  List<String> _confirmedOrder = const <String>[];

  /// All collections, in the user's order.
  late final entries = computed(() {
    final entriesById = _entries.value;
    final ordered = <CollectionEntry>[];
    for (final id in _order.value) {
      final entry = entriesById[id];
      if (entry != null) ordered.add(entry);
    }
    return List<CollectionEntry>.unmodifiable(ordered);
  });

  late final ids = computed(
    () => Set<String>.unmodifiable(_entries.value.keys),
  );

  /// Collection [id], or null when it is gone.
  CollectionEntry? entryById(String id) => _entries.value[id];

  /// True if [id] is a curated collection. Curated collections are permanent:
  /// restored on launch, and [remove] refuses them.
  bool isCuratedDefault(String id) => isCuratedCollection(id);

  /// True if [id] is an existing user collection that can be removed.
  bool canRemove(String id) =>
      !isCuratedDefault(id) && _entries.value.containsKey(id);

  /// Saved collection matching [definition], or null.
  /// Matches the saved search, never the display name (different searches
  /// can share a title). An origin-matching row wins over a legacy row.
  CollectionEntry? findByDefinition(CollectionSearchDefinition definition) {
    CollectionEntry? legacy;
    for (final entry in entries.value) {
      if (!definition.matches(entry)) continue;
      if (entry.origin == definition.impliedOrigin) return entry;
      legacy ??= entry;
    }
    return legacy;
  }

  Future<void> restore() async {
    // Repository returns rows in display order.
    final storedEntries = await _repository.getAll();
    final entriesById = <String, CollectionEntry>{
      for (final entry in storedEntries) entry.id: _classifyCuratedSeed(entry),
    };
    final order = [for (final entry in storedEntries) entry.id];
    _confirmedOrder = List<String>.unmodifiable(order);
    _publish(entriesById, order);
  }

  /// Recognises curated seeds saved before origins existed.
  /// In-memory only; stored rows are not rewritten here.
  static CollectionEntry _classifyCuratedSeed(CollectionEntry entry) {
    if (entry.origin != CollectionOrigin.unknown) return entry;
    if (!curatedSeedIds.contains(entry.id)) return entry;
    return entry.copyWith(origin: CollectionOrigin.tag);
  }

  Future<String?> create({
    required String name,
    required String query,
    List<WallhavenCategory> kinds = const [],
    FeedFilter filter = const FeedFilter(),
    List<String> colors = const [],
    String? coverUrl,
    List<String> coverColors = const [],
    CollectionOrigin origin = CollectionOrigin.unknown,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) return 'Name required';
    final lowercaseName = trimmedName.toLowerCase();
    for (final existingEntry in _entries.value.values) {
      if (existingEntry.name.toLowerCase() == lowercaseName) {
        return 'Name already exists';
      }
    }
    final now = DateTime.now();
    final id = 'c_${now.microsecondsSinceEpoch}_${trimmedName.hashCode.abs()}';
    final entry = CollectionEntry(
      id: id,
      name: trimmedName,
      query: query.trim(),
      kinds: List.unmodifiable(kinds),
      filter: filter,
      colors: List.unmodifiable(colors),
      coverUrl: coverUrl,
      coverColors: List.unmodifiable(coverColors),
      origin: origin,
      createdAt: now,
    );
    final previousOrder = _order.peek();
    // New collections go at the end, leaving the existing order alone.
    _publish({..._entries.peek(), id: entry}, [...previousOrder, id]);
    var stored = false;
    try {
      stored = await _repository.add(entry);
    } catch (_) {
      // Report as a normal failure below, not an exception to the dialog.
    }
    if (stored) return null;
    // Drop only this row from the current order, so a reorder made while
    // the write was in flight survives the rollback.
    _publish(Map<String, CollectionEntry>.from(_entries.peek())..remove(id), [
      for (final existing in _order.peek())
        if (existing != id) existing,
    ]);
    return 'Failed to save';
  }

  /// Fills missing cover metadata for [id]. Takes a cover only when there
  /// is none (may add a missing palette); optimistic, rolled back on failure.
  Future<void> ensureCover(
    String id, {
    required String coverUrl,
    List<String> coverColors = const [],
  }) async {
    if (coverUrl.isEmpty) return;
    final current = _entries.peek();
    final entry = current[id];
    if (entry == null || seedCoverAssets.containsKey(id)) return;

    final takesCover = entry.coverUrl == null && entry.coverAsset == null;
    final takesPalette =
        entry.coverColors.isEmpty &&
        coverColors.isNotEmpty &&
        (takesCover || entry.coverUrl == coverUrl);
    if (!takesCover && !takesPalette) return;

    final updated = entry.copyWith(
      coverUrl: takesCover ? coverUrl : null,
      coverColors: takesPalette ? List.unmodifiable(coverColors) : null,
    );
    _entries.value = {...current, id: updated};
    var stored = false;
    try {
      stored = await _repository.update(updated);
    } catch (_) {
      // Cover metadata is presentation-only; ignore a failed write.
    }
    if (stored) return;

    // Roll back only if this call's cover is still the current one.
    final live = Map<String, CollectionEntry>.from(_entries.peek());
    final currentEntry = live[id];
    if (currentEntry == null || currentEntry.coverUrl != updated.coverUrl) {
      return;
    }
    live[id] = entry;
    _entries.value = live;
  }

  /// Deletes a user collection, optimistically.
  /// Returns false for curated/unknown ids or a failed write (row restored).
  Future<bool> remove(String id) async {
    final current = _entries.peek();
    final entry = current[id];
    if (entry == null || isCuratedDefault(id)) return false;
    final previousOrder = _order.peek();
    _publish(
      Map<String, CollectionEntry>.from(current)..remove(id),
      previousOrder,
    );
    try {
      await _repository.remove(id);
      _confirmedOrder = List<String>.unmodifiable(_order.peek());
      return true;
    } catch (_) {
      final live = Map<String, CollectionEntry>.from(_entries.peek());
      live.putIfAbsent(id, () => entry);
      final order = [..._order.peek()];
      if (!order.contains(id)) {
        final previousIndex = previousOrder.indexOf(id);
        order.insert(
          previousIndex < 0
              ? order.length
              : previousIndex.clamp(0, order.length),
          id,
        );
      }
      _publish(live, order);
      // A reorder made while removal was pending may have saved an order
      // without [id]; save the repaired order so restart matches the grid.
      final repairedOrder = List<String>.unmodifiable(_order.peek());
      try {
        if (await _repository.saveOrder(repairedOrder)) {
          _confirmedOrder = repairedOrder;
        }
      } catch (_) {}
      return false;
    }
  }

  /// Persists [ids] as the new display order.
  /// Unknown ids are ignored; missing rows keep their place at the end.
  /// Returns false on failure, restoring the previous order unless newer.
  Future<bool> reorder(List<String> ids) async {
    final current = _order.peek();
    final next = CollectionOrder.resolve(
      stored: ids,
      entries: _entries.peek().values,
    );
    if (_sameOrder(current, next)) return true;
    return _applyOrder(next);
  }

  /// Moves [id] to [index] (clamped). Returns false if unknown or not saved.
  Future<bool> moveTo(String id, int index) async {
    final current = _order.peek();
    final from = current.indexOf(id);
    if (from < 0) return false;
    final target = index.clamp(0, current.length - 1);
    if (from == target) return true;
    final next = [...current]
      ..removeAt(from)
      ..insert(target, id);
    return _applyOrder(next);
  }

  /// Moves the collection [id] to the first position.
  Future<bool> moveToStart(String id) => moveTo(id, 0);

  /// Moves the collection [id] to the last position.
  Future<bool> moveToEnd(String id) => moveTo(id, _order.peek().length - 1);

  /// Shows [next], persists it, and rolls back on failure.
  /// Revision guard: a failing older write must not undo a newer reorder.
  Future<bool> _applyOrder(List<String> next) async {
    final revision = ++_orderRevision;
    _publish(_entries.peek(), next);
    var stored = false;
    try {
      stored = await _repository.saveOrder(next);
    } catch (_) {}
    if (stored) {
      _confirmedOrder = List<String>.unmodifiable(
        CollectionOrder.resolve(stored: next, entries: _entries.peek().values),
      );
      return true;
    }
    if (_orderRevision != revision) return false;
    _publish(_entries.peek(), _confirmedOrder);
    return false;
  }

  /// Publishes entries and order together, resolved to name exactly the rows.
  void _publish(Map<String, CollectionEntry> entriesById, List<String> order) {
    final resolved = CollectionOrder.resolve(
      stored: order,
      entries: entriesById.values,
    );
    batch(() {
      _entries.value = Map<String, CollectionEntry>.unmodifiable(entriesById);
      _order.value = List<String>.unmodifiable(resolved);
    });
  }

  static bool _sameOrder(List<String>? first, List<String> second) {
    if (first == null || first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      if (first[index] != second[index]) return false;
    }
    return true;
  }
}
