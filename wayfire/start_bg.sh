#!/usr/bin/env bash
set -euo pipefail

CACHE="$HOME/.cache/current_wallpaper"
DEFAULT="$HOME/.local/share/backgrounds/default.png"

img="$DEFAULT"
if [[ -f "$CACHE" ]]; then
  cand="$(cat "$CACHE")"
  [[ -f "$cand" ]] && img="$cand"
fi

if [[ ! -f "$HOME/.cache/lockscreen.png" && -x "$HOME/.config/wayfire/update_lockscreen.sh" ]]; then
  "$HOME/.config/wayfire/update_lockscreen.sh" "$img" >/dev/null 2>&1 &
fi

if command -v swww-daemon >/dev/null 2>&1 && command -v swww >/dev/null 2>&1; then
  swww-daemon >/dev/null 2>&1 &
  sleep 0.3
  swww img "$img" --transition-type none >/dev/null 2>&1 || true
  wait
elif command -v awww-daemon >/dev/null 2>&1 && command -v awww >/dev/null 2>&1; then
  awww-daemon >/dev/null 2>&1 &
  sleep 0.3
  awww img "$img" --transition-type none >/dev/null 2>&1 || true
  wait
elif command -v swaybg >/dev/null 2>&1; then
  exec swaybg -i "$img" -m fill
fi
