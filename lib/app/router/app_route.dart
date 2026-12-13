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

/// The single application router. Tabs nest under [MainShellPage] to keep
/// each tab's widget and scroll state.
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
    // Shared Hero with Discover: use the non-predictive transition.
    CustomRoute(
      page: SearchRoute.page,
      path: '/search',
      transitionsBuilder: heroCompatibleTransitionBuilder,
    ),
    AutoRoute(
      page: CollectionExploreRoute.page,
      path: '/collections/:collectionId',
    ),
    // Normal transition only, so Hero participates in edge-back too.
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

/// Modal routes need typed runtime arguments, so never restore them from a URI.
Future<Uri> appDeepLinkTransformer(Uri uri) async {
  if (uri.pathSegments.firstOrNull == '_modal') return Uri(path: '/');
  return uri;
}

/// Builds M3E dialogs as routes on the root navigator.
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

/// Builds the spring sheet as a root route.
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

const _discoverTabIndex = 0;

@RoutePage()
final class MainShellPage extends StatefulWidget {
  const MainShellPage({super.key});

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

final class _MainShellPageState extends State<MainShellPage> {
  // Published by the active page while mounted; null elsewhere.
  final ValueNotifier<VoidCallback?> _filterAction = ValueNotifier(null);

  @override
  void dispose() {
    _filterAction.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Builder gives every destination's navigator to the tab transition.
    return AutoTabsRouter.builder(
      // No homeIndex: it would consume system back before PopScope can.
      routes: const [
        DiscoverTabRoute(),
        CollectionsTabRoute(),
        FavoritesTabRoute(),
        SettingsTabRoute(),
      ],
      builder: (context, children, tabsRouter) {
        return PopScope<void>(
          // Root page: consume back unless already on Discover.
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
                // The shell must not resize for the keyboard: pushed
                // screens own their keyboard layout, and a resized body
                // would float the bottom-anchored toolbar up over the
                // keyboard while it dismisses (visible mid-pop).
                resizeToAvoidBottomInset: false,
                // Transparent bottom bar only reserves space above the floating bar.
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
    // Guard against the double-tap stacking duplicate search pages.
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
  bool _popRequested = false;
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
    if (_popRequested) return;
    _popRequested = true;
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
        onColorTap: (colorHex) {
          final normalized = colorHex.startsWith('#')
              ? colorHex.toUpperCase()
              : '#${colorHex.toUpperCase()}';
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
