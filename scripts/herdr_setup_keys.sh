#!/usr/bin/env bash
# Apply cider's shared Herdr Desktop hotkeys and install the mods they use.
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
shared_keys="$script_dir/../symlinks/.config/herdr-app/keys.shared.json"
app_home="${HERDR_APP_HOME:-$HOME/.config/herdr-app}"
keys="$app_home/keys.json"

case "${1:-}" in
  '') ;;
  --if-initialized) [[ -f "$keys" ]] || exit 0 ;;
  *) printf 'Usage: %s [--if-initialized]\n' "$0" >&2; exit 2 ;;
esac

if [[ ! -f "$keys" || ! -f "$app_home/layouts/main.json" ]]; then
  printf 'Open Herdr Desktop once to create its default keys and layout, then run %s again.\n' "$0" >&2
  exit 1
fi

scratch="$(mktemp -d "$app_home/.cider-setup.XXXXXXXX")"
trap 'rm -rf -- "$scratch"' EXIT

fetch_mods() {
  local repository="$1" revision="$2"
  shift 2
  local mod missing=0
  for mod in "$@"; do
    [[ -f "$app_home/mods/$mod/mod.json" ]] || missing=1
  done
  (( missing )) || return 0

  local checkout
  checkout="$(mktemp -d "$scratch/source.XXXXXXXX")"
  git -C "$checkout" init -q
  git -C "$checkout" fetch --quiet --depth=1 "$repository" "$revision"
  git -C "$checkout" checkout -q --detach FETCH_HEAD
  mkdir -p "$app_home/mods"
  for mod in "$@"; do
    [[ -f "$app_home/mods/$mod/mod.json" ]] && continue
    if [[ -e "$app_home/mods/$mod" || -L "$app_home/mods/$mod" ]]; then
      printf 'Incomplete mod at %s; move it aside before retrying.\n' "$app_home/mods/$mod" >&2
      return 1
    fi
    cp "$checkout/LICENSE" "$checkout/mods/$mod/LICENSE"
    mv "$checkout/mods/$mod" "$app_home/mods/"
    printf 'Installed Herdr mod %s\n' "$mod"
  done
}

fetch_mods https://github.com/Tuuxic/herdr-whistle.git 00ca233b8c3cfab8f580bd1ddad0cfb5888a163f whistle whistle-ui
fetch_mods https://github.com/willfish/herdr-copy-mode.git 3cacfbcd6743041420ea574b20de156edfd5747b copy-mode

base=main
if [[ -f "$app_home/layouts/main-usage-limits.json" ]]; then
  base=main-usage-limits
fi
layout="$base-whistle"
layout_path="$app_home/layouts/$layout.json"
if [[ ! -e "$layout_path" && ! -L "$layout_path" ]]; then
  jq '
    del(.cloned_from)
    | walk(if type == "object" and (.children | type) == "array" then
        .children |= map(select(.content.mod != "whistle" and .content.mod != "whistle-ui"))
      else . end)
    | if ([.. | objects | select(.id == "work" and .type == "column")] | length) != 1 then
        error("Expected a single work column in the base layout")
      else
        walk(if type == "object" and .id == "work" then .children += [
          {id: "whistle-anchor", type: "block", size: {px: 0}, resizable: false, content: {mod: "whistle"}},
          {id: "whistle-bar", type: "block", size: {px: 22}, content: {mod: "whistle-ui"}},
          {id: "whistle-corner", type: "block", size: {px: 0}, resizable: false,
           content: {mod: "whistle-ui", props: {corner: true}}}
        ] else . end)
      end
  ' "$app_home/layouts/$base.json" > "$scratch/layout.json"
  mv "$scratch/layout.json" "$layout_path"
fi

# Merge only the shared bindings. Dropping the old single-key Whistle toggle
# allows Ctrl+Space to begin a key sequence instead.
cp "$keys" "$scratch/original.json"
jq --slurpfile shared "$shared_keys" '
  if .global["ctrl-space"] == "whistle.switch-mode" then del(.global["ctrl-space"]) else . end
  | if .["mod:whistle"]["ctrl-space"] == "whistle.mode:type" then del(.["mod:whistle"]["ctrl-space"]) else . end
  | if .terminal["ctrl-b ["] == "mod.open:copy-mode" then del(.terminal["ctrl-b ["]) else . end
  | if .global["ctrl-space"] or .terminal["ctrl-space"] then
      error("Ctrl+Space is already bound as a single key; free it before applying the shared prefix.")
    else . * $shared[0] end
' "$scratch/original.json" > "$scratch/keys.json"
if ! jq -e --slurpfile updated "$scratch/keys.json" '. == $updated[0]' "$scratch/original.json" >/dev/null; then
  if ! cmp -s "$scratch/original.json" "$keys"; then
    printf 'Herdr rewrote %s during setup; run the installer again.\n' "$keys" >&2
    exit 1
  fi
  backup="$(mktemp "$keys.pre-cider.XXXXXXXX")"
  cp "$scratch/original.json" "$backup"
  cp -p "$scratch/original.json" "$scratch/replacement.json"
  cat "$scratch/keys.json" > "$scratch/replacement.json"
  mv "$scratch/replacement.json" "$keys"
  printf 'Updated Herdr hotkeys (backup: %s)\n' "$backup"
fi

printf 'Shared Herdr hotkeys are configured. Select %s in Switch layout to use Whistle.\n' "$layout"
