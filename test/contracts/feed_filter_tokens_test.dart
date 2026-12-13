import 'package:flutter_test/flutter_test.dart';
import 'package:vanne/core/domain/feed_filter.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

void main() {
  group('FeedFilter storage tokens', () {
    test('round-trips every sorting', () {
      for (final sorting in FeedSorting.values) {
        final filter = FeedFilter(
          sorting: sorting,
          topRange: sorting == FeedSorting.popular
              ? FeedTopRange.week
              : null,
          minResolution: FeedMinResolution.p1440.wire,
          categories: const {WallhavenCategory.anime},
        );
        expect(
          FeedFilter.fromStorageTokens(filter.toStorageTokens()),
          filter,
          reason: 'sorting $sorting',
        );
      }
    });

    test('round-trips every popular range and resolution tier', () {
      for (final range in FeedTopRange.values) {
        final filter = FeedFilter(
          sorting: FeedSorting.popular,
          topRange: range,
        );
        expect(FeedFilter.fromStorageTokens(filter.toStorageTokens()), filter);
      }
      for (final tier in FeedMinResolution.values) {
        final filter = FeedFilter(minResolution: tier.wire);
        expect(FeedFilter.fromStorageTokens(filter.toStorageTokens()), filter);
      }
    });

    test('round-trips category subsets, including People alone', () {
      final subsets = <Set<WallhavenCategory>>[
        {WallhavenCategory.general},
        {WallhavenCategory.people},
        {WallhavenCategory.general, WallhavenCategory.people},
        {
          WallhavenCategory.general,
          WallhavenCategory.anime,
          WallhavenCategory.people,
        },
      ];
      for (final categories in subsets) {
        final filter = FeedFilter(categories: categories);
        expect(
          FeedFilter.fromStorageTokens(filter.toStorageTokens())?.categories,
          categories,
        );
      }
    });

    test('a top range without Popular sorting is dropped', () {
      final restored = FeedFilter.fromStorageTokens(
        const FeedFilter(
          sorting: FeedSorting.hot,
          topRange: FeedTopRange.year,
        ).toStorageTokens(),
      );
      expect(restored?.sorting, FeedSorting.hot);
      expect(restored?.topRange, isNull);
    });

    test('empty tokens decode to null', () {
      expect(FeedFilter.fromStorageTokens(const []), isNull);
    });

    test('corrupt tokens fall back field by field', () {
      final restored = FeedFilter.fromStorageTokens(const [
        's:bogus',
        't:bogus',
        'r:9999x9999',
        'c:bogus,also-bogus',
        'no-separator',
        ':orphan',
      ]);
      expect(restored, const FeedFilter());
      expect(restored?.categories, {WallhavenCategory.general});
    });

    test('legacy landscape resolutions map to portrait tiers', () {
      expect(
        FeedFilter.fromStorageTokens(const ['r:1920x1080'])?.minResolution,
        FeedMinResolution.p1080.wire,
      );
      expect(
        FeedFilter.fromStorageTokens(const ['r:2560x1440'])?.minResolution,
        FeedMinResolution.p1440.wire,
      );
      expect(
        FeedFilter.fromStorageTokens(const ['r:3840x2160'])?.minResolution,
        FeedMinResolution.uhd4k.wire,
      );
    });

    test('unknown category names are ignored, known ones kept', () {
      final restored = FeedFilter.fromStorageTokens(const [
        'c:anime,bogus,people',
      ]);
      expect(restored?.categories, {
        WallhavenCategory.anime,
        WallhavenCategory.people,
      });
    });

    test('popular without a stored range stays rangeless', () {
      final restored = FeedFilter.fromStorageTokens(const ['s:popular']);
      expect(restored?.sorting, FeedSorting.popular);
      expect(restored?.topRange, isNull);
    });
  });
}
