# App choices

This is the comparison behind the optional package catalog. The goal is a lean
base that boots quickly and a menu for the apps that depend on taste: editors,
browsers, players, viewers and file managers.

Rules:

- `lean`/`dev` do not install an editor, browser, media player, document viewer
  or image viewer. They install the desktop plumbing, PCManFM, `pavucontrol`,
  Kitty and Xfce4-terminal.
- `full` is the opt-in bundle: VS Code, Firefox, mpv, Zathura and imv.
- `slate-packages` installs or removes everything in the catalog, including the
  `full` extras. External entries print a hint instead of pretending to install.
- Touch first, then keyboard. X11 only: Wayland-only gestures are not a reason
  to pick an app.

## Quick picks

| Job | Pick | Why |
|---|---|---|
| File manager | PCManFM (base) | Lean, starts fast, good enough for touch and keyboard. |
| Touch file manager | Nautilus | GTK4, large targets, search and recent files. |
| Terminal | Kitty (base) | Tabs, ligatures, images, good touch scroll; Xfce4-terminal fallback. |
| Minimal terminal | Alacritty | Small and fast; no tabs, so pair it with tmux/zellij. |
| Editor | VS Code | Target workflow, Marketplace, arm64 builds; `full` or manual. |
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
| `dev` | base + mise, Node/Python/pnpm, Playwright Chromium, opencode |
| `full` | dev + VS Code, Firefox, mpv, Zathura + `zathura-pdf-poppler`, imv |
| Catalog | All alternatives below, plus system, CLI, services and development extras |

The catalog never contains the lean base packages, so `slate-packages --remove`
cannot remove PCManFM, `pavucontrol`, Kitty or Xfce4-terminal by accident. The
`full` extras are in the catalog and can be removed.

Services are packages only. The guest has no systemd, so start Syncthing manually
(`syncthing serve`) or from a user service of your own.

## File managers

| App | Debian | Arch ARM | Notes |
|---|---|---|---|
| PCManFM | `pcmanfm` | `pcmanfm` | Base. GTK2-era but tiny and reliable. |
| Thunar | `thunar` | `thunar` | GTK3, plugins, good balance for X11. |
| Nautilus | `nautilus` | `nautilus` | GTK4, touch-friendly, heavier. |
| Nemo | `nemo` | `nemo` | Feature-rich Cinnamon file manager. |
| Dolphin | `dolphin` | `dolphin` | KDE, fast for large folders, pulls Qt/KDE libs. |
| Yazi | — | `yazi` | TUI, keyboard-only; Arch only in the catalog. |
| Flea | external | external | GPUI/Rust, ~63 MB PSS, ~0.75 s for 100k files; X11 touch unproven. |
| Strata | external | external | Keyboard-first GTK4; aarch64 build; bwrap previews fail under proot. |

Flea and Strata are interesting, but neither is a safe default for a first
unrooted tablet install. Flea’s official package is Omarchy-specific; Strata’s
sandboxed previews need Bubblewrap, which is unreliable under proot.

## Terminals

| App | Debian | Arch ARM | Notes |
|---|---|---|---|
| Kitty | base | base | Tabs, images, ligatures, touch scroll. ~88 MB; compile bytecode once for faster cold start. |
| Xfce4-terminal | base | base | VTE fallback; conservative and light. |
| Alacritty | `alacritty` | `alacritty` | ~39 MB; no tabs or splits. Pair with tmux/zellij. |
| WezTerm | — | `wezterm` | Built-in multiplexer; Arch only in the catalog. |
| Ghostty | — | `ghostty` | GTK4, tabs/splits, X11 and Wayland; ~79 MB. |

Do not install three terminals just to have them. Kitty is the default;
Xfce4-terminal exists for the rare case where Kitty’s GPU/IME path misbehaves.

## Editors

| App | Debian | Arch ARM | Notes |
|---|---|---|---|
| VS Code | external | external | The target editor. Official arm64 deb/tarball; `full` installs it. |
| Neovim | `neovim` | `neovim` | Dotfiles fallback `EDITOR`; terminal-only. |
| Helix | — | `helix` | Modal, built-in LSP; Arch only in the catalog. |
| Micro | `micro` | `micro` | Simple modeless terminal editor. |

