#!/bin/bash
CACHE="$HOME/.cache/current_wallpaper"
DEFAULT="$HOME/.local/share/backgrounds/default.png"

img="$DEFAULT"
if [ -f "$CACHE" ]; then
    cand=$(cat "$CACHE")
    [ -f "$cand" ] && img="$cand"
fi

if command -v swaybg >/dev/null 2>&1; then
    exec swaybg -i "$img" -m fill
else
    exec wf-background
fi
