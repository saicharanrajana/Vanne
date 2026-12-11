# Architecture

How the `vanne` workspace is structured and why.

## Workspace shape

The application is feature-first. `presentation` owns widgets and user
interaction, `application` owns feature controllers, and `core` owns app-wide
facades, local persistence, platform services, and app domain objects.

```
main.dart
  -> WallpaperApp (MaterialApp.router + AppRouter)
       -> feature presentation
            -> feature controllers (signals)
                 -> core facades/repositories/services
                      -> wallhaven_client -> Dio -> Wallhaven API
                      -> Drift + SharedPreferences / secure storage / Flutter plugins
```

Important workspace packages:

- `packages/wallhaven_client` is a **pure Dart package**. It never imports
  Flutter or a widget library and can be used independently of this app.
- `packages/system_wallpaper` is the first-party Flutter plugin for wallpaper
  application. Its Android implementation is Kotlin; it has no API-client or
  presentation responsibilities.
- The root package contains all Flutter UI, app state, local storage, image
  caching, downloads, routing, theming, and platform-service adapters.

The app imports Wallhaven domain models from the public client barrel, but UI
code does not know about Dio, JSON DTOs, API keys, rate limits, or URL
construction. The `WallpaperRepository` is the app facade and the seam for a
future provider.

## Startup and dependency injection

`lib/main.dart` performs startup in this order:

1. Initialize Flutter bindings, enlarge Flutter's image-cache limits and
   install the global `ErrorWidget` fallback.
2. Call `runApp()` immediately with `AppStartup`, which paints the launch
   surface on the very first frame: a plain screen in the same colour as
   Android's launch window (`lib/app/launch_background.dart`, mirrored by
   `res/values{,-night}/launch_colors.xml`). It draws no icon of its own. The
   launch colour is independent of the launcher icon background. The normal
   launcher icon stays white in both modes; API 31+ splash themes use only its
   transparent foreground layer, so the dark splash remains black without a
   white tile. The first real screen is slightly tinted — see
   `test/widgets/launcher_icon_test.dart`.
3. `AppStartup` then runs initialization off the first-frame path: load
   `intl` date data and run `bootstrap()` in `lib/app/dependencies.dart`.
4. Only after initialization succeeds is `WallpaperApp` mounted. A failure
   releases partial registrations and shows a retry surface instead of a
   blank window or half-registered services.

Outfit is a bundled variable font (`assets/fonts/`), so no text waits on a
network font fetch and `google_fonts` is not used at runtime.

