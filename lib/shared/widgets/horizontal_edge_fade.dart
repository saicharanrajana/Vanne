import 'package:material_ui/material_ui.dart';

/// Fades a horizontal scrollable's edges only when more content lies
/// that way. Alpha-only, so it looks the same in both themes.
///
/// The fade never reaches fully transparent: at full strength the edge
/// alpha is [edgeAlpha], keeping the clipped content faintly readable.
/// Strength ramps in over the first/last [rampDistance] of scroll
/// instead of switching on suddenly.
final class HorizontalEdgeFade extends StatefulWidget {
  final Widget child;

  /// Fade width as a fraction of the viewport, per edge.
  final double fadeExtent;

  /// Alpha at a fully faded edge; 1 is fully transparent. In (0, 1].
  final double edgeAlpha;

  const HorizontalEdgeFade({
    super.key,
    required this.child,
    this.fadeExtent = 0.06,
    this.edgeAlpha = 0.3,
  });

  @override
  State<HorizontalEdgeFade> createState() => _HorizontalEdgeFadeState();
}

final class _HorizontalEdgeFadeState extends State<HorizontalEdgeFade> {
  /// Scroll distance over which an edge fade ramps to full strength.
  static const double _rampDistance = 40;

  // 0 = no fade on that edge, 1 = full-strength fade.
  double _startFade = 0;
  double _endFade = 1;

  void _updateFades(ScrollNotification notification) {
    final metrics = notification.metrics;
    final start = (metrics.extentBefore / _rampDistance).clamp(0.0, 1.0);
    final end = (metrics.extentAfter / _rampDistance).clamp(0.0, 1.0);
    // Quantize so steady scrolling does not rebuild every frame.
    final nextStart = (start * 40).round() / 40;
    final nextEnd = (end * 40).round() / 40;
    if (nextStart != _startFade || nextEnd != _endFade) {
      setState(() {
        _startFade = nextStart;
        _endFade = nextEnd;
      });
    }
  }

  double _edgeAlphaFor(double progress) =>
      1 - (1 - widget.edgeAlpha) * progress;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Color.fromRGBO(255, 255, 255, _edgeAlphaFor(_startFade)),
          const Color(0xFFFFFFFF),
          const Color(0xFFFFFFFF),
          Color.fromRGBO(255, 255, 255, _edgeAlphaFor(_endFade)),
        ],
        stops: [0.0, widget.fadeExtent, 1 - widget.fadeExtent, 1.0],
      ).createShader(bounds),
      blendMode: BlendMode.dstIn,
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          _updateFades(notification);
          return false;
        },
        child: widget.child,
      ),
    );
  }
}
