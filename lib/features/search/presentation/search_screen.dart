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

/// Gap between search bar and keyboard.
const double _barKeyboardGap = 8;

/// Header pieces, in logical pixels. Expanded height is computed from
/// these, since rows change size with text scale.
abstract final class _HeaderMetrics {
  static const double headingGap = 10;

  /// Gap between filter sections.
  static const double sectionGap = 20;
}

/// Search with scrollable filters and a keyboard-anchored bar.
/// Header floats but never snaps (snap would re-expand it on scroll end).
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
    // Drop an applied collection as soon as its row is deleted.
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

  /// Tag collections for the tag row. Only positively classified tag
  /// collections qualify; the row hides when none do.
  List<CollectionEntry> _tagEntries() => [
    for (final entry in _collections.entries.value)
      if (entry.isTagCollection) entry,
  ];

  /// Colour collections for the colour row, in saved order.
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
            // Hide the tag section when nothing qualifies.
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
      onApply: (filter) => controller.applyFilter(filter),
    );
  }

  /// Results feed, or null while no input has been committed.
  WallpaperGrid? _resultsGrid() {
    if (!controller.hasCommittedInput.value) return null;
    final state = controller.state.value;
    return WallpaperGrid(
      items: state.items.toList(growable: false),
      // Debounce gap: compact indicator, not the no-results state.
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
      // Loader and empty placeholder crossfade around one shared centre.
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

  /// Pristine state, centred like the loader/empty states so committing
  /// swaps around one centre. Sized to the space above the closed
  /// search bar; keyboard insets never enter it, so the centre is
  /// fixed while the keyboard is up (it just covers the lower screen).
  Widget _pristineSliver(BuildContext context) {
    final barFootprint =
        ShellNavigationToolbar.bottomInsetOf(context) +
        ShellNavigationToolbar.screenOffset +
        ShellNavigationToolbar.fabDrop +
        ShellNavigationToolbar.barExtent;
    return SliverLayoutBuilder(
      builder: (context, constraints) => SliverToBoxAdapter(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(
              0.0,
              constraints.viewportMainAxisExtent -
                  constraints.precedingScrollExtent -
                  barFootprint,
            ),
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
    // Bar mirrors the shell toolbar footprint so the hero flight expands
    // from exactly there; above the keyboard while it is up.
    final groupWidth = ShellNavigationToolbar.groupWidthOf(context);
    final sideInset = math.max(
      0.0,
      (MediaQuery.sizeOf(context).width - groupWidth) / 2,
    );
    final footprintBottom =
        ShellNavigationToolbar.bottomInsetOf(context) +
        ShellNavigationToolbar.screenOffset +
        ShellNavigationToolbar.fabDrop;
    // Body does not resize for the keyboard (below), so the bar's
    // screen-bottom offset is the higher of its dock footprint and
    // sitting just above the keyboard.
    final barBottom = math.max(
      footprintBottom,
      MediaQuery.viewInsetsOf(context).bottom + _barKeyboardGap,
    );

    // On resume, quietly refresh a stale committed search.
    return AppResumeListener(
      onResume: () => unawaited(controller.refreshIfStale()),
      // The bar tracks the keyboard itself; resizing the body would
      // shift every centred state behind it.
      child: Scaffold(
        resizeToAvoidBottomInset: false,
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

                  // One scroll view for pristine and results, so filter
                  // rows keep their scroll offset when input is committed.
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
                          leadingWidth: AppBackButton.leadingWidth,
                          titleSpacing: AppBackButton.titleSpacing,
                          centerTitle: false,
                          leading: LeadingBackButton(
                            onPressed: () => context.router.root.maybePop(),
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
