import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// Consistent small M3E back control for app-bar and floating placements.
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
      size: M3EIconButtonSize.xs,
      visualSize: const Size.square(36),
      decoration: decoration,
      icon: const Icon(PhosphorIconsBold.arrowLeft, size: 20),
    );
  }
}
