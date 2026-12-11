// Contract: collections and their display order live in one table, written
// in one transaction:
//  - add appends, duplicate ids never overwrite,
//  - update on a missing id writes nothing (no resurrection),
//  - saveOrder persists the exact order across a restart,
//  - every entry field round-trips (kinds, filter incl. categories, colors,
//    cover + palette, origin, microsecond timestamps).

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vanne/core/collections/collection_entry.dart';
import 'package:vanne/core/collections/collections_repository.dart';
import 'package:vanne/core/domain/feed_filter.dart';
import 'package:vanne/core/storage/app_database.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

CollectionEntry _entry(
  String id, {
  String? name,
  CollectionOrigin origin = CollectionOrigin.tag,
  DateTime? createdAt,
}) => CollectionEntry(
  id: id,
  name: name ?? 'Name $id',
  query: 'query $id',
  kinds: const [WallhavenCategory.general, WallhavenCategory.anime],
  filter: const FeedFilter(
    sorting: FeedSorting.popular,
    topRange: FeedTopRange.week,
    minResolution: '1920x1080',
    categories: {WallhavenCategory.general, WallhavenCategory.people},
  ),
  colors: const ['#aabbcc', '#112233'],
  coverUrl: 'https://example.com/$id-cover.jpg',
  coverColors: const ['#102030', '#405060'],
  origin: origin,
  createdAt: createdAt ?? DateTime(2025, 1, 1),
);

void main() {
  late AppDatabase db;
  late CollectionsRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = CollectionsRepository(db);
  });

  tearDown(() => db.close());

  test('every field round-trips through the row mapping', () async {
    final created = DateTime(2025, 3, 4, 5, 6, 7, 8, 9);
    final entry = _entry('c_one', createdAt: created);

    expect(await repository.add(entry), isTrue);

    final restored = (await repository.getAll()).single;
    expect(restored.id, entry.id);
    expect(restored.name, entry.name);
    expect(restored.query, entry.query);
    expect(restored.kinds, entry.kinds);
    expect(restored.filter.sorting, FeedSorting.popular);
    expect(restored.filter.topRange, FeedTopRange.week);
    expect(restored.filter.minResolution, '1920x1080');
    expect(restored.filter.categories, {
      WallhavenCategory.general,
      WallhavenCategory.people,
    });
    expect(restored.colors, ['#aabbcc', '#112233']);
    expect(restored.coverUrl, entry.coverUrl);
    expect(restored.coverAsset, isNull);
    expect(restored.coverColors, ['#102030', '#405060']);
    expect(restored.origin, CollectionOrigin.tag);
    expect(
      restored.createdAt,
      created,
      reason: 'microsecond precision survives the round trip',
    );
    expect(restored.isTagCollection, isTrue);
  });

  test('an empty category set round-trips as empty, not default', () async {
    final entry = CollectionEntry(
      id: 'c_empty',
      name: 'Empty',
      query: 'q',
      filter: const FeedFilter(categories: {}),
      createdAt: DateTime(2025),
    );
    await repository.add(entry);

    final restored = (await repository.getAll()).single;
    expect(
      restored.filter.categories,
      isEmpty,
      reason: 'an all-off bitfield filters everything out; it is not "all"',
    );
  });

  test(
    'add appends; a duplicate id reports false and keeps the first row',
    () async {
      expect(await repository.add(_entry('c_one', name: 'First')), isTrue);
      expect(await repository.add(_entry('c_two')), isTrue);
      expect(await repository.add(_entry('c_one', name: 'Second')), isFalse);

      final all = await repository.getAll();
      expect(all.map((e) => e.id), ['c_one', 'c_two']);
      expect(all.first.name, 'First', reason: 'never overwritten');
    },
  );

  test('addAll inserts only missing ids, appended in list order', () async {
    await repository.add(_entry('c_one'));

    await repository.addAll([
      _entry('c_one'),
      _entry('c_two'),
      _entry('c_three'),
    ]);

    expect((await repository.getAll()).map((e) => e.id), [
      'c_one',
      'c_two',
      'c_three',
    ]);
  });

  test('update rewrites a row in place without moving it', () async {
    await repository.add(_entry('c_one'));
    await repository.add(_entry('c_two'));
    final updated = _entry('c_one').copyWith(coverColors: const ['#ffffff']);

    expect(await repository.update(updated), isTrue);

    final all = await repository.getAll();
    expect(all.map((e) => e.id), ['c_one', 'c_two'], reason: 'position kept');
    expect(all.first.coverColors, ['#ffffff']);
  });

  test('update on a missing id writes nothing (no resurrection)', () async {
    await repository.add(_entry('c_one'));
    await repository.remove('c_one');

    expect(await repository.update(_entry('c_one')), isFalse);
    expect(
      await repository.getAll(),
      isEmpty,
      reason: 'a late cover write must not bring a deleted collection back',
    );
  });

  test('remove deletes only that row; survivors keep their order', () async {
    await repository.addAll([
      _entry('c_one'),
      _entry('c_two'),
      _entry('c_three'),
    ]);

    await repository.remove('c_two');

    expect((await repository.getAll()).map((e) => e.id), ['c_one', 'c_three']);
  });

  test('saveOrder persists the exact order', () async {
    await repository.addAll([
      _entry('c_one'),
      _entry('c_two'),
      _entry('c_three'),
    ]);

    expect(await repository.saveOrder(['c_three', 'c_one', 'c_two']), isTrue);

    expect((await repository.getAll()).map((e) => e.id), [
      'c_three',
      'c_one',
      'c_two',
    ]);
  });

  test('saveOrder ignores ids without rows instead of failing', () async {
    await repository.addAll([_entry('c_one'), _entry('c_two')]);

    expect(await repository.saveOrder(['ghost', 'c_two', 'c_one']), isTrue);
    expect((await repository.getAll()).map((e) => e.id), ['c_two', 'c_one']);
  });
}
