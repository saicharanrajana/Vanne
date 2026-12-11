import 'package:drift/drift.dart';

import '../domain/favorite_wallpaper.dart';
import '../storage/app_database.dart';

/// Favorites in Drift, in insertion order. Not final, so tests can fake it.
class FavoritesRepository {
  final AppDatabase _database;

  FavoritesRepository(this._database);

  Future<List<FavoriteWallpaper>> getAll() async {
    final rows = await (_database.select(
      _database.favoriteWallpapers,
    )..orderBy([(table) => OrderingTerm.asc(table.seq)])).get();
    return [for (final row in rows) favoriteFromRow(row)];
  }

  /// Adds [favorite] in one transaction; false if already present.
  Future<bool> add(FavoriteWallpaper favorite) {
    return _database.transaction(() async {
      final existing = await _rowById(favorite.id);
      if (existing != null) return false;
      await _database
          .into(_database.favoriteWallpapers)
          .insert(favoriteToCompanion(favorite));
      return true;
    });
  }

  Future<bool> remove(String id) async {
    final removed = await (_database.delete(
      _database.favoriteWallpapers,
    )..where((table) => table.wallpaperId.equals(id))).go();
    return removed > 0;
  }

  Future<FavoriteRow?> _rowById(String id) {
    return (_database.select(
      _database.favoriteWallpapers,
    )..where((table) => table.wallpaperId.equals(id))).getSingleOrNull();
  }
}

/// Row to domain snapshot.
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

/// Snapshot to row insert. `seq` stays absent for the database to assign.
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
