# Build Prompt: Offline-First Contacts Manager (Flutter)

> Paste or attach this entire file. It is self-contained. Follow it strictly.

Act as a senior Flutter architect and engineer. Build a production-quality **offline-first Contacts Manager** for an intermediate Flutter Developer take-home assignment. **Engineering correctness (architecture, data consistency, offline behavior, sync, tests) matters far more than visual polish or feature count.** A smaller, correct, well-tested app beats a large messy one. Do not over-engineer. Do not generate a superficial CRUD app or a fake sync.

**Core principle:** `Network → Local Database → UI`. Never `Network → UI`. The UI observes the local DB only. Every mutation writes locally first and enters a persistent sync queue.

---

## 0. Ground rules
- Never invent versions. Run `flutter --version` and `dart --version` and use the real output in the README.
- Never claim tests pass, coverage numbers, or platform testing (e.g. iOS) unless you actually ran/measured it.
- No silent error swallowing. No dead code. No giant files. No DB/Dio/connectivity code in widgets.
- Do not bypass repository interfaces. Meaningful names; comment non-obvious logic (reconciliation, coalescing, backoff).
- Commit in small logical steps with meaningful messages (e.g. `feat(db): add drift schema`), not one "final" commit.
- Mark a feature complete only after it is implemented **and** verified.

## 1. Stack (fixed)
Flutter stable, Dart null-safety · **flutter_riverpod** (state + DI) · **drift** + `sqlite3_flutter_libs` (+ `drift_dev`, `build_runner`) · **dio** · **connectivity_plus** · **go_router** · **equatable** · **uuid** · **path_provider**, **path** · `flutter_test` + **mocktail** (dev). Drift in-memory DB (`NativeDatabase.memory()`) for DB/repository/sync tests. Optional: `cached_network_image` for avatars (or `Image.network` with errorBuilder).
Hand-written immutable models + Equatable (no freezed).
Riverpod choice (README, 1–2 lines): compile-safe DI, reactive DB streams, trivial test overrides, no global singletons.
Drift choice (README): SQLite transactions keep contact + queue writes atomic; reactive queries; structured schema for queue/retry data.

## 2. Architecture (feature-based Clean Architecture)
Presentation → Domain → Data. Domain depends on nothing. Presentation depends only on domain (via providers).

```
lib/
├── main.dart
├── app/ (app.dart, router.dart, providers.dart)
├── core/
│   ├── constants/ (api_constants.dart, app_constants.dart)
│   ├── errors/ (failures.dart, app_exception mapping)
│   ├── network/ (dio_client.dart, connectivity_service.dart)
│   ├── database/ (app_database.dart, tables/ contacts, sync_queue, sync_metadata)
│   ├── sync/ (sync_engine.dart, sync_worker.dart, retry_policy.dart, queue_coalescer.dart)
│   ├── theme/
│   └── utils/ (debouncer, validators, clock abstraction)
└── features/contacts/
    ├── data/ (datasources/{contacts_remote_datasource, contacts_local_datasource}.dart, models/ (DTOs + mappers), repositories/contacts_repository_impl.dart)
    ├── domain/ (entities/, repositories/contacts_repository.dart (interface), usecases/)
    └── presentation/ (providers/, controllers/, screens/, widgets/)
test/ (core/sync, core/database, features/contacts/{data,domain,presentation}, helpers/)
```

- Domain entities are immutable + Equatable. API DTOs are separate from entities and from Drift rows; mappers convert between them.
- Inject an abstract `Clock` (`DateTime now()`) so backoff/time logic is testable.
- Convert Dio exceptions into typed `Failure`s (`NetworkFailure`, `TimeoutFailure`, `ServerFailure(statusCode)`, `NotFoundFailure`, `ParseFailure`, `UnknownFailure`) inside the remote data source. **Widgets never see Dio types.**
- Use cases (small, one each): `WatchContacts`, `WatchContact`, `LoadNextPage`, `RefreshContacts`, `SearchContacts`, `CreateContact`, `UpdateContact`, `DeleteContact`, `RetrySync`, `WatchSyncSummary`.

## 3. API (https://dummyjson.com)
| Purpose | Endpoint |
|---|---|
| List | `GET /users?limit=20&skip=0` |
| Search | `GET /users/search?q={query}&limit=&skip=` |
| Detail | `GET /users/{id}` |
| Create | `POST /users/add` (JSON body) |
| Update | `PUT /users/{id}` |
| Delete | `DELETE /users/{id}` |

