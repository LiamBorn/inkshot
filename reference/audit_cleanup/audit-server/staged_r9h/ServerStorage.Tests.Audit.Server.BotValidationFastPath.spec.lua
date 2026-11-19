--!strict
-- Audit/Server (audit 2026-11-14, round 8b: the bot validation fast path): ValidationConfig.Movement.BotFastPath (default
-- false = today). On: a bot's (server-driven) sample stops after the base fence; the speed / teleport / stall / flight /
-- spawn-grace checks (client-owned motion only: a bot's reports go nowhere, the service never pulls a bot back) are
-- skipped. Kept for bots, the same as off: the ink support bookkeeping and its demotions, the base fence, the position
-- history (GetObservedVelocity), the windows a state request reads. Players: unchanged. The validator runs on fakes (its
-- own copy of the switch: the config is frozen; SetBotFastPath sets it).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MovementValidator = require(Services.MovementValidationService.MovementValidator)
local ValidationConfig = require(Services.SecurityService.ValidationConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local V = ValidationConfig.Movement
local SQUID_V = ValidationConfig.Squid
local MOVEMENT = PlayerConfig.Movement
local TICK = 1 / 30
local ID = 9
local Y = 3

type Report = { Category: string, Severity: MovementValidator.Severity, Detail: string }
type Step = { Demote: number?, Correction: Vector3?, Reason: string? }
type SampleOptions = { Relation: string?, FriendlyNear: boolean? }

-- the speed limit a KidGround combatant is judged against, and one sample's teleport budget
local SPEED_LIMIT = MOVEMENT.Run.TopSpeed * V.SpeedTolerance + V.SpeedSlack
local FASTEST = math.max(MOVEMENT.Swim.TopSpeed, MOVEMENT.Run.TopSpeed, MOVEMENT.DrySquid.TopSpeed)
local TELEPORT_BUDGET = FASTEST * V.SpeedTolerance * TICK + V.TeleportSlack
local FAST = SPEED_LIMIT * 1.5 -- over the speed limit, inside one sample's teleport budget (checked below)
local WALK = MOVEMENT.Run.TopSpeed * 0.5

local function sample(time: number, options: SampleOptions?): MovementValidator.Sample
	local o: SampleOptions = options or {}
	return {
		Grounded = true,
		OwnerId = 0,
		Relation = (o.Relation or "Neutral") :: any,
		Normal = Vector3.yAxis,
		Part = nil,
		Height = 0,
		Time = time,
		FriendlyNear = o.FriendlyNear,
	}
end

-- A validator with the fast path `fast`; `bot`: ID is server-driven.
local function newValidator(fast: boolean, bot: boolean): (MovementValidator.Validator, { Report })
	local reports: { Report } = {}
	local validator = MovementValidator.new(function(_id: number, category: string, severity: MovementValidator.Severity, detail: string)
		table.insert(reports, { Category = category, Severity = severity, Detail = detail })
	end)
	validator:SetBotFastPath(fast)
	if bot then
		validator:SetServerDriven(ID, true, 0)
	end
	return validator, reports
end

-- Moves along +X at `speed` (studs/s) for `seconds` in `state` from `start` at `time`, never applying a correction.
-- Returns every sample's result, the last position and the time.
local function run(
	validator: MovementValidator.Validator,
	state: number,
	speed: number,
	seconds: number,
	start: Vector3,
	time: number,
	options: SampleOptions?
): ({ Step }, Vector3, number)
	local steps: { Step } = {}
	local position = start
	for _ = 1, math.floor(seconds / TICK + 0.5) do
		time += TICK
		position += Vector3.new(speed * TICK, 0, 0)
		local demote, correction, reason = validator:Observe(ID, time, position, sample(time, options), state)
		table.insert(steps, { Demote = demote, Correction = correction, Reason = reason })
	end
	return steps, position, time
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

local function trackOf(validator: MovementValidator.Validator): any
	return (validator :: any)._tracks[ID]
end

local function sourceOf(instance: Instance): string?
	local ok, source = pcall(function(): any
		return (instance :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil
end

return function(t: TestKit.Context)
	t.describe("the bot validation fast path (round 8b)", function()
		-- (audit 2026-11-14, round 8b: the bot validation fast path) on since the round 8b A/B (row R8-9); false is the rollback
		t.it("is on; a validator copies the switch; SetBotFastPath sets it and nil restores it; the service wires it", function()
			t.expect(V.BotFastPath).toBe(true)
			local validator: any = MovementValidator.new(function() end)
			t.expect(validator._botFastPath).toBe(true)
			validator:SetBotFastPath(false)
			t.expect(validator._botFastPath).toBe(false)
			validator:SetBotFastPath(nil)
			t.expect(validator._botFastPath).toBe(true)
			local service = Services:FindFirstChild("MovementValidationService")
			local source = if service ~= nil then sourceOf(service) else nil
			if source ~= nil then -- readable from Edit-mode runs only
				t.expect(string.find(source, "function MovementValidationService:SetBotFastPath(on: boolean?)", 1, true) ~= nil).toBe(true)
				t.expect(string.find(source, "validator:SetBotFastPath(on)", 1, true) ~= nil).toBe(true)
			end
		end)

		t.it("a bot too fast for its envelope: judged off (Movement.Speed, as today), skipped on; the same history and velocity", function()
			t.expect(FAST * TICK < TELEPORT_BUDGET).toBe(true) -- the run is a speed case, never a teleport
			local off, offReports = newValidator(false, true)
			local on, onReports = newValidator(true, true)
			local offSteps = run(off, Id.KidGround, FAST, 2, Vector3.new(0, Y, 0), 0)
			local onSteps = run(on, Id.KidGround, FAST, 2, Vector3.new(0, Y, 0), 0)
			t.expect(count(offReports, "Movement.Speed") > 0).toBe(true)
			t.expect(count(offReports, "Movement.Teleport")).toBe(0)
			t.expect(#onReports).toBe(0)
			for index, step in offSteps do -- a bot is never pulled back for speed, either way
				t.expect(step.Correction).toBeNil()
				t.expect(onSteps[index].Correction).toBeNil()
			end
			t.expect(#trackOf(on).Points).toBe(#trackOf(off).Points)
			t.expect(on:GetObservedVelocity(ID)).toBe(off:GetObservedVelocity(ID))
			t.expect(on:GetValidatedPosition(ID)).toBe(off:GetValidatedPosition(ID))
			t.expect(trackOf(on).SpeedStrikes).toBe(0) -- the speed bookkeeping does not run
		end)

		t.it("the base fence puts a bot back out the same way on and off (the correction, its target, BaseField)", function()
			local results: { { Step } } = {}
			for _, fast in { false, true } do
				local validator = newValidator(fast, true)
				validator:SetFence(function(_id: number, position: Vector3): boolean
					return position.X > 10
				end)
				local steps = run(validator, Id.KidGround, WALK, 3, Vector3.new(0, Y, 0), 0)
				table.insert(results, steps)
			end
			local offSteps, onSteps = results[1], results[2]
			local fenced = 0
			for index, step in offSteps do
				local other = onSteps[index]
				t.expect(other.Correction).toBe(step.Correction)
				t.expect(other.Reason).toBe(step.Reason)
				if step.Reason == "BaseField" then
					fenced += 1
					t.expect((step.Correction :: Vector3).X <= 10).toBe(true)
				end
			end
			t.expect(fenced > 0).toBe(true)
		end)

		t.it("the ink demotions are the same on and off: a swimming squid with no friendly ink, a kid on enemy ink", function()
			local cases: { { State: number, Options: SampleOptions, Target: number } } = {
				{ State = Id.SquidSwimming, Options = { Relation = "Neutral", FriendlyNear = false }, Target = Id.SquidDry },
				{ State = Id.KidGround, Options = { Relation = "Hostile" }, Target = Id.KidEnemyInk },
			}
			for _, case in cases do
				local off = newValidator(false, true)
				local on = newValidator(true, true)
				local seconds = SQUID_V.StateTimeout + 1
				local offSteps = run(off, case.State, WALK * 0.5, seconds, Vector3.new(0, Y, 0), 0, case.Options)
				local onSteps = run(on, case.State, WALK * 0.5, seconds, Vector3.new(0, Y, 0), 0, case.Options)
				local demoted = 0
				for index, step in offSteps do
					t.expect(onSteps[index].Demote).toBe(step.Demote)
					if step.Demote ~= nil then
						demoted += 1
						t.expect(step.Demote).toBe(case.Target)
					end
				end
				t.expect(demoted > 0).toBe(true)
			end
		end)

		t.it("a player is judged exactly the same with the switch on (the same reports and corrections)", function()
			local off, offReports = newValidator(false, false)
			local on, onReports = newValidator(true, false)
			local offSteps = run(off, Id.KidGround, FAST, 3, Vector3.new(0, Y, 0), 0)
			local onSteps = run(on, Id.KidGround, FAST, 3, Vector3.new(0, Y, 0), 0)
			t.expect(count(offReports, "Movement.Speed") > 0).toBe(true)
			t.expect(#onReports).toBe(#offReports)
			for index, report in offReports do
				t.expect(onReports[index].Category).toBe(report.Category)
				t.expect(onReports[index].Detail).toBe(report.Detail)
			end
			for index, step in offSteps do
				t.expect(onSteps[index].Correction).toBe(step.Correction)
			end
		end)

		t.it("a bot's state requests get the same answers on and off (the support windows and the fall timing they read)", function()
			local results: { { any } } = {}
			for _, fast in { false, true } do
				local validator = newValidator(fast, true)
				local _, _, time = run(validator, Id.SquidSwimming, WALK, 1, Vector3.new(0, Y, 0), 0, { Relation = "Friendly" })
				local answers: { any } = {}
				for _, requested in { Id.SquidSwimming, Id.KidGround, Id.SquidWallSwimming } do
					local ok, why = validator:ValidateStateRequest(ID, requested, sample(time, { Relation = "Neutral" }), time + 0.1)
					table.insert(answers, { Ok = ok, Why = why or "" })
				end
				-- in the air: a grounded request reads the observed fall (GetObservedVelocity over the kept history)
				local air = sample(time + 1)
				air.Grounded = false
				air.Height = 3
				local okAir, whyAir = validator:ValidateStateRequest(ID, Id.KidGround, air, time + 1)
				table.insert(answers, { Ok = okAir, Why = whyAir or "" })
				table.insert(results, answers)
			end
			t.expect(results[2]).toEqual(results[1])
		end)

		t.it("a scripted state resets a bot's history the same way on and off", function()
			for _, fast in { false, true } do
				local validator = newValidator(fast, true)
				local _, position, time = run(validator, Id.KidGround, WALK, 1, Vector3.new(0, Y, 0), 0)
				t.expect(#trackOf(validator).Points > 1).toBe(true)
				run(validator, Id.SuperJumpTravel, WALK, 0.5, position, time)
				t.expect(#trackOf(validator).Points).toBe(1)
			end
		end)
	end)
end
