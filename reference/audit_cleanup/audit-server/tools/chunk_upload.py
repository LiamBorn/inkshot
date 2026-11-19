#!/usr/bin/env python3
"""Split a scratchpad batch into checksummed upload chunks: python3 tools/chunk_upload.py batch_37.lua [chunk_bytes]

Writes <scratchpad>/<stem>_up<i>.lua (each appends its piece to the non-Archivable StringValue
ServerStorage.DevTools.AuditServerUpload_<stem>, piece 1 resets it) and <stem>_run.lua (checks the whole text's length
and (h*31+byte) checksum, then runs it with loadstring and returns its result). Pieces never split a UTF-8 character.
"""
import os, sys
SCRATCH = "/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/933a5989-e70f-4325-a4b1-a40ffe02880c/scratchpad"
name = sys.argv[1]
size = int(sys.argv[2]) if len(sys.argv) > 2 else 14000
stem = name[:-4]
data = open(os.path.join(SCRATCH, name), "rb").read()
def cs(b):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h
pieces, at = [], 0
while at < len(data):
    end = min(at + size, len(data))
    while end < len(data) and (data[end] & 0xC0) == 0x80:  # not inside a UTF-8 sequence
        end -= 1
    pieces.append(data[at:end])
    at = end
for i, p in enumerate(pieces, 1):
    text = p.decode("utf-8")
    level = 1
    while ("]" + "=" * level + "]") in text:
        level += 1
    eq = "=" * level
    lua = (f'local dt = game:GetService("ServerStorage").DevTools\n'
           f'local v = dt:FindFirstChild("AuditServerUpload_{stem}")\n'
           f'if v == nil then v = Instance.new("StringValue"); v.Name = "AuditServerUpload_{stem}"; v.Archivable = false; v.Parent = dt end\n'
           + ('v.Value = ""\n' if i == 1 else "")
           + f'local piece = [{eq}[\n{text}]{eq}]\n'
           f'v.Value ..= piece\n'
           f'return string.format("piece {i}/{len(pieces)}: %d bytes, total %d", #piece, #v.Value)\n')
    open(os.path.join(SCRATCH, f"{stem}_up{i}.lua"), "w", encoding="utf-8").write(lua)
run = (f'local v = game:GetService("ServerStorage").DevTools:FindFirstChild("AuditServerUpload_{stem}")\n'
       f'assert(v ~= nil, "nothing uploaded")\n'
       f'local s = v.Value\n'
       f'local h = 0\n'
       f'for k = 1, #s do h = (h * 31 + string.byte(s, k)) % 4294967296 end\n'
       f'assert(#s == {len(data)} and h == {cs(data)}, string.format("upload mismatch: %d bytes %d (want {len(data)} {cs(data)})", #s, h))\n'
       f'local fn, err = loadstring(s)\n'
       f'assert(fn ~= nil, "does not compile: " .. tostring(err))\n'
       f'return fn()\n')
open(os.path.join(SCRATCH, f"{stem}_run.lua"), "w", encoding="utf-8").write(run)
print(f"{len(pieces)} pieces of {name} ({len(data)} bytes, {cs(data)}); run: {stem}_run.lua")
