# brazo

**A lean Linux development desktop for unrooted Android tablets.**

`brazo` installs and configures Termux + Termux:X11 + proot + AwesomeWM, with a
Debian testing (default), Debian 13 stable or Arch Linux ARM guest, an automatic llvmpipe/KGSL GPU policy, your
dotfiles, and an optional Omarchy-inspired theme pack.

**Boundary:** brazo owns the platform — Android, Termux, proot, X11, the desktop
and its theme. The separate `fervflow/dotfiles` project owns the portable user
delta — shell, prompt, Git and personal terminal settings. The exact interface is
[docs/dotfiles-contract.md](docs/dotfiles-contract.md).

It is the automated implementation of
[the guide](../linux-on-android-common.md). It is designed for a Redmi Pad 2 Pro
(Snapdragon 7s Gen 4, Adreno 810, 8 GB, Android 16), but the code is not
device-specific.

> Status: **clean Debian testing install via the interactive wizard validated on
> the tablet (2026-12-15).** The default install completed in 16m 52s with 0
> warnings. KGSL (`Adreno 810`, Mesa 27), Awesome, Kitty/Xfce4, VS Code 1.151,
> Chromium 156, Playwright Chromium headless and optional dotfiles were
> smoke-tested. The tunables A/B was run in the real Termux app but the tablet
> was not idle; a clean idle-device baseline, a fresh Arch install and the
> remaining catalog apps are still pending.

---

## Quick start

On the tablet, in Termux (GitHub build), clone the repository with SSH or HTTPS:

```bash
pkg install -y git

# SSH
git clone git@github.com:fervflow/brazo.git ~/brazo
# or HTTPS
git clone https://github.com/fervflow/brazo.git ~/brazo

cd ~/brazo
./install.sh
```

`./install.sh` opens the interactive wizard. Every value is preselected from
the device, the existing container, your last install, or the flags you pass;
nothing is installed until the review screen is confirmed. Choose **Dry run**
there to see the plan without changing anything.

The wizard uses `gum` when available. If it is missing, the installer installs
it from Termux or falls back to a plain numbered wizard. For automation:

```bash
./install.sh --no-tui --yes --profile toolchain --user yourname
```

After it finishes:

1. Add the **Termux:Widget** to the home screen.
2. Tap **Brazo**.
3. Use **Brazo-SAFE** if KGSL is unstable.
4. Tap **Brazo-Stop** to stop the session.
5. Tap **Brazo-Packages** or **Brazo-Settings** for the optional app and theme menus.

The installer is safe to re-run. It reuses an existing container unless you choose
**Recreate**, backs up replaced files, reuses an existing `~/dotfiles` checkout
when the optional post-install dotfiles step is enabled, and writes state under
`~/.local/state/brazo/`.

---

## What it installs

| Layer | Default |
|---|---|
| Termux packages | `x11-repo`, `termux-x11-nightly`, `proot-distro`, `pulseaudio`, git/curl tools |
| Android | phantom-process global setting and `WRITE_SECURE_SETTINGS` via adb (when available) |
| Guest | Debian testing `debian:testing` (default), Debian 13 `debian:trixie`, or Arch Linux ARM from the official tarball |
| User | guessed/editable in the wizard (`--user` for automation); sudoers entry for guest admin |
| X11 | AwesomeWM, picom, rofi, Kitty, xfce4-terminal, fonts, Nerd Font |
| GPU | `auto` → KGSL if a preflight passes, else llvmpipe; one retry in software |
| Shell | Optional post-install: `fervflow/dotfiles` layered installer (off by default; `--with-dotfiles`) |
| Toolchain | mise, Playwright Chromium, opencode (profile `toolchain`) |
| Theme | Catppuccin by default; GTK, Awesome, kitty and rofi colors; switch with `brazo-theme` or `brazo-settings` |
| Launcher | Termux:Widget scripts `Brazo`, `Brazo-SAFE`, `Brazo-Stop`, `Brazo-Packages`, `Brazo-Settings` |

Profiles:

