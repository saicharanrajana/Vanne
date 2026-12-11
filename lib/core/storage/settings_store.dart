import 'package:shared_preferences/shared_preferences.dart';

/// Plain app-settings store backed by SharedPreferences.
///
/// Only non-secret preferences live here. The API key must NEVER be written to
/// this store — it belongs in [SecureApiKeyStore].
///
/// The store uses `SharedPreferencesWithCache`: values are loaded once in
/// [open], after which reads are synchronous (so callers such as
/// `WallpaperRepository` can read policy synchronously per request) and
/// writes update the cache immediately while their futures complete with the
/// platform write. There is a single writer of these keys in a single
/// engine, so the cache cannot go stale behind our backs.
final class SettingsStore {
  static const _nsfwKey = 'nsfw_enabled';
  static const _dynamicColorKey = 'dynamic_color';
  static const _pitchBlackKey = 'pitch_black';
  static const _themeModeKey = 'theme_mode';
  static const _blockedTagsKey = 'wallhaven_tag_blacklist';
  static const _downloadTreeUriKey = 'downloads_tree_uri';
  static const _downloadParentLabelKey = 'downloads_parent_label';

  /// Every key this store may touch. `SharedPreferencesWithCache` rejects any
  /// key outside its allowlist, so this set is the single registry: adding a
  /// setting means adding its constant here too.
  static const _allKeys = <String>{
    _nsfwKey,
    _dynamicColorKey,
    _pitchBlackKey,
    _themeModeKey,
    _blockedTagsKey,
    _downloadTreeUriKey,
    _downloadParentLabelKey,
  };

  SharedPreferencesWithCache? _prefs;

  /// Loads the preferences cache; call once during bootstrap before use.
  Future<void> open() async {
    _prefs ??= await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: _allKeys,
      ),
    );
  }

  SharedPreferencesWithCache get _requirePrefs {
    final prefs = _prefs;
    if (prefs == null) {
      throw StateError('SettingsStore.open() must be called before writing');
    }
    return prefs;
  }

  /// Reads a persisted bool. A value of any other type is treated as absent:
  /// local storage is untrusted input and must never abort startup. Values are
  /// read through the untyped cache getter (not `getBool`) precisely so a
  /// wrongly-typed entry falls back instead of throwing.
  bool _readBool(String key, {required bool fallback}) {
    final raw = _prefs?.get(key);
    return raw is bool ? raw : fallback;
  }

  /// Runs [operation] against the preferences, rolling the in-memory cache
  /// back to the platform values if the platform write rejects.
  ///
  /// `SharedPreferencesWithCache` updates its cache before awaiting the
  /// platform write, so a rejected write would otherwise leave the cache (and
  /// every synchronous getter) claiming a value the disk never accepted.
  /// Reloading on failure restores the last persisted state: a failed write
  /// changes neither the cache nor the disk. Callers distinguish rejection
  /// from post-commit failure by reading the getters back, so this rollback
  /// is what keeps that contract honest.
  Future<void> _persist(
    Future<void> Function(SharedPreferencesWithCache prefs) operation,
  ) async {
    final prefs = _requirePrefs;
    try {
      await operation(prefs);
    } catch (_) {
      try {
        await prefs.reloadCache();
      } catch (_) {
        // The cache may stay ahead of the platform if even the reload
        // fails; the original write error is still the one to report.
      }
      rethrow;
    }
  }

  Future<void> _writeBool(String key, bool value) =>
      _persist((prefs) => prefs.setBool(key, value));

  String? _readString(String key) {
    final raw = _prefs?.get(key);
    return raw is String ? raw : null;
  }

  List<String> _readStringList(String key) {
    final raw = _prefs?.get(key);
    if (raw is List) return raw.whereType<String>().toList();
    return const [];
  }

  Future<void> _writeStringList(String key, List<String> value) =>
      _persist((prefs) => prefs.setStringList(key, value));

  Future<void> _writeString(String key, String value) =>
      _persist((prefs) => prefs.setString(key, value));

  // -- Content --------------------------------------------------------------

  /// Whether the user opted into NSFW results. Defaults to `false`.
  /// Including NSFW requires an API key at request time.
  bool get nsfwEnabled => _readBool(_nsfwKey, fallback: false);
  Future<void> setNsfwEnabled(bool value) => _writeBool(_nsfwKey, value);

  /// Tags whose wallpapers should be excluded via `-tag` in Wallhaven queries.
  /// Stored as normalized lower-case tag names.
  Set<String> get blockedTags {
    final raw = _readStringList(_blockedTagsKey);
    return raw.map(_normalizeBlockedTag).where((s) => s.isNotEmpty).toSet();
  }

  Future<void> setBlockedTags(Set<String> value) {
    final normalized =
        value.map(_normalizeBlockedTag).where((s) => s.isNotEmpty).toList()
          ..sort();
    return _writeStringList(_blockedTagsKey, normalized);
  }

  static String _normalizeBlockedTag(String tag) => tag.trim().toLowerCase();

  // -- Appearance -----------------------------------------------------------

  /// Whether Android 12+ dynamic color (Material You) drives the palette.
  /// Defaults to `true`; the teal seed is always the graceful fallback.
  bool get dynamicColor => _readBool(_dynamicColorKey, fallback: true);
  Future<void> setDynamicColor(bool value) =>
      _writeBool(_dynamicColorKey, value);

  /// Whether dark-theme surfaces collapse to true black (AMOLED).
  /// Meaningful only when the effective theme is dark.
  bool get pitchBlack => _readBool(_pitchBlackKey, fallback: false);
  Future<void> setPitchBlack(bool value) => _writeBool(_pitchBlackKey, value);

  /// Persisted [AppThemeMode] name: `system`, `light`, or `dark`.
  String get themeModeName => _readString(_themeModeKey) ?? 'system';

  Future<void> setThemeModeName(String value) =>
      _writeString(_themeModeKey, value);

  // -- Downloads ------------------------------------------------------------

  /// Persisted tree URI of the user-chosen download parent, if any.
  ///
  /// The OS owns the grant itself; this is the app's single record of which
  /// tree to write into. `null` means the default `Pictures/<app folder>`.
  String? get downloadTreeUri {
    final raw = _readString(_downloadTreeUriKey);
    return raw != null && raw.isNotEmpty ? raw : null;
  }

  /// Display name of the chosen parent folder (provider-reported, not a
  /// filesystem path).
  String? get downloadParentLabel {
    final raw = _readString(_downloadParentLabelKey);
    return raw != null && raw.isNotEmpty ? raw : null;
  }

  /// Stores the destination pair: both keys are written together, and a
  /// half-written pair is ignored on read.
  Future<void> setDownloadDestination({
    required String treeUri,
    required String parentLabel,
  }) async {
    if (_prefs == null) return;
    await _persist((prefs) async {
      await prefs.setString(_downloadTreeUriKey, treeUri);
      await prefs.setString(_downloadParentLabelKey, parentLabel);
    });
  }

  /// Reverts to the default `Pictures/<app folder>` destination.
  Future<void> clearDownloadDestination() async {
    if (_prefs == null) return;
    await _persist((prefs) async {
      await prefs.remove(_downloadTreeUriKey);
      await prefs.remove(_downloadParentLabelKey);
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
