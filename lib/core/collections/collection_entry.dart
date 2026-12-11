import 'package:wallhaven_client/wallhaven_client.dart';

import '../../shared/utils/display_title.dart';
import '../domain/feed_filter.dart';

/// Where a collection came from, recorded at creation (shape alone is ambiguous).
/// [unknown] is the legacy default and is never treated as a tag.
enum CollectionOrigin {
  tag,
  color,
  unknown;

  /// Decodes [raw], falling back to [unknown].
  static CollectionOrigin fromName(Object? raw) {
    for (final origin in values) {
      if (origin.name == raw) return origin;
    }
    return unknown;
  }
}

/// Persisted collection: a named shortcut to a Wallhaven search.
final class CollectionEntry {
  final String id;
  final String name;
  final String query;
  final List<WallhavenCategory> kinds;
  final FeedFilter filter;
  final List<String> colors;

  /// Cover thumbnail at save time; stable afterwards.
  final String? coverUrl;

  /// Bundled cover for curated seeds.
  final String? coverAsset;

  /// Cover palette for presentation only; not part of the saved search
  /// ([colors] is). Empty when unavailable.
  final List<String> coverColors;

  final CollectionOrigin origin;

  final DateTime createdAt;

  const CollectionEntry({
    required this.id,
    required this.name,
    required this.query,
    this.kinds = const [],
    this.filter = const FeedFilter(),
    this.colors = const [],
    this.coverUrl,
    this.coverAsset,
    this.coverColors = const [],
    this.origin = CollectionOrigin.unknown,
    required this.createdAt,
  });

  /// Only positively classified tag collections qualify.
  bool get isTagCollection =>
      origin == CollectionOrigin.tag && query.trim().isNotEmpty;

  /// Only positively classified colour collections qualify.
  bool get isColorCollection =>
      origin == CollectionOrigin.color && colors.isNotEmpty;

  /// Copy with cover/origin replaced. Null keeps current; never clears a cover.
  CollectionEntry copyWith({
    String? coverUrl,
    String? coverAsset,
    List<String>? coverColors,
    CollectionOrigin? origin,
  }) => CollectionEntry(
    id: id,
    name: name,
    query: query,
    kinds: kinds,
    filter: filter,
    colors: colors,
    coverUrl: coverUrl ?? this.coverUrl,
    coverAsset: coverAsset ?? this.coverAsset,
    coverColors: coverColors ?? this.coverColors,
    origin: origin ?? this.origin,
    createdAt: createdAt,
  );

  /// Display name; storage keeps the raw input.
  String get displayName => formatDisplayTitle(name);
}
