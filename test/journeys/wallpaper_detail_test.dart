import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show OffsetLayer, RenderParagraph;
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:intl/intl.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:system_wallpaper/system_wallpaper.dart';
import 'package:vanne/app/router/app_route.dart';
import 'package:vanne/app/theme/app_motion.dart';
import 'package:vanne/features/wallpaper_detail/presentation/widgets/wallpaper_action_bar.dart';
import 'package:vanne/shared/widgets/favorite_toggle_button.dart';
import 'package:vanne/shared/widgets/app_snack.dart';

import '../support/fake_wallhaven.dart';
import '../support/fixtures.dart';
import '../support/test_app.dart';

/// The wallpaper detail screen is where a wallpaper becomes an action:
/// inspect metadata, favorite, save, apply. These journeys cover the
/// progressive load, the destructive platform calls (through recording
/// fakes), and the failure/duplicate-submit paths that would otherwise
/// reach the OS unguarded.
void main() => registerWallpaperDetailJourneys();

void registerWallpaperDetailJourneys({bool transitionOnly = false}) {
  const screenshotPath = String.fromEnvironment('ACTION_GROUP_SCREENSHOT');
  const restingScreenshotPath = String.fromEnvironment(
    'DETAIL_RESTING_SCREENSHOT',
  );
  const expandedScreenshotPath = String.fromEnvironment(
    'DETAIL_EXPANDED_SCREENSHOT',
  );
  if (screenshotPath.isNotEmpty ||
      restingScreenshotPath.isNotEmpty ||
      expandedScreenshotPath.isNotEmpty) {
    setUpAll(() async {
      for (final style in ['Bold', 'Regular', 'Fill']) {
        final suffix = style == 'Regular' ? '' : '-$style';
        final loader =
            FontLoader(
              'packages/phosphoricons_flutter/Phosphor$style',
            )..addFont(
              rootBundle.load(
                'packages/phosphoricons_flutter/lib/fonts/Phosphor$suffix.ttf',
              ),
            );
        await loader.load();
      }
    });
  }
  Finder tile(String id) => find.byKey(ValueKey('wallpaper-tile-$id'));
  // The group also renders invisible measurement copies after its actions.
  final download = find.byIcon(PhosphorIconsBold.cloudArrowDown).first;
  final openSource = find.byIcon(PhosphorIconsBold.linkSimple).first;
  final back = find.byIcon(PhosphorIconsBold.arrowLeft).first;

  Future<void> captureScreenshot(WidgetTester tester, String path) async {
    if (path.isEmpty) return;
    await tester.runAsync(() async {
      final layer =
          tester.binding.renderViews.single.debugLayer! as OffsetLayer;
      final image = await layer.toImage(
        Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio),
      );
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(path).writeAsBytes(bytes!.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    });
  }

  /// Expand detail content when a requested action or metadata is below the
  /// resting peek.
  Future<void> revealSheet(WidgetTester tester, Finder finder) async {
    await tester.drag(
      find.byType(CustomScrollView).last,
      const Offset(0, -300),
    );
    await pumpFrames(tester, 6, const Duration(milliseconds: 100));
    await tester.ensureVisible(finder);
    await tester.pump(const Duration(milliseconds: 120));
  }

  Future<void> tapSheet(WidgetTester tester, TestApp app, Finder finder) async {
    if (finder.hitTestable().evaluate().isEmpty) {
      await revealSheet(tester, finder);
    }
    // After a set-popup closes, the dock restores from its immersive
    // preview over a few frames; on slow runners a tap can land inside
    // that window and miss. Wait until the action accepts hits again.
    await app.settleUntil(
      tester,
      () => finder.hitTestable().evaluate().isNotEmpty,
      reason: 'sheet action actionable',
      maxRounds: 120,
    );
    await app.persistTap(tester, finder);
  }

  /// Snackbars cover the bottom action row. Their timers run in the real
  /// zone, so tests dismiss them explicitly instead of waiting.
  Future<void> clearSnack(WidgetTester tester) async {
    AppSnack.messengerKey.currentState?.clearSnackBars();
    await pumpFrames(tester, 6);
  }

  Future<void> openDetail(
    WidgetTester tester,
    TestApp app, {
    bool waitForDetails = true,
  }) async {
    await app.launch(tester);
    await pumpUntil(tester, tile('alpha'), reason: 'discover tile');
    await app.tap(tester, tile('alpha'));
    await pumpUntil(
      tester,
      find.byType(WallpaperDetailPage),
      reason: 'detail route',
    );
    if (waitForDetails) {
      // Actions and metadata only render once /w/{id} resolves.
      await pumpUntil(
        tester,
        find.textContaining('fixture-user', findRichText: true),
        reason: 'detail metadata loaded',
      );
    }
  }

  Finder dockSetAction() => find.descendant(
    of: find.byType(WallpaperActionBar),
    matching: find.bySemanticsLabel('Set wallpaper'),
  );

  if (!transitionOnly) {
    appTest('dragging to reframe hides the chrome until release', (
      tester,
      app,
    ) async {
      await openDetail(tester, app);

      List<double> ancestorOpacities(Finder finder) => find
          .ancestor(
            of: finder,
            matching: find.byType(AnimatedOpacity),
          )
          .evaluate()
          .map((element) => (element.widget as AnimatedOpacity).opacity)
          .toList();

      // The alpha fixture (1080x1920) overflows the 412x915 surface,
      // so the hint shows until the first pan.
      final hint = find.text('Drag to reframe');
      expect(ancestorOpacities(hint), contains(1));
      expect(ancestorOpacities(back), isNot(contains(0)));

      final gesture = await tester.startGesture(const Offset(206, 300));
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();

      // While reframing, back button and sheet hide like tap-and-hold.
      expect(ancestorOpacities(back), contains(0));
      expect(ancestorOpacities(dockSetAction()), contains(0));

      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      // Release restores the chrome; the hint stays dismissed.
      expect(ancestorOpacities(back), isNot(contains(0)));
      expect(ancestorOpacities(dockSetAction()), isNot(contains(0)));
      expect(ancestorOpacities(hint), contains(0));
    });

    appTest('the reframe hint fades on its own after a few seconds', (
      tester,
      app,
    ) async {
      await openDetail(tester, app);

      List<double> hintOpacities() => find
          .ancestor(
            of: find.text('Drag to reframe'),
            matching: find.byType(AnimatedOpacity),
          )
          .evaluate()
          .map((element) => (element.widget as AnimatedOpacity).opacity)
          .toList();

      expect(hintOpacities(), contains(1));

      // No pan: the hint expires by itself, chrome untouched.
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(AppMotion.transition);

      expect(hintOpacities(), contains(0));
      expect(hintOpacities(), isNot(contains(1)));
    });

    appTest('independent action targets fit across responsive widths', (
      tester,
      app,
    ) async {
      for (final width in [320.0, 412.0, 768.0]) {
        tester.view.physicalSize = Size(width, 915);
        if (width == 320) {
          await openDetail(tester, app);
        } else {
          await pumpFrames(tester, 2);
        }
        await revealSheet(tester, openSource);
        final buttons = find.descendant(
          of: find.byType(WallpaperActionBar),
          matching: find.byWidgetPredicate(
            (widget) => widget is M3EButton || widget is M3EIconButton,
          ),
        );
        final left = tester.getRect(buttons.at(0));
        final middle = tester.getRect(buttons.at(1));
        final right = tester.getRect(buttons.at(2));
        final bar = tester.getRect(find.byType(WallpaperActionBar));
        expect(left.left, greaterThanOrEqualTo(bar.left));
        expect(right.right, lessThanOrEqualTo(bar.right));
        expect(left.width, closeTo(left.height, 1));
        expect(right.width, closeTo(right.height, 1));
        for (final target in [left, middle, right]) {
          expect(target.width, greaterThanOrEqualTo(48));
          expect(target.height, greaterThanOrEqualTo(48));
        }
        expect(tester.takeException(), isNull);
      }
    });
  }

  appTest('Set keeps its fill and shape through press and preparation', (
    tester,
    app,
  ) async {
    final gate = Completer<void>();
    app.network.imageGate = gate.future;
    addTearDown(() {
      if (!gate.isCompleted) gate.complete();
    });
    await openDetail(tester, app);
    await revealSheet(tester, dockSetAction());
    final buttons = find.descendant(
      of: find.byType(WallpaperActionBar),
      matching: find.byType(M3EButton),
    );
    final surface = find
        .descendant(of: buttons, matching: find.byType(Material))
        .first;
    final primary = tester.widget<Material>(surface).color;
    final restingShape = tester.widget<Material>(surface).shape;
    final restingBounds = tester.getRect(surface);
    final gesture = await tester.startGesture(
      tester.getCenter(dockSetAction()),
    );
    try {
      for (var frame = 0; frame < 12; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.widget<Material>(surface).shape, restingShape);
        expect(tester.getRect(surface), restingBounds);
      }
    } finally {
      await tester.runAsync(() => gesture.up());
    }
    for (var frame = 0; frame < 18; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getRect(surface), restingBounds);
      expect(tester.widget<Material>(surface).shape, restingShape);
      expect(tester.widget<Material>(surface).color, primary);
    }
    await app.settleUntil(
      tester,
      () => !tester.widget<M3EButton>(buttons).enabled,
      reason: 'Set disabled while preparing',
    );
    expect(tester.widget<Material>(surface).color, primary);
    expect(tester.widget<Material>(surface).shape, restingShape);
    expect(
      tester.widget<M3EButton>(buttons).semanticLabel,
      'Preparing wallpaper',
    );
    await tester.runAsync(() async => gate.complete());
    await app.settleUntil(
      tester,
      () => find.text('Home Screen').evaluate().isNotEmpty,
      reason: 'set options appear after preparation',
      maxRounds: 300,
    );
  });

  appTest('initial detail actions are visible without opening the sheet', (
    tester,
    app,
  ) async {
    await openDetail(tester, app);
    await pumpFrames(tester, 12, const Duration(milliseconds: 100));
    await captureScreenshot(tester, restingScreenshotPath);

    final set = dockSetAction();
    expect(set.hitTestable(), findsOneWidget);
    expect(download.hitTestable(), findsOneWidget);
    await tester.runAsync(() => tester.tap(set));
    await app.settleUntil(
      tester,
      () => find.text('Home Screen').evaluate().isNotEmpty,
      reason: 'set options from the resting detail view',
      maxRounds: 300,
    );
    expect(find.text('Home Screen'), findsOneWidget);
  });

  appTest('resting action dock has floating gutters and Set wallpaper label', (
    tester,
    app,
  ) async {
    tester.view.padding = const FakeViewPadding(bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    await openDetail(tester, app);
    final dockFinder = find.byType(ClipRRect).first;
    final dock = tester.getRect(dockFinder);
    final actionBar = tester.getRect(find.byType(WallpaperActionBar));
    expect(dock.left, closeTo(16, 1));
    expect(
      tester.view.physicalSize.width / tester.view.devicePixelRatio -
          dock.right,
      closeTo(16, 1),
    );
    expect(actionBar.left, closeTo(dock.left + 16, 1));
    expect(actionBar.right, closeTo(dock.right - 16, 1));
    expect(
      tester.view.physicalSize.height / tester.view.devicePixelRatio -
          dock.bottom,
      closeTo(56, 1),
    );
    expect(dockSetAction().hitTestable(), findsOneWidget);
    final buttons = find.descendant(
      of: find.byType(WallpaperActionBar),
      matching: find.byType(M3EButton),
    );
    for (var index = 0; index < buttons.evaluate().length; index++) {
      final rect = tester.getRect(buttons.at(index));
      expect(rect.width, greaterThanOrEqualTo(48));
      expect(rect.height, greaterThanOrEqualTo(48));
    }
    expect(tester.takeException(), isNull);
  });

  appTest('detail metadata and favorite state stay independent', (
    tester,
    app,
  ) async {
    await openDetail(tester, app);
    final header = find.byKey(const ValueKey('wallpaper-detail-header'));
    final favorite = find.byType(FavoriteToggleButton);
    expect(favorite, findsOneWidget);
    expect(find.descendant(of: header, matching: favorite), findsOneWidget);
    expect(favorite.hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('wallpaper-uploader')), findsOneWidget);
    final uploadAge = find.byKey(const ValueKey('wallpaper-upload-age'));
    expect(uploadAge, findsOneWidget);
    final favoriteBounds = tester.getRect(favorite);
    final uploadAgeBounds = tester.getRect(uploadAge);
    expect(uploadAgeBounds.top, greaterThan(favoriteBounds.top));
    // Age is a grid chip now: second row, left of the favourite column.
    expect(uploadAgeBounds.right, lessThan(favoriteBounds.left));
    final uploaderBounds = tester.getRect(
      find.byKey(const ValueKey('wallpaper-uploader')),
    );
    expect(uploadAgeBounds.top, closeTo(uploaderBounds.top, 1));
    expect(favoriteBounds.width, greaterThanOrEqualTo(48));
    expect(favoriteBounds.height, greaterThanOrEqualTo(48));
    expect(tester.widget<Text>(find.text('1080x1920')).style?.fontSize, 13);
    expect(tester.widget<Text>(find.text('1 KB')).style?.fontSize, 13);
    expect(
      find.textContaining('2 favorites', findRichText: true),
      findsNothing,
    );

    final m3eFavorite = find.descendant(
      of: favorite,
      matching: find.byType(M3EIconButton),
    );
    final buttonBefore = tester.widget<M3EIconButton>(m3eFavorite);
    expect(buttonBefore.shape, M3EIconButtonShapeVariant.round);
    expect(buttonBefore.isSelected, isNull);
    expect(buttonBefore.visualSize, const Size.square(56));
    expect(
      find.descendant(
        of: favorite,
        matching: find.byIcon(PhosphorIconsBold.heart),
      ),
      findsOneWidget,
    );

    await app.persistTap(tester, favorite);
    expect(app.favorites.favoriteIds.value, contains('alpha'));
    expect(tester.widget<FavoriteToggleButton>(favorite).selected, isTrue);
    final buttonAfter = tester.widget<M3EIconButton>(m3eFavorite);
    expect(buttonAfter.shape, buttonBefore.shape);
    expect(buttonAfter.isSelected, isNull);
    final filledHeart = find.descendant(
      of: favorite,
      matching: find.byIcon(PhosphorIconsFill.heart),
    );
    expect(filledHeart, findsOneWidget);
    expect(tester.widget<Icon>(filledHeart).color, Colors.red);

    await tester.tap(find.bySemanticsLabel('Expand wallpaper details'));
    await pumpFrames(tester, 10, const Duration(milliseconds: 100));
    expect(favorite.hitTestable(), findsOneWidget);
  });

  appTest('detail exposes the parsed upload age accessibly', (
    tester,
    app,
  ) async {
    final createdAt = DateFormat('yyyy-MM-dd HH:mm:ss')
        .format(DateTime.now().toUtc().subtract(const Duration(hours: 4)));
    app.network.detailHandler = (id) async =>
        wallpaperDetailsJson(id, createdAt: createdAt);

    await openDetail(tester, app);
    // Chip shows the bare age; the full label lives in semantics.
    expect(find.text('4 hours ago'), findsOneWidget);
    expect(find.bySemanticsLabel('Uploaded 4 hours ago'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  appTest('header chips survive long values at phone and narrow widths', (
    tester,
    app,
  ) async {
    app.network.detailHandler = (id) async {
      final json = wallpaperDetailsJson(
        id,
        uploader: 'a-very-long-uploader-name-for-wallhaven',
        createdAt: DateFormat('yyyy-MM-dd HH:mm:ss').format(
          DateTime.now().toUtc().subtract(const Duration(minutes: 45)),
        ),
      );
      final data = json['data'] as Map<String, dynamic>;
      data['dimension_x'] = 7680;
      data['dimension_y'] = 4320;
      data['resolution'] = '7680x4320';
      data['file_size'] = 9876543210;
      return json;
    };

    await openDetail(tester, app, waitForDetails: false);
    await pumpUntil(
      tester,
      find.bySemanticsLabel('by a-very-long-uploader-name-for-wallhaven'),
      reason: 'long-value detail metadata loaded',
    );

    // Full values stay in semantics even where chips must ellipsise.
    expect(
      find.bySemanticsLabel('by a-very-long-uploader-name-for-wallhaven'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Uploaded 45 minutes ago'), findsOneWidget);
    expect(find.text('45 min ago'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(320, 915);
    await pumpFrames(tester, 4);
    expect(
      find.byKey(const ValueKey('wallpaper-uploader')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('wallpaper-upload-age')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  appTest('actions remain accessible after expanding and scrolling tags', (
    tester,
    app,
  ) async {
    app.network.detailHandler = (id) async =>
        wallpaperDetailsJson(id, tags: [for (var i = 0; i < 14; i++) 'tag-$i']);
    await openDetail(tester, app);
    await pumpFrames(tester, 10, const Duration(milliseconds: 100));

    final expandTags = find.text('+12').first;
    await tester.drag(
      find.byType(CustomScrollView).last,
      const Offset(0, -600),
    );
    await pumpFrames(tester, 12, const Duration(milliseconds: 100));
    await tester.ensureVisible(expandTags);
    await app.tap(tester, expandTags);
    await tester.ensureVisible(find.text('tag-13'));
    await pumpFrames(tester, 6);
    await captureScreenshot(tester, expandedScreenshotPath);

    final set = dockSetAction();
    expect(set.hitTestable(), findsOneWidget);
    expect(download.hitTestable(), findsOneWidget);
    final setBounds = tester.getRect(set);
    final downloadBounds = tester.getRect(download);
    await tester.drag(
      find.byType(CustomScrollView).last,
      const Offset(0, -220),
    );
    await pumpFrames(tester, 6);

    expect(set.hitTestable(), findsOneWidget);
    expect(download.hitTestable(), findsOneWidget);
    expect(tester.getRect(set), setBounds);
    expect(tester.getRect(download), downloadBounds);
    expect(tester.takeException(), isNull);
  });

  appTest('bottom safe area stays clear of detail actions', (
    tester,
    app,
  ) async {
    tester.view.padding = const FakeViewPadding(bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    await openDetail(tester, app);

    void expectAboveSystemInset() {
      final safeBottom = tester.view.physicalSize.height - 48;
      expect(
        tester.getRect(find.byType(WallpaperActionBar)).bottom,
        lessThanOrEqualTo(safeBottom),
      );
    }

    expectAboveSystemInset();
    await tester.drag(
      find.byType(CustomScrollView).last,
      const Offset(0, -600),
    );
    await pumpFrames(tester, 12, const Duration(milliseconds: 100));
    expectAboveSystemInset();

    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 420));
    await pumpFrames(tester, 12, const Duration(milliseconds: 100));
    final restore = find.bySemanticsLabel('Expand wallpaper details');
    expect(restore.hitTestable(), findsOneWidget);
    expect(
      tester.getRect(restore).bottom,
      lessThanOrEqualTo(tester.view.physicalSize.height - 48),
    );
    await tester.tap(restore);
    await pumpFrames(tester, 12, const Duration(milliseconds: 100));
    expectAboveSystemInset();
    expect(tester.takeException(), isNull);
  });

  appTest('resting detail panel height is content-driven across view heights', (
    tester,
    app,
  ) async {
    await openDetail(tester, app);
    await pumpFrames(tester, 12, const Duration(milliseconds: 100));
    final sheetFinder = find.byType(DraggableScrollableSheet);
    double sheetHeight() {
      final sheet = tester.widget<DraggableScrollableSheet>(sheetFinder);
      return sheet.controller!.size * tester.view.physicalSize.height;
    }

    final firstHeight = sheetHeight();

    tester.view.physicalSize = const Size(412, 1000);
    await pumpFrames(tester, 12, const Duration(milliseconds: 100));
    final secondHeight = sheetHeight();
    expect(secondHeight, closeTo(firstHeight, 2));
    expect(tester.takeException(), isNull);
  });

  appTest('detail remains usable at narrow width and large text', (
    tester,
    app,
  ) async {
    tester.view.physicalSize = const Size(320, 915);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    app.network.detailHandler = (id) async {
      final details = wallpaperDetailsJson(
        id,
        uploader: 'A very long uploader name for narrow responsive layouts',
        tags: [for (var index = 0; index < 14; index++) 'tag-$index'],
      );
      (details['data'] as Map<String, dynamic>)['colors'] = [
        '#123456',
        '#ABCDEF',
        '#654321',
        '#FEDCBA',
      ];
      return details;
    };
    await openDetail(tester, app, waitForDetails: false);
    await pumpUntil(
      tester,
      find.textContaining(
        'A very long uploader name for narrow responsive layouts',
        findRichText: true,
      ),
      reason: 'long uploader metadata loaded',
    );

    expect(find.byType(FavoriteToggleButton).hitTestable(), findsOneWidget);
    expect(dockSetAction().hitTestable(), findsOneWidget);
    final setLabel = find.descendant(
      of: find.byType(WallpaperActionBar),
      matching: find.text('Set wallpaper'),
    );
    expect(setLabel, findsOneWidget);
    expect(
      tester.renderObject<RenderParagraph>(setLabel).didExceedMaxLines,
      isFalse,
      reason: 'the narrow action label must not be ellipsized',
    );
    expect(
      find.textContaining(
        'A very long uploader name for narrow responsive layouts',
        findRichText: true,
      ),
      findsOneWidget,
    );
    await tester.drag(
      find.byType(CustomScrollView).last,
      const Offset(0, -600),
    );
    await pumpFrames(tester, 12, const Duration(milliseconds: 100));
    final firstTagTarget = find.ancestor(
      of: find.text('tag-0'),
      matching: find.byType(InkWell),
    );
    final overflowTarget = find.ancestor(
      of: find.text('+12').first,
      matching: find.byType(InkWell),
    );
    // Tag chips size to their labels, so short tags can be slightly narrower
    // than 48dp. Their vertical hit target and the fixed-width overflow
    // control still meet the 48dp minimum.
    expect(tester.getSize(firstTagTarget).height, greaterThanOrEqualTo(48));
    final overflowSize = tester.getSize(overflowTarget);
    expect(overflowSize.width, greaterThanOrEqualTo(48));
    expect(overflowSize.height, greaterThanOrEqualTo(48));
    await tester.ensureVisible(overflowTarget);
    await app.tap(tester, find.text('+12').first);
    for (final hex in ['#123456', '#ABCDEF', '#654321', '#FEDCBA']) {
      expect(find.bySemanticsLabel('View $hex wallpapers'), findsOneWidget);
    }
    expect(download.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // The emulator entry point needs the user-reported real-engine transition
  // regression, not another run of every workflow already covered by smoke.
  if (transitionOnly) return;

  appTest('listing data renders first, then full details enrich it', (
    tester,
    app,
  ) async {
    final details = Completer<Map<String, dynamic>>();
    app.network.detailHandler = (id) => details.future;

    await openDetail(tester, app, waitForDetails: false);

    // The listing snapshot paints the image immediately and the sheet shows
    // a bounded loading state — the route itself is never blocked.
    expect(find.byType(WallpaperDetailPage), findsOneWidget);
    expect(find.byType(M3ELoadingIndicator), findsWidgets);
    expect(
      find.textContaining('fixture-user', findRichText: true),
      findsNothing,
    );

    await tester.runAsync(() async {
      details.complete(wallpaperDetailsJson('alpha'));
    });
    await pumpUntil(
      tester,
      find.textContaining('fixture-user', findRichText: true),
      reason: 'uploader from detail payload',
    );
    expect(find.text('landscape'), findsWidgets);
  });

  appTest('a failed detail fetch keeps the screen usable', (tester, app) async {
    app.network.detailHandler = (id) async => throw const FakeOffline();

    await openDetail(tester, app, waitForDetails: false);
    await pumpFrames(tester, 6);

    // No crash and no stuck loading state: listing metadata still renders.
    expect(find.byType(WallpaperDetailPage), findsOneWidget);
    expect(
      find.textContaining('1080x1920', findRichText: true),
      findsOneWidget,
    );
    expect(app.network.detailIds, ['alpha']);
  });

  appTest('favoriting on detail updates the Favorites tab', (
    tester,
    app,
  ) async {
    await openDetail(tester, app);
    await pumpUntil(
      tester,
      find.textContaining('fixture-user', findRichText: true),
      reason: 'details loaded',
    );

    await app.persistTap(
      tester,
      find.byKey(const ValueKey('favorite-outline')),
    );
    expect(app.favorites.favoriteIds.value, contains('alpha'));

    // The detail heart reflects the shared state immediately.
    final filledHeartIcons = find.descendant(
      of: find.byKey(const ValueKey('favorite-filled')),
      matching: find.byType(Icon),
      matchRoot: true,
    );
    expect(filledHeartIcons, findsOneWidget);
    final selectedHeartColor = tester.widget<Icon>(filledHeartIcons).color;
    expect(selectedHeartColor, Colors.red);

    await app.tap(tester, back);
    await pumpFrames(tester, 8);
    await app.tap(tester, shellDestination('favorites'));
    await pumpUntil(tester, tile('alpha'), reason: 'favorite in Favorites tab');
  });

  appTest('a missing browser reports instead of failing silently', (
    tester,
    app,
  ) async {
    app.urlLauncher.succeeds = false;
    await openDetail(tester, app);
    await revealSheet(tester, openSource);
    final downloadAction = find.bySemanticsLabel('Download wallpaper');
    final setAction = dockSetAction();
    final linkAction = find.bySemanticsLabel('Open on Wallhaven');
    for (final action in [downloadAction, setAction, linkAction]) {
      final size = tester.getSize(action);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }
    expect(
      tester.getCenter(setAction).dx,
      closeTo(tester.getCenter(find.byType(M3EButton)).dx, 1),
    );
    if (screenshotPath.isNotEmpty) {
      await tester.runAsync(() async {
        final layer =
            tester.binding.renderViews.single.debugLayer! as OffsetLayer;
        final image = await layer.toImage(
          Offset.zero &
              (tester.view.physicalSize / tester.view.devicePixelRatio),
        );
        try {
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(screenshotPath).writeAsBytes(bytes!.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      });
    }

    await tapSheet(tester, app, openSource);
    await pumpUntil(
      tester,
      find.text('No browser available.'),
      reason: 'missing-browser feedback',
    );
    expect(app.urlLauncher.opened, hasLength(1));

    // With a browser available the same action hands over the exact page.
    await clearSnack(tester);
    app.urlLauncher.succeeds = true;
    app.urlLauncher.opened.clear();
    await tapSheet(tester, app, openSource);
    await app.settle(tester);

    expect(app.urlLauncher.opened, [Uri.parse('https://wallhaven.cc/w/alpha')]);
    await tapSheet(tester, app, openSource);
    expect(app.urlLauncher.opened, hasLength(2));
    expect(find.byType(WallpaperActionBar), findsOneWidget);
  });

  appTest('save feedback names the folder that received the file', (
    tester,
    app,
  ) async {
    // A chosen folder exercises the persisted-grant path and proves the
    // confirmation names the folder that actually received the file.
    app.storagePlatform.pickResults
      ..clear()
      ..add(
        const ParentPicked(treeUri: 'content://tree/camera', label: 'Camera'),
      );
    await openDetail(tester, app);
    await app.act(tester, () => app.destination.chooseParent());
    await app.settleUntil(
      tester,
      () => app.destination.destination.value.treeUri != null,
      reason: 'chosen destination active',
    );

    await tapSheet(tester, app, download);
    await app.settleUntil(
      tester,
      () => app.storagePlatform.savedDownloads.isNotEmpty,
      reason: 'platform save invoked',
    );
    await app.settle(tester, rounds: 4);
    await app.settleUntil(
      tester,
      () => app.toasts.contains('Saved to Camera/VanneWallpapers'),
      reason: 'destination-specific save confirmation',
    );

    final saved = app.storagePlatform.savedDownloads.single;
    expect(saved.treeUri, 'content://tree/camera');
  });

  appTest('a failed save surfaces an error and can be retried', (
    tester,
    app,
  ) async {
    await openDetail(tester, app);
    app.storagePlatform.saveResult = const DownloadSaveFailure(
      DownloadSaveErrorCode.io,
      'disk full',
    );

    await tapSheet(tester, app, download);
    await app.settleUntil(
      tester,
      () => app.storagePlatform.savedDownloads.isNotEmpty,
      reason: 'failed save reached platform',
    );
    await app.settle(tester, rounds: 4);
    await pumpUntil(
      tester,
      find.text('Could not save the wallpaper. Please try again.'),
      reason: 'failure feedback',
    );

    // Recovering storage lets the same button succeed. The failure snack
    // overlays the action row, so let it time out first (as a user would).
    await clearSnack(tester);
    app.storagePlatform.saveResult = const DownloadSaveSuccess(
      'content://downloads/retry',
    );
    await tapSheet(tester, app, download);
    await app.settleUntil(
      tester,
      () => app.storagePlatform.savedDownloads.length == 2,
      reason: 'retried save reached platform',
    );
    // Let the save continuation (real zone) publish its snack.
    await app.settle(tester, rounds: 4);
    await app.settleUntil(
      tester,
      () => app.toasts.contains('Saved to Pictures/VanneWallpapers'),
      reason: 'retry confirmation',
    );

    // One platform write per attempt, into the default MediaStore folder.
    expect(app.storagePlatform.savedDownloads, hasLength(2));
    final saved = app.storagePlatform.savedDownloads.last;
    expect(saved.treeUri, isNull);
    expect(saved.mimeType, 'image/jpeg');
    expect(saved.folderName, 'VanneWallpapers');
  });

  appTest('double-tapping save issues exactly one platform write', (
    tester,
    app,
  ) async {
    final gate = Completer<void>();
    app.storagePlatform.saveGate = gate.future;
    await openDetail(tester, app);

    final button = download;
    await revealSheet(tester, button);
    final center = tester.getCenter(button);

    // Two taps dispatched before the first frame rebuilds: the same control
    // receives both, like a fast double-tap on a slow device.
    await tester.runAsync(() async {
      await tester.tap(button);
      await tester.tap(button);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pump();
    await app.settleUntil(
      tester,
      () => app.storagePlatform.savedDownloads.isNotEmpty,
      reason: 'first save in flight',
    );
    expect(app.storagePlatform.savedDownloads, hasLength(1));

    // While the transfer is pending the glyph is replaced by progress; a tap
    // at the same spot must still not start a second transfer.
    expect(find.byIcon(PhosphorIconsBold.cloudArrowDown), findsNothing);
    await tester.runAsync(() async {
      await tester.tapAt(center);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pump();
    expect(
      app.storagePlatform.savedDownloads,
      hasLength(1),
      reason: 'busy control rejects repeat taps',
    );

    await tester.runAsync(() async => gate.complete());
    await app.settleUntil(
      tester,
      () => find.byIcon(PhosphorIconsBold.cloudArrowDown).evaluate().isNotEmpty,
      reason: 'download button idle again',
    );
    expect(app.storagePlatform.savedDownloads, hasLength(1));
    await app.settleUntil(
      tester,
      () => app.toasts.contains('Saved to Pictures/VanneWallpapers'),
      reason: 'single success confirmation',
    );
    expect(app.storagePlatform.savedDownloads, hasLength(1));
  });

  appTest('each sheet option maps to its platform target', (tester, app) async {
    await openDetail(tester, app);

    // Home: the sheet resolves a local file, applies the target, confirms the
    // result for that target, and closes.
    await tapSheet(tester, app, dockSetAction());
    await app.settleUntil(
      tester,
      () => find.text('Home Screen').evaluate().isNotEmpty,
      reason: 'first sheet',
      maxRounds: 300,
    );
    await app.persistTap(tester, find.text('Home Screen'));
    await app.settleUntil(
      tester,
      () => app.wallpaperPlatform.appliedTargets.length == 1,
      reason: 'home apply',
    );
    await app.settle(tester, rounds: 4);
    await app.settleUntil(
      tester,
      () => app.toasts.contains('Wallpaper set for your home screen'),
      reason: 'home confirmation',
    );
    expect(app.wallpaperPlatform.appliedTargets, [WallpaperTarget.home]);
    expect(
      find.text('Set wallpaper'),
      findsOneWidget,
      reason: 'the detail action dock remains available after applying',
    );

    // The other two targets route correctly, reusing the prepared file.
    await clearSnack(tester);
    await tapSheet(tester, app, dockSetAction());
    await app.settleUntil(
      tester,
      () => find.text('Home Screen').evaluate().isNotEmpty,
      reason: 'second sheet',
      maxRounds: 300,
    );
    await app.persistTap(tester, find.text('Lock Screen'));
    await app.settleUntil(
      tester,
      () => app.wallpaperPlatform.appliedTargets.length == 2,
      reason: 'lock apply',
    );

    await clearSnack(tester);
    await tapSheet(tester, app, dockSetAction());
    await app.settleUntil(
      tester,
      () => find.text('Home Screen').evaluate().isNotEmpty,
      reason: 'third sheet',
      maxRounds: 300,
    );
    await app.persistTap(tester, find.text('Home & Lock Screen'));
    await app.settleUntil(
      tester,
      () => app.wallpaperPlatform.appliedTargets.length == 3,
      reason: 'both apply',
    );

    expect(app.wallpaperPlatform.appliedTargets, [
      WallpaperTarget.home,
      WallpaperTarget.lock,
      WallpaperTarget.both,
    ]);

    // The fourth option hands off to the OS crop/set UI rather than
    // applying directly; the cached file is reused.
    await clearSnack(tester);
    await tapSheet(tester, app, dockSetAction());
    await app.settleUntil(
      tester,
      () => find.text('Home Screen').evaluate().isNotEmpty,
      reason: 'fourth sheet',
      maxRounds: 300,
    );
    await app.persistTap(tester, find.text('Crop and set'));
    await app.settleUntil(
      tester,
      () => app.wallpaperPlatform.systemPickerLaunches == 1,
      reason: 'system picker launched',
    );
    expect(app.wallpaperPlatform.appliedTargets, hasLength(3));
  });

  appTest('a failed apply keeps the sheet open for another try', (
    tester,
    app,
  ) async {
    app.wallpaperPlatform.result = const WallpaperFailure(
      WallpaperErrorCode.io,
      'System storage unavailable',
    );
    await openDetail(tester, app);

    await tapSheet(tester, app, dockSetAction());
    await app.settleUntil(
      tester,
      () => find.text('Home Screen').evaluate().isNotEmpty,
      reason: 'set-wallpaper sheet',
      maxRounds: 300,
    );
    await app.persistTap(tester, find.text('Lock Screen'));
    await app.settleUntil(
      tester,
      () => app.wallpaperPlatform.appliedTargets.isNotEmpty,
      reason: 'apply reached platform',
    );
    await app.settle(tester, rounds: 4);
    await pumpUntil(
      tester,
      find.text('System storage unavailable'),
      reason: 'inline apply error',
    );
    // The dialog stays open so the user can choose another option.
    expect(
      find.descendant(
        of: find.byType(M3EDialog),
        matching: find.text('Set wallpaper'),
      ),
      findsOneWidget,
      reason: 'the retry dialog stays open after the failed apply',
    );

    app.wallpaperPlatform.result = const WallpaperSuccess();
    await app.persistTap(tester, find.text('Lock Screen'));
    await app.settleUntil(
      tester,
      () => app.wallpaperPlatform.appliedTargets.length == 2,
      reason: 'retried apply',
    );
    await app.settleUntil(
      tester,
      () => app.toasts.contains('Wallpaper set for your lock screen'),
      reason: 'lock confirmation toast',
    );
    expect(
      find.text('Set wallpaper'),
      findsOneWidget,
      reason: 'the detail action dock remains available after applying',
    );
  });

  appTest('leaving mid-download cancels without writing dead state', (
    tester,
    app,
  ) async {
    final gate = Completer<void>();
    app.storagePlatform.saveGate = gate.future;
    await openDetail(tester, app);

    await tapSheet(tester, app, download);
    await app.settleUntil(
      tester,
      () => app.storagePlatform.savedDownloads.isNotEmpty,
      reason: 'download in flight',
    );

    // Popping the route disposes the controller and cancels its token.
    await app.tap(tester, back);
    await pumpFrames(tester, 8);
    expect(find.byType(WallpaperDetailPage), findsNothing);

    // Completing after disposal must not throw or confirm the save.
    await tester.runAsync(() async => gate.complete());
    await app.settle(tester);
    expect(app.toasts, isNot(contains('Saved to Pictures/VanneWallpapers')));
    // Only the in-flight attempt exists; no retry was triggered by disposal.
    expect(app.storagePlatform.savedDownloads, hasLength(1));
  });

  appTest('expanding tags keeps the info sheet on a snap anchor', (
    tester,
    app,
  ) async {
    // Ten-plus tags are what makes the sheet's content cap move after a drag.
    app.network.detailHandler = (id) async =>
        wallpaperDetailsJson(id, tags: [for (var i = 0; i < 14; i++) 'tag-$i']);
    await openDetail(tester, app);
    await pumpFrames(tester, 10, const Duration(milliseconds: 100));

    final sheetFinder = find.byType(DraggableScrollableSheet);
    // Expand the sheet, then grow the content by opening the tag section.
    await tester.drag(
      find.byType(CustomScrollView).last,
      const Offset(0, -600),
    );
    await pumpFrames(tester, 12, const Duration(milliseconds: 100));
    await app.tap(tester, find.text('+12').first);
    await pumpFrames(tester, 16, const Duration(milliseconds: 100));

    final after = tester.widget<DraggableScrollableSheet>(sheetFinder);
    // The tap exercises the real content after the sheet's cap changes; it
    // also guards against the previously shipped scroll-hold assertion.
    await tester.tap(find.text('tag-3'), warnIfMissed: false);
    await tester.pump();
    expect(tester.takeException(), isNull);

    // A user drag can finish only at the resting or expanded anchor.
    final restingExtent = after.controller!.size;
    expect(
      restingExtent,
      anyOf(
        closeTo(after.minChildSize, 0.01),
        closeTo(after.maxChildSize, 0.01),
      ),
      reason: 'sheet rested at $restingExtent, between snap anchors',
    );
  });
}
