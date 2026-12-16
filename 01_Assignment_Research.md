# Contacts Manager: Assignment Research

**Role:** Flutter Developer (Mobile), Intermediate. Take-home screening.
**Received:** 16 December 2026. **Window:** 4 days (about 20 Dec; confirm the exact time with the recruiter).
**Expected effort:** 10–14 focused hours. Do not over-engineer.
**Sources:** the 4-page assignment PDF, plus the two earlier discussion notes (engineering specification and "phone contacts / why a demo API").

---

## 1. What the company is really testing

This is not a CRUD app. It is an **offline-first architecture** test. The central rule:

> **Network → Local Database → UI.** Never Network → UI.

- The local DB is the single source of truth.
- The API only populates and refreshes the local DB.
- Every mutation writes locally first, then enters a persistent sync queue.
- A smaller, clean, correct, well-tested submission beats a large messy one.
- Partial submission is acceptable if incomplete work is documented in the README.
- You must be able to explain every line in a follow-up call. AI tools and packages are allowed.

### Rubric

| Area | Weight | What they look for |
|---|---|---|
| Architecture & layering | 20% | Clear separation, repository + DI, testable boundaries |
| Offline-first & sync | 20% | Local-as-truth, pending queue, backoff, conflict handling |
| Correctness & edge cases | 20% | Required features work; the §4 cases are handled |
| Testing | 15% | Meaningful unit + widget tests that actually pass |
| Code quality | 15% | Readable, consistent, no dead code, clean Git history |
| UI/UX & README | 10% | Usable, no overflows, a README they can follow |

---

## 2. Functional requirements (must-have)

### 2.1 Contacts list
- Infinite-scroll list from the API using `limit` / `skip`. Never load everything at once.
- Loading footer while the next page loads.
- Row: avatar, full name, email, phone. Handle null/empty/missing fields.
- Pull-to-refresh re-syncs page one.
- Four distinct states: initial loading, loaded, empty, error with retry.
- No duplicates across pages. A failed next-page request must not erase loaded contacts.

### 2.2 Search
- By name and email.
- Debounce about 300–400 ms. No request per keystroke.
- Offline: search runs against the local DB.
- Stale-response protection (`Pra` → `Prat` → `Prateek`: an old response must never replace newer results).
- Clearing search restores the normal list.

### 2.3 Detail, Create, Edit, Delete
- Detail screen shows all available API info, and omits missing fields gracefully.
- Form: name required, valid email, valid phone, with inline errors.
- Prevent empty submit, prevent double-tap duplicate Save, show saving state, don't lose input on failure.
- Works offline: save locally first, then queue the sync op.
- Delete: confirmation dialog, row disappears immediately (optimistic), local DB updated, deletion queued.

### 2.4 Offline-first & sync (the core challenge)
- UI always reads local storage.
- Offline mutations are written locally and queued with per-row status (synced / pending / failed).
- On reconnect the queue flushes automatically. Failures retry with **exponential backoff** and are surfaced if they keep failing.
- README must describe at least one conflict/ordering case (e.g. edit then delete while offline).

---

## 3. Technical requirements (from the PDF)

- Flutter stable, Dart null-safety. **Exact Flutter version in the README** (from `flutter --version`; never guess).
- Layers: presentation → domain (use cases/entities) → data (repositories + remote + local). No networking/DB in widgets.
- Repository interface + concrete implementation (swappable/mockable).
- DI (get_it or Riverpod). No global singletons reached from widgets.
- State management: Riverpod or Bloc/Cubit, with a 1–2 line justification.
- Real DB (drift, isar, sqflite, hive). Not shared_preferences.
- dio or http with timeouts, typed error handling, connectivity awareness.
- Immutable models with JSON (de)serialization.
- go_router (or equivalent).
- Clean Git history with meaningful commits.

### Testing (mandatory)
- Unit tests for repository and sync logic with a mocked data source (mocktail). Cover the offline path and at least one failure path.
- At least one widget test (list or form).
- One documented command runs all tests.
- State an approximate data/domain coverage. **Measure it. Don't invent a number.**

---

## 4. The seven edge cases they check

