# brazo ↔ dotfiles contract

This is the boundary between the **brazo platform installer** and the portable
**dotfiles user layer**.

The short rule:

> **The platform owns its layer; dotfiles owns only the delta.**

On the tablet the platform is brazo. On Omarchy the platform is Omarchy. Dotfiles
is the same user layer in both cases.

The canonical dotfiles repository is
<https://github.com/fervflow/dotfiles>. brazo consumes it as an external Git
repository. It does **not** vendor the dotfiles source into the brazo repository
or payload.

## Source and checkout policy

- Default source: `https://github.com/fervflow/dotfiles.git`
- Default branch/tag: `master`
- Target: `~/dotfiles`
- A `--dotfiles PATH` or wizard “Local path or URL” source is an offline/dev
  transport. A Git source is cloned; a local Git checkout is staged as a bundle
  where possible. There is no vendored copy in brazo.
- If `~/dotfiles` is missing, clone with `git clone --depth 1 --branch <ref>`.
- If `~/dotfiles` exists:
  - a Git checkout is reused and never deleted;
  - `--dotfiles-update` / “Update checkout” runs `git pull --ff-only` only when
    the worktree and index are clean;
  - a plain directory is used as-is with a warning; it is never deleted or
    replaced.
- The applied commit is printed and included in the install log.

## Modules brazo applies

Without the toolchain profile:

```sh
DOTFILES_SKIP_DEPS=1 DOTFILES_NO_SUDO=1 \
  ./dotfiles --yes apply zsh bash-bridge prompt-omp terminal-kitty git
```

With the `toolchain` profile, `mise` is inserted:

```sh
DOTFILES_SKIP_DEPS=1 DOTFILES_NO_SUDO=1 \
  ./dotfiles --yes apply zsh bash-bridge prompt-omp mise terminal-kitty git
```

`terminal-alacritty` is opt-in and is applied by the user after installing
Alacritty. `keyd` is not applied: it needs real input devices and systemd, which
proot does not provide.

## Environment contract

- `DOTFILES_SKIP_DEPS=1`: never run a package manager from the user layer. brazo
  installs the base packages first and fails with a clear message if a required
  command is missing.
- `DOTFILES_NO_SUDO=1`: no sudo from the user layer.
- `UV_LINK_MODE=copy`: set by the dotfiles zsh layer under proot because proot
  refuses hard links.
- The guest has no systemd. Do not add modules that require services.

## Required base commands

brazo must provide these before applying dotfiles:

- `zsh`, `git`, `fzf`
- `kitty`
- `curl`
- `python3` (guest scripts and theme generation)
- a Nerd Font (brazo installs JetBrainsMono Nerd Font)

The `mise` binary is installed by the dotfiles `mise` module, which runs before
brazo’s toolchain phase. brazo’s `toolchain.sh` installs mise only as a fallback
when dotfiles are disabled. Global Node/Python/pnpm runtimes, Playwright Chromium
and opencode are brazo toolchain-profile provisioning, not dotfiles.

## File ownership

| Concern | Owner |
|---|---|
| Termux, Android/adb, proot, X11, GPU policy | brazo |
| distro, base packages, guest user | brazo |
| Awesome, rofi, picom, GTK, wallpaper, desktop theme | brazo |
| Kitty color keys (`background`, `foreground`, `color0..15`, cursor/selection colors) | brazo |
| Kitty typography, cursor shape, opacity, scrollback, URL behavior | dotfiles |
| Alacritty palette fragment (`~/.config/alacritty/theme.toml`) | brazo |
| Alacritty personal settings and imports (`fer.toml`, `keyboard.toml`, `alacritty.toml`) | dotfiles |
| zsh, prompt, aliases, Git identity | dotfiles |
| `~/.bashrc` PATH block | brazo |
| `~/.bashrc` `exec zsh` bridge | dotfiles |
| app catalog and app defaults | brazo |

brazo writes its Kitty include before the dotfiles personal include. Dotfiles
must preserve any platform-owned include and append its own fragment after it.
Neither side deletes the other side’s block during normal `apply`/`remove`.

The dotfiles prompt uses ANSI named colors rather than fixed hex values, so it
follows brazo’s palette.

## What dotfiles does not own

- Termux, Android or adb setup.
- proot containers, X11 sessions, GPU policy or launchers.
- window manager, rofi, picom, GTK, wallpaper or desktop theme files.
- app installation; apps are chosen post-install through `brazo-packages`.
- the palette fragments in `~/.config/kitty/brazo-theme.conf` or
  `~/.config/alacritty/theme.toml`.

## Failure policy

- Missing required command under `DOTFILES_SKIP_DEPS=1`: module failure with a
  clear message.
- `git clone`/update failure: brazo warns, keeps any existing checkout, and
  prints the retry command.
- `dotfiles apply` failure: brazo warns, continues the desktop installation, and
  the verify phase reports the incomplete manifest. The retry command is
  `cd ~/dotfiles && ./dotfiles status`.

## Compatibility and refs

brazo defaults to the dotfiles `master` branch and records the applied commit.
For reproducible releases, pass `--dotfiles-branch <tag>` or a local checkout.
The expected module names are listed above; brazo’s non-device tests may check
that a local dotfiles checkout still exposes them.

## Adding a concern

Use this test:

1. Does it need Android, Termux, proot, X11, GPU, root or a real device? → brazo.
2. Is it portable personal configuration that should follow the user to another
   machine? → dotfiles.
3. Is it a desktop theme, WM setting or app default? → brazo on the tablet,
   Omarchy on Omarchy.
4. Is it a CLI tool needed by dotfiles config? → dotfiles declares it; the
   platform may preinstall it, with `DOTFILES_SKIP_DEPS=1` deciding who installs.
5. Does it need systemd or real hardware? → dotfiles skips under proot; brazo
   owns the platform equivalent.
