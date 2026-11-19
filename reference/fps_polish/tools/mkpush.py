#!/usr/bin/env python3
"""fps_polish: Luau for execute_luau that pushes a script in small, self-checking pieces (HTTP from Studio is blocked,
so every byte has to be pasted; a typo in a pasted piece must fail on that piece, not on the whole file).

  new   <lua parent expr> <Name> <ClassName> <source file> <out prefix>
        the source goes into _G.FPP[<Name>] in chunks, each checked by its own length + checksum; the last piece
        checks the whole, compiles it and creates the script (or updates it when a script of that name is there and
        its source is one of the expected ones).
  edit  <lua script expr> <before file> <after file> <hunks.json> <out prefix>
        piece 0 copies the LIVE source into _G.FPP (after checking it is the before file), the next pieces apply groups
        of hunks to that copy (each group checked against the local intermediate text), the last piece checks that the
        live source is STILL the before file, compiles the result and writes it with UpdateSourceAsync.

Checksum: h = (h * 31 + byte) mod 2^32.
"""
import json
import pathlib
import sys

CHUNK = 7000  # characters of source per piece (new)
GROUP = 6500  # characters of hunks per piece (edit)

SUM = "local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end\n"


def cs(text: str):
    b = text.encode("utf-8")
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return len(b), h


def lit(text: str) -> str:
    level = 2
    while ("]" + "=" * level + "]") in text or text.endswith("]" + "=" * level):
        level += 1
    # a leading newline is dropped by a long bracket: add one so the text keeps its own
    return "[" + "=" * level + "[" + ("\n" if text.startswith("\n") else "") + text + "]" + "=" * level + "]"


def cut(text: str, size: int):
    """Split on line ends so no piece ends inside a line (easier to compare by eye)."""
    out, start = [], 0
    while start < len(text):
        stop = min(len(text), start + size)
        if stop < len(text):
            nl = text.rfind("\n", start, stop)
            if nl > start:
                stop = nl + 1
        out.append(text[start:stop])
        start = stop
    return out


def write(prefix: str, index: int, code: str):
    path = pathlib.Path(f"{prefix}_{index:02d}.lua")
    path.write_text(code)
    print(path.name, len(code))


def new(parent: str, name: str, cls: str, source: str, prefix: str):
    text = pathlib.Path(source).read_text()
    pieces = cut(text, CHUNK)
    total = cs(text)
    for i, piece in enumerate(pieces):
        n, h = cs(piece)
        code = SUM
        code += "_G.FPP = _G.FPP or {}\n"
        code += f"local key = \"{name}\"\n"
        code += f"if {i} == 0 then _G.FPP[key] = {{}} end\n"
        code += "local parts = _G.FPP[key]\n"
        code += f"if parts == nil or #parts ~= {i} then return \"{name}: piece {i} out of order (have \" .. tostring(parts and #parts) .. \")\" end\n"
        code += "local piece = " + lit(piece) + "\n"
        code += f"if #piece ~= {n} or sum(piece) ~= {h} then return \"{name}: piece {i} MISMATCH \" .. #piece .. \" \" .. sum(piece) end\n"
        code += "table.insert(parts, piece)\n"
        if i < len(pieces) - 1:
            code += f"return \"{name}: piece {i} ok (\" .. #parts .. \" of {len(pieces)})\"\n"
        else:
            code += "local src = table.concat(parts)\n"
            code += f"if #src ~= {total[0]} or sum(src) ~= {total[1]} then return \"{name}: WHOLE mismatch \" .. #src .. \" \" .. sum(src) end\n"
            code += "local fn, problem = loadstring(src)\n"
            code += f"if not fn then return \"{name}: compile error: \" .. tostring(problem) end\n"
            code += f"local parent = {parent}\n"
            code += f"local existing = parent:FindFirstChild(\"{name}\")\n"
            code += "if existing ~= nil then\n"
            code += f"\tif not existing:IsA(\"{cls}\") then return \"{name}: a \" .. existing.ClassName .. \" is in the way\" end\n"
            code += "\tgame:GetService(\"ScriptEditorService\"):UpdateSourceAsync(existing, function() return src end)\n"
            code += "else\n"
            code += f"\texisting = Instance.new(\"{cls}\")\n"
            code += f"\texisting.Name = \"{name}\"\n"
            code += "\texisting.Source = src\n"
            code += "\texisting.Parent = parent\n"
            code += "end\n"
            code += "_G.FPP[key] = nil\n"
            code += f"return \"{name}: written \" .. #existing.Source .. \" \" .. sum(existing.Source)\n"
        write(prefix, i, code)
    print(f"{name}: {len(pieces)} piece(s), whole {total[0]} {total[1]}")


