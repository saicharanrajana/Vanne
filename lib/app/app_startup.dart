import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../l10n/generated/app_localizations.dart';
import 'dependencies.dart';
import 'launch_background.dart';
import 'theme/app_theme.dart';

/// Runs initialization after the first frame, then shows [child].
/// [child] is not mounted until initialization succeeds.
final class AppStartup extends StatefulWidget {
  const AppStartup({
    super.key,
    required this.initialize,
    required this.child,
    this.onReady,
  });

  /// Must be safe to call again after a failure.
  final Future<void> Function() initialize;

  final Widget child;

  /// Called when the real app or the error surface is about to show.
  /// Pairs with `FlutterNativeSplash.preserve` in `main()`.
  final VoidCallback? onReady;

  @override
  State<AppStartup> createState() => _AppStartupState();
}

final class _AppStartupState extends State<AppStartup> {
  bool _ready = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    try {
      await widget.initialize();
      if (!mounted) return;
      setState(() => _ready = true);
      widget.onReady?.call();
    } catch (error, stack) {
      debugPrint('App startup failed: $error\n$stack');
      await _releasePartialServices();
      if (!mounted) return;
      setState(() {
        _ready = false;
        _error = error;
      });
      // Dismiss the splash so the error surface is visible.
      widget.onReady?.call();
    }
  }

  // Clear partially registered services so a retry does not fail on duplicates.
  Future<void> _releasePartialServices() async {
    try {
      await locator.reset();
    } catch (error) {
      debugPrint('Failed to reset partially registered services: $error');
    }
  }

  void _retry() {
    setState(() => _error = null);
    _run();
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return widget.child;
    return _StartupSurface(
      error: _error,
      onRetry: _error == null ? null : _retry,
    );
  }
}

/// Launch/error surface shown before [AppStartup] completes.
/// Deliberately static and cheap: it is the first frame.
final class _StartupSurface extends StatelessWidget {
  const _StartupSurface({required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.build(brightness: Brightness.light),
      darkTheme: AppTheme.build(brightness: Brightness.dark),
      // Builder reads the theme MaterialApp resolved.
      home: Builder(
        builder: (context) => Scaffold(
          key: const ValueKey('startup-surface'),
          backgroundColor: LaunchBackground.of(Theme.of(context).brightness),
          body: error == null
              ? const SizedBox.expand()
              : SafeArea(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: _StartupError(onRetry: onRetry),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

final class _StartupError extends StatelessWidget {
  const _StartupError({required this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        M3EShapeContainer.cookie9Sided(
          width: 80,
          height: 80,
          color: scheme.errorContainer,
          child: Icon(
            PhosphorIconsFill.warningCircle,
            size: 34,
            color: scheme.onErrorContainer,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          l10n.startupErrorTitle,
          style: theme.textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          l10n.startupErrorMessage,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        M3EButton(
          key: const ValueKey('startup-retry'),
          style: M3EButtonStyle.filled,
          onPressed: onRetry,
          size: M3EButtonSize.md,
          child: Text(l10n.tryAgain),
        ),
      ],
    );
  }
}
