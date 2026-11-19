local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerScriptService.Server.Services.SecurityService.SecurityConfig", 3214780504, 3778025639, {
	{ [==[⇥⇥⇥⇥.. "cause this.",
⇥⇥⇥-- (audit 2026-11-13, round 5: server_meta#41) true: each real kick also leaves a small record, kept apart from the
⇥⇥⇥-- profile in the RecordStore DataStore (key = the UserId): { Total = kicks ever, Kicks = the newest RecordCap of
⇥⇥⇥-- { At = unix time, Category = the top category } }. No ban: nothing reads it to refuse a join. false (the
⇥⇥⇥-- default, today) = no record. On: a data-deletion request must erase this key too.
⇥⇥⇥Record = false,
⇥⇥⇥RecordStore = "InkwaveKicks",
⇥⇥⇥RecordCap = 20,
⇥⇥},
]==], [==[⇥⇥⇥⇥.. "cause this.",
⇥⇥},
]==] },
	{ [==[⇥⇥Kick: {
⇥⇥⇥Enabled: boolean,
⇥⇥⇥Message: string,
⇥⇥⇥Record: boolean?, -- (audit 2026-11-13, round 5: server_meta#41) a small record per real kick (see the value)
⇥⇥⇥RecordStore: string?,
⇥⇥⇥RecordCap: number?,
⇥⇥},
]==], [==[⇥⇥Kick: { Enabled: boolean, Message: string },
]==] },
} },
{ "ServerScriptService.Server.Services.SecurityService", 3107277560, 565121721, {
	{ [==[⇥⇥⇥log:Warn("kick of %s failed: %s", describe(player), tostring(problem))
⇥⇥end
⇥end)
⇥-- (audit 2026-11-13, round 5: server_meta#41) Actions.Kick.Record: a small record of this real kick (time, top category),
⇥-- kept apart from the profile, in its own task; no ban (nothing reads it to refuse a join)
⇥local kickPolicy = policy.Actions.Kick
⇥local userId = userIdOf(player)
⇥if kickPolicy.Record == true and userId ~= nil then
⇥⇥local id: number = userId
⇥⇥local top = snapshot.Top[1]
⇥⇥local entry: KickEntry = { At = os.time(), Category = if top ~= nil then top.Category else "Unknown" }
⇥⇥local storeName = kickPolicy.RecordStore or "InkwaveKicks"
⇥⇥local cap = kickPolicy.RecordCap or 20
⇥⇥task.spawn(function()
⇥⇥⇥local ok, problem = pcall(effects.RecordKick, id, entry, storeName, cap)
⇥⇥⇥if not ok then
⇥⇥⇥⇥log:Warn("kick record of %s failed: %s", describe(player), tostring(problem))
⇥⇥⇥end
⇥⇥end)
⇥end
end
]==], [==[⇥⇥⇥log:Warn("kick of %s failed: %s", describe(player), tostring(problem))
⇥⇥end
⇥end)
end
]==] },
	{ [==[⇥⇥Kick = realKick,
⇥⇥IsAdmin = askAuthorizer,
⇥⇥RecordKick = realRecordKick, -- (audit 2026-11-13, round 5: server_meta#41)
⇥}
end
]==], [==[⇥⇥Kick = realKick,
⇥⇥IsAdmin = askAuthorizer,
⇥}
end
]==] },
	{ [==[⇥RobloxEvents.kick(player, "Security") -- (audit 2026-11-13, rules + scale)
⇥player:Kick(message)
end

-- (audit 2026-11-13, round 5: server_meta#41) The real kick record: one UpdateAsync on the record store (key = the UserId; the
-- value SecurityService.appendKick's), apart from the profile (a new profile field is a schema version bump for every
-- player). It runs only after a real kick, which never happens in Studio. Three tries; the last error is raised.
local function realRecordKick(userId: number, entry: KickEntry, storeName: string, cap: number)
⇥local store = game:GetService("DataStoreService"):GetDataStore(storeName)
⇥local problem: any = nil
⇥for attempt = 1, 3 do
⇥⇥local ok, err = pcall(function()
⇥⇥⇥store:UpdateAsync(tostring(userId), function(old: any): any
⇥⇥⇥⇥return SecurityService.appendKick(old, entry, cap)
⇥⇥⇥end)
⇥⇥end)
⇥⇥if ok then
⇥⇥⇥return
⇥⇥end
⇥⇥problem = err
⇥⇥if attempt < 3 then
⇥⇥⇥task.wait(2 * attempt)
⇥⇥end
⇥end
⇥error(problem, 0)
end
]==], [==[⇥RobloxEvents.kick(player, "Security") -- (audit 2026-11-13, rules + scale)
⇥player:Kick(message)
end
]==] },
	{ [==[⇥Telemetry = Signal.new() :: Signal<string, { [string]: any }>,
}

-- (audit 2026-11-13, round 5: server_meta#41) The stored kick record after one more kick: { Total = kicks ever, Kicks = the
-- newest `cap` of { At, Category }, oldest first }. Rows it can't read are dropped; anything else unreadable starts
-- over. Pure: the record store's UpdateAsync transform, and the spec's.
function SecurityService.appendKick(old: any, entry: KickEntry, cap: number): KickRecord
⇥local kicks: { KickEntry } = {}
⇥local total = 0
⇥if type(old) == "table" then
⇥⇥local stored = old.Total
⇥⇥if type(stored) == "number" and stored == stored and stored >= 0 and stored < math.huge then
⇥⇥⇥total = math.floor(stored)
⇥⇥end
⇥⇥if type(old.Kicks) == "table" then
⇥⇥⇥for _, row in old.Kicks do
⇥⇥⇥⇥if type(row) == "table" and type(row.At) == "number" and type(row.Category) == "string" then
⇥⇥⇥⇥⇥table.insert(kicks, { At = row.At, Category = string.sub(row.Category, 1, MAX_CATEGORY_LENGTH) })
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end
⇥end
⇥total = math.max(total, #kicks)
⇥table.insert(kicks, { At = entry.At, Category = string.sub(entry.Category, 1, MAX_CATEGORY_LENGTH) })
⇥while #kicks > math.max(1, math.floor(cap)) do
⇥⇥table.remove(kicks, 1)
⇥end
⇥return { Total = total + 1, Kicks = kicks }
end
]==], [==[⇥Telemetry = Signal.new() :: Signal<string, { [string]: any }>,
}
]==] },
	{ [==[⇥IsAdmin: (player: Player) -> boolean,
⇥RecordKick: (userId: number, entry: KickEntry, storeName: string, cap: number) -> (), -- (audit 2026-11-13, round 5: server_meta#41)
}
]==], [==[⇥IsAdmin: (player: Player) -> boolean,
}
]==] },
	{ [==[-- (audit 2026-11-13, round 5: server_meta#41) one kick in the record, and the stored record (SecurityService.appendKick)
export type KickEntry = { At: number, Category: string }
export type KickRecord = { Total: number, Kicks: { KickEntry } }

export type Effects = {
]==], [==[export type Effects = {
]==] },
	{ [==[⇥⇥:SetEffects(effects?)                                          -- specs: clock, studio, ping, kick, IsAdmin,
⇥⇥                                                                  RecordKick (audit 2026-11-13, round 5: server_meta#41)
⇥⇥SecurityService.appendKick(old, entry, cap) -> KickRecord        -- (audit 2026-11-13, round 5: server_meta#41) pure
]==], [==[⇥⇥:SetEffects(effects?)                                          -- specs: clock, studio, ping, kick, IsAdmin
]==] },
	{ [==[⇥⇥Kick      Player:Kick(Actions.Kick.Message), live servers only
⇥⇥          (audit 2026-11-13, round 5: server_meta#41) with Actions.Kick.Record on, each real kick also leaves a
⇥⇥          small record apart from the profile (the RecordKick effect: Total + the newest RecordCap
⇥⇥          { At, Category } in the RecordStore DataStore, key = the UserId). No ban: nothing reads it.
]==], [==[⇥⇥Kick      Player:Kick(Actions.Kick.Message), live servers only
]==] },
} },
}
for _, j in jobs do
	local r = H.splice(j[1], j[2], j[4], false)
	local want = "-> " .. tostring(j[3])
	assert(string.sub(r, -#want) == want, "unexpected: " .. r)
end
for _, j in jobs do
	table.insert(out, H.splice(j[1], j[2], j[4], true))
end
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "KickRecord.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("KickRecord.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
