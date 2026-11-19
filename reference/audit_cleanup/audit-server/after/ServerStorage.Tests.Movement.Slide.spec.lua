--!strict
--[[
	Slide (GameplayNew 2026-10-14, reference/gameplay_new_live/slide): the slide's rules (Shared/Movement/Slide with
	SlideConfig, PLAN D8: kid form, grounded, moving; 0.45 s from x1.6 the run speed back to it; 1.6 s cooldown; squid,
	a jump, the air or death end it; firing is allowed), the burst driven through MovementCore the way
	MovementController drives it (30 / 60 / 144 fps), the camera dip, the server's grant rules and RequestSlide's
	schema, and MovementValidator.GrantSlide (a granted slide is never reported, chained grants never lift the
	sustained-speed cap, Reset ends a grant). Synthetic 30 Hz samples for the validator.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SlideConfig = require(ReplicatedStorage.Shared.Config.SlideConfig)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local MovementCore = require(ReplicatedStorage.Shared.Movement.MovementCore)
local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)
local Slide = require(ReplicatedStorage.Shared.Movement.Slide)
local MovementValidator = require(ServerScriptService.Server.Services.MovementValidationService.MovementValidator)
local FakeWorld = require(script.Parent.FakeWorld)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local MOVEMENT = PlayerConfig.Movement
local V = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement -- (audit 2026-11-12, D4 / shared#3) server only
local RUN = MOVEMENT.Run.TopSpeed
local TICK = 1 / 30
local ID = 11

type Report = { Id: number, Category: string, Severity: MovementValidator.Severity, Detail: string }
type Point = { Time: number, Position: Vector3 }

-- The facts of a kid running on dry ground with the cooldown over: a slide may start.
local function startFacts(): Slide.StartFacts
	return {
		HasCharacter = true,
		Passive = false,
		ServerOwned = false,
		Locked = false,
		Flying = false,
		Form = "Kid",
		Grounded = true,
		State = Id.KidGround,
		Rolling = false,
		WantSquid = false,
		MoveMagnitude = 1,
		Active = false,
		Now = 10,
		ReadyAt = 0,
	}
end

local function stepFacts(): Slide.StepFacts
	return {
		Elapsed = 0.1,
		Passive = false,
		ServerOwned = false,
		Locked = false,
		Flying = false,
		WantSquid = false,
		Jumped = false,
		Grounded = true,
		State = Id.KidGround,
		Rolling = false,
		Reversed = false,
	}
end

local function flatSpeed(velocity: Vector3): number
	return Vector3.new(velocity.X, 0, velocity.Z).Magnitude
end

--[[
	A run along +X on a flat floor at `rate` fps, then a slide driven exactly like MovementController does it (the start
	impulse to Slide.StartVelocity, then SpeedScale from the run speed, Move along the slide, MoveSpeed nil) and a
	settle. Returns the slide's per-step speeds, its extra distance over a plain run of the same time, whether it stayed
	grounded, the speed after the settle, and the feet path (time, position) from 1 s before the slide.
]]
local function simulateSlide(rate: number): ({ number }, number, boolean, number, { Point })
	local dt = 1 / rate
	local env = FakeWorld.new():AddFloor(0):Environment()
	local motor = MovementCore.newMotor(Vector3.new(0, 0.5, 0))
	local input: MovementTypes.StepInput = { Move = Vector3.xAxis, JumpPressed = false, MoveSpeed = nil, Locked = false }
	local path: { Point } = {}
	local time = 0
	local function record()
		table.insert(path, { Time = time, Position = motor.Position })
	end
	for _ = 1, math.ceil(1 / dt) do
		MovementCore.Step(motor, input, env, dt)
		time += dt
		record()
	end
	local startX = motor.Position.X
	local flat = Vector3.new(motor.Velocity.X, 0, motor.Velocity.Z)
	MovementCore.ApplyImpulse(motor, Slide.StartVelocity(Vector3.xAxis) - flat)
	local speeds: { number } = {}
	local grounded = true
	local elapsed = 0
	while elapsed < SlideConfig.Duration - 1e-9 do
		input.SpeedScale = Slide.SpeedScale(elapsed)
		MovementCore.Step(motor, input, env, dt)
		elapsed += dt
		time += dt
		record()
		grounded = grounded and motor.Grounded
		table.insert(speeds, flatSpeed(motor.Velocity))
	end
	local extra = (motor.Position.X - startX) - RUN * elapsed
	input.SpeedScale = nil
	for _ = 1, math.ceil(0.5 / dt) do
		MovementCore.Step(motor, input, env, dt)
		time += dt
		record()
	end
	return speeds, extra, grounded, flatSpeed(motor.Velocity), path
end

local function setup(): (MovementValidator.Validator, { Report })
	local reports: { Report } = {}
	local validator = MovementValidator.new(function(id: number, category: string, severity: MovementValidator.Severity, detail: string)
		table.insert(reports, { Id = id, Category = category, Severity = severity, Detail = detail })
	end)
	return validator, reports
end

local function groundSample(time: number): MovementValidator.Sample
	return { Grounded = true, OwnerId = 0, Relation = "Neutral", Normal = Vector3.yAxis, Part = nil, Height = 0, Time = time }
end

local function count(reports: { Report }, category: string): number
	local n = 0
	for _, report in reports do
		if report.Category == category then
			n += 1
		end
	end
	return n
end

-- Feeds the validator `seconds` of 30 Hz samples moving along +X at `speedAt(t)` from `start` (time, x); returns the end.
local function run(
	validator: MovementValidator.Validator,
	start: number,
	x: number,
	seconds: number,
	speedAt: (t: number) -> number,
	onTick: ((time: number) -> ())?
): (number, number)
	local time = start
	local t = 0
	while t < seconds - 1e-9 do
		t += TICK
		time += TICK
		x += speedAt(t) * TICK
		if onTick then
			onTick(time)
		end
		validator:Observe(ID, time, Vector3.new(x, 0, 0), groundSample(time), Id.KidGround)
	end
	return time, x
end

return function(t: TestKit.Context)
	t.describe("rules (PLAN D8)", function()
		t.it("pins the planned numbers", function()
			t.expect(SlideConfig.Duration).toBe(0.45)
			t.expect(SlideConfig.PeakScale).toBe(1.6)
			t.expect(SlideConfig.Cooldown).toBe(1.6)
			t.expect(SlideConfig.MinMoveInput).toBe(0.2)
			t.expect(SlideConfig.CameraDip).toBe(1)
			t.expect(SlideConfig.Server.Cooldown < SlideConfig.Cooldown).toBe(true)
			t.expect(Slide.GrantSpeed()).toBeCloseTo(RUN * 1.6, 1e-9)
			t.expect(Slide.GrantSeconds()).toBeCloseTo(SlideConfig.Duration + V.SpeedWindow + SlideConfig.Server.LagSlack, 1e-9)
			-- chained grants never overlap: a grant ends before the next one may start
			t.expect(Slide.GrantSeconds() < SlideConfig.Server.Cooldown).toBe(true)
		end)

		t.it("starts only for a moving kid on the ground with free controls and the cooldown over", function()
			t.expect(Slide.WhyNotStart(startFacts(), true)).toBeNil()
			local cases: { any } = { -- { reason, set the blocking fact }
				{ "NoCharacter", function(f) f.HasCharacter = false end },
				{ "Sliding", function(f) f.Active = true end },
				{ "Cooldown", function(f) f.ReadyAt = f.Now + 0.01 end },
				{ "Passive", function(f) f.Passive = true end },
				{ "ServerState", function(f) f.ServerOwned = true end },
				{ "Locked", function(f) f.Locked = true end },
				{ "Flying", function(f) f.Flying = true end },
				{ "Form", function(f) f.Form = "Squid" end },
				{ "Squid", function(f) f.WantSquid = true end },
				{ "Air", function(f) f.Grounded = false end },
				{ "Roll", function(f) f.Rolling = true end },
				{ "State", function(f) f.State = Id.SquidSwimming end },
				{ "Still", function(f) f.MoveMagnitude = 0.19 end },
			}
			for _, case in cases do
				local facts = startFacts()
				case[2](facts)
				t.expect(Slide.WhyNotStart(facts, true)).toBe(case[1])
			end
			local enemy = startFacts()
			enemy.State = Id.KidEnemyInk
			t.expect(Slide.WhyNotStart(enemy, true)).toBe(if SlideConfig.AllowOnEnemyInk then nil else "EnemyInk")
			local edge = startFacts()
			edge.MoveMagnitude = SlideConfig.MinMoveInput
			t.expect(Slide.WhyNotStart(edge, true)).toBeNil()
			local due = startFacts()
			due.ReadyAt = due.Now -- the cooldown ends exactly now
			t.expect(Slide.WhyNotStart(due, true)).toBeNil()
			t.expect(Slide.WhyNotStart(startFacts(), false)).toBe("Disabled")
		end)

		t.it("runs from x1.6 the run speed back to x1 over 0.45 s (1 outside, NaN-safe)", function()
			t.expect(Slide.SpeedScale(0)).toBeCloseTo(SlideConfig.PeakScale, 1e-9)
			t.expect(Slide.SpeedScale(SlideConfig.Duration)).toBe(1)
			t.expect(Slide.SpeedScale(5)).toBe(1)
			t.expect(Slide.SpeedScale(-0.1)).toBe(1)
			t.expect(Slide.SpeedScale(0 / 0)).toBe(1)
			local previous = math.huge
			for step = 0, 45 do
				local scale = Slide.SpeedScale(step / 100)
				t.expect(scale <= previous + 1e-12).toBe(true)
				t.expect(scale >= 1 and scale <= SlideConfig.PeakScale).toBe(true)
				previous = scale
			end
			local start = Slide.StartVelocity(Vector3.new(3, 5, 4))
			t.expect(start.Y).toBe(0)
			t.expect(start.Magnitude).toBeCloseTo(RUN * SlideConfig.PeakScale, 1e-4)
			t.expect(start.Unit.X).toBeCloseTo(0.6, 1e-4)
			t.expect(Slide.StartVelocity(Vector3.xAxis, 2).Magnitude).toBeCloseTo(2 * RUN * SlideConfig.PeakScale, 1e-4)
			t.expect(Slide.StartVelocity(Vector3.yAxis)).toEqual(Vector3.zero)
		end)

		t.it("ends on squid input, a jump, the air (off a ledge), enemy ink, a roll, locks, server states, fly, pulling back, or time", function()
			t.expect(Slide.WhyEnd(stepFacts())).toBeNil()
			local cases: { any } = { -- { reason, set the ending fact }
				{ "Passive", function(f) f.Passive = true end }, -- death makes the driver passive
				{ "ServerState", function(f) f.ServerOwned = true end },
				{ "Locked", function(f) f.Locked = true end },
				{ "Flying", function(f) f.Flying = true end },
				{ "Squid", function(f) f.WantSquid = true end },
				{ "Jump", function(f) f.Jumped = true end },
				{ "Air", function(f) f.Grounded = false end },
				{ "Roll", function(f) f.Rolling = true end },
				{ "Reverse", function(f) f.Reversed = true end },
				{ "Done", function(f) f.Elapsed = SlideConfig.Duration end },
			}
			for _, case in cases do
				local facts = stepFacts()
				case[2](facts)
				t.expect(Slide.WhyEnd(facts)).toBe(case[1])
			end
			local enemy = stepFacts()
			enemy.State = Id.KidEnemyInk
			t.expect(Slide.WhyEnd(enemy)).toBe(if SlideConfig.AllowOnEnemyInk then nil else "EnemyInk")
			-- pulling back against the slide (not a sideways steer, not a released stick)
			t.expect(Slide.IsReversed(Vector3.xAxis, Vector3.new(-1, 0, 0.2))).toBe(true)
			t.expect(Slide.IsReversed(Vector3.xAxis, Vector3.new(0.1, 0, 1))).toBe(false)
			t.expect(Slide.IsReversed(Vector3.xAxis, Vector3.new(-0.1, 0, 0))).toBe(false)
		end)

		t.it("dips the camera CameraDip studs while it runs and lifts it back after", function()
			local dip = 0
			for _ = 1, 10 do
				dip = Slide.StepDip(dip, true, 1 / 60)
			end
			t.expect(dip).toBeCloseTo(SlideConfig.CameraDip, 1e-9) -- in within DipIn (0.08 s)
			dip = Slide.StepDip(dip, true, 1)
			t.expect(dip).toBe(SlideConfig.CameraDip) -- never deeper
			local frames = 0
			while dip > 0 and frames < 100 do
				dip = Slide.StepDip(dip, false, 1 / 60)
				frames += 1
			end
			t.expect(math.abs(frames - SlideConfig.DipOut * 60) <= 1).toBe(true) -- out within DipOut (one frame of float slack)
			t.expect(Slide.StepDip(0 / 0, false, 1 / 60)).toBe(0)
			t.expect(Slide.StepDip(0.5, true, 0 / 0)).toBe(0.5)
		end)

		t.it("follows the Enabled attribute on the SlideConfig module (rollback)", function()
			local module = ReplicatedStorage.Shared.Config.SlideConfig
			local before = module:GetAttribute("Enabled")
			module:SetAttribute("Enabled", false)
			local off = Slide.IsEnabled()
			local refused = Slide.WhyNotStart(startFacts())
			local ungranted = Slide.WhyNotGrant(Id.KidGround, nil, 10)
			module:SetAttribute("Enabled", true)
			local on = Slide.IsEnabled()
			module:SetAttribute("Enabled", nil)
			local default = Slide.IsEnabled()
			module:SetAttribute("Enabled", before)
			t.expect(off).toBe(false)
			t.expect(refused).toBe("Disabled")
			t.expect(ungranted).toBe("Disabled")
			t.expect(on).toBe(true)
			t.expect(default).toBe(SlideConfig.Enabled)
		end)
	end)

	t.describe("the burst in MovementCore", function()
		t.it("starts at x1.6 the run speed, ends at the run speed, stays grounded and gains distance (30/60/144 fps)", function()
			for _, rate in { 30, 60, 144 } do
				local speeds, extra, grounded, settled = simulateSlide(rate)
				t.expect(#speeds > 0).toBe(true)
				t.expect(speeds[1]).toBeCloseTo(RUN * SlideConfig.PeakScale, 1.5)
				t.expect(speeds[#speeds]).toBeCloseTo(RUN * Slide.SpeedScale(SlideConfig.Duration - 1 / rate), 1.5)
				for index = 2, #speeds do
					t.expect(speeds[index] <= speeds[index - 1] + 0.05).toBe(true) -- decays, never surges
				end
				t.expect(grounded).toBe(true)
				t.expect(settled).toBeCloseTo(RUN, 0.5)
				t.expect(extra > 2 and extra < 5).toBe(true) -- ~3.2 studs further than running
			end
		end)
	end)

	t.describe("server", function()
		t.it("grants kids (KidAir: the state trails a landing) once per server cooldown", function()
			t.expect(Slide.WhyNotGrant(Id.KidGround, nil, 10, true)).toBeNil()
			t.expect(Slide.WhyNotGrant(Id.KidAir, nil, 10, true)).toBeNil()
			for _, state in { Id.SquidSwimming, Id.SquidDry, Id.Dead, Id.SuperJumpTravel, Id.DodgeRoll } do
				t.expect(Slide.WhyNotGrant(state, nil, 10, true)).toBe("State")
			end
			t.expect(Slide.WhyNotGrant(Id.KidEnemyInk, nil, 10, true)).toBe(if SlideConfig.AllowOnEnemyInk then nil else "State")
			t.expect(Slide.WhyNotGrant(Id.KidGround, 10 - SlideConfig.Server.Cooldown + 0.05, 10, true)).toBe("Cooldown")
			t.expect(Slide.WhyNotGrant(Id.KidGround, 10 - SlideConfig.Server.Cooldown, 10, true)).toBeNil()
			t.expect(Slide.WhyNotGrant(Id.KidGround, 20, 10, true)).toBeNil() -- a clock that went back never locks it
			t.expect(Slide.WhyNotGrant(Id.KidGround, nil, 10, false)).toBe("Disabled")
		end)

		t.it("RequestSlide takes an empty table only", function()
			t.expect((Slide.validateRequest({}))).toBe(true)
			t.expect((Slide.validateRequest({ ClientVersion = "1" }))).toBe(true)
			t.expect((Slide.validateRequest({ QaUnexpected = true }))).toBe(false)
			t.expect((Slide.validateRequest({ "array part" }))).toBe(false)
			t.expect((Slide.validateRequest(nil))).toBe(false)
			t.expect((Slide.validateRequest({ ClientVersion = string.rep("x", 33) }))).toBe(false)
		end)

		t.it("is a rate-limited client request owned by the movement service, with no result words", function()
			local definition = Remotes.RequestSlide
			t.expect(definition).never.toBeNil()
			t.expect(definition.Direction).toBe("ClientToServer")
			t.expect(definition.Owner).toBe("MovementValidationService")
			t.expect(definition.Payload).toBe("ClientReady")
			t.expect(definition.RateLimit).never.toBeNil()
			t.expect((definition.RateLimit :: any).PerSecond <= 2).toBe(true)
		end)
	end)

	t.describe("validator", function()
		t.it("a slide's real path (60 fps, sampled at 30 Hz) is never reported with its grant", function()
			local _, _, _, _, path = simulateSlide(60)
			local validator, reports = setup()
			validator:Reset(ID, path[1].Position, 0, nil)
			local slideAt = 1 -- the path's first second is the run-up
			local granted = false
			local nextSample = TICK
			for _, point in path do
				if point.Time >= nextSample - 1e-9 then
					nextSample += TICK
					if not granted and point.Time >= slideAt + 0.05 then
						-- the request lands a little after the slide started (its first samples are already in)
						granted = true
						validator:GrantSlide(ID, Slide.GrantSpeed(), Slide.GrantSeconds(), point.Time)
					end
					validator:Observe(ID, point.Time, point.Position, groundSample(point.Time), Id.KidGround)
				end
			end
			t.expect(granted).toBe(true)
			t.expect(#reports).toBe(0)
			t.expect(validator:IsTrusted(ID, path[#path].Time)).toBe(true)
		end)

		t.it("a burst held at x1.6 for 0.6 s (a lag bunch) is reported without the grant, not with it", function()
			local burst = function(t: number): number
				return if t > 1 and t <= 1.6 then RUN * SlideConfig.PeakScale else RUN
			end
			local plain, plainReports = setup()
			plain:Reset(ID, Vector3.zero, 0, nil)
			run(plain, 0, 0, 2.5, burst)
			t.expect(count(plainReports, "Movement.Speed")).toBeGreaterThan(0)
			local granted, grantedReports = setup()
			granted:Reset(ID, Vector3.zero, 0, nil)
			local grantedAt: number? = nil
			run(granted, 0, 0, 2.5, burst, function(time: number)
				-- the request lands a tick after the burst's first sample
				if grantedAt == nil and time > 1 + TICK * 1.5 then
					grantedAt = time
					granted:GrantSlide(ID, Slide.GrantSpeed(), Slide.GrantSeconds(), time)
				end
			end)
			t.expect(grantedAt).never.toBeNil()
			t.expect(#grantedReports).toBe(0)
		end)

		t.it("grants chained every server cooldown never lift the sustained cap (a steady x1.6 is pulled back)", function()
			local validator, reports = setup()
			validator:Reset(ID, Vector3.zero, 0, nil)
			local lastGrant: number? = nil
			local pulled = false
			local time, x = 0, 0
			local cheat = RUN * SlideConfig.PeakScale
			while time < 8 do
				time += TICK
				if Slide.WhyNotGrant(Id.KidGround, lastGrant, time, true) == nil then
					lastGrant = time
					validator:GrantSlide(ID, Slide.GrantSpeed(), Slide.GrantSeconds(), time)
				end
				x += cheat * TICK
				local _, correction = validator:Observe(ID, time, Vector3.new(x, 0, 0), groundSample(time), Id.KidGround)
				if correction ~= nil then
					pulled = true
					x = correction.X
				end
			end
			t.expect(pulled).toBe(true)
			t.expect(count(reports, "Movement.Speed")).toBeGreaterThan(0)
		end)

		t.it("lifts AllowedSpeed only while it lasts; Reset ends it; invalid grants are ignored", function()
			local validator = setup()
			validator:Reset(ID, Vector3.zero, 0, nil)
			validator:Observe(ID, 0.1, Vector3.zero, groundSample(0.1), Id.KidGround)
			local base = validator:AllowedSpeed(ID, 0.2)
			t.expect(base).toBe(RUN)
			validator:GrantSlide(ID, Slide.GrantSpeed(), Slide.GrantSeconds(), 1)
			t.expect(validator:IsSliding(ID, 1.1)).toBe(true)
			t.expect(validator:AllowedSpeed(ID, 1.1)).toBeCloseTo(Slide.GrantSpeed(), 1e-9)
			t.expect(validator:IsSliding(ID, 1 + Slide.GrantSeconds())).toBe(false)
			t.expect(validator:AllowedSpeed(ID, 1 + Slide.GrantSeconds())).toBe(base)
			validator:GrantSlide(ID, Slide.GrantSpeed(), Slide.GrantSeconds(), 3)
			validator:Reset(ID, Vector3.zero, 3.1, nil)
			t.expect(validator:IsSliding(ID, 3.2)).toBe(false)
			validator:GrantSlide(ID, 0 / 0, 1, 4)
			validator:GrantSlide(ID, 40, -1, 4)
			validator:GrantSlide(ID, math.huge, 1, 4)
			t.expect(validator:IsSliding(ID, 4.1)).toBe(false)
			t.expect(validator:IsSliding(999, 4.1)).toBe(false)
		end)
	end)

	t.describe("client wiring", function()
		t.it("MovementController exposes the slide API the HUD and input use; FX and the puppet listen", function()
			local controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
			local readable, source = pcall(function(): string
				return (controllers.MovementController :: ModuleScript).Source
			end)
			if not readable then
				return -- Source is plugin-only (a spec run inside a playtest): the Edit-mode run checks it
			end
			for _, needle in {
				"function MovementController:TrySlide(): boolean",
				"function MovementController:GetSlideCooldown(): (number, number)",
				"function MovementController:IsSliding(): boolean",
				"self.SlideChanged = Signal.new()",
				"InputApi.SlidePressed",
				'"RequestSlide"',
			} do
				t.expect(string.find(source, needle, 1, true) ~= nil).toBe(true)
			end
			local fx = (controllers.FXController :: ModuleScript).Source
			t.expect(string.find(fx, "connect(movement.SlideChanged, function(sliding: boolean)", 1, true) ~= nil).toBe(true)
			local animator = (ReplicatedStorage.Shared.Characters.PuppetAnimator :: ModuleScript).Source
			t.expect(string.find(animator, 'action == "Slide"', 1, true) ~= nil).toBe(true)
		end)
	end)
end
