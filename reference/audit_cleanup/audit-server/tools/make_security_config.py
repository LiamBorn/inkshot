#!/usr/bin/env python3
"""Builds after/ServerScriptService.Server.Services.SecurityService.SecurityConfig.lua: the pulled Shared SecurityConfig with
the hunks of tools/hunks/D4_SecurityConfigServer.lua (the Shared original stays as it is, for the lead to remove)."""
import os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
TAB = "⇥"


def checksum(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h


def long_strings(text):
    out, pos = [], 0
    opener = re.compile(r"\[(=*)\[")
    while True:
        m = opener.search(text, pos)
        if not m:
            return out
        close = "]" + m.group(1) + "]"
        end = text.find(close, m.end())
        body = text[m.end():end]
        if body.startswith("\n"):
            body = body[1:]
        out.append(body)
        pos = end + len(close)


hunks = open(os.path.join(ROOT, "tools/hunks/D4_SecurityConfigServer.lua"), encoding="utf-8").read()
body = hunks[hunks.index("return {"):]
strings = long_strings(body)
src = open(os.path.join(ROOT, "pull/ReplicatedStorage.Shared.Config.SecurityConfig.lua"), encoding="utf-8").read()
for i in range(0, len(strings), 2):
    old, new = strings[i].replace(TAB, "\t"), strings[i + 1].replace(TAB, "\t")
    assert src.count(old) == 1, f"hunk {i // 2 + 1}: {src.count(old)} matches"
    src = src.replace(old, new)
data = src.encode("utf-8")
out = os.path.join(ROOT, "after/ServerScriptService.Server.Services.SecurityService.SecurityConfig.lua")
open(out, "wb").write(data)
print(f"SecurityConfig (server copy) {len(data)} bytes {checksum(data)}")
