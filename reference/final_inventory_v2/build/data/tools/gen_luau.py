#!/usr/bin/env python3
"""Luau snippets for execute_luau (inv2-data pushes).

  gen_luau.py check <TargetLuauPath> <before.lua> <after.lua> <hunks.json>
      NO WRITE: reads the live target, checks it equals BEFORE (bytes + checksum), applies the hunks in Luau (plain find,
      each exactly once), checks the result equals AFTER, loadstring-compiles it. Prints the Luau code.
  gen_luau.py swap <StageName> <TargetLuauPath> <before.lua> <after.lua>
      The staged swap: stage (ServerStorage.InvPagesStage.<StageName>) == AFTER, compiles, target == BEFORE ->
      ScriptEditorService:UpdateSourceAsync(target, src); re-checks; destroys the stage. Prints the Luau code.
TargetLuauPath is a Luau expression, e.g. game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers...
"""
import json
import sys

CKS = """local function cks(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
"""


def cks(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) & 0xFFFFFFFF
    return h


def long_string(text: str) -> str:
    level = 1
    while ("]" + "=" * level + "]") in text:
        level += 1
    eq = "=" * level
    # the newline right after the opening bracket is dropped by Lua: add one so the text stays exact
    return "[" + eq + "[\n" + text + "]" + eq + "]"


def info(path: str):
    data = open(path, "rb").read()
    return len(data), cks(data)


def check(target: str, before: str, after: str, hunks: str, apply_write: bool = False) -> str:
    bl, bc = info(before)
    al, ac = info(after)
    edits = json.load(open(hunks, encoding="utf-8"))
    lines = [CKS, f"local target = {target}", "local src = target.Source", "local out = {}"]
    lines.append(f'if #src ~= {bl} or cks(src) ~= {bc} then return "BEFORE MISMATCH " .. #src .. " " .. cks(src) end')
    for i, e in enumerate(edits, 1):
        lines.append(f"do\n\tlocal old = {long_string(e['old_string'])}\n\tlocal new = {long_string(e['new_string'])}")
        lines.append("\tlocal a, b = string.find(src, old, 1, true)")
        lines.append(f'\tif a == nil then return "hunk {i}: not found" end')
        lines.append(f'\tif string.find(src, old, b + 1, true) ~= nil then return "hunk {i}: not unique" end')
        lines.append("\tsrc = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)\nend")
    lines.append(f'if #src ~= {al} or cks(src) ~= {ac} then return "AFTER MISMATCH " .. #src .. " " .. cks(src) end')
    lines.append('local fn, err = loadstring(src)\nif fn == nil then return "COMPILE " .. tostring(err) end')
    if apply_write:
        lines.append('game:GetService("ScriptEditorService"):UpdateSourceAsync(target, function()\n\treturn src\nend)')
        lines.append(f'if #target.Source ~= {al} or cks(target.Source) ~= {ac} then return "WRITE MISMATCH" end')
        lines.append(f'return "APPLIED: {len(edits)} hunks, {bl} B {bc} -> {al} B {ac}"')
    else:
        lines.append(f'return "OK: {len(edits)} hunks apply, {al} B {ac}, compiles"')
    return "\n".join(lines)


def swap(stage: str, target: str, before: str, after: str) -> str:
    bl, bc = info(before)
    al, ac = info(after)
    return "\n".join(
        [
            CKS,
            'local SS = game:GetService("ServerStorage")',
            'local SES = game:GetService("ScriptEditorService")',
            f"local target = {target}",
            f'local folder = SS:FindFirstChild("InvPagesStage")',
            f'local stage = if folder ~= nil then folder:FindFirstChild("{stage}") else nil',
            f'if stage == nil then return "NO STAGE {stage}" end',
            "local src = stage.Source",
            f'if #src ~= {al} or cks(src) ~= {ac} then return "STAGE MISMATCH " .. #src .. " " .. cks(src) end',
            'local fn, err = loadstring(src)\nif fn == nil then return "COMPILE " .. tostring(err) end',
            "local cur = target.Source",
            f'if #cur ~= {bl} or cks(cur) ~= {bc} then return "TARGET CHANGED " .. #cur .. " " .. cks(cur) end',
            "SES:UpdateSourceAsync(target, function()\n\treturn src\nend)",
            "local now = target.Source",
            f'if #now ~= {al} or cks(now) ~= {ac} then return "AFTER MISMATCH " .. #now .. " " .. cks(now) end',
            "stage:Destroy()",
            f'return "OK {stage}: {bl} B {bc} -> {al} B {ac}"',
        ]
    )


if __name__ == "__main__":
    mode = sys.argv[1]
    if mode == "check":
        print(check(sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5]))
    elif mode == "apply":
        print(check(sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5], True))
    elif mode == "swap":
        print(swap(sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5]))
    else:
        raise SystemExit(__doc__)
