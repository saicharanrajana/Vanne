import 'dart:async';

import 'authentication_state.dart';

/// Holds the API key in memory only. Persistence is the app's job; it
/// feeds [setApiKey].
final class ApiKeyManager {
  String? _apiKey;
  int _authScopeGeneration = 0;
  final _authStateController =
      StreamController<AuthenticationState>.broadcast();

  ApiKeyManager({String? initialApiKey}) : _apiKey = initialApiKey;

  /// Current key, or `null` when unauthenticated.
  String? get apiKey => _apiKey;

  set apiKey(String? value) => setApiKey(value);

  bool get isAuthenticated => _apiKey != null && _apiKey!.isNotEmpty;

  /// Opaque token for the current credential; cache/dedupe are partitioned
  /// by it. Not derived from the key, so keys never enter cache keys or
  /// logs. Changes on any effective key change; stable if re-set equal.
  String get authScope => 'auth$_authScopeGeneration';

  AuthenticationState get state =>
      isAuthenticated ? const Authenticated() : const Unauthenticated();

  /// Broadcast stream of [AuthenticationState] transitions.
  Stream<AuthenticationState> get changes => _authStateController.stream;

  /// Sets or removes (`null`) the key and emits the new state.
  void setApiKey(String? value) {
    final next = (value == null || value.isEmpty) ? null : value;
    if (next == _apiKey) return;
    _apiKey = next;
    _authScopeGeneration++;
    if (!_authStateController.isClosed) {
      _authStateController.add(state);
    }
  }

  void dispose() {
    _apiKey = null;
    _authStateController.close();
  }
}
