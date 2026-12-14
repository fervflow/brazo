#!/usr/bin/env bash
# Non-device tests for slate. They use a temporary HOME and never touch the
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
  \( -name '*.sh' -o -name 'slate' -o -name 'slate-safe' -o -name 'slate-stop' \
     -o -name 'start-awesome' -o -name 'slate-theme' -o -name 'slate-doctor' \
     -o -name 'slate-settings' -o -name 'slate-packages' \
     -o -name 'autostart.sh' -o -name 'setup-*' -o -name 'dev.sh' \) -print0)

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
check "catppuccin lua generated" test -f "$theme_home/.config/awesome/slate-theme.lua"
check "catppuccin lua contains background" grep -q 'background = "#1e1e2e"' "$theme_home/.config/awesome/slate-theme.lua"
check "catppuccin kitty generated" grep -q '^background #1e1e2e$' "$theme_home/.config/kitty/slate-theme.conf"
check "catppuccin rofi generated" grep -q '#1e1e2e' "$theme_home/.config/rofi/slate.rasi"

python3 "$ROOT/payload/guest/theme-to-awesome.py" \
  --theme-dir "$ROOT/payload/themes" --name daybreak --home "$theme_home" >/dev/null
check "daybreak named-ANSI palette maps" grep -q 'color1' "$theme_home/.config/awesome/slate-theme.lua"
check "daybreak background" grep -q 'background = "#faf1e7"' "$theme_home/.config/awesome/slate-theme.lua"
check "daybreak solid background file" grep -qx '#faf1e7' "$theme_home/.config/slate/background"
check "daybreak wallpaper selected" grep -q '1-sunrise-mountains.png' "$theme_home/.config/slate/wallpaper"

python3 "$ROOT/payload/guest/theme-to-awesome.py" \
  --theme-dir "$ROOT/payload/themes" --name nightfall --home "$theme_home" >/dev/null
check "nightfall background" grep -q 'background = "#1c1a2a"' "$theme_home/.config/awesome/slate-theme.lua"
check "nightfall named-ANSI palette maps" grep -q 'color15 = "#fffdf9"' "$theme_home/.config/awesome/slate-theme.lua"

# --- slate-theme CLI and pinned wallpaper --------------------------------

theme_cli="$TMP/theme-cli"
mkdir -p "$theme_cli"
run_theme_cli() {
  env HOME="$theme_cli" XDG_CONFIG_HOME="$theme_cli/.config" \
    SLATE_THEME_ROOT="$ROOT/payload/themes" \
    SLATE_THEME_GENERATOR="$ROOT/payload/guest/theme-to-awesome.py" \
    SLATE_THEME_NO_RELOAD=1 \
    bash "$ROOT/payload/guest/slate-theme" "$@"
}
run_theme_cli catppuccin >/dev/null
check "slate-theme reports current theme" test "$(run_theme_cli --current)" = catppuccin
check "slate-theme lists six themes" test "$(run_theme_cli --list | wc -l)" = 6

printf 'custom wallpaper\n' > "$theme_cli/custom.png"
mkdir -p "$theme_cli/.config/slate"
printf '%s\n' "$theme_cli/custom.png" > "$theme_cli/.config/slate/wallpaper"
: > "$theme_cli/.config/slate/wallpaper-pin"
run_theme_cli daybreak >/dev/null
check "pinned wallpaper survives a theme switch" grep -qx "$theme_cli/custom.png" "$theme_cli/.config/slate/wallpaper"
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

SLATE_CATALOG="$catalog" bash "$ROOT/payload/guest/slate-packages" --list > "$TMP/packages-list"
check "package list prints system category" grep -q '^system' "$TMP/packages-list"
check "package list marks external entries" grep -q 'external' "$TMP/packages-list"
SLATE_CATALOG="$catalog" bash "$ROOT/payload/guest/slate-packages" --dump editor > "$TMP/editor-rows"
check "package menu rows are tab-separated" bash -c   "awk -F'\t' 'NF != 3 { exit 1 }' '$TMP/editor-rows'"
check "package menu marks external rows" grep -q 'VS Code \[external\]' "$TMP/editor-rows"
check "slate-settings has help" bash "$ROOT/payload/guest/slate-settings" --help >/dev/null

