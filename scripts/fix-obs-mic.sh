#!/usr/bin/env bash
set -euo pipefail

# Ensure the onboard analog audio card is in Analog Stereo Duplex mode with Front Microphone unmuted
if ! command -v pw-dump >/dev/null 2>&1 || ! command -v wpctl >/dev/null 2>&1; then
  exit 0
fi

python3 - <<'EOF'
import json, subprocess

dump = json.loads(subprocess.check_output(["pw-dump"], text=True))

card_id = None
duplex_idx = None
for obj in dump:
    if obj.get("type") != "PipeWire:Interface:Device":
        continue
    props = obj.get("info", {}).get("props", {})
    if props.get("media.class") != "Audio/Device":
        continue
    if "analog" not in props.get("device.icon-name", "") and "pci" not in props.get("device.name", ""):
        continue
    profiles = obj.get("info", {}).get("params", {}).get("EnumProfile", [])
    for p in profiles:
        if p.get("name") == "output:analog-stereo+input:analog-stereo":
            card_id = obj["id"]
            duplex_idx = p["index"]
            break
    if card_id is not None:
        break

if card_id is not None and duplex_idx is not None:
    subprocess.run(["wpctl", "set-profile", str(card_id), str(duplex_idx)], check=False)

# Re-dump to locate analog input source node and activate Front Microphone route
dump = json.loads(subprocess.check_output(["pw-dump"], text=True))
src_id = None
for obj in dump:
    if obj.get("type") != "PipeWire:Interface:Node":
        continue
    props = obj.get("info", {}).get("props", {})
    if props.get("media.class") == "Audio/Source" and "alsa_input.pci-" in props.get("node.name", ""):
        src_id = obj["id"]
        break

front_mic_idx = None
if card_id is not None:
    for obj in dump:
        if obj.get("id") == card_id:
            for r in obj.get("info", {}).get("params", {}).get("EnumRoute", []):
                if r.get("direction") == "Input" and r.get("name") == "analog-input-front-mic":
                    front_mic_idx = r["index"]
                    break

if src_id is not None:
    if front_mic_idx is not None:
        subprocess.run(["wpctl", "set-route", str(src_id), str(front_mic_idx)], check=False)
    subprocess.run(["wpctl", "set-mute", str(src_id), "0"], check=False)
    subprocess.run(["wpctl", "set-volume", str(src_id), "1.0"], check=False)
EOF
