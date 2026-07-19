"""Task list widget and its rows."""

from __future__ import annotations

from textual.app import ComposeResult
from textual.binding import Binding
from textual.containers import Horizontal, Vertical
from textual.widgets import ListItem, ListView, Static

from docket.models import Task


class TaskRow(ListItem):
    """A single task: title, dim project subtext slot, optional overdue badge."""

    def __init__(self, task: Task, today: str) -> None:
        super().__init__()
        self.task_data = task
        self._today = today

    def compose(self) -> ComposeResult:
        with Horizontal():
            with Vertical(classes="task-main"):
                yield Static(self.task_data.title, classes="task-title", markup=False)
                yield Static(self.task_data.project or "", classes="task-project", markup=False)
            if self.task_data.is_overdue(self._today):
                yield Static(f"due {self.task_data.due}", classes="task-overdue", markup=False)


class TaskList(ListView):
    BINDINGS = [
        Binding("j", "cursor_down", "Down", show=False),
        Binding("k", "cursor_up", "Up", show=False),
    ]

    @property
    def selected_task(self) -> Task | None:
        item = self.highlighted_child
        return item.task_data if isinstance(item, TaskRow) else None
