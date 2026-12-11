// Prefer material_ui over package:flutter widgets/material imports: the app
// runs on the material_ui widget tree.
import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';

import '../../app/theme/app_motion.dart';
import '../utils/motion_preferences.dart';

/// Spring press feedback for tappable content. The app disables ripples,
/// so this is the pressed response; a [Listener] keeps it from competing
/// with the child's own taps. Reduced motion snaps instead of springing.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.pressedScale = 0.97,
  });

  final Widget child;

  /// Scale while pressed. Small values read as "pushed in"; keep ≥ 0.94
  /// or taps start feeling broken rather than tactile.
  final double pressedScale;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

final class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = prefersReducedMotion(context);

    return Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: SingleMotionBuilder(
        motion: AppMotion.press,
        value: _pressed ? widget.pressedScale : 1.0,
        // Snap instead of springing when reduced motion is requested.
        active: !reduceMotion,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: widget.child,
      ),
    );
  }
}
