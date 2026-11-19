#!/usr/bin/env python3
"""Draft R6G (round 5, ROUND5.md "audit-server" item 3): server_meta #41, a capped kick record (time, category; no bans),
behind a switch, default OFF (today).

findings/server_meta.md #41 (SecurityService 292-324): the only hard consequence is a kick, with no saved record: a rejoin
starts at zero and nobody can later count kicks ("Save a small case record per kick"). SecurityConfig.Actions.Kick.Record
= false keeps today's rule (no record). true: each REAL kick (a live server with kicks enabled; Studio never kicks, so it
never records) also writes one small record through a new RecordKick effect, in its own task: the RecordStore DataStore
("InkwaveKicks", key = the UserId) holds { Total = kicks ever, Kicks = the newest RecordCap (20) of { At = unix time,
Category = the snapshot's top category } } (SecurityService.appendKick, pure: UpdateAsync's transform and the spec's).
No ban: nothing reads it to refuse a join. Three tries; a failure is logged and never touches the kick.

Not in the profile, as ROUND5.md put it: ProfileSchema's rule since 2026-11-06 is "a new top-level field = a version bump
+ a step", for EVERY profile, which can't sit behind a default-off switch, and a code rollback would then refuse the
bumped profiles (FutureVersion). Its own store needs no schema change and survives resetdata. The user owes, if they turn
it on: a data-deletion request must erase this key too. Spec Audit/Server/KickRecord (Edit mode; the effects are spies).
Bases: SecurityConfig / SecurityService = after/ (earlier rounds).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r6g_kickrecord.py
"""

NAME = "R6G"
S = "ServerScriptService.Server.Services."
NOTE = "(audit 2026-11-13, round 5: server_meta#41)"

