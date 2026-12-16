#!/usr/bin/env python3
"""Freon-style live CPU TjMax & hardware sensor monitor for Waybar (1.5s interval)."""
import glob
import json
import os
import sys
import time

INTERVAL = 1.5
DEFAULT_RYZEN_TJMAX = 95.0


def read_text(path):
    try:
        with open(path, "r", encoding="utf-8") as f:
            return f.read().strip()
    except OSError:
        return ""


def read_temp_c(path):
    raw = read_text(path)
    if not raw:
        return None
    try:
        return int(raw) / 1000.0
    except ValueError:
        return None


def scan_sensors():
    cpu_temp = None
    cpu_label = "CPU"
    tjmax = None
    extras = []
    fans = []

    hwmons = sorted(glob.glob("/sys/class/hwmon/hwmon*"))
    # Priority order for primary CPU sensor
    cpu_drivers = ("k10temp", "zenpower", "coretemp", "cpu_thermal", "acpitz")
    cpu_candidates = []

    for hw in hwmons:
        drv = read_text(os.path.join(hw, "name"))
        for inp in sorted(glob.glob(os.path.join(hw, "temp*_input"))):
            val = read_temp_c(inp)
            if val is None or val <= -20 or val > 150:
                continue
            base = inp[:-6]
            lbl = read_text(base + "_label") or os.path.basename(base)
            crit = read_temp_c(base + "_crit") or read_temp_c(base + "_max")
            if crit is not None and crit <= 0:
                crit = None

            if drv in cpu_drivers:
                prio = cpu_drivers.index(drv)
                # Prefer Tdie / Tctl / Package id 0
                sub_prio = 0 if lbl.lower() in ("tdie", "tctl", "package id 0") else 1
                cpu_candidates.append((prio, sub_prio, val, f"{drv} {lbl}", crit))
            elif drv in ("amdgpu", "nouveau", "nvidia", "i915", "xe"):
                extras.append(f"GPU ({drv} {lbl}): {val:.1f}°C")
            elif drv == "nvme" and "composite" in lbl.lower():
                c_str = f" / crit {crit:.0f}°C" if crit else ""
                extras.append(f"NVMe ({lbl}): {val:.1f}°C{c_str}")

        for finp in sorted(glob.glob(os.path.join(hw, "fan*_input"))):
            rpm = read_text(finp)
            if rpm.isdigit() and int(rpm) > 0:
                fbase = finp[:-6]
                flbl = read_text(fbase + "_label") or os.path.basename(fbase)
                fans.append(f"Fan ({flbl}): {rpm} RPM")

    if cpu_candidates:
        cpu_candidates.sort(key=lambda x: (x[0], x[1]))
        _, _, cpu_temp, cpu_label, tjmax = cpu_candidates[0]
        if tjmax is None and cpu_label.startswith(("k10temp", "zenpower")):
            tjmax = DEFAULT_RYZEN_TJMAX

    return cpu_temp, cpu_label, tjmax, extras, fans


def format_output():
    cpu_temp, cpu_label, tjmax, extras, fans = scan_sensors()

    if cpu_temp is None:
        return {
            "text": "<span color='#94a3b8'> N/A</span>",
            "tooltip": "No hardware CPU temperature sensor detected (VM or missing hwmon)",
            "class": "unknown",
        }

    if cpu_temp >= 85:
        color, icon, css_cls = "#fb7185", "", "critical"
    elif cpu_temp >= 70:
        color, icon, css_cls = "#fb923c", "", "hot"
    elif cpu_temp >= 50:
        color, icon, css_cls = "#facc15", "", "warm"
    else:
        color, icon, css_cls = "#4ade80", "", "cool"

    tj_str = f"/{tjmax:.0f}°" if tjmax else ""
    text = f"<span color='{color}'>{icon} {cpu_temp:.0f}°C</span><span color='#94a3b8'>{tj_str}</span>"

    lines = [f"CPU ({cpu_label}): {cpu_temp:.1f}°C"]
    if tjmax:
        headroom = tjmax - cpu_temp
        lines.append(f"TjMax: {tjmax:.0f}°C  (headroom: {headroom:+.1f}°C)")
    lines.extend(extras)
    lines.extend(fans)
    lines.append("Click: open btop")

    return {
        "text": text,
        "tooltip": "\n".join(lines),
        "class": css_cls,
    }


def main():
    while True:
        payload = format_output()
        sys.stdout.write(json.dumps(payload) + "\n")
        sys.stdout.flush()
        time.sleep(INTERVAL)


if __name__ == "__main__":
    main()
