#!/usr/bin/env python3
"""Vivid rainbow CAVA visualizer for Waybar (auto-hides when silent)."""
import json
import os
import subprocess
import sys
import time

BARS = "▁▂▃▄▅▆▇█"
COLORS = [
    "#2ECC71",
    "#E67E22",
    "#E74C3C",
    "#3498DB",
    "#9B59B6",
    "#2ECC71",
    "#E67E22",
    "#E74C3C",
    "#3498DB",
    "#9B59B6",
    "#2ECC71",
    "#E67E22",
]
CONF = os.path.expanduser("~/.config/waybar/cava.conf")
SILENCE_HIDE_SEC = 1.5


def main():
    while True:
        proc = subprocess.Popen(
            ["cava", "-p", CONF],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
            bufsize=1,
        )
        last_sound = 0.0
        was_hidden = False
        try:
            for line in proc.stdout:
                vals = [int(x) for x in line.strip().rstrip(";").split(";") if x.isdigit()]
                if not vals:
                    continue
                now = time.monotonic()
                if any(v > 0 for v in vals):
                    last_sound = now
                    was_hidden = False
                    spans = []
                    for i, v in enumerate(vals[: len(COLORS)]):
                        ch = BARS[min(v, 7)]
                        spans.append(f'<span color="{COLORS[i]}">{ch}</span>')
                    print(
                        json.dumps({"text": "".join(spans), "class": "active"}),
                        flush=True,
                    )
                elif now - last_sound > SILENCE_HIDE_SEC:
                    if not was_hidden:
                        print(json.dumps({"text": "", "class": "idle"}), flush=True)
                        was_hidden = True
        except Exception:
            pass
        finally:
            proc.terminate()
            proc.wait()
        time.sleep(1.0)


if __name__ == "__main__":
    main()
