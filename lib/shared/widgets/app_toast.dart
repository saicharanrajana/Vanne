import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';

/// Short, coalesced confirmations for routine actions.
abstract final class AppToast {
  static const _channel = MethodChannel('com.saicharanrajana.vanne/toast');
  static String? _lastMessage;
  static DateTime _lastShown = DateTime.fromMillisecondsSinceEpoch(0);

  static Future<void> show(String message) async {
    final now = DateTime.now();
    if (message == _lastMessage &&
        now.difference(_lastShown) < const Duration(seconds: 2)) {
      return;
    }
    _lastMessage = message;
    _lastShown = now;
    try {
      await _channel.invokeMethod<void>('show', {'message': message});
    } on PlatformException {
      // Toast feedback is best-effort; action state remains visible in the UI.
    } on MissingPluginException {
      // The application targets Android; tolerate non-Android previews/tests.
    }
  }

  /// Clears coalescing state so widget tests in one isolate cannot suppress
  /// each other's identical confirmations.
  @visibleForTesting
  static void debugReset() {
    _lastMessage = null;
    _lastShown = DateTime.fromMillisecondsSinceEpoch(0);
  }
}
