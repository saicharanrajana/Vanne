import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:collection/collection.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../dependencies.dart';
import '../../features/collections/presentation/collection_explore_screen.dart';
import '../../features/collections/presentation/collections_screen.dart';
import '../../features/discover/presentation/discover_screen.dart';
import '../../features/favorites/presentation/favorites_screen.dart';
import '../../features/filtered/presentation/filtered_wallpapers_screen.dart';
import '../../features/search/presentation/search_screen.dart';
import '../../features/settings/presentation/api_key_screen.dart';
import '../../features/settings/presentation/blocked_tags_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/wallpaper_detail/application/wallpaper_detail_controller.dart';
import '../../features/wallpaper_detail/presentation/wallpaper_detail_screen.dart';
import '../../features/wallpaper_detail/presentation/widgets/set_wallpaper_sheet.dart';
import '../../core/domain/feed_filter.dart';
import '../../shared/widgets/bottom_padding.dart';
import '../../shared/widgets/feed_filter_sheet.dart';
import '../../shared/widgets/spring_sheet.dart';
import '../../shared/widgets/wallpaper_hero_return.dart';
import 'shell_filter_action.dart';
import 'shell_navigation.dart';
import 'tab_scroll_coordinator.dart';

part 'app_route.gr.dart';

/// The single application router.
///
/// Full-screen destinations and application-owned overlays are all entries in
/// this root stack. The tab router is nested under [MainShellPage] only to
/// preserve each destination's widget and scroll state.
@AutoRouterConfig(replaceInRouteName: 'Page|Screen,Route')
final class AppRouter extends RootStackRouter {
  @override
  RouteType get defaultRouteType =>
      const RouteType.material(enablePredictiveBackGesture: true);

  @override
  List<AutoRoute> get routes => [
    AutoRoute(
      page: MainShellRoute.page,
      path: '/',
      initial: true,
      children: [
        AutoRoute(page: DiscoverTabRoute.page, path: '', initial: true),
        AutoRoute(page: CollectionsTabRoute.page, path: 'collections'),
        AutoRoute(page: FavoritesTabRoute.page, path: 'favorites'),
        AutoRoute(page: SettingsTabRoute.page, path: 'settings'),
      ],
    ),
    // The search bar is a shared Hero with Discover, so use the same
    // non-predictive transition as wallpaper detail for reverse edge pops.
    CustomRoute(
      page: SearchRoute.page,
      path: '/search',
      transitionsBuilder: heroCompatibleTransitionBuilder,
    ),
    AutoRoute(
      page: CollectionExploreRoute.page,
      path: '/collections/:collectionId',
    ),
    // Flutter's predictive-back page transition does not participate in the
    // Hero flight. Use the normal Material transition here so both the
    // toolbar button and an edge-back commit share the reverse Hero animation.
    CustomRoute(
      page: WallpaperDetailRoute.page,
      path: '/wallpaper/:wallpaperId',
      transitionsBuilder: heroCompatibleTransitionBuilder,
    ),
    AutoRoute(page: FilteredWallpapersRoute.page, path: '/filtered'),
    AutoRoute(page: ApiKeySettingsRoute.page, path: '/settings/api-key'),
    AutoRoute(page: BlockedTagsRoute.page, path: '/settings/blocked-tags'),
    CustomRoute(
      page: RemoveApiKeyDialogRoute.page,
      path: '/_modal/remove-api-key',
      opaque: false,
      barrierDismissible: true,
      customRouteBuilder: m3eDialogRouteBuilder,
    ),
    CustomRoute(
      page: SetWallpaperDialogRoute.page,
      path: '/_modal/set-wallpaper',
      opaque: false,
      barrierDismissible: true,
      customRouteBuilder: m3eDialogRouteBuilder,
    ),
    CustomRoute(
      page: FeedFilterSheetRoute.page,
      path: '/_modal/feed-filter',
      opaque: false,
      barrierDismissible: true,
      customRouteBuilder: springSheetRouteBuilder,
    ),
  ];
}

