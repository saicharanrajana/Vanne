import 'package:drift/drift.dart';

import '../domain/favorite_wallpaper.dart';
import '../storage/app_database.dart';

/// Local favorites store backed by the Drift `favorite_wallpapers` table.
///
/// Each row is one [FavoriteWallpaper] snapshot, so favorites render fully
/// offline and survive remote deletion. Rows come back in insertion order
/// (the autoincrement `seq`); a delete followed by a re-add lands at the end.
///
/// Not `final` so tests can provide fakes via `implements`.
class FavoritesRepository {
  final AppDatabase _db;

  FavoritesRepository(this._db);

  /// All favorites, oldest insertion first.
  Future<List<FavoriteWallpaper>> getAll() async {
    final rows = await (_db.select(
      _db.favoriteWallpapers,
    )..orderBy([(t) => OrderingTerm.asc(t.seq)])).get();
    return [for (final row in rows) favoriteFromRow(row)];
  }

  /// Adds [favorite]; returns `true` when the set actually changed.
  ///
  /// The existence check and the insert run in one transaction, so a
  /// duplicate id can never slip in between them.
  Future<bool> add(FavoriteWallpaper favorite) {
    return _db.transaction(() async {
      final existing = await _rowById(favorite.id);
      if (existing != null) return false;
      await _db
          .into(_db.favoriteWallpapers)
          .insert(favoriteToCompanion(favorite));
      return true;
    });
  }

  /// Removes [id]; returns `true` when the set actually changed.
  Future<bool> remove(String id) async {
    final removed = await (_db.delete(
      _db.favoriteWallpapers,
    )..where((t) => t.wallpaperId.equals(id))).go();
    return removed > 0;
  }

  /// The stored row for [id], or `null`. Used inside [add]'s transaction,
  /// where it reads through the transaction's executor.
  Future<FavoriteRow?> _rowById(String id) {
    return (_db.select(
      _db.favoriteWallpapers,
    )..where((t) => t.wallpaperId.equals(id))).getSingleOrNull();
  }
}

/// Maps a stored row back to the domain snapshot.
FavoriteWallpaper favoriteFromRow(FavoriteRow row) => FavoriteWallpaper(
  id: row.wallpaperId,
  pageUrl: row.pageUrl,
  imageUrl: row.imageUrl,
  thumbnailUrl: row.thumbnailUrl,
  width: row.width,
  height: row.height,
  resolution: row.resolution,
  ratio: row.ratio,
  fileSizeBytes: row.fileSizeBytes,
  fileType: row.fileType,
  createdAt: row.createdAtMicros == null
      ? null
      : DateTime.fromMicrosecondsSinceEpoch(row.createdAtMicros!),
);

/// Maps a domain snapshot to a row insert/update. The autoincrement `seq`
/// stays absent so the database assigns it.
FavoriteWallpapersCompanion favoriteToCompanion(FavoriteWallpaper favorite) =>
    FavoriteWallpapersCompanion.insert(
      wallpaperId: favorite.id,
      pageUrl: favorite.pageUrl,
      imageUrl: favorite.imageUrl,
      thumbnailUrl: Value(favorite.thumbnailUrl),
      width: favorite.width,
      height: favorite.height,
      resolution: favorite.resolution,
      ratio: favorite.ratio,
      fileSizeBytes: favorite.fileSizeBytes,
      fileType: favorite.fileType,
      createdAtMicros: Value(favorite.createdAt?.microsecondsSinceEpoch),
    );
