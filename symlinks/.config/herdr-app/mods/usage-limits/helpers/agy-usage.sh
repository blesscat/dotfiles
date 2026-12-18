#!/bin/sh
# Local: Antigravity (agy) quota, as Omarchy's usage collector last recorded it.
command -v agy >/dev/null 2>&1 || exit 127
f="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/agents/usage/agy.json"
[ -f "$f" ] || exit 1
cat "$f"
