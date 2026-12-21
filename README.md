# Cider dotfiles

## Installation

Run this:

```sh
git clone --recursive https://github.com/blesscat/dotfiles.git ~/.cider

cd ~/.cider
```

Run `./macos.sh` on macOS. It installs the repository `Brewfile`, including the
declared formulas and four casks, then installs the portable Codex notification
module. See
[codex-notify/README.md](codex-notify/README.md) for notification prerequisites,
deferred activation, verification, backups, and rollback.

The notification installer creates only its two documented runtime
symlinks. Other dotfile symlinks remain available through the repository's
existing generic workflow. Everything is configured and tweaked within
`~/.cider`.

### Optional Lima Docker environment

Cider can provision Lima as an opt-in Docker Engine environment without
starting or modifying OrbStack. The checked-in Lima configurations require
Lima 2.2.0 or newer. For first-time setup, initialize the normal development
VM, Docker context, and macOS login autostart registration in one command:

```sh
cd ~/.cider
./lima_init.sh
```

`lima_init.sh` is safe to run again: it installs any missing host prerequisites,
starts the existing `dev` VM when needed, refreshes the `lima-dev` Docker
context, and keeps autostart enabled.

The `dev` VM mounts only macOS `~/.cider`, using Lima's default guest mount
location `/Users/blesscat/.cider`. Guest `~/.cider` is a symlink to that mount.
Guest `~/doc` and `~/.codex` are real directories on the Linux VM disk, so
project dependencies, Codex releases, sessions, sockets, and other
platform-specific state are never shared with macOS. The configuration does
not override `CODEX_HOME`; Codex therefore uses the guest's normal
`~/.codex`.

Lima forwards the macOS SSH agent into the trusted `dev` VM, so guest-native
repositories can use GitHub without copying another host private key into the
VM. Ensure the required key is loaded on macOS, then verify it from the guest:

```sh
ssh-add --apple-use-keychain ~/.ssh/id_ed25519
limactl shell dev -- ssh-add -l
```

The VM's SSH endpoint is fixed at `127.0.0.1:62180`. Lima dynamically forwards
guest localhost service ports to the same macOS localhost port, so common
development and Supabase ports work without listing each one here. Project
repositories continue to own their Compose definitions.

For a `dev` VM created with the older shared `~/doc` and `~/.codex` layout,
back up important Docker volumes and run the one-time in-place migration:

```sh
cd ~/.cider
./scripts/lima_guest_native_migrate.sh
```

The migration backs up the live Lima configuration, preserves the VM disk and
Docker volumes, keeps only the Cider mount, creates the guest-local directories,
installs Linux Codex into guest `~/.codex`, and refreshes the macOS
`lima-dev` Docker context. It does not copy macOS projects into the VM; clone or
copy only the projects and local environment files that the Linux workspace
needs.

Update the Linux Codex runtime and restart its app-server daemon in one command:

```sh
cd ~/.cider
./scripts/lima_codex_update.sh
```

The updater starts `dev` when needed, runs the official Codex installer inside
Lima with `CODEX_HOME` unset, and bootstraps Codex's built-in remote-control
daemon. Linux releases and daemon state remain under the guest's `~/.codex`,
while the macOS Codex runtime remains unchanged. The remote connection can
disconnect briefly while the daemon restarts.

Select the named context before using Docker:

```sh
docker context use lima-dev
docker info
```

The macOS Docker CLI can inspect images, containers, networks, and volumes
through this context. Commands that resolve project bind mounts must run from
the guest-native checkout, because the Docker daemon interprets source paths in
the Lima filesystem:

```sh
limactl shell --workdir /home/blesscat.guest/doc/autoIQ dev -- mise run db:start
```

Do not run a project Compose or Supabase command from the macOS copy of the
repository and pass its macOS path to the Lima Docker daemon. Docker named
volumes, including database data, stay on the Lima virtual disk; do not
bind-mount a macOS directory as a live database data directory. Manage the VM
explicitly:

```sh
./scripts/lima_lifecycle.sh status dev
./scripts/lima_lifecycle.sh stop dev
./scripts/lima_lifecycle.sh start dev
./scripts/lima_lifecycle.sh autostart dev
```

