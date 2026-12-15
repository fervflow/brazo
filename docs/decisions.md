# Brazo decisions and rationale

This is the log of non-obvious choices in Brazo: what was chosen, why, what was
measured, and what a future maintainer should know before changing it. It is not
a setup guide; the commands live in [README.md](../README.md),
[docs/apps.md](apps.md) and [docs/troubleshooting.md](troubleshooting.md).

Last validated on the Redmi Pad 2 Pro (Adreno 810, Android 16, proot-distro)
on 2026-12-15: Debian testing install through the interactive wizard
(16m52s, 0 warnings), Debian testing + KGSL session, VS Code 1.151 and
Chromium 156 in-session, Playwright Chromium headless, optional dotfiles,
and a 12-round tunables A/B in the real Termux app under residual background
load. A clean idle-device baseline and a fresh Arch install were not run.

---

## Session model and input

### No root; run the guest with proot-distro

**Decision:** Android remains unrooted. The desktop is a Debian/Arch guest
inside Termux with `proot-distro`; package management that needs root runs
through `proot-distro login --user root`.

**Why:** Rooting the tablet is a larger security and warranty change than this
project needs. Termux already provides a normal Android app sandbox.

**Consequences:** proot translates syscalls in userspace. That is usable but
adds noticeable overhead to process startup and to applications that touch many
files. It is not a security boundary; see [docs/aur-and-root.md](aur-and-root.md).

### Debian testing is the default guest; Debian 13 and Arch stay explicit options

**Decision:** Fresh installs default to `--distro debian-testing`
(`debian:testing`, container `brazo-debian-testing`). `--distro debian` keeps
Debian 13 stable (`debian:trixie`) and `--distro arch` keeps Arch Linux ARM.
The wizard offers all three, with Debian testing first. The session config
stores `BRAZO_DISTRO_ID` and `BRAZO_DISTRO_FAMILY`; old configs that only have
`BRAZO_DISTRO_FAMILY` still load as their old selection.

**Why:** Debian 13's stable base has old toolchains and desktop libraries
(Node 20, Neovim 0.10, Mesa 25, fzf 0.60). Debian testing keeps apt and the
Debian family while delivering newer glibc/Mesa/GCC/Python/Node packages.
The KGSL overlay already has a `debian_testing` asset, and the apt package
catalog code is shared with stable.

**Consequence:** Testing is a semi-rolling development branch, not a supported
stable release: it freezes before the next Debian release and does not receive
the stable security team's full coverage. Current testing moves gdk-pixbuf to
glycin/bubblewrap; under current proot the loader's `bwrap --unshare-all`
fails and Awesome/GTK image loads error out. `start-awesome` therefore exports
`GLYCIN_DISABLE_SANDBOX=i-know-the-risks` by default (`session.env` can
override). Verified on the 2026-12-15 testing install: without it Awesome logged
`Failed to load ...submenu.png`; with it the warning is harmless and icons work.
Keep stable and Arch as fallbacks when testing regresses.

### Termux proot stays current and the session sets glibc tunables

**Decision:** The Termux phase upgrades only `proot`; preflight warns below
`5.1.107.104`. `start-awesome` exports
`GLIBC_TUNABLES=glibc.pthread.rseq=0:glibc.malloc.top_pad=16777216` unless
`session.env` already sets `GLIBC_TUNABLES`.

**Why:** `proot-distro` 5.11 passes a fake
`--kernel-release=6.17.0-PRoot-Distro`. Termux proot builds before
`5.1.107.104` (2026-12-02) trapped hot syscalls such as `futex`,
`epoll_pwait`, `fcntl` and `socket` when that fake release was newer than the
real kernel (6.1.157 on the reference tablet). Upstream commit `fcef73ee`
(2026-11-23) fixed the over-filtering. Independently, Android's app seccomp
policy blocks `rseq`, so every thread pays a `SIGSYS` stop unless glibc is told
to skip it; `glibc.malloc.top_pad` also cuts traced `brk` calls.

