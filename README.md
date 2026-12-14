# brazo

**A lean Linux development desktop for unrooted Android tablets.**

`brazo` installs and configures Termux + Termux:X11 + proot + AwesomeWM, with a
Debian 13 or Arch Linux ARM guest, an automatic llvmpipe/KGSL GPU policy, your
dotfiles, and an optional Omarchy-inspired theme pack.

It is the automated implementation of
[the guide](../linux-on-android-common.md). It is designed for a Redmi Pad 2 Pro
(Snapdragon 7s Gen 4, Adreno 810, 8 GB, Android 16), but the code is not
device-specific.

> Status: **device connected over adb; first install pending.** The installer
> plan, shell syntax, theme generator, Awesome patcher and non-device tests are
> exercised locally. The first real install should still be treated as a test
> run. Use `--dry-run`, keep a `proot-distro backup`, and expect to adjust a
> package name or two.

---

## Quick start

Create your own remote once (optional):

```bash
cd brazo
git remote add origin git@github.com:<you>/brazo.git
git push -u origin main
```

On the tablet, in Termux (GitHub build):

```bash
pkg install -y git
git clone <your-brazo-remote> ~/brazo
cd ~/brazo

./install.sh --dry-run --user yourname
./install.sh --distro debian --user yourname
```

After it finishes:

1. Add the **Termux:Widget** to the home screen.
2. Tap **Brazo**.
3. Use **Brazo-SAFE** if KGSL is unstable.
4. Tap **Brazo-Stop** to stop the session.
5. Tap **Brazo-Packages** or **Brazo-Settings** for the optional app and theme menus.

The installer is safe to re-run. It reuses an existing container unless you pass
`--recreate`, backs up replaced files, and writes a state directory at
`~/.local/state/brazo/`.

---

## What it installs

| Layer | Default |
|---|---|
| Termux packages | `x11-repo`, `termux-x11-nightly`, `proot-distro`, `pulseaudio`, git/curl tools |
| Android | phantom-process global setting and `WRITE_SECURE_SETTINGS` via adb (when available) |
| Guest | Debian 13 `debian:trixie`, or Arch Linux ARM from the official tarball |
| User | chosen with `--user`; sudoers entry for guest admin, root login for package work |
| X11 | AwesomeWM, picom, rofi, Kitty, xfce4-terminal, fonts, Nerd Font |
| GPU | `auto` → KGSL if a preflight passes, else llvmpipe; one retry in software |
| Shell | Your `fervflow/dotfiles` layered installer, with mise for Node/Python/pnpm |
| Dev | mise, Playwright Chromium, opencode (profile `dev`) |
| Theme | Catppuccin by default; GTK, Awesome, kitty and rofi colors; switch with `brazo-theme` or `brazo-settings` |
| Launcher | Termux:Widget scripts `Brazo`, `Brazo-SAFE`, `Brazo-Stop`, `Brazo-Packages`, `Brazo-Settings` |

Profiles:

- `lean` — X11 + Awesome + terminal + shell + git. Base desktop apps
  (PCManFM, pavucontrol, rofi, picom, Kitty and xfce4-terminal) are included.
  No editor, browser, media player or document/image viewer.
- `dev` — lean + mise + Playwright Chromium + opencode. No editor, browser,
  media player or document/image viewer.

Editor, browser, media, document and image apps are **never profile defaults**.
Use `brazo-packages` after the first boot. VS Code and Helium are automated
external installers; the rest are repository packages. See
[docs/apps.md](docs/apps.md) for the comparison and recommendations.

---

## Options

```text
--distro debian|arch      Guest distribution (default: debian)
--name NAME               Container name (default: brazo-debian / brazo-arch)
--user NAME               Linux user inside the guest (required)
--profile lean|dev        Package/tool profile (default: dev)
--gpu auto|kgsl|llvmpipe  Initial GPU policy (default: auto)
--resolution WxH          X root (default: 1920x1200)
--dpi N                   X11 DPI (default: 120)
--dotfiles PATH|URL|auto  Dotfiles source (default: auto)
--dotfiles-branch NAME    Branch for a remote clone
--no-dotfiles             Skip dotfiles
--no-dev                  Skip developer toolchains
--skip-storage            Skip termux-setup-storage
--skip-termux             Assume Termux packages are installed
--skip-android            Do not use adb
--adb-serial SERIAL       Pick one adb device
--recreate                Back up and replace an existing brazo container
-n, --dry-run             Print actions, change nothing
-y, --yes                 Answer yes to prompts
    --force               Back up and replace conflicting files
    --verbose             Print commands
    --no-color            Disable colors
```

