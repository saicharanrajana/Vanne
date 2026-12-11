import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// API key in platform secure storage.
/// Never log it, and never write it to prefs/files. [storageKey] must stay stable.
final class SecureApiKeyStore {
  static const storageKey = 'wallhaven_api_key';

  final FlutterSecureStorage _secureStorage;

  SecureApiKeyStore()
    : _secureStorage = const FlutterSecureStorage(aOptions: AndroidOptions());

  Future<String?> read() => _secureStorage.read(key: storageKey);

  Future<void> save(String apiKey) =>
      _secureStorage.write(key: storageKey, value: apiKey);

  Future<void> delete() => _secureStorage.delete(key: storageKey);
}
