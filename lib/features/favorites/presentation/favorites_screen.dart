import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../../../app/dependencies.dart';
import '../../../app/router/tab_scroll_coordinator.dart';
import '../../../shared/widgets/wallpaper_grid.dart';
import '../../../shared/widgets/bottom_padding.dart';
import '../application/favorites_controller.dart';

/// Persisted favorites in the shared grid. Finite feed: no load-more.
final class FavoritesScreen extends StatelessWidget {
  final ValueChanged<Wallpaper> onOpenWallpaper;

  const FavoritesScreen({super.key, required this.onOpenWallpaper});

  @override
  Widget build(BuildContext context) {
    final controller = locator<FavoritesController>();
    final theme = Theme.of(context);

    final headerSliver = SliverAppBar(
      floating: true,
      snap: true,
      pinned: false,
      automaticallyImplyLeading: false,
      backgroundColor: theme.scaffoldBackgroundColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 0,
      collapsedHeight: 0,
      expandedHeight: 80,
      flexibleSpace: FlexibleSpaceBar(
        background: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Align(
              alignment: AlignmentDirectional.bottomStart,
              child: Text('Favorites', style: theme.textTheme.displaySmall),
            ),
          ),
        ),
      ),
    );

    return SafeArea(
      bottom: false,
      child: SignalBuilder(
        builder: (context) {
          // Finite feed: no load-more wiring.
          final grid = WallpaperGrid(
            items: controller.wallpapers.value,
            hasMore: false,
            // Finite local list: no end-of-feed marker.
            showEndOfFeed: false,
            favoriteIds: controller.favoriteIds,
            onToggleFavorite: controller.toggle,
            heroScope: 'favorites-',
            emptyState: Padding(
              padding: EdgeInsets.only(bottom: BottomPadding.of(context)),
              child: const EmptyState(
                iconData: PhosphorIconsFill.heart,
                title: 'No favorites yet',
                message: 'Save wallpapers you love and they’ll appear here.',
              ),
            ),
            onOpen: onOpenWallpaper,
          );
          return CustomScrollView(
            controller: locator<TabScrollCoordinator>().favorites,
            slivers: [headerSliver, ...grid.buildSlivers(context)],
          );
        },
      ),
    );
  }
}
