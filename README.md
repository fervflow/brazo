# slate

**A lean Linux development desktop for unrooted Android tablets.**

`slate` installs and configures Termux + Termux:X11 + proot + AwesomeWM, with a
Debian 13 or Arch Linux ARM guest, an automatic llvmpipe/KGSL GPU policy, your
dotfiles, and an optional Omarchy-inspired theme pack.

It is the automated implementation of
[the guide](../linux-on-android-common.md). It is designed for a Redmi Pad 2 Pro
(Snapdragon 7s Gen 4, Adreno 810, 8 GB, Android 16), but the code is not
device-specific.

> Status: **developed without a device round.** The installer plan, shell syntax,
> theme generator, Awesome patcher and non-device tests are exercised locally.
> The first real install should be treated as a test run. Use `--dry-run`, keep a
> `proot-distro backup`, and expect to adjust a package name or two.

---

## Quick start

Create your own remote once (optional):

```bash
cd slate
git remote add origin git@github.com:<you>/slate.git
git push -u origin main
```

On the tablet, in Termux (GitHub build):

```bash
pkg install -y git
git clone <your-slate-remote> ~/slate
cd ~/slate

./install.sh --dry-run --user yourname
./install.sh --distro debian --user yourname
```

After it finishes:

1. Add the **Termux:Widget** to the home screen.
2. Tap **Slate**.
3. Use **Slate-SAFE** if KGSL is unstable.
4. Tap **Slate-Stop** to stop the session.
5. Tap **Slate-Packages** or **Slate-Settings** for the optional app and theme menus.

The installer is safe to re-run. It reuses an existing container unless you pass
`--recreate`, backs up replaced files, and writes a state directory at
`~/.local/state/slate/`.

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
| Dev | mise, Playwright Chromium, opencode (profile `dev`/`full`); VS Code only in `full` |
| Theme | Catppuccin by default; switch with `slate-theme` or `slate-settings` |
| Launcher | Termux:Widget scripts `Slate`, `Slate-SAFE`, `Slate-Stop`, `Slate-Packages`, `Slate-Settings` |

Profiles:

- `lean` — X11 + Awesome + terminal + shell + git. Base desktop apps
  (PCManFM, pavucontrol, rofi, picom, Kitty and xfce4-terminal) are included.
  No editor, browser, media player or document/image viewer.
- `dev` — lean + mise + Playwright Chromium + opencode. No VS Code, browser,
  media player or document/image viewer.
- `full` — dev + VS Code, Firefox (Debian `firefox-esr`), mpv, zathura +
  zathura-pdf-poppler and imv. A documented desktop bundle in one command; use
  `dev` if you want to choose these from the package menu later. Alacritty is not part of
  `full`; the base terminals are Kitty and Xfce4-terminal.

Editor, browser, media, document and image apps are deliberately not in
`lean`/`dev`. Use `slate-packages` after the first boot. `full` is the opt-in
bundle for a one-command install, and its extras remain removable from the same
menu. See [docs/apps.md](docs/apps.md) for the comparison and recommendations.

---

## Options

```text
--distro debian|arch      Guest distribution (default: debian)
--name NAME               Container name (default: slate-debian / slate-arch)
--user NAME               Linux user inside the guest (required)
--profile lean|dev|full   Package/tool profile (default: dev)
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
--recreate                Back up and replace an existing slate container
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
  payload/termux/    Slate, Slate-SAFE, Slate-Stop, Slate-Packages, Slate-Settings
  payload/guest/     setup, start-awesome, slate-theme, settings, packages, doctor, dev
  payload/themes/    Catppuccin, Latte, Everforest, Tokyo Night, Daybreak, Nightfall
```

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
`~/slate-session.log`. `Slate-SAFE` forces llvmpipe.

If your Adreno 810 is clean for a day, set `SLATE_GPU_MODE=kgsl` in
`~/.config/slate/config` (Termux side). For a manual guest launch, setting
`SLATE_GPU_MODE` in `~/.config/slate/session.env` is used when the host does not
pass `GPU_MODE`; the Termux launcher always passes it.

