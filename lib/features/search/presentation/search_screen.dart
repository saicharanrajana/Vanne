import 'dart:async';
import 'dart:math' as math;

import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import 'package:auto_route/auto_route.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../../../app/dependencies.dart';
import '../../../app/theme/app_motion.dart';
import '../../../app/router/shell_navigation.dart';
import '../../../core/collections/collection_entry.dart';
import '../../../shared/widgets/app_resume_listener.dart';
import '../../../shared/widgets/app_search_bar_spec.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/feed_filter_strip.dart';
import '../../../shared/widgets/feed_filter_sheet.dart';
import '../../../shared/widgets/horizontal_edge_fade.dart';
import '../../../shared/widgets/wallpaper_grid.dart';
import '../../collections/application/collections_controller.dart';
import '../../favorites/application/favorites_controller.dart';
import '../application/search_controller.dart' as app;
import 'widgets/search_filter_carousels.dart';

const _searchHeroTag = 'search-bar-hero';

/// Gap between the search bar and the keyboard while it is up.
const double _barKeyboardGap = 8;

/// Vertical pieces of the collapsing header, in logical pixels. The carousel
/// rows and headings change size with the text scale, so the sliver's expanded
/// height is computed from these rather than hard-coded per screen state.
abstract final class _HeaderMetrics {
  static const double headingGap = 10;

  /// Gap between the two filter sections.
  static const double sectionGap = 20;
}

/// Dedicated search destination with scrollable filters and a keyboard-anchored
/// search bar.
///
/// The header floats but never snaps: snapping re-expands the whole block
/// whenever a scroll ends in the revealing direction, and force-expands it for
/// `showOnScreen` when the field gains focus.
final class SearchScreen extends StatefulWidget {
  final String? initialQuery;
  final ValueChanged<Wallpaper> onOpenWallpaper;
  final bool autofocus;

