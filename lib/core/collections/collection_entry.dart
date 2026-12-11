import 'package:wallhaven_client/wallhaven_client.dart';

import '../../shared/utils/display_title.dart';
import '../domain/feed_filter.dart';

/// Where a saved collection came from.
///
/// Bookmarking a tag grid and bookmarking a colour grid both produce a
/// collection whose shape alone cannot be told apart reliably: an old manual
/// collection could also be a query with no colours. The origin is therefore
/// recorded at creation time instead of inferred.
///
/// [unknown] is the backward-compatible default for rows written before this
/// field existed. Those entries are preserved like any other collection but
/// never treated as tags, because their query may be an arbitrary Wallhaven
/// search expression (`like:abc123`) rather than a tag.
enum CollectionOrigin {
  /// Saved from a tag grid: [CollectionEntry.query] is the tag term.
  tag,

  /// Saved from a colour grid: [CollectionEntry.colors] holds the hex codes.
  color,

  /// Legacy row with no recorded origin. Never offered as a tag filter.
  unknown;

  /// Decodes [raw], falling back to [unknown] for absent or unknown values.
  static CollectionOrigin fromName(Object? raw) {
    for (final origin in values) {
      if (origin.name == raw) return origin;
    }
    return unknown;
  }
}

/// Locally-persisted collection — a named shortcut to a Wallhaven search.
///
/// Mirrors `FavoriteWallpaper` persistence: a typed Drift row. `kinds` are
/// Wallhaven category buckets (empty = all).
final class CollectionEntry {
  final String id;
  final String name;
  final String query;
  final List<WallhavenCategory> kinds;
  final FeedFilter filter;
  final List<String> colors;

  /// Snapshot of the first wallpaper thumbnail when the user bookmarked the
  /// query. Stable afterwards; never refreshed by sorting or reopening.
  final String? coverUrl;

  /// Bundled cover for curated seeds. User-created collections use
  /// [coverUrl] instead.
  final String? coverAsset;

  /// Palette of the wallpaper that supplied [coverUrl], most common colour
  /// first, as normalized `#RRGGBB` values.
  ///
  /// Presentation only: it tints the cover's selection stroke and must never
  /// be confused with [colors], which is part of the saved search. Empty for
  /// rows saved before the field existed and for covers that could not be
  /// sampled.
  final List<String> coverColors;

  /// Where this collection was saved from. Legacy rows decode as
  /// [CollectionOrigin.unknown].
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

  /// Whether this collection may contribute its [query] as a tag filter.
  ///
  /// Only positively classified tag collections qualify. A colour collection
  /// has no tag term, and a legacy [CollectionOrigin.unknown] row may hold an
  /// arbitrary search expression, so neither is offered as a tag.
  bool get isTagCollection =>
      origin == CollectionOrigin.tag && query.trim().isNotEmpty;

  /// Whether this collection may contribute its [colors] as a colour filter.
  ///
  /// The mirror of [isTagCollection]: only positively classified colour
  /// collections qualify, so a legacy row of unknown origin is never treated
  /// as one from the shape of its fields alone.
  bool get isColorCollection =>
      origin == CollectionOrigin.color && colors.isNotEmpty;

  /// Returns a copy with cover metadata or origin replaced. A null argument
  /// keeps the current value; cover updates never clear an existing cover.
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

  /// Display name in Pascal casing per word, e.g. `dark minimal` →
  /// `Dark Minimal`. Storage keeps the raw input; only presentation cases.
  /// Hex names (`#RRGGBB`) are returned verbatim uppercased so `#ff0000`
  /// does not become `#Ff0000`.
  String get displayName => formatDisplayTitle(name);
}
