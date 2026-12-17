#!/usr/bin/env bash
# Link Karabiner-Elements' configuration directory to the cider copy.
# An existing file or different link is moved to <name>.pre-cider.<timestamp>.
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd -P)"
source_dir="$repo_root/symlinks/.config/karabiner"
destination="$HOME/.config/karabiner"

if [[ ! -d "$source_dir" ]]; then
  printf 'Missing shared Karabiner config: %s\n' "$source_dir" >&2
  exit 1
fi

mkdir -p "$HOME/.config"

if [[ -L "$destination" && "$(cd "$destination" 2>/dev/null && pwd -P)" == "$source_dir" ]]; then
  printf 'karabiner: %s already linked.\n' "$destination"
  exit 0
fi

if [[ -e "$destination" || -L "$destination" ]]; then
  backup_path="$destination.pre-cider.$(date +%Y%m%d-%H%M%S)"
  mv "$destination" "$backup_path"
  printf 'Backed up %s to %s\n' "$destination" "$backup_path"
fi

ln -s "$source_dir" "$destination"
printf 'Linked %s -> %s\n' "$destination" "$source_dir"
