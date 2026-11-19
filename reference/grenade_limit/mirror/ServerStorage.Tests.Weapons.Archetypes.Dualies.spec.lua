--!strict
-- Twinfin Dualies (Chat 12): client cadence, alternating hands, bloom, dodge roll + turret lock, the
-- server behaviour (spread parity, lock spacing, roll validation, DodgeRoll state, roll paint).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local Dualies = require(ReplicatedStorage.Shared.Weapons.Archetypes.Dualies)
local DualiesRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.DualiesRules)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local FakeClient = require(script.Parent.Support.FakeClient)
local FakeServer = require(script.Parent.Support.FakeServer)
local ArchetypeFixtures = require(script.Parent.Support.ArchetypeFixtures)

-- No WeaponConfig weapon uses the Dualies archetype since 2026-10-03: the Twinfin Dualies fixture.
local DEF: any = ArchetypeFixtures.TwinfinDualies
local PARAMS = DualiesRules.Params(DEF)
local FRAME = FakeClient.FRAME

local function serverBehaviour(): any
	local services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	return (require :: any)(services:WaitForChild("WeaponService"):WaitForChild("Archetypes"):WaitForChild("Dualies"))
end

local function firingHarness(): any
	local h = FakeClient.new(Dualies, DEF)
	h.Move = Vector3.new(1, 0, 0)
	h.Weapon:BeginPrimary()
	FakeClient.Run(h, 0.2)
	return h
end

