--!strict
-- BotBrain decisions against a fake world (open floor nav grid, scripted ink and enemies): painting,
-- refilling (puddle, swim), fighting (reaction, aim, trigger), retreating, idling, super jump.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Bots = ServerScriptService:WaitForChild("Server"):WaitForChild("Bots")
local BotBrain = (require :: any)(Bots:WaitForChild("BotBrain"))
local NavGrid = (require :: any)(Bots:WaitForChild("NavGrid"))
local Navigator = (require :: any)(Bots:WaitForChild("Navigator"))

local DT = 1 / 30
local FRESH = BotConfig.Difficulties.Fresh

local graph = NavGrid.Build({
	Shapes = { MapGeometry.fromBox(CFrame.new(0, -2, 0), Vector3.new(160, 4, 160), "Block", true) },
	Bounds = { MinX = -80, MaxX = 80, MinY = -10, MaxY = 40, MinZ = -80, MaxZ = 80 },
	Pads = { { TeamId = 1, Top = Vector3.new(0, 0, -70) }, { TeamId = 2, Top = Vector3.new(0, 0, 70) } },
})

local function makeSelf(overrides: { [string]: any }?): any
	local me: { [string]: any } = {
		Id = 1,
		TeamId = 1,
		OwnerId = 1,
		Feet = Vector3.new(0, 0, -30),
		Velocity = Vector3.zero,
		Grounded = true,
		OnOwnInk = false,
		OnGrate = false,
		ClimbCapped = false,
		Ink = 1,
		InkAmount = 100,
		Health = 1,
		LastDamageAt = -math.huge,
		Alive = true,
		Active = true,
		Scripted = false,
		BodyYaw = 0,
		Archetype = "Shooter",
		Range = 50,
		PreferredRange = 35,
		DodgeDistance = nil,
		ProjectileSpeed = 136,
		WeaponBusy = false,
		Held = false,
		Rolling = false,
		Streaming = false,
		SpecialId = "TidalSlam",
		SpecialReady = false,
		SpecialRange = 18,
		ActiveSpecial = nil,
		SubWeaponId = "InkGrenade",
		BombRules = nil,
		CanSuperJump = false,
	}
	local fields: { [string]: any } = overrides or {}
	for key, value in fields do
		me[key] = value
	end
	return me
end

local function makeWorld(stats: any?, enemies: { any }?): any
	local list: { any } = enemies or {}
	return {
		Graph = graph,
		Ink = nil,
		LineOfSight = function(_from: Vector3, _to: Vector3): boolean
			return true
		end,
		RegionStats = function(_position: Vector3, _radius: number, _owner: number): any
			return stats or { Own = 0, Enemy = 0, Empty = 1, Samples = 20 }
		end,
		Enemies = list,
		Lookup = function(id: number): any
			for _, candidate in list do
				if candidate.Id == id then
					return candidate
				end
			end
			return nil
		end,
		Others = {},
		Teammates = {},
		TeammateGoals = {},
		OwnPad = Vector3.new(0, 0, -70),
		EnemyPad = Vector3.new(0, 0, 70),
		EnemyZone = 2,
		CanAffordOptional = function(): boolean
			return true
		end,
		OwnerAt = function(_position: Vector3, _normal: Vector3): number
			return 0
		end,
		Objectives = {},
	}
end

-- Runs the brain for `seconds`, advancing path searches like the service does. Returns the last intent.
local function run(brain: any, me: any, world: any, from: number, seconds: number, each: ((intent: any, now: number) -> ())?): any
	local intent = nil
	local steps = math.floor(seconds / DT + 0.5)
	for step = 1, steps do
		local now = from + step * DT
		intent = BotBrain.Update(brain, DT, me, world, now)
		Navigator.Advance(brain.Nav, 10000)
		if each then
			each(intent, now)
		end
	end
	return intent
end

