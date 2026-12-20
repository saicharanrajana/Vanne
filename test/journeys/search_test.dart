import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:vanne/app/router/app_route.dart';
import 'package:vanne/app/router/shell_navigation.dart';
import 'package:vanne/core/collections/collection_entry.dart';
import 'package:vanne/shared/widgets/wallpaper_grid.dart';

import '../support/fake_wallhaven.dart';
import '../support/fixtures.dart';
import '../support/test_app.dart';

Finder _tile(String id) => find.byKey(ValueKey('wallpaper-tile-$id'));

Finder get _searchField => find.byType(EditableText);

/// Opens the Search page from the Discover search bar.
Future<void> _openSearch(WidgetTester tester, TestApp app) async {
  await app.launch(tester);
  await pumpUntil(
    tester,
    find.byKey(const ValueKey('wallpaper-tile-alpha')),
    reason: 'discover feed',
  );
  await app.tap(tester, find.byIcon(PhosphorIconsBold.magnifyingGlass).first);
  await pumpUntil(tester, find.byType(SearchPage), reason: 'search page');
}

/// Types a query and presses the keyboard's search action.
Future<void> _submit(WidgetTester tester, TestApp app, String query) async {
  await app.enterText(tester, _searchField, query);
  // Submit is not a persistence action: keep it on the fake clock so the
  // trailing debounce timer obeys pump().
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pump();
  // The 350 ms trailing debounce must elapse before a request is sent.
  await pumpFrames(tester, 12, const Duration(milliseconds: 50));
}

/// Taps a carousel card.
///
/// A carousel item paints its card inside an `IgnorePointer` picture layer, so
/// the widget itself is never in the hit-test path; the carousel's own ink
/// layer above it is. Tapping the card's centre exercises exactly the gesture
/// a user makes.
Future<void> _tapCard(WidgetTester tester, TestApp app, Finder card) async {
  await app.tapAt(tester, tester.getRect(card).center);
}

/// Drags [row] until [card] is fully inside its viewport, then lets the snap
/// settle.
///
/// Cards keep a fixed extent and the row snaps to the nearest one, so the card
/// under test only becomes tappable once a drag has brought it into view.
/// Off-screen carousel children are not built, hence the "is it built yet"
/// loop condition.
Future<void> _revealCard(
  WidgetTester tester,
  Finder row,
  Finder card, {
  int maxDrags = 8,
}) async {
  for (var i = 0; i < maxDrags; i++) {
    if (card.evaluate().isNotEmpty) {
      final rect = tester.getRect(card);
      final viewport = tester.getRect(row);
      if (rect.left >= viewport.left && rect.right <= viewport.right) break;
    }
    await tester.drag(row, const Offset(-250, 0));
    await pumpFrames(tester, 12, const Duration(milliseconds: 50));
  }
  // A card mid-snap does not accept taps, exactly as in the real carousel.
  await pumpFrames(tester, 20, const Duration(milliseconds: 100));
}

/// Scroll offset of the carousel inside [row].
double _rowOffset(WidgetTester tester, Finder row) {
  final scrollable = find
      .descendant(of: row, matching: find.byType(Scrollable))
      .first;
  return tester.state<ScrollableState>(scrollable).position.pixels;
}

