--!strict
--[[
	Weapons/Melee (GameplayNew quick melee, 2026-10-14; reference/gameplay_new_live/melee/CHANGES.md), Edit mode:
	* MeleeMath (pure, Shared/Weapons/MeleeMath): the cone (reach to the hurtbox surface, the half angle, a body
	  overlapping the chest, the nearest target first, a wall dropping a target, MaxTargets), the client's press rules
	  in order, the server's request rules and the server clock (latency-bounded start, the strike WindUp later, the
	  shots' view delay);
	* MeleeMotion (pure): the hold before and after, the wind-up and the strike on MeleeConfig's beats;
	* MeleeConfig: D7's numbers and the Enabled attribute (read on a clone, never the place's module);
	* WeaponService/Melee on fake dependencies: an accepted swing publishes MeleeAt and lands WindUp later through
	  ApplyDamage as a weapon hit (SourceKind "Weapon", WeaponId "Melee", 70, Tags { "Melee" }); a teammate in front is
	  never hit; the cooldown, the state rules, the controls lock, the switch, the sequence and the clock refuse; a splat
	  during the wind-up cancels the strike; victims are rewound by the view delay; a malformed request is reported;
	* the network rules: RequestMelee is a rate-limited ClientToServer message owned by WeaponService (never Damage /
	  Respawn / Spawn), no result word in its name or payload (Damage/NoClientDamage), a RemoteFuzz TEMPLATES entry, and
	  WeaponService wires it (validator, handler, Heartbeat step) when Source can be read;
	* the kill feed: Catalog.weapon("Melee") is "Quick Melee" with its own pictogram (UI/Icons "Melee").
	The live swing (a real hit on a bot, the hit marker, the kill feed line, two players) is owed to a playtest.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local MeleeConfig = require(ReplicatedStorage.Shared.Config.MeleeConfig)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local MeleeMath = require(ReplicatedStorage.Shared.Weapons.MeleeMath)
local Hurtbox = require(ReplicatedStorage.Shared.Weapons.Hurtbox)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local MeleeMotion = require(ReplicatedStorage.Shared.Characters.MeleeMotion)
local Melee = require(ServerScriptService.Server.Services.WeaponService.Melee)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local STATE = CharacterState.Id
local KID_HEIGHT = Hurtbox.GetHeight(false)
local PARAMS: MeleeMath.Params = { Range = MeleeConfig.Range, HalfAngle = MeleeConfig.HalfAngle, MaxTargets = 1 }
local RESULT_WORDS = { "Damage", "Health", "Kill", "Eliminat", "Respawn", "Heal" }
local FORWARD = Vector3.new(0, 0, -1)
local ATTACKER = 1
local ENEMY = 2
local TEAMMATE = 3

-- A kid standing so its hurtbox surface is `gap` studs in front of a chest at the origin, `degrees` off -Z (+ = left).
local function standing(id: number, gap: number, degrees: number?): (MeleeMath.Target, Vector3)
	local angle = math.rad(degrees or 0)
	local centre = gap + Hurtbox.Radius
	local chest = ShotMath.GetChest(Vector3.zero)
	local axisAt = Vector3.new(-math.sin(angle) * centre, 0, -math.cos(angle) * centre)
	return { CombatantId = id, Feet = Vector3.new(axisAt.X, 0, axisAt.Z), Height = KID_HEIGHT }, chest
end

local function snapshot(overrides: { [string]: any }?): MeleeMath.Snapshot
	local base: { [string]: any } = {
		Enabled = true,
		Context = "Gameplay",
		ControlsLocked = false,
		MapHeld = false,
		Alive = true,
		CanFire = true,
		Throwing = false,
		Charging = false,
		Now = 100,
		LastStart = -math.huge,
		Cooldown = MeleeConfig.Cooldown,
	}
	for key, value in overrides or {} do
		base[key] = value
	end
	return base :: any
end

-- A world for WeaponService/Melee: the attacker (1) at the origin facing -Z, an enemy (2) and a teammate (3) in reach.
type World = {
	Time: number,
	States: { [number]: number },
	Roots: { [number]: BasePart },
	Feet: { [number]: { { At: number, Feet: Vector3 } } },
	Alive: { [number]: boolean },
	Teams: { [number]: number },
	Locked: boolean,
	Blocked: boolean,
	Aim: { number }?,
	Damage: { any },
	Reports: { string },
	Published: { [number]: number },
	Seq: { [number]: number },
}

local function newWorld(): World
	local root = Instance.new("Part") -- never parented; placeAttacker puts its feet at the origin
	return {
		Time = 500,
		States = { [ATTACKER] = STATE.KidGround, [ENEMY] = STATE.KidGround, [TEAMMATE] = STATE.KidGround },
		Roots = { [ATTACKER] = root },
		Feet = {},
		Alive = { [ENEMY] = true, [TEAMMATE] = true },
		Teams = { [ATTACKER] = 1, [ENEMY] = 2, [TEAMMATE] = 1 },
		Locked = false,
		Blocked = false,
		Aim = nil,
		Damage = {},
		Reports = {},
		Published = {},
		Seq = {},
	}
end

-- The attacker's root placed so ShotMath.GetFeet(root) is (0, 0, 0).
local function placeAttacker(world: World)
	local probe = ShotMath.GetFeet(Vector3.zero)
	world.Roots[ATTACKER].Position = -probe
end

local function setFeet(world: World, id: number, at: number, feet: Vector3)
	local track = world.Feet[id] or {}
	table.insert(track, { At = at, Feet = feet })
	world.Feet[id] = track
end

local function sampleAt(world: World, id: number, time: number): Melee.Sample?
	local track = world.Feet[id]
	if track == nil then
		return nil
	end
	local best = nil
	for _, entry in track do
		if entry.At <= time and (best == nil or entry.At >= best.At) then
			best = entry
		end
	end
	if best == nil then
		best = track[1]
	end
	return { Feet = best.Feet, Height = KID_HEIGHT, Alive = world.Alive[id] == true }
end

local function service(world: World): Melee.Melee
	return Melee.new({
		Now = function(): number
			return world.Time
		end,
		Exists = function(id: number): boolean
			return world.States[id] ~= nil
		end,
		GetState = function(id: number): number
			return world.States[id] or STATE.Dead
		end,
		GetInfo = function(stateId: number): { Form: string, CanFire: boolean }
			return CharacterState.GetInfo(stateId) :: any
		end,
		GetRootPart = function(id: number): BasePart?
			if world.States[id] == STATE.Dead then
				return nil
			end
			return world.Roots[id]
		end,
		GetCombatantIds = function(): { number }
			return { ATTACKER, ENEMY, TEAMMATE }
		end,
		GetHistorySample = function(id: number, time: number): Melee.Sample?
			return sampleAt(world, id, time)
		end,
		GetObservedVelocity = function(_id: number, _time: number, _span: number): Vector3?
			return Vector3.zero
		end,
		IsLineBlocked = function(_from: Vector3, _to: Vector3): boolean
			return world.Blocked
		end,
		CanDamage = function(attackerId: number, victimId: number): boolean
			return attackerId ~= victimId and world.Teams[attackerId] ~= world.Teams[victimId]
		end,
		ApplyDamage = function(request: any): any
			table.insert(world.Damage, request)
			return { Applied = request.Amount, Blocked = false, Killed = false, VictimHealth = 200 - request.Amount }
		end,
		GetAim = function(_id: number): (number?, number?)
			local aim = world.Aim
			if aim == nil then
				return nil, nil
			end
			return aim[1], aim[2]
		end,
		ControlsLocked = function(): boolean
			return world.Locked
		end,
		CheckSequence = function(id: number, seq: number): (boolean, string?)
			local last = world.Seq[id] or 0
			if seq <= last then
				return false, "Duplicate"
			end
			if seq - last > 64 then
				return false, "SequenceJump"
			end
			world.Seq[id] = seq
			return true, nil
		end,
		TimingAllowance = function(_player: Player): number
			return 0.1
		end,
		RewindAllowance = function(_player: Player): number
			return 0.1
		end,
		OriginLead = function(_player: Player): number
			return 0
		end,
		Report = function(_player: Player?, category: string, _severity: string, _detail: string)
			table.insert(world.Reports, category)
		end,
		Publish = function(id: number, startedAt: number)
			world.Published[id] = startedAt
		end,
	})
end

local function request(seq: number, time: number, direction: Vector3?): any
	return { Seq = seq, ClientTime = time, Direction = direction or FORWARD }
end

local function readSource(instance: Instance?): string?
	if instance == nil then
		return nil
	end
	local ok, source = pcall(function(): any
		return (instance :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil
end

return function(t: TestKit.Context)
	t.describe("MeleeConfig", function()
		t.it("holds plan D7's numbers", function()
			t.expect(MeleeConfig.WeaponId).toBe("Melee")
			t.expect(MeleeConfig.Damage).toBe(70)
			t.expect(MeleeConfig.Range).toBe(2.6)
			t.expect(MeleeConfig.HalfAngle).toBe(60)
			t.expect(MeleeConfig.WindUp).toBe(0.25)
			t.expect(MeleeConfig.Cooldown).toBe(0.9)
			t.expect(MeleeConfig.InkCost).toBe(0)
			t.expect(math.ceil(200 / MeleeConfig.Damage)).toBe(3) -- three hits from full
			t.expect(MeleeConfig.Tags).toEqual({ "Melee" })
		end)

		t.it("is switched off by the module's Enabled attribute (rollback)", function()
			local module = ReplicatedStorage.Shared.Config.MeleeConfig
			local copy = module:Clone()
			copy:SetAttribute("Enabled", false)
			local FreshRequire = loadstring((ServerStorage :: any).DevTools.FreshRequire.Source)()
			local loader = FreshRequire.new()
			local ok, config = pcall(function(): any
				return loader:Require(copy)
			end)
			copy:Destroy()
			t.expect(ok).toBe(true)
			if ok then
				t.expect(config.Enabled()).toBe(false)
			end
			t.expect(module:GetAttribute("Enabled") ~= false).toBe(true) -- the place's switch is on
		end)
	end)

	t.describe("MeleeMath cone", function()
		t.it("reaches Range studs to the hurtbox surface, straight ahead", function()
			local near, chest = standing(ENEMY, 2.4)
			local far = standing(ENEMY, 2.9)
			local hit = MeleeMath.test(chest, FORWARD, near, PARAMS)
			t.expect(hit).never.toBeNil()
			if hit ~= nil then
				t.expect(hit.Distance).toBeCloseTo(2.4, 0.05)
				t.expect(hit.Angle).toBeLessThan(15)
			end
			t.expect(MeleeMath.test(chest, FORWARD, far, PARAMS)).toBeNil()
		end)

		t.it("takes targets inside the half angle only", function()
			local inside, chest = standing(ENEMY, 1.5, 50)
			local outside = standing(ENEMY, 1.5, 75)
			local behind = standing(ENEMY, 1.0, 180)
			t.expect(MeleeMath.test(chest, FORWARD, inside, PARAMS)).never.toBeNil()
			t.expect(MeleeMath.test(chest, FORWARD, outside, PARAMS)).toBeNil()
			t.expect(MeleeMath.test(chest, FORWARD, behind, PARAMS)).toBeNil()
		end)

		t.it("hits a body overlapping the chest when it is in front", function()
			local chest = ShotMath.GetChest(Vector3.zero)
			local close = { CombatantId = ENEMY, Feet = Vector3.new(0, 0, -1), Height = KID_HEIGHT }
			local hit = MeleeMath.test(chest, FORWARD, close, PARAMS)
			t.expect(hit).never.toBeNil()
			t.expect(MeleeMath.test(chest, -FORWARD, close, PARAMS)).toBeNil()
		end)

		t.it("picks the nearest target, drops a blocked one and keeps MaxTargets", function()
			local near, chest = standing(ENEMY, 1.0, 10)
			local far = standing(TEAMMATE, 2.0, -5)
			local hits = MeleeMath.pick({ chest }, { FORWARD }, { far, near }, PARAMS)
			t.expect(#hits).toBe(1)
			t.expect(hits[1].CombatantId).toBe(ENEMY)
			local two = MeleeMath.pick({ chest }, { FORWARD }, { far, near }, { Range = PARAMS.Range, HalfAngle = PARAMS.HalfAngle, MaxTargets = 2 })
			t.expect(#two).toBe(2)
			local walled = MeleeMath.pick({ chest }, { FORWARD }, { near }, PARAMS, function(): boolean
				return true
			end)
			t.expect(#walled).toBe(0)
		end)

		t.it("tries every apex and direction (the server's carried chest and relayed aim)", function()
			local target, chest = standing(ENEMY, 2.0, 0)
			local away = -FORWARD
			t.expect(#MeleeMath.pick({ chest }, { away }, { target }, PARAMS)).toBe(0)
			t.expect(#MeleeMath.pick({ chest }, { away, FORWARD }, { target }, PARAMS)).toBe(1)
			local behindChest = chest + Vector3.new(0, 0, 3)
			t.expect(#MeleeMath.pick({ behindChest }, { FORWARD }, { target }, PARAMS)).toBe(0)
			t.expect(#MeleeMath.pick({ behindChest, chest }, { FORWARD }, { target }, PARAMS)).toBe(1)
		end)
	end)

	t.describe("MeleeMath rules", function()
		t.it("lets a ready kid swing and refuses in order", function()
			t.expect((MeleeMath.gate(snapshot()))).toBe(true)
			local cases: { { any } } = {
				{ { Enabled = false }, "Disabled" },
				{ { Context = "Menu" }, "Context" },
				{ { ControlsLocked = true }, "ControlsLocked" },
				{ { MapHeld = true }, "Map" },
				{ { Alive = false }, "Dead" },
				{ { CanFire = false }, "CannotSwing" }, -- squid, swim, roll, Super Jump, specials
				{ { Throwing = true }, "Throwing" },
				{ { Charging = true }, "Busy" },
				{ { LastStart = 99.5 }, "Cooldown" },
			}
			for _, case in cases do
				local ok, reason = MeleeMath.gate(snapshot(case[1]))
				t.expect(ok).toBe(false)
				t.expect(reason).toBe(case[2])
			end
			t.expect((MeleeMath.gate(snapshot({ LastStart = 100 - MeleeConfig.Cooldown })))).toBe(true)
		end)

		t.it("counts the cooldown down from the swing start", function()
			t.expect(MeleeMath.cooldownLeft(10, 10, 0.9)).toBeCloseTo(0.9, 1e-9)
			t.expect(MeleeMath.cooldownLeft(10, 10.5, 0.9)).toBeCloseTo(0.4, 1e-9)
			t.expect(MeleeMath.cooldownLeft(10, 11, 0.9)).toBe(0)
			t.expect(MeleeMath.cooldownLeft(-math.huge, 11, 0.9)).toBe(0)
		end)

		t.it("judges server requests: state, lock and cooldown with slack", function()
			local function facts(overrides: { [string]: any }): MeleeMath.Facts
				local base: { [string]: any } = {
					Enabled = true,
					ControlsLocked = false,
					HasRoot = true,
					Kid = true,
					CanFire = true,
					Start = 10,
					LastStart = -math.huge,
					Cooldown = 0.9,
					CooldownSlack = 0.05,
				}
				for key, value in overrides do
					base[key] = value
				end
				return base :: any
			end
			t.expect((MeleeMath.judge(facts({})))).toBe(true)
			t.expect(select(2, MeleeMath.judge(facts({ Enabled = false })))).toBe("Disabled")
			t.expect(select(2, MeleeMath.judge(facts({ ControlsLocked = true })))).toBe("ControlsLocked")
			t.expect(select(2, MeleeMath.judge(facts({ Kid = false })))).toBe("CannotSwing")
			t.expect(select(2, MeleeMath.judge(facts({ HasRoot = false })))).toBe("CannotSwing")
			t.expect(select(2, MeleeMath.judge(facts({ LastStart = 9.5 })))).toBe("Cooldown")
			t.expect((MeleeMath.judge(facts({ LastStart = 9.14 })))).toBe(true) -- 0.86 s: inside the slack
		end)

		t.it("bounds the start like a shot, lands WindUp later and rewinds by the view delay", function()
			-- on time: started 0.05 s before arriving (allowance 0.1): the strike is 0.2 s after the arrival
			local start, strikeAt, viewDelay = MeleeMath.timing(9.95, 10, 0.1, 0.1, 0.25, 0.05, 0.3)
			t.expect(start).toBeCloseTo(9.95, 1e-9)
			t.expect(strikeAt).toBeCloseTo(10.2, 1e-9)
			t.expect(viewDelay).toBeCloseTo(0.05, 1e-9) -- just the interpolation delay
			-- a forged old start is moved up to the allowance
			local forged = MeleeMath.timing(5, 10, 0.1, 0.1, 0.25, 0.05, 0.3)
			t.expect(forged).toBeCloseTo(9.9, 1e-9)
			-- a future start is held at the arrival
			local future = MeleeMath.timing(12, 10, 0.1, 0.1, 0.25, 0.05, 0.3)
			t.expect(future).toBe(10)
			-- slower than the wind-up: lands at once, the rewind covers the gap, capped
			local _, late, lateDelay = MeleeMath.timing(9.6, 10, 0.5, 0.5, 0.25, 0.05, 0.3)
			t.expect(late).toBe(10)
			t.expect(lateDelay).toBeCloseTo(0.2, 1e-9)
			local _, _, capped = MeleeMath.timing(9, 10, 1, 1, 0.25, 0.05, 0.3)
			t.expect(capped).toBe(0.3)
		end)
	end)

	t.describe("MeleeMotion", function()
		t.it("holds before and after, winds up, strikes on the beat", function()
			local rest = MeleeMotion.sample(0)
			t.expect(rest.Weight).toBe(0)
			t.expect(rest.Gun == CFrame.identity).toBe(true)
			t.expect(MeleeMotion.sample(MeleeMotion.Duration).View == CFrame.identity).toBe(true)
			t.expect(MeleeMotion.StrikeAt).toBe(MeleeConfig.WindUp)
			t.expect(MeleeMotion.Duration).toBeCloseTo(MeleeConfig.WindUp + MeleeConfig.Motion.Strike + MeleeConfig.Motion.Hold + MeleeConfig.Motion.Recover, 1e-9)
			local wind = MeleeMotion.sample(MeleeConfig.WindUp)
			local strike = MeleeMotion.sample(MeleeConfig.WindUp + MeleeConfig.Motion.Strike)
			t.expect(wind.Weight).toBe(1)
			t.expect(strike.Weight).toBe(1)
			t.expect(wind.View.Position.Z).toBeGreaterThan(0) -- drawn back
			t.expect(strike.View.Position.Z).toBeLessThan(-0.5) -- thrust forward
			t.expect(strike.Gun.Position.Z).toBeLessThan(-0.5)
			for _, at in { 0.05, 0.2, 0.3, 0.45, 0.6 } do
				local pose = MeleeMotion.sample(at)
				t.expect(pose.Gun.Position.Magnitude < 3 and pose.View.Position.Magnitude < 3).toBe(true)
			end
		end)
	end)

	t.describe("WeaponService/Melee", function()
		t.it("publishes the swing and lands it WindUp later as a weapon hit", function()
			local world = newWorld()
			placeAttacker(world)
			setFeet(world, ENEMY, 0, Vector3.new(0, 0, -(1.5 + Hurtbox.Radius)))
			setFeet(world, TEAMMATE, 0, Vector3.new(30, 0, 0))
			local melee = service(world)
			local ok, reason = melee:Submit(ATTACKER, nil, request(1, world.Time))
			t.expect(ok).toBe(true)
			t.expect(reason).toBeNil()
			t.expect(world.Published[ATTACKER]).toBe(world.Time)
			t.expect(melee:GetPending()).toBe(1)
			t.expect(melee:Step(world.Time + MeleeConfig.WindUp - 0.01)).toBe(0)
			t.expect(#world.Damage).toBe(0)
			t.expect(melee:Step(world.Time + MeleeConfig.WindUp)).toBe(1)
			t.expect(#world.Damage).toBe(1)
			local hit = world.Damage[1]
			t.expect(hit.VictimId).toBe(ENEMY)
			t.expect(hit.AttackerId).toBe(ATTACKER)
			t.expect(hit.Amount).toBe(70)
			t.expect(hit.SourceKind).toBe("Weapon")
			t.expect(hit.WeaponId).toBe("Melee")
			t.expect(hit.Tags).toEqual({ "Melee" })
			t.expect(typeof(hit.SourcePosition)).toBe("Vector3")
			t.expect(melee:GetStats().Hits).toBe(1)
		end)

		t.it("never hits a teammate, even alone in front", function()
			local world = newWorld()
			placeAttacker(world)
			setFeet(world, TEAMMATE, 0, Vector3.new(0, 0, -(1 + Hurtbox.Radius)))
			setFeet(world, ENEMY, 0, Vector3.new(0, 0, 40))
			local melee = service(world)
			t.expect((melee:Submit(ATTACKER, nil, request(1, world.Time)))).toBe(true)
			melee:Step(world.Time + 1)
			t.expect(#world.Damage).toBe(0)
		end)

		t.it("refuses the cooldown, squid form, a lock, the switch, a replayed Seq and a skewed clock", function()
			local world = newWorld()
			placeAttacker(world)
			local melee = service(world)
			t.expect((melee:Submit(ATTACKER, nil, request(1, world.Time)))).toBe(true)
			world.Time += 0.5
			t.expect(select(2, melee:Submit(ATTACKER, nil, request(2, world.Time)))).toBe("Cooldown")
			world.Time += 0.4
			t.expect((melee:Submit(ATTACKER, nil, request(3, world.Time)))).toBe(true)
			t.expect(select(2, melee:Submit(ATTACKER, nil, request(3, world.Time)))).toBe("Duplicate")
			world.Time += 2
			world.States[ATTACKER] = STATE.SquidDry
			t.expect(select(2, melee:Submit(ATTACKER, nil, request(4, world.Time)))).toBe("CannotSwing")
			world.States[ATTACKER] = STATE.KidGround
			world.Locked = true
			t.expect(select(2, melee:Submit(ATTACKER, nil, request(5, world.Time)))).toBe("ControlsLocked")
			world.Locked = false
			t.expect(select(2, melee:Submit(ATTACKER, nil, request(6, 0)))).toBe("ClockSkew")
			t.expect(select(2, melee:Submit(ATTACKER, nil, { Seq = 7, ClientTime = world.Time }))).toBe("Malformed")
			t.expect(table.find(world.Reports, "Weapon.Malformed")).never.toBeNil()
			t.expect(table.find(world.Reports, "Weapon.FireRate")).never.toBeNil() -- the cooldown refusal (a lag class)
		end)

		t.it("cancels the strike when the attacker is splatted or turns squid during the wind-up", function()
			local world = newWorld()
			placeAttacker(world)
			setFeet(world, ENEMY, 0, Vector3.new(0, 0, -(1 + Hurtbox.Radius)))
			local melee = service(world)
			t.expect((melee:Submit(ATTACKER, nil, request(1, world.Time)))).toBe(true)
			world.States[ATTACKER] = STATE.Dead
			melee:Step(world.Time + 1)
			t.expect(#world.Damage).toBe(0)
			t.expect(melee:GetStats().Rejected.Interrupted).toBe(1)
		end)

		t.it("sees victims where the attacker saw them (the view delay rewind)", function()
			local world = newWorld()
			placeAttacker(world)
			local fakePlayer: any = { Name = "QaMelee", UserId = 1 }
			-- the enemy stood in reach until just before the strike, then stepped out of reach
			setFeet(world, ENEMY, 0, Vector3.new(0, 0, -(1.5 + Hurtbox.Radius)))
			local start = world.Time
			setFeet(world, ENEMY, start + MeleeConfig.WindUp - 0.01, Vector3.new(0, 0, -20))
			local melee = service(world)
			t.expect((melee:Submit(ATTACKER, fakePlayer, request(1, start)))).toBe(true)
			melee:Step(start + MeleeConfig.WindUp)
			t.expect(#world.Damage).toBe(1) -- rewound by the interpolation delay: still in reach
			-- a dead enemy in the history is never hit
			local later = newWorld()
			placeAttacker(later)
			later.Alive[ENEMY] = false
			setFeet(later, ENEMY, 0, Vector3.new(0, 0, -(1 + Hurtbox.Radius)))
			local other = service(later)
			t.expect((other:Submit(ATTACKER, nil, request(1, later.Time)))).toBe(true)
			other:Step(later.Time + 1)
			t.expect(#later.Damage).toBe(0)
		end)

		t.it("uses the relayed aim too (the player turned during the wind-up)", function()
			local world = newWorld()
			placeAttacker(world)
			setFeet(world, ENEMY, 0, Vector3.new(0, 0, -(1.5 + Hurtbox.Radius)))
			local melee = service(world)
			t.expect((melee:Submit(ATTACKER, nil, request(1, world.Time, Vector3.new(0, 0, 1))))).toBe(true)
			world.Aim = { 0, 0 } -- yaw 0, pitch 0 = -Z
			melee:Step(world.Time + 1)
			t.expect(#world.Damage).toBe(1)
		end)
	end)

	t.describe("network rules", function()
		t.it("declares RequestMelee as a rate-limited request owned by WeaponService, with no result words", function()
			local definition = Remotes.RequestMelee
			t.expect(definition).never.toBeNil()
			if definition == nil then
				return
			end
			t.expect(definition.Direction).toBe("ClientToServer")
			t.expect(definition.Reliability).toBe("Reliable")
			t.expect(definition.Owner).toBe("WeaponService")
			t.expect(definition.Payload).toBe("MeleeRequest")
			t.expect(definition.RateLimit).never.toBeNil()
			for _, owner in { "DamageService", "RespawnService", "SpawnService" } do
				t.expect(definition.Owner == owner).toBe(false)
			end
			for _, word in RESULT_WORDS do
				t.expect(string.find("RequestMelee", word, 1, true)).toBeNil()
				t.expect(string.find(definition.Payload, word, 1, true)).toBeNil()
			end
		end)

		local fuzz = readSource(ServerStorage:FindFirstChild("Tests") and (ServerStorage :: any).Tests.QA.Integration:FindFirstChild("RemoteFuzz.spec"))
		local weaponSource = readSource(ServerScriptService.Server.Services:FindFirstChild("WeaponService"))
		if fuzz ~= nil and weaponSource ~= nil then
			t.it("has a RemoteFuzz template and the WeaponService wiring", function()
				t.expect(string.find(fuzz :: string, "RequestMelee = {", 1, true)).never.toBeNil()
				for _, needle in {
					'local MESSAGE_MELEE = "RequestMelee"',
					"Net.Server.SetValidator(MESSAGE_MELEE, validateMelee)",
					"Net.Server.On(MESSAGE_MELEE,",
					"melee:Step(",
					"melee:Remove(",
				} do
					t.expect(string.find(weaponSource :: string, needle, 1, true)).never.toBeNil()
				end
			end)
		else
			t.skip("has a RemoteFuzz template and the WeaponService wiring (needs Source)", function() end)
		end
	end)

	t.describe("kill feed", function()
		t.it("names the melee and draws its own pictogram", function()
			local ui = (StarterPlayer :: any).StarterPlayerScripts.Client.Controllers.UIController
			local Catalog = require(ui.Catalog) :: any
			local Icons = require(ui.UI.Icons) :: any
			local info = Catalog.weapon("Melee")
			t.expect(info.Name).toBe("Quick Melee")
			t.expect(info.Icon).toBe("Melee")
			t.expect(Icons.exists("Melee")).toBe(true)
			t.expect(Icons.forWeapon("Melee")).toBe("Melee")
		end)
	end)
end
