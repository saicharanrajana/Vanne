import 'package:material_ui/material_ui.dart';

/// Runs [onResume] only after the app was really hidden, not after a
/// brief focus loss (notification shade, app switcher, permission dialog).
final class AppResumeListener extends StatefulWidget {
  const AppResumeListener({
    super.key,
    required this.onResume,
    required this.child,
  });

  /// Called on return from being hidden; the caller decides what to refresh.
  final VoidCallback onResume;

  final Widget child;

  @override
  State<AppResumeListener> createState() => _AppResumeListenerState();
}

final class _AppResumeListenerState extends State<AppResumeListener> {
  late final AppLifecycleListener _listener;
  bool _hidden = false;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onHide: () => _hidden = true,
      onShow: () {
        // Skip if the app never really went to the background.
        if (!_hidden) return;
        _hidden = false;
        widget.onResume();
      },
    );
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
