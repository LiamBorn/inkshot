--!strict
--[[
	MovementValidationService core specs (MovementValidator): speed envelopes with tolerance and
	momentum grace, teleports (with replication stalls), rise, hovering, exemptions, and the
	plausibility rules for client state requests. Synthetic 30 Hz samples, no Instances.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local MovementValidator = require(ServerScriptService.Server.Services.MovementValidationService.MovementValidator)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local V = ValidationConfig.Movement
local SECURITY = SecurityConfig.Validation.Movement
local TICK = 1 / 30
local ID = 7

type Report = { Id: number, Category: string, Severity: MovementValidator.Severity, Detail: string }

local function groundSample(time: number): MovementValidator.Sample
	return { Grounded = true, OwnerId = 0, Relation = "Neutral", Normal = Vector3.yAxis, Part = nil, Height = 0, Time = time }
end

local function airSample(time: number, height: number): MovementValidator.Sample
	return { Grounded = false, OwnerId = 0, Relation = "Neutral", Normal = nil, Part = nil, Height = height, Time = time }
end

-- Grounded on the combatant's own ink (what a swimming squid stands in).
local function friendlySample(time: number): MovementValidator.Sample
	local sample = groundSample(time)
	sample.Relation = "Friendly"
	return sample
end

local function setup(): (MovementValidator.Validator, { Report })
	local reports: { Report } = {}
	local validator = MovementValidator.new(function(id: number, category: string, severity: MovementValidator.Severity, detail: string)
		table.insert(reports, { Id = id, Category = category, Severity = severity, Detail = detail })
	end)
	return validator, reports
end

-- Moves along +X at `speed` for `seconds` in state `state`, starting at `start` and `time`.
local function run(
	validator: MovementValidator.Validator,
	state: number,
	speed: number,
	seconds: number,
	start: Vector3,
	time: number,
	sampleFn: ((number) -> MovementValidator.Sample)?
): (Vector3, number)
	local position = start
	local steps = math.floor(seconds / TICK + 0.5)
	for _ = 1, steps do
		time += TICK
		position += Vector3.new(speed * TICK, 0, 0)
		local sample = if sampleFn then sampleFn(time) else groundSample(time)
		validator:Observe(ID, time, position, sample, state)
	end
	return position, time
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

return function(t: TestKit.Context)
	t.describe("speed envelopes", function()
		t.it("accepts running at full speed and flags a 2.5x speed hack", function()
			local validator, reports = setup()
			local position, time = run(validator, Id.KidGround, 24, 2, Vector3.zero, 0)
			t.expect(#reports).toBe(0)
			run(validator, Id.KidGround, 60, 1, position, time)
			t.expect(count(reports, "Movement.Speed")).toBeGreaterThan(0)
			t.expect(count(reports, "Movement.Teleport")).toBe(0)
		end)

		t.it("allows momentum from a faster state for a while (swim-exit glide)", function()
			local validator, reports = setup()
			-- Chat 06: a swimming sample has friendly ink under it (else the ink-state rule demotes it).
			local position, time = run(validator, Id.SquidSwimming, 47.2, 1, Vector3.zero, 0, friendlySample)
			-- (2026-11-05) a little over the kid window (run top speed x SpeedTolerance + SpeedSlack: 37.2 at 24, 40.32 at
			-- 26.4), still under the swim speed: it was a flat 40
			local tooFast = PlayerConfig.Movement.Run.TopSpeed * V.SpeedTolerance + V.SpeedSlack + 3
			position, time = run(validator, Id.KidGround, tooFast, 0.3, position, time)
			t.expect(#reports).toBe(0)
			-- Long after the swim, that speed on foot is too fast.
			run(validator, Id.KidGround, tooFast, 2.5, position, time)
			t.expect(count(reports, "Movement.Speed")).toBeGreaterThan(0)
		end)

		t.it("carries the ground envelope through the air (dolphin jumps keep swim speed)", function()
			local validator, reports = setup()
			local position, time = run(validator, Id.SquidSwimming, 47.2, 1, Vector3.zero, 0, friendlySample)
			run(validator, Id.SquidAir, 47.2, SECURITY.AirCarrySeconds - 0.2, position, time, function(now: number)
				return airSample(now, 2)
			end)
			t.expect(count(reports, "Movement.Speed")).toBe(0)
		end)

		t.it("C: the carried envelope expires (a client that never claims the ground keeps no swim speed)", function()
			local validator, reports = setup()
			local position, time = run(validator, Id.SquidSwimming, 47.2, 1, Vector3.zero, 0, friendlySample)
			run(validator, Id.KidAir, 47.2, SECURITY.AirCarrySeconds + 1.5, position, time, function(now: number)
				return airSample(now, 2)
			end)
			t.expect(count(reports, "Movement.Speed")).toBeGreaterThan(0)
		end)

		t.it("C: an air state the server keeps seeing on the ground is demoted after StateTimeout", function()
			local validator, reports = setup()
			local time = 0
			local demoted: number? = nil
			for _ = 1, 45 do
				time += TICK
				local demote = (validator:Observe(ID, time, Vector3.zero, groundSample(time), Id.KidAir))
				if demote ~= nil and demoted == nil then
					demoted = demote
					t.expect(time).toBeGreaterThan(ValidationConfig.Squid.StateTimeout)
				end
			end
			t.expect(demoted).toBe(Id.KidGround)
			t.expect(count(reports, "Movement.State")).toBeGreaterThan(0)
			-- A real jump (grounded only for a moment at the take-off) is never demoted.
			local validator2, reports2 = setup()
			time = 0
			for step = 1, 60 do
				time += TICK
				local grounded = step % 20 == 0
				local sample = if grounded then groundSample(time) else airSample(time, 4)
				t.expect((validator2:Observe(ID, time, Vector3.new(0, 4, 0), sample, Id.KidAir))).toBeNil()
			end
			t.expect(#reports2).toBe(0)
		end)

		t.it("caps enemy ink tightly and never checks scripted or dead states", function()
			local validator, reports = setup()
			local position, time = run(validator, Id.KidEnemyInk, 7.6, 2.5, Vector3.zero, 0)
			t.expect(#reports).toBe(0)
			position, time = run(validator, Id.KidEnemyInk, 24, 1, position, time)
			t.expect(count(reports, "Movement.Speed")).toBeGreaterThan(0)
			local before = #reports
			position, time = run(validator, Id.SuperJumpTravel, 200, 1, position, time)
			run(validator, Id.Dead, 500, 1, position, time)
			t.expect(#reports).toBe(before)
		end)

		t.it("flags fast rises (flying up)", function()
			local validator, reports = setup()
			local time, position = 0, Vector3.zero
			for _ = 1, 30 do
				time += TICK
				position += Vector3.new(0, 80 * TICK, 0)
				validator:Observe(ID, time, position, airSample(time, position.Y), Id.KidAir)
			end
			t.expect(count(reports, "Movement.Speed")).toBeGreaterThan(0)
		end)
	end)

	t.describe("teleports", function()
		t.it("flags a 100-stud jump in one tick as High and pulls it back (M1)", function()
			local validator, reports = setup()
			local position, time = run(validator, Id.KidGround, 10, 1, Vector3.zero, 0)
			t.expect(validator:IsTrusted(ID, time)).toBe(true)
			time += TICK
			local _, pullBack = validator:Observe(ID, time, position + Vector3.new(100, 0, 0), groundSample(time), Id.KidGround)
			t.expect(count(reports, "Movement.Teleport")).toBe(1)
			t.expect(reports[1].Severity).toBe("High")
			-- Pulled back to the last validated position, which stays the validated one; not trusted.
			t.expect(pullBack).toBe(position)
			t.expect(validator:GetValidatedPosition(ID)).toBe(position)
			t.expect(validator:IsTrusted(ID, time)).toBe(false)
			-- Positions still on the far side while the pull-back travels: pulled back again, silently.
			for _ = 1, 6 do
				time += TICK
				local _, again = validator:Observe(ID, time, position + Vector3.new(100, 0, 0), groundSample(time), Id.KidGround)
				t.expect(again).toBe(position)
			end
			-- The client has the pull-back and walks on from there: no more reports, trusted after the window.
			local after = run(validator, Id.KidGround, 10, SECURITY.DistrustSeconds + 0.1, position, time)
			t.expect(#reports).toBe(1)
			t.expect(validator:IsTrusted(ID, time + SECURITY.DistrustSeconds + 0.1)).toBe(true)
			t.expect(validator:GetValidatedPosition(ID)).toBe(after)
		end)

		t.it("M1: a client that stays on the far side is reported again when the pull-back hold ends", function()
			local validator, reports = setup()
			local position, time = run(validator, Id.KidGround, 10, 1, Vector3.zero, 0)
			local far = position + Vector3.new(0, 0, 150)
			local steps = math.ceil((SECURITY.CorrectionHold + 0.1) / TICK)
			for _ = 1, steps do
				time += TICK
				local _, pullBack = validator:Observe(ID, time, far, groundSample(time), Id.KidGround)
				t.expect(pullBack).toBe(position)
			end
			t.expect(count(reports, "Movement.Teleport")).toBe(2)
			t.expect(validator:IsTrusted(ID, time)).toBe(false)
			t.expect(validator:GetValidatedPosition(ID)).toBe(position)
		end)

		t.it("E: horizontal and vertical budgets are separate (no terminal velocity on the flat)", function()
			local validator, reports = setup()
			local position, time = run(validator, Id.KidGround, 10, 1, Vector3.zero, 0)
			-- Standing still for 1 s, then a 150-stud hop: the old combined budget (207) let it through.
			for _ = 1, 30 do
				time += TICK
				validator:Observe(ID, time, position, groundSample(time), Id.KidGround)
			end
			time += TICK
			validator:Observe(ID, time, position + Vector3.new(150, 0, 0), groundSample(time), Id.KidGround)
			t.expect(count(reports, "Movement.Teleport")).toBe(1)
			-- A 1 s replication stall while swimming, then the 47 studs covered meanwhile at once: fine.
			local swimmer, swimReports = setup()
			local at, now = run(swimmer, Id.SquidSwimming, 47.2, 1, Vector3.zero, 0, friendlySample)
			for _ = 1, 29 do
				now += TICK
				swimmer:Observe(ID, now, at, friendlySample(now), Id.SquidSwimming)
			end
			now += TICK
			swimmer:Observe(ID, now, at + Vector3.new(47.2, 0, 0), friendlySample(now), Id.SquidSwimming)
			t.expect(count(swimReports, "Movement.Teleport")).toBe(0)
			-- Falling 150 studs after a 1 s stall is within terminal velocity; rising 150 is not.
			local faller, fallReports = setup()
			local top, clock = run(faller, Id.KidAir, 0, 0.5, Vector3.new(0, 200, 0), 0, function(now2: number)
				return airSample(now2, 200)
			end)
			for _ = 1, 30 do
				clock += TICK
				faller:Observe(ID, clock, top, airSample(clock, 200), Id.KidAir)
			end
			clock += TICK
			faller:Observe(ID, clock, top - Vector3.new(0, 150, 0), airSample(clock, 50), Id.KidAir)
			t.expect(count(fallReports, "Movement.Teleport")).toBe(0)
			local riser, riseReports = setup()
			local low, tick = run(riser, Id.KidGround, 0, 1, Vector3.zero, 0)
			tick += TICK
			riser:Observe(ID, tick, low + Vector3.new(0, 150, 0), airSample(tick, 150), Id.KidAir)
			t.expect(count(riseReports, "Movement.Teleport")).toBe(1)
		end)

		t.it("tolerates a replication stall followed by a catch-up", function()
			local validator, reports = setup()
			local position, time = run(validator, Id.KidGround, 24, 1, Vector3.zero, 0)
			-- No movement seen for 0.5 s, then the 12 studs covered meanwhile arrive at once.
			for _ = 1, 15 do
				time += TICK
				validator:Observe(ID, time, position, groundSample(time), Id.KidGround)
			end
			time += TICK
			validator:Observe(ID, time, position + Vector3.new(12, 0, 0), groundSample(time), Id.KidGround)
			t.expect(count(reports, "Movement.Teleport")).toBe(0)
		end)

		t.it("ignores everything during a grace window (spawns, server teleports)", function()
			local validator, reports = setup()
			validator:Reset(ID, Vector3.zero, 0, 1)
			validator:Observe(ID, 0.1, Vector3.new(500, 0, 0), groundSample(0.1), Id.KidAir)
			validator:Observe(ID, 0.2, Vector3.new(900, 50, 0), groundSample(0.2), Id.KidAir)
			t.expect(#reports).toBe(0)
			validator:GrantGrace(ID, 0.5, 1.5)
			validator:Observe(ID, 1.6, Vector3.new(-900, 0, 0), groundSample(1.6), Id.KidGround)
			t.expect(#reports).toBe(0)
			-- D / M1: not reported, but a displacement no locomotion explains is not trusted.
			t.expect(validator:IsTrusted(ID, 1.7)).toBe(false)
			t.expect(validator:IsTrusted(ID, 1.6 + SECURITY.DistrustSeconds + 0.01)).toBe(true)
		end)

		t.it("D: the spawn grace 'until grounded' ends after SpawnGraceCap", function()
			local validator, reports = setup()
			validator:Reset(ID, Vector3.new(0, 30, 0), 0, V.SpawnGrace, true)
			local time = 0
			local position = Vector3.new(0, 30, 0)
			-- Hanging in the air, never grounded, drifting (a hover): grace until the cap, then checks.
			while time < SECURITY.SpawnGraceCap + V.SpawnGraceTail + V.HoverTime + 0.5 do
				time += TICK
				position += Vector3.new(0.05, 0, 0)
				validator:Observe(ID, time, position, airSample(time, 30), Id.KidAir)
			end
			t.expect(count(reports, "Movement.Flight")).toBeGreaterThan(0)
			t.expect(SECURITY.SpawnGraceCap).toBeLessThan(V.SpawnGraceMax)
		end)

		-- Chat 28 (QA): a first spawn while the client still boots hung "airborne ... no fall" (false report)
		t.it("holds the spawn grace while the client boots, then applies the normal rules from ClientReady", function()
			local validator, reports = setup()
			validator:Reset(ID, Vector3.new(0, 17, 0), 0, V.SpawnGrace, true)
			validator:HoldForClient(ID, SECURITY.ClientBootGraceCap, 0)
			local time = 0
			local position = Vector3.new(0, 17, 0)
			-- the replicated character hangs at the spawn height while the client boots (8 s)
			while time < 8 do
				time += TICK
				position += Vector3.new(0.02, 0, 0)
				validator:Observe(ID, time, position, airSample(time, 17), Id.KidAir)
			end
			t.expect(#reports).toBe(0)
			-- ready: it drops and lands; nothing to report
			validator:ReleaseClientHold(ID, time)
			for _ = 1, 30 do
				time += TICK
				position -= Vector3.new(0, 17 / 30, 0)
				validator:Observe(ID, time, position, airSample(time, math.max(0, position.Y)), Id.KidAir)
			end
			for _ = 1, 30 do
				time += TICK
				validator:Observe(ID, time, position, groundSample(time), Id.KidGround)
			end
			t.expect(#reports).toBe(0)
		end)

		t.it("still judges a hang that outlasts the boot hold or continues after ClientReady", function()
			local validator, reports = setup()
			validator:Reset(ID, Vector3.new(0, 30, 0), 0, V.SpawnGrace, true)
			validator:HoldForClient(ID, 2, 0) -- a short cap: the checks resume after it
			local time = 0
			local position = Vector3.new(0, 30, 0)
			while time < 2 + SECURITY.SpawnGraceCap + V.SpawnGraceTail + V.HoverTime + 0.5 do
				time += TICK
				position += Vector3.new(0.05, 0, 0)
				validator:Observe(ID, time, position, airSample(time, 30), Id.KidAir)
			end
			t.expect(count(reports, "Movement.Flight")).toBeGreaterThan(0)
			-- released early: the normal cap counts from ClientReady
			local second, secondReports = setup()
			second:Reset(ID, Vector3.new(0, 30, 0), 0, V.SpawnGrace, true)
			second:HoldForClient(ID, SECURITY.ClientBootGraceCap, 0)
			second:ReleaseClientHold(ID, 1)
			local t2 = 0
			local p2 = Vector3.new(0, 30, 0)
			while t2 < 1 + SECURITY.SpawnGraceCap + V.SpawnGraceTail + V.HoverTime + 0.5 do
				t2 += TICK
				p2 += Vector3.new(0.05, 0, 0)
				second:Observe(ID, t2, p2, airSample(t2, 30), Id.KidAir)
			end
			t.expect(count(secondReports, "Movement.Flight")).toBeGreaterThan(0)
		end)
	end)

	t.describe("flight", function()
		t.it("flags hovering high above the ground without falling (and distrusts it)", function()
			local validator, reports = setup()
			local time = 0
			for step = 1, 75 do
				time += TICK
				-- A hover drifts; a root that does not move at all is a frozen client (M2, below).
				validator:Observe(ID, time, Vector3.new(step * 0.05, 20, 0), airSample(time, 20), Id.KidAir)
			end
			t.expect(count(reports, "Movement.Flight")).toBeGreaterThan(0)
			t.expect(validator:IsTrusted(ID, time)).toBe(false)
		end)

		t.it("M2: a client frozen in mid-air (not moving at all) is not reported", function()
			local validator, reports = setup()
			local time = 0
			for _ = 1, 30 * 20 do
				time += TICK
				validator:Observe(ID, time, Vector3.new(0, 20, 0), airSample(time, 20), Id.KidAir)
			end
			t.expect(#reports).toBe(0)
			-- It resumes and falls: still nothing.
			local y, vy = 20, 0
			for _ = 1, 30 do
				time += TICK
				vy -= 120 * TICK
				y += vy * TICK
				validator:Observe(ID, time, Vector3.new(0, y, 0), airSample(time, math.max(y, 0)), Id.KidAir)
			end
			t.expect(#reports).toBe(0)
		end)

		t.it("does not flag a long legitimate fall or wall swimming", function()
			local validator, reports = setup()
			local time, y, vy = 0, 200, 0
			for _ = 1, 90 do
				time += TICK
				vy = math.max(vy - 120 * TICK, -160)
				y += vy * TICK
				validator:Observe(ID, time, Vector3.new(0, y, 0), airSample(time, y), Id.KidAir)
			end
			t.expect(y).toBeLessThan(0)
			for _ = 1, 90 do
				time += TICK
				-- Chat 06: a wall swimmer has an own-inked wall beside it (else it is demoted).
				local wall = airSample(time, 20)
				wall.WallFriendly = true
				validator:Observe(ID, time, Vector3.new(0, y, 0), wall, Id.SquidWallSwimming)
			end
			t.expect(#reports).toBe(0)
		end)
	end)

	t.describe("state request plausibility", function()
		t.it("accepts grounded requests near the ground and rejects them high in the air", function()
			local validator = setup()
			t.expect((validator:ValidateStateRequest(ID, Id.KidGround, groundSample(0), 0))).toBe(true)
			t.expect((validator:ValidateStateRequest(ID, Id.KidGround, airSample(0, V.GroundedStateLeniency - 1), 0))).toBe(true)
			local ok, reason = validator:ValidateStateRequest(ID, Id.KidGround, airSample(0, 30), 0)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotGrounded")
			-- Grounded on the server a moment ago (latency) is enough.
			validator:Observe(ID, 10, Vector3.zero, groundSample(10), Id.KidGround)
			t.expect((validator:ValidateStateRequest(ID, Id.KidGround, airSample(10.2, 30), 10.2))).toBe(true)
			t.expect((validator:ValidateStateRequest(ID, Id.KidAir, airSample(20, 500), 20))).toBe(true)
		end)

		t.it("accepts grounded requests during a spawn grace window (replication lags the landing)", function()
			local validator = setup()
			validator:Reset(ID, Vector3.new(0, 100, 0), 0, V.SpawnGrace)
			t.expect((validator:ValidateStateRequest(ID, Id.KidGround, airSample(0.5, 40), 0.5))).toBe(true)
			local ok, reason = validator:ValidateStateRequest(ID, Id.KidGround, airSample(V.SpawnGrace + 1, 40), V.SpawnGrace + 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotGrounded")
		end)

		t.it("requires friendly ink to submerge and rejects unverifiable or server-owned states", function()
			local validator = setup()
			local neutral = groundSample(0)
			local ok, reason = validator:ValidateStateRequest(ID, Id.SquidSwimming, neutral, 0)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoFriendlyInk")
			local friendly = groundSample(0)
			friendly.Relation = "Friendly"
			t.expect((validator:ValidateStateRequest(ID, Id.SquidSwimming, friendly, 0))).toBe(true)
			-- Friendly ground is not a friendly wall (Chat 06: wall swimming needs an own-inked wall).
			local _, wall = validator:ValidateStateRequest(ID, Id.SquidWallSwimming, friendly, 0)
			t.expect(wall).toBe("NoFriendlyWall")
			local _, owned = validator:ValidateStateRequest(ID, Id.Dead, neutral, 0)
			t.expect(owned).toBe("NotRequestable")
			-- Enemy ink only hurts the requester: accepted when grounded.
			t.expect((validator:ValidateStateRequest(ID, Id.KidEnemyInk, neutral, 0))).toBe(true)
		end)

		t.it("B: a request accepted through the recent-support window does not refresh it", function()
			local validator = setup()
			validator:Observe(ID, 10, Vector3.zero, friendlySample(10), Id.SquidSwimming) -- ink seen at t = 10
			t.expect((validator:ValidateStateRequest(ID, Id.SquidSwimming, groundSample(10.2), 10.2))).toBe(true)
			t.expect((validator:ValidateStateRequest(ID, Id.SquidSwimming, groundSample(10.35), 10.35))).toBe(true)
			local ok, reason = validator:ValidateStateRequest(ID, Id.SquidSwimming, groundSample(10.5), 10.5)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoFriendlyInk")
			local wall = airSample(20, 5)
			wall.WallFriendly = true
			t.expect((validator:ValidateStateRequest(ID, Id.SquidWallSwimming, wall, 20))).toBe(true)
			t.expect((validator:ValidateStateRequest(ID, Id.SquidWallSwimming, airSample(20.3, 5), 20.3))).toBe(true)
			local okWall, wallReason = validator:ValidateStateRequest(ID, Id.SquidWallSwimming, airSample(20.5, 5), 20.5)
			t.expect(okWall).toBe(false)
			t.expect(wallReason).toBe("NoFriendlyWall")
		end)

		t.it("M3: no kid headroom under a grate; the look-ahead lets a squid that is leaving it stand up", function()
			local validator = setup()
			-- A grate 4 studs up over x < 10: the headroom ray from the squid ball reaches it.
			local env = {
				Raycast = function(origin: Vector3, direction: Vector3): (Vector3?, Vector3?, Instance?)
					if direction.Y > 0 and origin.X < 10 and origin.Y <= 4 and origin.Y + direction.Y >= 4 then
						return Vector3.new(origin.X, 4, origin.Z), Vector3.new(0, -1, 0), nil
					end
					return nil, nil, nil
				end,
			}
			t.expect(validator:KidHeadroomNear(ID, Vector3.zero, env :: any)).toBe(false)
			t.expect(validator:KidHeadroomNear(ID, Vector3.new(20, 0, 0), env :: any)).toBe(true)
			-- Swimming out from under it: the replicated position is still under the edge, the look-ahead is not.
			local time, position = 0, Vector3.new(-5, 0, 0)
			for _ = 1, 8 do
				time += TICK
				position += Vector3.new(47.2 * TICK, 0, 0)
				validator:Observe(ID, time, position, friendlySample(time), Id.SquidSwimming)
			end
			t.expect(position.X).toBeLessThan(10)
			t.expect(validator:KidHeadroomNear(ID, position, env :: any)).toBe(true)
		end)
	end)

	t.it("derives envelope caps from the movement config", function()
		t.expect(MovementValidator.CapFor(Id.KidGround)).toBe(PlayerConfig.Movement.Run.TopSpeed)
		t.expect(MovementValidator.CapFor(Id.SquidSwimming)).toBe(PlayerConfig.Movement.Swim.TopSpeed)
		t.expect(MovementValidator.CapFor(Id.KidEnemyInk)).toBe(PlayerConfig.EnemyInk.SpeedCap)
		t.expect(MovementValidator.CapFor(Id.SuperJumpTravel)).toBeNil()
		t.expect(MovementValidator.CapFor(Id.Dead)).toBeNil()
	end)
end
