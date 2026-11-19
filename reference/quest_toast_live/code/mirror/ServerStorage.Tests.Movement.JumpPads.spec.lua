--!strict
--[[
	Jump pads (2026-10-09, reference/jump_pads): the JumpPads launch math against MovementCore, the map
	convention (IsPad, Collect, attribute overrides), the server's touch / launch-column tests, and
	MovementValidator.GrantLaunch (a sanctioned launch arc is never reported; the same arc without it is;
	the grant expires and a respawn ends it). Synthetic 30 Hz samples for the validator.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local JumpPadConfig = require(ReplicatedStorage.Shared.Config.JumpPadConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local JumpPads = require(ReplicatedStorage.Shared.Movement.JumpPads)
local MovementCore = require(ReplicatedStorage.Shared.Movement.MovementCore)
local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)
local MovementValidator = require(ServerScriptService.Server.Services.MovementValidationService.MovementValidator)
local FakeWorld = require(script.Parent.FakeWorld)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local MOVEMENT = PlayerConfig.Movement
local WINDOW_SLACK = JumpPadConfig.Validation.WindowSlack
local TICK = 1 / 30
local ID = 9

type Report = { Id: number, Category: string, Severity: MovementValidator.Severity, Detail: string }

local NO_INPUT: MovementTypes.StepInput = { Move = Vector3.zero, JumpPressed = false, MoveSpeed = nil, Locked = false }

-- A MovementCore launch at `rise` from a flat floor: (apex height, seconds back on the floor).
local function simulate(rise: number, dt: number): (number, number)
	local env = FakeWorld.new():AddFloor(0):Environment()
	local motor = MovementCore.newMotor(Vector3.zero)
	for _ = 1, 60 do
		MovementCore.Step(motor, NO_INPUT, env, dt)
		if motor.Grounded then
			break
		end
	end
	MovementCore.ApplyImpulse(motor, Vector3.new(0, rise, 0))
	local apex, time = 0, 0
	for _ = 1, math.ceil(10 / dt) do
		MovementCore.Step(motor, NO_INPUT, env, dt)
		time += dt
		apex = math.max(apex, motor.Position.Y)
		if motor.Grounded then
			break
		end
	end
	return apex, time
end

local function groundSample(time: number): MovementValidator.Sample
	return { Grounded = true, OwnerId = 0, Relation = "Neutral", Normal = Vector3.yAxis, Part = nil, Height = 0, Time = time }
end

local function airSample(time: number, height: number): MovementValidator.Sample
	return { Grounded = false, OwnerId = 0, Relation = "Neutral", Normal = nil, Part = nil, Height = height, Time = time }
end

local function setup(): (MovementValidator.Validator, { Report })
	local reports: { Report } = {}
	local validator = MovementValidator.new(function(id: number, category: string, severity: MovementValidator.Severity, detail: string)
		table.insert(reports, { Id = id, Category = category, Severity = severity, Detail = detail })
	end)
	return validator, reports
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

-- One server tick of a ballistic arc under MovementCore's gravity rules (fine sub-steps).
local function arcStep(y: number, vy: number, dt: number): (number, number)
	local steps = 8
	local h = dt / steps
	for _ = 1, steps do
		local gravity = MOVEMENT.Gravity
		if vy < 0 then
			gravity *= MOVEMENT.FallGravityMultiplier
		end
		if math.abs(vy) < MOVEMENT.ApexBand then
			gravity *= MOVEMENT.ApexGravityMultiplier
		end
		local nextVy = math.max(vy - gravity * h, -MOVEMENT.TerminalVelocity)
		y += (vy + nextVy) * 0.5 * h
		vy = nextVy
	end
	return y, vy
end

--[[
	What the server sees of a pad launch: 1 s standing on the pad, then the arc at `rise` (and `speed`
	along +X) back down to the pad's height. `grant` sanctions it at the take-off (what the service does
	when the feet pass over the pad). Returns the time and position at touchdown.
]]
local function launch(validator: MovementValidator.Validator, rise: number, speed: number, grant: boolean, start: number?): (number, Vector3)
	local time = start or 0
	local position = Vector3.zero
	for _ = 1, 30 do
		time += TICK
		validator:Observe(ID, time, position, groundSample(time), Id.KidGround)
	end
	if grant then
		validator:GrantLaunch(ID, rise, speed, JumpPads.FlightTime(rise) + WINDOW_SLACK, time)
	end
	local y, vy = 0, rise
	repeat
		time += TICK
		y, vy = arcStep(y, vy, TICK)
		position = Vector3.new(position.X + speed * TICK, math.max(y, 0), 0)
		if y <= 0 then
			validator:Observe(ID, time, position, groundSample(time), Id.KidGround)
		else
			validator:Observe(ID, time, position, airSample(time, y), Id.KidAir)
		end
	until y <= 0
	return time, position
end

-- A map model with Interactables.JumpBoost holding `count` pads (15 x 3 x 6, like TestingMap's).
local function fixture(count: number): (Model, Folder)
	local map = Instance.new("Model")
	map.Name = "PadFixture"
	local interactables = Instance.new("Folder")
	interactables.Name = JumpPadConfig.InteractablesName
	interactables.Parent = map
	local folder = Instance.new("Folder")
	folder.Name = JumpPadConfig.FolderName
	folder.Parent = interactables
	for index = 1, count do
		local part = Instance.new("Part")
		part.Name = "Pad" .. index
		part.Size = Vector3.new(15, 3, 6)
		part.CFrame = CFrame.new(index * 40, 0, 0) * CFrame.Angles(0, if index % 2 == 0 then math.pi else 0, 0)
		part.Parent = folder
	end
	return map, folder
end

return function(t: TestKit.Context)
	t.describe("launch math", function()
		t.it("RiseSpeedFor reaches the asked apex in MovementCore and FlightTime matches its airtime", function()
			for _, height in { JumpPadConfig.LaunchHeight, 25, 3, 150 } do
				local rise = JumpPads.RiseSpeedFor(height)
				for _, rate in { 30, 60, 144 } do
					local dt = 1 / rate
					local apex, airtime = simulate(rise, dt)
					t.expect(math.abs(apex - height)).toBeLessThan(0.05 * height + 0.2)
					t.expect(math.abs(airtime - JumpPads.FlightTime(rise))).toBeLessThan(2 * dt + 0.02)
				end
			end
		end)

		t.it("the default launch clears TestingMap's decks (+30 from the ground floor pads, +21 / +36 up top)", function()
			t.expect(JumpPadConfig.LaunchHeight).toBeGreaterThan(36)
			t.expect(JumpPads.RiseSpeedFor(0)).toBe(0)
			t.expect(JumpPads.FlightTime(0)).toBe(0)
		end)
	end)

	t.describe("map convention", function()
		t.it("finds pads in Interactables.JumpBoost and tagged parts, nothing else", function()
			local map, folder = fixture(2)
			t.expect(JumpPads.IsPad(folder:GetChildren()[1])).toBe(true)
			t.expect(JumpPads.IsPad(folder)).toBe(false)
			t.expect(JumpPads.IsPad(nil)).toBe(false)
			local loose = Instance.new("Part")
			loose.Parent = map
			t.expect(JumpPads.IsPad(loose)).toBe(false)
			loose:AddTag(JumpPadConfig.Tag)
			t.expect(JumpPads.IsPad(loose)).toBe(true)
			loose:RemoveTag(JumpPadConfig.Tag)
			local other = Instance.new("Folder")
			other.Name = JumpPadConfig.FolderName -- a JumpBoost folder outside Interactables
			other.Parent = map
			local stray = Instance.new("Part")
			stray.Parent = other
			t.expect(JumpPads.IsPad(stray)).toBe(false)
			t.expect(#JumpPads.Collect(map)).toBe(2)
			map:Destroy()
		end)

		t.it("describes each pad's launch with attribute overrides (pad, then folder, clamped)", function()
			local map, folder = fixture(2)
			local pads = JumpPads.Collect(map)
			local first, second = pads[1], pads[2]
			t.expect(first.Height).toBe(JumpPadConfig.LaunchHeight)
			t.expect(first.Rise).toBeCloseTo(JumpPads.RiseSpeedFor(JumpPadConfig.LaunchHeight), 1e-9)
			t.expect(first.Velocity.X).toBeCloseTo(0, 1e-3)
			t.expect(first.Velocity.Z).toBeCloseTo(0, 1e-3)
			t.expect(first.Flight).toBeCloseTo(JumpPads.FlightTime(first.Rise), 1e-9)
			-- Folder-wide forward push; the second pad faces +Z (rotated 180 degrees).
			folder:SetAttribute(JumpPadConfig.Attributes.ForwardSpeed, 10)
			second.Part:SetAttribute(JumpPadConfig.Attributes.LaunchHeight, 25)
			local described = JumpPads.Describe(second.Part)
			t.expect(described.Height).toBe(25)
			t.expect(described.Direction.Z).toBeCloseTo(1, 1e-6)
			t.expect(described.Velocity.Z).toBeCloseTo(10, 1e-6)
			t.expect(described.Velocity.Y).toBeCloseTo(JumpPads.RiseSpeedFor(25), 1e-3) -- Vector3 is float32
			t.expect(JumpPads.Describe(first.Part).Velocity.Z).toBeCloseTo(-10, 1e-6)
			second.Part:SetAttribute(JumpPadConfig.Attributes.LaunchHeight, -5)
			t.expect(JumpPads.Describe(second.Part).Height).toBe(JumpPadConfig.MinLaunchHeight)
			second.Part:SetAttribute(JumpPadConfig.Attributes.LaunchHeight, 0 / 0)
			t.expect(JumpPads.Describe(second.Part).Height).toBe(JumpPadConfig.LaunchHeight)
			map:Destroy()
		end)
	end)

	t.describe("server touch tests", function()
		t.it("a take-off from the pad top, a run across it and a take-off from its edge touch it", function()
			local map, folder = fixture(1)
			local part = folder:GetChildren()[1] :: BasePart
			part.CFrame = CFrame.new(0, 0, 0) * CFrame.Angles(0, math.pi, 0)
			local pad = JumpPads.Describe(part)
			local top = 1.5
			t.expect(JumpPads.Touches(pad, Vector3.new(0, top, 0), Vector3.new(0, top + 6, 0))).toBe(true)
			t.expect(JumpPads.Touches(pad, Vector3.new(-15, top, 0), Vector3.new(15, top, 0))).toBe(true)
			t.expect(JumpPads.Touches(pad, Vector3.new(9, top, 0), Vector3.new(9, top + 30, 0))).toBe(true)
			t.expect(JumpPads.Touches(pad, Vector3.new(0, top, 30), Vector3.new(0, top, 40))).toBe(false)
			t.expect(JumpPads.Touches(pad, Vector3.new(0, top + 20, 0), Vector3.new(0, top + 22, 0))).toBe(false)
			map:Destroy()
		end)

		t.it("entering the launch column from outside counts (a skipped take-off); staying in it does not", function()
			local map, folder = fixture(1)
			local pad = JumpPads.Describe(folder:GetChildren()[1] :: BasePart)
			local center = pad.CFrame.Position
			local top = center.Y + 1.5
			-- A replication gap: the last sample was beside the pad, the next one is high above it.
			local from = center + Vector3.new(20, 1.5, 0)
			local to = center + Vector3.new(0, 1.5 + 15, 0)
			t.expect(JumpPads.Touches(pad, from, to)).toBe(false)
			t.expect(JumpPads.Enters(pad, from, to)).toBe(true)
			-- Hovering inside the column is never a new launch.
			t.expect(JumpPads.Enters(pad, Vector3.new(center.X, top + 20, 0), Vector3.new(center.X, top + 21, 0))).toBe(false)
			-- Above the column (higher than the launch reaches) is outside it.
			local high = top + pad.Height + JumpPadConfig.Validation.ColumnExtra + 5
			t.expect(JumpPads.Enters(pad, from, Vector3.new(center.X, high, 0))).toBe(false)
			map:Destroy()
		end)
	end)

	t.describe("validator", function()
		t.it("a sanctioned launch arc is never reported (default height and a 60-stud one)", function()
			for _, height in { JumpPadConfig.LaunchHeight, 60 } do
				local validator, reports = setup()
				local rise = JumpPads.RiseSpeedFor(height)
				local time = launch(validator, rise, 0, true)
				t.expect(#reports).toBe(0)
				t.expect(validator:IsTrusted(ID, time)).toBe(true)
			end
		end)

		t.it("the same arcs without the grant are reported (flight, and rising too fast for 60 studs)", function()
			local validator, reports = setup()
			launch(validator, JumpPads.RiseSpeedFor(JumpPadConfig.LaunchHeight), 0, false)
			t.expect(count(reports, "Movement.Flight")).toBeGreaterThan(0)
			local validator2, reports2 = setup()
			launch(validator2, JumpPads.RiseSpeedFor(60), 0, false)
			t.expect(count(reports2, "Movement.Speed")).toBeGreaterThan(0)
		end)

		t.it("a pad's forward push is added to the speed envelope while the launch lasts", function()
			local run = MOVEMENT.Run.TopSpeed
			local validator, reports = setup()
			launch(validator, JumpPads.RiseSpeedFor(JumpPadConfig.LaunchHeight), run + 30, true)
			t.expect(count(reports, "Movement.Speed")).toBe(0)
			-- The same flight granted without the push (rise and flight allowed) is too fast sideways.
			local noPush, reports2 = setup()
			noPush:GrantLaunch(ID, JumpPads.RiseSpeedFor(JumpPadConfig.LaunchHeight), 0, 10, 0)
			launch(noPush, JumpPads.RiseSpeedFor(JumpPadConfig.LaunchHeight), run + 30, false, 0)
			t.expect(count(reports2, "Movement.Speed")).toBeGreaterThan(0)
		end)

		t.it("the grant expires (hovering after the landing is reported) and a respawn ends it", function()
			local validator, reports = setup()
			local rise = JumpPads.RiseSpeedFor(JumpPadConfig.LaunchHeight)
			local time, position = launch(validator, rise, 0, true)
			t.expect(#reports).toBe(0)
			time += JumpPads.FlightTime(rise) + WINDOW_SLACK
			t.expect(validator:IsLaunching(ID, time)).toBe(false)
			-- Climb at a plausible speed, then hover 20 studs up.
			local y = 0
			for step = 1, 90 do
				time += TICK
				y = math.min(y + 30 * TICK, 20)
				validator:Observe(ID, time, Vector3.new(position.X + step * 0.05, y, 0), airSample(time, y), Id.KidAir)
			end
			t.expect(count(reports, "Movement.Flight")).toBeGreaterThan(0)
			validator:GrantLaunch(ID, rise, 0, 5, time)
			t.expect(validator:IsLaunching(ID, time)).toBe(true)
			validator:Reset(ID, Vector3.zero, time, 1)
			t.expect(validator:IsLaunching(ID, time)).toBe(false)
			-- Invalid grants are ignored.
			validator:GrantLaunch(ID, 0 / 0, 0, 5, time)
			validator:GrantLaunch(ID, rise, 0, -1, time)
			t.expect(validator:IsLaunching(ID, time)).toBe(false)
		end)
	end)
end
