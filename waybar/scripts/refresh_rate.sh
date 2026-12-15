#!/usr/bin/env bash
# Waybar display resolution (1920x1080) & refresh rate picker (100/80/60/50 Hz)
set -euo pipefail

CACHE="$HOME/.cache/wayfire_refresh_rate"

get_output() {
  wlr-randr 2>/dev/null | awk '/^[^[:space:]]/ {print $1; exit}'
}

get_current_mode() {
  wlr-randr 2>/dev/null | awk '/current/ {printf "%s@%.0fHz", $1, $3; exit}'
}

case "${1:-get}" in
  get)
    mode="$(get_current_mode || true)"
    if [[ -n "$mode" ]]; then
      hz="${mode#*@}"
      printf '{"text": " %s", "tooltip": "Display: %s (Click: switch 100/80/60/50 Hz)"}\n' "$hz" "$mode"
    else
      printf '{"text": " 60Hz", "tooltip": "Click to set 1920x1080 @ 100/80/60/50 Hz"}\n'
    fi
    ;;
  menu)
    OUT="$(get_output || true)"
    [[ -z "$OUT" ]] && exit 0
    choice="$(printf "1920x1080 @ 100Hz\n1920x1080 @ 80Hz\n1920x1080 @ 60Hz\n1920x1080 @ 50Hz" | fuzzel --dmenu -p "Refresh Rate: " || true)"
    [[ -z "$choice" ]] && exit 0
    hz="$(printf '%s' "$choice" | awk -F'@' '{print $2}' | tr -dc '0-9')"
    [[ -z "$hz" ]] && exit 0

    if wlr-randr --output "$OUT" --mode "1920x1080@${hz}Hz" 2>/dev/null \
      || wlr-randr --output "$OUT" --custom-mode "1920x1080@${hz}Hz" 2>/dev/null; then
      mkdir -p "$(dirname "$CACHE")"
      echo "$hz" > "$CACHE"
      pkill -RTMIN+10 waybar 2>/dev/null || true
    fi
    ;;
esac
