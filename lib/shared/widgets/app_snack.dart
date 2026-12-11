import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../app/theme/app_shapes.dart';
import '../../app/theme/app_spacing.dart';

/// The semantic presentation of an application snackbar.
enum AppSnackType {
  info,
  success,

  /// Successful but destructive outcome (e.g. removing a collection),
  /// styled with the error colors but a minus icon, not a warning.
  removal,

  error,
}

/// The app's single snackbar entry point. Clears queued snacks, drops
/// repeats within a short window, and uses theme semantic colors.
abstract final class AppSnack {
  /// Root messenger key, so snacks do not depend on a caller context
  /// that may be unmounted after an async gap. Context is only a fallback.
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>(debugLabel: 'AppSnack.rootMessenger');

  static const Duration _dedupeWindow = Duration(seconds: 2);
  static const Duration _duration = Duration(milliseconds: 2500);

  // Dedupe state scoped to the messenger, so it resets with each app shell.
  static final Expando<_SnackHistory> _history = Expando('AppSnack.history');

  /// Shows [message] using the requested semantic [type].
  static void show(
    BuildContext context,
    String message, {
    AppSnackType type = AppSnackType.info,
  }) {
    _present(message, type, _resolveMessenger(context));
  }

  /// Context-free variant for calls after an async gap, when the caller's
  /// element may be gone. Uses only the root messenger.
  static void showRoot(
    String message, {
    AppSnackType type = AppSnackType.info,
  }) {
    _present(message, type, messengerKey.currentState);
  }

  static ScaffoldMessengerState? _resolveMessenger(BuildContext context) =>
      messengerKey.currentState ?? ScaffoldMessenger.maybeOf(context);

  static void _present(
    String message,
    AppSnackType type,
    ScaffoldMessengerState? messenger,
  ) {
    if (messenger == null) return;

    final history = _history[messenger] ??= _SnackHistory();
    final now = DateTime.now();
    final isDuplicate =
        message == history.message &&
        type == history.type &&
        now.difference(history.shownAt) < _dedupeWindow;
    history.message = message;
    history.type = type;
    history.shownAt = now;
    if (isDuplicate) return;

    // Theme from the messenger's context, never the caller's: the caller's
    // element may be unmounted by now and reading it would throw.
    final scheme = Theme.of(messenger.context).colorScheme;
    final (backgroundColor, foregroundColor, iconData) = switch (type) {
      AppSnackType.info => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
        PhosphorIconsFill.info,
      ),
      AppSnackType.success => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
        PhosphorIconsFill.checkCircle,
      ),
      // Minus glyph, not a warning: something was taken away, nothing failed.
      AppSnackType.removal => (
        scheme.error,
        scheme.onError,
        PhosphorIconsFill.minusCircle,
      ),
      AppSnackType.error => (
        scheme.errorContainer,
        scheme.onErrorContainer,
        PhosphorIconsFill.warningCircle,
      ),
    };
    // One haptic per snack; callers must not add their own.
    M3EHaptics.trigger(
      type == AppSnackType.error
          ? M3EHapticFeedback.medium
          : M3EHapticFeedback.light,
    );

    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(iconData, size: 20, color: foregroundColor),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(message, style: TextStyle(color: foregroundColor)),
            ),
          ],
        ),
        backgroundColor: backgroundColor,
        duration: _duration,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShapes.large),
        ),
        margin: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
      ),
    );
  }
}

/// Last snack shown by one messenger; see [AppSnack._history].
final class _SnackHistory {
  String? message;
  AppSnackType? type;
  DateTime shownAt = DateTime.fromMillisecondsSinceEpoch(0);
}
