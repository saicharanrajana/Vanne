import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../../../app/dependencies.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/collections/collection_entry.dart';
import '../../../core/collections/collection_identity.dart';
import '../../../core/wallpaper/wallpaper_repository.dart';
import '../../../shared/utils/color_display.dart';
import '../../../shared/utils/display_title.dart';
import '../../../shared/widgets/app_snack.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/collection_membership_button.dart';
import '../../../shared/widgets/feed_filter_fab.dart';
import '../../../shared/widgets/feed_filter_sheet.dart';
import '../../../shared/widgets/wallpaper_grid.dart';
import '../../favorites/application/favorites_controller.dart';
import '../application/filtered_wallpapers_controller.dart';
import '../../collections/application/collections_controller.dart';

/// Wallpapers for a tapped tag or colour. App-bar toggle saves/removes
/// this search as a collection; curated defaults show no toggle.
final class FilteredWallpapersScreen extends StatefulWidget {
  final String title;
  final String query;
  final List<String> colorHexes;
  final ValueChanged<Wallpaper> onOpenWallpaper;
  final VoidCallback onBack;

  const FilteredWallpapersScreen({
    super.key,
    required this.title,
    required this.query,
    this.colorHexes = const [],
    required this.onOpenWallpaper,
    required this.onBack,
  });

  @override
  State<FilteredWallpapersScreen> createState() =>
      _FilteredWallpapersScreenState();
}