**Consequence:** These defaults reduce trap overhead only. They do not remove
proot's path/exec translation; native-userland work remains out of scope here.
The 2026-12-15 A/B ran inside the real Termux app (12 alternating rounds,
`MALLOC_ARENA_MAX=2`) but the tablet still had residual system load (~5 load
average, ~7.3 GB RAM used; not idle). Median `malloc`/`brk` for 1M × 64 B:
**90.4 ms with tunables vs 121.4 ms unset (~26% lower)**. Median `pthread
create+join`: **918 µs vs 945 µs (~3% lower, noisy)**. `stat`, `open` and
`fork+exec` showed no meaningful difference, as expected. A separate run via
`run-as` (outside the Termux app seccomp domain) gave only ~14% lower `malloc`
and no thread gain, so it is not a valid `rseq` measurement; use the real
Termux app for this A/B. Keep the defaults as low-risk wins and repeat on an
idle tablet for absolute baselines. Export a different `GLIBC_TUNABLES` in
`~/.config/brazo/session.env` to override them.

### Left Alt is the window-manager modifier (`Mod1`)

**Decision:** Awesome uses left Alt, not Super.

**Why:** Android keeps the Super/Windows shortcuts. Using Super in X11 steals
or conflicts with system gestures. Left Alt is available and works with the
on-screen keyboard and hardware keyboards.

**Consequences:** `Alt+d` is claimed by HyperOS for its keyboard panel before X11
sees it, even though Awesome binds it. `Alt+r` is the reliable rofi binding.
Both stay bound because some HyperOS builds/configuration may let `Alt+d` through.

### The extra-keys bar is hidden manually

**Decision:** `showAdditionalKbd=false` by default. It is toggled with
`termux-x11-preference` or the three-finger gesture.

**Why:** Stock Termux:X11 has no "hide only when a hardware keyboard is
connected" setting. Keeping it visible wastes screen space on a tablet with a
keyboard.

**Consequence:** On-screen-only use requires turning it back on manually.

### One Brazo session, with a lock

**Decision:** Tapping **Brazo** while a session is alive foregrounds
Termux:X11; it does not start a second proot/X server. A startup lock prevents
two rapid taps from racing. **Brazo-Stop** is the clean shutdown path.

**Why:** Duplicate proot/X sessions consumed memory and produced confusing
window/display behavior. Recent Termux:X11 may use an abstract X socket, so the
launcher checks the X process rather than requiring a socket file.

**Known limitation:** Termux:Widget creates a short-lived terminal tab for every
tap even when the script exits immediately. Fixing that needs a different widget
mechanism (Termux:Tasker or similar), which is deferred.

---

## Terminals and graphics

### Kitty is the default terminal; Xfce4-terminal is the safe fallback

**Decision:** `kitty` is the default, `xfce4-terminal` is the fallback used by
`Brazo-SAFE` and when Kitty cannot be trusted. Alacritty is optional only.

**Why:** Kitty has tabs, images, ligatures and good touch scrolling, and its
startup cost is acceptable on the tablet. Xfce4-terminal is a conservative
fallback for broken GPU/GL sessions. Alacritty adds no tabs and would need
another configuration layer, so it is not a profile default.

### Kitty runs through a softpipe wrapper on llvmpipe

**Decision:** `/usr/local/bin/kitty` and `~/.local/bin/kitty` are a wrapper that
sets `GALLIUM_DRIVER=softpipe` and `LIBGL_ALWAYS_SOFTWARE=1` unless the session
is KGSL or the caller explicitly sets `MESA_LOADER_DRIVER_OVERRIDE=kgsl`.

**Why:** On stock Debian Mesa/llvmpipe under proot, Kitty (and upstream Kitty)
died with `Illegal instruction` immediately after creating its window. Kitty
worked when Mesa used **softpipe**. This is a llvmpipe JIT/proot compatibility
problem, not a Kitty configuration problem.

**Consequence:** In a KGSL session the wrapper steps aside and Kitty uses the
normal Freedreno path. In `Brazo-SAFE`/llvmpipe the wrapper prevents the SIGILL.
Removing the wrapper would reintroduce the crash in software sessions.

### GPU mode is decided once, in `start-awesome`

**Decision:** `GPU_MODE=auto` checks `/dev/kgsl-3d0`, runs `glxinfo` with
`MESA_LOADER_DRIVER_OVERRIDE=kgsl`, and selects KGSL only when the renderer
mentions Freedreno/Adreno/FD810. Otherwise it selects swrast/llvmpipe. If
Awesome exits non-zero within 15 seconds in KGSL mode, the session retries once
in software.

