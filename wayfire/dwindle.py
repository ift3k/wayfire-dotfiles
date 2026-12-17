#!/usr/bin/env python3
"""Dynamic Hyprland-style Dwindle BSP auto-tiler for Wayfire via ipc-rules."""
import glob
import json
import os
import signal
import socket
import struct
import sys
import threading
import time

INNER_GAP = 6
OUTER_GAP = 6

WATCH_EVENTS = {
    "view-mapped",
    "view-unmapped",
    "view-minimized",
    "view-fullscreen",
    "wset-workspace-changed",
    "view-workspace-changed",
    "output-geometry-changed",
}

FORCE_RETILE = threading.Event()
LAST_TILED_IDS: dict[tuple[int, int, int], tuple[int, ...]] = {}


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


def send_msg(sock, payload):
    raw = json.dumps(payload).encode("utf-8")
    sock.sendall(struct.pack("<I", len(raw)) + raw)


def recv_msg(sock):
    hdr = b""
    while len(hdr) < 4:
        chunk = sock.recv(4 - len(hdr))
        if not chunk:
            raise ConnectionError("EOF")
        hdr += chunk
    size = struct.unpack("<I", hdr)[0]
    buf = b""
    while len(buf) < size:
        chunk = sock.recv(size - len(buf))
        if not chunk:
            raise ConnectionError("EOF")
        buf += chunk
    return json.loads(buf.decode("utf-8"))


def ipc_call(sock_path, method, data=None):
    payload = {"method": method}
    if data is not None:
        payload["data"] = data
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
        s.settimeout(2.0)
        s.connect(sock_path)
        send_msg(s, payload)
        return recv_msg(s)


def dwindle_rects(views, x, y, w, h, inner_gap):
    """Compute dynamic W/H ratio BSP rectangles (no permanent splits)."""
    n = len(views)
    if n == 0:
        return []
    rects = []
    cx, cy, cw, ch = x, y, w, h
    for i in range(n - 1):
        if cw >= ch:
            # Side-by-side split
            half = (cw - inner_gap) // 2
            rects.append((views[i], cx, cy, half, ch))
            cx = cx + half + inner_gap
            cw = cw - half - inner_gap
        else:
            # Top-and-bottom split
            half = (ch - inner_gap) // 2
            rects.append((views[i], cx, cy, cw, half))
            cy = cy + half + inner_gap
            ch = ch - half - inner_gap
    rects.append((views[n - 1], cx, cy, cw, ch))
    return rects


def on_current_workspace(view, out_geom):
    g = view.get("geometry", {})
    cx = g.get("x", 0) + g.get("width", 0) / 2.0
    cy = g.get("y", 0) + g.get("height", 0) / 2.0
    ox, oy = out_geom.get("x", 0), out_geom.get("y", 0)
    ow, oh = out_geom.get("width", 0), out_geom.get("height", 0)
    return ox <= cx < ox + ow and oy <= cy < oy + oh


