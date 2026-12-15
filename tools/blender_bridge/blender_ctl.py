#!/usr/bin/env python3
"""CLI client for the live NetNavi Legends Blender 5.3 Bridge (127.0.0.1:9876)."""

import argparse
import json
import socket
import sys

HOST = "127.0.0.1"
PORT = 9876


def send_cmd(payload: dict, timeout: float = 120.0) -> dict:
    with socket.create_connection((HOST, PORT), timeout=timeout) as sock:
        sock.settimeout(timeout)
        sock.sendall((json.dumps(payload) + "\n").encode("utf-8"))
        chunks = []
        while True:
            data = sock.recv(65536)
            if not data:
                break
            chunks.append(data)
            if b"\n" in data:
                break
    raw = b"".join(chunks).decode("utf-8", errors="replace").strip()
    return json.loads(raw) if raw else {"ok": False, "error": "Empty response"}


def main():
    parser = argparse.ArgumentParser(description="Control live Blender via NetNavi Bridge")
    sub = parser.add_subparsers(dest="cmd", required=True)

    sub.add_parser("ping")
    sub.add_parser("info")

    p_exec = sub.add_parser("exec")
    p_exec.add_argument("code")

    p_exec_file = sub.add_parser("exec-file")
    p_exec_file.add_argument("path")

    p_shot = sub.add_parser("shot")
    p_shot.add_argument("filepath")
    p_shot.add_argument("--width", type=int, default=960)
    p_shot.add_argument("--height", type=int, default=960)
    p_shot.add_argument("--cam", nargs=3, type=float, default=None)
    p_shot.add_argument("--target", nargs=3, type=float, default=[0.0, 0.0, 0.95])
    p_shot.add_argument("--lens", type=float, default=55.0)
    p_shot.add_argument("--render", action="store_true")

    p_export = sub.add_parser("export-glb")
    p_export.add_argument("--name", default="aero_netnavi")
    p_export.add_argument("--filepath", default=None)
    p_export.add_argument("--selected", action="store_true")

    p_save = sub.add_parser("save")
    p_save.add_argument("filepath", nargs="?", default=None)

    args = parser.parse_args()

    if args.cmd == "ping":
        res = send_cmd({"cmd": "ping"})
    elif args.cmd == "info":
        res = send_cmd({"cmd": "scene_info"})
    elif args.cmd == "exec":
        res = send_cmd({"cmd": "exec_python", "code": args.code})
    elif args.cmd == "exec-file":
        with open(args.path, "r", encoding="utf-8") as f:
            code = f.read()
        res = send_cmd({"cmd": "exec_python", "code": code})
    elif args.cmd == "shot":
        payload = {
            "cmd": "viewport_shot",
            "filepath": args.filepath,
            "width": args.width,
            "height": args.height,
            "target_pos": args.target,
            "lens": args.lens,
            "render": args.render or (args.cam is not None),
        }
        if args.cam is not None:
            payload["camera_pos"] = args.cam
        res = send_cmd(payload)
    elif args.cmd == "export-glb":
        res = send_cmd({
            "cmd": "export_glb",
            "name": args.name,
            "filepath": args.filepath,
            "selected_only": args.selected,
        })
    elif args.cmd == "save":
        res = send_cmd({"cmd": "save_blend", "filepath": args.filepath})
    else:
        res = {"ok": False, "error": f"Unsupported cmd: {args.cmd}"}

    print(json.dumps(res, indent=2))
    sys.exit(0 if res.get("ok") else 1)


if __name__ == "__main__":
    main()
