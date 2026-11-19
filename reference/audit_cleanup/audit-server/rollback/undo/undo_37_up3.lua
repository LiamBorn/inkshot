local dt = game:GetService("ServerStorage").DevTools
local v = dt:FindFirstChild("AuditServerUpload_undo_37")
if v == nil then v = Instance.new("StringValue"); v.Name = "AuditServerUpload_undo_37"; v.Archivable = false; v.Parent = dt end
local piece = [=[

]==] },
} },
{ "ServerStorage.DevTools.MapValidator.Context", 829453859, 1122554409, {
	{ [==[local MapSpatialIndex = require(ReplicatedStorage.Shared.Maps.MapSpatialIndex) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapSpatialIndex = require(script.Parent.Parent.MapSpatialIndex)
]==] },
	{ [==[local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapQuery = require(script.Parent.Parent.MapQuery)
]==] },
	{ [==[local MapInfo = require(ReplicatedStorage.Shared.Maps.MapInfo) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapInfo = require(script.Parent.Parent.MapInfo)
]==] },
	{ [==[local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapGeometry = require(script.Parent.Parent.MapGeometry)
]==] },
	{ [==[local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapConventions = require(script.Parent.Parent.MapConventions)
]==] },
} },
{ "ServerStorage.DevTools.MapValidator.GeometryRules", 2679634066, 509257088, {
	{ [==[local MapSpatialIndex = require(ReplicatedStorage.Shared.Maps.MapSpatialIndex) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapSpatialIndex = require(script.Parent.Parent.MapSpatialIndex)
]==] },
	{ [==[local MapPaint = require(ReplicatedStorage.Shared.Maps.MapPaint) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapPaint = require(script.Parent.Parent.MapPaint)
]==] },
	{ [==[local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapGeometry = require(script.Parent.Parent.MapGeometry)
]==] },
	{ [==[local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapConventions = require(script.Parent.Parent.MapConventions)
]==] },
} },
{ "ServerStorage.DevTools.MapValidator.GrateRules", 4067175983, 3924859515, {
	{ [==[local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapConventions = require(script.Parent.Parent.MapConventions)
]==] },
} },
{ "ServerStorage.DevTools.MapValidator.PaintRules", 167822717, 359094567, {
	{ [==[local MapPaint = require(ReplicatedStorage.Shared.Maps.MapPaint) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapPaint = require(script.Parent.Parent.MapPaint)
]==] },
	{ [==[local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapConventions = require(script.Parent.Parent.MapConventions)
]==] },
} },
{ "ServerStorage.DevTools.MapValidator.SpawnRules", 3950763814, 1489101634, {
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
{ "ServerStorage.DevTools.MapValidator.StructureRules", 1077025089, 3598628257, {
	{ [==[local MapConventions = require(game:GetService("ReplicatedStorage").Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapConventions = require(script.Parent.Parent.MapConventions)
]==] },
} },
{ "ServerStorage.DevTools.MapValidator.SymmetryRules", 1362627519, 706586681, {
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
{ "ServerStorage.DevTools.MapValidator.VolumeRules", 3760485114, 4013596348, {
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
{ "ServerScriptService.Server.Services.MissionsService.MissionsDraw", 3873546796, 1556350176, {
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
{ "ServerScriptService.Server.Services.MissionsService.MissionsRules", 1410300245, 3739079822, {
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
{ "ServerScriptService.Server.Services.RankedService.PartyRules", 95164130, 2509405032, {
	{ [==[local Tiers = require(ReplicatedStorage.Shared.Ranked.Tiers) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Tiers = require(script.Parent.Tiers)
]==] },
} },
{ "ServerScriptService.Server.Services.RankedService.Placement", 2028300444, 1821733462, {
	{ [==[local Tiers = require(ReplicatedStorage.Shared.Ranked.Tiers) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Tiers = require(script.Parent.Tiers)
]==] },
} },
{ "ServerScriptService.Server.Bots.BotUse", 2362628524, 1711836763, {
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
local movedJobsOld = {
{ "ReplicatedStorage.Shared.Config.BotNames", 3240841102, 3798740645, {
	{ [==[local Immutable = require(game:GetService("ReplicatedStorage").Shared.Core.Immutable) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Immutable = require(script.Parent.Parent.Core.Immutable)
]==] },
} },
{ "ReplicatedStorage.Shared.Maps.MapReachability", 194362247, 4094247855, {
	{ [==[local MapSpatialIndex = require(ReplicatedStorage.Shared.Maps.MapSpatialIndex) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapSpatialIndex = require(script.Parent.MapSpatialIndex)
]==] },
	{ [==[local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapGeometry = require(script.Parent.MapGeometry)
]==] },
	{ [==[local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapConventions = require(script.Parent.MapConventions)
]==] },
} },
{ "ReplicatedStorage.Shared.Maps.MapValidator.BaseFieldRules", 2394608083, 218755017, {
	{ [==[local BaseFields = require(ReplicatedStorage.Shared.Maps.BaseFields) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local BaseFields = require(script.Parent.Parent.BaseFields)
]==] },
	{ [==[local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapQuery = require(script.Parent.Parent.MapQuery)
]==] },
	{ [==[local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapConventions = require(script.Parent.Parent.MapConventions)
]==] },
} },
{ "ReplicatedStorage.Shared.Maps.MapValidator.Context", 829453859, 1122554409, {
	{ [==[local MapSpatialIndex = require(ReplicatedStorage.Shared.Maps.MapSpatialIndex) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapSpatialIndex = require(script.Parent.Parent.MapSpatialIndex)
]==] },
	{ [==[local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapQuery = require(script.Parent.Parent.MapQuery)
]==] },
	{ [==[local MapInfo = require(ReplicatedStorage.Shared.Maps.MapInfo) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapInfo = require(script.Parent.Parent.MapInfo)
]==] },
	{ [==[local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapGeometry = require(script.Parent.Parent.MapGeometry)
]==] },
	{ [==[local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapConventions = require(script.Parent.Parent.MapConventions)
]==] },
} },
{ "ReplicatedStorage.Shared.Maps.MapValidator.GeometryRules", 2679634066, 509257088, {
	{ [==[local MapSpatialIndex = require(ReplicatedStorage.Shared.Maps.MapSpatialIndex) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapSpatialIndex = require(script.Parent.Parent.MapSpatialIndex)
]==] },
	{ [==[local MapPaint = require(ReplicatedStorage.Shared.Maps.MapPaint) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapPaint = require(script.Parent.Parent.MapPaint)
]==] },
	{ [==[local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapGeometry = require(script.Parent.Parent.MapGeometry)
]==] },
	{ [==[local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapConventions = require(script.Parent.Parent.MapConventions)
]==] },
} },
{ "ReplicatedStorage.Shared.Maps.MapValidator.GrateRules", 4067175983, 3924859515, {
	{ [==[local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapConventions = require(script.Parent.Parent.MapConventions)
]==] },
} },
{ "ReplicatedStorage.Shared.Maps.MapValidator.PaintRules", 167822717, 359094567, {
	{ [==[local MapPaint = require(ReplicatedStorage.Shared.Maps.MapPaint) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[l]=]
v.Value ..= piece
return string.format("piece 3/4: %d bytes, total %d", #piece, #v.Value)
