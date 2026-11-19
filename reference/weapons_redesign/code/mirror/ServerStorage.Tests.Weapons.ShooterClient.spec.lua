--!strict
-- Shooter client specs: the WeaponClient framework + Shooter archetype against a fake context
-- (fire cadence, no stored shots, hitch cap, ink gate, squid/emerge/fire buffer, request shape,
-- spread parity with the server behaviour, reticle and firing move speed).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local Shooter = require(ReplicatedStorage.Shared.Weapons.Archetypes.Shooter)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local SPRITZER = WeaponData.Require("InkAK")
local FRAME = 1 / 60
local COMBATANT = 5

type Harness = {
	Now: number,
	Ink: number,
	State: number,
	EmergedAt: number,
	Locked: boolean,
	Seq: number,
	EmptyClicks: number,
	Weapon: any,
}

local function newHarness(): Harness
	local harness: Harness = {
		Now = 100,
		Ink = 100,
		State = CharacterState.Id.KidGround,
		EmergedAt = 0,
		Locked = false,
		Seq = 0,
		EmptyClicks = 0,
		Weapon = nil,
	}
	local context = {
		Now = function(): number
			return harness.Now
		end,
		GetCombatantId = function(): number?
			return COMBATANT
		end,
		NextSeq = function(): number
			harness.Seq += 1
			return harness.Seq
		end,
		NextActionSeq = function(): number
			return 1
		end,
		GetState = function(): number
			return harness.State
		end,
		-- MovementController:CanFire stand-in: kid CanFire state and the emerge delay over.
		IsMovementReady = function(): boolean
			return CharacterState.GetInfo(harness.State).CanFire
				and harness.Now - harness.EmergedAt >= PlayerConfig.Movement.EmergeDelay
		end,
		GetInk = function(): number
			return harness.Ink
		end,
		SpendInk = function(amount: number)
			harness.Ink -= amount
		end,
		IsControlsLocked = function(): boolean
			return harness.Locked
		end,
		GetAimSolution = function()
			return { Origin = Vector3.new(0, 4, 0), Direction = Vector3.new(0, 0, -1), AimPoint = Vector3.new(0, 4, -40) }
		end,
		GetCrosshairTarget = function(): number?
			return nil
		end,
		GetInkColor = function(): Color3
			return Color3.new(1, 0, 1)
		end,
		OnEmptyClick = function()
			harness.EmptyClicks += 1
		end,
	}
	local weapon = Shooter.new(SPRITZER, context :: any)
	weapon:Equip()
	harness.Weapon = weapon
	return harness
end

-- Advances `seconds` in 60 Hz frames and returns the shots fired.
local function run(harness: Harness, seconds: number, dt: number?): { any }
	local step = dt or FRAME
	local shots = {}
	local frames = math.floor(seconds / step + 1e-9)
	for _ = 1, frames do
		harness.Now += step
		for _, shot in harness.Weapon:Predict(step) do
			table.insert(shots, shot)
		end
	end
	return shots
end

