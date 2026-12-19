#!/usr/bin/env bash
# Move macOS Spotlight, screenshot and window-cycling shortcuts to the
# combinations that Karabiner (symlinks/.config/karabiner) sends outside VMPal,
# so Cmd+Space, Cmd+Shift+3/4/5 and Cmd+` can pass through to the VM untouched.
set -euo pipefail

[[ "$(uname -s)" == Darwin ]] || exit 0

# Modifier masks for com.apple.symbolichotkeys.
readonly CTRL_OPT_CMD=1835008            # Ctrl+Opt+Cmd
readonly CTRL_OPT_SHIFT_CMD=1966080      # Ctrl+Opt+Shift+Cmd
readonly CTRL_OPT_CMD_ARROW=10223616     # Ctrl+Opt+Cmd + secondary-fn bit (arrow keys)

set_hotkey() { # id ascii-code key-code modifier-mask
  /usr/bin/defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add "$1" \
    "<dict><key>enabled</key><true/><key>value</key><dict><key>parameters</key><array><integer>$2</integer><integer>$3</integer><integer>$4</integer></array><key>type</key><string>standard</string></dict></dict>"
}

set_hotkey 64 65535 49 "$CTRL_OPT_CMD"        # Show Spotlight search: Ctrl+Opt+Cmd+Space
set_hotkey 28 51 20 "$CTRL_OPT_SHIFT_CMD"     # Save screen as file: Ctrl+Opt+Shift+Cmd+3
set_hotkey 30 52 21 "$CTRL_OPT_SHIFT_CMD"     # Save selection as file: Ctrl+Opt+Shift+Cmd+4
set_hotkey 184 53 23 "$CTRL_OPT_SHIFT_CMD"    # Screenshot and recording options: Ctrl+Opt+Shift+Cmd+5
set_hotkey 27 96 50 "$CTRL_OPT_CMD"           # Move focus to next window: Ctrl+Opt+Cmd+` (Shift reverses)
set_hotkey 32 65535 126 "$CTRL_OPT_CMD_ARROW" # Mission Control: Ctrl+Opt+Cmd+Up
set_hotkey 33 65535 125 "$CTRL_OPT_CMD_ARROW" # Application windows: Ctrl+Opt+Cmd+Down
set_hotkey 79 65535 123 "$CTRL_OPT_CMD_ARROW" # Move left a space: Ctrl+Opt+Cmd+Left
set_hotkey 81 65535 124 "$CTRL_OPT_CMD_ARROW" # Move right a space: Ctrl+Opt+Cmd+Right

/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u >/dev/null 2>&1 || true
printf 'macos hotkeys: Spotlight, screenshot, window-cycling and Mission Control/Spaces shortcuts set for Karabiner passthrough.\n'
