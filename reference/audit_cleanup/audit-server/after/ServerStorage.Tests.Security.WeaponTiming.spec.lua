--!strict
--[[
	Weapon timing and archetype security fixes (Chat 24B, Documentation/SECURITY.md §4 W2-W8), unit level
	(Edit mode, FakeServer): latency-bounded anchors, the FireRate / FireBurst split, charges that do
	not build while the shooter cannot fire, the roller's queued press, grounded vertical flicks, the
	drum's server-observed speed gate and line of sight, and dodge ink spent only after the roll state.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules)
local RollerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.RollerRules)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local FakeServer = require(script.Parent.Parent.Weapons.Archetypes.Support.FakeServer)
local ArchetypeFixtures = require(script.Parent.Parent.Weapons.Archetypes.Support.ArchetypeFixtures)

local Id = CharacterState.Id
local WEAPONS = ServerScriptService:WaitForChild("Server"):WaitForChild("Services"):WaitForChild("WeaponService")
local FireValidator = (require :: any)(WEAPONS:WaitForChild("FireValidator"))
local SECURITY = SecurityConfig.Validation.Weapons
local FRAME = 1 / 60

local function behaviour(name: string): any
	return (require :: any)(WEAPONS:WaitForChild("Archetypes"):WaitForChild(name))
end

-- A FakeServer context with the Chat 24B fields: CanFire from the fake state, a fixed allowance.
local function fakeWithSecurity(allowance: number): any
	local fake = FakeServer.new()
	fake.Locked = false
	fake.Context.CanFire = function(id: number): boolean
		return CharacterState.GetInfo(fake.Context.GetState(id)).CanFire and not fake.Locked
	end
	fake.Context.TimingAllowance = function(_id: number): number
		return allowance
	end
	return fake
end

return function(t: TestKit.Context)
	t.describe("anchors and rate (W2 / W5)", function()
		t.it("bounds a time anchor by the measured one-way latency plus the slack", function()
			local allowance = FireValidator.Allowance(0.05, SECURITY.TimingSlack, NetworkConfig.MaxClientTimeSkew)
			t.expect(allowance).toBeCloseTo(0.05 + SECURITY.TimingSlack, 1e-9)
			t.expect(FireValidator.Anchor(100 - 1, 100, allowance)).toBeCloseTo(100 - allowance, 1e-9) -- backdated 1 s
			t.expect(FireValidator.Anchor(100 - 0.1, 100, allowance)).toBe(100 - 0.1) -- honest: unchanged
			t.expect(FireValidator.Allowance(5, SECURITY.RewindSlack, NetworkConfig.MaxLagCompensation)).toBe(
				NetworkConfig.MaxLagCompensation
			)
			t.expect(FireValidator.Allowance(0 / 0, 0.1, 1)).toBeCloseTo(0.1, 1e-9)
		end)

		t.it("says FireRate for spacing and FireBurst for an arrival-budget overflow", function()
			local entry = FireValidator.newEntry()
			local interval = 0.1
			local now = 50
			t.expect((FireValidator.CheckRate(entry, now, now, interval))).toBe(true)
			FireValidator.CommitShot(entry, now, now, interval)
			t.expect(select(2, FireValidator.CheckRate(entry, now + 0.02, now, interval))).toBe("FireRate")
			-- honest-looking ClientTimes, but more shots arrive at once than the budget holds. (2026-10-12, live fix:
			-- shots) the budget now also holds the arrival gap since the last accepted shot (up to BurstSeconds: the shots
			-- queued during a hiccup pass), so the overflow is a stream with NO gap: 2 s of steady fire, then ten more
			-- arriving together right behind the last one
			local burst = FireValidator.newEntry()
			local reasons: { string } = {}
			local arrival = 0
			for shot = 0, 19 do
				local clientTime = 200 + shot * interval
				arrival = clientTime + 0.05
				t.expect((FireValidator.CheckRate(burst, clientTime, arrival, interval))).toBe(true)
				FireValidator.CommitShot(burst, clientTime, arrival, interval)
			end
			for shot = 20, 29 do
				local clientTime = 200 + shot * interval
				local ok, reason = FireValidator.CheckRate(burst, clientTime, arrival, interval)
				if ok then
					FireValidator.CommitShot(burst, clientTime, arrival, interval)
				else
					table.insert(reasons, reason :: string)
				end
			end
			t.expect(#reasons).toBeGreaterThan(0)
			for _, reason in reasons do
				t.expect(reason).toBe("FireBurst")
			end
			t.expect(SecurityConfig.Categories["Weapon.FireBurst"]).toBe("Lag")
		end)
	end)

	t.describe("charges (W7)", function()
		t.it("a charger's clock does not run while it cannot fire; it restarts a latency allowance early", function()
			local charger = behaviour("Charger")
			local fake = fakeWithSecurity(0.25)
			local runtime = FakeServer.Runtime(fake, charger, "InkSniper")
			local definition = WeaponData.Require("InkSniper")
			local press = fake.Now
			charger.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = press })
			-- 1.5 s in squid form holding the trigger: no charge builds meanwhile
			fake.States[FakeServer.SHOOTER] = Id.SquidSwimming
			for _ = 1, 90 do
				fake.Now += FRAME
				charger.Step(fake.Context, runtime, FRAME)
			end
			fake.States[FakeServer.SHOOTER] = Id.KidGround
			local back = fake.Now
			local function validate(clientTime: number, charge: number): (boolean, string?, string?)
				-- (audit 2026-11-12, D2) an honest request arrives at its ClientTime (Validate never looks past the server clock)
				return charger.Validate(fake.Context, runtime, { ClientTime = clientTime, Charge = charge }, math.max(fake.Now, clientTime))
			end
			t.expect((select(2, validate(back + 0.05, 1)))).toBe("ChargeTime") -- not a stored full charge
			-- the client restarted its charge when it could fire again: 1 s later, a full charge is fine
			t.expect((validate(back + 1.0, 1))).toBe(true)
			t.expect(ChargerRules.ChargeAt(definition, 0.3 + 0.05)).toBeLessThan(1)
		end)

		t.it("a splatling's spin-up does not build during a controls lock either", function()
			local splatling = behaviour("Splatling")
			local fake = fakeWithSecurity(0.25)
			local runtime = FakeServer.Runtime(fake, splatling, "GyreSplatling")
			local press = fake.Now
			splatling.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = press })
			fake.Locked = true
			for _ = 1, 60 do
				fake.Now += FRAME
				splatling.Step(fake.Context, runtime, FRAME)
			end
			fake.Locked = false
			t.expect(runtime.ArchetypeState.ChargeStart).toBeGreaterThan(press + 0.5)
		end)
	end)

	t.describe("roller (W7 / W4 / W6)", function()
		t.it("a re-press during the wind-up keeps the pending flick and winds up the next one", function()
			local roller = behaviour("Roller")
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, roller, "SwellRoller")
			local params = RollerRules.Params(runtime.Definition)
			local definition = runtime.Definition
			local function validate(clientTime: number): (boolean, string?, string?)
				-- (audit 2026-11-12, D2) an honest request arrives at its ClientTime
				return roller.Validate(fake.Context, runtime, { ClientTime = clientTime, Variant = "Flick" }, math.max(fake.Now, clientTime))
			end
			local press = fake.Now
			roller.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = press })
			roller.OnAction(fake.Context, runtime, { Action = "EndPrimary", ClientTime = press + 0.05 })
			roller.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = press + 0.1 }) -- re-press
			local first = press + params.FlickWindup
			t.expect((validate(first))).toBe(true) -- the pending flick still belongs to the first press
			local request = {
				Seq = 1,
				WeaponId = definition.Id,
				Origin = Vector3.new(0, 5.2, -2.4),
				Direction = Vector3.new(0, 0, -1),
				ClientTime = first,
				Variant = "Flick",
			}
			roller.Resolve(fake.Context, FakeServer.Shot(fake, runtime, request))
			-- the second press winds up the next flick (after the flick cooldown, within its buffer)
			local second = press + 0.1 + params.FlickWindup + 0.2
			t.expect((validate(second))).toBe(true)
			t.expect((select(2, validate(press + 0.1 + 0.05)))).toBe("Windup")
		end)

		t.it("refuses a vertical flick while the server has the roller grounded", function()
			local roller = behaviour("Roller")
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, roller, "SwellRoller")
			local params = RollerRules.Params(runtime.Definition)
			local press = fake.Now
			roller.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = press })
			local ok, reason, category = roller.Validate(
				fake.Context,
				runtime,
				{ ClientTime = press + params.FlickWindup, Variant = "FlickVertical" },
				press + params.FlickWindup -- (audit 2026-11-12, D2) arrives at its ClientTime
			)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Variant")
			t.expect(category).toBe("Weapon.Timing")
			fake.States[FakeServer.SHOOTER] = Id.KidAir
			t.expect((roller.Validate(fake.Context, runtime, { ClientTime = press + params.FlickWindup, Variant = "FlickVertical" }, press + params.FlickWindup))).toBe(
				true
			)
		end)

		t.it("a stationary roller with a spoofed velocity deals no contact damage; walls block the drum", function()
			local roller = behaviour("Roller")
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, roller, "SwellRoller")
			local root = fake.Roots[FakeServer.SHOOTER]
			root.AssemblyLinearVelocity = Vector3.new(0, 0, -60) -- a client claim
			local function ahead(): Vector3
				return ShotMath.GetFeet(root.Position) + Vector3.new(0, 0, -3)
			end
			fake.Targets = { { CombatantId = 9, Feet = ahead(), Height = 5.8 } }
			roller.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = fake.Now - 1 })
			runtime.ArchetypeState.FlickExpected = false -- no flick pending: rolling may start at once
			local function advance(seconds: number, speed: number)
				for _ = 1, math.floor(seconds / FRAME + 1e-9) do
					fake.Now += FRAME
					root.Position += Vector3.new(0, 0, -speed * FRAME)
					fake.Targets[1].Feet = ahead()
					roller.Step(fake.Context, runtime, FRAME)
				end
			end
			advance(0.6, 0)
			t.expect(#fake.Damage).toBe(0)
			fake.Blocked = true -- a wall between the drum and the victim
			advance(0.6, 17.6)
			t.expect(#fake.Damage).toBe(0)
			fake.Blocked = false
			advance(0.3, 17.6)
			t.expect(#fake.Damage).toBe(1)
		end)
	end)

	t.describe("dodge (W8)", function()
		t.it("spends the roll ink only once the roll state is taken", function()
			local dualies = behaviour("Dualies")
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, dualies, ArchetypeFixtures.TwinfinDualies) -- no dualies weapon since 2026-10-03
			dualies.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = fake.Now })
			fake.Context.SetState = function(): boolean
				return false -- the state service refuses the roll (a race with a server-owned state)
			end
			local before = fake.Ink[FakeServer.SHOOTER]
			local accepted, reason = dualies.OnDodgeRoll(fake.Context, runtime, { Seq = 1, Direction = Vector3.new(1, 0, 0), ClientTime = fake.Now })
			t.expect(accepted).toBe(false)
			t.expect(reason).toBe("CannotRoll")
			t.expect(fake.Ink[FakeServer.SHOOTER]).toBe(before)
		end)
	end)
end
