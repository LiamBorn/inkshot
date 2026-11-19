#!/usr/bin/env python3
"""Builds <scratchpad>/verify.lua: installs the edit helper (non-Archivable StringValue ServerStorage.DevTools.
AuditServerEditLib) and checks every live checksum this session depends on (pushed scripts at their after value,
scripts about to be pushed at their before value, the server SecurityConfig not there yet, the Audit/Server specs)."""
import os, re, importlib.util
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = "/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/933a5989-e70f-4325-a4b1-a40ffe02880c/scratchpad"
chunks = {}
for name in os.listdir(OUT):
    if name.startswith("batch_") and name[6] in "ABCDE":
        chunks[name] = open(os.path.join(OUT, name), encoding="utf-8").read()
expect = {}
for name in sorted(chunks):
    for m in re.finditer(r'^\{ "([^"]+)", (\d+), (\d+), \{$', chunks[name], re.M):
        expect.setdefault(m.group(1), int(m.group(2)))  # first (earliest) before value per script
def cs(b):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h
S = "ServerScriptService.Server.Services."
live = {S + "DataService.ProfileSchema": 1394511548, S + "AdminService.Commands.resetdata": 1623158429,
        "ServerStorage.Tests.Admin.DataCommands.spec": 1543507257, "ServerStorage.Tests.Data.ProfileSchema.spec": 1408504738,
        "ServerStorage.Tests.Data.Migrations.spec": 975341186}
for k, v in live.items():
    expect.setdefault(k, v)
expect["ReplicatedStorage.Shared.Config.SecurityConfig"] = cs(open(os.path.join(ROOT, "pull/ReplicatedStorage.Shared.Config.SecurityConfig.lua"), "rb").read())
lib = open(os.path.join(ROOT, "tools/editlib.lua"), encoding="utf-8").read()
lines = [
    "local SS = game:GetService(\"ServerStorage\")",
    "local lib = SS.DevTools:FindFirstChild(\"AuditServerEditLib\") or Instance.new(\"StringValue\")",
    "lib.Name = \"AuditServerEditLib\"",
    "lib.Archivable = false",
    "lib.Value = [===[",
    lib.rstrip("\n"),
    "]===]",
    "lib.Parent = SS.DevTools",
    "local H = loadstring(lib.Value)()",
    "local expect = {",
]
for k in sorted(expect):
    lines.append(f"\t{{ \"{k}\", {expect[k]} }},")
lines += [
    "}",
    "local bad = {}",
    "for _, e in expect do",
    "\tlocal inst = H.resolve(e[1])",
    "\tlocal got: any = if inst ~= nil then H.sum((inst :: any).Source) else \"missing\"",
    "\tif got ~= e[2] then",
    "\t\ttable.insert(bad, e[1] .. \" \" .. tostring(got) .. \" (want \" .. e[2] .. \")\")",
    "\tend",
    "end",
    "local server = H.resolve(\"ServerScriptService.Server.Services.SecurityService.SecurityConfig\")",
    "local specs = {}",
    "for _, n in { \"UnknownIds\", \"ResetData\", \"ProfileLoad\" } do",
    "\tlocal s = H.resolve(\"ServerStorage.Tests.Audit.Server.\" .. n .. \".spec\")",
    "\ttable.insert(specs, n .. \"=\" .. (if s ~= nil then tostring(H.sum((s :: any).Source)) else \"missing\"))",
    "end",
    "return string.format(\"%d checked, %d off%s\\nserver SecurityConfig: %s\\nspecs: %s\", #expect, #bad, if #bad > 0 then \":\\n\" .. table.concat(bad, \"\\n\") else \"\", if server then \"EXISTS\" else \"absent\", table.concat(specs, \" \"))",
]
open(os.path.join(OUT, "verify.lua"), "w", encoding="utf-8").write("\n".join(lines) + "\n")
print(len(expect), "checks;", len("\n".join(lines)), "bytes")
