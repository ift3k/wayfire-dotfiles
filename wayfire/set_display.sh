#!/usr/bin/env bash
# Enforce 1920x1080 default resolution on primary Wayland output (and restore saved Hz if set)
set -euo pipefail

command -v wlr-randr >/dev/null 2>&1 || exit 0
sleep 0.5

OUT="$(wlr-randr 2>/dev/null | awk '/^[^[:space:]]/ {print $1; exit}')"
[[ -z "$OUT" ]] && exit 0

CACHE="$HOME/.cache/wayfire_refresh_rate"
HZ=""
[[ -f "$CACHE" ]] && HZ="$(tr -dc '0-9.' < "$CACHE" || true)"

if [[ -n "$HZ" ]]; then
  wlr-randr --output "$OUT" --mode "1920x1080@${HZ}Hz" 2>/dev/null \
    || wlr-randr --output "$OUT" --custom-mode "1920x1080@${HZ}Hz" 2>/dev/null \
    || wlr-randr --output "$OUT" --mode 1920x1080 2>/dev/null \
    || true
else
  wlr-randr --output "$OUT" --mode 1920x1080 2>/dev/null \
    || wlr-randr --output "$OUT" --custom-mode 1920x1080@60Hz 2>/dev/null \
    || true
fi
