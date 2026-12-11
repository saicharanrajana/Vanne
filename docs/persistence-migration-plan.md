# Persistence migration plan: Hive CE → Drift + SharedPreferences

Status: **implemented and cleaned up 2026-12-11** (decisions below) — full host test
suite and analyzer green. The Phase 5 cleanup (remove Hive dependency, importer,
and JSON codecs) was folded into the same change instead of a follow-up release:
no shipped build ever contained the importer, so installs upgrading directly
from a Hive build (≤0.3.0) start with empty favorites/collections/settings.
Pending: on-device smoke test of the new build.

## Goal

Replace Hive CE (`hive_ce_flutter`) with stores matched to each data shape:

- **Settings** → `shared_preferences` (`SharedPreferencesWithCache`) — synchronous
  getters preserved, so `WallpaperRepository` call sites do not change.
- **Favorites + collections** → Drift (SQLite) — real transactions, a `sortPosition`
  column instead of a sidecar order box, typed rows instead of JSON blobs.
- **API key** → unchanged (`flutter_secure_storage`).

Non-goals for this migration (explicitly deferred):

- Adopting Drift `watch()` streams in controllers. The optimistic-update/rollback
  logic in `FavoritesController` / `CollectionsController` stays as-is; the repository
  APIs keep their current shapes so controllers barely change.
- Query-side features (local favorites search, pagination). The schema enables them
  later; nothing in this plan depends on them.
- Encryption of the Drift file. Settings and library data are non-secret by design.

## Target architecture

```
bootstrap()
  -> Hive.initFlutter()                 [import release only]
  -> SettingsStore.open()               [SharedPreferencesWithCache.create]
  -> AppDatabase()                      [drift_flutter, background isolate]
  -> importLegacyHiveIfNeeded(db, settingsStore)   [import release only]
  -> FavoritesRepository(db) / CollectionsRepository(db)
  -> reconcileCollections(repo)         [unchanged contract]
  -> controllers (unchanged except CollectionsController.restore)
```

## Drift schema (schemaVersion 1)

One database, `vanne.sqlite`, in the application-support directory
(`DriftNativeOptions(databaseDirectory: getApplicationSupportDirectory)`).
Default journal mode is fine — a single background-isolate executor is the only
writer; no WAL, no `shareAcrossIsolates` (nothing else opens this database).

### `favorite_wallpapers`

| Column | Type | Notes |
|---|---|---|
| `seq` | INT PK AUTOINCREMENT | Insertion order. Replaces Hive box iteration order; a delete+re-add lands at the end, matching today's reinsertion semantics. |
| `id` | TEXT UNIQUE | Wallpaper id. |
| `page_url`, `image_url` | TEXT NOT NULL | |
| `thumbnail_url` | TEXT NULL | |
| `width`, `height`, `file_size_bytes` | INT NOT NULL | |
| `resolution`, `ratio`, `file_type` | TEXT NOT NULL | |
| `created_at_micros` | INT NULL | `DateTime.microsecondsSinceEpoch`. Stored as int micros, **not** a Drift `DateTime` column (which truncates), to preserve exact tie-breaking semantics. |

### `collections`

| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | |
| `name`, `query` | TEXT NOT NULL | |
| `kinds_json` | TEXT converter → `List<WallhavenCategory>` | JSON array of enum names. |
| `sorting` | TEXT NOT NULL | `FeedSorting.name`, scalar column (queryable, simple). |
| `top_range` | TEXT NULL | `FeedTopRange.name`. |
| `min_resolution` | TEXT NULL | |
| `categories_json` | TEXT converter → `Set<WallhavenCategory>` | JSON array of enum names. |
| `colors_json` | TEXT converter → `List<String>` | The saved search's colors. |
| `cover_url`, `cover_asset` | TEXT NULL | |
| `cover_colors_json` | TEXT converter → `List<String>` | Presentation palette. |
| `origin` | TEXT NOT NULL | `CollectionOrigin.name`. |
| `created_at_micros` | INT NOT NULL | As above. |
| `sort_position` | INT NOT NULL | Display order. Replaces the `collection_order` box. |

Modeling choice: scalar columns for the filter fields that are single values,
JSON-text `TypeConverter`s for the four list fields. Fully normalized junction
tables were rejected (see Decisions) — they would multiply mapper code and joins
for zero current benefit; the converters keep `CollectionEntry`/`FavoriteWallpaper`
as the domain models with a row↔model mapper per repository.

