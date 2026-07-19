"""Storage protocol the UI depends on, so backends are swappable/testable."""

from __future__ import annotations

from typing import Protocol

from docket.models import Task
from docket.views import View


class TaskStore(Protocol):
    def get(self, task_id: str) -> Task: ...

    def save(self, task: Task) -> None: ...

    def delete(self, task_id: str) -> None: ...

    def list_view(self, view: View, today: str) -> list[Task]: ...
