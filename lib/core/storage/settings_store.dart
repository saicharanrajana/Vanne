import 'package:shared_preferences/shared_preferences.dart';

/// Non-secret settings in SharedPreferences.
/// API key must never be written here; it belongs in secure storage.
/// Reads are synchronous after [open].
final class SettingsStore {
  static const _nsfwKey = 'nsfw_enabled';
  static const _dynamicColorKey = 'dynamic_color';
  static const _pitchBlackKey = 'pitch_black';
  static const _themeModeKey = 'theme_mode';
  static const _blockedTagsKey = 'wallhaven_tag_blacklist';
  static const _downloadTreeUriKey = 'downloads_tree_uri';
  static const _downloadParentLabelKey = 'downloads_parent_label';
  static const _rememberFiltersKey = 'remember_filters';
  static const _discoverFilterKey = 'discover_filter';
  static const _searchFilterKey = 'search_filter';

  /// Allowlist for SharedPreferencesWithCache; add new keys here.
  static const _allKeys = <String>{
    _nsfwKey,
    _dynamicColorKey,
    _pitchBlackKey,
    _themeModeKey,
    _blockedTagsKey,
    _downloadTreeUriKey,
    _downloadParentLabelKey,
    _rememberFiltersKey,
    _discoverFilterKey,
    _searchFilterKey,
  };

  SharedPreferencesWithCache? _preferences;

  /// Loads the preferences cache; call once during bootstrap before use.
  Future<void> open() async {
    _preferences ??= await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: _allKeys,
      ),
    );
  }

  SharedPreferencesWithCache get _requirePreferences {
    final preferences = _preferences;
    if (preferences == null) {
      throw StateError('SettingsStore.open() must be called before writing');
    }
    return preferences;
  }

  // Wrongly-typed stored values fall back; storage must not abort startup.
  bool _readBool(String key, {required bool fallback}) {
    final raw = _preferences?.get(key);
    return raw is bool ? raw : fallback;
  }

  // Roll back the cache if the platform write rejects, so getters never
  // claim a value the disk did not accept.
  Future<void> _persist(
    Future<void> Function(SharedPreferencesWithCache preferences) operation,
  ) async {
    final preferences = _requirePreferences;
    try {
      await operation(preferences);
    } catch (_) {
      try {
        await preferences.reloadCache();
      } catch (_) {}
      rethrow;
    }
  }

  Future<void> _writeBool(String key, bool value) =>
      _persist((preferences) => preferences.setBool(key, value));

  String? _readString(String key) {
    final raw = _preferences?.get(key);
    return raw is String ? raw : null;
  }

  List<String> _readStringList(String key) {
    final raw = _preferences?.get(key);
    if (raw is List) return raw.whereType<String>().toList();
    return const [];
  }

  Future<void> _writeStringList(String key, List<String> value) =>
      _persist((preferences) => preferences.setStringList(key, value));

  Future<void> _writeString(String key, String value) =>
      _persist((preferences) => preferences.setString(key, value));

  // Content.

  /// NSFW opt-in; requires an API key at request time.
  bool get nsfwEnabled => _readBool(_nsfwKey, fallback: false);
  Future<void> setNsfwEnabled(bool value) => _writeBool(_nsfwKey, value);

  /// Excluded tags, stored normalized lower-case.
  Set<String> get blockedTags {
    final raw = _readStringList(_blockedTagsKey);
    return raw.map(_normalizeBlockedTag).where((tag) => tag.isNotEmpty).toSet();
  }

  Future<void> setBlockedTags(Set<String> value) {
    final normalized =
        value.map(_normalizeBlockedTag).where((tag) => tag.isNotEmpty).toList()
          ..sort();
    return _writeStringList(_blockedTagsKey, normalized);
  }

  static String _normalizeBlockedTag(String tag) => tag.trim().toLowerCase();

  // Appearance.

  /// Dynamic color; defaults to off (the cement seed stays in charge).
  bool get dynamicColor => _readBool(_dynamicColorKey, fallback: false);
  Future<void> setDynamicColor(bool value) =>
      _writeBool(_dynamicColorKey, value);

  /// True-black dark surfaces; only meaningful in dark.
  bool get pitchBlack => _readBool(_pitchBlackKey, fallback: false);
  Future<void> setPitchBlack(bool value) => _writeBool(_pitchBlackKey, value);

  /// Persisted [AppThemeMode] name: `system`, `light`, or `dark`.
  String get themeModeName => _readString(_themeModeKey) ?? 'system';

  Future<void> setThemeModeName(String value) =>
      _writeString(_themeModeKey, value);

  // Downloads.

  /// Chosen parent tree URI; null means the default folder.
  String? get downloadTreeUri {
    final raw = _readString(_downloadTreeUriKey);
    return raw != null && raw.isNotEmpty ? raw : null;
  }

  /// Provider display name of the chosen parent (not a path).
  String? get downloadParentLabel {
    final raw = _readString(_downloadParentLabelKey);
    return raw != null && raw.isNotEmpty ? raw : null;
  }

  /// Stores the destination pair together.
  Future<void> setDownloadDestination({
    required String treeUri,
    required String parentLabel,
  }) async {
    if (_preferences == null) return;
    await _persist((preferences) async {
      await preferences.setString(_downloadTreeUriKey, treeUri);
      await preferences.setString(_downloadParentLabelKey, parentLabel);
    });
  }

  // Remembered filters (Discover and Search keep separate tokens).

  /// Whether Discover/Search filters persist across launches.
  bool get rememberFilters => _readBool(_rememberFiltersKey, fallback: false);
  Future<void> setRememberFilters(bool value) =>
      _writeBool(_rememberFiltersKey, value);

  /// Tokens for the last Discover filter (see FeedFilter.toStorageTokens).
  List<String> get discoverFilterTokens => _readStringList(_discoverFilterKey);
  Future<void> setDiscoverFilterTokens(List<String> value) =>
      _writeStringList(_discoverFilterKey, value);

  /// Tokens for the last Search filter.
  List<String> get searchFilterTokens => _readStringList(_searchFilterKey);
  Future<void> setSearchFilterTokens(List<String> value) =>
      _writeStringList(_searchFilterKey, value);

  /// Forgets both remembered filters.
  Future<void> clearRememberedFilters() => _persist((preferences) async {
    await preferences.remove(_discoverFilterKey);
    await preferences.remove(_searchFilterKey);
  });

  /// Reverts to the default `Pictures/<app folder>` destination.
  Future<void> clearDownloadDestination() async {
    if (_preferences == null) return;
    await _persist((preferences) async {
      await preferences.remove(_downloadTreeUriKey);
      await preferences.remove(_downloadParentLabelKey);
    });
  }
}

/// Which brightness source drives the app theme.
enum AppThemeMode { system, light, dark }

extension AppThemeModeX on AppThemeMode {
  static AppThemeMode fromStorageName(String? name) =>
      AppThemeMode.values.firstWhere(
        (mode) => mode.name == name,
        orElse: () => AppThemeMode.system,
      );
}
