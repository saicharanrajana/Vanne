import 'package:wallhaven_client/wallhaven_client.dart';

import '../../shared/utils/color_display.dart';
import '../domain/feed_filter.dart';
import 'collection_entry.dart';

/// Saved search a collection stands for; compare this, not the display name.
/// Only search-neutral differences are folded. Query case is verbatim.
final class CollectionSearchDefinition {
  final String query;
  final FeedFilter filter;
  final Set<String> colors;

  CollectionSearchDefinition._({
    required this.query,
    required this.filter,
    required this.colors,
  });

  factory CollectionSearchDefinition({
    required String query,
    FeedFilter filter = const FeedFilter(),
    Iterable<String> colors = const [],
    Iterable<WallhavenCategory>? categories,
  }) {
    final suppliedCategories = categories?.toSet();
    final effectiveCategories =
        suppliedCategories == null || suppliedCategories.isEmpty
        ? filter.categories
        : suppliedCategories;
    return CollectionSearchDefinition._(
      query: _normalizeQuery(query),
      filter: _normalizeFilter(
        filter,
        effectiveCategories: effectiveCategories,
      ),
      colors: Set.unmodifiable(_normalizeColors(colors)),
    );
  }

  /// Definition [entry] was saved with.
  factory CollectionSearchDefinition.of(CollectionEntry entry) =>
      CollectionSearchDefinition(
        query: entry.query,
        filter: entry.filter,
        categories: entry.kinds,
        colors: entry.colors,
      );

  /// Origin a fresh save of this definition would record.
  CollectionOrigin get impliedOrigin =>
      colors.isEmpty ? CollectionOrigin.tag : CollectionOrigin.color;

  /// Whether [entry] saves exactly this definition.
  bool matches(CollectionEntry entry) =>
      CollectionSearchDefinition.of(entry) == this;

  static final _whitespacePattern = RegExp(r'\s+');

  static String _normalizeQuery(String raw) =>
      raw.trim().replaceAll(_whitespacePattern, ' ');

  static FeedFilter _normalizeFilter(
    FeedFilter filter, {
    required Set<WallhavenCategory> effectiveCategories,
  }) {
    final resolution = filter.minResolution?.trim();
    return FeedFilter(
      sorting: filter.sorting,
      // Only popular uses the range; drop it otherwise.
      topRange: filter.sorting == FeedSorting.popular ? filter.topRange : null,
      minResolution: (resolution == null || resolution.isEmpty)
          ? null
          : resolution,
      categories: Set.unmodifiable(effectiveCategories),
    );
  }

  static Set<String> _normalizeColors(Iterable<String> raw) {
    final normalized = <String>{};
    for (final value in raw) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) continue;
      // Keep unparseable values verbatim so identical junk still compares equal.
      normalized.add(ColorDisplay.normalizedHex(trimmed) ?? trimmed);
    }
    return normalized;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CollectionSearchDefinition &&
          other.query == query &&
          other.filter == filter &&
          other.colors.length == colors.length &&
          other.colors.containsAll(colors);

  @override
  int get hashCode =>
      Object.hash(query, filter, Object.hashAllUnordered(colors));

  @override
  String toString() =>
      'CollectionSearchDefinition(query: $query, '
      'filter: ${filter.summary}, colors: $colors)';
}
