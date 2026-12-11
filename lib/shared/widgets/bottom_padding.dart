// Prefer material_ui over package:flutter widgets/material imports: the app
// runs on the material_ui widget tree.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Bottom space for scrollable content, without shrinking the viewport:
/// height is the raw viewPadding inset (or a minimum). The scope adds the
/// shell's floating-nav clearance for shell content only.
class BottomPaddingScope extends InheritedWidget {
  const BottomPaddingScope({
    required this.bottomInset,
    required super.child,
    super.key,
  });

  final double bottomInset;

  static double maybeBottomInsetOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<BottomPaddingScope>()
          ?.bottomInset ??
      0;

  @override
  bool updateShouldNotify(BottomPaddingScope oldWidget) =>
      bottomInset != oldWidget.bottomInset;
}

class BottomPadding extends StatelessWidget {
  const BottomPadding({super.key});

  static double of(BuildContext context, {double minimum = 16}) {
    final double viewPadding = MediaQuery.viewPaddingOf(context).bottom;
    final double defaultInset = math.max(viewPadding, minimum);
    final double shellInset =
        BottomPaddingScope.maybeBottomInsetOf(context) + viewPadding;
    return math.max(defaultInset, shellInset);
  }

  @override
  Widget build(BuildContext context) {
    final double height = of(context);
    return SizedBox(height: height);
  }
}