`bootstrap()` opens the settings store (SharedPreferences), creates the Drift
database, reconciles the curated collections against storage on every launch
(see [Local persistence](#local-persistence)), constructs the
`WallpaperRepository`, and restores the API key before registering services.
`get_it` is the application service locator.

- Singleton state: `SettingsController`, `FavoritesController`,
  `CollectionsController`, and `TabScrollCoordinator`.
- Singleton data services: `SettingsStore`, `FavoritesRepository`,
  `CollectionsRepository`, and `WallpaperRepository`.
- Lazy services: `DownloadService`, `WallpaperApplier`, and
  `UrlLauncherService`.
- Factory services: `DiscoverController`, `SearchController`,
  `CollectionExploreController`, and `WallpaperDetailController`.

The `WallhavenClient` is owned by `WallpaperRepository`, rather than being a
separate locator registration. Tests replace the repository or inject a Dio
instance at the appropriate seam.

## Routing and screen lifetime

Routing uses `auto_route` and a generated `lib/app/router/app_route.gr.dart`.
`WallpaperApp` owns one `AppRouter` and supplies its configuration to
`MaterialApp.router`.

The root stack contains:

- `MainShellRoute`, with nested Discover, Collections, Favorites, and Settings
  tab routes.
- Full-screen Search, collection exploration, wallpaper detail, filtered
  wallpapers, API-key settings, and blocked-tags routes.
- Page-backed modal routes for remove API key, set wallpaper, and the
  feed-filter sheet.

The shell keeps the four tab destinations alive, preserving their widget and
scroll state. The app-level `TabScrollCoordinator` owns one scroll controller
per tab; reselecting the active navigation destination scrolls that tab to the
top. Back from a non-Discover tab switches to Discover instead of leaving the
app. That policy lives in one place, the shell's `PopScope`, so the tab router
deliberately has no `homeIndex` (an owning tab router would jump to its home tab
before the shell could apply it).

Navigation itself is a bottom-centred floating `M3EToolbar`
(`lib/app/router/shell_navigation.dart`) hosting four destinations. The toolbar
container comes from the design system; the contents are app-owned because M3E
animates each action's own selected state and has no single indicator that can
travel between actions. One shared indicator is the selected slot's rectangle:
slot widths, the indicator's bounds and the selected label's fade all derive
from one controller, so the pill can never drift off the destination it marks
and each destination paints exactly one glyph. The selected slot widens to show
its destination's label; the others stay icon-only. Switching is tap-only:
there is no horizontal swipe recognizer, so page motion never competes with a
screen's own gestures.

The bar floats over a full-height body. `ShellNavigationToolbar.screenOffset`
is passed to `M3EToolbar.screenOffset`, so the gap below it is one system inset
plus one deliberate margin, counted once. M3E draws a bar with an adjacent FAB
taller than one without, so the FAB-less offset carries
`ShellNavigationToolbar.fabDrop` on top; the pill then rests at the same height
on every destination. The shell's Scaffold reserves an
invisible `bottomNavigationBar` of `ShellNavigationToolbar.scrollClearance`
with `extendBody: true`: the body still runs behind the bar, while floating
snackbars are placed above the navigation instead of covering it, and
`BottomPaddingScope` gives scrollable destinations the same clearance at the end
of their lists.

The sort & filter sheet has one trigger, not a labelled chip. Discover hosts it
as the bar's own adjacent FAB (`onFabPressed` with `fabExpandsToolbar: false`,
so a tap only runs the action and never expands the pill): the screen publishes
its `openFilters` callback through `ShellFilterAction`, and the bar hands the
FAB that action exactly while a callback is bound and Discover is active, so no
other destination can offer it.

The FAB slot itself is permanent. M3E draws a floating bar taller when it has an
adjacent FAB — its box grows for the FAB's 80dp surface — and the FAB's width is
part of the bar's own width, so passing the FAB only on Discover made the bar
change height and the pill jump on every destination switch. The shell therefore
always occupies the slot and animates only the FAB's own surface (`AnimatedOpacity`
+ `AnimatedScale` over `AppMotion.tabSelectionFade`), leaving the slot inert —
no paint, no hit test, no semantics — while another destination is active.

Every other browsing screen — search, tag/colour results and a saved
collection — floats the same `FeedFilterFab` in the bottom-end corner with
scroll clearance reserved for it.

Destination changes pan like a page view (`ShellTabTransition`) driven by
`AppMotion.tabTransition` and `AppMotion.tabTransitionCurve`: both pages travel
a full viewport width, tile the screen along one shared edge and stay opaque,
so a jump such as Discover → Settings never paints the destinations in between
or loads their feeds. To make that possible
the shell builds on `AutoTabsRouter.builder` and owns the destination stack
itself: a destination is built on first view, then stays in the tree behind
`Offstage` so its controllers, scroll positions and filters survive. The
wrapper chain around each destination never changes shape, so starting or
ending a transition cannot remount a page. Reduced-motion settings collapse the
transition to an instant switch.

Route arguments are typed. Wallpaper detail accepts an optional listing
wallpaper so a tile can transition immediately through a Hero; a cold deep
link gets a minimal placeholder and then loads `/w/{id}`. Search and filtered
values use query parameters, while collection and wallpaper IDs use path
parameters. Listing snapshots, Hero scopes, and modal controllers remain
runtime-only typed arguments. External deep links to modal routes are
transformed to `/` because modal arguments contain live runtime state and must
not be restored from a URI.

