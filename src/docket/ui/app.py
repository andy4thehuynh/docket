"""The Docket Textual application."""

from __future__ import annotations

from textual.app import App
from textual.binding import Binding

from docket.db.base import TaskStore
from docket.ui.main_screen import MainScreen
from docket.ui.modals import HelpOverlay


class DocketApp(App[None]):
    TITLE = "Docket"
    CSS_PATH = "docket.tcss"
    BINDINGS = [
        Binding("q", "quit", "Quit", show=False),
        Binding("question_mark", "help", "Help", show=False),
    ]

    def __init__(self, store: TaskStore) -> None:
        super().__init__()
        self._store = store

    def on_mount(self) -> None:
        self.push_screen(MainScreen(self._store))

    def action_help(self) -> None:
        if not isinstance(self.screen, HelpOverlay):
            self.push_screen(HelpOverlay())
