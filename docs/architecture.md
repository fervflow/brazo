# slate architecture

`slate` is a small, phase-based shell installer. It has no Python/Node runtime
dependency on the host; the guest uses Python only for the theme and Awesome
config generators.

## Layers

```
Termux (Android)
  ~/.config/slate/config         host-side session config
  ~/.shortcuts/Slate*            Termux:Widget launchers
  proot-distro container         Debian or Arch Linux ARM
    /tmp/slate-payload/          copied installer payload
    /usr/local/bin/
      slate-theme                palette switcher
      slate-settings             theme/wallpaper picker
      slate-packages             optional package installer/remover
    /home/<user>/.local/bin/
      start-awesome              GPU policy + session
      slate-theme                palette switcher
      slate-doctor               read-only checks
      code                       VS Code wrapper
    /home/<user>/.config/
      awesome/                   rc.lua, theme.lua, slate-theme.lua
      kitty/                     kitty.conf + slate-theme.conf
      rofi/                      slate.rasi
      picom/                     pretty + lean profiles
      slate/                     theme, wallpaper, Xresources, session.env
    /usr/local/share/slate/
      themes/                    Omarchy palette set
      packages.tsv               optional app catalog
```

## Phases

1. **preflight** — Termux, ARM64, API, page size, free space, X11 app, proot,
   KGSL, phantom state, dotfiles source.
2. **Termux** — `x11-repo`, `termux-x11-nightly`, `proot-distro`, `pulseaudio`,
   basic tools.
3. **Android** — global phantom setting and `WRITE_SECURE_SETTINGS` via adb,
   when a device is authorized.
4. **distro** — Debian `debian:trixie`, or the Arch Linux ARM aarch64 tarball.
5. **guest** — copy payload, run `setup.sh` as root: packages, user, X11,
   Awesome, themes.
6. **dev** — run `dev.sh` as the user: mise, Node/Python/pnpm, Playwright
   Chromium, opencode.
7. **dotfiles** — copy/clone `fervflow/dotfiles` and run the layered installer
   with `DOTFILES_SKIP_DEPS=1 DOTFILES_NO_SUDO=1`.
8. **launcher** — write Termux config, shortcuts (session, package menu, settings)
   and Termux:X11 preferences.
9. **verify** — check commands, Awesome syntax, `slate-theme` and the menus.

## Idempotency

- Every phase checks before acting.
- Re-running reuses the container unless `--recreate` is passed.
- Replaced files are backed up under `~/.local/state/slate/backups/`.
- The Awesome patcher uses markers and is byte-idempotent.
- Dotfiles has its own manifest and is also idempotent.

## Dry run

`run` prints commands instead of executing them. File writers generate a temp
file but do not install it. The payload tar is not built. This is covered by
`tests/run.sh` on a non-Termux host with `SLATE_TEST_MODE=1`.

## GPU policy

`start-awesome` is the only GPU decision point. It runs `glxinfo` with
`MESA_LOADER_DRIVER_OVERRIDE=kgsl` and only uses KGSL if the renderer string
mentions Freedreno/Adreno/FD810. Otherwise it uses `swrast` + `llvmpipe`. If
Awesome exits non-zero within 15 seconds in KGSL, it retries once in software.
`Slate-SAFE` bypasses the whole decision.

## Why not Omarchy

Omarchy is a Hyprland/Quickshell desktop. Running it requires a nested Wayland
parent (cage/Weston) and a much heavier stack. `slate` deliberately keeps X11 +
Awesome and only borrows Omarchy's palettes.