Widget heroCompatibleTransitionBuilder(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  final route = ModalRoute.of(context);
  if (route is! PageRoute<dynamic>) return child;

  return const FadeForwardsPageTransitionsBuilder().buildTransitions(
    route,
    context,
    animation,
    secondaryAnimation,
    child,
  );
}

/// Modal routes carry live widget state and must never be restored from an
/// external URI without their typed runtime arguments.
Future<Uri> appDeepLinkTransformer(Uri uri) async {
  if (uri.pathSegments.firstOrNull == '_modal') return Uri(path: '/');
  return uri;
}

/// Builds M3E dialogs as page-backed routes on the root navigator.
Route<T> m3eDialogRouteBuilder<T>(
  BuildContext context,
  Widget child,
  AutoRoutePage<T> page,
) {
  final theme = M3EThemeScope.resolveOf(context) ?? M3ETheme.of(context);
  final dialogTheme = theme.dialogTheme;

  return DialogRoute<T>(
    context: context,
    settings: page,
    barrierDismissible: true,
    barrierLabel: 'Dismiss',
    barrierColor: dialogTheme.scrimColor(theme.colorScheme),
    builder: (context) => M3EScrimSystemUi.wrap(
      M3EComponentTheme(
        builder: (context) =>
            M3EDialogInset(padding: dialogTheme.screenMargin, child: child),
      ),
    ),
  );
}

/// Builds the app's spring sheet as a page-backed root route.
Route<T> springSheetRouteBuilder<T>(
  BuildContext context,
  Widget child,
  AutoRoutePage<T> page,
) {
  return SpringSheetRoute<T>(
    capturedTheme: Theme.of(context),
    builder: (_) => child,
    settings: page,
  );
}

/// Destinations in [MainShellPage]'s tab router. The shell's back policy and
/// the route list must agree on these positions.
const _discoverTabIndex = 0;

@RoutePage()
final class MainShellPage extends StatefulWidget {
  const MainShellPage({super.key});

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

final class _MainShellPageState extends State<MainShellPage> {
  /// The active page's "open filters" action.
  ///
  /// Discover owns its feed controller, and the toolbar that hosts the action
  /// is its ancestor, so the page publishes the callback here for as long as
  /// it is mounted. Other destinations never publish one, so the action is
  /// absent there instead of being disabled.
  final ValueNotifier<VoidCallback?> _filterAction = ValueNotifier(null);