return function(t: TestKit.Context)
	t.describe("client", function()
		t.it("fires 12 shots/s with alternating hands, left first, 0.85 ink each", function()
			local h = FakeClient.new(Dualies, DEF)
			h.Weapon:BeginPrimary()
			local shots = FakeClient.Run(h, 0.99)
			t.expect(#shots).toBe(12)
			for index, shot in shots do
				t.expect(shot.Variant).toBe(if index % 2 == 1 then "L" else "R")
				if index > 1 then
					t.expect(shot.ClientTime - shots[index - 1].ClientTime).toBeCloseTo(DEF.FireInterval, 1e-6)
				end
			end
			t.expect(h.Ink).toBeCloseTo(100 - 12 * DEF.InkCost, 1e-6)
			-- the two hands sit 2 x MuzzleRight apart across the aim
			t.expect((shots[1].Origin - shots[2].Origin).Magnitude).toBeCloseTo(2 * WeaponData.Framework.MuzzleRight, 1e-4)
		end)

		t.it("blooms from 3.25 to 6.5 degrees and doubles in the air", function()
			local h = FakeClient.new(Dualies, DEF)
			t.expect(h.Weapon:GetReticleState().Spread).toBeCloseTo(6.5 * 0.5, 1e-6)
			t.expect(h.Weapon:GetReticleState().Kind).toBe("Dualies")
			h.Weapon:BeginPrimary()
			FakeClient.Run(h, 0.5)
			t.expect(h.Weapon:GetReticleState().Spread).toBeCloseTo(6.5, 1e-6)
			h.State = CharacterState.Id.KidAir
			t.expect(h.Weapon:GetReticleState().Spread).toBeCloseTo(12, 1e-6)
			t.expect(h.Weapon:GetMoveSpeed()).toBe(DEF.MoveSpeedFiring)
		end)

		t.it("dodge-rolls on a jump press while firing and moving, then plants a turret lock", function()
			local h = firingHarness()
			local inkBefore = h.Ink
			t.expect(h.Weapon:HandleJumpPressed()).toBe(true)
			t.expect(#h.RollCalls).toBe(1)
			t.expect(h.RollCalls[1].Direction).toEqual(Vector3.new(1, 0, 0))
			t.expect(h.RollCalls[1].Distance).toBe(PARAMS.RollDistance)
			t.expect(h.RollCalls[1].Duration).toBe(PARAMS.RollDuration)
			t.expect(h.Ink).toBeCloseTo(inkBefore - PARAMS.RollInkCost, 1e-6)
			local dodges = h.Weapon:TakeDodgeRequests()
			t.expect(#dodges).toBe(1)
			t.expect(dodges[1].Seq).toBe(1)
			t.expect(dodges[1].ClientTime).toBe(h.Now)
			t.expect(h.Weapon:IsMovementLocked()).toBe(true)
			t.expect(h.Weapon:IsBusy()).toBe(true)
			-- no shots during the roll
			t.expect(#FakeClient.Run(h, PARAMS.RollDuration - 0.02)).toBe(0)
			-- the lock: planted, fast and tight
			local lockShots = FakeClient.Run(h, 0.4)
			t.expect(h.Weapon:IsMovementLocked()).toBe(false)
			t.expect(h.Weapon:GetMoveSpeed()).toBe(PARAMS.LockMoveSpeed)
			t.expect(h.Weapon:GetReticleState().Spread).toBeCloseTo(PARAMS.LockSpread, 1e-6)
			t.expect(#lockShots).toBeGreaterThanOrEqual(5)
			for index = 2, #lockShots do
				t.expect(lockShots[index].ClientTime - lockShots[index - 1].ClientTime).toBeCloseTo(PARAMS.LockInterval, 1e-6)
			end
			t.expect(h.Weapon:GetShotCone(lockShots[1].Seq)).toBe(PARAMS.LockSpread)
			FakeClient.Run(h, 0.3)
			t.expect(h.Weapon:IsBusy()).toBe(false)
			t.expect(h.Weapon:GetMoveSpeed()).toBe(DEF.MoveSpeedFiring)
		end)

		t.it("refuses a roll without firing, without a direction, airborne, out of ink or after two rolls", function()
			local idle = FakeClient.new(Dualies, DEF)
			idle.Move = Vector3.new(0, 0, 1)
			t.expect(idle.Weapon:HandleJumpPressed()).toBe(false)

			local still = firingHarness()
			still.Move = Vector3.new(0.2, 0, 0)
			t.expect(still.Weapon:HandleJumpPressed()).toBe(false)

			local air = firingHarness()
			air.State = CharacterState.Id.KidAir
			t.expect(air.Weapon:HandleJumpPressed()).toBe(false)

			local dry = firingHarness()
			dry.Ink = PARAMS.RollInkCost - 0.5
			t.expect(dry.Weapon:HandleJumpPressed()).toBe(false)
			t.expect(dry.EmptyClicks).toBeGreaterThanOrEqual(1)

			local chain = firingHarness()
			t.expect(chain.Weapon:HandleJumpPressed()).toBe(true)
			FakeClient.Run(chain, PARAMS.RollDuration + FRAME)
			t.expect(chain.Weapon:HandleJumpPressed()).toBe(true) -- a new roll from the lock
			FakeClient.Run(chain, PARAMS.RollDuration + FRAME)
			t.expect(chain.Weapon:HandleJumpPressed()).toBe(false) -- chain spent
			-- released and the lock over: the chain refills
			chain.Weapon:EndPrimary()
			FakeClient.Run(chain, PARAMS.LockTime + 0.05)
			chain.Weapon:BeginPrimary()
			FakeClient.Run(chain, 0.1)
			t.expect(chain.Weapon:HandleJumpPressed()).toBe(true)
		end)

		t.it("streams Begin/EndPrimary actions for the server's roll rules", function()
			local h = FakeClient.new(Dualies, DEF)
			h.Weapon:BeginPrimary()
			h.Weapon:EndPrimary()
			local actions = h.Weapon:TakeActionRequests()
			t.expect(#actions).toBe(2)
			t.expect(actions[1].Action).toBe("BeginPrimary")
			t.expect(actions[2].Action).toBe("EndPrimary")
		end)
	end)

	t.describe("server", function()
		t.it("resolves exactly the spread the client predicts, lock shots included", function()
			local behaviour = serverBehaviour()
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, DEF)
			local h = FakeClient.new(Dualies, DEF)
			h.Move = Vector3.new(1, 0, 0)
			h.Weapon:BeginPrimary()
			behaviour.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = h.Now })
			local shots = FakeClient.Run(h, 0.5) -- every shot from the first (bloom history)
			t.expect(h.Weapon:HandleJumpPressed()).toBe(true)
			local dodge = h.Weapon:TakeDodgeRequests()[1]
			for _, shot in FakeClient.Run(h, 0.6) do
				table.insert(shots, shot)
			end
			-- replay on the server: shots before the roll, the roll, then the lock shots
			local rolled = false
			for _, shot in shots do
				if not rolled and shot.ClientTime > dodge.ClientTime then
					fake.Now = dodge.ClientTime
					local ok, reason = behaviour.OnDodgeRoll(fake.Context, runtime, dodge)
					t.expect(reason).toBeNil()
					t.expect(ok).toBe(true)
					rolled = true
				end
				fake.Now = shot.ClientTime
				local predicted = h.Weapon:GetFinalDirection(shot)
				local okValid = behaviour.Validate(fake.Context, runtime, FakeServer.FromShotSpec(fake, runtime, shot).Request, fake.Now)
				t.expect(okValid).toBe(true)
				local resolved = behaviour.Resolve(fake.Context, FakeServer.FromShotSpec(fake, runtime, shot))
				t.expect(resolved.Direction).toBeCloseTo(predicted, 1e-5)
				t.expect(resolved.Variant).toBe(shot.Variant)
			end
			t.expect(rolled).toBe(true)
			local spec = fake.Spawned[1]
			t.expect(spec.Damage).toBe(DEF.Damage)
			t.expect(spec.ImpactPaint.Radius).toBe(assert(DEF.Paint).ImpactRadius)
			t.expect(spec.TrailPaint.Every).toBe(assert(DEF.Paint).TrailEvery)
			-- the lock owes only LockInterval after a locked shot
			t.expect(behaviour.FireInterval(DEF, {}, runtime)).toBe(PARAMS.LockInterval)
		end)

		t.it("validates dodge rolls and owns the DodgeRoll state", function()
			local behaviour = serverBehaviour()
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, DEF)
			local id = runtime.CombatantId
			local function roll(overrides: { [string]: any }?): (boolean, string?)
				local request: { [string]: any } = { Seq = 1, Direction = Vector3.new(0, 0, -1), ClientTime = fake.Now }
				if overrides then
					for key, value in overrides do
						request[key] = value
					end
				end
				return behaviour.OnDodgeRoll(fake.Context, runtime, request)
			end
			t.expect(select(2, roll())).toBe("NotFiring")
			behaviour.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = fake.Now })
			t.expect(select(2, roll({ Direction = Vector3.new(0.1, 0, 0) }))).toBe("Direction")
			fake.Ink[id] = 3
			t.expect(select(2, roll())).toBe("NoInk")
			fake.Ink[id] = 100
			fake.States[id] = CharacterState.Id.SquidSwimming
			t.expect(select(2, roll())).toBe("CannotRoll")
			fake.States[id] = CharacterState.Id.KidGround
			t.expect((roll())).toBe(true)
			t.expect(fake.States[id]).toBe(CharacterState.Id.DodgeRoll)
			t.expect(fake.Ink[id]).toBe(100 - PARAMS.RollInkCost)
			t.expect(behaviour.IsBusy(runtime)).toBe(true)
			t.expect(select(2, roll())).toBe("Rolling")
			-- a shot claimed inside the roll is refused
			local okShot, shotReason = behaviour.Validate(fake.Context, runtime, { ClientTime = fake.Now + 0.1 }, fake.Now + 0.1)
			t.expect(okShot).toBe(false)
			t.expect(shotReason).toBe("Rolling")
			-- the roll paints the ground while it lasts, then the state clears
			for _ = 1, 20 do
				fake.Now += FRAME
				behaviour.Step(fake.Context, runtime, FRAME)
			end
			t.expect(#fake.Paint).toBeGreaterThanOrEqual(5)
			t.expect(fake.Paint[1].Splat.Radius).toBe(PARAMS.RollPaintRadius)
			t.expect(fake.Paint[1].Source.Kind).toBe("Trail")
			t.expect(fake.States[id]).toBe(CharacterState.Id.KidGround)
			-- second roll from the lock, then the chain is spent
			t.expect((roll())).toBe(true)
			fake.Now += PARAMS.RollDuration + 0.01
			behaviour.Step(fake.Context, runtime, FRAME)
			t.expect(select(2, roll())).toBe("NoRolls")
			-- released + lock over -> refilled
			behaviour.OnAction(fake.Context, runtime, { Action = "EndPrimary", ClientTime = fake.Now })
			fake.Now += PARAMS.LockTime + 0.1
			behaviour.Step(fake.Context, runtime, FRAME)
			t.expect(select(2, roll())).toBe("NotFiring") -- released and no recent shot
			behaviour.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = fake.Now })
			t.expect((roll())).toBe(true)
		end)

		t.it("rejects a malformed hand variant", function()
			local behaviour = serverBehaviour()
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, DEF)
			local ok, reason, category = behaviour.Validate(fake.Context, runtime, { ClientTime = fake.Now, Variant = "Both" }, fake.Now)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Variant")
			t.expect(category).toBe("Weapon.Malformed")
		end)
	end)
end
