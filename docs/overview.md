# Vanne — how the app works

Vanne is a simple Android app for browsing and saving wallpapers from
Wallhaven. This file is just a short map of how the pieces fit together.

## The short version

```
Screens (what you see)
  -> controllers (what each screen shows and loads)
     -> core services (search, favourites, collections, downloads)
        -> wallhaven_client -> Wallhaven API
        -> database on the phone (Drift)
        -> settings (SharedPreferences)
        -> secret key store (secure storage)
        -> Android helpers for downloads and setting wallpapers
```

- `packages/wallhaven_client` talks to Wallhaven. It is plain Dart with no
  Flutter in it, so it can be tested on its own.
- `packages/system_wallpaper` is our small Android plugin. It saves
  downloaded files and sets the wallpaper.
- Everything else (screens, saved data, downloads) lives in `lib/`.

## Screens

- Bottom bar: Discover, Collections, Favourites, Settings. The four tabs
  stay loaded in the background, so going back to a tab keeps your place.
  Tapping the current tab again scrolls it back to the top.
- Pressing back on any tab other than Discover goes back to Discover.
- Search, a collection, a detail page, and the settings sub-pages open on
  top of the tabs.
- The detail page takes its colours from the wallpaper you opened.

## Starting the app

The first screen shows the splash logo while setup runs behind it:

1. Open settings.
2. Open the database.
3. Make sure the four starter collections (Art, Nature, Abstract,
   Minimal) exist. Missing ones are added back; your own collections,
   covers, and order are left alone.
4. Read the saved API key, if there is one.
5. Set up the download folder (default or the one you picked).
6. Build the services and show the first screen. The splash logo goes
   away at this point.

If setup fails, the app shows a retry screen instead of a blank window.

## Loading wallpapers

Discover, Search, collections, and tag/colour results all load pages the
same way:

```
screen -> controller -> WallpaperRepository -> wallhaven_client -> Wallhaven
```

- Typing in Search waits 350 ms before searching, and only searches once
  there are at least 2 characters. Clearing the box goes back to the
  empty screen right away.
- Scrolling to the bottom loads the next page. Wallpapers that are
  already shown are skipped.
- If a newer search has started, answers to the older one are ignored.
- If a later page fails to load, what you already see stays on screen and
  you can retry from the bottom.
- Pulling down reloads. Coming back to the app after 15 minutes or more
  quietly fetches the first page again and adds new wallpapers at the
  top, without a loading screen.
- Every search is portrait-only. Only SFW wallpapers are shown unless
  you turned on NSFW in settings (that also needs an API key). Blocked
  tags are kept out of every search.

## Talking to Wallhaven

Each request passes through a few steps, in this order:

```
request -> add API key if there is one
        -> check the cache (same request in the last 5 minutes?)
        -> wait if too many requests were sent (45 per minute max)
        -> send to Wallhaven
```

- The API key goes in a header, never in the web address. It is kept out
  of logs, the cache, and error messages.
- Two identical requests sent at the same time share one network call.
- Nothing retries on its own. Errors come back as typed errors from the
  client package, and the app turns them into short messages you can
  read.
- Search answers do not include tags or the uploader. Those only come
  with the single-wallpaper request used by the detail page.

## Where things are saved

Three places, matched to what is stored:

**Database (Drift, file `vanne.sqlite`)** — favourites and collections.

`favorite_wallpapers` — one row per saved wallpaper, so favourites still
work offline even if the wallpaper is taken down:

- `seq` — added in order; this is also the display order
- `wallpaperId` (unique), `pageUrl`, `imageUrl`, `thumbnailUrl` (may be empty)
- `width`, `height`, `resolution`, `ratio`, `fileSizeBytes`, `fileType`
- `createdAtMicros` (may be empty)

`collections` — one row per collection:

- `id`, `name`, `query`
- `kinds`, `categories`, `colors` — lists, saved as JSON text
- `sorting`, `topRange`, `minResolution` — saved filter choices
- `coverUrl`, `coverAsset`, `coverColors` — optional cover picture and
  its colours
- `origin` — `tag`, `color`, or `unknown` (where the collection came from)
- `createdAtMicros`, `sortPosition` — when it was made, and its place in
  the grid. The row and its place are saved together, in one step.

**Settings (`SettingsStore`, SharedPreferences)** — small on/off choices:
NSFW on/off, dynamic colour, pitch black, light/dark/system theme,
blocked tags, and the download folder you picked (if any). These load
once at startup and are then read straight from memory. If saving a
setting fails, the old value is kept.

**Secret store (secure storage)** — the API key, and nothing else. It is
never written to the database, settings, files, or logs.

Wallpaper images have their own disk cache. That is separate from the
5-minute Wallhaven answer cache above.

## Downloading and setting a wallpaper

- Downloading saves the full-size picture to a temporary file first,
  then moves it to `Pictures/VanneWallpapers` — or to a folder you picked
  yourself. No storage permission is needed either way. If your picked
  folder stops working, the app tells you instead of quietly using the
  default folder.
- Home, lock, or home + lock calls Android's wallpaper manager directly.
- "Crop and set" opens Android's own picker. If that fails, the app
  tries a few other system screens in order.

## Android files to be careful with

Regenerating the `android/` folder wipes a few things the app depends
on. After `rm -rf android && flutter create .`, always run:

```bash
tool/apply_android_overrides.sh
```

That script puts back:

- the already-running Flutter engine, so reopening the app after the
  system wallpaper picker does not restart it,
- the extra screen-change flags the app needs,
- the splash screen and app icon files.

Splash files are made with `dart run flutter_native_splash:create`
(settings in `pubspec.yaml`) and copied into `tool/android_overrides/res/`
so the script above can restore them. The Android 12 splash style is set
by hand — the generator skips it when a file has only one style.

## Tests

```bash
flutter test                                              # app tests
(cd packages/wallhaven_client && flutter test)             # client tests
(cd packages/system_wallpaper && flutter test)             # plugin tests
flutter test integration_test/ -d <device>                 # on a phone/emulator
```

Live Wallhaven tests are off by default. Turn them on with
`WALLHAVEN_LIVE=1` in `packages/wallhaven_client` (at most 5 requests).

One perf rule worth keeping: when nothing is loading, the app should sit
completely still — no spinner hidden on screen keeping the phone awake.
`tool/perf/measure.sh` checks this on a device.

## Credits

Bundled cover pictures in `assets/collections/`:

- `art.jpg` — Van Gogh, *Cypresses* (The Met), CC0
- `nature.jpg` — David Marcu, CC0
- `abstract.jpg` — Samuel Zeller, CC0 (Wikimedia Commons)
- `minimal.jpg` — NPS photo, public domain
