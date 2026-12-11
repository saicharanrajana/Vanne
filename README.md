# Vanne

An Android Flutter wallpaper app over the Wallhaven API, built with
Material 3 Expressive. See [docs/overview.md](docs/overview.md) for a
short tour of how the app is put together.

## Features

- **Discover** — infinite masonry feed, filters (purity, portrait-only).
- **Search** — live, debounced typing; color/tag collection rows.
- **Collections** — `+ Add` from tag/color grids; four curated permanent
  cards (Art, Nature, Abstract, Minimal); long-press drag reorder, persisted.
- **Favorites** — offline snapshots, readable even if removed upstream.
- **Detail** — palette theme, tags, download, set home/lock/both wallpaper.
- **Settings** — themes (dynamic color, pitch black), cache, blocked tags,
  optional API key in secure storage.

## Run

Requirements: Flutter 3.50+ / Dart ^3.14, Android device or emulator.

```bash
flutter pub get
flutter run
```

## Test

```bash
flutter test
(cd packages/wallhaven_client && flutter test)
(cd packages/system_wallpaper && flutter test)
flutter test integration_test/ -d <device>   # on-device journeys
(cd packages/wallhaven_client && WALLHAVEN_LIVE=1 flutter test test/live/)  # <=5 requests
```

Screens, saving data, downloads, and the Android gotchas:
[docs/overview.md](docs/overview.md).

## Releases

Fully automated via release-please; `CHANGELOG.md` is generated — do not
hand-edit it.

- Conventional commits, header ≤72 chars. Work lands via merge-commit PRs
  (`feature -> dev -> main`) so each commit becomes its own changelog entry.
- Push to `main` triggers release-please: it opens a release PR updating
  `CHANGELOG.md` and the `pubspec.yaml` version (`fix` → patch, `feat` → minor).
- Merging the release PR tags `vX.Y.Z` and builds signed APKs
  (arm64-v8a, armeabi-v7a, universal) + `SHA256SUMS.txt` on the GitHub Release.
- Gotchas: do NOT simplify `release.yml` chaining back to a plain tag trigger
  (release-please tags made with `GITHUB_TOKEN` don't fire workflows — the
  build is chained as a reusable-workflow job in the same run). To rerun an
  old release, dispatch `release.yml` with `-f tag=vX.Y.Z` instead of
  re-running the old run (reruns use the workflow code from that run's commit).
  Signing secrets live in CI, not the repo.

## Credits

Bundled covers are CC0/public-domain; sources in
[docs/overview.md](docs/overview.md#credits).
