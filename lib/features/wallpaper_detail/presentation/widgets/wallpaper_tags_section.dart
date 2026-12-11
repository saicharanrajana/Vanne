// Use material_ui, not package:flutter/material.
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_shapes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../application/wallpaper_detail_controller.dart';
import 'wallpaper_section_card.dart';

/// Tags section. Collapsed: first two plus a `+N` pill. Hidden with no tags.
final class WallpaperTagsSection extends StatefulWidget {
  final WallpaperDetailController controller;
  final ValueChanged<String>? onTagTap;

  /// Tags shown before the `+N` pill.
  static const int collapsedPreviewCount = 2;

  const WallpaperTagsSection({
    super.key,
    required this.controller,
    this.onTagTap,
  });

  @override
  State<WallpaperTagsSection> createState() => _WallpaperTagsSectionState();
}

final class _WallpaperTagsSectionState extends State<WallpaperTagsSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final tags = widget.controller.wallpaper.value.tags;
        if (tags == null || tags.isEmpty) return const SizedBox.shrink();

        final overflow =
            tags.length - WallpaperTagsSection.collapsedPreviewCount;
        final canExpand = overflow > 0;

        return WallpaperSectionCard(
          title: 'Tags',
          trailing: canExpand
              ? _Chevron(
                  expanded: _expanded,
                  onTap: () => setState(() => _expanded = !_expanded),
                )
              : null,
          child: AnimatedSize(
            duration: AppMotion.transition,
            curve: AppMotion.arrivalCurve,
            alignment: Alignment.topCenter,
            child: Wrap(
              alignment: _expanded ? WrapAlignment.center : WrapAlignment.start,
              spacing: AppSpacing.sm,
              runSpacing: _expanded ? AppSpacing.xs : AppSpacing.sm,
              children: [
                for (final tag in _visibleTags(tags))
                  _TagPill(
                    name: tag.name,
                    onTap: widget.onTagTap == null
                        ? null
                        : () => widget.onTagTap!(tag.name),
                  ),
                if (!_expanded && canExpand)
                  _OverflowChip(
                    count: overflow,
                    onTap: () => setState(() => _expanded = true),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Preview slice when collapsed; all tags when expanded.
  Iterable<Tag> _visibleTags(List<Tag> tags) =>
      _expanded ? tags : tags.take(WallpaperTagsSection.collapsedPreviewCount);
}

/// Rotating chevron: down expands, up collapses.
final class _Chevron extends StatelessWidget {
  final bool expanded;
  final VoidCallback onTap;

  const _Chevron({required this.expanded, required this.onTap});

  @override
  Widget build(BuildContext context) {
    // Own semantics node: the card's node would swallow this label/tap.
    return Semantics(
      container: true,
      child: M3EIconButton(
        onPressed: onTap,
        tooltip: expanded ? 'Show fewer tags' : 'Show all tags',
        // Standard variant: default filled would paint a mismatched disc.
        variant: M3EIconButtonVariant.standard,
        icon: AnimatedRotation(
          turns: expanded ? 0.5 : 0,
          duration: AppMotion.transition,
          child: const Icon(PhosphorIconsBold.caretDown, size: 20),
        ),
      ),
    );
  }
}

/// Tag chip; tappable when [onTap] is provided.
final class _TagPill extends StatelessWidget {
  final String name;
  final VoidCallback? onTap;

  const _TagPill({required this.name, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chip = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppShapes.full),
      ),
      child: Text(
        name,
        style: Theme.of(context).textTheme.labelLarge
            ?.copyWith(color: scheme.onSecondaryContainer),
      ),
    );
    if (onTap == null) return chip;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppShapes.full),
        child: SizedBox(height: 48, child: Center(widthFactor: 1, child: chip)),
      ),
    );
  }
}

/// `+N` control that expands the section.
final class _OverflowChip extends StatelessWidget {
  final int count;
  final VoidCallback onTap;

  const _OverflowChip({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(AppShapes.medium);

    return Semantics(
      button: true,
      label: 'Show $count more tags',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: SizedBox(
            height: 48,
            child: Center(
              widthFactor: 1,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: scheme.tertiaryContainer,
                  borderRadius: radius,
                ),
                child: Text(
                  '+$count',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onTertiaryContainer,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
