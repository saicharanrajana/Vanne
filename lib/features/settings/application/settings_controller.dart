import 'package:signals/signals.dart';

import '../../../core/storage/settings_store.dart';
import '../../../core/wallpaper/wallpaper_repository.dart';

/// Reactive settings. Setters persist before publishing, so a failed
/// write leaves the signal and storage on the last persisted value.
final class SettingsController {
  final SettingsStore _settingsStore;
  final WallpaperRepository _repository;

  final _dynamicColor = signal(false);
  final _pitchBlack = signal(false);
  final _themeMode = signal(AppThemeMode.system);
  final _nsfwEnabled = signal(false);
  final _rememberFilters = signal(false);
  final _blockedTags = signal(Set<String>.unmodifiable(<String>{}));
  final _hasApiKey = signal(false);

  /// Dynamic color enabled.
  ReadonlySignal<bool> get dynamicColor => _dynamicColor;

  /// True-black dark surfaces.
  ReadonlySignal<bool> get pitchBlack => _pitchBlack;

  /// System / light / dark.
  ReadonlySignal<AppThemeMode> get themeMode => _themeMode;

  /// NSFW preference; needs an API key to take effect.
  ReadonlySignal<bool> get nsfwEnabled => _nsfwEnabled;

  /// Whether Discover/Search filters persist across launches.
  ReadonlySignal<bool> get rememberFilters => _rememberFilters;

  /// Tags excluded from searches via `-tag` tokens.
  ReadonlySignal<Set<String>> get blockedTags => _blockedTags;

  /// Whether an API key is configured.
  ReadonlySignal<bool> get hasApiKey => _hasApiKey;

  SettingsController(this._settingsStore, this._repository);

  /// Loads persisted values; call once at bootstrap.
  void restore() {
    batch(() {
      _dynamicColor.set(_settingsStore.dynamicColor);
      _pitchBlack.set(_settingsStore.pitchBlack);
      _themeMode.set(
        AppThemeModeX.fromStorageName(_settingsStore.themeModeName),
      );
      _nsfwEnabled.set(_settingsStore.nsfwEnabled);
      _rememberFilters.set(_settingsStore.rememberFilters);
      _blockedTags.set(Set<String>.unmodifiable(_settingsStore.blockedTags));
      _hasApiKey.set(_repository.isAuthenticated);
    });
  }

  /// Persists, then publishes. Returns false when the write failed.
  Future<bool> setDynamicColor(bool value) async {
    final saved = await _persist(
      write: () => _settingsStore.setDynamicColor(value),
      stored: () => _settingsStore.dynamicColor == value,
    );
    if (!saved) return false;
    _dynamicColor.set(value);
    return true;
  }

  /// Persists, then publishes.
  Future<bool> setPitchBlack(bool value) async {
    final saved = await _persist(
      write: () => _settingsStore.setPitchBlack(value),
      stored: () => _settingsStore.pitchBlack == value,
    );
    if (!saved) return false;
    _pitchBlack.set(value);
    return true;
  }

  /// Persists, then publishes.
  Future<bool> setThemeMode(AppThemeMode mode) async {
    final saved = await _persist(
      write: () => _settingsStore.setThemeModeName(mode.name),
      stored: () => _settingsStore.themeModeName == mode.name,
    );
    if (!saved) return false;
    _themeMode.set(mode);
    return true;
  }

  /// Persists NSFW; only reachable with an API key.
  /// Repository bumps its policy revision only after the write lands.
  Future<bool> setNsfwEnabled(bool value) async {
    final saved = await _persist(
      write: () => _repository.setNsfwEnabled(value),
      stored: () => _repository.nsfwEnabled == value,
    );
    if (!saved) {
      _syncContentPolicy();
      return false;
    }
    _nsfwEnabled.set(value);
    return true;
  }

  /// Persists the remember-filters preference. Turning it off also
  /// clears both stored filters in the same write, so a later re-enable
  /// cannot resurrect stale choices.
  Future<bool> setRememberFilters(bool value) async {
    final saved = await _persist(
      write: () async {
        await _settingsStore.setRememberFilters(value);
        if (!value) await _settingsStore.clearRememberedFilters();
      },
      stored: () =>
          _settingsStore.rememberFilters == value &&
          (value ||
              (_settingsStore.discoverFilterTokens.isEmpty &&
                  _settingsStore.searchFilterTokens.isEmpty)),
    );
    if (!saved) return false;
    _rememberFilters.set(value);
    return true;
  }

  /// Persists blocked tags (normalized) via the repository, which owns
  /// the content policy and restarts feeds once per real change.
  Future<bool> setBlockedTags(Set<String> value) async {
    final normalized = value
        .map(_normalizeTag)
        .where((tag) => tag.isNotEmpty)
        .toSet();
    final saved = await _persist(
      write: () => _repository.setBlockedTags(normalized),
      stored: () {
        final stored = _repository.blockedTags;
        return stored.length == normalized.length &&
            stored.containsAll(normalized);
      },
    );
    if (!saved) {
      _syncContentPolicy();
      return false;
    }
    _blockedTags.set(Set<String>.unmodifiable(normalized));
    return true;
  }

  /// Parses comma/newline input and persists it.
  Future<bool> saveBlockedTagsFromRaw(String raw) =>
      setBlockedTags(parseBlockedTags(raw));

  /// Parses comma- or newline-separated tags.
  static Set<String> parseBlockedTags(String raw) => raw
      .split(RegExp(r'[,\n]+'))
      .map(_normalizeTag)
      .where((tag) => tag.isNotEmpty)
      .where((tag) => RegExp(r'^[a-z0-9_-]+$').hasMatch(tag))
      .toSet();

  /// Serializes tags sorted, for editing.
  static String serializeBlockedTags(Set<String> tags) {
    final sorted = tags.toList()..sort();
    return sorted.join(', ');
  }

  static String _normalizeTag(String tag) => tag.trim().toLowerCase();

  /// Runs [write]; on failure, checks [stored] because a value can land
  /// in cache even when its write future then fails.
  Future<bool> _persist({
    required Future<void> Function() write,
    required bool Function() stored,
  }) async {
    try {
      await write();
      return true;
    } catch (_) {
      try {
        return stored();
      } catch (_) {
        return false;
      }
    }
  }

  /// Re-reads the policy after a failed write, so signals follow storage.
  void _syncContentPolicy() {
    try {
      _nsfwEnabled.set(_repository.nsfwEnabled);
      _blockedTags.set(Set<String>.unmodifiable(_repository.blockedTags));
    } catch (_) {
      // Store unavailable; keep the last published values.
    }
  }

  /// Saves an API key securely.
  Future<void> saveApiKey(String key) async {
    try {
      await _repository.saveApiKey(key);
    } catch (_) {
      _hasApiKey.set(_repository.isAuthenticated);
      rethrow;
    }
    _hasApiKey.set(true);
  }

  /// Removes the API key and force-disables NSFW.
  Future<void> removeApiKey() async {
    try {
      await _repository.removeApiKey();
    } catch (_) {
      // Key may or may not be deleted; mirror live repository state.
      _hasApiKey.set(_repository.isAuthenticated);
      _syncContentPolicy();
      rethrow;
    }
    // Repository already force-disabled NSFW with the key removal.
    _nsfwEnabled.set(false);
    _hasApiKey.set(false);
  }
}
