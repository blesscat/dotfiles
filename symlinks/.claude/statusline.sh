#!/usr/bin/env bash
# Claude Code status line:
#   project | git branch | model | ctx N% | 5h N% (↻HH:MM) · 7d N% (↻Ddd HH:MM)
#
# Segments are joined by a dim " | ". A segment whose data is missing is omitted
# (no dangling separator, no "null", no errors).
#   project : main repo name (worktrees show the repo, not the worktree dir) - bold blue
#   branch  : current git branch - magenta
#   model   : model display_name
#   ctx     : context_window.used_percentage
#   5h / 7d : REMAINING rate limit (100 - used_percentage) with reset time
# Segments project..ctx follow /home/blesscat/.claude/statusline-command.sh.
# Input: status line JSON on stdin.

input=$(cat)

# ---- Save rate limits for the agent usage page (~/.cider/agent-usage) -------
# One file per session; the page merges them and keeps the newest window.
{
  read -r sid rl <<< "$(printf '%s' "$input" | jq -rc '[(.session_id // "unknown"), (.rate_limits // null | tojson)] | join(" ")' 2>/dev/null)"
  if [ -n "$rl" ] && [ "$rl" != "null" ] && [[ "$sid" =~ ^[A-Za-z0-9_-]+$ ]]; then
    d="$HOME/.cache/agent-usage/claude"; mkdir -p "$d"
    tmp=$(mktemp "$d/.tmp.XXXXXX") && printf '{"at":%s,"rate_limits":%s}\n' "$(date +%s)" "$rl" > "$tmp" && mv -f "$tmp" "$d/$sid.json"
  fi
} 2>/dev/null

# ---- Segment data (project / branch / model / ctx) --------------------------
cwd=$(printf '%s' "$input" | jq -r '.workspace.current_dir // .cwd // ""' 2>/dev/null)
model=$(printf '%s' "$input" | jq -r '.model.display_name // ""' 2>/dev/null)
ctx=$(printf '%s' "$input" | jq -r '.context_window.used_percentage // empty' 2>/dev/null)

cwd_real="${cwd/#\~/$HOME}"
branch=$(git --no-optional-locks -C "$cwd_real" rev-parse --abbrev-ref HEAD 2>/dev/null)

# Project = main repo name, so worktrees show the repo rather than the worktree dir.
common=$(git --no-optional-locks -C "$cwd_real" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
if [ -n "$common" ]; then
  project=$(basename "$(dirname "$common")")
else
  project=$(basename "$cwd_real")
fi

# ---- Segment assembly helper ------------------------------------------------
out=""
sep=$' \033[02m|\033[00m '   # dim " | "
add() { [ -n "$out" ] && out+="$sep"; out+="$1"; }

# ---- Rate-limit part --------------------------------------------------------
# One jq call yields: five_rem five_reset week_rem week_reset
#   *_rem   = 100 - used_percentage, clamped to 0..100, rounded; "-" if unavailable
#   *_reset = resets_at (epoch seconds); "-" if unavailable
read -r five_rem five_reset week_rem week_reset <<< "$(
  echo "$input" | jq -r '
    def rem: if type == "number"
             then (100 - .) | (if . < 0 then 0 elif . > 100 then 100 else . end) | round | tostring
             else "-" end;
    def rst: if type == "number" then floor | tostring else "-" end;
    (.rate_limits // {}) as $rl
    | ($rl.five_hour // {}) as $f
    | ($rl.seven_day // {}) as $w
    | [($f.used_percentage | rem), ($f.resets_at | rst),
       ($w.used_percentage | rem), ($w.resets_at | rst)]
    | join(" ")' 2>/dev/null
)"

# fmt_epoch <epoch> <strftime-format>  (GNU date, BSD date fallback)
fmt_epoch() {
  date -d "@$1" "+$2" 2>/dev/null || date -r "$1" "+$2" 2>/dev/null
}

# piece <label> <remaining|-> <resets_at|-> <strftime-format>
# Prints e.g. "5h 72% (↻14:30)" with the number coloured by how much is left.
# Prints nothing if the remaining value is missing or not an integer.
piece() {
  local label=$1 rem=$2 reset=$3 tfmt=$4 color t out
  case "$rem" in ''|*[!0-9]*) return 0 ;; esac
  if   [ "$rem" -gt 50 ]; then color=32   # green  : above 50%
  elif [ "$rem" -ge 20 ]; then color=33   # yellow : 20-50%
  else                         color=31   # red    : below 20%
  fi
  printf -v out '%s \033[%sm%s%%\033[00m' "$label" "$color" "$rem"
  case "$reset" in
    ''|*[!0-9]*) ;;
    *) t=$(fmt_epoch "$reset" "$tfmt"); [ -n "$t" ] && out="$out (↻$t)" ;;
  esac
  printf '%s' "$out"
}

five=$(piece "5h" "$five_rem" "$five_reset" "%H:%M")
week=$(piece "7d" "$week_rem" "$week_reset" "%a %H:%M")

usage=""
[ -n "$five" ] && usage="$five"
[ -n "$week" ] && usage="${usage:+$usage · }$week"

# ---- Assemble the line ------------------------------------------------------
[ -n "$project" ] && add $'\033[01;34m'"$project"$'\033[00m'   # bold blue
[ -n "$branch" ]  && add $'\033[35m'"$branch"$'\033[00m'       # magenta
[ -n "$model" ]   && add "$model"
if [[ "$ctx" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
  add "$(printf 'ctx %.0f%%' "$ctx" 2>/dev/null)"
fi
[ -n "$usage" ]   && add "$usage"

[ -n "$out" ] && printf '%s' "$out"

exit 0
