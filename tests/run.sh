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
check "awesome autostart block" grep -q 'slate autostart' "$rc"

cp "$rc" "$TMP/rc.after1"
python3 "$ROOT/payload/guest/configure-awesome.py" --file "$rc" >/dev/null
check "awesome patcher is idempotent" cmp -s "$rc" "$TMP/rc.after1"
check "awesome key block appears once" test "$(grep -c 'slate keybindings' "$rc")" = 2

# --- dry-run plan -----------------------------------------------------------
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
