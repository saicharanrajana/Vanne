/// Snapshot of a favorited wallpaper, so favorites render even if the
/// wallpaper disappears remotely. Stored in Drift.
final class FavoriteWallpaper {
  final String id;

  /// Page URL, e.g. `https://wallhaven.cc/w/<id>` (used by Open action).
  final String pageUrl;

  /// Full-resolution image URL, or empty when unknown.
  final String imageUrl;

  /// Original-aspect thumbnail URL the grid loads (null when unknown).
  final String? thumbnailUrl;

  final int width;
  final int height;
  final String resolution;

  /// Preformatted ratio string, e.g. `0.56`.
  final String ratio;

  final int fileSizeBytes;
  final String fileType;
  final DateTime? createdAt;

  const FavoriteWallpaper({
    required this.id,
    required this.pageUrl,
    required this.imageUrl,
    required this.thumbnailUrl,
    required this.width,
    required this.height,
    required this.resolution,
    required this.ratio,
    required this.fileSizeBytes,
    required this.fileType,
    this.createdAt,
  });
}
