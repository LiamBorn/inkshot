#!/usr/bin/env python3
"""Inline rollback.lua's `local ENTRIES = { ... }` block (the 21 parts: before/after CFrame, Size, tags, child index)
into a tool at its --@@ENTRIES@@ line; write build/<name>. Usage: build_with_entries.py turf_accounting.lua"""
import pathlib
import re
import sys

here = pathlib.Path(__file__).resolve().parent
rollback = (here.parent / "rollback.lua").read_text()
m = re.search(r"^local ENTRIES = \{\n.*?\n\}\n", rollback, re.S | re.M)
assert m, "ENTRIES block not found in rollback.lua"
block = m.group(0)
assert block.count("Id = ") == 21, block.count("Id = ")
src = (here / sys.argv[1]).read_text()
assert src.count("--@@ENTRIES@@\n") == 1
text = src.replace("--@@ENTRIES@@\n", block)
if "--@@CLONETEST@@\n" in text:  # rollback.lua's own gate + restore code, as a function restoreClone(geo, park)
    clone_test = (here.parent / "build" / "rollback_clone_test.lua").read_text()
    # its own copy of ENTRIES is the same text as the top-level one: drop it, the function reads the upvalue
    assert clone_test.count(block) == 1
    text = text.replace("--@@CLONETEST@@\n", clone_test.replace(block, "-- (ENTRIES: the identical top-level table above)\n"))
if "--@@SPEC@@\n" in text:  # the spec hunks, byte for byte (rollback.lua embeds them the same way)
    old_hunk = (here.parent / "build" / "spec_old_hunk.lua").read_text()
    new_hunk = (here.parent / "build" / "spec_new_hunk.lua").read_text()
    assert "]==]" not in old_hunk + new_hunk and not old_hunk.startswith("\n") and not new_hunk.startswith("\n")
    text = text.replace("--@@SPEC@@\n", "local SPEC_OLD = [==[" + old_hunk + "]==]\nlocal SPEC_NEW = [==[" + new_hunk + "]==]\n")
assert "--@@" not in text, "a placeholder is left"
dest = here.parent / "build" / sys.argv[1]
dest.write_text(text)
print(dest.name, len(text.encode()), "bytes,", text.count("\n"), "lines")
