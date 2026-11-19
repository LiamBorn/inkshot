"""Find the multi_edit calls this session sent for StandIn / ShopFinalSpecSource and rebuild what Studio holds.

Usage: python3 -I scan_edits.py <transcript.jsonl> <out_dir>
Checksum = (h*31 + byte) mod 2^32 over the UTF-8 bytes (the Studio-side sum).
"""
import json
import os
import sys


def csum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


def main() -> None:
    path, out_dir = sys.argv[1], sys.argv[2]
    os.makedirs(out_dir, exist_ok=True)
    calls = []
    with open(path, "r", encoding="utf-8") as fh:
        for n, line in enumerate(fh):
            try:
                rec = json.loads(line)
            except json.JSONDecodeError:
                continue
            msg = rec.get("message") or {}
            content = msg.get("content")
            if not isinstance(content, list):
                continue
            for part in content:
                if not isinstance(part, dict) or part.get("type") != "tool_use":
                    continue
                name = part.get("name", "")
                inp = part.get("input") or {}
                if "multi_edit" in name:
                    fp = inp.get("file_path", "")
                    if "StandIn" in fp or "ShopFinalSpec" in fp or "ShopFinal.spec" in fp:
                        calls.append((n, rec.get("timestamp"), fp, inp.get("edits") or [], part.get("id")))
    for n, ts, fp, edits, tid in calls:
        print(f"line {n} {ts} {fp} edits={len(edits)} id={tid}")
        for i, e in enumerate(edits):
            old = e.get("old_string", "")
            new = e.get("new_string", "")
            print(f"   edit {i}: old {len(old.encode())} B -> new {len(new.encode())} B"
                  + (f" new-sum {csum(new.encode())}" if old == "" else ""))
            if old == "":
                safe = fp.split(".")[-1]
                dest = os.path.join(out_dir, f"{safe}_line{n}.lua")
                with open(dest, "wb") as out:
                    out.write(new.encode("utf-8"))
                print(f"      wrote {dest}")
            else:
                print(f"      old: {old[:120]!r}")
                print(f"      new: {new[:120]!r}")


if __name__ == "__main__":
    main()
