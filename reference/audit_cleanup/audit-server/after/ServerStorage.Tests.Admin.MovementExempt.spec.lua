--!strict
--[[
	Admin panel 2026-10-08 (movement helper, CONTRACT §6): the movement-check exemption
	(MovementValidator.SetExempt / IsExempt, MovementValidationService:SetExempt). While exempt: no
	Speed / Rise / Teleport / Flight reports, no pull-back, no ink-state demotion, lenient grounded
	requests. When the last reason ends the history resets at the body with HandBackGrace and the
	checks resume. Synthetic 30 Hz samples, no Instances.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local MovementValidationService = require(ServerScriptService.Server.Services.MovementValidationService)
local MovementValidator = require(ServerScriptService.Server.Services.MovementValidationService.MovementValidator)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local HAND_BACK = SecurityConfig.Validation.Movement.HandBackGrace
local TICK = 1 / 30
local ID = 11

type Report = { Category: string, Detail: string }

local function groundSample(time: number): MovementValidator.Sample
	return { Grounded = true, OwnerId = 0, Relation = "Neutral", Normal = Vector3.yAxis, Part = nil, Height = 0, Time = time }
end

local function airSample(time: number, height: number): MovementValidator.Sample
	return { Grounded = false, OwnerId = 0, Relation = "Neutral", Normal = nil, Part = nil, Height = height, Time = time }
end

local function setup(): (MovementValidator.Validator, { Report })
	local reports: { Report } = {}
	local validator = MovementValidator.new(function(_id: number, category: string, _severity: MovementValidator.Severity, detail: string)
		table.insert(reports, { Category = category, Detail = detail })
	end)
	return validator, reports
end

-- Observes `seconds` of motion at `velocity` (studs/s) in `state`; returns the end position, the time,
-- and how many pull-backs / demotions Observe asked for.
local function run(
	validator: MovementValidator.Validator,
	state: number,
	velocity: Vector3,
	seconds: number,
	start: Vector3,
	time: number,
	sampleFn: (number) -> MovementValidator.Sample
): (Vector3, number, number, number)
	local position = start
	local corrections, demotions = 0, 0
	for _ = 1, math.floor(seconds / TICK + 0.5) do
		time += TICK
		position += velocity * TICK
		local demote, correction = validator:Observe(ID, time, position, sampleFn(time), state)
		if correction ~= nil then
			corrections += 1
		end
		if demote ~= nil then
			demotions += 1
		end
	end
	return position, time, corrections, demotions
end

local function high(time: number): MovementValidator.Sample
	return airSample(time, 40)
end

return function(t: TestKit.Context)
	t.describe("while exempt", function()
		t.it("never reports fast flight, rising, hovering or a teleport, and never pulls back", function()
			local validator, reports = setup()
			local position, time = run(validator, Id.KidGround, Vector3.new(20, 0, 0), 1, Vector3.zero, 0, groundSample)
			t.expect(validator:SetExempt(ID, true, "AdminFly", time)).toBe(true)
			t.expect(validator:IsExempt(ID)).toBe(true)
			local corrections, total = 0, 0
			position, time, corrections = run(validator, Id.KidAir, Vector3.new(110, 0, 0), 2, position, time, high)
			total += corrections
			position, time, corrections = run(validator, Id.KidAir, Vector3.new(0, 90, 0), 1, position, time, high)
			total += corrections
			position, time, corrections = run(validator, Id.KidAir, Vector3.zero, 3, position, time, high) -- hover
			total += corrections
			time += TICK
			local _, correction = validator:Observe(ID, time, position + Vector3.new(400, 0, 0), high(time), Id.KidAir)
			t.expect(correction).toBeNil()
			t.expect(total).toBe(0)
			t.expect(#reports).toBe(0)
		end)

		t.it("does not demote an air state the server sees on the ground", function()
			local validator, reports = setup()
			validator:SetExempt(ID, true, "AdminFly", 0)
			local _, _, _, demotions = run(validator, Id.KidAir, Vector3.zero, 3, Vector3.zero, 0, groundSample)
			t.expect(demotions).toBe(0)
			t.expect(#reports).toBe(0)
		end)

		t.it("accepts grounded state requests far above the ground", function()
			local validator = setup()
			local _, time = run(validator, Id.KidAir, Vector3.zero, 1, Vector3.new(0, 50, 0), 0, high)
			t.expect((validator:ValidateStateRequest(ID, Id.KidGround, high(time), time))).toBe(false)
			validator:SetExempt(ID, true, "AdminFly", time)
			t.expect((validator:ValidateStateRequest(ID, Id.KidGround, high(time), time))).toBe(true)
		end)

		t.it("drops a pending pull-back when the exemption starts", function()
			local validator, reports = setup()
			local position, time = run(validator, Id.KidGround, Vector3.new(20, 0, 0), 1, Vector3.zero, 0, groundSample)
			time += TICK
			local _, correction = validator:Observe(ID, time, position + Vector3.new(300, 0, 0), groundSample(time), Id.KidGround)
			t.expect(correction).never.toBeNil()
			t.expect(#reports).toBe(1)
			validator:SetExempt(ID, true, "AdminFly", time)
			time += TICK
			local _, after = validator:Observe(ID, time, position + Vector3.new(300, 0, 0), groundSample(time), Id.KidGround)
			t.expect(after).toBeNil()
			t.expect(#reports).toBe(1)
		end)
	end)

	t.describe("ending the exemption", function()
		t.it("resets the history at the body: no report for where the flight ended", function()
			local validator, reports = setup()
			local position, time = run(validator, Id.KidGround, Vector3.new(20, 0, 0), 1, Vector3.zero, 0, groundSample)
			validator:SetExempt(ID, true, "AdminFly", time)
			position, time = run(validator, Id.KidAir, Vector3.new(110, 30, 0), 2, position, time, high)
			t.expect(validator:SetExempt(ID, false, "AdminFly", time, position)).toBe(true)
			t.expect(validator:IsExempt(ID)).toBe(false)
			-- Falling from the end of the flight, then walking: honest motion from the reset position.
			position, time = run(validator, Id.KidAir, Vector3.new(0, -40, 0), 1, position, time, function(now: number)
				return airSample(now, 20)
			end)
			run(validator, Id.KidGround, Vector3.new(20, 0, 0), 1.5, position, time, groundSample)
			t.expect(#reports).toBe(0)
		end)

		t.it("resumes the checks after HandBackGrace (a teleport is reported and pulled back)", function()
			local validator, reports = setup()
			local position, time = run(validator, Id.KidGround, Vector3.new(20, 0, 0), 1, Vector3.zero, 0, groundSample)
			validator:SetExempt(ID, true, "AdminFly", time)
			validator:SetExempt(ID, false, "AdminFly", time, position)
			position, time = run(validator, Id.KidGround, Vector3.new(20, 0, 0), HAND_BACK + 0.5, position, time, groundSample)
			time += TICK
			local _, correction = validator:Observe(ID, time, position + Vector3.new(300, 0, 0), groundSample(time), Id.KidGround)
			t.expect(correction).never.toBeNil()
			t.expect(#reports).toBe(1)
			t.expect(reports[1].Category).toBe("Movement.Teleport")
		end)

		t.it("lasts until the last reason ends", function()
			local validator = setup()
			t.expect(validator:SetExempt(ID, true, "A", 0)).toBe(true)
			t.expect(validator:SetExempt(ID, true, "B", 0)).toBe(false)
			t.expect(validator:SetExempt(ID, false, "A", 0, Vector3.zero)).toBe(false)
			t.expect(validator:IsExempt(ID)).toBe(true)
			t.expect(validator:SetExempt(ID, false, "B", 0, Vector3.zero)).toBe(true)
			t.expect(validator:IsExempt(ID)).toBe(false)
			t.expect(validator:SetExempt(ID, false, "B", 0, Vector3.zero)).toBe(false)
		end)

		t.it("ignores an untracked combatant (left the game) without tracking it", function()
			local validator = setup()
			t.expect(validator:SetExempt(99, false, "AdminFly", 0, nil)).toBe(false)
			t.expect(validator:IsExempt(99)).toBe(false)
			t.expect((validator :: any)._tracks[99]).toBeNil()
		end)

		t.it("keeps the exemption through a respawn reset (the owner clears it)", function()
			local validator = setup()
			validator:SetExempt(ID, true, "AdminFly", 0)
			validator:Reset(ID, Vector3.zero, 1, 1.5, true)
			t.expect(validator:IsExempt(ID)).toBe(true)
			validator:Untrack(ID)
			t.expect(validator:IsExempt(ID)).toBe(false)
		end)
	end)

	t.describe("MovementValidationService:SetExempt", function()
		t.it("checks its arguments", function()
			t.expect(function()
				(MovementValidationService :: any):SetExempt("1", true)
			end).toThrow("id must be a number")
			t.expect(function()
				(MovementValidationService :: any):SetExempt(1, "yes")
			end).toThrow("on must be a boolean")
			t.expect(function()
				(MovementValidationService :: any):SetExempt(1, true, "")
			end).toThrow("reason must be a non-empty string")
		end)
	end)
end
