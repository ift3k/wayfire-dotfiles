#!/usr/bin/env python3
"""Switch Wayfire workspace 1..6 via IPC."""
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
        s.settimeout(1.0)
        s.connect(sock_path)
        s.sendall(struct.pack("<I", len(raw)) + raw)
        hdr = s.recv(4)
        if len(hdr) < 4:
            return None
        size = struct.unpack("<I", hdr)[0]
        buf = b""
        while len(buf) < size:
            chunk = s.recv(size - len(buf))
            if not chunk:
                break
            buf += chunk
        return json.loads(buf.decode("utf-8"))


def main():
    if len(sys.argv) < 2:
        return
    idx = int(sys.argv[1]) - 1
    sock = find_socket()
    if not sock:
        return
    outputs = ipc_call(sock, "window-rules/list-outputs")
    if not isinstance(outputs, list) or not outputs:
        return
    out = outputs[0]
    cols = out.get("workspace", {}).get("grid_width", 6)
    x = idx % cols
    y = idx // cols
    ipc_call(sock, "vswitch/set-workspace", {"x": x, "y": y, "output-id": out["id"]})


if __name__ == "__main__":
    main()
