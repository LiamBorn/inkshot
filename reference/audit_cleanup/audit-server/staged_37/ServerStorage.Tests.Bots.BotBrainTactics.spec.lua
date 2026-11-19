--!strict
-- BotBrain with a mode tactic (Chat 45) against a fake world (open floor nav grid, pads at z = -70 / +70):
-- Team Deathmatch roam goals stay out of the enemy spawn zone and gather at the middle (Turf War's INKWAVE goals
-- drift up the field), a bot that lingers in the enemy spawn zone leaves it, spawn-protected enemies and enemies
-- camping their own spawn are not engaged, lost targets are hunted, and the super jump goes to the action.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local FlagConfig = require(ServerScriptService.Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Bots = ServerScriptService:WaitForChild("Server"):WaitForChild("Bots")
local BotBrain = (require :: any)(Bots:WaitForChild("BotBrain"))
local Navigator = (require :: any)(Bots:WaitForChild("Navigator"))
local UtilityAI = (require :: any)(Bots:WaitForChild("UtilityAI"))
local NavGrid = (require :: any)(Bots:WaitForChild("NavGrid"))

local DT = 1 / 30
local RUN_SPEED = 20 -- studs/s the fake body moves at full input
local FRESH = BotConfig.Difficulties.Fresh
local DEATHMATCH = BotConfig.Tactics.Profiles.Deathmatch
local OWN_PAD = Vector3.new(0, 0, -70)
local ENEMY_PAD = Vector3.new(0, 0, 70)

local graph = NavGrid.Build({
	Shapes = { MapGeometry.fromBox(CFrame.new(0, -2, 0), Vector3.new(160, 4, 160), "Block", true) },
	Bounds = { MinX = -80, MaxX = 80, MinY = -10, MaxY = 40, MinZ = -80, MaxZ = 80 },
	Pads = { { TeamId = 1, Top = OWN_PAD }, { TeamId = 2, Top = ENEMY_PAD } },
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
		SpecialId = "",
		SpecialReady = false,
		SpecialRange = 0,
		ActiveSpecial = nil,
		SubWeaponId = "",
		BombRules = nil,
		CanSuperJump = false,
	}
	local fields: { [string]: any } = overrides or {}
	for key, value in fields do
		me[key] = value
	end
	return me
end

-- Late in a round: the enemy has inked its base (within 60 studs of its pad), the rest of the field is ours.
local function lateRoundInk(position: Vector3, _radius: number, _owner: number): any
	local dx, dz = position.X - ENEMY_PAD.X, position.Z - ENEMY_PAD.Z
	if dx * dx + dz * dz < 60 * 60 then
		return { Own = 0, Enemy = 1, Empty = 0, Samples = 20 }
	end
	return { Own = 1, Enemy = 0, Empty = 0, Samples = 20 }
end

local function makeWorld(tactic: string?, enemies: { any }?): any
	local list: { any } = enemies or {}
	return {
		Graph = graph,
		Ink = nil,
		LineOfSight = function(_from: Vector3, _to: Vector3): boolean
			return true
		end,
		RegionStats = function(_position: Vector3, _radius: number, _owner: number): any
			return { Own = 0, Enemy = 0, Empty = 1, Samples = 20 }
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
		OwnPad = OWN_PAD,
		EnemyPad = ENEMY_PAD,
		EnemyZone = 2,
		CanAffordOptional = function(): boolean
			return true
		end,
		OwnerAt = function(_position: Vector3, _normal: Vector3): number
			return 0
		end,
		Objectives = {},
		Tactic = tactic,
	}
end

local function enemyAt(id: number, feet: Vector3, protected: boolean?): any
	return { Id = id, Feet = feet, Velocity = Vector3.zero, Squid = false, Submerged = false, Alive = true, Protected = protected }
end

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Many goal picks from one spot (each Update re-picks: GoalUntil is due); returns the goals.
local function goalsFrom(tactic: string?, feet: Vector3, picks: number, seed: number): { Vector3 }
	local brain = BotBrain.new(FRESH, seed, 0)
	local me = makeSelf({ Feet = feet })
	local world = makeWorld(tactic)
	world.RegionStats = lateRoundInk
	local goals: { Vector3 } = {}
	for pick = 1, picks do
		brain.GoalUntil = pick - 1
		BotBrain.Update(brain, DT, me, world, pick)
		if brain.GoalPosition ~= nil then
			table.insert(goals, brain.GoalPosition)
		end
	end
	return goals
end

local function meanProgress(goals: { Vector3 }): number
	local sum = 0
	for _, goal in goals do
		sum += UtilityAI.Progress(goal, OWN_PAD, ENEMY_PAD)
	end
	return sum / math.max(#goals, 1)
end

-- Runs the brain `seconds` with a fake body that follows the move intent; `each` may change the world per tick.
local function simulate(brain: any, me: any, world: any, from: number, seconds: number, each: ((intent: any, now: number) -> ())?)
	local steps = math.floor(seconds / DT + 0.5)
	for step = 1, steps do
		local now = from + step * DT
		local intent = BotBrain.Update(brain, DT, me, world, now)
		Navigator.Advance(brain.Nav, 10000)
		me.Feet += Vector3.new(intent.Move.X, 0, intent.Move.Z) * RUN_SPEED * DT
		if each then
			each(intent, now)
		end
	end
end

return function(t: TestKit.Context)
	t.it("late in a Team Deathmatch: roam goals stay out of the enemy spawn zone (Turf War's INKWAVE goals camp it)", function()
		local feet = Vector3.new(0, 0, 0)
		local deathmatch = goalsFrom("Deathmatch", feet, 60, 31)
		local turf = goalsFrom(nil, feet, 60, 31)
		t.expect(#deathmatch >= 50).toBe(true)
		t.expect(#turf >= 50).toBe(true)
		local inZoneDeathmatch, inZoneTurf = 0, 0
		for _, goal in deathmatch do
			if flat(goal, ENEMY_PAD) < DEATHMATCH.AvoidRadius then
				inZoneDeathmatch += 1
			end
		end
		for _, goal in turf do
			if flat(goal, ENEMY_PAD) < DEATHMATCH.CampRadius then
				inZoneTurf += 1
			end
		end
		t.expect(inZoneDeathmatch).toBe(0)
		-- the cause: INKWAVE's score sends the bots to the only ink left to take, the enemy's base
		t.expect(inZoneTurf >= #turf * 0.1).toBe(true)
		local dm, tw = meanProgress(deathmatch), meanProgress(turf)
		t.expect(dm > 0.3 and dm < 0.65).toBe(true)
		t.expect(tw > dm).toBe(true)
	end)

	t.it("Team Deathmatch: a bot held in the enemy spawn zone by a fight leaves it after MaxLinger", function()
		local brain = BotBrain.new(FRESH, 41, 0)
		local me = makeSelf({ Feet = Vector3.new(0, 0, 40) }) -- 30 studs from the enemy pad: inside the zone
		-- an enemy on its deck keeps hitting the bot: return fire is allowed, so the bot fights back ...
		local camper = enemyAt(2, Vector3.new(0, 0, 64))
		local world = makeWorld("Deathmatch", { camper })
		local leftAt: number? = nil
		local outsideAt: number? = nil
		local engagedWhileLeaving = false
		simulate(brain, me, world, 0, DEATHMATCH.MaxLinger + 5, function(_intent: any, now: number)
			if leftAt == nil then
				me.LastDamageAt = now -- under fire until it decides to leave ...
				if (brain.Counters.ZoneLeaves or 0) > 0 then
					leftAt = now
				else
					me.Feet = Vector3.new(0, 0, 40) -- ... and held there (a fight around a corner of the deck)
				end
			elseif brain.Perception.TargetId ~= nil then
				engagedWhileLeaving = true
			end
			if leftAt ~= nil and outsideAt == nil and flat(me.Feet, ENEMY_PAD) >= DEATHMATCH.CampRadius then
				outsideAt = now
			end
		end)
		t.expect(leftAt).never.toBeNil()
		-- ... at most MaxLinger seconds, then it leaves, drops the camper and walks out of the zone
		t.expect((leftAt :: number) <= DEATHMATCH.MaxLinger + 0.3).toBe(true)
		t.expect(engagedWhileLeaving).toBe(false)
		t.expect(outsideAt).never.toBeNil()
		t.expect((outsideAt :: number) - (leftAt :: number) < 3).toBe(true)
		t.expect(flat(me.Feet, ENEMY_PAD) >= DEATHMATCH.CampRadius).toBe(true)
	end)

	t.it("Team Deathmatch: never engages a spawn-protected enemy or one on its own deck; Turf War does (INKWAVE)", function()
		local protected = enemyAt(2, Vector3.new(0, 0, 0), true)
		local onDeck = enemyAt(3, Vector3.new(0, 0, 62))
		local cases: { { Tactic: string?, Expect: boolean } } = { { Tactic = "Deathmatch", Expect = false }, { Tactic = nil, Expect = true } }
		for _, case in cases do
			local brain = BotBrain.new(FRESH, 51, 0)
			simulate(brain, makeSelf({ Feet = Vector3.new(0, 0, -20) }), makeWorld(case.Tactic, { protected }), 0, 1.5)
			t.expect(brain.Perception.TargetId ~= nil).toBe(case.Expect)
			local deckBrain = BotBrain.new(FRESH, 52, 0)
			local me = makeSelf({ Feet = Vector3.new(0, 0, 0) }) -- 62 studs from the deck enemy, inside awareness
			simulate(deckBrain, me, makeWorld(case.Tactic, { onDeck }), 0, 1.5, function()
				me.Feet = Vector3.new(0, 0, 0) -- holds the spot (only the sighting matters here)
			end)
			t.expect(deckBrain.Perception.TargetId ~= nil).toBe(case.Expect)
		end
	end)

	t.it("Team Deathmatch: hunts where a lost target was last seen", function()
		local brain = BotBrain.new(FRESH, 61, 0)
		local me = makeSelf({ Feet = Vector3.new(0, 0, -40) })
		local enemy = enemyAt(2, Vector3.new(24, 0, 5))
		local world = makeWorld("Deathmatch", { enemy })
		simulate(brain, me, world, 0, 1, function()
			me.Feet = Vector3.new(0, 0, -40)
		end)
		t.expect(brain.Perception.TargetId).toBe(2)
		-- it ducks out of sight and moves on: the bot loses it after Perception.LoseAfter
		world.LineOfSight = function(_from: Vector3, _to: Vector3): boolean
			return false
		end
		enemy.Feet = Vector3.new(60, 0, 20)
		local hunted = false
		simulate(brain, me, world, 1, BotConfig.Perception.LoseAfter + 1.5, function()
			me.Feet = Vector3.new(0, 0, -40)
			if brain.Hunting then
				hunted = true
			end
		end)
		t.expect(brain.Perception.TargetId).toBeNil()
		t.expect(hunted).toBe(true)
		t.expect((brain.Counters.Hunts or 0) >= 1).toBe(true)
		-- the goal is the last SEEN position (fair), not where the enemy went
		t.expect(brain.GoalPosition).never.toBeNil()
		t.expect(flat(brain.GoalPosition, Vector3.new(24, 0, 5)) < 6).toBe(true)
	end)

	t.it("Team Deathmatch keeps a roam goal in own ink (Turf War re-picks it after 1 s, restarting the path search)", function()
		local cases: { { Tactic: string?, Kept: boolean } } = { { Tactic = "Deathmatch", Kept = true }, { Tactic = nil, Kept = false } }
		for _, case in cases do
			local brain = BotBrain.new(FRESH, 81, 0)
			local me = makeSelf({ Feet = Vector3.new(0, 0, -20) })
			local world = makeWorld(case.Tactic)
			world.RegionStats = function(_position: Vector3, _radius: number, _owner: number): any
				return { Own = 1, Enemy = 0, Empty = 0, Samples = 20 }
			end
			BotBrain.Update(brain, DT, me, world, 1)
			local picks = brain.Counters.PaintGoals or 0
			t.expect(picks).toBe(1)
			-- 2.5 s with the path search never advanced (a loaded server): the search must not be restarted
			for step = 1, 75 do
				BotBrain.Update(brain, DT, me, world, 1 + step * DT)
			end
			t.expect((brain.Counters.PaintGoals or 0) == picks).toBe(case.Kept)
		end
	end)

	t.it("Team Deathmatch keeps a pending path search when the goal timer runs out (Turf War re-picks)", function()
		local cases: { { Tactic: string?, Kept: boolean } } = { { Tactic = "Deathmatch", Kept = true }, { Tactic = nil, Kept = false } }
		for _, case in cases do
			local brain = BotBrain.new(FRESH, 83, 0)
			local me = makeSelf({ Feet = Vector3.new(0, 0, -20) })
			local world = makeWorld(case.Tactic)
			BotBrain.Update(brain, DT, me, world, 1)
			t.expect(brain.Counters.PaintGoals or 0).toBe(1)
			-- 9 s (past the 4-7 s goal timer) with the search never advanced: a loaded server
			for step = 1, 270 do
				BotBrain.Update(brain, DT, me, world, 1 + step * DT)
			end
			t.expect(((brain.Counters.PaintGoals or 0) == 1) == case.Kept).toBe(true)
		end
	end)

	t.it("Capture the Flag: an attacker keeps going for the enemy flag and shoots a visible enemy on the way", function()
		local brain = BotBrain.new(FRESH, 91, 0)
		local me = makeSelf({ Feet = Vector3.new(0, 0, -20) })
		local enemy = enemyAt(2, Vector3.new(12, 0, 8))
		local world = makeWorld("Flag", { enemy })
		world.Objectives = {
			{ Id = "A", Kind = "Flag", TeamId = 1, Status = "Home", Position = Vector3.new(0, 0, -48), HomePosition = Vector3.new(0, 0, -48) },
			{ Id = "B", Kind = "Flag", TeamId = 2, Status = "Home", Position = Vector3.new(0, 0, 48), HomePosition = Vector3.new(0, 0, 48) },
		}
		BotBrain.Update(brain, DT, me, world, 0.01) -- the first life rolls its role ...
		brain.Attacker = true -- ... this one attacks
		local fired, objective, fightTicks = 0, 0, 0
		simulate(brain, me, world, 0.01, 2.5, function(intent: any)
			me.Feet = Vector3.new(0, 0, -20) -- held in place: only the decisions matter here
			if intent.Fire then
				fired += 1
			end
			if brain.Utility.Mode == "Objective" then
				objective += 1
			elseif brain.Utility.Mode == "Fight" then
				fightTicks += 1
			end
		end)
		t.expect(brain.Plan ~= nil and brain.Plan.Kind == "Attack").toBe(true)
		t.expect(objective > 60).toBe(true) -- the objective outranks the fight ...
		t.expect(fightTicks).toBe(0)
		t.expect(fired > 0).toBe(true) -- ... and the visible enemy is shot on the way
		t.expect((brain.Counters.ObjectiveShots or 0) > 0).toBe(true)
		t.expect(Navigator.HasPath(brain.Nav)).toBe(true)
		local last = brain.Nav.Path[#brain.Nav.Path]
		t.expect((NavGrid.Position(graph, last) - Vector3.new(0, 0, 48)).Magnitude < 6).toBe(true)
	end)

	-- (2026-10-11) A carrier scores with its own flag away (FlagConfig.RequireOwnFlagHome = false, the default): it
	-- runs straight onto its stand. Under the classic rule (true, the rollback) the Chat 45 wait around the base holds.
	t.it("Capture the Flag: a carrier whose own flag is away runs onto its stand (classic rule: keeps moving around the base)", function()
		local classic = FlagConfig.RequireOwnFlagHome
		local brain = BotBrain.new(FRESH, 95, 0)
		local me = makeSelf({ Feet = if classic then Vector3.new(0, 0, -47) else Vector3.new(0, 0, -10) })
		local world = makeWorld("Flag")
		world.Objectives = {
			{ Id = "A", Kind = "Flag", TeamId = 1, Status = "Carried", Position = Vector3.new(0, 0, 40), HomePosition = Vector3.new(0, 0, -48), CarrierId = 9 },
			{ Id = "B", Kind = "Flag", TeamId = 2, Status = "Carried", Position = me.Feet, HomePosition = Vector3.new(0, 0, 48), CarrierId = me.Id },
		}
		if not classic then
			simulate(brain, me, world, 0, 4, function()
				world.Objectives[2].Position = me.Feet
			end)
			t.expect(brain.Plan ~= nil and brain.Plan.Kind == "Carry").toBe(true)
			t.expect(brain.Plan.Waiting).toBe(false)
			t.expect(brain.Counters.CarrierShuffles or 0).toBe(0)
			t.expect(Vector3.new(me.Feet.X, 0, me.Feet.Z + 48).Magnitude < 4).toBe(true) -- on the stand (touch radius 5)
			return
		end
		local moving = 0
		simulate(brain, me, world, 0, 8, function(intent: any)
			world.Objectives[2].Position = me.Feet
			if intent.Move.Magnitude > 0.3 then
				moving += 1
			end
		end)
		t.expect(brain.Plan ~= nil and brain.Plan.Kind == "Carry" and brain.Plan.Waiting == true).toBe(true)
		t.expect((brain.Counters.CarrierShuffles or 0) >= 2).toBe(true)
		t.expect(moving > 60).toBe(true) -- not standing on the base for 8 s
		t.expect(Vector3.new(me.Feet.X, 0, me.Feet.Z + 48).Magnitude < BotConfig.Objectives.WaitRadius + 4).toBe(true)
		-- the own flag is back home: straight to the base
		world.Objectives[1].Status = "Home"
		world.Objectives[1].Position = Vector3.new(0, 0, -48)
		simulate(brain, me, world, 8, 3, function()
			world.Objectives[2].Position = me.Feet
		end)
		t.expect(brain.Plan.Waiting).toBe(false)
		t.expect(Vector3.new(me.Feet.X, 0, me.Feet.Z + 48).Magnitude < 4).toBe(true)
	end)

	t.it("super jump: Team Deathmatch to the teammate in the middle, Turf War to the one nearest the enemy pad", function()
		local mates = {
			{ Id = 5, Feet = Vector3.new(0, 0, 60), Alive = true, Available = true }, -- at the enemy spawn
			{ Id = 6, Feet = Vector3.new(10, 0, 10), Alive = true, Available = true }, -- the middle
		}
		local cases: { { Tactic: string?, Target: number, Never: number } } = {
			{ Tactic = "Deathmatch", Target = 6, Never = 5 },
			{ Tactic = nil, Target = 5, Never = 6 },
		}
		for _, case in cases do
			local brain = BotBrain.new(FRESH, 71, 0)
			local world = makeWorld(case.Tactic)
			world.Teammates = mates
			local jumps, wrong = 0, 0
			for life = 1, 40 do
				BotBrain.Update(brain, DT, makeSelf({ Alive = false }), world, 10 + life)
				local intent = BotBrain.Update(brain, DT, makeSelf({ CanSuperJump = true, Feet = Vector3.new(0, 0, -66) }), world, 10.5 + life)
				if intent.SuperJumpTo == case.Target then
					jumps += 1
				elseif intent.SuperJumpTo == case.Never then
					wrong += 1
				end
			end
			t.expect(jumps >= 10 and jumps <= 30).toBe(true)
			t.expect(wrong).toBe(0)
		end
	end)
end
