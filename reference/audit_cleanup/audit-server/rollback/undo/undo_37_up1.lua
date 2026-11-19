local dt = game:GetService("ServerStorage").DevTools
local v = dt:FindFirstChild("AuditServerUpload_undo_37")
if v == nil then v = Instance.new("StringValue"); v.Name = "AuditServerUpload_undo_37"; v.Archivable = false; v.Parent = dt end
v.Value = ""
local piece = [=[
-- audit-server shared #37 rollback (tools/make_batch_37.py): every after-checksum first, then the folder back,
-- the readers back, the modules moved back to their old folders, their own requires back; all or none
local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local readerJobs = {
{ "ServerScriptService.Server.Bots.BotIdentity", 117546391, 1831120983, {
	{ [==[local BotNames = require(game:GetService("ServerScriptService").Server.Bots.BotNames) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local BotNames = require(ReplicatedStorage.Shared.Config.BotNames)
]==] },
} },
{ "ServerScriptService.Server.Bots.BotWeapon", 1197627501, 2058421103, {
	{ [==[local BotUse = require(game:GetService("ServerScriptService").Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local BotUse = require(Common.BotUse)
]==] },
} },
{ "ServerScriptService.Server.Bots.UtilityAI", 3426880967, 2623260231, {
	{ [==[local FlagConfig = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagConfig = require(ReplicatedStorage.Shared.Objectives.FlagConfig)
]==] },
} },
{ "ServerScriptService.Server.Modes.CaptureTheFlagMode", 4107665368, 819055580, {
	{ [==[local FlagRules = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagRules) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagRules = require(ReplicatedStorage.Shared.Objectives.FlagRules)
]==] },
	{ [==[local Awards = require(game:GetService("ServerScriptService").Server.Services.ModeService.Awards) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Awards = require(ReplicatedStorage.Shared.Modes.Awards)
]==] },
} },
{ "ServerScriptService.Server.Modes.DuelMode", 1462625104, 2885242842, {
	{ [==[local Awards = require(game:GetService("ServerScriptService").Server.Services.ModeService.Awards) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Awards = require(ReplicatedStorage.Shared.Modes.Awards)
]==] },
} },
{ "ServerScriptService.Server.Modes.FreeForAllMode", 3191098938, 2886795844, {
	{ [==[local Awards = require(game:GetService("ServerScriptService").Server.Services.ModeService.Awards) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Awards = require(ReplicatedStorage.Shared.Modes.Awards)
]==] },
} },
{ "ServerScriptService.Server.Modes.GunGameMode", 1980826198, 737136175, {
	{ [==[local GunGameConfig = require(game:GetService("ServerScriptService").Server.Modes.GunGameMode.GunGameConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local GunGameConfig = require(ReplicatedStorage.Shared.Config.GunGameConfig)
]==] },
	{ [==[local Awards = require(game:GetService("ServerScriptService").Server.Services.ModeService.Awards) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Awards = require(ReplicatedStorage.Shared.Modes.Awards)
]==] },
} },
{ "ServerScriptService.Server.Modes.TeamDeathmatchMode", 1316866782, 1705569172, {
	{ [==[local Awards = require(game:GetService("ServerScriptService").Server.Services.ModeService.Awards) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Awards = require(ReplicatedStorage.Shared.Modes.Awards)
]==] },
} },
{ "ServerScriptService.Server.Modes.TurfWarMode", 383816994, 2633095576, {
	{ [==[local Awards = require(game:GetService("ServerScriptService").Server.Services.ModeService.Awards) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Awards = require(ReplicatedStorage.Shared.Modes.Awards)
]==] },
} },
{ "ServerScriptService.Server.Services.DataService.ProfileSchema", 1991424106, 3476784778, {
	{ [==[local MissionsStore = require(game:GetService("ServerScriptService").Server.Services.MissionsService.MissionsStore) -- (2026-11-04, Missions build)
]==], [==[local MissionsStore = require(ReplicatedStorage.Shared.Missions.MissionsStore) -- (2026-11-04, Missions build)
]==] },
} },
{ "ServerScriptService.Server.Services.MissionsService.MissionsCore", 79944721, 61437808, {
	{ [==[local MissionsRules = require(game:GetService("ServerScriptService").Server.Services.MissionsService.MissionsRules) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MissionsRules = require(ReplicatedStorage.Shared.Missions.MissionsRules)
]==] },
} },
{ "ServerScriptService.Server.Services.ObjectiveService", 1527512412, 1293427938, {
	{ [==[local FlagRules = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagRules) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagRules = require(ReplicatedStorage.Shared.Objectives.FlagRules)
]==] },
	{ [==[local FlagConfig = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagConfig = require(ReplicatedStorage.Shared.Objectives.FlagConfig)
]==] },
} },
{ "ServerScriptService.Server.Services.ObjectiveService.FlagSetup", 3597136324, 4225994756, {
	{ [==[local FlagConfig = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagConfig = require(ReplicatedStorage.Shared.Objectives.FlagConfig)
]==] },
} },
{ "ServerScriptService.Server.Services.ObjectiveService.FlagVisual", 1604100016, 4094587312, {
	{ [==[local FlagConfig = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagConfig = require(ReplicatedStorage.Shared.Objectives.FlagConfig)
]==] },
} },
{ "ServerScriptService.Server.Services.ObjectiveService.Participants", 999686034, 1818647768, {
	{ [==[local FlagRules = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagRules) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagRules = require(ReplicatedStorage.Shared.Objectives.FlagRules)
]==] },
} },
{ "ServerScriptService.Server.Services.RankedService", 3000415445, 3283511288, {
	{ [==[local Season = require(game:GetService("ServerScriptService").Server.Services.RankedService.Season) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Season = require(ReplicatedStorage.Shared.Ranked.Season)
]==] },
	{ [==[local Search = require(game:GetService("ServerScriptService").Server.Services.RankedService.Search) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Search = require(ReplicatedStorage.Shared.Ranked.Search)
]==] },
	{ [==[local Placement = require(game:GetService("ServerScriptService").Server.Services.RankedService.Placement) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Placement = require(ReplicatedStorage.Shared.Ranked.Placement)
]==] },
	{ [==[local Penalty = require(game:GetService("ServerScriptService").Server.Services.RankedService.Penalty) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Penalty = require(ReplicatedStorage.Shared.Ranked.Penalty)
]==] },
	{ [==[local PartyRules = require(game:GetService("ServerScriptService").Server.Services.RankedService.PartyRules) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local PartyRules = require(ReplicatedStorage.Shared.Ranked.PartyRules)
]==] },
} },
{ "ServerScriptService.Server.Services.RankedService.RankedFormer", 3498817614, 1970637305, {
	{ [==[local Search = require(game:GetService("ServerScriptService").Server.Services.RankedService.Search) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Search = require(ReplicatedStorage.Shared.Ranked.Search)
]==] },
} },
{ "ServerScriptService.Server.Services.RankedService.RankedRecord", 3330010319, 2476576586, {
	{ [==[local TeamRating = require(game:GetService("ServerScriptService").Server.Services.RankedService.TeamRating) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local TeamRating = require(ReplicatedStorage.Shared.Ranked.TeamRating)
]==] },
	{ [==[local Season = require(game:GetService("ServerScriptService").Server.Services.RankedService.Season) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Season = require(ReplicatedStorage.Shared.Ranked.Season)
]==] },
	{ [==[local Placement = require(game:GetService("ServerScriptService").Server.Services.RankedService.Placement) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Placement = require(ReplicatedStorage.Shared.Ranked.Placement)
]==] },
	{ [==[local Penalty = require(game:GetService("ServerScriptService").Server.Services.RankedService.Penalty) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Penalty = require(ReplicatedStorage.Shared.Ranked.Penalty)
]==] },
	{ [==[local Glicko2 = require(game:GetService("ServerScriptService").Server.Services.RankedService.Glicko2) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local Glicko2 = require(ReplicatedStorage.Shared.Ranked.Glicko2)
]==] },
} },
{ "ServerScriptService.Server.Services.RankedService.ResultResolver", 318884633, 2682823554, {
	{ [==[local TeamRating = require(game:GetService("ServerScriptService").Server.Services.RankedService.TeamRating) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local TeamRating = require(ReplicatedStorage.Shared.Ranked.TeamRating)
]==] },
} },
{ "ServerScriptService.Server.Services.RotationService.MapSupport", 1753237748, 192349236, {
	{ [==[local FlagConfig = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagConfig = require(ReplicatedStorage.Shared.Objectives.FlagConfig)
]==] },
} },
{ "ServerStorage.DevTools.MapBuilders.MapCheck", 813471768, 3735608403, {
	{ [==[local MapValidator = require(ServerStorage.DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapValidator = require(ReplicatedStorage.Shared.Maps.MapValidator)
]==] },
} },
{ "ServerStorage.DevTools.MapBuilders.SpecArena", 2410020796, 2787940284, {
	{ [==[local FlagConfig = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagConfig = require(ReplicatedStorage.Shared.Objectives.FlagConfig)
]==] },
} },
{ "ServerStorage.DevTools.MapBuilders.StarterArena", 3220419342, 2609889815, {
	{ [==[local MapValidator = require(game:GetService("ServerStorage").DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapValidator = require(ReplicatedStorage.Shared.Maps.MapValidator)
]==] },
} },
{ "ServerStorage.DevTools.MapBuilders.TidewaterPlaza", 2195460171, 1191767650, {
	{ [==[local MapValidator = require(game:GetService("ServerStorage").DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapValidator = require(ReplicatedStorage.Shared.Maps.MapValidator)
]==] },
	{ [==[local FlagConfig = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagConfig = require(ReplicatedStorage.Shared.Objectives.FlagConfig)
]==] },
} },
{ "ServerStorage.DevTools.Perf.StressBots", 3906981909, 3813543209, {
	{ [==[local BotUse = require(game:GetService("ServerScriptService").Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local BotUse = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.BotUse)
]==] },
} },
{ "ServerStorage.Tests.Audit.Server.CodesAndAutoPay.spec", 2850996646, 1748538310, {
	{ [==[local MissionsStore = require(ServerScriptService.Server.Services.MissionsService.MissionsStore) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MissionsStore = require(ReplicatedStorage.Shared.Missions.MissionsStore)
]==] },
	{ [==[local MissionsDraw = require(ServerScriptService.Server.Services.MissionsService.MissionsDraw) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MissionsDraw = require(ReplicatedStorage.Shared.Missions.MissionsDraw)
]==] },
} },
{ "ServerStorage.Tests.Audit.Server.LowsData.spec", 3059636078, 337747777, {
	{ [==[local MissionsRules = require(ServerScriptService.Server.Services.MissionsService.MissionsRules) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MissionsRules = require(ReplicatedStorage.Shared.Missions.MissionsRules)
]==] },
} },
{ "ServerStorage.Tests.Bots.BotBrainTactics.spec", 872151728, 1950123430, {
	{ [==[local FlagConfig = require(ServerScriptService.Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagConfig = require(ReplicatedStorage.Shared.Objectives.FlagConfig)
]==] },
} },
{ "ServerStorage.Tests.Bots.BotWeapon.spec", 3585116725, 3161961099, {
	{ [==[local BotUse = require(ServerScriptService.Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local BotUse = require(Common.BotUse)
]==] },
} },
{ "ServerStorage.Tests.Bots.UtilityAI.spec", 1162941638, 3447046892, {
	{ [==[local FlagConfig = require(ServerScriptService.Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local FlagConfig = require(ReplicatedStorage.Shared.Objectives.FlagConfig)
]==] },
} },
{ "ServerStorage.Tests.Grates.GrateMaps.spec", 3226123836, 3073249221, {
	{ [==[local MapValidator = require(game:GetService("ServerStorage").DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only
]==], [==[local MapValidator = require(ReplicatedStorage.Shared.Maps.MapValidator)
]==] },
} },
{ "ServerStorage.Tests.Identity.BotNames.spec", 884282795, 40840747]=]
v.Value ..= piece
return string.format("piece 1/4: %d bytes, total %d", #piece, #v.Value)
