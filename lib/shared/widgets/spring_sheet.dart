import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_motion.dart';
import '../../app/theme/app_shapes.dart';

/// A route that shows a spring-driven modal sheet at the bottom of the
/// screen.
class SpringSheetRoute<T> extends PopupRoute<T> {
  SpringSheetRoute({
    required this.builder,
    required this.capturedTheme,
    super.settings,
  });

  /// Builds the content of the sheet.
  final WidgetBuilder builder;

  /// Caller theme, re-applied in [buildPage] so the sheet uses the app's
  /// color scheme instead of the baseline fallback.
  final ThemeData capturedTheme;

  // Resistance applied when dragging past fully open.
  static const double _overdragResistance = 100;

  // Close thresholds: fling speed (sheet heights/sec) or resting position.
  static const double _closeVelocity = 0.9;
  static const double _closePosition = 0.5;

  // Release velocity (sheet heights/sec, down is positive) for closing.
  double? _releaseVelocity;

  bool _popped = false;

  @override
  Color? get barrierColor => const Color(0x8A000000);

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 300);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 200);

  // Scrim uses the clamped animation; the slide reads the raw controller.
  @override
  Animation<double>? get animation {
    final Animation<double>? raw = super.animation;
    if (raw == null) return null;

    return _ClampedAnimation(raw);
  }

  @override
  AnimationController createAnimationController() {
    return AnimationController.unbounded(
      duration: transitionDuration,
      reverseDuration: reverseTransitionDuration,
      vsync: navigator!,
    );
  }

  @override
  Simulation? createSimulation({required bool forward}) {
    final double velocity = _releaseVelocity ?? 0;
    _releaseVelocity = null;

    return SpringSimulation(
      forward ? AppMotion.sheetEnter : AppMotion.sheetExit,
      controller?.value ?? 0,
      forward ? 1 : 0,
      -velocity,
      snapToEnd: true,
    );
  }

  @override
  bool didPop(T? result) {
    _popped = true;

    return super.didPop(result);
  }

  void _dragBy(double relativeDelta) {
    if (_popped) return;

    final AnimationController controller = this.controller!;

    double delta = relativeDelta;
    if (controller.value > 1) {
      final double overshoot = controller.value - 1;
      delta *= 1 / (1 + overshoot * _overdragResistance);
    }
    controller.value -= delta;
  }

  void _endDrag(double relativeVelocity) {
    if (_popped) return;
    final AnimationController controller = this.controller!;
    final double value = controller.value;

    if (value > 1) {
      // Past fully open: settle back with the drag resistance applied.
      final double overshoot = value - 1;
      final double damped =
          relativeVelocity / (1 + overshoot * _overdragResistance);
      controller.animateWith(
        SpringSimulation(
          AppMotion.sheetEnter,
          value,
          1,
          -damped,
          snapToEnd: true,
        ),
      );

      return;
    }

    final bool close = switch (relativeVelocity) {
      > _closeVelocity => true,
      < -_closeVelocity => false,
      _ => value < _closePosition,
    };

    if (close) {
      _releaseVelocity = relativeVelocity;
      navigator?.pop();
    } else {
      controller.animateWith(
        SpringSimulation(
          AppMotion.sheetEnter,
          value,
          1,
          -relativeVelocity,
          snapToEnd: true,
        ),
      );
    }
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return Theme(
      data: capturedTheme,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: AnimatedBuilder(
          animation: controller!,
          builder: (context, child) {
            return FractionalTranslation(
              translation: Offset(0, 1 - controller!.value),
              child: child,
            );
          },
          child: SizedBox(
            width: double.infinity,
            child: SheetContainer(
              child: Builder(
                builder: (context) {
                  double height() => context.size?.height ?? 1;
                  return GestureDetector(
                    excludeFromSemantics: true,
                    onVerticalDragUpdate: (details) {
                      _dragBy(details.primaryDelta! / height());
                    },
                    onVerticalDragEnd: (details) {
                      _endDrag(details.velocity.pixelsPerSecond.dy / height());
                    },
                    onVerticalDragCancel: () {
                      _endDrag(0);
                    },
                    child: Builder(builder: builder),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sheet surface: themed color, rounded top corners. Content inside
/// picks `AppShapes.extraLarge - padding` so nested curves share centers.
class SheetContainer extends StatelessWidget {
  const SheetContainer({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppShapes.extraLarge),
        ),
        child: ColoredBox(color: scheme.surfaceContainerLow, child: child),
      ),
    );
  }
}

/// Forwards [parent] clamped to 0.0–1.0, for the modal barrier.
class _ClampedAnimation extends Animation<double>
    with AnimationWithParentMixin<double> {
  _ClampedAnimation(this.parent);

  @override
  final Animation<double> parent;

  @override
  double get value => parent.value.clamp(0.0, 1.0);
}