  const SearchScreen({
    super.key,
    this.initialQuery,
    required this.onOpenWallpaper,
    this.autofocus = true,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

final class _SearchScreenState extends State<SearchScreen> {
  late final app.SearchController controller = locator<app.SearchController>();
  late final FavoritesController favorites = locator<FavoritesController>();
  late final CollectionsController _collections =
      locator<CollectionsController>();

  late final _textEditing = TextEditingController(
    text: widget.initialQuery ?? '',
  );
  late final _focusNode = FocusNode();
  Timer? _focusTimer;
  late final EffectCleanup _pruneTagEffect;

  @override
  void initState() {
    super.initState();
    // A deleted collection must not keep filtering through an invisible card:
    // both rows only show saved collections, so an applied tag or colour is
    // dropped as soon as its source row is gone.
    _pruneTagEffect = effect(() {
      final savedIds = [
        for (final entry in _collections.entries.value) entry.id,
      ];
      untracked(() => controller.pruneMissingCollections(savedIds));
    });
    _textEditing.addListener(() {
      controller.setQueryText(_textEditing.text);
    });
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      controller.setQueryText(widget.initialQuery!);
    }
    if (!widget.autofocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusTimer = Timer(const Duration(milliseconds: 320), () {
        if (mounted && _focusNode.canRequestFocus) {
          try {
            _focusNode.requestFocus();
          } catch (_) {}
        }
      });
    });
  }

  @override
  void dispose() {
    _pruneTagEffect();
    _focusTimer?.cancel();
    _textEditing.dispose();
    _focusNode.dispose();
    controller.dispose();
    super.dispose();
  }

  /// Collections the tag row can offer.
  ///
  /// Only positively classified tag collections belong here. A colour
  /// collection has no tag term, and a legacy collection with no recorded
  /// origin may hold an arbitrary saved search expression, so neither can
  /// contribute a tag filter. The row hides entirely when nothing qualifies.
  List<CollectionEntry> _tagEntries() => [
    for (final entry in _collections.entries.value)
      if (entry.isTagCollection) entry,
  ];

  /// Collections the colour row can offer, in the user's saved order.
  ///
  /// The mirror of [_tagEntries]: only positively classified colour
  /// collections can contribute a colour filter.
  List<CollectionEntry> _colorEntries() => [
    for (final entry in _collections.entries.value)
      if (entry.isColorCollection) entry,
  ];

  Widget _buildHeader(
    BuildContext context, {
    required List<CollectionEntry> colorEntries,
    required List<CollectionEntry> tagEntries,
    required CollectionEntry? selectedColorCollection,
    required CollectionEntry? selectedTag,
  }) {
    final showTagRow = tagEntries.isNotEmpty;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const SearchFilterHeading('By color'),
            const SizedBox(height: _HeaderMetrics.headingGap),
            HorizontalEdgeFade(
              child: SearchColorCarousel(
                selected: controller.selectedColors.value,
                onToggle: controller.toggleColor,
                entries: colorEntries,
                selectedCollectionId: selectedColorCollection?.id,
                onToggleCollection: controller.toggleColorCollection,
              ),
            ),
            // The whole tag section disappears when no saved collection
            // stands for a tag — there is nothing to filter by.
            if (showTagRow) ...[
              const SizedBox(height: _HeaderMetrics.sectionGap),
              const SearchFilterHeading('By tag'),
              const SizedBox(height: _HeaderMetrics.headingGap),
              HorizontalEdgeFade(
                child: SearchTagCollectionCarousel(
                  entries: tagEntries,
                  selectedId: selectedTag?.id,
                  onToggle: controller.toggleTag,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _openFilters() {
    M3EHaptics.trigger(M3EHapticFeedback.light);
    showFeedFilterSheet(
      context,
      initial: controller.filter.value,
      onApply: (f) => controller.applyFilter(f),
    );
  }

  /// The results feed, or `null` while no input has been committed.
  WallpaperGrid? _resultsGrid() {
    if (!controller.hasCommittedInput.value) return null;
    final state = controller.state.value;
    return WallpaperGrid(
      items: state.items.toList(growable: false),
      // Search commits debounce before fetching. While this list is empty,
      // show the same compact indicator as pagination rather than rendering
      // the no-results state during that gap (or the initial-load skeleton).
      isLoadingFirst: false,
      isLoadingMore: state.loadingMore,
      hasMore: state.hasMore,
      error: state.error,
      paginationError: state.paginationError,
      onRetry: controller.reload,
      onRetryPagination: controller.retryPagination,
      onLoadMore: controller.loadMore,
      favoriteIds: favorites.favoriteIds,
      onToggleFavorite: favorites.toggle,
      heroScope: 'search-',
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      // Loader and no-results placeholder crossfade in place instead of
      // swapping abruptly; both are centred in the same remaining space,
      // so the switch happens around one shared centre.
      emptyState: AnimatedSwitcher(
        duration: AppMotion.transition,
        switchInCurve: AppMotion.arrivalCurve,
        child: state.loadingFirst || controller.isDebouncing
            ? const Center(
                key: ValueKey('search-loading'),
                child: SizedBox.square(
                  dimension: 36,
                  child: M3ELoadingIndicator(
                    size: 60,
                    semanticLabel: 'Searching wallpapers',
                  ),
                ),
              )
            : const EmptyState(
                key: ValueKey('search-empty'),
                title: 'No wallpapers found',
                message: 'Try another search or remove a filter.',
              ),
      ),
      onOpen: widget.onOpenWallpaper,
    );
  }

  /// Pristine state, shown until any input has been committed.
  ///
  /// Centred in the same remaining space as the loading indicator and the
  /// no-results placeholder, so committing a search swaps states around
  /// one shared centre instead of jumping from the top of the area to its
  /// middle. The box is exactly the remaining viewport height at scroll
  /// offset zero (viewport extent minus the header slivers before it),
  /// which is scroll-stable; taller content (keyboard up, short screen)
  /// simply extends the sliver and scrolls with the page.
  Widget _pristineSliver(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) => SliverToBoxAdapter(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight:
                constraints.viewportMainAxisExtent -
                constraints.precedingScrollExtent,
          ),
          child: const EmptyState(
            iconData: PhosphorIconsFill.magnifyingGlass,
            title: 'Search wallpapers',
            message:
                'Type a query, pick a color, or start from a saved '
                'collection.',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The bar takes the shell toolbar's footprint (pill + FAB group on
    // Discover), derived from the live screen width and text scale via
    // the toolbar's own tokens, so the shared-element flight expands
    // from — and shrinks back into — exactly where the toolbar sits.
    // While the keyboard is up the bar rides just above it instead;
    // the two regimes meet continuously as the keyboard animates.
    final groupWidth = ShellNavigationToolbar.groupWidthOf(context);
    final sideInset = math.max(
      0.0,
      (MediaQuery.sizeOf(context).width - groupWidth) / 2,
    );
    final footprintBottom =
        ShellNavigationToolbar.bottomInsetOf(context) +
        ShellNavigationToolbar.screenOffset +
        ShellNavigationToolbar.fabDrop;
    final barBottom = math.max(
      footprintBottom - MediaQuery.viewInsetsOf(context).bottom,
      _barKeyboardGap,
    );

    // Returning after a real backgrounding quietly refreshes a committed
    // search whose results have gone stale; see SearchController.
    return AppResumeListener(
      onResume: () => unawaited(controller.refreshIfStale()),
      child: Scaffold(
        body: SafeArea(
          top: false,
          bottom: false,
          child: Stack(
            fit: StackFit.expand,
            children: [
              SignalBuilder(
                builder: (context) {
                  final selectedColorCollection =
                      controller.selectedColorCollection.value;
                  final selectedTag = controller.selectedTag.value;
                  final colorEntries = _colorEntries();
                  final tagEntries = _tagEntries();
                  final grid = _resultsGrid();

                  // One scroll view for both the pristine screen and the results.
                  // The header — and the two filter rows inside it — therefore stay
                  // the same elements when the first input is committed, so a row
                  // the user scrolled keeps its offset instead of rewinding to its
                  // first card under the finger that just tapped one.
                  return NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      grid?.maybeTriggerLoadMore(notification);
                      return false;
                    },
                    child: CustomScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      slivers: [
                        SliverAppBar(
                          pinned: true,
                          automaticallyImplyLeading: false,
                          toolbarHeight: 56,
                          backgroundColor: Theme.of(context)
                              .scaffoldBackgroundColor,
                          surfaceTintColor: Colors.transparent,
                          elevation: 0,
                          scrolledUnderElevation: 0,
                          leading: Padding(
                            padding: const EdgeInsetsDirectional.only(start: 8),
                            child: AppBackButton(
                              onPressed: () => context.router.root.maybePop(),
                            ),
                          ),
                        ),
                        _buildHeader(
                          context,
                          colorEntries: colorEntries,
                          tagEntries: tagEntries,
                          selectedColorCollection: selectedColorCollection,
                          selectedTag: selectedTag,
                        ),
                        if (grid == null)
                          _pristineSliver(context)
                        else ...[
                          if (controller.state.value.items.isNotEmpty)
                            FeedFilterStrip(
                              filter: controller.filter.value,
                              onChanged: controller.applyFilter,
                              onOpenFilters: _openFilters,
                            ),
                          ...grid.buildSlivers(context),
                        ],
                      ],
                    ),
                  );
                },
              ),
              Positioned(
                left: sideInset,
                right: sideInset,
                bottom: barBottom,
                height: ShellNavigationToolbar.barExtent,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh
                        .withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(
                      ShellNavigationToolbar.barExtent / 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.16),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Hero(
                    tag: _searchHeroTag,
                    flightShuttleBuilder:
                        (context, animation, direction, from, to) {
                          final hero = direction == HeroFlightDirection.push
                              ? to.widget as Hero
                              : from.widget as Hero;
                          return Material(
                            color: Colors.transparent,
                            child: hero.child,
                          );
                        },
                    child: AppSearchBarSpec.buildBar(
                      controller: _textEditing,
                      focusNode: _focusNode,
                      hintText: 'Search wallpapers',
                      glyph: PhosphorIconsBold.magnifyingGlass,
                      tooltip: 'Search',
                      onLeadingPressed: () => controller.submit(),
                      onSubmitted: (_) => controller.submit(),
                      backgroundColor: const WidgetStatePropertyAll(
                        Colors.transparent,
                      ),
                      constraints: const BoxConstraints(
                        minHeight: ShellNavigationToolbar.barExtent,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
