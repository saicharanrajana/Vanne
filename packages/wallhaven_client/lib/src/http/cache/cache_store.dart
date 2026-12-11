/// Cache for API responses. The default store keeps decoded JSON in
/// memory with a TTL; a persistent store can replace it.
library;

/// A cached response payload with its expiry instant.
final class CacheEntry {
  final int statusCode;

  /// Decoded JSON body (map or list).
  final Object? json;

  final DateTime expiresAt;

  const CacheEntry({
    required this.statusCode,
    required this.json,
    required this.expiresAt,
  });

  bool isExpiredAt(DateTime now) => !now.isBefore(expiresAt);
}

/// Storage contract for cached responses.
abstract interface class CacheStore {
  /// Returns the entry for [key] if present and not expired at [now].
  Future<CacheEntry?> get(String key, {required DateTime now});

  /// Stores [entry] under [key], replacing any previous value.
  Future<void> put(String key, CacheEntry entry);

  /// Drops [key]. Used for rejected responses, so retries do not replay
  /// them until the TTL ends.
  Future<void> remove(String key);

  /// Removes all entries (used by `close()`).
  Future<void> clear();
}

/// Default cap on cached responses.
const int _defaultMaxEntries = 100;

/// In-memory store. Entries expire on [get]; beyond [maxEntries], the
/// least recently used entry is evicted.
final class InMemoryCacheStore implements CacheStore {
  InMemoryCacheStore({int maxEntries = _defaultMaxEntries})
    : maxEntries = maxEntries < 1 ? 1 : maxEntries;

  /// Maximum number of entries retained; LRU-evicted beyond this.
  final int maxEntries;

  // Insertion-ordered LRU: reads move a key to the end, so the first is LRU.
  final Map<String, CacheEntry> _entries = <String, CacheEntry>{};

  @override
  Future<CacheEntry?> get(String key, {required DateTime now}) async {
    final entry = _entries.remove(key);
    if (entry == null) return null;
    if (entry.isExpiredAt(now)) return null;
    _entries[key] = entry; // touch → most recently used position
    return entry;
  }

  @override
  Future<void> put(String key, CacheEntry entry) async {
    _entries.remove(key);
    while (_entries.length >= maxEntries) {
      _entries.remove(_entries.keys.first);
    }
    _entries[key] = entry;
  }

  @override
  Future<void> remove(String key) async {
    _entries.remove(key);
  }

  @override
  Future<void> clear() async {
    _entries.clear();
  }
}
