/// Pagination/query metadata attached to listing responses (`meta`).
library;

import 'json_fields.dart';

final class SearchMetaDto {
  final int currentPage;
  final int lastPage;
  final int perPage;

  /// Absent from some listings (e.g. collection listings).
  final int? total;

  /// Query string, or `{id, tag}` for exact-tag searches. The mapper
  /// turns it into typed values.
  final Object? query;

  /// Random-sort seed; pass it to the next page request.
  final String? seed;

  const SearchMetaDto({
    required this.currentPage,
    required this.lastPage,
    required this.perPage,
    this.total,
    this.query,
    this.seed,
  });

  factory SearchMetaDto.fromJson(Map<String, dynamic> json) => SearchMetaDto(
    currentPage: parseIntField(json['current_page']) ?? 1,
    lastPage: parseIntField(json['last_page']) ?? 0,
    perPage: parseIntField(json['per_page']) ?? 24,
    total: parseIntField(json['total']),
    query: json['query'],
    seed: parseStringField(json['seed']),
  );
}
