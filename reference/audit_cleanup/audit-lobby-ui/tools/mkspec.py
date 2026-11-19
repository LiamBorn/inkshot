#!/usr/bin/env python3
"""Emit a Lua snippet that installs a local spec file as ServerStorage.Tests.Audit.Lobby.<Name>.spec.

usage: mkspec.py specs/<Name>.spec.lua
The snippet makes Tests.Audit and Tests.Audit.Lobby when missing (Archivable), creates or updates the ModuleScript
(compile check first), and returns its checksum. Output: push/spec_<Name>.lua
"""
import os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hunks import lua_long, checksum  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main():
    path = sys.argv[1]
    base = os.path.basename(path)
    name = base[: -len(".lua")] if base.endswith(".lua") else base  # e.g. PartyCards.spec
    with open(path, "rb") as f:
        data = f.read()
    text = data.decode("utf-8")
    lines = [
        "local SES = game:GetService(\"ScriptEditorService\")",
        "local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end",
        f"local NAME = {lua_long(name)}",
        f"local SRC = {lua_long(text)}",
        f"if sum(SRC) ~= {checksum(data)} or #SRC ~= {len(data)} then return \"PAYLOAD MISMATCH \" .. sum(SRC) end",
        "local fn, err = loadstring(SRC)",
        "if fn == nil then return \"COMPILE \" .. tostring(err) end",
        "local tests = game.ServerStorage:FindFirstChild(\"Tests\")",
        "local audit = tests:FindFirstChild(\"Audit\")",
        "if audit == nil then audit = Instance.new(\"Folder\") audit.Name = \"Audit\" audit.Archivable = true audit.Parent = tests end",
        "local lobby = audit:FindFirstChild(\"Lobby\")",
        "if lobby == nil then lobby = Instance.new(\"Folder\") lobby.Name = \"Lobby\" lobby.Archivable = true lobby.Parent = audit end",
        "local m = lobby:FindFirstChild(NAME)",
        "local made = false",
        "if m == nil then m = Instance.new(\"ModuleScript\") m.Name = NAME m.Archivable = true made = true end",
        "if m.Source ~= SRC then if made then m.Source = SRC else SES:UpdateSourceAsync(m, function() return SRC end) end end",
        "m.Parent = lobby",
        "return string.format(\"%s %s bytes=%d sum=%d\", m:GetFullName(), if made then \"created\" else \"updated\", #m.Source, sum(m.Source))",
    ]
    os.makedirs(os.path.join(ROOT, "push"), exist_ok=True)
    out = os.path.join(ROOT, "push", "spec_" + name.replace(".spec", "") + ".lua")
    with open(out, "w") as f:
        f.write("\n".join(lines) + "\n")
    print(f"{name}: {len(data)} bytes, sum {checksum(data)} -> {out} ({os.path.getsize(out)} bytes)")


if __name__ == "__main__":
    main()
