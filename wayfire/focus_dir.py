#!/usr/bin/env python3
"""Switch focus to the nearest tiled/mapped window in a direction via Wayfire IPC."""
import glob
import json
import os
import socket
import struct
import sys


def find_socket():
    env_sock = os.environ.get("WAYFIRE_SOCKET")
    if env_sock and os.path.exists(env_sock):
        return env_sock
    runtime_dir = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
    for pattern in (
        os.path.join(runtime_dir, "wayfire-wayland-*.socket"),
        "/tmp/wayfire-wayland-*.socket",
    ):
        candidates = sorted(glob.glob(pattern))
        if candidates:
            return candidates[0]
    return None


def ipc_call(sock_path, method, data=None):
    payload = {"method": method}
    if data is not None:
        payload["data"] = data
    raw = json.dumps(payload).encode("utf-8")
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
        s.settimeout(2.0)
        s.connect(sock_path)
        s.sendall(struct.pack("<I", len(raw)) + raw)
        hdr = b""
        while len(hdr) < 4:
            chunk = s.recv(4 - len(hdr))
            if not chunk:
                raise ConnectionError("EOF")
            hdr += chunk
        size = struct.unpack("<I", hdr)[0]
        buf = b""
        while len(buf) < size:
            chunk = s.recv(size - len(buf))
            if not chunk:
                raise ConnectionError("EOF")
            buf += chunk
        return json.loads(buf.decode("utf-8"))


def on_current_workspace(view, out_geom):
    g = view.get("geometry", {})
    cx = g.get("x", 0) + g.get("width", 0) / 2.0
    cy = g.get("y", 0) + g.get("height", 0) / 2.0
    ox, oy = out_geom.get("x", 0), out_geom.get("y", 0)
    ow, oh = out_geom.get("width", 0), out_geom.get("height", 0)
    return ox <= cx < ox + ow and oy <= cy < oy + oh


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in ("left", "right", "up", "down"):
        sys.exit(1)
    direction = sys.argv[1]

    sock_path = find_socket()
    if not sock_path:
        sys.exit(1)

    outputs = ipc_call(sock_path, "window-rules/list-outputs")
    views = ipc_call(sock_path, "window-rules/list-views")
    if not isinstance(outputs, list) or not isinstance(views, list):
        sys.exit(0)

    out_by_id = {o["id"]: o for o in outputs}
    toplevels = [
        v for v in views
        if v.get("mapped")
        and v.get("role") == "toplevel"
        and v.get("type") == "toplevel"
        and not v.get("minimized")
        and v.get("output-id") in out_by_id
        and on_current_workspace(v, out_by_id[v["output-id"]]["geometry"])
    ]
    if len(toplevels) < 2:
        sys.exit(0)

    focused = next((v for v in toplevels if v.get("activated")), None)
    if focused is None:
        focused = max(toplevels, key=lambda v: v.get("last-focus-timestamp", 0))

    fg = focused["geometry"]
    fx = fg["x"] + fg["width"] / 2.0
    fy = fg["y"] + fg["height"] / 2.0

    best_id = None
    best_score = float("inf")
    for v in toplevels:
        if v["id"] == focused["id"]:
            continue
        g = v["geometry"]
        cx = g["x"] + g["width"] / 2.0
        cy = g["y"] + g["height"] / 2.0
        dx = cx - fx
        dy = cy - fy

        if direction == "left" and dx < -5:
            score = abs(dx) + 2.0 * abs(dy)
        elif direction == "right" and dx > 5:
            score = abs(dx) + 2.0 * abs(dy)
        elif direction == "up" and dy < -5:
            score = abs(dy) + 2.0 * abs(dx)
        elif direction == "down" and dy > 5:
            score = abs(dy) + 2.0 * abs(dx)
        else:
            continue

        if score < best_score:
            best_score = score
            best_id = v["id"]

    if best_id is None:
        # Wrap around to the opposite edge on the current workspace
        if direction == "left":
            best_id = max(toplevels, key=lambda v: v["geometry"]["x"] + v["geometry"]["width"] / 2.0)["id"]
        elif direction == "right":
            best_id = min(toplevels, key=lambda v: v["geometry"]["x"] + v["geometry"]["width"] / 2.0)["id"]
        elif direction == "up":
            best_id = max(toplevels, key=lambda v: v["geometry"]["y"] + v["geometry"]["height"] / 2.0)["id"]
        elif direction == "down":
            best_id = min(toplevels, key=lambda v: v["geometry"]["y"] + v["geometry"]["height"] / 2.0)["id"]

    if best_id is not None and best_id != focused["id"]:
        ipc_call(sock_path, "window-rules/focus-view", {"id": best_id})


if __name__ == "__main__":
    main()
