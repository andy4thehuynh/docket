"""The single-pane main screen: header, task list, footer key hints."""

from __future__ import annotations

from datetime import date

from textual import work
from textual.app import ComposeResult
from textual.binding import Binding
from textual.containers import Vertical
from textual.reactive import reactive
from textual.screen import Screen
from textual.widgets import ListView, Static

from docket.db.base import TaskStore
from docket.models import Task
from docket.ui.modals import (
    ConfirmDelete,
    ScheduleResult,
    SchedulePrompt,
    TaskEdit,
    TaskModal,
)
from docket.ui.task_list import TaskList, TaskRow
from docket.views import VIEW_ORDER, View

_FOOTER_HINTS: tuple[tuple[str, str], ...] = (
    ("1-5", "views"),
    ("n", "new"),
    ("⏎", "open"),
    ("␣", "done"),
    ("d", "schedule"),
    ("x", "delete"),
    ("?", "help"),
    ("q", "quit"),
)


def _today() -> str:
    return date.today().isoformat()


class MainScreen(Screen[None]):
    BINDINGS = [
        Binding("1", "show_view(0)", "Inbox", show=False),
        Binding("2", "show_view(1)", "Today", show=False),
        Binding("3", "show_view(2)", "Upcoming", show=False),
        Binding("4", "show_view(3)", "Anytime", show=False),
        Binding("5", "show_view(4)", "Logbook", show=False),
        Binding("n", "new_task", "New", show=False),
        Binding("space", "toggle_complete", "Done", show=False),
        Binding("d", "schedule", "Schedule", show=False),
        Binding("x", "delete_task", "Delete", show=False),
        Binding("delete", "delete_task", "Delete", show=False),
    ]

    current_view: reactive[View] = reactive(View.INBOX)

    def __init__(self, store: TaskStore) -> None:
        super().__init__()
        self._store = store

    def compose(self) -> ComposeResult:
        yield Static(id="header")
        with Vertical(id="pane"):
            yield TaskList(id="tasks")
            yield Static("nothing here", id="empty", markup=False)
        yield Static(
            "  ".join(f"[#E8C87E]{key}[/] [#6B6B6B]{label}[/]" for key, label in _FOOTER_HINTS),
            id="footer",
        )

    def on_mount(self) -> None:
        self.query_one("#tasks", TaskList).focus()
        self.refresh_tasks()

    # ------------------------------------------------------------------ data

    def refresh_tasks(self) -> None:
        self._load(self.current_view)

    @work(thread=True, exclusive=True, group="load")
    def _load(self, view: View) -> None:
        try:
            tasks = self._store.list_view(view, _today())
        except Exception as exc:  # surface db hiccups as a toast, not a crash
            self.app.call_from_thread(self._show_error, exc)
            return
        self.app.call_from_thread(self._show_tasks, view, tasks)

    def _show_error(self, exc: Exception) -> None:
        self.notify(f"Couchbase error: {exc}", severity="error", timeout=8)

    async def _show_tasks(self, view: View, tasks: list[Task]) -> None:
        if view is not self.current_view:
            return  # stale load; another view was selected meanwhile
        task_list = self.query_one("#tasks", TaskList)
        selected = task_list.selected_task
        previous_id = selected.id if selected else None
        previous_index = task_list.index or 0
        today = _today()
        await task_list.clear()
        await task_list.extend(TaskRow(task, today) for task in tasks)
        if tasks:
            index = next(
                (i for i, task in enumerate(tasks) if task.id == previous_id),
                min(previous_index, len(tasks) - 1),
            )
            task_list.index = index
        self.query_one("#empty", Static).display = not tasks
        self._update_header()

    def _update_header(self) -> None:
        self.query_one("#header", Static).update(
            f"[#E4E1D9]Docket[/] [#6B6B6B]·[/] [bold #E8C87E]{self.current_view.value}[/]"
        )

    @work(thread=True, group="write")
    def _persist(self, task: Task) -> None:
        try:
            self._store.save(task)
        except Exception as exc:
            self.app.call_from_thread(self._show_error, exc)
        self.app.call_from_thread(self.refresh_tasks)

    @work(thread=True, group="write")
    def _remove(self, task_id: str) -> None:
        try:
            self._store.delete(task_id)
        except Exception as exc:
            self.app.call_from_thread(self._show_error, exc)
        self.app.call_from_thread(self.refresh_tasks)

    # --------------------------------------------------------------- actions

    def action_show_view(self, index: int) -> None:
        view = VIEW_ORDER[index]
        if view is not self.current_view:
            self.current_view = view
            self._update_header()
            self.refresh_tasks()

    def action_new_task(self) -> None:
        def on_result(edit: TaskEdit | None) -> None:
            if edit is None:
                return
            task = Task.new(edit.title)
            task.apply_edit(
                title=edit.title,
                description=edit.description,
                scheduled=edit.scheduled,
                due=edit.due,
            )
            self._persist(task)

        self.app.push_screen(TaskModal(None), on_result)

    def on_list_view_selected(self, event: ListView.Selected) -> None:
        row = event.item
        if not isinstance(row, TaskRow):
            return
        task = row.task_data

        def on_result(edit: TaskEdit | None) -> None:
            if edit is None:
                return
            task.apply_edit(
                title=edit.title,
                description=edit.description,
                scheduled=edit.scheduled,
                due=edit.due,
            )
            self._persist(task)

        self.app.push_screen(TaskModal(task), on_result)

    def action_toggle_complete(self) -> None:
        task = self.query_one("#tasks", TaskList).selected_task
        if task is None:
            return
        task.toggle_completed()
        self._persist(task)

    def action_schedule(self) -> None:
        task = self.query_one("#tasks", TaskList).selected_task
        if task is None:
            return

        def on_result(result: ScheduleResult | None) -> None:
            if result is None:
                return
            task.set_scheduled(result.date)
            self._persist(task)

        self.app.push_screen(SchedulePrompt(task.scheduled or _today()), on_result)

    def action_delete_task(self) -> None:
        task = self.query_one("#tasks", TaskList).selected_task
        if task is None:
            return

        def on_result(confirmed: bool | None) -> None:
            if confirmed:
                self._remove(task.id)

        self.app.push_screen(ConfirmDelete(task.title), on_result)
