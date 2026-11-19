--!strict
--[[
	Maps/BaseFields (2026-10-11, base forcefields; reference/base_forcefields/CHANGES.md): the field geometry (a panel
	stops a segment from both sides, zones, the shelter and paint rules), WorldQuery ending casts on a panel, the
	MovementValidator fence, NavGrid base zones, the Super Jump landing rule, DamageModel's shelter hook, the
	MapValidator Field.* rules, and every rotation map's field data: both teams have panels and a zone holding their
	pads, and no straight line from outside a base into it is clear of panels and solid geometry (pure geometry on the
	ServerStorage.Maps templates: MapGeometry.raycast over every collidable part).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local BaseFieldConfig = require(ReplicatedStorage.Shared.Config.BaseFieldConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local BaseFields = require(ReplicatedStorage.Shared.Maps.BaseFields)
local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local MapValidator = require(ServerStorage.DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only
local WorldQuery = require(ReplicatedStorage.Shared.Weapons.WorldQuery)
local MovementValidator = require(ServerScriptService.Server.Services.MovementValidationService.MovementValidator)
local NavGrid = require(ServerScriptService.Server.Bots.NavGrid)
local SuperJumpModel = require(ServerScriptService.Server.Services.SuperJumpService.SuperJumpModel)
local DamageModel = require(ServerScriptService.Server.Services.DamageService.DamageModel)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SuperJumpWorld = require(script.Parent.Parent.SuperJump.Support.FakeWorld)
local DamageFakes = require(script.Parent.Parent.Damage.Support.DamageFakes)

type Box = BaseFields.Box

local Id = CharacterState.Id
local TICK = 1 / 30
local FAR = Vector3.new(0, 20000, 0) -- nothing in Workspace up here: WorldQuery's raycast finds no geometry

-- A panel in the plane z = 0 (1 thick, 20 wide, 10 tall) and team 2's zone behind it (z 0.5 .. 20.5).
local function panelAt(origin: Vector3, teamId: number): Box
	return BaseFields.box(CFrame.new(origin + Vector3.new(0, 5, 0)), Vector3.new(20, 10, 1), teamId)
end
local function zoneAt(origin: Vector3, teamId: number): Box
	return BaseFields.box(CFrame.new(origin + Vector3.new(0, 5, 10.5)), Vector3.new(20, 10, 20), teamId)
end

local function groundSample(time: number): MovementValidator.Sample
	return { Grounded = true, OwnerId = 0, Relation = "Neutral", Normal = Vector3.yAxis, Part = nil, Height = 0, Time = time }
end

-- Every collidable part of a map template as an exact shape (what NavBuilder / the validator use).
local function solidsOf(map: Instance): { MapGeometry.Shape }
	local shapes: { MapGeometry.Shape } = {}
	for _, descendant in map:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.CanCollide then
			table.insert(shapes, MapGeometry.fromPart(descendant))
		end
	end
	return shapes
end

-- Whether a collidable shape lies on the segment a -> b.
local function solidBetween(shapes: { MapGeometry.Shape }, a: Vector3, b: Vector3): boolean
	local delta = b - a
	local length = delta.Magnitude
	if length < 1e-6 then
		return false
	end
	local direction = delta / length
	local lowV, highV = a:Min(b), a:Max(b)
	for _, shape in shapes do
		local minV, maxV = shape.Min, shape.Max
		if highV.X >= minV.X and lowV.X <= maxV.X and highV.Y >= minV.Y and lowV.Y <= maxV.Y and highV.Z >= minV.Z and lowV.Z <= maxV.Z then
			local distance = MapGeometry.raycast(shape, a, direction, length)
			if distance ~= nil then
				return true
			end
		end
	end
	return false
end

local function inSolid(shapes: { MapGeometry.Shape }, point: Vector3): boolean
	for _, shape in shapes do
		if MapGeometry.contains(shape, point, 0.3) then
			return true
		end
	end
	return false
end

-- The rotation maps that have team pads (every one of them must have base fields).
local function rotationMaps(): { Model }
	local maps: { Model } = {}
	local folder = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
	if folder == nil then
		return maps
	end
	for _, entry in RotationConfig.Maps do
		local map = folder:FindFirstChild(entry.MapId)
		if map ~= nil and map:IsA("Model") then
			local pads = MapQuery.getSpawnPads(map)
			if pads[1] ~= nil and pads[2] ~= nil then
				table.insert(maps, map)
			end
		end
	end
	return maps
end

return function(t: TestKit.Context)
	t.afterEach(function()
		BaseFields.SetOverride(nil)
	end)

	t.describe("geometry", function()
		t.it("a panel stops a segment from either side, at its face, with the normal toward the shooter", function()
			local panel = panelAt(Vector3.zero, 1)
			local front = BaseFields.castBoxes({ panel }, Vector3.new(0, 5, -10), Vector3.new(0, 0, 20)) :: BaseFields.Hit
			t.expect(front).toBeTruthy()
			t.expect(front.Fraction).toBeCloseTo(0.475, 1e-6)
			t.expect((front.Normal - Vector3.new(0, 0, -1)).Magnitude).toBeLessThan(1e-6)
			t.expect((front.Position - Vector3.new(0, 5, -0.5)).Magnitude).toBeLessThan(1e-6)
			t.expect(front.TeamId).toBe(1)
			local back = BaseFields.castBoxes({ panel }, Vector3.new(0, 5, 10), Vector3.new(0, 0, -20)) :: BaseFields.Hit
			t.expect(back.Fraction).toBeCloseTo(0.475, 1e-6)
			t.expect((back.Normal - Vector3.new(0, 0, 1)).Magnitude).toBeLessThan(1e-6)
			-- a slanted shot and a rotated panel
			local turned = BaseFields.box(CFrame.new(0, 5, 0) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(1, 10, 20), 1)
			local slanted = BaseFields.castBoxes({ turned }, Vector3.new(-6, 2, -10), Vector3.new(6, 6, 20)) :: BaseFields.Hit
			t.expect(slanted).toBeTruthy()
			t.expect(slanted.Normal.Z).toBeLessThan(-0.99)
		end)

		t.it("misses beside, above and short of a panel; a segment starting inside it stops at once", function()
			local panel = panelAt(Vector3.zero, 1)
			t.expect(BaseFields.castBoxes({ panel }, Vector3.new(0, 11, -10), Vector3.new(0, 0, 20))).toBeNil()
			t.expect(BaseFields.castBoxes({ panel }, Vector3.new(11, 5, -10), Vector3.new(0, 0, 20))).toBeNil()
			t.expect(BaseFields.castBoxes({ panel }, Vector3.new(0, 5, -10), Vector3.new(0, 0, 9))).toBeNil()
			t.expect(BaseFields.castBoxes({ panel }, Vector3.new(0, 5, -10), Vector3.new(0, 0, -20))).toBeNil()
			local inside = BaseFields.castBoxes({ panel }, Vector3.new(0, 5, 0.2), Vector3.new(0, 0, 20)) :: BaseFields.Hit
			t.expect(inside.Fraction).toBe(0)
			t.expect(inside.Normal.Z).toBeLessThan(-0.99)
		end)

		t.it("the nearest of several panels wins", function()
			local near = panelAt(Vector3.new(0, 0, 5), 1)
			local far = panelAt(Vector3.new(0, 0, 12), 2)
			local hit = BaseFields.castBoxes({ far, near }, Vector3.new(0, 5, -10), Vector3.new(0, 0, 40)) :: BaseFields.Hit
			t.expect(hit.TeamId).toBe(1)
			t.expect(hit.Fraction).toBeCloseTo(14.5 / 40, 1e-6)
		end)

		t.it("zones: containment, the enemy / own-team tests and free-for-all", function()
			local zone = zoneAt(Vector3.zero, 2)
			local inside = Vector3.new(0, 5, 10)
			t.expect(BaseFields.contains(zone, inside)).toBe(true)
			t.expect(BaseFields.contains(zone, Vector3.new(0, 5, 0))).toBe(false)
			t.expect(BaseFields.contains(zone, Vector3.new(9.8, 5, 10), 0.5)).toBe(false) -- inset
			t.expect(BaseFields.enemyZoneAt({ zone }, 1, inside)).toBe(zone)
			t.expect(BaseFields.enemyZoneAt({ zone }, 2, inside)).toBeNil()
			t.expect(BaseFields.enemyZoneAt({ zone }, 0, inside)).toBeNil() -- free-for-all
			t.expect(BaseFields.teamZoneAt({ zone }, 2, inside)).toBe(zone)
			t.expect(BaseFields.isEnemy(2, 1)).toBe(true)
			t.expect(BaseFields.isEnemy(2, 2)).toBe(false)
			t.expect(BaseFields.isEnemy(2, 0)).toBe(false)
			t.expect(BaseFields.distanceTo(zone, Vector3.new(0, 5, -3))).toBeCloseTo(3.5, 1e-6)
		end)
	end)

	t.describe("rules", function()
		t.it("shelter: hits on a victim in its own base, and out of the attacker's base, are blocked", function()
			local zone = zoneAt(Vector3.zero, 2)
			local inside, outside = Vector3.new(0, 3, 10), Vector3.new(0, 3, -20)
			t.expect(BaseFields.sheltered({ zone }, 1, 2, inside, outside)).toBe(true) -- spawn kill
			t.expect(BaseFields.sheltered({ zone }, 2, 1, outside, inside)).toBe(true) -- base camping
			t.expect(BaseFields.sheltered({ zone }, 1, 2, outside, Vector3.new(0, 3, -15))).toBe(false) -- out in the open
			t.expect(BaseFields.sheltered({ zone }, 2, 2, inside, outside)).toBe(false) -- teammates
			t.expect(BaseFields.sheltered({ zone }, 0, 0, inside, outside)).toBe(false) -- free-for-all
			t.expect(BaseFields.sheltered({}, 1, 2, inside, outside)).toBe(false)
		end)

		t.it("paint: another team's splat never reaches into a zone; own team and free-for-all are untouched", function()
			local zone = zoneAt(Vector3.zero, 2)
			local far = { Position = Vector3.new(0, 0.1, -30), Radius = 3, Stretch = 0.7 }
			t.expect(BaseFields.clipSplat({ zone }, 1, far)).toBe(far)
			local near = { Position = Vector3.new(0, 0.1, -3), Radius = 3, Stretch = 0.7 }
			local clipped = BaseFields.clipSplat({ zone }, 1, near) :: BaseFields.SplatLike
			t.expect(clipped).toBeTruthy()
			t.expect(clipped.Radius).toBeLessThan(near.Radius)
			t.expect(BaseFields.splatReach(clipped)).toBeLessThanOrEqual(BaseFields.distanceTo(zone, near.Position) + 1e-6)
			t.expect(near.Radius).toBe(3) -- the request itself is never changed
			t.expect(BaseFields.clipSplat({ zone }, 2, near)).toBe(near) -- the base's own team
			t.expect(BaseFields.clipSplat({ zone }, 0, near)).toBe(near) -- free-for-all
			t.expect(BaseFields.clipSplat({ zone }, 1, { Position = Vector3.new(0, 1, 10), Radius = 2 })).toBeNil()
			local stripe = { Position = Vector3.new(0, 0.1, -2), Radius = 2, Shape = "Stripe", Length = 6 }
			local band = BaseFields.clipSplat({ zone }, 1, stripe) :: BaseFields.SplatLike
			t.expect(band.Radius).toBeLessThan(2)
			t.expect((band.Length :: number) / 6).toBeCloseTo(band.Radius / 2, 1e-6)
		end)
	end)

	t.describe("damage (DamageModel.IsSheltered)", function()
		t.it("a sheltered hit is blocked like spawn protection; other hits and attacker-less damage land", function()
			local world = DamageFakes.world()
			world.AddCombatant(1, { Team = 1 })
			world.AddCombatant(2, { Team = 2 })
			world.AddCombatant(4, { Team = 2 })
			world.Feet[1] = Vector3.new(0, 0, 0)
			world.Feet[2] = Vector3.new(10, 0, 0)
			world.Feet[4] = Vector3.new(0, 0, 10)
			local env = world.DamageEnv()
			local asked = 0
			env.IsSheltered = function(request: any): boolean
				asked += 1
				return request.VictimId == 2 -- victim 2 stands in its own base
			end
			local model = DamageModel.new(env, { Damaged = Signal.new() :: any, Eliminated = Signal.new() :: any })
			model:Connect()
			model:TrackExisting()
			local blocked = model:ApplyDamage({ VictimId = 2, AttackerId = 1, Amount = 30, SourceKind = "Weapon" })
			t.expect(blocked.Blocked).toBe(true)
			t.expect(blocked.Applied).toBe(0)
			t.expect(model:GetHealth(2)).toBe(PlayerConfig.Health.Max)
			local landed = model:ApplyDamage({ VictimId = 4, AttackerId = 1, Amount = 30, SourceKind = "Weapon" })
			t.expect(landed.Applied).toBe(30)
			local before = asked
			local environment = model:ApplyDamage({ VictimId = 2, Amount = 10, SourceKind = "Environment" })
			t.expect(environment.Applied).toBe(10) -- no attacker: never sheltered (and never asked)
			t.expect(asked).toBe(before)
			model:Destroy()
		end)
	end)

	t.describe("shots (WorldQuery)", function()
		t.it("a cast through a live panel ends on it from both sides; IsBlocked sees it", function()
			BaseFields.SetOverride({ Panels = { panelAt(FAR, 1) }, Zones = {} })
			local query = WorldQuery.new()
			local hit = query:Cast(FAR + Vector3.new(0, 5, -10), Vector3.new(0, 0, 20))
			t.expect(hit).toBeTruthy()
			t.expect((hit :: any).Fraction).toBeCloseTo(0.475, 1e-6)
			t.expect(query:IsBlocked(FAR + Vector3.new(0, 5, 10), FAR + Vector3.new(0, 5, -10))).toBe(true)
			t.expect(query:IsBlocked(FAR + Vector3.new(0, 15, 10), FAR + Vector3.new(0, 15, -10))).toBe(false)
			BaseFields.SetOverride(nil)
			t.expect(query:Cast(FAR + Vector3.new(0, 5, -10), Vector3.new(0, 0, 20))).toBeNil()
		end)
	end)

	t.describe("client (BaseFieldController)", function()
		t.it("enemy panels get a local collider, own-team panels none; a team change swaps them; map parts untouched", function()
			local StarterPlayer = game:GetService("StarterPlayer")
			local Workspace = game:GetService("Workspace")
			local controller = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.BaseFieldController) :: any
			local mine = Instance.new("Part")
			mine.CanCollide = false
			mine.CFrame = CFrame.new(FAR)
			local theirs = Instance.new("Part")
			theirs.CanCollide = false
			theirs.CFrame = CFrame.new(FAR + Vector3.new(0, 0, 30))
			local holder = Instance.new("Folder")
			holder.Name = "BaseFieldsSpecPanels"
			holder.Archivable = false
			mine.Parent = holder
			theirs.Parent = holder
			holder.Parent = Workspace
			local function boxOf(part: BasePart, team: number): Box
				return BaseFields.box(part.CFrame, part.Size, team, part)
			end
			BaseFields.SetOverride({ Panels = { boxOf(mine, 1), boxOf(theirs, 2) }, Zones = {} })
			local function colliders(): { BasePart }
				local found: { BasePart } = {}
				local folder = Workspace:FindFirstChild("BaseFieldColliders")
				for _, child in if folder ~= nil then folder:GetChildren() else {} do
					if child:IsA("BasePart") then
						table.insert(found, child)
					end
				end
				return found
			end
			local ok, problem = pcall(function()
				controller.Apply(1)
				local list = colliders()
				t.expect(#list).toBe(1)
				t.expect(list[1].CanCollide).toBe(true)
				t.expect((list[1].Position - theirs.Position).Magnitude).toBeLessThan(1e-3)
				t.expect(theirs.CanCollide or mine.CanCollide).toBe(false) -- the map parts are never changed
				controller.Apply(2)
				list = colliders()
				t.expect(#list).toBe(1)
				t.expect((list[1].Position - mine.Position).Magnitude).toBeLessThan(1e-3)
				controller.Apply(0) -- free-for-all
				t.expect(#colliders()).toBe(0)
			end)
			BaseFields.SetOverride(nil)
			controller.Apply(0)
			holder:Destroy()
			local folder = Workspace:FindFirstChild("BaseFieldColliders")
			if folder ~= nil then
				folder:Destroy()
			end
			if not ok then
				error(problem, 0)
			end
		end)
	end)

	t.describe("movement (MovementValidator fence)", function()
		local TEAM: { [number]: number } = { [1] = 1, [2] = 2 }
		local zone = zoneAt(Vector3.zero, 2)

		local function setup(): (MovementValidator.Validator, { { Category: string } })
			local reports: { { Category: string } } = {}
			local validator = MovementValidator.new(function(_id: number, category: string)
				table.insert(reports, { Category = category })
			end)
			validator:SetFence(function(id: number, position: Vector3): boolean
				return BaseFields.enemyZoneAt({ zone }, TEAM[id] or 0, position) ~= nil
			end)
			return validator, reports
		end

		local function count(reports: { { Category: string } }): number
			local n = 0
			for _, report in reports do
				if report.Category == "Movement.BaseField" then
					n += 1
				end
			end
			return n
		end

		-- Walks `id` along +Z from z = -10 at a run; returns the first correction and the time.
		local function walk(validator: MovementValidator.Validator, id: number, state: number): (Vector3?, string?, number)
			local speed = PlayerConfig.Movement.Run.TopSpeed * 0.8
			local time = 0
			validator:Reset(id, Vector3.new(0, 3, -10), time, nil)
			for step = 1, 120 do
				time += TICK
				local position = Vector3.new(0, 3, -10 + speed * TICK * step)
				local _, correction, reason = validator:Observe(id, time, position, groundSample(time), state)
				if correction ~= nil then
					return correction, reason, time
				end
			end
			return nil, nil, time
		end

		t.it("an enemy walking into a base is pulled back to its last position outside (reported, throttled)", function()
			local validator, reports = setup()
			local correction, reason, time = walk(validator, 1, Id.KidGround)
			t.expect(correction).toBeTruthy()
			t.expect(reason).toBe("BaseField")
			t.expect((correction :: Vector3).Z).toBeLessThan(0.5) -- outside the zone (it starts at z 0.5)
			t.expect(count(reports)).toBe(1)
			t.expect(validator:IsTrusted(1, time)).toBe(false)
			-- still inside on the next samples: pulled back to the same spot, no new report within the interval
			for _ = 1, 5 do
				time += TICK
				local _, again = validator:Observe(1, time, Vector3.new(0, 3, 4), groundSample(time), Id.KidGround)
				t.expect(again).toEqual(correction)
			end
			t.expect(count(reports)).toBe(1)
			time += BaseFieldConfig.Movement.ReportInterval
			validator:Observe(1, time, Vector3.new(0, 3, 4), groundSample(time), Id.KidGround)
			t.expect(count(reports)).toBe(2)
		end)

		t.it("the base's own team, admins, scripted states and free-for-all are never fenced", function()
			local validator, reports = setup()
			t.expect((walk(validator, 2, Id.KidGround))).toBeNil() -- team 2's own base
			local exempt = setup()
			exempt:SetExempt(1, true, "Admin", 0)
			t.expect((walk(exempt, 1, Id.KidGround))).toBeNil()
			local scripted = setup()
			t.expect((walk(scripted, 1, Id.SuperJumpTravel))).toBeNil()
			local ffa = setup()
			t.expect((walk(ffa, 7, Id.KidGround))).toBeNil() -- team 0
			t.expect(count(reports)).toBe(0)
		end)

		t.it("a history point inside the zone (a team change there) is never a pull-back target", function()
			local validator = setup()
			validator:Reset(1, Vector3.new(0, 3, 10), 0, nil)
			local _, correction, reason = validator:Observe(1, TICK, Vector3.new(0, 3, 10.3), groundSample(TICK), Id.KidGround)
			t.expect(reason).toBeNil()
			t.expect(correction).toBeNil()
		end)
	end)

	t.describe("bots (NavGrid)", function()
		t.it("nodes inside a base zone belong to its team and are never paint goals", function()
			local floor = Instance.new("Part")
			floor.Anchored = true
			floor.Size = Vector3.new(80, 2, 80)
			floor.CFrame = CFrame.new(0, -1, 0)
			local graph = NavGrid.Build({
				Shapes = { MapGeometry.fromPart(floor) },
				Bounds = { MinX = -40, MaxX = 40, MinY = -2, MaxY = 30, MinZ = -40, MaxZ = 40 },
				Pads = {},
				BaseZones = { { TeamId = 2, CFrame = CFrame.new(0, 5, 24), Size = Vector3.new(80, 12, 32) } },
			})
			floor:Destroy()
			t.expect(graph.Count).toBeGreaterThan(0)
			local inside, outside = 0, 0
			for id = 1, graph.Count do
				local z = graph.Z[id]
				if z > 8 then
					inside += 1
					t.expect(graph.Zone[id]).toBe(2)
				else
					outside += 1
					t.expect(graph.Zone[id]).toBe(0)
				end
			end
			t.expect(inside).toBeGreaterThan(0)
			t.expect(outside).toBeGreaterThan(0)
			for _, id in graph.FieldIds do
				t.expect(graph.Zone[id]).toBe(0)
			end
		end)
	end)

	t.describe("super jump", function()
		local ME, ALLY = 1, 2

		local function jumpTo(fenced: (feet: Vector3) -> boolean): any
			local world = SuperJumpWorld.new()
			world:Add(ME, 1, Id.KidGround, Vector3.new(0, 0, 40))
			world:Add(ALLY, 1, Id.KidGround, Vector3.new(30, 0, -20))
			world.Env.IsFenced = function(_id: number, feet: Vector3): boolean
				return fenced(feet)
			end
			world.Model:Submit(ME, { TargetKind = "Combatant", TargetCombatantId = ALLY })
			world:Advance(PlayerConfig.SuperJump.ChargeTime + 0.001)
			return world
		end

		t.it("a landing spot inside another team's base falls back to the teammate's feet", function()
			local allyFeet = Vector3.new(30, 0, -20)
			local world = jumpTo(function(feet: Vector3): boolean
				return (feet - allyFeet).Magnitude > 1e-3
			end)
			local launch = world:EventsOf(ME, "Launch")[1]
			t.expect(launch).toBeTruthy()
			t.expect(launch.Event.To).toEqual(allyFeet)
		end)

		t.it("the jump is cancelled when the teammate's feet are fenced too", function()
			local world = jumpTo(function(_feet: Vector3): boolean
				return true
			end)
			t.expect(#world:EventsOf(ME, "Launch")).toBe(0)
			t.expect(#world:EventsOf(ME, "Cancel")).toBeGreaterThan(0)
			t.expect(world.Model:IsJumping(ME)).toBe(false)
			t.expect(SuperJumpModel.Reason.TargetFenced).toBe("TargetFenced")
		end)
	end)

	t.describe("map validator", function()
		t.it("reports colliding, teamless, misplaced and overlapping field parts; the shipped maps are clean", function()
			local template = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder) and ServerStorage.Maps:FindFirstChild("SpecArena")
			if template == nil then
				return -- no SpecArena template in this place
			end
			local options = { CheckReachability = false, CountCells = false }
			local clean = MapValidator.Validate(template, options)
			for _, list in { clean.Errors, clean.Warnings } do
				for _, issue in list do
					t.expect(string.sub(issue.Rule, 1, 6) == "Field.").toBe(false)
				end
			end
			local map = template:Clone()
			local fields = map:FindFirstChild(Keys.MapFolders.TeamForcefields) :: Instance
			local team1 = fields:FindFirstChild("1") :: Instance
			local panel = team1:FindFirstChild("Forcefield_Front") :: BasePart
			panel.CanCollide = true
			local stray = Instance.new("Part")
			stray.Anchored = true
			stray.CanCollide = false
			stray.CanQuery = false
			stray.Name = "Stray"
			stray.Parent = fields -- no team folder, no TeamId
			local zone1 = team1:FindFirstChild("BaseZone") :: BasePart
			zone1.Size = Vector3.new(32, 37, 200) -- grows over team 2's base, its pad and both flags
			zone1.CFrame = CFrame.new(0, 17.5, 0)
			local tagged = Instance.new("Part")
			tagged.Anchored = true
			tagged.CanCollide = false
			tagged:AddTag(Keys.Tags.BaseZone)
			tagged.Parent = map:FindFirstChild("Volumes")
			local report = MapValidator.Validate(map, options)
			map:Destroy()
			t.expect(MapValidator.HasIssue(report, "Field.Collidable", "Error")).toBe(true)
			t.expect(MapValidator.HasIssue(report, "Field.Team", "Error")).toBe(true)
			t.expect(MapValidator.HasIssue(report, "Field.EnemySpawn", "Error")).toBe(true)
			t.expect(MapValidator.HasIssue(report, "Field.Overlap", "Error")).toBe(true)
			t.expect(MapValidator.HasIssue(report, "Field.Objective", "Warning")).toBe(true)
			t.expect(MapValidator.HasIssue(report, "Field.Tagged", "Warning")).toBe(true)
		end)
	end)

	t.describe("rotation maps", function()
		t.it("every rotation map with team pads has panels and a zone for both teams, holding their pads", function()
			local maps = rotationMaps()
			t.expect(#maps).toBeGreaterThan(0)
			for _, map in maps do
				local fields = BaseFields.Collect(map)
				for _, team in { 1, 2 } do
					local panels, zones = 0, 0
					for _, panel in fields.Panels do
						if panel.TeamId == team then
							panels += 1
							local part = panel.Part :: BasePart
							t.expect(part.CanCollide or part.CanQuery).toBe(false)
						end
					end
					for _, zone in fields.Zones do
						if zone.TeamId == team then
							zones += 1
						end
					end
					t.expect(panels).toBeGreaterThan(0)
					t.expect(zones).toBeGreaterThan(0)
					for _, pad in MapQuery.getSpawnPads(map)[team] do
						local point = MapQuery.getPadTop(pad) + Vector3.new(0, 3, 0)
						t.expect(BaseFields.teamZoneAt(fields.Zones, team, point) ~= nil).toBe(true)
						t.expect(BaseFields.enemyZoneAt(fields.Zones, team, point)).toBeNil()
					end
				end
			end
		end)

		t.it("no straight line from outside a base into it is clear (panels or solid geometry stop it)", function()
			for _, map in rotationMaps() do
				local control = 0 -- the same lines without the panels: the test must see them clear
				local fields = BaseFields.Collect(map)
				local shapes = solidsOf(map)
				local bounds = MapQuery.getBounds(map) :: MapQuery.Rect
				local rng = Random.new(20261011)
				for _, zone in fields.Zones do
					-- inside: the pads (+3), the zone's middle and its corners 2 studs in, out of solids
					local inside: { Vector3 } = {}
					for _, pad in MapQuery.getSpawnPads(map)[zone.TeamId] or {} do
						table.insert(inside, MapQuery.getPadTop(pad) + Vector3.new(0, 3, 0))
					end
					local half = zone.Half - Vector3.new(2, 2, 2)
					for _, offset in { Vector3.zero, Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
						local point = zone.CFrame:PointToWorldSpace(offset * half)
						if not inSolid(shapes, point) then
							table.insert(inside, point)
						end
					end
					-- outside: random points in the bounds, out of every zone and solid, plus one above the zone
					local outside: { Vector3 } = { zone.CFrame.Position + Vector3.new(0, zone.Half.Y + 12, 0) }
					local tries = 0
					while #outside < 50 and tries < 2000 do
						tries += 1
						local point = Vector3.new(
							rng:NextNumber(bounds.MinX, bounds.MaxX),
							rng:NextNumber(zone.Min.Y, math.min(bounds.MaxY, zone.Max.Y + 20)),
							rng:NextNumber(bounds.MinZ, bounds.MaxZ)
						)
						if BaseFields.zoneAt(fields.Zones, point, -1) == nil and not inSolid(shapes, point) then
							table.insert(outside, point)
						end
					end
					t.expect(#inside).toBeGreaterThan(2)
					t.expect(#outside).toBeGreaterThan(20)
					local leaks = 0
					local example = ""
					for _, from in outside do
						for _, to in inside do
							if not solidBetween(shapes, from, to) then
								control += 1
								if BaseFields.castBoxes(fields.Panels, from, to - from) == nil then
									leaks += 1
									example = string.format("%s team %d: %s -> %s", map.Name, zone.TeamId, tostring(from), tostring(to))
								end
							end
						end
					end
					if leaks > 0 then
						t.fail(string.format("%d clear line(s) into a base, e.g. %s", leaks, example))
					end
				end
				t.expect(control).toBeGreaterThan(0)
			end
		end)
	end)
end