Examples:

```bash
./install.sh --dry-run --user yourname
./install.sh --distro debian --user yourname
./install.sh --distro arch --profile lean --gpu llvmpipe --user yourname
./install.sh --user yourname --dotfiles /home/fer/Projects/dotfiles
./install.sh --user yourname --recreate --yes
```

---

## How it works

```
install.sh
  lib/args.sh        parse options, validate
  lib/detect.sh      Termux/Android/arch/page size/KGSL/proot-distro/dotfiles
  lib/phases.sh      preflight -> Termux -> adb -> distro -> guest
                     -> dev -> dotfiles -> launcher -> verify
  payload/termux/    Brazo, Brazo-SAFE, Brazo-Stop, Brazo-Packages, Brazo-Settings
  payload/guest/     setup, start-awesome, brazo-theme, settings, packages, doctor, dev
  payload/themes/    Catppuccin, Latte, Everforest, Tokyo Night, Daybreak, Nightfall
```

Non-obvious choices — wrapper launchers, rofi icons, KGSL/Mesa, removal policy,
resolution and Termux:X11 limits — are recorded with their measurements in
[docs/decisions.md](docs/decisions.md). Read that before changing a launcher or
fallback, so the reason does not have to be rediscovered.

The guest setup is split so a failure is easy to locate:

- `setup-debian.sh` / `setup-arch.sh` — packages, user, locale.
- `setup-common.sh` — Awesome, kitty, rofi, picom, themes, Xresources.
- `dev.sh` — mise/Node/Python/pnpm, Playwright, opencode (run as the user).
- `start-awesome` — GPU selection and the actual session.

---

## GPU policy

`start-awesome` defaults to `GPU_MODE=auto`:

1. check `/dev/kgsl-3d0`;
2. run `glxinfo -B` with `MESA_LOADER_DRIVER_OVERRIDE=kgsl`;
3. use KGSL only if the renderer mentions Freedreno/Adreno/FD810;
4. otherwise use llvmpipe with `MESA_LOADER_DRIVER_OVERRIDE=swrast`;
5. if Awesome exits non-zero within 15 s in KGSL, retry once in software.

The chosen mode is written to `$XDG_RUNTIME_DIR/gpu-mode` and logged to
`~/brazo-session.log`. `Brazo-SAFE` forces llvmpipe.

Stock Debian Mesa has no KGSL backend, so `auto` stays on llvmpipe even when
`/dev/kgsl-3d0` exists. Install the pinned lfdevs Mesa overlay from
**Brazo-Packages → system → Mesa KGSL overlay**, or as root inside the guest:

```bash
brazo-mesa --install   # Mesa 27 with Freedreno KGSL; Adreno 8xx supported
brazo-mesa --status    # overlay version and active renderer
brazo-mesa --remove    # delete overlay, reinstall distro Mesa
```

The overlay is only useful for Adreno devices with `/dev/kgsl-3d0`; it
downloads about 12 MB, is checksum-verified, and is pinned to a tested release.
Once installed, the next Brazo session selects KGSL automatically. Kitty then
uses its normal GPU path; the softpipe wrapper remains only for llvmpipe or safe
sessions.

If your Adreno 810 is clean for a day, set `BRAZO_GPU_MODE=kgsl` in
`~/.config/brazo/config` (Termux side). For a manual guest launch, setting
`BRAZO_GPU_MODE` in `~/.config/brazo/session.env` is used when the host does not
pass `GPU_MODE`; the Termux launcher always passes it.

On the 12-inch tablet, `1600x1024` is a good responsiveness/space compromise
(about 29% fewer pixels than `1920x1200`). Termux:X11 accepts these exact
resolutions, including `1600x1024`, `1920x1080`, `1920x1200` and `2560x1600`.
Set one and restart Brazo:

```bash
termux-x11-preference "displayResolutionExact:1600x1024"
# then Brazo-Stop, then Brazo
```

---

## Optional apps and settings

After the base install, the package menu runs as root. Use the Termux:Widget
**Brazo-Packages** shortcut, or a root guest login:

