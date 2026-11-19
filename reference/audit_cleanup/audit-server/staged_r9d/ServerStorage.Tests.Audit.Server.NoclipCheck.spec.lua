--!strict
-- Audit/Server (audit 2026-11-14, round 8: server_match#50, the noclip part): a server check for movement through solid
-- walls, behind ValidationConfig.Movement.NoclipCheck (default false = today: no wall check). On: continuous client motion
-- (at most NoclipMaxGap after the previous movement) whose straight path passes through solid geometry (the validator's
-- noclip probe; the service: MovementValidator.ThroughWall over a squid-collider raycast) is a teleport: reported
-- (Movement.Teleport, Medium) and pulled back to the last validated position. Grace windows, exemptions, scripted states
-- and bots are never judged; a stall catch-up's straight line is not its path. The validator runs on fakes (its own copy
-- of the switch: the config is frozen); ThroughWall on a fake box world (axis-aligned boxes; an Excluded box stands for
-- what the squid collider passes: grates, characters, non-colliding parts).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local MovementValidator = require(Services.MovementValidationService.MovementValidator)
local ValidationConfig = require(Services.SecurityService.ValidationConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local V = ValidationConfig.Movement
local TICK = 1 / 30
local ID = 7
local Y = 3
local WALL_X = 10.25 -- the probe fake's wall: a move crossing x = WALL_X goes through it (off the 0.5-stud sample grid)

type Report = { Category: string, Severity: MovementValidator.Severity, Detail: string }
type Box = { Min: Vector3, Max: Vector3, Name: string, Excluded: boolean? }

local function groundSample(time: number): MovementValidator.Sample
	return { Grounded = true, OwnerId = 0, Relation = "Neutral", Normal = Vector3.yAxis, Part = nil, Height = 0, Time = time }
end

-- This validator's own copy of the frozen config's switch.
local function setSwitch(object: any, on: boolean)
	object._noclipCheck = on
end

local function newValidator(): (MovementValidator.Validator, { Report })
	local reports: { Report } = {}
	local validator = MovementValidator.new(function(_id: number, category: string, severity: MovementValidator.Severity, detail: string)
		table.insert(reports, { Category = category, Severity = severity, Detail = detail })
	end)
	return validator, reports
end

-- A validator with the switch `on` and a probe that blocks every move crossing x = WALL_X; probes[1] counts its calls.
local function setup(on: boolean): (MovementValidator.Validator, { Report }, { number })
	local validator, reports = newValidator()
	local probes = { 0 }
	validator:SetNoclipProbe(function(_id: number, from: Vector3, to: Vector3): (boolean, string?)
		probes[1] += 1
		if (from.X - WALL_X) * (to.X - WALL_X) < 0 then
			return true, "FakeWall"
		end
		return false, nil
	end)
	setSwitch(validator, on)
	return validator, reports, probes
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

-- Moves along +X at `speed` (studs/s; negative: -X) for `seconds` in `state` from `start` at `time`, grounded samples, and
-- stops at the first pull-back. Returns (the last position, the time, the pull-back target or nil).
local function run(
	validator: MovementValidator.Validator,
	state: number,
	speed: number,
	seconds: number,
	start: Vector3,
	time: number
): (Vector3, number, Vector3?)
	local position = start
	for _ = 1, math.floor(seconds / TICK + 0.5) do
		time += TICK
		position += Vector3.new(speed * TICK, 0, 0)
		local _, back = validator:Observe(ID, time, position, groundSample(time), state)
		if back ~= nil then
			return position, time, back
		end
	end
	return position, time, nil
end

local function component(v: Vector3, axis: number): number
	return if axis == 1 then v.X elseif axis == 2 then v.Y else v.Z
end

local function axisVector(axis: number, sign: number): Vector3
	return if axis == 1 then Vector3.new(sign, 0, 0) elseif axis == 2 then Vector3.new(0, sign, 0) else Vector3.new(0, 0, sign)
end

local function inside(box: Box, p: Vector3): boolean
	for axis = 1, 3 do
		local value = component(p, axis)
		if not (value > component(box.Min, axis) and value < component(box.Max, axis)) then
			return false
		end
	end
	return true
end

-- A raycast over axis-aligned boxes like Workspace:Raycast: the nearest face the ray ENTERS within its length; a box the
-- origin is inside is not seen (nor an Excluded one).
local function boxRaycast(boxes: { Box }): MovementValidator.Raycast
	return function(origin: Vector3, direction: Vector3): (Vector3?, Vector3?, Instance?)
		local bestT, bestNormal, bestBox = math.huge, nil :: Vector3?, nil :: Box?
		for _, box in boxes do
			if box.Excluded == true or inside(box, origin) then
				continue
			end
			local tNear, tFar = 0, 1
			local normal: Vector3? = nil
			local hit = true
			for axis = 1, 3 do
				local o, d = component(origin, axis), component(direction, axis)
				local lo, hi = component(box.Min, axis), component(box.Max, axis)
				if math.abs(d) < 1e-9 then
					if o < lo or o > hi then
						hit = false
						break
					end
				else
					local t1, t2 = (lo - o) / d, (hi - o) / d
					local sign = -1 -- entering through the low face: the normal points down the axis
					if t1 > t2 then
						t1, t2 = t2, t1
						sign = 1
					end
					if t1 > tNear then
						tNear = t1
						normal = axisVector(axis, sign)
					end
					tFar = math.min(tFar, t2)
					if tNear > tFar then
						hit = false
						break
					end
				end
			end
			if hit and normal ~= nil and tNear < bestT then
				bestT, bestNormal, bestBox = tNear, normal, box
			end
		end
		if bestBox == nil then
			return nil, nil, nil
		end
		return origin + direction * bestT, bestNormal, (bestBox :: any) :: Instance
	end
end

local function through(raycast: MovementValidator.Raycast, from: Vector3, to: Vector3): (boolean, string?)
	return MovementValidator.ThroughWall(raycast, from, to, V.NoclipOppositeDot, V.NoclipMinDepth)
end

local function sourceOf(instance: Instance): string?
	local ok, source = pcall(function(): any
		return (instance :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil
end

return function(t: TestKit.Context)
	t.describe("the noclip check (server_match#50)", function()
		t.it("is off today; a validator copies the switch; the service installs its probe", function()
			t.expect(V.NoclipCheck).toBe(false)
			local validator: any = (newValidator())
			t.expect(validator._noclipCheck).toBe(false)
			t.expect(validator._noclipProbe).toBeNil()
			t.expect(V.NoclipMaxGap > TICK).toBe(true)
			local service = Services:FindFirstChild("MovementValidationService")
			local source = if service ~= nil then sourceOf(service) else nil
			if source ~= nil then -- readable from Edit-mode runs only
				t.expect(string.find(source, "validator:SetNoclipProbe(noclipProbe)", 1, true) ~= nil).toBe(true)
				t.expect(string.find(source, "MovementValidator.ThroughWall(", 1, true) ~= nil).toBe(true)
			end
		end)

		t.it("OFF (today): a move through a wall is accepted as before; the probe is never asked", function()
			local validator, reports, probes = setup(false)
			local position, _, back = run(validator, Id.KidGround, 15, 1, Vector3.new(0, Y, 0), 0) -- 15 studs: crosses x = WALL_X
			t.expect(back).toBeNil()
			t.expect(position.X > WALL_X).toBe(true)
			t.expect(#reports).toBe(0)
			t.expect(probes[1]).toBe(0)
		end)

		t.it("ON: a move through a wall is reported (Movement.Teleport, Medium) and pulled back; still beyond it: again, silently", function()
			local validator, reports = setup(true)
			local position, time, back = run(validator, Id.KidGround, 15, 1, Vector3.new(0, Y, 0), 0)
			t.expect(back).never.toBeNil()
			local target = back :: Vector3
			t.expect(target.X < WALL_X).toBe(true) -- the last validated position, on its own side
			t.expect(position.X > WALL_X).toBe(true)
			t.expect(#reports).toBe(1)
			t.expect(reports[1].Category).toBe("Movement.Teleport")
			t.expect(reports[1].Severity).toBe("Medium")
			t.expect(string.find(reports[1].Detail, "FakeWall", 1, true) ~= nil).toBe(true)
			t.expect(validator:GetValidatedPosition(ID)).toBe(target)
			t.expect(validator:IsTrusted(ID, time)).toBe(false)
			-- the client has not received it yet: still beyond the wall, pulled back again without a new report
			time += TICK
			local _, again = validator:Observe(ID, time, position, groundSample(time), Id.KidGround)
			t.expect(again).toBe(target)
			t.expect(#reports).toBe(1)
			-- it has it: walking away from the wall on its own side, nothing more
			local _, _, later = run(validator, Id.KidGround, -10, 1, target, time)
			t.expect(later).toBeNil()
			t.expect(#reports).toBe(1)
		end)

		t.it("ON: open ground passes; a stall catch-up and a bot are never judged", function()
			local open, openReports, openProbes = setup(true)
			local _, _, openBack = run(open, Id.KidGround, 15, 0.6, Vector3.new(0, Y, 0), 0) -- 9 studs: short of x = WALL_X
			t.expect(openBack).toBeNil()
			t.expect(#openReports).toBe(0)
			t.expect(openProbes[1] > 0).toBe(true) -- every moving sample was asked
			-- a replication stall: frozen while moving for 0.5 s (more than NoclipMaxGap), then the whole stall's motion at once
			local stall, stallReports, stallProbes = setup(true)
			local at, time = run(stall, Id.KidGround, 15, 0.5, Vector3.new(0, Y, 0), 0) -- at x = 7.5, moving
			for _ = 1, 15 do
				time += TICK
				stall:Observe(ID, time, at, groundSample(time), Id.KidGround)
			end
			local asked = stallProbes[1]
			time += TICK
			local _, caught = stall:Observe(ID, time, at + Vector3.new(7.5, 0, 0), groundSample(time), Id.KidGround) -- to x = 15
			t.expect(caught).toBeNil()
			t.expect(count(stallReports, "Movement.Teleport")).toBe(0)
			t.expect(stallProbes[1]).toBe(asked) -- not asked: its straight line is not its path
			-- a bot (server-driven): never asked, never pulled back
			local bot, botReports, botProbes = setup(true)
			bot:SetServerDriven(ID, true, 0)
			local _, _, botBack = run(bot, Id.KidGround, 15, 1, Vector3.new(0, Y, 0), 0)
			t.expect(botBack).toBeNil()
			t.expect(count(botReports, "Movement.Teleport")).toBe(0)
			t.expect(botProbes[1]).toBe(0)
		end)

		t.it("ON: what the server moves is never judged: a grace window, an admin exemption, a scripted state", function()
			-- GrantGrace (a server teleport, knockback, a launch): through the wall inside the grace
			local graced, gracedReports, gracedProbes = setup(true)
			local at, time = run(graced, Id.KidGround, 15, 0.5, Vector3.new(0, Y, 0), 0) -- x = 7.5
			local asked = gracedProbes[1]
			graced:GrantGrace(ID, 1, time)
			local _, _, back = run(graced, Id.KidGround, 15, 0.5, at, time)
			t.expect(back).toBeNil()
			t.expect(count(gracedReports, "Movement.Teleport")).toBe(0)
			t.expect(gracedProbes[1]).toBe(asked)
			-- an admin exemption (fly)
			local exempt, exemptReports, exemptProbes = setup(true)
			local eAt, eTime = run(exempt, Id.KidGround, 15, 0.5, Vector3.new(0, Y, 0), 0)
			local eAsked = exemptProbes[1]
			exempt:SetExempt(ID, true, "AdminFly", eTime)
			local _, _, eBack = run(exempt, Id.KidGround, 15, 0.5, eAt, eTime)
			t.expect(eBack).toBeNil()
			t.expect(count(exemptReports, "Movement.Teleport")).toBe(0)
			t.expect(exemptProbes[1]).toBe(eAsked)
			-- a scripted state (a super jump flight)
			local scripted, scriptedReports, scriptedProbes = setup(true)
			local sAt, sTime = run(scripted, Id.KidGround, 15, 0.5, Vector3.new(0, Y, 0), 0)
			local sAsked = scriptedProbes[1]
			local _, _, sBack = run(scripted, Id.SuperJumpTravel, 15, 0.5, sAt, sTime)
			t.expect(sBack).toBeNil()
			t.expect(count(scriptedReports, "Movement.Teleport")).toBe(0)
			t.expect(scriptedProbes[1]).toBe(sAsked)
		end)
	end)

	t.describe("MovementValidator.ThroughWall (the service's probe rule)", function()
		local wall = boxRaycast({ { Min = Vector3.new(10, -50, -50), Max = Vector3.new(11, 50, 50), Name = "Wall" } })

		t.it("through a wall, obliquely, through two overlapping parts, or ending inside the solid: a wall", function()
			local hit, name = through(wall, Vector3.new(9, Y, 0), Vector3.new(12, Y, 0))
			t.expect(hit).toBe(true)
			t.expect(name).toBe("Wall")
			t.expect((through(wall, Vector3.new(9, Y, -1), Vector3.new(12, Y, 1.5)))).toBe(true)
			local double = boxRaycast({
				{ Min = Vector3.new(10, -50, -50), Max = Vector3.new(10.6, 50, 50), Name = "A" },
				{ Min = Vector3.new(10.4, -50, -50), Max = Vector3.new(11, 50, 50), Name = "B" },
			})
			t.expect((through(double, Vector3.new(9, Y, 0), Vector3.new(12, Y, 0)))).toBe(true)
			-- ending inside: at least NoclipMinDepth behind the entry face counts, a shallower graze does not
			t.expect((through(wall, Vector3.new(9, Y, 0), Vector3.new(10 + V.NoclipMinDepth + 0.1, Y, 0)))).toBe(true)
			t.expect((through(wall, Vector3.new(9, Y, 0), Vector3.new(10 + V.NoclipMinDepth * 0.5, Y, 0)))).toBe(false)
		end)

		t.it("open ground, a corner a chord clipped, a path along a wall and excluded geometry: not a wall", function()
			t.expect((through(boxRaycast({}), Vector3.new(0, Y, 0), Vector3.new(5, Y, 0)))).toBe(false)
			-- a pillar's corner at the origin (x >= 0, z >= 0 solid): the chord around it enters one face, leaves an adjacent one
			local pillar = boxRaycast({ { Min = Vector3.new(0, -50, 0), Max = Vector3.new(20, 50, 20), Name = "Pillar" } })
			t.expect((through(pillar, Vector3.new(1.5, Y, -0.5), Vector3.new(-0.5, Y, 1.5)))).toBe(false)
			t.expect((through(wall, Vector3.new(9, Y, -5), Vector3.new(9, Y, 5)))).toBe(false)
			-- what the squid collider passes (a grate, another character, a non-colliding part): its raycast never sees it
			local grate = boxRaycast({ { Min = Vector3.new(10, -50, -50), Max = Vector3.new(11, 50, 50), Name = "Grate", Excluded = true } })
			t.expect((through(grate, Vector3.new(9, Y, 0), Vector3.new(12, Y, 0)))).toBe(false)
		end)

		t.it("ON with ThroughWall as the probe: walking into a wall is pulled back; walking along it is not", function()
			local world = boxRaycast({ { Min = Vector3.new(WALL_X, -50, -50), Max = Vector3.new(WALL_X + 1, 50, 50), Name = "Wall" } })
			local function probe(_id: number, from: Vector3, to: Vector3): (boolean, string?)
				return through(world, from, to)
			end
			local validator, reports = newValidator()
			validator:SetNoclipProbe(probe)
			setSwitch(validator, true)
			local _, _, back = run(validator, Id.KidGround, 15, 1, Vector3.new(0, Y, 0), 0) -- 0.5 studs a sample: the first one inside
			t.expect(back).never.toBeNil()
			t.expect(((back :: Vector3).X < WALL_X)).toBe(true)
			t.expect(count(reports, "Movement.Teleport")).toBe(1)
			local along, alongReports = newValidator()
			along:SetNoclipProbe(probe)
			setSwitch(along, true)
			local position = Vector3.new(WALL_X - 2, Y, -10)
			local time = 0
			for _ = 1, 45 do -- 1.5 s along +Z beside the wall
				time += TICK
				position += Vector3.new(0, 0, 0.5)
				local _, alongBack = along:Observe(ID, time, position, groundSample(time), Id.KidGround)
				t.expect(alongBack).toBeNil()
			end
			t.expect(#alongReports).toBe(0)
		end)
	end)
end