- `lean` — X11 + Awesome + terminal + shell + git. Base desktop apps
  (PCManFM, pavucontrol, rofi, picom, Kitty and xfce4-terminal) are included.
  No editor, browser, media player or document/image viewer.
- `toolchain` — lean + mise + Playwright Chromium + opencode. No editor, browser,
  media player or document/image viewer.

Editor, browser, media, document and image apps are **never profile defaults**.
Use `brazo-packages` after the first boot. VS Code and Helium are automated
external installers; the rest are repository packages. See
[docs/apps.md](docs/apps.md) for the comparison and recommendations.

---

## Options

```text
--distro debian-testing|debian|arch
                          Guest distribution (default: debian-testing)
--name NAME               Container name (default: brazo-debian-testing /
                          brazo-debian / brazo-arch)
--user NAME               Guest Linux user (default: guessed, editable)
--profile lean|toolchain  Package/tool profile (default: toolchain)
--gpu auto|kgsl|llvmpipe  Initial GPU policy (default: auto)
--resolution WxH          X root (default: 1920x1200)
--dpi N                   X11 DPI (default: 120)
--theme NAME              Initial palette (default: catppuccin)
--dotfiles PATH|URL|auto  Source for the optional post-install step
--dotfiles-branch NAME    Branch or tag for a remote clone
--dotfiles-update         git pull --ff-only an existing clean checkout
--with-dotfiles           Run the optional dotfiles step after brazo is installed
--dotfiles-only           Only run the optional dotfiles step (brazo must exist)
--no-dotfiles             Explicitly disable the dotfiles step (default)
--no-toolchain            Skip mise, Playwright and opencode
--skip-storage            Skip termux-setup-storage
--skip-termux             Assume Termux packages are installed
--skip-android            Do not use adb
--adb-serial SERIAL       Pick one adb device
--recreate                Back up and replace an existing brazo container
--tui                     Force the interactive wizard
--no-tui                  Disable the wizard (automation and tests)
--tui-backend gum|plain   Prompt backend (default: auto)
-n, --dry-run             Print actions, change nothing
-y, --yes                 Answer yes to prompts and skip the wizard
    --force               Back up and replace conflicting files
    --verbose             Print commands
    --no-color            Disable colors
```

Flags seed the wizard. `--yes`, `--no-tui`, and a non-TTY stdin bypass it and
use the flags and detected defaults directly.

Examples:

```bash
./install.sh
./install.sh --distro debian --profile lean   # Debian 13 stable
./install.sh --distro arch --profile lean     # Arch Linux ARM
./install.sh --dry-run
./install.sh --with-dotfiles
./install.sh --dotfiles-only
./install.sh --no-tui --yes --user yourname --with-dotfiles --dotfiles /home/fer/Projects/dotfiles
./install.sh --no-tui --yes --user yourname --recreate
```

`dev` and `--no-dev` remain accepted as deprecated aliases for `toolchain` and
`--no-toolchain`.

---

## Interactive wizard

The wizard has six grouped screens:

1. **Environment** — Termux, architecture, Android API, page size, free space,
   Termux:X11, Termux:Widget, KGSL, proot-distro and adb status.
2. **System** — distribution, profile, guest user and container.
3. **Display & appearance** — GPU policy, resolution, DPI and theme.
4. **Dotfiles** — optional post-install step, off by default; source, branch and
   optional `git pull --ff-only`. It is visibly separate from the core phases
   and runs only after brazo is installed and verified.
5. **Options** — storage, adb, recreate, force, dry run, verbose, skip Termux.
6. **Review** — every choice and warning, then install or show the dry-run plan.

Defaults come from detection, an existing container, the current
`~/.config/brazo/config`, and the last saved answers. The answers file is
`~/.local/state/brazo/answers.env`; destructive choices such as recreate, force,
dry run and verbose are never persisted. See [docs/tui.md](docs/tui.md) for the
screen map, keys and backend behavior.

Progress is line-based so package-manager output stays visible. The seven core
platform phases show their number, result and elapsed time; warnings are counted
in the final summary. The optional dotfiles step runs after `Verify` and is
labelled `Optional post-install: dotfiles`; it is not included in the `[n/7]`
count. The full transcript is written to
`~/.local/state/brazo/logs/install-<time>.log`.

