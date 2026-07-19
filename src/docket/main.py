"""Entry point: load config, connect, ensure indexes, launch the TUI."""

from __future__ import annotations

import sys

from docket.config import ConfigError, load_settings
from docket.db.connection import DbError, connect
from docket.db.indexes import ensure_indexes
from docket.db.repository import CouchbaseTaskRepository


def run() -> None:
    try:
        settings = load_settings()
    except ConfigError as exc:
        print(f"docket: {exc}", file=sys.stderr)
        raise SystemExit(1) from None

    try:
        cluster = connect(settings)
        ensure_indexes(cluster, settings)
        store = CouchbaseTaskRepository(cluster, settings)
    except DbError as exc:
        print(f"docket: {exc}", file=sys.stderr)
        raise SystemExit(1) from None

    from docket.ui.app import DocketApp

    DocketApp(store).run()


if __name__ == "__main__":
    run()
