# brazo troubleshooting

## Installer

### `run this installer inside Termux`

Run it in the Termux app, not on a laptop shell. For a read-only plan on a
laptop, use:

```bash
BRAZO_TEST_MODE=1 ./install.sh --no-tui --dry-run --profile lean --user testuser \
  --distro debian --name debian --skip-termux --skip-android \
  --no-dotfiles --no-toolchain
```

### The wizard did not open

The wizard requires a TTY. It is also skipped by `--yes` and `--no-tui`, and by
any non-TTY stdin (pipes, CI, tests). Run `./install.sh` directly in Termux, or
remove those flags.

### The wizard is plain instead of gum

`gum` is optional. The installer tries to install it from Termux, then falls back
to the numbered plain wizard. Force the behavior with `--tui-backend gum` or
`--tui-backend plain`; use `--no-tui` for automation.

### The wizard layout is cramped or symbols are broken

Rotate to landscape or use a wider terminal. Set `BRAZO_ASCII=1` for ASCII
symbols, or `--no-color`/`NO_COLOR=1` to disable styling. The plain backend is
available with `--tui-backend plain`.

### Reset the wizard defaults

Delete `~/.local/state/brazo/answers.env`. The installer then derives defaults
from detection, existing containers and `~/.config/brazo/config` again.
Destructive choices such as recreate, force, dry run and verbose are never saved.

### Where is the install log?

`~/.local/state/brazo/logs/install-<timestamp>.log`. A failed phase prints the
path again. The wizard’s review screen shows warnings before anything changes.

### Why didn’t dotfiles run?

Dotfiles is an optional post-install step and is off by default. Select “Run
dotfiles after install” in the wizard, or pass `--with-dotfiles`. To apply it
later against an existing brazo container:

```bash
./install.sh --dotfiles-only
```

`--dotfiles PATH|URL|auto` only selects the source. `--dotfiles-only` skips the
wizard and the seven core phases.

### The dotfiles post-install step failed

brazo itself is still installed. The final summary marks the user layer as
“needs attention”. Inspect the log, then retry from Termux:

```bash
./install.sh --dotfiles-only
```

or inside the guest:

```bash
cd ~/dotfiles && ./dotfiles status
```

### Mod shortcuts trigger Android

Brazo uses **left Alt** as Awesome’s `modkey` (`Mod1`). Use `Alt+r` for rofi;
HyperOS reserves `Alt+D` for the on-screen keyboard, so `Alt+d` may not reach X.
If Super still reaches Android, check that `dexMetaKeyCapture:true` and
`filterOutWinkey:true` are set:

```bash
termux-x11-preference list | grep -E 'dexMetaKeyCapture|filterOutWinkey'
```

Then restart the session. The accessibility service must also be enabled:

```bash
termux-x11-preference "enableAccessibilityServiceAutomatically:true"
```

### Kitty opens and closes immediately

Kitty on Mesa llvmpipe can die with `Illegal instruction` under proot. Brazo
installs a `kitty` wrapper in `~/.local/bin` and `/usr/local/bin` that forces
`GALLIUM_DRIVER=softpipe` when the session is not using KGSL. Make sure the
wrapper is first on `PATH`:

```bash
type -a kitty
```

It should show `~/.local/bin/kitty` or `/usr/local/bin/kitty` before
`/usr/bin/kitty`. KGSL sessions keep the accelerated path.

### Helium opens and closes immediately

Helium's packaged desktop entry runs Chromium without the proot flags, so its
sandbox fails and the window never appears. Brazo installs
`/usr/local/bin/helium` and a user desktop entry that runs it. Reinstall Helium
from **Brazo-Packages** after updating Brazo, or check manually:

```bash
grep '^Exec=' ~/.local/share/applications/helium.desktop
```

It should point at `/usr/local/bin/helium`. The wrapper adds `--no-sandbox` and
`--disable-dev-shm-usage`; on KGSL it keeps GPU enabled, otherwise it adds
`--disable-gpu`.

### Rofi takes several seconds to open

Rofi's icon lookup is very slow under proot. Brazo disables drun icons and shows
the desktop comment instead; a cold start drops from about 3.5 s to 1.2 s. Check
the generated config:

```bash
grep -E 'show-icons|drun-display-format' ~/.config/rofi/config.rasi
```

`show-icons` must be `false`. If you re-enable icons, expect the slow launch to
return. Rofi's remaining startup cost is proot process/font loading; the desktop
cache did not make a measurable difference in testing.

### Shell commands, git, npm or app startup feel slow

First check the Termux `proot` version. Brazo needs `5.1.107.104` or newer;
older builds trap frequent syscalls because `proot-distro` passes a fake `6.17.0`
kernel release:

```bash
proot --version
pkg upgrade
```

The installer normally upgrades `proot` itself; `--skip-termux` skips that.
Also check that the desktop session is using the tunables:

```bash
grep GLIBC_TUNABLES ~/.config/brazo/session.env
# or, inside the guest from a Brazo session:
printf '%s\n' "$GLIBC_TUNABLES"
```

`start-awesome` sets `glibc.pthread.rseq=0:glibc.malloc.top_pad=16777216` unless
`session.env` exports a different `GLIBC_TUNABLES`.
On Debian testing it also sets `GLYCIN_DISABLE_SANDBOX=i-know-the-risks` because
glycin's bubblewrap sandbox fails under proot and breaks GTK/Awesome icons;
`session.env` can override it. In KGSL mode picom is disabled by default
because picom 13 paints the root black with the testing overlay. Keep the
container and project checkouts in Termux private storage (`~`), not on `/sdcard`; shared
storage goes through Android FUSE and is much slower under proot. These reduce
trap overhead only: Electron/Chromium startup and path-heavy work remain slower
than native Linux, and KGSL only fixes rendering.

