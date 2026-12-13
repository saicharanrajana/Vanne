import 'dart:async';

import 'package:signals/signals.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../../../core/domain/favorite_wallpaper.dart';
import '../../../core/favorites/favorites_repository.dart';

/// Reactive favorites: optimistic, one queued write per wallpaper, each
/// reconciling to current state; failures roll back only that wallpaper.
final class FavoritesController {
  final FavoritesRepository _repository;

  /// Favorite snapshots by wallpaper id.
  final _favorites = signal(const <String, FavoriteWallpaper>{});

  /// Favorited ids; the signal grid tiles watch.
  late final favoriteIds = computed(
    () => Set<String>.unmodifiable(_favorites.value.keys),
  );

  /// Pending write chains by wallpaper id; entries drop as chains drain.
  final _writes = <String, Future<void>>{};

  /// Latest tap revision per wallpaper; a failed write skips rollback if a
  /// newer tap superseded it.
  final _revisions = <String, int>{};

  /// Last snapshot known to be on disk, per wallpaper. Absent = not stored.
  final _committed = <String, FavoriteWallpaper>{};

  FavoritesController(this._repository);

  /// Restores persisted favorites; call once during bootstrap.
  Future<void> restore() async {
    final favorites = await _repository.getAll();
    _favorites.set({for (final favorite in favorites) favorite.id: favorite});
    _committed
      ..clear()
      ..addAll(_favorites.peek());
  }

  /// Favorites as [Wallpaper] views, newest first.
  late final wallpapers = computed(
    () => List<Wallpaper>.unmodifiable([
      for (final favorite in _favorites.value.values.toList().reversed)
        _wallpaperFromFavorite(favorite),
    ]),
  );

  /// Converts a stored snapshot back to the [Wallpaper] the grid uses.
  static Wallpaper _wallpaperFromFavorite(FavoriteWallpaper favorite) =>
      Wallpaper(
        id: favorite.id,
        url: favorite.pageUrl,
        source: '',
        purity: Purity.sfw,
        category: Category.general,
        width: favorite.width,
        height: favorite.height,
        resolution: favorite.resolution,
        ratio: favorite.ratio,
        fileSizeBytes: favorite.fileSizeBytes,
        fileType: favorite.fileType,
        createdAt: favorite.createdAt,
        colors: const [],
        views: 0,
        favorites: 0,
        path: favorite.imageUrl,
        // The stored thumbnailUrl is the grid's original-aspect
        // thumbnail; expose it as `original` so grid tiles load the
        // same resource (and decode size) as in Discover. `path`
        // above stays the full-res URL for the detail screen.
        thumbnails: Thumbnails(original: favorite.thumbnailUrl),
      );

  /// Releases reactive resources.
  void dispose() {
    favoriteIds.dispose();
    wallpapers.dispose();
  }

  /// Toggles a favorite and persists it. Returns false if the write failed
  /// and the change was rolled back.
  Future<bool> toggle(Wallpaper wallpaper) {
    final id = wallpaper.id;
    final before = _favorites.peek()[id];
    final revision = (_revisions[id] ?? 0) + 1;
    _revisions[id] = revision;

    _setEntry(id, before == null ? _snapshotOf(wallpaper) : null);

    // No success toast; the heart is the feedback. Failures return false.
    return _serialize(id, () => _syncToStorage(id, revision: revision));
  }

  /// Makes storage match the current state for [id].
  Future<bool> _syncToStorage(String id, {required int revision}) async {
    final desired = _favorites.peek()[id];
    try {
      if (desired == null) {
        await _repository.remove(id);
        _committed.remove(id);
      } else {
        final written = await _repository.add(desired);
        // False means already stored; presence is unchanged.
        if (written) {
          _committed[id] = desired;
        } else {
          _committed.putIfAbsent(id, () => desired);
        }
      }
      return true;
    } catch (_) {
      // A newer tap owns this wallpaper; do not undo it.
      if (_revisions[id] == revision) _setEntry(id, _committed[id]);
      return false;
    }
  }

  void _setEntry(String id, FavoriteWallpaper? entry) {
    final updatedFavorites = <String, FavoriteWallpaper>{..._favorites.peek()};
    if (entry == null) {
      updatedFavorites.remove(id);
    } else {
      updatedFavorites[id] = entry;
    }
    _favorites.set(updatedFavorites);
  }

  /// Runs [write] after any queued write for [id].
  Future<bool> _serialize(String id, Future<bool> Function() write) {
    final previous = _writes[id] ?? Future<void>.value();
    final result = previous.then((_) => write());
    late final Future<void> tail;
    // Tail swallows errors so one failed write never blocks the next.
    tail = result.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
      if (!identical(_writes[id], tail)) return;
      // Nothing in flight: drop the chain slot and revision counter.
      _writes.remove(id);
      _revisions.remove(id);
    });
    _writes[id] = tail;
    return result;
  }

  static FavoriteWallpaper _snapshotOf(Wallpaper wallpaper) =>
      FavoriteWallpaper(
        id: wallpaper.id,
        pageUrl: wallpaper.url,
        imageUrl: wallpaper.path,
        // Grid shows thumbnails.original (see WallpaperTile); store
        // that URL so favorites render from the same resource.
        thumbnailUrl:
            wallpaper.thumbnails.original ?? wallpaper.thumbnails.bestForGrid,
        width: wallpaper.width,
        height: wallpaper.height,
        resolution: wallpaper.resolution,
        ratio: wallpaper.ratio,
        fileSizeBytes: wallpaper.fileSizeBytes,
        fileType: wallpaper.fileType,
        createdAt: wallpaper.createdAt,
      );
}
