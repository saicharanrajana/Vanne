import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../../core/domain/feed_filter.dart';
import 'horizontal_edge_fade.dart';

/// Compact quick access to category and resolution filters above a feed.
class FeedFilterStrip extends StatelessWidget {
  const FeedFilterStrip({
    super.key,
    required this.filter,
    required this.onChanged,
    required this.onOpenFilters,
  });

  final FeedFilter filter;
  final ValueChanged<FeedFilter> onChanged;
  final VoidCallback onOpenFilters;

  static const _categories = [
    WallhavenCategory.general,
    WallhavenCategory.anime,
  ];
  @override
  Widget build(BuildContext context) {
    final labels = [
      ..._categories.map((c) => c.name[0].toUpperCase() + c.name.substring(1)),
      for (final tier in FeedMinResolution.values) tier.label,
    ];
    final selected = <int>{
      for (var i = 0; i < _categories.length; i++)
        if (filter.categories.contains(_categories[i])) i,
      for (var i = 0; i < FeedMinResolution.values.length; i++)
        if (filter.minResolution == FeedMinResolution.values[i].wire)
          i + _categories.length,
    };
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 8),
        child: Row(
          children: [
            M3EIconButton(
              tooltip: 'Sort and filter',
              semanticLabel: 'Sort and filter',
              variant: M3EIconButtonVariant.tonal,
              shape: M3EIconButtonShapeVariant.square,
              size: M3EIconButtonSize.sm,
              visualSize: const Size.square(32),
              onPressed: onOpenFilters,
              icon: const Icon(PhosphorIconsBold.slidersHorizontal, size: 20),
            ),
            const SizedBox(height: 32, child: VerticalDivider(width: 1)),
            const SizedBox(width: 8),
            Expanded(
              child: HorizontalEdgeFade(
                fadeExtent: 0.12,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: M3EButtonGroup(
                    multiSelect: true,
                    selectedIndices: selected,
                    onSelectedIndicesChanged: (indices) {
                      final cats = <WallhavenCategory>{};
                      for (var i = 0; i < _categories.length; i++) {
                        if (indices.contains(i)) cats.add(_categories[i]);
                      }
                      // The API requires at least one category.
                      if (cats.isEmpty) cats.add(WallhavenCategory.general);
                      String? resolution;
                      for (var i = 0; i < FeedMinResolution.values.length; i++) {
                        if (indices.contains(i + _categories.length)) {
                          resolution = FeedMinResolution.values[i].wire;
                        }
                      }
                      onChanged(
                        filter.copyWith(
                          categories: cats,
                          minResolution: resolution,
                          clearMinResolution: resolution == null,
                        ),
                      );
                    },
                    size: M3EButtonSize.sm,
                    style: M3EButtonStyle.tonal,
                    spacing: 5,
                    density: M3EButtonGroupDensity.compact,
                    actions: [
                      for (final label in labels)
                        M3EButtonGroupAction(label: Text(label)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
