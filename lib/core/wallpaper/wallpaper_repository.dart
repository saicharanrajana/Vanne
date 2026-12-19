import 'package:signals/signals.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../storage/settings_store.dart';
import '../domain/feed_filter.dart';
import '../errors/error_messages.dart';
import '../security/api_key_store.dart';

/// Facade over the Wallhaven client: API key, content policy, request filters.
/// Portrait-only is always on.
class WallpaperRepository {
  final WallhavenClient client;
  final SecureApiKeyStore keyStore;
  final SettingsStore settingsStore;

  WallpaperRepository({
    required this.client,
    required this.keyStore,
    required this.settingsStore,
  });

  // Counter (not bool) so consecutive policy changes are never coalesced.
  // Live feeds restart when it changes.
  final _policyRevision = signal(0);

  ReadonlySignal<int> get policyRevision => _policyRevision;

  void _incrementPolicyRevision() => _policyRevision.value++;

  /// Whether an API key is currently active.
  bool get isAuthenticated => client.apiKeyManager.isAuthenticated;

  bool get nsfwEnabled => settingsStore.nsfwEnabled;

  Set<String> get blockedTags => settingsStore.blockedTags;

  /// Loads the saved key into the client. Called once at startup.
  Future<void> restoreApiKey() async {
    final key = await keyStore.read();
    if (key != null && key.isNotEmpty) {
      client.apiKeyManager.setApiKey(key);
    }
  }

  /// Persists [apiKey] securely and activates it immediately.
  Future<void> saveApiKey(String apiKey) async {
    final previous = client.apiKeyManager.apiKey;
    await keyStore.save(apiKey);
    client.apiKeyManager.setApiKey(apiKey);
    if (previous != apiKey) _incrementPolicyRevision();
  }

