import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';

/// Dark surfaces from [palette], so the surface family shares one source.
/// Other roles keep [legacy] values. Normal dark only.
ColorScheme dynamicDarkSurfaceScheme(
  // ignore: deprecated_member_use
  CorePalette palette, {
  required ColorScheme legacy,
}) {
  final scheme = DynamicScheme(
    sourceColorHct: Hct.fromInt(palette.primary.get(70)),
    variant: Variant.tonalSpot,
    isDark: true,
    primaryPalette: palette.primary,
    secondaryPalette: palette.secondary,
    tertiaryPalette: palette.tertiary,
    neutralPalette: palette.neutral,
    neutralVariantPalette: palette.neutralVariant,
    errorPalette: palette.error,
  );

  return legacy.copyWith(
    surface: Color(scheme.surface),
    surfaceDim: Color(scheme.surfaceDim),
    surfaceBright: Color(scheme.surfaceBright),
    surfaceContainerLowest: Color(scheme.surfaceContainerLowest),
    surfaceContainerLow: Color(scheme.surfaceContainerLow),
    surfaceContainer: Color(scheme.surfaceContainer),
    surfaceContainerHigh: Color(scheme.surfaceContainerHigh),
    surfaceContainerHighest: Color(scheme.surfaceContainerHighest),
  );
}
