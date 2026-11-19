#!/usr/bin/env python3
"""Apply exact-string hunks to a local before/ (or after/) copy, write after/, and emit a checksum-gated Lua push.

usage: hunks.py <hunkfile.py> [--from-after]
  The hunk file defines PATH (dot path in the place) and HUNKS = [(old, new), ...]; optional SPEC_ONLY.
  Leading groups of 4 spaces in hunk text become tabs (the place's sources indent with tabs).
  Each old string must match exactly once in the text it is applied to (hunks apply in order).
  Writes after/<PATH>.lua and push/<name>.lua (paste into execute_luau, Edit). The push asserts the live
  checksum equals the starting file's, applies the same hunks with plain finds (unique), checks the result's
  checksum, compiles it with loadstring and then writes it with ScriptEditorService:UpdateSourceAsync.
"""
import os, re, sys, runpy

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def checksum(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h


def tabify(s: str) -> str:
    out = []
    for line in s.split("\n"):
        m = re.match(r"^((?:    )+)", line)
        if m:
            line = "\t" * (len(m.group(1)) // 4) + line[len(m.group(1)):]
        out.append(line)
    return "\n".join(out)


def lua_long(s: str) -> str:
    # plain quoted string, tabs / newlines / quotes / non-ASCII escaped: nothing in it depends on typing a tab
    out = []
    for byte in s.encode("utf-8"):
        c = chr(byte)
        if c == "\\":
            out.append("\\\\")
        elif c == '"':
            out.append('\\"')
        elif c == "\t":
            out.append("\\t")
        elif c == "\n":
            out.append("\\n")
        elif 32 <= byte <= 126:
            out.append(c)
        else:
            out.append("\\%03d" % byte)
    return '"' + "".join(out) + '"'


def lua_long_bracket(s: str) -> str:
    level = 1
    while ("]" + "=" * level + "]") in s:
        level += 1
    eq = "=" * level
    # a newline right after the opening bracket is dropped by Lua: put it outside
    if s == "":
        return '""'
    if s.startswith("\n"):
        return '"\\n" .. ' + lua_long(s[1:]) if s[1:] else '"\\n"'
    return "[" + eq + "[" + s + "]" + eq + "]"


def main():
    spec = runpy.run_path(sys.argv[1])
    path = spec["PATH"]
    from_after = "--from-after" in sys.argv
    src_dir = "after" if from_after else "before"
    # --src=DIR / --dst=DIR (e.g. a staged batch kept apart from after/ until it lands: --src=after --dst=after_d5)
    dst_dir = "after"
    for arg in sys.argv[2:]:
        if arg.startswith("--src="):
            src_dir = arg[len("--src="):]
        elif arg.startswith("--dst="):
            dst_dir = arg[len("--dst="):]
    src_file = os.path.join(ROOT, src_dir, path + ".lua")
    with open(src_file, "rb") as f:
        start = f.read()
    text = start.decode("utf-8")
    hunks = []
    for old, new in spec["HUNKS"]:
        old, new = tabify(old), tabify(new)
        n = text.count(old)
        if n != 1:
            sys.exit(f"hunk not unique/found ({n}x): {old[:120]!r}")
        text = text.replace(old, new, 1)
        hunks.append((old, new))
    after = text.encode("utf-8")
    os.makedirs(os.path.join(ROOT, dst_dir), exist_ok=True)
    with open(os.path.join(ROOT, dst_dir, path + ".lua"), "wb") as f:
        f.write(after)
    b0, b1 = checksum(start), checksum(after)
    name = os.path.splitext(os.path.basename(sys.argv[1]))[0]
    lines = []
    lines.append("local SES = game:GetService(\"ScriptEditorService\")")
    lines.append("local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end")
    lines.append("local function resolve(path) local segs = string.split(path, \".\") local cur = game local i = 1 "
                 "while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, \".\", i, j)) "
                 "if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end")
    lines.append(f"local PATH = {lua_long(path)}")
    lines.append("local inst = resolve(PATH)")
    lines.append("assert(inst ~= nil and inst:IsA(\"LuaSourceContainer\"), \"missing \" .. PATH)")
    lines.append("local src = inst.Source")
    lines.append(f"if sum(src) ~= {b0} or #src ~= {len(start)} then return \"LIVE CHANGED \" .. PATH .. \" \" .. sum(src) .. \" \" .. #src end")
    lines.append("local H = {}")
    for old, new in hunks:
        lines.append(f"table.insert(H, {{ {lua_long(old)}, {lua_long(new)} }})")
    lines.append("for i, h in H do")
    lines.append("\tlocal a, b = string.find(src, h[1], 1, true)")
    lines.append("\tassert(a ~= nil, \"hunk \" .. i .. \" not found\")")
    lines.append("\tassert(string.find(src, h[1], b + 1, true) == nil, \"hunk \" .. i .. \" not unique\")")
    lines.append("\tsrc = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)")
    lines.append("end")
    lines.append(f"if sum(src) ~= {b1} or #src ~= {len(after)} then return \"AFTER MISMATCH \" .. sum(src) .. \" \" .. #src end")
    lines.append("local fn, err = loadstring(src)")
    lines.append("if fn == nil then return \"COMPILE \" .. tostring(err) end")
    lines.append("if string.sub(src, 1, 9) ~= \"--!strict\" then return \"NOT STRICT\" end")
    lines.append("SES:UpdateSourceAsync(inst, function() return src end)")
    lines.append("local now = inst.Source")
    lines.append(f"return string.format(\"%s {b0} -> {b1} live=%d bytes=%d\", PATH, sum(now), #now)")
    os.makedirs(os.path.join(ROOT, "push"), exist_ok=True)
    out = os.path.join(ROOT, "push", name + ".lua")
    with open(out, "w") as f:
        f.write("\n".join(lines) + "\n")
    print(f"{path}\n  {src_dir} {len(start)} {b0} -> after {len(after)} {b1}\n  push: {out} ({os.path.getsize(out)} bytes)")


if __name__ == "__main__":
    main()
