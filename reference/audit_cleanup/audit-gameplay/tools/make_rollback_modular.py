#!/usr/bin/env python3
"""Builds ../rollback.lua: undoes every audit-gameplay edit by applying each hunk file's pairs in reverse (new -> old),
newest edit first, on the live sources. All or none: it first checks that every script's live checksum is the
after-checksum recorded here; any difference refuses the whole rollback (re-read and redo by hand then).

usage: make_rollback_modular.py <plan.tsv> <out.lua> <spec names, comma separated>  (the Modular batch: removes only those
specs; run it BEFORE rollback.lua, whose gate refuses while these edits are live)
(was: make_rollback.py [plan.tsv] [out.lua]  (run from the audit-gameplay folder; defaults tools/rollback_plan.tsv and
rollback.lua; plan rows: name <TAB> hunkfile <TAB> raw(0/1) <TAB> before <TAB> after, in push order)
"""
import re, sys

plan_path = sys.argv[1] if len(sys.argv) > 1 else "tools/rollback_plan.tsv"
out_path = sys.argv[2] if len(sys.argv) > 2 else "rollback.lua"
spec_names = [x for x in (sys.argv[3] if len(sys.argv) > 3 else "").split(",") if x]
rows = [l.rstrip("\n").split("\t") for l in open(plan_path) if l.strip() and not l.startswith("#")]
entries = []
for name, hunkfile, raw, before, after in rows:
    text = open(hunkfile, encoding="utf-8").read()
    path = re.search(r'^return "([^"]+)", (\d+), \{', text, re.M).group(1)
    strings = re.findall(r"\[==\[(.*?)\]==\]", text, re.S)
    strings = [s[1:] if s.startswith("\n") else s for s in strings]
    pairs = [(strings[i], strings[i + 1]) for i in range(0, len(strings), 2)]
    entries.append((name, path, raw == "1", int(before), int(after), pairs))

final_after = {}
for name, path, raw, before, after, pairs in entries:
    final_after[path] = after  # the last edit of a script wins (push order)

out = []
out.append("--!strict")
out.append("-- audit-gameplay MODULAR rollback (tools/make_rollback_modular.py; CHANGES.md \"Modular\"). Run it BEFORE rollback.lua.")
out.append("-- Paste into execute_luau (Edit). All or none: refuses unless every script is at its recorded after-checksum.")
out.append("-- Each edit is undone by swapping its hunks back (new -> old), newest first; every step checks its checksums.")
out.append("-- The Modular specs pin these edits: with REMOVE_SPECS = true they are removed too (they would fail).")
out.append("local REMOVE_SPECS = true")
out.append("local function sum(s: string): number")
out.append("\tlocal h = 0")
out.append("\tfor i = 1, #s do")
out.append("\t\th = (h * 31 + string.byte(s, i)) % 4294967296")
out.append("\tend")
out.append("\treturn h")
out.append("end")
out.append("local function tabs(block: string, raw: boolean): string")
out.append("\tif raw then")
out.append("\t\treturn (string.gsub(block, \"<T>\", \"\\t\"))")
out.append("\tend")
out.append("\tlocal lines = {}")
out.append("\tfor _, line in string.split(block, \"\\n\") do")
out.append("\t\tlocal stripped = string.gsub(line, \"^ +\", \"\")")
out.append("\t\tlocal spaces = #line - #stripped")
out.append("\t\ttable.insert(lines, string.rep(\"\\t\", spaces // 4) .. string.rep(\" \", spaces % 4) .. stripped)")
out.append("\tend")
out.append("\treturn table.concat(lines, \"\\n\")")
out.append("end")
out.append("local function resolve(p: string): Instance?")
out.append("\tlocal segs = string.split(p, \".\")")
out.append("\tlocal cur: Instance = game")
out.append("\tlocal i = 1")
out.append("\twhile i <= #segs do")
out.append("\t\tlocal found = nil")
out.append("\t\tfor j = #segs, i, -1 do")
out.append("\t\t\tlocal child = cur:FindFirstChild(table.concat(segs, \".\", i, j))")
out.append("\t\t\tif child ~= nil then")
out.append("\t\t\t\tfound = child")
out.append("\t\t\t\ti = j + 1")
out.append("\t\t\t\tbreak")
out.append("\t\t\tend")
out.append("\t\tend")
out.append("\t\tif found == nil then")
out.append("\t\t\treturn nil")
out.append("\t\tend")
out.append("\t\tcur = found")
out.append("\tend")
out.append("\treturn cur")
out.append("end")
out.append("local FINAL: { [string]: number } = {")
for path, after in final_after.items():
    out.append(f'\t["{path}"] = {after},')