Controllers are created once per screen or route lifetime and disposed when
that route is removed:

- Discover and Search controllers are acquired from factories by their
  stateful screens. Discover remains alive while its tab is preserved.
- Collection exploration resolves its persisted `CollectionEntry` once and
  owns one `CollectionExploreController`.
- Filtered wallpapers owns an ephemeral `FilteredWallpapersController`.
- Wallpaper detail creates its controller in route `initState` and disposes it
  in route `dispose`.

Collections are created and removed from the browsing screen they belong to:
the app bar of a filtered tag/color grid (and of a saved collection) carries a
single `+ Add` / `✓ Added` control. Both states share one footprint, so the
verb changes without moving anything around it. Tapping `Added` removes that
exact saved search and leaves the browsing page — its results and scroll
position — in place. The Collections tab has no create action and no
multi-select: a card tap opens the collection, and a long-press drag (or the
card's corner menu) reorders the grid.

The four curated collections (Art, Nature, Abstract, Minimal) are permanent.
They are not shown with a disabled toggle; their screens simply have none.
Permanence is enforced where rows are written, not only by hiding the control.
They are ordinary rows otherwise, so they can be reordered anywhere in the
grid. When `Added` is tapped after results arrive, the first already-fetched
thumbnail is persisted as a stable cover. Reopening a collection, changing its
sort, or retrying does not replace that snapshot. Legacy entries without a
cover may be filled once from a successful grid visit, while curated seeds keep
their bundled asset.

## State management

Application and feature state uses `signals` (`Signal`, `computed`, and
`SignalBuilder`). Widget-local state such as text fields, focus, animations,
and route state remains ordinary Flutter state.

`FeedController` is the shared base for Discover, Search, collection
exploration, and filtered wallpapers. It owns:

- `FeedState` with first-page loading, load-more loading, first-load errors,
  pagination errors, items, and `hasMore`.
- A `Set<Wallpaper>` for insertion-order-preserving duplicate suppression.
- In-flight-page guards, page counters, random-search seed propagation, and
  retry behavior that preserves already-loaded content.
- A generation counter so a response from an older reload cannot update a
  newer feed.

Search separates live text-field content from committed query state. Submit
and filter changes use a 350 ms trailing debounce, so rapid edits produce one
request and typing alone never performs I/O. Both filter rows are stock
uncontained `M3ECarousel`s of 120×104 cards with a 6dp gap: the widget owns the
edge shrink, the drag-to-snap scrolling, the item labels and the light tap
haptic, so the rows contain no custom scroll or text-placement code. `By color`
keeps the ten Wallhaven search colours, and `By tag` lists the saved **tag**
collections so a saved tag becomes a one-tap filter. Colour and tag are
single-select — a bundled swatch and a saved colour share one slot, so picking
either replaces the other — and a tag contributes its query to the committed
query the same way a typed term would, while a saved colour contributes its
stored hexes (each mapped to the nearest documented wire colour) and is listed
**ahead** of the ten swatches. Neither applies the collection's own
sort/filter. A selected card draws a 4dp stroke on its own rounded edge and
keeps its size, so selection never shifts the row. Both rows tint that stroke
from the card's own palette — the swatch, or the cover palette described below
— at a moderate tone rather than a text-grade 4.5:1 tone, which reads as glare
on dark cards and as a near-black band on pale ones. The tone follows the
theme: light mode uses paler pale strokes and shallower deep strokes (a fixed
deep tone turned yellow and green into near-black bands), while dark mode keeps
the pale stroke and pushes deep strokes further down. A 3:1 contrast floor only
pushes a too-subtle stroke outwards. A tag card with no palette falls back to
the theme's neutral outline.

The pristine screen and the results share one `CustomScrollView`, and the
header is the same subtree in both, so committing the first input never
recreates the rows: a row the user scrolled keeps its offset instead of
rewinding to its first card under the finger that just tapped one.

Which collections count as tags is recorded, not inferred: `CollectionEntry`
persists a `CollectionOrigin` (`tag`, `color`, or `unknown`). The `+ Add` flow
sets it from the grid the user saved, curated seeds are `tag`, and rows written
before the field existed stay `unknown`. An `unknown` row is preserved like any
other collection but never offered as a tag, because its query may be an
arbitrary saved expression such as `like:abc123` rather than a tag term. The
tag section is hidden entirely when no collection qualifies, and an applied tag
is dropped with its filter as soon as its collection is deleted, so a saved
filter can never outlive its card. The colour row applies the same rule: only
a `color` collection qualifies, and an applied colour is dropped with its card.

Each collection can also carry a small `coverColors` palette: the listing
palette of the wallpaper that supplied its cover, captured with the cover
snapshot and kept out of the saved search's `colors`. Curated seeds ship
sampled palettes for their bundled JPEGs. A legacy cover gains its palette on a
grid visit that returns the same cover; the stored cover itself never changes,
and a cover that never reappears simply has no palette.

`FeedFilter` is a pure app value object containing sorting, popular-result time
range, minimum resolution, and category filters. Discover defaults to General
only. Search, collection exploration, and filtered feeds keep their sort/filter
  changes for the current screen session; they are not persisted. Portrait-only
  results, purity, and blocked tags are global policy and are applied by the
  repository on every search.

Favorites and collections update their signals optimistically, persist the
change, and roll back on persistence failure. Grid tiles subscribe only to the
favorite-ID membership signal, so a favorite tap does not rebuild the entire
grid. Collection cards read their own row and the persisted order, so a
reorder rebuilds the grid without touching collection contents.

Collection cards render the exact saved hex as a color background, with a
hue-related foreground adjusted until both title and hex reach 4.5:1 contrast.
Image-backed cards use light text over a fixed central scrim instead of
sampling the wallpaper. Color names are presentation-only: they come from a
small offline palette by perceptual nearest match, while the stored hex keeps
saved-search identity unchanged.

All controllers guard signal writes after disposal. Detail downloads use a
cancel token tied to the screen lifetime, while feed reload generations prevent
stale network results from corrupting current state.

## Local persistence

Non-secret app data lives in two stores matched to their shapes (the API key
is in neither — see below):

- **SharedPreferences** (`SettingsStore`, via `SharedPreferencesWithCache`):
  dynamic color, pitch-black mode, theme mode, NSFW preference, normalized
  blocked tags, and the download-destination grant pair. Values load once at
  bootstrap and then read synchronously, so `WallpaperRepository` can consult
  policy per request without awaiting storage. Writes that the platform
  rejects roll the in-memory cache back to the persisted values, preserving
  the publish-only-after-acceptance contract the settings controller relies on.
- **Drift/SQLite** (`AppDatabase`, one `vanne.sqlite` file):
  - `favorite_wallpapers`: typed `FavoriteWallpaper` snapshot rows keyed by
    wallpaper ID (page URL, image URLs, dimensions, resolution, ratio, file
    metadata, creation date), so favorites render offline even when Wallhaven
    removes the wallpaper. An autoincrement `seq` is the insertion order.
  - `collections`: typed `CollectionEntry` rows keyed by collection ID —
    display name, query, kinds, feed filter (sorting/top-range/min-resolution
    as scalar columns, categories as a JSON-text converter), colors, optional
    wallpaper-cover snapshot + palette, and origin. Display order is a
    `sort_position` column written in the same transaction as the row change
    it belongs to, so rows and order cannot drift apart. Enum scalars are
    stored as names; list fields use JSON-text converters. Creation
    timestamps are stored as epoch microseconds to keep tie-breaking exact.

Collection add, remove, reorder, and favorite toggles are optimistic and
recover from write failures. Multi-statement mutations run in Drift
transactions on a serial executor, and writes are keyed `UPDATE`s/`DELETE`s —
an in-flight cover write targeting a just-deleted collection affects zero
rows instead of resurrecting it, with no hand-rolled write queue.
`CollectionOrder.resolve` remains as the in-memory join between the entries
map and the order list during optimistic publishes (stale ids dropped,
unlisted rows appended in creation order), but it no longer repairs storage.

Every bootstrap reconciles instead of seeding once: the curated collections
(Art, Nature, Abstract, Minimal) are identified by stable ID and re-inserted if
missing — including on an install where they were deleted under the old
"delete everything" model — while existing rows, covers, and the chosen order
are preserved. Their bundled square covers are declared in `pubspec.yaml` and
credited in `docs/collection-covers.md`. Restored collections append to the
end of the stored order.

The API key is deliberately absent from Drift and SharedPreferences. It is
handled only by `SecureApiKeyStore` and `ApiKeyManager` below.

## Wallhaven client boundary

`packages/wallhaven_client` exposes typed search, wallpaper, tag, settings, and
collection operations. Its public barrel exports domain models, request/query
types, configuration, authentication state, cache abstractions, and typed
exceptions. DTOs and HTTP internals remain under `src/`.

DTOs (`src/models/`, one file per aggregate) absorb wire quirks: snake_case
keys, numeric strings, 0/1 booleans, timezone-less timestamps, missing fields,
and inconsistent optional fields. `src/domain/mappers.dart` converts them to
immutable domain models such as `Wallpaper`, `Tag`, and `UserSettings`. JSON
types do not escape the mapper layer.

Listing responses omit `uploader` and `tags`; only `/w/{id}` supplies them.
Consequently `Wallpaper.uploader` and `.tags` are nullable and `hasDetails`
indicates whether detail data is present. The app's detail controller starts
with listing data and enriches it in place when the detail request completes.

The app repository translates `FeedFilter` and global settings into a
`WallhavenSearchRequest`. Wallpaper palette colors are arbitrary hex values,
while Wallhaven accepts a fixed set of documented search colors; tapped colors
are mapped to the nearest supported wire color before a filtered request.

The client uses `package:compute`/Dio's fused transformer to decode JSON off the
UI isolate. The client promises that callers receive only `WallhavenException`
subtypes from transport and response failures.

## Wallhaven HTTP transport

All Wallhaven API transport configuration lives in
`packages/wallhaven_client/lib/src/http/dio_factory.dart`. It is the only
constructor for the client's API Dio. The app's `DownloadService` intentionally
uses a separate, bare Dio because image downloads are an app concern and do
not use the API transport's request policy.

Interceptor order is load-bearing:

1. **ApiKeyInterceptor** injects `X-API-Key` only when a key is active. A
   header is used instead of `?apikey=` so the key never enters URLs or cache
   keys.
2. **CacheInterceptor** can resolve a cache hit before rate limiting, so cache
   hits do not consume request budget.
3. **RateLimitInterceptor** applies the sliding-window throttle.
4. **Logging**, when enabled, is last and passes output through
   `redactApiKey()`.

`RequestDeduper` collapses concurrent identical GETs into one in-flight
request. The shared future is removed on both success and failure, so failures
are never cached. A known trade-off is that cancelling one waiter cancels the
shared request for every waiter using that key.

## Authentication flow

```
flutter_secure_storage (Android EncryptedSharedPreferences / iOS Keychain)
        |
        | restore / save / delete
        v
WallpaperRepository
        |
        v
ApiKeyManager (in-memory key + AuthenticationState stream)
        |
        | read for each request
        v
ApiKeyInterceptor -> X-API-Key header
```

The key is never written to Drift, SharedPreferences, ordinary files, logs,
cache entries, or exceptions. It exists persistently in platform secure storage and at runtime
in `ApiKeyManager`; the request header is the only transport representation.
SFW usage works without a key. If NSFW is enabled without an authenticated
manager, the app repository clamps the request back to SFW and reports that the
preference was not honored. Removing a key also disables the NSFW preference.

## Pagination, throttling, and caching

Pagination is explicit. The package exposes `nextPage(used, current)` for
callers that want it, but the app's `FeedController` tracks its own page and
seed and asks `WallpaperRepository.search` for the next page. No layer
automatically crawls ahead.

`PaginatedResult<T>` carries `SearchMeta` with current page, last page, page
size, total, and an optional random-search seed. The feed stops only when the
server reports no next page and the current page is not below `lastPage`.
Random feeds retain the server seed between pages; an explicitly pinned seed
always wins. Repeated wallpapers across or within pages are removed before
they reach the grid. A failed later page leaves existing content visible and
offers a footer retry.

The client limiter uses the trailing 60 seconds and caps requests at
`WallhavenConfig.requestsPerMinute` (45 by default). Its clock and delay
function are injectable for deterministic tests. HTTP 429 responses map to
`WallhavenRateLimitExceededException`; `Retry-After` supports seconds and RFC
1123 HTTP dates. The client performs zero automatic retries.

The API cache is GET-only and stores successful 200 responses for five minutes
by default. `InMemoryCacheStore` is LRU-capped at 100 entries and evicts
expired entries lazily on read. Keys contain normalized method/path and sorted,
percent-encoded query parameters; authentication headers are excluded. The
`CacheStore` interface is the seam for a future persistent implementation.
`WallhavenClient.close()` closes its Dio and clears the store.

## Error contract

The package maps Dio failures, malformed JSON, invalid response shapes, HTTP
statuses, cancellation, and transport exceptions into `WallhavenException`
subtypes. It does not retry. `lib/core/errors/error_messages.dart` translates
Wallhaven exceptions at the app boundary into short user-facing strings, so
screens do not depend on the client exception taxonomy.

App-only operations have their own contracts: downloads expose
`DownloadException`, and the wallpaper plugin returns structured success or
`WallpaperFailure` results. `DownloadService` and `WallpaperApplier` map those
failures to display-safe messages before presentation handles them.

## Image pipeline and downloads

Grid tiles normally request `wallpaper.thumbnails.original`, the uncropped
original-aspect thumbnail. They fall back to the full path only when that
thumbnail is unavailable. The tile's aspect ratio comes from wallpaper
dimensions, and `memCacheWidth` is clamped to the cell's physical width so
thumbnail decoding does not consume full-resolution RAM.

The detail hero requests the full `wallpaper.path` when available. While it
loads, `SmartNetworkImage` keeps the listing thumbnail underneath. Both URLs
are cached independently by `cached_network_image`/`flutter_cache_manager`, so
the listing thumbnail can be reused without pretending it is the full image.
Detail decoding is clamped to the device screen width. Empty or failed images
fall back to a dominant-color surface, with optional blurhash support; fades
are disabled when reduced motion is requested.

`ImageCacheService` exposes the image-cache policy used by Settings. It clears
Flutter's memory cache, the `flutter_cache_manager` disk cache, and the
orphaned legacy `extended_image` directory. Startup raises Flutter's memory
cache limits to reduce re-decodes when returning from detail screens.

`DownloadService` downloads the full original to a temporary cache file,
reports progress, supports cancellation, and hands it to the first-party
`system_wallpaper` storage bridge. The cache copy is deleted afterward;
persistence is separate from the Wallhaven HTTP response cache.

The destination is owned by `DownloadDestinationController`:

- Default is `Pictures/VanneWallpapers`, written with an app-owned `MediaStore`
  insert (`RELATIVE_PATH` + `IS_PENDING`), so it is gallery-indexed and needs
  no storage permission. A gallery-only helper such as `gal` cannot do this:
  it hardcodes `Pictures`.
- The user may pick a parent folder from the system
  `ACTION_OPEN_DOCUMENT_TREE` picker. The app persists that tree's
  read+write grant (`SettingsStore` holds the URI and the provider's display
  label) and writes into a child folder created there.
- A revoked or moved folder fails with an actionable error and is never
  silently replaced by the default. Grants are released only when no save is
  in flight, and existing files are never moved.

`AppIdentity.storageFolderName` is the single source of the folder name; a
future rename affects new downloads only. Neither destination requests a
storage permission, and custom cloud-provider folders are not promised to
appear in the gallery.

The detail source action delegates to `UrlLauncherService`, which opens the
Wallhaven page in the platform's in-app browser view. The service is a small
testable adapter around `url_launcher` rather than a concern of the widget.

## Theming and presentation conventions

The app uses `material_ui` plus `material_3_expressive`, not Flutter's
`package:flutter/material.dart` widget hierarchy. These Material hierarchies
are distinct. UI code must import `package:material_ui/material_ui.dart` for
widgets, colors, themes, and messenger types. Mixing the hierarchies causes
theme and `ScaffoldMessenger` lookups to miss.

The root theme supports system/light/dark mode, a teal-seeded fallback,
Android Material You dynamic color, and an optional pitch-black dark surface
ladder. The root owns one `DynamicPaletteController`. It reads the system
palette at startup, on app resume, and after Android Application resource
configuration changes. A small platform channel carries change notifications
across Activity recreation with the cached engine. Reads are serialized;
notifications during a read request a follow-up read. Only changed palette
values update the computed light/dark schemes. Pending or failed reads retain
the last valid palette. Wallpaper actions do not schedule theme updates or
assume a fixed delay for Android color extraction.

Wallpaper detail derives a separate `ColorScheme` from the wallpaper's most
saturated readable palette color. Its `AnimatedTheme` covers the full detail
screen. The set-wallpaper dialog is a root route outside that subtree, so it
re-derives and applies the same wallpaper theme itself.

App-wide snackbar access goes through `AppSnack` and the root
`scaffoldMessengerKey`. It clears pending bars, suppresses duplicate messages
for a short window, uses semantic theme roles, and supports context-free
messages after asynchronous work. Screens do not retain a `BuildContext` over
an async gap just to show a snackbar.

## Wallpaper application: `packages/system_wallpaper`

The first-party plugin exposes four operations:

- Home, Lock, and Both call `WallpaperManager.setStream` with
  `FLAG_SYSTEM`/`FLAG_LOCK` from Kotlin `Dispatchers.IO`. The plugin streams
  the file and does not decode it into a Flutter bitmap.
- Crop and set launches the system picker using
  `getCropAndSetWallpaperIntent`, then falls back through
  `ACTION_ATTACH_DATA`, `ACTION_SET_WALLPAPER`, and `ACTION_VIEW`.

Picker operations use a `FileProvider` URI with read permission grants and
`ClipData`. The plugin manifest owns `SET_WALLPAPER`, the provider and its
file paths, and package-visibility queries for picker intents. It does not own
`INTERNET`; that permission remains in the app manifest.

The same plugin hosts the download storage bridge (`downloads.save`,
`downloads.pickParent`, `downloads.checkParent`,
`downloads.releaseParent`). `DownloadHandler` performs MediaStore inserts and
`DocumentsContract`-based tree writes on `Dispatchers.IO`, deleting partial
documents on failure. The folder picker is registered through
`ActivityPluginBinding.addActivityResultListener`, launches from the attached
activity without `NEW_TASK`, refuses a second concurrent request, keeps a
pending result across configuration-change reattachment, and completes it with
an error exactly once if the activity or engine goes away for good.

The app-side `WallpaperApplier` translates plugin results into
`ApplyOutcome`. `WallpaperDetailController` downloads/resolves one local file
in the app cache before opening the set dialog, reuses it for all four choices,
and cancels the transfer when detail is disposed.

## Android app overrides

Some behavior cannot be supplied by a plugin because the manifest merger does
not add attributes to an app-declared activity, and injecting an Application
class would reduce plugin composability. The app therefore keeps these
overrides in `tool/android_overrides/` and reapplies them with
`tool/apply_android_overrides.sh` after recreating `android/`:

1. Activity `configChanges` includes `colorMode`, `navigation`, `mcc`, and
   `mnc` along with Flutter's normal configuration flags.
2. `WallpaperApp.kt` pre-warms a Flutter engine and stores it as
   `"main_engine"` in `FlutterEngineCache`. The `FlutterEngine` constructor
   registers the generated plugins; the app must not also call
   `GeneratedPluginRegistrant.registerWith()` (that registered every plugin
   twice and logged "already registered with this FlutterEngine").
3. `MainActivity.kt` binds to that cached engine and sets
   `shouldDestroyEngineWithHost = false`. Because the engine is
   host-provided, the embedding skips its own plugin registration, so the
   plugins stay registered exactly once, before Dart runs.
4. `android/app/build.gradle.kts` gets compile/min SDK floors based on the
   maximum numeric requirement found in the plugins listed by
   `.flutter-plugins-dependencies`.
5. `res/` carries the launch resources `flutter create` would otherwise
   reset. The native splash itself is generated by `flutter_native_splash`
   (`dart run flutter_native_splash:create`, config in `pubspec.yaml`):
   `main()` preserves it until `AppStartup` reports the first screen (or the
   startup error surface) ready, so the logo covers the whole bootstrap
   instead of fading into the blank launch surface. Its generated
   resources (launch backgrounds, per-density splash bitmaps, styles) are
   mirrored here so this script restores them; the API 31+ `LaunchTheme`
   (`values*-v31/styles.xml`) is hand-set because the generator skips
   single-style files — it pins `windowSplashScreenBackground` and the
   splash icon's circle colour to the same day/night launch colour
   (`values*/launch_colors.xml`) Flutter paints first. The fixed-white
   launcher icon background (`values/colors.xml`) also lives here. Launcher
   icon bitmaps are generated from
   `assets/branding/*.png` by `tool/branding/build_icons.py`, which the script
   runs; `--check` verifies the shipped PNGs are current.

The Pixel wallpaper picker can trigger a Runtime Resource Overlay change in
System UI. That can recreate the activity even with the configuration flags;
the cached engine makes recreation invisible by preserving navigation and
signal state. The override script is idempotent and detects the app's Kotlin
package. A startup verification hook is still a TODO, so running the script
after `rm -rf android && flutter create .` remains an operational requirement.

## Testing strategy

- Client fixtures under `packages/wallhaven_client/test/fixtures/` mirror
  search, detail, partial-tag, and error payloads.
- Client tests replace `dio.httpClientAdapter` with a fake adapter and drive
  the real interceptor chain, asserting URLs, headers, cache hits, and call
  counts.
- Injectable clocks and delay functions make rate-limit and TTL tests
  deterministic without sleeping.
- The opt-in live suite under `packages/wallhaven_client/test/live/` is gated
  by `WALLHAVEN_LIVE=1`, uses at most about five unauthenticated requests, and
  adds authenticated checks only when `WALLHAVEN_API_KEY` is present.
- App widget tests (`test/`) mount the real `WallpaperApp` against a temporary
  Drift database file and a fake-platform backing map for settings, real
  controllers/repositories, and scripted HTTP/platform fakes
  (`test/support/test_app.dart`). Journeys cover discover/search/pagination,
  favorites, collections, settings, navigation, downloads and applying a
  wallpaper; contract tests cover feed races, persistence recovery, and the
  Drift repositories.
- `integration_test/app_journeys_test.dart` repeats the critical journeys on
  an emulator/device with the real engine, Drift and isolates (network and OS
  channels stay faked, so runs need no connectivity).
- Dynamic-color behaviour is driven through scripted platform channels, so
  push notifications, resume refresh and failed reads are deterministic.
- `docs/testing.md` documents the harness rules, the feature-change checklist
  and what is deliberately not covered.

## Security posture

- API keys use `flutter_secure_storage` v11: Android secure preferences with
  platform encryption and iOS Keychain.
- Keys travel only in the `X-API-Key` header.
- Logging redacts the active key; URLs, cache keys, exception text, and local
  storage do not retain it. While a user enters a key it is held by the password field,
  then that field is cleared after a successful save or removal and disposed
  when the screen leaves.
- `.gitignore` blocks `.env` variants. Live-test secrets must be injected via
  environment variables or another ignored local mechanism.
