import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

part 'app_database.g.dart';

/// JSON-text converter for string lists. Malformed payloads read as empty.
final class StringListConverter extends TypeConverter<List<String>, String> {
  const StringListConverter();

  @override
  List<String> fromSql(String fromDb) {
    try {
      final decoded = jsonDecode(fromDb);
      return decoded is List
          ? decoded.whereType<String>().toList(growable: false)
          : const [];
    } catch (_) {
      return const [];
    }
  }

  @override
  String toSql(List<String> value) => jsonEncode(value);
}

/// JSON-text converter for `WallhavenCategory` lists (collection kinds).
final class CategoryListConverter
    extends TypeConverter<List<WallhavenCategory>, String> {
  const CategoryListConverter();

  @override
  List<WallhavenCategory> fromSql(String fromDb) {
    try {
      final decoded = jsonDecode(fromDb);
      if (decoded is! List) return const [];
      return [
        for (final rawValue in decoded)
          if (rawValue is String) ?_categoryByName(rawValue),
      ];
    } catch (_) {
      return const [];
    }
  }

  @override
  String toSql(List<WallhavenCategory> value) =>
      jsonEncode([for (final category in value) category.name]);

  static WallhavenCategory? _categoryByName(String name) {
    try {
      return WallhavenCategory.values.byName(name);
    } catch (_) {
      return null;
    }
  }
}

/// JSON-text converter for category sets. Empty payload means empty set.
final class CategorySetConverter
    extends TypeConverter<Set<WallhavenCategory>, String> {
  const CategorySetConverter();

  @override
  Set<WallhavenCategory> fromSql(String fromDb) {
    try {
      final decoded = jsonDecode(fromDb);
      if (decoded is! List) return const {};
      return {
        for (final rawValue in decoded)
          if (rawValue is String)
            ?CategoryListConverter._categoryByName(rawValue),
      };
    } catch (_) {
      return const {};
    }
  }

  @override
  String toSql(Set<WallhavenCategory> value) =>
      jsonEncode([for (final category in value) category.name]);
}

/// Persisted favorites. [seq] doubles as insertion order.
/// Timestamps are epoch micros to preserve exact values.
@DataClassName('FavoriteRow')
class FavoriteWallpapers extends Table {
  IntColumn get seq => integer().autoIncrement()();

  TextColumn get wallpaperId => text().unique()();

  TextColumn get pageUrl => text()();

  TextColumn get imageUrl => text()();

  TextColumn get thumbnailUrl => text().nullable()();

  IntColumn get width => integer()();

  IntColumn get height => integer()();

  TextColumn get resolution => text()();

  TextColumn get ratio => text()();

  IntColumn get fileSizeBytes => integer()();

  TextColumn get fileType => text()();

  IntColumn get createdAtMicros => integer().nullable()();
}

/// Persisted collections. Order is [sortPosition], written with the row.
/// Enum fields are stored as names; list fields use JSON converters.
@DataClassName('CollectionRow')
class Collections extends Table {
  TextColumn get id => text()();

  TextColumn get name => text()();

  TextColumn get query => text()();

  TextColumn get kinds => text()
      .map(const CategoryListConverter())
      .withDefault(const Constant('[]'))();

  TextColumn get sorting => text().withDefault(const Constant('newest'))();

  TextColumn get topRange => text().nullable()();

  TextColumn get minResolution => text().nullable()();

  TextColumn get categories => text()
      .map(const CategorySetConverter())
      .withDefault(const Constant('[]'))();

  TextColumn get colors => text()
      .map(const StringListConverter())
      .withDefault(const Constant('[]'))();

  TextColumn get coverUrl => text().nullable()();

  TextColumn get coverAsset => text().nullable()();

  TextColumn get coverColors => text()
      .map(const StringListConverter())
      .withDefault(const Constant('[]'))();

  TextColumn get origin => text().withDefault(const Constant('unknown'))();

  IntColumn get createdAtMicros => integer()();

  IntColumn get sortPosition => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Drift database: favorites and collections only.
/// Settings and the API key live elsewhere.
@DriftDatabase(tables: [FavoriteWallpapers, Collections])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

  static QueryExecutor _openConnection() {
    return driftDatabase(
      name: 'vanne',
      native: const DriftNativeOptions(
        databaseDirectory: getApplicationSupportDirectory,
      ),
    );
  }
}
