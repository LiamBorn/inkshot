--!strict
-- Audit/Server (2026-11-12) D2 / server_match#4 #5: a fire request's ClientTime may run up to MaxFutureSkew ahead of the
-- server clock (FireValidator.CheckClock), but a charger's charge, a splatling's spin-up and a roller's wind-up are
-- judged at min(ClientTime, server now): claiming the future gains nothing. (WeaponService.submitFire clamps the same
-- time before Arsenal.CheckFire / Fire, so a switch, a reload or a cooldown can't be cut short by it either.)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules)
local RollerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.RollerRules)
local SplatlingRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.SplatlingRules)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local FakeServer = require(script.Parent.Parent.Parent.Weapons.Archetypes.Support.FakeServer)

local WEAPONS = ServerScriptService.Server.Services.WeaponService
local AHEAD = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon.MaxFutureSkew -- (audit 2026-11-12, D4 / shared#3) server only

local function behaviour(name: string): any
	return (require :: any)(WEAPONS.Archetypes:FindFirstChild(name))
end

-- The first held time e (s) where the curve still rises over the next AHEAD s (so a claim AHEAD s early would buy charge).
local function risingAt(chargeAt: (number) -> number, tolerance: number): number?
	for step = 1, 60 do
		local e = step * 0.05
		if chargeAt(e + AHEAD + tolerance) > chargeAt(e + tolerance) + 1e-3 then
			return e
		end
	end
	return nil
end

return function(t: TestKit.Context)
	t.describe("a ClientTime ahead of the server clock (D2)", function()
		t.it("the future skew allowed is the one judged here", function()
			t.expect(AHEAD > 0).toBe(true)
		end)

		t.it("a charger's charge is capped at the server's time, not the claimed one", function()
			local charger = behaviour("Charger")
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, charger, "InkSniper")
			local definition = runtime.Definition
			local params = ChargerRules.Params(definition)
			local function allowedAt(held: number): number -- what Validate allows (never below MinCharge)
				return math.max(params.MinCharge, ChargerRules.ChargeAt(definition, held))
			end
			local e = risingAt(allowedAt, params.ChargeTolerance)
			t.expect(e).never.toBeNil()
			local press = fake.Now
			charger.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = press })
			local now = press + (e :: number)
			fake.Now = now
			local claimed = allowedAt((e :: number) + AHEAD + params.ChargeTolerance)
			local honest = allowedAt((e :: number) + params.ChargeTolerance)
			local ok, reason = charger.Validate(fake.Context, runtime, { ClientTime = now + AHEAD, Charge = claimed }, now)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("ChargeTime")
			t.expect((charger.Validate(fake.Context, runtime, { ClientTime = now + AHEAD, Charge = honest }, now))).toBe(true)
		end)

		t.it("a splatling's spin-up is capped at the server's time", function()
			local splatling = behaviour("Splatling")
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, splatling, "GyreSplatling")
			local definition = runtime.Definition
			local params = SplatlingRules.Params(definition)
			local e = risingAt(function(held: number): number
				return SplatlingRules.ChargeAt(definition, held)
			end, params.ChargeTolerance)
			t.expect(e).never.toBeNil()
			local press = fake.Now
			splatling.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = press })
			local now = press + (e :: number)
			fake.Now = now
			local claimed = SplatlingRules.ChargeAt(definition, (e :: number) + AHEAD + params.ChargeTolerance)
			local ok, reason = splatling.Validate(fake.Context, runtime, { ClientTime = now + AHEAD, Charge = claimed }, now)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("ChargeTime")
		end)

		t.it("a roller's flick can't skip the end of its wind-up by claiming it early", function()
			local roller = behaviour("Roller")
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, roller, "SwellRoller")
			local params = RollerRules.Params(runtime.Definition)
			local early = params.TimingTolerance + 0.05
			t.expect(early <= AHEAD).toBe(true)
			local press = fake.Now
			roller.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = press })
			local claim = { ClientTime = press + params.FlickWindup, Variant = "Flick" }
			local ok, reason = roller.Validate(fake.Context, runtime, claim, press + params.FlickWindup - early)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Windup")
			t.expect((roller.Validate(fake.Context, runtime, claim, press + params.FlickWindup))).toBe(true)
		end)
	end)
end