JOBS = [
    (S + "SecurityService.SecurityConfig", "after", [
        ("⇥⇥Kick: { Enabled: boolean, Message: string },\n",
         "⇥⇥Kick: {\n"
         "⇥⇥⇥Enabled: boolean,\n"
         "⇥⇥⇥Message: string,\n"
         f"⇥⇥⇥Record: boolean?, -- {NOTE} a small record per real kick (see the value)\n"
         "⇥⇥⇥RecordStore: string?,\n"
         "⇥⇥⇥RecordCap: number?,\n"
         "⇥⇥},\n"),
        ("⇥⇥⇥⇥.. \"cause this.\",\n⇥⇥},\n",
         "⇥⇥⇥⇥.. \"cause this.\",\n"
         f"⇥⇥⇥-- {NOTE} true: each real kick also leaves a small record, kept apart from the\n"
         "⇥⇥⇥-- profile in the RecordStore DataStore (key = the UserId): { Total = kicks ever, Kicks = the newest RecordCap of\n"
         "⇥⇥⇥-- { At = unix time, Category = the top category } }. No ban: nothing reads it to refuse a join. false (the\n"
         "⇥⇥⇥-- default, today) = no record. On: a data-deletion request must erase this key too.\n"
         "⇥⇥⇥Record = false,\n"
         "⇥⇥⇥RecordStore = \"InkwaveKicks\",\n"
         "⇥⇥⇥RecordCap = 20,\n"
         "⇥⇥},\n"),
    ]),
    (S + "SecurityService", "after", [
        ("⇥⇥Kick      Player:Kick(Actions.Kick.Message), live servers only\n",
         "⇥⇥Kick      Player:Kick(Actions.Kick.Message), live servers only\n"
         f"⇥⇥          {NOTE} with Actions.Kick.Record on, each real kick also leaves a\n"
         "⇥⇥          small record apart from the profile (the RecordKick effect: Total + the newest RecordCap\n"
         "⇥⇥          { At, Category } in the RecordStore DataStore, key = the UserId). No ban: nothing reads it.\n"),
        ("⇥⇥:SetEffects(effects?)                                          -- specs: clock, studio, ping, kick, IsAdmin\n",
         "⇥⇥:SetEffects(effects?)                                          -- specs: clock, studio, ping, kick, IsAdmin,\n"
         f"⇥⇥                                                                  RecordKick {NOTE}\n"
         f"⇥⇥SecurityService.appendKick(old, entry, cap) -> KickRecord        -- {NOTE} pure\n"),
        ("export type Effects = {\n",
         f"-- {NOTE} one kick in the record, and the stored record (SecurityService.appendKick)\n"
         "export type KickEntry = { At: number, Category: string }\n"
         "export type KickRecord = { Total: number, Kicks: { KickEntry } }\n"
         "\n"
         "export type Effects = {\n"),
        ("⇥IsAdmin: (player: Player) -> boolean,\n}\n",
         "⇥IsAdmin: (player: Player) -> boolean,\n"
         f"⇥RecordKick: (userId: number, entry: KickEntry, storeName: string, cap: number) -> (), -- {NOTE}\n"
         "}\n"),
        ("⇥Telemetry = Signal.new() :: Signal<string, { [string]: any }>,\n}\n",
         "⇥Telemetry = Signal.new() :: Signal<string, { [string]: any }>,\n}\n"
         "\n"
         "-- " + NOTE + " The stored kick record after one more kick: { Total = kicks ever, Kicks = the\n"
         "-- newest `cap` of { At, Category }, oldest first }. Rows it can't read are dropped; anything else unreadable starts\n"
         "-- over. Pure: the record store's UpdateAsync transform, and the spec's.\n"
         "function SecurityService.appendKick(old: any, entry: KickEntry, cap: number): KickRecord\n"
         "⇥local kicks: { KickEntry } = {}\n"
         "⇥local total = 0\n"
         "⇥if type(old) == \"table\" then\n"
         "⇥⇥local stored = old.Total\n"
         "⇥⇥if type(stored) == \"number\" and stored == stored and stored >= 0 and stored < math.huge then\n"
         "⇥⇥⇥total = math.floor(stored)\n"
         "⇥⇥end\n"
         "⇥⇥if type(old.Kicks) == \"table\" then\n"
         "⇥⇥⇥for _, row in old.Kicks do\n"
         "⇥⇥⇥⇥if type(row) == \"table\" and type(row.At) == \"number\" and type(row.Category) == \"string\" then\n"
         "⇥⇥⇥⇥⇥table.insert(kicks, { At = row.At, Category = string.sub(row.Category, 1, MAX_CATEGORY_LENGTH) })\n"
         "⇥⇥⇥⇥end\n"
         "⇥⇥⇥end\n"
         "⇥⇥end\n"
         "⇥end\n"
         "⇥total = math.max(total, #kicks)\n"
         "⇥table.insert(kicks, { At = entry.At, Category = string.sub(entry.Category, 1, MAX_CATEGORY_LENGTH) })\n"
         "⇥while #kicks > math.max(1, math.floor(cap)) do\n"
         "⇥⇥table.remove(kicks, 1)\n"
         "⇥end\n"
         "⇥return { Total = total + 1, Kicks = kicks }\n"
         "end\n"),
        ("⇥RobloxEvents.kick(player, \"Security\") -- (audit 2026-11-13, rules + scale)\n⇥player:Kick(message)\nend\n",
         "⇥RobloxEvents.kick(player, \"Security\") -- (audit 2026-11-13, rules + scale)\n⇥player:Kick(message)\nend\n"
         "\n"
         f"-- {NOTE} The real kick record: one UpdateAsync on the record store (key = the UserId; the\n"
         "-- value SecurityService.appendKick's), apart from the profile (a new profile field is a schema version bump for every\n"
         "-- player). It runs only after a real kick, which never happens in Studio. Three tries; the last error is raised.\n"
         "local function realRecordKick(userId: number, entry: KickEntry, storeName: string, cap: number)\n"
         "⇥local store = game:GetService(\"DataStoreService\"):GetDataStore(storeName)\n"
         "⇥local problem: any = nil\n"
         "⇥for attempt = 1, 3 do\n"
         "⇥⇥local ok, err = pcall(function()\n"
         "⇥⇥⇥store:UpdateAsync(tostring(userId), function(old: any): any\n"
         "⇥⇥⇥⇥return SecurityService.appendKick(old, entry, cap)\n"
         "⇥⇥⇥end)\n"
         "⇥⇥end)\n"
         "⇥⇥if ok then\n"
         "⇥⇥⇥return\n"
         "⇥⇥end\n"
         "⇥⇥problem = err\n"
         "⇥⇥if attempt < 3 then\n"
         "⇥⇥⇥task.wait(2 * attempt)\n"
         "⇥⇥end\n"
         "⇥end\n"
         "⇥error(problem, 0)\n"
         "end\n"),
        ("⇥⇥Kick = realKick,\n⇥⇥IsAdmin = askAuthorizer,\n⇥}\nend\n",
         "⇥⇥Kick = realKick,\n"
         "⇥⇥IsAdmin = askAuthorizer,\n"
         f"⇥⇥RecordKick = realRecordKick, -- {NOTE}\n"
         "⇥}\nend\n"),
        ("⇥⇥⇥log:Warn(\"kick of %s failed: %s\", describe(player), tostring(problem))\n⇥⇥end\n⇥end)\nend\n",
         "⇥⇥⇥log:Warn(\"kick of %s failed: %s\", describe(player), tostring(problem))\n⇥⇥end\n⇥end)\n"
         f"⇥-- {NOTE} Actions.Kick.Record: a small record of this real kick (time, top category),\n"
         "⇥-- kept apart from the profile, in its own task; no ban (nothing reads it to refuse a join)\n"
         "⇥local kickPolicy = policy.Actions.Kick\n"
         "⇥local userId = userIdOf(player)\n"
         "⇥if kickPolicy.Record == true and userId ~= nil then\n"
         "⇥⇥local id: number = userId\n"
         "⇥⇥local top = snapshot.Top[1]\n"
         "⇥⇥local entry: KickEntry = { At = os.time(), Category = if top ~= nil then top.Category else \"Unknown\" }\n"
         "⇥⇥local storeName = kickPolicy.RecordStore or \"InkwaveKicks\"\n"
         "⇥⇥local cap = kickPolicy.RecordCap or 20\n"
         "⇥⇥task.spawn(function()\n"
         "⇥⇥⇥local ok, problem = pcall(effects.RecordKick, id, entry, storeName, cap)\n"
         "⇥⇥⇥if not ok then\n"
         "⇥⇥⇥⇥log:Warn(\"kick record of %s failed: %s\", describe(player), tostring(problem))\n"
         "⇥⇥⇥end\n"
         "⇥⇥end)\n"
         "⇥end\n"
         "end\n"),
    ]),
]