The installer never adds an app checklist. Editor, browser, media, document and
image apps remain post-install choices in `brazo-packages`.

---

## How it works

```
install.sh
  lib/args.sh        parse options, defaults, saved answers and validation
  lib/detect.sh      Termux/Android/arch/page size/KGSL/proot-distro/dotfiles
  lib/tui.sh         gum/plain widgets, palette, symbols and layout
  lib/wizard.sh      six-screen wizard, review and answer persistence
  lib/phases.sh      preflight -> Termux -> adb -> distro -> guest
                     -> toolchain -> launcher -> verify
                     (then optional post-install dotfiles)
  payload/termux/    Brazo, Brazo-SAFE, Brazo-Stop, Brazo-Packages, Brazo-Settings
  payload/guest/     setup, start-awesome, brazo-theme, settings, packages, doctor, toolchain
  payload/themes/    Catppuccin, Latte, Everforest, Tokyo Night, Daybreak, Nightfall
```

Non-obvious choices — wrapper launchers, rofi icons, KGSL/Mesa, removal policy,
resolution and Termux:X11 limits — are recorded with their measurements in
[docs/decisions.md](docs/decisions.md). Read that before changing a launcher or
fallback, so the reason does not have to be rediscovered.

The guest setup is split so a failure is easy to locate:

- `setup-debian.sh` / `setup-arch.sh` — packages, user, locale.
- `setup-common.sh` — Awesome, kitty, rofi, picom, themes, Xresources.
- `toolchain.sh` — mise/Node/Python/pnpm, Playwright, opencode (run as the user).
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

## Session performance defaults

- The installer upgrades `proot` to at least `5.1.107.104`. Older builds trap
  hot syscalls (`futex`, `epoll_pwait`, `fcntl`, `socket`, …) because
  `proot-distro` passes a fake `6.17.0` kernel release while the tablet kernel is
  older. Preflight warns if it finds an old version; `--skip-termux` skips the
  automatic upgrade.
- `start-awesome` exports
  `GLIBC_TUNABLES=glibc.pthread.rseq=0:glibc.malloc.top_pad=16777216` by default.
  This avoids a blocked-`rseq` trap per thread and reduces traced heap-growth
  calls. It applies to the desktop session and everything launched from it.
  Export a different value in `~/.config/brazo/session.env` to override it.
- On Debian testing (default), `start-awesome` also exports
  `GLYCIN_DISABLE_SANDBOX=i-know-the-risks`. Debian testing's gdk-pixbuf loads
  images through glycin; its bubblewrap sandbox fails under proot and breaks
  Awesome icons/menus. Override in `session.env` if testing a fix.
- In KGSL mode picom is off by default because picom 13's xrender backend
  paints the root black on the testing overlay. Set `BRAZO_PICOM=1` in
  `session.env` only if you have verified compositing works.
- Keep the rootfs and projects in Termux private storage (`~`), not on
  `/sdcard`: shared storage goes through Android FUSE and makes proot file work
  much slower.
- Rofi icons stay off and the KGSL overlay handles rendering. These defaults
  reduce overhead but do not make proot free; Electron/Chromium startup and
  path-heavy workloads remain slower than native Linux.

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
- Chromium and Helium run through proot wrappers that add the sandbox flags; their user desktop entries point at the wrappers. Without this, rofi starts the packaged binaries and the sandbox failure looks like a silent browser crash.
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
- `~/.config/alacritty/theme.toml`, only when Alacritty is installed or its
  config directory exists. Dotfiles’ `terminal-alacritty` module imports this
  palette; brazo never owns the personal Alacritty settings. WezTerm and Ghostty
  remain unthemed/manual unless an adapter is added.

If you install Alacritty later from `brazo-packages`, reapply the current theme
with `brazo-theme --current` or `brazo-settings` to generate its fragment. Kitty
reloads on `SIGUSR1`; Awesome reloads with `Mod+Ctrl+r` if the live reload does
not fire. To add a theme, put it under `~/.config/brazo/themes/<name>/` with a
`colors.toml`.

