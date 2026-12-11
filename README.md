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

Fully automated via release-please on `dev`; `CHANGELOG.md` is generated —
do not hand-edit it. CI runs only on PRs to `dev` (not again on merge).
`main` is only a mirror: sync `dev` into it with a PR whenever you like —
no CI or CD runs on `main`, and it has no required checks.

- Conventional commits, header ≤72 chars. Work lands via merge-commit PRs
  (`feature -> dev`) so each commit becomes its own changelog entry. Put a
  short body under `feat:`/`fix:` subjects (what changed and why) — the
  notes are built from commit text. Note the generated entries stay terse:
  release-please renders subject lines, plus any `BREAKING CHANGE:` footer
  text, but not the rest of the body.
- Push to `dev` triggers release-please: it opens a release PR targeting
  `dev`, updating `CHANGELOG.md` and the `pubspec.yaml` version (`fix` →
  patch, `feat` → minor).
- Merging the release PR into `dev` tags `vX.Y.Z` and builds signed APKs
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
