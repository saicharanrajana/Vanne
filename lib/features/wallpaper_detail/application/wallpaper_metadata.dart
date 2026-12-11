import 'package:intl/intl.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

/// Formatting helpers for the detail sheet. Pass a locale tag from the
/// call site; output is locale-aware.
abstract final class WallpaperMetadata {
  /// File size, or null when Wallhaven reports none.
  static String? fileSize(int bytes, String locale) {
    if (bytes <= 0) return null;
    final sizeInMegabytes = bytes / (1024 * 1024);
    if (sizeInMegabytes >= 1) {
      return '${NumberFormat.decimalPatternDigits(locale: locale, decimalDigits: 1).format(sizeInMegabytes)} MB';
    }
    return '${NumberFormat.decimalPattern(locale).format(bytes ~/ 1024)} KB';
  }

  /// Aspect ratio reduced, e.g. `16:9`; falls back to Wallhaven's ratio,
  /// or `-` when neither is available.
  static String aspectRatio(Wallpaper wallpaper) {
    if (wallpaper.width > 0 && wallpaper.height > 0) {
      final divisor = wallpaper.width.gcd(wallpaper.height);
      return '${wallpaper.width ~/ divisor}:${wallpaper.height ~/ divisor}';
    }
    final ratio = wallpaper.ratio;
    return ratio.isNotEmpty ? ratio : '-';
  }

  /// Relative upload age, e.g. `4 hours ago`; null without a timestamp.
  static String? relativeUploadAge(DateTime? createdAt, {DateTime? now}) {
    if (createdAt == null) return null;

    final elapsed = (now ?? DateTime.now()).difference(createdAt);
    if (elapsed.isNegative || elapsed.inMinutes < 1) return 'just now';
    if (elapsed.inHours < 1) return _relativeUnit(elapsed.inMinutes, 'minute');
    if (elapsed.inDays < 1) return _relativeUnit(elapsed.inHours, 'hour');
    if (elapsed.inDays < 30) return _relativeUnit(elapsed.inDays, 'day');
    if (elapsed.inDays < 365) {
      return _relativeUnit(elapsed.inDays ~/ 30, 'month');
    }
    return _relativeUnit(elapsed.inDays ~/ 365, 'year');
  }

  /// Locale-aware count, e.g. `1,234`.
  static String count(int value, String locale) =>
      NumberFormat.decimalPattern(locale).format(value);

  static String _relativeUnit(int value, String unit) =>
      '$value $unit${value == 1 ? '' : 's'} ago';
}