final class _FilteredWallpapersScreenState
    extends State<FilteredWallpapersScreen> {
  late final FilteredWallpapersController _controller =
      FilteredWallpapersController(
        title: widget.title,
        query: widget.query,
        colorHexes: widget.colorHexes,
        repository: locator<WallpaperRepository>(),
      );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Guards the collection toggle against double taps.
  bool _collectionBusy = false;

  /// Id this page created; a later filter change must not lose the toggle.
  String? _sessionSavedCollectionId;

  String get _heroScope {
    if (widget.colorHexes.isNotEmpty) {
      return 'color-${widget.colorHexes.first}-';
    }
    return 'tag-${widget.query}-';
  }

  String get _displayTitle => formatDisplayTitle(widget.title);

  /// Collection this search is saved as. Matches the exact search, except
  /// for the id this page created (its filter may change after saving).
  CollectionEntry? _savedCollection(CollectionsController collections) {
    final sessionId = _sessionSavedCollectionId;
    if (sessionId != null) {
      final sessionEntry = collections.entryById(sessionId);
      if (sessionEntry != null) return sessionEntry;
      _sessionSavedCollectionId = null;
    }

    return collections.findByDefinition(
      CollectionSearchDefinition(
        query: widget.query,
        colors: widget.colorHexes,
        filter: _controller.filter.value,
      ),
    );
  }

  /// First fetched wallpaper (the collection cover), or null.
  Wallpaper? get _coverWallpaper {
    final items = _controller.state.value.items;
    return items.isEmpty ? null : items.first;
  }

  String? get _coverUrl {
    final thumbnails = _coverWallpaper?.thumbnails;
    return thumbnails?.large ?? thumbnails?.original ?? thumbnails?.small;
  }

  /// Display name made unique; a name clash alone does not mean this
  /// search is already saved.
  String _uniqueCollectionName(CollectionsController collections) {
    final used = {
      for (final entry in collections.entries.value)
        entry.name.trim().toLowerCase(),
    };
    if (!used.contains(_displayTitle.toLowerCase())) return _displayTitle;
    for (var suffix = 2; ; suffix++) {
      final candidate = '$_displayTitle ($suffix)';
      if (!used.contains(candidate.toLowerCase())) return candidate;
    }
  }

  /// Cover palette, from the same wallpaper that supplied the cover.
  List<String> get _coverColors =>
      ColorDisplay.normalizedPalette(_coverWallpaper?.colors ?? const []);

  /// Adds this search to Collections, or removes its collection.
  Future<void> _toggleCollection() async {
    if (_collectionBusy) return;
    final collections = locator<CollectionsController>();
    final saved = _savedCollection(collections);
    setState(() => _collectionBusy = true);
    try {
      if (saved != null) {
        final removed = await collections.remove(saved.id);
        if (!mounted) return;
        if (removed) {
          AppToast.show('Removed from Collections');
        } else {
          AppSnack.show(
            context,
            'Could not remove the collection',
            type: AppSnackType.error,
          );
        }
        return;
      }
      final name = _uniqueCollectionName(collections);
      final error = await collections.create(
        name: name,
        query: widget.query,
        colors: widget.colorHexes,
        filter: _controller.filter.value,
        coverUrl: _coverUrl,
        coverColors: _coverColors,
        // Record origin here, where the source grid is known.
        origin: widget.colorHexes.isNotEmpty
            ? CollectionOrigin.color
            : CollectionOrigin.tag,
      );
      if (!mounted) return;
      if (error != null) {
        AppSnack.show(context, error, type: AppSnackType.error);
      } else {
        _sessionSavedCollectionId = collections
            .findByDefinition(
              CollectionSearchDefinition(
                query: widget.query,
                colors: widget.colorHexes,
                filter: _controller.filter.value,
              ),
            )
            ?.id;
        AppToast.show('Added to Collections');
      }
    } finally {
      if (mounted) {
        setState(() => _collectionBusy = false);
      } else {
        _collectionBusy = false;
      }
    }
  }

  /// Opens the sort/filter sheet (FAB trigger, so the grid keeps full width).
  void _openFilters() {
    M3EHaptics.trigger(M3EHapticFeedback.light);
    showFeedFilterSheet(
      context,
      initial: _controller.filter.value,
      onApply: (filter) => _controller.applyFilter(filter),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final collectionsController = locator<CollectionsController>();
    final favorites = locator<FavoritesController>();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      floatingActionButton: FeedFilterFab(
        triggerKey: const ValueKey('feed-filter-trigger-filtered'),
        onPressed: _openFilters,
      ),
      body: SignalBuilder(
        builder: (context) {
          final state = _controller.state.value;
          final grid = WallpaperGrid(
            items: state.items.toList(growable: false),
            isLoadingFirst: state.loadingFirst,
            isLoadingMore: state.loadingMore,
            hasMore: state.hasMore,
            error: state.error,
            paginationError: state.paginationError,
            heroScope: _heroScope,
            // Room for the floating filter trigger at the end of the list.
            padding: const EdgeInsets.fromLTRB(
              16,
              8,
              16,
              24 + FeedFilterFab.scrollClearance,
            ),
            onRetry: _controller.reload,
            onRetryPagination: _controller.retryPagination,
            onLoadMore: _controller.loadMore,
            favoriteIds: favorites.favoriteIds,
            onToggleFavorite: favorites.toggle,
            emptyState: EmptyState(
              title: 'Nothing here yet',
              message: 'No wallpapers matched $_displayTitle.',
            ),
            onOpen: widget.onOpenWallpaper,
          );

          return NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              grid.maybeTriggerLoadMore(notification);
              return false;
            },
            child: CustomScrollView(
              slivers: [
                SliverAppBar(
                  floating: true,
                  snap: true,
                  pinned: false,
                  backgroundColor: theme.scaffoldBackgroundColor,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  toolbarHeight: 56,
                  leadingWidth: AppBackButton.leadingWidth,
                  titleSpacing: AppBackButton.titleSpacing,
                  centerTitle: false,
                  leading: LeadingBackButton(onPressed: widget.onBack),
                  title: Text(_displayTitle),
                  actions: [
                    Padding(
                      // Match the visible 40 dp back-button surface's inset.
                      padding: const EdgeInsetsDirectional.only(
                        end: AppSpacing.xl,
                      ),
                      child: SignalBuilder(
                        builder: (context) {
                          final saved = _savedCollection(collectionsController);
                          // Curated: no toggle at all, not a disabled one.
                          if (saved != null &&
                              collectionsController.isCuratedDefault(
                                saved.id,
                              )) {
                            return const SizedBox.shrink();
                          }
                          return CollectionMembershipButton(
                            added: saved != null,
                            pending: _collectionBusy,
                            subject: _displayTitle,
                            onPressed: _collectionBusy
                                ? null
                                : _toggleCollection,
                          );
                        },
                      ),
                    ),
                  ],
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
