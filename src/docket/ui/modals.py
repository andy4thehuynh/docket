"""Modal screens: task detail, schedule prompt, delete confirm, help overlay."""

from __future__ import annotations

import re
from dataclasses import dataclass

from textual.app import ComposeResult
from textual.binding import Binding
from textual.containers import Vertical
from textual.screen import ModalScreen
from textual.widgets import Input, Label, Static, TextArea

from docket.models import Task

_DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")


def _parse_date(raw: str) -> str | None:
    """Normalize a date field: '' -> None; invalid -> ValueError."""
    value = raw.strip()
    if not value:
        return None
    if not _DATE_RE.match(value):
        raise ValueError(f"'{value}' is not a YYYY-MM-DD date")
    from datetime import date

    date.fromisoformat(value)  # rejects e.g. month 13
    return value


@dataclass(slots=True)
class TaskEdit:
    """Fields collected by the task modal."""

    title: str
    description: str | None
    scheduled: str | None
    due: str | None


class TaskModal(ModalScreen[TaskEdit | None]):
    """Detail panel for a task (or a new one). esc = cancel, ctrl+s = save.

    Inline-expand editing is post-MVP: keep all edit-field logic behind
    ``TaskEdit`` so a future inline editor can reuse it.
    """

    BINDINGS = [
        Binding("escape", "cancel", "Cancel", priority=True),
        Binding("ctrl+s", "save", "Save", priority=True),
    ]

    def __init__(self, task: Task | None) -> None:
        super().__init__()
        self._editing = task

    def compose(self) -> ComposeResult:
        task = self._editing
        with Vertical(id="modal-body"):
            yield Static("Edit task" if task else "New task", classes="modal-title")
            yield Label("Title", classes="field-label")
            yield Input(task.title if task else "", id="f-title")
            yield Label("Description", classes="field-label")
            yield TextArea(
                (task.description if task else None) or "", id="f-description"
            )
            yield Label("Project", classes="field-label")
            yield Input(placeholder="projects coming soon", disabled=True, id="f-project")
            yield Label("Scheduled", classes="field-label")
            yield Input(
                (task.scheduled if task else None) or "",
                placeholder="YYYY-MM-DD",
                id="f-scheduled",
            )
            yield Label("Due", classes="field-label")
            yield Input(
                (task.due if task else None) or "",
                placeholder="YYYY-MM-DD",
                id="f-due",
            )
            yield Static("esc cancel · ctrl+s save", classes="modal-hint")

    def on_mount(self) -> None:
        self.query_one("#f-title", Input).focus()

    def action_cancel(self) -> None:
        self.dismiss(None)

    def action_save(self) -> None:
        title = self.query_one("#f-title", Input).value.strip()
        if not title:
            self.notify("Title is required", severity="error")
            return
        try:
            scheduled = _parse_date(self.query_one("#f-scheduled", Input).value)
            due = _parse_date(self.query_one("#f-due", Input).value)
        except ValueError as exc:
            self.notify(str(exc), severity="error")
            return
        description = self.query_one("#f-description", TextArea).text.strip() or None
        self.dismiss(TaskEdit(title=title, description=description, scheduled=scheduled, due=due))


@dataclass(slots=True)
class ScheduleResult:
    """Result of the schedule prompt; ``date`` of None clears the schedule."""

    date: str | None


class SchedulePrompt(ModalScreen[ScheduleResult | None]):
    """Quick 'd' prompt to set the scheduled date. Empty input clears it."""

    BINDINGS = [
        Binding("escape", "cancel", "Cancel", priority=True),
        Binding("enter", "submit", "Set", priority=True),
    ]

    def __init__(self, initial: str) -> None:
        super().__init__()
        self._initial = initial

    def compose(self) -> ComposeResult:
        with Vertical(id="modal-body", classes="modal-small"):
            yield Static("Schedule", classes="modal-title")
            yield Input(self._initial, placeholder="YYYY-MM-DD", id="f-date")
            yield Static("enter set · empty clears · esc cancel", classes="modal-hint")

    def on_mount(self) -> None:
        field = self.query_one("#f-date", Input)
        field.focus()
        field.cursor_position = len(field.value)

    def action_cancel(self) -> None:
        self.dismiss(None)

    def action_submit(self) -> None:
        try:
            value = _parse_date(self.query_one("#f-date", Input).value)
        except ValueError as exc:
            self.notify(str(exc), severity="error")
            return
        self.dismiss(ScheduleResult(date=value))


class ConfirmDelete(ModalScreen[bool]):
    BINDINGS = [
        Binding("escape", "cancel", "Cancel", priority=True),
        Binding("n", "cancel", "Cancel", show=False),
        Binding("enter", "confirm", "Delete", priority=True),
        Binding("y", "confirm", "Delete", show=False),
    ]

    def __init__(self, title: str) -> None:
        super().__init__()
        self._title = title

    def compose(self) -> ComposeResult:
        with Vertical(id="modal-body", classes="modal-small"):
            yield Static("Delete task", classes="modal-title")
            yield Static(f"Delete '{self._title}'?", markup=False)
            yield Static("enter delete · esc cancel", classes="modal-hint")

    def action_cancel(self) -> None:
        self.dismiss(False)

    def action_confirm(self) -> None:
        self.dismiss(True)


_HELP_ROWS: tuple[tuple[str, str], ...] = (
    ("1-5", "switch view (Inbox / Today / Upcoming / Anytime / Logbook)"),
    ("n", "new task (created in Inbox)"),
    ("enter", "open task"),
    ("space", "toggle complete"),
    ("j / k / arrows", "navigate"),
    ("d", "set scheduled date"),
    ("x / del", "delete task"),
    ("?", "this help"),
    ("q", "quit"),
)


class HelpOverlay(ModalScreen[None]):
    BINDINGS = [
        Binding("escape", "dismiss_help", "Close", priority=True),
        Binding("question_mark", "dismiss_help", "Close", show=False),
        Binding("q", "dismiss_help", "Close", show=False),
    ]

    def compose(self) -> ComposeResult:
        with Vertical(id="modal-body", classes="modal-small"):
            yield Static("Keys", classes="modal-title")
            for key, desc in _HELP_ROWS:
                yield Static(f"[#E8C87E]{key:>14}[/]  [#E4E1D9]{desc}[/]")
            yield Static("esc close", classes="modal-hint")

    def action_dismiss_help(self) -> None:
        self.dismiss(None)
