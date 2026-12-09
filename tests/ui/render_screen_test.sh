#!/usr/bin/env bash
set -euo pipefail

. "$(dirname "$0")/../testlib.sh"

python3 - <<'PY'
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path("scripts/ui").resolve()))
from sidebar_ui_lib import render

render.curses.COLS = 24
render.curses.LINES = 4
render.curses.A_BOLD = 1
render.curses.A_DIM = 2
render.curses.A_UNDERLINE = 4
render.curses.A_ITALIC = 8
render.curses.curs_set = lambda value: None


class FakeScreen:
    def __init__(self) -> None:
        self.erase_count = 0
        self.refresh_count = 0
        self.calls: list[tuple[int, int, str, int]] = []

    def erase(self) -> None:
        self.erase_count += 1

    def addnstr(self, y: int, x: int, value: str, width: int, attr: int = 0) -> None:
        self.calls.append((y, x, value, width))

    def move(self, y: int, x: int) -> None:
        self.calls.append((y, x, "<move>", 0))

    def refresh(self) -> None:
        self.refresh_count += 1


screen = FakeScreen()
rows = [
    {"kind": "session", "session": "work", "text": "├─ work"},
    {"kind": "pane", "session": "work", "window": "@1", "pane_id": "%1", "text": "│  └─ claude"},
]

render.render_screen(screen, rows, "%1")

if screen.erase_count != 0:
    raise SystemExit(f"render_screen should not erase the whole screen, got {screen.erase_count}")
if screen.refresh_count != 1:
    raise SystemExit(f"render_screen should refresh once, got {screen.refresh_count}")
if not any(call[2].strip() == "" for call in screen.calls):
    raise SystemExit("render_screen should clear individual rows before drawing")
PY

python3 - <<'PY'
from __future__ import annotations

import curses
import sys
from pathlib import Path

sys.path.insert(0, str(Path("scripts/ui").resolve()))
from sidebar_ui_lib import render

render.curses.COLS = 40
render.curses.LINES = 10
render.curses.curs_set = lambda value: None


class ShrunkScreen:
    def __init__(self) -> None:
        self.refresh_count = 0

    def addnstr(self, y: int, x: int, value: str, width: int, attr: int = 0) -> None:
        if x + width > 10:
            raise curses.error("addnwstr() returned ERR")

    def move(self, y: int, x: int) -> None:
        pass

    def refresh(self) -> None:
        self.refresh_count += 1


screen = ShrunkScreen()
rows = [{"kind": "session", "session": "work", "text": "├─ work"}]
render.render_screen(screen, rows, "%1")

if screen.refresh_count != 0:
    raise SystemExit("render_screen should skip refresh when the window shrank mid-draw")
PY

python3 - <<'PY'
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path("scripts/ui").resolve()))
from sidebar_ui_lib import render

render.curses.COLS = 24
render.curses.LINES = 4
render.curses.curs_set = lambda value: None


class AttrScreen:
    def __init__(self) -> None:
        self.prefix_attrs: dict[int, int] = {}

    def addnstr(self, y: int, x: int, value: str, width: int, attr: int = 0) -> None:
        if x == 0 and value.strip():
            self.prefix_attrs[y] = attr

    def move(self, y: int, x: int) -> None:
        pass

    def refresh(self) -> None:
        pass


rows = [
    {"kind": "session", "session": "work", "text": "├─ work"},
    {"kind": "pane", "session": "work", "window": "@1", "pane_id": "%1", "text": "│  └─ claude"},
]

screen = AttrScreen()
render.render_screen(screen, rows, "%1")
if screen.prefix_attrs != {0: 0, 1: 0}:
    raise SystemExit(f"tree lines should use the default color when no tree color is set, got {screen.prefix_attrs}")

render._tree_attr = 512
screen = AttrScreen()
render.render_screen(screen, rows, "%1")
if screen.prefix_attrs.get(0) != 512:
    raise SystemExit(f"tree lines should use the configured tree color, got {screen.prefix_attrs}")
if screen.prefix_attrs.get(1) != 0:
    raise SystemExit(f"the selected row should keep the default color for its marker, got {screen.prefix_attrs}")
PY