- Envelope for list/search: `{users:[...], total, skip, limit}`.
- Configurable page size (default 20). Track `skip`; stop when `skip + users.length >= total` or users is empty.
- Dio: base URL, connect/receive/send timeouts (~10–15 s), JSON headers. Support `CancelToken` on search.
- Parse defensively: every field nullable/defaulted; missing `firstName`/`lastName`/`email`/`phone`/`image` must never crash. Skip malformed items with a logged warning rather than failing the page.
- **Never persist or display sensitive fields** returned by the API (`password`, `ssn`, `ein`, `bank`, `crypto`, `ip`, `macAddress`, `userAgent`). Store only safe extras in `additional_data` JSON (age, gender, birthDate, username, maidenName, bloodGroup, height, weight, eyeColor, hair, address, university, company, role).
- **DummyJSON mutations are simulated and do NOT persist.** An API success means "acknowledged by the demo API", never "permanently stored". Simulated-created ids don't exist server-side, so later PUT/DELETE on them usually returns 404.

## 4. Database (Drift)
### `contacts`
| Column | Notes |
|---|---|
| `local_id` TEXT PK | UUID v4, stable forever, used for all UI keys/routes |
| `remote_id` INT nullable, unique when not null | DummyJSON id; null for local-only until/unless acknowledged |
| `first_name`, `last_name`, `email`, `phone`, `image` | nullable text (empty-safe) |
| `additional_data` TEXT | JSON of safe extras |
| `created_at`, `updated_at` | DateTime |
| `is_deleted` BOOL | tombstone; **permanent** |
| `sync_status` TEXT | `synced` / `pending` / `failed` |
| `is_local` BOOL | created on device |
| `has_local_edits` BOOL | permanent flag; protects from stale remote overwrite |
| `list_visible` BOOL | true only if fetched via main-list pagination (so search-fetched rows don't create gaps in the main list) |

### `sync_queue`
`id` INT autoinc, `contact_local_id`, `operation` (CREATE/UPDATE/DELETE), `payload` JSON snapshot, `status` (PENDING/PROCESSING/FAILED), `retry_count`, `next_retry_at` nullable, `created_at`, `last_error` nullable.

### `sync_metadata`
`key` PK, `value`. Keys e.g. `next_skip`, `total`, `last_refresh_at`, `last_sync_success_at`, `last_sync_attempt_at`.

Add indexes on `contacts(remote_id)`, `contacts(is_deleted, list_visible)`, `sync_queue(status, next_retry_at)`.

### Rules
- Any contact mutation + its queue change happen in **one Drift transaction**.
- The UI list is a Drift `watch()` stream: `is_deleted = 0`, `list_visible = 1 OR is_local = 1`, ordered: local-created newest first, then by `remote_id` ascending.
- Search results (stream) query all non-deleted rows with case-insensitive LIKE on first name, last name, `first || ' ' || last`, and email. Escape `%`/`_` in user input.
- Watch a sync summary stream (counts of pending/failed) for the UI.

## 5. Contacts list behavior
- Initial load: show cached rows immediately if any; if DB empty and online, fetch page one; if empty and offline → **offline empty state with Retry** (no infinite spinner).
- Fetch page → upsert in a transaction → update `next_skip`/`total` → UI updates from the stream. Dedup by `remote_id` (upsert, never blind insert).
- Load next page when scroll is near the bottom (e.g. within 200 px). Guard against concurrent page loads (a single in-flight flag).
- Footer states: loading spinner · error with "Retry" (existing contacts remain visible) · hidden when end reached (optionally "No more contacts").
- Pull-to-refresh: fetch page one (skip=0) and reconcile; don't wipe loaded pages; don't lose local changes.
- Four screen states: **initial loading, loaded, empty, error+retry** (plus a distinct "offline + empty" variant of error/empty). Paging errors never replace the list with an error screen when data exists.
- Row shows: avatar (fallback to initials when image is null/fails), full name (fallback "Unnamed contact"), email, phone (omit or show "No phone" gracefully), plus a small sync badge for pending/failed rows. Long text: `maxLines` + ellipsis, flexible layouts, no fixed heights that break with text scale.

## 6. Search
- Search field in the app bar/top of list; clear button restores the normal list.
- Debounce **350 ms**.
- On each *stable* query: increment `queryGeneration`; cancel the previous request via `CancelToken`; immediately show local DB results (works offline).
- If online, call `/users/search?q=`; on response, **ignore it if its generation ≠ current**; otherwise upsert results (new rows with `list_visible=false`; existing rows follow reconciliation rules) so the DB stream reflects them.
- Remote search failure/offline → keep local results, show a subtle "showing local results" hint; no crash.
- Empty query → no remote call; restore the normal list.
- Search state includes: idle, searching (subtle indicator), results, no-results.

## 7. Detail screen
Shows everything available: avatar, full name, email, phone, age, gender, birth date, username, address, company (name/title/department), university, blood group, height/weight, eye/hair, role. Omit absent fields; no "null" strings. Show sync status chip. Actions: Edit, Delete (confirm). Reads from `watchContact(localId)`; if the contact disappears (deleted), pop back gracefully. Scrollable; handles long text and large fonts.

## 8. Create / Edit form
- Fields: first name (required), last name, email, phone. Trim input.
- Validators (pure functions in `core/utils/validators.dart`, unit-tested):
  - Name: required (non-empty after trim).
  - Email: required; valid format regex. Must handle unusual but valid chars.
  - Phone: required; reject obviously invalid input: must contain 7–15 digits; allow `+`, spaces, `-`, `(`, `)`, `.`; reject letters and strings with too few/many digits.
- Inline error messages via `Form` + `autovalidateMode: onUserInteraction`.
- Prevent empty submit; disable the Save button and show a progress indicator while saving; **guard against double-tap with an in-flight flag in the controller** (not only UI disabling), so two taps yield exactly one contact and one queue op.
- Preserve input on failure (do not clear/pop); show an error snackbar.
- Work fully offline: local save + queue op in one transaction, then pop. Edit pre-fills existing values.
- Edit of a contact whose op is currently PROCESSING must not corrupt the in-flight item (see §10).

## 9. Delete
Confirmation dialog → local tombstone + queue (per coalescing) in one transaction → row disappears immediately from list (stream), detail screen pops. Show an optional Undo snackbar **only if** it's cheap and correct; otherwise skip it. Don't wait for the API.

## 10. Sync engine
### Statuses
Contact: `synced | pending | failed`. Queue: `PENDING | PROCESSING | FAILED`. Completed ops are deleted from the queue (or removed on success).

### Triggers
App start (after recovery), connectivity restored, app resumed, manual retry, and a single timer scheduled at the earliest `next_retry_at`. No tight polling loop. connectivity_plus only reports interface state: treat real request outcome as truth, and never retry while it reports offline.

### Worker
- Single-flight: a mutex/flag so only one drain runs at a time.
- Fetch eligible ops: `status = PENDING` and (`next_retry_at` null or ≤ now), ordered by `created_at`/`id`. Process **in order, per contact** (a contact's ops never run out of order).
- Mark PROCESSING (persist) → call remote → on success: remove op, update contact `sync_status` (`synced` if no further ops remain for it), set `last_sync_success_at`.
- **On app start, reset any stale PROCESSING ops to PENDING.**
- Operation specifics:
  - CREATE: `POST /users/add` with payload. On success store the returned simulated id as `remote_id` for reference but keep `is_local = true`; the contact stays visible and is not overwritten/removed by refresh.
  - UPDATE: `PUT /users/{remote_id}` for real remote contacts. For `is_local` contacts (simulated id) a 404 is **expected** → treat as acknowledged success.
  - DELETE: `DELETE /users/{remote_id}`. 404 → treat as success (idempotent). For local-only contacts with no remote id there is nothing to delete remotely.
- Error classification: network/timeout/5xx → retry with backoff; 404 per above → success; other 4xx → mark FAILED immediately with `last_error`, no loop.
- Never lose a mutation on failure: the op stays in the queue with persisted `retry_count`, `next_retry_at`, `last_error`; the contact shows pending/failed.

### Backoff (`RetryPolicy`, pure + unit-tested)
`delay = min(2^retry_count seconds, maxDelay)` → 2, 4, 8, 16, 32, … s, `maxDelay = 5 min`, optional small jitter (injectable random, off in tests). After `maxAttempts = 5` consecutive failures: set op FAILED, contact `failed`, surface in UI. Manual **Retry** resets `retry_count` and `next_retry_at`, sets PENDING, and triggers a drain. Backoff state survives restart.

### Coalescing (`QueueCoalescer`, transactional, unit-tested)
| Existing pending op for contact | New action | Result |
|---|---|---|
| none | Create | one CREATE |
| CREATE | Edit | update the CREATE payload (still one CREATE) |
| CREATE | Delete | hard-delete the local contact + cancel the CREATE (**no API calls, no ghost contact**) |
| UPDATE | Edit | merge into one UPDATE (latest values) |
| UPDATE | Delete | remove the UPDATE, queue DELETE, tombstone |
| none (synced) | Edit | one UPDATE, set `has_local_edits` |
| none (synced) | Delete | DELETE + tombstone |
| DELETE | any edit | ignore (contact is deleted) |
| op is PROCESSING | new action | don't mutate it; append a new op after it and re-coalesce once it finishes |

### Refresh reconciliation (`upsertRemote`, transactional, unit-tested)
For each remote record matched by `remote_id`:
- Row doesn't exist → insert (`list_visible = true` when from list pagination; false when from search).
- Row is `is_deleted` → **skip** (never resurrect).
- Row has `has_local_edits`, or any queued op (pending/processing/failed) → **keep local user-editable fields**; may update non-user metadata only.
- Otherwise → overwrite with remote values.
- Rows not in the remote response are **never deleted** (local-only contacts persist). Tombstones are never purged.
- When a search result matches an existing row with `list_visible = true`, keep it true; never downgrade.

## 11. UI/UX
Material 3, clean and professional; light + dark via `ColorScheme.fromSeed` (follows system; persisted toggle is optional bonus). No heavy animations.
Screens: **Contacts home** (search, list, FAB add, sync indicator in app bar, connectivity/offline banner) · **Contact detail** · **Create/Edit form** · **Sync status** (list of pending/failed ops with per-item error, "Retry" and "Retry all").
Visible sync indicators: per-row badge (pending = clock, failed = warning/red, synced = none or subtle check), app-bar summary ("3 pending · 1 failed"), offline banner when no connectivity.
Routing (go_router): `/` home, `/contact/:id`, `/contact/new`, `/contact/:id/edit`, `/sync`. Route params use `local_id`.
Accessibility & layout: semantics labels on avatar/buttons, tap targets ≥ 48 dp, readable contrast, `SafeArea`, scrollable forms (keyboard doesn't overflow), works in portrait/landscape, small screens (~320 dp wide), text scale up to 2.0, very long names and unusual characters (emoji, RTL, diacritics), no `RenderFlex overflow`.
Use SnackBars for transient errors; clear empty/error widgets with an icon + message + Retry button.

## 12. Edge cases that MUST be handled and tested
1. First launch offline with empty DB → offline empty state with Retry; no crash/spinner.
2. Connection drops during pagination → loaded rows stay; footer retry.
3. Connection drops during sync → op stays PENDING/FAILED with retry metadata; nothing lost.
4. Rapid search with out-of-order responses → stale ignored.
5. Offline create → edit → delete → queue empty, contact gone, no API call.
6. Double-tap Save → exactly one contact and one op.
7. Very long names / unusual characters, rotation, small screens, large text scale → no overflow.
8. App restart with pending queue and stale PROCESSING items → recovered and drained.
9. Refresh after local edit → local edit preserved. Refresh after local delete → not resurrected. Refresh with local-only contacts → retained.
10. Pagination returns overlapping/duplicate records → no duplicate rows.

## 13. Testing (mandatory; meaningful; all must pass)
One documented command: `flutter test --coverage` (plus a documented lcov command to compute data/domain coverage). Use mocktail for remote/connectivity mocks and Drift in-memory DB for persistence. Tests required:

**Database/Repository**: fetch page persists to DB · list stream emits from DB · offline read from cache · offline create writes contact + queue atomically (simulate failure → neither persists) · offline update visible immediately · offline delete hides + queues · pagination dedup · failed next page keeps data · first-launch offline returns empty + offline failure.
**Sync**: success clears op and sets `synced` · failure persists `retry_count`/`next_retry_at`/`last_error` and keeps mutation · backoff sequence 2/4/8/16/32 and cap · after max attempts → FAILED surfaced · manual retry resets · no processing while offline · stale PROCESSING recovery · single-flight (no concurrent duplicate processing) · 404 handling rules · ordered processing per contact.
**Coalescing**: every row of the §10 table, notably create→edit→delete (no ghost, no API call).
**Reconciliation**: no overwrite of locally-edited rows · tombstones not resurrected · local-only retained.
**Search**: debounce (use `fakeAsync`) · stale-response ignored via generation id · offline local search · LIKE-escape.
**Validation**: name/email/phone valid and invalid cases.
**Form**: double-tap Save results in one create call.
**Widget tests** (≥ 2): contacts list renders loading / loaded / empty / error states and shows a pending badge; create form shows inline validation errors and disables Save while submitting. Add a long-name / text-scale 2.0 widget test asserting no overflow exceptions.

Never write tests just to inflate numbers. Measure real coverage for `lib/features/contacts/data` and `domain` (+ `core/sync`) and report the measured value only.

## 14. README.md (must be accurate to the actual implementation)
Overview · features completed · features skipped/incomplete · **exact Flutter + Dart version** (from real commands) · install/run commands (`flutter pub get`, `dart run build_runner build --delete-conflicting-outputs`, `flutter run`, build APK) · architecture explanation + diagram (Mermaid or ASCII) · why Riverpod · why Drift · API information · local DB schema · sync queue implementation · retry/exponential backoff · coalescing table · **conflict example** (offline create → edit → delete: local contact removed, pending CREATE cancelled, no remote calls) · **refresh reconciliation example** (edit phone offline, sync acknowledged, refresh returns old phone, local value preserved) · **DummyJSON simulated-mutation limitation stated honestly** · offline behavior · test command · measured coverage · known issues · assumptions (e.g. phone-book import intentionally skipped; sensitive API fields not stored; connectivity_plus limitations; ordering policy; page size 20).

## 15. Workflow (follow in order)
1. Inspect the workspace and report what exists. Run `flutter --version`; record it.
2. Produce a concise architecture + implementation plan.
3. Scaffold project, add dependencies, set up folders, analysis options, Android `INTERNET` permission.
4. **Phase A: Foundation:** Drift schema + migrations, `AppDatabase`, clock, failures, Dio client, connectivity service, providers. *Tests: schema/DAO basics.*
5. **Phase B: Data layer:** DTOs/mappers, remote datasource, local datasource, repository implementation incl. reconciliation, pagination, search + generation guard. *Tests: repository, reconciliation, search.*
6. **Phase C: Sync engine:** queue, coalescer, retry policy, worker, triggers, recovery. *Tests: all sync + coalescing + backoff tests (before building any UI).*
7. **Phase D: Domain + Presentation:** use cases, controllers/providers, list, search, detail, form, delete, sync status, banners. *Widget tests.*
8. **Phase E: Hardening:** verify all §12 edge cases (rotation, text scale, small screens, long names), manual airplane-mode test of offline create/edit/delete → reconnect → sync.
9. **Phase F: Delivery:** README, coverage measurement, `flutter build apk --debug` (and/or release), final review against the checklist.

After **each phase**: run `flutter analyze` (must be clean) and the relevant tests; fix failures; commit; only then proceed. Preserve working code when adding features.

## 16. Optional bonus (only if everything above is verified)
Persisted light/dark theme · GitHub Actions workflow running `flutter analyze` + `flutter test` · sort options · golden test.

## 17. Definition of done
- [ ] Paginated list works, no duplicates, footer loading/retry, pull-to-refresh
- [ ] Search: debounced, online + offline, stale-safe, clear restores list
- [ ] Detail shows all safe available fields
- [ ] Create/edit/delete with validation, double-tap safe, optimistic, offline-capable
- [ ] DB is the only UI data source; mutation + queue in one transaction
- [ ] Queue persists across restart; stale PROCESSING recovered
- [ ] Auto-sync on reconnect; exponential backoff with persisted state; failures surfaced; manual retry
- [ ] Coalescing correct; refresh never overwrites local edits, resurrects deletions, or removes local-only contacts
- [ ] All tests pass with one command; coverage measured and reported honestly
- [ ] `flutter analyze` clean; no overflows at 2.0 text scale / landscape / small screens
- [ ] README accurate (incl. Flutter version, simulated-mutation limitation, conflict example)
- [ ] Debug APK builds; meaningful commit history

Start now: inspect the workspace, then output the architecture and implementation plan, then begin Phase A.