```bash
brazo-packages          # install or remove optional apps
brazo-packages --remove # open the removal menu directly
brazo-packages --list   # inspect the catalog and package names
brazo-settings          # theme and wallpaper picker (also Mod+Shift+s)

# Root guest login on the Termux side:
proot-distro login <container> --user root -- /usr/local/bin/brazo-packages
```

The Termux:Widget **Brazo-Settings** shortcut and Awesome’s `Mod+Shift+s` run the
theme/wallpaper menu as the desktop user. Package installs are deliberately not
bound to an Awesome key because `sudo` is unreliable in a proot user session;
the Termux wrapper uses `proot-distro login --user root` instead.

The package menu opens on **Install packages / Remove packages / Quit**. `Esc`
in the package list returns to the categories, `Esc` in the category list returns
to the main menu, and `Esc` at the main menu asks before quitting. Removal shows
the selected packages, the number of files and config files, any dependencies
that will also go, and the user data that will be kept. It purges package
configuration and removes the wrappers, desktop entries and vendor repository
files created by Brazo. Home-directory files are never touched by the
uninstaller.

It is an fzf category picker, similar in spirit to Omarchy’s Install menu. The
categories are: system, AI, CLI, services, development, editor, browser, file
manager, terminal, media, documents, images and audio. Base packages installed
by `lean` are not in the catalog, so they cannot be removed by accident.
Everything else is optional and removable from the menu.

The catalog is `payload/guest/packages.tsv`. Every repo entry carries a Debian
and an Arch package name; an entry that is unavailable on the current distro is
hidden instead of failing. A few entries are marked `[external]`. VS Code is installed from
Microsoft's arm64 deb/tarball and gets the no-sandbox wrapper. Helium is installed
from its official Debian apt repository; on Arch it is AUR-only and prints a
manual hint. Flea, Strata, PdfCraft and opencode still need a vendor/upstream
install or the deferred AUR broker. See [docs/apps.md](docs/apps.md).

`brazo-settings` switches the palette and wallpaper. The wallpaper picker shows
the bundled theme backgrounds, `~/Pictures/Wallpapers` and `~/Pictures`.
Choosing a custom wallpaper pins it across theme changes; “Use the current theme
wallpaper” removes the pin. `brazo-settings --theme NAME` and
`brazo-settings --wallpaper FILE` are available for scripts.

The Termux:Widget shortcuts `Brazo-Packages` and `Brazo-Settings` run the same
menus without starting the graphical session.

## Keyboard and Termux:X11

- **Mod is left Alt (`Mod1`)**, not Super, so Android keeps its Super shortcuts.
- Tapping **Brazo** while it is running foregrounds the existing session; it does not start a second proot/X server. Termux:Widget still creates a short-lived terminal tab per tap.
- `Alt+r` opens rofi. HyperOS reserves `Alt+D` for the keyboard, so `Alt+d`
  may not reach X; both bindings exist.
- Rofi icons are disabled in the generated config. Icon lookup was the dominant
  launch cost under proot (about 3.5 s with icons versus 1.2 s without); entries
  show their desktop **Comment** instead.
- Kitty is installed through a wrapper. In llvmpipe sessions it selects Mesa **softpipe**; Kitty dies with `SIGILL` on llvmpipe under proot. KGSL uses the normal GPU path.
- Helium runs through a `/usr/local/bin/helium` wrapper that adds the proot-safe Chromium flags; its desktop entry points at that wrapper. Without it, rofi starts the packaged binary and the sandbox failure looks like a silent browser crash.
- **Brazo Settings** is in rofi, so the theme/wallpaper menu no longer needs a manually opened terminal.
- The Termux:X11 extra-keys bar is hidden by default (`showAdditionalKbd:false`).
  Use `termux-x11-preference showAdditionalKbd:true` to bring it back, or the
  three-finger swipe if your HyperOS gesture settings allow it.
- `dexMetaKeyCapture` and `filterOutWinkey` are enabled so Termux:X11 tries to
  keep system shortcuts and the Windows key away from Android.
- `Mod+Shift+Return` opens Xfce4-terminal explicitly; in llvmpipe safe mode
  `Mod+Enter` also uses Xfce4-terminal.

## Themes

