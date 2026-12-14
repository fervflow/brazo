# Brazo repository notes for agents

Read [docs/decisions.md](docs/decisions.md) before changing launchers, GPU
selection, rofi, package removal or the session model. It explains the measured
reasons; several choices look odd in isolation and will regress if rewritten as
"cleanups".

## Invariants

- `lean` and `dev` are the only profiles. Editors, browsers, media players and
  document/image viewers stay out of profile defaults; they live in the catalog.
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

- Run `./tests/run.sh`; it must pass (currently 167 checks).
- Run `bash -n` is part of the suite; Python files are `py_compile`d.
- When a decision or measurement changes, update `docs/decisions.md`, the
  relevant README/docs page and the tests together.
- Device-only behavior (KGSL, browser/Electron, touch) still needs a real
  tablet test; note it in the commit or hand-off.
- Keep the payload copy in `/usr/local/bin` and the Termux repo clone in sync
  when testing on the tablet.
