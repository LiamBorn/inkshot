#!/usr/bin/env python3
"""Offline test of a generated rollback (tools/make_rollback.py output): parses its FINAL and EDITS tables as Lua would
read them and replays them on local copies, the way the Luau does (plain find once, tabs(), checksums).

usage: test_rollback.py <rollback.lua> <plan.tsv>   (run from the audit-gameplay folder)
For every script it starts from the newest local after-copy and must end byte-identical to the oldest local before-copy.
Also replays every edit forward (before-copy + hunks = after-checksum, each old found once), as AgEdit does.
Copies: before/ (pre-audit), after/ (live), after/high/ (the High step of a script edited twice).
"""
import os, re, sys


def checksum(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h


def tabs(block: bytes, raw: bool) -> bytes:
    if raw:
        return block.replace(b"<T>", b"\t")
    out = []
    for line in block.split(b"\n"):
        stripped = line.lstrip(b" ")
        spaces = len(line) - len(stripped)
        out.append(b"\t" * (spaces // 4) + b" " * (spaces % 4) + stripped)
    return b"\n".join(out)


def lua_long_strings(text: bytes) -> list:
    found = re.findall(rb"\[==\[(.*?)\]==\]", text, re.S)
    return [s[1:] if s.startswith(b"\n") else s for s in found]  # Lua drops one newline right after [==[


def replace_once(src: bytes, old: bytes, new: bytes, what: str) -> bytes:
    a = src.find(old)
    if a < 0 or src.find(old, a + len(old)) >= 0:
        sys.exit(f"FAIL {what}: not found exactly once")
    return src[:a] + new + src[a + len(old):]


rollback_path, plan_path = sys.argv[1], sys.argv[2]
lua = open(rollback_path, "rb").read()

# FINAL = { ["path"] = sum, ... }
final_block = re.search(rb"local FINAL: \{ \[string\]: number \} = \{\n(.*?)\n\}\n", lua, re.S).group(1)
final = {m.group(1).decode(): int(m.group(2)) for m in re.finditer(rb'\["([^"]+)"\] = (\d+),', final_block)}

# EDITS: one block per edit, newest first
edits = []
for m in re.finditer(rb'\{ Name = "([^"]+)", Path = "([^"]+)", Raw = (true|false), After = (\d+), Before = (\d+), Hunks = \{\n(.*?)\n\t\} \},', lua, re.S):
    strings = lua_long_strings(m.group(6))
    assert len(strings) % 2 == 0
    edits.append({
        "Name": m.group(1).decode(), "Path": m.group(2).decode(), "Raw": m.group(3) == b"true",
        "After": int(m.group(4)), "Before": int(m.group(5)),
        "Hunks": [(strings[i], strings[i + 1]) for i in range(0, len(strings), 2)],
    })

rows = [l.rstrip("\n").split("\t") for l in open(plan_path) if l.strip() and not l.startswith("#")]
names = [r[0] for r in rows]
assert [e["Name"] for e in edits] == list(reversed(names)), "EDITS is not the plan, newest first"


MODULAR = os.environ.get("MODULAR") == "1"  # the Modular batch: befores in modular/pull/, afters in modular/draft/


def copies(name: str, path: str):
    if MODULAR:
        return f"modular/pull/{path}.lua", f"modular/draft/{name}.lua"
    if os.environ.get("DECISIONS") == "1":
        return f"decisions/pull/{path}.lua", f"decisions/draft/{name}.lua"
    """(before-copy, after-copy) for one edit: before/ = the pre-audit source, after/ = what is live now, after/high/ =
    the High's result of a script edited twice (MatchTripController, MapController: the _r2 edit starts from it)."""
    if name.endswith("_r2"):
        return f"after/high/{path}.lua", f"after/{path}.lua"
    if os.path.exists(f"after/high/{path}.lua"):
        return f"before/{path}.lua", f"after/high/{path}.lua"
    return f"before/{path}.lua", f"after/{path}.lua"


# forward: every edit in push order, as AgEdit applies it
for e in reversed(edits):
    bpath, apath = copies(e["Name"], e["Path"])
    src = open(bpath, "rb").read()
    assert checksum(src) == e["Before"], f"{e['Name']}: {bpath} is {checksum(src)}, not {e['Before']}"
    out = src
    for i, (old, new) in enumerate(e["Hunks"], 1):
        out = replace_once(out, tabs(old, e["Raw"]), tabs(new, e["Raw"]), f"{e['Name']} forward hunk {i}")
    assert checksum(out) == e["After"], f"{e['Name']}: forward gives {checksum(out)}, not {e['After']}"
    assert out == open(apath, "rb").read(), f"{e['Name']}: forward result differs from {apath}"
    assert out.startswith(b"--!strict"), e["Name"]

# backward: the rollback itself
current = {}
for e in edits:
    if e["Path"] not in current:  # newest edit of this script: start from its after-copy
        current[e["Path"]] = open(copies(e["Name"], e["Path"])[1], "rb").read()
for p, want in final.items():
    assert checksum(current[p]) == want, f"FINAL {p}: {checksum(current[p])} != {want}"
for e in edits:
    src = current[e["Path"]]
    assert checksum(src) == e["After"], f"{e['Name']}: not at its after-checksum"
    out = src
    for index in range(len(e["Hunks"]), 0, -1):
        old, new = e["Hunks"][index - 1]
        out = replace_once(out, tabs(new, e["Raw"]), tabs(old, e["Raw"]), f"{e['Name']} rollback hunk {index}")
    assert checksum(out) == e["Before"], f"{e['Name']}: rollback gives {checksum(out)}, not {e['Before']}"
    current[e["Path"]] = out
oldest = {}
for e in reversed(edits):
    oldest.setdefault(e["Path"], copies(e["Name"], e["Path"])[0])
for p, bpath in oldest.items():
    assert current[p] == open(bpath, "rb").read(), f"{p}: rolled back source differs from {bpath}"
print(f"OK {rollback_path}: {len(edits)} edits forward and back, {len(final)} scripts end byte-identical to their befores")
