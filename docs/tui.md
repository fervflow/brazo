# brazo installer wizard

`./install.sh` in a terminal opens a six-screen wizard. Flags seed the wizard;
nothing is installed until the review screen is confirmed.

Automation paths:

```sh
./install.sh --no-tui --yes --user yourname
./install.sh --no-tui --dry-run --user yourname
./install.sh --with-dotfiles
./install.sh --dotfiles-only
```

The wizard is skipped automatically when stdin/stdout/stderr are not a TTY, when
`--yes` is passed, and for `--dotfiles-only`. `--no-tui` is the explicit form;
tests use it.

## Screens

### 1. Environment

Read-only device check: Termux, architecture, Android API, kernel page size, free
space, Termux:X11, Termux:Widget, KGSL, proot-distro, adb and the active
warnings. Hard failures (not Termux, not ARM64, Android < 12, no Termux:X11, no
proot-distro) stop before the wizard with a styled error.

### 2. System

- Distribution: Debian testing (recommended/default), Debian 13 (stable), or
  Arch Linux ARM.
- Profile: `toolchain` (mise, Node/Python/pnpm, Playwright, opencode) or `lean`.
- Guest Linux user, not the Android/Termux user. On Termux `whoami` is an
  Android UID such as `u0_a123`, so the default is `brazo`; an existing
  `~/.config/brazo/config`, saved answers, or `$USER` on a normal host can
  preselect it.
- Container name, derived from the distro unless edited.

### 3. Display & appearance

- GPU policy: `auto`, `kgsl`, `llvmpipe`.
- Resolution: `1600x1024`, `1920x1080`, `1920x1200`, `2560x1600`, custom.
- DPI: 100, 120, 140, 160, custom.
- Theme: the six bundled palettes, default Catppuccin.

### 4. Dotfiles

Optional post-install step, **off by default**.

- Run dotfiles after install: yes/no.
- Source: auto (local checkout if found, else GitHub), GitHub, or a local
  path/URL.
- Branch/tag for a remote clone.
- Update checkout: clean `git pull --ff-only` only.

When enabled, it runs only **after** the seven core phases and `Verify`, with its
own `Optional post-install: dotfiles` header. It is not counted in `[n/7]` and
does not affect the platform verification. `--with-dotfiles` preselects yes;
`--dotfiles PATH|URL|auto` only selects the source. `--dotfiles-only` runs just
this step against an existing brazo container.

The target is always `~/dotfiles`. Existing checkouts are reused and never
deleted. The exact contract is [dotfiles-contract.md](dotfiles-contract.md).

### 5. Options

- Shared storage (`termux-setup-storage`).
- Android settings via adb; disabled by default when no authorized device is
  found.
- Recreate existing container; only offered when the container exists and
  requires confirmation.
- Force conflicting files; off by default and requires confirmation.
- Dry run, verbose commands, skip Termux package phase.
- ADB serial picker when more than one authorized device exists.

### 6. Review

Shows every choice, the final warnings, and the action:

- **Install now** — confirm and start.
- **Show dry-run plan** — print the plan and change nothing.
- **Edit System / Display / Dotfiles / Options** — jump back to that screen;
  Continue or Back returns to Review.
- **Quit** — ask before discarding.

## Keys

- ↑/↓ or `j`/`k`: move.
- Enter: select / confirm. On the Options screen, selecting a checkbox row
  toggles it directly.
- Esc: back/cancel.
- `q` in the plain backend: cancel.

The exact gum keybindings are shown by gum’s footer. On Termux, the extra-keys
row can send arrows and Enter.

## Backends

- `gum` (default when available): full-screen menu rendering, input, confirm.
- `plain` (fallback): numbered menus and `read` prompts using the same palette.
- `auto`: gum if installed, otherwise plain.
- `--tui-backend gum|plain` forces a backend; `BRAZO_ASCII=1` switches symbols to
  ASCII. `NO_COLOR`, `--no-color` and a non-TTY terminal disable ANSI styling.
- If gum is missing and the installer is running in Termux, it installs it with
  `pkg install -y gum`. Failure falls back to plain; the installer never
  hard-requires gum.
- On Termux, gum is launched through `/system/bin/env -u LD_PRELOAD`. The
  Termux `libtermux-exec` preload mangles gum’s argv under bash; dropping it for
  the native binary fixes `gum choose`/`input`/`confirm`. This is automatic. A
  startup self-check (`gum --version`) also falls back to plain if gum is broken.

## Defaults and persistence

Defaults come from detection, existing containers, `~/.config/brazo/config`, and
the last saved answers. After the review is confirmed, benign choices are saved
to `~/.local/state/brazo/answers.env`. Destructive choices (`recreate`, `force`,
`dry run`, `verbose`) are never persisted.

Delete `answers.env` to reset the wizard. `--no-tui` and `--yes` do not read the
saved answers. The dotfiles opt-in is not loaded from saved answers: it stays
off unless selected in this run or passed as `--with-dotfiles`.

## Progress and logs

After confirmation, seven core phases print `[n/7]` headers and completion lines
with elapsed time and warning counts. Package-manager output stays visible. If
selected, the optional dotfiles step runs after `Verify` as an unnumbered
post-install block and reports its own status; its failure leaves brazo
installed and marks the user layer “needs attention”.

The full transcript is written to
`~/.local/state/brazo/logs/install-<timestamp>.log`. The final summary repeats
the log path and the next steps. A failed core phase exits non-zero and prints
the log path.

## Tests

Automated tests are non-TTY and pass `--no-tui`. The TUI is verified manually in
a terminal (including a narrow 60-column terminal) and then on the tablet with
gum. The plan path is verified with `--no-tui --dry-run` in `tests/run.sh`.
