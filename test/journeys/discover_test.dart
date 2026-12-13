import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vanne/features/discover/application/discover_controller.dart';
import 'package:vanne/shared/widgets/feed_filter_sheet.dart';
import 'package:vanne/shared/widgets/feed_filter_strip.dart';

import '../support/fake_wallhaven.dart';
import '../support/fixtures.dart';
import '../support/test_app.dart';

Finder _tile(String id) => find.byKey(ValueKey('wallpaper-tile-$id'));

/// Discover's filter trigger: the sliders button in the strip above the grid.
Finder get _filterTrigger => find.bySemanticsLabel('Sort and filter');

/// The feed grid is the vertical scrollable on Discover.
Finder get _feed => find.byType(Scrollable).first;

/// A real user scroll gesture near the feed's end. The footer is already
/// within the load-more threshold, so one gesture is enough; stopping at one
/// keeps the request count deterministic.
Future<void> _scrollToEnd(WidgetTester tester) async {
  await tester.drag(_feed, const Offset(0, -200));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  appTest('Discover renders page 1 and sends the global content policy', (
    tester,
    app,
  ) async {
    await app.launch(tester);
    await pumpUntil(tester, _tile('alpha'), reason: 'first discover tile');

    expect(_tile('beta'), findsOneWidget);

    // Exactly one request, portrait-only SFW, default newest sorting.
    expect(app.network.searches, hasLength(1));
    final call = app.network.searches.single;
    expect(call.page, 1);
    expect(call.query, isEmpty);
    expect(call.ratios, 'portrait');
    expect(call.categories, '100', reason: 'Discover defaults to General');
    // Purity is always stated on the wire, even when it is the SFW-only
    // default: the client cache and request deduper key on the query, so an
    // omitted purity could not be told apart from an all-purities request.
    expect(call.purity, '100', reason: 'SFW only');
    // date_added sorting is still the API default, so it stays omitted.
    expect(call.sorting, isEmpty);
  });

  appTest('a failed first page shows an error and Retry recovers', (
    tester,
    app,
  ) async {
    var offline = true;
    app.network.searchHandler = (call) async {
      if (offline) throw const FakeOffline();
      return searchPageJson(const ['alpha']);
    };

    await app.launch(tester);
    await pumpUntil(
      tester,
      find.textContaining('connection'),
      reason: 'first-load error message',
    );

    offline = false;
    await app.tap(tester, find.text('Try again'));
    await pumpUntil(tester, _tile('alpha'), reason: 'tile after retry');
    expect(app.network.searches, hasLength(2));
  });

  appTest('an empty result shows the empty state, not an error', (
    tester,
    app,
  ) async {
    app.network.searchHandler = (call) async => searchPageJson(const []);

    await app.launch(tester);
    await pumpUntil(
      tester,
      find.text('No wallpapers found'),
      reason: 'empty state',
    );
  });

  appTest('scrolling loads page 2 once and drops duplicate ids', (
    tester,
    app,
  ) async {
    app.network.searchHandler = (call) async => switch (call.page) {
      // The same wallpaper appears on both pages: it must render once.
      // Enough tiles to make the feed scroll without overscrolling.
      1 => searchPageJson(
        [for (var i = 0; i < 4; i++) 'alpha$i', 'beta'],
        currentPage: 1,
        lastPage: 2,
      ),
      _ => searchPageJson(const ['beta', 'gamma'], currentPage: 2, lastPage: 2),
    };

    await app.launch(tester);
    await pumpUntil(tester, _tile('alpha0'), reason: 'page 1');

    await _scrollToEnd(tester);

    await pumpUntil(tester, _tile('gamma'), reason: 'page 2 tile');
    expect(_tile('beta'), findsOneWidget, reason: 'duplicate id rendered once');
    expect(app.network.searches.map((c) => c.page), [
      1,
      2,
    ], reason: 'page 2 requested exactly once');
  });

  appTest('a page-2 failure keeps page 1 and retries in place', (
    tester,
    app,
  ) async {
    var page2Fails = true;
    app.network.searchHandler = (call) async {
      if (call.page == 1) {
        return searchPageJson(
          [for (var i = 0; i < 4; i++) 'alpha$i'],
          currentPage: 1,
          lastPage: 2,
        );
      }
      if (page2Fails) throw const FakeOffline();
      return searchPageJson(const ['gamma'], currentPage: 2, lastPage: 2);
    };

    await app.launch(tester);
    await pumpUntil(tester, _tile('alpha0'), reason: 'page 1');

    await _scrollToEnd(tester);
    await pumpUntil(
      tester,
      find.text('Unable to load more'),
      reason: 'pagination error footer',
    );
    expect(
      _tile('alpha3'),
      findsOneWidget,
      reason: 'loaded content must survive a pagination failure',
    );

    page2Fails = false;
    await app.tap(tester, find.text('Try again'));
    await pumpUntil(tester, _tile('gamma'), reason: 'retried page 2');
    expect(app.network.searches.map((c) => c.page), [1, 2, 2]);
  });

  appTest('applying a filter reloads with the chosen sorting and category', (
    tester,
    app,
  ) async {
    await app.launch(tester);
    await pumpUntil(tester, _tile('alpha'), reason: 'default feed');

    await app.tap(tester, _filterTrigger);
    await pumpUntil(tester, find.text('Sort & Filter'), reason: 'filter sheet');

    final applyButton = find.widgetWithText(M3EButton, 'Apply');
    final resetButton = find.widgetWithText(M3EButton, 'Reset');
    expect(applyButton, findsOneWidget);
    expect(resetButton, findsOneWidget);

    await app.tap(tester, find.text('Most viewed'));
    // The strip behind the sheet carries its own Anime chip; scope the
    // sheet's option so the tap lands on the draft, not the strip.
    await app.tap(
      tester,
      find.descendant(
        of: find.byType(FeedFilterSheetContent),
        matching: find.text('Anime'),
      ),
    );
    await app.tap(tester, find.text('Apply'));

    await app.settleUntil(
      tester,
      () => app.network.searches.length == 2,
      reason: 'filtered request sent',
    );
    expect(app.network.searches, hasLength(2));
    final applied = app.network.searches.last;
    expect(applied.sorting, 'views');
    expect(applied.categories, '110');
    expect(applied.page, 1);

    // The filter is an action on Discover, not a destination: applying it keeps
    // the user where they were, with the action still available.
    expect(
      find.byKey(const ValueKey('nav-selected-label-0')),
      findsOneWidget,
      reason: 'Discover remains the selected destination',
    );
    expect(
      _filterTrigger,
      findsOneWidget,
      reason: 'still on Discover, filter strip still available',
    );
    expect(
      find.text('Newest'),
      findsNothing,
      reason: 'the header does not carry a shelf of filter text',
    );
  });

  appTest('the People category is offered in the strip and the sheet', (
    tester,
    app,
  ) async {
    await app.launch(tester);
    await pumpUntil(tester, _tile('alpha'), reason: 'default feed');
    expect(
      app.network.searches.single.categories,
      '100',
      reason: 'the default feed is still General only',
    );

    // Strip chip: adding People to the selected General.
    await app.tap(
      tester,
      find
          .descendant(
            of: find.byType(FeedFilterStrip),
            matching: find.text('People'),
          )
          .first,
    );
    await app.settleUntil(
      tester,
      () => app.network.searches.length == 2,
      reason: 'people strip request sent',
    );
    expect(app.network.searches.last.categories, '101');

    // Sheet chip: present, and deselecting it there returns to General.
    await app.tap(tester, _filterTrigger);
    await pumpUntil(tester, find.text('Sort & Filter'), reason: 'filter sheet');
    await app.tap(
      tester,
      find.descendant(
        of: find.byType(FeedFilterSheetContent),
        matching: find.text('People'),
      ),
    );
    await app.tap(tester, find.text('Apply'));
    await app.settleUntil(
      tester,
      () => app.network.searches.length == 3,
      reason: 'sheet request sent',
    );
    expect(app.network.searches.last.categories, '100');
  });

  appTest('resolution tiers send portrait minimums to the API', (
    tester,
    app,
  ) async {
    await app.launch(tester);
    await pumpUntil(tester, _tile('alpha'), reason: 'default feed');

    // Quick filter in the strip (the button group paints each label
    // twice). With three category chips the tier chips sit past the
    // fold, so scroll the strip until the chip is hittable first.
    final tierChip = find
        .descendant(
          of: find.byType(FeedFilterStrip),
          matching: find.text('1440p+'),
        )
        .first;
    await app.act(tester, () async {
      await tester.ensureVisible(tierChip);
      await tester.pump(const Duration(milliseconds: 300));
    });
    await app.tap(tester, tierChip);
    await app.settleUntil(
      tester,
      () => app.network.searches.length == 2,
      reason: 'strip-filtered request sent',
    );
    expect(app.network.searches.last.minResolution, '1440x2560');

    // The same tiers in the sheet; 4K is the top option there.
    await app.tap(tester, _filterTrigger);
    await pumpUntil(tester, find.text('Sort & Filter'), reason: 'filter sheet');
    await app.tap(
      tester,
      find.descendant(
        of: find.byType(FeedFilterSheetContent),
        matching: find.text('4K+'),
      ),
    );
    await app.tap(tester, find.text('Apply'));
    await app.settleUntil(
      tester,
      () => app.network.searches.length == 3,
      reason: 'sheet-filtered request sent',
    );
    expect(app.network.searches.last.minResolution, '2160x3840');
  });

  appTest('dismissing the filter sheet does not refetch', (tester, app) async {
    await app.launch(tester);
    await pumpUntil(tester, _tile('alpha'), reason: 'default feed');

    await app.tap(tester, _filterTrigger);
    await pumpUntil(tester, find.text('Sort & Filter'), reason: 'filter sheet');
    await app.tap(tester, find.text('Most viewed'));
    // Closing without Apply discards the draft.
    // Tapping the scrim dismisses the sheet without applying the draft.
    await app.act(tester, () async {
      await tester.tapAt(const Offset(8, 8));
    });
    await pumpFrames(tester, 8);

    expect(app.network.searches, hasLength(1));
  });

  appTest('pull-to-refresh replaces the feed with a fresh page 1', (
    tester,
    app,
  ) async {
    var refreshed = false;
    final previous = app.network.searchHandler;
    app.network.searchHandler = (call) async {
      if (refreshed && call.page == 1) {
        return searchPageJson(
          const ['gamma', 'beta'],
          currentPage: 1,
          lastPage: 1,
        );
      }
      return previous!(call);
    };

    await app.launch(tester);
    await pumpUntil(tester, _tile('alpha'), reason: 'feed');

    final before = app.network.searches.length;
    refreshed = true;
    // Drive the indicator the way its armed state does on release. A
    // synthetic drag does not reliably arm it here (the tiles' press
    // recognizers compete in the gesture arena); the gesture itself is
    // framework behaviour, verified on device.
    final indicator = tester.state<M3ERefreshIndicatorState>(
      find.byType(M3ERefreshIndicator),
    );
    unawaited(indicator.show());
    await pumpFrames(tester, 10, const Duration(milliseconds: 100));
    await pumpUntil(tester, _tile('gamma'), reason: 'refreshed page 1 tile');

    expect(
      app.network.searches.length,
      greaterThan(before),
      reason: 'the pull fetched page 1 again',
    );
    expect(
      _tile('beta'),
      findsOneWidget,
      reason: 'items on the fresh page stay',
    );
    expect(
      _tile('alpha'),
      findsNothing,
      reason: 'items the fresh page dropped are removed, not kept below',
    );
  });

  appTest('a stale feed refreshes quietly; a fresh or failed one does not', (
    tester,
    app,
  ) async {
    await app.launch(tester);
    await pumpUntil(tester, _tile('alpha'), reason: 'feed');

    var refreshed = false;
    final previous = app.network.searchHandler;
    app.network.searchHandler = (call) async {
      if (refreshed && call.page == 1) {
        return searchPageJson(
          const ['gamma', 'alpha'],
          currentPage: 1,
          lastPage: 1,
        );
      }
      return previous!(call);
    };

    late DiscoverController controller;
    await app.act(tester, () async {
      controller = DiscoverController(app.repository);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    expect(controller.state.value.items.map((w) => w.id), [
      'alpha',
      'beta',
    ], reason: 'standalone feed loaded page 1');

    final before = app.network.searches.length;
    await app.act(tester, () async {
      // Fresh data: returning right away must not refetch.
      await controller.refreshIfStale();
    });
    expect(
      app.network.searches,
      hasLength(before),
      reason: 'data younger than the stale threshold is left alone',
    );

    refreshed = true;
    await app.act(tester, () async {
      await controller.refreshIfStale(
        now: DateTime.now().add(const Duration(minutes: 16)),
      );
    });
    expect(controller.state.value.items.map((w) => w.id), [
      'gamma',
      'alpha',
      'beta',
    ], reason: 'stale refresh prepends only the unseen items, in order');
    expect(
      controller.state.value.loadingFirst,
      isFalse,
      reason: 'the quiet refresh never shows the skeleton state',
    );

    // A failed quiet refresh keeps everything on screen, error-free.
    app.network.searchHandler = (call) async => throw const FakeOffline();
    await app.act(tester, () async {
      await controller.refreshIfStale(
        now: DateTime.now().add(const Duration(minutes: 32)),
      );
    });
    expect(controller.state.value.items.map((w) => w.id), [
      'gamma',
      'alpha',
      'beta',
    ], reason: 'failed refresh keeps the loaded content');
    expect(controller.state.value.error, isNull);
    controller.dispose();
  });
}
