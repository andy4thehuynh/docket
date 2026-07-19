"""Couchbase-backed task storage (keyspace docket.data.tasks)."""

from __future__ import annotations

from couchbase.cluster import Cluster
from couchbase.n1ql import QueryScanConsistency
from couchbase.options import QueryOptions

from docket.config import Settings
from docket.models import Task
from docket.views import View

# ISO date strings compare lexically, so <=/> against $today are correct.
# `IS (NOT) VALUED` covers both null and missing, though we always write null.
_WHERE: dict[View, str] = {
    View.INBOX: "t.`status` = 'inbox' ORDER BY t.`createdAt`",
    View.TODAY: (
        "t.`status` = 'active' AND t.`scheduled` IS VALUED AND t.`scheduled` <= $today "
        "ORDER BY t.`scheduled`, t.`createdAt`"
    ),
    View.UPCOMING: (
        "t.`status` = 'active' AND t.`scheduled` IS VALUED AND t.`scheduled` > $today "
        "ORDER BY t.`scheduled`, t.`createdAt`"
    ),
    View.ANYTIME: (
        "t.`status` = 'active' AND t.`scheduled` IS NOT VALUED ORDER BY t.`createdAt`"
    ),
    View.LOGBOOK: "t.`status` = 'logbook' ORDER BY t.`completed` DESC",
}


class CouchbaseTaskRepository:
    def __init__(self, cluster: Cluster, settings: Settings) -> None:
        self._cluster = cluster
        self._settings = settings
        self._collection = (
            cluster.bucket(settings.bucket)
            .scope(settings.scope)
            .collection(settings.collection)
        )

    def get(self, task_id: str) -> Task:
        return Task.from_doc(self._collection.get(task_id).content_as[dict])

    def save(self, task: Task) -> None:
        self._collection.upsert(task.id, task.to_doc())

    def delete(self, task_id: str) -> None:
        self._collection.remove(task_id)

    def list_view(self, view: View, today: str) -> list[Task]:
        result = self._cluster.query(
            f"SELECT RAW t FROM {self._settings.keyspace} AS t WHERE {_WHERE[view]}",
            QueryOptions(
                named_parameters={"today": today},
                # read-your-own-writes so a mutation shows up on the next refresh
                scan_consistency=QueryScanConsistency.REQUEST_PLUS,
            ),
        )
        return [Task.from_doc(row) for row in result]
