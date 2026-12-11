import '../enums/wallhaven_enums.dart';
import 'search_query.dart';

/// Search parameters for `GET /search`.
/// Purity is always sent so cache and dedupe keys tell SFW-only and
/// all-purity requests apart.
final class WallhavenSearchRequest {
  /// Raw `q` string. Mutually exclusive with [structuredQuery].
  final String? query;

  /// Structured equivalent of [query], built with [WallhavenQuery].
  final WallhavenQuery? structuredQuery;

  /// Categories bitfield (defaults to all three enabled).
  final Set<WallhavenCategory> categories;

  /// Purity bitfield. Defaults to SFW only. NSFW needs an API key.
  final Set<WallhavenPurity> purity;

  final WallhavenSorting sorting;

  final WallhavenOrder order;

  /// Time window; only when sorting is toplist.
  final WallhavenTopRange? topRange;

  /// Minimum resolution (`atleast`), e.g. `1920x1080`.
  final String? minResolution;

  /// Exact resolutions to include, e.g. `['1920x1080', '2560x1440']`.
  final List<String> resolutions;

  /// Aspect ratios in `WxH` form, e.g. `['16x9']`.
  final List<String> ratios;

  /// Dominant-color filters.
  final Set<WallhavenColor> colors;

  /// Tags to exclude (`-tag` tokens in `q`), each matching `^[a-z0-9_-]+$`.
  final Set<String> excludedTags;

  /// 1-based page number.
  final int page;

  /// Seed for random sorting (`[a-zA-Z0-9]{6}`). Pass the previous page's
  /// seed so random pages do not repeat.
  final String? seed;

  static final _resolutionPattern = RegExp(r'^\d+x\d+$');
  static final _ratioPattern = RegExp(r'^(\d+x\d+|portrait|landscape)$');
  static final _seedPattern = RegExp(r'^[a-zA-Z0-9]{6}$');
  static final _excludedTagPattern = RegExp(r'^[a-z0-9_-]+$');

  /// Creates a request, checking formats now rather than failing later with HTTP 400.
  WallhavenSearchRequest({
    this.query,
    this.structuredQuery,
    this.categories = const {
      WallhavenCategory.general,
      WallhavenCategory.anime,
      WallhavenCategory.people,
    },
    this.purity = const {WallhavenPurity.sfw},
    this.sorting = WallhavenSorting.dateAdded,
    this.order = WallhavenOrder.desc,
    this.topRange,
    this.minResolution,
    this.resolutions = const [],
    this.ratios = const [],
    this.colors = const {},
    this.excludedTags = const {},
    this.page = 1,
    this.seed,
  }) {
    if (query != null && structuredQuery != null) {
      throw ArgumentError(
        'Pass either query or structuredQuery, not both.',
        'query',
      );
    }
    if (page < 1) {
      throw ArgumentError.value(page, 'page', 'must be >= 1');
    }
    if (minResolution != null && !_resolutionPattern.hasMatch(minResolution!)) {
      throw ArgumentError.value(
        minResolution,
        'minResolution',
        'must match WIDTHxHEIGHT, e.g. 1920x1080',
      );
    }
    for (final resolution in resolutions) {
      if (!_resolutionPattern.hasMatch(resolution)) {
        throw ArgumentError.value(
          resolutions,
          'resolutions',
          'each entry must match WIDTHxHEIGHT, got "$resolution"',
        );
      }
    }
    for (final ratio in ratios) {
      if (!_ratioPattern.hasMatch(ratio)) {
        throw ArgumentError.value(
          ratios,
          'ratios',
          'each entry must match WIDTHxHEIGHT or portrait|landscape, got "$ratio"',
        );
      }
    }
    if (seed != null && !_seedPattern.hasMatch(seed!)) {
      throw ArgumentError.value(seed, 'seed', 'must match [a-zA-Z0-9]{6}');
    }
    for (final tag in excludedTags) {
      if (tag.isEmpty || !_excludedTagPattern.hasMatch(tag)) {
        throw ArgumentError.value(
          excludedTags,
          'excludedTags',
          'each tag must match ^[a-z0-9_-]+\$, got "$tag"',
        );
      }
    }
  }

  /// Same request at [newPage].
  WallhavenSearchRequest withPage(int newPage) => _copyWith(newPage: newPage);

  /// Convenience copy helper returning the same request with [newSeed]
  /// (pass `null` to drop an existing seed).
  WallhavenSearchRequest withSeed(String? newSeed) =>
      _copyWith(newSeed: newSeed, replaceSeed: true);

  /// One copy path for both helpers, so no field is dropped. [replaceSeed]
  /// picks the [newSeed] argument over the current seed.
  WallhavenSearchRequest _copyWith({
    int? newPage,
    String? newSeed,
    bool replaceSeed = false,
  }) => WallhavenSearchRequest(
    query: query,
    structuredQuery: structuredQuery,
    categories: categories,
    purity: purity,
    sorting: sorting,
    order: order,
    topRange: topRange,
    minResolution: minResolution,
    resolutions: resolutions,
    ratios: ratios,
    colors: colors,
    excludedTags: excludedTags,
    page: newPage ?? page,
    seed: replaceSeed ? newSeed : seed,
  );

  /// Wire query parameters. Defaults are omitted, except purity (always sent).
  Map<String, String> toQueryParameters() {
    // Keys/values are raw here; Uri encodes them once when sending.
    final queryParameters = <String, String>{};
    final queryText = structuredQuery?.build() ?? query;
    final excludedTagsText = excludedTags.map((tag) => '-$tag').join(' ');
    final combinedQuery = [
      if (queryText != null && queryText.isNotEmpty) queryText,
      if (excludedTagsText.isNotEmpty) excludedTagsText,
    ].join(' ');
    if (combinedQuery.isNotEmpty) queryParameters['q'] = combinedQuery;
    if (categories.length != WallhavenCategory.values.length) {
      queryParameters['categories'] = encodeCategories(categories);
    }
    // Always explicit: cache/dedupe keys must tell purity policies apart.
    queryParameters['purity'] = encodePurities(purity);
    if (sorting != WallhavenSorting.dateAdded) {
      queryParameters['sorting'] = sorting.wireName;
    }
    if (order != WallhavenOrder.desc) {
      queryParameters['order'] = order.wireName;
    }
    if (topRange != null) queryParameters['topRange'] = topRange!.wireName;
    if (minResolution != null) queryParameters['atleast'] = minResolution!;
    if (resolutions.isNotEmpty) {
      queryParameters['resolutions'] = resolutions.join(',');
    }
    if (ratios.isNotEmpty) queryParameters['ratios'] = ratios.join(',');
    if (colors.isNotEmpty) {
      queryParameters['colors'] = colors.map((color) => color.hex).join(',');
    }
    if (page > 1) queryParameters['page'] = '$page';
    if (seed != null) queryParameters['seed'] = seed!;
    return queryParameters;
  }

  @override
  String toString() => 'WallhavenSearchRequest(${toQueryParameters()})';
}