  /// Removes the key and disables NSFW in one step.
  /// Writes the preference first, so a failed write leaves key/policy untouched.
  /// If restoring it also fails, bump policy (safe direction: NSFW off).
  Future<void> removeApiKey() async {
    final hadKey = client.apiKeyManager.apiKey != null;
    final hadNsfwEnabled = settingsStore.nsfwEnabled;

    if (hadNsfwEnabled) await _writeNsfwEnabled(false);
    try {
      await keyStore.delete();
    } catch (error, stackTrace) {
      if (hadNsfwEnabled) {
        try {
          await _writeNsfwEnabled(true);
        } catch (_) {
          _incrementPolicyRevision();
        }
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
    client.apiKeyManager.setApiKey(null);
    if (hadKey || hadNsfwEnabled) _incrementPolicyRevision();
  }

  /// Persists [enabled]; bumps policy only after it reaches storage.
  Future<void> setNsfwEnabled(bool enabled) async {
    if (settingsStore.nsfwEnabled == enabled) return;
    await _writeNsfwEnabled(enabled);
    _incrementPolicyRevision();
  }

  /// Persists [tags]; bumps policy only after they reach storage.
  Future<void> setBlockedTags(Set<String> tags) async {
    if (_sameTags(settingsStore.blockedTags, tags)) return;
    await _writeBlockedTags(tags);
    _incrementPolicyRevision();
  }

  // Tolerate a failed write that actually landed in the cache.
  Future<void> _writeNsfwEnabled(bool enabled) async {
    try {
      await settingsStore.setNsfwEnabled(enabled);
    } catch (error, stackTrace) {
      if (!_isStoredNsfwEnabled(enabled)) {
        Error.throwWithStackTrace(error, stackTrace);
      }
    }
  }

  /// Writes blocked tags, tolerating a failure that actually landed.
  Future<void> _writeBlockedTags(Set<String> tags) async {
    try {
      await settingsStore.setBlockedTags(tags);
    } catch (error, stackTrace) {
      if (!_storedTagsAre(tags)) {
        Error.throwWithStackTrace(error, stackTrace);
      }
    }
  }

  bool _isStoredNsfwEnabled(bool enabled) {
    try {
      return settingsStore.nsfwEnabled == enabled;
    } catch (_) {
      return false;
    }
  }

  bool _storedTagsAre(Set<String> tags) {
    try {
      return _sameTags(settingsStore.blockedTags, tags);
    } catch (_) {
      return false;
    }
  }

  static bool _sameTags(Set<String> firstTags, Set<String> secondTags) =>
      firstTags.length == secondTags.length &&
      firstTags.containsAll(secondTags);

  Set<String> _excludedTagsForRequest() => settingsStore.blockedTags;

  /// Search with global policy applied. NSFW without a key downgrades to
  /// SFW; [SearchOutcome.nsfwClamped] reports that.
  Future<SearchOutcome> search({
    String query = '',
    Set<WallhavenColor> colors = const {},
    FeedFilter filter = const FeedFilter(),
    int page = 1,
    String? seed,

    /// Bypasses the client response cache (explicit pull-to-refresh).
    bool forceRefresh = false,
  }) async {
    var purity = _purityForRequest();
    var isNsfwClamped = false;
    if (nsfwEnabled && !isAuthenticated) {
      purity = const {WallhavenPurity.sfw};
      isNsfwClamped = true;
    }
    try {
      final excludedTags = _excludedTagsForRequest();
      // The filter is the only category authority; there is no side
      // channel a caller can use to widen it behind the sheet's back.
      final effectiveCategories = filter.categories.isEmpty
          ? const {WallhavenCategory.general}
          : filter.categories;
      final fetched = await client.search(
        WallhavenSearchRequest(
          query: query.isEmpty ? null : query,
          categories: effectiveCategories,
          purity: purity,
          colors: colors,
          excludedTags: excludedTags,
          ratios: _ratiosForRequest(),
          sorting: filter.sorting.wire,
          topRange:
              filter.sorting == FeedSorting.popular && filter.topRange != null
              ? filter.topRange!.wire
              : null,
          minResolution: filter.minResolution,
          page: page,
          seed: seed,
        ),
        forceRefresh: forceRefresh,
      );
      // Safety net: an off-category item never reaches a feed, even if
      // the API or a cache path ignored the requested categories.
      final allowed = {
        for (final category in effectiveCategories)
          switch (category) {
            WallhavenCategory.general => Category.general,
            WallhavenCategory.anime => Category.anime,
            WallhavenCategory.people => Category.people,
          },
      };
      final kept = [
        for (final wallpaper in fetched.items)
          if (allowed.contains(wallpaper.category)) wallpaper,
      ];
      final result = kept.length == fetched.items.length
          ? fetched
          : PaginatedResult<Wallpaper>(items: kept, meta: fetched.meta);
      return SearchOutcome(page: result, nsfwClamped: isNsfwClamped);
    } on WallhavenException catch (error) {
      throw WallhavenUserException(describeWallhavenError(error));
    }
  }

  /// Always portrait (`h > w`).
  List<String> _ratiosForRequest() => const ['portrait'];

  Set<WallhavenPurity> _purityForRequest() {
    if (!nsfwEnabled) return const {WallhavenPurity.sfw};
    if (!isAuthenticated) return const {WallhavenPurity.sfw};
    return const {
      WallhavenPurity.sfw,
      WallhavenPurity.sketchy,
      WallhavenPurity.nsfw,
    };
  }

  /// Fetches wallpaper details; errors are pre-translated.
  Future<Wallpaper> wallpaperDetails(String id) async {
    try {
      return await client.wallpaper(id);
    } on WallhavenException catch (error) {
      throw WallhavenUserException(describeWallhavenError(error));
    }
  }
}

/// Result of a repository search.
final class SearchOutcome {
  final PaginatedResult<Wallpaper> page;

  /// True when NSFW could not be honored (no API key).
  final bool nsfwClamped;

  const SearchOutcome({required this.page, required this.nsfwClamped});
}

/// Wallhaven failure already translated for display.
final class WallhavenUserException implements Exception {
  final String message;
  const WallhavenUserException(this.message);
  @override
  String toString() => message;
}
