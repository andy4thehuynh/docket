# Docket

A Things 3-inspired task manager with two clients sharing one data contract:

- **Terminal app** — Python + [Textual], talking directly to Couchbase Server.
- **Apple apps** — one SwiftUI multiplatform codebase for macOS, iPadOS, and
  iOS, offline-first on embedded Couchbase Lite, syncing through Sync Gateway.

Both speak the same document shape in the same keyspace
(`docket.data.tasks`), so a task created in the terminal shows up on the
phone and vice versa.

```
TUI (Python SDK) ──────────────► Couchbase Server (docket bucket)
                                     ▲          │ import
Apple apps (Couchbase Lite) ◄──wss──►│Sync Gateway
                                     └──────────┘
```

[Textual]: https://textual.textualize.io/

## Repo layout

| Path | What |
| --- | --- |
| `src/docket/` | Terminal app (Python/Textual) |
| `apple/` | SwiftUI multiplatform app (`Docket.xcodeproj`) |
| `docs/` | Setup and architecture guides (start here for the Apple side) |

## Setup order

1. **Couchbase Server** (Docker on the Mac mini) with bucket `docket`,
   scope `data`, collections `tasks`/`projects`/`areas` — prerequisite for
   everything.
2. **Terminal app** — see below; talks straight to Server.
3. **Sync Gateway** — [docs/sync-gateway-setup.md](docs/sync-gateway-setup.md);
   prerequisite for the Apple apps to sync (they run offline without it).
4. **Apple apps** — [docs/getting-started-apple.md](docs/getting-started-apple.md).

## docs/

| Guide | Covers |
| --- | --- |
| [sync-gateway-setup.md](docs/sync-gateway-setup.md) | Standing up Sync Gateway on the Mac mini, collections mapping, users/channels, Tailscale + wss |
| [getting-started-apple.md](docs/getting-started-apple.md) | Building/running on iPhone, iPad, Mac; first sync; offline testing |
| [couchbase-lite-notes.md](docs/couchbase-lite-notes.md) | How Couchbase Lite, live queries, and the replicator work here; Blob/attachment plan |
| [licensing.md](docs/licensing.md) | Couchbase EE free-dev boundary and the CE fallback path |
| [app-store-distribution.md](docs/app-store-distribution.md) | What public distribution would actually take |

---

## Terminal app (Python + Textual)

Requires Python 3.12+ and [uv](https://docs.astral.sh/uv/).

```sh
uv sync
export CB_CONNSTR=couchbase://mac-mini.tailnet-name.ts.net
export CB_USERNAME=docket
export CB_PASSWORD=...
uv run docket
```

Configuration is env-vars only (`CB_BUCKET` optional, defaults to `docket`);
credentials are never hardcoded. On startup it verifies the connection and
creates any missing GSI indexes. Tests: `uv run pytest`.

### Terminal keymap

| Key | Action |
| --- | --- |
| `1`–`5` | Switch view (Inbox / Today / Upcoming / Anytime / Logbook) |
| `n` | New task (created in Inbox) |
| `enter` | Open task detail (esc cancel, ctrl+s save) |
| `space` | Toggle complete |
| `j` / `k` / arrows | Navigate |
| `d` | Set scheduled date (empty input clears) |
| `x` / `del` | Delete task (with confirm) |
| `?` | Help overlay |
| `q` | Quit |

---

## Apple apps (SwiftUI multiplatform)

macOS 14+ / iPadOS 17+ / iOS 17+, one target, built from
`apple/Docket.xcodeproj`. Couchbase Lite **Enterprise** 4.0.1 via SPM
(`couchbase-lite-swift-ee` — coordinates and licensing notes in `docs/`).
Offline-first: fully usable with no configuration; enter your Sync Gateway
URL + credentials in the in-app Settings to sync (password lives in the
Keychain).

### Keyboard shortcuts (macOS, and iPad hardware keyboards)

Deliberately on **Control** — not Command — to match the terminal app's
muscle memory:

| Chord | Action |
| --- | --- |
| `⌃1` | Inbox |
| `⌃2` | Today |
| `⌃3` | Upcoming |
| `⌃4` | Anytime |
| `⌃5` | Logbook |
| `⌃N` | New task |

No substitutions were needed — none of these collide with reserved macOS
system shortcuts in a default configuration. Two honest caveats:

- If you've assigned **Mission Control desktop-switching** shortcuts
  (System Settings → Keyboard → Shortcuts → Mission Control), macOS claims
  `⌃1`…`⌃9` first. Disable those or switch views with the segmented control.
- Inside a focused text field, `⌃N` is also the classic emacs-style
  "next line" binding; the menu shortcut wins, so pressing it while editing
  opens a new task rather than moving the cursor. Deliberate, occasionally
  surprising.

Views, task semantics, the inbox rule (scheduling moves a task out of Inbox),
and the overdue badge behave identically to the terminal app. Touch platforms
use standard gestures plus the **+** button: tap a row to edit, tap the
circle to complete, swipe left to delete.

## The five views (both apps)

| View | Contents |
| --- | --- |
| Inbox | Unprocessed tasks |
| Today | Active tasks scheduled today or earlier |
| Upcoming | Active tasks scheduled after today |
| Anytime | Active tasks with no scheduled date |
| Logbook | Completed tasks, most recent first |

A task leaves the Inbox the moment a scheduled date is set. Tasks with a due
date in the past show a red overdue badge in every view. Documents always
carry the dormant `project`/`area`/`tags`/`attachments` fields so
projects → tags → attachments → areas can ship later with no migration.