def retile(sock_path, force=False):
    """Tile each output's active workspace only when its window set changes or forced."""
    outputs = ipc_call(sock_path, "window-rules/list-outputs")
    views = ipc_call(sock_path, "window-rules/list-views")
    if not isinstance(outputs, list) or not isinstance(views, list):
        return

    for out in outputs:
        oid = out["id"]
        og = out["geometry"]
        wa = out.get("workarea", og)
        ws = out.get("workspace", {})
        ws_key = (oid, ws.get("x", 0), ws.get("y", 0))
        ws_views = [
            v for v in views
            if v.get("output-id") == oid
            and v.get("mapped")
            and v.get("role") == "toplevel"
            and v.get("type") == "toplevel"
            and v.get("parent", -1) == -1
            and not v.get("minimized")
            and not v.get("fullscreen")
            and on_current_workspace(v, og)
        ]
        # Stable order by view id (creation order)
        ws_views.sort(key=lambda v: v["id"])
        ws_ids = tuple(v["id"] for v in ws_views)

        if not force and LAST_TILED_IDS.get(ws_key) == ws_ids:
            continue
        LAST_TILED_IDS[ws_key] = ws_ids

        if not ws_views:
            continue

        ax = wa["x"] + OUTER_GAP
        ay = wa["y"] + OUTER_GAP
        aw = wa["width"] - 2 * OUTER_GAP
        ah = wa["height"] - 2 * OUTER_GAP

        for v, tx, ty, tw, th in dwindle_rects(ws_views, ax, ay, aw, ah, INNER_GAP):
            cur = v.get("geometry", {})
            if (
                cur.get("x") != tx
                or cur.get("y") != ty
                or cur.get("width") != tw
                or cur.get("height") != th
            ):
                ipc_call(
                    sock_path,
                    "window-rules/configure-view",
                    {
                        "id": v["id"],
                        "geometry": {"x": tx, "y": ty, "width": tw, "height": th},
                    },
                )


def focus_follows_mouse_loop():
    """Focus the topmost toplevel view under the cursor when hovered view changes."""
    last_hovered = None
    while True:
        sock_path = find_socket()
        if not sock_path:
            time.sleep(0.5)
            continue
        try:
            pos_res = ipc_call(sock_path, "window-rules/get_cursor_position")
            pos = pos_res.get("pos") if isinstance(pos_res, dict) else None
            if not pos:
                time.sleep(0.08)
                continue
            cx, cy = pos["x"], pos["y"]
            views = ipc_call(sock_path, "window-rules/list-views")
            if not isinstance(views, list):
                time.sleep(0.08)
                continue
            # Pick topmost (highest last-focus-timestamp) mapped toplevel under cursor
            hits = []
            for v in views:
                if (
                    v.get("mapped")
                    and v.get("role") == "toplevel"
                    and v.get("type") == "toplevel"
                    and not v.get("minimized")
                ):
                    g = v.get("geometry", {})
                    x, y, w, h = g.get("x", 0), g.get("y", 0), g.get("width", 0), g.get("height", 0)
                    if x <= cx < x + w and y <= cy < y + h:
                        hits.append(v)
            if hits:
                hits.sort(key=lambda v: v.get("last-focus-timestamp", 0), reverse=True)
                top_id = hits[0]["id"]
                if top_id != last_hovered:
                    last_hovered = top_id
                    ipc_call(sock_path, "window-rules/focus-view", {"id": top_id})
            else:
                last_hovered = None
        except Exception:
            pass
        time.sleep(0.08)


def _on_sigusr1(_signum, _frame):
    FORCE_RETILE.set()


def force_retile_loop():
    """Listen for SIGUSR1 triggers to re-apply Dwindle tiling on demand."""
    while True:
        FORCE_RETILE.wait()
        FORCE_RETILE.clear()
        sock_path = find_socket()
        if sock_path:
            try:
                retile(sock_path, force=True)
            except Exception:
                pass


def main():
    signal.signal(signal.SIGUSR1, _on_sigusr1)
    threading.Thread(target=focus_follows_mouse_loop, daemon=True).start()
    threading.Thread(target=force_retile_loop, daemon=True).start()
    while True:
        sock_path = find_socket()
        if not sock_path:
            time.sleep(0.5)
            continue
        try:
            retile(sock_path)
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
                s.connect(sock_path)
                send_msg(s, {"method": "window-rules/events/watch"})
                recv_msg(s)  # initial ack
                while True:
                    ev = recv_msg(s)
                    ev_name = ev.get("event")
                    if ev_name == "output-geometry-changed":
                        LAST_TILED_IDS.clear()
                        retile(sock_path, force=True)
                    elif ev_name in WATCH_EVENTS:
                        retile(sock_path)
        except Exception:
            time.sleep(0.5)


if __name__ == "__main__":
    main()
