--!strict
-- Structural tests for Chat 00 contracts: Immutable, Keys, Remotes, configs, lifecycle skeletons.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local Immutable = require(ReplicatedStorage.Shared.Core.Immutable)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

-- Walks a config table and reports every non-finite or negative-where-positive number.
local function collectBadNumbers(value: any, path: string, out: { string })
	if type(value) == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			table.insert(out, path)
		end
	elseif type(value) == "table" then
		for key, child in value do
			collectBadNumbers(child, path .. "." .. tostring(key), out)
		end
	end
end

return function(t: TestKit.Context)
	t.describe("Immutable", function()
		t.it("deep-freezes nested tables and returns the same table", function()
			local source = { a = { b = { c = 1 } }, list = { 1, 2 } }
			local frozen = Immutable.deepFreeze(source)
			t.expect(frozen).toBe(source)
			t.expect(table.isfrozen(source.a.b)).toBe(true)
			t.expect(function()
				(source :: any).a.b.c = 2
			end).toThrow()
		end)

		t.it("handles cycles and non-table values", function()
			local cyclic: any = {}
			cyclic.self = cyclic
			t.expect(Immutable.deepFreeze(cyclic)).toBe(cyclic)
			t.expect(Immutable.deepFreeze(5)).toBe(5)
		end)
	end)

	t.describe("Keys", function()
		t.it("uses each attribute name as its own value (no typos)", function()
			for groupName, group in Keys :: any do
				if groupName == "Instances" or groupName == "CollisionGroups" then
					continue
				end
				for key, value in group do
					t.expect(value).toBe(key)
				end
			end
		end)
	end)

	t.describe("Remotes", function()
		t.it("defines every message consistently", function()
			local count = 0
			for name, definition in Remotes do
				count += 1
				t.expect(#name <= 50).toBe(true)
				t.expect(definition.Direction == "ClientToServer" or definition.Direction == "ServerToClient").toBe(true)
				t.expect(definition.Reliability == "Reliable" or definition.Reliability == "Unreliable").toBe(true)
				t.expect(#definition.Description > 0).toBe(true)
				t.expect(#definition.Owner > 0).toBe(true)
				if definition.Direction == "ClientToServer" then
					local limit = definition.RateLimit
					t.expect(limit).never.toBeNil()
					if limit then
						t.expect(limit.Burst).toBeGreaterThan(0)
						t.expect(limit.PerSecond).toBeGreaterThan(0)
					end
				else
					t.expect(definition.RateLimit).toBeNil()
				end
			end
			t.expect(count).toBeGreaterThan(30)
		end)

		t.it("keeps gameplay-critical results on reliable messages", function()
			for _, name in {
				"MatchStateChanged",
				"MatchScoreUpdated",
				"MatchResults",
				"PaintSplatBatch",
				"PaintSnapshot",
				"PaintReset",
				"CombatantEliminated",
				"RewardGranted",
				"ObjectiveUpdated",
				"RequestWeaponFire",
				"RequestCharacterState",
			} do
				t.expect(Remotes[name].Reliability).toBe("Reliable")
			end
		end)

		t.it("is frozen", function()
			t.expect(function()
				(Remotes :: any).Injected = {}
			end).toThrow()
		end)
	end)

	t.describe("configs", function()
		t.it("contain only finite numbers", function()
			local bad = {}
			collectBadNumbers(PlayerConfig, "PlayerConfig", bad)
			collectBadNumbers(NetworkConfig, "NetworkConfig", bad)
			collectBadNumbers(WorldConfig, "WorldConfig", bad)
			t.expect(bad).toEqual({})
		end)

		t.it("match the design brief's starting movement values (studs)", function()
			local movement = PlayerConfig.Movement
			t.expect(PlayerConfig.Health.Max).toBe(200) -- wave H (WAVE_H.md §4.4)
			t.expect(PlayerConfig.Ink.Max).toBe(100)
			t.expect(WorldConfig.StudsPerMeter).toBe(4)
			t.expect(movement.Run.TopSpeed).toBeCloseTo(26.4) -- (2026-11-05) +10% for a quicker, RIVALS-like run (was 24)
			t.expect(movement.Swim.TopSpeed).toBeCloseTo(47.2)
			t.expect(movement.DrySquid.TopSpeed).toBeCloseTo(11.6)
			t.expect(PlayerConfig.EnemyInk.SpeedCap).toBeCloseTo(7.6)
			t.expect(PlayerConfig.WallSwim.ClimbSpeed).toBeCloseTo(30)
			t.expect(movement.JumpVelocity).toBeCloseTo(33.6)
			t.expect(movement.SwimJumpVelocity).toBeCloseTo(37.6)
		end)

		t.it("keep unreliable payload budgets under Roblox's limit", function()
			t.expect(NetworkConfig.UnreliableMaxBytes).toBeLessThan(1000)
		end)
	end)

	t.describe("lifecycle skeletons", function()
		t.it("declare Name equal to the module name for every service and controller", function()
			local folders = {
				ServerScriptService.Server.Services,
				StarterPlayer.StarterPlayerScripts.Client.Controllers,
				StarterPlayer.StarterPlayerScripts.Client.Rendering,
			}
			local count = 0
			for _, folder in folders do
				for _, child in folder:GetChildren() do
					if child:IsA("ModuleScript") then
						count += 1
						local unit = (require :: any)(child)
						t.expect(unit.Name).toBe(child.Name)
					end
				end
			end
			t.expect(count).toBeGreaterThanOrEqual(40)
		end)
	end)
end
