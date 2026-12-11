import 'package:wallhaven_client/wallhaven_client.dart';

/// User-facing feed configuration shared by Discover, Search and collection
/// exploration. Pure value object — no request types leak into UI.
///
/// Portrait-only and purity are intentionally NOT part of this object:
/// they are global preferences applied by [WallpaperRepository] on every
/// request, so a filter change in one screen can never silently weaken
/// another screen's content policy.
final class FeedFilter {
  /// Result ordering.
  final FeedSorting sorting;

  /// Time window when [sorting] is popular; ignored otherwise.
  final FeedTopRange? topRange;

  /// Minimum resolution in `WIDTHxHEIGHT` form, or `null` for no floor.
  final String? minResolution;

  /// Category filters. Defaults to General only per product choice.
  /// Encoding omits the param only when all three are set (`111`).
  final Set<WallhavenCategory> categories;

  const FeedFilter({
    this.sorting = FeedSorting.newest,
    this.topRange,
    this.minResolution,
    this.categories = const {WallhavenCategory.general},
  });

  /// The product default for the Discover feed — General only.
  static const discoverDefault = FeedFilter(
    categories: {WallhavenCategory.general},
  );

  bool get isDefaultCategories =>
      categories.length == WallhavenCategory.values.length;

  FeedFilter copyWith({
    FeedSorting? sorting,
    FeedTopRange? topRange,
    String? minResolution,
    Set<WallhavenCategory>? categories,
    bool clearMinResolution = false,
    bool clearTopRange = false,
  }) => FeedFilter(
    sorting: sorting ?? this.sorting,
    topRange: clearTopRange ? null : (topRange ?? this.topRange),
    minResolution: clearMinResolution
        ? null
        : (minResolution ?? this.minResolution),
    categories: categories ?? this.categories,
  );

  /// Human-readable summary shown on the filter button, e.g. `Popular ·
  /// This week · 1080p+`. Categories are deliberately omitted from the chip.
  String get summary {
    final parts = <String>[
      sorting.label,
      if (sorting == FeedSorting.popular && topRange != null) topRange!.label,
      if (minResolution != null) FeedMinResolution.labelFor(minResolution!),
    ];
    return parts.join(' · ');
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FeedFilter &&
          other.sorting == sorting &&
          other.topRange == topRange &&
          other.minResolution == minResolution &&
          other.categories.length == categories.length &&
          other.categories.containsAll(categories);

  @override
  int get hashCode => Object.hash(
    sorting,
    topRange,
    minResolution,
    Object.hashAllUnordered(categories),
  );
}

/// Ordering options surfaced in the UI.
enum FeedSorting {
  newest,
  relevance,
  random,
  views,
  favorites,
  popular,
  hot;

  String get label => switch (this) {
    FeedSorting.newest => 'Newest',
    FeedSorting.relevance => 'Relevance',
    FeedSorting.random => 'Random',
    FeedSorting.views => 'Most viewed',
    FeedSorting.favorites => 'Most favorited',
    FeedSorting.popular => 'Popular',
    FeedSorting.hot => 'Hot',
  };

  WallhavenSorting get wire => switch (this) {
    FeedSorting.newest => WallhavenSorting.dateAdded,
    FeedSorting.relevance => WallhavenSorting.relevance,
    FeedSorting.random => WallhavenSorting.random,
    FeedSorting.views => WallhavenSorting.views,
    FeedSorting.favorites => WallhavenSorting.favorites,
    FeedSorting.popular => WallhavenSorting.toplist,
    FeedSorting.hot => WallhavenSorting.hot,
  };
}

/// Time windows offered for popular sorting.
enum FeedTopRange {
  day,
  week,
  month,
  year;

  String get label => switch (this) {
    FeedTopRange.day => 'Today',
    FeedTopRange.week => 'This week',
    FeedTopRange.month => 'This month',
    FeedTopRange.year => 'This year',
  };

  WallhavenTopRange get wire => switch (this) {
    FeedTopRange.day => WallhavenTopRange.day1,
    FeedTopRange.week => WallhavenTopRange.week1,
    FeedTopRange.month => WallhavenTopRange.month1,
    FeedTopRange.year => WallhavenTopRange.year1,
  };
}

/// Minimum-resolution tiers offered in the filter strip and sheet.
///
/// Portrait-oriented on purpose: every feed request already forces the
/// `portrait` ratio, and `atleast` compares each dimension literally, so
/// a landscape value such as `1920x1080` would demand width ≥ 1920 and
/// exclude native 1080-wide phone wallpapers. [wire] stays a plain
/// `WIDTHxHEIGHT` string because [FeedFilter.minResolution] persists as one.
enum FeedMinResolution {
  p1080('1080x1920', '1080p+'),
  p1440('1440x2560', '1440p+'),
  uhd4k('2160x3840', '4K+');

  const FeedMinResolution(this.wire, this.label);

  final String wire;
  final String label;

  /// Friendly label for a stored minimum. Values saved before these
  /// tiers existed used the landscape spellings of the same names.
  static String labelFor(String wire) {
    switch (wire) {
      case '1920x1080':
        return '1080p+';
      case '2560x1440':
        return '1440p+';
      case '3840x2160':
        return '4K+';
    }
    for (final tier in values) {
      if (tier.wire == wire) return tier.label;
    }
    return '$wire+';
  }
}

/// Dominant-color filter options (Wallhaven's documented search colors).
enum FeedColor {
  black('000000'),
  white('ffffff'),
  red('cc0000'),
  orange('ff9900'),
  yellow('ffff00'),
  green('77cc33'),
  cyan('66cccc'),
  blue('0066cc'),
  purple('993399'),
  pink('ea4c88');

  const FeedColor(this.hex);

  /// 6-digit hex without `#`, exactly as the API expects.
  final String hex;

  String get label => name[0].toUpperCase() + name.substring(1);

  /// Display color derived from the wire hex.
  int get colorValue => 0xFF000000 | int.parse(hex, radix: 16);
}
