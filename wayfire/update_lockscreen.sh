#!/usr/bin/env bash
set -euo pipefail

SRC="${1:-$HOME/.local/share/backgrounds/default.png}"
OUT="$HOME/.cache/lockscreen.png"
[[ -f "$SRC" ]] || exit 0
mkdir -p "$(dirname "$OUT")"

if command -v ffmpeg >/dev/null 2>&1; then
  TMP="$(mktemp "${OUT}.XXXXXX.png")"
  if ffmpeg -y -hide_banner -loglevel error -i "$SRC" -vf "gblur=sigma=18,eq=brightness=-0.08:saturation=1.1" "$TMP"; then
    mv -f "$TMP" "$OUT"
  else
    rm -f "$TMP"
    cp -f "$SRC" "$OUT"
  fi
else
  cp -f "$SRC" "$OUT"
fi
