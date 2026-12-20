import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../../app/theme/app_shapes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/collections/collection_entry.dart';
import '../../../../core/collections/seed_collections.dart';
import '../../../../shared/utils/color_display.dart';
import '../../../../shared/utils/collection_display.dart';
import '../../../../shared/utils/hex_color.dart';
import '../../../../shared/widgets/cover_label.dart';
import '../../../../shared/widgets/smart_network_image.dart';

final class CollectionCard extends StatelessWidget {
  final CollectionEntry entry;
  final VoidCallback onTap;

  /// Menu actions; null when already first/last (disabled entry).
  final VoidCallback? onMoveToStart;
  final VoidCallback? onMoveToEnd;

  /// Drag-feedback copy, without keys or interactive parts.
  final bool preview;

  const CollectionCard({
    super.key,
    required this.entry,
    required this.onTap,
    required this.onMoveToStart,
    required this.onMoveToEnd,
    this.preview = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final colorHex = CollectionDisplay.colorHexFor(entry);
    final color = colorHex == null ? null : parseHexColor(colorHex);
    final coverAsset = entry.coverAsset ?? seedCoverAssets[entry.id];
    final hasCover =
        color == null && (coverAsset != null || entry.coverUrl != null);

    final title = CollectionDisplay.titleFor(entry);
    final subtitle = colorHex == null
        ? null
        : ColorDisplay.normalizedHex(colorHex) ?? entry.displayName;

    final background = color ?? scheme.secondaryContainer;
    // Foreground for the centred hex, chosen for the card colour
    // (contrast-ensured); the name chip keeps its own tonal scheme.
    final foreground = color == null ? null : ColorDisplay.onColorFor(color);
    final palette = coverPaletteFor(entry);
    final tones = color == null
        ? coverLabelScheme(
            context,
            palette.isEmpty ? null : parseHexColor(palette.first),
          )
        : _solidLabelScheme(scheme, color);
    final reorderActions = <CustomSemanticsAction, VoidCallback>{
      const CustomSemanticsAction(label: 'Move to start'): ?onMoveToStart,
      const CustomSemanticsAction(label: 'Move to end'): ?onMoveToEnd,
    };

    final showMenu = !preview && (onMoveToStart != null || onMoveToEnd != null);
    final tile = ClipRRect(
      key: preview ? null : ValueKey('collection-surface-${entry.id}'),
      borderRadius: BorderRadius.circular(AppShapes.largeIncreased),
      child: ColoredBox(
        color: background,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasCover) ...[
              _cover(context, coverAsset: coverAsset),
              coverFade,
            ],
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: preview ? null : onTap,
                child: Align(
                  alignment: AlignmentDirectional.bottomStart,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 8,
                      end: 4,
                      bottom: 2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: ExcludeSemantics(
                            child: CoverLabel(title, scheme: tones),
                          ),
                        ),
                        if (showMenu)
                          SizedBox.square(
                            dimension: 48,
                            child: CollectionReorderMenu(
                              onMoveToStart: onMoveToStart,
                              onMoveToEnd: onMoveToEnd,
                              tones: tones,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Colour cards are flat, so the hex sits directly in the
            // centre with no scrim or plate — in a foreground chosen
            // for this colour. The name stays on its bottom tonal chip;
            // the hex is nudged halfway toward the chip (24dp reserve,
            // 12dp up) — fully above the chip read too high. Horizontally
            // it is likewise shifted 6dp left, toward the chip cluster:
            // at the geometric centre it read as leaning right of it.
            if (color != null)
              IgnorePointer(
                child: ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      bottom: AppSpacing.xl,
                      // Asymmetric insets shift the centre area left 6dp.
                      start: AppSpacing.xl - 6,
                      end: AppSpacing.xl + 6,
                    ),
                    child: Center(
                      child: Text(
                        subtitle ?? entry.displayName,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: foreground,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (preview) return tile;
    return Semantics(
      button: true,
      label: subtitle == null
          ? 'Open $title collection'
          : 'Open $title collection, $subtitle',
      customSemanticsActions: reorderActions.isEmpty ? null : reorderActions,
      child: tile,
    );
  }

  // Contrast the plate with the saved RGB as well as the text with its plate.
  ColorScheme _solidLabelScheme(ColorScheme scheme, Color color) {
    final plate = ColorDisplay.onColorFor(color);
    return scheme.copyWith(
      secondaryContainer: plate,
      onSecondaryContainer: ColorDisplay.onColorFor(plate),
    );
  }

  Widget _cover(BuildContext context, {String? coverAsset}) {
    final scheme = Theme.of(context).colorScheme;
    final key = preview ? null : ValueKey('collection-cover-${entry.id}');
    final asset = coverAsset;
    if (asset != null) {
      return Image.asset(
        asset,
        key: key,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => ColoredBox(color: scheme.secondaryContainer),
      );
    }
    return SmartNetworkImage(
      entry.coverUrl!,
      key: key,
      fit: BoxFit.cover,
      memCacheWidth: 600,
      placeholderColor: scheme.secondaryContainer,
    );
  }
}

/// Corner menu with the non-drag reorder actions.
final class CollectionReorderMenu extends StatelessWidget {
  final VoidCallback? onMoveToStart;
  final VoidCallback? onMoveToEnd;
  final ColorScheme tones;

  const CollectionReorderMenu({
    super.key,
    required this.onMoveToStart,
    required this.onMoveToEnd,
    required this.tones,
  });

  @override
  Widget build(BuildContext context) {
    return M3EMenu.entries(
      position: M3EMenuAnchorPosition.topEnd,
      anchorBuilder: (context, open) => M3EIconButton(
        variant: M3EIconButtonVariant.standard,
        size: M3EIconButtonSize.xs,
        visualSize: const Size.square(30),
        decoration: M3EIconButtonDecoration(
          backgroundColor: WidgetStatePropertyAll(tones.secondaryContainer),
          foregroundColor: WidgetStatePropertyAll(tones.onSecondaryContainer),
        ),
        onPressed: open,
        tooltip: 'Reorder collection',
        semanticLabel: 'Reorder collection',
        icon: const Icon(PhosphorIconsBold.dotsThree),
      ),
      entries: [
        M3EMenuEntry(
          label: 'Move to start',
          leading: const Icon(PhosphorIconsBold.arrowLineUp, size: 18),
          enabled: onMoveToStart != null,
          onPressed: onMoveToStart,
        ),
        M3EMenuEntry(
          label: 'Move to end',
          leading: const Icon(PhosphorIconsBold.arrowLineDown, size: 18),
          enabled: onMoveToEnd != null,
          onPressed: onMoveToEnd,
        ),
      ],
    );
  }
}
