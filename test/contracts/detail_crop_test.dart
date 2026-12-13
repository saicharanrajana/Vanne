// Contract: reframing the detail crop.
//
// The detail image is a full-screen cover crop, so most wallpapers
// overflow the viewport on one axis and the off-screen part is lost
// unless the user can pan the visible window. These tests pin the
// focal-point math the gesture, the preview alignment and the
// applied wallpaper all share:
//
//  - focal offsets are normalized (0..1 per axis, 0.5 = centred),
//  - dragging moves the image with the finger (right reveals left),
//  - an axis with no overflow stays locked centred,
//  - the panned focal point is what the platform apply receives.

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:network_image_mock/network_image_mock.dart';
import 'package:vanne/core/downloads/download_service.dart';
import 'package:vanne/core/services/wallpaper_applier.dart';
import 'package:vanne/core/wallpaper/wallpaper_repository.dart';
import 'package:vanne/features/wallpaper_detail/application/wallpaper_detail_controller.dart';
import 'package:vanne/features/wallpaper_detail/presentation/widgets/wallpaper_detail_image.dart';
import 'package:vanne/shared/widgets/smart_network_image.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../support/fake_cache_manager.dart';
import '../support/fake_platform.dart';

final class _StubRepository implements WallpaperRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Wallpaper _wallpaper({
  int width = 3000,
  int height = 4000,
  Thumbnails thumbnails = const Thumbnails(),
}) => Wallpaper(
  id: 'crop-fixture',
  url: 'https://wallhaven.cc/w/crop-fixture',
  source: '',
  purity: Purity.sfw,
  category: Category.general,
  width: width,
  height: height,
  resolution: '${width}x$height',
  ratio: '',
  fileSizeBytes: 1000,
  fileType: 'image/jpeg',
  createdAt: null,
  colors: const [],
  views: 0,
  favorites: 0,
  path: 'https://example.test/crop-fixture.jpg',
  thumbnails: thumbnails,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory cacheDir;
  late FakeWallpaperPlatform platform;
  final controllers = <WallpaperDetailController>[];

  WallpaperDetailController controllerFor(Wallpaper wallpaper) {
    final controller = WallpaperDetailController(
      initial: wallpaper,
      repository: _StubRepository(),
      downloader: DownloadService(
        dio: Dio(),
        platform: FakeDownloadStoragePlatform(),
      ),
      applier: WallpaperApplier(platform: platform),
    );
    controllers.add(controller);
    return controller;
  }

  setUp(() async {
    cacheDir = Directory.systemTemp.createTempSync('vanne_crop_');
    platform = FakeWallpaperPlatform();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async =>
              call.method == 'getTemporaryDirectory' ? cacheDir.path : null,
        );
  });

  tearDown(() async {
    for (final controller in controllers) {
      controller.dispose();
    }
    controllers.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    if (cacheDir.existsSync()) cacheDir.deleteSync(recursive: true);
  });

  group('panCrop', () {
    // 411x914 viewport (aspect 0.45) vs 3000x4000 image (0.75):
    // cover scales by height (914/4000), scaled width = 685.5,
    // so horizontal overflow = 274.5 logical px, vertical = 0.
    const viewport = Size(411, 914);
    const overflowX = 274.5;

    test('dragging moves the image with the finger, clamped', () {
      final controller = controllerFor(_wallpaper());
      expect(controller.cropFocal.value, const Offset(0.5, 0.5));
      expect(controller.cropOverflows(viewport), isTrue);

      // Drag right by the full overflow: left edge of the image shows.
      controller.panCrop(const Offset(overflowX, 0), viewport);
      expect(controller.cropFocal.value.dx, 0);
      expect(controller.cropPanned.value, isTrue);

      // Overshoot stays clamped at the edge.
      controller.panCrop(const Offset(500, 0), viewport);
      expect(controller.cropFocal.value.dx, 0);

      // Dragging back left by half the overflow recentres.
      controller.panCrop(const Offset(-overflowX / 2, 0), viewport);
      expect(controller.cropFocal.value.dx, closeTo(0.5, 1e-9));
    });

    test('an axis without overflow stays locked centred', () {
      final controller = controllerFor(_wallpaper());
      controller.panCrop(const Offset(0, 400), viewport);
      expect(controller.cropFocal.value.dy, 0.5);
    });

    test('vertical overflow pans vertically (taller-than-screen image)', () {
      // 1000x3000 (0.33) in a 411x914 viewport (0.45): cover scales by
      // width, scaled height = 1233, vertical overflow = 319.
      final controller = controllerFor(_wallpaper(width: 1000, height: 3000));
      expect(controller.cropOverflows(viewport), isTrue);
      controller.panCrop(const Offset(0, 319), viewport);
      expect(controller.cropFocal.value.dy, 0);
      expect(controller.cropFocal.value.dx, 0.5);
    });

    test('an exact-fit image cannot pan and reports no overflow', () {
      final controller = controllerFor(_wallpaper(width: 400, height: 900));
      const exact = Size(400, 900);
      expect(controller.cropOverflows(exact), isFalse);
      controller.panCrop(const Offset(100, 100), exact);
      expect(controller.cropFocal.value, const Offset(0.5, 0.5));
      expect(controller.cropPanned.value, isFalse);
    });

    test('resetCrop recentres but keeps the hint dismissed', () {
      final controller = controllerFor(_wallpaper());
      controller.panCrop(const Offset(overflowX, 0), viewport);
      controller.resetCrop();
      expect(controller.cropFocal.value, const Offset(0.5, 0.5));
      expect(controller.cropPanned.value, isTrue);
    });
  });

  test('apply forwards the panned focal point to the platform', () async {
    final wallpaper = _wallpaper();
    final controller = controllerFor(wallpaper);

    // Prepared file already in the Set cache, so no download runs.
    final target = File(
      '${WallpaperDetailController.wallpaperApplyDir(cacheDir).path}/'
      '${DownloadService.fileNameFor(wallpaper)}',
    );
    await target.parent.create(recursive: true);
    await target.writeAsBytes(const [1, 2, 3]);

    controller.panCrop(const Offset(274.5, 0), const Size(411, 914));
    await controller.applyAsWallpaper(ApplyTarget.both);

    expect(platform.appliedFocalX, [0.0]);
    expect(platform.appliedFocalY, [0.5]);
    expect(controller.apply.value.succeeded, isTrue);
  });

  testWidgets('the detail image alignment follows the focal point', (
    tester,
  ) async {
    SmartNetworkImage.debugCacheManager = FakeCacheManager();
    addTearDown(() => SmartNetworkImage.debugCacheManager = null);
    await mockNetworkImagesFor(() async {
      final controller = controllerFor(_wallpaper());
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 400,
            height: 800,
            child: WallpaperDetailImage(
              controller: controller,
              heroScope: 'test',
            ),
          ),
        ),
      );

      Image image() => tester.widget<Image>(
        find.byWidgetPredicate(
          (widget) => widget is Image && widget.image is ResizeImage,
        ),
      );

      expect(image().alignment, Alignment.center);

      controller.panCrop(const Offset(10000, 0), const Size(400, 800));
      await tester.pump();

      expect(image().alignment, const Alignment(-1, 0));
    });
  });
}
