#!/usr/bin/env python3
"""1-second live upload/download speedmeter for Waybar."""
import json
import time


def read_bytes():
    rx_total = 0
    tx_total = 0
    with open("/proc/net/dev", "r", encoding="utf-8") as f:
        for line in f.readlines()[2:]:
            if ":" not in line:
                continue
            iface, rest = line.split(":", 1)
            iface = iface.strip()
            if iface == "lo" or iface.startswith(("veth", "docker", "br-", "virbr")):
                continue
            cols = rest.split()
            if len(cols) >= 9:
                rx_total += int(cols[0])
                tx_total += int(cols[8])
    return rx_total, tx_total


def fmt(bps):
    if bps >= 1024 * 1024:
        return f"{bps / (1024 * 1024):.1f}M"
    if bps >= 1024:
        return f"{bps / 1024:.0f}K"
    return f"{bps:.0f}B"


def main():
    prev_rx, prev_tx = read_bytes()
    prev_t = time.monotonic()
    while True:
        time.sleep(1.0)
        now_rx, now_tx = read_bytes()
        now_t = time.monotonic()
        dt = max(now_t - prev_t, 0.1)
        down = max(0.0, (now_rx - prev_rx) / dt)
        up = max(0.0, (now_tx - prev_tx) / dt)
        prev_rx, prev_tx, prev_t = now_rx, now_tx, now_t
        text = (
            f'<span color="#22d3ee"> {fmt(down)}/s</span>  '
            f'<span color="#4ade80"> {fmt(up)}/s</span>'
        )
        tooltip = f"Download: {fmt(down)}/s\nUpload: {fmt(up)}/s"
        print(json.dumps({"text": text, "tooltip": tooltip}), flush=True)


if __name__ == "__main__":
    main()
