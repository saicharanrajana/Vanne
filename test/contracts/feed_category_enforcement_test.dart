// Categories are enforced end to end: the wire carries exactly the
// filter's set for every sorting, and off-category items are dropped
// before a feed can see them.

import 'package:flutter_test/flutter_test.dart';
import 'package:vanne/core/collections/collection_entry.dart';
import 'package:vanne/core/domain/feed_filter.dart';
import 'package:vanne/core/security/api_key_store.dart';
import 'package:vanne/core/storage/settings_store.dart';
import 'package:vanne/core/wallpaper/wallpaper_repository.dart';
import 'package:vanne/features/collections/application/collection_explore_controller.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../support/fake_shared_preferences.dart';
import '../support/fake_wallhaven.dart';
import '../support/fixtures.dart';

Map<String, dynamic> _mixedPage(List<(String, String)> idCategories) => {
  'data': [
    for (final (id, category) in idCategories)
      wallpaperJson(id, category: category),
  ],
  'meta': {
    'current_page': 1,
    'last_page': 1,
    'per_page': 24,
    'total': idCategories.length,
    'query': '',
  },
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeWallhaven network;
  late WallpaperRepository repository;

  setUp(() async {
    installFakeSharedPreferences(<String, Object>{});
    final store = SettingsStore();
    await store.open();
    network = FakeWallhaven();
    repository = WallpaperRepository(
      client: WallhavenClient(
        apiKeyManager: ApiKeyManager(),
        dio: network.createDio(),
      ),
      keyStore: SecureApiKeyStore(),
      settingsStore: store,
    );
  });

  test('sorted requests carry the filter categories and drop leaks', () async {
    network.searchHandler = (_) async => _mixedPage([
      ('gen1', 'general'),
      ('ani1', 'anime'),
      ('peo1', 'people'),
      ('gen2', 'general'),
    ]);

    for (final sorting in [
      FeedSorting.popular,
      FeedSorting.favorites,
      FeedSorting.views,
      FeedSorting.hot,
    ]) {
      network.searches.clear();
      final outcome = await repository.search(
        filter: FeedFilter(
          sorting: sorting,
          topRange: sorting == FeedSorting.popular ? FeedTopRange.month : null,
          categories: const {WallhavenCategory.general},
        ),
      );

      expect(network.searches.single.categories, '100', reason: '$sorting');
      expect(network.searches.single.sorting, isNotEmpty, reason: '$sorting');
      expect(
        [for (final item in outcome.page.items) item.id],
        ['gen1', 'gen2'],
        reason: '$sorting must never surface anime/people items',
      );
    }
  });

  test('a people-only filter keeps only people items', () async {
    network.searchHandler = (_) async =>
        _mixedPage([('gen1', 'general'), ('peo1', 'people')]);

    final outcome = await repository.search(
      filter: const FeedFilter(categories: {WallhavenCategory.people}),
    );

    expect(network.searches.single.categories, '001');
    expect([for (final item in outcome.page.items) item.id], ['peo1']);
  });

  test(
    'collection kinds seed once; sheet changes then own categories',
    () async {
      network.searchHandler = (_) async => _mixedPage([('gen1', 'general')]);
      final entry = CollectionEntry(
        id: 'c1',
        name: 'Nature',
        query: 'nature',
        kinds: const [WallhavenCategory.anime],
        createdAt: DateTime(2026),
      );
      final controller = CollectionExploreController(entry, repository);
      addTearDown(controller.dispose);

      // Saved kinds are the starting filter, not a permanent override.
      expect(controller.filter.value.categories, {WallhavenCategory.anime});
      expect(controller.buildSpec().filter.categories, {
        WallhavenCategory.anime,
      });
      await _until(() => network.searches.isNotEmpty);
      expect(network.searches.single.categories, '010');

      await controller.applyFilter(
        const FeedFilter(categories: {WallhavenCategory.general}),
      );
      expect(controller.buildSpec().filter.categories, {
        WallhavenCategory.general,
      });
      await _until(() => network.searches.length >= 2);
      expect(network.searches.last.categories, '100');
    },
  );
}

Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 200 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(done(), isTrue, reason: 'request never sent');
}