**Why:** A single decision point is easier to debug and prevents later launchers
from making a different GPU choice. The timed retry covers the common case where
the X server survives but the WM/compositor stack cannot.

**Consequence:** `$XDG_RUNTIME_DIR/gpu-mode` and `~/brazo-session.log` are the
source of truth for what actually happened. `Brazo-SAFE` bypasses the decision.

### The lfdevs Mesa overlay is used for KGSL

**Decision:** Stock Debian Mesa is replaced with the pinned lfdevs
`mesa-for-android-container` build (currently
`mesa-27.0.0-devel-20261129-r1`) when KGSL acceleration is wanted. It is
available as **Brazo-Packages → system → Mesa KGSL overlay** and through
`brazo-mesa --install`.

**Why:** Debian Mesa 25 has no KGSL backend. The kernel exposes
`/dev/kgsl-3d0`, but Freedreno/Turnip cannot use it through the normal DRM path
under proot. The overlay adds the KGSL backend. Without it, `GPU_MODE=auto`
always falls back to llvmpipe even on a capable Adreno GPU.

**Measured:** With the overlay, `glxinfo` reports `Adreno (TM) 810` and
`Accelerated: yes`. At the same glmark2 stage: roughly 170–180 FPS on KGSL
versus roughly 65 FPS on llvmpipe.

**Trade-offs and maintenance:**

- The release is a pinned **development** Mesa build. It is checksum-verified
  and pinned for reproducibility, not because it is a stable distro package.
- It is extracted directly under `/usr`, so a future Debian Mesa upgrade may
  overwrite it. Re-run `brazo-mesa --install` after such an upgrade.
- `brazo-mesa --remove` deletes the recorded overlay files and reinstalls the
  distro Mesa packages. This path was tested on the tablet.
- The overlay is only offered when `/dev/kgsl-3d0` exists and `brazo-mesa` is
  installed.

**Testing note (2026-12-15):** with the `debian_testing` overlay, `glxinfo`
reports `Adreno (TM) 810`, Mesa 27.0.0 and `Accelerated: yes`, and Kitty/Xfce4
windows render. `picom` 13's `xrender` backend turns the root background black
in KGSL mode (its `glx` backend exits), so `apply_kgsl` defaults `BRAZO_PICOM=0`;
shadows/transparency are off unless overridden in `session.env`.

### The tablet runs at 1600x1024

**Decision:** The validated tablet session uses 1600x1024. The installer default
remains 1920x1200 because it gives more workspace and other devices may prefer it.

**Why:** 1600x1024 is about 29% fewer pixels than 1920x1200 and looks good on the
12-inch panel, reducing presentation/compositing work in both llvmpipe and KGSL
sessions. Termux:X11 only accepts a fixed list of exact resolutions; 1600x1024
is on that list.

**How to change:** Set `termux-x11-preference "displayResolutionExact:WxH"` and
restart Brazo (stop and start separately). The preference is applied by
Termux:X11, not the launcher.

---

## Application launchers

### Rofi icons are disabled and desktop comments are shown

**Decision:** `show-icons: false`, `drun-match-fields` includes `comment`, and
`drun-display-format` shows `{name}` plus a small `{comment}`.

**Why:** Rofi's icon lookup was the dominant launch cost under proot. Measured
on the tablet:

| Rofi drun mode | Cold/warm launch |
|---|---|
| Icons enabled | ~3.4–3.5 s |
| Icons disabled | ~1.2 s |
| Desktop cache | ~1.2 s (no measurable gain) |

The remaining ~1.2 s is process/font/theme startup under proot. The desktop
cache option did not justify its staleness risk.

**Consequence:** The launcher is text-first but still informative because every
entry shows its desktop comment. Re-enabling icons brings the multi-second delay
back. The Awesome keybinding must not pass `-show-icons`, or it overrides the
config.

### VS Code has one wrapper and one desktop entry

