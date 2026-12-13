import 'package:material_ui/material_ui.dart';

/// Outfit everywhere. Bundled font paints on the first frame; weight comes
/// from [TextStyle.fontWeight], not a `wght` variation.
TextTheme buildAppTextTheme(ColorScheme scheme) {
  final onSurface = scheme.onSurface;

  TextStyle textStyleFor(
    double size,
    double height,
    double tracking,
    FontWeight weight,
  ) => TextStyle(
    fontFamily: 'Outfit',
    fontSize: size,
    height: height / size,
    letterSpacing: tracking,
    fontWeight: weight,
    color: onSurface,
  );

  const regular = FontWeight.w400;
  const medium = FontWeight.w500;
  const semibold = FontWeight.w600;
  const bold = FontWeight.w700;

  // Sizes and line heights follow the M3 type scale (the same tokens
  // Android 17 SettingsLib ships); Outfit weights stay ours.
  return TextTheme(
    displayLarge: textStyleFor(57, 64, -0.25, bold),
    displayMedium: textStyleFor(45, 52, 0, bold),
    displaySmall: textStyleFor(36, 44, 0, bold),
    headlineLarge: textStyleFor(32, 40, 0, bold),
    headlineMedium: textStyleFor(28, 36, 0, semibold),
    headlineSmall: textStyleFor(24, 32, 0, semibold),
    titleLarge: textStyleFor(22, 28, 0, semibold),
    titleMedium: textStyleFor(16, 24, 0.15, medium),
    titleSmall: textStyleFor(14, 20, 0.1, medium),
    bodyLarge: textStyleFor(16, 24, 0.5, regular),
    bodyMedium: textStyleFor(14, 20, 0.25, regular),
    bodySmall: textStyleFor(12, 16, 0.4, regular),
    labelLarge: textStyleFor(14, 20, 0.1, medium),
    labelMedium: textStyleFor(12, 16, 0.5, medium),
    labelSmall: textStyleFor(11, 16, 0.5, medium),
  );
}