| # | Case | Expected behavior |
|---|---|---|
| 1 | First launch, no internet, empty cache | Offline empty state with Retry. No crash, no infinite spinner |
| 2 | Connection drops mid-pagination | Keep loaded contacts, show footer retry |
| 3 | Connection drops mid-sync | Mutation not lost; queue item stays pending/failed and is retried |
| 4 | Rapid search with slow earlier request | Older responses never overwrite newer results |
| 5 | Create offline, then edit/delete before sync | Queue coalescing; no ghost contact |
| 6 | Double-tap Save | One contact, one mutation |
| 7 | Long names, rotation, text scaling | No overflow or clipping |

---

## 5. Deliverables

1. Public Git repo with full source and meaningful commit history.
2. README with: setup/run commands and Flutter version; architecture (diagram is a plus); state-management and DB choices with reasoning; how the sync queue and the conflict case work; test command and approximate coverage; completed / skipped / known issues; assumptions.
3. Runnable build: debug APK, or a 60–90 second recording/GIF showing list, search, create/edit/delete, and offline→online sync.

### Bonus (only after must-haves are solid)
Persisted light/dark theme; GitHub Actions running `flutter analyze` + tests; cursor pagination or sort; golden/extra widget tests; empty/error illustrations.

---

## 6. DummyJSON API facts

Base URL: `https://dummyjson.com` (free, no key).

| Purpose | Endpoint |
|---|---|
| Paginated list | `GET /users?limit=20&skip=0` |
| Search | `GET /users/search?q=John` (also accepts `limit`/`skip`) |
| Single | `GET /users/{id}` |
| Create | `POST /users/add` |
| Update | `PUT /users/{id}` |
| Delete | `DELETE /users/{id}` |

List/search response envelope: `{ "users": [...], "total": N, "skip": N, "limit": N }`.

A user object contains (verify against the live response and tolerate missing keys): `id, firstName, lastName, maidenName, age, gender, email, phone, username, birthDate, image, bloodGroup, height, weight, eyeColor, hair{color,type}, address{address,city,state,stateCode,postalCode,country,coordinates}, university, company{name,department,title,address}, role`. The response also includes sensitive fields (`password`, `ssn`, `ein`, `bank`, `crypto`, `ip`, `macAddress`, `userAgent`). **Do not display or persist these**; keep them out of the detail UI and out of `additional_data`.

### Simulated mutations (the key trap)
- POST/PUT/DELETE return a *simulated* success and **do not persist server-side**.
- Simulated create returns a new id that does not really exist. Later `PUT/DELETE` on that id typically return **404**. Treat that as expected for locally-created contacts.
- Consequence: after a refresh, the server still has the **old** data. The app must not overwrite local edits or resurrect deleted contacts.
- "API acknowledged" ≠ "server permanently stored". The README must say this honestly.

---

## 7. Technology decisions

