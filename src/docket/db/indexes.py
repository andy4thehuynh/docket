"""GSI index bootstrap: create the indexes the view queries need, if missing."""

from __future__ import annotations

from couchbase.cluster import Cluster
from couchbase.exceptions import QueryIndexAlreadyExistsException

from docket.config import Settings

# (name, indexed keys) — one index per view family:
#   status+scheduled  -> Today / Upcoming / Anytime
#   status+createdAt  -> Inbox ordering
#   status+completed  -> Logbook (most recent first)
INDEX_DDL: tuple[tuple[str, str], ...] = (
    ("idx_tasks_status_scheduled", "(`status`, `scheduled`)"),
    ("idx_tasks_status_created", "(`status`, `createdAt`)"),
    ("idx_tasks_status_completed", "(`status`, `completed` DESC)"),
)


def ensure_indexes(cluster: Cluster, settings: Settings) -> None:
    for name, keys in INDEX_DDL:
        try:
            cluster.query(
                f"CREATE INDEX `{name}` IF NOT EXISTS ON {settings.keyspace}{keys}"
            ).execute()
        except QueryIndexAlreadyExistsException:
            pass  # belt and braces for servers that ignore IF NOT EXISTS
