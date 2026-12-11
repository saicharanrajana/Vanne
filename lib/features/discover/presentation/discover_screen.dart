import 'dart:async';

import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../../../app/dependencies.dart';
import '../../../app/router/shell_filter_action.dart';
import '../../../app/router/tab_scroll_coordinator.dart';
import '../../../shared/widgets/app_resume_listener.dart';
import '../../../shared/widgets/feed_filter_strip.dart';
import '../../../shared/widgets/wallpaper_grid.dart';
import '../../favorites/application/favorites_controller.dart';
import '../application/discover_controller.dart';
import 'widgets/discover_filter_sheet.dart';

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
      binding.value = widget.onOpenSearch;
    });
  }

  void _unbindShellFilter() {
    final binding = _shellFilterBinding;
    if (binding != null && binding.value == widget.onOpenSearch) {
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
      // Leave only the Discover heading in the floating header; Search opens
      // from the toolbar FAB.
      expandedHeight: 80,
      flexibleSpace: FlexibleSpaceBar(
        background: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [Text('Discover', style: theme.textTheme.displaySmall)],
            ),
          ),
        ),
      ),
    );

    // Returning after a real backgrounding quietly prepends fresh items
    // when the loaded feed has gone stale; see FeedController.refreshIfStale.
    return AppResumeListener(
      onResume: () => unawaited(controller.refreshIfStale()),
      child: SafeArea(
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
              // Pull-to-refresh prepends fresh items quietly (no skeleton,
              // no scroll reset); Duration.zero forces the fetch.
              child: M3ERefreshIndicator.contained(
                onRefresh: () =>
                    controller.refreshIfStale(maxAge: Duration.zero),
                child: CustomScrollView(
                  controller: locator<TabScrollCoordinator>().discover,
                  slivers: [
                    headerSliver,
                    FeedFilterStrip(
                      filter: controller.filter.value,
                      onChanged: controller.applyFilter,
                      onOpenFilters: () => showDiscoverFilterSheet(
                        context,
                        controller: controller,
                      ),
                    ),
                    ...grid.buildSlivers(context),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
