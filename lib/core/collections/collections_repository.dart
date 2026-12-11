import 'package:drift/drift.dart';

import '../domain/feed_filter.dart';
import '../storage/app_database.dart';
import 'collection_entry.dart';

/// Collections in Drift. Order is `sortPosition`, written in the same
/// transaction as the row. Not final, so tests can fake it.
class CollectionsRepository {
  final AppDatabase _database;

  CollectionsRepository(this._database);

  Future<List<CollectionEntry>> getAll() async {
    final rows =
        await (_database.select(_database.collections)..orderBy([
              (table) => OrderingTerm.asc(table.sortPosition),
              (table) => OrderingTerm.asc(table.id),
            ]))
            .get();
    return [for (final row in rows) collectionFromRow(row)];
  }

  /// Adds at the end; false if the id already exists (never overwrites).
  Future<bool> add(CollectionEntry entry) {
    return _database.transaction(() async {
      if (await _exists(entry.id)) return false;
      final position = await _nextPosition();
      await _database
          .into(_database.collections)
          .insert(collectionToCompanion(entry, sortPosition: position));
      return true;
    });
  }

  /// Inserts missing entries in one transaction, appended in list order.
  Future<void> addAll(List<CollectionEntry> entries) async {
    if (entries.isEmpty) return;
    await _database.transaction(() async {
      var position = await _nextPosition();
      for (final entry in entries) {
        if (await _exists(entry.id)) continue;
        await _database
            .into(_database.collections)
            .insert(collectionToCompanion(entry, sortPosition: position++));
      }
    });
  }

  Future<void> remove(String id) async {
    await (_database.delete(
      _database.collections,
    )..where((table) => table.id.equals(id))).go();
  }

  /// Rewrites an existing row; never inserts, so it cannot resurrect a
  /// deleted collection. Position is untouched.
  Future<bool> update(CollectionEntry entry) async {
    final affected =
        await (_database.update(_database.collections)
              ..where((table) => table.id.equals(entry.id)))
            .write(collectionUpdateCompanion(entry));
    return affected > 0;
  }

  /// Persists [ids] as display order; unknown ids are ignored.
  Future<bool> saveOrder(List<String> ids) async {
    try {
      await _database.transaction(() async {
        for (var index = 0; index < ids.length; index++) {
          await (_database.update(_database.collections)
                ..where((table) => table.id.equals(ids[index])))
              .write(CollectionsCompanion(sortPosition: Value(index)));
        }
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _exists(String id) async {
    final rows =
        await (_database.selectOnly(_database.collections)
              ..addColumns([_database.collections.id])
              ..where(_database.collections.id.equals(id))
              ..limit(1))
            .get();
    return rows.isNotEmpty;
  }

  /// Next append position: max + 1, or 0 when empty.
  Future<int> _nextPosition() async {
    final rows =
        await (_database.select(_database.collections)
              ..orderBy([(table) => OrderingTerm.desc(table.sortPosition)])
              ..limit(1))
            .get();
    return rows.isEmpty ? 0 : rows.first.sortPosition + 1;
  }
}

/// Row to domain entry. Unparseable enum names fall back to defaults.
CollectionEntry collectionFromRow(CollectionRow row) => CollectionEntry(
  id: row.id,
  name: row.name,
  query: row.query,
  kinds: row.kinds,
  filter: FeedFilter(
    sorting: _sortingFromName(row.sorting),
    topRange: _topRangeFromName(row.topRange),
    minResolution: row.minResolution,
    categories: row.categories,
  ),
  colors: row.colors,
  coverUrl: row.coverUrl,
  coverAsset: row.coverAsset,
  coverColors: row.coverColors,
  origin: CollectionOrigin.fromName(row.origin),
  createdAt: DateTime.fromMicrosecondsSinceEpoch(row.createdAtMicros),
);

FeedSorting _sortingFromName(String name) {
  try {
    return FeedSorting.values.byName(name);
  } catch (_) {
    return FeedSorting.newest;
  }
}

FeedTopRange? _topRangeFromName(String? name) {
  if (name == null) return null;
  try {
    return FeedTopRange.values.byName(name);
  } catch (_) {
    return null;
  }
}

/// Entry to row insert at [sortPosition].
CollectionsCompanion collectionToCompanion(
  CollectionEntry entry, {
  required int sortPosition,
}) => CollectionsCompanion.insert(
  id: entry.id,
  name: entry.name,
  query: entry.query,
  kinds: Value(entry.kinds),
  sorting: Value(entry.filter.sorting.name),
  topRange: Value(entry.filter.topRange?.name),
  minResolution: Value(entry.filter.minResolution),
  categories: Value(entry.filter.categories),
  colors: Value(entry.colors),
  coverUrl: Value(entry.coverUrl),
  coverAsset: Value(entry.coverAsset),
  coverColors: Value(entry.coverColors),
  origin: Value(entry.origin.name),
  createdAtMicros: entry.createdAt.microsecondsSinceEpoch,
  sortPosition: Value(sortPosition),
);

/// Entry to row update. Id and position are absent, so updates cannot
/// re-key or reorder the row.
CollectionsCompanion collectionUpdateCompanion(CollectionEntry entry) =>
    CollectionsCompanion(
      name: Value(entry.name),
      query: Value(entry.query),
      kinds: Value(entry.kinds),
      sorting: Value(entry.filter.sorting.name),
      topRange: Value(entry.filter.topRange?.name),
      minResolution: Value(entry.filter.minResolution),
      categories: Value(entry.filter.categories),
      colors: Value(entry.colors),
      coverUrl: Value(entry.coverUrl),
      coverAsset: Value(entry.coverAsset),
      coverColors: Value(entry.coverColors),
      origin: Value(entry.origin.name),
      createdAtMicros: Value(entry.createdAt.microsecondsSinceEpoch),
    );
