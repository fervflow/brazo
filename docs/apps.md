# App choices

This is the comparison behind the optional package catalog. The goal is a lean
base that boots quickly and a menu for the apps that depend on taste: editors,
browsers, players, viewers and file managers.

Rules:

- `lean`/`toolchain` do not install an editor, browser, media player, document viewer
  or image viewer. They install the desktop plumbing, PCManFM, `pavucontrol`,
  Kitty and Xfce4-terminal.
- There is no `full` profile. Editor, browser, media, document and image apps
  are always chosen with `brazo-packages`.
- External entries either use their official installer (VS Code, Debian Helium)
  or print a manual hint (Arch Helium, Flea, Strata, PdfCraft, opencode).
- Touch first, then keyboard. X11 only: Wayland-only gestures are not a reason
  to pick an app.

## Quick picks

| Job | Pick | Why |
|---|---|---|
| File manager | PCManFM (base) | Lean, starts fast, good enough for touch and keyboard. |
| Touch file manager | Nautilus | GTK4, large targets, search and recent files. |
| Terminal | Kitty (base) | Tabs, ligatures, images, good touch scroll; Xfce4-terminal fallback. |
| Minimal terminal | Alacritty | Small and fast; no tabs, so pair it with tmux/zellij. |
| Editor | VS Code | Target workflow, Marketplace, arm64 builds; `brazo-packages`. |
| Terminal editor | Neovim | Already supported by the dotfiles; no GUI dependency. |
| Browser | Chromium | Leanest mainstream Chromium family in the 10-tab test. |
| Compatibility browser | Firefox ESR | Best site compatibility when Chromium misbehaves. |
| Privacy browser | Helium | Chromium plus built-in uBlock; still beta, optional. |
| Video | Celluloid | libmpv with a simple GTK UI and touch-friendly controls. |
| Lean video | mpv | Smallest; add `uosc` if you want an on-screen controller. |
| PDF | Papers | Touch-friendly GNOME viewer; Omarchy 4.6’s default. |
| Keyboard PDF | Zathura | Very light, fast, keyboard-driven; needs the Poppler plugin. |
| Images | Loupe | GTK4, pinch/drag gestures, clean fullscreen. |
| Keyboard images | imv | Tiny and fast; keyboard-only by design. |
| Audio mixer | pavucontrol (base) | Correct for the current PulseAudio-over-TCP stack. |

## What is installed where

| Layer | Apps |
|---|---|
| `lean` base | PCManFM, `pavucontrol`, rofi, picom, Kitty, Xfce4-terminal |
| `toolchain` | base + mise, Node/Python/pnpm, Playwright Chromium, opencode |
| Catalog | Editor, browser, media, documents, images, audio, plus system, CLI, services and development extras |

The catalog never contains the lean base packages, so `brazo-packages --remove`
cannot remove PCManFM, `pavucontrol`, Kitty or Xfce4-terminal by accident.

`brazo-packages` opens with Install/Remove/Quit. `Esc` in the package list
returns to the category list, `Esc` in the category list returns to the main
menu, and `Esc` at the main menu asks before quitting. Removal is interactive
and shows:

- the selected packages and any dependencies apt would remove with them;
- how many package files and configuration files will be deleted;
- files shared with other installed packages that will be kept;
- Brazo-created wrappers, desktop entries and vendor repository files;
- user data in home directories, which is kept.

Debian removal uses `apt-get purge --auto-remove`, so package files and
configuration are removed, not just the package entry. External installers clean
their own files: VS Code removes the `code` package or `/opt` tree plus the
wrapper and desktop entry; Helium removes `helium-bin` plus its keyring and apt
source; opencode removes `~/.opencode` and its symlink. User configuration and
extensions stay in the home directory unless you remove them yourself.

Services are packages only. The guest has no systemd, so start Syncthing manually
(`syncthing serve`) or from a user service of your own.

