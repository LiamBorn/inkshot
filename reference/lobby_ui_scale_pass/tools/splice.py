#!/usr/bin/env python3
"""Lobby UI scale pass (2026-11-20): checksum-gated exact-string splices.

    python3 splice.py <edits.py> [--out push.lua]

<edits.py> defines EDITS = [ { "name", "path" (Studio dot path), "before" (local file = the live source),
"edits": [(old, new), ...] }, ... ] (old must occur exactly once in the source at that point). For each script it
writes code/<name>.after.lua, checks before/after bytes + (h*31+byte) mod 2^32 sums, and emits one Lua chunk that
(1) asserts the LIVE source's bytes + sum = before, (2) applies every edit (each anchor exactly once), (3) asserts the
result's bytes + sum = after, (4) compiles it, (5) unless DRY, writes it with ScriptEditorService:UpdateSourceAsync and
reads it back. Rollback = the same tool with the pairs swapped (emitted as <out>.rollback.lua).
"""
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def csum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


def lua_str(s: str) -> str:
    out = ['"']
    for ch in s.encode("utf-8"):
        c = chr(ch)
        if c == "\\":
            out.append("\\\\")
        elif c == '"':
            out.append('\\"')
        elif c == "\n":
            out.append("\\n")
        elif c == "\t":
            out.append("\\t")
        elif c == "\r":
            out.append("\\r")
        elif 32 <= ch < 127:
            out.append(c)
        else:
            out.append("\\%03d" % ch)
    out.append('"')
    return "".join(out)


def apply(src: str, edits):
    for old, new in edits:
        i = src.find(old)
        assert i >= 0, "anchor missing: " + old[:80]
        assert src.find(old, i + len(old)) < 0, "anchor twice: " + old[:80]
        src = src[:i] + new + src[i + len(old):]
    return src


HEAD = '''local SES = game:GetService("ScriptEditorService")
local DRY = %s
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) %% 4294967296
	end
	return h
end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%%.]+") do
		if part ~= "game" then
			node = node:FindFirstChild(part)
			assert(node ~= nil, "missing " .. path)
		end
	end
	return node
end
local report = {}
local jobs = {}
'''

JOB = '''table.insert(jobs, { name = %s, path = %s, beforeLen = %d, beforeSum = %d, afterLen = %d, afterSum = %d, edits = {
%s
} })
'''

TAIL = '''-- every job is checked before anything is written (all or none)
local ready = {}
for _, j in jobs do
	local inst = find(j.path)
	local src = inst.Source
	if #src ~= j.beforeLen or sum(src) ~= j.beforeSum then
		if #src == j.afterLen and sum(src) == j.afterSum then
			table.insert(report, j.name .. ": already applied")
			continue
		end
		error(j.name .. ": live source changed (" .. #src .. " / " .. sum(src) .. ", expected " .. j.beforeLen .. " / " .. j.beforeSum .. ")", 0)
	end
	for _, e in j.edits do
		local a, b = string.find(src, e[1], 1, true)
		assert(a ~= nil, j.name .. ": anchor missing: " .. string.sub(e[1], 1, 60))
		assert(string.find(src, e[1], b + 1, true) == nil, j.name .. ": anchor twice: " .. string.sub(e[1], 1, 60))
		src = string.sub(src, 1, a - 1) .. e[2] .. string.sub(src, b + 1)
	end
	assert(#src == j.afterLen and sum(src) == j.afterSum, j.name .. ": result " .. #src .. " / " .. sum(src) .. " expected " .. j.afterLen .. " / " .. j.afterSum)
	local fn, err = loadstring(src)
	assert(fn ~= nil, j.name .. ": compile: " .. tostring(err))
	table.insert(ready, { j = j, inst = inst, src = src })
end
for _, r in ready do
	if DRY then
		table.insert(report, r.j.name .. ": DRY ok -> " .. r.j.afterLen .. " / " .. r.j.afterSum)
	else
		SES:UpdateSourceAsync(r.inst, function()
			return r.src
		end)
		local back = r.inst.Source
		assert(#back == r.j.afterLen and sum(back) == r.j.afterSum, r.j.name .. ": read-back mismatch")
		table.insert(report, r.j.name .. ": pushed " .. r.j.beforeLen .. " / " .. r.j.beforeSum .. " -> " .. r.j.afterLen .. " / " .. r.j.afterSum)
	end
end
return table.concat(report, "\\n")
'''


def emit(jobs, dry, rollback=False):
    parts = [HEAD % ("true" if dry else "false")]
    for j in jobs:
        b, a = j["before_text"], j["after_text"]
        pairs = [(new, old) for old, new in reversed(j["edits"])] if rollback else j["edits"]
        bb, ab = (a, b) if rollback else (b, a)
        lines = ",\n".join("\t{ %s, %s }" % (lua_str(o), lua_str(n)) for o, n in pairs)
        parts.append(JOB % (lua_str(j["name"]), lua_str(j["path"]), len(bb.encode()), csum(bb.encode()), len(ab.encode()), csum(ab.encode()), lines))
    parts.append(TAIL)
    return "".join(parts)


def main():
    spec = runpy.run_path(sys.argv[1])
    out = sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else os.path.join(HERE, "push.lua")
    jobs = []
    for e in spec["EDITS"]:
        with open(e["before"], "rb") as f:
            before = f.read().decode("utf-8")
        after = apply(before, e["edits"])
        assert apply(after, [(n, o) for o, n in reversed(e["edits"])]) == before, e["name"] + ": rollback does not restore"
        os.makedirs(os.path.join(ROOT, "code"), exist_ok=True)
        os.makedirs(os.path.join(ROOT, "before"), exist_ok=True)
        with open(os.path.join(ROOT, "before", e["name"] + ".lua"), "wb") as f:
            f.write(before.encode())
        with open(os.path.join(ROOT, "code", e["name"] + ".after.lua"), "wb") as f:
            f.write(after.encode())
        j = dict(e)
        j["before_text"], j["after_text"] = before, after
        jobs.append(j)
        print("%-28s %7d / %-10d -> %7d / %-10d" % (e["name"], len(before.encode()), csum(before.encode()), len(after.encode()), csum(after.encode())))
    for name, dry, rb in ((out.replace(".lua", "_dry.lua"), True, False), (out, False, False), (out.replace(".lua", "_rollback.lua"), False, True)):
        with open(name, "w") as f:
            f.write(emit(jobs, dry, rb))
        print("wrote", os.path.relpath(name, ROOT), os.path.getsize(name), "bytes")


if __name__ == "__main__":
    main()