`lima_lifecycle.sh` accepts an action and an optional instance name
(`dev` or `agent`). If both are omitted, it shows the status of `dev`:

- `start`: creates the VM from its repository configuration when missing, or starts the existing VM.
- `stop`: stops the selected VM without deleting it or its data.
- `status`: shows the selected VM status.
- `autostart`: registers the selected VM to start automatically when the macOS user logs in.
- `destroy`: asks for the exact instance name, then deletes the VM and its guest-side Docker volumes.

Use `destroy` only after backing up any important Docker volumes. It does not
modify macOS files or OrbStack.

Remove the login registration with `limactl autostart disable dev`. The
selected VM must already exist before enabling autostart.

Destroying a VM deletes its guest-side Docker volumes. Stop the service first,
then back up an important volume with the Lima Docker context selected:

```sh
limactl shell dev -- sh -lc '
  backup="$HOME/lima-volume-backups"
  install -d -m 0700 "$backup"
  source="$(docker volume inspect supabase_db_autoIQ --format "{{.Mountpoint}}")"
  sudo tar --numeric-owner -czf "$backup/supabase_db_autoIQ.tgz" -C "$source" .
  sudo chown "$USER":"$(id -gn)" "$backup/supabase_db_autoIQ.tgz"
'
limactl copy dev:/home/blesscat.guest/lima-volume-backups/supabase_db_autoIQ.tgz ./
```

Restore into an existing empty volume with:

```sh
limactl copy ./supabase_db_autoIQ.tgz dev:/home/blesscat.guest/lima-volume-backups/
limactl shell dev -- sh -lc '
  source="$(docker volume inspect supabase_db_autoIQ --format "{{.Mountpoint}}")"
  sudo tar --numeric-owner -xzf "$HOME/lima-volume-backups/supabase_db_autoIQ.tgz" -C "$source"
'
```

Only after verifying the backup, explicitly run
`./scripts/lima_lifecycle.sh destroy dev` and type `dev` when prompted. Create
the VM again with `./scripts/lima_lifecycle.sh start dev`; project Compose
commands then recreate the named volumes and services.

For an isolated AI-agent workflow, create the mount-free VM:

```sh
./scripts/lima_create.sh agent
cd ~/doc/autoIQ
limactl shell --sync "$PWD" agent -- codex
```

`--sync` copies the project into the guest and asks before syncing changes back
to macOS. It is not continuous synchronization, and it cannot be used with a
VM that has host mounts. Keep the sync directory limited to a project rather
than a home directory or large dependency/build tree.

The Lima VM is separate from OrbStack. During migration, keep OrbStack
available and switch Docker contexts explicitly; this repository does not
migrate, delete, or overwrite OrbStack data.

Homebrew dependencies belong to `Brewfile`. The generic symlink metadata
remains in `bootstrap.json`; `macos.sh` does not automatically run the
symlink runner.

### Install Codex notifications separately

After the Homebrew dependencies are available, install only the Codex
notification integration with:

```sh
cd ~/.cider
./codex-notify/install.zsh
```