settings_home="$TMP/settings-home"
fakebin="$TMP/fakebin"
mkdir -p "$settings_home" "$fakebin"
cat > "$fakebin/slate-theme" <<'EOF'
#!/bin/bash
if [[ ${1:-} == --current ]]; then
  echo catppuccin
  exit 0
fi
printf '%s\n' "$*" > "$SETTINGS_THEME_LOG"
EOF
chmod +x "$fakebin/slate-theme"
settings_wall="$settings_home/wall.png"
printf 'image\n' > "$settings_wall"
env -u DISPLAY HOME="$settings_home" XDG_CONFIG_HOME="$settings_home/.config" \
  PATH="$fakebin:$PATH" SETTINGS_THEME_LOG="$TMP/theme-called" \
  bash "$ROOT/payload/guest/slate-settings" --theme everforest
check "slate-settings --theme calls slate-theme" grep -qx 'everforest' "$TMP/theme-called"
env -u DISPLAY HOME="$settings_home" XDG_CONFIG_HOME="$settings_home/.config" \
  PATH="$fakebin:$PATH" SETTINGS_THEME_LOG="$TMP/theme-called" \
  bash "$ROOT/payload/guest/slate-settings" --wallpaper "$settings_wall"
check "slate-settings --wallpaper writes the pointer" grep -qx "$settings_wall" "$settings_home/.config/slate/wallpaper"
check "slate-settings --wallpaper pins the choice" test -f "$settings_home/.config/slate/wallpaper-pin"

cat > "$fakebin/fzf" <<'EOF'
#!/bin/bash
if [[ ! -e $FZF_STATE ]]; then
  printf 'Wallpaper\n'
  : > "$FZF_STATE"
else
  head -n1
fi
EOF
chmod +x "$fakebin/fzf"
rm -f "$TMP/fzf-state"
env -u DISPLAY HOME="$settings_home" XDG_CONFIG_HOME="$settings_home/.config"   PATH="$fakebin:$PATH" SETTINGS_THEME_LOG="$TMP/theme-called"   FZF_STATE="$TMP/fzf-state" SLATE_THEME_ROOT="$ROOT/payload/themes"   bash "$ROOT/payload/guest/slate-settings"
check "settings wallpaper menu survives missing user dirs" test ! -e "$settings_home/.config/slate/wallpaper-pin"
check "settings theme menu calls slate-theme" grep -qx 'catppuccin' "$TMP/theme-called"

check_not "Alacritty is not a base Debian package" grep -q 'alacritty' "$ROOT/payload/guest/setup-debian.sh"
check_not "Alacritty is not a base Arch package" grep -q 'alacritty' "$ROOT/payload/guest/setup-arch.sh"
check_not "Neovim is not a base Debian package" grep -q 'neovim' "$ROOT/payload/guest/setup-debian.sh"
check_not "Neovim is not a base Arch package" grep -q 'neovim' "$ROOT/payload/guest/setup-arch.sh"
check "Kitty and Xfce4-terminal are the base terminals" grep -q 'kitty xfce4-terminal' "$ROOT/payload/guest/setup-debian.sh"
check "Debian base includes python3" grep -q 'openssh-client python3' "$ROOT/payload/guest/setup-debian.sh"
check "Arch base includes python" grep -q 'openssh python' "$ROOT/payload/guest/setup-arch.sh"

# --- Awesome patcher -------------------------------------------------------

rc="$TMP/rc.lua"
cat > "$rc" <<'EOF'
local gears = require("gears")
local awful = require("awful")
local beautiful = require("beautiful")
beautiful.init(gears.filesystem.get_themes_dir() .. "theme.lua")
terminal = "xterm"
awful.tag({ "1", "2" }, s, awful.layout.layouts[1])
awful.wibar({ position = "top", screen = s })
awful.titlebar(c) :
root.keys(globalkeys)
EOF

