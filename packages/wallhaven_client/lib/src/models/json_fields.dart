/// JSON parsing helpers for DTOs. Wallhaven sends loose types (numbers as
/// strings, timestamps without a timezone); these absorb that here.
library;

import 'package:meta/meta.dart';

/// Parses an int that Wallhaven may deliver as int or numeric string.
@internal
int? parseIntField(Object? value) {
  if (value is int) return value;
  if (value is num && value.isFinite) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

/// Parses a bool delivered as bool, 0/1 number, or '0'/'1' string.
@internal
bool? parseBoolField(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    if (value == '1') return true;
    if (value == '0') return false;
  }
  return null;
}

/// Parses timestamps like `"2018-10-31 01:23:10"` as UTC. Null if
/// missing or unparseable.
@internal
DateTime? parseTimestamp(Object? value) {
  if (value is! String || value.isEmpty) return null;
  // Add 'T' and 'Z' so DateTime.parse accepts it as UTC.
  final normalized = '${value.replaceFirst(' ', 'T')}Z';
  return DateTime.tryParse(normalized)?.toUtc();
}

/// Parses a string, else null. A wrong-typed value must degrade to the
/// field default, not throw past the client's typed errors.
@internal
String? parseStringField(Object? value) => value is String ? value : null;

/// Parses a list of strings, skipping entries that are not strings.
@internal
List<String> parseStringListField(Object? value) => value is List<dynamic>
    ? <String>[
        for (final item in value)
          if (item is String) item,
      ]
    : const <String>[];

/// Parses an object field, returning `null` when absent or not an object.
@internal
Map<String, dynamic>? parseObjectField(Object? value) =>
    value is Map<String, dynamic> ? value : null;

/// Parses a list of JSON objects, skipping entries that are not objects.
@internal
List<Map<String, dynamic>> parseObjectListField(Object? value) =>
    value is List<dynamic>
    ? <Map<String, dynamic>>[
        for (final item in value)
          if (item is Map<String, dynamic>) item,
      ]
    : const <Map<String, dynamic>>[];
