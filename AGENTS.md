# Brazo repository notes for agents

Read [docs/decisions.md](docs/decisions.md) before changing launchers, GPU
selection, rofi, package removal or the session model. It explains the measured
reasons; several choices look odd in isolation and will regress if rewritten as
"cleanups".

## Invariants

- `lean` and `toolchain` are the only profiles. Editors, browsers, media players and
  document/image viewers stay out of profile defaults; they live in the catalog.
  `dev`/`--no-dev` are deprecated aliases only.
- Debian testing is the default guest (`debian:testing`, container
  `brazo-debian-testing`). Debian 13 (`debian:trixie`, `brazo-debian`) and Arch
  Linux ARM (`brazo-arch`) remain explicit options. Preserve old session configs
  through `BRAZO_DISTRO_ID` with `BRAZO_DISTRO_FAMILY` as fallback.
- `./install.sh` on a TTY opens the wizard. Non-TTY, `--yes` and `--no-tui` must
  bypass it. Flags seed the wizard; they never require the user to remember them.
- The wizard never preselects destructive choices: recreate, force, dry run and
  verbose stay off unless chosen explicitly. Recreate/force require confirmation.
- The wizard has no app checklist. Apps stay in `brazo-packages` so the two
  profiles remain the only install profiles.
- Dotfiles is an optional post-install step, off by default, and is never one of
  the seven core phases. `--with-dotfiles` enables it after `Verify`;
  `--dotfiles-only` runs just that step. `Verify` must not depend on dotfiles.
  `--dotfiles PATH|URL|auto` selects the source without enabling it.
- The `toolchain` phase owns mise and the global runtimes; the dotfiles `mise`
  module records the already-installed binary when the post-install step runs.
- gum is optional. Missing gum, a failed install or `--tui-backend plain` falls
  back to the plain wizard. The flag-only path must remain dependency-free.
- On Termux, invoke gum through `/system/bin/env -u LD_PRELOAD` (see
  `_tui_gum`); `libtermux-exec` mangles gum's argv under bash otherwise.
- brazo consumes dotfiles as an external Git repository. Never vendor the source
  or delete `~/dotfiles`; reuse it, and update only with `git pull --ff-only` on
  a clean tree. The contract is `docs/dotfiles-contract.md`.
- brazo owns palette fragments; dotfiles owns personal terminal settings. Kitty
  colors and Alacritty `theme.toml` are brazo; typography/opacity/imports are
  dotfiles.
- The window-manager modifier is left Alt (`Mod1`). `Alt+r` is the reliable rofi
  binding because HyperOS claims `Alt+d`. Do not switch to Super.
- Kitty's wrapper must keep the llvmpipe softpipe fallback. Stock Mesa/llvmpipe
  SIGILLs Kitty under proot; KGSL must bypass the fallback.
- VS Code and Helium need their proot wrappers (`--no-sandbox`,
  `--disable-dev-shm-usage`). Do not point their desktop entries at the raw
  binaries. Helium's wrapper adds `--disable-gpu` only outside KGSL.
- VS Code has one visible desktop entry: the user-level
  `com.microsoft.VSCode.desktop` shadows the packaged one. The old internal
  `code.desktop` was the duplicate.
- Rofi icons are disabled on purpose. Icon lookup was ~2.2 s slower than the
  whole rest of the launch; comments provide the descriptions instead.
- The KGSL Mesa overlay is pinned and checksummed. `brazo-mesa --remove` must
  reinstall distro Mesa; do not leave the guest without GL. A distro Mesa
  upgrade may overwrite the overlay; that is documented.
- Removal purges package files/config and Brazo-created manifests but keeps
  home-directory user data. Do not make home deletion the default.
- The root package menu runs from the Termux side with
  `proot-distro login --user root`; `sudo` is unreliable in proot.
- Termux:X11 has no automatic extra-keys hiding; it is a manual preference.

## Before committing

- Run `./tests/run.sh`; it must pass (currently 241 checks).
- Run `bash -n` is part of the suite; Python files are `py_compile`d.
- Automated install tests must pass `--no-tui`; TUI behavior is verified manually
  in a TTY and on the tablet.
- When a decision or measurement changes, update `docs/decisions.md`, the
  relevant README/docs page and the tests together.
- Device-only behavior (KGSL, browser/Electron, touch) still needs a real
  tablet test; note it in the commit or hand-off.
- Keep the payload copy in `/usr/local/bin` and the Termux repo clone in sync
  when testing on the tablet.
