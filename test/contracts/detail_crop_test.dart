// Cover-crop focal math shared by gesture, preview, and apply.

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vanne/core/downloads/download_service.dart';
import 'package:vanne/core/services/wallpaper_applier.dart';
import 'package:vanne/core/wallpaper/wallpaper_repository.dart';
import 'package:vanne/features/wallpaper_detail/application/wallpaper_detail_controller.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../support/fake_platform.dart';

final class _StubRepository implements WallpaperRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Wallpaper _wallpaper({int width = 3000, int height = 4000}) => Wallpaper(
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
  thumbnails: const Thumbnails(),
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

  test('panCrop follows the finger, clamped, axes locked without overflow', () {
    // 411x914 viewport (aspect 0.45) vs 3000x4000 image (0.75):
    // cover scales by height (914/4000), scaled width = 685.5,
    // so horizontal overflow = 274.5 logical px, vertical = 0.
    const viewport = Size(411, 914);
    const overflowX = 274.5;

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

    // No vertical overflow: vertical drags stay locked centred.
    controller.panCrop(const Offset(0, 400), viewport);
    expect(controller.cropFocal.value.dy, 0.5);

    // Reset recentres but keeps the hint dismissed.
    controller.panCrop(const Offset(overflowX, 0), viewport);
    controller.resetCrop();
    expect(controller.cropFocal.value, const Offset(0.5, 0.5));
    expect(controller.cropPanned.value, isTrue);

    // Taller-than-screen image: vertical overflow pans vertically.
    // 1000x3000 (0.33) in 411x914: scaled height = 1233, overflow = 319.
    final tall = controllerFor(_wallpaper(width: 1000, height: 3000));
    expect(tall.cropOverflows(viewport), isTrue);
    tall.panCrop(const Offset(0, 319), viewport);
    expect(tall.cropFocal.value.dy, 0);
    expect(tall.cropFocal.value.dx, 0.5);

    // Exact-fit image: no overflow, cannot pan.
    final exact = controllerFor(_wallpaper(width: 400, height: 900));
    const exactViewport = Size(400, 900);
    expect(exact.cropOverflows(exactViewport), isFalse);
    exact.panCrop(const Offset(100, 100), exactViewport);
    expect(exact.cropFocal.value, const Offset(0.5, 0.5));
    expect(exact.cropPanned.value, isFalse);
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
}
