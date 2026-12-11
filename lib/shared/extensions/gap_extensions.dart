// Prefer material_ui over package:flutter widgets/material imports: the app
// runs on the material_ui widget tree.
import 'package:material_ui/material_ui.dart';

/// Turns a number into a vertical spacer; prefer [AppSpacing] tokens.
extension GapX on num {
  /// A [SizedBox] this many logical pixels tall.
  SizedBox get gap => SizedBox(height: toDouble());
}
