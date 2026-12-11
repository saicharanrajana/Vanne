import 'package:drift/drift.dart';

import '../domain/feed_filter.dart';
import '../storage/app_database.dart';
import 'collection_entry.dart';

/// Local collections store backed by the Drift `collections` table.
///
/// Display order is the row's `sortPosition` column, written in the same
/// transaction as any row change that affects it, so rows and order can never
/// drift apart. Every multi-statement mutation runs in a transaction on
/// Drift's serial executor: an in-flight cover [update] cannot resurrect a
/// deleted row, because `UPDATE ... WHERE id = ?` on a missing id simply
/// affects zero rows — no hand-rolled write queue needed.
///
/// Not `final` so tests can provide fakes via `implements`.
class CollectionsRepository {
  final AppDatabase _db;

  CollectionsRepository(this._db);

  /// All collections in display order.
  Future<List<CollectionEntry>> getAll() async {
    final rows =
        await (_db.select(_db.collections)..orderBy([
              (t) => OrderingTerm.asc(t.sortPosition),
              (t) => OrderingTerm.asc(t.id),
            ]))
            .get();
    return [for (final row in rows) collectionFromRow(row)];
  }

  /// Adds [entry] at the end of the order; returns `false` when the id
  /// already exists (an existing id is never overwritten, which is what makes
  /// a repeated add idempotent).
  Future<bool> add(CollectionEntry entry) {
    return _db.transaction(() async {
      if (await _exists(entry.id)) return false;
      final position = await _nextPosition();
      await _db
          .into(_db.collections)
          .insert(collectionToCompanion(entry, sortPosition: position));
      return true;
    });
  }

  /// Inserts [entries] that are not already present, in one transaction;
  /// used for first-run seeding and restoring curated collections. Fresh
  /// rows append after the current end of the order, in list order.
  Future<void> addAll(List<CollectionEntry> entries) async {
    if (entries.isEmpty) return;
    await _db.transaction(() async {
      var position = await _nextPosition();
      for (final entry in entries) {
        if (await _exists(entry.id)) continue;
        await _db
            .into(_db.collections)
            .insert(collectionToCompanion(entry, sortPosition: position++));
      }
    });
  }

  /// Deletes one collection. Survivors keep their positions (gaps are
  /// harmless; [saveOrder] compacts on the next reorder).
  Future<void> remove(String id) async {
    await (_db.delete(_db.collections)..where((t) => t.id.equals(id))).go();
  }

  /// Rewrites an existing entry (used to fill a missing cover once).
  ///
  /// Returns `false` when the row is gone: a cover write that started before
  /// the user deleted the collection must not bring it back, so this never
  /// inserts. The row's position is left untouched.
  Future<bool> update(CollectionEntry entry) async {
    final affected =
        await (_db.update(_db.collections)..where((t) => t.id.equals(entry.id)))
            .write(collectionUpdateCompanion(entry));
    return affected > 0;
  }

  /// Persists [ids] as the display order in one transaction; returns `false`
  /// when it could not be stored. Ids with no row are ignored by the update;
  /// readers reconcile against the rows they actually have, so a stale id
  /// here is harmless and cannot resurrect a deleted collection.
  Future<bool> saveOrder(List<String> ids) async {
    try {
      await _db.transaction(() async {
        for (var i = 0; i < ids.length; i++) {
          await (_db.update(_db.collections)..where((t) => t.id.equals(ids[i])))
              .write(CollectionsCompanion(sortPosition: Value(i)));
        }
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _exists(String id) async {
    final rows =
        await (_db.selectOnly(_db.collections)
              ..addColumns([_db.collections.id])
              ..where(_db.collections.id.equals(id))
              ..limit(1))
            .get();
    return rows.isNotEmpty;
  }

  /// The position a newly appended row should take: current maximum + 1
  /// (0 for an empty table). Runs on the caller's executor, so inside a
  /// transaction it sees rows inserted earlier in that transaction.
  Future<int> _nextPosition() async {
    final rows =
        await (_db.select(_db.collections)
              ..orderBy([(t) => OrderingTerm.desc(t.sortPosition)])
              ..limit(1))
            .get();
    return rows.isEmpty ? 0 : rows.first.sortPosition + 1;
  }
}

/// Maps a stored row back to the domain entry. Enum names that no longer
/// parse fall back the same way the previous JSON decoder fell back
/// (newest sorting, no top range); `origin` goes through
/// [CollectionOrigin.fromName].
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

/// Maps a domain entry to a row insert at [sortPosition].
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

/// Maps a domain entry to a row update. The id (used in the `WHERE` clause)
/// and the position are absent, so an update can neither re-key nor reorder
/// the row it rewrites.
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
