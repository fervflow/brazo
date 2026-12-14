# slate troubleshooting

## Installer

### `run this installer inside Termux`

Run it in the Termux app, not on a laptop shell. For a read-only plan on a
laptop, use:

```bash
SLATE_TEST_MODE=1 ./install.sh --dry-run --profile lean --user dev --distro debian --name debian \
  --skip-termux --skip-android --no-dotfiles --no-dev
```

### `slate-packages` says an entry is external

The catalog entry needs a vendor repository, an AUR helper or a manual build.
The menu prints the hint from `payload/guest/packages.tsv`. VS Code is installed
by `full`; Helium, Flea, Strata, PdfCraft and opencode are manual or upstream
installers. Do not expect the package list to build an untested AUR package.

### `sudo` fails in the guest

`sudo` is not reliable in a proot user session. Package installs and removals go
through the Termux `Slate-Packages` shortcut, which uses
`proot-distro login --user root`. Theme and wallpaper changes do not need root.

### `Termux:X11 is not installed`

Install `termux-x11-sharedUid-release.apk` from the nightly release, then open it
once. The companion package is `termux-x11-nightly`.

### `choose a Linux user: --user NAME`

There is no default guest user. Add `--user yourname` (lowercase, no spaces).
The profile still defaults to `dev`; use `--profile lean` or `--profile full` to
change it.

### `proot-distro is missing`

```bash
pkg install -y proot-distro
```

### `no authorized adb device`

Pair wireless debugging or connect USB, then re-run. The installer does not fail
the whole setup; it prints the two commands to run.

### old proot-distro

The Arch tarball install needs `proot-distro >= 5.11`. Upgrade Termux packages,
or use `--name archlinux`/`--name debian` with the old commands. See the Arch
appendix.

### `Arch tarball checksum failed`

Delete the cached tarball and re-download:

```bash
rm -f ~/.cache/slate/ArchLinuxARM-aarch64-latest.tar.gz*
```

## Session

### Black screen / no Awesome

Check `~/slate-session.log` in the guest and the Termux:X11 log.

```bash
pkill -f com.termux.x11.CmdEntryPoint
termux-x11 :0 -ac -dpi 120 -legacy-drawing &
```

### `glxinfo` is llvmpipe in kgsl mode

```bash
ls -l /dev/kgsl-3d0
MESA_LOADER_DRIVER_OVERRIDE=kgsl glxinfo -B
ldconfig
```

If it still falls back, use `Slate-SAFE`; KGSL is not working on this boot.

### Tearing / flicker

Try, in order:

```bash
export MESA_DRI3_DISABLE_PRESENT_WAIT_FENCE=1
# or
export vblank_mode=3 MESA_VK_WSI_PRESENT_MODE=mailbox
```

If it persists, use llvmpipe.

### Audio

```bash
pulseaudio --start --exit-idle-time=-1
pactl load-module module-native-protocol-tcp auth-ip-acl=127.0.0.1 auth-anonymous=1
pactl info
```

The guest uses `PULSE_SERVER=tcp:127.0.0.1:4713`.

### Clipboard

`termux-x11-preference "clipboardEnable"="true"`. Test with `xclip`; text only.

### Super/Esc still go to Android

```bash
adb shell pm grant com.termux.x11 android.permission.WRITE_SECURE_SETTINGS
termux-x11-preference "enableAccessibilityServiceAutomatically"="true"
```

Service name if enabling manually:
`com.termux.x11/com.termux.x11.utils.KeyInterceptor`.

## Guest packages / tools

### `awesome -c ... -k` fails

The patcher keeps a backup. Restore it and run again:

```bash
ls ~/.config/awesome/rc.lua.slate-backup-*
```

### dotfiles says `missing required commands`

The slate installer installs the base commands first. If you run dotfiles
manually, install the missing package or drop `DOTFILES_SKIP_DEPS=1`.

### dotfiles tries to use sudo

Use:

```bash
DOTFILES_NO_SUDO=1 DOTFILES_SKIP_DEPS=1 ./dotfiles --yes apply ...
```

`keyd` is skipped under proot by design.

### Playwright sandbox error

Use Chromium, `chromiumSandbox: false`, `--no-sandbox`,
`--disable-dev-shm-usage`. Install deps as root if needed.

### VS Code sandbox error

Run `~/.local/bin/code` (the wrapper), not the raw binary. `which code` should
point at the wrapper.

### `uv` hard-link error

```bash
export UV_LINK_MODE=copy
```

### `sudo` says `effective uid is not 0`

Use a root login for admin operations:

```bash
proot-distro login slate-debian --user root
```

The installer itself runs package installation through a root login. The
dotfiles installer uses `DOTFILES_NO_SUDO=1` so it never calls sudo.

### `makepkg` / fakeroot fails

Real fakeroot needs SysV IPC. Use `-bin` packages or a fake-root broker. Debian
is the better profile for this.

### `mise` not found

```bash
curl https://mise.run | sh
export PATH="$HOME/.local/bin:$PATH"
```

## Recovery

```bash
proot-distro backup --output ~/storage/downloads/slate-$(date +%F).tar.gz slate-debian
./install.sh --user yourname --recreate --yes
```

`--recreate` backs up the container before removing it. The backup is under
`~/.local/state/slate/backups/`.
