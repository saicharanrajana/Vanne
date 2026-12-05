import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_shapes.dart';
import '../../../../app/theme/app_spacing.dart';

/// A titled, tonal section in the expanded wallpaper detail sheet.
///
/// The heading sits above the rounded container, matching Settings. A
/// [trailing] control, when supplied, is placed inside the container beside
/// its content.
final class WallpaperSectionCard extends StatelessWidget {
  final String? title;
  final Widget? trailing;
  final Widget child;

  const WallpaperSectionCard({
    super.key,
    this.title,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(left: AppSpacing.xs),
            child: Text(
              title!,
              style: theme.textTheme.titleSmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
              ),
            ),
          ),
        if (title != null) const SizedBox(height: AppSpacing.xs),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(AppShapes.largeIncreased),
          ),
          child: trailing == null
              ? child
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: child),
                    const SizedBox(width: AppSpacing.xs),
                    trailing!,
                  ],
                ),
        ),
      ],
    );
  }
}