**Decision:** `/home/<user>/.local/bin/code` is a wrapper that adds
`--no-sandbox --disable-dev-shm-usage --password-store=basic` and normally
`--disable-gpu`. The user-level `com.microsoft.VSCode.desktop` shadows the
packaged entry and runs that wrapper. The old `code.desktop` is removed.

**Why:** Electron's sandbox cannot work under proot. The packaged desktop entry
runs `/usr/share/code/code` without `--no-sandbox`, which fails. VS Code also
installed `com.microsoft.VSCode.desktop`, while Brazo wrote `code.desktop`;
rofi showed both as "Visual Studio Code" with no way to tell them apart.

**Consequence:** Rofi shows one VS Code entry, and it uses the wrapper. The
`StartupWMClass=com.microsoft.VSCode` matches the real window class. The hidden
URL-handler entry also uses the wrapper so `vscode://` links work. The raw
binary is not the supported launch path.

### Helium has a proot wrapper and its own desktop entry

**Decision:** `/usr/local/bin/helium` adds `--no-sandbox` and
`--disable-dev-shm-usage`; it adds `--disable-gpu` only when the session is not
KGSL. `~/.local/share/applications/helium.desktop` points at that wrapper.

**Why:** The packaged Helium/Chromium launcher has no proot-safe flags. Clicking
it from rofi produced a spinner and no window because the Chromium sandbox could
not start. Running the same binary with `--no-sandbox` opened Helium normally.

**Consequence:** The `--no-sandbox` warning bar is expected under proot. On KGSL
the wrapper keeps GPU enabled; in llvmpipe/safe sessions it disables Chromium's
GPU process, which is unstable there. Helium is beta software; user data stays
in the home directory and is not touched by uninstall.

### Chromium also has a proot wrapper

**Decision:** `chromium-wrapper` is installed to `/usr/local/bin/chromium` and
`~/.local/bin/chromium`; installing Chromium from `brazo-packages` also writes a
user-level `chromium.desktop` that runs the wrapper. It passes `--no-sandbox
--disable-dev-shm-usage`, and `--disable-gpu` outside KGSL.

**Why:** The Debian testing package installs `/usr/bin/chromium` and a desktop
entry pointing straight at it. Launching that entry under proot died with
`Trace/breakpoint trap` and `zygote_linux.cc: write: Broken pipe`. The wrapper
opens Chromium 156 with the session's KGSL GPU path. The no-sandbox warning bar
is expected, as with Helium and VS Code.

**Consequence:** Removal deletes the wrapper, user desktop entry and manifest
entry while keeping `~/.config/chromium` and `~/.cache/chromium` user data.

### The root package menu is a Termux shortcut; Settings is a desktop entry

**Decision:** **Brazo-Packages** is a Termux:Widget shortcut that enters the
guest as root with `proot-distro login --user root` and runs
`/usr/local/bin/brazo-packages`. **Brazo Settings** is a guest desktop entry
(`xfce4-terminal -e brazo-settings`) so rofi can launch it as the desktop user.

**Why:** `sudo` and setuid helpers are unreliable in a proot guest, so a guest
desktop entry for package management would either fail or ask for a password.
The Termux side can enter as root without a guest privilege escalation. The
theme/wallpaper picker is an fzf TUI, so it needs a terminal; a desktop entry
with `xfce4-terminal -e` makes it visible in rofi without adding a GUI toolkit.

**Consequence:** Package installs are deliberately not bound to an Awesome key.
`brazo-packages` refuses to run as a normal user. The Settings entry runs as the
desktop user and can switch the theme without root.

### PCManFM is the file manager and pavucontrol (GTK) is the mixer

**Decision:** PCManFM is the base file manager; `pavucontrol` is the base audio
mixer. `pavucontrol-qt` is not used.

**Why:** PCManFM is small and fast enough for the base desktop. The GTK
pavucontrol reuses the same GTK palette files as PCManFM; the Qt version would
need a second theming path for no functional gain on this PulseAudio-over-TCP
setup.

---

## Packages, themes and removals

### `lean` and `toolchain` only; no editor/browser/media defaults

**Decision:** Profiles are `lean` and `toolchain`. Editors, browsers, media players,
document viewers and image viewers are never profile defaults; they are chosen
through `brazo-packages`. The `full` profile was removed.

