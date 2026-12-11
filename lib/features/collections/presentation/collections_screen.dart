import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import '../../../app/dependencies.dart';
import '../../../app/router/tab_scroll_coordinator.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/collections/collection_entry.dart';
import '../../../shared/utils/collection_display.dart';
import '../../../shared/widgets/bottom_padding.dart';
import '../application/collections_controller.dart';
import 'widgets/collections_grid_sliver.dart';

/// Collections: saved searches. Tap opens; long-press-drag reorders.
/// Curated defaults are permanent (cannot be removed) but can move.
final class CollectionsScreen extends StatelessWidget {
  final ValueChanged<String> onOpenCollection;

  const CollectionsScreen({super.key, required this.onOpenCollection});

  @override
  Widget build(BuildContext context) {
    final controller = locator<CollectionsController>();
    final theme = Theme.of(context);

    return SignalBuilder(
      builder: (context) {
        final entries = controller.entries.value;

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
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.md,
                  AppSpacing.xl,
                  AppSpacing.sm,
                ),
                child: Align(
                  alignment: AlignmentDirectional.bottomStart,
                  child: Text(
                    'Collections',
                    style: theme.textTheme.displaySmall,
                  ),
                ),
              ),
            ),
          ),
        );

        return Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          body: SafeArea(
            bottom: false,
            child: CustomScrollView(
              controller: locator<TabScrollCoordinator>().collections,
              slivers: [
                headerSliver,
                CollectionsGridSliver(
                  entries: entries,
                  controller: controller,
                  onOpenCollection: onOpenCollection,
                ),
                const SliverToBoxAdapter(child: BottomPadding()),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Exact saved colour hex, or null for a query collection.
  static String? colorHexFor(CollectionEntry entry) =>
      CollectionDisplay.colorHexFor(entry);
}
