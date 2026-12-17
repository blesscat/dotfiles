#!/usr/bin/env bash
# VMPal-only Omarchy setup for cider, for an Omarchy VM in VMPal on macOS.
# omarchy.sh runs this automatically when it detects VMPal; it can also be run
# on its own.
#
# 1. Mounts VMPal's VirtioFS share (/media/VMPal) and installs VMPal Tools
#    (vmpal-tools.py, vmpal-tools.service, and spice-vdagent) if not installed.
# 2. Ensures the Hyprland dependencies VMPal Tools' session bridge needs
#    (python-gobject, gtk4, wl-clipboard, spice-vdagent) are installed.
# 3. Clears a stale Omarchy monitor-panel override and sets Hyprland's monitor
#    mode to "preferred" (default scale 2) so vmpal-tools' keep_hyprland_display
#    resizes the virtual display to match VMPal's window size and aspect ratio.
# 4. Ensures spice-vdagent and vmpal-tools.py --session are running.
#
# Usage: ./omarchy-vmpal.sh [--skip-packages] [--scale <number>]

set -euo pipefail

readonly stamp="$(date +%Y%m%d-%H%M%S)"
readonly vmpal_share=/media/VMPal
readonly vmpal_installer="$vmpal_share/VMPal Tools/install.sh"
readonly vmpal_tools=/usr/lib/vmpal-tools/vmpal-tools.py
readonly vmpal_version_file=/usr/lib/vmpal-tools/version.txt

# Packages required by vmpal-tools.py --session on Hyprland (ClipboardBridge
# needs GTK 4 via PyGObject + wl-clipboard + spice-vdagent).
readonly -a vmpal_packages=(
  python-gobject
  gtk4
  wl-clipboard
  spice-vdagent
)

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }
die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

