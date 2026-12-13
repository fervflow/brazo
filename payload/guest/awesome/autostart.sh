#!/bin/bash
# slate Awesome autostart. Idempotent: reloading Awesome must not duplicate apps.
set -u

xrdb -merge "$HOME/.Xresources" 2>/dev/null || true
[[ -r $HOME/.config/slate/Xresources ]] && xrdb -merge "$HOME/.config/slate/Xresources" 2>/dev/null || true

BG="#1e1e2e"
[[ -r $HOME/.config/slate/background ]] && BG=$(cat "$HOME/.config/slate/background")
xsetroot -solid "$BG" 2>/dev/null || true

if [[ -r $HOME/.config/slate/wallpaper ]] && command -v feh >/dev/null 2>&1; then
  feh --bg-fill "$(cat "$HOME/.config/slate/wallpaper")" 2>/dev/null || true
fi

if [[ ${SLATE_PICOM:-1} == 1 ]] && command -v picom >/dev/null 2>&1; then
  pgrep -x picom >/dev/null 2>&1 || picom --config "$HOME/.config/picom/picom.conf" -b 2>/dev/null || true
fi