See the [Codex notification installation guide](codex-notify/README.md#prerequisites-and-installation)
for prerequisites, deferred activation, verification, backups, and rollback.

### New Mac setup flow

After cloning the repository on a new Mac, run:

```sh
cd ~/.cider
./macos.sh
./symlinks.sh
```

`macos.sh` performs the machine setup in this order:

1. Installs or discovers Homebrew.
2. Applies Homebrew's `shellenv` when necessary.
3. Runs `brew bundle install --file=./Brewfile --no-upgrade`, installing the
   declared formulas and the Scroll Reverser, Ghostty, Karabiner-Elements, and Squirrel
   casks.
4. Runs `codex-notify/install.zsh`, which installs the notification runtime
   links and signed Terminal Notifier helper. Codex configuration and hooks
   are activated when Codex and Sky Computer Use are available; otherwise that
   part is deferred for a later installer run.
5. Runs `scripts/karabiner_setup.sh`, which links `~/.config/karabiner` to
   the cider copy (backing up any existing one), then `scripts/macos_hotkeys.sh`,
   which moves Spotlight to
   Ctrl+Opt+Cmd+Space, the screenshot shortcuts to Ctrl+Opt+Shift+Cmd+3/4/5,
   and "Move focus to next window" to Ctrl+Opt+Cmd+`.
   These are the combinations Karabiner sends outside VMPal, so Cmd+Space,
   Cmd+Shift+3/4/5 and Cmd+` can pass through to the VM. Karabiner still needs a manual
   DriverKit and Input Monitoring approval, which `macos.sh` prints at the end.

`symlinks.sh` is a separate, opt-in step that applies the generic dotfile
symlink mappings from `bootstrap.json`. It is intentionally not invoked by
`macos.sh`, and the notification-specific links are managed by the notification
installer instead.

### New Omarchy setup flow

On an [Omarchy](https://omarchy.org/) machine (Arch Linux + Hyprland), clone the
repository and run:

```sh
cd ~/.cider
./omarchy.sh
```

`omarchy.sh` does not use `bootstrap.json` or `symlinks.sh`; its package and
link lists are arrays at the top of the script. It runs these steps, and is
safe to rerun:

1. Installs the listed packages with `omarchy pkg add` and the AUR packages
   (`rime-ice-git`, `blesh-git`, `zen-browser-bin`) with `omarchy pkg aur add`.
   This prompts for the sudo password. Pass `--skip-packages` to skip this
   step.
2. Links the Linux-safe dotfiles: Git config and global ignore,
   `.editorconfig`, ble.sh's `.blerc`, the Claude Code status line script and
   commands, Helix `config.toml` and `languages.toml`, lazygit, and the tracked
   Herdr customizations (see below), Tridactyl's `tridactylrc` (J/K
   swapped so J is the next tab), the Fcitx5 theme template override, and
   Hyprland's `bindings.lua` (in Zen, `Alt+Shift+H/L` send
   `Alt+Shift+Left/Right` to switch spaces; other windows get the keys
   unchanged). It also links `~/.local/bin/hx` to `/usr/bin/helix`, because Arch ships Helix as `helix`,
   and links `~/.config/helix/themes/mytheme.toml` to the active Omarchy theme
   so the shared Helix config follows Omarchy theme switches.
3. Sets `statusLine` in `~/.claude/settings.json`, and adds two marked
   blocks to Omarchy's `~/.bashrc` that load ble.sh (fish-like
   autosuggestions, syntax highlighting, and completion menu) and
   `shell/omarchy.bash`, where personal aliases such as `lg` live. The rest
   of Omarchy's `.bashrc` is left alone.
4. Installs the Tridactyl native messenger with Tridactyl's official
   installer (`native_main` in `~/.local/share/tridactyl`, manifest in
   `~/.mozilla/native-messaging-hosts`). Without it, Tridactyl in Zen does
   not read `tridactylrc`. Skipped when already installed or with
   `--skip-packages`. Run `:native` in Zen to check.
5. Merges `zen/customKeys.json` into each Zen profile's `customKeys.json`
   (the `about:keyboard` store), moving "next/previous space" from
   `Ctrl+Alt+Right/Left` to `Alt+Shift+Right/Left`. In a UTM VM,
   `Ctrl+Option` releases input capture, so the old keys never reached Zen.
   Other custom shortcuts are kept. Zen must be closed, because it rewrites
   the file from memory. If Zen is open when the script starts, it asks you
   to close Zen and waits (type `s` to skip). A skipped Zen step is listed
   again under "Still to do" at the end of the run, as is Herdr Desktop when
   it is not installed or has never been opened (its keys and sidebar need
   the files it creates on first launch).
6. Runs `scripts/rime_setup.sh`, then makes Fcitx5 use `keyboard-us` + Rime.
   Left Shift is removed from Fcitx5's switch keys so Rime receives it. The
   candidate list is vertical, in `Sans 14` (menus `Sans 13`), set in
   `~/.config/fcitx5/conf/classicui.conf`. The linked
   `~/.config/omarchy/themed/fcitx5-theme.conf.tpl` overrides Omarchy's
   template with tighter candidate rows, and `omarchy-theme-refresh` applies
   it.
