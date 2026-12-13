import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:network_image_mock/network_image_mock.dart';
import 'package:vanne/app/theme/app_theme.dart';
import 'package:vanne/shared/widgets/smart_network_image.dart';
import 'package:vanne/shared/widgets/wallpaper_tile.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

/// The image boundary decides how much RAM a feed costs and whether a tile
/// flashes. These tests pin the contract the grids rely on.
Widget _host(Widget child, {bool disableAnimations = false}) => MaterialApp(
  theme: AppTheme.build(brightness: Brightness.light),
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox.expand(child: child),
    ),
  ),
);

Finder _image(String url) => find.byWidgetPredicate(
  (widget) => widget is CachedNetworkImage && widget.imageUrl == url,
);

void main() {
  testWidgets('thumbnail stays under the full image while it loads', (
    tester,
  ) async {
    await mockNetworkImagesFor(() async {
      await tester.pumpWidget(
        _host(
          const SmartNetworkImage(
            'https://example.test/full.jpg',
            placeholderImageUrl: 'https://example.test/thumb.jpg',
            memCacheWidth: 400,
          ),
        ),
      );

      expect(_image('https://example.test/full.jpg'), findsOneWidget);
      expect(_image('https://example.test/thumb.jpg'), findsOneWidget);
      // Both images decode at cell resolution, not full photo resolution.
      expect(
        tester
            .widgetList<CachedNetworkImage>(
              _image('https://example.test/full.jpg'),
            )
            .single
            .memCacheWidth,
        400,
      );
    });
  });

  testWidgets('reduced motion removes the cross-fade', (tester) async {
    await mockNetworkImagesFor(() async {
      await tester.pumpWidget(
        _host(
          const SmartNetworkImage('https://example.test/full.jpg'),
          disableAnimations: true,
        ),
      );

      final image = tester.widget<CachedNetworkImage>(
        _image('https://example.test/full.jpg'),
      );
      expect(image.fadeInDuration, Duration.zero);
      expect(image.fadeOutDuration, Duration.zero);
    });
  });

  testWidgets('the image builder still decodes at memCacheWidth', (
    tester,
  ) async {
    await mockNetworkImagesFor(() async {
      await tester.pumpWidget(
        _host(
          const SmartNetworkImage(
            'https://example.test/full.jpg',
            width: 100,
            height: 100,
            memCacheWidth: 400,
          ),
        ),
      );
      await tester.pump();

      final image = tester.widget<Image>(find.byType(Image));
      expect(image.image, isA<ResizeImage>());
      expect((image.image as ResizeImage).width, 400);
    });
  });

  Wallpaper wallpaperWith({
    Thumbnails thumbnails = const Thumbnails(
      original: 'https://example.test/thumb-original.jpg',
      large: 'https://example.test/thumb-large.jpg',
      small: 'https://example.test/thumb-small.jpg',
    ),
    String path = 'https://example.test/full.jpg',
  }) => Wallpaper(
    id: 'abc123',
    url: 'https://wallhaven.cc/w/abc123',
    source: '',
    purity: Purity.sfw,
    category: Category.general,
    width: 3000,
    height: 4000,
    resolution: '3000x4000',
    ratio: '0.75',
    fileSizeBytes: 1000,
    fileType: 'image/jpeg',
    createdAt: null,
    colors: const [],
    views: 0,
    favorites: 0,
    path: path,
    thumbnails: thumbnails,
  );

  testWidgets('a grid tile loads the thumbnail, never the full path', (
    tester,
  ) async {
    await mockNetworkImagesFor(() async {
      await tester.pumpWidget(
        _host(SizedBox(width: 200, child: WallpaperTile(wallpaper: wallpaperWith()))),
      );

      expect(_image('https://example.test/thumb-original.jpg'), findsOneWidget);
      expect(_image('https://example.test/full.jpg'), findsNothing);
    });
  });

  testWidgets('a tile without thumbnails falls back to the full path', (
    tester,
  ) async {
    await mockNetworkImagesFor(() async {
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 200,
            child: WallpaperTile(
              wallpaper: wallpaperWith(thumbnails: const Thumbnails()),
            ),
          ),
        ),
      );

      expect(_image('https://example.test/full.jpg'), findsOneWidget);
    });
  });
}