**Why:** The target workflow changes over time and the tablet's storage/CPU
budget matters. A lean base plus an explicit catalog avoids installing a second
editor/browser the user does not want. VS Code, Node, Playwright and opencode
remain the explicit `toolchain` target, but VS Code itself is still a catalog choice.

### `brazo-packages` opens on Install/Remove/Quit with back navigation

**Decision:** The TUI starts with a mode menu. `Esc` walks back one level;
quitting asks for confirmation. Removal is part of the same menu, not a hidden
flag (though `--remove` still jumps straight to the removal categories).

**Why:** The old one-way menu exited the whole program when the user pressed
`Esc` inside a category, and removal was not discoverable. Removal also needed a
confirmation after showing what would happen.

### Removal purges package files and Brazo-created files, but keeps user data

**Decision:** Debian removal uses `apt-get purge --auto-remove`; Arch uses
`pacman -Rns`. The confirmation shows package/dependency counts, file counts,
config files, shared files kept by other packages, Brazo-created wrappers and
desktop entries, and the user data that will be kept. External installers record
their out-of-package files under `/usr/local/share/brazo/manifests/<id>.list`.

**Why:** `apt-get remove` leaves configuration behind, which made "uninstall"
incomplete. Wrappers, desktop entries and Helium's vendor apt source are not
owned by dpkg, so the package manager alone cannot clean them. Deleting home
directories by default is too dangerous; the user can remove configuration
manually if they want a completely clean slate.

**Consequence:** The catalog never includes the lean base packages, so
`brazo-packages --remove` cannot remove PCManFM, pavucontrol, Kitty or
Xfce4-terminal by accident. Removing Mesa is special: `brazo-mesa --remove`
reinstalls the distro Mesa packages instead of leaving the guest without GL.

### Six themes with generated GTK/rofi/kitty/Awesome palettes

**Decision:** Six themes live in `payload/themes`; `theme-to-awesome.py`
generates Awesome, kitty, rofi, GTK3/GTK4 and Xresources colors from one palette.
A global wallpaper pin is accepted for now.

**Why:** One palette source keeps every app consistent, including PCManFM and
pavucontrol. Per-theme wallpapers are deferred because the current pin behavior
is enough and avoids copying the same wallpaper six times.

### External installers are automated only where the vendor supports ARM64

**Decision:** VS Code and Debian Helium are automated; the lfdevs Mesa overlay
is automated as a system catalog entry. Arch Helium, opencode and other external
entries print a hint. The AUR/fake-root broker is deferred.

**Why:** Pretending to install an AUR package without an AUR helper or fake root
would be misleading. The broker design is documented separately in
[docs/aur-and-root.md](aur-and-root.md).

---

## Project boundary and installer UI

### Profiles are `lean` and `toolchain`; `dev` is an alias only

**Decision:** The two profiles are `lean` and `toolchain`. The old `dev` name and
`--no-dev` remain accepted as deprecated aliases so old commands keep working;
they map to `toolchain` and `--no-toolchain` with a warning.

**Why:** “dev” made brazo sound like it owns the user’s development environment.
Dotfiles is the portable user layer; brazo’s profile only provisions the tablet’s
toolchain baseline (mise, global Node/Python/pnpm, Playwright, opencode).

### The wizard is a front-end; flags remain canonical

**Decision:** On a TTY, `./install.sh` opens a six-screen wizard. Every value is
editable, preselected from detection/existing state/saved answers, and shown in a
review before changes. Flags seed the wizard. `--yes`, `--no-tui` and non-TTY
input bypass it. Automatic answers are stored in `answers.env`; destructive
toggles are not persisted.

**Why:** Passing a dozen flags was the main first-run friction. A front-end over
the same variables keeps automation and tests intact. `gum` is the primary
backend because it gives inputs, confirms and menus in one small Termux package;
the plain backend keeps the installer usable without it. On Termux, `libtermux-exec`'s
`LD_PRELOAD` mangles gum's argv under bash, so gum is launched through
`/system/bin/env -u LD_PRELOAD`; a `--version` self-check falls back to plain if
that still fails.

### The wizard never offers an app checklist

**Decision:** App choice stays in `brazo-packages`. The wizard only configures the
platform and the user-layer toggle.