def edit(target: str, before: str, after: str, hunks_path: str, prefix: str):
    b = pathlib.Path(before).read_text()
    a = pathlib.Path(after).read_text()
    hunks = json.loads(pathlib.Path(hunks_path).read_text())
    name = pathlib.Path(after).stem
    bn, bh = cs(b)
    an, ah = cs(a)
    # piece 0: the live source into _G
    code = SUM
    code += "_G.FPP = _G.FPP or {}\n"
    code += f"local m = {target}\n"
    code += "local src = m.Source\n"
    code += f"if #src ~= {bn} or sum(src) ~= {bh} then return \"{name}: LIVE is not the before file: \" .. #src .. \" \" .. sum(src) end\n"
    code += f"_G.FPP[\"{name}\"] = {{ Source = src, Step = 0 }}\n"
    code += f"return \"{name}: staged \" .. #src\n"
    write(prefix, 0, code)
    # groups of hunks
    groups, current, size = [], [], 0
    for h in hunks:
        cost = len(h["old_string"]) + len(h["new_string"])
        if current and size + cost > GROUP:
            groups.append(current)
            current, size = [], 0
        current.append(h)
        size += cost
    if current:
        groups.append(current)
    text = b
    for gi, group in enumerate(groups, start=1):
        for h in group:
            assert text.count(h["old_string"]) == 1, (name, h["old_string"][:60])
            text = text.replace(h["old_string"], h["new_string"])
        n, hsum = cs(text)
        code = SUM
        code += f"local stage = _G.FPP and _G.FPP[\"{name}\"]\n"
        code += f"if stage == nil or stage.Step ~= {gi - 1} then return \"{name}: group {gi} out of order (step \" .. tostring(stage and stage.Step) .. \")\" end\n"
        code += "local src = stage.Source\n"
        code += "local H = {\n"
        for h in group:
            code += "{ " + lit(h["old_string"]) + ", " + lit(h["new_string"]) + " },\n"
        code += "}\n"
        code += "for i, pair in H do\n"
        code += "\tlocal a, z = string.find(src, pair[1], 1, true)\n"
        code += f"\tif not a or string.find(src, pair[1], z + 1, true) then return \"{name}: group {gi} hunk \" .. i .. \" not found once\" end\n"
        code += "\tsrc = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, z + 1)\n"
        code += "end\n"
        code += f"if #src ~= {n} or sum(src) ~= {hsum} then return \"{name}: group {gi} MISMATCH \" .. #src .. \" \" .. sum(src) end\n"
        code += f"stage.Source, stage.Step = src, {gi}\n"
        code += f"return \"{name}: group {gi} of {len(groups)} ok \" .. #src\n"
        write(prefix, gi, code)
    assert text == a, name + ": the hunks do not give the after file"
    # commit
    code = SUM
    code += f"local stage = _G.FPP and _G.FPP[\"{name}\"]\n"
    code += f"if stage == nil or stage.Step ~= {len(groups)} then return \"{name}: commit out of order\" end\n"
    code += "local src = stage.Source\n"
    code += f"if #src ~= {an} or sum(src) ~= {ah} then return \"{name}: staged text is not the after file\" end\n"
    code += f"local m = {target}\n"
    code += "local live = m.Source\n"
    code += f"if #live ~= {bn} or sum(live) ~= {bh} then return \"{name}: LIVE changed since it was staged: \" .. #live .. \" \" .. sum(live) end\n"
    code += "local fn, problem = loadstring(src)\n"
    code += f"if not fn then return \"{name}: compile error: \" .. tostring(problem) end\n"
    code += "game:GetService(\"ScriptEditorService\"):UpdateSourceAsync(m, function() return src end)\n"
    code += f"_G.FPP[\"{name}\"] = nil\n"
    code += f"return \"{name}: written \" .. #m.Source .. \" \" .. sum(m.Source)\n"
    write(prefix, len(groups) + 1, code)
    print(f"{name}: {len(groups)} group(s), {bn} {bh} -> {an} {ah}")


if __name__ == "__main__":
    if sys.argv[1] == "new":
        new(*sys.argv[2:7])
    elif sys.argv[1] == "edit":
        edit(*sys.argv[2:7])
    else:
        sys.exit("usage: mkpush.py new|edit ...")