The base has `nano` only as a rescue editor; that is not the “editor choice”.
Use `slate-packages` or `full` for a real editor.

## Browsers

No Google Chrome. It is proprietary, heavier than needed here, and its sandbox
is a poor fit for proot.

| App | Debian | Arch ARM | Notes |
|---|---|---|---|
| Chromium | `chromium` | `chromium` | Leanest mainstream choice; no account sync. |
| Firefox | `firefox-esr` | `firefox` | Compatibility fallback; much higher memory in the 10-tab test. |
| GNOME Web | `epiphany-browser` | `epiphany` | WebKitGTK, light, touch-friendly; fewer extensions. |
| Falkon | `falkon` | `falkon` | QtWebEngine; light GUI, smaller ecosystem. |
| Helium | external | external | Chromium + uBlock, beta; Debian apt repo, Arch AUR. |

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
| VLC | `vlc` | `vlc` | Broad format fallback; heavier Qt stack. |

`full` installs mpv. For a touch-first session, add Celluloid; keep mpv for
quick playback and scripts.

## Document and PDF viewers

| App | Debian | Arch ARM | Notes |
|---|---|---|---|
| Papers | `papers` | `papers` | GNOME viewer, touch-friendly, Omarchy 4.6 default. |
| Zathura | `zathura` + `zathura-pdf-poppler` | same | Light, fast, keyboard-driven. |
| Okular | `okular` | `okular` | KDE, annotations and forms; heavy. |
| qpdfview | `qpdfview` | — | Qt tabbed viewer; Debian only in the catalog. |
| PdfCraft | external | external | Rust PDF workbench, ARM64 packages, early alpha. |

`full` installs Zathura. For a tablet, Papers is usually the better first pick;
keep Zathura for keyboard work and large PDFs.

## Image viewers

| App | Debian | Arch ARM | Notes |
|---|---|---|---|
| Loupe | `loupe` | `loupe` | GTK4, pinch zoom and drag pan; good touch fit. |
| imv | `imv` | `imv` | Tiny, keyboard-only; excellent for scripts. |
| qimgv | `qimgv` | — | Fast Qt viewer with folder view; Debian in catalog, Arch AUR. |
| gThumb | `gthumb` | `gthumb` | Browser/organizer and light editor; heavier. |
| Ristretto | `ristretto` | `ristretto` | Xfce viewer; very light. |

`full` installs imv. Add Loupe for touch or qimgv on Debian for folder browsing.

## Audio

The current stack streams PulseAudio over TCP from Termux to the guest.

| App | Debian | Arch ARM | Notes |
|---|---|---|---|
| pavucontrol | base | base | Correct mixer for PulseAudio-over-TCP. |
| pavucontrol-qt | `pavucontrol-qt` | `pavucontrol-qt` | Qt port; useful in a KDE/Qt session. |
| pulsemixer | `pulsemixer` | `pulsemixer` | Terminal mixer; keyboard-friendly. |

`pwvucontrol`, `qpwgraph` and `helvum` are PipeWire tools. Do not install them
for this stack unless the audio backend is migrated to PipeWire.

## AI and opencode

`opencode` is installed by the `dev` profile with the official installer. Other
options:

```bash
curl -fsSL https://opencode.ai/v2/install | bash
npm i -g @opencode/cli
mise use -g opencode
opencode upgrade
```

`mise` older than 2026.10.9 installs opencode v1, so use the official installer
if `mise` is stale. The standalone binary lands in `~/.opencode/bin`; `dev.sh`
links it into `~/.local/bin`.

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
  or URL in `hint`.
- Use commas for multiple packages, for example
  `zathura,zathura-pdf-poppler`.
- Add the entry to `tests/run.sh` only if it changes the catalog rules; the
  existing tests check the field count, IDs, categories and repo/external shape.

## Sources and date

Checked 2026-12-13 against Debian trixie package pages, the Arch package search
and the upstream projects. Re-check package names before a release; Arch ARM
lags Arch x86_64 occasionally, and Debian point releases add packages.
