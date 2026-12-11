import 'package:material_ui/material_ui.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../../../app/theme/app_theme.dart';
import '../../../app/theme/app_typography.dart';
import '../../../shared/utils/hex_color.dart';

/// Wallpaper-derived scheme/theme, shared by the detail screen and root
/// overlays that must match its palette. Seed: most saturated palette
/// colour in the lightness window below, else nudged in; empty: fallback.

/// Seed lightness window; outside it, contrast pairs fail.
const _minSeedLightness = 0.35;
const _maxSeedLightness = 0.65;

/// Full scheme seeded from [wallpaper]'s palette; [fallback] if unusable.
ColorScheme wallpaperScheme(
  Wallpaper wallpaper,
  Brightness brightness,
  ColorScheme fallback,
  bool pitchBlack,
) {
  if (wallpaper.colors.isEmpty) return fallback;

  HSLColor? best;
  HSLColor? bestAny;
  for (final hex in wallpaper.colors) {
    final color = parseHexColor(hex);
    if (color == null) continue;
    final hsl = HSLColor.fromColor(color);
    if (bestAny == null || hsl.saturation > bestAny.saturation) {
      bestAny = hsl;
    }
    final inWindow =
        hsl.lightness >= _minSeedLightness &&
        hsl.lightness <= _maxSeedLightness;
    if (inWindow && (best == null || hsl.saturation > best.saturation)) {
      best = hsl;
    }
  }

  var chosen = best ?? bestAny;
  if (chosen == null) return fallback;
  // None in window: nudge the most saturated colour into it.
  chosen = chosen.withLightness(
    chosen.lightness.clamp(_minSeedLightness, _maxSeedLightness),
  );

  // No system scheme: accents must come from the wallpaper seed, not the
  // app blue.
  final scheme = ColorScheme.fromSeed(
    seedColor: chosen.toColor(),
    brightness: brightness,
  );

  // Pitch-black: true-black surfaces, wallpaper accents kept.
  return pitchBlack && brightness == Brightness.dark
      ? AppTheme.toPitchBlack(scheme)
      : scheme;
}

/// ThemeData carrying [scheme] for the whole subtree.
ThemeData wallpaperThemeData(ColorScheme scheme, ThemeData base) {
  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    canvasColor: scheme.surface,
    textTheme: buildAppTextTheme(scheme),
    textSelectionTheme: TextSelectionThemeData(
      selectionColor: scheme.primary.withValues(alpha: 0.30),
      selectionHandleColor: scheme.primary,
      cursorColor: scheme.primary,
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: scheme.surfaceContainerLow,
      selectedColor: scheme.secondaryContainer,
      checkmarkColor: scheme.onSecondaryContainer,
      side: BorderSide(color: scheme.outlineVariant),
      labelStyle: TextStyle(color: scheme.onSurfaceVariant),
      secondaryLabelStyle: TextStyle(color: scheme.onSecondaryContainer),
      shape: StadiumBorder(side: BorderSide(color: scheme.outlineVariant)),
      showCheckmark: true,
    ),
    iconTheme: base.iconTheme.copyWith(color: scheme.onSurfaceVariant),
    primaryIconTheme: base.primaryIconTheme.copyWith(
      color: scheme.onSurfaceVariant,
    ),
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
    ),
    dividerColor: scheme.outlineVariant,
  );
}
