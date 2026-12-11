import 'package:material_ui/material_ui.dart';

/// Launch-window colour, day and night.
/// Must match the Android launch colours; `main()` holds the splash until ready.
abstract final class LaunchBackground {
  /// Matches `launch_colors.xml`.
  static const light = Color(0xFFFFFFFF);

  /// Matches `values-night/launch_colors.xml`.
  static const dark = Color(0xFF000000);

  static Color of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}
