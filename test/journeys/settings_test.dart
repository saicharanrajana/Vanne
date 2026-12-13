import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:system_wallpaper/system_wallpaper.dart';
import 'package:vanne/app/router/app_route.dart';
import 'package:vanne/core/downloads/download_destination.dart';
import 'package:vanne/core/security/api_key_store.dart';
import 'package:vanne/core/storage/settings_store.dart' show AppThemeMode;
import 'package:vanne/shared/widgets/feed_filter_sheet.dart';

import '../support/fixtures.dart';
import '../support/test_app.dart';

/// Settings owns durable user choices (theme, content policy, API key,
/// download destination). These tests protect the promises users rely on:
/// a choice survives a restart, and a security-relevant choice cannot be
/// silently lost or half-applied.
void main() {
  /// The shell's floating toolbar is icon-first: destinations are located by
  /// their stable slot keys, not by a visible word.
  Finder tabLabel(String slug) => shellDestination(slug);

  Finder backButton() => find.byIcon(PhosphorIconsBold.arrowLeft);

  /// One wallpaper tile in the feed, by fixture id.
  Finder tile(String id) => find.byKey(ValueKey('wallpaper-tile-$id'));

  /// Opens the Settings destination and waits for its first section.
  Future<void> openSettings(WidgetTester tester) async {
    await tester.tap(tabLabel('settings'));
    await pumpFrames(tester, 6);
    await pumpUntil(tester, find.text('Appearance'), reason: 'settings screen');
  }

  /// Scrolls the settings list until [finder] is built and on screen. The
  /// list is longer than a phone viewport, and rows must be reachable without
  /// relying on a specific section order.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 6 && finder.evaluate().isEmpty; i++) {
      await tester.drag(
        find.byType(CustomScrollView).last,
        const Offset(0, -260),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    if (finder.evaluate().isNotEmpty) {
      await tester.ensureVisible(finder);
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Opens Blocked tags from Settings and waits for its editor.
  Future<void> openBlockedTags(WidgetTester tester) async {
    await reveal(tester, find.text('Blocked tags'));
    await tester.tap(find.text('Blocked tags'));
    await pumpUntil(
      tester,
      find.textContaining('Hide wallpapers containing these tags'),
      reason: 'blocked tags screen',
    );
  }

  appTest('settings copy and theme dialog are consistent and accessible', (
    tester,
    app,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 800);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    await app.launch(tester);
    await openSettings(tester);

    expect(find.text('Dynamic colors'), findsOneWidget);
    expect(find.text('Use wallpaper colors'), findsOneWidget);
    expect(find.text('Pure Black'), findsOneWidget);
    expect(find.text('True black in dark mode.'), findsOneWidget);
    expect(find.text('Theme mode'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
    expect(find.byType(M3ESegmentedButton<AppThemeMode>), findsNothing);
    await app.tap(tester, find.text('Theme mode'));
    expect(find.byType(M3EDialog), findsOneWidget);
    expect(tester.getRect(find.byType(M3EDialog)).width, lessThan(300));
    expect(find.text('System'), findsWidgets);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(find.byType(M3ERadio<AppThemeMode>), findsNWidgets(3));

    await app.persistTap(tester, find.text('Light'));
    await app.settleUntil(
      tester,
      () => app.settings.themeMode.value == AppThemeMode.light,
      reason: 'theme mode persisted',
    );
    expect(app.settings.themeMode.value, AppThemeMode.light);
    expect(find.byType(M3EDialog), findsNothing);
    await reveal(tester, find.text('Theme mode'));
    expect(find.text('Light'), findsOneWidget);
    await app.tap(tester, find.text('Theme mode'));
    await app.persistTap(tester, find.text('Dark'));
    await app.settleUntil(
      tester,
      () => app.settings.themeMode.value == AppThemeMode.dark,
      reason: 'theme mode persisted',
    );
    expect(app.settings.themeMode.value, AppThemeMode.dark);
    await app.tap(tester, find.text('Theme mode'));
    await app.persistTap(tester, find.text('System'));
    await app.settleUntil(
      tester,
      () => app.settings.themeMode.value == AppThemeMode.system,
      reason: 'theme mode persisted',
    );
    expect(app.settings.themeMode.value, AppThemeMode.system);

    await reveal(tester, find.text('Downloads'));
    expect(find.text('Tap to change the downloads location'), findsNothing);
  });

  appTest('settings rows expand to fit their content', (tester, app) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    await app.launch(tester);
    await openSettings(tester);

    double tileHeight(String label) => tester
        .getSize(
          find
              .ancestor(
                of: find.text(label).first,
                matching: find.byType(M3EListItem),
              )
              .first,
        )
        .height;

    final dynamicColorsHeight = tileHeight('Dynamic colors');
    expect(tileHeight('Pure Black'), greaterThanOrEqualTo(dynamicColorsHeight));
    expect(tileHeight('Theme mode'), greaterThanOrEqualTo(dynamicColorsHeight));
    expect(
      tileHeight('Show NSFW wallpapers'),
      greaterThanOrEqualTo(dynamicColorsHeight),
    );
    expect(
      tileHeight('Blocked tags'),
      greaterThanOrEqualTo(dynamicColorsHeight),
    );
    expect(tileHeight('API key'), greaterThanOrEqualTo(dynamicColorsHeight));
    expect(
      tileHeight('Remember filters'),
      greaterThan(dynamicColorsHeight),
      reason: 'its two-line subtitle wraps and the row grows',
    );

    await reveal(tester, find.text('Downloads'));
    expect(tileHeight('Downloads'), greaterThanOrEqualTo(dynamicColorsHeight));
    expect(
      tileHeight('Clear image cache'),
      greaterThanOrEqualTo(dynamicColorsHeight),
    );

    final settingsScrollView = find.byType(CustomScrollView).last;
    await tester.drag(settingsScrollView, const Offset(0, -1200));
    await tester.pumpAndSettle();
    final cacheTile = find
        .ancestor(
          of: find.text('Clear image cache'),
          matching: find.byType(M3EListItem),
        )
        .first;
    final cacheBottom = tester.getRect(cacheTile).bottom;
    final toolbarTop = tester.getRect(find.byType(M3EToolbar).first).top;
    expect(cacheBottom, lessThan(toolbarTop));
    expect(toolbarTop - cacheBottom, greaterThanOrEqualTo(16));
  });

  appTest('appearance choices survive a restart', (tester, app) async {
    await app.launch(tester);
    await pumpUntil(tester, tile('alpha'), reason: 'discover feed');
    // Theme choices cannot change what the API may return, so the retained
    // feed must not spend a request on them.
    final feedRequests = app.network.searches.length;

    await openSettings(tester);

    // Each row's title toggles its switch, exactly like tapping the row.
    await app.tap(tester, find.text('Theme mode'));
    await app.persistTap(tester, find.text('Dark'));
    await reveal(tester, find.text('Pure Black'));
    await app.persistTap(tester, find.text('Pure Black'));
    await reveal(tester, find.text('Dynamic colors'));
    await app.persistTap(tester, find.text('Dynamic colors'));

    expect(app.settings.themeMode.value, AppThemeMode.dark);
    expect(app.settings.pitchBlack.value, isTrue);
    expect(app.settings.dynamicColor.value, isFalse);
    // Dark + pitch black is applied to the live theme immediately.
    expect(
      Theme.of(tester.element(find.text('Appearance'))).brightness,
      Brightness.dark,
    );
    expect(
      app.network.searches,
      hasLength(feedRequests),
      reason: 'appearance does not change what the API may return',
    );

    await app.restart(tester);
    await openSettings(tester);

    expect(app.settings.themeMode.value, AppThemeMode.dark);
    expect(app.settings.pitchBlack.value, isTrue);
    expect(app.settings.dynamicColor.value, isFalse);
    expect(
      Theme.of(tester.element(find.text('Appearance'))).brightness,
      Brightness.dark,
    );
  });

  appTest('a failed settings write reports it and keeps the old choice', (
    tester,
    app,
  ) async {
    await app.launch(tester);
    await openSettings(tester);

    // Simulate storage becoming unavailable after the screen is live. The
    // toggle must not pretend the choice was saved.
    app.failSettingsWrites();
    await app.persistTap(tester, find.text('Dynamic colors'));

    expect(
      app.settings.dynamicColor.value,
      isTrue,
      reason: 'the failed write did not publish the new value',
    );
    await pumpUntil(
      tester,
      find.text('Couldn’t save settings. Try again.'),
      reason: 'settings failure snack',
    );
  });

  appTest('NSFW is unavailable until an API key is configured', (
    tester,
    app,
  ) async {
    await app.launch(tester);
    await openSettings(tester);

    await pumpUntil(
      tester,
      find.text('API key required'),
      reason: 'NSFW locked copy',
    );
    expect(app.settings.nsfwEnabled.value, isFalse);

    // Tapping the locked row is a shortcut to the screen that unlocks it.
    await app.tap(tester, find.text('Show NSFW wallpapers'));
    await pumpFrames(tester, 8);
    await pumpUntil(
      tester,
      find.text('Wallhaven API key'),
      reason: 'API key screen',
    );
  });

  appTest('saving an API key unlocks NSFW and survives a restart', (
    tester,
    app,
  ) async {
    await app.launch(tester);
    await openSettings(tester);

    await reveal(tester, find.text('API key'));
    await app.tap(tester, find.text('API key'));
    await pumpUntil(
      tester,
      find.text('Wallhaven API key'),
      reason: 'API key screen',
    );

    await app.enterText(tester, find.byType(TextField), 'test-api-key');
    await app.persistTap(tester, find.text('Save key'));
    await pumpUntil(
      tester,
      find.text('A key is saved on this device.'),
      reason: 'saved key state',
    );
    expect(app.settings.hasApiKey.value, isTrue);
    expect(app.repository.isAuthenticated, isTrue);

    await app.tap(tester, backButton());
    await pumpFrames(tester, 8);
    await reveal(tester, find.text('Show NSFW wallpapers'));
    await app.persistTap(tester, find.text('Show NSFW wallpapers'));
    expect(app.settings.nsfwEnabled.value, isTrue);
    expect(app.settingsStore.nsfwEnabled, isTrue);

    await app.restart(tester);

    expect(app.settings.hasApiKey.value, isTrue);
    expect(app.settings.nsfwEnabled.value, isTrue);
    // The stored preference now actually reaches the API as an unlocked
    // purity filter, not just the UI.
    await pumpUntil(
      tester,
      find.byKey(const ValueKey('wallpaper-tile-alpha')),
      reason: 'discover feed after restart',
    );
    await app.settleUntil(
      tester,
      () => app.network.searches.isNotEmpty,
      reason: 'discover request after restart',
    );
    // Every purity is requested as the explicit `sfw|sketchy|nsfw` bitfield,
    // so this proves NSFW survived the restart instead of being clamped back
    // to SFW.
    expect(app.network.searches.last.purity, '111');
  });

  appTest('blocked tags are normalized and sent as exclusions', (
    tester,
    app,
  ) async {
    await app.launch(tester);
    await openSettings(tester);

    await reveal(tester, find.text('Blocked tags'));
    await app.tap(tester, find.text('Blocked tags'));
    await pumpUntil(
      tester,
      find.textContaining('Hide wallpapers containing these tags'),
      reason: 'blocked tags screen',
    );

    await app.enterText(tester, find.byType(TextField), 'Anime, AI-Generated');
    await app.persistTap(tester, find.text('Save'));
    await pumpFrames(tester, 8);
    expect(app.settings.blockedTags.value, {'anime', 'ai-generated'});

    // The same set in a different spelling normalizes to the same policy, so
    // saving it again must not spend a request on the retained feed.
    final afterFirstSave = app.network.searches.length;
    await openBlockedTags(tester);
    await app.enterText(
      tester,
      find.byType(TextField),
      '  ANIME , AI-Generated ',
    );
    await app.persistTap(tester, find.text('Save'));
    await app.settle(tester);
    expect(app.settings.blockedTags.value, {'anime', 'ai-generated'});
    expect(
      app.network.searches.length,
      afterFirstSave,
      reason: 'an unchanged policy is not a change',
    );

    // Exclusions apply to the next request, not only after a restart.
    await app.tap(tester, backButton());
    await pumpFrames(tester, 8);
    await app.tap(tester, tabLabel('discover'));
    await pumpFrames(tester, 8);
    final semantics = tester.ensureSemantics();
    expect(
      tester.getSemantics(tabLabel('discover')),
      isSemantics(isSelected: true),
      reason: 'Discover becomes the active destination',
    );
    semantics.dispose();
    await app.tap(
      tester,
      find.byKey(const ValueKey('search-trigger-discover')),
    );
    await pumpUntil(tester, find.byType(SearchPage), reason: 'Search page');
    // The expressive search bar edits through EditableText, not TextField.
    await app.enterText(tester, find.byType(EditableText), 'sky');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump(const Duration(milliseconds: 400));
    await pumpFrames(tester, 4);

    final query = app.network.searches.last.query;
    expect(query, contains('sky'));
    expect(query, contains('-anime'));
    expect(query, contains('-ai-generated'));
  });

  appTest('download folder: cancel keeps the default destination', (
    tester,
    app,
  ) async {
    await app.launch(tester);
    await openSettings(tester);
    await pumpUntil(
      tester,
      find.text('Pictures/VanneWallpapers'),
      reason: 'default download path',
    );

    await reveal(tester, find.text('Downloads'));
    // Tapping the row opens the system picker directly (fake: canceled).
    await app.persistTap(tester, find.text('Downloads'));
    await pumpFrames(tester, 8);

    expect(
      app.destination.destination.value,
      const DefaultDownloadDestination(),
    );
    expect(find.text('Pictures/VanneWallpapers'), findsOneWidget);
  });

  appTest('download folder choice persists and a revoked grant surfaces', (
    tester,
    app,
  ) async {
    app.storagePlatform.pickResults
      ..clear()
      ..add(
        const ParentPicked(treeUri: 'content://tree/walls', label: 'Walls'),
      );

    await app.launch(tester);
    await openSettings(tester);

    await reveal(tester, find.text('Downloads'));
    await app.persistTap(tester, find.text('Downloads'));
    await pumpUntil(
      tester,
      find.text('Walls/VanneWallpapers'),
      reason: 'chosen destination in settings',
    );
    expect(app.destination.destination.value.treeUri, 'content://tree/walls');
    expect(
      app.settingsStore.downloadTreeUri,
      'content://tree/walls',
      reason: 'choice is persisted immediately',
    );

    // The trailing reset button returns to the default folder.
    await app.persistTap(tester, find.byTooltip('Use default folder'));
    await pumpUntil(
      tester,
      find.text('Pictures/VanneWallpapers'),
      reason: 'default destination after reset',
    );
    expect(app.destination.destination.value, const DefaultDownloadDestination());
    expect(app.settingsStore.downloadTreeUri, isNull);
    expect(
      app.storagePlatform.releasedParents,
      contains('content://tree/walls'),
      reason: 'reset releases the chosen grant',
    );

    // Picking again still works (the fake repeats its last result).
    await app.persistTap(tester, find.text('Downloads'));
    await pumpUntil(
      tester,
      find.text('Walls/VanneWallpapers'),
      reason: 'chosen destination restored',
    );

    // The OS grant can disappear between launches; the restored destination
    // must say so instead of failing silently at download time.
    app.storagePlatform.checkResult = const ParentAccessLost();
    await app.restart(tester);
    await openSettings(tester);
    await pumpUntil(
      tester,
      find.textContaining('Folder access was lost'),
      reason: 'revoked grant hint',
    );
    expect(app.destination.access.value, DestinationAccess.lost);
  });

  appTest('remembered filters restore per surface after a restart', (
    tester,
    app,
  ) async {
    await app.launch(tester);
    await openSettings(tester);
    await reveal(tester, find.text('Remember filters'));
    await app.persistTap(tester, find.text('Remember filters'));
    await app.settle(tester);
    expect(app.settings.rememberFilters.value, isTrue);
    expect(app.settingsStore.rememberFilters, isTrue);

    // Discover: Most viewed + Anime through the sheet. Applying persists,
    // so the tap runs on the real event loop.
    await app.tap(tester, tabLabel('discover'));
    await pumpUntil(tester, tile('alpha'), reason: 'discover feed');
    final before = app.network.searches.length;
    await app.tap(tester, find.bySemanticsLabel('Sort and filter'));
    await pumpUntil(tester, find.text('Sort & Filter'), reason: 'sheet');
    await app.tap(tester, find.text('Most viewed'));
    await app.tap(
      tester,
      find.descendant(
        of: find.byType(FeedFilterSheetContent),
        matching: find.text('Anime'),
      ),
    );
    await app.persistTap(tester, find.text('Apply'));
    await app.settleUntil(
      tester,
      () => app.network.searches.length == before + 1,
      reason: 'discover filtered request',
    );
    expect(app.network.searches.last.sorting, 'views');
    expect(app.network.searches.last.categories, '110');

    // Search: commit a query, then apply a different filter (Hot).
    await app.tap(tester, find.byKey(const ValueKey('search-trigger-discover')));
    await pumpUntil(tester, find.byType(SearchPage), reason: 'search page');
    await app.enterText(tester, find.byType(EditableText), 'sky');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await pumpFrames(tester, 12, const Duration(milliseconds: 50));
    final afterQuery = app.network.searches.length;
    expect(afterQuery, greaterThan(before + 1));
    await app.tap(tester, find.bySemanticsLabel('Sort and filter'));
    await pumpUntil(
      tester,
      find.text('Sort & Filter'),
      reason: 'search sheet',
    );
    await app.tap(tester, find.text('Hot'));
    await app.persistTap(tester, find.text('Apply'));
    await app.settleUntil(
      tester,
      () => app.network.searches.length == afterQuery + 1,
      reason: 'search filtered request',
    );
    expect(app.network.searches.last.sorting, 'hot');
    expect(app.network.searches.last.query, contains('sky'));

    // Relaunch: Discover's first request uses its restored filter.
    final beforeRestart = app.network.searches.length;
    await app.restart(tester);
    await pumpUntil(tester, tile('alpha'), reason: 'discover after restart');
    final discoverAfterRestart = app.network.searches
        .sublist(beforeRestart)
        .first;
    expect(
      discoverAfterRestart.sorting,
      'views',
      reason: 'Discover restored its own filter',
    );
    expect(discoverAfterRestart.categories, '110');

    // Search restored its own (Hot), and the old query text is not kept.
    await app.tap(tester, find.byKey(const ValueKey('search-trigger-discover')));
    await pumpUntil(tester, find.byType(SearchPage), reason: 'search again');
    final beforeSubmit = app.network.searches.length;
    await app.enterText(tester, find.byType(EditableText), 'sea');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await pumpFrames(tester, 12, const Duration(milliseconds: 50));
    await app.settleUntil(
      tester,
      () => app.network.searches.length > beforeSubmit,
      reason: 'search after restart sent',
    );
    expect(
      app.network.searches.last.sorting,
      'hot',
      reason: 'Search kept its own filter, not Discover\'s',
    );
    expect(app.network.searches.last.query, contains('sea'));
    expect(app.network.searches.last.query, isNot(contains('sky')));
  });

  appTest('turning remember filters off clears them for the next launch', (
    tester,
    app,
  ) async {
    await app.launch(tester);
    await openSettings(tester);
    await reveal(tester, find.text('Remember filters'));
    await app.persistTap(tester, find.text('Remember filters'));
    await app.settle(tester);

    await app.tap(tester, tabLabel('discover'));
    await pumpUntil(tester, tile('alpha'), reason: 'discover feed');
    await app.persistTap(tester, find.text('Anime').first);
    await app.settleUntil(
      tester,
      () => app.network.searches.length >= 2,
      reason: 'anime request sent',
    );
    expect(app.network.searches.last.categories, '110');
    expect(app.settingsStore.discoverFilterTokens, isNotEmpty);

    await openSettings(tester);
    await reveal(tester, find.text('Remember filters'));
    await app.persistTap(tester, find.text('Remember filters'));
    await app.settle(tester);
    expect(app.settings.rememberFilters.value, isFalse);
    expect(
      app.settingsStore.discoverFilterTokens,
      isEmpty,
      reason: 'disabling clears the stored Discover filter',
    );
    expect(app.settingsStore.searchFilterTokens, isEmpty);

    final beforeRestart = app.network.searches.length;
    await app.restart(tester);
    await pumpUntil(tester, tile('alpha'), reason: 'discover after restart');
    final afterRestart = app.network.searches.sublist(beforeRestart).first;
    expect(afterRestart.categories, '100');
    expect(afterRestart.sorting, isEmpty);
  });

  // Purity, blocked tags and the API key are read fresh by every request, so a
  // feed that is already on screen is stale as soon as one of them changes.
  // Discover is retained across tab switches, which is exactly the situation
  // where old-policy results used to stay visible.
  appTest(
    'content policy changes refresh the retained Discover feed',
    (tester, app) async {
      // Answers are chosen by the purity the app actually sent, so a page can
      // never be attributed to the wrong policy: `100` is SFW only and `111`
      // allows every purity. A tile that survives a change is a stale result.
      app.network.searchHandler = (call) async => switch (call.purity) {
        '111' => searchPageJson(const ['unlocked']),
        _ => searchPageJson(const ['plain', 'beta']),
      };

      await app.launch(tester);
      await pumpUntil(tester, tile('plain'), reason: 'discover feed');
      expect(
        app.network.searches.last.purity,
        '100',
        reason: 'a locked feed asks for SFW only',
      );

      await openSettings(tester);
      await reveal(tester, find.text('Show NSFW wallpapers'));
      await app.persistTap(tester, find.text('Show NSFW wallpapers'));
      await app.settleUntil(
        tester,
        () => app.network.searches.length >= 2,
        reason: 'discover refetch after unlocking NSFW',
      );
      final unlocked = app.network.searches.last;
      expect(unlocked.page, 1, reason: 'pagination restarts at page 1');
      expect(
        unlocked.purity,
        '111',
        reason: 'an unlocked, NSFW-enabled feed asks for every purity',
      );

      // The retained Discover tab shows the new page instead of the old one.
      await app.tap(tester, tabLabel('discover'));
      await pumpFrames(tester, 8);
      await pumpUntil(tester, tile('unlocked'), reason: 'refetched feed');
      expect(
        tile('plain'),
        findsNothing,
        reason: 'old-policy results are dropped, not left in the grid',
      );

      // Disabling NSFW again must bring the feed back under SFW.
      await app.tap(tester, tabLabel('settings'));
      await pumpFrames(tester, 8);
      await reveal(tester, find.text('Show NSFW wallpapers'));
      await app.persistTap(tester, find.text('Show NSFW wallpapers'));
      await app.settleUntil(
        tester,
        () => app.network.searches.length >= 3,
        reason: 'discover refetch after disabling NSFW',
      );
      expect(
        app.network.searches.last.purity,
        '100',
        reason: 'a disabled preference goes back to SFW only',
      );

      await app.tap(tester, tabLabel('discover'));
      await pumpFrames(tester, 8);
      await pumpUntil(tester, tile('beta'), reason: 'feed back under SFW');
      expect(tile('plain'), findsOneWidget);
      expect(
        tile('unlocked'),
        findsNothing,
        reason: 'the unlocked page cannot survive the change back to SFW',
      );
    },
    // A configured key, like an installed user who already authenticated.
    create: () =>
        TestApp(secureStorage: {SecureApiKeyStore.storageKey: 'stored-key'}),
  );

  appTest(
    'removing the API key refreshes the retained feed under SFW',
    (tester, app) async {
      app.network.searchHandler = (call) async => switch (call.purity) {
        '111' => searchPageJson(const ['unlocked']),
        _ => searchPageJson(const ['plain']),
      };

      await app.launch(tester);
      await pumpUntil(tester, tile('plain'), reason: 'discover feed');
      expect(app.network.searches.last.purity, '100', reason: 'SFW only');

      await openSettings(tester);
      await reveal(tester, find.text('Show NSFW wallpapers'));
      await app.persistTap(tester, find.text('Show NSFW wallpapers'));
      await app.settleUntil(
        tester,
        () => app.network.searches.length >= 2,
        reason: 'unlocked feed',
      );
      expect(app.settings.nsfwEnabled.value, isTrue);

      final beforeRemoval = app.network.searches.length;
      await reveal(tester, find.text('API key'));
      await app.tap(tester, find.text('API key'));
      await pumpUntil(
        tester,
        find.text('A key is saved on this device.'),
        reason: 'configured key',
      );

      // Cancelling the confirmation keeps the key, so the unlocked feed stays.
      await app.persistTap(tester, find.text('Remove key'));
      await pumpUntil(tester, find.text('Remove API key?'), reason: 'confirm');
      expect(
        find.text(
          'NSFW access will be disabled until another key is configured.',
        ),
        findsOneWidget,
      );
      await app.persistTap(tester, find.text('Cancel'));
      await pumpFrames(tester, 6);
      expect(app.settings.hasApiKey.value, isTrue);

      await reveal(tester, find.text('Remove key'));
      await app.persistTap(tester, find.text('Remove key'));
      await pumpUntil(tester, find.text('Remove API key?'), reason: 'confirm');
      await app.persistTap(tester, find.text('Remove'));
      await app.settleUntil(
        tester,
        () => app.network.searches.length > beforeRemoval,
        reason: 'discover refetch after removal',
      );

      // Removing the key disables NSFW in the same step, so the retained feed
      // restarts once — already under SFW — instead of twice.
      expect(app.settings.hasApiKey.value, isFalse);
      expect(app.repository.isAuthenticated, isFalse);
      expect(app.settings.nsfwEnabled.value, isFalse);
      expect(app.settingsStore.nsfwEnabled, isFalse);
      expect(app.secureStorage, isEmpty);
      expect(
        app.network.searches.last.purity,
        '100',
        reason: 'the refetch asks for SFW only, never the unlocked set',
      );
      expect(
        app.network.searches.length,
        beforeRemoval + 1,
        reason: 'one policy event means one refetch',
      );

      // Removing a key keeps the user on the key screen; back to the shell.
      await app.tap(tester, backButton());
      await pumpFrames(tester, 8);
      await app.tap(tester, tabLabel('discover'));
      await pumpFrames(tester, 8);
      await pumpUntil(tester, tile('plain'), reason: 'feed under SFW');
      expect(
        tile('unlocked'),
        findsNothing,
        reason: 'items loaded with the key are no longer shown',
      );
    },
    create: () =>
        TestApp(secureStorage: {SecureApiKeyStore.storageKey: 'stored-key'}),
  );

  appTest('saving a blocked tag restarts a partly scrolled Discover feed', (
    tester,
    app,
  ) async {
    // Page 2 is held open so the policy can change while it is in flight.
    final stalePage = Completer<Map<String, dynamic>>();
    app.network.searchHandler = (call) {
      if (call.excludedTags.contains('anime')) {
        return Future.value(
          searchPageJson(const ['filtered'], currentPage: 1, lastPage: 1),
        );
      }
      if (call.page == 2) return stalePage.future;
      return Future.value(
        searchPageJson(
          const ['a1', 'a2', 'a3', 'a4', 'a5', 'a6', 'a7', 'a8'],
          currentPage: 1,
          lastPage: 2,
        ),
      );
    };

    await app.launch(tester);
    await pumpUntil(tester, tile('a1'), reason: 'discover feed');

    // A user who has already paged into the feed.
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -2000),
    );
    await pumpFrames(tester, 10, const Duration(milliseconds: 100));
    await app.settleUntil(
      tester,
      () => app.network.searches.any((call) => call.page == 2),
      reason: 'second discover page',
    );

    await openSettings(tester);
    await openBlockedTags(tester);
    await app.enterText(tester, find.byType(TextField), 'anime');
    await app.persistTap(tester, find.text('Save'));
    await app.settleUntil(
      tester,
      () => app.network.searches.last.excludedTags.contains('anime'),
      reason: 'discover refetch with the new exclusion',
    );

    final excluded = app.network.searches.last;
    expect(excluded.page, 1, reason: 'exclusions restart pagination');
    expect(excluded.query, '-anime', reason: 'the tag travels as a -tag token');

    // The page fetched under the old policy arrives last and must be dropped.
    await tester.runAsync(() async {
      stalePage.complete(
        searchPageJson(const ['stale'], currentPage: 2, lastPage: 2),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await app.settle(tester);

    // The editor is a pushed screen: the shell (and its destinations) is not
    // reachable until it pops.
    await app.tap(tester, backButton());
    await pumpFrames(tester, 8);
    await app.tap(tester, tabLabel('discover'));
    await pumpFrames(tester, 8);
    await pumpUntil(tester, tile('filtered'), reason: 'filtered feed');
    expect(
      tile('a1'),
      findsNothing,
      reason: 'results fetched before the exclusion are not shown',
    );
    expect(
      tile('stale'),
      findsNothing,
      reason: 'a page fetched under the old policy never lands',
    );
  });
}
