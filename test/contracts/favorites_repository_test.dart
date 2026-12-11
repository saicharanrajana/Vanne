// Contract: the Drift favorites store — keyed by wallpaper id,
// insertion-ordered, duplicates never overwrite, and every snapshot field
// round-trips (including microsecond timestamps, which a naive DateTime
// column would truncate).

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vanne/core/domain/favorite_wallpaper.dart';
import 'package:vanne/core/favorites/favorites_repository.dart';
import 'package:vanne/core/storage/app_database.dart';

FavoriteWallpaper _favorite(
  String id, {
  String? imageUrl,
  DateTime? createdAt,
}) => FavoriteWallpaper(
  id: id,
  pageUrl: 'https://wallhaven.cc/w/$id',
  imageUrl: imageUrl ?? 'https://example.com/$id.jpg',
  thumbnailUrl: 'https://example.com/$id-thumb.jpg',
  width: 3840,
  height: 2160,
  resolution: '3840x2160',
  ratio: '1.78',
  fileSizeBytes: 12345,
  fileType: 'image/jpeg',
  createdAt: createdAt,
);

void main() {
  late AppDatabase db;
  late FavoritesRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = FavoritesRepository(db);
  });

  tearDown(() => db.close());

  test('add stores a snapshot and getAll returns it intact', () async {
    final created = DateTime(2025, 3, 4, 5, 6, 7, 8, 9);
    expect(
      await repository.add(_favorite('aaa111', createdAt: created)),
      isTrue,
    );

    final restored = (await repository.getAll()).single;
    expect(restored.id, 'aaa111');
    expect(restored.pageUrl, 'https://wallhaven.cc/w/aaa111');
    expect(restored.imageUrl, 'https://example.com/aaa111.jpg');
    expect(restored.thumbnailUrl, 'https://example.com/aaa111-thumb.jpg');
    expect(restored.width, 3840);
    expect(restored.height, 2160);
    expect(restored.resolution, '3840x2160');
    expect(restored.ratio, '1.78');
    expect(restored.fileSizeBytes, 12345);
    expect(restored.fileType, 'image/jpeg');
    expect(
      restored.createdAt,
      created,
      reason: 'microsecond precision survives the round trip',
    );
  });

  test('a duplicate add reports false and never overwrites', () async {
    await repository.add(_favorite('aaa111', imageUrl: 'first.jpg'));

    expect(
      await repository.add(_favorite('aaa111', imageUrl: 'second.jpg')),
      isFalse,
    );
    expect((await repository.getAll()).single.imageUrl, 'first.jpg');
  });

  test('getAll returns insertion order; re-adding goes to the end', () async {
    await repository.add(_favorite('aaa111'));
    await repository.add(_favorite('bbb222'));
    await repository.add(_favorite('ccc333'));
    expect((await repository.getAll()).map((f) => f.id), [
      'aaa111',
      'bbb222',
      'ccc333',
    ]);

    await repository.remove('aaa111');
    await repository.add(_favorite('aaa111'));
    expect((await repository.getAll()).map((f) => f.id), [
      'bbb222',
      'ccc333',
      'aaa111',
    ], reason: 'a fresh insert is newest, matching the old box order');
  });

  test('remove reports whether the set changed', () async {
    await repository.add(_favorite('aaa111'));

    expect(await repository.remove('aaa111'), isTrue);
    expect(await repository.remove('aaa111'), isFalse);
    expect(await repository.getAll(), isEmpty);
  });
}
