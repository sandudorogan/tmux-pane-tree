#!/usr/bin/env bash
set -euo pipefail

. "$(dirname "$0")/testlib.sh"

fake_tmux_no_sidebar
fake_tmux_set_tree <<'TREE'
work|@1|editor|%1|nvim|nvim|1
work|@2|logs|%2|tail|tail|0
TREE

export TMUX_SIDEBAR_STATE_DIR="$TEST_TMP/state"
mkdir -p "$TMUX_SIDEBAR_STATE_DIR"

load_texts() {
  python3 - <<'PY'
import importlib.util
import json
from pathlib import Path

spec = importlib.util.spec_from_file_location("sidebar_ui", Path("scripts/ui/sidebar-ui.py"))
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

rows = module.load_tree()
print(json.dumps([row["text"] for row in rows if row["kind"] in ("session", "window")], ensure_ascii=False))
PY
}

# Unset: session and window rows are just the tree branch and the name
output="$(load_texts)"
assert_contains "$output" '─ work"'
assert_contains "$output" '─ editor"'
assert_contains "$output" '─ logs"'

# Set: the icon sits between the branch and the name
printf 'S\n' > "$TEST_TMUX_DATA_DIR/option__tmux_pane_tree_icon_session.txt"
printf 'W\n' > "$TEST_TMUX_DATA_DIR/option__tmux_pane_tree_icon_window.txt"

output="$(load_texts)"
assert_contains "$output" '─ S work"'
assert_contains "$output" '─ W editor"'
assert_contains "$output" '─ W logs"'

# Only one of them set: the other row kind stays untouched
rm "$TEST_TMUX_DATA_DIR/option__tmux_pane_tree_icon_window.txt"

output="$(load_texts)"
assert_contains "$output" '─ S work"'
assert_contains "$output" '─ editor"'
assert_not_contains "$output" '─ W '
