--!strict
-- Damage/SpawnModel — spawn pads, INKWAVE ring slots (4.4 studs, slot/4 turns + 0.6 rad), the drop
-- height, facing along the pad LookVector, 180-degree fairness on TestArena, SpawnRules strategies,
-- fallbacks, MapService following, and the enemy spawn-barrier description.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local SpawnModel = require(ServerScriptService.Server.Services.SpawnService.SpawnModel)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local DamageFakes = require(script.Parent.Support.DamageFakes)

local RESPAWN = PlayerConfig.Respawn
local INKWAVE_OFFSET = 0.6 -- radians (INKWAVE actor.js: slot / 4 * 2pi + 0.6)
local EPSILON = 1e-3

-- INKWAVE's ring position in the pad's frame, written independently of SpawnModel.
local function expectedPosition(padTop: Vector3, look: Vector3, slot: number, drop: number): Vector3
	local right = Vector3.new(-look.Z, 0, look.X) -- look x up, for a horizontal look
	local angle = slot / 4 * 2 * math.pi + INKWAVE_OFFSET
	return padTop + (look * math.cos(angle) + right * math.sin(angle)) * 4.4 + Vector3.new(0, drop, 0)
end

return function(t: TestKit.Context)
	local world: any
	local model: any
	local arena: Model

	t.beforeEach(function()
		world = DamageFakes.world()
		world.AddCombatant(1, { Team = 1 })
		world.AddCombatant(2, { Team = 2 })
		world.AddCombatant(3, { Team = 1 })
		world.AddCombatant(4, { Team = 2 })
		arena = DamageFakes.arenaMap()
		model = SpawnModel.new(world.SpawnEnv())
		model:Connect()
		model:LoadFromMap(arena)
	end)

	t.afterEach(function()
		model:Destroy()
		arena:Destroy()
	end)

	t.describe("pads", function()
		t.it("reads the SpawnPoint pads of the map by TeamId", function()
			t.expect((model:GetTeamSpawnPad(1) :: BasePart).Name).toBe("SpawnPad_Team1")
			t.expect((model:GetTeamSpawnPad(2) :: BasePart).Name).toBe("SpawnPad_Team2")
			t.expect(model:GetTeamSpawnPad(0)).toBeNil()
			local pads = model:GetSpawnPads()
			t.expect(#pads[1]).toBe(1)
			t.expect(#pads[2]).toBe(1)
			t.expect(model:GetMap()).toBe(arena)
			t.expect(function()
				model:LoadFromMap(Instance.new("Folder") :: any)
			end).toThrow("map must be a Model")
			t.expect(function()
				model:GetTeamSpawnPad(1.5)
			end).toThrow("teamId must be an integer")
		end)
	end)

	t.describe("ring slots on TestArena", function()
		t.it("places each teammate on its INKWAVE ring slot, 18 studs up, facing the arena", function()
			-- Team 1 members by Id: 1 (slot 0), 3 (slot 1). Pad top (0, 1, -84), LookVector +Z.
			local padTop = Vector3.new(0, 1, -84)
			for slot, id in { [0] = 1, [1] = 3 } do
				t.expect(model:GetSlot(id)).toBe(slot)
				local cframe = model:GetSpawnCFrame(id)
				t.expect(cframe.Position).toBeCloseTo(expectedPosition(padTop, Vector3.zAxis, slot, 18), EPSILON)
				t.expect(cframe.LookVector).toBeCloseTo(Vector3.zAxis, EPSILON)
				local flat = Vector3.new(cframe.Position.X - padTop.X, 0, cframe.Position.Z - padTop.Z)
				t.expect(flat.Magnitude).toBeCloseTo(RESPAWN.RingRadius, EPSILON)
				t.expect(cframe.Position.Y).toBeCloseTo(padTop.Y + RESPAWN.DropHeight, EPSILON)
			end
			-- Concrete numbers for slot 0 (INKWAVE 1.1 m at 0.6 rad, converted): x = -4.4 sin 0.6, z = -84 + 4.4 cos 0.6.
			t.expect(model:GetSpawnCFrame(1).Position).toBeCloseTo(Vector3.new(-2.4844, 19, -80.3685), EPSILON)
		end)

		t.it("gives both teams the same spawn, rotated 180 degrees about the arena centre", function()
			for _, pair in { { 1, 2 }, { 3, 4 } } do
				local alpha = model:GetSpawnCFrame(pair[1])
				local bravo = model:GetSpawnCFrame(pair[2])
				t.expect(bravo.Position).toBeCloseTo(Vector3.new(-alpha.Position.X, alpha.Position.Y, -alpha.Position.Z), EPSILON)
				t.expect(bravo.LookVector).toBeCloseTo(-alpha.LookVector, EPSILON)
			end
			t.expect(model:GetSpawnCFrame(2).LookVector).toBeCloseTo(-Vector3.zAxis, EPSILON)
		end)

		t.it("spaces the four slots a quarter turn apart and wraps extra teammates", function()
			for id = 5, 7 do
				world.AddCombatant(id, { Team = 1 })
			end
			-- Team 1 by Id: 1, 3, 5, 6, 7 -> slots 0, 1, 2, 3, 0.
			local slots: { number } = {}
			for _, id in { 1, 3, 5, 6, 7 } do
				table.insert(slots, model:GetSlot(id))
			end
			t.expect(slots).toEqual({ 0, 1, 2, 3, 0 })
			local positions: { Vector3 } = {}
			for _, id in { 1, 3, 5, 6 } do
				table.insert(positions, model:GetSpawnCFrame(id).Position)
			end
			for a = 1, 4 do
				for b = a + 1, 4 do
					-- Neighbours are 4.4 * sqrt(2) apart: more than two body diameters.
					t.expect((positions[a] - positions[b]).Magnitude).toBeGreaterThan(4 * PlayerConfig.Body.Radius)
				end
			end
			t.expect(model:GetSpawnCFrame(7).Position).toBeCloseTo(positions[1], EPSILON)
		end)

		t.it("matches the real TestArena template's pads when it is in ServerStorage.Maps", function()
			local maps = ServerStorage:FindFirstChild("Maps")
			local template = if maps then maps:FindFirstChild("TestArena") else nil
			if template == nil or not template:IsA("Model") then
				return -- not built in this place: the fixture above covers the layout
			end
			local real = SpawnModel.new(world.SpawnEnv())
			real:LoadFromMap(template)
			for _, id in { 1, 2, 3, 4 } do
				t.expect(real:GetSpawnCFrame(id).Position).toBeCloseTo(model:GetSpawnCFrame(id).Position, EPSILON)
				t.expect(real:GetSpawnCFrame(id).LookVector).toBeCloseTo(model:GetSpawnCFrame(id).LookVector, EPSILON)
			end
			real:Destroy()
		end)
	end)

	t.describe("rules", function()
		t.it("uses the match's DropHeight and falls back to the defaults for invalid rules", function()
			world.SpawnRules = { Strategy = "TeamBase", DropHeight = 0 }
			t.expect(model:GetSpawnCFrame(1).Position.Y).toBeCloseTo(1, EPSILON)
			t.expect(model:GetRules()).toEqual({ Strategy = "TeamBase", DropHeight = 0 })
			world.SpawnRules = { Strategy = "Teleporter", DropHeight = -3 }
			t.expect(model:GetRules()).toEqual({ Strategy = "TeamBase", DropHeight = RESPAWN.DropHeight })
			world.SpawnRules = nil
			t.expect(model:GetSpawnCFrame(1).Position.Y).toBeCloseTo(1 + RESPAWN.DropHeight, EPSILON)
		end)

		t.it("TeamBase: the first team pad by name", function()
			local map = DamageFakes.arenaMap({
				{ TeamId = 1, Name = "ZSecondPad", CFrame = CFrame.new(40, 0.5, -84) * CFrame.Angles(0, math.pi, 0) },
			})
			model:LoadFromMap(map)
			t.expect((model:GetSpawnPad(1) :: BasePart).Name).toBe("SpawnPad_Team1")
			map:Destroy()
		end)

		t.it("Dispersed: the team pad with the fewest living combatants around it", function()
			local map = DamageFakes.arenaMap({
				{ TeamId = 1, Name = "ZSecondPad", CFrame = CFrame.new(40, 0.5, -84) * CFrame.Angles(0, math.pi, 0) },
			})
			model:LoadFromMap(map)
			world.SpawnRules = { Strategy = "Dispersed", DropHeight = 18 }
			world.Feet[3] = Vector3.new(0, 1, -84) -- a teammate standing on the first pad
			t.expect((model:GetSpawnPad(1) :: BasePart).Name).toBe("ZSecondPad")
			world.ForceState(3, CharacterState.Id.Dead) -- the dead do not count
			t.expect((model:GetSpawnPad(1) :: BasePart).Name).toBe("SpawnPad_Team1")
			map:Destroy()
		end)

		t.it("FarthestFromEnemies: the pad whose nearest living enemy is farthest", function()
			world.Teams:Configure("FreeForAll", 0, nil)
			world.SpawnRules = { Strategy = "FarthestFromEnemies", DropHeight = 18 }
			-- Free-for-all on a map without neutral pads: every pad is a candidate.
			t.expect((model:GetSpawnPad(1) :: BasePart).Name).toBe("SpawnPad_Team1") -- nobody placed yet
			world.Feet[2] = Vector3.new(0, 1, -70) -- near the -Z pad
			t.expect((model:GetSpawnPad(1) :: BasePart).Name).toBe("SpawnPad_Team2")
			world.Feet[2] = Vector3.new(0, 1, 70)
			t.expect((model:GetSpawnPad(1) :: BasePart).Name).toBe("SpawnPad_Team1")
		end)

		t.it("prefers neutral pads for free-for-all and for teams without a pad", function()
			local map = DamageFakes.arenaMap({
				{ TeamId = 0, Name = "NeutralPad", CFrame = CFrame.new(60, 0.5, 0) },
			})
			model:LoadFromMap(map)
			world.Teams:Configure("FreeForAll", 0, nil)
			t.expect((model:GetSpawnPad(1) :: BasePart).Name).toBe("NeutralPad")
			map:Destroy()

			local onlyTeamTwo = DamageFakes.arenaMap()
			local teamOnePad = (onlyTeamTwo :: any).Spawns.SpawnPad_Team1
			teamOnePad:Destroy()
			world.Teams:Configure("Teams", 2, nil)
			world.Teams:SetTeam(1, 1)
			model:LoadFromMap(onlyTeamTwo)
			t.expect((model:GetSpawnPad(1) :: BasePart).Name).toBe("SpawnPad_Team2") -- any pad beats none
			model:GetSpawnCFrame(1)
			local warned = 0
			for _, line in world.LogLines do
				if string.find(line, "no spawn pad for team 1", 1, true) then
					warned += 1
				end
			end
			t.expect(warned).toBe(1) -- logged once
			onlyTeamTwo:Destroy()
		end)

		t.it("spawns at the world origin raised by the drop height when no pads are loaded", function()
			model:Clear()
			t.expect(model:GetSpawnCFrame(1).Position).toBeCloseTo(Vector3.new(0, RESPAWN.DropHeight, 0), EPSILON)
			model:GetSpawnCFrame(2)
			local warnings = 0
			for _, line in world.LogLines do
				if string.find(line, "no spawn pads loaded", 1, true) then
					warnings += 1
				end
			end
			t.expect(warnings).toBe(1)
			t.expect(function()
				model:GetSpawnCFrame("1")
			end).toThrow("combatantId must be an integer")
		end)
	end)

	t.describe("MapService", function()
		t.it("follows MapLoaded and clears on MapUnloading of that map only", function()
			local other = DamageFakes.arenaMap()
			other.Name = "Other"
			model:Clear()
			world.Signals.MapLoaded:Fire("Other", other)
			t.expect(model:GetMap()).toBe(other)
			world.Signals.MapUnloading:Fire("FixtureArena", arena)
			t.expect(model:GetMap()).toBe(other)
			world.Signals.MapUnloading:Fire("Other", other)
			t.expect(model:GetMap()).toBeNil()
			t.expect(model:GetTeamSpawnPad(1)).toBeNil()
			world.ActiveMap = arena
			model:LoadActiveMap()
			t.expect(model:GetMap()).toBe(arena)
			other:Destroy()
		end)
	end)

	t.describe("spawn barriers", function()
		t.it("describes a cylinder around each team pad", function()
			local barriers = model:GetSpawnBarriers()
			t.expect(#barriers).toBe(2)
			t.expect(barriers[1].TeamId).toBe(1)
			t.expect(barriers[1].Center).toBeCloseTo(MapQuery.getPadTop(model:GetTeamSpawnPad(1) :: BasePart), EPSILON)
			t.expect(barriers[1].Radius).toBe(PlayerConfig.SpawnBarrierRadius)
			t.expect(barriers[1].MinY).toBeCloseTo(1 - RESPAWN.BarrierFloorOffset, EPSILON)
			t.expect(barriers[2].TeamId).toBe(2)
		end)

		t.it("flags enemies inside another team's barrier only", function()
			local inside = Vector3.new(5, 2, -80)
			t.expect(model:IsInEnemySpawnBarrier(2, inside)).toBe(true)
			t.expect(model:IsInEnemySpawnBarrier(1, inside)).toBe(false) -- own spawn
			t.expect(model:IsInEnemySpawnBarrier(2, Vector3.new(0, -10, -84))).toBe(false) -- below the barrier
			t.expect(model:IsInEnemySpawnBarrier(2, Vector3.new(20, 2, -84))).toBe(false) -- outside the radius
			world.Teams:Configure("FreeForAll", 0, nil)
			t.expect(model:IsInEnemySpawnBarrier(2, inside)).toBe(false) -- no teams, no barrier
		end)

		t.it("has no barrier around neutral pads", function()
			local map = DamageFakes.arenaMap({ { TeamId = 0, Name = "NeutralPad", CFrame = CFrame.new(60, 0.5, 0) } })
			model:LoadFromMap(map)
			t.expect(#model:GetSpawnBarriers()).toBe(2)
			map:Destroy()
		end)
	end)
end
