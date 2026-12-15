# brazo architecture

`brazo` is a small, phase-based shell installer. It has no Python/Node runtime
dependency on the host; the guest uses Python only for the theme and Awesome
config generators. The optional wizard uses the `gum` binary when available and
falls back to plain numbered menus.

`lib/tui.sh` owns the palette, symbols, layout and prompt widgets.
`lib/wizard.sh` owns the six screens, defaults, review and saved answers. The
flag-only path never requires gum.

## Layers

```
Termux (Android)
  ~/.config/brazo/config         host-side session config
  ~/.local/state/brazo/
    answers.env                  saved wizard defaults (benign choices only)
    logs/install-*.log           full install transcript
    backups/                     replaced files and container backups
  ~/.shortcuts/Brazo*            Termux:Widget launchers
  proot-distro container         Debian testing (default), Debian 13, or Arch Linux ARM
    /opt/brazo-payload/          copied installer payload (survives --shared-tmp)
    /usr/local/bin/
      brazo-theme                palette switcher
      brazo-settings             theme/wallpaper picker
      brazo-packages             optional package installer/remover
      brazo-mesa                 KGSL Mesa overlay installer/remover
    /home/<user>/.local/bin/
      start-awesome              GPU policy + session
      brazo-theme                palette switcher
      brazo-doctor               read-only checks
      kitty                      softpipe/GPU wrapper
      code                       VS Code wrapper
    /home/<user>/.config/
      awesome/                   rc.lua, theme.lua, brazo-theme.lua
      kitty/                     kitty.conf + brazo-theme.conf
      alacritty/theme.toml       only when Alacritty is installed/configured
      rofi/                      brazo.rasi
      picom/                     pretty + lean profiles
      brazo/                     theme, wallpaper, Xresources, session.env
    /usr/local/share/brazo/
      themes/                    Omarchy palette set
      packages.tsv               optional app catalog
```

The non-obvious choices and their measured trade-offs are in
[decisions.md](decisions.md).

## Wizard and phases

The wizard runs before any installation phase. It fills the same variables as
the flags, shows a review screen, and writes `answers.env` only after the user
confirms. `--no-tui`, `--yes` and a non-TTY stdin bypass it entirely.

Required checks run before the wizard. Soft checks (page size, free space,
Widget, KGSL, proot-distro, phantom, dotfiles) populate the environment and
review screens. After confirmation, seven numbered core phases run with live
status and timings:

1. **Termux** — `x11-repo`, `termux-x11-nightly`, `proot-distro`, `pulseaudio`,
   basic tools.
2. **Android** — global phantom setting and `WRITE_SECURE_SETTINGS` via adb,
   when a device is authorized.
3. **distro** — Debian testing `debian:testing` (default), Debian 13
   `debian:trixie`, or the Arch Linux ARM aarch64 tarball.
4. **guest** — copy payload, run `setup.sh` as root: packages, user, X11,
   Awesome, themes.
5. **toolchain** — run `toolchain.sh` as the user: mise, Node/Python/pnpm,
   Playwright Chromium, opencode.
6. **launcher** — write Termux config, shortcuts (session, package menu, settings)
   and Termux:X11 preferences.
7. **verify** — check commands, Awesome syntax, `brazo-theme` and the menus.

Dotfiles is not a core phase and is **off by default**. After `Verify`, brazo
reports the platform as installed. If `--with-dotfiles` was selected (or the
wizard checkbox), a separate `Optional post-install: dotfiles` step then clones
or reuses `~/dotfiles` and applies the user layer. `--dotfiles-only` runs that
step alone against an existing container. A failed post-step leaves brazo
installed and reports “needs attention”; `Verify` does not check dotfiles.

`run_phase` prints `[n/7]` headers, elapsed time and per-phase warning counts.
The post-install step has its own header and is not counted in `[n/7]`. The
full transcript is tee'd to `~/.local/state/brazo/logs/install-<time>.log`.

## Idempotency

- Every phase checks before acting.
- Re-running reuses the container unless you choose `--recreate`.
- Replaced files are backed up under `~/.local/state/brazo/backups/`.
- The Awesome patcher uses markers and is byte-idempotent.
- Dotfiles has its own manifest and is also idempotent.
- `~/dotfiles` is never deleted. An existing checkout is reused; updates require
  a clean tree and `git pull --ff-only`.

## Dry run

`run` prints commands instead of executing them. File writers generate a temp
file but do not install it. The payload tar is not built. This is covered by
`tests/run.sh` on a non-Termux host with `BRAZO_TEST_MODE=1`.

## GPU policy

`start-awesome` is the only GPU decision point. It runs `glxinfo` with
`MESA_LOADER_DRIVER_OVERRIDE=kgsl` and only uses KGSL if the renderer string
mentions Freedreno/Adreno/FD810. Otherwise it uses `swrast` + `llvmpipe`. If
Awesome exits non-zero within 15 seconds in KGSL, it retries once in software.
`Brazo-SAFE` bypasses the whole decision and selects Xfce4-terminal as the
session terminal; KGSL uses Kitty.

## Why not Omarchy

Omarchy is a Hyprland/Quickshell desktop. Running it requires a nested Wayland
parent (cage/Weston) and a much heavier stack. `brazo` deliberately keeps X11 +
Awesome and only borrows Omarchy's palettes.
