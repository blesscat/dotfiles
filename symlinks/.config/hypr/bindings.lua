-- Keep only your personal keybinding overrides here. Add new bindings with
-- o.bind or replace defaults with o.rebind.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable all preinstalled app/webapp bindings, set:
--   omarchy_preinstalled_bindings = false

-- Add a new binding.
-- o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh your-server")

-- Change an existing binding. o.rebind takes the same arguments as o.bind.
-- This example replaces the default file manager with Flea.
-- o.rebind("SUPER + SHIFT + F", "File manager", { launch = "flea" })

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, { panel = "omarchy.emojis" })

-- Zen: Alt+Shift+H/L switch spaces like Alt+Shift+Left/Right (Zen's own
-- shortcut, set in its customKeys.json; one Zen key holds only one binding).
-- Other windows get Alt+Shift+H/L unchanged. Down/up split as in Omarchy's
-- default/hypr/bindings/clipboard.lua, to avoid stuck synthetic keys.
local function send_key_once(mods, key)
  hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))
  hl.timer(function()
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
  end, { timeout = 50, type = "oneshot" })
end

local function zen_space_key(zen_key, own_key)
  return function()
    local window = hl.get_active_window()
    if ((window and window.class) or ""):lower() == "zen" then
      send_key_once("ALT SHIFT", zen_key)
    else
      send_key_once("ALT SHIFT", own_key)
    end
  end
end

o.bind("ALT + SHIFT + H", "Zen previous space", zen_space_key("LEFT", "H"))
o.bind("ALT + SHIFT + L", "Zen next space", zen_space_key("RIGHT", "L"))

-- Replace SUPER+CTRL+RETURN (was: Herdr) with hc-tui (herdr-core TUI, installed by omarchy.sh).
o.rebind("SUPER + CTRL + RETURN", "hc-tui", "omarchy-launch-terminal /home/blesscat/.local/bin/hc-tui")

-- Toggle the bar's agents panel directly, independent of its position in the bar.
o.bind("SUPER + ALT + A", "Agents panel", "omarchy-shell omarchy.agents toggle")

-- Replace SUPER+SHIFT+M (was: Spotify) with YouTube Music as a web app;
-- pressing it again focuses the open window instead of starting another.
o.rebind("SUPER + SHIFT + M", "Music", { webapp = "https://music.youtube.com/", focus = true })

-- LINE: the official Chromium extension opened as its own app window (LINE has
-- no Linux client). Pressing it again focuses the open window.
o.bind("SUPER + SHIFT + L", "LINE", "omarchy-launch-or-focus chrome-ophjlpahpchlmihnnnihgmmeilfjmjjc__index.html-Default 'omarchy-launch-webapp chrome-extension://ophjlpahpchlmihnnnihgmmeilfjmjjc/index.html'")

-- Use terminal shortcuts for universal copy and paste in Herdr.
o.window("(?i:herdr-app)", { tag = "+terminal" })

-- Extend Omarchy's CTRL+SPACE direct-input hook (was: terminal tag only) to
-- also cover Herdr, so the next prefix key (e.g. `[` for copy mode) reaches
-- Herdr instead of being intercepted by Fcitx5/Rime.
local function active_window_uses_ctrl_space_prefix()
  local window = hl.get_active_window()
  if not window then
    return false
  end

  if (window.class or ""):lower() == "herdr-app" then
    return true
  end

  for _, tag in ipairs(window.tags or {}) do
    if tag:gsub("%*$", "") == "terminal" then
      return true
    end
  end

  return false
end

o.rebind("CTRL + SPACE", "Direct input for the terminal prefix", function()
  if active_window_uses_ctrl_space_prefix() then
    o.shell_succeeds("timeout 0.3 fcitx5-remote --check -c")
  end
end, { non_consuming = true })

-- Remapped from Cmd+Esc by Karabiner in VMPal / b650 TailRemote so macOS
-- fullscreen never intercepts Escape while opening Omarchy's System menu.
o.bind("SUPER + CTRL + ALT + SHIFT + E", "System menu (Mac Cmd+Esc)", { menu = "system" })