The **system** category also contains **Mesa KGSL overlay**, the pinned lfdevs
Mesa build that gives Adreno GPUs hardware OpenGL through `/dev/kgsl-3d0`.
Install it there, then restart Brazo; `brazo-mesa --status` shows the active
renderer. It is optional and removable; removal reinstalls distro Mesa.

## File managers

| App | Debian | Arch ARM | Notes |
|---|---|---|---|
| PCManFM | `pcmanfm` | `pcmanfm` | Base. GTK2-era but tiny and reliable. |
| Thunar | `thunar` | `thunar` | GTK3, plugins, good balance for X11. |
| Nautilus | `nautilus` | `nautilus` | GTK4, touch-friendly, heavier. |
| Nemo | `nemo` | `nemo` | Feature-rich Cinnamon file manager. |
| Dolphin | `dolphin` | `dolphin` | KDE, fast for large folders, pulls Qt/KDE libs. |
| Yazi | — | `yazi` | TUI, keyboard-only; Arch only in the catalog. |
| Flea | external | external | GPUI/Rust; actively developed; X11 touch still unproven. |
| Strata | external | external | Keyboard-first Rune/GTK4; aarch64 build; bwrap previews fail under proot. |

Flea’s published 0.4.0 benchmark (100,000 files, btrfs, list view) is the most
useful comparison we have:

| File manager | First window | Settled | PSS | CPU |
|---|---:|---:|---:|---:|
| Flea 0.4.0 | 319 ms | 0.75 s | 63.0 MiB | 0.53 s |
| Strata 1.1.1 | 835 ms | 1.80 s | 159.1 MiB | 1.83 s |
| Dolphin 26.08.2 | 791 ms | 5.25 s | 235.1 MiB | 8.18 s |
| PCManFM 1.4.0 | 479 ms | 35.29 s | 124.4 MiB | 24.25 s |
| Nautilus 51.1.0 | 931 ms | 20.33 s | 337.2 MiB | 21.67 s |
| Nemo 6.6.4 | 928 ms | 22.61 s | 479.3 MiB | 26.03 s |
| Thunar 4.20.10 | 601 ms | 19.71 s | 394.9 MiB | 19.82 s |

Those are project-published medians from one machine, not a universal ranking.
The important result for this tablet is that Flea and Strata are in a different
class from PCManFM/Thunar/Nautilus on huge folders, while PCManFM is still the
smallest thing we already ship.

Flea is not abandoned: v0.4.3 shipped on 14 Nov 2026, and the repository had
merges on 13 Dec 2026. The blocker is X11/touch: the 0.4.3 touch fixes are
Wayland-specific, and Flea’s official package is Omarchy-specific. Strata hit
v1.3.0 on 7 Dec 2026 and is on aarch64, but it is keyboard-first and its
Bubblewrap-preview boundary fails closed under proot.

Recommendation: keep PCManFM as the base, add **Thunar** as the touch-friendly
optional, and keep **Yazi** for keyboard work. Test Flea and Strata on the tablet
before making either a default. Nautilus is the modern GTK4 touch option, but it
is much heavier.

## Terminals

| App | Debian | Arch ARM | Notes |
|---|---|---|---|
| Kitty | base | base | Tabs, images, ligatures, touch scroll. Brazo wraps it to use softpipe on llvmpipe; KGSL uses the GPU path. |
| Xfce4-terminal | base | base | VTE fallback; conservative and light. |
| Alacritty | `alacritty` | `alacritty` | ~39 MB; no tabs or splits. Pair with tmux/zellij. |
| WezTerm | — | `wezterm` | Built-in multiplexer; Arch only in the catalog. |
| Ghostty | — | `ghostty` | GTK4, tabs/splits, X11 and Wayland; ~79 MB. |

Do not install three terminals just to have them. Kitty is the default;
Xfce4-terminal exists for the rare case where Kitty’s GPU/IME path misbehaves.

