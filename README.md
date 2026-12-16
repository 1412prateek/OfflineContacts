# OfflineContacts — Offline-First Contacts Manager

An offline-first Flutter Contacts Manager built with Clean Architecture, Drift (SQLite) as the single source of truth, Riverpod for dependency injection and reactive state, and a persistent transactional sync queue with coalescing and exponential backoff.

**Core principle:** `Network -> Local Database -> UI`. Never `Network -> UI`.

---

## Features Completed

- **Paginated Contacts List (`limit=20`):** Infinite scroll with single-flight guard, duplicate-free `remote_id` upsert, pull-to-refresh reconciliation, and footer loading/retry/end-of-list states.
- **Four Distinct Screen States:** Initial loading, loaded, empty, error-with-retry, plus a distinct **offline-empty** state with Retry on first launch without connectivity.
- **Online + Offline Search:** 350 ms debounced search with `CancelToken` cancellation, monotonically increasing `queryGeneration` stale-response protection, and local SQLite `LIKE` search (with `%`/`_` escaping) that works offline.
- **Contact Detail:** Displays all safe API fields (`email`, `phone`, `username`, `address`, `company`, `university`, `role`, `maidenName`, `age`, `birthDate`, `gender`, `bloodGroup`, `height`, `weight`, `eyeColor`, `hair`), omits missing fields gracefully, and pops back if deleted.
- **Create / Edit / Delete (Offline-Capable):** Trimmed input with inline validation, double-tap safe controller (`_inFlight` guard), optimistic local persistence, and delete confirmation dialog.
- **Persistent Sync Engine:** Atomic contact + `sync_queue` Drift transactions, queue coalescing, exponential backoff (`2, 4, 8, 16, 32...` s up to 5 min, max 5 attempts), stale `PROCESSING` recovery on startup, auto-drain on reconnect/resume, and a dedicated **Sync Status** screen with per-item and bulk manual retry.
- **Material 3 Light & Dark Theme:** Follows system theme with semantic status badges (`Pending`, `Failed`, `Synced`) and an offline connectivity banner.

## Features Skipped / Future Work

- **Device Phone-Book Import (`flutter_contacts`):** Intentionally out of scope to keep the local SQLite database as the single source of truth without device permission complexity.
- **Manual Theme Toggle / Sort Options:** Uses system light/dark theme; default ordering places locally-created contacts newest-first followed by `remote_id` ascending.

---

## Environment & Setup

- **Flutter:** `3.52.0-0.1.pre • channel master` (revision `239660391c`)
- **Dart:** `3.14.0 (build 3.14.0-134.0.dev)` on `windows_x64`

### Install & Run

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run
```

### Build Debug APK

```bash
flutter build apk --debug
```

---

## Architecture

Feature-based Clean Architecture (`Presentation -> Domain -> Data`):

```
UI (Screens / Widgets)
  │  watches Riverpod streams / invokes controllers
  ▼
Domain (Entities, Use Cases, ContactsRepository interface)
  │
  ▼
