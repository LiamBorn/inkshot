--!strict
-- Audit/Server (2026-11-13, round 4: shared#37; the user, 21:2xZ: "Yes, move them"): the server-only modules no longer
-- ship to players. Each one left ReplicatedStorage for a place next to its reader on the server (ServerStorage.DevTools for
-- the map validator, which only tools and specs read), keeps its source apart from its require paths, and loads there.
-- The emptied Shared.Objectives folder is gone and Shared.Ranked keeps only Tiers (the client's ranked code reads it).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

-- old path (under ReplicatedStorage.Shared) -> new path
local MOVED: { { string } } = {
⇥{ "Config.BotNames", "ServerScriptService.Server.Bots.BotNames" },
⇥{ "Config.GunGameConfig", "ServerScriptService.Server.Modes.GunGameMode.GunGameConfig" },
⇥{ "Maps.MapValidator", "ServerStorage.DevTools.MapValidator" },
⇥{ "Maps.MapReachability", "ServerStorage.DevTools.MapReachability" },
⇥{ "Missions.MissionsDraw", "ServerScriptService.Server.Services.MissionsService.MissionsDraw" },
⇥{ "Missions.MissionsRules", "ServerScriptService.Server.Services.MissionsService.MissionsRules" },
⇥{ "Missions.MissionsStore", "ServerScriptService.Server.Services.MissionsService.MissionsStore" },
⇥{ "Modes.Awards", "ServerScriptService.Server.Services.ModeService.Awards" },
⇥{ "Objectives.FlagConfig", "ServerScriptService.Server.Services.ObjectiveService.FlagConfig" },
⇥{ "Objectives.FlagRules", "ServerScriptService.Server.Services.ObjectiveService.FlagRules" },
⇥{ "Ranked.Glicko2", "ServerScriptService.Server.Services.RankedService.Glicko2" },
⇥{ "Ranked.PartyRules", "ServerScriptService.Server.Services.RankedService.PartyRules" },
⇥{ "Ranked.Penalty", "ServerScriptService.Server.Services.RankedService.Penalty" },
⇥{ "Ranked.Placement", "ServerScriptService.Server.Services.RankedService.Placement" },
⇥{ "Ranked.Search", "ServerScriptService.Server.Services.RankedService.Search" },
⇥{ "Ranked.Season", "ServerScriptService.Server.Services.RankedService.Season" },
⇥{ "Ranked.TeamRating", "ServerScriptService.Server.Services.RankedService.TeamRating" },
⇥{ "Weapons.Archetypes.Common.BotUse", "ServerScriptService.Server.Bots.BotUse" },
}

local function find(root: Instance, path: string): Instance?
⇥local node: Instance? = root
⇥for part in string.gmatch(path, "[^%.]+") do
⇥⇥node = if node ~= nil then node:FindFirstChild(part) else nil
⇥end
⇥return node
end

local function fromGame(path: string): Instance?
⇥local service, rest = string.match(path, "^(%w+)%.(.+)$")
⇥return find(game:GetService(service :: string), rest :: string)
end

return function(t: TestKit.Context)
⇥t.describe("server-only modules (shared#37)", function()
⇥⇥t.it("none of them is in ReplicatedStorage any more; each sits at its server place", function()
⇥⇥⇥for _, entry in MOVED do
⇥⇥⇥⇥t.expect(find(ReplicatedStorage.Shared, entry[1])).toBeNil()
⇥⇥⇥⇥local module = fromGame(entry[2])
⇥⇥⇥⇥t.expect(module ~= nil and module:IsA("ModuleScript")).toBe(true)
⇥⇥⇥end
⇥⇥⇥t.expect(ReplicatedStorage.Shared:FindFirstChild("Objectives")).toBeNil()
⇥⇥⇥local ranked = {}
⇥⇥⇥for _, child in ReplicatedStorage.Shared.Ranked:GetChildren() do
⇥⇥⇥⇥table.insert(ranked, child.Name)
⇥⇥⇥end
⇥⇥⇥t.expect(ranked).toEqual({ "Tiers" })
⇥⇥⇥t.expect(#(fromGame("ServerStorage.DevTools.MapValidator") :: Instance):GetChildren() >= 9).toBe(true) -- its rules came along
⇥⇥end)

⇥⇥t.it("each one loads at its new place", function()
⇥⇥⇥for _, entry in MOVED do
⇥⇥⇥⇥local module = fromGame(entry[2])
⇥⇥⇥⇥if module ~= nil then
⇥⇥⇥⇥⇥local ok, result = pcall(require, module :: any)
⇥⇥⇥⇥⇥if not ok then
⇥⇥⇥⇥⇥⇥error(entry[2] .. " does not load: " .. tostring(result))
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥t.expect(type(result)).toBe("table")
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("nothing but modes in Server.Modes (ModeService registers every module there as a mode)", function()
⇥⇥⇥local modes = fromGame("ServerScriptService.Server.Modes") :: Instance
⇥⇥⇥for _, child in modes:GetChildren() do
⇥⇥⇥⇥t.expect(string.sub(child.Name, -4)).toBe("Mode")
⇥⇥⇥end
⇥⇥end)
⇥end)
end
