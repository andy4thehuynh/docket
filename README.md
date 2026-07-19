# Docket

A Things 3-inspired terminal task manager, built with [Textual] and backed by
Couchbase Server. Single pane, five views, keyboard-first.

[Textual]: https://textual.textualize.io/

## Setup

Requires Python 3.12+ and [uv](https://docs.astral.sh/uv/). A Couchbase Server
(7.1+) must already be running with bucket `docket`, scope `data`, and
collections `tasks`, `projects`, and `areas` (only `tasks` is used in the MVP).

```sh
uv sync
```

### Connection

Docket reads its connection from environment variables — credentials are never
hardcoded:

| Variable      | Meaning                     | Default    |
| ------------- | --------------------------- | ---------- |
| `CB_CONNSTR`  | Couchbase connection string | (required) |
| `CB_USERNAME` | Couchbase user              | (required) |
| `CB_PASSWORD` | Couchbase password          | (required) |
| `CB_BUCKET`   | Bucket name                 | `docket`   |

Running against a server reached over Tailscale (e.g. Docker on a Mac mini):

```sh
export CB_CONNSTR=couchbase://mac-mini.tailnet-name.ts.net
export CB_USERNAME=docket
export CB_PASSWORD=...
uv run docket
```

On startup Docket verifies the connection (with a readable error if the server
or Tailscale is down) and creates the GSI indexes it needs if they are missing.

## Views

| Key | View     | Contents                                |
| --- | -------- | --------------------------------------- |
| 1   | Inbox    | Unprocessed tasks                       |
| 2   | Today    | Active tasks scheduled today or earlier |
| 3   | Upcoming | Active tasks scheduled after today      |
| 4   | Anytime  | Active tasks with no scheduled date     |
| 5   | Logbook  | Completed tasks, most recent first      |

A task leaves the Inbox the moment a scheduled date is set. Tasks with a due
date in the past show a red overdue badge in every view.

## Keymap

| Key                | Action                                     |
| ------------------ | ------------------------------------------ |
| `1`–`5`            | Switch view                                |
| `n`                | New task (created in Inbox)                |
| `enter`            | Open task detail (esc cancel, ctrl+s save) |
| `space`            | Toggle complete                            |
| `j` / `k` / arrows | Navigate                                   |
| `d`                | Set scheduled date (empty input clears)    |
| `x` / `del`        | Delete task (with confirm)                 |
| `?`                | Help overlay                               |
| `q`                | Quit                                       |

## Development

```
src/docket/
├── config.py      env-based settings
├── models.py      Task model + status transitions
├── views.py       the five views
├── db/            Couchbase: connection, GSI bootstrap, repository
├── ui/            Textual app, screens, widgets, docket.tcss theme
└── main.py        entry point
```

The UI depends only on the `TaskStore` protocol, so tests drive the full TUI
against an in-memory store:

```sh
uv run pytest
```

Documents in `docket.data.tasks` always carry the dormant `project`, `area`,
and `tags` fields so projects → tags → areas can ship later without a schema
migration.