```bash
brazo-theme --list
brazo-theme catppuccin
brazo-theme everforest
brazo-theme tokyo-night
brazo-theme daybreak
brazo-theme nightfall
brazo-theme --current
```

Themes write:

- `~/.config/awesome/brazo-theme.lua`
- `~/.config/kitty/brazo-theme.conf`
- `~/.config/rofi/brazo.rasi`
- `~/.config/brazo/Xresources`
- `~/.config/brazo/wallpaper` (when the theme has backgrounds)
- `~/.config/gtk-3.0/brazo-colors.css` and `gtk-4.0/brazo-colors.css`, imported by the GTK CSS; PCManFM, pavucontrol and other GTK apps follow the palette
- `~/.config/gtk-3.0/settings.ini` and `gtk-4.0/settings.ini` (dark/light preference, Adwaita, Papirus if installed, JetBrainsMono Nerd Font 11)

Kitty reloads on `SIGUSR1`; Awesome reloads with `Mod+Ctrl+r` if the live reload
does not fire. To add a theme, put it under `~/.config/brazo/themes/<name>/` with
a `colors.toml`.

---

## Dotfiles

The installer can clone `fervflow/dotfiles` or copy a local checkout. It runs:

```bash
DOTFILES_SKIP_DEPS=1 DOTFILES_NO_SUDO=1 \
  ./dotfiles --yes apply zsh bash-bridge prompt-omp mise terminal-kitty git
```

The base packages are installed first, so the dotfiles installer should not need
`sudo` inside proot. The `keyd` module is not applied; it cannot work under
proot/Android.

The default remote is `https://github.com/fervflow/dotfiles.git` on
`master`. If that branch is not pushed yet, push it or pass
`--dotfiles /path/to/dotfiles` (the installer copies a local checkout into the
guest). If you change the dotfiles repo, re-run:

```bash
./install.sh --profile lean --user yourname --skip-termux --skip-android --no-dev --yes
```

or, inside the guest:

```bash
cd ~/dotfiles
./dotfiles apply zsh bash-bridge prompt-omp mise terminal-kitty git
```

---

## Testing without a tablet

```bash
./tests/run.sh
```

The tests cover:

- argument parsing and help/version;
- Python theme generation for standard Omarchy themes and the named-ANSI
  Daybreak/Nightfall palettes;
- theme switching and pinned wallpapers through `brazo-theme`;
- optional catalog shape, category coverage and `brazo-packages --list`;
- Awesome rc.lua patching idempotence and old-block migration;
- shell syntax (`bash -n`);
- Python syntax (`py_compile`);
- a dry-run plan on a non-Termux host (`BRAZO_TEST_MODE=1`).

They use temporary directories and do not touch a real HOME.

---

## Safety

- `proot` is not a security sandbox. The Termux app sandbox is the boundary.
- `brazo-packages` runs as root through `proot-distro login --user root`; it
  installs only the catalog packages you select, but read the confirmation list.
- `--no-sandbox` for VS Code/Chromium is required under proot; understand the
  trade-off before storing secrets in the guest.
- `WRITE_SECURE_SETTINGS` is granted only to Termux:X11 for key interception.
- The installer backs up replaced files under `~/.local/state/brazo/backups/`.
- `--recreate` backs up the container before removing it.
- Back up before big changes:
  ```bash
  proot-distro backup --output ~/storage/downloads/brazo-$(date +%F).tar.gz brazo-debian
  ```

---

## Known limits

- Device is connected over adb; the first install and real package checks are the next step.
- No systemd inside the guest; do not install services that require it.
- 16 KB-page kernels are detected but not supported by every tool; check
  `getconf PAGESIZE`. The llama.cpp expert pager, for example, needs 4 KB.
- AUR source builds may fail at `fakeroot`; use `-bin` packages or the Debian
  profile. See [docs/aur-and-root.md](docs/aur-and-root.md) for the broker design
  and what Omnihome/BlackFireAlex do.
- Playwright uses Chromium; branded Chrome is not available on Linux arm64.
- Omarchy itself is not installed; only its palettes are used.
- The installer does not replace your `~/.config/awesome/rc.lua`; it patches it
  and keeps a backup. If you have a heavily customized config, review the diff.

---

## License

MIT for the installer and scripts. Vendored theme palettes keep their own
licenses: Omarchy themes are MIT; Daybreak/Nightfall are personal themes by fer.