python3 "$ROOT/payload/guest/configure-awesome.py" --file "$rc" >/dev/null
check "awesome theme include" grep -q 'get_configuration_dir() .. "theme.lua"' "$rc"
check "awesome terminal" grep -q '^terminal = "kitty"$' "$rc"
check "awesome dpi helper" grep -q 'local dpi = require' "$rc"
check "awesome wibar height" grep -q 'height = dpi(36)' "$rc"
check "awesome titlebar size" grep -q 'awful.titlebar(c, { size = dpi(36) })' "$rc"
check "awesome key block" grep -q 'slate keybindings' "$rc"
check "awesome file manager binding" grep -q 'awful.spawn("pcmanfm")' "$rc"
check "awesome settings binding" grep -q 'slate-settings' "$rc"
check_not "awesome does not bind a broken sudo package menu" grep -q 'sudo slate-packages' "$rc"
check "awesome autostart block" grep -q 'slate autostart' "$rc"

cp "$rc" "$TMP/rc.after1"
python3 "$ROOT/payload/guest/configure-awesome.py" --file "$rc" >/dev/null
check "awesome patcher is idempotent" cmp -s "$rc" "$TMP/rc.after1"
check "awesome key block appears once" test "$(grep -c 'slate keybindings' "$rc")" = 2

rc_old="$TMP/rc-old.lua"
cat > "$rc_old" <<'EOF'
local gears = require("gears")
local awful = require("awful")
local beautiful = require("beautiful")
beautiful.init(gears.filesystem.get_themes_dir() .. "theme.lua")
terminal = "xterm"
root.keys(globalkeys)
-- >>> slate keybindings >>>
globalkeys = gears.table.join(globalkeys,
    awful.key({ modkey }, "e", function() awful.spawn("code") end,
              { description = "VS Code", group = "launcher" })
)
-- <<< slate keybindings <<<
EOF
python3 "$ROOT/payload/guest/configure-awesome.py" --file "$rc_old" >/dev/null
check_not "awesome old editor binding is replaced" grep -q 'awful.spawn("code")' "$rc_old"
check "awesome old block gains file manager" grep -q 'awful.spawn("pcmanfm")' "$rc_old"

# --- dry-run plan -----------------------------------------------------------
check "help exits successfully" bash -c "cd '$ROOT' && ./install.sh --help >/dev/null"
check "version prints" bash -c "cd '$ROOT' && ./install.sh --version | grep -qx 'slate 0.1.0'"

# The host is not an Android tablet; SLATE_TEST_MODE bypasses the hardware
# checks, and skip flags keep the dry run read-only.
(
  cd "$ROOT"
  SLATE_TEST_MODE=1 ./install.sh \
    --dry-run --distro debian --name debian --user dev \
    --skip-termux --skip-android --no-dotfiles --no-dev
) >"$TMP/dryrun.log" 2>&1
check "dry-run exits successfully" test $? -eq 0
check "dry-run prints a plan" grep -q '\[plan\]' "$TMP/dryrun.log"
check "dev is the default profile" grep -q '^profile:      dev$' "$TMP/dryrun.log"
check "dotfiles default branch is master" grep -q '^dotfiles ref: master$' "$TMP/dryrun.log"
check "dry-run does not write a real config" test ! -e "$HOME/.config/slate/config"

if ( cd "$ROOT" && ./install.sh --dry-run --distro debian --name debian \
      --profile lean --skip-termux --skip-android --no-dotfiles >/dev/null 2>&1 ); then
  printf 'FAIL user is required\n' >&2
  fail=$((fail + 1))
else
  printf 'ok   user is required\n'
  pass=$((pass + 1))
fi

printf '\n%d passed, %d failed\n' "$pass" "$fail"
(( fail == 0 ))