Alacritty is the only alternate terminal with a platform palette fragment:
brazo writes `~/.config/alacritty/theme.toml` only when Alacritty is installed or
its config directory exists, and dotfiles’ `terminal-alacritty` imports it.
WezTerm and Ghostty remain unthemed/manual until an adapter is added.

## Editors

| App | Debian | Arch ARM | Notes |
|---|---|---|---|
| VS Code | external | external | The target editor. `brazo-packages` installs the official arm64 deb/tarball, creates the no-sandbox wrapper, and shadows the packaged desktop entry so rofi shows one VS Code, not two. |
| Neovim | `neovim` | `neovim` | Dotfiles fallback `EDITOR`; terminal-only. |
| Helix | — | `helix` | Modal, built-in LSP; Arch only in the catalog. |
| Micro | `micro` | `micro` | Simple modeless terminal editor. |

The base has `nano` only as a rescue editor; that is not the “editor choice”.
Use `brazo-packages` for a real editor.

## Browsers

No Google Chrome. It is proprietary, heavier than needed here, and its sandbox
is a poor fit for proot.

| App | Debian | Arch ARM | Notes |
|---|---|---|---|
| Chromium | `chromium` | `chromium` | Leanest mainstream choice; no account sync. |
| Firefox | `firefox-esr` | `firefox` | Compatibility fallback; much higher memory in the 10-tab test. |
| GNOME Web | `epiphany-browser` | `epiphany` | WebKitGTK, light, touch-friendly; fewer extensions. |
| Falkon | `falkon` | `falkon` | QtWebEngine; light GUI, smaller ecosystem. |
| Helium | external | external | Chromium + uBlock, beta 0.23.x; `brazo-packages` automates the Debian/Ubuntu arm64 apt repo; Arch AUR is manual. It installs a `/usr/local/bin/helium` wrapper with the proot flags and a desktop entry that uses it. |

10-tab memory benchmark from the research pass: Chromium ~975 MB, Helium
~1005 MB, Brave ~1023 MB, Firefox ~2.33 GB. Helium is close to Chromium, not a
memory miracle. Use Chromium as the default; try Helium if you want its privacy
defaults and accept beta status.

## Media players

| App | Debian | Arch ARM | Notes |
|---|---|---|---|
| mpv | `mpv` | `mpv` | Leanest; keyboard-first; add `uosc` for an on-screen UI. |
| Celluloid | `celluloid` | `celluloid` | GTK/libmpv, simple controls, good touch target. |
| Haruna | `haruna` | `haruna` | Qt/KDE/libmpv, playlists and more controls. |
| Clapper | `clapper` | `clapper` | GTK4/GStreamer, modern UI, touch gestures in 0.10. |
| VLC | `vlc` | `vlc` | Broad format fallback; heavier Qt stack. |

For a touch-first session, add Celluloid or Clapper; keep mpv for quick
playback and scripts. Celluloid is the safer libmpv default, Clapper is the
newer GTK4/GStreamer option, and Haruna is for people who want a full KDE-style
control surface.

## Document and PDF viewers

| App | Debian | Arch ARM | Notes |
|---|---|---|---|
| Papers | `papers` | `papers` | GNOME viewer, touch-friendly, Omarchy 4.6 default; 51.1. |
| Zathura | `zathura` + `zathura-pdf-poppler` | same | Light, fast, keyboard-driven; the Poppler backend is packaged, not a source build. |
| Okular | `okular` | `okular` | KDE, annotations and forms; heavy. |
| qpdfview | `qpdfview` | — | Qt tabbed viewer; Debian only in the catalog. |
| PdfCraft | external | external | Rust PDF workbench/editor, 0.23.2, ARM64 deb/Arch; about 55% Acrobat readiness and still alpha. |

For a tablet, Papers is usually the better first pick; keep Zathura for
keyboard work and large PDFs.

## Image viewers

