--!strict
--[[
	Server validation of squid / ink states (MovementValidator, Chat 06): the plausibility rules for
	SquidSwimming (friendly ink now, at the look-ahead or seen recently), SquidWallSwimming (own-inked,
	swimmable wall), the enemy-ink rule for KidGround / SquidDry, demotions of unsupported confirmed
	states after StateTimeout (and never inside grace), the look-ahead searches, and the grounded
	latency fix (a fall that touches down within GroundContactTime).

	"No false rejections": a deterministic client/server simulation runs MovementCore (the real client
	step) through jump loops, running jumps, 16-stud falls off a tower (kid onto dry floor, squid into
	its own ink) and swim-jump loops, while a 30 Hz server observes positions lagged by the replication
	delay and validates every predicted state request with the same rules as the live service
	(requests arrive after half the delay; the cached server sample may be one tick old). Every
	request must be accepted at 0.05, 0.15 and 0.3 s of delay, and nothing may be demoted.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local GroundProbe = require(ReplicatedStorage.Shared.Movement.GroundProbe)
local MovementCore = require(ReplicatedStorage.Shared.Movement.MovementCore)
local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)
local MovementValidator = require(ServerScriptService.Server.Services.MovementValidationService.MovementValidator)
local FakeWorld = require(script.Parent.Parent.Movement.FakeWorld)
local InkWorld = require(script.Parent.InkWorld)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Sample = MovementValidator.Sample
type StepInput = MovementTypes.StepInput

local Id = CharacterState.Id
local BODY = PlayerConfig.Body
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local V = ValidationConfig.Movement
local SQUID_V = ValidationConfig.Squid
local ROOT_HEIGHT = BODY.KidBodyLift + BODY.Radius -- CharacterRig.GetFeetOffset()
local TICK = 1 / 30
local ID = 11

type Report = { Category: string, Detail: string }

local function setup(): (MovementValidator.Validator, { Report })
	local reports: { Report } = {}
	local validator = MovementValidator.new(function(_id: number, category: string, _severity: MovementValidator.Severity, detail: string)
		table.insert(reports, { Category = category, Detail = detail })
	end)
	return validator, reports
end

local function sample(time: number, grounded: boolean, relation: MovementTypes.InkRelation?, height: number?): Sample
	return {
		Grounded = grounded,
		OwnerId = 0,
		Relation = relation or "Neutral",
		Normal = if grounded then Vector3.yAxis else nil,
		Part = nil,
		Height = height or (if grounded then 0 else 20),
		Time = time,
		FriendlyNear = nil,
		WallFriendly = nil,
		HostileAhead = nil,
	}
end

local function count(reports: { Report }, category: string): number
	local total = 0
	for _, report in reports do
		if report.Category == category then
			total += 1
		end
	end
	return total
end

-- Observes `seconds` of samples at 30 Hz in `state`; returns the first demotion and when it came.
local function observeFor(validator: MovementValidator.Validator, state: number, start: number, seconds: number, makeSample: (number) -> Sample): (number?, number?)
	local time = start
	for _ = 1, math.floor(seconds / TICK + 0.5) do
		time += TICK
		local demote = validator:Observe(ID, time, Vector3.new(0, ROOT_HEIGHT, 0), makeSample(time), state)
		if demote ~= nil then
			return demote, time - start
		end
	end
	return nil, nil
end

--------------------------------------------------------------------------------------------------
-- Client/server latency simulation
--------------------------------------------------------------------------------------------------

type SimResult = { Requests: { [string]: number }, Rejections: { string }, Demotions: { string } }

-- Tower x 20..44 (top y 16). East of it an own-ink pool on the floor (x 44..90). West of it an own-ink
-- strip on the floor (x 0..20) and its west face inked (x = 20, swimmable). An enemy patch far west.
local function simWorld(): (InkWorld.InkWorld, MovementTypes.Environment)
	local world = FakeWorld.new():AddFloor(0):AddBox(Vector3.new(20, 0, -12), Vector3.new(44, 16, 12))
	local ink = InkWorld.new(world)
	ink:Paint(Vector3.new(44, -1, -60), Vector3.new(90, 0, 60), "Friendly")
	ink:Paint(Vector3.new(0, -1, -6), Vector3.new(20, 0, 6), "Friendly")
	ink:Paint(Vector3.new(20, 0, -6), Vector3.new(20, 16, 6), "Friendly")
	ink:Paint(Vector3.new(-50, -1, 20), Vector3.new(-35, 0, 40), "Hostile")
	return ink, ink:Environment()
end

type Phase = {
	Start: number,
	Teleport: Vector3?, -- feet position at the phase start (a server-side move: grace + reset)
	Input: (localTime: number, motor: MovementTypes.Motor) -> (Vector3, boolean, boolean), -- move, squid, jump
}

local IDLE = V.SpawnGrace + 0.3 -- after a server move, wait out the grace before testing anything

local PHASES: { Phase } = {}

-- A: kid jumps in place (dry floor).
table.insert(PHASES, {
	Start = 0,
	Teleport = Vector3.new(-20, 0, 0),
	Input = function(localTime: number, _motor: MovementTypes.Motor): (Vector3, boolean, boolean)
		return Vector3.zero, false, localTime > 0.5 and (localTime * 60) % 45 < 1
	end,
})
-- B: kid runs back and forth along Z with running jumps.
table.insert(PHASES, {
	Start = 5,
	Input = function(localTime: number, _motor: MovementTypes.Motor): (Vector3, boolean, boolean)
		local direction = if math.floor(localTime / 1.5) % 2 == 0 then Vector3.zAxis else -Vector3.zAxis
		return direction, false, (localTime * 60) % 36 < 1
	end,
})
-- C/D: off the tower top (16 studs) after the grace: kid runs off the west edge (onto the strip),
-- squid runs off the east edge into its own pool; repeated through server moves.
for cycle = 0, 5 do
	local squid = cycle % 2 == 1
	table.insert(PHASES, {
		Start = 10 + cycle * 3.5,
		Teleport = if squid then Vector3.new(38, 16, 0) else Vector3.new(26, 16, 0),
		Input = function(localTime: number, _motor: MovementTypes.Motor): (Vector3, boolean, boolean)
			if localTime < IDLE then
				return Vector3.zero, squid, false
			end
			return if squid then Vector3.xAxis else -Vector3.xAxis, squid, false
		end,
	})
end
-- E: squid swim-jump loops in the pool, back and forth along Z.
table.insert(PHASES, {
	Start = 31,
	Teleport = Vector3.new(66, 0, 0),
	Input = function(localTime: number, _motor: MovementTypes.Motor): (Vector3, boolean, boolean)
		if localTime < IDLE then
			return Vector3.zero, true, false
		end
		local direction = if math.floor(localTime / 1.2) % 2 == 0 then Vector3.zAxis else -Vector3.zAxis
		return direction, true, (localTime * 60) % 50 < 1
	end,
})
-- F: across a long enemy-ink patch as a kid, then back as a squid (leaving it must be accepted).
table.insert(PHASES, {
	Start = 38,
	Teleport = Vector3.new(-60, 0, 30),
	Input = function(localTime: number, motor: MovementTypes.Motor): (Vector3, boolean, boolean)
		if localTime < IDLE then
			return Vector3.zero, false, false
		elseif localTime < IDLE + 3.5 then
			return if motor.Position.X < -24 then Vector3.xAxis else Vector3.zero, false, false
		end
		return if motor.Position.X > -62 then -Vector3.xAxis else Vector3.zero, true, false
	end,
})
-- G: the tower loop without server moves: fall 16 studs off the west edge onto the strip, dive,
-- swim to the inked west face, climb, pop over the ledge, emerge on top, repeat.
do
	local mode = "Idle"
	local modeSince = 0
	table.insert(PHASES, {
		Start = 47,
		Teleport = Vector3.new(26, 16, 0),
		Input = function(localTime: number, motor: MovementTypes.Motor): (Vector3, boolean, boolean)
			if localTime < IDLE then
				mode, modeSince = "Idle", 0 -- (re)starts every simulation
				return Vector3.zero, false, false
			end
			if mode == "Idle" then
				mode, modeSince = "Off", localTime
			elseif mode == "Off" and motor.Grounded and motor.Position.Y < 1 and localTime - modeSince > 0.2 then
				mode, modeSince = "Swim", localTime
			elseif mode == "Swim" and motor.Grounded and motor.Position.Y > 15.5 then
				mode, modeSince = "Emerge", localTime
			elseif mode == "Emerge" and localTime - modeSince > 0.3 then
				mode, modeSince = "Off", localTime
			end
			if mode == "Off" then
				return -Vector3.xAxis, false, false
			elseif mode == "Swim" then
				return Vector3.xAxis, true, false
			end
			return Vector3.zero, false, false
		end,
	})
end
local SIM_END = 62

local function simulate(delay: number): SimResult
	local ink, env = simWorld()
	local validator, reports = setup()
	local dt = 1 / 60
	local motor = MovementCore.newMotor(Vector3.new(-20, 0, 0))
	local history: { { Time: number, Feet: Vector3 } } = { { Time = 0, Feet = motor.Position } }
	local probe = GroundProbe.newHit()
	local result: SimResult = { Requests = {}, Rejections = {}, Demotions = {} }
	local serverState = Id.KidAir
	local predicted = motor.State
	local pending: { { At: number, State: number } } = {}
	local cached: Sample? = nil
	local cachedFeet = Vector3.zero
	local time = 0
	local nextTick = 0
	local phaseIndex = 0

	-- The client's feet at `at` (the latest recorded frame not after it).
	local function feetAt(at: number): Vector3
		local feet = history[1].Feet
		for index = #history, 1, -1 do
			if history[index].Time <= at then
				feet = history[index].Feet
				break
			end
		end
		return feet
	end

	-- What the live service samples: the replicated (delayed) root, probed from the root centre.
	local function serverSample(at: number): (Sample, Vector3)
		local feet = feetAt(at - delay)
		local grounded =
			GroundProbe.Probe(env, feet, ROOT_HEIGHT, V.GroundedTolerance, BODY.FootProbeRadius, BODY.WalkableNormalY, BODY.ClearStepThreshold, probe)
		local current = sample(at, grounded)
		if grounded then
			current.Relation = ink:RelationAt(probe.Position)
			current.Height = math.max(0, feet.Y - probe.Position.Y)
		else
			local hit = env.Raycast(feet + Vector3.new(0, ROOT_HEIGHT, 0), Vector3.new(0, -(ROOT_HEIGHT + V.ProbeLength), 0))
			current.Height = if hit ~= nil then math.max(0, feet.Y - hit.Y) else math.huge
		end
		return current, feet
	end

	-- The squid support fields the live service adds (MovementValidationService): continuous ticks
	-- search at the observed speed, requests generously.
	local function addSupport(current: Sample, feet: Vector3, state: number, request: boolean)
		if state == Id.SquidWallSwimming and current.WallFriendly ~= true then
			current.WallFriendly = validator:FriendlyWallNear(ID, feet, nil, env, request)
		elseif state == Id.SquidSwimming and current.Relation ~= "Friendly" and current.FriendlyNear ~= true then
			current.FriendlyNear = validator:FriendlyGroundNear(ID, feet, ROOT_HEIGHT, env, nil, request)
		elseif request and (state == Id.KidGround or state == Id.SquidDry) and current.Grounded and current.Relation == "Hostile" then
			current.HostileAhead = validator:HostileAllAround(ID, feet, ROOT_HEIGHT, env)
		end
	end

	while time < SIM_END do
		-- Phase changes (server moves reset the validator with a grace window, like GrantGrace).
		local nextPhase = PHASES[phaseIndex + 1]
		if nextPhase ~= nil and time >= nextPhase.Start then
			phaseIndex += 1
			local teleport = nextPhase.Teleport
			if teleport ~= nil then
				MovementCore.Teleport(motor, teleport)
				validator:Reset(ID, teleport + Vector3.new(0, ROOT_HEIGHT, 0), time, V.SpawnGrace)
				table.insert(history, { Time = time, Feet = teleport })
			end
		end
		local phase = PHASES[phaseIndex]
		local move, squid, jump = phase.Input(time - phase.Start, motor)
		local stepInput: StepInput = { Move = move, JumpPressed = jump, MoveSpeed = nil, Locked = false, Squid = squid }
		MovementCore.Step(motor, stepInput, env, dt)
		time += dt
		table.insert(history, { Time = time, Feet = motor.Position })

		-- Client: request every predicted locomotion change (arrives after half the delay).
		if motor.State ~= predicted then
			predicted = motor.State
			table.insert(pending, { At = time + delay / 2, State = predicted })
		end

		-- Server: requests (validated against the cached sample, refreshed when older than a tick).
		while pending[1] ~= nil and pending[1].At <= time do
			local request = table.remove(pending, 1) :: { At: number, State: number }
			local current = cached
			if current == nil or time - current.Time > TICK then
				local fresh, feet = serverSample(time)
				current, cachedFeet = fresh, feet
				cached = fresh
			end
			local sampleNow = current :: Sample
			addSupport(sampleNow, cachedFeet, request.State, true)
			local name = CharacterState.GetName(request.State)
			result.Requests[name] = (result.Requests[name] or 0) + 1
			local ok, reason = validator:ValidateStateRequest(ID, request.State, sampleNow, time)
			if ok then
				serverState = request.State
			else
				table.insert(result.Rejections, string.format("%.2fs %s: %s", time, name, tostring(reason)))
			end
		end

		-- Server tick.
		if time >= nextTick then
			nextTick += TICK
			local fresh, feet = serverSample(time)
			addSupport(fresh, feet, serverState, false)
			cached, cachedFeet = fresh, feet
			local demote = validator:Observe(ID, time, feet + Vector3.new(0, ROOT_HEIGHT, 0), fresh, serverState)
			if demote ~= nil then
				table.insert(result.Demotions, string.format("%.2fs %s -> %s", time, CharacterState.GetName(serverState), CharacterState.GetName(demote)))
				serverState = demote
			end
		end
	end
	for _, report in reports do
		if report.Category == "Movement.State" then
			table.insert(result.Demotions, report.Detail)
		end
	end
	return result
end

return function(t: TestKit.Context)
	t.describe("squid state requests", function()
		t.it("accepts SquidSwimming on friendly ink, at the look-ahead or seen recently; rejects otherwise", function()
			local validator = setup()
			t.expect((validator:ValidateStateRequest(ID, Id.SquidSwimming, sample(0, true, "Friendly"), 0))).toBe(true)
			local ok, reason = validator:ValidateStateRequest(ID, Id.SquidSwimming, sample(0, true, "Neutral"), 0)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoFriendlyInk")
			local near = sample(0, true, "Neutral")
			near.FriendlyNear = true
			t.expect((validator:ValidateStateRequest(ID, Id.SquidSwimming, near, 0))).toBe(true)
			-- Seen recently (latency): the server saw friendly ink under it 0.3 s ago.
			local recent = setup()
			recent:Observe(ID, 10, Vector3.zero, sample(10, true, "Friendly"), Id.KidGround)
			t.expect((recent:ValidateStateRequest(ID, Id.SquidSwimming, sample(10.3, true, "Neutral"), 10.3))).toBe(true)
			local stale = setup()
			stale:Observe(ID, 10, Vector3.zero, sample(10, true, "Friendly"), Id.KidGround)
			local staleOk, staleReason = stale:ValidateStateRequest(ID, Id.SquidSwimming, sample(10.5, true, "Neutral"), 10.5)
			t.expect(staleOk).toBe(false)
			t.expect(staleReason).toBe("NoFriendlyInk")
			-- Enemy ink is never swimmable.
			local _, hostileReason = validator:ValidateStateRequest(ID, Id.SquidSwimming, sample(0, true, "Hostile"), 0)
			t.expect(hostileReason).toBe("NoFriendlyInk")
		end)

		t.it("accepts SquidWallSwimming only beside an own-inked wall (now or recently)", function()
			local validator = setup()
			local ok, reason = validator:ValidateStateRequest(ID, Id.SquidWallSwimming, sample(0, false, "Neutral", 5), 0)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoFriendlyWall")
			local wall = sample(0, false, "Neutral", 5)
			wall.WallFriendly = true
			t.expect((validator:ValidateStateRequest(ID, Id.SquidWallSwimming, wall, 0))).toBe(true)
			local recent = setup()
			local seen = sample(10, false, "Neutral", 5)
			seen.WallFriendly = true
			recent:Observe(ID, 10, Vector3.zero, seen, Id.SquidAir)
			t.expect((recent:ValidateStateRequest(ID, Id.SquidWallSwimming, sample(10.3, false), 10.3))).toBe(true)
		end)

		t.it("rejects KidGround / SquidDry after standing on enemy ink for StateTimeout (no skipping the slowdown)", function()
			local validator = setup()
			observeFor(validator, Id.KidEnemyInk, 0, SQUID_V.StateTimeout + 0.2, function(time: number): Sample
				return sample(time, true, "Hostile")
			end)
			local now = SQUID_V.StateTimeout + 0.25
			local ok, reason = validator:ValidateStateRequest(ID, Id.KidGround, sample(now, true, "Hostile"), now)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("OnEnemyInk")
			local _, squidReason = validator:ValidateStateRequest(ID, Id.SquidDry, sample(now, true, "Hostile"), now)
			t.expect(squidReason).toBe("OnEnemyInk")
			t.expect((validator:ValidateStateRequest(ID, Id.KidEnemyInk, sample(now, true, "Hostile"), now))).toBe(true)
			t.expect((validator:ValidateStateRequest(ID, Id.SquidEnemyInk, sample(now, true, "Hostile"), now))).toBe(true)
		end)

		t.it("accepts leaving a long enemy-ink stretch (clean ground ahead) while the server still sees the ink", function()
			local validator = setup()
			observeFor(validator, Id.KidEnemyInk, 0, SQUID_V.StateTimeout + 0.5, function(time: number): Sample
				return sample(time, true, "Hostile")
			end)
			local now = SQUID_V.StateTimeout + 0.55
			local leaving = sample(now, true, "Hostile")
			leaving.HostileAhead = false
			t.expect((validator:ValidateStateRequest(ID, Id.KidGround, leaving, now))).toBe(true)
			t.expect((validator:ValidateStateRequest(ID, Id.SquidDry, leaving, now))).toBe(true)
			local inside = sample(now, true, "Hostile")
			inside.HostileAhead = true
			local _, reason = validator:ValidateStateRequest(ID, Id.KidGround, inside, now)
			t.expect(reason).toBe("OnEnemyInk")
		end)
	end)

	t.describe("spawn grace until grounded (join-time replication stall)", function()
		t.it("accepts grounded requests while the server view hangs in the air after a spawn, then normal rules", function()
			local validator = setup()
			validator:Reset(ID, Vector3.new(0, 103, 0), 0, V.SpawnGrace, true)
			local time = 0
			for _ = 1, 150 do -- 5 s frozen at the spawn height (the joining client is still loading)
				time += TICK
				validator:Observe(ID, time, Vector3.new(0, 103, 0), sample(time, false, "Neutral", 84), Id.KidAir)
			end
			t.expect((validator:ValidateStateRequest(ID, Id.KidGround, sample(time, false, "Neutral", 84), time))).toBe(true)
			-- The view catches up: grounded once, then the tail, then the normal rules again.
			time += TICK
			validator:Observe(ID, time, Vector3.new(0, 18.92, 0), sample(time, true, "Neutral"), Id.KidGround)
			local later = time + V.SpawnGraceTail + V.RecentGroundedWindow + 0.1
			local ok, reason = validator:ValidateStateRequest(ID, Id.KidGround, sample(later, false, "Neutral", 30), later)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotGrounded")
		end)

		t.it("ends at SpawnGraceMax when the character never lands", function()
			local validator = setup()
			validator:Reset(ID, Vector3.new(0, 103, 0), 0, V.SpawnGrace, true)
			local time = 0
			while time < V.SpawnGraceMax + V.SpawnGraceTail + 0.2 do
				time += TICK
				validator:Observe(ID, time, Vector3.new(0, 103, 0), sample(time, false, "Neutral", 84), Id.KidAir)
			end
			local ok, reason = validator:ValidateStateRequest(ID, Id.KidGround, sample(time, false, "Neutral", 84), time)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotGrounded")
		end)

		t.it("keeps the plain grace for server moves (no until-grounded extension)", function()
			local validator = setup()
			validator:Reset(ID, Vector3.new(0, 103, 0), 0, V.SpawnGrace)
			local time = 0
			for _ = 1, 90 do
				time += TICK
				validator:Observe(ID, time, Vector3.new(0, 103, 0), sample(time, false, "Neutral", 84), Id.KidAir)
			end
			t.expect((validator:ValidateStateRequest(ID, Id.KidGround, sample(time, false, "Neutral", 84), time))).toBe(false)
		end)
	end)

	t.describe("demotion of unsupported states", function()
		t.it("demotes SquidSwimming without friendly ink after StateTimeout to the plausible state", function()
			local cases: { { Grounded: boolean, Relation: MovementTypes.InkRelation, Expect: number } } = {
				{ Grounded = true, Relation = "Neutral", Expect = Id.SquidDry },
				{ Grounded = true, Relation = "Hostile", Expect = Id.SquidEnemyInk },
				{ Grounded = false, Relation = "Neutral", Expect = Id.SquidAir },
			}
			for _, case in cases do
				local validator, reports = setup()
				local demote, after = observeFor(validator, Id.SquidSwimming, 0, 3, function(time: number): Sample
					return sample(time, case.Grounded, case.Relation, if case.Grounded then 0 else 2)
				end)
				t.expect(demote).toBe(case.Expect)
				t.expect(after :: number).toBeGreaterThan(SQUID_V.StateTimeout)
				t.expect(after :: number).toBeLessThan(SQUID_V.StateTimeout + 2 * TICK + 1e-6)
				t.expect(count(reports, "Movement.State")).toBe(1)
			end
		end)

		t.it("keeps supported squid states (friendly ink, look-ahead, own-inked wall)", function()
			local validator, reports = setup()
			t.expect((observeFor(validator, Id.SquidSwimming, 0, 3, function(time: number): Sample
				return sample(time, true, "Friendly")
			end))).toBeNil()
			local lookahead = setup()
			t.expect((observeFor(lookahead, Id.SquidSwimming, 0, 3, function(time: number): Sample
				local near = sample(time, true, "Neutral")
				near.FriendlyNear = true
				return near
			end))).toBeNil()
			local walls = setup()
			t.expect((observeFor(walls, Id.SquidWallSwimming, 0, 3, function(time: number): Sample
				local wall = sample(time, false, "Neutral", 6)
				wall.WallFriendly = true
				return wall
			end))).toBeNil()
			t.expect(#reports).toBe(0)
		end)

		t.it("demotes SquidWallSwimming away from any own-inked wall, and KidGround on enemy ink", function()
			local walls = setup()
			t.expect((observeFor(walls, Id.SquidWallSwimming, 0, 3, function(time: number): Sample
				return sample(time, false, "Neutral", 6)
			end))).toBe(Id.SquidAir)
			local kid = setup()
			t.expect((observeFor(kid, Id.KidGround, 0, 3, function(time: number): Sample
				return sample(time, true, "Hostile")
			end))).toBe(Id.KidEnemyInk)
			local squid = setup()
			t.expect((observeFor(squid, Id.SquidDry, 0, 3, function(time: number): Sample
				return sample(time, true, "Hostile")
			end))).toBe(Id.SquidEnemyInk)
		end)

		t.it("never demotes inside a spawn / server-move grace window", function()
			local validator, reports = setup()
			validator:Reset(ID, Vector3.zero, 0, V.SpawnGrace)
			local demote, after = observeFor(validator, Id.SquidSwimming, 0, 3, function(time: number): Sample
				return sample(time, true, "Neutral")
			end)
			t.expect(demote).toBe(Id.SquidDry)
			t.expect(after :: number).toBeGreaterThanOrEqual(V.SpawnGrace - 1e-6)
			t.expect(count(reports, "Movement.State")).toBe(1)
		end)

		t.it("maps samples to plausible states for both forms", function()
			t.expect(MovementValidator.PlausibleState("Kid", sample(0, true, "Neutral"))).toBe(Id.KidGround)
			t.expect(MovementValidator.PlausibleState("Kid", sample(0, true, "Friendly"))).toBe(Id.KidGround)
			t.expect(MovementValidator.PlausibleState("Kid", sample(0, true, "Hostile"))).toBe(Id.KidEnemyInk)
			t.expect(MovementValidator.PlausibleState("Kid", sample(0, false))).toBe(Id.KidAir)
			t.expect(MovementValidator.PlausibleState("Squid", sample(0, true, "Friendly"))).toBe(Id.SquidSwimming)
			t.expect(MovementValidator.PlausibleState("Squid", sample(0, true, "Hostile"))).toBe(Id.SquidEnemyInk)
			t.expect(MovementValidator.PlausibleState("Squid", sample(0, true, "Neutral"))).toBe(Id.SquidDry)
			t.expect(MovementValidator.PlausibleState("Squid", sample(0, false))).toBe(Id.SquidAir)
			local wall = sample(0, false)
			wall.WallFriendly = true
			t.expect(MovementValidator.PlausibleState("Squid", wall)).toBe(Id.SquidWallSwimming)
		end)
	end)

	t.describe("support searches", function()
		t.it("finds friendly ink ahead along the server-observed motion, bounded by the fastest speed", function()
			local ink = InkWorld.new(FakeWorld.new():AddFloor(0))
			ink:Paint(Vector3.new(5, -1, -50), Vector3.new(20, 0, 50), "Friendly")
			ink:Paint(Vector3.new(40, -1, -50), Vector3.new(60, 0, 50), "Friendly")
			local env = ink:Environment()
			local still = setup()
			t.expect(still:FriendlyGroundNear(ID, Vector3.new(4.7, 0, 0), ROOT_HEIGHT, env)).toBe(false)
			local moving = setup()
			for index = 0, 4 do
				local x = -1.6 + index * PlayerConfig.Movement.Swim.TopSpeed * TICK
				moving:Observe(ID, index * TICK, Vector3.new(x, ROOT_HEIGHT, 0), sample(index * TICK, true), Id.SquidDry)
			end
			t.expect(moving:FriendlyGroundNear(ID, Vector3.new(4.7, 0, 0), ROOT_HEIGHT, env)).toBe(true)
			-- A crafted 500 studs/s history cannot stretch the search to ink 35 studs away.
			local crafted = setup()
			for index = 0, 4 do
				crafted:Observe(ID, index * TICK, Vector3.new(index * 500 * TICK - 70, ROOT_HEIGHT, 0), sample(index * TICK, true), Id.SquidDry)
			end
			t.expect(crafted:FriendlyGroundNear(ID, Vector3.new(4.7 - 40, 0, 0), ROOT_HEIGHT, env)).toBe(false)
		end)

		t.it("finds own-inked, swimmable walls within reach in any direction", function()
			local world = FakeWorld.new():AddFloor(0):AddBox(Vector3.new(10, 0, -20), Vector3.new(14, 20, 20))
			local ink = InkWorld.new(world)
			local zone = ink:Paint(Vector3.new(10, 0, -20), Vector3.new(10, 20, 20), "Friendly")
			local env = ink:Environment()
			local validator = setup()
			local reach = PlayerConfig.WallSwim.ProbeLength + SQUID_V.WallReach
			t.expect(validator:FriendlyWallNear(ID, Vector3.new(10 - reach + 0.3, 2, 0), -Vector3.zAxis, env)).toBe(true)
			t.expect(validator:FriendlyWallNear(ID, Vector3.new(10 - reach - 0.3, 2, 0), nil, env)).toBe(false)
			ink:Remove(zone)
			ink:Paint(Vector3.new(10, 0, -20), Vector3.new(10, 20, 20), "Friendly", false) -- not swimmable
			t.expect(validator:FriendlyWallNear(ID, Vector3.new(8, 2, 0), nil, env)).toBe(false)
			ink:Paint(Vector3.new(10, 0, -20), Vector3.new(10, 20, 20), "Hostile")
			t.expect(validator:FriendlyWallNear(ID, Vector3.new(8, 2, 0), nil, env)).toBe(false)
		end)

		t.it("searches farther for a wall request, in every direction (a squid that turned toward the wall)", function()
			local world = FakeWorld.new():AddFloor(0):AddBox(Vector3.new(10, 0, -20), Vector3.new(14, 20, 20))
			local ink = InkWorld.new(world)
			ink:Paint(Vector3.new(10, 0, -20), Vector3.new(10, 20, 20), "Friendly")
			local env = ink:Environment()
			local validator = setup()
			-- Observed moving AWAY from the wall (the landing momentum before the turn).
			for index = 0, 4 do
				local x = 2 - index * 20 * TICK
				validator:Observe(ID, index * TICK, Vector3.new(x, ROOT_HEIGHT, 0), sample(index * TICK, true), Id.SquidSwimming)
			end
			local feet = Vector3.new(-2, 0, 0) -- 12 studs from the wall
			t.expect(validator:FriendlyWallNear(ID, feet, nil, env, false)).toBe(false)
			t.expect(validator:FriendlyWallNear(ID, feet, nil, env, true)).toBe(true)
			-- Still bounded: 30 studs away is out of reach.
			t.expect(validator:FriendlyWallNear(ID, Vector3.new(-20, 0, 0), nil, env, true)).toBe(false)
		end)

		t.it("knows when the ground ahead is still enemy ink (HostileAllAround)", function()
			local ink = InkWorld.new(FakeWorld.new():AddFloor(0))
			ink:Paint(Vector3.new(0, -1, -50), Vector3.new(10, 0, 50), "Hostile")
			ink:Paint(Vector3.new(40, -1, -50), Vector3.new(140, 0, 50), "Hostile")
			local env = ink:Environment()
			-- Standing still in the patch: no look-ahead, enemy ink under it.
			local still = setup()
			t.expect(still:HostileAllAround(ID, Vector3.new(5, 0, 0), ROOT_HEIGHT, env)).toBe(true)
			-- Walking out of the small patch: clean ground ahead.
			local leaving = setup()
			for index = 0, 4 do
				local x = 7 + index * 7.6 * TICK
				leaving:Observe(ID, index * TICK, Vector3.new(x, ROOT_HEIGHT, 0), sample(index * TICK, true, "Hostile"), Id.KidEnemyInk)
			end
			t.expect(leaving:HostileAllAround(ID, Vector3.new(8.3, 0, 0), ROOT_HEIGHT, env)).toBe(false)
			-- Walking inside a big patch: enemy ink everywhere ahead.
			local inside = setup()
			for index = 0, 4 do
				local x = 60 + index * 7.6 * TICK
				inside:Observe(ID, index * TICK, Vector3.new(x, ROOT_HEIGHT, 0), sample(index * TICK, true, "Hostile"), Id.KidEnemyInk)
			end
			t.expect(inside:HostileAllAround(ID, Vector3.new(61.3, 0, 0), ROOT_HEIGHT, env)).toBe(true)
		end)
	end)

	t.describe("grounded requests under latency (KidGround NotGrounded fix)", function()
		t.it("accepts a grounded request while the server still sees the last part of a fall", function()
			local validator = setup()
			-- Falling ~60 studs/s, observed at 30 Hz (no ground within the leniency yet).
			local y = 40
			for index = 0, 5 do
				validator:Observe(ID, index * TICK, Vector3.new(0, y + ROOT_HEIGHT, 0), sample(index * TICK, false, "Neutral", y), Id.KidAir)
				y -= 60 * TICK
			end
			local now = 6 * TICK
			t.expect((validator:ValidateStateRequest(ID, Id.KidGround, sample(now, false, "Neutral", 12), now))).toBe(true)
			local ok, reason = validator:ValidateStateRequest(ID, Id.KidGround, sample(now, false, "Neutral", 40), now)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotGrounded")
			-- Rising high above the ground: no.
			local rising = setup()
			for index = 0, 5 do
				rising:Observe(ID, index * TICK, Vector3.new(0, 10 + index + ROOT_HEIGHT, 0), sample(index * TICK, false, "Neutral", 10 + index), Id.KidAir)
			end
			local risingOk = rising:ValidateStateRequest(ID, Id.KidGround, sample(now, false, "Neutral", 16), now)
			t.expect(risingOk).toBe(false)
		end)

		for _, delay in { 0.05, 0.15, 0.3 } do
			t.it(string.format("never rejects an honest client in jump / fall / swim-jump loops (%.2f s replication delay)", delay), function()
				local result = simulate(delay)
				t.expect(table.concat(result.Rejections, "; ")).toBe("")
				t.expect(table.concat(result.Demotions, "; ")).toBe("")
				-- The loops really exercised the grounded and squid requests.
				t.expect(result.Requests.KidGround or 0).toBeGreaterThan(10)
				t.expect(result.Requests.KidAir or 0).toBeGreaterThan(10)
				t.expect(result.Requests.SquidSwimming or 0).toBeGreaterThan(5)
				t.expect(result.Requests.SquidAir or 0).toBeGreaterThan(5)
				-- The enemy-ink crossing and the fall -> swim -> climb loops ran too.
				t.expect(result.Requests.KidEnemyInk or 0).toBeGreaterThan(0)
				t.expect(result.Requests.SquidEnemyInk or 0).toBeGreaterThan(0)
				t.expect(result.Requests.SquidWallSwimming or 0).toBeGreaterThan(1)
			end)
		end
	end)
end
