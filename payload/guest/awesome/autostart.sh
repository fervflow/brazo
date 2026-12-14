#!/bin/bash
# brazo Awesome autostart. Idempotent: reloading Awesome must not duplicate apps.
set -u

xrdb -merge "$HOME/.Xresources" 2>/dev/null || true
[[ -r $HOME/.config/brazo/Xresources ]] && xrdb -merge "$HOME/.config/brazo/Xresources" 2>/dev/null || true

BG="#1e1e2e"
[[ -r $HOME/.config/brazo/background ]] && BG=$(cat "$HOME/.config/brazo/background")
xsetroot -solid "$BG" 2>/dev/null || true

if [[ -r $HOME/.config/brazo/wallpaper ]] && command -v feh >/dev/null 2>&1; then
  feh --bg-fill "$(cat "$HOME/.config/brazo/wallpaper")" 2>/dev/null || true
fi

if [[ ${BRAZO_PICOM:-1} == 1 ]] && command -v picom >/dev/null 2>&1; then
  pgrep -x picom >/dev/null 2>&1 || picom --config "$HOME/.config/picom/picom.conf" -b 2>/dev/null || true
fi
