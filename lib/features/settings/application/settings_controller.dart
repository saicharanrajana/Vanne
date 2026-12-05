import 'package:signals/signals.dart';

import '../../../core/storage/settings_store.dart';
import '../../../core/wallpaper/wallpaper_repository.dart';

/// Reactive application settings. Every mutation persists immediately and
/// notifies watchers (theme, search behavior, content policy).
///
/// Writable state is private: callers observe the readonly signals and go
/// through the setters, which await persistence before publishing. A failed
/// write therefore leaves both the signal and storage on the last value that
/// actually persisted instead of showing a choice the disk never saw.
final class SettingsController {
  final SettingsStore _store;
  final WallpaperRepository _repository;

  final _dynamicColor = signal(true);
  final _pitchBlack = signal(false);
  final _themeMode = signal(AppThemeMode.system);
  final _nsfwEnabled = signal(false);
  final _blockedTags = signal(Set<String>.unmodifiable(<String>{}));
  final _hasApiKey = signal(false);

  /// Material You dynamic color enabled.
  ReadonlySignal<bool> get dynamicColor => _dynamicColor;

  /// True-black dark surfaces for AMOLED displays.
  ReadonlySignal<bool> get pitchBlack => _pitchBlack;

  /// Brightness source: system / light / dark.
  ReadonlySignal<AppThemeMode> get themeMode => _themeMode;

  /// NSFW content preference (requires an API key to take effect).
  ReadonlySignal<bool> get nsfwEnabled => _nsfwEnabled;

  /// Tags excluded from Wallhaven searches via `-tag` query tokens.
  ReadonlySignal<Set<String>> get blockedTags => _blockedTags;

  /// Whether a Wallhaven API key is currently configured.
  ReadonlySignal<bool> get hasApiKey => _hasApiKey;

  SettingsController(this._store, this._repository);

  /// Hydrates signals from persistence; call once during bootstrap.
  void restore() {
    batch(() {
      _dynamicColor.set(_store.dynamicColor);
      _pitchBlack.set(_store.pitchBlack);
      _themeMode.set(AppThemeModeX.fromStorageName(_store.themeModeName));
      _nsfwEnabled.set(_store.nsfwEnabled);
      _blockedTags.set(Set<String>.unmodifiable(_store.blockedTags));
      _hasApiKey.set(_repository.isAuthenticated);
    });
  }

  /// Persists the preference and publishes it only after the write succeeds.
  ///
  /// Returns `false` when storage rejected the write, so the caller can report
  /// it; the previous value remains live.
  Future<bool> setDynamicColor(bool value) async {
    final saved = await _persist(
      write: () => _store.setDynamicColor(value),
      stored: () => _store.dynamicColor == value,
    );
    if (!saved) return false;
    _dynamicColor.set(value);
    return true;
  }

  /// Persists the preference and publishes it only after the write succeeds.
  Future<bool> setPitchBlack(bool value) async {
    final saved = await _persist(
      write: () => _store.setPitchBlack(value),
      stored: () => _store.pitchBlack == value,
    );
    if (!saved) return false;
    _pitchBlack.set(value);
    return true;
  }

  /// Persists the preference and publishes it only after the write succeeds.
  Future<bool> setThemeMode(AppThemeMode mode) async {
    final saved = await _persist(
      write: () => _store.setThemeModeName(mode.name),
      stored: () => _store.themeModeName == mode.name,
    );
    if (!saved) return false;
    _themeMode.set(mode);
    return true;
  }

  /// Persists the NSFW preference; only reachable with an API key.
  ///
  /// The repository owns the content policy and bumps its revision only after
  /// the preference reached storage, so a failed write cannot restart feeds
  /// under a policy the disk never saw.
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

  /// Persists blocked tags as a normalized set.
  ///
  /// The write goes through the repository, which owns the content policy: it
  /// skips an unchanged set and bumps the policy revision otherwise, so live
  /// feeds restart exactly once per real change. Writing the store directly
  /// would persist the choice but leave every mounted feed on the old one.
  Future<bool> setBlockedTags(Set<String> value) async {
    final normalized = value
        .map(_normalizeTag)
        .where((s) => s.isNotEmpty)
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

  /// Parses raw multiline/comma-separated input and persists the result.
  Future<bool> saveBlockedTagsFromRaw(String raw) =>
      setBlockedTags(parseBlockedTags(raw));

  /// Parses Wallhaven tag list input: commas or new lines separated.
  static Set<String> parseBlockedTags(String raw) => raw
      .split(RegExp(r'[,\n]+'))
      .map(_normalizeTag)
      .where((s) => s.isNotEmpty)
      .where((s) => RegExp(r'^[a-z0-9_-]+$').hasMatch(s))
      .toSet();

  /// Serializes a tag set for editing: sorted, comma separated.
  static String serializeBlockedTags(Set<String> tags) {
    final sorted = tags.toList()..sort();
    return sorted.join(', ');
  }

  static String _normalizeTag(String tag) => tag.trim().toLowerCase();

  /// Runs [write] and reports whether the choice is now stored.
  ///
  /// Hive commits an in-memory write before compaction, so a put future can
  /// fail after the value already landed. Reading [stored] back tells the two
  /// failure shapes apart: a real rejection leaves the previous value, while a
  /// post-commit failure leaves the new one.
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

  /// Re-reads the content policy after a failed write. Storage may have
  /// rolled back an optimistic in-memory change, so the signals must follow
  /// it rather than keep a value the disk never accepted.
  void _syncContentPolicy() {
    try {
      _nsfwEnabled.set(_repository.nsfwEnabled);
      _blockedTags.set(Set<String>.unmodifiable(_repository.blockedTags));
    } catch (_) {
      // The store itself is unavailable; the last published values remain
      // the best-known good state.
    }
  }

  /// Saves a new API key securely; [nsfwEnabled] becomes enforceable.
  Future<void> saveApiKey(String key) async {
    try {
      await _repository.saveApiKey(key);
    } catch (_) {
      _hasApiKey.set(_repository.isAuthenticated);
      rethrow;
    }
    _hasApiKey.set(true);
  }

  /// Removes the API key and force-disables NSFW so no request can ever
  /// ask for it unauthenticated.
  Future<void> removeApiKey() async {
    try {
      await _repository.removeApiKey();
    } catch (_) {
      // The key may or may not have been deleted before a later write failed;
      // mirror the live repository state instead of assuming success.
      _hasApiKey.set(_repository.isAuthenticated);
      _syncContentPolicy();
      rethrow;
    }
    // The repository force-disabled the stored preference in the same step as
    // removing the key; mirror its state without a second write.
    _nsfwEnabled.set(false);
    _hasApiKey.set(false);
  }
}
