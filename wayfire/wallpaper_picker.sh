#!/usr/bin/env bash
set -euo pipefail

CACHE="$HOME/.cache/current_wallpaper"
THUMB_DIR="$HOME/.cache/wallpaper-thumbs"
THEME="$HOME/.config/rofi/themes/wallpaper-picker.rasi"
DIRS=("$HOME/.local/share/backgrounds" "$HOME/Pictures/Wallpaper")

mkdir -p "$THUMB_DIR" "$(dirname "$CACHE")"

mapfile -t files < <(
  find "${DIRS[@]}" -maxdepth 2 -type f \
    \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) \
    2>/dev/null | sort
)
[ "${#files[@]}" -eq 0 ] && exit 1

make_thumb() {
  local src="$1"
  local hash thumb
  hash="$(printf '%s' "$src" | sha1sum | awk '{print $1}')"
  thumb="${THUMB_DIR}/${hash}.jpg"
  if [[ ! -f "$thumb" || "$src" -nt "$thumb" ]]; then
    if command -v ffmpeg >/dev/null 2>&1; then
      ffmpeg -y -hide_banner -loglevel error -i "$src" \
        -vf "scale=480:270:force_original_aspect_ratio=increase,crop=480:270" \
        -q:v 3 "$thumb" </dev/null 2>/dev/null || cp -f "$src" "$thumb"
    else
      echo "$src"
      return
    fi
  fi
  echo "$thumb"
}

if [[ "${1:-}" == "--warm-cache" ]]; then
  for f in "${files[@]}"; do
    make_thumb "$f" >/dev/null
  done
  exit 0
fi

menu=""
for f in "${files[@]}"; do
  name="$(basename "$f")"
  label="${name%.*}"
  thumb="$(make_thumb "$f")"
  menu+="${label}\0icon\x1f${thumb}\n"
done

selected="$(printf "%b" "$menu" | rofi -dmenu -i -show-icons -p "Wallpaper" -theme "$THEME" || true)"
[ -z "$selected" ] && exit 0

chosen=""
for f in "${files[@]}"; do
  name="$(basename "$f")"
  if [[ "${name%.*}" == "$selected" || "$name" == "$selected" ]]; then
    chosen="$f"
    break
  fi
done
[ -z "$chosen" ] && exit 1

echo "$chosen" > "$CACHE"

if command -v swww >/dev/null 2>&1 && command -v swww-daemon >/dev/null 2>&1; then
  if ! pgrep -x swww-daemon >/dev/null 2>&1; then
    pkill -x swaybg 2>/dev/null || true
    pkill -x wf-background 2>/dev/null || true
    setsid -f swww-daemon </dev/null >/dev/null 2>&1
    sleep 0.4
  fi
  swww img "$chosen" \
    --transition-type grow \
    --transition-pos center \
    --transition-duration 1.5 \
    --transition-fps 60 \
    --transition-bezier 0.25,0.1,0.25,1.0
elif command -v awww >/dev/null 2>&1 && command -v awww-daemon >/dev/null 2>&1; then
  if ! pgrep -x awww-daemon >/dev/null 2>&1; then
    pkill -x swaybg 2>/dev/null || true
    pkill -x wf-background 2>/dev/null || true
    setsid -f awww-daemon </dev/null >/dev/null 2>&1
    sleep 0.4
  fi
  awww img "$chosen" \
    --transition-type grow \
    --transition-pos center \
    --transition-duration 1.5 \
    --transition-fps 60 \
    --transition-bezier 0.25,0.1,0.25,1.0
else
  pkill -x wf-background 2>/dev/null || true
  pkill -x swaybg 2>/dev/null || true
  setsid -f swaybg -i "$chosen" -m fill </dev/null >/dev/null 2>&1
fi

if [[ -x "$HOME/.config/wayfire/update_lockscreen.sh" ]]; then
  setsid -f "$HOME/.config/wayfire/update_lockscreen.sh" "$chosen" </dev/null >/dev/null 2>&1
fi

if command -v wallust >/dev/null 2>&1; then
  wallust run "$chosen" >/dev/null 2>&1 || true
  pkill -SIGUSR2 waybar 2>/dev/null || true
fi