skip_packages=0
monitor_scale=2
while (( $# > 0 )); do
  case "$1" in
    --skip-packages)
      skip_packages=1
      shift
      ;;
    --scale)
      (( $# >= 2 )) || die '--scale requires a numeric value'
      [[ "$2" =~ ^[0-9]+(\.[0-9]+)?$ ]] || die "invalid --scale value: $2"
      monitor_scale="$2"
      shift 2
      ;;
    -h | --help)
      sed -n '2,15p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      die "unknown option: $1"
      ;;
  esac
done

# True in a VMPal VM: VMPal's virtiofs share tag, installed tools, or VMPal
# virtual display.
is_vmpal_vm() {
  local tag_file tag
  for tag_file in /sys/bus/virtio/drivers/virtiofs/*/tag; do
    [[ -r "$tag_file" ]] || continue
    tag="$(tr -d '\0\r\n' < "$tag_file" 2>/dev/null || true)"
    [[ "$tag" == vmpal ]] && return 0
  done
  [[ -f "$vmpal_tools" || -f "$vmpal_installer" ]] && return 0
  if command -v hyprctl >/dev/null 2>&1; then
    hyprctl monitors 2>/dev/null | grep -Fq 'VMP VMPal' && return 0
  fi
  return 1
}

install_vmpal_dependencies() {
  local -a missing=()
  local pkg
  for pkg in "${vmpal_packages[@]}"; do
    pacman -Q "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
  done

  if (( ${#missing[@]} == 0 )); then
    log 'VMPal Hyprland dependencies already installed'
    return
  fi
  if (( skip_packages )); then
    warn "missing VMPal dependencies (${missing[*]}); skipped (--skip-packages)"
    return
  fi

  log "Installing VMPal Hyprland dependencies: ${missing[*]}"
  if command -v omarchy >/dev/null 2>&1; then
    omarchy pkg add "${missing[@]}"
  else
    sudo pacman -S --noconfirm --needed "${missing[@]}"
  fi
}

install_vmpal_tools() {
  log 'Checking VMPal Tools'
  if [[ -f "$vmpal_tools" ]] && systemctl is-enabled --quiet vmpal-tools.service 2>/dev/null; then
    local version=installed
    [[ -r "$vmpal_version_file" ]] && version="$(tr -d '\r\n' < "$vmpal_version_file")"
    printf '  ok      vmpal-tools (%s)\n' "$version"
    return
  fi
  if (( skip_packages )); then
    warn 'VMPal Tools not installed; skipped (--skip-packages)'
    return
  fi

  if [[ ! -f "$vmpal_installer" ]]; then
    log "Mounting VMPal share at $vmpal_share"
    sudo mkdir -p "$vmpal_share"
    if ! mountpoint -q "$vmpal_share" 2>/dev/null; then
      sudo mount -t virtiofs vmpal "$vmpal_share"
    fi
  fi
  [[ -f "$vmpal_installer" ]] || die "VMPal Tools installer not found at $vmpal_installer"

  log 'Installing VMPal Tools'
  sudo sh "$vmpal_installer"
}

# Keep Hyprland on mode = "preferred" so vmpal-tools' keep_hyprland_display
# automatically follows VMPal's window size and aspect ratio instead of staying
# locked on virtio-gpu's 4096x2160 highres mode.
configure_hyprland_monitor() {
  local monitors="$HOME/.config/hypr/monitors.lua"
  local panel_settings="$HOME/.local/state/omarchy/monitors/settings"
  local changed=0

  log "Configuring Hyprland display for VMPal (preferred, scale $monitor_scale)"

  if [[ -e "$panel_settings" ]]; then
    local backup="$panel_settings.pre-cider.$stamp"
    mv "$panel_settings" "$backup"
    printf '  backup  %s -> %s\n' "$panel_settings" "$backup"
    changed=1
  fi

  mkdir -p "$(dirname "$monitors")"
  [[ -f "$monitors" ]] || : > "$monitors"

  local begin='-- >>> cider vmpal monitor >>>'
  local end='-- <<< cider vmpal monitor <<<'
  local desired
  desired="$(printf '%s\n%s\n%s\n%s\n%s\n' \
    "$begin" \
    "-- Keep mode = \"preferred\" so vmpal-tools' keep_hyprland_display resizes" \
    "-- the virtual display to match VMPal's window size and aspect ratio." \
    "hl.monitor({ output = \"\", mode = \"preferred\", position = \"auto\", scale = $monitor_scale })" \
    "$end")"

  if grep -Fq -- "$begin" "$monitors"; then
    local tmp
    tmp="$(mktemp)"
    CIDER_VMPAL_BLOCK="$desired" awk -v begin="$begin" -v end="$end" '
      $0 == begin { printf "%s\n", ENVIRON["CIDER_VMPAL_BLOCK"]; skipping = 1; next }
      skipping && $0 == end { skipping = 0; next }
      !skipping { print }
    ' "$monitors" > "$tmp"
    if cmp -s "$tmp" "$monitors"; then
      rm -f "$tmp"
      printf '  ok      %s\n' "$monitors"
    else
      cp "$monitors" "$monitors.pre-cider.$stamp"
      mv "$tmp" "$monitors"
      printf '  updated %s\n' "$monitors"
      changed=1
    fi
  elif grep -Eq '^[[:space:]]*hl\.monitor\(\{[^}]*mode[[:space:]]*=[[:space:]]*"preferred"' "$monitors"; then
    printf '  ok      %s (preferred mode already configured)\n' "$monitors"
  else
    cp "$monitors" "$monitors.pre-cider.$stamp"
    printf '\n%s\n' "$desired" >> "$monitors"
    printf '  updated %s\n' "$monitors"
    changed=1
  fi

  if (( changed )) && command -v hyprctl >/dev/null 2>&1; then
    hyprctl reload >/dev/null 2>&1 || warn 'hyprctl reload failed; reload Hyprland manually'
  fi
}

ensure_vmpal_services() {
  log 'Checking VMPal background services'
  if command -v spice-vdagent >/dev/null 2>&1; then
    if ! systemctl is-active --quiet spice-vdagentd.socket 2>/dev/null; then
      sudo systemctl enable --now spice-vdagentd.socket >/dev/null 2>&1 || true
    fi
    if ! systemctl --user is-active --quiet spice-vdagent.service 2>/dev/null; then
      systemctl --user start spice-vdagent.service >/dev/null 2>&1 || true
    fi
  fi

  if [[ -f "$vmpal_tools" ]]; then
    if ! systemctl is-active --quiet vmpal-tools.service 2>/dev/null; then
      sudo systemctl enable --now vmpal-tools.service >/dev/null 2>&1 || true
    fi
    if pgrep -u "$UID" -f 'vmpal-tools\.py --session' >/dev/null 2>&1; then
      printf '  ok      vmpal-tools --session running\n'
    elif [[ -n "${HYPRLAND_INSTANCE_SIGNATURE-}" ]]; then
      if command -v systemd-run >/dev/null 2>&1; then
        systemd-run --user --collect --quiet /usr/bin/python3 "$vmpal_tools" --session >/dev/null 2>&1 || true
      else
        (setsid /usr/bin/python3 "$vmpal_tools" --session >/dev/null 2>&1 &)
      fi
      printf '  started vmpal-tools --session\n'
    else
      printf '  ok      vmpal-tools --session will start on graphical login\n'
    fi
  fi
}

is_vmpal_vm || die 'not a VMPal VM (no vmpal virtiofs share, VMPal Tools, or VMPal display found).'

install_vmpal_dependencies
install_vmpal_tools
configure_hyprland_monitor
ensure_vmpal_services

log 'Done.'
