"""Fix round 1: the MapDiorama.spec multi_edit strings, applied to fix1/before -> after/ (checksum must match live)."""
import sys, pathlib, json
base = pathlib.Path(sys.argv[1])
edits = json.loads(pathlib.Path(sys.argv[2]).read_text())
def cs(b):
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return f"{len(b)} / {h}"
name = "spec__SuperJump__Map__MapDiorama__spec.lua"
src = (base / "fix1/before" / name).read_text(encoding="utf-8")
for e in edits:
    assert src.count(e["old_string"]) == 1
    src = src.replace(e["old_string"], e["new_string"])
data = src.encode("utf-8")
(base / "after" / name).write_bytes(data)
print(name, cs(data))
