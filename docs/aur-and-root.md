# AUR, fakeroot and the root broker

## The problem

`makepkg` runs its packaging step under `fakeroot`. Real `fakeroot` needs SysV
IPC, and Android’s app sandbox blocks `shmget`; proot does not provide it.
`pacman -U` of a prebuilt package is fine, but a source build that reaches the
package step fails.

`sudo` has a related but different problem: proot fakes uid 0 for a root
session, but a user session cannot setuid. Omarchy’s scripts call `sudo` often.

## What the other projects do

### Omdroid / Omnihome

They ship a **fake-root broker**:

- the Android host starts a second proot of the same rootfs with `-0` (fake root);
- `omdroid-rootd.py` listens on a unix socket and executes commands;
- `sudo` (guest) is a client; it supports the common sudo flags;
- `fakeroot` (guest) is a client used by `makepkg`’s packaging step;
- `yay` is a shim that installs/uses the broker;
- full `pacman -Syu` is deliberately refused because the graphics stack is pinned.

The broker is MIT-licensed and lives in
`omnihome/rootfs/overlay/etc/phoshdroid/` (`sudo`, `fakeroot`, `yay`,
`omdroid_root.py`, `omdroid-rootd.py`). It is tied to the Android app host that
starts the second proot.

### BlackFireAlex `omarchy-android`

It does **not** ship a root broker. The guest runs as the `omarchy` user; the
installer focuses on launching the Omarchy runtime, not on AUR source builds.
Prebuilt packages and the shipped image are the expected path.

### `termux-desktop`, Anland, etc.

They generally expect `-bin` AUR packages or distribution packages. None of them
provide a transparent guest `sudo`/`fakeroot` for proot.

## What slate does today

- No broker. `sudo` inside the guest is not expected to work; admin work uses a
  root login:
  ```bash
  proot-distro login slate-debian --user root
  ```
- Prefer `-bin` AUR packages and distribution packages.
- Debian is the safer profile for a general dev box; Arch source builds may fail
  at fakeroot.

## If we add a broker

The clean design for Termux/proot-distro is a **host-side broker**:

1. The Termux launcher starts a second
   `proot-distro login <name> --user root --shared-tmp` process running a small
   server.
2. The server listens on `/tmp/slate-root/sock` (shared through `--shared-tmp`).
3. Guest `sudo` and `fakeroot` clients send argv/cwd/env over the socket; the
   server executes them as fake root and relays stdout/stderr/exit.
4. The broker starts eagerly only when `SLATE_ROOT_BROKER=1` (or lazily on a
   wake file) and is stopped with the session.
5. It should never be enabled by default: it costs a second proot process and
   widens the trust boundary.

Omnihome’s client/server code is the reference. A port should keep its token or
socket permissions, and its `fakeroot` behavior, but it must be tested on device
because proot-distro starts the root session differently from the Omdroid app.

**Status:** not implemented in `slate` yet. This is the first optional module to
add after the base device round, if you need AUR source builds.
