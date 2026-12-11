/// Thumbnail URLs as returned under `thumbs`.
library;

import 'json_fields.dart';

/// Thumbnail URLs for a wallpaper, as delivered by the API.
final class ThumbsDto {
  final String? large;
  final String? original;
  final String? small;

  const ThumbsDto({this.large, this.original, this.small});

  /// Tolerant parse: missing/non-string keys give null. Use these URLs as
  /// sent; never rebuild them.
  factory ThumbsDto.fromJson(Map<String, dynamic> json) => ThumbsDto(
    large: parseStringField(json['large']),
    original: parseStringField(json['original']),
    small: parseStringField(json['small']),
  );
}
