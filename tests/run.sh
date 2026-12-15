#!/usr/bin/env bash
# Non-device tests for brazo. They use a temporary HOME and never touch the
# real configuration or the tablet.
set -Eeuo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf -- "$TMP"' EXIT

export HOME="$TMP/home"
export XDG_CONFIG_HOME="$TMP/home/.config"
export XDG_STATE_HOME="$TMP/home/.local/state"
export XDG_CACHE_HOME="$TMP/home/.cache"
mkdir -p "$HOME"

pass=0
fail=0
check() {
  local desc=$1; shift
  if "$@"; then
    printf 'ok   %s\n' "$desc"
    pass=$((pass + 1))
  else
    printf 'FAIL %s\n' "$desc" >&2
    fail=$((fail + 1))
  fi
}
check_not() {
  local desc=$1; shift
  if "$@"; then
    printf 'FAIL %s\n' "$desc" >&2
    fail=$((fail + 1))
  else
    printf 'ok   %s\n' "$desc"
    pass=$((pass + 1))
  fi
}

# --- shell syntax -----------------------------------------------------------

while IFS= read -r -d '' file; do
  check "bash -n ${file#"$ROOT"/}" bash -n "$file"
done < <(find "$ROOT" -path "$ROOT/.git" -prune -o -type f \
  \( -name '*.sh' -o -name 'brazo' -o -name 'brazo-safe' -o -name 'brazo-stop' \
     -o -name 'start-awesome' -o -name 'brazo-theme' -o -name 'brazo-doctor' \
     -o -name 'brazo-settings' -o -name 'brazo-packages' -o -name 'code-wrapper' \
     -o -name 'chromium-wrapper' -o -name 'kitty-wrapper' -o -name 'helium-wrapper' \
     -o -name 'brazo-mesa' \
     -o -name 'autostart.sh' -o -name 'setup-*' -o -name 'toolchain.sh' \) -print0)

# --- python syntax ----------------------------------------------------------

