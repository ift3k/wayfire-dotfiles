#!/usr/bin/env python3
"""Event-driven Wayfire IPC workspace slot (1..6) for Waybar."""
import glob
import json
import os
import socket
import struct
import sys
import time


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


def send_msg(s, payload):
    raw = json.dumps(payload).encode("utf-8")
    s.sendall(struct.pack("<I", len(raw)) + raw)


def recv_msg(s):
    hdr = b""
    while len(hdr) < 4:
        c = s.recv(4 - len(hdr))
        if not c:
            raise ConnectionError("EOF")
        hdr += c
    size = struct.unpack("<I", hdr)[0]
    buf = b""
    while len(buf) < size:
        c = s.recv(size - len(buf))
        if not c:
            raise ConnectionError("EOF")
        buf += c
    return json.loads(buf.decode("utf-8"))


def ipc_call(sock_path, method, data=None):
    payload = {"method": method}
    if data is not None:
        payload["data"] = data
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
        s.settimeout(1.0)
        s.connect(sock_path)
        send_msg(s, payload)
        return recv_msg(s)


def emit(sock_path, target, last):
    outputs = ipc_call(sock_path, "window-rules/list-outputs")
    active = 1
    if isinstance(outputs, list) and outputs:
        ws = outputs[0].get("workspace", {})
        active = ws.get("y", 0) * ws.get("grid_width", 6) + ws.get("x", 0) + 1
    is_active = active == target
    out = {
        "text": str(target) if is_active else "●",
        "class": "active" if is_active else "inactive",
        "tooltip": f"Switch to Workspace {target}",
    }
    line = json.dumps(out)
    if line != last:
        print(line, flush=True)
    return line


def main():
    target = int(sys.argv[1]) if len(sys.argv) > 1 else 1
    last = None
    while True:
        sock_path = find_socket()
        if not sock_path:
            time.sleep(0.5)
            continue
        try:
            last = emit(sock_path, target, last)
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
                s.connect(sock_path)
                send_msg(s, {"method": "window-rules/events/watch"})
                recv_msg(s)
                while True:
                    ev = recv_msg(s)
                    if ev.get("event") in ("wset-workspace-changed", "output-geometry-changed"):
                        last = emit(sock_path, target, last)
        except Exception:
            time.sleep(0.5)


if __name__ == "__main__":
    main()
