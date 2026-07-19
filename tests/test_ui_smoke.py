"""Drive the TUI end-to-end against the in-memory store."""

from __future__ import annotations

from datetime import date, timedelta

import pytest

from docket.models import Status, Task
from docket.ui.app import DocketApp
from docket.ui.main_screen import MainScreen
from docket.ui.modals import HelpOverlay, TaskModal
from docket.views import View
from tests.fake_store import FakeStore

TODAY = date.today().isoformat()
YESTERDAY = (date.today() - timedelta(days=1)).isoformat()
TOMORROW = (date.today() + timedelta(days=1)).isoformat()


def seeded_store() -> FakeStore:
    inbox = Task.new("Sort receipts")
    today_task = Task.new("Water plants")
    today_task.set_scheduled(YESTERDAY)  # past-scheduled rolls into Today
    today_task.due = YESTERDAY  # overdue badge
    upcoming = Task.new("Book flights")
    upcoming.set_scheduled(TOMORROW)
    anytime = Task.new("Read paper")
    anytime.status = Status.ACTIVE
    done = Task.new("Old chore")
    done.toggle_completed()
    return FakeStore([inbox, today_task, upcoming, anytime, done])


async def settle(pilot) -> None:
    await pilot.app.workers.wait_for_complete()
    await pilot.pause()


@pytest.mark.parametrize(
    ("key", "view", "titles"),
    [
        ("1", View.INBOX, ["Sort receipts"]),
        ("2", View.TODAY, ["Water plants"]),
        ("3", View.UPCOMING, ["Book flights"]),
        ("4", View.ANYTIME, ["Read paper"]),
        ("5", View.LOGBOOK, ["Old chore"]),
    ],
)
async def test_views_filter_tasks(key: str, view: View, titles: list[str]) -> None:
    app = DocketApp(seeded_store())
    async with app.run_test() as pilot:
        await settle(pilot)
        await pilot.press(key)
        await settle(pilot)
        screen = app.screen
        assert isinstance(screen, MainScreen)
        assert screen.current_view is view
        shown = [row.task_data.title for row in screen.query("TaskRow")]
        assert shown == titles


async def test_new_task_lands_in_inbox() -> None:
    store = FakeStore()
    app = DocketApp(store)
    async with app.run_test() as pilot:
        await settle(pilot)
        await pilot.press("n")
        assert isinstance(app.screen, TaskModal)
        await pilot.press(*"Buy milk")
        await pilot.press("ctrl+s")
        await settle(pilot)
        (task,) = store.tasks.values()
        assert task.title == "Buy milk"
        assert task.status is Status.INBOX


async def test_space_completes_and_uncompletes() -> None:
    store = seeded_store()
    app = DocketApp(store)
    async with app.run_test() as pilot:
        await settle(pilot)
        await pilot.press("2")  # Today -> "Water plants"
        await settle(pilot)
        await pilot.press("space")
        await settle(pilot)
        task = next(t for t in store.tasks.values() if t.title == "Water plants")
        assert task.status is Status.LOGBOOK and task.completed is not None
        await pilot.press("5")  # Logbook, most recent first
        await settle(pilot)
        rows = [r.task_data.title for r in app.screen.query("TaskRow")]
        assert rows[0] == "Water plants"
        await pilot.press("space")
        await settle(pilot)
        assert task.status is Status.ACTIVE and task.completed is None


async def test_schedule_prompt_moves_inbox_task_to_active() -> None:
    store = seeded_store()
    app = DocketApp(store)
    async with app.run_test() as pilot:
        await settle(pilot)
        await pilot.press("d")  # prompt prefilled with today
        await pilot.press("enter")
        await settle(pilot)
        task = next(t for t in store.tasks.values() if t.title == "Sort receipts")
        assert task.status is Status.ACTIVE
        assert task.scheduled == TODAY


async def test_delete_with_confirm() -> None:
    store = seeded_store()
    app = DocketApp(store)
    async with app.run_test() as pilot:
        await settle(pilot)
        await pilot.press("x")
        await pilot.press("escape")  # cancel keeps the task
        await settle(pilot)
        assert any(t.title == "Sort receipts" for t in store.tasks.values())
        await pilot.press("x")
        await pilot.press("enter")
        await settle(pilot)
        assert not any(t.title == "Sort receipts" for t in store.tasks.values())


async def test_help_overlay_toggles() -> None:
    app = DocketApp(FakeStore())
    async with app.run_test() as pilot:
        await settle(pilot)
        await pilot.press("question_mark")
        assert isinstance(app.screen, HelpOverlay)
        await pilot.press("escape")
        await pilot.pause()
        assert isinstance(app.screen, MainScreen)


async def test_edit_modal_saves_fields() -> None:
    store = seeded_store()
    app = DocketApp(store)
    async with app.run_test() as pilot:
        await settle(pilot)
        await pilot.press("enter")  # open "Sort receipts"
        assert isinstance(app.screen, TaskModal)
        await pilot.press("end")  # focus selects all; move to end to append
        await pilot.press(*"!!")
        await pilot.press("ctrl+s")
        await settle(pilot)
        task = next(t for t in store.tasks.values() if "Sort receipts" in t.title)
        assert task.title == "Sort receipts!!"
