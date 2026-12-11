import 'package:material_ui/material_ui.dart';

/// Runs [onResume] when the user returns to the app after really leaving
/// it — not when the app merely loses focus.
///
/// Pulling down the notification shade, opening the app switcher or a
/// permission dialog makes the app inactive and then resumed again; the
/// user never went anywhere, so refreshing then would waste a fetch.
/// [AppLifecycleListener.onHide] fires only on a genuine backgrounding, so
/// gating [AppLifecycleListener.onShow] on a preceding hide makes
/// [onResume] mean "the user came back".
final class AppResumeListener extends StatefulWidget {
  const AppResumeListener({
    super.key,
    required this.onResume,
    required this.child,
  });

  /// Called after the app returns from being hidden. Fire-and-forget work
  /// belongs here (e.g. a quiet feed refresh); the caller decides what
  /// "worth refreshing" means.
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
