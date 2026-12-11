import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

part 'app_database.g.dart';

/// JSON-text converter for plain string lists (collection colors, cover palette).
///
/// Decoding is defensive — a malformed payload reads as an empty list rather
/// than throwing. Rows are well-formed by construction (only this app writes
/// them), so this is belt-and-braces.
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
        for (final raw in decoded)
          if (raw is String) ?_categoryByName(raw),
      ];
    } catch (_) {
      return const [];
    }
  }

  @override
  String toSql(List<WallhavenCategory> value) =>
      jsonEncode([for (final c in value) c.name]);

  static WallhavenCategory? _categoryByName(String name) {
    try {
      return WallhavenCategory.values.byName(name);
    } catch (_) {
      return null;
    }
  }
}

/// JSON-text converter for `WallhavenCategory` sets (feed-filter categories).
///
/// An empty payload decodes to an empty set, preserving the all-off bitfield
/// semantics the previous JSON rows had.
final class CategorySetConverter
    extends TypeConverter<Set<WallhavenCategory>, String> {
  const CategorySetConverter();

  @override
  Set<WallhavenCategory> fromSql(String fromDb) {
    try {
      final decoded = jsonDecode(fromDb);
      if (decoded is! List) return const {};
      return {
        for (final raw in decoded)
          if (raw is String) ?CategoryListConverter._categoryByName(raw),
      };
    } catch (_) {
      return const {};
    }
  }

  @override
  String toSql(Set<WallhavenCategory> value) =>
      jsonEncode([for (final c in value) c.name]);
}

/// Persisted favorite wallpapers.
///
/// [seq] is the autoincrement primary key and doubles as insertion order: a
/// delete followed by a re-add lands at the end, matching the iteration order
/// the previous key-value box provided. `createdAtMicros` is stored as epoch microseconds
/// (not a Drift DateTime column, which truncates) to preserve the exact
/// timestamps the domain models carry.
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

/// Persisted collections (named shortcuts to Wallhaven searches).
///
/// Display order is the [sortPosition] column, written in the same transaction
/// as the row it belongs to — there is no separate order store to drift from
/// the rows. Enum-valued fields (`sorting`, `topRange`, `origin`) are stored
/// as enum *names* in plain TEXT columns and mapped by the repository; list
/// fields use JSON-text converters. [createdAtMicros] — see [FavoriteWallpapers].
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

/// The app's Drift database: favorites and collections only.
///
/// Settings live in `SettingsStore` (SharedPreferences) and the API key in
/// secure storage; this database holds the library data that benefits from
/// transactions and typed rows. Production opens it via `drift_flutter`
/// (background isolate, application-support directory); tests pass an explicit
/// executor (`NativeDatabase.memory()` or a foreground file database).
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
