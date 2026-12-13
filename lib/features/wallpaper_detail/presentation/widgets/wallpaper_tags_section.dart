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

/// Tags section. Collapsed: first two plus a `+N` pill. Expanded: an
/// equal 3-column tile grid with the chevron squircle in the first
/// row. Hidden with no tags.
final class WallpaperTagsSection extends StatefulWidget {
  final WallpaperDetailController controller;
  final ValueChanged<String>? onTagTap;

  /// Tags shown before the `+N` pill.
  static const int collapsedPreviewCount = 2;

  /// Columns in the expanded grid.
  static const int gridColumns = 3;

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

  /// Visual height shared by pills and the chevron chip.
  static const double _pillHeight = 44;

  void _toggle() => setState(() => _expanded = !_expanded);

  Widget _pill(Tag tag, {required bool expand}) {
    return _TagPill(
      name: tag.name,
      expand: expand,
      onTap: widget.onTagTap == null ? null : () => widget.onTagTap!(tag.name),
    );
  }

  Widget _chevronChip() {
    return _ChevronChip(expanded: _expanded, onTap: _toggle);
  }

  /// Collapsed: natural-width pills plus overflow chip, chevron
  /// squircle flush right.
  Widget _collapsed(List<Tag> tags, int overflow) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Wrap(
            alignment: WrapAlignment.start,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final tag in tags.take(
                WallpaperTagsSection.collapsedPreviewCount,
              ))
                _pill(tag, expand: false),
              if (overflow > 0) _OverflowChip(count: overflow, onTap: _toggle),
            ],
          ),
        ),
        if (overflow > 0) ...[
          const SizedBox(width: AppSpacing.xs),
          _chevronChip(),
        ],
      ],
    );
  }

  /// Expanded: equal 3-column tiles. Row one holds two pills and the
  /// chevron squircle flush right in the third cell; the last row's
  /// pills share the full width so nothing trails half-empty.
  Widget _expandedGrid(List<Tag> tags) {
    // Expanded is only reachable with at least three tags.
    final rows = <Widget>[];
    Tag tagAt(int i) => tags[i];
    Widget cell(Widget child) => Expanded(child: child);
    Widget gap() => const SizedBox(width: AppSpacing.sm);

    rows.add(
      Row(
        children: [
          cell(_pill(tagAt(0), expand: true)),
          gap(),
          cell(_pill(tagAt(1), expand: true)),
          gap(),
          cell(Align(alignment: Alignment.centerRight, child: _chevronChip())),
        ],
      ),
    );

    var index = 2;
    while (index < tags.length) {
      final slice = tags.skip(index).take(WallpaperTagsSection.gridColumns);
      rows.add(
        Row(
          children: [
            for (var i = 0; i < slice.length; i++) ...[
              if (i > 0) gap(),
              cell(_pill(slice.elementAt(i), expand: true)),
            ],
          ],
        ),
      );
      index += WallpaperTagsSection.gridColumns;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          rows[i],
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final tags = widget.controller.wallpaper.value.tags;
        if (tags == null || tags.isEmpty) return const SizedBox.shrink();

        final overflow =
            tags.length - WallpaperTagsSection.collapsedPreviewCount;
        final canExpand = overflow > 0;
        final showExpanded = _expanded && canExpand;

        return WallpaperSectionCard(
          title: 'Tags',
          child: AnimatedSize(
            duration: AppMotion.transition,
            curve: AppMotion.arrivalCurve,
            alignment: Alignment.topCenter,
            child: showExpanded
                ? _expandedGrid(tags)
                : _collapsed(tags, canExpand ? overflow : 0),
          ),
        );
      },
    );
  }
}

/// Chevron as a squircle chip: same fill/border as tag pills, square
/// corners instead of full-round. Same height as the pills.
final class _ChevronChip extends StatelessWidget {
  final bool expanded;
  final VoidCallback onTap;

  const _ChevronChip({required this.expanded, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = expanded ? 'Show fewer tags' : 'Show all tags';
    return Semantics(
      container: true,
      label: label,
      button: true,
      onTap: onTap,
      child: ExcludeSemantics(
        child: M3ETooltip(
          message: label,
          child: Material(
            color: scheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppShapes.large),
              side: BorderSide(color: scheme.outlineVariant),
            ),
            child: InkWell(
              onTap: onTap,
              customBorder: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppShapes.large),
              ),
              child: SizedBox(
                width: _WallpaperTagsSectionState._pillHeight,
                height: _WallpaperTagsSectionState._pillHeight,
                child: Center(
                  child: AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: AppMotion.transition,
                    curve: AppMotion.arrivalCurve,
                    child: Icon(
                      PhosphorIconsBold.caretDown,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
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

/// Tag chip; tappable when [onTap] is provided. Visual height is
/// [_WallpaperTagsSectionState._pillHeight] in both layouts.
final class _TagPill extends StatelessWidget {
  final String name;
  final VoidCallback? onTap;

  /// Expanded-grid mode: fill the cell width, centre the text.
  final bool expand;

  const _TagPill({
    required this.name,
    required this.onTap,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Lightest container step on the card + onSurface text: the old
    // secondaryContainer pair washed out in wallpaper-derived schemes.
    // (+N keeps tertiaryContainer — it is a button, not a tag.)
    final chip = Container(
      height: _WallpaperTagsSectionState._pillHeight,
      width: expand ? double.infinity : null,
      padding: EdgeInsets.symmetric(
        horizontal: expand ? AppSpacing.sm : AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(AppShapes.full),
      ),
      // Min-width row centres the text in the fixed height without
      // making the container expand (alignment would).
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: expand
            ? MainAxisAlignment.center
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: scheme.onSurface),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return chip;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppShapes.full),
        child: SizedBox(
          height: expand ? _WallpaperTagsSectionState._pillHeight : 48,
          width: expand ? double.infinity : null,
          child: Center(widthFactor: expand ? null : 1, child: chip),
        ),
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
                height: _WallpaperTagsSectionState._pillHeight,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                decoration: BoxDecoration(
                  color: scheme.tertiaryContainer,
                  border: Border.all(color: scheme.outlineVariant),
                  borderRadius: radius,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      '+$count',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.onTertiaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
