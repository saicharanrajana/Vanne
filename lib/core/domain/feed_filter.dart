import 'package:wallhaven_client/wallhaven_client.dart';

/// Feed filter shared by Discover, Search, and collections.
/// Portrait/purity are global policy, applied by the repository, not here.
final class FeedFilter {
  /// Result ordering.
  final FeedSorting sorting;

  /// Time window when [sorting] is popular; ignored otherwise.
  final FeedTopRange? topRange;

  /// Minimum resolution in `WIDTHxHEIGHT` form, or `null` for no floor.
  final String? minResolution;

  /// Category filters; defaults to General only.
  final Set<WallhavenCategory> categories;

  const FeedFilter({
    this.sorting = FeedSorting.newest,
    this.topRange,
    this.minResolution,
    this.categories = const {WallhavenCategory.general},
  });

  /// Discover default: General only.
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

  /// Plain tokens for string-list persistence (see [fromStorageTokens]).
  List<String> toStorageTokens() => [
    's:${sorting.name}',
    't:${topRange?.name ?? ''}',
    'r:${minResolution ?? ''}',
    'c:${categories.map((category) => category.name).join(',')}',
  ];

  /// Decodes [toStorageTokens] output. Null for empty input; each field
  /// falls back independently, so corrupt tokens degrade to defaults
  /// instead of failing. Legacy landscape resolution spellings map to
  /// their portrait tiers; unknown resolutions are dropped.
  static FeedFilter? fromStorageTokens(List<String> tokens) {
    if (tokens.isEmpty) return null;
    final fields = <String, String>{};
    for (final token in tokens) {
      final separator = token.indexOf(':');
      if (separator <= 0) continue;
      fields[token.substring(0, separator)] = token.substring(separator + 1);
    }

    final sorting = FeedSorting.values.firstWhere(
      (value) => value.name == fields['s'],
      orElse: () => FeedSorting.newest,
    );

    FeedTopRange? topRange;
    if (sorting == FeedSorting.popular) {
      for (final value in FeedTopRange.values) {
        if (value.name == fields['t']) topRange = value;
      }
    }

    String? minResolution;
    final storedResolution = fields['r'] ?? '';
    if (storedResolution.isNotEmpty) {
      final portrait = switch (storedResolution) {
        '1920x1080' => FeedMinResolution.p1080.wire,
        '2560x1440' => FeedMinResolution.p1440.wire,
        '3840x2160' => FeedMinResolution.uhd4k.wire,
        _ => storedResolution,
      };
      if (FeedMinResolution.values.any((tier) => tier.wire == portrait)) {
        minResolution = portrait;
      }
    }

    final categories = <WallhavenCategory>{
      for (final name in (fields['c'] ?? '').split(','))
        for (final category in WallhavenCategory.values)
          if (category.name == name) category,
    };

    return FeedFilter(
      sorting: sorting,
      topRange: topRange,
      minResolution: minResolution,
      categories: categories.isEmpty
          ? const {WallhavenCategory.general}
          : categories,
    );
  }

  /// Button summary, e.g. `Popular · This week · 1080p+`. No categories.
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

/// Portrait resolution tiers (`atleast` is literal, so landscape would exclude phones).
enum FeedMinResolution {
  p1080('1080x1920', '1080p+'),
  p1440('1440x2560', '1440p+'),
  uhd4k('2160x3840', '4K+');

  const FeedMinResolution(this.wire, this.label);

  final String wire;
  final String label;

  /// Label for a stored minimum, including old landscape spellings.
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

/// Wallhaven search colors.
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
