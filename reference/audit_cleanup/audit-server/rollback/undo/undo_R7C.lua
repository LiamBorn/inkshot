local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerStorage.Tests.Data.SingleStore.spec", 1524745888, 1241996077, {
	{ [==[⇥⇥-- (audit 2026-11-13, round 5: R5-14) the switch-gated exception: off by default, and the store is reached only behind the switch
⇥⇥t.it("keeps the kick record off its own store by default", function()
⇥⇥⇥t.expect((SecurityConfig.Actions.Kick :: any).Record).toBe(false)
⇥⇥⇥local security = readSource(ServerScriptService.Server.Services.SecurityService :: ModuleScript) :: string
⇥⇥⇥t.expect(string.find(security, "kickPolicy.Record == true", 1, true) ~= nil).toBe(true)
⇥⇥⇥t.expect(string.find(security, "local function realRecordKick", 1, true) ~= nil).toBe(true)
⇥⇥end)

⇥⇥t.it("keeps the global exists record in the profile store, under one key that no profile can take", function()
]==], [==[⇥⇥t.it("keeps the global exists record in the profile store, under one key that no profile can take", function()
]==] },
	{ [==[⇥⇥⇥t.expect(seen["ServerScriptService.Server.Services.DataService.RobloxDataStore"]).toEqual({ GetDataStore = 1 })
⇥⇥⇥-- (audit 2026-11-13, round 5: R5-14) and the kick record opens its store in one place only
⇥⇥⇥t.expect(seen["ServerScriptService.Server.Services.SecurityService"]).toEqual({ GetDataStore = 1 })
⇥⇥end)
]==], [==[⇥⇥⇥t.expect(seen["ServerScriptService.Server.Services.DataService.RobloxDataStore"]).toEqual({ GetDataStore = 1 })
⇥⇥end)
]==] },
	{ [==[⇥⇥t.it("opens DataStores only in the profile store adapter and the switched-off ranked and kick record stores", function()
]==], [==[⇥⇥t.it("opens DataStores only in the profile store adapter and the switched-off ranked store", function()
]==] },
	{ [==[⇥["ServerScriptService.Server.Services.RankedService"] = { GetDataStore = true, GetOrderedDataStore = true },
⇥-- (audit 2026-11-13, round 5: R5-14) the kick record's own store, behind SecurityConfig.Actions.Kick.Record (false)
⇥["ServerScriptService.Server.Services.SecurityService"] = { GetDataStore = true },
}
]==], [==[⇥["ServerScriptService.Server.Services.RankedService"] = { GetDataStore = true, GetOrderedDataStore = true },
}
]==] },
	{ [==[local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local DataConfig = require(ServerScriptService.Server.Services.DataService.DataConfig)
local SecurityConfig = require(ServerScriptService.Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-13, round 5: R5-14)
]==], [==[local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local DataConfig = require(ServerScriptService.Server.Services.DataService.DataConfig)
]==] },
	{ [==[⇥store) and RankedService (behind RankedConfig.Storage.UseDataStores, false) may call them. The global
⇥item exists record is a key of that same store.
⇥(audit 2026-11-13, round 5: R5-14) The one other switch-gated exception: SecurityService's kick record store
⇥("InkwaveKicks"), opened lazily only on a real kick while SecurityConfig.Actions.Kick.Record is on (false).
]==], [==[⇥store) and RankedService (behind RankedConfig.Storage.UseDataStores, false) may call them. The global
⇥item exists record is a key of that same store.
]==] },
} },
{ "ServerScriptService.Server.Services.SecurityService", 904683663, 3107277560, {
	{ [==[-- player). It runs only after a real kick, which never happens in Studio. Three tries; the last error is raised.
-- (audit 2026-11-13, round 5: R5-14) The one switch-gated exception to the one-DataStore rule (Tests/Data/SingleStore): this store is
-- opened here only, lazily, after a real kick while SecurityConfig.Actions.Kick.Record is on (false).
]==], [==[-- player). It runs only after a real kick, which never happens in Studio. Three tries; the last error is raised.
]==] },
} },
{ "ServerScriptService.Server.Services.DataService", 2123652451, 3640503002, {
	{ [==[⇥else in the game opens a DataStore while RankedConfig.Storage.UseDataStores is off
⇥(audit 2026-11-13, round 5: R5-14) and SecurityConfig.Actions.Kick.Record is off (its kick record store, opened only on a real kick).
]==], [==[⇥else in the game opens a DataStore while RankedConfig.Storage.UseDataStores is off.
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
return table.concat(out, "\n")
