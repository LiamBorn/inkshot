#!/usr/bin/env python3
"""Per-draft undo batch (in-window rollback of one pushed draft): python3 tools/make_undo.py tools/draft_<name>.py

Reads the draft's JOBS, takes each script's staged copy (staged_<name>/, the text the push produced), reverses the hunks
(new -> old, last hunk first; each `new` must match exactly once in the running text) and checks the result equals the
base copy byte for byte. Writes the scratchpad batch undo_<NAME>.lua: every reverse job dry-runs first (live checksum =
the after-checksum), then all apply. New spec modules are NOT removed (no deletions): the batch overwrites each one with a
skip-only spec instead, so a reverted fix leaves no failing guard spec behind. "⇥" = tab, as everywhere.
"""
import importlib.util, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SCRATCH = "/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/933a5989-e70f-4325-a4b1-a40ffe02880c/scratchpad"
TAB = "⇥"


def checksum(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h


spec = importlib.util.spec_from_file_location("draft", sys.argv[1])
draft = importlib.util.module_from_spec(spec)
spec.loader.exec_module(draft)  # type: ignore
name = draft.NAME
stage = os.path.join(ROOT, "staged_" + name.lower())
lua = [
    "local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()",
    "local out = {}",
    "local jobs = {",
]
for path, base_dir, hunks in draft.JOBS:
    path = str.__str__(path)
    base = open(os.path.join(ROOT, base_dir, path + ".lua"), "rb").read().decode("utf-8")
    final = open(os.path.join(stage, path + ".lua"), "rb").read().decode("utf-8")
    text = final
    rev = []
    for old, new in reversed(list(hunks)):
        o, n = new.replace(TAB, "\t"), old.replace(TAB, "\t")
        a = text.find(o)
        assert a >= 0, (path, "reverse hunk not found")
        assert text.find(o, a + len(o)) < 0, (path, "reverse hunk matches twice: widen it by hand")
        assert not o.startswith("\n") and not n.startswith("\n"), (path, "reverse hunk starts with a newline")
        text = text[:a] + n + text[a + len(o):]
        rev.append((new, old))
    assert text == base, (path, "the reverse does not give the base back")
    a_sum, b_sum = checksum(final.encode()), checksum(base.encode())
    lua.append(f'{{ "{path}", {a_sum}, {b_sum}, {{')
    for o, n in rev:
        assert "]==]" not in o and "]==]" not in n
        lua.append(f"\t{{ [==[{o}]==], [==[{n}]==] }},")
    lua.append("} },")
    print(f"undo {path}: {a_sum} -> {b_sum} ({len(rev)} hunks)")
lua.append("}")
lua += [
    "for _, j in jobs do",
    "\tlocal r = H.splice(j[1], j[2], j[4], false)",
    "\tlocal want = \"-> \" .. tostring(j[3])",
    "\tassert(string.sub(r, -#want) == want, \"unexpected: \" .. r)",
    "end",
    "for _, j in jobs do",
    "\ttable.insert(out, H.splice(j[1], j[2], j[4], true))",
    "end",
]
for parent, mod, _source in getattr(draft, "NEW_MODULES", []):
    if not parent.startswith("ServerStorage.Tests"):
        print(f"undo NEW {parent}.{mod}: a module, left as it is (unused once the hunks are undone)")
        continue
    skip = (
        "--!strict\n-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)\n"
        "local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)\n"
        "return function(t: TestKit.Context)\n"
        f"⇥t.skip(\"{mod}: its fixes were reverted (audit-server undo)\", function() end)\n"
        "end\n"
    )
    lua.append(f'table.insert(out, H.write("{parent}", "{mod}", "ModuleScript", [=====[\n{skip}]=====], true))')
    print(f"undo NEW {parent}.{mod}: overwritten with a skip-only spec")
lua.append('return table.concat(out, "\\n")')
target = os.path.join(SCRATCH, f"undo_{name}.lua")
with open(target, "w", encoding="utf-8") as fh:
    fh.write("\n".join(lua) + "\n")
print(f"{target}: {os.path.getsize(target)} bytes")
