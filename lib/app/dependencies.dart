import 'package:get_it/get_it.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../core/collections/collection_entry.dart';
import '../core/collections/collections_repository.dart';
import '../core/collections/seed_collections.dart';
import '../core/downloads/download_destination_controller.dart';
import '../core/downloads/download_service.dart';
import '../core/favorites/favorites_repository.dart';
import '../core/security/api_key_store.dart';
import '../core/storage/app_database.dart';
import '../core/services/url_launcher_service.dart';
import '../core/services/wallpaper_applier.dart';
import '../core/storage/settings_store.dart';
import '../core/wallpaper/wallpaper_repository.dart';
import '../features/collections/application/collection_explore_controller.dart';
import '../features/collections/application/collections_controller.dart';
import '../features/discover/application/discover_controller.dart';
import '../features/favorites/application/favorites_controller.dart';
import '../features/search/application/search_controller.dart';
import '../features/wallpaper_detail/application/wallpaper_detail_controller.dart';
import '../features/settings/application/settings_controller.dart';
import 'router/tab_scroll_coordinator.dart';

/// Global service locator, registered once in [bootstrap].
final locator = GetIt.instance;

/// Registers application services and controllers.
Future<void> bootstrap() async {
  // TODO(guard): verify Android overrides at startup in debug builds.
  final settingsStore = SettingsStore();
  await settingsStore.open();

  final database = AppDatabase();

  final favoritesRepository = FavoritesRepository(database);

  final collectionsRepository = CollectionsRepository(database);
  // Restore any missing curated collections before controllers publish state.
  await reconcileCollections(collectionsRepository);

  final repository = WallpaperRepository(
    client: WallhavenClient(apiKeyManager: ApiKeyManager()),
    keyStore: SecureApiKeyStore(),
    settingsStore: settingsStore,
  );
  await repository.restoreApiKey();

  // Re-validate the saved download folder so a revoked grant shows in Settings.
  final downloadDestination = DownloadDestinationController(settingsStore);
  await downloadDestination.restore();

  locator
    ..registerSingleton<AppDatabase>(
      database,
      dispose: (database) => database.close(),
    )
    ..registerSingleton<SettingsStore>(settingsStore)
    ..registerSingleton<DownloadDestinationController>(
      downloadDestination,
      dispose: (controller) => controller.dispose(),
    )
    ..registerSingleton<WallpaperRepository>(repository)
    ..registerSingleton<FavoritesRepository>(favoritesRepository)
    ..registerSingleton<CollectionsRepository>(collectionsRepository)
    ..registerLazySingleton<DownloadService>(
      () => DownloadService(
        destinationController: locator<DownloadDestinationController>(),
      ),
    )
    ..registerLazySingleton<WallpaperApplier>(WallpaperApplier.new)
    ..registerLazySingleton<UrlLauncherService>(UrlLauncherService.new)
    ..registerSingleton<TabScrollCoordinator>(
      TabScrollCoordinator(),
      dispose: (coordinator) => coordinator.dispose(),
    );

  // App-wide reactive controllers.
  final settingsController = SettingsController(settingsStore, repository)
    ..restore();
  locator.registerSingleton<SettingsController>(settingsController);

  final favoritesController = FavoritesController(favoritesRepository);
  await favoritesController.restore();
  locator.registerSingleton<FavoritesController>(favoritesController);

  final collectionsController = CollectionsController(collectionsRepository);
  await collectionsController.restore();
  locator.registerSingleton<CollectionsController>(collectionsController);

  locator
    ..registerFactory<DiscoverController>(
      () => DiscoverController(
        locator<WallpaperRepository>(),
        settingsStore: locator<SettingsStore>(),
      ),
    )
    ..registerFactory<SearchController>(
      () => SearchController(
        locator<WallpaperRepository>(),
        settingsStore: locator<SettingsStore>(),
      ),
    )
    ..registerFactoryParam<CollectionExploreController, CollectionEntry, void>(
      (entry, _) => CollectionExploreController(
        entry,
        repository,
        // Fill a missing cover from the first wallpaper this grid fetches.
        onCoverAvailable: (url, colors) => locator<CollectionsController>()
            .ensureCover(entry.id, coverUrl: url, coverColors: colors),
      ),
    )
    // Per-screen instances; [initial] is null on cold deep links.
    ..registerFactoryParam<WallpaperDetailController, String, Wallpaper?>(
      (id, initial) => WallpaperDetailController(
        initial: initial ?? _placeholderWallpaper(id),
        repository: repository,
        downloader: locator<DownloadService>(),
        applier: locator<WallpaperApplier>(),
      ),
    );
}

/// Placeholder for cold deep links; details load replaces it.
Wallpaper _placeholderWallpaper(String id) => Wallpaper(
  id: id,
  url: 'https://wallhaven.cc/w/$id',
  source: '',
  purity: Purity.sfw,
  category: Category.general,
  width: 0,
  height: 0,
  resolution: '',
  ratio: '',
  fileSizeBytes: 0,
  fileType: '',
  colors: const [],
  views: 0,
  favorites: 0,
  path: '',
  thumbnails: const Thumbnails(),
);
