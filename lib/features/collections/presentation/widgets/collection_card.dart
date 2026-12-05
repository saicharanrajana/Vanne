import 'dart:math' as math;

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
import '../../../../shared/widgets/image_overlay_control.dart';
import '../../../../shared/widgets/smart_network_image.dart';

final class CollectionCard extends StatelessWidget {
  final CollectionEntry entry;
  final VoidCallback onTap;

  /// Reordering actions offered through the card's menu. `null` disables the
  /// entry (already first/last), which keeps the affordance discoverable
  /// without letting it promise a no-op.
  final VoidCallback? onMoveToStart;
  final VoidCallback? onMoveToEnd;

  /// Rendered as drag feedback: the same artwork and title, without the
  /// interactive parts or any keys, because the real card is still mounted.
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

    // Color cards keep the saved RGB as the background and pick a foreground
    // that is both related to its hue and at least 4.5:1 against it. Image
    // cards always use light text over the fixed scrim below.
    final background = color ?? scheme.secondaryContainer;
    final foreground = color != null
        ? ColorDisplay.onColorFor(color)
        : hasCover
        ? Colors.white
        : scheme.onSecondaryContainer;

    final reorderActions = <CustomSemanticsAction, VoidCallback>{
      const CustomSemanticsAction(label: 'Move to start'): ?onMoveToStart,
      const CustomSemanticsAction(label: 'Move to end'): ?onMoveToEnd,
    };

    if (preview) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(AppShapes.largeIncreased),
        child: ColoredBox(
          color: background,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (hasCover) _cover(context, coverAsset: coverAsset),
              if (hasCover) ..._coverScrims(),
              _label(
                context: context,
                title: title,
                subtitle: subtitle,
                foreground: foreground,
                hasCover: hasCover,
              ),
            ],
          ),
        ),
      );
    }

    return Semantics(
      button: true,
      label: subtitle == null
          ? 'Open $title collection'
          : 'Open $title collection, $subtitle',
      customSemanticsActions: reorderActions.isEmpty ? null : reorderActions,
      child: ClipRRect(
        key: ValueKey('collection-surface-${entry.id}'),
        borderRadius: BorderRadius.circular(AppShapes.largeIncreased),
        child: ColoredBox(
          color: background,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (hasCover) _cover(context, coverAsset: coverAsset),
              if (hasCover) ..._coverScrims(),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: onTap,
                  child: _label(
                    context: context,
                    title: title,
                    subtitle: subtitle,
                    foreground: foreground,
                    hasCover: hasCover,
                  ),
                ),
              ),
              // Reorder actions live in the corner so they are reachable
              // without a drag gesture (keyboard, switch access, small precise
              // targets) and without a long press the card itself consumes.
              if (onMoveToStart != null || onMoveToEnd != null)
                PositionedDirectional(
                  end: AppSpacing.sm,
                  bottom: AppSpacing.sm,
                  child: CollectionReorderMenu(
                    onMoveToStart: onMoveToStart,
                    onMoveToEnd: onMoveToEnd,
                    hasCover: hasCover,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Dark shading over the cover so the centred title stays legible on both
  /// bright and busy artwork.
  List<Widget> _coverScrims() => const [
    // A light full-card scrim keeps bright covers from washing out the image
    // edges, while the broad radial overlay concentrates extra shade behind
    // the centred text without a hard band or plateau.
    IgnorePointer(child: ColoredBox(color: Color(0x2E000000))),
    IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 0.95,
            colors: [Color(0x99000000), Color(0x00000000)],
          ),
        ),
      ),
    ),
  ];

  /// The centred title (and, for colour cards, the exact hex) shared by the
  /// live card and its drag preview.
  Widget _label({
    required BuildContext context,
    required String title,
    required String? subtitle,
    required Color foreground,
    required bool hasCover,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        // A narrow card loses vertical room first. Trim the padding before
        // shrinking text, then scale the whole block down only when even the
        // compact layout cannot fit (very large accessibility text sizes).
        final compact =
            constraints.maxHeight < 160 || constraints.maxWidth < 160;
        final verticalPadding = compact ? AppSpacing.sm : AppSpacing.lg;
        final contentWidth = constraints.maxWidth - AppSpacing.md * 2;
        final baseTitleStyle = textTheme.titleLarge!.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
          height: 1.08,
          shadows: hasCover
              ? const [Shadow(color: Color(0x8A000000), blurRadius: 10)]
              : null,
        );
        final titleStyle = baseTitleStyle.copyWith(
          fontSize: _fittedTitleSize(
            context: context,
            title: title,
            style: baseTitleStyle.copyWith(fontSize: compact ? 22 : 26),
            maxWidth: contentWidth,
          ),
        );
        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: verticalPadding,
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: contentWidth),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: titleStyle,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyLarge?.copyWith(
                          color: foreground,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Keeps the largest word of [title] on one line without shrinking the
  /// rest of the card. A title longer than a narrow card still wraps at
  /// spaces; this only prevents mid-word breaks such as `Cornsil / k`.
  static double _fittedTitleSize({
    required BuildContext context,
    required String title,
    required TextStyle style,
    required double maxWidth,
  }) {
    final baseSize = style.fontSize ?? 26;
    final scaler = MediaQuery.textScalerOf(context);
    final words = title.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.isEmpty || maxWidth <= 0) return baseSize;

    double widest(double candidate) {
      final candidateStyle = style.copyWith(fontSize: candidate);
      var width = 0.0;
      for (final word in words) {
        final painter = TextPainter(
          text: TextSpan(text: word, style: candidateStyle),
          textDirection: Directionality.of(context),
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        width = math.max(width, painter.width);
      }
      return width;
    }

    var size = baseSize;
    var width = widest(size);
    // Font metrics are not perfectly linear with size; remeasure once after
    // scaling so a small correction cannot leave a word one pixel too wide.
    for (var attempt = 0; attempt < 2 && width > maxWidth; attempt++) {
      size = (size * maxWidth / width).clamp(14.0, baseSize);
      width = widest(size);
    }
    return size;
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

/// The card-corner menu with the two non-drag reorder actions.
final class CollectionReorderMenu extends StatelessWidget {
  final VoidCallback? onMoveToStart;
  final VoidCallback? onMoveToEnd;
  final bool hasCover;

  const CollectionReorderMenu({
    super.key,
    required this.onMoveToStart,
    required this.onMoveToEnd,
    required this.hasCover,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return M3EMenu.entries(
      position: M3EMenuAnchorPosition.topEnd,
      anchorBuilder: (context, open) => M3EIconButton(
        variant: M3EIconButtonVariant.standard,
        size: M3EIconButtonSize.xs,
        decoration: hasCover
            ? imageOverlayIconButtonDecoration
            : M3EIconButtonDecoration(
                backgroundColor: WidgetStatePropertyAll(
                  scheme.onSurface.withValues(alpha: 0.12),
                ),
                foregroundColor: WidgetStatePropertyAll(scheme.surface),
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
