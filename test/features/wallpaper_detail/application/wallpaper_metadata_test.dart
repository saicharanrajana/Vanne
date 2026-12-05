import 'package:flutter_test/flutter_test.dart';
import 'package:vanne/features/wallpaper_detail/application/wallpaper_metadata.dart';

void main() {
  group('WallpaperMetadata.relativeUploadAge', () {
    final now = DateTime(2026, 12, 5, 12);

    test('omits age when the timestamp is missing', () {
      expect(WallpaperMetadata.relativeUploadAge(null, now: now), isNull);
    });

    test('handles recent and future timestamps', () {
      expect(
        WallpaperMetadata.relativeUploadAge(
          now.subtract(const Duration(seconds: 30)),
          now: now,
        ),
        'just now',
      );
      expect(
        WallpaperMetadata.relativeUploadAge(
          now.add(const Duration(minutes: 3)),
          now: now,
        ),
        'just now',
      );
    });

    test('formats minutes and hours with singular and plural units', () {
      expect(
        WallpaperMetadata.relativeUploadAge(
          now.subtract(const Duration(minutes: 1)),
          now: now,
        ),
        '1 minute ago',
      );
      expect(
        WallpaperMetadata.relativeUploadAge(
          now.subtract(const Duration(minutes: 59)),
          now: now,
        ),
        '59 minutes ago',
      );
      expect(
        WallpaperMetadata.relativeUploadAge(
          now.subtract(const Duration(hours: 1)),
          now: now,
        ),
        '1 hour ago',
      );
      expect(
        WallpaperMetadata.relativeUploadAge(
          now.subtract(const Duration(hours: 23)),
          now: now,
        ),
        '23 hours ago',
      );
    });

    test('formats days and months at their boundaries', () {
      expect(
        WallpaperMetadata.relativeUploadAge(
          now.subtract(const Duration(days: 1)),
          now: now,
        ),
        '1 day ago',
      );
      expect(
        WallpaperMetadata.relativeUploadAge(
          now.subtract(const Duration(days: 29)),
          now: now,
        ),
        '29 days ago',
      );
      expect(
        WallpaperMetadata.relativeUploadAge(
          now.subtract(const Duration(days: 30)),
          now: now,
        ),
        '1 month ago',
      );
      expect(
        WallpaperMetadata.relativeUploadAge(
          now.subtract(const Duration(days: 90)),
          now: now,
        ),
        '3 months ago',
      );
    });

    test('formats years and avoids zero-valued units', () {
      expect(
        WallpaperMetadata.relativeUploadAge(
          now.subtract(const Duration(days: 365)),
          now: now,
        ),
        '1 year ago',
      );
      expect(
        WallpaperMetadata.relativeUploadAge(
          now.subtract(const Duration(days: 800)),
          now: now,
        ),
        '2 years ago',
      );
    });
  });
}
