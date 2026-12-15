#!/bin/bash
choice=$(printf " Lock\n Logout\n Suspend\n Reboot\n Shutdown" | fuzzel --dmenu -p "Power: ")
case "$choice" in
    *Lock*) swaylock || loginctl lock-session ;;
    *Logout*) loginctl terminate-user "$USER" ;;
    *Suspend*) systemctl suspend ;;
    *Reboot*) systemctl reboot ;;
    *Shutdown*) systemctl poweroff ;;
esac
