import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../../../app/dependencies.dart';
import '../../../app/router/shell_filter_action.dart';
import '../../../app/router/tab_scroll_coordinator.dart';
import '../../../shared/widgets/app_search_bar_spec.dart';
import '../../../shared/widgets/feed_filter_strip.dart';
import '../../../shared/widgets/wallpaper_grid.dart';
import '../../favorites/application/favorites_controller.dart';
import '../application/discover_controller.dart';
import 'widgets/discover_filter_sheet.dart';

const _searchHeroTag = 'search-bar-hero';

/// The primary screen: large heading, prominent (tappable) search bar,
/// feed-filter trigger and the infinite staggered wallpaper feed — all as
/// proper slivers. Header lives inside SliverAppBar so floating reveal and
/// Material LookupBoundary are handled by the framework.
final class DiscoverScreen extends StatefulWidget {
  final VoidCallback onOpenSearch;
  final ValueChanged<Wallpaper> onOpenWallpaper;

  const DiscoverScreen({
    super.key,
    required this.onOpenSearch,
    required this.onOpenWallpaper,
  });

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

final class _DiscoverScreenState extends State<DiscoverScreen> {
  late final DiscoverController controller = locator<DiscoverController>();
  late final FavoritesController favorites = locator<FavoritesController>();

  /// The shell binding this screen published its filter action to, if any.
  ValueNotifier<VoidCallback?>? _shellFilterBinding;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final binding = ShellFilterAction.maybeBindingOf(context);
    if (identical(binding, _shellFilterBinding)) return;
    _unbindShellFilter();
    _shellFilterBinding = binding;
    if (binding == null) return;
    // Publishing during build would rebuild the toolbar mid-frame; the action
    // appears on the next one instead.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      binding.value = _keepToolbarFab;
    });
  }

  void _keepToolbarFab() {}

  void _unbindShellFilter() {
    final binding = _shellFilterBinding;
    if (binding != null && binding.value == _keepToolbarFab) {
      binding.value = null;
    }
  }

  @override
  void dispose() {
    _unbindShellFilter();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final headerSliver = SliverAppBar(
      floating: true,
      // Deliberately not snapping. `snap: true` slides the whole 188dp header
      // in as soon as a scroll ends in the revealing direction, so stopping a
      // scroll could drop the header back over the feed. Floating without
      // snapping still reveals it as the user scrolls up, but never expands
      // it on release and never force-expands it for showOnScreen.
      snap: false,
      pinned: false,
      automaticallyImplyLeading: false,
      backgroundColor: theme.scaffoldBackgroundColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 0,
      collapsedHeight: 0,
      // Heading, search bar, and their gaps. The filter trigger used to add a
      // chip row here (8dp gap + 4dp pad + 32dp chip); it now lives in the
      // shell toolbar.
      expandedHeight: 136,
      flexibleSpace: FlexibleSpaceBar(
        background: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Discover', style: theme.textTheme.displaySmall),
                const SizedBox(height: 12),
                Hero(
                  tag: _searchHeroTag,
                  flightShuttleBuilder:
                      (
                        flightContext,
                        animation,
                        direction,
                        fromHeroContext,
                        toHeroContext,
                      ) {
                        final hero = direction == HeroFlightDirection.push
                            ? toHeroContext.widget as Hero
                            : fromHeroContext.widget as Hero;
                        return Material(
                          color: Colors.transparent,
                          child: hero.child,
                        );
                      },
                  placeholderBuilder: (context, size, child) =>
                      SizedBox.fromSize(size: size, child: child),
                  child: AppSearchBarSpec.buildBar(
                    hintText: 'Search wallpapers',
                    glyph: PhosphorIconsBold.magnifyingGlass,
                    tooltip: 'Search',
                    onLeadingPressed: widget.onOpenSearch,
                    readOnly: true,
                    onTap: widget.onOpenSearch,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return SafeArea(
      bottom: false,
      child: SignalBuilder(
        builder: (context) {
          final state = controller.state.value;
          final grid = WallpaperGrid(
            items: state.items.toList(growable: false),
            isLoadingFirst: state.loadingFirst,
            isLoadingMore: state.loadingMore,
            hasMore: state.hasMore,
            error: state.error,
            paginationError: state.paginationError,
            onRetry: controller.reload,
            onRetryPagination: controller.retryPagination,
            onLoadMore: controller.loadMore,
            favoriteIds: favorites.favoriteIds,
            onToggleFavorite: favorites.toggle,
            heroScope: 'discover-',
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            onOpen: widget.onOpenWallpaper,
          );
          return NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              grid.maybeTriggerLoadMore(notification);
              return false;
            },
            child: CustomScrollView(
              controller: locator<TabScrollCoordinator>().discover,
              slivers: [
                headerSliver,
                FeedFilterStrip(
                  filter: controller.filter.value,
                  onChanged: controller.applyFilter,
                  onOpenFilters: () =>
                      showDiscoverFilterSheet(context, controller: controller),
                ),
                ...grid.buildSlivers(context),
              ],
            ),
          );
        },
      ),
    );
  }
}