---

## Optional apps and settings

After the base install, the package menu runs as root. Use the Termux:Widget
**Slate-Packages** shortcut, or a root guest login:

```bash
slate-packages          # install optional apps
slate-packages --remove # uninstall from the same catalog
slate-packages --list   # inspect the catalog and package names
slate-settings          # theme and wallpaper picker (also Mod+Shift+s)

# Root guest login on the Termux side:
proot-distro login <container> --user root -- /usr/local/bin/slate-packages
```

The Termux:Widget **Slate-Settings** shortcut and Awesome’s `Mod+Shift+s` run the
theme/wallpaper menu as the desktop user. Package installs are deliberately not
bound to an Awesome key because `sudo` is unreliable in a proot user session;
the Termux wrapper uses `proot-distro login --user root` instead.

It is an fzf category picker, similar in spirit to Omarchy’s Install menu. The
categories are: system, AI, CLI, services, development, editor, browser, file
manager, terminal, media, documents, images and audio. Base packages installed
by `lean` are not in the catalog, so they cannot be removed by accident. Most
extras installed by `full` are in the catalog and can be removed; VS Code is
external and needs its own package manager.

The catalog is `payload/guest/packages.tsv`. Every repo entry carries a Debian
and an Arch package name; an entry that is unavailable on the current distro is
hidden instead of failing. A few entries are marked `[external]` (VS Code,
Helium, Flea, Strata, PdfCraft, opencode). They need a vendor repository, an AUR
helper or a manual build; the menu prints the hint and leaves the install to you.
This is deliberate: do not pretend an untested AUR/vendor package is a one-click
install. See [docs/apps.md](docs/apps.md).

`slate-settings` switches the palette and wallpaper. The wallpaper picker shows
the bundled theme backgrounds, `~/Pictures/Wallpapers` and `~/Pictures`.
Choosing a custom wallpaper pins it across theme changes; “Use the current theme
wallpaper” removes the pin. `slate-settings --theme NAME` and
`slate-settings --wallpaper FILE` are available for scripts.

The Termux:Widget shortcuts `Slate-Packages` and `Slate-Settings` run the same
menus without starting the graphical session.

## Themes

```bash
slate-theme --list
slate-theme catppuccin
slate-theme everforest
slate-theme tokyo-night
slate-theme daybreak
slate-theme nightfall
slate-theme --current
```

Themes write:

- `~/.config/awesome/slate-theme.lua`
- `~/.config/kitty/slate-theme.conf`
- `~/.config/rofi/slate.rasi`
- `~/.config/slate/Xresources`
- `~/.config/slate/wallpaper` (when the theme has backgrounds)

Kitty reloads on `SIGUSR1`; Awesome reloads with `Mod+Ctrl+r` if the live reload
does not fire. To add a theme, put it under `~/.config/slate/themes/<name>/` with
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
- theme switching and pinned wallpapers through `slate-theme`;
- optional catalog shape, category coverage and `slate-packages --list`;
- Awesome rc.lua patching idempotence and old-block migration;
- shell syntax (`bash -n`);
- Python syntax (`py_compile`);
- a dry-run plan on a non-Termux host (`SLATE_TEST_MODE=1`).

They use temporary directories and do not touch a real HOME.

---

## Safety

- `proot` is not a security sandbox. The Termux app sandbox is the boundary.
- `slate-packages` runs as root through `proot-distro login --user root`; it
  installs only the catalog packages you select, but read the confirmation list.
- `--no-sandbox` for VS Code/Chromium is required under proot; understand the
  trade-off before storing secrets in the guest.
- `WRITE_SECURE_SETTINGS` is granted only to Termux:X11 for key interception.
- The installer backs up replaced files under `~/.local/state/slate/backups/`.
- `--recreate` backs up the container before removing it.
- Back up before big changes:
  ```bash
  proot-distro backup --output ~/storage/downloads/slate-$(date +%F).tar.gz slate-debian
  ```

---

## Known limits

- No device round yet; package names and paths may need small fixes.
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