Converter tolerance: list converters decode defensively (unknown enum names are
skipped, non-string entries dropped), mirroring today's `persisted_json` behavior
for list fields. After the one-time import, rows are well-formed by construction,
so this is belt-and-braces, not load-bearing.

Migration strategy for v1: `onCreate` → `createAll`. In Phase 0, dump the v1
schema (`dart run drift_dev schema dump lib/core/storage/app_database.dart drift_schemas/`)
and commit `drift_schemas/drift_schema_v1.json` so any future v2 migration is
testable. The `make-migrations` tooling (`build.yaml` → `drift_schemas/` +
generated step-by-step code) is adopted when the first real schema change (v2)
arrives, not now.

## Settings via SharedPreferencesWithCache

`SettingsStore` keeps its exact public API (synchronous getters, async setters).
Internals change:

- `open()` → `SharedPreferencesWithCache.create(cacheOptions: SharedPreferencesWithCacheOptions(allowList: _allKeys))`,
  where `_allKeys` is built from the existing key constants plus one temporary
  import-marker key (below). A key missing from the allowlist throws
  `ArgumentError` — the allowlist is derived from the constants in this one file,
  and tests cover every key.
- Getters read via `prefs.get(key)` + `is bool` / `is String` / `whereType<String>()`
  checks instead of `prefs.getBool(...)`, preserving today's tolerance for
  wrongly-typed stored values (the typed getters throw `TypeError`).
- Setters delegate to `setBool`/`setString`/`setStringList`/`remove`. The cache
  updates synchronously inside the setter, so await-then-read callers behave
  identically to the Hive version. Setters return `Future<void>` (not
  `Future<bool>` as in the legacy API); `SettingsStore` signatures already return
  `Future<void>`, so no call-site changes.
- `setDownloadDestination` remains two writes (the plugin has no multi-key
  transaction). Existing half-pair guard on read keeps this safe. Storing the
  pair as one JSON string is listed as an optional cleanup, not required.
- `collectionsSeeded` / `markCollectionsSeeded` are dead code (grep: no callers
  in `lib/`). Proposal: delete them and do not import that key. Flagged as a
  decision below since it is a behavior-adjacent cleanup.

Multi-isolate staleness (`reloadCache()`) is a non-issue here: one cached engine,
no native readers of the prefs store, no background-isolate writers of settings.

## Repository changes

Public shapes are preserved so controllers and screens do not change (except
where noted). Both repositories take `AppDatabase` in the constructor; `open()`
goes away. `compute()` batch encode/decode disappears — row mapping is generated
and cheap at this scale.

### `FavoritesRepository`

| Method | New implementation |
|---|---|
| `getAll()` | `SELECT ... ORDER BY seq ASC` → map rows. |
| `add(f)` | `insertOrIgnore`; returns whether a row was inserted (duplicate id → `false`, same as today). Exact `insertOrIgnore` return semantics to confirm in spike. |
| `remove(id)` | `DELETE WHERE id = ?`; returns rows-affected > 0. |

`FavoritesController` — **no changes expected**.

### `CollectionsRepository`

