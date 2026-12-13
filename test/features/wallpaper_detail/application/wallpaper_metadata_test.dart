import 'package:flutter_test/flutter_test.dart';
import 'package:vanne/features/wallpaper_detail/application/wallpaper_metadata.dart';

void main() {
  test('relativeUploadAge formats each unit boundary', () {
    final now = DateTime(2026, 12, 5, 12);
    String? age(Duration offset) =>
        WallpaperMetadata.relativeUploadAge(now.subtract(offset), now: now);

    expect(WallpaperMetadata.relativeUploadAge(null, now: now), isNull);
    expect(age(const Duration(seconds: 30)), 'just now');
    expect(age(const Duration(minutes: -3)), 'just now');
    expect(age(const Duration(minutes: 1)), '1 minute ago');
    expect(age(const Duration(minutes: 59)), '59 minutes ago');
    expect(age(const Duration(hours: 1)), '1 hour ago');
    expect(age(const Duration(hours: 23)), '23 hours ago');
    expect(age(const Duration(days: 1)), '1 day ago');
    expect(age(const Duration(days: 29)), '29 days ago');
    expect(age(const Duration(days: 30)), '1 month ago');
    expect(age(const Duration(days: 90)), '3 months ago');
    expect(age(const Duration(days: 365)), '1 year ago');
    expect(age(const Duration(days: 800)), '2 years ago');
  });
}