7. Detects the VM hypervisor and runs its VM-only script (passing
   `--skip-packages` through):
   - In a **VMPal** VM (detected via the `vmpal` VirtioFS share tag, installed
     VMPal Tools, or the `VMP VMPal` display), runs `omarchy-vmpal.sh` (also
     runnable on its own with `./omarchy-vmpal.sh [--skip-packages] [--scale <n>]`):
     - Installs Hyprland session dependencies (`python-gobject`, `gtk4`,
       `wl-clipboard`, `spice-vdagent`) if missing.
     - Mounts `/media/VMPal` (`virtiofs` tag `vmpal`) and runs
       `"/media/VMPal/VMPal Tools/install.sh"` when VMPal Tools are not yet
       installed.
     - Backs up any saved `~/.local/state/omarchy/monitors/settings` override
       and adds a marked `hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1.6 })`
       block to `~/.config/hypr/monitors.lua`, so VMPal Tools'
       `keep_hyprland_display` follows VMPal's window size and aspect ratio
       instead of staying stuck on `4096x2160`.
     - Adds a marked `hl.config({ input = { natural_scroll = true } })` block to
       `~/.config/hypr/input.lua` (VMPal forwards both the Mac trackpad and
       mouse through a single virtual pointer device, so
       `touchpad.natural_scroll` does not apply).
     - Sets `foot`'s font size to `14` in `~/.config/foot/foot.ini` and
       Fcitx5's candidate/menu font to `Sans 16` in
       `~/.config/fcitx5/conf/classicui.conf` (restarting Fcitx5 when changed)
       so terminal text and the IME popup stay readable at `scale = 1.6`.
     - Ensures `spice-vdagent`, `vmpal-tools.service`, and
       `vmpal-tools.py --session` are active for clipboard sync and dynamic
       display resizing.
   - Otherwise, in a **UTM** VM (QEMU with UTM's SPICE channel,
     `/dev/virtio-ports/com.redhat.spice.0`), runs `omarchy-utm.sh`, which
     holds the UTM-only setup. It can also be run on its own with
     `./omarchy-utm.sh`; it exits with an error outside UTM. It:
   - Writes a `~/.local/share/applications/localsend.desktop` override that
     starts LocalSend with `LIBGL_ALWAYS_SOFTWARE=1`. LocalSend is a
     Flutter/GTK3 app; on virgl it cannot create an OpenGL context and shows
     a black window.
   - Installs `vulkan-swrast` and writes a
     `~/.local/share/applications/herdr-app.desktop` override that starts
     `herdr-app` with
     `VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json` (lavapipe, the
     CPU Vulkan driver). On Apple silicon, `herdr-app` aborts inside the
     Venus Vulkan driver (`vulkan-virtio`). With `--skip-packages`, the
     override is written only if `vulkan-swrast` is already installed.
   - Builds and installs
     [omarchy-spice-guest-tools](https://github.com/riverscn/omarchy-spice-guest-tools)
     (pinned to the 0.1.4 packaging commit, cloned to
     `~/src/omarchy-spice-guest-tools`) with `makepkg -si`, which pulls in
     `spice-vdagent`, `clipnotify` and `xclip`. It shares the clipboard (text
     and images) between macOS and the VM, and resizes the display to follow
     the UTM window. It inserts a marked block into
     `~/.config/hypr/monitors.lua` and backs the file up to
     `~/.local/state/spice-guest-tools/backups/`. Set `display.enabled =
     false` in `~/.config/spice-guest-tools/config.toml` to keep a fixed
     resolution. Clipboard sharing must be on in UTM's Sharing settings.
     After a fresh install the script starts `spice-vdagentd.socket`, which
     udev otherwise starts only at boot. Check with
     `spice-guest-tools doctor`; remove with `spice-guest-tools uninstall`
     and `sudo pacman -R omarchy-spice-guest-tools`. Skipped with
     `--skip-packages`.

An existing file at a link destination is moved to
`<name>.pre-cider.<timestamp>` first. Links that already point at the
repository are left alone.

Input method use on Omarchy:

- `Super+I` switches between the English keyboard and Rime. After a reboot,
  Fcitx5 starts on the English keyboard, so press it once.
- Inside Rime, Left Shift toggles Chinese and English. Bopomofo starts in
  English, the same as on macOS.
- `` Ctrl+` `` or `F4` switches between Bopomofo and Rime Ice Pinyin.

Shell startup files, terminal configs, and Neovim are not linked, because
Omarchy manages its own `.bashrc`, themed terminal configs, and LazyVim setup.

### Terminal background shortcuts

After the zsh configuration (`symlinks/zsh/.zshrc`) is linked, these commands change the background of
the current terminal surface without changing the terminal's saved theme:

```sh
bg-night
bg-ocean
bg-slate
bg-forest
bg-plum
bg-alert
bg-reset
```

The shared command lives at `scripts/terminal-bg` and is also exposed through
the zsh and Bash templates. Bash environments need a copy or mount of `~/.cider`; set
`CIDER_HOME` when the repository is available at a different path, such as an
OrbStack VM mount.

### Herdr customizations

The repository tracks only the Herdr files that were customized. Herdr still
owns the rest of `~/.config/herdr-app`, including the shipped mods and layouts,
icons, `keys.json` and `settings.json`. These custom files are linked through
`bootstrap.json`:

- `mods/usage-limits/`: the bottom usage bar. It is adapted from
  nozikov/herdr-usage-limits under the MIT license, and shows remaining quota.
- `layouts/main-usage-limits.json`: the layout that mounts the usage bar.
- `programs.json` and `my-icons/`: custom program names and icons, such as
  MiniMax for `mcode`.

#### Shared desktop shortcuts

macOS and Omarchy use the same bindings from
`symlinks/.config/herdr-app/keys.shared.json`. Both bootstraps apply them
when Herdr has been opened at least once. For a fresh Herdr installation or after
changing the shared bindings, open Herdr Desktop and run:

```sh
~/.cider/scripts/herdr_setup_keys.sh
```

The script merges the shared bindings into the local `keys.json`, backs up the
previous file when it changes, and installs Copy Mode if needed. Use
`Ctrl+Space`, then `[`, for Copy Mode.

If macOS switches input languages on `Ctrl+Space`, change that shortcut under
**System Settings → Keyboard → Keyboard Shortcuts → Input Sources**.

On Omarchy, expand the sidebar in `main-usage-limits` and use ↑ or ↓ beside a machine to move it. Herdr saves the order locally. Alt+Up and Alt+Down cycle through visible spaces in sidebar order. After first launch or a Herdr upgrade, rebuild the custom sidebar with `python3 ~/.cider/scripts/herdr_machine_order.py`.

Herdr writes `gpui-kit.d.ts` and `jsconfig.json` into each mod folder. They are
ignored here.

Herdr's hot reload does not follow symlinks, so editing a tracked mod here does
not reload it. Run this after editing:

```sh
~/.cider/scripts/herdr_reload_mods.sh
```

The Claude Code status line script is tracked at
`symlinks/.claude/statusline.sh`. `~/.claude/settings.json` is not tracked, so
on a new machine, point its `statusLine` command at that script:

```json
"statusLine": { "type": "command", "command": "bash \"$HOME/.claude/statusline.sh\"" }
```

### Agent usage page

`agent-usage/` is a small page that shows the remaining quota of Claude Code,
Codex, MiniMax and Antigravity, for checking from a phone over
Tailscale. It runs as a systemd user service on Linux and a launchd agent on
macOS:

```sh
~/.cider/agent-usage/install.sh
```

See [agent-usage/README.md](agent-usage/README.md) for settings, HTTPS for
installing it as an app, and where each number comes from.

### Manage user-level agent skills

The maintained user-level skills are stored in `.agents/skills` and are activated
explicitly with:

```sh
cd ~/.cider
./scripts/agents_skills_setup.sh
```

The command links `~/.agents/skills` to the repository source while leaving
`~/.agents/.skill-lock.json` as local installation state. If an existing skill
directory or another link is found, it is moved to a timestamped
`~/.agents/skills.backup-*` path before activation. A failed activation restores
the previous path; to roll back a successful activation, remove the managed link
and move the selected backup back to `~/.agents/skills`.

This migration is intentionally not run by `macos.sh` or the generic
`symlinks.sh` runner.
