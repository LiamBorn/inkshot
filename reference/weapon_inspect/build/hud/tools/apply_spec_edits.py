#!/usr/bin/env python3
"""Applies edits/specs.json ({"<Folder>.<Name>.spec": [{old_string, new_string}]}) to before/specs/<key>.lua and writes
planned/specs/<key>.lua; also writes tools/out/<key>.luau: the execute_luau body that makes the same single-match
replacements on the live spec's Source (long-bracket strings, so nothing is escaped twice).

usage: apply_spec_edits.py [key ...]   (no key: every spec that has a before copy)
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
HUD = os.path.dirname(HERE)


def checksum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


def long_bracket(text: str) -> str:
    level = 2
    while ("]" + "=" * level + "]") in text or text.endswith("]" + "=" * level):
        level += 1
    eq = "=" * level
    # a long string drops one leading newline: put it back when the text starts with one
    lead = "\n" if text.startswith("\n") else ""
    return "[" + eq + "[" + lead + text + "]" + eq + "]"


def main() -> int:
    edits = json.load(open(os.path.join(HUD, "edits", "specs.json"), encoding="utf-8"))
    keys = sys.argv[1:] or list(edits.keys())
    os.makedirs(os.path.join(HUD, "planned", "specs"), exist_ok=True)
    os.makedirs(os.path.join(HERE, "out"), exist_ok=True)
    for key in keys:
        folder, name = key.split(".", 1)
        before = os.path.join(HUD, "before", "specs", key + ".lua")
        lines = [
            "local function cs(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end",
            f"local spec = game.ServerStorage.Tests.{folder}:FindFirstChild(\"{name}\")",
            "local src = spec.Source",
            "local before = cs(src)",
            "local function swap(old, new)",
            "\tlocal a, b = string.find(src, old, 1, true)",
            "\tassert(a ~= nil, \"no match: \" .. string.sub(old, 1, 60))",
            "\tassert(string.find(src, old, b + 1, true) == nil, \"not unique: \" .. string.sub(old, 1, 60))",
            "\tsrc = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)",
            "end",
        ]
        text = None
        if os.path.exists(before):
            text = open(before, "rb").read().decode("utf-8")
            print(f"{key}: before {checksum(text.encode())} {len(text.encode())} bytes")
        for index, edit in enumerate(edits[key], 1):
            old, new = edit["old_string"], edit["new_string"]
            if text is not None:
                count = text.count(old)
                if count != 1:
                    print(f"  edit {index}: old_string matches {count} times (need 1)")
                    return 1
                text = text.replace(old, new)
            lines.append(f"swap({long_bracket(old)}, {long_bracket(new)})")
        want = ""
        if text is not None:
            data = text.encode("utf-8")
            open(os.path.join(HUD, "planned", "specs", key + ".lua"), "wb").write(data)
            print(f"  planned {checksum(data)} {len(data)} bytes ({len(edits[key])} edits)")
            want = f" .. \" want {checksum(data)} {len(data)}\""
        lines += [
            "assert(loadstring(src, \"=spec\") ~= nil, \"the edited spec does not compile\")",
            "game:GetService(\"ScriptEditorService\"):UpdateSourceAsync(spec, function() return src end)",
            f"return \"{key} \" .. before .. \" -> \" .. cs(spec.Source) .. \" \" .. #spec.Source{want}",
        ]
        open(os.path.join(HERE, "out", key + ".luau"), "w", encoding="utf-8").write("\n".join(lines) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
