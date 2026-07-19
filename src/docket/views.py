"""The five task views, switched by hotkeys 1-5."""

from __future__ import annotations

from enum import StrEnum


class View(StrEnum):
    INBOX = "Inbox"
    TODAY = "Today"
    UPCOMING = "Upcoming"
    ANYTIME = "Anytime"
    LOGBOOK = "Logbook"


VIEW_ORDER: tuple[View, ...] = (
    View.INBOX,
    View.TODAY,
    View.UPCOMING,
    View.ANYTIME,
    View.LOGBOOK,
)
