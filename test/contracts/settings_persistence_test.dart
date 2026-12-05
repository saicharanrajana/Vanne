// Contract: settings storage is untrusted input, and a failed write must
// never leave the UI claiming something the disk does not hold.
//
// What is protected:
//  - wrong-type rows in `app_settings` read as safe defaults instead of
//    aborting bootstrap,
//  - a malformed row can still be overwritten by a later successful write,
//  - appearance, NSFW and blocked-tag writes publish only after storage
//    accepted them; a failure keeps the previous signals and policy revision,
//  - the persisted values on disk are unchanged after those failures.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:vanne/app/dependencies.dart';
import 'package:vanne/core/security/api_key_store.dart';
import 'package:vanne/core/storage/settings_store.dart';
import 'package:vanne/core/wallpaper/wallpaper_repository.dart';
import 'package:vanne/features/settings/application/settings_controller.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

const _pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('malformed rows', () {
    late Directory dir;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('vanne_settings_types_');
      Hive.init(dir.path);
    });

    tearDown(() async {
      await Hive.close();
      dir.deleteSync(recursive: true);
    });

    test('wrong-type values read as safe defaults', () async {
      final box = await Hive.openBox<dynamic>('app_settings');
      await box.putAll({
        'nsfw_enabled': 'yes',
        'dynamic_color': 1,
        'pitch_black': const [],
        'theme_mode': 42,
        'wallhaven_tag_blacklist': 'anime',
        'collections_seeded': 'true',
        'downloads_tree_uri': 7,
        'downloads_parent_label': false,
      });
      await box.close();

      final store = SettingsStore();
      await store.open();

      expect(store.nsfwEnabled, isFalse);
      expect(store.dynamicColor, isTrue, reason: 'fallback for the palette');
      expect(store.pitchBlack, isFalse);
      expect(store.themeModeName, 'system');
      expect(store.blockedTags, isEmpty);
      expect(store.collectionsSeeded, isFalse);
      expect(store.downloadTreeUri, isNull);
      expect(store.downloadParentLabel, isNull);
    });

    test('a list keeps only its string tags', () async {
      final box = await Hive.openBox<dynamic>('app_settings');
      await box.put('wallhaven_tag_blacklist', [
        1,
        ' Anime ',
        '',
        'AI-Generated',
        null,
      ]);
      await box.close();

      final store = SettingsStore();
      await store.open();

      expect(store.blockedTags, {'anime', 'ai-generated'});
    });

    test('a malformed row is replaced by the next successful write', () async {
      final box = await Hive.openBox<dynamic>('app_settings');
      await box.put('dynamic_color', 'not-a-bool');
      await box.close();

      final store = SettingsStore();
      await store.open();
      expect(store.dynamicColor, isTrue);
      await store.setDynamicColor(false);

      expect(store.dynamicColor, isFalse);
      await Hive.close();
      Hive.init(dir.path);
      final reopened = await Hive.openBox<dynamic>('app_settings');
      expect(reopened.get('dynamic_color'), isFalse);
    });
  });

  group('real bootstrap', () {
    late Directory dir;

    setUp(() {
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
      Hive.init(dir.path);
    });

    tearDown(() async {
      await locator.reset();
      await Hive.close();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_pathProviderChannel, null);
      dir.deleteSync(recursive: true);
    });

    test('wrong-type settings still reach a working app', () async {
      final box = await Hive.openBox<dynamic>('app_settings');
      await box.putAll({
        'nsfw_enabled': 'true',
        'dynamic_color': 'false',
        'pitch_black': 1,
        'theme_mode': const [],
        'wallhaven_tag_blacklist': 9,
        'collections_seeded': 'yes',
        'downloads_tree_uri': 1,
        'downloads_parent_label': 2,
      });
      await box.close();

      // The production entry point: a bad row must not leave the user on the
      // startup retry screen.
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
    late Directory dir;
    late SettingsStore store;
    late WallpaperRepository repository;
    late SettingsController controller;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('vanne_settings_write_');
      Hive.init(dir.path);
      store = SettingsStore();
      await store.open();
      repository = WallpaperRepository(
        client: WallhavenClient(apiKeyManager: ApiKeyManager()),
        keyStore: SecureApiKeyStore(),
        settingsStore: store,
      );
      controller = SettingsController(store, repository)..restore();
    });

    tearDown(() async {
      await Hive.close();
      dir.deleteSync(recursive: true);
    });

    test('keep the previous signals, policy and persisted values', () async {
      expect(await controller.setDynamicColor(false), isTrue);
      expect(await controller.setPitchBlack(true), isTrue);
      expect(await controller.setThemeMode(AppThemeMode.dark), isTrue);
      expect(await controller.setNsfwEnabled(true), isTrue);
      expect(await controller.setBlockedTags({'anime'}), isTrue);
      final revision = repository.policyRevision.value;
      expect(revision, 2, reason: 'NSFW plus blocked tags changed the policy');

      // Make every later write fail exactly like a box that can no longer
      // reach storage.
      await Hive.box<dynamic>('app_settings').close();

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

      // Reopen the same directory: only accepted writes may be on disk.
      await Hive.close();
      Hive.init(dir.path);
      final reopened = await Hive.openBox<dynamic>('app_settings');
      expect(reopened.get('dynamic_color'), isFalse);
      expect(reopened.get('pitch_black'), isTrue);
      expect(reopened.get('theme_mode'), 'dark');
      expect(reopened.get('nsfw_enabled'), isTrue);
      expect(reopened.get('wallhaven_tag_blacklist'), ['anime']);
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

  group('post-commit failures', () {
    late Directory dir;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('vanne_settings_late_');
      Hive.init(dir.path);
      // Compaction runs after Hive has already committed the in-memory write.
      // Throwing here reproduces the awkward case where the put future fails
      // but the box (and a restart) would still hold the new value.
      await Hive.openBox<dynamic>(
        'app_settings',
        compactionStrategy: (entries, deletedEntries) {
          throw StateError('compaction failed after commit');
        },
      );
    });

    tearDown(() async {
      await Hive.close();
      dir.deleteSync(recursive: true);
    });

    test(
      'a committed write is published even though the future failed',
      () async {
        final store = SettingsStore();
        await store.open();
        final repository = WallpaperRepository(
          client: WallhavenClient(apiKeyManager: ApiKeyManager()),
          keyStore: SecureApiKeyStore(),
          settingsStore: store,
        );
        final controller = SettingsController(store, repository)..restore();

        expect(await controller.setDynamicColor(false), isTrue);
        expect(controller.dynamicColor.value, isFalse);
        expect(store.dynamicColor, isFalse);

        expect(await controller.setNsfwEnabled(true), isTrue);
        expect(controller.nsfwEnabled.value, isTrue);
        expect(repository.policyRevision.value, 1);

        expect(await controller.setBlockedTags({'anime'}), isTrue);
        expect(controller.blockedTags.value, {'anime'});
        expect(repository.policyRevision.value, 2);
      },
    );
  });
}