| App | Debian | Arch ARM | Notes |
|---|---|---|---|
| Loupe | `loupe` | `loupe` | GTK4, pinch zoom and drag pan; good touch fit. |
| imv | `imv` | `imv` | Tiny, keyboard-only; excellent for scripts. |
| qimgv | `qimgv` | — | Fast Qt viewer with folder view; Debian in catalog, Arch AUR. |
| gThumb | `gthumb` | `gthumb` | Browser/organizer and light editor; heavier. |
| Ristretto | `ristretto` | `ristretto` | Xfce viewer; very light. |

Add Loupe for touch, or qimgv on Debian for folder browsing.

## Audio

The current stack streams PulseAudio over TCP from Termux to the guest.

| App | Debian | Arch ARM | Notes |
|---|---|---|---|
| pavucontrol | base | base | Correct mixer for PulseAudio-over-TCP. |
| pavucontrol-qt | `pavucontrol-qt` | `pavucontrol-qt` | Qt port; useful in a KDE/Qt session. |
| pulsemixer | `pulsemixer` | `pulsemixer` | Terminal mixer; keyboard-friendly. |

`pavucontrol` stays the base choice because it is GTK and inherits the
generated GTK palette. `pavucontrol-qt` would need a separate Qt style setup to
match the rest of the desktop, so it is only a Qt-session alternative.

`pwvucontrol`, `qpwgraph` and `helvum` are PipeWire tools. Do not install them
for this stack unless the audio backend is migrated to PipeWire.

## AI and opencode

`opencode` is installed by the `toolchain` profile with the official v2 installer.

| Method | Command | Update path | Trade-off |
|---|---|---|---|
| Official script | `curl -fsSL https://opencode.ai/v2/install \| bash` | `opencode upgrade`, or rerun the script | No Node dependency, self-contained; installs to `~/.opencode/bin`. Best default. |
| npm | `npm i -g @opencode/cli` | `npm i -g @opencode/cli@latest` or `opencode upgrade` | Needs Node/npm; postinstall selects the native binary. Fine if Node is already managed. |
| mise | `mise use -g opencode` | `mise upgrade opencode` | Needs mise 2026.10.9+ for v2; older mise installs v1. Good if mise is the source of truth. |
| Arch repo | `pacman -S opencode` | `pacman -Syu` | Arch only; avoids a second updater. |

`opencode upgrade` auto-detects the install method and can be forced with
`--method`. The standalone binary lands in `~/.opencode/bin`; `toolchain.sh` links it
into `~/.local/bin`. Because v1 and v2 share the `opencode` command, do not mix
install methods on one guest.

`llama.cpp`, `ollama` and `aichat` are Arch-only in the catalog. On Debian, use
their official installers or build from source; they are not in trixie. Debian
trixie does have the `llm` CLI, which is a small prompt/model client.

## Adding an entry

Add one tab-separated row to `payload/guest/packages.tsv`:

```text
category<TAB>id<TAB>label<TAB>description<TAB>debian<TAB>arch<TAB>kind<TAB>hint
```

- `kind=repo`: fill at least one package column. Blank means “not packaged on
  that distro” and the entry is hidden there.
- `kind=external`: leave both package columns empty and put the useful command
  or URL in `hint`. `brazo-packages` has dedicated installers for VS Code and
  Debian Helium; other external entries print the hint.
- Use commas for multiple packages, for example
  `zathura,zathura-pdf-poppler`.
- External installers that write files outside the package manager must record
  them with `record_brazo_file` under
  `/usr/local/share/brazo/manifests/<id>.list` and add a cleanup branch in
  `remove_external`. Otherwise those files survive an uninstall.
- Add the entry to `tests/run.sh` only if it changes the catalog rules; the
  existing tests check the field count, IDs, categories and repo/external shape.

## Sources and date

Checked 2026-12-13 against Debian trixie package pages, the Arch package search
and the upstream projects. Re-check package names before a release; Arch ARM
lags Arch x86_64 occasionally, and Debian point releases add packages.
