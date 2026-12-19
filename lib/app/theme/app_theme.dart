import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';

import 'app_shapes.dart';
import 'app_typography.dart';

/// Cement-grey-seeded theme, with optional dynamic color and pitch-black dark.
abstract final class AppTheme {
  /// Muted cement fallback when dynamic color is off or unsupported.
  static const seed = Color(0xFF757575);

  /// Builds theme data, optionally from a dynamic palette or pitch-black.
  static ThemeData build({
    required Brightness brightness,
    ColorScheme? dynamicScheme,
    bool pitchBlack = false,
  }) {
    final usingDynamic =
        dynamicScheme != null && dynamicScheme.brightness == brightness;
    final base = usingDynamic
        ? dynamicScheme
        : ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
    // Harmonize first, then override surfaces, so they stay true black.
    final harmonized = base.harmonized();
    final schemes = pitchBlack && brightness == Brightness.dark
        ? toPitchBlack(harmonized)
        : harmonized;
    // A grey seed's hue is arbitrary and fromSeed boosts its chroma, so
    // the seed scheme is forced monochrome; dynamic color stays vivid.
    final effective = usingDynamic ? schemes : monochrome(schemes);
    final textTheme = buildAppTextTheme(effective);
    final fieldRadius = BorderRadius.circular(AppShapes.large);
    final fieldBorder = OutlineInputBorder(
      borderRadius: fieldRadius,
      borderSide: BorderSide(color: effective.outlineVariant),
    );
    final focusedFieldBorder = OutlineInputBorder(
      borderRadius: fieldRadius,
      borderSide: BorderSide(color: effective.primary, width: 2),
    );
    final errorFieldBorder = OutlineInputBorder(
      borderRadius: fieldRadius,
      borderSide: BorderSide(color: effective.error),
    );
    final focusedErrorFieldBorder = OutlineInputBorder(
      borderRadius: fieldRadius,
      borderSide: BorderSide(color: effective.error, width: 2),
    );
    final disabledFieldBorder = OutlineInputBorder(
      borderRadius: fieldRadius,
      borderSide: BorderSide(
        color: effective.onSurface.withValues(alpha: 0.12),
      ),
    );
    const noSplash = ButtonStyle(
      overlayColor: WidgetStatePropertyAll(Colors.transparent),
      splashFactory: NoSplash.splashFactory,
    );
    return ThemeData(
      colorScheme: effective,
      scaffoldBackgroundColor: effective.surface,
      canvasColor: effective.surface,
      useMaterial3: true,
      textTheme: textTheme,
      // App-bar titles get their own style, separate from titleLarge:
      // next to the 40dp native back circle, Outfit needs headlineSmall
      // presence to stay readable (verified against Android 17 Settings,
      // whose collapsed title lands in the same 22-24sp range).
      appBarTheme: AppBarThemeData(
        titleTextStyle: TextStyle(
          fontFamily: 'Outfit',
          fontSize: 24,
          height: 32 / 24,
          fontWeight: FontWeight.w600,
          color: effective.onSurface,
        ),
        toolbarHeight: 56,
      ),
      textSelectionTheme: TextSelectionThemeData(
        selectionColor: effective.primary.withValues(alpha: 0.30),
        selectionHandleColor: effective.primary,
        cursorColor: effective.primary,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        labelStyle: WidgetStateTextStyle.resolveWith((states) {
          final color = states.contains(WidgetState.error)
              ? effective.error
              : states.contains(WidgetState.focused)
              ? effective.primary
              : effective.onSurfaceVariant;
          return textTheme.bodyLarge!.copyWith(color: color);
        }),
        floatingLabelStyle: WidgetStateTextStyle.resolveWith((states) {
          final color = states.contains(WidgetState.error)
              ? effective.error
              : states.contains(WidgetState.focused)
              ? effective.primary
              : effective.onSurfaceVariant;
          return textTheme.labelMedium!.copyWith(color: color);
        }),
        hintStyle: textTheme.bodyLarge!.copyWith(
          color: effective.onSurfaceVariant,
        ),
        helperStyle: textTheme.labelSmall!.copyWith(
          color: effective.onSurfaceVariant,
        ),
        errorStyle: textTheme.labelSmall!.copyWith(color: effective.error),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        constraints: const BoxConstraints(minHeight: 56),
        prefixIconColor: WidgetStateColor.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return effective.onSurface.withValues(alpha: 0.38);
          }
          if (states.contains(WidgetState.error)) return effective.error;
          if (states.contains(WidgetState.focused)) return effective.primary;
          return effective.onSurfaceVariant;
        }),
        suffixIconColor: WidgetStateColor.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return effective.onSurface.withValues(alpha: 0.38);
          }
          if (states.contains(WidgetState.error)) return effective.error;
          if (states.contains(WidgetState.focused)) return effective.primary;
          return effective.onSurfaceVariant;
        }),
        focusColor: Colors.transparent,
        hoverColor: effective.primary.withValues(alpha: 0.04),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: focusedFieldBorder,
        errorBorder: errorFieldBorder,
        focusedErrorBorder: focusedErrorFieldBorder,
        disabledBorder: disabledFieldBorder,
        alignLabelWithHint: true,
      ),
      // No ripple/highlight.
      splashColor: Colors.transparent,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      chipTheme: ChipThemeData(
        backgroundColor: effective.surfaceContainerLow,
        selectedColor: effective.secondaryContainer,
        checkmarkColor: effective.onSecondaryContainer,
        labelStyle: TextStyle(color: effective.onSurfaceVariant),
        secondaryLabelStyle: TextStyle(color: effective.onSecondaryContainer),
        secondarySelectedColor: effective.secondaryContainer,
        side: BorderSide(color: effective.outlineVariant),
        shape: StadiumBorder(side: BorderSide(color: effective.outlineVariant)),
        showCheckmark: true,
      ),
      searchBarTheme: SearchBarThemeData(
        backgroundColor: WidgetStatePropertyAll(effective.surfaceContainerHigh),
        elevation: const WidgetStatePropertyAll(0),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shadowColor: const WidgetStatePropertyAll(Colors.transparent),
        overlayColor: WidgetStatePropertyAll(effective.surfaceContainerHigh),
        hintStyle: WidgetStatePropertyAll(
          TextStyle(color: effective.onSurfaceVariant),
        ),
        textStyle: WidgetStatePropertyAll(
          TextStyle(color: effective.onSurface),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      iconButtonTheme: const IconButtonThemeData(style: noSplash),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        splashColor: Colors.transparent,
      ),
      textButtonTheme: const TextButtonThemeData(style: noSplash),
      elevatedButtonTheme: const ElevatedButtonThemeData(style: noSplash),
      outlinedButtonTheme: const OutlinedButtonThemeData(style: noSplash),
      filledButtonTheme: const FilledButtonThemeData(style: noSplash),
      menuButtonTheme: const MenuButtonThemeData(style: noSplash),
      segmentedButtonTheme: const SegmentedButtonThemeData(style: noSplash),
      navigationBarTheme: NavigationBarThemeData(
        overlayColor: WidgetStateProperty.all(Colors.transparent),
      ),
      tabBarTheme: TabBarThemeData(
        overlayColor: WidgetStateProperty.all(Colors.transparent),
        splashFactory: NoSplash.splashFactory,
      ),
      checkboxTheme: CheckboxThemeData(
        overlayColor: WidgetStateProperty.all(Colors.transparent),
        splashRadius: 0,
      ),
      radioTheme: RadioThemeData(
        overlayColor: WidgetStateProperty.all(Colors.transparent),
        splashRadius: 0,
      ),
      switchTheme: SwitchThemeData(
        overlayColor: WidgetStateProperty.all(Colors.transparent),
      ),
      sliderTheme: SliderThemeData(
        overlayColor: Colors.transparent,
        overlayShape: SliderComponentShape.noOverlay,
      ),
      toggleButtonsTheme: const ToggleButtonsThemeData(
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
      ),
      searchViewTheme: SearchViewThemeData(backgroundColor: effective.surface),
    );
  }

  /// Same tones with zero saturation: cement monochrome. Error roles
  /// keep their red; every other role becomes a shade of grey.
  static ColorScheme monochrome(ColorScheme scheme) {
    Color grey(Color color) =>
        HSLColor.fromColor(color).withSaturation(0).toColor();
    return scheme.copyWith(
      primary: grey(scheme.primary),
      onPrimary: grey(scheme.onPrimary),
      primaryContainer: grey(scheme.primaryContainer),
      onPrimaryContainer: grey(scheme.onPrimaryContainer),
      secondary: grey(scheme.secondary),
      onSecondary: grey(scheme.onSecondary),
      secondaryContainer: grey(scheme.secondaryContainer),
      onSecondaryContainer: grey(scheme.onSecondaryContainer),
      tertiary: grey(scheme.tertiary),
      onTertiary: grey(scheme.onTertiary),
      tertiaryContainer: grey(scheme.tertiaryContainer),
      onTertiaryContainer: grey(scheme.onTertiaryContainer),
      surface: grey(scheme.surface),
      surfaceDim: grey(scheme.surfaceDim),
      surfaceBright: grey(scheme.surfaceBright),
      surfaceContainerLowest: grey(scheme.surfaceContainerLowest),
      surfaceContainerLow: grey(scheme.surfaceContainerLow),
      surfaceContainer: grey(scheme.surfaceContainer),
      surfaceContainerHigh: grey(scheme.surfaceContainerHigh),
      surfaceContainerHighest: grey(scheme.surfaceContainerHighest),
      surfaceTint: grey(scheme.surfaceTint),
      onSurface: grey(scheme.onSurface),
      onSurfaceVariant: grey(scheme.onSurfaceVariant),
      inverseSurface: grey(scheme.inverseSurface),
      onInverseSurface: grey(scheme.onInverseSurface),
      inversePrimary: grey(scheme.inversePrimary),
      outline: grey(scheme.outline),
      outlineVariant: grey(scheme.outlineVariant),
      scrim: grey(scheme.scrim),
      shadow: grey(scheme.shadow),
      primaryFixed: grey(scheme.primaryFixed),
      primaryFixedDim: grey(scheme.primaryFixedDim),
      onPrimaryFixed: grey(scheme.onPrimaryFixed),
      onPrimaryFixedVariant: grey(scheme.onPrimaryFixedVariant),
      secondaryFixed: grey(scheme.secondaryFixed),
      secondaryFixedDim: grey(scheme.secondaryFixedDim),
      onSecondaryFixed: grey(scheme.onSecondaryFixed),
      onSecondaryFixedVariant: grey(scheme.onSecondaryFixedVariant),
      tertiaryFixed: grey(scheme.tertiaryFixed),
      tertiaryFixedDim: grey(scheme.tertiaryFixedDim),
      onTertiaryFixed: grey(scheme.onTertiaryFixed),
      onTertiaryFixedVariant: grey(scheme.onTertiaryFixedVariant),
    );
  }

  /// Dark surfaces to a near-black ladder; other roles unchanged.
  static ColorScheme toPitchBlack(ColorScheme dark) => dark.copyWith(
    surface: const Color(0xFF000000),
    surfaceDim: const Color(0xFF000000),
    surfaceContainerLowest: const Color(0xFF000000),
    surfaceContainerLow: const Color(0xFF050505),
    surfaceContainer: const Color(0xFF0A0A0A),
    surfaceContainerHigh: const Color(0xFF101010),
    surfaceContainerHighest: const Color(0xFF161616),
  );
}
