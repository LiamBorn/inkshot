--!strict
-- Modes/FreeForAll/FfaTestingMap (2026-11-07, user request: FFA only on Testing Map, no safe zones, a 3 s spawn force
-- field that firing ends, random spawn points in and around the map; reference/ffa_testing_map/CHANGES.md): SpawnModel's
-- Random strategy, RespawnService/AttackBreak, the FFA map pool, Testing Map's spawn points and the force-field look.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local AttackBreak = require(ServerScriptService.Server.Services.RespawnService.AttackBreak)
local MapManager = require(ServerScriptService.Server.Services.MapService.MapManager)
local ModeValidator = require(ServerScriptService.Server.Services.ModeService.ModeValidator)
local SpawnModel = require(ServerScriptService.Server.Services.SpawnService.SpawnModel)
local FreeForAllMode = require(ServerScriptService.Server.Modes.FreeForAllMode)
local FpsViewModel =
	require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.FpsViewModel) :: any
local DamageFakes = require(script.Parent.Parent.Parent.Damage.Support.DamageFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local RANDOM = PlayerConfig.Respawn.RandomSpawn
local EPSILON = 1e-3

-- Free-for-all spawn points in <map>.Spawns.FreeForAll: 4 x 1 x 4 parts whose top face is at `position`, facing `look`.
local function addPoints(map: Model, positions: { Vector3 }, look: Vector3?): { BasePart }
	local folder = Instance.new("Folder")
	folder.Name = RANDOM.Folder
	local parts: { BasePart } = {}
	for index, position in positions do
		local part = Instance.new("Part")
		part.Name = string.format("Point_%02d", index)
		part.Size = Vector3.new(4, 1, 4)
		part.Anchored = true
		local centre = position - Vector3.new(0, 0.5, 0)
		part.CFrame = CFrame.lookAt(centre, centre + (look or Vector3.xAxis))
		part.Parent = folder
		table.insert(parts, part)
	end
	folder.Parent = (map :: any).Spawns
	return parts
end

local function topOf(part: BasePart): Vector3
	return MapQuery.getPadTop(part)
end

-- The point (by name) a spawn CFrame stands on, or nil.
local function pointAt(points: { BasePart }, cframe: CFrame, drop: number): string?
	for _, point in points do
		if (topOf(point) + Vector3.new(0, drop, 0) - cframe.Position).Magnitude < EPSILON then
			return point.Name
		end
	end
	return nil
end

return function(t: TestKit.Context)
	t.describe("Random spawn strategy (SpawnModel)", function()
		local world: any
		local model: any
		local arena: Model
		local points: { BasePart }

		t.beforeEach(function()
			world = DamageFakes.world()
			for id = 1, 4 do
				world.AddCombatant(id, { Team = if id % 2 == 1 then 1 else 2 })
			end
			world.Teams:Configure("FreeForAll", 0, nil)
			world.SpawnRules = { Strategy = "Random", DropHeight = 3 }
			local env = world.SpawnEnv()
			env.Random = Random.new(7)
			model = SpawnModel.new(env)
			arena = DamageFakes.arenaMap()
			points = addPoints(arena, {
				Vector3.new(100, 1, 0),
				Vector3.new(-100, 1, 0),
				Vector3.new(0, 9, 100),
			}, Vector3.zAxis)
			model:LoadFromMap(arena)
		end)

		t.afterEach(function()
			model:Destroy()
			arena:Destroy()
		end)

		t.it("reads the map's free-for-all points (untagged parts of Spawns.FreeForAll), sorted", function()
			local tagged = Instance.new("Part")
			tagged.Name = "Point_00"
			CollectionService:AddTag(tagged, "SpawnPoint")
			tagged.Parent = (arena :: any).Spawns[RANDOM.Folder]
			local read = SpawnModel.readPoints(arena)
			t.expect(#read).toBe(3)
			t.expect(read[1].Name).toBe("Point_01")
			t.expect(read[3].Name).toBe("Point_03")
			t.expect(#model:GetSpawnPoints()).toBe(3)
			t.expect(#SpawnModel.readPoints(DamageFakes.arenaMap())).toBe(0)
		end)

		t.it("spawns on a point: its top face + the drop height, facing its LookVector, never on a pad", function()
			for _ = 1, 12 do
				local cframe = model:GetSpawnCFrame(1)
				t.expect(pointAt(points, cframe, 3)).never.toBeNil()
				t.expect(cframe.LookVector).toBeCloseTo(Vector3.zAxis, EPSILON)
			end
		end)

		t.it("never repeats the previous point while another is free, and uses every point", function()
			local last: string? = nil
			local used: { [string]: number } = {}
			for _ = 1, 40 do
				local name = pointAt(points, model:GetSpawnCFrame(2), 3) :: string
				t.expect(name).never.toBe(last)
				used[name] = (used[name] or 0) + 1
				last = name
			end
			for _, point in points do
				t.expect((used[point.Name] or 0) > 0).toBe(true)
			end
		end)

		t.it("skips points with a living enemy within AvoidRadius; the dead do not count", function()
			world.Feet[2] = topOf(points[1]) + Vector3.new(RANDOM.AvoidRadius - 2, 0, 0)
			world.Feet[3] = topOf(points[2]) + Vector3.new(0, 0, 3)
			for _ = 1, 10 do
				t.expect(pointAt(points, model:GetSpawnCFrame(1), 3)).toBe("Point_03")
			end
			world.ForceState(3, CharacterState.Id.Dead)
			local seen: { [string]: boolean } = {}
			for _ = 1, 20 do
				seen[pointAt(points, model:GetSpawnCFrame(1), 3) :: string] = true
			end
			t.expect(seen.Point_02).toBe(true)
			t.expect(seen.Point_01).toBeNil()
		end)

		t.it("with every point taken, picks the one farthest from its nearest enemy", function()
			world.Feet[2] = topOf(points[1]) + Vector3.new(4, 0, 0)
			world.Feet[3] = topOf(points[2]) + Vector3.new(20, 0, 0)
			world.Feet[4] = topOf(points[3]) + Vector3.new(0, 0, 9)
			t.expect(pointAt(points, model:GetSpawnCFrame(1), 3)).toBe("Point_02")
			t.expect(pointAt(points, model:GetSpawnCFrame(1), 3)).toBe("Point_02") -- no free point: repeats allowed
		end)

		t.it("team combatants, and maps without points, spawn on the pads", function()
			world.Teams:Configure("Teams", 2, nil)
			world.Teams:SetTeam(1, 1)
			local cframe = model:GetSpawnCFrame(1)
			t.expect(pointAt(points, cframe, 3)).toBeNil()
			t.expect(cframe.Position.Y).toBeCloseTo(1 + 3, EPSILON) -- team 1's pad top (y 1) + the drop
			t.expect(cframe.Position.Z < -70).toBe(true)

			world.Teams:Configure("FreeForAll", 0, nil)
			local bare = DamageFakes.arenaMap()
			model:LoadFromMap(bare)
			local fallback = model:GetSpawnCFrame(1)
			t.expect(math.abs(fallback.Position.Z) > 70).toBe(true) -- one of the two pads
			t.expect(fallback.Position.Y).toBeCloseTo(1 + 3, EPSILON)
			bare:Destroy()
		end)

		t.it("leaves the other strategies alone", function()
			world.SpawnRules = { Strategy = "FarthestFromEnemies", DropHeight = 18 }
			t.expect(pointAt(points, model:GetSpawnCFrame(1), 18)).toBeNil()
			t.expect(model:GetRules()).toEqual({ Strategy = "FarthestFromEnemies", DropHeight = 18 })
			world.SpawnRules = { Strategy = "Random", DropHeight = 3 }
			t.expect(model:GetRules()).toEqual({ Strategy = "Random", DropHeight = 3 })
		end)
	end)

	t.describe("AttackBreak (firing ends the spawn force field)", function()
		local enabled: boolean
		local protectedIds: { [number]: boolean }
		local removed: { number }
		local hooks: AttackBreak.Hooks

		t.beforeEach(function()
			enabled = true
			protectedIds = { [5] = true, [6] = true }
			removed = {}
			hooks = {
				Enabled = function(): boolean
					return enabled
				end,
				IsProtected = function(id: number): boolean
					return protectedIds[id] == true
				end,
				Unprotect = function(id: number)
					protectedIds[id] = nil
					table.insert(removed, id)
				end,
			}
		end)

		t.it("ends a protected attacker's protection only when the mode asks for it", function()
			t.expect(AttackBreak.Handle(hooks, 5)).toBe(true)
			t.expect(removed).toEqual({ 5 })
			t.expect(AttackBreak.Handle(hooks, 5)).toBe(false) -- no longer protected
			t.expect(AttackBreak.Handle(hooks, 7)).toBe(false) -- never protected
			t.expect(AttackBreak.Handle(hooks, "5")).toBe(false)
			t.expect(AttackBreak.Handle(hooks, 1.5)).toBe(false)
			enabled = false
			t.expect(AttackBreak.Handle(hooks, 6)).toBe(false)
			t.expect(removed).toEqual({ 5 })
		end)

		t.it("listens to shots, melee swings, specials and thrown bombs (not bounces)", function()
			local shot, melee, special, bomb = Signal.new(), Signal.new(), Signal.new(), Signal.new()
			local connections = AttackBreak.Connect(hooks, {
				ShotResolved = shot,
				MeleeSwung = melee,
				SpecialActivated = special,
				BombEvent = bomb,
			})
			t.expect(#connections).toBe(4)
			bomb:Fire({ Kind = "Bounced", OwnerId = 5 })
			bomb:Fire({ Kind = "Exploded", OwnerId = 5 })
			t.expect(removed).toEqual({})
			bomb:Fire({ Kind = "Thrown", OwnerId = 5 })
			t.expect(removed).toEqual({ 5 })
			protectedIds = { [8] = true, [9] = true, [10] = true }
			shot:Fire(8, {})
			melee:Fire(9)
			special:Fire(10, "InkStorm")
			t.expect(removed).toEqual({ 5, 8, 9, 10 })
			for _, connection in connections do
				connection:Disconnect()
			end
			protectedIds = { [11] = true }
			shot:Fire(11, {})
			t.expect(removed).toEqual({ 5, 8, 9, 10 })
		end)
	end)

	t.describe("FreeForAllMode rules", function()
		t.it("3 s protection that an attack ends, random spawns, the safe zones removed; the validator agrees", function()
			t.expect(FreeForAllMode.RespawnRules.SpawnProtection).toBe(3)
			t.expect(FreeForAllMode.RespawnRules.ProtectionEndsOnAttack).toBe(true)
			t.expect(FreeForAllMode.SpawnRules.Strategy).toBe("Random")
			t.expect((FreeForAllMode.MapRules :: any).RemoveFolders).toEqual({ "TeamForcefields" })
			t.expect(ModeValidator.Collect(FreeForAllMode)).toEqual({})
			local broken = table.clone(FreeForAllMode :: any)
			broken.MapRules = { RemoveFolders = { "" } }
			broken.SpawnRules = { Strategy = "Teleporter", DropHeight = 3 }
			broken.RespawnRules = table.clone(FreeForAllMode.RespawnRules :: any)
			broken.RespawnRules.ProtectionEndsOnAttack = "yes"
			local problems = table.concat(ModeValidator.Collect(broken), " | ")
			t.expect(string.find(problems, "MapRules.RemoveFolders", 1, true) ~= nil).toBe(true)
			t.expect(string.find(problems, "FarthestFromEnemies or Random", 1, true) ~= nil).toBe(true)
			t.expect(string.find(problems, "ProtectionEndsOnAttack", 1, true) ~= nil).toBe(true)
		end)

		t.it("shows the protection as a force-field bubble in free-for-all only", function()
			local look = (CharacterVisualConfig.Spawn :: any).ForceField
			t.expect(look.Enabled).toBe(true)
			t.expect(look.Modes.FreeForAll).toBe(true)
			t.expect(look.Modes.TeamDeathmatch).toBeNil()
			t.expect(look.Modes.CaptureTheFlag).toBeNil()
			t.expect(typeof(look.Color)).toBe("Color3")
			t.expect(look.BubbleSize > 5).toBe(true)
			t.expect(look.ArmCoat > 1).toBe(true)
		end)

		t.it("coats the shown first-person arms in ForceField material, welded, and takes it off", function()
			local holder = Instance.new("Folder")
			local view = FpsViewModel.new({
				Parent = function(): Instance?
					return holder
				end,
			})
			local function coats(model: Instance): { BasePart }
				local list: { BasePart } = {}
				for _, item in model:GetDescendants() do
					if item:IsA("BasePart") and string.sub(item.Name, 1, 11) == "SpawnShield" then
						table.insert(list, item)
					end
				end
				return list
			end
			view:SetShield(true) -- no rig shown: nothing in the world
			t.expect(#coats(holder)).toBe(0)
			-- a stand-in for a drawn rig: a hidden anchored Root and one visible arm on a Motor6D
			local model = Instance.new("Model")
			local root = Instance.new("Part")
			root.Name = "Root"
			root.Anchored = true
			root.Transparency = 1
			root.Parent = model
			local arm = Instance.new("Part")
			arm.Name = "LeftArm"
			arm.Size = Vector3.new(1, 1, 3)
			arm.Parent = model
			local motor = Instance.new("Motor6D")
			motor.Part0 = root
			motor.Part1 = arm
			motor.Parent = arm
			model.Parent = holder
			local raw = view :: any
			raw._rig = { Model = model, Name = "Stand-in" }
			raw._shown = true
			view:SetShield(true, Color3.new(0, 1, 0), 1.1)
			local list = coats(model)
			t.expect(#list).toBe(1) -- the visible arm only
			local shell = list[1]
			t.expect(shell.Material).toBe(Enum.Material.ForceField)
			t.expect(shell.Size).toBeCloseTo(Vector3.new(1.1, 1.1, 3.3), EPSILON)
			t.expect(shell.CanCollide or shell.CanQuery or shell.CanTouch).toBe(false)
			local weld = shell:FindFirstChildWhichIsA("WeldConstraint") :: WeldConstraint
			t.expect(weld).never.toBeNil()
			t.expect(weld.Part0).toBe(arm)
			t.expect(shell:FindFirstChildWhichIsA("Motor6D")).toBeNil() -- the arm's joint is not copied
			view:SetShield(true, Color3.new(0, 1, 0), 1.1)
			t.expect(#coats(model)).toBe(1) -- every frame: no new coat
			view:SetShield(false)
			t.expect(#coats(model)).toBe(0)
			raw._rig = nil
			raw._shown = false
			view:Destroy()
			holder:Destroy()
		end)
	end)

	t.describe("the FFA map is Testing Map only", function()
		t.it("the rotation, the quick-play playlist and the maps' SupportedModes", function()
			local hosts: { string } = {}
			for _, entry in RotationConfig.Maps do
				if table.find(entry.Modes, "FreeForAll") ~= nil then
					table.insert(hosts, entry.MapId)
				end
			end
			t.expect(hosts).toEqual({ "TestingMap" })
			t.expect(QueueConfig.Playlists.QuickFreeForAll.MapPool).toEqual({ "TestingMap" })
			t.expect(QueueConfig.Playlists.QuickGunGame.MapPool).toBeNil() -- Gun Game is unchanged
			local manager = MapManager.new({
				GetMapsFolder = function(): Instance?
					return ServerStorage:FindFirstChild("Maps")
				end,
				TargetParent = Instance.new("Folder"),
				DefaultMaxPlayers = 8,
			})
			t.expect(manager:SupportsMode("TidewaterPlaza", "FreeForAll")).toBe(false)
			for _, modeId in { "TeamDeathmatch", "CaptureTheFlag", "TurfWar", "GunGame" } do
				t.expect(manager:SupportsMode("TidewaterPlaza", modeId)).toBe(true)
			end
			t.expect(manager:SupportsMode("TestingMap", "FreeForAll")).toBe(true)
			local ffaMaps: { string } = {}
			for _, mapId in manager:GetMapIds() do
				if mapId ~= "SpecArena" and manager:SupportsMode(mapId, "FreeForAll") then
					table.insert(ffaMaps, mapId)
				end
			end
			t.expect(ffaMaps).toEqual({ "TestingMap" })
		end)

		t.it("Testing Map has random spawn points in and around it, and keeps its bases for team modes", function()
			local map = (ServerStorage :: any).Maps.TestingMap :: Model
			local list = SpawnModel.readPoints(map)
			t.expect(#list >= 16).toBe(true)
			local bounds = MapQuery.getBounds(map) :: any
			local levels: { [number]: boolean } = {}
			for index, point in list do
				t.expect(point:HasTag("SpawnPoint")).toBe(false)
				t.expect(point.Anchored).toBe(true)
				t.expect(point.CanCollide).toBe(false)
				t.expect(point.CanQuery).toBe(false)
				t.expect(point.CanTouch).toBe(false)
				t.expect(point.Transparency).toBe(1)
				local top = topOf(point)
				if bounds ~= nil then
					t.expect(top.X > bounds.MinX and top.X < bounds.MaxX).toBe(true)
					t.expect(top.Z > bounds.MinZ and top.Z < bounds.MaxZ).toBe(true)
					t.expect(top.Y > bounds.MinY and top.Y < bounds.MaxY).toBe(true)
				end
				levels[math.floor(top.Y + 0.5)] = true
				for other = index + 1, #list do
					t.expect((topOf(list[other]) - top).Magnitude >= 30).toBe(true)
				end
			end
			local levelCount = 0
			for _ in levels do
				levelCount += 1
			end
			t.expect(levelCount >= 3).toBe(true) -- the ground floor and the raised floors
			t.expect(map:FindFirstChild("TeamForcefields")).never.toBeNil()
		end)
	end)
end
