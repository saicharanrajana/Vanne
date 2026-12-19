import 'package:signals/signals.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../../../core/collections/collection_entry.dart';
import '../../../core/domain/feed_filter.dart';
import '../../../core/wallpaper/feed_controller.dart';
import '../../../shared/utils/color_display.dart';
import '../../../shared/utils/wallhaven_color_utils.dart';

/// Owns one collection’s exploration feed. Created per navigation.
final class CollectionExploreController extends FeedController {
  final CollectionEntry entry;

  /// Called once after a successful load supplies a cover and its palette.
  /// Errors and empty results leave this open for a later retry.
  final void Function(String coverUrl, List<String> coverColors)?
  onCoverAvailable;

  bool _coverCaptured = false;
  bool _disposed = false;

  // Session-only filter: collections keep their stored definition;
  // the remember-filters setting covers Discover and Search only.
  // Saved kinds seed the filter once; later sheet changes own it.
  late final _filter = signal(
    entry.kinds.isEmpty
        ? entry.filter
        : entry.filter.copyWith(categories: entry.kinds.toSet()),
  );

  late final ReadonlySignal<FeedFilter> filter = _filter.readonly();

  CollectionExploreController(
    this.entry,
    super.repository, {
    this.onCoverAvailable,
  }) {
    reload();
  }

  @override
  Future<void> reload() async {
    await super.reload();
    if (_disposed || _coverCaptured) return;
    final pending = entry.coverUrl == null || entry.coverColors.isEmpty;
    if (!pending) return;
    final items = state.peek().items;
    if (items.isEmpty) return;

    // No cover: use the first result. Existing cover: find it again only
    // to attach its missing palette to the same image.
    final wanted = entry.coverUrl;
    Wallpaper? match;
    for (final wallpaper in items) {
      if (wanted == null) {
        match = wallpaper;
        break;
      }
      final thumbs = wallpaper.thumbnails;
      if (wanted == thumbs.large ||
          wanted == thumbs.original ||
          wanted == thumbs.small) {
        match = wallpaper;
        break;
      }
    }
    if (match == null) return;

    final thumbs = match.thumbnails;
    // Keep a matched existing cover's exact URL; a new cover uses large.
    final coverUrl = wanted ?? thumbs.large ?? thumbs.original ?? thumbs.small;
    if (coverUrl == null || coverUrl.isEmpty) return;
    _coverCaptured = true;
    onCoverAvailable?.call(
      coverUrl,
      ColorDisplay.normalizedPalette(match.colors),
    );
  }

  Future<void> applyFilter(FeedFilter newFilter) async {
    if (newFilter == _filter.value) return;
    _filter.value = newFilter;
    await reload();
  }

  @override
  SearchRequestSpec buildSpec() => SearchRequestSpec(
    query: entry.query,
    filter: _filter.value,
    colors: {
      for (final hex in entry.colors)
        if (wallhavenColorForHex(hex) case final WallhavenColor color) color,
    },
  );

  @override
  void dispose() {
    _disposed = true;
    _filter.dispose();
    super.dispose();
  }
}
