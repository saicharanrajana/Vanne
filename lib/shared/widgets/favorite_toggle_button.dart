// Prefer material_ui over package:flutter widgets/material imports: the app
// runs on the material_ui widget tree.
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import 'image_overlay_control.dart';

/// Where a [FavoriteToggleButton] is painted.
enum FavoriteToggleSurface {
  /// Directly on wallpaper imagery (feed tiles, full-bleed detail).
  ///
  /// Uses [imageOverlayIconButtonDecoration]: a translucent dark scrim with an
  /// opaque white glyph, so the control reads on both dark and bright photos.
  image,

  /// On a normal app surface (sheet, card, list row).
  ///
  /// Uses a tonal container with its matching foreground; the heart glyph and
  /// toggle semantics communicate selection.
  surface,

  /// Floating over the wallpaper detail page using its derived color scheme.
  wallpaper,

  /// A compact, outlined toggle on a sheet or card surface.
  subtle,
}

/// Shared favorite toggle with M3E press motion and a selected glyph pop.
///
/// Selection is conveyed by the glyph (outline versus filled heart) plus the
/// button's toggle semantics. The outer shape stays stable while it toggles.
final class FavoriteToggleButton extends StatelessWidget {
  final bool selected;
  final VoidCallback? onPressed;
  final M3EIconButtonSize size;
  final Size? visualSize;

  /// Explicit glyph size; `null` inherits the size the component resolves for
  /// [size], which is what feed tiles want.
  final double? iconSize;
  final FavoriteToggleSurface surface;

  const FavoriteToggleButton({
    super.key,
    required this.selected,
    required this.onPressed,
    this.size = M3EIconButtonSize.sm,
    this.visualSize,
    this.iconSize,
    this.surface = FavoriteToggleSurface.image,
  });

  @override
  Widget build(BuildContext context) {
    final overImage = surface == FavoriteToggleSurface.image;
    final onWallpaper = surface == FavoriteToggleSurface.wallpaper;
    final isSubtle = surface == FavoriteToggleSurface.subtle;
    final scheme = Theme.of(context).colorScheme;
    final outlineColor = switch (surface) {
      FavoriteToggleSurface.image => Colors.white,
      FavoriteToggleSurface.surface => scheme.onSecondaryContainer,
      FavoriteToggleSurface.wallpaper => scheme.onPrimaryContainer,
      FavoriteToggleSurface.subtle => scheme.onSurfaceVariant,
    };
    final decoration = switch (surface) {
      FavoriteToggleSurface.image => imageOverlayIconButtonDecoration,
      FavoriteToggleSurface.surface => null,
      FavoriteToggleSurface.wallpaper => M3EIconButtonDecoration(
        backgroundColor: WidgetStatePropertyAll(scheme.primaryContainer),
        foregroundColor: WidgetStatePropertyAll(scheme.onPrimaryContainer),
        side: WidgetStatePropertyAll(
          BorderSide(color: scheme.onPrimaryContainer.withValues(alpha: 0.14)),
        ),
      ),
      FavoriteToggleSurface.subtle => M3EIconButtonDecoration(
        backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
        side: WidgetStatePropertyAll(BorderSide(color: scheme.outlineVariant)),
      ),
    };
    final label = selected ? 'Remove from favorites' : 'Save to favorites';
    return Semantics(
      button: true,
      toggled: selected,
      label: label,
      onTap: onPressed,
      child: ExcludeSemantics(
        child: M3EIconButton(
          onPressed: onPressed,
          tooltip: label,
          variant: overImage || onWallpaper
              ? M3EIconButtonVariant.standard
              : isSubtle
              ? M3EIconButtonVariant.outlined
              : M3EIconButtonVariant.tonal,
          shape: M3EIconButtonShapeVariant.round,
          decoration: decoration,
          size: size,
          visualSize: visualSize,
          haptic: M3EHapticFeedback.light,
          icon: selected
              ? TweenAnimationBuilder<double>(
                  key: const ValueKey('favorite-filled'),
                  tween: Tween(begin: 0.65, end: 1),
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutBack,
                  builder: (context, scale, child) =>
                      Transform.scale(scale: scale, child: child),
                  child: Icon(
                    PhosphorIconsFill.heart,
                    size: iconSize,
                    color: isSubtle ? Colors.red : outlineColor,
                  ),
                )
              : Icon(
                  PhosphorIconsBold.heart,
                  key: const ValueKey('favorite-outline'),
                  size: iconSize,
                  color: outlineColor,
                ),
        ),
      ),
    );
  }
}