void main() {
  appTest('the search bar occupies the toolbar footprint', (tester, app) async {
    await _openSearch(tester, app);
    await pumpFrames(tester, 20, const Duration(milliseconds: 50));

    final context = tester.element(find.byType(SearchPage));
    final bar = tester.getRect(find.byType(M3ESearchBar));
    final screenWidth =
        tester.view.physicalSize.width / tester.view.devicePixelRatio;
    final screenHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    final groupWidth = ShellNavigationToolbar.groupWidthOf(context);

    expect(
      bar.width,
      closeTo(groupWidth, 0.5),
      reason: 'same width as pill + FAB',
    );
    expect(
      bar.height,
      closeTo(ShellNavigationToolbar.barExtent, 0.5),
      reason: 'same height as the toolbar pill',
    );
    expect(
      bar.left,
      closeTo((screenWidth - groupWidth) / 2, 0.5),
      reason: 'centred where the toolbar group sits',
    );
    expect(
      screenHeight - bar.bottom,
      closeTo(
        ShellNavigationToolbar.bottomInsetOf(context) +
            ShellNavigationToolbar.screenOffset +
            ShellNavigationToolbar.fabDrop,
        0.5,
      ),
      reason: 'same distance from the screen edge as the toolbar',
    );
  });

  appTest('the pristine placeholder never moves with the keyboard', (
    tester,
    app,
  ) async {
    addTearDown(tester.view.reset);
    await _openSearch(tester, app);
    await pumpFrames(tester, 20, const Duration(milliseconds: 50));
    // A dock inset makes the closed bar sit well above the screen edge,
    // so a keyboard inset has room to lift it further.
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    tester.view.viewInsets = const FakeViewPadding(bottom: 0);
    await tester.pump();

    Offset placeholderCentre() => tester.getCenter(find.byType(EmptyState));
    double barTop() => tester.getRect(find.byType(M3ESearchBar)).top;

    final restingCentre = placeholderCentre();
    final restingBarTop = barTop();
    expect(
      restingCentre.dy,
      lessThan(restingBarTop),
      reason: 'centred in the visible gap above the closed bar',
    );

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    expect(
      barTop(),
      lessThan(restingBarTop),
      reason: 'the bar rides up over the keyboard',
    );
    expect(
      placeholderCentre().dy,
      closeTo(restingCentre.dy, 0.5),
      reason: 'the placeholder must not shift behind the rising bar',
    );

    tester.view.viewInsets = const FakeViewPadding(bottom: 0);
    await tester.pump();
    expect(placeholderCentre().dy, closeTo(restingCentre.dy, 0.5));
  });

  appTest('typing searches live once, trimmed, after the debounce', (
    tester,
    app,
  ) async {
    await _openSearch(tester, app);

    // Keystrokes alone wait out the trailing debounce — no instant fetch,
    // however the field content arrives.
    await app.enterText(tester, _searchField, '  nature  ');
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      app.network.searches.where((c) => c.query.isNotEmpty),
      isEmpty,
      reason: 'nothing is fetched while the debounce window is open',
    );

    // Once typing stops, exactly one trimmed request goes out.
    await pumpFrames(tester, 12, const Duration(milliseconds: 50));
    await pumpUntil(tester, _tile('alpha'), reason: 'live search results');

    final first = app.network.searches.where((c) => c.query.isNotEmpty);
    expect(first, hasLength(1), reason: 'one request per settled query');
    expect(first.single.query, 'nature', reason: 'query is trimmed');

    // Typing away and back to the settled query inside one window does
    // not refetch it: those results are already on screen.
    await app.enterText(tester, _searchField, 'naturex');
    await tester.pump(const Duration(milliseconds: 50));
    await app.enterText(tester, _searchField, 'nature');
    await pumpFrames(tester, 12, const Duration(milliseconds: 50));
    expect(
      app.network.searches.where((c) => c.query.isNotEmpty),
      hasLength(1),
      reason: 'the already-committed query is not refetched',
    );

    // Two edits inside one debounce window: only the trailing one runs.
    await app.enterText(tester, _searchField, 'first');
    await tester.pump(const Duration(milliseconds: 50));
    await app.enterText(tester, _searchField, 'second');
    await pumpFrames(tester, 12, const Duration(milliseconds: 50));

    await pumpUntil(tester, _tile('alpha'), reason: 'results');

    final committed = app.network.searches
        .where((c) => c.query.isNotEmpty)
        .toList();
    expect(committed, hasLength(2));
    expect(committed.last.query, 'second');
  });

  appTest('a color card searches by color and stays single-select', (
    tester,
    app,
  ) async {
    await _openSearch(tester, app);

    expect(find.text('By color'), findsOneWidget);

    await _tapCard(
      tester,
      app,
      find.byKey(const ValueKey('search-color-black')),
    );
    await pumpFrames(tester, 10, const Duration(milliseconds: 50));
    await pumpUntil(tester, _tile('alpha'), reason: 'color results');

    expect(app.network.searches.last.color, '000000');

    // Selecting another color replaces the previous one.
    await _tapCard(
      tester,
      app,
      find.byKey(const ValueKey('search-color-white')),
    );
    await pumpFrames(tester, 10, const Duration(milliseconds: 50));

    expect(
      app.network.searches.last.color,
      'ffffff',
      reason: 'color cards are mutually exclusive',
    );
  });

  appTest('a newly committed search shows loading, not the empty state', (
    tester,
    app,
  ) async {
    await _openSearch(tester, app);
    final card = find.byKey(const ValueKey('search-color-black'));

    await tester.tapAt(tester.getRect(card).center);
    await tester.pump();

    expect(find.byType(M3ELoadingIndicator), findsOneWidget);
    expect(find.text('No wallpapers found'), findsNothing);

    await pumpFrames(tester, 10, const Duration(milliseconds: 50));
    await pumpUntil(tester, _tile('alpha'), reason: 'color results');
    expect(app.network.searches.last.color, '000000');
  });

  appTest('a saved tag collection composes with the typed query and toggles', (
    tester,
    app,
  ) async {
    await _openSearch(tester, app);
    await _submit(tester, app, 'city');
    await pumpUntil(tester, _tile('alpha'), reason: 'typed results');

    expect(find.text('By tag'), findsOneWidget);

    final artCard = find.byKey(const ValueKey('search-tag-seed-art'));
    await _tapCard(tester, app, artCard);
    await pumpFrames(tester, 10, const Duration(milliseconds: 50));

    expect(
      app.network.searches.last.query,
      'city art',
      reason: 'the collection tag composes with the typed query',
    );

    // Tapping the selected card again clears the tag.
    await _tapCard(tester, app, artCard);
    await pumpFrames(tester, 10, const Duration(milliseconds: 50));

    expect(app.network.searches.last.query, 'city');
  });

  appTest('a far filter card stays in view once selected', (tester, app) async {
    await app.launch(tester);
    await pumpUntil(
      tester,
      find.byKey(const ValueKey('wallpaper-tile-alpha')),
      reason: 'discover feed',
    );
    // Enough saved tags that a far card is only reachable by scrolling.
    await app.act(tester, () async {
      for (var i = 0; i < 8; i++) {
        await app.collections.create(
          name: 'Tags $i',
          query: 'tags$i',
          origin: CollectionOrigin.tag,
        );
      }
    });
    await app.tap(tester, find.byIcon(PhosphorIconsBold.magnifyingGlass).first);
    await pumpUntil(tester, find.byType(SearchPage), reason: 'search page');

    // Colour row: browsing applies nothing, and committing a far card must not
    // rewind the row the user scrolled.
    final colorCarousel = find.byKey(const ValueKey('search-color-carousel'));
    final purple = find.byKey(const ValueKey('search-color-purple'));
    final beforeColor = app.network.searches.length;
    await _revealCard(tester, colorCarousel, purple);
    expect(
      app.network.searches,
      hasLength(beforeColor),
      reason: 'scrolling must not apply a filter',
    );

    final colorOffset = _rowOffset(tester, colorCarousel);
    final purpleCard = tester.getRect(purple);
    expect(colorOffset, greaterThan(0), reason: 'the row really is scrolled');

    await _tapCard(tester, app, purple);
    await pumpFrames(tester, 10, const Duration(milliseconds: 50));
    await pumpUntil(tester, _tile('alpha'), reason: 'purple results');

    expect(app.network.searches.last.color, '993399');
    final circle = find.descendant(of: purple, matching: find.byType(ClipOval));
    final swatchSize = tester.getSize(circle);
    expect(swatchSize.width, swatchSize.height);
    expect(
      find.descendant(
        of: circle,
        matching: find.byIcon(PhosphorIconsBold.check),
      ),
      findsOneWidget,
    );
    expect(
      _rowOffset(tester, colorCarousel),
      colorOffset,
      reason: 'the committed search must not rewind the row the user scrolled',
    );
    expect(
      tester.getRect(purple),
      purpleCard,
      reason: 'the tapped card stays exactly where the finger left it',
    );

    // Tag row: same position contract on its own carousel.
    final tagCarousel = find.byKey(const ValueKey('search-tag-carousel'));
    final minimal = find.byKey(const ValueKey('search-tag-seed-minimal'));
    final beforeTag = app.network.searches.length;
    await _revealCard(tester, tagCarousel, minimal);
    expect(
      app.network.searches,
      hasLength(beforeTag),
      reason: 'scrolling must not apply a tag',
    );

    final tagOffset = _rowOffset(tester, tagCarousel);
    final minimalCard = tester.getRect(minimal);
    expect(tagOffset, greaterThan(0), reason: 'the row really is scrolled');

    await _tapCard(tester, app, minimal);
    await pumpFrames(tester, 10, const Duration(milliseconds: 50));
    await pumpUntil(tester, _tile('alpha'), reason: 'tag results');

    expect(app.network.searches.last.query, 'minimalist');
    expect(
      _rowOffset(tester, tagCarousel),
      tagOffset,
      reason: 'applying a tag must not rewind the row the user scrolled',
    );
    expect(
      tester.getRect(minimal),
      minimalCard,
      reason: 'the tapped card stays exactly where the finger left it',
    );
  });

  appTest('a carousel tap gives one light haptic and scrolling gives none', (
    tester,
    app,
  ) async {
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await _openSearch(tester, app);
    haptics.clear();

    // A tap gives light feedback while it applies the filter. This runs before
    // any scrolling so the card is fully on screen.
    await _tapCard(
      tester,
      app,
      find.byKey(const ValueKey('search-color-white')),
    );
    await pumpFrames(tester, 8, const Duration(milliseconds: 50));
    expect(haptics, ['HapticFeedbackType.lightImpact']);
    expect(app.network.searches.last.color, 'ffffff');

    // Stock carousel behaviour: browsing the row is silent. The widget only
    // buzzes on a tap, so a drag must not leave a haptic behind.
    haptics.clear();
    await tester.drag(
      find.byKey(const ValueKey('search-color-carousel')),
      const Offset(-250, 0),
    );
    await pumpFrames(tester, 20, const Duration(milliseconds: 100));
    expect(haptics, isEmpty);
  });

  appTest('a legacy saved search is preserved but never offered as a tag', (
    tester,
    app,
  ) async {
    await app.launch(tester);
    await pumpUntil(
      tester,
      find.byKey(const ValueKey('wallpaper-tile-alpha')),
      reason: 'discover feed',
    );

    // A row written before the origin field existed: an arbitrary saved
    // search with no colours, shaped exactly like a tag collection. Beside it,
    // a valid new tag collection that must keep its own origin.
    await app.act(tester, () async {
      // Seeded through the repository with no recorded origin — the legacy
      // shape (an arbitrary saved search that merely looks like a tag).
      await app.collectionsRepository.add(
        CollectionEntry(
          id: 'legacy-like',
          name: 'legacy like',
          query: 'like:abc123',
          createdAt: DateTime(2025, 1, 1),
        ),
      );
      await app.collections.restore();
      await app.collections.create(
        name: 'Landscape',
        query: 'landscape',
        origin: CollectionOrigin.tag,
      );
      // Off-screen carousel children are not built, so the card under test
      // has to lead the row.
      final created = app.collections.entries.value.firstWhere(
        (e) => e.name == 'Landscape',
      );
      await app.collections.moveToStart(created.id);
    });

    final tagId = app.collections.entries.value
        .firstWhere((e) => e.name == 'Landscape')
        .id;

    final legacy = app.collections.entries.value.firstWhere(
      (entry) => entry.id == 'legacy-like',
    );
    expect(
      legacy.origin,
      CollectionOrigin.unknown,
      reason: 'a row without the field stays unclassified',
    );

    await app.tap(tester, find.byIcon(PhosphorIconsBold.magnifyingGlass).first);
    await pumpUntil(tester, find.byType(SearchPage), reason: 'search page');

    expect(
      find.byKey(const ValueKey('search-tag-legacy-like')),
      findsNothing,
      reason: 'an arbitrary saved search is not a tag',
    );

    // Unclassified rows are user data: they must survive, just not as tags.
    // A real tag keeps its own origin and stays offered.
    await app.restart(tester);
    expect(
      app.collections.entries.value.map((entry) => entry.id),
      contains('legacy-like'),
    );
    expect(
      app.collections.entries.value
          .firstWhere((entry) => entry.id == 'legacy-like')
          .origin,
      CollectionOrigin.unknown,
    );
    expect(
      app.collections.entries.value
          .firstWhere((entry) => entry.id == tagId)
          .origin,
      CollectionOrigin.tag,
      reason: 'origin is persisted, not derived from the row shape',
    );

    await app.tap(tester, find.byIcon(PhosphorIconsBold.magnifyingGlass).first);
    await pumpUntil(tester, find.byType(SearchPage), reason: 'search page');
    expect(
      find.byKey(ValueKey('search-tag-$tagId')),
      findsOneWidget,
      reason: 'a valid tag is still offered after the restart',
    );
  });

  appTest('removing the applied tag collection clears its filter', (
    tester,
    app,
  ) async {
    await _openSearch(tester, app);
    await _submit(tester, app, 'city');
    await pumpUntil(tester, _tile('alpha'), reason: 'typed results');

    // A user-saved tag collection, which the user is allowed to remove.
    await app.act(
      tester,
      () => app.collections.create(
        name: 'Cityscape',
        query: 'cityscape',
        origin: CollectionOrigin.tag,
      ),
    );
    final cityId = app.collections.entries.value
        .firstWhere((e) => e.name == 'Cityscape')
        .id;
    // The bundled tag collections lead the carousel and off-screen cards are
    // not built, so put the new card first the way a user would.
    await app.act(tester, () => app.collections.moveToStart(cityId));
    await pumpFrames(tester, 8);

    final cityCard = find.byKey(ValueKey('search-tag-$cityId'));
    await _tapCard(tester, app, cityCard);
    await pumpFrames(tester, 10, const Duration(milliseconds: 50));
    expect(app.network.searches.last.query, 'city cityscape');

    // The applied collection disappears while its tag filter is live.
    await app.act(tester, () => app.collections.remove(cityId));
    await app.settle(tester);
    await pumpFrames(tester, 10, const Duration(milliseconds: 50));

    expect(
      app.network.searches.last.query,
      'city',
      reason: 'the filter cannot outlive its card',
    );
    expect(
      find.byKey(ValueKey('search-tag-$cityId')),
      findsNothing,
      reason: 'the removed card is gone',
    );
    expect(
      find.byKey(const ValueKey('search-tag-seed-art')),
      findsOneWidget,
      reason: 'the bundled collections are untouched',
    );
  });

  appTest('a failed search shows an error and Retry recovers', (
    tester,
    app,
  ) async {
    await _openSearch(tester, app);

    var offline = true;
    final previous = app.network.searchHandler;
    app.network.searchHandler = (call) async {
      if (offline && call.query == 'nature') throw const FakeOffline();
      return previous!(call);
    };

    await _submit(tester, app, 'nature');
    await pumpUntil(
      tester,
      find.text('Something went wrong'),
      reason: 'search error state',
    );

    offline = false;
    await app.tap(tester, find.text('Try again'));
    await pumpUntil(tester, _tile('alpha'), reason: 'retried results');
  });

  appTest('filters live behind the strip button, not a chip row', (
    tester,
    app,
  ) async {
    await _openSearch(tester, app);
    await _submit(tester, app, 'nature');
    await pumpUntil(tester, _tile('alpha'), reason: 'search results');

    expect(
      find.text('Newest'),
      findsNothing,
      reason: 'the header no longer carries a sort chip',
    );
    final trigger = find.bySemanticsLabel('Sort and filter');
    expect(trigger, findsOneWidget, reason: 'search offers a filter strip');

    final before = app.network.searches.length;
    await app.tap(tester, trigger);
    await pumpUntil(tester, find.text('Sort & Filter'), reason: 'filter sheet');
    await app.tap(tester, find.text('Most viewed'));
    await app.tap(tester, find.text('Apply'));

    await app.settleUntil(
      tester,
      () => app.network.searches.length == before + 1,
      reason: 'the filter re-runs the committed search',
    );
    final applied = app.network.searches.last;
    expect(applied.query, 'nature');
    expect(applied.sorting, 'views');
  });

  appTest('the filter strip sits above, not over, the results', (
    tester,
    app,
  ) async {
    app.network.searchHandler = (call) async => searchPageJson(const [
      'alpha',
      'beta',
      'gamma',
      'delta',
      'epsilon',
      'zeta',
      'eta',
      'theta',
    ]);
    await _openSearch(tester, app);
    await _submit(tester, app, 'nature');
    await pumpUntil(tester, _tile('alpha'), reason: 'search results');

    // The strip flows in the scroll content directly above the grid; it
    // never overlays the results the way the old floating trigger could.
    expect(
      tester.getRect(find.bySemanticsLabel('Sort and filter')).bottom,
      lessThanOrEqualTo(tester.getRect(_tile('alpha')).top),
      reason: 'strip rests above the first tile',
    );

    await tester.drag(find.byType(Scrollable).first, const Offset(0, -1200));
    await pumpFrames(tester, 10, const Duration(milliseconds: 100));

    expect(
      _tile('theta'),
      findsOneWidget,
      reason: 'last result reachable by scrolling',
    );
  });

  appTest('a saved colour collection leads the colour row', (
    tester,
    app,
  ) async {
    await app.launch(tester);
    await pumpUntil(
      tester,
      find.byKey(const ValueKey('wallpaper-tile-alpha')),
      reason: 'discover feed',
    );
    await app.act(tester, () async {
      await app.collections.create(
        name: '#0000ff',
        query: '',
        colors: const ['#0000ff'],
        origin: CollectionOrigin.color,
      );
      await app.collections.create(
        name: 'Landscape',
        query: 'landscape',
        origin: CollectionOrigin.tag,
      );
    });
    final colorId = app.collections.entries.value
        .firstWhere((e) => e.name == '#0000ff')
        .id;
    final tagId = app.collections.entries.value
        .firstWhere((e) => e.name == 'Landscape')
        .id;

    await app.tap(tester, find.byIcon(PhosphorIconsBold.magnifyingGlass).first);
    await pumpUntil(tester, find.byType(SearchPage), reason: 'search page');

    final card = find.byKey(ValueKey('search-color-collection-$colorId'));
    expect(card, findsOneWidget, reason: 'the saved colour is a colour filter');
    expect(
      find.text('Blue'),
      findsOneWidget,
      reason: 'hex-named color collections use the human-readable title',
    );
    expect(
      find.bySemanticsLabel(RegExp('Collection Blue')),
      findsOneWidget,
      reason: 'accessibility uses the same displayed title',
    );
    expect(find.text('#0000ff'), findsNothing);
    expect(
      tester.getRect(card).left,
      lessThan(
        tester.getRect(find.byKey(const ValueKey('search-color-black'))).left,
      ),
      reason: 'saved colours lead the row, ahead of the bundled swatches',
    );
    expect(
      find.byKey(ValueKey('search-color-collection-$tagId')),
      findsNothing,
      reason: 'a tag collection is not a colour',
    );
    expect(
      find.byKey(ValueKey('search-tag-$colorId')),
      findsNothing,
      reason: 'a colour collection is not a tag collection',
    );
    final savedTag = find.byKey(ValueKey('search-tag-$tagId'));
    await _revealCard(
      tester,
      find.byKey(const ValueKey('search-tag-carousel')),
      savedTag,
    );
    expect(
      savedTag,
      findsOneWidget,
      reason: 'a saved tag collection is offered in the tag row',
    );

    // #0000ff is not one of Wallhaven's documented values; the nearest one is
    // used so tapping still filters instead of returning everything.
    await _tapCard(tester, app, card);
    await pumpFrames(tester, 10, const Duration(milliseconds: 50));
    await pumpUntil(tester, _tile('alpha'), reason: 'colour results');
    expect(app.network.searches.last.color, '0066cc');

    // Tapping the selected card again clears the filter. Nothing else is
    // committed, so the screen returns to its pristine state instead of
    // spending a request on the generic feed.
    final beforeClearing = app.network.searches.length;
    await _tapCard(tester, app, card);
    await app.settle(tester);
    await pumpFrames(tester, 10, const Duration(milliseconds: 50));
    expect(
      app.network.searches,
      hasLength(beforeClearing),
      reason: 'an empty search has nothing to fetch',
    );
    expect(
      find.bySemanticsLabel(RegExp('Collection Blue, selected')),
      findsNothing,
      reason: 'the colour filter is cleared with its card',
    );
    expect(
      find.text(
        'Type a query, pick a color, or start from a saved collection.',
      ),
      findsOneWidget,
      reason: 'the screen is pristine again',
    );

    // A saved colour composes with the typed query instead of replacing it.
    await _submit(tester, app, 'sky');
    await pumpUntil(tester, _tile('alpha'), reason: 'typed results');
    await _tapCard(tester, app, card);
    await pumpFrames(tester, 10, const Duration(milliseconds: 50));

    final composed = app.network.searches.last;
    expect(composed.query, 'sky', reason: 'the typed query is kept');
    expect(composed.color, '0066cc', reason: 'the saved colour is applied');
  });
}
