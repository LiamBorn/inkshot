#!/usr/bin/env python3
"""Builds the spec-creation chunks: H.write of tools/specsrc/<Name>.spec.lua under ServerStorage.Tests.Audit.Server
(folders created if missing, Archivable), each source checksum-asserted after the write."""
import os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = "/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/933a5989-e70f-4325-a4b1-a40ffe02880c/scratchpad"
GROUPS = [
    ("S1", ["UnknownIds", "ResetData", "ProfileLoad"]),
    ("S2", ["ReceiverRequeue", "RankedQueue", "VoteMaps"]),
    ("S3", ["FutureClientTime", "AdminTools", "QuestReroll", "CrateOdds"]),
    ("S4", ["AdminAudit", "MatchRules"]),
]
def checksum(b):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h
for name, specs in GROUPS:
    lines = [
        "local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()",
        "local tests = game:GetService(\"ServerStorage\"):FindFirstChild(\"Tests\") :: Instance",
        "local function folder(parent: Instance, n: string): Instance",
        "\tlocal found = parent:FindFirstChild(n)",
        "\tif found == nil then",
        "\t\tfound = Instance.new(\"Folder\")",
        "\t\tfound.Name = n",
        "\t\tfound.Archivable = true",
        "\t\tfound.Parent = parent",
        "\tend",
        "\treturn found :: Instance",
        "end",
        "folder(folder(tests, \"Audit\"), \"Server\")",
        "local out = {}",
    ]
    for spec in specs:
        src = open(os.path.join(ROOT, "tools/specsrc", spec + ".spec.lua"), encoding="utf-8").read()
        tabbed = src.replace("⇥", "\t").encode("utf-8")
        assert tabbed == open(os.path.join(ROOT, "specs", spec + ".spec.lua"), "rb").read(), spec
        lines.append(f"table.insert(out, H.write(\"ServerStorage.Tests.Audit.Server\", \"{spec}.spec\", \"ModuleScript\", [==[")
        lines.append(src.rstrip("\n"))
        lines.append("]==] .. \"\\n\", true))")
        lines.append(f"assert(string.find(out[#out], \" {checksum(tabbed)}$\") ~= nil, out[#out])")
        print(name, spec, len(tabbed), checksum(tabbed))
    lines.append("return table.concat(out, \"\\n\")")
    chunk = "\n".join(lines) + "\n"
    open(os.path.join(OUT, f"batch_{name}.lua"), "w", encoding="utf-8").write(chunk)
    print(name, "chunk", len(chunk.encode()))