| Method | New implementation |
|---|---|
| `getAll()` | `SELECT ... ORDER BY sort_position ASC` → already in display order. |
| `add(entry)` | One transaction: compute `max(sort_position) + 1`, `insertOrIgnore`. Atomic — a failure leaves no row and no order entry (strictly better than today's best-effort pair of writes; `CollectionsController.create` already handles `false`). |
| `addAll(entries)` | One transaction, `insertOrIgnore` each, positions appended after current max in list order. Used by seeding/reconcile. |
| `update(entry)` | `UPDATE ... WHERE id = ?` over the row's fields (positions untouched); returns rows-affected > 0. An `UPDATE` cannot resurrect a deleted row — the guarantee the `_mutate` queue + containsKey guard provide today. |
| `remove(id)` | `DELETE WHERE id = ?`. Positions of survivors keep gaps; ordering unaffected. |
| `saveOrder(ids)` | One transaction batch-updating `sort_position` = index for each id. Name kept to minimize controller diff. |
| `getStoredOrder()` | **Deleted.** Order is a column now. |

Deleted with them: `_queue`/`_mutate`, `_appendToOrder`, `_mutateOrder`,
`_bestEffortOrder`, and the `collection_order` box concept.

### Controller / reconcile adjustments (only two)

1. **`CollectionsController.restore()`** — drop the `getStoredOrder()` fetch and
   the repair-write block. The repository now returns rows in display order, so:
   order signal = `[for (final e in list) e.id]`, `_confirmedOrder` = same,
   `_publish(map, order)` as before. `CollectionOrder.resolve` is **retained**
   for the in-memory `_publish` join (optimistic partial orders still occur
   there); it just stops being a storage-repair mechanism.
2. **`reconcileCollections()`** (`seed_collections.dart`) — same contract
   (curated seeds always present), simpler body: read existing ids via `getAll()`,
   `addAll(missing)`. No order resolution or write-back.

Everything else in the controllers (optimistic updates, revisions, rollbacks,
cover-fill logic) is untouched.

## Legacy import (import release only)

A new throwaway module, `lib/core/storage/legacy_hive_import.dart`, deleted in the
cleanup release. Algorithm, run from `bootstrap()` when the marker is absent:

1. Open the four existing Hive boxes directly (`app_settings`, `favorites`,
   `collections`, `collection_order`).
2. **Favorites:** iterate `box.values` (insertion order), decode with the existing
   tolerant `FavoriteWallpaper.decode` (skips corrupt rows), batch-insert in one
   transaction — `seq` autoincrement preserves order.
3. **Collections:** decode all rows (skip nulls), read the stored order list,
   run the existing `CollectionOrder.resolve(stored, entries)` — today's exact
   first-launch display order — and insert with `sort_position` = resolved index,
   in one transaction.
4. **Settings:** copy via the existing tolerant read patterns (bool/String/list
   type checks; the download pair only if both halves are present and non-empty)
   through `SettingsStore`'s setters, so normalization (blocked-tags sorting etc.)
   is identical. `collectionsSeeded` is not copied (see Decisions).
5. Set the marker (`settings_store` key, e.g. `legacy_import_v1_done`) **last**.

Properties:

- **Idempotent:** DB inserts use `insertOrIgnore` inside transactions; settings
  writes overwrite with the same values. A crash anywhere before the marker
  simply re-runs the import next launch and converges.
- **Fail-soft:** if import throws (e.g. a physically corrupt box file that
  `openBox` rejects), log it and continue startup with whatever is imported.
  The marker stays unset, so the next launch retries. Migration must never brick
  the app on the retry screen.
- **Rollback window: none (confirmed decision).** Immediately after a successful
  import (transactions committed, settings copied, marker set), the importer
  closes the Hive boxes and deletes their files from disk in the same bootstrap
  run. A downgrade after that point finds no Hive data — pre-upgrade data exists
  only in Drift/prefs. Deletion happens **only** on the success path: a failed
  import leaves the boxes untouched and retries next launch. The `hive_ce_flutter`
  dependency and importer code still ship in the import release (they must, to
  read the old boxes); the dependency is removed in the cleanup release.
- The existing `decode`/`encode`/JSON machinery on the models and
  `persisted_json.dart` stay alive for this release solely to serve the importer,
  then are deleted with it in the cleanup release.

## Bootstrap wiring

`lib/app/dependencies.dart`:

1. `Hive.initFlutter()` — import release only.
2. `SettingsStore` + `open()` (prefs).
3. `AppDatabase()` via `drift_flutter`:
   `driftDatabase(name: 'vanne', native: DriftNativeOptions(databaseDirectory: getApplicationSupportDirectory))`.
   Background isolate by default. Registered in `get_it` with `dispose: (db) => db.close()`.
4. Import-if-needed (above).
5. Construct repositories with the database; `reconcileCollections(...)`; rest unchanged.

## File-by-file changes

**New**

- `lib/core/storage/app_database.dart` (+ generated `app_database.g.dart`, committed —
  CI runs `flutter analyze/test --no-pub`, same precedent as `app_route.gr.dart`)
- `lib/core/storage/legacy_hive_import.dart` (deleted in cleanup release)
- `drift_schemas/drift_schema_v1.json`
- `test/support/fake_shared_preferences.dart` — in-memory
  `SharedPreferencesAsyncPlatform` fake for tests (see harness notes)
- New contract tests (below)

**Edited**

- `pubspec.yaml` — add `drift`, `drift_flutter`, `shared_preferences`;
  dev: `drift_dev` (`build_runner` already present). Remove `hive_ce_flutter`
  in cleanup release. No new transitive surprises expected: `sqflite` is already
  in the tree via `flutter_cache_manager`; Drift bundles its own `sqlite3` via
  native assets (size check in Phase 4).
- `lib/core/storage/settings_store.dart` — backend swap, same API.
- `lib/core/favorites/favorites_repository.dart` — Drift implementation.
- `lib/core/collections/collections_repository.dart` — Drift implementation.
- `lib/core/collections/seed_collections.dart` — simpler `reconcileCollections`.
- `lib/features/collections/application/collections_controller.dart` — `restore()` only.
- `lib/app/dependencies.dart` — wiring above.
- `lib/core/domain/favorite_wallpaper.dart`, `lib/core/collections/collection_entry.dart` —
  untouched in import release (importer uses existing JSON decode); `encode`/`decode`/`toJson`/`fromJson`
  removed in cleanup release once nothing reads JSON rows.
- `ARCHITECTURE.md` (Local persistence, bootstrap, testing strategy, security
  posture sections), `docs/testing.md`, `README.md` storage line.

**Deleted (cleanup release)**

- `hive_ce_flutter` dependency, `legacy_hive_import.dart`,
  `lib/core/storage/persisted_json.dart` (if unused by then), model JSON
  encode/decode methods, `collection_order` box handling.
- Box files are deleted by the importer on the success path (see Legacy import);
  files from devices that never ran the importer successfully may linger as
  orphans (a few KB, never read again after the cleanup release).

## Test plan

### Harness (`test/support/test_app.dart`) — the riskiest piece

- Replace `Hive.init` + box opens with: fake shared-preferences platform
  (one backing map that **survives `restart()`**, like the device keystore
  simulation for secure storage), and AppDatabase over
  `NativeDatabase(File('<tempdir>/vanne.sqlite'))` — foreground executor in the
  test isolate so `restart()` (close + reopen same file) still proves durability.
- `_stop()`: `db.close()` replaces the Hive-close polling loop.
- `persistTap`/`runAsync` wrappers: keep initially. **Spike first** (Phase 0): do
  foreground-executor writes complete under the fake-async zone with ordinary
  pumps? SQLite FFI calls are synchronous once scheduled, so they plausibly do;
  if proven, delete the `runAsync` workarounds; if not, keep them and document why.

### New / rewritten suites

- `test/contracts/favorites_repository_test.dart` (new, `NativeDatabase.memory()`):
  add, duplicate-add returns false, remove present/absent, insertion order,
  delete+re-add goes to the end.
- `test/contracts/collections_repository_test.dart` (new): add appends position,
  duplicate id ignored, `addAll` skips existing, `update` on missing id returns
  false and does not insert, remove leaves valid ordering, `saveOrder` persists
  exact order, reorder-after-delete.
- `test/contracts/legacy_import_test.dart` (new): seed temp Hive boxes with the
  existing corrupt-row fixtures (valid rows + `[]`, `{}`, numeric id, non-JSON…),
  run the importer, assert: healthy rows imported, corrupt skipped, collection
  order matches `CollectionOrder.resolve` output, settings copied incl. pair
  guard, marker set; run import twice → still exactly one copy of everything.
- `test/contracts/settings_persistence_test.dart` (rewrite): same behavioral
  assertions (defaults, blocked-tag normalization, persist-before-publish,
  download pair) against the fake prefs backing map; "restart" = new
  `SettingsStore` over the same map. Drop all Hive-box assertions.
- `test/contracts/corrupt_storage_recovery_test.dart` (rewrite → import contract):
  healthy+corrupt Hive rows import correctly; all-corrupt boxes → app starts
  empty and usable; decoder unit tests move/delete per cleanup phase.
- `test/contracts/persistence_recovery_test.dart` (807 lines, mostly controller
  rollback/race assertions): retarget seeding from Hive boxes to repositories/
  database; assertions unchanged. This is the suite that proves controller
  behavior did not regress — expect mechanical edits, not new logic.
- `test/contracts/download_destination_test.dart`, `test/journeys/settings_test.dart`,
  `test/journeys/search_test.dart`: replace direct `Hive.box`/`Hive.init`
  references with harness/prefs equivalents.
- Journeys (`test/journeys/*`): assertions unchanged; harness-only changes.
- `integration_test/*`: reuses `TestApp`, so it follows the harness change;
  update the "real Hive" doc comment. On-device it also exercises the real
  `sqlite3` native library and fake prefs platform.

### Verification gates

- `flutter analyze --no-pub` and full `flutter test --no-pub` green (CI parity).
- Generated code committed; no codegen needed at build time.
- Manual upgrade soak (Phase 4): install current release build → create data
  (favorites on/off, collection create/reorder/delete, cover fill after a grid
  visit, curated collections present, every settings toggle, blocked tags,
  custom download destination, API key + NSFW) → upgrade to import-release
  build → verify everything; add a favorite on the new build; downgrade to the
  old build → Hive data intact.
- Release build: confirm `sqlite3` native-assets bundling works on Android,
  record APK size delta and cold-start sanity.

## Phases

| Phase | Work | Exit criteria |
|---|---|---|
| 0. Spikes | `insertOrIgnore` return semantics; foreground executor under fake-async in widget tests; fake prefs platform wiring; `drift_flutter` background-isolate open + support-dir path. | Open questions answered in writing in this doc. |
| 1. Schema + repos | `app_database.dart` + converters + generated code committed; schema v1 dumped; Drift repositories behind existing APIs; new repository contract tests. Controllers untouched (adapt restore/reconcile per above). | Unit suites green; app runs on Drift with data seeded only via new paths (no import yet — dev builds only). |
| 2. Settings | `SettingsStore` on `SharedPreferencesWithCache`; allowlist from key constants; rewritten settings tests; harness fake prefs. | Settings journeys + rewritten contract suite green. |
| 3. Legacy import | Importer module; bootstrap wiring; `legacy_import_test`; harness migration; persistence-recovery/corrupt suites retargeted; docs. | Full suite green; manual upgrade soak passes. |
| 4. Release checks | Android release build, APK size, startup smoke; commit hygiene (conventional commits — changelog is release-please-generated, do not hand-edit). Manual upgrade soak is gating: no downgrade window exists. | Ship import release. |
| 5. Cleanup (next release) | Remove Hive dep + importer + JSON encode/decode + `persisted_json.dart` + dead settings keys; final docs pass. | `grep -r hive lib test` empty (except this plan's history). |

Suggested delivery: one branch, logical commits per phase (reviewable per commit),
released as a single import release; cleanup as a follow-up PR after that release
has soaked. No intermediate release between phases — Phase 1/2 states are
dev-only (no legacy import yet means existing user data would be invisible).

## Risks

- **Widget-test async model** (fake-async vs. Drift executor, fake prefs
  platform) — mitigated by Phase 0 spike before committing to harness design.
- **`sqlite3` native-assets build** on Android/CI — mitigated by Phase 4 release
  build check before shipping; fallback is manual `NativeDatabase` setup (no
  native-assets dependency) if bundling misbehaves.
- **Import edge cases** — mitigated by idempotent, fail-soft import + untouched
  Hive boxes for one release + manual upgrade soak.
- **Startup latency** — background-isolate spawn on first query during bootstrap
  restore; expected negligible, verified in Phase 4 smoke.
- **PR size** — mitigated by per-phase commits on one branch and preserving
  repository/controller APIs so most diffs are mechanical.

## Decisions (confirmed 2026-12-11)

1. **Scope: hybrid.** SharedPreferencesWithCache for settings, Drift for
   favorites+collections, secure storage for the API key.
2. **Modeling: scalar columns + JSON-text converters** for list fields (above).
3. **Executor: `drift_flutter`** (background isolate, application-support dir) in
   production; foreground `NativeDatabase` (file) in the widget harness,
   `NativeDatabase.memory()` in unit tests.
4. **Dead settings key: dropped.** `collectionsSeeded`/`markCollectionsSeeded`
   are deleted with the settings rewrite and not imported (no callers in `lib/`).
5. **Rollout: remove Hive data immediately.** Boxes are deleted right after a
   successful import, in the same release (see Legacy import). No downgrade
   window. The dependency/importer code is removed in the cleanup release.
   _Superseded during implementation:_ the cleanup was folded into the same
   change (importer, JSON codecs, and dependency deleted before any release
   shipped them), so there is no upgrade import at all — Hive-era installs
   start fresh on the new build.
6. **Watch streams: deferred.** Follow-up once Drift is the source of truth.

## Appendix: before/after analytics (measured 2026-12-11, mid-migration)

Method: temporary benchmark test drove the old Hive paths (replicated inline
from the previous repositories) against the new Drift repositories on
production-shaped data — 1,000 favorites + 100 collections (generous upper
bounds). Medians of 7 runs after 2 warmups, host VM, foreground
`NativeDatabase` unless noted; two consecutive runs agreed within a few
percent. Binary sizes from single-ABI arm64 release APKs built from HEAD
(before) and the migration tree (after) with identical flags. Benchmark
harness deleted after capture.

| Workload | Hive CE (before) | Drift (after) | Δ |
|---|---|---|---|
| Bulk import 1000 fav + 100 coll | 9.5–10.1 ms | 6.7–6.8 ms | −30% |
| Cold restore (open + load all) | 6.8–7.4 ms | 2.1–2.5 ms | −65% |
| Favorites getAll ~1000 (+decode/map) | 1.81 ms | 1.19 ms (fg) / 1.32 ms (bg isolate) | −34% |
| Collections getAll ~100 (+decode/map) | 0.70 ms | 0.35 ms | −50% |
| Favorite add (new) | 0.08 ms | 0.42 ms fg / 0.65 ms bg | 5–8× slower, sub-ms |
| Favorite add (duplicate) | 0.002 ms | 0.12 ms | slower, sub-ms |
| Favorite remove (+seed insert) | 0.10–0.11 ms | 0.71–0.75 ms | slower, sub-ms |
| Collection add (new) | 0.06 ms | 0.45–0.49 ms | slower, sub-ms |
| Collection cover update | 0.06 ms | 0.26–0.34 ms | slower, sub-ms |
| Collection reorder (100 rows) | 0.07 ms | 3.4–3.5 ms | **49× slower**, still ~3.4 ms once per drag |
| Settings sync reads ×10,000 | 0.57–0.86 ms | 0.39–0.42 ms (prefs cache; fake platform) | parity |
| Disk size, same dataset, post-close | 423 KiB | 264 KiB | −38% |

Binary size (arm64 release APK): 22,474,842 → 25,070,400 bytes (**+2,595,558,
+11.5%**). Composition (uncompressed): `libsqlite3.so` +1,731,512 (new),
`libapp.so` +524,288 (Drift runtime + generated mapping code),
`libdatastore_shared_counter.so` +7,784 (prefs DataStore backend). A universal
(multi-ABI) APK multiplies the sqlite library per ABI. Production isolates add
~0.2 ms/query over foreground (bg add 0.65 ms vs fg 0.42 ms); one-time isolate
spawn on first query was not isolated in this measurement.

Code size (hand-written `wc -l`, persistence ecosystem incl. models):
869 lines before → ≈900 steady-state after cleanup (−191 lines of JSON codecs,
−22 `persisted_json`, ~90 lines of queue/repair machinery; +~270 lines of
schema/mappers/converters) — roughly a wash, plus 2,397 lines of committed
generated Drift code. The removed lines are race/repair logic; the added lines
are declarative mapping. Test harness (`test_app.dart`): 555 → 558 lines, plus a
new 145-line fake shared-preferences platform; the Hive close-lock polling loop
and per-suite temp-Hive lifecycles are gone, replaced by a temp database file
and a backing map.

Reading: absolute latencies on tap paths are sub-millisecond either way and
invisible behind optimistic UI. The material deltas are cold restore and
getAll scaling (Drift does not load/decode whole boxes), disk size, and the
+11.5% APK cost. The reorder path is the one relative regression worth an
optional follow-up optimization (single CASE/batch update instead of 100
statements) if it ever profiles hot.

## Out of scope / follow-ups

- Drift `watch()` adoption in controllers; local favorites search/sort/filter;
  favorites pagination.
- Adopting `drift_dev make-migrations` tooling at the first schema v2.
- SQLCipher/encryption; backup/export of the single `.sqlite` file.
- Deleting orphaned `.hive` files from already-upgraded devices.
