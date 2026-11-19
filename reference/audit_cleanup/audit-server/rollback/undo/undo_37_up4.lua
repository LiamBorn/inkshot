local dt = game:GetService("ServerStorage").DevTools
local v = dt:FindFirstChild("AuditServerUpload_undo_37")
if v == nil then v = Instance.new("StringValue"); v.Name = "AuditServerUpload_undo_37"; v.Archivable = false; v.Parent = dt end
local piece = [=[
ocal MapPaint = require(script.Parent.Parent.MapPaint)
]==] },
	{ [==[local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapConventions = require(script.Parent.Parent.MapConventions)
]==] },
} },
{ "ReplicatedStorage.Shared.Maps.MapValidator.SpawnRules", 3950763814, 1489101634, {
	{ [==[local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapQuery = require(script.Parent.Parent.MapQuery)
]==] },
	{ [==[local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapGeometry = require(script.Parent.Parent.MapGeometry)
]==] },
	{ [==[local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapConventions = require(script.Parent.Parent.MapConventions)
]==] },
} },
{ "ReplicatedStorage.Shared.Maps.MapValidator.StructureRules", 1077025089, 3598628257, {
	{ [==[local MapConventions = require(game:GetService("ReplicatedStorage").Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapConventions = require(script.Parent.Parent.MapConventions)
]==] },
} },
{ "ReplicatedStorage.Shared.Maps.MapValidator.SymmetryRules", 1362627519, 706586681, {
	{ [==[local MapQuery = require(game:GetService("ReplicatedStorage").Shared.Maps.MapQuery) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapQuery = require(script.Parent.Parent.MapQuery)
]==] },
	{ [==[local MapPaint = require(game:GetService("ReplicatedStorage").Shared.Maps.MapPaint) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapPaint = require(script.Parent.Parent.MapPaint)
]==] },
	{ [==[local MapGeometry = require(game:GetService("ReplicatedStorage").Shared.Maps.MapGeometry) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapGeometry = require(script.Parent.Parent.MapGeometry)
]==] },
	{ [==[local MapConventions = require(game:GetService("ReplicatedStorage").Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapConventions = require(script.Parent.Parent.MapConventions)
]==] },
} },
{ "ReplicatedStorage.Shared.Maps.MapValidator.VolumeRules", 3760485114, 4013596348, {
	{ [==[local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapQuery = require(script.Parent.Parent.MapQuery)
]==] },
	{ [==[local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapGeometry = require(script.Parent.Parent.MapGeometry)
]==] },
	{ [==[local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapConventions = require(script.Parent.Parent.MapConventions)
]==] },
} },
{ "ReplicatedStorage.Shared.Missions.MissionsDraw", 3873546796, 1556350176, {
	{ [==[local QuestDraw = require(game:GetService("ReplicatedStorage").Shared.Quests.QuestDraw) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local QuestDraw = require(script.Parent.Parent.Quests.QuestDraw)
]==] },
	{ [==[local QuestCatalog = require(game:GetService("ReplicatedStorage").Shared.Config.QuestCatalog) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local QuestCatalog = require(script.Parent.Parent.Config.QuestCatalog)
]==] },
	{ [==[local MissionsConfig = require(game:GetService("ReplicatedStorage").Shared.Config.MissionsConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MissionsConfig = require(script.Parent.Parent.Config.MissionsConfig)
]==] },
	{ [==[local ItemCatalog = require(game:GetService("ReplicatedStorage").Shared.Config.ItemCatalog) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local ItemCatalog = require(script.Parent.Parent.Config.ItemCatalog)
]==] },
} },
{ "ReplicatedStorage.Shared.Missions.MissionsRules", 1410300245, 3739079822, {
	{ [==[local MissionsView = require(game:GetService("ReplicatedStorage").Shared.Missions.MissionsView) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MissionsView = require(script.Parent.MissionsView)
]==] },
	{ [==[local MissionsTrack = require(game:GetService("ReplicatedStorage").Shared.Missions.MissionsTrack) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MissionsTrack = require(script.Parent.MissionsTrack)
]==] },
	{ [==[local MissionsDay = require(game:GetService("ReplicatedStorage").Shared.Missions.MissionsDay) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MissionsDay = require(script.Parent.MissionsDay)
]==] },
	{ [==[local QuestWeek = require(game:GetService("ReplicatedStorage").Shared.Quests.QuestWeek) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local QuestWeek = require(script.Parent.Parent.Quests.QuestWeek)
]==] },
	{ [==[local QuestMatch = require(game:GetService("ReplicatedStorage").Shared.Quests.QuestMatch) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local QuestMatch = require(script.Parent.Parent.Quests.QuestMatch)
]==] },
	{ [==[local MissionsConfig = require(game:GetService("ReplicatedStorage").Shared.Config.MissionsConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MissionsConfig = require(script.Parent.Parent.Config.MissionsConfig)
]==] },
} },
{ "ReplicatedStorage.Shared.Ranked.PartyRules", 95164130, 2509405032, {
	{ [==[local Tiers = require(ReplicatedStorage.Shared.Ranked.Tiers) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Tiers = require(script.Parent.Tiers)
]==] },
} },
{ "ReplicatedStorage.Shared.Ranked.Placement", 2028300444, 1821733462, {
	{ [==[local Tiers = require(ReplicatedStorage.Shared.Ranked.Tiers) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Tiers = require(script.Parent.Tiers)
]==] },
} },
{ "ReplicatedStorage.Shared.Weapons.Archetypes.Common.BotUse", 2362628524, 1711836763, {
	{ [==[local SlosherRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.SlosherRules) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local SlosherRules = require(script.Parent.SlosherRules)
]==] },
	{ [==[local RollerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.RollerRules) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local RollerRules = require(script.Parent.RollerRules)
]==] },
	{ [==[local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local ChargerRules = require(script.Parent.ChargerRules)
]==] },
} },
}
local moves = {
	{ "ReplicatedStorage.Shared.Config.BotNames", "ServerScriptService.Server.Bots" },
	{ "ReplicatedStorage.Shared.Config.GunGameConfig", "ServerScriptService.Server.Modes.GunGameMode" },
	{ "ReplicatedStorage.Shared.Maps.MapValidator", "ServerStorage.DevTools" },
	{ "ReplicatedStorage.Shared.Maps.MapReachability", "ServerStorage.DevTools" },
	{ "ReplicatedStorage.Shared.Missions.MissionsDraw", "ServerScriptService.Server.Services.MissionsService" },
	{ "ReplicatedStorage.Shared.Missions.MissionsRules", "ServerScriptService.Server.Services.MissionsService" },
	{ "ReplicatedStorage.Shared.Missions.MissionsStore", "ServerScriptService.Server.Services.MissionsService" },
	{ "ReplicatedStorage.Shared.Modes.Awards", "ServerScriptService.Server.Services.ModeService" },
	{ "ReplicatedStorage.Shared.Objectives.FlagConfig", "ServerScriptService.Server.Services.ObjectiveService" },
	{ "ReplicatedStorage.Shared.Objectives.FlagRules", "ServerScriptService.Server.Services.ObjectiveService" },
	{ "ReplicatedStorage.Shared.Ranked.Glicko2", "ServerScriptService.Server.Services.RankedService" },
	{ "ReplicatedStorage.Shared.Ranked.PartyRules", "ServerScriptService.Server.Services.RankedService" },
	{ "ReplicatedStorage.Shared.Ranked.Penalty", "ServerScriptService.Server.Services.RankedService" },
	{ "ReplicatedStorage.Shared.Ranked.Placement", "ServerScriptService.Server.Services.RankedService" },
	{ "ReplicatedStorage.Shared.Ranked.Search", "ServerScriptService.Server.Services.RankedService" },
	{ "ReplicatedStorage.Shared.Ranked.Season", "ServerScriptService.Server.Services.RankedService" },
	{ "ReplicatedStorage.Shared.Ranked.TeamRating", "ServerScriptService.Server.Services.RankedService" },
	{ "ReplicatedStorage.Shared.Weapons.Archetypes.Common.BotUse", "ServerScriptService.Server.Bots" },
}
for _, list in { readerJobs, movedJobsNew } do
	for _, j in list do
		local r = H.splice(j[1], j[2], j[4], false)
		assert(string.sub(r, -#("-> " .. j[3])) == "-> " .. j[3], "unexpected: " .. r)
	end
end
for _, m in moves do
	local name = string.match(m[1], "([^%.]+)$")
	assert(H.resolve(m[2] .. "." .. name) ~= nil, "not at its new place: " .. m[2] .. "." .. name)
end
if H.resolve("ReplicatedStorage.Shared.Objectives") == nil then
	local folder = Instance.new("Folder")
	folder.Name = "Objectives"
	folder.Parent = H.resolve("ReplicatedStorage.Shared")
	table.insert(out, "recreated ReplicatedStorage.Shared.Objectives")
end
for _, j in readerJobs do
	table.insert(out, H.splice(j[1], j[2], j[4], true))
end
for _, m in moves do
	local name = string.match(m[1], "([^%.]+)$")
	local inst = H.resolve(m[2] .. "." .. name) :: Instance
	inst.Parent = H.resolve(string.match(m[1], "^(.*)%.[^%.]+$"))
	table.insert(out, "moved back " .. inst:GetFullName())
end
for _, j in movedJobsOld do
	table.insert(out, H.splice(j[1], j[2], j[4], true))
end
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "ServerOnlyMoves.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the shared#37 move this spec pinned was reverted; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("ServerOnlyMoves.spec: the shared#37 move was reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
]=]
v.Value ..= piece
return string.format("piece 4/4: %d bytes, total %d", #piece, #v.Value)
