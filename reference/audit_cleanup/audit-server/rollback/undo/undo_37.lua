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
{ "ServerStorage.Tests.Identity.BotNames.spec", 884282795, 4084074725, {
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
]==], [==[local MapConventions = require(script.Parent.Parent.MapConventions)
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
]==], [==[local MapPaint = require(script.Parent.Parent.MapPaint)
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
