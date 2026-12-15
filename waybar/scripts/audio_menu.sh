#!/bin/bash
ANALOG_SINK="alsa_output.pci-0000_30_00.6.analog-stereo"

options=$(printf "  Speaker (Line Out)\n  Headphones\n  Volume Mixer (pavucontrol)")

# Append any extra sinks (HDMI, Bluetooth, USB)
while IFS=$'\t' read -r _ name _; do
    [ "$name" = "$ANALOG_SINK" ] && continue
    options="${options}\n  ${name}"
done < <(pactl list short sinks)

selected=$(printf "%b" "$options" | fuzzel --dmenu -p "Audio Output: ")
[ -z "$selected" ] && exit 0

case "$selected" in
    *"Speaker (Line Out)"*)
        pactl set-default-sink "$ANALOG_SINK"
        pactl set-sink-port "$ANALOG_SINK" analog-output-lineout
        ;;
    *"Headphones"*)
        pactl set-default-sink "$ANALOG_SINK"
        pactl set-sink-port "$ANALOG_SINK" analog-output-headphones
        ;;
    *"Volume Mixer"*)
        pavucontrol &
        ;;
    *)
        sink="${selected#*  }"
        pactl set-default-sink "$sink"
        ;;
esac