return function(t: TestKit.Context)
	t.it("paints: picks a goal on the field, walks toward it and fires at the ground ahead", function()
		local brain = BotBrain.new(FRESH, 7, 0)
		local me = makeSelf()
		local world = makeWorld()
		local fired, moved = 0, 0
		local intent = run(brain, me, world, 0, 1.5, function(intent: any)
			if intent.Fire then
				fired += 1
			end
			if intent.Move.Magnitude > 0.5 then
				moved += 1
			end
		end)
		t.expect(brain.Utility.Mode).toBe("Paint")
		t.expect(brain.GoalPosition).never.toBeNil()
		local goalNode = NavGrid.Nearest(graph, brain.GoalPosition, 1)
		t.expect(graph.Zone[goalNode]).toBe(0) -- never a spawn zone
		t.expect(Navigator.HasPath(brain.Nav)).toBe(true)
		t.expect(fired > 30).toBe(true)
		t.expect(moved > 20).toBe(true)
		-- Aiming down at the floor ahead (INKWAVE -0.42 rad for shooters), the point on the ground.
		t.expect(intent.AimPitch).toBeCloseTo(-0.42, 0.05)
		t.expect(intent.AimPoint.Y).toBeCloseTo(me.Feet.Y, 1e-6)
		t.expect(intent.Squid).toBe(false)
	end)

	t.it("walks to a nearby nav node when its path searches never end with a path (search rescue)", function()
		local brain = BotBrain.new(FRESH, 21, 0)
		local me = makeSelf()
		local world = makeWorld()
		local rescueAt = BotConfig.Steering.SearchRescue
		local movedBefore, movedAfter = 0, 0
		local steps = math.floor((rescueAt + 1.5) / DT + 0.5)
		for step = 1, steps do
			local now = step * DT
			-- the searches are never advanced (as when every one fails or is restarted): no path ever
			local intent = BotBrain.Update(brain, DT, me, world, now)
			if intent.Move.Magnitude > 0.5 then
				if now < rescueAt - 0.1 then
					movedBefore += 1
				elseif now > rescueAt + 0.2 then
					movedAfter += 1
				end
			end
		end
		t.expect(Navigator.HasPath(brain.Nav)).toBe(false)
		t.expect(Navigator.IsSearching(brain.Nav)).toBe(true)
		t.expect(movedBefore).toBe(0) -- waiting for its path, standing
		t.expect((brain.Counters.SearchRescues or 0) >= 1).toBe(true)
		t.expect(movedAfter > 10).toBe(true) -- walking to the rescue node
	end)

	t.it("stops painting where the ground ahead is already its own, and swims through it", function()
		local brain = BotBrain.new(FRESH, 8, 0)
		local me = makeSelf({ OnOwnInk = true })
		local world = makeWorld({ Own = 0.9, Enemy = 0, Empty = 0.1, Samples = 20 })
		local intent = run(brain, me, world, 0, 0.5)
		t.expect(intent.Fire).toBe(false)
		-- A far goal (> 5 m) through own ink: travel as a squid.
		if Navigator.PathRemaining(brain.Nav, me.Feet) > BotConfig.Paint.SwimTravelDistance then
			t.expect(intent.Squid).toBe(true)
		end
	end)

	t.it("refills: paints a puddle when no own ink is near, then swims in it", function()
		local brain = BotBrain.new(FRESH, 9, 0)
		local me = makeSelf({ Ink = 0.1, InkAmount = 10 })
		local world = makeWorld({ Own = 0, Enemy = 0, Empty = 1, Samples = 20 })
		local intent = run(brain, me, world, 0, 0.6)
		t.expect(brain.Utility.Mode).toBe("Refill")
		t.expect(intent.Fire).toBe(true) -- the puddle
		t.expect(intent.Squid).toBe(false)
		t.expect(intent.AimPitch < -0.7).toBe(true)
		me.OnOwnInk = true
		intent = run(brain, me, world, 0.6, 0.2)
		t.expect(intent.Squid).toBe(true)
		t.expect(intent.Fire).toBe(false)
		-- Refilled past the drawn 85-95 %: back to painting.
		me.Ink, me.InkAmount = 0.97, 97
		run(brain, me, world, 0.8, 0.1)
		t.expect(brain.Utility.Mode).toBe("Paint")
	end)

	t.it("fights: reacts after its reaction time, then fires once the actual aim is on the target", function()
		local brain = BotBrain.new(FRESH, 10, 0)
		local me = makeSelf({ Feet = Vector3.new(0, 0, 0) })
		local enemy = { Id = 2, Feet = Vector3.new(0, 0, -30), Velocity = Vector3.zero, Squid = false, Submerged = false, Alive = true }
		local world = makeWorld(nil, { enemy })
		local firstShot: number? = nil
		run(brain, me, world, 0, 2, function(intent: any, now: number)
			if intent.Fire and firstShot == nil then
				firstShot = now
			end
		end)
		t.expect(brain.Utility.Mode).toBe("Fight")
		t.expect(brain.Perception.TargetId).toBe(2)
		t.expect(firstShot).never.toBeNil()
		-- Not before the reaction delay after the first sighting.
		t.expect((firstShot :: number) >= brain.Perception.ReadyAt - 1e-6).toBe(true)
		-- The aim is on the target (it stands still: yaw toward -Z, i.e. Roblox yaw 0).
		t.expect(math.abs(brain.Aim.Yaw) < 0.2).toBe(true)
		t.expect(brain.Intent.FaceAim).toBe(true)
	end)

	t.it("does not shoot a target out of range, and swims in over own ink", function()
		local brain = BotBrain.new(FRESH, 11, 0)
		local me = makeSelf({ Feet = Vector3.new(0, 0, 0), OnOwnInk = true })
		local enemy = { Id = 2, Feet = Vector3.new(0, 0, -75), Velocity = Vector3.zero, Squid = false, Submerged = false, Alive = true }
		local world = makeWorld(nil, { enemy })
		local fired = false
		local intent = run(brain, me, world, 0, 1.5, function(intent: any)
			fired = fired or intent.Fire
		end)
		t.expect(brain.Utility.Mode).toBe("Fight")
		t.expect(fired).toBe(false)
		t.expect(intent.Squid).toBe(true)
	end)

	t.it("retreats from a losing duel: swims away through own ink, runs as a kid elsewhere", function()
		local brain = BotBrain.new(FRESH, 12, 0)
		local me = makeSelf({ Feet = Vector3.new(0, 0, 0), Health = 0.15, LastDamageAt = 0, OnOwnInk = true })
		local enemy = { Id = 2, Feet = Vector3.new(0, 0, -20), Velocity = Vector3.zero, Squid = false, Submerged = false, Alive = true }
		local world = makeWorld({ Own = 0.8, Enemy = 0, Empty = 0.2, Samples = 20 }, { enemy })
		local intent = run(brain, me, world, 0, 1)
		t.expect(brain.Utility.Mode).toBe("Retreat")
		t.expect(intent.Squid).toBe(true)
		t.expect(intent.Fire).toBe(false)
		me.OnOwnInk = false -- a dry squid is half as fast as a running kid
		intent = run(brain, me, world, 1, DT)
		t.expect(brain.Utility.Mode).toBe("Retreat")
		t.expect(intent.Squid).toBe(false)
	end)

	t.it("carries the enemy flag home in kid form (Capture the Flag)", function()
		local brain = BotBrain.new(FRESH, 14, 0)
		local me = makeSelf({ Feet = Vector3.new(0, 0, 40), OnOwnInk = true })
		local world = makeWorld({ Own = 1, Enemy = 0, Empty = 0, Samples = 20 })
		world.Objectives = {
			{ Id = "A", Kind = "Flag", TeamId = 1, Status = "Home", Position = Vector3.new(0, 0, -50), HomePosition = Vector3.new(0, 0, -50) },
			{ Id = "B", Kind = "Flag", TeamId = 2, Status = "Carried", Position = me.Feet, HomePosition = Vector3.new(0, 0, 50), CarrierId = me.Id },
		}
		local squids = 0
		local intent = run(brain, me, world, 0, 1, function(intent: any)
			if intent.Squid then
				squids += 1
			end
		end)
		t.expect(brain.Utility.Mode).toBe("Objective")
		t.expect(brain.Plan.Kind).toBe("Carry")
		t.expect(squids).toBe(0) -- never squid while carrying, even far away on own ink
		t.expect(Navigator.HasPath(brain.Nav)).toBe(true)
		local last = brain.Nav.Path[#brain.Nav.Path]
		t.expect((NavGrid.Position(graph, last) - Vector3.new(0, 0, -50)).Magnitude < 4).toBe(true)
		t.expect(intent.Move.Z < 0).toBe(true) -- heading home (-Z)
	end)

	t.it("idles outside live play and when dead; may super jump after a respawn", function()
		local brain = BotBrain.new(FRESH, 13, 0)
		local world = makeWorld()
		local idle = BotBrain.Update(brain, DT, makeSelf({ Active = false }), world, 1)
		t.expect(idle.Move).toEqual(Vector3.zero)
		t.expect(idle.Fire).toBe(false)
		local dead = BotBrain.Update(brain, DT, makeSelf({ Alive = false }), world, 2)
		t.expect(dead.Fire).toBe(false)
		t.expect(Navigator.HasPath(brain.Nav)).toBe(false)
		-- Respawns with a far teammate up the field: over many lives about half of them jump.
		world.Teammates = { { Id = 5, Feet = Vector3.new(0, 0, 40), Alive = true, Available = true } }
		local jumps = 0
		for life = 1, 40 do
			BotBrain.Update(brain, DT, makeSelf({ Alive = false }), world, 10 + life)
			local intent = BotBrain.Update(brain, DT, makeSelf({ CanSuperJump = true, Feet = Vector3.new(0, 0, -60) }), world, 10.5 + life)
			if intent.SuperJumpTo == 5 then
				jumps += 1
			end
		end
		t.expect(jumps >= 10 and jumps <= 30).toBe(true)
	end)

	t.it("chargers keep charging while the target blinks out of sight; the release waits for the aim", function()
		local brain = BotBrain.new(FRESH, 21, 0)
		local me = makeSelf({ Feet = Vector3.new(0, 0, 0), Archetype = "Charger", Range = 97.2, PreferredRange = 86.4 })
		local enemy = { Id = 2, Feet = Vector3.new(0, 0, -60), Velocity = Vector3.zero, Squid = false, Submerged = false, Alive = true }
		local world = makeWorld(nil, { enemy })
		local seen = true
		world.LineOfSight = function(_from: Vector3, _to: Vector3): boolean
			return seen
		end
		local held, fired = 0, 0
		run(brain, me, world, 0, 1.5, function(intent: any)
			if intent.Hold then
				held += 1
			end
			if intent.Fire then
				fired += 1
			end
		end)
		t.expect(brain.Utility.Mode).toBe("Fight")
		t.expect(held > 0).toBe(true)
		t.expect(fired > 0).toBe(true)
		t.expect(brain.Intent.Painting).toBe(false)
		t.expect(brain.Intent.TargetDistance).toBeCloseTo(60, 1e-3)
		-- Out of sight: still charging (the target is remembered), never releasing.
		seen = false
		local heldBlind, firedBlind = 0, 0
		run(brain, me, world, 1.5, 1.8, function(intent: any, now: number)
			if now > 1.5 + BotConfig.Perception.SeeMemory + 0.1 then
				if intent.Hold then
					heldBlind += 1
				end
				if intent.Fire then
					firedBlind += 1
				end
			end
		end)
		t.expect(heldBlind > 0).toBe(true)
		t.expect(firedBlind).toBe(0)
	end)

	t.it("paints with charge-up weapons (hold + painting) and rollers only while moving", function()
		for _, archetype in { "Charger", "Splatling", "Roller" } do
			local brain = BotBrain.new(FRESH, 22, 0)
			local me = makeSelf({ Archetype = archetype })
			local world = makeWorld()
			local holds, painting, still = 0, 0, 0
			run(brain, me, world, 0, 1.5, function(intent: any)
				if intent.Hold then
					holds += 1
					if intent.Move.Magnitude < 1e-3 then
						still += 1
					end
				end
				if intent.Painting then
					painting += 1
				end
			end)
			t.expect(brain.Utility.Mode).toBe("Paint")
			t.expect(holds > 20).toBe(true)
			t.expect(painting > 20).toBe(true)
			if archetype == "Roller" then
				t.expect(still <= 2).toBe(true) -- a roller paints by rolling: only while it moves
			end
		end
	end)

	t.it("dualies roll to a side when an enemy is close while firing (rate-based, with a cooldown)", function()
		local brain = BotBrain.new(FRESH, 23, 0)
		local me = makeSelf({ Feet = Vector3.new(0, 0, 0), Archetype = "Dualies", Range = 44, PreferredRange = 30.8, DodgeDistance = 22 })
		local enemy = { Id = 2, Feet = Vector3.new(0, 0, -16), Velocity = Vector3.zero, Squid = false, Submerged = false, Alive = true }
		local world = makeWorld(nil, { enemy })
		local rolls: { Vector3 } = {}
		local times: { number } = {}
		run(brain, me, world, 0, 6, function(intent: any, now: number)
			if intent.Dodge ~= nil then
				table.insert(rolls, intent.Dodge)
				table.insert(times, now)
			end
		end)
		t.expect(brain.Counters.Dodges).toBe(nil) -- dualies never hop to dodge
		t.expect(#rolls > 0).toBe(true)
		for index, roll in rolls do
			-- Sideways: perpendicular to the line to the enemy (-Z).
			t.expect(math.abs(roll.Z) < 1e-3).toBe(true)
			t.expect(math.abs(math.abs(roll.X) - 1) < 1e-3).toBe(true)
			if index > 1 then
				t.expect(times[index] - times[index - 1] >= BotConfig.Weapons.DualiesRollCooldown[1] - 1e-6).toBe(true)
			end
		end
	end)

	t.it("throws a bomb at the target's feet inside the sub's window, and steers a Tidal Slam at it", function()
		local brain = BotBrain.new(FRESH, 24, 0)
		local rules = { MinRange = 20, MaxRange = 56, MinInk = 78, InkCost = 70 }
		local me = makeSelf({ Feet = Vector3.new(0, 0, 0), BombRules = rules })
		local enemy = { Id = 2, Feet = Vector3.new(0, 0, -34), Velocity = Vector3.zero, Squid = false, Submerged = false, Alive = true }
		local world = makeWorld(nil, { enemy })
		local bomb: Vector3? = nil
		run(brain, me, world, 0, 40, function(intent: any)
			if intent.Bomb ~= nil and bomb == nil then
				bomb = intent.Bomb
			end
		end)
		t.expect(bomb).never.toBeNil()
		t.expect(((bomb :: Vector3) - enemy.Feet).Magnitude < 1e-3).toBe(true)
		-- A running Tidal Slam: steer toward the target, full input beyond the ramp distance.
		local slamming = makeSelf({ Feet = Vector3.new(0, 0, 0), Scripted = true, ActiveSpecial = "TidalSlam" })
		local intent = BotBrain.Update(brain, DT, slamming, world, 41)
		t.expect(intent.Steer).never.toBeNil()
		t.expect((intent.Steer - Vector3.new(0, 0, -1)).Magnitude < 1e-3).toBe(true)
		t.expect(intent.Move).toEqual(Vector3.zero)
		t.expect(intent.Fire).toBe(false)
	end)
end
