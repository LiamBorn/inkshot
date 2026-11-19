#!/usr/bin/env python3
"""Build rollback.lua: every script this session changed goes back to its before/ copy, all or none.

The rollback is the hunks reversed (new -> old), latest round first, so the file stays small. It is checked here first:
replaying the reversed hunks on after/ must give exactly before/ (bytes and checksum). In Studio the script refuses to
change anything unless EVERY script's live checksum equals its after-checksum (or already equals its before-checksum),
then writes each one (compile-checked) and reports the checksums.

usage: mkrollback.py <hunkfile> ...   (in application order; several rounds of one script in order)
"""
import os, sys, runpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hunks import tabify, lua_long, checksum  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

rounds = {}  # path -> [ [ (old, new), ... ] per round ]
order = []
for f in sys.argv[1:]:
    spec = runpy.run_path(f)
    path = spec["PATH"]
    if path not in rounds:
        rounds[path] = []
        order.append(path)
    rounds[path].append([(tabify(o), tabify(n)) for o, n in spec["HUNKS"]])

entries = []
for path in order:
    before = open(os.path.join(ROOT, "base_r7", path + ".lua"), "rb").read().decode()
    after = open(os.path.join(ROOT, "after_r7", path + ".lua"), "rb").read().decode()
    # forward check: before + all rounds = after
    text = before
    for hunks in rounds[path]:
        for old, new in hunks:
            assert text.count(old) == 1, (path, "forward", old[:80])
            text = text.replace(old, new, 1)
    assert text == after, (path, "forward result differs from after/")
    # the reverse: latest round first, its hunks backwards, new -> old
    reverse = []
    text = after
    for hunks in reversed(rounds[path]):
        for old, new in reversed(hunks):
            assert text.count(new) == 1, (path, "reverse", new[:80])
            text = text.replace(new, old, 1)
            reverse.append((new, old))
    assert text == before, (path, "reverse result differs from before/")
    b, a = before.encode(), after.encode()
    entries.append((path, checksum(a), len(a), reverse, checksum(b), len(b)))

lines = [
    "-- audit-lobby-ui ROUND 7 rollback (2026-11-14): the round-7 scripts back to their pre-round-7 live copies (base_r7/), all or none. RUN FIRST: rollback_r7 -> rollback_r6 -> the Gamemode Selector rollback_hunks -> rollback.lua.",
    "-- Paste into execute_luau (Edit). Refuses to change anything unless every script is at its after-checksum (or already",
    "-- at its before-checksum). Built by tools/mkrollback.py from the tools/h_*.py hunks (checked: after -> before exactly).",
    "local DRY_RUN = false -- true: check every script and reverse hunk, change nothing",
    "local SES = game:GetService(\"ScriptEditorService\")",
    "local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end",
    "local function resolve(path) local segs = string.split(path, \".\") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, \".\", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end",
    "local R = {}",
]
for path, asum, alen, reverse, bsum, blen in entries:
    hs = ",\n".join("\t\t{ %s, %s }" % (lua_long(n), lua_long(o)) for n, o in reverse)
    lines.append("table.insert(R, { Path = %s, After = %d, AfterLen = %d, Before = %d, BeforeLen = %d, H = {\n%s\n\t} })"
                 % (lua_long(path), asum, alen, bsum, blen, hs))
lines += [
    "-- 1) all or none: every script must be at its after- (or already at its before-) checksum",
    "local plan, problems = {}, {}",
    "for _, r in R do",
    "\tlocal inst = resolve(r.Path)",
    "\tlocal src = if inst ~= nil and inst:IsA(\"LuaSourceContainer\") then inst.Source else nil",
    "\tif src == nil then",
    "\t\ttable.insert(problems, \"MISSING \" .. r.Path)",
    "\telseif sum(src) == r.Before and #src == r.BeforeLen then",
    "\t\t-- already rolled back",
    "\telseif sum(src) ~= r.After or #src ~= r.AfterLen then",
    "\t\ttable.insert(problems, \"CHANGED \" .. r.Path .. \" \" .. sum(src))",
    "\telse",
    "\t\tlocal out = src",
    "\t\tfor i, h in r.H do",
    "\t\t\tlocal a, b = string.find(out, h[1], 1, true)",
    "\t\t\tif a == nil or string.find(out, h[1], b + 1, true) ~= nil then",
    "\t\t\t\ttable.insert(problems, \"HUNK \" .. i .. \" \" .. r.Path)",
    "\t\t\t\tbreak",
    "\t\t\tend",
    "\t\t\tout = string.sub(out, 1, a - 1) .. h[2] .. string.sub(out, b + 1)",
    "\t\tend",
    "\t\tif sum(out) ~= r.Before or #out ~= r.BeforeLen then",
    "\t\t\ttable.insert(problems, \"RESULT \" .. r.Path .. \" \" .. sum(out))",
    "\t\telseif loadstring(out) == nil then",
    "\t\t\ttable.insert(problems, \"COMPILE \" .. r.Path)",
    "\t\telse",
    "\t\t\ttable.insert(plan, { Inst = inst, Source = out, Path = r.Path, Before = r.Before })",
    "\t\tend",
    "\tend",
    "end",
    "if #problems > 0 then",
    "\treturn \"NOTHING CHANGED:\\n\" .. table.concat(problems, \"\\n\")",
    "end",
    "if DRY_RUN then",
    "\treturn \"DRY RUN ok: would roll back \" .. #plan .. \" of \" .. #R .. \" (the rest are already back)\"",
    "end",
    "-- 2) write them",
    "local done = {}",
    "for _, p in plan do",
    "\tSES:UpdateSourceAsync(p.Inst, function() return p.Source end)",
    "\ttable.insert(done, string.format(\"%s %s\", if sum(p.Inst.Source) == p.Before then \"ok\" else \"CHECK\", p.Path))",
    "end",
    "return \"rolled back \" .. #done .. \" of \" .. #R .. \" (the rest were already back):\\n\" .. table.concat(done, \"\\n\")",
]
out = os.path.join(ROOT, "rollback_r7.lua")
open(out, "w").write("\n".join(lines) + "\n")
print(f"{len(entries)} scripts -> {out} ({os.path.getsize(out)} bytes)")