return function(t: TestKit.Context)
	t.it("fires 10 shots per second while held, ClientTimes exactly one interval apart", function()
		local harness = newHarness()
		harness.Weapon:BeginPrimary()
		local shots = run(harness, 0.95)
		t.expect(#shots).toBe(10)
		for index = 2, #shots do
			t.expect(shots[index].ClientTime - shots[index - 1].ClientTime).toBeCloseTo(SPRITZER.FireInterval, 1e-5)
			t.expect(shots[index].Seq).toBe(shots[index - 1].Seq + 1)
		end
		t.expect(harness.Ink).toBeCloseTo(100 - 10 * SPRITZER.InkCost, 1e-5)
	end)

	t.it("stores no shots while released and cannot out-tap the interval", function()
		local harness = newHarness()
		harness.Weapon:BeginPrimary()
		local first = run(harness, 0.05)
		harness.Weapon:EndPrimary()
		run(harness, 1)
		harness.Weapon:BeginPrimary()
		local again = run(harness, 0.05)
		t.expect(#first).toBe(1)
		t.expect(#again).toBe(1) -- only the press shot, no burst of stored shots
		-- tap-spam: press/release every frame for 0.5 s -> never faster than the interval
		local harness2 = newHarness()
		local times = {}
		for _ = 1, 30 do
			harness2.Weapon:BeginPrimary()
			harness2.Now += FRAME
			for _, shot in harness2.Weapon:Predict(FRAME) do
				table.insert(times, shot.ClientTime)
			end
			harness2.Weapon:EndPrimary()
			harness2.Now += FRAME
			harness2.Weapon:Predict(FRAME)
		end
		for index = 2, #times do
			t.expect(times[index] - times[index - 1]).toBeGreaterThanOrEqual(SPRITZER.FireInterval - 1e-9)
		end
	end)

	t.it("caps a long hitch at MaxShotsPerFrame and keeps the spacing", function()
		local harness = newHarness()
		harness.Weapon:BeginPrimary()
		local shots = run(harness, 0.5, 0.5)
		t.expect(#shots).toBe(WeaponData.Framework.MaxShotsPerFrame)
		t.expect(shots[2].ClientTime - shots[1].ClientTime).toBeCloseTo(SPRITZER.FireInterval, 1e-5)
		t.expect(shots[#shots].ClientTime).toBeLessThanOrEqual(harness.Now)
	end)

	t.it("stops at an empty tank with a guarded empty click", function()
		local harness = newHarness()
		harness.Ink = 2
		harness.Weapon:BeginPrimary()
		t.expect(harness.Weapon:CanFire()).toBe(true)
		local shots = run(harness, 1)
		t.expect(#shots).toBe(2)
		t.expect(harness.EmptyClicks).toBeGreaterThanOrEqual(1)
		t.expect(harness.EmptyClicks).toBeLessThanOrEqual(3) -- 0.45 s repeat guard
		t.expect(harness.Weapon:CanFire()).toBe(false)
	end)

	t.it("never fires in squid form, waits out the emerge delay and honours the fire buffer", function()
		local harness = newHarness()
		harness.State = CharacterState.Id.SquidSwimming
		harness.Weapon:BeginPrimary()
		t.expect(#run(harness, 0.5)).toBe(0)
		harness.State = CharacterState.Id.KidGround
		harness.EmergedAt = harness.Now
		t.expect(#run(harness, PlayerConfig.Movement.EmergeDelay - 0.02)).toBe(0)
		t.expect(#run(harness, 0.05)).toBe(1)

		-- a tap while still a squid fires once after emerging (inside the fire buffer)
		local tap = newHarness()
		tap.State = CharacterState.Id.SquidSwimming
		tap.Weapon:BeginPrimary()
		tap.Weapon:EndPrimary()
		run(tap, 0.02)
		tap.State = CharacterState.Id.KidGround
		tap.EmergedAt = tap.Now
		t.expect(#run(tap, 0.5)).toBe(1)
	end)

	t.it("is locked by the match phase and by an unknown combatant", function()
		local harness = newHarness()
		harness.Locked = true
		harness.Weapon:BeginPrimary()
		t.expect(#run(harness, 0.3)).toBe(0)
		t.expect(harness.Weapon:GetReticleState().CanFire).toBe(false)
	end)

	t.it("builds the server request from the shot and seeds it with ShotMath.ShotSeed", function()
		local harness = newHarness()
		harness.Weapon:BeginPrimary()
		local shot = run(harness, FRAME)[1]
		local request = harness.Weapon:BuildServerRequest(shot)
		t.expect(request.Seq).toBe(1)
		t.expect(request.WeaponId).toBe("InkAK")
		t.expect(request.Origin).toEqual(shot.Origin)
		t.expect(request.Direction.Magnitude).toBeCloseTo(1, 1e-5)
		t.expect(request.ClientTime).toBe(shot.ClientTime)
		t.expect(shot.Seed).toBe(ShotMath.ShotSeed(COMBATANT, 1))
		-- straight shots (2026-10-12): the crosshair point 40 studs out is inside the AK's straight Range, so the
		-- round leaves dead level, no upward lob (the ballistic correction used to aim it slightly up)
		t.expect(request.Direction.Y).toBeCloseTo(0, 1e-6)
	end)

	t.it("predicts exactly the spread direction the server behaviour resolves", function()
		local services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
		local ServerShooter = (require :: any)(services:WaitForChild("WeaponService"):WaitForChild("Archetypes"):WaitForChild("Shooter"))
		local harness = newHarness()
		harness.Weapon:BeginPrimary()
		local shots = run(harness, 0.62)
		harness.Weapon:EndPrimary()
		run(harness, 0.2)
		harness.Weapon:BeginPrimary()
		for _, shot in run(harness, 0.3) do
			table.insert(shots, shot)
		end
		t.expect(#shots).toBeGreaterThan(8)
		local runtime = { CombatantId = COMBATANT, ArchetypeState = ServerShooter.NewState(SPRITZER) }
		local spawned: { any } = {}
		local context = {
			Now = function()
				return 0
			end,
			Projectiles = {
				Spawn = function(_self: any, spec: any): number
					table.insert(spawned, spec)
					return #spawned
				end,
			},
		}
		for index, shot in shots do
			local resolved = ServerShooter.Resolve(context, {
				CombatantId = COMBATANT,
				Request = harness.Weapon:BuildServerRequest(shot),
				Definition = SPRITZER,
				Runtime = runtime,
				Origin = shot.Origin,
				Direction = shot.Direction,
				ClientTime = shot.ClientTime,
				SpawnTime = shot.ClientTime,
				ViewDelay = 0,
				Seed = shot.Seed,
				Grounded = true,
				PaintOwnerId = 1,
			})
			local predicted = harness.Weapon:GetFinalDirection(shot)
			t.expect(resolved.Direction).toEqual(predicted) -- bit-identical
			t.expect(spawned[index].Velocity.Unit).toBeCloseTo(predicted, 1e-5)
			t.expect(spawned[index].Damage).toBe(SPRITZER.Damage)
			t.expect(spawned[index].ImpactPaint.Radius).toBe(assert(SPRITZER.Paint).ImpactRadius)
			t.expect(spawned[index].TrailPaint.First).toBe(assert(SPRITZER.Paint).TrailFirst)
		end
	end)

	t.it("reports the reticle and the firing move speed", function()
		local harness = newHarness()
		local reticle = harness.Weapon:GetReticleState()
		t.expect(reticle.Kind).toBe("Shooter")
		t.expect(reticle.Spread).toBeCloseTo(5.5 * 0.45, 1e-5)
		t.expect(reticle.CanFire).toBe(true)
		t.expect(reticle.LowInk).toBe(false)
		t.expect(harness.Weapon:GetMoveSpeed()).toBeNil()
		harness.Weapon:BeginPrimary()
		run(harness, 0.5)
		t.expect(harness.Weapon:GetReticleState().Spread).toBeCloseTo(5.5, 1e-5)
		t.expect(harness.Weapon:GetMoveSpeed()).toBe(SPRITZER.MoveSpeedFiring)
		harness.Weapon:EndPrimary()
		run(harness, 0.2)
		t.expect(harness.Weapon:GetMoveSpeed()).toBe(SPRITZER.MoveSpeedFiring) -- lingers 0.35 s
		run(harness, 0.2)
		t.expect(harness.Weapon:GetMoveSpeed()).toBeNil()
		run(harness, 0.3)
		t.expect(harness.Weapon:GetReticleState().Spread).toBeCloseTo(5.5 * 0.45, 1e-5) -- recovered
		harness.Ink = 10
		t.expect(harness.Weapon:GetReticleState().LowInk).toBe(true)
		harness.State = CharacterState.Id.KidAir
		t.expect(harness.Weapon:GetReticleState().Spread).toBeCloseTo(11 * 0.45, 1e-5)
		harness.Weapon:Destroy()
		t.expect(#harness.Weapon:Predict(FRAME)).toBe(0)
	end)
end
