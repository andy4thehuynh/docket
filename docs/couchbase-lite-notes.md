# Couchbase Lite notes — how the mobile data layer actually works

This is the mental model for the app's data layer: what Couchbase Lite is,
how this app uses it, what replication does, and how Blobs will carry file
attachments post-MVP.

## The package we ship

| | |
| --- | --- |
| SPM repository | `https://github.com/couchbase/couchbase-lite-swift-ee.git` |
| Pinned version | **4.0.1** (exact) |
| Product | `CouchbaseLiteSwift` |
| Edition | Enterprise (see `licensing.md` for why and for the CE fallback) |

The Community package is the `couchbase/couchbase-lite-ios` repository with
the **same product name**, which is why the code stays edition-agnostic — the
`import CouchbaseLiteSwift` line and every API this app uses are identical in
CE. Swapping editions is a one-line change in the project's package list.

## Embedded database, not a client

Couchbase Lite is a full database engine *inside the app process* — closer in
spirit to SQLite than to a network client. Opening `Database(name: "docket")`
creates the files on first use. Reads and writes are local, synchronous,
millisecond-fast, and work with the radio off. Nothing in the CRUD path knows
the network exists. **Offline-first here means the network is an enhancement,
not a dependency**: replication is a separate background process that
reconciles the local database with Sync Gateway whenever it can.

Where the files live (`docket.cblite2` directory):

- **macOS** (sandboxed):
  `~/Library/Containers/com.andyhuynh.Docket/Data/Library/Application Support/CouchbaseLite/`
- **iOS / iPadOS**: inside the app container at
  `.../Library/Application Support/CouchbaseLite/` (browse via Xcode → Devices
  & Simulators → download container; simulators live under
  `~/Library/Developer/CoreSimulator`).

Deleting the app deletes the local database; replication repopulates it.

## Scopes, collections, and our schema discipline

A Couchbase Lite database contains **scopes** which contain **collections** —
deliberately the same names as server-side, so the local layout
(`data.tasks`, `data.projects`, `data.areas`) mirrors the server keyspace
`docket.data.*` one-to-one and the replicator maps them straight across.

The collection is the type discriminator (no `type` field), and task
documents always carry the dormant fields (`project`, `area`, `tags`,
`attachments`) as null/empty. Both rules exist so the post-MVP order —
projects → tags → attachments → areas — needs **no migration**: new features
light up fields and collections that already exist everywhere, instead of
rewriting documents in flight.

`CouchbaseTaskStore` (an actor — all database work off the main thread) owns
the collections and exposes typed operations; nothing else in the app imports
CouchbaseLiteSwift except the replication manager.

## Queries and live queries

Queries are SQL++ (the same query language the server uses), e.g. Today:

```sql
SELECT * FROM data.tasks
WHERE status = 'active' AND scheduled IS VALUED AND scheduled <= $today
ORDER BY scheduled, createdAt
```

Because day fields are ISO `YYYY-MM-DD` strings, lexical comparison *is*
date comparison — one shared trick across the TUI and this app. Value indexes
on `(status, scheduled)`, `(status, completed)`, `(status, createdAt)` keep
the five views index-backed.

The UI never re-runs queries manually: each view is a **live query**
(`addChangeListener`), which re-fires with fresh results whenever matching
documents change — including documents that just arrived over replication.
The store bridges that listener into an `AsyncStream<[TaskItem]>`; the view
model `for await`s it. That's the entire reactive pipeline; there is no
cache-invalidation code to get wrong.

## The Replicator

`SyncManager` configures one replicator:

- **Endpoint**: `URLEndpoint` at `wss://…:4984/docket` — the WebSocket face
  of Sync Gateway. (The app has no Couchbase Server code path at all.)
- **Collections**: `tasks`, `projects`, `areas`, mapped by name.
- **Mode**: `continuous` + `pushAndPull`. Continuous means it stays alive,
  streams changes both ways as they happen, backs off while offline, and
  reconnects on its own — the "sync resumes when the Mac mini is reachable"
  behavior comes from here, not from app code.
- **Auth**: `BasicAuthenticator` with the Sync Gateway app user (password
  from the Keychain).

Replication is **checkpointed**: both sides remember the last sequence
exchanged, so a reconnect resumes where it left off rather than rescanning.
Conflicts resolve with the default **last-write-wins** policy (most recent
revision by generation/digest wins); with one human editing their own tasks,
that's the right amount of machinery. A custom `ConflictResolver` is the
extension point if that ever changes.

Status flows through a change listener into a tiny state machine
(`connecting / online / offline / error`) that the toolbar indicator renders.
Errors are turned into readable sentences — auth failures and unreachable
hosts are the two you'll actually see.

## Blobs — how file attachments will work (post-MVP, not built)

Couchbase Lite stores binary data as **Blobs**: a blob is content-addressed
(SHA digest), stored *outside* the document in the database's attachment
storage, while the document holds a small metadata stub (`digest`, `length`,
`content_type`). Setting one is a one-liner on a document:

```swift
let blob = Blob(contentType: "image/jpeg", data: jpegData)
doc.setBlob(blob, forKey: "attachment-0")
```

Key properties that shape the design:

- **Deduplication**: the same bytes attached twice store once (digest-keyed).
- **Replication**: blobs ride through Sync Gateway with their document —
  the revision isn't complete until the blob transfers, and Sync Gateway
  stores them in the bucket alongside the docs. Large files therefore make
  revisions heavy; a size cap in the UI will be sensible.
- **Laziness**: blob *content* is loaded on access, not when the document is
  read — task lists stay fast even with attachments present.

The planned mapping, reserved today: the document's `attachments` array (part
of the locked contract, currently always `[]`) will hold ordered attachment
metadata (filename, content type, and the blob's dictionary key), while the
blobs themselves live on the document under keys like `attachment-<n>`. The
edit sheet already has a sectioned Form so an Attachments section drops in
without reworking it, and `TaskEdit` isolates what the sheet can change.
Nothing about this requires a schema change on any other client — the TUI
simply keeps ignoring the field until it learns to render it.

## Concurrency model recap

- `CouchbaseTaskStore` is an **actor**: every CBL call happens off the main
  actor; Couchbase Lite objects are thread-safe but confining them to the
  actor makes the reasoning trivial.
- `AppModel` and `SyncManager` are `@MainActor` — all published UI state
  mutates on the main thread.
- Database opening happens in a detached task at launch so a slow first-run
  (or a migration in some future version) never blocks the first frame.
