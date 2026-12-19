#!/bin/bash

set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
readonly script_dir
readonly brewfile="$script_dir/Brewfile"
readonly brew_setup_script="${CIDER_BREW_SETUP_SCRIPT:-$script_dir/scripts/brew_setup.sh}"
readonly notification_installer="${CIDER_CODEX_NOTIFY_INSTALLER:-$script_dir/codex-notify/install.zsh}"
readonly brew_candidates="${CIDER_BREW_CANDIDATES:-/opt/homebrew/bin/brew:/usr/local/bin/brew}"

if [[ ! -r "$brew_setup_script" ]]; then
  /usr/bin/printf 'macos bootstrap: Homebrew setup script is unavailable: %s\n' \
    "$brew_setup_script" >&2
  exit 1
fi
if [[ ! -f "$brewfile" ]]; then
  /usr/bin/printf 'macos bootstrap: Brewfile is unavailable: %s\n' \
    "$brewfile" >&2
  exit 1
fi
if [[ ! -x "$notification_installer" ]]; then
  /usr/bin/printf 'macos bootstrap: notification installer is unavailable: %s\n' \
    "$notification_installer" >&2
  exit 1
fi

brew_was_on_path=0
if command -v brew >/dev/null 2>&1; then
  brew_was_on_path=1
fi

# shellcheck source=scripts/brew_setup.sh
source "$brew_setup_script"

brew_bin="$(command -v brew 2>/dev/null || true)"
if [[ -z "$brew_bin" ]]; then
  old_ifs="$IFS"
  IFS=':'
  read -r -a candidate_paths <<< "$brew_candidates"
  IFS="$old_ifs"
  for candidate in "${candidate_paths[@]}"; do
    if [[ -x "$candidate" ]]; then
      brew_bin="$candidate"
      break
    fi
  done
fi

if [[ -z "$brew_bin" || ! -x "$brew_bin" ]]; then
  /usr/bin/printf '%s\n' \
    'macos bootstrap: Homebrew remains unavailable after setup.' >&2
  exit 1
fi

if (( brew_was_on_path == 0 )); then
  shell_environment="$("$brew_bin" shellenv)"
  eval "$shell_environment"
fi

"$brew_bin" bundle install "--file=$brewfile" --no-upgrade
bash "$script_dir/scripts/herdr_setup_keys.sh" --if-initialized
/usr/bin/printf 'macos bootstrap: running notification installer: %s\n' \
  "$notification_installer"
"$notification_installer"

# Move VMPal VM window Close shortcuts off Cmd+W so Super+W passes through to guests.
/usr/bin/defaults write com.tableplus.VMPal.Machine NSUserKeyEquivalents -dict \
  'Close' '@~^w' \
  'Close Window' '@~^w' \
  'Close Tab' '@~^w' \
  'Close “Omarchy”' '@~^w'

# Move TailRemote Safari Web App Close shortcuts off Cmd+W so Cmd/Super+W passes through.
for webapp_name in b650 innova-m5; do
  webapp_plist="$HOME/Applications/$webapp_name.app/Contents/Info.plist"
  if [[ -f "$webapp_plist" ]]; then
    webapp_bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$webapp_plist" 2>/dev/null || true)"
    if [[ -n "$webapp_bundle_id" ]]; then
      /usr/bin/defaults write "$webapp_bundle_id" NSUserKeyEquivalents -dict \
        'Close' '@~^w' \
        'Close Window' '@~^w' \
        'Close Tab' '@~^w'
    fi
  fi
done

bash "$script_dir/scripts/karabiner_setup.sh"
bash "$script_dir/scripts/macos_hotkeys.sh"

/usr/bin/printf '\nmacos bootstrap: manual steps for Karabiner + VMPal shortcut passthrough\n(Spotlight, screenshot and window-cycling shortcuts are already set by scripts/macos_hotkeys.sh):\n'
cat <<'EOF'
  1. Karabiner-Elements: open once and allow DriverKit + Input Monitoring in System Settings.
  2. Skydive (Settings > Open Skydive):
     - Open Skydive: Ctrl+Option+Space
EOF
