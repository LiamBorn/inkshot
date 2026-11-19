--!strict
--[[
	Lag stalls and sustained over-speed (2026-10-12, live fix; reference/live_fix_movement/CHANGES.md).
	A replication stall of 1-3 s (the root frozen on the server while the client moves on, then the motion released
	at once) is neither pulled back nor reported, and a carried flag stays with its carrier; genuine teleports, idle
	hops past the old allowance, stalls past MaxStall and steady speed hacks are still pulled back and drop the flag.
	The flag rule mirrors ObjectiveService.evaluate: the carrier's position is GetValidatedPosition while trusted (nil
	otherwise) and the flag drops when ShouldDropCarried. Synthetic 30 Hz samples, no Instances.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local FlagRules = require(ServerScriptService.Server.Services.ObjectiveService.FlagRules) -- (audit 2026-11-13, round 4: shared#37) server only
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local MovementValidator = require(ServerScriptService.Server.Services.MovementValidationService.MovementValidator)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local V = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement -- (audit 2026-11-12, D4 / shared#3) server only
local SECURITY = SecurityConfig.Validation.Movement
local RUN = PlayerConfig.Movement.Run.TopSpeed
local SWIM = PlayerConfig.Movement.Swim.TopSpeed
local TICK = 1 / 30
local ID = 7
local HOME1 = Vector3.new(0, 0, -60) -- the carrier's own base (team 1)
local HOME2 = Vector3.new(0, 0, 60) -- the enemy flag (team 2)
local TOWARD_HOME = -Vector3.zAxis
local SETTINGS = { TouchRadius = 5, TouchHeight = 8, ReturnTime = 15, PickupCooldown = 1.5 }

type Report = { Id: number, Category: string, Severity: MovementValidator.Severity, Detail: string }

type World = {
	Validator: MovementValidator.Validator,
	Reports: { Report },
	Rules: FlagRules.FlagRules,
	Time: number,
	Position: Vector3, -- the client's root (moved back by a pull-back, like the service does)
	PullBacks: number,
	Drops: { string }, -- drop reasons
}

local function newWorld(start: Vector3): World
	local reports: { Report } = {}
	local validator = MovementValidator.new(function(id: number, category: string, severity: MovementValidator.Severity, detail: string)
		table.insert(reports, { Id = id, Category = category, Severity = severity, Detail = detail })
	end)
	local rules = FlagRules.new(SETTINGS :: any)
	rules:AddFlag("Flag1", 1, HOME1)
	rules:AddFlag("Flag2", 2, HOME2)
	return { Validator = validator, Reports = reports, Rules = rules, Time = 0, Position = start, PullBacks = 0, Drops = {} }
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

--[[
	One 30 Hz server tick: the sample at `position` (the client's root as the server sees it), the pull-back applied
	like MovementValidationService does, then ObjectiveService.evaluate for the carrier (team 1). Returns the pull-back.
]]
local function tick(world: World, position: Vector3, state: number, friendly: boolean?): Vector3?
	world.Time += TICK
	local now = world.Time
	local sample: MovementValidator.Sample = {
		Grounded = true,
		OwnerId = 0,
		Relation = if friendly == true then "Friendly" else "Neutral",
		Normal = Vector3.yAxis,
		Part = nil,
		Height = 0,
		Time = now,
	}
	local validator = world.Validator
	local _, pullBack = validator:Observe(ID, now, position, sample, state)
	if pullBack ~= nil then
		world.PullBacks += 1
	end
	world.Position = pullBack or position
	if world.Rules:GetCarried(ID) ~= nil and validator:ShouldDropCarried(ID, now) then
		for _, event in world.Rules:Drop(ID, nil, now, "Unverified", nil) do
			local data = (event :: any).Data
			table.insert(world.Drops, tostring(if data ~= nil then data.Reason else nil))
		end
	end
	local trusted = if validator:IsTrusted(ID, now) then validator:GetValidatedPosition(ID) else nil
	world.Rules:Step(now, { { Id = ID, TeamId = 1, Position = trusted, Alive = true, CanCarry = true } })
	return pullBack
end

-- Moves the root along `direction` at `speed` for `seconds`; returns the first pull-back (nil = none).
local function move(world: World, direction: Vector3, speed: number, seconds: number, state: number, friendly: boolean?): Vector3?
	local first: Vector3? = nil
	for _ = 1, math.floor(seconds / TICK + 0.5) do
		local pullBack = tick(world, world.Position + direction * (speed * TICK), state, friendly)
		first = first or pullBack
	end
	return first
end

--[[
	A replication stall: the server keeps seeing the root where it froze for `seconds` while the client moves on
	along `direction` at `speed`; then the motion made meanwhile arrives at once. Returns the catch-up's pull-back.
]]
local function stall(world: World, direction: Vector3, speed: number, seconds: number, state: number, friendly: boolean?): Vector3?
	local frozen = world.Position
	local steps = math.floor(seconds / TICK + 0.5)
	for _ = 1, steps - 1 do
		tick(world, frozen, state, friendly)
	end
	return tick(world, frozen + direction * (speed * steps * TICK), state, friendly)
end

-- A carrier: takes the enemy flag at its base, then runs along `direction` (default: toward its base) for `seconds`.
local function carrier(seconds: number, direction: Vector3?): World
	local world = newWorld(HOME2)
	tick(world, HOME2, Id.KidGround)
	move(world, direction or TOWARD_HOME, RUN, seconds, Id.KidGround)
	return world
end

return function(t: TestKit.Context)
	t.describe("replication stalls (2026-10-12)", function()
		t.it("a 2 s stall then a plausible catch-up: no pull-back, no report, the carrier keeps the flag", function()
			local world = carrier(1, Vector3.xAxis) -- sideways: never reaches its base
			t.expect(world.Rules:GetCarried(ID)).toBe("Flag2")
			t.expect(stall(world, Vector3.xAxis, RUN, 2, Id.KidGround)).toBeNil()
			move(world, Vector3.xAxis, RUN, 2.5, Id.KidGround) -- past every window that holds the stall
			t.expect(world.PullBacks).toBe(0)
			t.expect(#world.Reports).toBe(0) -- the old 0.5 s window read the catch-up as 96 studs/s (Medium: flag dropped)
			t.expect(#world.Drops).toBe(0)
			t.expect(world.Rules:GetCarried(ID)).toBe("Flag2")
			t.expect(world.Validator:IsTrusted(ID, world.Time)).toBe(true)
			t.expect((world.Rules:GetFlag("Flag2") :: FlagRules.Flag).Position).toBe(world.Position)
		end)

		t.it("a swimmer's 3 s stall (141 studs at once) is accepted and only distrusted for DistrustSeconds", function()
			local world = newWorld(Vector3.zero)
			move(world, Vector3.xAxis, SWIM, 1, Id.SquidSwimming, true)
			t.expect(stall(world, Vector3.xAxis, SWIM, 3, Id.SquidSwimming, true)).toBeNil()
			t.expect(count(world.Reports, "Movement.Teleport")).toBe(0)
			-- past the TrustedStall allowance: no flag pickup or capture for a moment, but nothing drops
			t.expect(world.Validator:IsTrusted(ID, world.Time)).toBe(false)
			t.expect(world.Validator:ShouldDropCarried(ID, world.Time)).toBe(false)
			move(world, Vector3.xAxis, SWIM, SECURITY.DistrustSeconds + 0.2, Id.SquidSwimming, true)
			t.expect(world.PullBacks).toBe(0)
			t.expect(#world.Reports).toBe(0)
			t.expect(world.Validator:IsTrusted(ID, world.Time)).toBe(true)
			t.expect(V.MaxStall).toBeGreaterThan(2.9)
		end)

		t.it("a catch-up that lands on the enemy flag is not a pickup until the distrust ends", function()
			local world = newWorld(HOME2 + Vector3.new(0, 0, -150))
			move(world, Vector3.zAxis, SWIM, 0.5, Id.SquidSwimming, true)
			local frozen = world.Position
			for _ = 1, 74 do
				tick(world, frozen, Id.SquidSwimming, true)
			end
			t.expect(tick(world, HOME2, Id.SquidSwimming, true)).toBeNil() -- 126 studs after a 2.5 s stall
			t.expect((world.Rules:GetFlag("Flag2") :: FlagRules.Flag).Status).toBe("Home")
			for _ = 1, math.ceil(SECURITY.DistrustSeconds / TICK) + 1 do
				tick(world, HOME2, Id.KidGround)
			end
			t.expect(world.Rules:GetCarried(ID)).toBe("Flag2")
		end)

		t.it("an instant 200-stud jump is still pulled back (High) and drops a carried flag", function()
			local world = carrier(1)
			local before = world.Position
			t.expect(tick(world, before + TOWARD_HOME * 200, Id.KidGround)).toBe(before)
			t.expect(count(world.Reports, "Movement.Teleport")).toBe(1)
			t.expect(world.Reports[#world.Reports].Severity).toBe("High")
			t.expect(world.Drops).toEqual({ "Unverified" })
			t.expect(world.Rules:GetCarried(ID)).toBeNil()
		end)

		t.it("a root that stood still keeps the TrustedStall allowance: an idle hop past it is pulled back", function()
			local world = newWorld(HOME2)
			for _ = 1, 91 do
				tick(world, HOME2, Id.KidGround) -- takes the flag, then stands 3 s
			end
			t.expect(world.Rules:GetCarried(ID)).toBe("Flag2")
			t.expect(tick(world, HOME2 + TOWARD_HOME * 100, Id.KidGround)).toBe(HOME2)
			t.expect(count(world.Reports, "Movement.Teleport")).toBe(1)
			t.expect(world.Rules:GetCarried(ID)).toBeNil()
		end)

		t.it("a stall longer than MaxStall is still pulled back", function()
			local world = newWorld(Vector3.zero)
			move(world, Vector3.xAxis, SWIM, 1, Id.SquidSwimming, true)
			local before = world.Position
			t.expect(stall(world, Vector3.xAxis, SWIM, V.MaxStall + 2, Id.SquidSwimming, true)).toBe(before)
			t.expect(count(world.Reports, "Movement.Teleport")).toBe(1)
		end)

		t.it("one Medium speed report distrusts a carrier but keeps the flag; a second within DropRepeatWindow drops it", function()
			local world = carrier(1)
			-- a burst: two 17-stud ticks (inside the one-tick teleport allowance), over twice the run envelope
			for _ = 1, 2 do
				tick(world, world.Position + TOWARD_HOME * 17, Id.KidGround)
			end
			t.expect(count(world.Reports, "Movement.Speed")).toBe(1)
			t.expect(world.Reports[#world.Reports].Severity).toBe("Medium")
			t.expect(world.Validator:IsTrusted(ID, world.Time)).toBe(false)
			t.expect(world.Rules:GetCarried(ID)).toBe("Flag2")
			move(world, TOWARD_HOME, RUN, 0.6, Id.KidGround)
			t.expect(count(world.Reports, "Movement.Speed")).toBe(1)
			t.expect(world.Rules:GetCarried(ID)).toBe("Flag2")
			for _ = 1, 2 do
				tick(world, world.Position + TOWARD_HOME * 17, Id.KidGround)
			end
			t.expect(count(world.Reports, "Movement.Speed")).toBe(2)
			t.expect(world.Drops).toEqual({ "Unverified" })
			t.expect(world.Rules:GetCarried(ID)).toBeNil()
			t.expect(V.DropRepeatWindow).toBeGreaterThan(1)
		end)
	end)

	t.describe("sustained over-speed (2026-10-12)", function()
		t.it("a steady 1.5x run speed for 3 s is pulled back (no teleport) and drops a carried flag", function()
			local world = carrier(1)
			local pulled = move(world, TOWARD_HOME, RUN * 1.5, 3, Id.KidGround)
			t.expect(pulled).never.toBeNil()
			t.expect(count(world.Reports, "Movement.Speed")).toBeGreaterThan(0)
			t.expect(count(world.Reports, "Movement.Teleport")).toBe(0)
			t.expect(world.PullBacks).toBe(1)
			t.expect(world.Drops).toEqual({ "Unverified" })
			t.expect(world.Rules:GetCarried(ID)).toBeNil()
		end)

		t.it("kid form at swim speed off its ink is pulled back; on its own ink it is not (an unconfirmed squid)", function()
			local off = newWorld(Vector3.zero)
			t.expect(move(off, Vector3.xAxis, SWIM, 2.5, Id.KidGround)).never.toBeNil()
			local on = newWorld(Vector3.zero)
			t.expect(move(on, Vector3.xAxis, SWIM, 3, Id.KidGround, true)).toBeNil()
			t.expect(count(on.Reports, "Movement.Teleport")).toBe(0)
		end)

		t.it("swimming at full speed, a 2 s stall catch-up and bots are never pulled back", function()
			local world = newWorld(Vector3.zero)
			move(world, Vector3.xAxis, SWIM, 2, Id.SquidSwimming, true)
			stall(world, Vector3.xAxis, SWIM, 2, Id.SquidSwimming, true)
			move(world, Vector3.xAxis, SWIM, 2.5, Id.SquidSwimming, true)
			t.expect(world.PullBacks).toBe(0)
			t.expect(#world.Reports).toBe(0)
			local bot = newWorld(Vector3.zero)
			bot.Validator:SetServerDriven(ID, true, 0)
			move(bot, Vector3.xAxis, RUN * 1.5, 3, Id.KidGround)
			t.expect(bot.PullBacks).toBe(0)
		end)
	end)
end