### The extra-keys bar is in the way

It is hidden by default. To show or hide it:

```bash
termux-x11-preference "showAdditionalKbd:false"  # hide
termux-x11-preference "showAdditionalKbd:true"   # show
```

Stock Termux:X11 does not auto-hide it for a physical keyboard; it is a manual
preference (three-finger swipe down also toggles it on some setups).

### `brazo-packages` says an entry is external

The catalog entry needs a vendor repository, an AUR helper or a manual build.
The menu prints the hint from `payload/guest/packages.tsv`. VS Code and Debian
Helium have automated external installers. Arch Helium, Flea, Strata, PdfCraft
and opencode are manual or upstream installers. Do not expect the package list
to build an untested AUR package.

### `sudo` fails in the guest

`sudo` is not reliable in a proot user session. Package installs and removals go
through the Termux `Brazo-Packages` shortcut, which uses
`proot-distro login --user root`. Theme and wallpaper changes do not need root.

### `Termux:X11 is not installed`

Install `termux-x11-sharedUid-release.apk` from the nightly release, then open it
once. The companion package is `termux-x11-nightly`.

### The guessed guest user is wrong

The wizard defaults to `brazo` on Termux because `whoami` is an Android UID such
as `u0_a123`, not a Linux user. Edit the field in the wizard, or pass
`--user yourname` (lowercase, no spaces). An existing
`~/.config/brazo/config` or saved answers are used before the fallback. The
profile still defaults to `toolchain`; use `--profile lean` to change it.

### `proot-distro is missing`

```bash
pkg install -y proot-distro
```

### `no authorized adb device`

Pair wireless debugging or connect USB, then re-run. The installer does not fail
the whole setup; it prints the two commands to run.

### old proot-distro

The default Debian testing OCI image and the Arch tarball install need
`proot-distro >= 5.11`. Upgrade Termux packages. With an older `proot-distro`,
use the legacy Debian 13 command (`--distro debian --name debian`) or see the
Arch appendix for its old command.

### `Arch tarball checksum failed`

Delete the cached tarball and re-download:

```bash
rm -f ~/.cache/brazo/ArchLinuxARM-aarch64-latest.tar.gz*
```

## Session

### `Termux:X11 did not create its socket at :0`

Update Brazo first: the launcher no longer requires a filesystem socket
(`Termux:X11` may use an abstract socket). Stop any old session, then reopen:

```bash
bash ~/.shortcuts/Brazo-Stop
bash ~/.shortcuts/Brazo
```

If it still fails, read `~/brazo-x11.log`. The launcher stops an old container
and X server before starting, but a stale Termux:X11 process may need a reboot.

### Tapping Brazo opens another Termux session

Termux:Widget creates a new Termux terminal for every tap. Brazo now detects an
existing session, brings Termux:X11 forward, and exits; it does not start a
second proot/X server. The short-lived terminal session is a Termux:Widget
limitation — close it once if it stays in the notification. Use `Brazo-Stop` to
end the real session.

### Black screen / no Awesome

Check `~/brazo-session.log` in the guest and the Termux:X11 log.

```bash
pkill -f com.termux.x11.CmdEntryPoint
termux-x11 :0 -ac -dpi 120 -legacy-drawing &
```

### `glxinfo` is llvmpipe in kgsl mode

Stock Debian Mesa has no KGSL backend, even when `/dev/kgsl-3d0` is readable.
Check whether the overlay is installed:

```bash
brazo-mesa --status
```

Install it from **Brazo-Packages → system → Mesa KGSL overlay**, or:

```bash
brazo-mesa --install
```

Then restart Brazo. A working result looks like:

```text
OpenGL renderer string: Adreno (TM) 810
Accelerated: yes
```

The overlay is a pinned Mesa 27 development build. Remove it with
`brazo-mesa --remove`, which reinstalls the distribution Mesa packages. If KGSL
is still unstable, use `Brazo-SAFE`; the session starts in llvmpipe.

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

`termux-x11-preference "clipboardEnable:true"`. Test with `xclip`; text only.

### Super/Esc still go to Android

```bash
adb shell pm grant com.termux.x11 android.permission.WRITE_SECURE_SETTINGS
termux-x11-preference "enableAccessibilityServiceAutomatically:true"
```

Service name if enabling manually:
`com.termux.x11/com.termux.x11.utils.KeyInterceptor`.

## Guest packages / tools

### GTK apps keep the old colors

`brazo-theme` writes GTK3/GTK4 CSS, but a running app may not reload it. Restart
PCManFM, pavucontrol or the app in question. Check:

```bash
cat ~/.config/gtk-3.0/brazo-colors.css | head
grep brazo-colors.css ~/.config/gtk-3.0/gtk.css
```

### Nerd Font icons are missing

The installer downloads JetBrainsMono Nerd Font when the distro package is
missing. Force a cache rebuild and check the family:

```bash
fc-cache -f
fc-list | grep -i 'JetBrainsMono Nerd Font' | head
```

### `awesome -c ... -k` fails

The patcher keeps a backup. Restore it and run again:

```bash
ls ~/.config/awesome/rc.lua.brazo-backup-*
```

### dotfiles says `missing required commands`

The brazo installer installs the base commands first. If you run dotfiles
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
proot-distro login brazo-debian-testing --user root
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
proot-distro backup --output ~/storage/downloads/brazo-$(date +%F).tar.gz brazo-debian-testing
./install.sh --user yourname --recreate --yes
```

`--recreate` backs up the container before removing it. The backup is under
`~/.local/state/brazo/backups/`.
