# Getting started — building Docket for iPhone, iPad, and Mac

Prerequisites: a Mac with Xcode 16 or newer, and (for syncing) the Sync
Gateway from `sync-gateway-setup.md` running on the Mac mini. Syncing is
optional at first — the app is offline-first and fully usable with no
connection settings at all.

## 1. Open the project

```sh
open apple/Docket.xcodeproj
```

On first open, Xcode resolves the Swift Package dependency —
**CouchbaseLiteSwift (Enterprise)** from
`https://github.com/couchbase/couchbase-lite-swift-ee.git`, pinned to
**4.0.1** (see `docs/couchbase-lite-notes.md` for the exact coordinates and
`docs/licensing.md` for what "Enterprise" implies). This needs network access
and can take a minute; watch the package progress in the Xcode toolbar.

## 2. Signing

Xcode → select the **Docket** target → *Signing & Capabilities*:

1. Check **Automatically manage signing**.
2. Pick your **Team** (a free personal team works for your own devices).
3. If Xcode complains the bundle identifier is taken, change
   `com.andyhuynh.Docket` to something of yours — one place, both platforms
   inherit it.

*Why:* even debug builds on a real iPhone must be signed. The free personal
team signs for 7 days at a time; a paid account ($99/yr) removes that limit —
see `app-store-distribution.md` before considering public distribution.

## 3. Run it

Pick a destination from the scheme menu next to the Run button:

- **My Mac** — native macOS app (menu bar carries the Ctrl shortcuts).
- **Any iPhone/iPad simulator** — quickest first run; note simulators can
  reach your tailnet only if the Mac itself is on Tailscale (traffic exits
  through the host).
- **Your physical iPhone/iPad** — enable Developer Mode on the device
  (Settings → Privacy & Security → Developer Mode) the first time, and
  install Tailscale on the device for syncing later.

Press ⌘R. First launch shows an empty Inbox: the local database was created
on-device; nothing has been configured to sync yet. Add a task or two — note
they work with the network fully off. That's the offline-first baseline.

## 4. Enter Sync Gateway settings

In the app: the **gear** icon → Settings.

- **URL**: `wss://mac-mini.<tailnet>.ts.net:4984/docket`
- **Username / Password**: the Sync Gateway app user you created (`andy` in
  the setup guide) — *not* your Couchbase Server admin login.

Tap **Save & Reconnect**. The URL and username persist in app preferences;
the password goes to the Keychain. The status indicator in the toolbar walks
`Connecting → Synced`.

## 5. Verify the first sync

1. Create a task on the phone; within a moment it should exist in the bucket —
   visible in the TUI's Inbox, or in the Server console at
   `http://mac-mini:8091` → Buckets → docket → Documents (`data.tasks`).
2. Create a task in the TUI; it should appear in the app's Inbox without
   touching anything (live queries re-fire when replicated docs arrive).
3. Complete a task on one side, watch its status flip on the other.

If nothing moves, `docker logs -f sync-gateway` is the best truth source —
auth failures and import activity are all there. Also see the
troubleshooting table in `sync-gateway-setup.md`.

## 6. Test offline, then reconnect

1. On the phone: enable Airplane Mode (or on the Mac mini,
   `docker stop sync-gateway`).
2. Keep using the app — add, complete, edit. Everything works; the indicator
   shows **Offline**. Writes land in the local Couchbase Lite database.
3. Restore the network (`docker start sync-gateway`). The replicator retries
   on its own; within moments the indicator returns to **Synced** and both
   sides converge. No user action required — that's the point of the
   replicator being continuous.

Conflicts (the same task edited on two offline devices) resolve automatically
with Couchbase Lite's default last-write-wins policy — acceptable for a
single-person task manager; see `couchbase-lite-notes.md`.

## 7. Where things live / resetting

Delete the app (simulator or device) to nuke its local database and start
clean — local data lives inside the app container (exact paths in
`couchbase-lite-notes.md`). Server-side data is untouched by app reinstalls;
a fresh install with the same settings pulls everything back down. That
round-trip — delete app, reinstall, watch your tasks return — is a
satisfying way to prove the architecture works.
