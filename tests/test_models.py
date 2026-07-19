from docket.models import Status, Task


def test_new_task_starts_in_inbox() -> None:
    task = Task.new("Buy milk")
    assert task.id.startswith("task::")
    assert task.status is Status.INBOX
    assert task.created_at == task.updated_at != ""


def test_doc_round_trip_locks_shape() -> None:
    task = Task.new("Write report")
    doc = task.to_doc()
    assert set(doc) == {
        "id", "title", "description", "project", "area", "tags",
        "status", "scheduled", "due", "completed", "createdAt", "updatedAt",
    }
    assert doc["project"] is None and doc["area"] is None and doc["tags"] == []
    assert Task.from_doc(doc) == task


def test_scheduling_moves_inbox_to_active() -> None:
    task = Task.new("Plan trip")
    task.set_scheduled("2026-07-20")
    assert task.status is Status.ACTIVE
    task.set_scheduled(None)
    assert task.status is Status.ACTIVE  # clearing does not send it back to inbox


def test_toggle_completed_flips_between_logbook_and_active() -> None:
    task = Task.new("Ship it")
    task.toggle_completed()
    assert task.status is Status.LOGBOOK
    assert task.completed is not None
    task.toggle_completed()
    assert task.status is Status.ACTIVE
    assert task.completed is None


def test_overdue_is_independent_of_status() -> None:
    task = Task.new("Pay rent")
    task.due = "2026-07-10"
    assert task.is_overdue("2026-07-19")
    assert not task.is_overdue("2026-07-10")
    task.due = None
    assert not task.is_overdue("2026-07-19")
