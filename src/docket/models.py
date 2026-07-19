"""Task model and status transitions.

The document shape stored in Couchbase is locked (see ``Task.to_doc``):
dormant fields (``project``/``area``/``tags``) are written from day one so
projects, tags, and areas can ship later without a schema migration.
"""

from __future__ import annotations

import uuid
from dataclasses import dataclass, field
from datetime import UTC, datetime
from enum import StrEnum
from typing import Any


class Status(StrEnum):
    INBOX = "inbox"
    ACTIVE = "active"
    LOGBOOK = "logbook"


def utc_now_iso() -> str:
    """Current UTC time as an ISO-8601 string, e.g. ``2026-07-19T08:30:00.123Z``."""
    return datetime.now(UTC).isoformat(timespec="milliseconds").replace("+00:00", "Z")


@dataclass(slots=True)
class Task:
    id: str
    title: str
    description: str | None = None
    project: str | None = None  # dormant until projects ship
    area: str | None = None  # dormant until areas ship
    tags: list[str] = field(default_factory=list)  # dormant until tags ship
    status: Status = Status.INBOX
    scheduled: str | None = None  # YYYY-MM-DD
    due: str | None = None  # YYYY-MM-DD
    completed: str | None = None  # ISO-8601 UTC
    created_at: str = ""
    updated_at: str = ""

    @classmethod
    def new(cls, title: str) -> Task:
        now = utc_now_iso()
        return cls(id=f"task::{uuid.uuid4()}", title=title, created_at=now, updated_at=now)

    @classmethod
    def from_doc(cls, doc: dict[str, Any]) -> Task:
        return cls(
            id=doc["id"],
            title=doc["title"],
            description=doc.get("description"),
            project=doc.get("project"),
            area=doc.get("area"),
            tags=list(doc.get("tags") or []),
            status=Status(doc["status"]),
            scheduled=doc.get("scheduled"),
            due=doc.get("due"),
            completed=doc.get("completed"),
            created_at=doc["createdAt"],
            updated_at=doc["updatedAt"],
        )

    def to_doc(self) -> dict[str, Any]:
        return {
            "id": self.id,
            "title": self.title,
            "description": self.description,
            "project": self.project,
            "area": self.area,
            "tags": self.tags,
            "status": self.status.value,
            "scheduled": self.scheduled,
            "due": self.due,
            "completed": self.completed,
            "createdAt": self.created_at,
            "updatedAt": self.updated_at,
        }

    def is_overdue(self, today: str) -> bool:
        """Overdue regardless of view: has a due date strictly before today."""
        return self.due is not None and self.due < today

    def touch(self) -> None:
        self.updated_at = utc_now_iso()

    def set_scheduled(self, scheduled: str | None) -> None:
        """Set the scheduled date. Setting a date moves an inbox task to active."""
        self.scheduled = scheduled
        if scheduled is not None and self.status is Status.INBOX:
            self.status = Status.ACTIVE
        self.touch()

    def toggle_completed(self) -> None:
        """Complete (-> logbook) or un-complete (logbook -> active)."""
        if self.status is Status.LOGBOOK:
            self.completed = None
            self.status = Status.ACTIVE
        else:
            self.completed = utc_now_iso()
            self.status = Status.LOGBOOK
        self.touch()

    def apply_edit(
        self,
        *,
        title: str,
        description: str | None,
        scheduled: str | None,
        due: str | None,
    ) -> None:
        """Apply the fields editable in the task modal."""
        self.title = title
        self.description = description
        self.due = due
        self.set_scheduled(scheduled)
