// Contract: settings storage is untrusted input, and a failed write must
// never leave the UI claiming something the disk does not hold.
//
// What is protected:
//  - wrong-type values in the preferences read as safe defaults instead of
//    aborting bootstrap,
//  - a malformed value can still be overwritten by a later successful write,
//  - appearance, NSFW and blocked-tag writes publish only after storage
//    accepted them; a platform rejection also rolls the in-memory cache
//    back, so the previous signals, policy revision and persisted values
//    all survive,
//  - the values a fresh store reads back are exactly what was accepted.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vanne/app/dependencies.dart';
import 'package:vanne/core/domain/feed_filter.dart';
import 'package:vanne/core/security/api_key_store.dart';
import 'package:vanne/core/storage/settings_store.dart';
import 'package:vanne/core/wallpaper/wallpaper_repository.dart';
import 'package:vanne/features/settings/application/settings_controller.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../support/fake_shared_preferences.dart';

const _pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('malformed rows', () {
    late Map<String, Object> prefsStore;

    setUp(() {
      prefsStore = {};
      installFakeSharedPreferences(prefsStore);
    });

    test('wrong-type values read as safe defaults', () async {
      prefsStore.addAll({
        'nsfw_enabled': 'yes',
        'dynamic_color': 1,
        'pitch_black': <String>[],
        'theme_mode': 42,
        'wallhaven_tag_blacklist': 'anime',
        'downloads_tree_uri': 7,
        'downloads_parent_label': false,
      });

      final store = SettingsStore();
      await store.open();

      expect(store.nsfwEnabled, isFalse);
      expect(store.dynamicColor, isTrue, reason: 'fallback for the palette');
      expect(store.pitchBlack, isFalse);
      expect(store.themeModeName, 'system');
      expect(store.blockedTags, isEmpty);
      expect(store.downloadTreeUri, isNull);
      expect(store.downloadParentLabel, isNull);
    });

    test('a list keeps only its string tags', () async {
      prefsStore['wallhaven_tag_blacklist'] = <Object?>[
        1,
        ' Anime ',
        '',
        'AI-Generated',
        null,
      ];

      final store = SettingsStore();
      await store.open();

      expect(store.blockedTags, {'anime', 'ai-generated'});
    });

    test(
      'a malformed value is replaced by the next successful write',
      () async {
        prefsStore['dynamic_color'] = 'not-a-bool';

        final store = SettingsStore();
        await store.open();
        expect(store.dynamicColor, isTrue);
        await store.setDynamicColor(false);

        // A fresh store over the same backing map is a restart.
        final reopened = SettingsStore();
        await reopened.open();
        expect(reopened.dynamicColor, isFalse);
      },
    );
  });

  group('remembered filters', () {
    late Map<String, Object> prefsStore;
    late FakeSharedPreferencesPlatform prefsFake;
    late SettingsStore store;
    late SettingsController controller;

    setUp(() async {
      prefsStore = {};
      prefsFake = installFakeSharedPreferences(prefsStore);
      store = SettingsStore();
      await store.open();
      final repository = WallpaperRepository(
        client: WallhavenClient(apiKeyManager: ApiKeyManager()),
        keyStore: SecureApiKeyStore(),
        settingsStore: store,
      );
      controller = SettingsController(store, repository)..restore();
    });

    test('defaults off, and wrong types read as defaults', () async {
      expect(store.rememberFilters, isFalse);
      expect(controller.rememberFilters.value, isFalse);

      prefsStore.addAll({
        'remember_filters': 'yes',
        'discover_filter': 'not-a-list',
        'search_filter': 42,
      });
      final reopened = SettingsStore();
      await reopened.open();
      expect(reopened.rememberFilters, isFalse);
      expect(reopened.discoverFilterTokens, isEmpty);
      expect(reopened.searchFilterTokens, isEmpty);
    });

    test('tokens round-trip through a fresh store', () async {
      final discoverTokens = const FeedFilter(
        sorting: FeedSorting.popular,
        topRange: FeedTopRange.week,
        minResolution: '1440x2560',
        categories: {WallhavenCategory.anime, WallhavenCategory.people},
      ).toStorageTokens();
      await store.setRememberFilters(true);
      await store.setDiscoverFilterTokens(discoverTokens);
      await store.setSearchFilterTokens(const ['s:hot']);

      final reopened = SettingsStore();
      await reopened.open();
      expect(reopened.rememberFilters, isTrue);
      expect(
        FeedFilter.fromStorageTokens(reopened.discoverFilterTokens),
        const FeedFilter(
          sorting: FeedSorting.popular,
          topRange: FeedTopRange.week,
          minResolution: '1440x2560',
          categories: {WallhavenCategory.anime, WallhavenCategory.people},
        ),
      );
      expect(
        FeedFilter.fromStorageTokens(reopened.searchFilterTokens)?.sorting,
        FeedSorting.hot,
      );
    });

    test('turning off clears both stored filters and publishes', () async {
      await store.setDiscoverFilterTokens(const ['s:hot']);
      await store.setSearchFilterTokens(const ['s:views']);
      expect(await controller.setRememberFilters(true), isTrue);
      expect(controller.rememberFilters.value, isTrue);

      expect(await controller.setRememberFilters(false), isTrue);
      expect(controller.rememberFilters.value, isFalse);
      expect(store.discoverFilterTokens, isEmpty);
      expect(store.searchFilterTokens, isEmpty);
      expect(prefsStore.containsKey('discover_filter'), isFalse);
      expect(prefsStore.containsKey('search_filter'), isFalse);
    });

    test('a failed write keeps the previous preference and tokens', () async {
      await controller.setRememberFilters(true);
      await store.setDiscoverFilterTokens(const ['s:hot']);
      prefsFake.failWrites = true;

      expect(await controller.setRememberFilters(false), isFalse);
      expect(controller.rememberFilters.value, isTrue);
      expect(store.rememberFilters, isTrue);
      expect(store.discoverFilterTokens, ['s:hot']);
    });
  });

  group('real bootstrap', () {
    late Directory dir;
    // Installed per-test so the wrong-type seed lands before bootstrap reads it.
    late Map<String, Object> prefsStore;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('vanne_settings_boot_');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_pathProviderChannel, (call) async {
            switch (call.method) {
              case 'getApplicationDocumentsDirectory':
              case 'getApplicationSupportDirectory':
              case 'getTemporaryDirectory':
                return dir.path;
            }
            return null;
          });
      FlutterSecureStorage.setMockInitialValues({});
      prefsStore = {
        'nsfw_enabled': 'true',
        'dynamic_color': 'false',
        'pitch_black': 1,
        'theme_mode': <String>[],
        'wallhaven_tag_blacklist': 9,
        'downloads_tree_uri': 1,
        'downloads_parent_label': 2,
      };
      installFakeSharedPreferences(prefsStore);
    });

    tearDown(() async {
      await locator.reset();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_pathProviderChannel, null);
      dir.deleteSync(recursive: true);
    });

    test('wrong-type settings still reach a working app', () async {
      // The production entry point: a bad value must not leave the user on
      // the startup retry screen.
      await bootstrap();

      final settings = locator<SettingsController>();
      expect(settings.dynamicColor.value, isTrue);
      expect(settings.pitchBlack.value, isFalse);
      expect(settings.themeMode.value, AppThemeMode.system);
      expect(settings.nsfwEnabled.value, isFalse);
      expect(settings.blockedTags.value, isEmpty);
      expect(locator<WallpaperRepository>().policyRevision.value, 0);

      // Storage is usable again, so bootstrap recovery is not read-only.
      expect(await settings.setPitchBlack(true), isTrue);
      expect(settings.pitchBlack.value, isTrue);
    });
  });

  group('failed writes', () {
    late Map<String, Object> prefsStore;
    late FakeSharedPreferencesPlatform prefsFake;
    late SettingsStore store;
    late WallpaperRepository repository;
    late SettingsController controller;

    setUp(() async {
      prefsStore = {};
      prefsFake = installFakeSharedPreferences(prefsStore);
      store = SettingsStore();
      await store.open();
      repository = WallpaperRepository(
        client: WallhavenClient(apiKeyManager: ApiKeyManager()),
        keyStore: SecureApiKeyStore(),
        settingsStore: store,
      );
      controller = SettingsController(store, repository)..restore();
    });

    test('keep the previous signals, policy and persisted values', () async {
      expect(await controller.setDynamicColor(false), isTrue);
      expect(await controller.setPitchBlack(true), isTrue);
      expect(await controller.setThemeMode(AppThemeMode.dark), isTrue);
      expect(await controller.setNsfwEnabled(true), isTrue);
      expect(await controller.setBlockedTags({'anime'}), isTrue);
      final revision = repository.policyRevision.value;
      expect(revision, 2, reason: 'NSFW plus blocked tags changed the policy');

      // Make every later platform write fail, as a store that can no longer
      // persist would.
      prefsFake.failWrites = true;

      expect(await controller.setDynamicColor(true), isFalse);
      expect(controller.dynamicColor.value, isFalse);
      expect(await controller.setPitchBlack(false), isFalse);
      expect(controller.pitchBlack.value, isTrue);
      expect(await controller.setThemeMode(AppThemeMode.light), isFalse);
      expect(controller.themeMode.value, AppThemeMode.dark);
      expect(await controller.setNsfwEnabled(false), isFalse);
      expect(controller.nsfwEnabled.value, isTrue);
      expect(await controller.setBlockedTags({'cats'}), isFalse);
      expect(controller.blockedTags.value, {'anime'});
      expect(
        repository.policyRevision.value,
        revision,
        reason: 'a rejected write is not a policy change',
      );

      // A fresh store over the same backing map: only accepted writes held.
      prefsFake.failWrites = false;
      final reopened = SettingsStore();
      await reopened.open();
      expect(reopened.dynamicColor, isFalse);
      expect(reopened.pitchBlack, isTrue);
      expect(reopened.themeModeName, 'dark');
      expect(reopened.nsfwEnabled, isTrue);
      expect(reopened.blockedTags, {'anime'});
    });

    test('published blocked tags cannot be mutated by consumers', () async {
      expect(
        () => controller.blockedTags.value.add('injected'),
        throwsUnsupportedError,
        reason: 'the initial signal value must be immutable',
      );

      await store.setBlockedTags({'restored'});
      controller.restore();
      expect(controller.blockedTags.value, {'restored'});
      expect(
        () => controller.blockedTags.value.add('injected'),
        throwsUnsupportedError,
        reason: 'restored values must be immutable',
      );

      expect(await controller.setBlockedTags({'anime'}), isTrue);
      expect(
        () => controller.blockedTags.value.add('injected'),
        throwsUnsupportedError,
        reason: 'persisted updates must also be immutable',
      );
      expect(controller.blockedTags.value, {'anime'});
    });
  });

  group('cache rollback', () {
    late Map<String, Object> prefsStore;
    late FakeSharedPreferencesPlatform prefsFake;

    setUp(() {
      prefsStore = {};
      prefsFake = installFakeSharedPreferences(prefsStore);
    });

    test(
      'a platform-rejected write rolls the cache back to the stored value',
      () async {
        final store = SettingsStore();
        await store.open();
        expect(store.dynamicColor, isTrue);

        // SharedPreferencesWithCache commits its cache before awaiting the
        // platform write; SettingsStore must undo that commit on failure or
        // the synchronous getters (and every controller reading them back)
        // would claim a value the disk never accepted.
        prefsFake.failWrites = true;
        await expectLater(store.setDynamicColor(false), throwsStateError);
        expect(
          store.dynamicColor,
          isTrue,
          reason: 'the rejected write left no trace in the cache',
        );
        expect(prefsStore, isEmpty, reason: 'and nothing reached the store');

        prefsFake.failWrites = false;
        await store.setDynamicColor(false);
        expect(store.dynamicColor, isFalse);
        expect(prefsStore['dynamic_color'], isFalse);
      },
    );
  });
}
