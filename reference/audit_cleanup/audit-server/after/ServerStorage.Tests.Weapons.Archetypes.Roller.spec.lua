--!strict
-- Swell Roller (Chat 12): flick wind-up / cooldown / drops (horizontal fan and vertical flick),
-- rolling start and speed ramp, drop damage falloff, the drum hitbox and band, and the server
-- behaviour (wind-up validation, drop parity, roll damage, ink per distance, band paint).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local Roller = require(ReplicatedStorage.Shared.Weapons.Archetypes.Roller)
local RollerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.RollerRules)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local FakeClient = require(script.Parent.Support.FakeClient)
local FakeServer = require(script.Parent.Support.FakeServer)

local DEF = WeaponData.Require("SwellRoller")
local PARAMS = RollerRules.Params(DEF)
local FRAME = FakeClient.FRAME

local function serverBehaviour(): any
	local services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	return (require :: any)(services:WaitForChild("WeaponService"):WaitForChild("Archetypes"):WaitForChild("Roller"))
end

local function yawOf(velocity: Vector3): number
	return math.deg(math.atan2(velocity.X, velocity.Z))
end

return function(t: TestKit.Context)
	t.describe("rules", function()
		t.it("builds 9 deterministic drops: a 34-degree fan at INKWAVE speeds", function()
			local origin = Vector3.new(0, 5.2, -2.4)
			local drops = RollerRules.Drops(DEF, origin, Vector3.new(0, 0, -1), "Flick", 777)
			local again = RollerRules.Drops(DEF, origin, Vector3.new(0, 0, -1), "Flick", 777)
			t.expect(#drops).toBe(9)
			local minYaw, maxYaw = math.huge, -math.huge
			for index, drop in drops do
				t.expect(drop.Velocity).toEqual(again[index].Velocity)
				local yaw = yawOf(drop.Velocity)
				yaw = if yaw < 0 then yaw + 360 else yaw
				minYaw, maxYaw = math.min(minYaw, yaw), math.max(maxYaw, yaw)
				-- vertical component = sin(18.3 deg) x speed; speed within INKWAVE's bands
				local speed = drop.Velocity.Y / math.sin(PARAMS.FlickPitchOffset)
				if index == 5 then
					t.expect(speed).toBeGreaterThanOrEqual(74.8 - 1e-3)
					t.expect(speed).toBeLessThanOrEqual(80.24 + 1e-3)
				elseif index == 1 or index == 9 then
					t.expect(speed).toBeGreaterThanOrEqual(55.76 - 1e-3)
					t.expect(speed).toBeLessThanOrEqual(61.2 + 1e-3)
				end
				t.expect(drop.PaintRadius).toBeGreaterThanOrEqual(PARAMS.DropImpactRadius * 0.85 - 1e-6)
				t.expect(drop.PaintRadius).toBeLessThanOrEqual(PARAMS.DropImpactRadius * 1.15 + 1e-6)
			end
			t.expect(maxYaw - minYaw).toBeGreaterThan(PARAMS.FlickFanDegrees - 2 * math.deg(PARAMS.FlickYawJitter) - 1e-3)
			t.expect(maxYaw - minYaw).toBeLessThan(PARAMS.FlickFanDegrees + 2 * math.deg(PARAMS.FlickYawJitter) + 1e-3)
			local other = RollerRules.Drops(DEF, origin, Vector3.new(0, 0, -1), "Flick", 778)
			t.expect(other[1].Velocity == drops[1].Velocity).toBe(false)
		end)

		t.it("makes the vertical flick a narrow column that reaches further", function()
			local origin = Vector3.new(0, 5.2, 0)
			local drops = RollerRules.Drops(DEF, origin, Vector3.new(0, 0, -1), "FlickVertical", 42)
			local minYaw, maxYaw = math.huge, -math.huge
			local fastest = 0
			for _, drop in drops do
				local yaw = yawOf(drop.Velocity)
				yaw = if yaw < 0 then yaw + 360 else yaw
				minYaw, maxYaw = math.min(minYaw, yaw), math.max(maxYaw, yaw)
				fastest = math.max(fastest, drop.Velocity.Magnitude)
			end
			t.expect(maxYaw - minYaw).toBeLessThan(PARAMS.VerticalYawFanDegrees + 2 * math.deg(PARAMS.FlickYawJitter) + 1e-3)
			t.expect(drops[9].Velocity.Y).toBeGreaterThan(drops[1].Velocity.Y) -- speeds grow across the column
			t.expect(fastest).toBeGreaterThan(PARAMS.FlickDropSpeed * 1.2)
		end)

		t.it("drop damage falls from 125 to 30 over 28 studs (one-drop splat within 7.4)", function()
			t.expect(RollerRules.DropDamage(DEF, 0)).toBe(125)
			t.expect(RollerRules.DropDamage(DEF, 28)).toBe(30)
			t.expect(RollerRules.DropDamage(DEF, 60)).toBe(30)
			t.expect(RollerRules.DropDamage(DEF, 7.3)).toBeGreaterThanOrEqual(100)
			t.expect(RollerRules.DropDamage(DEF, 7.5)).toBeLessThan(100)
		end)

		t.it("ramps the roll speed and places the drum box and the band", function()
			t.expect(RollerRules.RollSpeed(DEF, 0)).toBeCloseTo(8.8, 1e-6)
			t.expect(RollerRules.RollSpeed(DEF, 0.45)).toBeCloseTo(17.6, 1e-6)
			local forward = Vector3.new(0, 0, -1)
			t.expect(RollerRules.InRollBox(DEF, Vector3.zero, forward, Vector3.new(0, 0, -4))).toBe(true)
			t.expect(RollerRules.InRollBox(DEF, Vector3.zero, forward, Vector3.new(5, 0, -3))).toBe(true)
			t.expect(RollerRules.InRollBox(DEF, Vector3.zero, forward, Vector3.new(0, 0, -6))).toBe(false)
			t.expect(RollerRules.InRollBox(DEF, Vector3.zero, forward, Vector3.new(0, 0, 2))).toBe(false)
			t.expect(RollerRules.InRollBox(DEF, Vector3.zero, forward, Vector3.new(0, 5, -3))).toBe(false)
			local band = RollerRules.BandCentres(DEF, Vector3.zero, forward)
			t.expect(#band).toBe(3)
			t.expect(band[2]).toEqual(Vector3.new(0, PARAMS.RollPaintHeight, -PARAMS.RollPaintAhead))
			t.expect((band[1] - band[3]).Magnitude).toBeCloseTo(2 * PARAMS.RollPaintLateral, 1e-4)
		end)
	end)

	t.describe("client", function()
		t.it("pays the flick at the press, winds up 0.22 s, then flicks once from the launch point", function()
			local h = FakeClient.new(Roller, "SwellRoller")
			h.Weapon:BeginPrimary()
			local pressTime = h.Now
			t.expect(#FakeClient.Run(h, FRAME)).toBe(0)
			t.expect(h.Ink).toBe(100 - DEF.InkCost)
			t.expect(h.Weapon:IsBusy()).toBe(true)
			t.expect(#FakeClient.Run(h, PARAMS.FlickWindup - 2 * FRAME)).toBe(0)
			local shots = FakeClient.Run(h, 3 * FRAME)
			t.expect(#shots).toBe(1)
			local shot = shots[1]
			t.expect(shot.ClientTime).toBeCloseTo(pressTime + FRAME + PARAMS.FlickWindup, 1e-6)
			t.expect(shot.Variant).toBe("Flick")
			t.expect(shot.Origin).toEqual(Vector3.new(0, PARAMS.FlickLaunchUp, -PARAMS.FlickLaunchAhead))
			h.Weapon:RenderShot(shot)
			t.expect(#h.Renderer.Spawned).toBe(9)
			t.expect(h.Renderer.Spawned[1].Kind).toBe("Drop")
			t.expect(h.Weapon:IsBusy()).toBe(false)
		end)

		t.it("rolls 0.37 s after the press while held, ramping to 17.6 studs/s", function()
			local h = FakeClient.new(Roller, "SwellRoller")
			h.Weapon:BeginPrimary()
			FakeClient.Run(h, 0.3)
			t.expect(Roller.Inspect(h.Weapon).Rolling).toBe(false)
			FakeClient.Run(h, 0.12)
			t.expect(Roller.Inspect(h.Weapon).Rolling).toBe(true)
			t.expect(h.Weapon:GetMoveSpeed()).toBeLessThan(17.6)
			FakeClient.Run(h, 0.5)
			t.expect(h.Weapon:GetMoveSpeed()).toBeCloseTo(17.6, 1e-6)
			t.expect(h.Weapon:IsAimHeld()).toBe(true)
			t.expect(h.Weapon:IsBusy()).toBe(false)
			-- predicted ink per distance: 10 studs rolled
			local inkBefore = h.Ink
			for step = 1, 10 do
				h.Feet = Vector3.new(0, 0, -step)
				FakeClient.Run(h, FRAME)
			end
			t.expect(inkBefore - h.Ink).toBeCloseTo(PARAMS.RollInkPerStud * 10, 0.3)
			-- airborne: no rolling
			h.State = CharacterState.Id.KidAir
			FakeClient.Run(h, FRAME)
			t.expect(Roller.Inspect(h.Weapon).Rolling).toBe(false)
		end)

		t.it("flicks vertically in the air and respects the flick cooldown", function()
			local h = FakeClient.new(Roller, "SwellRoller")
			h.State = CharacterState.Id.KidAir
			h.Weapon:BeginPrimary()
			local first = FakeClient.Run(h, 0.3)
			t.expect(#first).toBe(1)
			t.expect(first[1].Variant).toBe("FlickVertical")
			h.Weapon:EndPrimary()
			FakeClient.Run(h, 0.1)
			h.Weapon:BeginPrimary() -- too early: still cooling down, the buffer expires
			h.Weapon:EndPrimary()
			local early = FakeClient.Run(h, 0.3)
			t.expect(#early).toBe(0)
			h.Weapon:BeginPrimary()
			local second = FakeClient.Run(h, 0.3)
			t.expect(#second).toBe(1)
			t.expect(second[1].ClientTime - first[1].ClientTime).toBeGreaterThanOrEqual(DEF.FireInterval - 1e-6)
		end)

		t.it("empty-clicks without flick ink and still rolls on what is left", function()
			local h = FakeClient.new(Roller, "SwellRoller")
			h.Ink = 5
			h.Weapon:BeginPrimary()
			t.expect(#FakeClient.Run(h, 0.4)).toBe(0)
			t.expect(h.EmptyClicks).toBeGreaterThanOrEqual(1)
			t.expect(Roller.Inspect(h.Weapon).Rolling).toBe(true)
		end)
	end)

	t.describe("server", function()
		t.it("requires the press that wound the flick up, once per press", function()
			local behaviour = serverBehaviour()
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, "SwellRoller")
			local function validate(clientTime: number, variant: string?): (boolean, string?, string?)
				-- (audit 2026-11-12, D2) an honest request arrives at its ClientTime (Validate never looks past the server clock)
				return behaviour.Validate(fake.Context, runtime, { ClientTime = clientTime, Variant = variant or "Flick" }, math.max(fake.Now, clientTime))
			end
			t.expect((select(2, validate(fake.Now)))).toBe("NoPress")
			behaviour.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = fake.Now })
			local press = fake.Now
			t.expect((select(2, validate(press + 0.1)))).toBe("Windup")
			t.expect((select(3, validate(press + 0.1)))).toBe("Weapon.Timing")
			t.expect((select(2, validate(press + 0.22, "Spin")))).toBe("Variant")
			t.expect((validate(press + 0.22))).toBe(true)
			local request = { Seq = 1, WeaponId = DEF.Id, Origin = Vector3.new(0, 5.2, -2.4), Direction = Vector3.new(0, 0, -1), ClientTime = press + 0.22, Variant = "Flick" }
			behaviour.Resolve(fake.Context, FakeServer.Shot(fake, runtime, request))
			t.expect((select(2, validate(press + 0.9)))).toBe("NoPress")
			t.expect((select(2, validate(press + 5)))).toBe("NoPress")
		end)

		t.it("spawns the same 9 drops the client draws, with falloff damage per drop", function()
			local behaviour = serverBehaviour()
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, "SwellRoller")
			local h = FakeClient.new(Roller, "SwellRoller")
			h.Weapon:BeginPrimary()
			behaviour.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = h.Now })
			local shot = FakeClient.Run(h, 0.3)[1]
			h.Weapon:RenderShot(shot)
			fake.Now = shot.ClientTime
			local resolved = behaviour.Resolve(fake.Context, FakeServer.FromShotSpec(fake, runtime, shot))
			t.expect(resolved.Variant).toBe("Flick")
			t.expect(#fake.Spawned).toBe(9)
			for index, spec in fake.Spawned do
				t.expect(spec.Velocity).toBeCloseTo(h.Renderer.Spawned[index].Velocity, 1e-3)
				t.expect(spec.Params.Gravity).toBe(PARAMS.DropGravity)
				t.expect(spec.Damage).toBeNil()
				t.expect(spec.TrailPaint.Every).toBe(PARAMS.DropTrailEvery)
			end
			-- a drop meeting a body 10 studs from the launch point
			local launch = fake.Spawned[1].Origin
			fake.Spawned[1].OnHitCombatant({}, 9, launch + Vector3.new(0, 0, -10))
			fake.Spawned[2].OnHitCombatant({}, 9, launch + Vector3.new(0, 0, -10))
			t.expect(#fake.Damage).toBe(2)
			t.expect(fake.Damage[1].Amount).toBeCloseTo(RollerRules.DropDamage(DEF, 10), 1e-6)
			t.expect(fake.Damage[1].VictimId).toBe(9)
		end)

		t.it("rolls after the flick cooldown: contact damage, ink per stud and three bands", function()
			local behaviour = serverBehaviour()
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, "SwellRoller")
			local id = runtime.CombatantId
			local root = fake.Roots[id]
			root.AssemblyLinearVelocity = Vector3.new(0, 0, -17.6)
			local function ahead(): Vector3
				return ShotMath.GetFeet(root.Position) + Vector3.new(0, 0, -3)
			end
			fake.Targets = { { CombatantId = 9, Feet = ahead(), Height = 5.8 } }
			behaviour.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = fake.Now })
			local press = fake.Now
			local function advance(seconds: number, move: number?)
				local frames = math.floor(seconds / FRAME + 1e-9)
				for _ = 1, frames do
					fake.Now += FRAME
					if move ~= nil then
						root.Position += Vector3.new(0, 0, -move * FRAME)
						fake.Targets[1].Feet = ahead()
					end
					behaviour.Step(fake.Context, runtime, FRAME)
				end
			end
			-- Chat 24B (W6): the drum's speed gate is the server-observed motion, so the roller moves.
			advance(0.3, 17.6)
			t.expect(#fake.Damage).toBe(0) -- the expected flick holds the roll back 0.37 s
			t.expect(behaviour.IsBusy(runtime)).toBe(true)
			fake.Now = press + 0.38
			behaviour.Step(fake.Context, runtime, FRAME)
			t.expect(#fake.Damage).toBe(1)
			t.expect(fake.Damage[1].Amount).toBe(DEF.Damage)
			t.expect(fake.Damage[1].Tags[1]).toBe("Roll")
			advance(0.3, 17.6)
			t.expect(#fake.Damage).toBe(1) -- the same victim again only after 0.5 s
			advance(0.3, 17.6)
			t.expect(#fake.Damage).toBe(2)
			t.expect(fake.Ink[id]).toBeLessThan(100)
			t.expect(#fake.Paint).toBeGreaterThanOrEqual(6)
			t.expect(fake.Paint[1].Splat.Shape).toBe("Stripe")
			t.expect(fake.Paint[1].Source.Kind).toBe("Roller")
			-- ~10.5 studs rolled -> ~2.9 ink
			t.expect(100 - fake.Ink[id]).toBeCloseTo(PARAMS.RollInkPerStud * 17.6 * 0.6, 0.6)
			-- airborne or released: no rolling
			behaviour.OnAction(fake.Context, runtime, { Action = "EndPrimary", ClientTime = fake.Now })
			local paints = #fake.Paint
			advance(0.3, 17.6)
			t.expect(#fake.Paint).toBe(paints)
			t.expect(behaviour.IsBusy(runtime)).toBe(false)
		end)
	end)
end
