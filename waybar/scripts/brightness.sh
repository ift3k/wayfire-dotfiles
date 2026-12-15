#!/bin/bash
CACHE="/tmp/waybar_brightness"
LOCK="/tmp/waybar_brightness.lock"

read_hw() {
    val=$(ddcutil getvcp 10 --terse 2>/dev/null | awk '{print $4}')
    if [[ "$val" =~ ^[0-9]+$ ]]; then
        echo "$val" > "$CACHE"
        echo "$val"
    else
        cat "$CACHE" 2>/dev/null || echo "50"
    fi
}

get_val() {
    if [ -f "$CACHE" ]; then
        cat "$CACHE"
    else
        read_hw
    fi
}

case "$1" in
    get)
        v=$(get_val)
        echo "{\"text\": \" ${v}%\", \"tooltip\": \"Brightness: ${v}% (Click: menu, Scroll: +/-5%)\"}"
        ;;
    up)
        v=$(get_val)
        nv=$((v + 5))
        [ "$nv" -gt 100 ] && nv=100
        echo "$nv" > "$CACHE"
        pkill -RTMIN+9 waybar
        (flock -n 9 && ddcutil setvcp 10 "$nv" >/dev/null 2>&1) 9>"$LOCK" &
        ;;
    down)
        v=$(get_val)
        nv=$((v - 5))
        [ "$nv" -lt 0 ] && nv=0
        echo "$nv" > "$CACHE"
        pkill -RTMIN+9 waybar
        (flock -n 9 && ddcutil setvcp 10 "$nv" >/dev/null 2>&1) 9>"$LOCK" &
        ;;
    menu)
        choice=$(printf "100%%\n80%%\n60%%\n40%%\n20%%\n10%%\n5%%\n1%%" | fuzzel --dmenu -p "Brightness: ")
        if [ -n "$choice" ]; then
            nv="${choice%\%}"
            echo "$nv" > "$CACHE"
            pkill -RTMIN+9 waybar
            (flock -n 9 && ddcutil setvcp 10 "$nv" >/dev/null 2>&1) 9>"$LOCK" &
        fi
        ;;
esac
