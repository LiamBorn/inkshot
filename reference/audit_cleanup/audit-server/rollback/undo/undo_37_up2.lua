local dt = game:GetService("ServerStorage").DevTools
local v = dt:FindFirstChild("AuditServerUpload_undo_37")
if v == nil then v = Instance.new("StringValue"); v.Name = "AuditServerUpload_undo_37"; v.Archivable = false; v.Parent = dt end
local piece = [=[
25, {
	{ [==[local BotNames = require(ServerScriptService.Server.Bots.BotNames) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local BotNames = require(ReplicatedStorage.Shared.Config.BotNames)
]==] },
} },
{ "ServerStorage.Tests.Maps.BaseFields.spec", 2682975357, 3573978992, {
	{ [==[local MapValidator = require(ServerStorage.DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapValidator = require(ReplicatedStorage.Shared.Maps.MapValidator)
]==] },
} },
{ "ServerStorage.Tests.Maps.MapValidator.spec", 2555311608, 3003264911, {
	{ [==[local MapValidator = require(game:GetService("ServerStorage").DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapValidator = require(ReplicatedStorage.Shared.Maps.MapValidator)
]==] },
} },
{ "ServerStorage.Tests.Maps.StarterArenas.spec", 2754942894, 3710122247, {
	{ [==[local MapValidator = require(ServerStorage.DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapValidator = require(ReplicatedStorage.Shared.Maps.MapValidator)
]==] },
} },
{ "ServerStorage.Tests.Maps.TidewaterPlaza.spec", 3016501230, 1608043993, {
	{ [==[local MapValidator = require(ServerStorage.DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapValidator = require(ReplicatedStorage.Shared.Maps.MapValidator)
]==] },
} },
{ "ServerStorage.Tests.Match.FlagBases.spec", 3866910194, 2648412950, {
	{ [==[local FlagConfig = require(ServerScriptService.Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagConfig = require(ReplicatedStorage.Shared.Objectives.FlagConfig)
]==] },
} },
{ "ServerStorage.Tests.MatchEnd.Top3Spots.spec", 752782928, 1916698181, {
	{ [==[local StructureRules = require(ServerStorage.DevTools.MapValidator.StructureRules) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local StructureRules = require(ReplicatedStorage.Shared.Maps.MapValidator.StructureRules)
]==] },
	{ [==[local Context = require(ServerStorage.DevTools.MapValidator.Context) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Context = require(ReplicatedStorage.Shared.Maps.MapValidator.Context)
]==] },
	{ [==[local MapValidator = require(ServerStorage.DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapValidator = require(ReplicatedStorage.Shared.Maps.MapValidator)
]==] },
} },
{ "ServerStorage.Tests.Missions.MissionsRules.spec", 499996089, 2824657089, {
	{ [==[local MissionsStore = require(game:GetService("ServerScriptService").Server.Services.MissionsService.MissionsStore) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MissionsStore = require(Missions.MissionsStore)
]==] },
	{ [==[local MissionsRules = require(game:GetService("ServerScriptService").Server.Services.MissionsService.MissionsRules) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MissionsRules = require(Missions.MissionsRules)
]==] },
	{ [==[local MissionsDraw = require(game:GetService("ServerScriptService").Server.Services.MissionsService.MissionsDraw) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MissionsDraw = require(Missions.MissionsDraw)
]==] },
} },
{ "ServerStorage.Tests.Missions.MissionsService.spec", 3746725501, 834692189, {
	{ [==[local MissionsStore = require(ServerScriptService.Server.Services.MissionsService.MissionsStore) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MissionsStore = require(ReplicatedStorage.Shared.Missions.MissionsStore)
]==] },
	{ [==[local MissionsDraw = require(ServerScriptService.Server.Services.MissionsService.MissionsDraw) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MissionsDraw = require(ReplicatedStorage.Shared.Missions.MissionsDraw)
]==] },
} },
{ "ServerStorage.Tests.Modes.CaptureTheFlag.CaptureTheFlagMatchFlow.spec", 1082514042, 4063982574, {
	{ [==[local FlagRules = require(ServerScriptService.Server.Services.ObjectiveService.FlagRules) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagRules = require(ReplicatedStorage.Shared.Objectives.FlagRules)
]==] },
} },
{ "ServerStorage.Tests.Modes.CaptureTheFlag.Integration.CaptureTheFlagLive.spec", 3938914534, 1242986048, {
	{ [==[local FlagConfig = require(ServerScriptService.Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagConfig = require(ReplicatedStorage.Shared.Objectives.FlagConfig)
]==] },
} },
{ "ServerStorage.Tests.Modes.GunGame.GunGameMatchFlow.spec", 1924480976, 2315809135, {
	{ [==[local GunGameConfig = require(ServerScriptService.Server.Modes.GunGameMode.GunGameConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local GunGameConfig = require(ReplicatedStorage.Shared.Config.GunGameConfig)
]==] },
} },
{ "ServerStorage.Tests.Modes.GunGame.GunGameRules.spec", 4248691521, 1782604946, {
	{ [==[local GunGameConfig = require(ServerScriptService.Server.Modes.GunGameMode.GunGameConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local GunGameConfig = require(ReplicatedStorage.Shared.Config.GunGameConfig)
]==] },
} },
{ "ServerStorage.Tests.Modes.GunGame.Integration.GunGameLive.spec", 2586877305, 903618630, {
	{ [==[local GunGameConfig = require(ServerScriptService.Server.Modes.GunGameMode.GunGameConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local GunGameConfig = require(ReplicatedStorage.Shared.Config.GunGameConfig)
]==] },
} },
{ "ServerStorage.Tests.Movement.LagStalls.spec", 725121734, 1212669970, {
	{ [==[local FlagRules = require(ServerScriptService.Server.Services.ObjectiveService.FlagRules) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagRules = require(ReplicatedStorage.Shared.Objectives.FlagRules)
]==] },
} },
{ "ServerStorage.Tests.Objectives.FlagRules.spec", 2616001068, 1079703142, {
	{ [==[local FlagRules = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagRules) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagRules = require(ReplicatedStorage.Shared.Objectives.FlagRules)
]==] },
	{ [==[local FlagConfig = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagConfig = require(ReplicatedStorage.Shared.Objectives.FlagConfig)
]==] },
} },
{ "ServerStorage.Tests.Objectives.FlagSetup.spec", 1857776884, 402072122, {
	{ [==[local FlagConfig = require(ServerScriptService.Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagConfig = require(ReplicatedStorage.Shared.Objectives.FlagConfig)
]==] },
} },
{ "ServerStorage.Tests.Paint.TidewaterPlaza.spec", 994113641, 703326131, {
	{ [==[⇥⇥-- (audit 2026-11-13, round 4: shared#37) server only: the map validator is a dev tool now (ServerStorage.DevTools); before, a missing
⇥⇥-- validator silently skipped this cross-check
⇥⇥local devTools = game:GetService("ServerStorage"):FindFirstChild("DevTools")
⇥⇥local validatorModule = devTools and devTools:FindFirstChild("MapValidator")
]==], [==[⇥⇥local shared = ReplicatedStorage:FindFirstChild("Shared")
⇥⇥local mapsFolder = shared and shared:FindFirstChild("Maps")
⇥⇥local validatorModule = mapsFolder and mapsFolder:FindFirstChild("MapValidator")
]==] },
} },
{ "ServerStorage.Tests.QA.Regression.DodgeRollReequip.spec", 3383627280, 3673930020, {
	{ [==[local BotUse = require(game:GetService("ServerScriptService").Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local BotUse = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.BotUse)
]==] },
} },
{ "ServerStorage.Tests.QA.Scenario.ModeEdges.spec", 3561650350, 575692129, {
	{ [==[local GunGameConfig = require(ServerScriptService.Server.Modes.GunGameMode.GunGameConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local GunGameConfig = require(ReplicatedStorage.Shared.Config.GunGameConfig)
]==] },
} },
{ "ServerStorage.Tests.Ranked.Glicko2.spec", 1438484470, 3171115009, {
	{ [==[local Glicko2 = require(game:GetService("ServerScriptService").Server.Services.RankedService.Glicko2) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Glicko2 = require(ReplicatedStorage.Shared.Ranked.Glicko2)
]==] },
} },
{ "ServerStorage.Tests.Ranked.Placement.spec", 435699042, 236477404, {
	{ [==[local Season = require(game:GetService("ServerScriptService").Server.Services.RankedService.Season) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Season = require(ReplicatedStorage.Shared.Ranked.Season)
]==] },
	{ [==[local Placement = require(game:GetService("ServerScriptService").Server.Services.RankedService.Placement) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Placement = require(ReplicatedStorage.Shared.Ranked.Placement)
]==] },
} },
{ "ServerStorage.Tests.Ranked.QueueRules.spec", 115385113, 3701715650, {
	{ [==[local Search = require(game:GetService("ServerScriptService").Server.Services.RankedService.Search) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Search = require(ReplicatedStorage.Shared.Ranked.Search)
]==] },
	{ [==[local Penalty = require(game:GetService("ServerScriptService").Server.Services.RankedService.Penalty) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Penalty = require(ReplicatedStorage.Shared.Ranked.Penalty)
]==] },
	{ [==[local PartyRules = require(game:GetService("ServerScriptService").Server.Services.RankedService.PartyRules) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local PartyRules = require(ReplicatedStorage.Shared.Ranked.PartyRules)
]==] },
} },
{ "ServerStorage.Tests.Ranked.RankedFormer.spec", 2756522278, 2934077755, {
	{ [==[local Search = require(ServerScriptService.Server.Services.RankedService.Search) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Search = require(ReplicatedStorage.Shared.Ranked.Search)
]==] },
} },
{ "ServerStorage.Tests.Ranked.TeamRating.spec", 2776032068, 1347169923, {
	{ [==[local TeamRating = require(game:GetService("ServerScriptService").Server.Services.RankedService.TeamRating) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local TeamRating = require(ReplicatedStorage.Shared.Ranked.TeamRating)
]==] },
} },
{ "ServerStorage.Tests.Weapons.Archetypes.ArchetypeConfig.spec", 4096078888, 4051162140, {
	{ [==[local BotUse = require(ServerScriptService.Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local BotUse = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.BotUse)
]==] },
} },
{ "ServerStorage.Tests.Weapons.Archetypes.Integration.ArchetypesLive.spec", 1529076554, 1203069378, {
	{ [==[local BotUse = require(ServerScriptService.Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local BotUse = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.BotUse)
]==] },
} },
{ "ServerStorage.Tests.Weapons.Integration.ArsenalLive.spec", 2983064512, 2093299732, {
	{ [==[local BotUse = require(game:GetService("ServerScriptService").Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local BotUse = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.BotUse)
]==] },
} },
{ "ServerStorage.Tests.Weapons.Playtest.RangeProbe.spec", 582970240, 2060755926, {
	{ [==[local BotUse = require(ServerScriptService.Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local BotUse = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.BotUse)
]==] },
} },
{ "ServerStorage.Tests.Weapons.WeaponRange.spec", 20731851, 1981123487, {
	{ [==[local BotUse = require(game:GetService("ServerScriptService").Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local BotUse = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.BotUse)
]==] },
} },
}
local movedJobsNew = {
{ "ServerScriptService.Server.Bots.BotNames", 3240841102, 3798740645, {
	{ [==[local Immutable = require(game:GetService("ReplicatedStorage").Shared.Core.Immutable) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Immutable = require(script.Parent.Parent.Core.Immutable)
]==] },
} },
{ "ServerStorage.DevTools.MapReachability", 194362247, 4094247855, {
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
{ "ServerStorage.DevTools.MapValidator.BaseFieldRules", 2394608083, 218755017, {
	{ [==[local BaseFields = require(ReplicatedStorage.Shared.Maps.BaseFields) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local BaseFields = require(script.Parent.Parent.BaseFields)
]==] },
	{ [==[local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapQuery = require(script.Parent.Parent.MapQuery)
]==] },
	{ [==[local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapConventions = require(script.Parent.Parent.MapConventions)]=]
v.Value ..= piece
return string.format("piece 2/4: %d bytes, total %d", #piece, #v.Value)
