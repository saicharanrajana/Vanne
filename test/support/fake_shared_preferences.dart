import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

/// In-memory `SharedPreferencesAsyncPlatform` for tests.
///
/// Backed by a plain [Map] the test owns, so a "restart" (a new
/// `SettingsStore` over the same map) observes exactly what a previous store
/// instance wrote.
final class FakeSharedPreferencesPlatform
    extends SharedPreferencesAsyncPlatform {
  FakeSharedPreferencesPlatform(this.store);

  /// The backing store. Tests seed wrongly-typed values here directly to
  /// drive the malformed-row contracts.
  final Map<String, Object> store;

  /// When true, every setter throws instead of writing, simulating a
  /// platform store that can no longer persist. The `SharedPreferencesWithCache`
  /// cache has already been updated by the time the platform sees the call —
  /// exactly the shape `SettingsStore`'s reload-on-failure path exists for.
  bool failWrites = false;

  void _guardWrite() {
    if (failWrites) {
      throw StateError('simulated shared_preferences write failure');
    }
  }

  bool _allowed(String key, PreferencesFilters filter) =>
      filter.allowList == null || filter.allowList!.contains(key);

  @override
  Future<void> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) async {
    _guardWrite();
    store[key] = value;
  }

  @override
  Future<void> setBool(
    String key,
    bool value,
    SharedPreferencesOptions options,
  ) async {
    _guardWrite();
    store[key] = value;
  }

  @override
  Future<void> setDouble(
    String key,
    double value,
    SharedPreferencesOptions options,
  ) async {
    _guardWrite();
    store[key] = value;
  }

  @override
  Future<void> setInt(
    String key,
    int value,
    SharedPreferencesOptions options,
  ) async {
    _guardWrite();
    store[key] = value;
  }

  @override
  Future<void> setStringList(
    String key,
    List<String> value,
    SharedPreferencesOptions options,
  ) async {
    _guardWrite();
    store[key] = List<String>.from(value);
  }

  @override
  Future<String?> getString(
    String key,
    SharedPreferencesOptions options,
  ) async => store[key] as String?;

  @override
  Future<bool?> getBool(String key, SharedPreferencesOptions options) async =>
      store[key] as bool?;

  @override
  Future<double?> getDouble(
    String key,
    SharedPreferencesOptions options,
  ) async => store[key] as double?;

  @override
  Future<int?> getInt(String key, SharedPreferencesOptions options) async =>
      store[key] as int?;

  @override
  Future<List<String>?> getStringList(
    String key,
    SharedPreferencesOptions options,
  ) async => store[key] as List<String>?;

  @override
  Future<void> clear(
    ClearPreferencesParameters parameters,
    SharedPreferencesOptions options,
  ) async {
    _guardWrite();
    store.removeWhere((key, _) => _allowed(key, parameters.filter));
  }

  @override
  Future<Map<String, Object>> getPreferences(
    GetPreferencesParameters parameters,
    SharedPreferencesOptions options,
  ) async => {
    for (final entry in store.entries)
      if (_allowed(entry.key, parameters.filter)) entry.key: entry.value,
  };

  @override
  Future<Set<String>> getKeys(
    GetPreferencesParameters parameters,
    SharedPreferencesOptions options,
  ) async => {
    for (final key in store.keys)
      if (_allowed(key, parameters.filter)) key,
  };
}

/// Installs a [FakeSharedPreferencesPlatform] over [store] as the process-wide
/// platform instance and returns it (so tests can flip [failWrites]).
FakeSharedPreferencesPlatform installFakeSharedPreferences(
  Map<String, Object> store,
) {
  final fake = FakeSharedPreferencesPlatform(store);
  SharedPreferencesAsyncPlatform.instance = fake;
  return fake;
}