---

## Dotfiles (optional post-install)

Brazo consumes `fervflow/dotfiles` as an external Git repository. It never vendors
or copies the source into this repository. Dotfiles is **off by default** and is
never one of the core platform phases.

- `./install.sh --with-dotfiles` or the wizard checkbox runs it **after**
  brazo is installed and verified.
- `./install.sh --dotfiles-only` runs only the user-layer step later against an
  existing brazo container.
- `--dotfiles PATH|URL|auto` selects the source; it does not enable the step.
- A failed dotfiles step leaves brazo installed and reports “needs attention”.

- Remote source: `https://github.com/fervflow/dotfiles.git`, branch/tag `master`.
- Target: `~/dotfiles`.
- If `~/dotfiles` is missing, it is cloned with `git clone --depth 1`.
- If it exists and is a Git checkout, it is **reused, not deleted**. Choose
  **Update checkout** (or pass `--dotfiles-update`) to run `git pull --ff-only`
  only when the tree is clean.
- If it exists but is not a Git checkout, brazo warns and uses it as-is.
- A local source path is staged as a Git bundle when possible, so development
  checkouts also become a real clone in the guest.
- The applied commit is printed and written to the install log.

The base packages are installed first, so the dotfiles installer does not need
`sudo` inside proot. The `keyd` module is not applied; it cannot work under
proot/Android.

The canonical module list and file-ownership rules are in
[docs/dotfiles-contract.md](docs/dotfiles-contract.md). The modules are:

```bash
DOTFILES_SKIP_DEPS=1 DOTFILES_NO_SUDO=1 \
  ./dotfiles --yes apply zsh bash-bridge prompt-omp terminal-kitty git
```

With the `toolchain` profile, `mise` is added to that list. brazo’s toolchain
phase installs the mise binary and the global runtimes (Node/Python/pnpm,
Playwright, opencode); when the optional dotfiles step runs later, its `mise`
module detects the existing binary and records it.

To run only the user layer later against the installed brazo container:

```bash
./install.sh --dotfiles-only
```

or, inside the guest:

```bash
cd ~/dotfiles
./dotfiles apply zsh bash-bridge prompt-omp terminal-kitty git
```

---

## Testing without a tablet

```bash
./tests/run.sh
```

The tests cover:

- argument parsing, help/version and the `dev` → `toolchain` alias;
- the non-TTY `--no-tui` path, default guest-user guessing and validation;
- dotfiles default-off, `--with-dotfiles`, `--dotfiles-only`, and the post-install
  placement after the seven core phases;
- Python theme generation for standard Omarchy themes and the named-ANSI
  Daybreak/Nightfall palettes;
- conditional Kitty/Alacritty color fragments for installed terminals;
- theme switching and pinned wallpapers through `brazo-theme`;
- optional catalog shape, category coverage and `brazo-packages --list`;
- Awesome rc.lua patching idempotence and old-block migration;
- shell syntax (`bash -n`);
- Python syntax (`py_compile`);
- a dry-run plan on a non-Termux host (`BRAZO_TEST_MODE=1`).

The TUI itself is exercised manually on a TTY; automated tests always pass
`--no-tui`. They use temporary directories and do not touch a real HOME.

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
- `~/dotfiles` is cloned or reused, never deleted. `--dotfiles-update` only runs
  when the checkout is clean.
- Installer logs are under `~/.local/state/brazo/logs/`; saved wizard answers
  are in `~/.local/state/brazo/answers.env` and never include destructive
  choices. Delete that file to reset the wizard defaults.
- Back up before big changes:
  ```bash
  proot-distro backup --output ~/storage/downloads/brazo-$(date +%F).tar.gz brazo-debian-testing
  ```

---

## Known limits

- Debian testing install, KGSL overlay, optional apps, dotfiles and the
  tunables A/B have been tested on the tablet (2026-12-15; the A/B tablet was
  not idle). Still pending: a fresh Arch install, a clean idle baseline and
  broader catalog coverage. Use `--tui-backend plain` if a gum version renders
  badly.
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
