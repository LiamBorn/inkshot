#!/usr/bin/env python3
"""Run a Python script inside the Blender that is open right now.

It talks to the "MCP for Blender" add-on, which listens on localhost:9876 while Blender is open
(the same add-on the mcp-for-blender server uses).

    python3 send_to_blender.py build_blaster.py [key=value ...]

Each key=value becomes an entry in a dict called ARGS that the script can read. The script also gets __file__, so it
can find files next to it. Whatever the script prints comes back here.
"""
import json
import os
import socket
import sys


def send(code: str, host: str = "localhost", port: int = 9876, timeout: float = 1800.0) -> dict:
    with socket.create_connection((host, port), timeout=timeout) as sock:
        sock.sendall(json.dumps({"type": "execute_code", "params": {"code": code}}).encode("utf-8"))
        buf = b""
        while True:
            chunk = sock.recv(65536)
            if not chunk:
                break
            buf += chunk
            try:
                return json.loads(buf.decode("utf-8"))
            except (json.JSONDecodeError, UnicodeDecodeError):
                continue
    raise ConnectionError("Blender closed the connection without answering")


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    path = os.path.abspath(sys.argv[1])
    args = dict(a.split("=", 1) for a in sys.argv[2:])
    with open(path, encoding="utf-8") as fh:
        body = fh.read()
    code = f"__file__ = {path!r}\nARGS = {args!r}\n" + body
    resp = send(code)
    if resp.get("status") != "success":
        msg = resp.get("message", resp)
        try:
            detail = json.loads(msg)
            print(detail.get("traceback") or detail)
        except (TypeError, ValueError):
            print(msg)
        return 1
    result = resp.get("result", {})
    out = result.get("result") if isinstance(result, dict) else result
    print(out if out is not None else result)
    return 0


if __name__ == "__main__":
    sys.exit(main())
