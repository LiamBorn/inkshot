#!/usr/bin/env python3
"""Batch F (2026-11-12 21:2xZ): the existing specs that pinned the old behaviour of fixes already live.

Sources: pulled_2112/<path>.lua (pulled from Studio at 21:22Z with tools/unpull.py, checksums checked).
Writes before/<path>.lua and after/<path>.lua and <scratchpad>/batch_F_specfix.lua (dry-run all, then apply all).
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PULLED = os.path.join(ROOT, "pulled_2112")
SCRATCH = "/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/933a5989-e70f-4325-a4b1-a40ffe02880c/scratchpad"
TAB = "⇥"


def checksum(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h


JOBS = [
    ("ServerStorage.Tests.Admin.AdminService.spec", [
        (r'''⇥⇥⇥t.expect(reply.Data.Command).toBe("ping")
⇥⇥⇥t.expect(h.Runtime:GetAudit():Count()).toBe(0)
⇥⇥end)''', r'''⇥⇥⇥t.expect(reply.Data.Command).toBe("ping")
⇥⇥⇥-- (audit 2026-11-12, D3 / server_meta#11) the refused attempt is audited, marked Refused: nothing ran
⇥⇥⇥local audited = h.Runtime:GetAudit():List()
⇥⇥⇥t.expect(#audited).toBe(1)
⇥⇥⇥t.expect(audited[1].Refused).toBe(true)
⇥⇥⇥t.expect(audited[1].Ok).toBe(false)
⇥⇥end)'''),
        (r'''⇥⇥⇥h.Runtime:Dispatch(h.Admin, "say", {}) -- refused before Run: not audited
⇥⇥⇥local entries = h.Runtime:GetAudit():List()
⇥⇥⇥t.expect(#entries).toBe(1)''', r'''⇥⇥⇥h.Runtime:Dispatch(h.Admin, "say", {}) -- refused before Run: (audit 2026-11-12, server_meta#11) audited as Refused
⇥⇥⇥t.expect(#h.Runtime:GetAudit():List()).toBe(2)
⇥⇥⇥local entries: { any } = {}
⇥⇥⇥for _, entry in h.Runtime:GetAudit():List() do
⇥⇥⇥⇥if entry.Refused == true then
⇥⇥⇥⇥⇥t.expect(entry.Ok).toBe(false)
⇥⇥⇥⇥⇥t.expect(entry.Command).toBe("say")
⇥⇥⇥⇥else
⇥⇥⇥⇥⇥table.insert(entries, entry)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥t.expect(#entries).toBe(1)'''),
    ]),
    ("ServerStorage.Tests.Admin.FailClosed.spec", [
        (r'''⇥⇥⇥t.expect(s.Touched).toEqual({})
⇥⇥⇥t.expect(s.Runtime:GetAudit():Count()).toBe(0)''', r'''⇥⇥⇥t.expect(s.Touched).toEqual({})
⇥⇥⇥-- (audit 2026-11-12, D3 / server_meta#11) every attempt is audited as refused: none ran
⇥⇥⇥for _, entry in s.Runtime:GetAudit():List() do
⇥⇥⇥⇥t.expect(entry.Refused).toBe(true)
⇥⇥⇥⇥t.expect(entry.Ok).toBe(false)
⇥⇥⇥end'''),
    ]),
    ("ServerStorage.Tests.Admin.ForgedRequests.spec", [
        (r'''⇥⇥t.expect(w.Guest:GetAttribute("IsAdmin")).toBeNil()
⇥⇥t.expect(w.Touched).toEqual({})
⇥⇥t.expect(w.Runtime:GetAudit():Count()).toBe(0)''', r'''⇥⇥t.expect(w.Guest:GetAttribute("IsAdmin")).toBeNil()
⇥⇥t.expect(w.Touched).toEqual({})
⇥⇥-- (audit 2026-11-12, D3 / server_meta#11) every attempt that reached the admin check is audited as refused: none ran
⇥⇥for _, entry in w.Runtime:GetAudit():List() do
⇥⇥⇥t.expect(entry.Refused).toBe(true)
⇥⇥⇥t.expect(entry.Ok).toBe(false)
⇥⇥end'''),
        (r'''⇥⇥⇥end
⇥⇥⇥t.expect(w.Touched).toEqual({})
⇥⇥⇥t.expect(w.Runtime:GetAudit():Count()).toBe(0)''', r'''⇥⇥⇥end
⇥⇥⇥t.expect(w.Touched).toEqual({})
⇥⇥⇥-- (audit 2026-11-12, D3 / server_meta#11) the refused attempts are audited as refused: none ran
⇥⇥⇥for _, entry in w.Runtime:GetAudit():List() do
⇥⇥⇥⇥t.expect(entry.Refused).toBe(true)
⇥⇥⇥⇥t.expect(entry.Ok).toBe(false)
⇥⇥⇥end'''),
    ]),
    ("ServerStorage.Tests.Admin.Hooks.spec", [
        (r'''⇥⇥t.it("has the built-in hooks: admin check and target rule (BeforeRun), audit (AfterRun)", function()
⇥⇥⇥local runtime = build()
⇥⇥⇥t.expect(runtime.Hooks:Count("BeforeRun")).toBe(2)''', r'''⇥⇥t.it("has the built-in hooks: admin check, target rule and ranked lock (BeforeRun), audit (AfterRun)", function()
⇥⇥⇥local runtime = build()
⇥⇥⇥t.expect(runtime.Hooks:Count("BeforeRun")).toBe(3) -- (audit 2026-11-12, D3 / server_meta#8) + the ranked lock'''),
    ]),
    ("ServerStorage.Tests.Data.SessionLock.spec", [
        (r'''⇥⇥⇥local config = { LockWaitMax = 10, LockRetryInterval = 5, SessionLockTimeout = 180, LockRetryFastFor = 0 }''',
         r'''⇥⇥⇥-- (audit 2026-11-12, server_meta#3) LockStealAge 0: these timing cases keep "steal after LockWaitMax" (a healthy
⇥⇥⇥-- lock is never stolen on live settings: Audit/Server/ProfileLoad)
⇥⇥⇥local config = { LockWaitMax = 10, LockRetryInterval = 5, SessionLockTimeout = 180, LockRetryFastFor = 0, LockStealAge = 0 }'''),
        (r'''⇥⇥⇥⇥LockRetryFastFor = 3,
⇥⇥⇥⇥SessionLockTimeout = 180,
⇥⇥⇥}''', r'''⇥⇥⇥⇥LockRetryFastFor = 3,
⇥⇥⇥⇥SessionLockTimeout = 180,
⇥⇥⇥⇥LockStealAge = 0, -- (audit 2026-11-12, server_meta#3) this timing case keeps "steal after LockWaitMax"
⇥⇥⇥}'''),
        (r'''⇥⇥⇥local config = { LockWaitMax = 5, LockRetryInterval = 5, LockRetryFastFor = 0 }''',
         r'''⇥⇥⇥local config = { LockWaitMax = 5, LockRetryInterval = 5, LockRetryFastFor = 0, LockStealAge = 0 } -- (audit 2026-11-12) see above'''),
    ]),
    ("ServerStorage.Tests.Inventory.ConsumableService.spec", [
        (r'''⇥⇥⇥⇥for _, bad in { { Nope = 1 }, { XpBoost = -1 }, { XpBoost = 1000 }, { XpBoost = 1.5 } } do
⇥⇥⇥⇥⇥fresh.Consumables = bad
⇥⇥⇥⇥⇥t.expect((ProfileSchema.validate(fresh))).toBe(false)
⇥⇥⇥⇥end
⇥⇥⇥⇥fresh.Consumables = {}
⇥⇥⇥⇥for _, bad in { { Speed = NOW }, { Xp = -1 }, { Xp = 0.5 }, { Xp = "1" } } do''', r'''⇥⇥⇥⇥-- (audit 2026-11-12, server_meta#1) an item id / boost kind this build doesn't know (a newer build's) is kept,
⇥⇥⇥⇥-- unseen: the view lists known ones only
⇥⇥⇥⇥fresh.Consumables = { Nope = 1 }
⇥⇥⇥⇥fresh.Boosts = { Speed = NOW }
⇥⇥⇥⇥t.expect((ProfileSchema.validate(fresh))).toBe(true)
⇥⇥⇥⇥local hidden: any = ProfileSchema.toView(fresh)
⇥⇥⇥⇥t.expect(hidden.Consumables).toEqual({})
⇥⇥⇥⇥t.expect(hidden.Boosts).toEqual({})
⇥⇥⇥⇥fresh.Boosts = { Xp = NOW + 60 }
⇥⇥⇥⇥for _, bad in { { XpBoost = -1 }, { XpBoost = 1000 }, { XpBoost = 1.5 } } do
⇥⇥⇥⇥⇥fresh.Consumables = bad
⇥⇥⇥⇥⇥t.expect((ProfileSchema.validate(fresh))).toBe(false)
⇥⇥⇥⇥end
⇥⇥⇥⇥fresh.Consumables = {}
⇥⇥⇥⇥for _, bad in { { Xp = -1 }, { Xp = 0.5 }, { Xp = "1" } } do'''),
    ]),
    ("ServerStorage.Tests.Inventory.RequestOpenCrate.spec", [
        (r'''⇥⇥⇥⇥Busy = "Busy",
⇥⇥⇥⇥Error = "Error",
⇥⇥⇥})
⇥⇥end)
⇥end)

⇥t.describe("Open options.Lead", function()''', r'''⇥⇥⇥⇥Busy = "Busy",
⇥⇥⇥⇥Error = "Error",
⇥⇥⇥⇥Restricted = "Restricted", -- (audit 2026-11-12, D5) a paid crate where paid random items are restricted
⇥⇥⇥})
⇥⇥end)
⇥end)

⇥t.describe("Open options.Lead", function()'''),
    ]),
]

lua = [
    "local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()",
    "local APPLY = true",
    "local out = {}",
    "local jobs = {",
]
for path, hunks in JOBS:
    raw = open(os.path.join(PULLED, path + ".lua"), "rb").read()
    src = raw.decode("utf-8")
    assert TAB not in src, path
    before = checksum(raw)
    cur = src
    for i, (old, new) in enumerate(hunks, 1):
        assert "]==]" not in old and "]==]" not in new and not old.startswith("\n") and not new.startswith("\n")
        o, n = old.replace(TAB, "\t"), new.replace(TAB, "\t")
        a = cur.find(o)
        assert a >= 0, f"{path} hunk {i}: not found"
        assert cur.find(o, a + len(o)) < 0, f"{path} hunk {i}: matches twice"
        cur = cur[:a] + n + cur[a + len(o):]
    assert cur.startswith("--!strict")
    out_bytes = cur.encode("utf-8")
    after = checksum(out_bytes)
    for folder, data in (("before", raw), ("after", out_bytes)):
        with open(os.path.join(ROOT, folder, path + ".lua"), "wb") as f:
            f.write(data)
    lua.append(f'{{ "{path}", {before}, {after}, {{')
    for old, new in hunks:
        lua.append(f"\t{{ [==[{old}]==], [==[{new}]==] }},")
    lua.append("} },")
    print(f"{path} {len(raw)} -> {len(out_bytes)} bytes {before} -> {after}")
lua += [
    "}",
    "for _, j in jobs do",
    "\tlocal r = H.splice(j[1], j[2], j[4], false)",
    '\tlocal want = "-> " .. tostring(j[3])',
    '\tassert(string.sub(r, -#want) == want, "unexpected: " .. r)',
    "\tif not APPLY then table.insert(out, r) end",
    "end",
    "if APPLY then",
    "\tfor _, j in jobs do",
    "\t\ttable.insert(out, H.splice(j[1], j[2], j[4], true))",
    "\tend",
    "end",
    'return table.concat(out, "\\n")',
]
text = "\n".join(lua)
with open(os.path.join(SCRATCH, "batch_F_specfix.lua"), "w", encoding="utf-8") as f:
    f.write(text)
print(f"batch_F_specfix.lua {len(text.encode('utf-8'))} bytes")