  @override
  void dispose() {
    _filterAction.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // `AutoTabsRouter.builder` hands over every destination's navigator, which
    // is what the shared-axis transition needs: only the pair the user moved
    // between is laid out and animated, and every other destination keeps its
    // widgets (feeds, filters, scroll offsets) alive but offstage.
    return AutoTabsRouter.builder(
      // No `homeIndex`: a tab router that owns a home index consumes system
      // back itself (`TabsRouter.maybePop` jumps straight to its home tab)
      // before the shell's PopScope can see it. Leaving back to bubble keeps
      // the whole policy — switch to Discover — in this one place.
      routes: const [
        DiscoverTabRoute(),
        CollectionsTabRoute(),
        FavoritesTabRoute(),
        SettingsTabRoute(),
      ],
      builder: (context, children, tabsRouter) {
        return PopScope<void>(
          // The shell is the root page, so the nested tabs router must consume
          // back before the system is allowed to leave the app.
          canPop: tabsRouter.activeIndex == _discoverTabIndex,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || tabsRouter.activeIndex == _discoverTabIndex) {
              return;
            }
            tabsRouter.setActiveIndex(_discoverTabIndex);
          },
          child: ShellFilterAction(
            binding: _filterAction,
            child: BottomPaddingScope(
              bottomInset: ShellNavigationToolbar.scrollClearance,
              child: Scaffold(
                // The body runs under the floating bar; the transparent bottom
                // sheet only tells the Scaffold where the bar is, so a floating
                // snackbar is placed above it instead of covering it.
                extendBody: true,
                bottomNavigationBar: const SizedBox(
                  height: ShellNavigationToolbar.scrollClearance,
                ),
                body: Stack(
                  fit: StackFit.expand,
                  children: [
                    ShellTabTransition(
                      activeIndex: tabsRouter.activeIndex,
                      children: children,
                    ),
                    PositionedDirectional(
                      start: 0,
                      end: 0,
                      bottom: 0,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        heightFactor: 1,
                        child: ShellNavigationToolbar(
                          activeIndex: tabsRouter.activeIndex,
                          filterAction: _filterAction,
                          onDestinationSelected: (index) {
                            M3EHaptics.trigger(M3EHapticFeedback.light);
                            if (index == tabsRouter.activeIndex) {
                              locator<TabScrollCoordinator>().scrollToTop(
                                index,
                              );
                              return;
                            }
                            tabsRouter.setActiveIndex(index);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

@RoutePage()
final class DiscoverTabPage extends StatelessWidget {
  const DiscoverTabPage({super.key});

  @override
  Widget build(BuildContext context) {
    // The M3E search bar can report a tap twice (upstream double onTap), so
    // guard against stacking duplicate search pages.
    void openSearch() {
      if (context.router.root.stack.any(
        (route) => route.name == SearchRoute.name,
      )) {
        return;
      }
      context.router.root.push(SearchRoute());
    }

    return DiscoverScreen(
      onOpenSearch: openSearch,
      onOpenWallpaper: (wallpaper) => context.router.root.push(
        WallpaperDetailRoute(
          wallpaperId: wallpaper.id,
          initial: wallpaper,
          heroScope: 'discover-',
        ),
      ),
    );
  }
}

@RoutePage()
final class CollectionsTabPage extends StatelessWidget {
  const CollectionsTabPage({super.key});

  @override
  Widget build(BuildContext context) {
    return CollectionsScreen(
      onOpenCollection: (id) =>
          context.router.root.push(CollectionExploreRoute(collectionId: id)),
    );
  }
}

@RoutePage()
final class FavoritesTabPage extends StatelessWidget {
  const FavoritesTabPage({super.key});

  @override
  Widget build(BuildContext context) {
    return FavoritesScreen(
      onOpenWallpaper: (wallpaper) => context.router.root.push(
        WallpaperDetailRoute(
          wallpaperId: wallpaper.id,
          initial: wallpaper,
          heroScope: 'favorites-',
        ),
      ),
    );
  }
}

@RoutePage()
final class SettingsTabPage extends StatelessWidget {
  const SettingsTabPage({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingsScreen(
      onOpenApiKey: () => context.router.root.push(const ApiKeySettingsRoute()),
      onOpenBlockedTags: () =>
          context.router.root.push(const BlockedTagsRoute()),
    );
  }
}

@RoutePage()
final class SearchPage extends StatelessWidget {
  const SearchPage({@QueryParam('q') this.query, super.key});

  final String? query;

  @override
  Widget build(BuildContext context) {
    return SearchScreen(
      initialQuery: query,
      onOpenWallpaper: (wallpaper) => context.router.root.push(
        WallpaperDetailRoute(
          wallpaperId: wallpaper.id,
          initial: wallpaper,
          heroScope: 'search-',
        ),
      ),
    );
  }
}

@RoutePage()
final class CollectionExplorePage extends StatelessWidget {
  const CollectionExplorePage({
    @PathParam('collectionId') required this.collectionId,
    super.key,
  });

  final String collectionId;

  @override
  Widget build(BuildContext context) {
    return CollectionExploreScreen(
      collectionId: collectionId,
      onOpenWallpaper: (wallpaper) => context.router.root.push(
        WallpaperDetailRoute(
          wallpaperId: wallpaper.id,
          initial: wallpaper,
          heroScope: 'collection-$collectionId-',
        ),
      ),
    );
  }
}

@RoutePage()
final class WallpaperDetailPage extends StatefulWidget {
  const WallpaperDetailPage({
    @PathParam('wallpaperId') required this.wallpaperId,
    this.initial,
    this.heroScope = '',
    super.key,
  });

  final String wallpaperId;
  final Wallpaper? initial;
  final String heroScope;

  @override
  State<WallpaperDetailPage> createState() => _WallpaperDetailPageState();
}

final class _WallpaperDetailPageState extends State<WallpaperDetailPage> {
  late final WallpaperDetailController _controller;
  bool _returnRequested = false;
  bool _canPopAfterPreparation = false;

  @override
  void initState() {
    super.initState();
    _controller = locator<WallpaperDetailController>(
      param1: widget.wallpaperId,
      param2: widget.initial,
    );
  }

  @override
  void dispose() {
    WallpaperHeroReturn.forget(_heroTag);
    _controller.dispose();
    super.dispose();
  }

  String get _heroTag => 'wallpaper-${widget.heroScope}${widget.wallpaperId}';

  Future<void> _requestPop() async {
    if (_returnRequested) return;
    _returnRequested = true;
    await WallpaperHeroReturn.prepare(_heroTag);
    if (!mounted) return;
    setState(() => _canPopAfterPreparation = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: _canPopAfterPreparation,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_requestPop());
      },
      child: WallpaperDetailScreen(
        controller: _controller,
        onBack: () => unawaited(_requestPop()),
        heroScope: widget.heroScope,
        onColorTap: (hex) {
          final normalized = hex.startsWith('#')
              ? hex.toUpperCase()
              : '#${hex.toUpperCase()}';
          context.router.root.push(
            FilteredWallpapersRoute(title: normalized, colors: normalized),
          );
        },
        onTagTap: (tag) {
          context.router.root.push(
            FilteredWallpapersRoute(title: tag, query: tag),
          );
        },
      ),
    );
  }
}

@RoutePage()
final class FilteredWallpapersPage extends StatelessWidget {
  const FilteredWallpapersPage({
    @QueryParam('title') this.title = '',
    @QueryParam('q') this.query = '',
    @QueryParam('colors') this.colors = '',
    super.key,
  });

  final String title;
  final String query;
  final String colors;

  List<String> get colorHexes => colors
      .split(',')
      .where((color) => color.isNotEmpty)
      .toList(growable: false);

  String get heroScope =>
      colorHexes.isNotEmpty ? 'color-${colorHexes.first}-' : 'tag-$query-';

  @override
  Widget build(BuildContext context) {
    return FilteredWallpapersScreen(
      title: title,
      query: query,
      colorHexes: colorHexes,
      onBack: () => context.router.root.pop(),
      onOpenWallpaper: (wallpaper) => context.router.root.push(
        WallpaperDetailRoute(
          wallpaperId: wallpaper.id,
          initial: wallpaper,
          heroScope: heroScope,
        ),
      ),
    );
  }
}

@RoutePage()
final class ApiKeySettingsPage extends StatelessWidget {
  const ApiKeySettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ApiKeyScreen(onBack: () => context.router.root.pop());
  }
}

@RoutePage()
final class BlockedTagsPage extends StatelessWidget {
  const BlockedTagsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlockedTagsScreen(onBack: () => context.router.root.pop());
  }
}

@RoutePage()
final class RemoveApiKeyDialogPage extends StatelessWidget {
  const RemoveApiKeyDialogPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return M3EDialog(
      title: 'Remove API key?',
      content: const Text(
        'NSFW access will be disabled until another key is configured.',
      ),
      actions: [
        M3EButton.text(
          onPressed: () => context.router.root.pop(false),
          child: const Text('Cancel'),
        ),
        M3EButton.filled(
          decoration: M3EButtonDecoration(
            backgroundColor: WidgetStatePropertyAll(scheme.error),
            foregroundColor: WidgetStatePropertyAll(scheme.onError),
          ),
          onPressed: () => context.router.root.pop(true),
          child: const Text('Remove'),
        ),
      ],
    );
  }
}

@RoutePage()
final class SetWallpaperDialogPage extends StatelessWidget {
  const SetWallpaperDialogPage({required this.controller, super.key});

  final WallpaperDetailController controller;

  @override
  Widget build(BuildContext context) {
    return SetWallpaperTheme(
      controller: controller,
      child: SetWallpaperDialog(controller: controller),
    );
  }
}

@RoutePage()
final class FeedFilterSheetPage extends StatelessWidget {
  const FeedFilterSheetPage({required this.initial, super.key});

  final FeedFilter initial;

  @override
  Widget build(BuildContext context) {
    return FeedFilterSheetContent(initial: initial);
  }
}
