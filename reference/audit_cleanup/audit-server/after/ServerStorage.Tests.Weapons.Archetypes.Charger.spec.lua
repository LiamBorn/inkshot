--!strict
-- Charger archetype (Chat 12): the S-curve and partial-charge rules, the client charge / release / ink
-- cap / zoom / laser, the server charge clock (plausibility), hitscan damage and line paint, the laser
-- telegraphs and their remote rendering. Wave H (Chat 32): checked on the Glint Charger fixture (the
-- Ink Sniper's INKWAVE numbers, Support/ArchetypeFixtures); the Ink Sniper's own wave H numbers
-- (0.55 s charge, 120 / 210 head, 5-round magazine) are in Tests/Combat/Arsenal.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Charger = require(ReplicatedStorage.Shared.Weapons.Archetypes.Charger)
local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local FakeClient = require(script.Parent.Support.FakeClient)
local FakeServer = require(script.Parent.Support.FakeServer)
local ArchetypeFixtures = require(script.Parent.Support.ArchetypeFixtures)

local DEF: any = ArchetypeFixtures.GlintCharger
local PARAMS = ChargerRules.Params(DEF)
local FRAME = FakeClient.FRAME

local function serverBehaviour(): any
	local services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	return (require :: any)(services:WaitForChild("WeaponService"):WaitForChild("Archetypes"):WaitForChild("Charger"))
end

return function(t: TestKit.Context)
	t.describe("rules", function()
		t.it("follows INKWAVE's S-curve and partial-charge numbers", function()
			t.expect(ChargerRules.Curve(DEF, 0)).toBe(0)
			t.expect(ChargerRules.Curve(DEF, 0.1)).toBeCloseTo(0.125, 1e-9)
			t.expect(ChargerRules.Curve(DEF, 0.2)).toBeCloseTo(0.25, 1e-9)
			t.expect(ChargerRules.Curve(DEF, 0.6)).toBeCloseTo(0.625, 1e-9)
			t.expect(ChargerRules.ChargeAt(DEF, 1.0)).toBeCloseTo(1, 1e-9)
			t.expect(ChargerRules.Range(DEF, 0.12)).toBeCloseTo(51.68, 1e-6)
			t.expect(ChargerRules.Range(DEF, 1)).toBe(108)
			t.expect(ChargerRules.Damage(DEF, 0.12)).toBeCloseTo(47.104, 1e-6)
			t.expect(ChargerRules.Damage(DEF, 0.95)).toBeCloseTo(96.24, 1e-6)
			t.expect(ChargerRules.Damage(DEF, 0.998)).toBeLessThan(100) -- partials never one-shot
			t.expect(ChargerRules.Damage(DEF, 1)).toBe(160)
			t.expect(ChargerRules.InkCost(DEF, 0.05)).toBeCloseTo(2.16, 1e-9)
			t.expect(ChargerRules.InkCost(DEF, 1)).toBe(18)
			t.expect(ChargerRules.HitRadius(DEF)).toBeCloseTo(2.08 - 1.52 * 0.95, 1e-9)
			t.expect(#ChargerRules.LinePoints(DEF, 50)).toBe(10)
			t.expect(ChargerRules.MoveSpeed(DEF, 0)).toBe(16.8)
			t.expect(ChargerRules.MoveSpeed(DEF, 0.4)).toBeCloseTo(7.2, 1e-9)
			local fov, boom = ChargerRules.CameraEffects(DEF, 1)
			t.expect(fov).toBe(-14)
			t.expect(boom).toBeCloseTo(-2.4, 1e-9)
		end)
	end)

	t.describe("client", function()
		t.it("charges to full in 1 s, zooms and lasers, fires on release for 18 ink", function()
			local h = FakeClient.new(Charger, DEF)
			h.Weapon:BeginPrimary()
			FakeClient.Run(h, 0.5)
			t.expect(h.Weapon:GetReticleState().Charge).toBeCloseTo(ChargerRules.ChargeAt(DEF, 0.5), 0.02)
			t.expect(h.Weapon:IsBusy()).toBe(true)
			t.expect(h.Renderer.Lasers.LocalCharger).never.toBeNil()
			local origin, direction, length = h.Renderer.Lasers.LocalCharger.Provider()
			t.expect(origin).toEqual((h.Aim :: any).Origin)
			t.expect(direction).toEqual((h.Aim :: any).Direction)
			t.expect(length).toBeGreaterThan(44)
			FakeClient.Run(h, 0.6)
			t.expect(h.Weapon:GetReticleState().Charge).toBe(1)
			t.expect(h.Weapon:GetMoveSpeed()).toBeCloseTo(7.2, 1e-9)
			local fov = h.Weapon:GetCameraEffects()
			t.expect(fov).toBe(-14)
			t.expect(h.Ink).toBe(100) -- no ink until the release
			h.Weapon:EndPrimary()
			local shots = FakeClient.Run(h, FRAME)
			t.expect(#shots).toBe(1)
			t.expect(shots[1].Charge).toBe(1)
			t.expect(h.Ink).toBeCloseTo(82, 1e-9)
			t.expect(h.Renderer.Lasers.LocalCharger).toBeNil()
			t.expect((h.Weapon:GetCameraEffects())).toBeNil()
			h.Weapon:RenderShot(shots[1])
			t.expect(#h.Renderer.Beams).toBe(1)
			-- the cooldown: holding again charges only 0.28 s after the shot
			h.Weapon:BeginPrimary()
			FakeClient.Run(h, 0.2)
			t.expect(Charger.Inspect(h.Weapon).Charging).toBe(false)
			FakeClient.Run(h, 0.15)
			t.expect(Charger.Inspect(h.Weapon).Charging).toBe(true)
		end)

		t.it("taps at the minimum charge, caps the charge by ink and needs 3.6 ink to start", function()
			local tap = FakeClient.new(Charger, DEF)
			tap.Weapon:BeginPrimary()
			FakeClient.Run(tap, 2 * FRAME)
			tap.Weapon:EndPrimary()
			local shots = FakeClient.Run(tap, FRAME)
			t.expect(#shots).toBe(1)
			t.expect(shots[1].Charge).toBe(PARAMS.MinCharge)
			t.expect(tap.Ink).toBeCloseTo(100 - 2.16, 1e-9)

			local low = FakeClient.new(Charger, DEF)
			low.Ink = 9
			low.Weapon:BeginPrimary()
			FakeClient.Run(low, 1.2)
			t.expect(Charger.Inspect(low.Weapon).Charge).toBeCloseTo(0.5, 1e-9)

			local dry = FakeClient.new(Charger, DEF)
			dry.Ink = 3
			dry.Weapon:BeginPrimary()
			FakeClient.Run(dry, 0.3)
			t.expect(Charger.Inspect(dry.Weapon).Charging).toBe(false)
			t.expect(dry.EmptyClicks).toBeGreaterThanOrEqual(1)
		end)
	end)

	t.describe("server", function()
		t.it("caps the claimed charge by the server's charge clock", function()
			local behaviour = serverBehaviour()
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, DEF)
			local function validate(clientTime: number, charge: number?): (boolean, string?, string?)
				-- (audit 2026-11-12, D2) an honest request arrives at its ClientTime (Validate never looks past the server clock)
				return behaviour.Validate(fake.Context, runtime, { ClientTime = clientTime, Charge = charge }, math.max(fake.Now, clientTime))
			end
			t.expect((select(2, validate(fake.Now, 1)))).toBe("NotCharging")
			local press = fake.Now
			behaviour.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = press })
			t.expect((select(2, validate(press + 0.1, 1)))).toBe("ChargeTime")
			t.expect((select(3, validate(press + 0.1, 1)))).toBe("Weapon.Charge")
			t.expect((select(2, validate(press + 0.1, nil)))).toBe("Charge")
			t.expect((validate(press + 0.1, PARAMS.MinCharge))).toBe(true)
			t.expect((validate(press + 0.2, 0.29))).toBe(true)
			t.expect((validate(press + 1.0, 1))).toBe(true)
			t.expect(behaviour.InkCost(DEF, { Charge = 0.05 }, runtime)).toBeCloseTo(2.16, 1e-9)
			-- released without a shot: that charge cannot be fired later
			fake.Now = press + 1.2
			behaviour.OnAction(fake.Context, runtime, { Action = "EndPrimary", ClientTime = press + 1.2 })
			t.expect((select(2, validate(press + 2, 1)))).toBe("NotCharging")
		end)

		t.it("hitscans the charged range: full charge splats, partials chip; paints the line", function()
			local behaviour = serverBehaviour()
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, DEF)
			behaviour.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = fake.Now })
			fake.HitscanResult = { Position = Vector3.new(0, 4, -60), Distance = 60, CombatantId = 9 }
			local request = { Seq = 1, WeaponId = DEF.Id, Origin = Vector3.new(1, 4.2, -2), Direction = Vector3.new(0, 0, -1), ClientTime = fake.Now + 1, Charge = 1 }
			local resolved = behaviour.Resolve(fake.Context, FakeServer.Shot(fake, runtime, request, { ViewDelay = 0.12 }))
			t.expect(resolved.Charge).toBe(1)
			local scan = fake.Hitscans[1]
			t.expect(scan.MaxDistance).toBe(108)
			t.expect(scan.Radius).toBeCloseTo(ChargerRules.HitRadius(DEF), 1e-9)
			t.expect(scan.ViewDelay).toBe(0.12)
			t.expect(fake.Damage[1].Amount).toBe(160)
			t.expect(fake.Damage[1].Tags[2]).toBe("FullCharge")
			t.expect(#fake.Paint).toBe(#ChargerRules.LinePoints(DEF, 60))
			-- a partial charge into a wall: chip damage none, line + end splat
			fake.HitscanResult = { Position = Vector3.new(0, 4, -40), Normal = Vector3.new(0, 0, 1), Distance = 40, CombatantId = nil }
			behaviour.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = fake.Now + 2 })
			local partial = { Seq = 2, WeaponId = DEF.Id, Origin = Vector3.new(1, 4.2, -2), Direction = Vector3.new(0, 0, -1), ClientTime = fake.Now + 2.5, Charge = 0.5 }
			local paintsBefore = #fake.Paint
			behaviour.Resolve(fake.Context, FakeServer.Shot(fake, runtime, partial))
			t.expect(#fake.Damage).toBe(1)
			t.expect(fake.Hitscans[2].MaxDistance).toBe(76)
			t.expect(#fake.Paint - paintsBefore).toBe(#ChargerRules.LinePoints(DEF, 40) + 1)
			local last = fake.Paint[#fake.Paint].Splat
			t.expect(last.Radius).toBeCloseTo(PARAMS.EndSplatRadius * 0.8, 1e-9)
		end)

		t.it("telegraphs the laser while charging and ends it on release", function()
			local behaviour = serverBehaviour()
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, DEF)
			behaviour.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = fake.Now })
			for _ = 1, 40 do
				fake.Now += FRAME
				behaviour.Step(fake.Context, runtime, FRAME)
			end
			t.expect(behaviour.IsBusy(runtime)).toBe(true)
			t.expect(fake.Telegraphs[1].Payload.Variant).toBe("ChargeBegin")
			t.expect(fake.Telegraphs[2].Payload.Variant).toBe("ChargeHold")
			t.expect(fake.Telegraphs[2].Payload.Charge).toBeGreaterThan(0.2)
			behaviour.OnAction(fake.Context, runtime, { Action = "EndPrimary", ClientTime = fake.Now })
			t.expect(fake.Telegraphs[#fake.Telegraphs].Payload.Variant).toBe("ChargeEnd")
			fake.Now += FRAME
			behaviour.Step(fake.Context, runtime, FRAME)
			t.expect(behaviour.IsBusy(runtime)).toBe(false)
		end)
	end)

	t.describe("remote", function()
		t.it("draws a remote laser from the telegraph and the beam from the shot", function()
			local h = FakeClient.new(Charger, DEF)
			local renderer = h.Renderer
			local telegraph = { ShooterId = 7, WeaponId = DEF.Id, Origin = Vector3.new(0, 4, 0), Direction = Vector3.new(0, 0, -1), Seed = 0, ServerTime = 50, Charge = 0.5, Variant = "ChargeBegin" }
			Charger.RenderRemoteShot(renderer, DEF, telegraph :: any, Color3.new(1, 0, 0), 0, nil)
			local laser = renderer.Lasers["Charger:7"]
			t.expect(laser).never.toBeNil()
			t.expect(laser.Ttl).toBe(PARAMS.TelegraphTtl)
			local origin, direction, length = laser.Provider()
			t.expect(origin).toEqual(Vector3.new(0, 4, 0))
			t.expect(direction).toEqual(Vector3.new(0, 0, -1))
			t.expect(length).toBeCloseTo(ChargerRules.Range(DEF, 0.5), 1e-9)
			t.expect(Charger.GetRemoteActions(telegraph :: any)).toEqual({ "AimStart" })
			local shot: any = table.clone(telegraph)
			shot.Variant = nil
			shot.Charge = 1
			Charger.RenderRemoteShot(renderer, DEF, shot :: any, Color3.new(1, 0, 0), 0, nil)
			t.expect(renderer.Lasers["Charger:7"]).toBeNil()
			t.expect(#renderer.Beams).toBe(1)
			t.expect(Charger.GetRemoteActions(shot :: any)).toEqual({ "AimEnd", "Fire" })
		end)
	end)
end