SPEC = '''--!strict
-- Audit/Server (2026-11-13, round 5: server_meta#41): a capped kick record, a rule option whose default keeps today's
-- behaviour (SecurityConfig.Actions.Kick.Record = false: no record). On: each REAL kick (a live server, kicks enabled)
-- also writes one record through the RecordKick effect (its own DataStore, apart from the profile; no ban); a simulated
-- kick (Studio, kicks disabled) never does. SecurityService.appendKick keeps a total and the newest RecordCap kicks.
-- The kick specs are Edit mode only (a playtest's require returns the LIVE service); the effects are spies.

local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local SecurityConfig = require(ServerScriptService.Server.Services.SecurityService.SecurityConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

type Record = { UserId: number, Entry: any, Store: string, Cap: number }

return function(t: TestKit.Context)
⇥t.describe("the kick record (server_meta#41)", function()
⇥⇥t.it("is off today; its store and cap", function()
⇥⇥⇥local kick = SecurityConfig.Actions.Kick :: any
⇥⇥⇥t.expect(kick.Record).toBe(false)
⇥⇥⇥t.expect(kick.RecordStore).toBe("InkwaveKicks")
⇥⇥⇥t.expect(kick.RecordCap >= 1).toBe(true)
⇥⇥end)
⇥end)

⇥if RunService:IsRunning() then
⇥⇥t.skip("the kick record with a fake live server (Edit mode only)", function() end)
⇥⇥return
⇥end

⇥local SecurityService = require(ServerScriptService.Server.Services.SecurityService) :: any

⇥local clock = 1000
⇥local nextUserId = -2000
⇥local kicks: { any } = {}
⇥local records: { Record } = {}
⇥local studio = false

⇥local function fakePlayer(): Player
⇥⇥nextUserId -= 1
⇥⇥return ({ Name = "Fake" .. -nextUserId, UserId = nextUserId } :: any) :: Player
⇥end

⇥-- Six Net.Direction reports two seconds apart: Kick (the SecurityService spec's path).
⇥local function driveToKick(player: Player)
⇥⇥for _ = 1, 3 do
⇥⇥⇥SecurityService:ReportViolation(player, "Net.Direction", "High", "spec")
⇥⇥end
⇥⇥clock += 2
⇥⇥for _ = 1, 3 do
⇥⇥⇥SecurityService:ReportViolation(player, "Net.Direction", "High", "spec")
⇥⇥end
⇥end

⇥t.beforeEach(function()
⇥⇥clock = 1000
⇥⇥studio = false
⇥⇥table.clear(kicks)
⇥⇥table.clear(records)
⇥⇥SecurityService:SetPolicyOverrides(nil)
⇥⇥SecurityService:SetEffects({
⇥⇥⇥Now = function(): number
⇥⇥⇥⇥return clock
⇥⇥⇥end,
⇥⇥⇥IsStudio = function(): boolean
⇥⇥⇥⇥return studio
⇥⇥⇥end,
⇥⇥⇥GetPingMs = function(): number?
⇥⇥⇥⇥return 40
⇥⇥⇥end,
⇥⇥⇥Kick = function(player: Player, _message: string)
⇥⇥⇥⇥table.insert(kicks, player)
⇥⇥⇥end,
⇥⇥⇥RecordKick = function(userId: number, entry: any, store: string, cap: number)
⇥⇥⇥⇥table.insert(records, { UserId = userId, Entry = entry, Store = store, Cap = cap })
⇥⇥⇥end,
⇥⇥})
⇥end)

⇥t.afterEach(function()
⇥⇥SecurityService:SetPolicyOverrides(nil)
⇥⇥SecurityService:SetEffects(nil)
⇥end)

⇥t.describe("SecurityService and the record", function()
⇥⇥t.it("off: a real kick leaves no record (today)", function()
⇥⇥⇥local player = fakePlayer()
⇥⇥⇥driveToKick(player)
⇥⇥⇥t.expect(#kicks).toBe(1)
⇥⇥⇥t.expect(#records).toBe(0)
⇥⇥end)

⇥⇥t.it("on: a real kick leaves one record (time, top category) in its store; a simulated kick none", function()
⇥⇥⇥SecurityService:SetPolicyOverrides({ Actions = { Kick = { Record = true } } })
⇥⇥⇥local player = fakePlayer()
⇥⇥⇥driveToKick(player)
⇥⇥⇥t.expect(#kicks).toBe(1)
⇥⇥⇥t.expect(#records).toBe(1)
⇥⇥⇥local record = records[1]
⇥⇥⇥t.expect(record.UserId).toBe((player :: any).UserId)
⇥⇥⇥t.expect(record.Entry.Category).toBe("Net.Direction")
⇥⇥⇥t.expect(record.Entry.At >= 1700000000).toBe(true) -- unix time, not the service clock
⇥⇥⇥t.expect(record.Store).toBe("InkwaveKicks")
⇥⇥⇥t.expect(record.Cap).toBe((SecurityConfig.Actions.Kick :: any).RecordCap)
⇥⇥⇥-- Studio never kicks, so it never records
⇥⇥⇥studio = true
⇥⇥⇥driveToKick(fakePlayer())
⇥⇥⇥t.expect(#kicks).toBe(1)
⇥⇥⇥t.expect(#records).toBe(1)
⇥⇥⇥-- kicks disabled: simulated, no record
⇥⇥⇥studio = false
⇥⇥⇥SecurityService:SetPolicyOverrides({ Actions = { Kick = { Enabled = false, Record = true } } })
⇥⇥⇥driveToKick(fakePlayer())
⇥⇥⇥t.expect(#kicks).toBe(1)
⇥⇥⇥t.expect(#records).toBe(1)
⇥⇥end)

⇥⇥t.it("a failing record never touches the kick", function()
⇥⇥⇥SecurityService:SetPolicyOverrides({ Actions = { Kick = { Record = true } } })
⇥⇥⇥SecurityService:SetEffects({
⇥⇥⇥⇥Now = function(): number
⇥⇥⇥⇥⇥return clock
⇥⇥⇥⇥end,
⇥⇥⇥⇥IsStudio = function(): boolean
⇥⇥⇥⇥⇥return false
⇥⇥⇥⇥end,
⇥⇥⇥⇥Kick = function(player: Player, _message: string)
⇥⇥⇥⇥⇥table.insert(kicks, player)
⇥⇥⇥⇥end,
⇥⇥⇥⇥RecordKick = function()
⇥⇥⇥⇥⇥error("the store is down")
⇥⇥⇥⇥end,
⇥⇥⇥})
⇥⇥⇥local player = fakePlayer()
⇥⇥⇥driveToKick(player)
⇥⇥⇥t.expect(#kicks).toBe(1)
⇥⇥⇥t.expect(kicks[1]).toBe(player)
⇥⇥end)

⇥⇥t.it("appendKick keeps a total and the newest `cap` kicks, oldest first; it reads what it can", function()
⇥⇥⇥local function entry(at: number, category: string?): any
⇥⇥⇥⇥return { At = at, Category = category or "Net.Direction" }
⇥⇥⇥end
⇥⇥⇥local record = SecurityService.appendKick(nil, entry(1), 3)
⇥⇥⇥t.expect(record).toEqual({ Total = 1, Kicks = { entry(1) } })
⇥⇥⇥for at = 2, 5 do
⇥⇥⇥⇥record = SecurityService.appendKick(record, entry(at), 3)
⇥⇥⇥end
⇥⇥⇥t.expect(record.Total).toBe(5)
⇥⇥⇥t.expect(record.Kicks).toEqual({ entry(3), entry(4), entry(5) })
⇥⇥⇥t.expect(SecurityService.appendKick("not a record", entry(9), 3)).toEqual({ Total = 1, Kicks = { entry(9) } })
⇥⇥⇥local mixed = { Total = 7, Kicks = { { At = "x" }, entry(6, "Weapon.FireRate"), 42 } }
⇥⇥⇥t.expect(SecurityService.appendKick(mixed, entry(8), 3)).toEqual({
⇥⇥⇥⇥Total = 8,
⇥⇥⇥⇥Kicks = { entry(6, "Weapon.FireRate"), entry(8) },
⇥⇥⇥})
⇥⇥⇥local long = SecurityService.appendKick(nil, entry(1, string.rep("x", 500)), 3)
⇥⇥⇥t.expect(#long.Kicks[1].Category).toBe(64)
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "KickRecord.spec", SPEC),
]