out.append("}")
out.append("for path, want in FINAL do")
out.append("\tlocal inst = resolve(path)")
out.append("\tif inst == nil then")
out.append("\t\treturn \"REFUSED: missing \" .. path")
out.append("\tend")
out.append("\tlocal live = sum((inst :: any).Source)")
out.append("\tif live ~= want then")
out.append("\t\treturn string.format(\"REFUSED: %s is %d, not the audit's %d (changed since): nothing rolled back\", path, live, want)")
out.append("\tend")
out.append("end")
out.append("local EDITS: { any } = {")
for name, path, raw, before, after, pairs in reversed(entries):
    out.append(f'\t{{ Name = "{name}", Path = "{path}", Raw = {"true" if raw else "false"}, After = {after}, Before = {before}, Hunks = {{')
    for old, new in pairs:
        assert "]==]" not in old and "]==]" not in new, name + ": a hunk contains ]==]"
        out.append(f"\t\t{{ [==[\n{old}]==], [==[\n{new}]==] }},")
    out.append("\t} },")
out.append("}")
out.append("local done = {}")
out.append("for _, edit in EDITS do")
out.append("\tlocal inst = resolve(edit.Path) :: any")
out.append("\tlocal src = inst.Source")
out.append("\tassert(sum(src) == edit.After, edit.Name .. \": not at its after-checksum\")")
out.append("\tlocal outSrc = src")
out.append("\tfor index = #edit.Hunks, 1, -1 do")
out.append("\t\tlocal pair = edit.Hunks[index]")
out.append("\t\tlocal old, new = tabs(pair[1], edit.Raw), tabs(pair[2], edit.Raw)")
out.append("\t\tlocal a, b = string.find(outSrc, new, 1, true)")
out.append("\t\tassert(a ~= nil and string.find(outSrc, new, b + 1, true) == nil, edit.Name .. \": hunk \" .. index .. \" not found once\")")
out.append("\t\toutSrc = string.sub(outSrc, 1, a - 1) .. old .. string.sub(outSrc, b + 1)")
out.append("\tend")
out.append("\tassert(sum(outSrc) == edit.Before, edit.Name .. \": result is not its before-checksum\")")
out.append("\tassert(loadstring(outSrc) ~= nil, edit.Name .. \": does not compile\")")
out.append("\tgame:GetService(\"ScriptEditorService\"):UpdateSourceAsync(inst, function()")
out.append("\t\treturn outSrc")
out.append("\tend)")
out.append("\ttable.insert(done, edit.Name .. \" -> \" .. edit.Before)")
out.append("end")
out.append("if REMOVE_SPECS then")
out.append("\tlocal folder = game.ServerStorage.Tests:FindFirstChild(\"Audit\")")
out.append("\tlocal gameplay = if folder ~= nil then folder:FindFirstChild(\"Gameplay\") else nil")
out.append("\tfor _, name in { " + ", ".join('"%s.spec"' % n for n in spec_names) + " } do")
out.append("\t\tlocal spec = if gameplay ~= nil then gameplay:FindFirstChild(name) else nil")
out.append("\t\tif spec ~= nil then")
out.append("\t\t\tspec:Destroy()")
out.append("\t\t\ttable.insert(done, \"removed \" .. spec:GetFullName())")
out.append("\t\tend")
out.append("\tend")
out.append("end")
out.append("-- the two new modules (Shared.Utilities.Format, MapController.MapUi) stay: unused once these edits are undone")
out.append("return \"ROLLED BACK\\n\" .. table.concat(done, \"\\n\")")
open(out_path, "w", encoding="utf-8").write("\n".join(out) + "\n")
print(out_path + ":", len(entries), "edits,", len(final_after), "scripts")