| Responsibility | Choice | Why |
|---|---|---|
| State + DI | Riverpod | DI, reactive streams, easy test overrides, no global singletons |
| Local DB | Drift (SQLite) | Transactions keep contact + queue writes atomic; structured queries; reactive streams (Hive can't do this cleanly) |
| Network | Dio | Timeouts, interceptors, `CancelToken` for stale-search cancellation |
| Connectivity | connectivity_plus | Reconnect trigger (interface-level only; verify by real request outcome) |
| Routing | go_router | Required by brief |
| Models | Immutable + Equatable (hand-written JSON) | Less codegen risk than freezed |
| Tests | flutter_test + mocktail + Drift in-memory DB | Real DB behavior without a device |

---

## 8. Database design

### `contacts`
`local_id` (PK, UUID/stable), `remote_id` (nullable), `first_name`, `last_name`, `email`, `phone`, `image`, `additional_data` (JSON text, safe fields only), `created_at`, `updated_at`, `is_deleted` (tombstone), `sync_status` (synced/pending/failed), `is_local` (created on device), `has_local_edits` (permanent flag, protects from stale remote overwrite), `list_visible` (true only if fetched through main-list pagination, so search-fetched rows don't create gaps in the main list).

### `sync_queue`
`id`, `contact_local_id`, `operation` (CREATE/UPDATE/DELETE), `payload` (JSON snapshot), `status` (PENDING/PROCESSING/FAILED), `retry_count`, `next_retry_at`, `created_at`, `last_error`.

### `sync_metadata`
`key`, `value`. Holds next skip, total, last refresh time, last successful sync, last attempt.

---

## 9. Sync design

### Write path (atomic)
One Drift transaction: write the contact change **and** the queue change. UI updates from the DB stream instantly.

### Coalescing rules

| Pending state | New action | Result |
|---|---|---|
| none | Create | one CREATE |
| CREATE | Edit | merge into the CREATE payload |
| CREATE | Delete | delete local row, cancel CREATE (nothing sent) |
| UPDATE | Edit | merge into one UPDATE |
| UPDATE | Delete | drop UPDATE, queue DELETE, set tombstone |
| (synced) | Delete | tombstone + DELETE |

If a queue item is currently PROCESSING when a new mutation arrives, don't mutate it; append a follow-up op (and re-coalesce after it finishes).

### Reconciliation on refresh
- Row has `has_local_edits`, a pending/processing/failed op, or `is_deleted` → **don't overwrite** user-editable fields.
- Tombstones are permanent: refresh never resurrects deleted rows.
- Local-only contacts are never removed by refresh.
- Otherwise upsert remote values.

### Backoff
Delay = `min(2^retry_count seconds, 5 min)` (2, 4, 8, 16, 32 …), optionally with small jitter. Persist `retry_count` and `next_retry_at`. After N failures (e.g. 5), mark FAILED and surface in UI with manual Retry (which resets the counter). Don't retry while offline. On app start, reset stale PROCESSING → PENDING. One worker at a time (mutex/flag). Triggers: connectivity change, app resume, app start, manual retry, and a single timer set to the earliest `next_retry_at` (no tight polling loop).

### Error classification
Network/timeout/5xx → retry with backoff. 404 on DELETE → success (idempotent). 404 on UPDATE/DELETE for a locally-created contact's simulated id → acknowledged (expected demo behavior). Other 4xx → mark FAILED, don't loop.

---

## 10. Search design
Debounce ~350 ms → bump a monotonically increasing `queryGeneration` → cancel in-flight Dio request via `CancelToken` → query local DB immediately (LIKE on first/last name and email) → if online, call remote search, upsert results with `list_visible=false` (for new rows), and drop the response if its generation is no longer current. UI list = DB stream filtered by the query. Clearing restores the normal list.

---

## 11. Test plan (prove the architecture, not the count)

Repository fetch persists to DB · local stream drives UI · offline read from cache · offline create is atomic (contact + queue) · offline update visible immediately · offline delete hides + queues · sync success clears queue · sync failure persists retry metadata · backoff grows correctly · create→edit→delete leaves empty queue · coalescing for each rule · stale search response ignored · refresh doesn't overwrite local edits or resurrect deletions · local-only contacts survive refresh · pagination dedup + failed page keeps data · PROCESSING recovery · widget test for list states · form validation tests · double-tap Save test.

Command: `flutter test --coverage`. Measure data/domain coverage with `lcov` and report the real number.

---

## 12. Phone contacts: decision
Reading the device address book (`flutter_contacts`) is technically possible but **out of scope**. The assignment is an API-backed manager; phone contacts add permissions and privacy concerns and a second source of truth without demonstrating sync. Skip it, and list it under "skipped / future work" in the README.

## 13. Why a demo API at all
It stands in for a real backend so you can show: pagination, search with stale-response handling, detail fetch, and mutation handling against a server that **doesn't remember changes**, which forces a correct local-first design.

---

## 14. Risks and warnings
- Fake sync: a green build isn't proof. Verify behavior with tests and a manual airplane-mode run.
- connectivity_plus reports interfaces, not real internet reachability. Rely on request outcomes.
- Don't claim iOS testing, passing tests, or coverage numbers you didn't actually run/measure.
- Don't pile on bonus features before the must-haves are solid.

## 15. Schedule (≈10–12 h)
1–2 h foundation (schema, API client, providers) · 3–4 h list/pagination/search/detail · 5–6 h CRUD + validation · 7–8 h queue, coalescing, backoff, reconciliation · 9–10 h tests + edge cases · 11–12 h README, APK/recording, commits.

## 16. Final submission checklist
- [ ] Paginated list works · [ ] Search online/offline · [ ] Detail · [ ] Create/edit/delete · [ ] Validation · [ ] No overflow
- [ ] DB is source of truth · [ ] Offline mutations persist · [ ] Queue survives restart · [ ] Auto sync on reconnect · [ ] Exponential retry · [ ] Coalescing · [ ] Refresh preserves local changes
- [ ] Repo tests pass · [ ] Sync tests (offline + failure) · [ ] Widget test · [ ] `flutter analyze` clean · [ ] README accurate · [ ] Public repo with meaningful commits · [ ] APK or 60–90 s demo
