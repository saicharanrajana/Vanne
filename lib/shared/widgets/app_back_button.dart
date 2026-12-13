import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// Consistent small M3E back control for app-bar and floating placements.
///
/// Geometry matches Android 17 Settings: the painted circle is the
/// native 40dp small icon-button container (24dp icon) centred in a
/// 56dp touch box that starts 16dp from the screen edge, so the circle
/// itself starts at 24dp. Sizes are logical dp throughout, so the
/// geometry is unchanged at any display density or resolution.
final class AppBackButton extends StatelessWidget {
  final VoidCallback onPressed;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const AppBackButton({
    super.key,
    required this.onPressed,
    this.backgroundColor,
    this.foregroundColor,
  });

  /// Leading slot width for app bars hosting [LeadingBackButton]:
  /// 16dp inset + 56dp touch box.
  static const double leadingWidth = 72;

  /// Gap between the leading slot and the title (title then sits at 80dp,
  /// as in Android 17 Settings).
  static const double titleSpacing = 8;

  @override
  Widget build(BuildContext context) {
    final decoration = backgroundColor == null && foregroundColor == null
        ? null
        : M3EIconButtonDecoration(
            backgroundColor: backgroundColor == null
                ? null
                : WidgetStatePropertyAll(backgroundColor),
            foregroundColor: foregroundColor == null
                ? null
                : WidgetStatePropertyAll(foregroundColor),
          );
    return M3EIconButton(
      onPressed: onPressed,
      tooltip: 'Back',
      semanticLabel: 'Back',
      variant: backgroundColor == null
          ? M3EIconButtonVariant.tonal
          : M3EIconButtonVariant.filled,
      size: M3EIconButtonSize.sm,
      decoration: decoration,
      icon: const Icon(PhosphorIconsBold.arrowLeft, size: 24),
    );
  }
}

/// [AppBackButton] in the standard tight 56dp leading box at a 16dp
/// start inset. Use as a `SliverAppBar.leading` (with
/// `leadingWidth: AppBackButton.leadingWidth` and
/// `titleSpacing: AppBackButton.titleSpacing`) and for floating
/// placements, so the button lands identically everywhere.
final class LeadingBackButton extends StatelessWidget {
  final VoidCallback onPressed;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const LeadingBackButton({
    super.key,
    required this.onPressed,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints.tightFor(width: 56),
        child: AppBackButton(
          onPressed: onPressed,
          backgroundColor: backgroundColor,
          foregroundColor: foregroundColor,
        ),
      ),
    );
  }
}
