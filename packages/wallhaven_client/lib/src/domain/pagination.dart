/// Pagination metadata models for listing endpoints.
library;

/// One page of results. Pages are requested explicitly; nothing is
/// fetched ahead automatically.
class PaginatedResult<T> {
  final List<T> items;

  /// Page counters, query echo and random-search seed. Getters read here.
  final SearchMeta meta;

  const PaginatedResult({required this.items, required this.meta});

  int get currentPage => meta.currentPage;

  int get lastPage => meta.lastPage;

  int get perPage => meta.perPage;

  /// Absent from collection listings.
  int? get total => meta.total;

  /// Whether another page can be requested. An empty result set is always
  /// terminal regardless of metadata.
  bool get hasNextPage => currentPage < lastPage && items.isNotEmpty;

  @override
  String toString() =>
      'PaginatedResult<T>(page $currentPage/$lastPage, ${items.length} items)';
}

/// Query metadata echoed by listing endpoints.
final class SearchMeta {
  final int currentPage;
  final int lastPage;
  final int perPage;

  /// Absent from collection listings.
  final int? total;

  /// Free-text query echo, when applicable.
  final String? query;

  /// Structured echo of an exact-tag search (`id:123`).
  final ExactTagQuery? exactTagQuery;

  /// Seed passed between random-sort pages so results do not repeat.
  final String? seed;

  const SearchMeta({
    required this.currentPage,
    required this.lastPage,
    required this.perPage,
    this.total,
    this.query,
    this.exactTagQuery,
    this.seed,
  });
}

/// Structured echo of an exact-tag search: `{id: 123}` resolves to a tag.
final class ExactTagQuery {
  final int id;
  final String tag;

  const ExactTagQuery({required this.id, required this.tag});
}
