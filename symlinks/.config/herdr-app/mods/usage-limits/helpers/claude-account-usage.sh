#!/bin/sh
# Local: one Omarchy Claude account's usage. Resolves the account's config home
# by id, then runs claude-usage.sh with CLAUDE_CONFIG_DIR pinned to it.
# Usage: claude-account-usage.sh <account-id>
id=$1
here=$(dirname "$0")
home=$(omarchy-agent-account-state list claude 2>/dev/null |
  jq -r --arg id "$id" '.[0].accounts[] | select(.id == $id) | .home' 2>/dev/null)
[ -n "$home" ] || exit 127
CLAUDE_CONFIG_DIR=$home exec sh "$here/claude-usage.sh"