for file in "$ROOT"/payload/guest/*.py; do
  check "py_compile $(basename "$file")" python3 -m py_compile "$file"
done

# --- theme generator --------------------------------------------------------

theme_home="$TMP/theme-home"
mkdir -p "$theme_home"
check "theme list has six themes" bash -c \
  "python3 '$ROOT/payload/guest/theme-to-awesome.py' --theme-dir '$ROOT/payload/themes' --list | wc -l | grep -qx 6"

python3 "$ROOT/payload/guest/theme-to-awesome.py" \
  --theme-dir "$ROOT/payload/themes" --name catppuccin --home "$theme_home" >/dev/null
check "catppuccin lua generated" test -f "$theme_home/.config/awesome/brazo-theme.lua"
check "catppuccin lua contains background" grep -q 'background = "#1e1e2e"' "$theme_home/.config/awesome/brazo-theme.lua"
check "catppuccin kitty generated" grep -q '^background #1e1e2e$' "$theme_home/.config/kitty/brazo-theme.conf"
check "catppuccin rofi generated" grep -q '#1e1e2e' "$theme_home/.config/rofi/brazo.rasi"
check "catppuccin gtk3 colors generated" grep -q '^@define-color theme_bg_color #1e1e2e;$' "$theme_home/.config/gtk-3.0/brazo-colors.css"
check "catppuccin gtk3 import added" grep -q '@import url("brazo-colors.css");' "$theme_home/.config/gtk-3.0/gtk.css"
check "catppuccin gtk4 colors generated" grep -q '^@define-color theme_bg_color #1e1e2e;$' "$theme_home/.config/gtk-4.0/brazo-colors.css"
check "catppuccin gtk dark preference" grep -q '^gtk-application-prefer-dark-theme=1$' "$theme_home/.config/gtk-3.0/settings.ini"
check_not "alacritty fragment is skipped when alacritty is absent" test -e "$theme_home/.config/alacritty/theme.toml"
mkdir -p "$theme_home/.config/alacritty"
python3 "$ROOT/payload/guest/theme-to-awesome.py" \
  --theme-dir "$ROOT/payload/themes" --name catppuccin --home "$theme_home" >/dev/null
check "alacritty fragment is generated when its config exists" test -f "$theme_home/.config/alacritty/theme.toml"
check "alacritty fragment has catppuccin background" grep -q '^background = "#1e1e2e"$' "$theme_home/.config/alacritty/theme.toml"
check "alacritty fragment has normal palette" grep -Fqx '[colors.normal]' "$theme_home/.config/alacritty/theme.toml"
check "alacritty fragment has bright palette" grep -Fqx '[colors.bright]' "$theme_home/.config/alacritty/theme.toml"
python3 "$ROOT/payload/guest/theme-to-awesome.py" \
  --theme-dir "$ROOT/payload/themes" --name catppuccin --home "$theme_home" >/dev/null
check "gtk import is idempotent" test "$(grep -c '@import url("brazo-colors.css");' "$theme_home/.config/gtk-3.0/gtk.css")" = 1
check "gtk dark key is idempotent" test "$(grep -c '^gtk-application-prefer-dark-theme=' "$theme_home/.config/gtk-3.0/settings.ini")" = 1
check "alacritty fragment is idempotent" test "$(grep -Fxc '[colors.normal]' "$theme_home/.config/alacritty/theme.toml")" = 1
rm -rf "$theme_home/.config/alacritty"
python3 "$ROOT/payload/guest/theme-to-awesome.py" \
  --theme-dir "$ROOT/payload/themes" --name catppuccin --home "$theme_home" >/dev/null
check "uninstalled alacritty fragment is removed" test ! -e "$theme_home/.config/alacritty/theme.toml"

python3 "$ROOT/payload/guest/theme-to-awesome.py" \
  --theme-dir "$ROOT/payload/themes" --name daybreak --home "$theme_home" >/dev/null
check "daybreak named-ANSI palette maps" grep -q 'color1' "$theme_home/.config/awesome/brazo-theme.lua"
check "daybreak background" grep -q 'background = "#faf1e7"' "$theme_home/.config/awesome/brazo-theme.lua"
check "daybreak solid background file" grep -qx '#faf1e7' "$theme_home/.config/brazo/background"
check "daybreak wallpaper selected" grep -q '1-sunrise-mountains.png' "$theme_home/.config/brazo/wallpaper"
check "daybreak gtk light preference" grep -q '^gtk-application-prefer-dark-theme=0$' "$theme_home/.config/gtk-3.0/settings.ini"

python3 "$ROOT/payload/guest/theme-to-awesome.py" \
  --theme-dir "$ROOT/payload/themes" --name nightfall --home "$theme_home" >/dev/null
check "nightfall background" grep -q 'background = "#1c1a2a"' "$theme_home/.config/awesome/brazo-theme.lua"
check "nightfall named-ANSI palette maps" grep -q 'color15 = "#fffdf9"' "$theme_home/.config/awesome/brazo-theme.lua"

# --- brazo-theme CLI and pinned wallpaper --------------------------------

theme_cli="$TMP/theme-cli"
mkdir -p "$theme_cli"
run_theme_cli() {
  env HOME="$theme_cli" XDG_CONFIG_HOME="$theme_cli/.config" \
    BRAZO_THEME_ROOT="$ROOT/payload/themes" \
    BRAZO_THEME_GENERATOR="$ROOT/payload/guest/theme-to-awesome.py" \
    BRAZO_THEME_NO_RELOAD=1 \
    bash "$ROOT/payload/guest/brazo-theme" "$@"
}
run_theme_cli catppuccin >/dev/null
check "brazo-theme reports current theme" test "$(run_theme_cli --current)" = catppuccin
check "brazo-theme lists six themes" test "$(run_theme_cli --list | wc -l)" = 6

printf 'custom wallpaper\n' > "$theme_cli/custom.png"
mkdir -p "$theme_cli/.config/brazo"
printf '%s\n' "$theme_cli/custom.png" > "$theme_cli/.config/brazo/wallpaper"
: > "$theme_cli/.config/brazo/wallpaper-pin"
run_theme_cli daybreak >/dev/null
check "pinned wallpaper survives a theme switch" grep -qx "$theme_cli/custom.png" "$theme_cli/.config/brazo/wallpaper"
check "theme switch still changes the theme" test "$(run_theme_cli --current)" = daybreak

# --- optional package catalog ---------------------------------------------

catalog="$ROOT/payload/guest/packages.tsv"
check "package catalog has eight fields" bash -c \
  "awk -F'\t' '!/^#/ && NF != 8 { exit 1 }' '$catalog'"
check "package catalog ids are unique" bash -c \
  "cut -f2 '$catalog' | grep -v '^#' | sort | uniq -d | grep -q . && exit 1 || exit 0"
check "package catalog has no Google Chrome" bash -c \
  "! grep -qiE '(^|[[:space:]])(google-chrome|chrome)([[:space:]]|\$)' '$catalog'"
required_categories=(system ai cli services development editor browser file-manager terminal media documents images)
missing_categories=()
for category in "${required_categories[@]}"; do
  cut -f1 "$catalog" | grep -qx "$category" || missing_categories+=("$category")
done
check "package catalog has required categories" test "${#missing_categories[@]}" -eq 0
check "repo entries have at least one package" bash -c \
  "awk -F'\t' '!/^#/ && \$7 == \"repo\" && \$5 == \"\" && \$6 == \"\" { exit 1 }' '$catalog'"
check "external entries have no package cell" bash -c \
  "awk -F'\t' '!/^#/ && \$7 == \"external\" && (\$5 != \"\" || \$6 != \"\") { exit 1 }' '$catalog'"
check "package catalog kinds are valid" bash -c \
  "awk -F'\t' '!/^#/ && \$7 != \"repo\" && \$7 != \"external\" { exit 1 }' '$catalog'"
check "package catalog ids and labels are nonempty" bash -c \
  "awk -F'\t' '!/^#/ && (\$2 == \"\" || \$3 == \"\") { exit 1 }' '$catalog'"

BRAZO_CATALOG="$catalog" bash "$ROOT/payload/guest/brazo-packages" --list > "$TMP/packages-list"
check "package list prints system category" grep -q '^system' "$TMP/packages-list"
check "package list marks external entries" grep -q 'external' "$TMP/packages-list"
BRAZO_CATALOG="$catalog" BRAZO_DISTRO_OVERRIDE=debian \
  bash "$ROOT/payload/guest/brazo-packages" --dump editor > "$TMP/editor-rows"
check "package menu rows are tab-separated" bash -c   "awk -F'\t' 'NF != 3 { exit 1 }' '$TMP/editor-rows'"
check "package menu marks external rows" grep -q 'VS Code \[external\]' "$TMP/editor-rows"
check "brazo-settings has help" bash "$ROOT/payload/guest/brazo-settings" --help >/dev/null
check "brazo-mesa has help" bash "$ROOT/payload/guest/brazo-mesa" --help >/dev/null
check "decision log exists" test -s "$ROOT/docs/decisions.md"
check "decision log covers launcher wrappers" grep -q 'Kitty runs through a softpipe wrapper' "$ROOT/docs/decisions.md"
check "decision log covers Helium" grep -q 'Helium has a proot wrapper' "$ROOT/docs/decisions.md"
check "decision log covers rofi icons" grep -q 'Rofi icons are disabled' "$ROOT/docs/decisions.md"
check "decision log covers KGSL/Mesa" grep -q 'lfdevs Mesa overlay is used for KGSL' "$ROOT/docs/decisions.md"
check "README links the decision log" grep -q 'docs/decisions.md' "$ROOT/README.md"
check "architecture links the decision log" grep -q 'decisions.md' "$ROOT/docs/architecture.md"
check "agent notes link the decision log" grep -q 'docs/decisions.md' "$ROOT/AGENTS.md"

settings_home="$TMP/settings-home"
fakebin="$TMP/fakebin"
mkdir -p "$settings_home" "$fakebin"
cat > "$fakebin/brazo-theme" <<'EOF'
#!/bin/sh
if [ "${1:-}" = --current ]; then
  echo catppuccin
  exit 0
fi
printf '%s\n' "$*" > "$SETTINGS_THEME_LOG"
EOF
chmod +x "$fakebin/brazo-theme"
settings_wall="$settings_home/wall.png"
printf 'image\n' > "$settings_wall"
env -u DISPLAY HOME="$settings_home" XDG_CONFIG_HOME="$settings_home/.config" \
  PATH="$fakebin:$PATH" SETTINGS_THEME_LOG="$TMP/theme-called" \
  bash "$ROOT/payload/guest/brazo-settings" --theme everforest
check "brazo-settings --theme calls brazo-theme" grep -qx 'everforest' "$TMP/theme-called"
env -u DISPLAY HOME="$settings_home" XDG_CONFIG_HOME="$settings_home/.config" \
  PATH="$fakebin:$PATH" SETTINGS_THEME_LOG="$TMP/theme-called" \
  bash "$ROOT/payload/guest/brazo-settings" --wallpaper "$settings_wall"
check "brazo-settings --wallpaper writes the pointer" grep -qx "$settings_wall" "$settings_home/.config/brazo/wallpaper"
check "brazo-settings --wallpaper pins the choice" test -f "$settings_home/.config/brazo/wallpaper-pin"

cat > "$fakebin/fzf" <<'EOF'
#!/bin/sh
if [ ! -e "$FZF_STATE" ]; then
  printf 'Wallpaper\n'
  : > "$FZF_STATE"
else
  head -n1
fi
EOF
chmod +x "$fakebin/fzf"
rm -f "$TMP/fzf-state"
env -u DISPLAY HOME="$settings_home" XDG_CONFIG_HOME="$settings_home/.config"   PATH="$fakebin:$PATH" SETTINGS_THEME_LOG="$TMP/theme-called"   FZF_STATE="$TMP/fzf-state" BRAZO_THEME_ROOT="$ROOT/payload/themes"   bash "$ROOT/payload/guest/brazo-settings"
check "settings wallpaper menu survives missing user dirs" test ! -e "$settings_home/.config/brazo/wallpaper-pin"
check "settings theme menu calls brazo-theme" grep -qx 'catppuccin' "$TMP/theme-called"

check_not "Alacritty is not a base Debian package" grep -q 'alacritty' "$ROOT/payload/guest/setup-debian.sh"
check_not "Alacritty is not a base Arch package" grep -q 'alacritty' "$ROOT/payload/guest/setup-arch.sh"
check_not "Neovim is not a base Debian package" grep -q 'neovim' "$ROOT/payload/guest/setup-debian.sh"
check_not "Neovim is not a base Arch package" grep -q 'neovim' "$ROOT/payload/guest/setup-arch.sh"
check "Kitty and Xfce4-terminal are the base terminals" grep -q 'kitty xfce4-terminal' "$ROOT/payload/guest/setup-debian.sh"
check "safe mode selects Xfce4-terminal" grep -q 'BRAZO_TERMINAL=xfce4-terminal' "$ROOT/payload/guest/start-awesome"
check "llvmpipe path exports the terminal" grep -q 'export TERMINAL="\$BRAZO_TERMINAL"' "$ROOT/payload/guest/start-awesome"
check "rofi has run/window/ssh modes" grep -q 'modi: "drun,run,window,ssh"' "$ROOT/payload/guest/setup-common.sh"
check "rofi settings are in a configuration block" grep -q '^configuration {' "$ROOT/payload/guest/setup-common.sh"
check "rofi imports the local theme" grep -q '@import "brazo.rasi"' "$ROOT/payload/guest/setup-common.sh"
check "rofi rows inherit the dark background" grep -q 'element normal.normal' "$ROOT/payload/guest/theme-to-awesome.py"
check "Nerd Font is installed" grep -q 'install_nerd_font' "$ROOT/payload/guest/setup-common.sh"
check "Arch installs the Nerd Font package" grep -q 'ttf-jetbrains-mono-nerd' "$ROOT/payload/guest/setup-arch.sh"
check "Debian installs the SVG pixbuf loader" grep -q 'librsvg2-common' "$ROOT/payload/guest/setup-debian.sh"
check "Arch installs the SVG pixbuf loader" grep -q 'adwaita-icon-theme gnome-themes-extra librsvg' "$ROOT/payload/guest/setup-arch.sh"
check "Templates directory is created" grep -q 'BRAZO_HOME/Templates' "$ROOT/payload/guest/setup-common.sh"
check "Termux:X11 preferences use key:value" grep -q 'displayResolutionMode:exact' "$ROOT/lib/phases.sh"
check "extra keys bar is hidden" grep -q 'showAdditionalKbd:false' "$ROOT/lib/phases.sh"
check "system shortcuts are intercepted" grep -q 'dexMetaKeyCapture:true' "$ROOT/lib/phases.sh"
check "Windows key is filtered" grep -q 'filterOutWinkey:true' "$ROOT/lib/phases.sh"
check_not "Termux:X11 preferences no longer use key=value" grep -q 'displayResolutionMode=' "$ROOT/lib/phases.sh"
check "guest user gets a primary group" grep -q 'groupadd "$BRAZO_USER"' "$ROOT/payload/guest/setup-debian.sh"
check "proot-distro version comes from help" grep -q 'proot-distro help' "$ROOT/lib/detect.sh"
check "proot version comes from --version" grep -q 'proot --version' "$ROOT/lib/detect.sh"
check "current proot version is accepted" bash -c \
  "source '$ROOT/lib/common.sh'; source '$ROOT/lib/detect.sh'; BRAZO_PROOT_VERSION=5.1.107.104; proot_is_current"
check "older proot version is rejected" bash -c \
  "source '$ROOT/lib/common.sh'; source '$ROOT/lib/detect.sh'; BRAZO_PROOT_VERSION=5.1.107.103; ! proot_is_current"
check "newer proot version is accepted" bash -c \
  "source '$ROOT/lib/common.sh'; source '$ROOT/lib/detect.sh'; BRAZO_PROOT_VERSION=5.2.0; proot_is_current"
check "preflight warns about old proot" grep -q 'older than \$BRAZO_PROOT_MIN_VERSION' "$ROOT/lib/phases.sh"
check "Termux phase upgrades only proot" grep -q 'only-upgrade proot' "$ROOT/lib/phases.sh"
check "session avoids blocked rseq traps" grep -q 'glibc.pthread.rseq=0' "$ROOT/payload/guest/start-awesome"
check "session reduces traced brk growth" grep -q 'glibc.malloc.top_pad=16777216' "$ROOT/payload/guest/start-awesome"
check "session tunables respect an existing value" grep -Fq 'if [[ -z ${GLIBC_TUNABLES:-} ]]' "$ROOT/payload/guest/start-awesome"
check "session disables glycin's proot-incompatible sandbox" grep -q 'GLYCIN_DISABLE_SANDBOX="i-know-the-risks"' "$ROOT/payload/guest/start-awesome"
check "KGSL mode leaves picom off by default" grep -Fq 'BRAZO_PICOM="${BRAZO_PICOM:-0}"' "$ROOT/payload/guest/start-awesome"
check "session PATH includes mise shims" grep -q 'PATH="\$HOME/.local/bin:\$HOME/.local/share/mise/shims:\$PATH"' "$ROOT/payload/guest/start-awesome"
check "bashrc adds mise shims" grep -q 'brazo mise shims' "$ROOT/payload/guest/setup-common.sh"
check "payload is staged outside shared /tmp" grep -q '/opt/brazo-payload/guest/setup.sh' "$ROOT/lib/phases.sh"
check_not "payload no longer uses the shared /tmp path" grep -q '/tmp/brazo-payload' "$ROOT/lib/phases.sh"
check_not "dotfiles payload no longer uses shared /tmp" grep -q '/tmp/brazo-dotfiles' "$ROOT/lib/phases.sh"
check "package menu installs Helium on Debian" grep -q 'helium-bin$' "$ROOT/payload/guest/brazo-packages"
check "package menu installs VS Code" grep -q 'code_arm64.deb' "$ROOT/payload/guest/brazo-packages"
check "package menu has a main menu" grep -q 'Remove packages' "$ROOT/payload/guest/brazo-packages"
check "package categories can go back" grep -q 'Esc back to menu' "$ROOT/payload/guest/brazo-packages"
check "package menu confirms exit" grep -q 'Exit brazo-packages?' "$ROOT/payload/guest/brazo-packages"
check "package removal purges configuration" grep -q 'apt-get purge -y --auto-remove' "$ROOT/payload/guest/brazo-packages"
check "package removal reports kept files" grep -q 'shared with other installed packages' "$ROOT/payload/guest/brazo-packages"
check "package removal keeps user data" grep -q 'home-directory files are not touched' "$ROOT/payload/guest/brazo-packages"
check "package removal cleans Brazo files" grep -q 'known_brazo_files' "$ROOT/payload/guest/brazo-packages"
check "package removal handles external apps" grep -q 'remove_external' "$ROOT/payload/guest/brazo-packages"
check "package removal simulates dependency changes" grep -q 'parse_apt_removal' "$ROOT/payload/guest/brazo-packages"
check "external menu rows keep an empty-field placeholder" grep -q '${pkg:--}' "$ROOT/payload/guest/brazo-packages"
check "Helium is launched through a proot wrapper" grep -q 'no-sandbox' "$ROOT/payload/guest/helium-wrapper"
check "Chromium is launched through a proot wrapper" grep -q -- '--no-sandbox --disable-dev-shm-usage' "$ROOT/payload/guest/chromium-wrapper"
check "Chromium wrapper disables GPU outside KGSL" grep -q -- '--disable-gpu' "$ROOT/payload/guest/chromium-wrapper"
check "package menu installs the Chromium wrapper" grep -q 'install_chromium_wrapper' "$ROOT/payload/guest/brazo-packages"
check "setup installs the Chromium wrapper" grep -q 'chromium-wrapper' "$ROOT/payload/guest/setup-common.sh"
check "Helium desktop uses the wrapper" grep -q 'Exec=/usr/local/bin/helium' "$ROOT/payload/guest/brazo-packages"
check "VS Code shadows the packaged desktop entry" grep -q 'com.microsoft.VSCode.desktop' "$ROOT/payload/guest/brazo-packages"
check "rofi icons are disabled for speed" grep -q 'show-icons: false' "$ROOT/payload/guest/setup-common.sh"
check "rofi displays desktop comments" grep -q 'drun-display-format:.*{comment}' "$ROOT/payload/guest/setup-common.sh"
check "rofi keybinding no longer forces icons" grep -q 'rofi -show drun") end' "$ROOT/payload/guest/configure-awesome.py"
check_not "rofi keybinding does not use -show-icons" grep -q 'rofi -show drun -show-icons' "$ROOT/payload/guest/configure-awesome.py"
check "Mesa overlay is checksummed" grep -q 'sha256sum -c' "$ROOT/payload/guest/brazo-mesa"
check "Mesa overlay verifies KGSL" grep -q 'MESA_LOADER_DRIVER_OVERRIDE=kgsl' "$ROOT/payload/guest/brazo-mesa"
check "Mesa overlay is installed by setup" grep -q '/usr/local/bin/brazo-mesa' "$ROOT/payload/guest/setup-common.sh"
check "package catalog includes the Mesa overlay" grep -q '^system.*mesa-kgsl' "$ROOT/payload/guest/packages.tsv"
check "Termux package wrapper passes the guest user" grep -q 'BRAZO_USER=' "$ROOT/payload/termux/brazo-packages"
check "launcher defaults TMPDIR" grep -q 'TMPDIR="${TMPDIR:-${PREFIX:' "$ROOT/payload/termux/brazo"
check "stop kills the container session" grep -q 'proot-distro kill "$BRAZO_DISTRO"' "$ROOT/payload/termux/brazo-stop"
check "launcher refuses a duplicate session" grep -q 'session already running' "$ROOT/payload/termux/brazo"
check "launcher has a startup lock" grep -q 'startup already in progress' "$ROOT/payload/termux/brazo"
check "launcher stops an old container session" grep -q 'proot-distro kill "$BRAZO_DISTRO"' "$ROOT/payload/termux/brazo"
check "launcher logs Termux:X11 failures" grep -q 'brazo-x11.log' "$ROOT/payload/termux/brazo"
check "stop kills Termux:X11 by command line" grep -q "pkill -f 'termux-x11 .*:'" "$ROOT/payload/termux/brazo-stop"
check "code wrapper template is installed" grep -q 'code-wrapper' "$ROOT/payload/guest/setup-common.sh"
check "kitty uses the softpipe wrapper" grep -q 'GALLIUM_DRIVER=softpipe' "$ROOT/payload/guest/kitty-wrapper"
check "Brazo Settings has a desktop entry" grep -q 'Name=Brazo Settings' "$ROOT/payload/guest/setup-common.sh"
check "Debian base includes python3" grep -q 'openssh-client python3' "$ROOT/payload/guest/setup-debian.sh"
check "Arch base includes python" grep -q 'openssh python' "$ROOT/payload/guest/setup-arch.sh"

# --- Awesome patcher -------------------------------------------------------

rc="$TMP/rc.lua"
cat > "$rc" <<'EOF'
local gears = require("gears")
local awful = require("awful")
local beautiful = require("beautiful")
beautiful.init(gears.filesystem.get_themes_dir() .. "theme.lua")
modkey = "Mod4"
terminal = "xterm"
awful.tag({ "1", "2" }, s, awful.layout.layouts[1])
awful.wibar({ position = "top", screen = s })
awful.titlebar(c) :
root.keys(globalkeys)
EOF

python3 "$ROOT/payload/guest/configure-awesome.py" --file "$rc" >/dev/null
check "awesome theme include" grep -q 'get_configuration_dir() .. "theme.lua"' "$rc"
check "awesome terminal" grep -q 'terminal = os.getenv("BRAZO_TERMINAL") or "kitty"' "$rc"
check "awesome modkey is Alt" grep -q '^modkey = "Mod1"$' "$rc"
check "awesome dpi helper" grep -q 'local dpi = require' "$rc"
check "awesome wibar height" grep -q 'height = dpi(36)' "$rc"
check "awesome titlebar size" grep -q 'awful.titlebar(c, { size = dpi(36) })' "$rc"
check "awesome key block" grep -q 'brazo keybindings' "$rc"
check "awesome file manager binding" grep -q 'awful.spawn("pcmanfm")' "$rc"
check "awesome safe terminal binding" grep -q 'awful.spawn("xfce4-terminal")' "$rc"
check "awesome run mode" grep -q 'rofi -show run' "$rc"
check "awesome has Alt+r launcher" grep -q 'awful.key({ modkey }, "r"' "$rc"
check "awesome window mode" grep -q 'rofi -show window' "$rc"
check "awesome settings binding" grep -q 'brazo-settings' "$rc"
check_not "awesome does not bind a broken sudo package menu" grep -q 'sudo brazo-packages' "$rc"
check "awesome autostart block" grep -q 'brazo autostart' "$rc"

cp "$rc" "$TMP/rc.after1"
python3 "$ROOT/payload/guest/configure-awesome.py" --file "$rc" >/dev/null
check "awesome patcher is idempotent" cmp -s "$rc" "$TMP/rc.after1"
check "awesome key block appears once" test "$(grep -c 'brazo keybindings' "$rc")" = 2

rc_old="$TMP/rc-old.lua"
cat > "$rc_old" <<'EOF'
local gears = require("gears")
local awful = require("awful")
local beautiful = require("beautiful")
beautiful.init(gears.filesystem.get_themes_dir() .. "theme.lua")
terminal = "xterm"
root.keys(globalkeys)
-- >>> brazo keybindings >>>
globalkeys = gears.table.join(globalkeys,
    awful.key({ modkey }, "e", function() awful.spawn("code") end,
              { description = "VS Code", group = "launcher" })
)
-- <<< brazo keybindings <<<
EOF
python3 "$ROOT/payload/guest/configure-awesome.py" --file "$rc_old" >/dev/null
check_not "awesome old editor binding is replaced" grep -q 'awful.spawn("code")' "$rc_old"
check "awesome old block gains file manager" grep -q 'awful.spawn("pcmanfm")' "$rc_old"

# --- dry-run plan -----------------------------------------------------------
check "help exits successfully" bash -c "cd '$ROOT' && ./install.sh --help >/dev/null"
check "version prints" bash -c "cd '$ROOT' && ./install.sh --version | grep -qx 'brazo 0.2.0'"

# The host is not an Android tablet; BRAZO_TEST_MODE bypasses the hardware
# checks, and skip flags keep the dry run read-only.
(
  cd "$ROOT"
  BRAZO_TEST_MODE=1 ./install.sh \
    --dry-run --no-tui --distro debian --name debian --user testuser \
    --skip-termux --skip-android --no-dotfiles --no-toolchain
) >"$TMP/dryrun.log" 2>&1
check "dry-run exits successfully" test $? -eq 0
check "dry-run prints a plan" grep -q '\[plan\]' "$TMP/dryrun.log"
check "explicit --distro debian is Debian 13" grep -q '^distro:       debian$' "$TMP/dryrun.log"
check "toolchain is the default profile" grep -q '^profile:      toolchain$' "$TMP/dryrun.log"
check "catppuccin is the default theme" grep -q '^theme:        catppuccin$' "$TMP/dryrun.log"
check "dotfiles default branch is master" grep -q '^dotfiles ref: master$' "$TMP/dryrun.log"
check "dry-run does not write a real config" test ! -e "$HOME/.config/brazo/config"

# Debian testing is the default distro and default container name.
(
  cd "$ROOT"
  BRAZO_TEST_MODE=1 ./install.sh \
    --dry-run --no-tui --user testuser \
    --skip-termux --skip-android --no-dotfiles --no-toolchain
) >"$TMP/default-distro.log" 2>&1
check "default distro is Debian testing" grep -q '^distro:       debian-testing$' "$TMP/default-distro.log"
check "default container is brazo-debian-testing" grep -q '^container:    brazo-debian-testing$' "$TMP/default-distro.log"
(
  cd "$ROOT"
  BRAZO_TEST_MODE=1 ./install.sh \
    --dry-run --no-tui --distro debian-testing --name brazo-plan-testing --user testuser \
    --skip-termux --skip-android --no-dotfiles --no-toolchain
) >"$TMP/plan-testing.log" 2>&1
check "testing plan installs debian:testing" grep -q 'proot-distro install --name brazo-plan-testing debian:testing' "$TMP/plan-testing.log"
(
  cd "$ROOT"
  BRAZO_TEST_MODE=1 ./install.sh \
    --dry-run --no-tui --distro debian --name brazo-plan-stable --user testuser \
    --skip-termux --skip-android --no-dotfiles --no-toolchain
) >"$TMP/plan-stable.log" 2>&1
check "stable plan installs debian:trixie" grep -q 'proot-distro install --name brazo-plan-stable debian:trixie' "$TMP/plan-stable.log"
check "wizard offers Debian testing as recommended" grep -q 'Debian testing (recommended)' "$ROOT/lib/wizard.sh"
check "wizard keeps Debian 13 stable" grep -q 'Debian 13 (stable)' "$ROOT/lib/wizard.sh"
check "wizard keeps Arch Linux ARM" grep -q 'Arch Linux ARM' "$ROOT/lib/wizard.sh"
check "guest setup accepts debian-testing" grep -q 'debian|debian-testing)' "$ROOT/payload/guest/setup.sh"
check "Mesa overlay has a Debian testing asset" grep -q 'debian_testing_arm64' "$ROOT/payload/guest/brazo-mesa"

if ( cd "$ROOT" && ./install.sh --dry-run --no-tui --distro nope --user testuser \
      --skip-termux --skip-android --no-dotfiles --no-toolchain >/dev/null 2>&1 ); then
  printf 'FAIL unknown distro is rejected\n' >&2
  fail=$((fail + 1))
else
  printf 'ok   unknown distro is rejected\n'
  pass=$((pass + 1))
fi

# Dotfiles is optional post-install and off by default.
(
  cd "$ROOT"
  BRAZO_TEST_MODE=1 ./install.sh --dry-run --no-tui \
    --distro debian --name debian --user testuser \
    --skip-termux --skip-android --no-toolchain
) >"$TMP/default-off.log" 2>&1
check "dotfiles is off by default" grep -q '^dotfiles:     disabled$' "$TMP/default-off.log"
check_not "default install has no post-install dotfiles" grep -q 'Optional post-install: dotfiles' "$TMP/default-off.log"
check "core install has seven phases" grep -q '\[7/7\] Verify' "$TMP/default-off.log"

(
  cd "$ROOT"
  BRAZO_TEST_MODE=1 ./install.sh --dry-run --no-tui --with-dotfiles \
    --distro debian --name debian --user testuser \
    --skip-termux --skip-android --no-toolchain
) >"$TMP/with-dotfiles.log" 2>&1
check "with-dotfiles enables the post-install step" grep -q '^dotfiles:     auto$' "$TMP/with-dotfiles.log"
check "post-install dotfiles header appears" grep -q 'Optional post-install: dotfiles' "$TMP/with-dotfiles.log"
check "post-install dotfiles follow verify" bash -c \
  "awk '/\\[7\\/7\\] Verify/{v=NR} /Optional post-install: dotfiles/{p=NR} END{exit !(v && p && v < p)}' '$TMP/with-dotfiles.log'"
check "dotfiles plan runs after the core" grep -q '\[plan\].*git.*clone.*dotfiles' "$TMP/with-dotfiles.log"

# The guest user is guessed when --user is omitted.
(
  cd "$ROOT"
  USER=testuser BRAZO_STATE_DIR="$TMP/guess-state" BRAZO_TEST_MODE=1 ./install.sh \
    --dry-run --no-tui --distro debian --name debian \
    --skip-termux --skip-android --no-dotfiles --no-toolchain
) >"$TMP/guess.log" 2>&1
check "guest user is guessed" grep -q '^user:         testuser$' "$TMP/guess.log"

# Backward-compatible aliases still work, but map to toolchain.
(
  cd "$ROOT"
  BRAZO_TEST_MODE=1 ./install.sh \
    --dry-run --no-tui --distro debian --name debian --user testuser \
    --profile dev --skip-termux --skip-android --no-dotfiles
) >"$TMP/alias.log" 2>&1
check "dev alias maps to toolchain" grep -q '^profile:      toolchain$' "$TMP/alias.log"
check "dev alias warns about deprecation" grep -q "profile 'dev' is deprecated" "$TMP/alias.log"

if ( cd "$ROOT" && ./install.sh --dry-run --no-tui --profile full --user testuser \
      --skip-termux --skip-android --no-dotfiles --no-toolchain >/dev/null 2>&1 ); then
  printf 'FAIL full profile was removed\n' >&2
  fail=$((fail + 1))
else
  printf 'ok   full profile is gone\n'
  pass=$((pass + 1))
fi

if ( cd "$ROOT" && ./install.sh --dry-run --no-tui --user root \
      --skip-termux --skip-android --no-dotfiles --no-toolchain >/dev/null 2>&1 ); then
  printf 'FAIL root guest user is rejected\n' >&2
  fail=$((fail + 1))
else
  printf 'ok   root guest user is rejected\n'
  pass=$((pass + 1))
fi

# Theme, dotfiles flags and aliases are part of the non-TUI contract.
(
  cd "$ROOT"
  BRAZO_TEST_MODE=1 ./install.sh --dry-run --no-tui \
    --distro debian --name debian --user testuser --theme daybreak \
    --dotfiles-update --no-dev --skip-termux --skip-android \
    --no-dotfiles >"$TMP/flags.log" 2>&1
)
check "theme flag is resolved" grep -q '^theme:        daybreak$' "$TMP/flags.log"
check "dotfiles update flag is resolved" grep -q '^dotfiles upd: yes$' "$TMP/flags.log"
check "no-dev alias disables the toolchain" grep -q '^toolchain:    no$' "$TMP/flags.log"

# --tui is a no-op without a TTY; it must not hang a script or CI.
timeout 15s bash -c "cd '$ROOT' && BRAZO_TEST_MODE=1 ./install.sh --tui --dry-run \
  --distro debian --name debian --user testuser --skip-termux --skip-android \
  --no-dotfiles --no-toolchain < /dev/null" >"$TMP/tui-nontty.log" 2>&1
check "--tui bypasses safely without a TTY" test $? -eq 0

check "unknown theme is rejected" bash -c \
  "cd '$ROOT' && ./install.sh --dry-run --no-tui --theme nope --user testuser \
   --skip-termux --skip-android --no-dotfiles --no-toolchain >/dev/null 2>&1; test \$? -ne 0"

plain_choice=$(printf '2\n' | bash -c \
  "source '$ROOT/lib/common.sh'; source '$ROOT/lib/tui.sh'; TUI_BACKEND=plain; tui_menu Pick one two" 2>/dev/null)
check "plain menu returns only the selection" test "$plain_choice" = two

(
  cd "$ROOT"
  BRAZO_TEST_MODE=1 ./install.sh --dry-run --no-tui --no-color \
    --distro debian --name debian --user testuser \
    --skip-termux --skip-android --no-dotfiles --no-toolchain
) >"$TMP/no-color.log" 2>&1
check_not "no-color disables ANSI output" grep -q $'\033' "$TMP/no-color.log"

# Existing session config and saved answers seed the wizard; explicit flags win.
(
  export HOME="$TMP/defaults-home"
  export XDG_STATE_HOME="$TMP/defaults-state"
  mkdir -p "$HOME/.config/brazo" "$XDG_STATE_HOME/brazo"
  printf 'BRAZO_DISTRO=existing-container\nBRAZO_DISTRO_FAMILY=arch\nBRAZO_GPU_MODE=kgsl\nBRAZO_RESOLUTION=1600x1024\nBRAZO_DPI=140\nBRAZO_THEME=daybreak\n' \
    > "$HOME/.config/brazo/config"
  printf 'BRAZO_NAME=answer-container\nBRAZO_GPU_MODE=llvmpipe\nBRAZO_THEME=everforest\nBRAZO_WITH_DOTFILES=1\n' \
    > "$XDG_STATE_HOME/brazo/answers.env"
  # shellcheck source=/dev/null
  source "$ROOT/lib/common.sh"
  # shellcheck source=/dev/null
  source "$ROOT/lib/args.sh"
  load_session_defaults
  load_answers
  printf '%s|%s|%s|%s|%s|%s|%s\n' "$NAME" "$GPU_MODE" "$RESOLUTION" "$DPI" "$THEME" "$DISTRO" "$WITH_DOTFILES"
  GPU_MODE=auto
  GPU_EXPLICIT=1
  load_answers
  printf 'explicit|%s\n' "$GPU_MODE"
) >"$TMP/defaults.log" 2>&1
check "session config preselects the container" grep -q '^answer-container|' "$TMP/defaults.log"
check "saved answers override the session config" grep -q '^answer-container|llvmpipe|1600x1024|140|everforest|arch|0$' "$TMP/defaults.log"
check "explicit flags survive saved answers" grep -q '^explicit|auto$' "$TMP/defaults.log"
check "saved answers do not enable dotfiles" grep -q '^answer-container|.*|0$' "$TMP/defaults.log"

# New config format records the distro id separately from its package family.
(
  export HOME="$TMP/newconfig-home"
  mkdir -p "$HOME/.config/brazo"
  printf 'BRAZO_DISTRO=brazo-debian-testing\nBRAZO_DISTRO_ID=debian-testing\nBRAZO_DISTRO_FAMILY=debian\n' \
    > "$HOME/.config/brazo/config"
  # shellcheck source=/dev/null
  source "$ROOT/lib/common.sh"
  # shellcheck source=/dev/null
  source "$ROOT/lib/args.sh"
  load_session_defaults
  printf '%s|%s\n' "$NAME" "$DISTRO"
) >"$TMP/newconfig.log" 2>&1
check "config distro id wins over package family" grep -qx 'brazo-debian-testing|debian-testing' "$TMP/newconfig.log"

# --- brazo/dotfiles boundary ------------------------------------------------

mkdir -p "$TMP/local-dotfiles"
printf '#!/bin/sh\nexit 0\n' > "$TMP/local-dotfiles/dotfiles"
chmod +x "$TMP/local-dotfiles/dotfiles"
(
  cd "$ROOT"
  BRAZO_TEST_MODE=1 ./install.sh --dry-run --no-tui \
    --distro debian --name debian --user testuser \
    --with-dotfiles --dotfiles "$TMP/local-dotfiles" \
    --skip-termux --skip-android --no-toolchain
) >"$TMP/local-dotfiles.log" 2>&1
check "local dotfiles source is staged" grep -q 'cloning the local dotfiles checkout' "$TMP/local-dotfiles.log"
check_not "local dotfiles staging never deletes the checkout" grep -q 'rm -rf ~/dotfiles' "$TMP/local-dotfiles.log"

# --dotfiles-only skips the core phases and requires an existing container.
mkdir -p "$TMP/fakebin"
printf '#!/bin/sh\nif [ "$1" = help ]; then echo "proot-distro 5.11.0"; fi\nif [ "$1" = list ]; then echo debian; fi\nexit 0\n' > "$TMP/fakebin/proot-distro"
chmod +x "$TMP/fakebin/proot-distro"

# Preflight reports an old proot and stays quiet for a current one.
mkdir -p "$TMP/old-proot" "$TMP/current-proot"
printf '#!/bin/sh\necho "proot 5.1.107.103"\n' > "$TMP/old-proot/proot"
printf '#!/bin/sh\necho "proot 5.1.107.104"\n' > "$TMP/current-proot/proot"
chmod +x "$TMP/old-proot/proot" "$TMP/current-proot/proot"
(
  cd "$ROOT"
  PATH="$TMP/old-proot:$TMP/fakebin:$PATH" BRAZO_TEST_MODE=1 ./install.sh \
    --dry-run --no-tui --distro debian --name debian --user testuser \
    --skip-termux --skip-android --no-dotfiles --no-toolchain
) >"$TMP/old-proot.log" 2>&1
check "old proot is reported in preflight" grep -q 'older than 5.1.107.104' "$TMP/old-proot.log"
(
  cd "$ROOT"
  PATH="$TMP/current-proot:$TMP/fakebin:$PATH" BRAZO_TEST_MODE=1 ./install.sh \
    --dry-run --no-tui --distro debian --name debian --user testuser \
    --skip-termux --skip-android --no-dotfiles --no-toolchain
) >"$TMP/current-proot.log" 2>&1
check_not "current proot needs no preflight warning" grep -q 'older than 5.1.107.104' "$TMP/current-proot.log"
(
  cd "$ROOT"
  PATH="$TMP/fakebin:$PATH" BRAZO_TEST_MODE=1 ./install.sh --dotfiles-only \
    --dry-run --no-tui --distro debian --name debian --user testuser
) >"$TMP/dotfiles-only.log" 2>&1
check "dotfiles-only runs the post-install step" grep -q 'dotfiles post-install: planned (dry run)' "$TMP/dotfiles-only.log"
check_not "dotfiles-only skips the core phases" grep -q '\[1/7\]' "$TMP/dotfiles-only.log"
check "dotfiles-only skips the wizard" grep -q '^dotfiles only: yes$' "$TMP/dotfiles-only.log"

if ( cd "$ROOT" && ./install.sh --dotfiles-only --no-dotfiles --no-tui \
      --user testuser >/dev/null 2>&1 ); then
  printf 'FAIL --dotfiles-only rejects --no-dotfiles\n' >&2
  fail=$((fail + 1))
else
  printf 'ok   --dotfiles-only rejects --no-dotfiles\n'
  pass=$((pass + 1))
fi

check "dotfiles contract exists" test -f "$ROOT/docs/dotfiles-contract.md"
check "contract documents the clone policy" grep -q 'never deleted' "$ROOT/docs/dotfiles-contract.md"
check "contract documents the module list" grep -q 'terminal-kitty git' "$ROOT/docs/dotfiles-contract.md"
check_not "installer never deletes the dotfiles checkout" grep -q 'rm -rf ~/dotfiles' "$ROOT/lib/phases.sh"
check "wizard docs exist" test -f "$ROOT/docs/tui.md"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
(( fail == 0 ))
