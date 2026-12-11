#!/bin/bash
CACHE="$HOME/.cache/current_wallpaper"
DIRS=("$HOME/.local/share/backgrounds" "$HOME/Pictures/Wallpaper")

mapfile -t files < <(find "${DIRS[@]}" -maxdepth 2 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) 2>/dev/null | sort)
[ "${#files[@]}" -eq 0 ] && exit 1

menu=""
for f in "${files[@]}"; do
    name=$(basename "$f")
    menu+="${name}\0icon\x1f${f}\n"
done

selected=$(printf "%b" "$menu" | rofi -dmenu -i -show-icons -p "Wallpaper")
[ -z "$selected" ] && exit 0

chosen=""
for f in "${files[@]}"; do
    if [ "$(basename "$f")" = "$selected" ]; then
        chosen="$f"
        break
    fi
done
[ -z "$chosen" ] && exit 1

mkdir -p "$(dirname "$CACHE")"
echo "$chosen" > "$CACHE"

pkill -x swaybg 2>/dev/null || true
setsid -f swaybg -i "$chosen" -m fill </dev/null >/dev/null 2>&1

if command -v wallust >/dev/null 2>&1; then
    wallust run "$chosen" >/dev/null 2>&1
    pkill -SIGUSR2 waybar 2>/dev/null || true
fi
