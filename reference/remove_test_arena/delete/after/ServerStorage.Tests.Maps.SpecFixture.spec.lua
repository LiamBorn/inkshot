--!strict
--[[
	(2026-10-18, user request: "Remove the map Test Arena"; reference/remove_test_arena) The specs' arena,
	DevTools/MapBuilders/SpecArena: the copy every test run holds (TestRunner), its holder count, a fresh copy, and
	that no Test Arena is left in the game (no model, not in the rotation, not the boot map).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SpecArena = require(script.Parent.Parent.Parent.DevTools.MapBuilders.SpecArena)

local HOLDS = "SpecHolds"

local function mapsFolder(): Instance
	return ServerStorage:FindFirstChild(Keys.Instances.MapsFolder) :: Instance
end

return function(t: TestKit.Context)
	t.describe("SpecArena, the specs' arena", function()
		t.it("is held for the run as ServerStorage.Maps.SpecArena, a hidden test map", function()
			local arena = mapsFolder():FindFirstChild(SpecArena.MapId)
			t.expect(arena).never.toBeNil()
			local model = arena :: Instance
			t.expect(SpecArena.MapId).toBe("SpecArena")
			t.expect((tonumber(model:GetAttribute(HOLDS)) or 0) >= 1).toBe(true)
			t.expect(model:GetAttribute("DisplayName")).toBe("Spec Arena")
			t.expect(model:GetAttribute("IsTestMap")).toBe(true)
			t.expect(model:GetAttribute("SupportedModes")).toBe("*")
		end)

		t.it("counts its holders: a hold adds one to the same copy, its release (once) takes it back", function()
			local maps = mapsFolder()
			local arena = maps:FindFirstChild(SpecArena.MapId) :: Instance
			local before = tonumber(arena:GetAttribute(HOLDS)) or 0
			local release = SpecArena.Hold()
			t.expect(maps:FindFirstChild(SpecArena.MapId)).toBe(arena)
			t.expect(arena:GetAttribute(HOLDS)).toBe(before + 1)
			release()
			release()
			t.expect(arena:GetAttribute(HOLDS)).toBe(before)
			t.expect(arena.Parent).toBe(maps)
		end)

		t.it("makes a fresh, unparented copy with its pads, volumes, flag bases and base forcefields", function()
			local model = SpecArena.Make()
			t.expect(model.Parent).toBeNil()
			t.expect(model.Name).toBe("SpecArena")
			t.expect(#model:GetDescendants()).toBe(113) -- the old Test Arena model, part for part
			t.expect(model:FindFirstChild("Spawns")).never.toBeNil()
			t.expect(model:FindFirstChild("Volumes")).never.toBeNil()
			t.expect(model:FindFirstChild(Keys.MapFolders.Objectives)).never.toBeNil()
			t.expect(model:FindFirstChild("TeamForcefields")).never.toBeNil()
			t.expect(model.PrimaryPart and model.PrimaryPart.Name).toBe("Floor")
			model:Destroy()
		end)

		t.it("no Test Arena is left in the game: no model, not in the rotation, not the boot map", function()
			t.expect(mapsFolder():FindFirstChild("TestArena")).toBeNil()
			t.expect(MatchConfig.Map.LobbyMapId).toBe("TidewaterPlaza")
			for _, entry in RotationConfig.Maps do
				t.expect(entry.MapId ~= "TestArena" and entry.MapId ~= SpecArena.MapId).toBe(true)
			end
		end)
	end)
end