Data (ContactsRepositoryImpl)
  ├──► ContactsLocalDataSource ──► Drift SQLite (contacts, sync_queue, sync_metadata)
  ├──► ContactsRemoteDataSource ──► Dio (https://dummyjson.com)
  └──► SyncEngine / SyncWorker / QueueCoalescer / RetryPolicy
```

### Why Riverpod?
Compile-safe dependency injection without global singletons, reactive `StreamProvider` binding to Drift queries, and trivial test overrides in widget/unit tests.

### Why Drift (SQLite)?
SQLite transactions guarantee that every contact mutation and its corresponding `sync_queue` update commit atomically. Drift also provides reactive `watch()` streams and structured indexes for queue/retry queries.

---

## API & Simulated-Mutation Limitation

- **Base URL:** `https://dummyjson.com` (`/users`, `/users/search`, `/users/{id}`, `/users/add`).
- **Sensitive Fields Excluded:** `password`, `ssn`, `ein`, `bank`, `crypto`, `ip`, `macAddress`, and `userAgent` are stripped in `ContactDto` and never stored or displayed.
- **DummyJSON Simulated Mutations:** `POST`, `PUT`, and `DELETE` on DummyJSON return simulated responses and **do not persist server-side**. An API success means *"acknowledged by the demo API"*, not *"permanently stored on the backend"*. Locally created contacts receive a simulated `remote_id` that does not exist on the server, so subsequent `PUT`/`DELETE` requests for `is_local` contacts typically return `404`—handled as expected acknowledged success by `SyncWorker`.

---

## Local Database Schema (Drift)

- **`contacts`**: `local_id` (UUID v4 PK), `remote_id` (unique nullable int), `first_name`, `last_name`, `email`, `phone`, `image`, `additional_data` (safe JSON extras), `created_at`, `updated_at`, `is_deleted` (permanent tombstone), `sync_status` (`synced`/`pending`/`failed`), `is_local`, `has_local_edits` (permanent protection flag), `list_visible`.
- **`sync_queue`**: `id` (autoinc PK), `contact_local_id`, `operation` (`CREATE`/`UPDATE`/`DELETE`), `payload` (JSON snapshot), `status` (`PENDING`/`PROCESSING`/`FAILED`), `retry_count`, `next_retry_at`, `created_at`, `last_error`.
- **`sync_metadata`**: `key` (PK), `value` (`next_skip`, `total`, `last_refresh_at`, `last_sync_success_at`, `last_sync_attempt_at`).

---

## Sync Queue, Coalescing & Reconciliation

### Retry & Exponential Backoff
- `RetryPolicy` computes `min(2^retry_count seconds, 5 minutes)` (`2s, 4s, 8s, 16s, 32s...`).
- Retry state (`retry_count`, `next_retry_at`, `last_error`) is persisted in SQLite.
- After `5` consecutive failures, the queue item is marked `FAILED` and surfaced in the Sync Status screen with manual **Retry** / **Retry all**.
- On app start, any stale `PROCESSING` items are reset to `PENDING`.

### Queue Coalescing Rules

| Existing Pending Op | New Action | Result |
|---|---|---|
| None | Create | Insert `CREATE` |
| `CREATE` | Edit | Update `CREATE` payload in place |
| `CREATE` | Delete | Cancel `CREATE` and hard-delete local contact (0 API calls) |
| `UPDATE` | Edit | Merge into existing `UPDATE` payload |
| `UPDATE` | Delete | Remove `UPDATE`, queue `DELETE`, set tombstone |
| None (synced) | Edit | Insert `UPDATE`, set `has_local_edits = true` |
| None (synced) | Delete | Insert `DELETE`, set `is_deleted = true` |
| `DELETE` | Edit | Ignored |
| `PROCESSING` | Edit / Delete | Do not mutate in-flight op; append follow-up op and re-coalesce after completion |

### Conflict & Reconciliation Examples

1. **Offline Create -> Edit -> Delete:** Creating a contact offline inserts the row and a `CREATE` op. Editing it updates the `CREATE` payload. Deleting it before sync cancels the `CREATE` op and hard-deletes the local row—leaving an empty queue, zero API calls, and no ghost contact.
2. **Refresh Reconciliation After Local Edit:** Editing a contact's phone number offline sets `has_local_edits = true`. Even after sync is acknowledged by DummyJSON, pulling to refresh fetches the server's unchanged old phone number; `upsertRemoteUsers` sees `has_local_edits == true` and preserves the local user-editable fields. Deleted contacts (`is_deleted == true`) are never resurrected on refresh.

---

## Testing & Coverage

Run all unit and widget tests with coverage:

```bash
flutter test --coverage
```

Measured line coverage from `coverage/lcov.info` (44 passing tests):
- **Data + Domain + Sync (`lib/features/contacts/data`, `lib/features/contacts/domain`, `lib/core/sync`):** **69.7%** (`546 / 783` lines)
- **Overall (`lib/`):** **52.2%** (`1447 / 2772` lines)

---

## Known Issues & Assumptions

- `connectivity_plus` reports network interface state rather than guaranteed internet reachability; actual request outcomes determine sync success or retry.
- Default page size is `20`.
- `ContactsHomeScreen` uses `Image.network` with an initials fallback on error; avatars are not cached offline as image files.
