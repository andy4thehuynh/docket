"""In-memory TaskStore for UI tests — mirrors the Couchbase view queries."""

from __future__ import annotations

from docket.models import Status, Task
from docket.views import View


class FakeStore:
    def __init__(self, tasks: list[Task] | None = None) -> None:
        self.tasks: dict[str, Task] = {t.id: t for t in tasks or []}

    def get(self, task_id: str) -> Task:
        return self.tasks[task_id]

    def save(self, task: Task) -> None:
        self.tasks[task.id] = task

    def delete(self, task_id: str) -> None:
        del self.tasks[task_id]

    def list_view(self, view: View, today: str) -> list[Task]:
        tasks = list(self.tasks.values())
        match view:
            case View.INBOX:
                rows = [t for t in tasks if t.status is Status.INBOX]
                rows.sort(key=lambda t: t.created_at)
            case View.TODAY:
                rows = [
                    t for t in tasks
                    if t.status is Status.ACTIVE and t.scheduled is not None and t.scheduled <= today
                ]
                rows.sort(key=lambda t: (t.scheduled or "", t.created_at))
            case View.UPCOMING:
                rows = [
                    t for t in tasks
                    if t.status is Status.ACTIVE and t.scheduled is not None and t.scheduled > today
                ]
                rows.sort(key=lambda t: (t.scheduled or "", t.created_at))
            case View.ANYTIME:
                rows = [t for t in tasks if t.status is Status.ACTIVE and t.scheduled is None]
                rows.sort(key=lambda t: t.created_at)
            case View.LOGBOOK:
                rows = [t for t in tasks if t.status is Status.LOGBOOK]
                rows.sort(key=lambda t: t.completed or "", reverse=True)
        return rows
