--!strict
--[[
	Integration (playtest, Server datamodel): the live MapService loads/unloads TestArena into
	Workspace.ActiveMap with no leftovers and keeps the template baseplate out of the world; the
	live TeamService replicates teams and ink colours (ReplicatedStorage.Teams / PaintOwners).
	Skipped in Edit mode. Leaves the lobby map loaded and the default team setup, as booted.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local ACTIVE = Keys.Instances.ActiveMap

local function activeMaps(): { Instance }
	local list = {}
	for _, child in Workspace:GetChildren() do
		if child.Name == ACTIVE then
			table.insert(list, child)
		end
	end
	return list
end

return function(t: TestKit.Context)
	if not RunService:IsRunning() or not RunService:IsServer() then
		t.skip("MapService/TeamService integration (needs a playtest: Server datamodel)", function() end)
		return
	end

	local Services = ServerScriptService.Server.Services
	local MapService = require(Services.MapService) :: any
	local MatchService = require(Services.MatchService) :: any
	local TeamService = require(Services.TeamService) :: any

	t.describe("MapService", function()
		t.it("booted with the lobby map in Workspace.ActiveMap and the template baseplate stashed", function()
			t.expect(MapService:GetActiveMapId()).toBe("TestArena")
			t.expect(#activeMaps()).toBe(1)
			t.expect(MapService:GetActiveMap()).toBe(activeMaps()[1])
			t.expect(Workspace:FindFirstChild("Baseplate")).toBeNil()
			t.expect(Workspace:FindFirstChild("SpawnLocation")).toBeNil()
			local stash = ServerStorage:FindFirstChild("TemplateStash")
			t.expect(stash).never.toBeNil()
		end)

		t.it("lists TestArena with its metadata", function()
			t.expect(table.find(MapService:GetMapIds(), "TestArena")).never.toBeNil()
			local info = MapService:GetMapInfo("TestArena")
			t.expect(info.DisplayName).toBe("Test Arena")
			t.expect(info.SupportedModes).toEqual({ "*" })
			t.expect(info.MaxPlayers).toBe(8)
			t.expect(info.IsTestMap).toBe(true)
			t.expect(MapService:SupportsMode("TestArena", "Dummy")).toBe(true)
		end)

		t.it("loads and unloads TestArena cleanly, with no leftovers", function()
			t.expect(MatchService:GetPhase() == "Waiting" or MatchService:GetPhase() == "Lobby").toBe(true)
			local template = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder):FindFirstChild("TestArena")
			local expected = #template:GetDescendants()
			local unloading: { string } = {}
			local loaded: { string } = {}
			local c1 = MapService.MapUnloading:Connect(function(mapId: string, map: Model)
				table.insert(unloading, mapId .. ":" .. tostring(map.Parent == Workspace))
			end)
			local c2 = MapService.MapLoaded:Connect(function(mapId: string, map: Model)
				table.insert(loaded, mapId .. ":" .. map.Name)
			end)

			MapService:UnloadMap()
			t.expect(#activeMaps()).toBe(0)
			t.expect(MapService:GetActiveMap()).toBeNil()
			t.expect(MapService:GetActiveMapId()).toBeNil()

			local map = MapService:LoadMap("TestArena")
			t.expect(#activeMaps()).toBe(1)
			t.expect(map.Parent).toBe(Workspace)
			t.expect(#map:GetDescendants()).toBe(expected)
			local again = MapService:LoadMap("TestArena")
			t.expect(map.Parent).toBeNil()
			t.expect(#activeMaps()).toBe(1)
			t.expect(again.Parent).toBe(Workspace)
			c1:Disconnect()
			c2:Disconnect()
			t.expect(unloading).toEqual({ "TestArena:true", "TestArena:true" })
			t.expect(loaded).toEqual({ "TestArena:" .. ACTIVE, "TestArena:" .. ACTIVE })
			t.expect(Workspace:FindFirstChild("Baseplate")).toBeNil()
			t.expect(function()
				MapService:LoadMap("NoSuchMap")
			end).toThrow('unknown map "NoSuchMap"')
			t.expect(#activeMaps()).toBe(1)
		end)
	end)

	t.describe("TeamService", function()
		local function checkReplicatedTeams(paletteId: string)
			local palette = nil
			for _, entry in TeamConfig.Palettes do
				if entry.Id == paletteId then
					palette = entry
				end
			end
			assert(palette, "palette " .. paletteId)
			local teams = ReplicatedStorage:FindFirstChild(Keys.Instances.TeamsFolder)
			local owners = ReplicatedStorage:FindFirstChild(Keys.Instances.PaintOwnersFolder)
			assert(teams and owners, "ReplicatedStorage.Teams and PaintOwners expected")
			t.expect(#teams:GetChildren()).toBe(2)
			t.expect(#owners:GetChildren()).toBe(2)
			for teamId = 1, 2 do
				local folder = teams:FindFirstChild(tostring(teamId)) :: Instance
				t.expect(folder:GetAttribute(Keys.TeamAttributes.TeamId)).toBe(teamId)
				t.expect(folder:GetAttribute(Keys.TeamAttributes.DisplayName)).toBe(palette.Names[teamId])
				t.expect(folder:GetAttribute(Keys.TeamAttributes.Color)).toBe(palette.Colors[teamId])
				local value = owners:FindFirstChild(tostring(teamId)) :: Color3Value
				t.expect(value.Value).toBe(palette.Colors[teamId])
				t.expect(TeamService:GetOwnerColor(teamId)).toBe(palette.Colors[teamId])
			end
		end

		t.it("replicates the default two-team setup and ink colours", function()
			t.expect(TeamService:GetConfiguration()).toEqual({ TeamType = "Teams", TeamCount = 2, PaletteId = TeamConfig.DefaultPaletteId })
			checkReplicatedTeams(TeamConfig.DefaultPaletteId)
			t.expect(TeamService:GetInkRelation(1, 0)).toBe("Neutral")
		end)

		t.it("reconfigures for a match (palette, free-for-all) and back to the default", function()
			TeamService:ConfigureMatch("Teams", 2, "LemonGrape")
			checkReplicatedTeams("LemonGrape")
			TeamService:ConfigureMatch("FreeForAll", 0, nil)
			local teams = ReplicatedStorage:FindFirstChild(Keys.Instances.TeamsFolder) :: Instance
			t.expect(#teams:GetChildren()).toBe(0)
			TeamService:ResetToDefault()
			checkReplicatedTeams(TeamConfig.DefaultPaletteId)
		end)
	end)
end