**Why:** The lean/toolchain invariant is that editors, browsers and media/docs
apps are never profile defaults. An installer checklist would blur that and make
the first boot heavier.

### Dotfiles is an optional post-install step, off by default

**Decision:** The core install is seven platform phases; dotfiles is never one of
them and is off by default. `--with-dotfiles` (or the wizard checkbox) runs it
after `Verify` with its own `Optional post-install: dotfiles` header.
`--dotfiles-only` runs just that step later against an existing container. A
failed dotfiles step leaves brazo installed and reports the user layer “needs
attention”. The `toolchain` phase installs mise and the global runtimes; when
dotfiles runs later, its `mise` module detects the existing binary and records
it.

**Why:** dotfiles is a separate user layer, not part of brazo’s platform claim.
Running it in the middle coupled brazo’s toolchain phase to dotfiles and tied
platform verification to user configuration. Default-off keeps brazo’s promise
platform-only; the post-install step remains convenient when wanted.

### Dotfiles are cloned or reused, never vendored or deleted

**Decision:** brazo clones `fervflow/dotfiles` into `~/dotfiles` when missing and
reuses an existing checkout. `--dotfiles-update` runs `git pull --ff-only` only
on a clean tree. Local checkouts are staged as a Git bundle where possible. The
full contract is [dotfiles-contract.md](dotfiles-contract.md).

**Why:** Dotfiles is a separate project. The old `rm -rf ~/dotfiles` made guest
edits disposable and broke the symlinks the user layer had just created. A
one-way Git dependency keeps each project independently usable.

### brazo owns palette fragments; dotfiles owns personal settings

**Decision:** brazo generates Kitty color keys and, only when Alacritty is
installed or `~/.config/alacritty` exists, `~/.config/alacritty/theme.toml`.
Dotfiles’ `terminal-kitty` and `terminal-alacritty` modules own typography,
opacity, cursor shape, personal imports and Git/shell config. The prompt uses
ANSI named colors so it follows the platform palette.

**Why:** This is the terminal-version of the platform/delta rule. It avoids two
theme engines while keeping dotfiles portable to Omarchy, where Omarchy owns the
palette fragments. WezTerm/Ghostty stay unthemed/manual until an adapter exists.

---

## Testing and operations

- The desktop session's `PATH` and `.bashrc` include `~/.local/share/mise/shims`
  so the toolchain phase's Node, npm/npx, pnpm and Python work without the
  optional dotfiles activation.
- The non-device suite (currently 241 tests) covers argument parsing, the
  `dev` alias, non-TTY wizard bypass, dotfiles default-off/post-install
  placement, `--with-dotfiles`, `--dotfiles-only`, theme generation (including
  conditional Alacritty fragments), the catalog shape, Awesome patching
  idempotence, shell/Python syntax and the package-menu decisions. It uses temporary
  directories and always passes `--no-tui` for install runs.
- Device tests are still required for GPU, browser and Electron behavior; those
  are the checks documented above.
- The session log is `~/brazo-session.log`; the chosen GPU mode is in
  `$XDG_RUNTIME_DIR/gpu-mode`.
- `brazo-packages` caches the installed-package list for the duration of one
  menu session. Invalidate it after any install/remove so counts refresh.
- `termux-x11-preference` must not be run in the same shell command as the old
  broad `pkill -f termux-x11`; `brazo-stop` now matches the running X server
  argument instead.

## Known limits and deferred work

- Proot process startup remains slow for Electron/Chromium. GPU acceleration
  fixes rendering, not cold process startup. The proot upgrade and session
  glibc tunables cut some traps; they do not remove path/exec translation.
- The KGSL Mesa overlay is a development build and can be overwritten by distro
  upgrades; re-run `brazo-mesa --install`.
- Termux:Widget still creates a short-lived terminal tab per tap.
- Termux:X11 has no automatic extra-keys hiding based on hardware keyboard.
- AUR/fake-root brokering and a true single-tab widget are deferred.
- Per-theme wallpapers are replaced by the current global wallpaper pin.

## Changing a decision

If you change one of these choices, update this file with the new reason and
measurement, then update the related docs and tests. The goal is that the next
session does not have to rediscover why a wrapper or fallback exists.
