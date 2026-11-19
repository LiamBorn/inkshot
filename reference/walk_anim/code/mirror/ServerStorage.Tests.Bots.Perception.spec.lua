--!strict
-- Perception: awareness by difficulty, line of sight, swim concealment, stickiness, time-based
-- see/lose timers (Q9) and the fair "last seen position" belief (INKWAVE bots.js:317-350).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Bots = ServerScriptService:WaitForChild("Server"):WaitForChild("Bots")
local Perception = (require :: any)(Bots:WaitForChild("Perception"))

local P = BotConfig.Perception
local FRESH = BotConfig.Difficulties.Fresh

local function enemy(id: number, x: number, z: number, submerged: boolean?, velocity: Vector3?): any
	return {
		Id = id,
		Feet = Vector3.new(x, 0, z),
		Velocity = velocity or Vector3.zero,
		Squid = submerged == true,
		Submerged = submerged == true,
		Alive = true,
	}
end

local function clearSight(_from: Vector3, _to: Vector3): boolean
	return true
end

-- A wall on the plane x = wallX blocks every ray that crosses it.
local function wallAt(wallX: number): (Vector3, Vector3) -> boolean
	return function(from: Vector3, to: Vector3): boolean
		return not ((from.X - wallX) * (to.X - wallX) < 0)
	end
end

local function lookupOf(list: { any }): (number) -> any
	return function(id: number): any
		for _, candidate in list do
			if candidate.Id == id then
				return candidate
			end
		end
		return nil
	end
end

return function(t: TestKit.Context)
	local origin = Vector3.zero

	t.it("notices enemies only within the difficulty's awareness radius", function()
		for _, name in BotConfig.DifficultyOrder do
			local profile = BotConfig.Difficulties[name]
			local inside = enemy(2, profile.Awareness - 1, 0)
			local outside = enemy(3, profile.Awareness + 1, 0)
			t.expect(Perception.Noticeable(profile, origin, inside)).never.toBeNil()
			t.expect(Perception.Noticeable(profile, origin, outside)).toBeNil()
		end
		t.expect(BotConfig.Difficulties.Chill.Awareness < BotConfig.Difficulties.Fierce.Awareness).toBe(true)
	end)

	t.it("hides enemies swimming in their ink unless close or fast", function()
		local far = enemy(2, 30, 0, true)
		t.expect(Perception.Noticeable(FRESH, origin, far)).toBeNil()
		local close = enemy(3, P.SwimHiddenBeyond - 1, 0, true)
		t.expect(Perception.Noticeable(FRESH, origin, close)).never.toBeNil()
		local fast = enemy(4, 30, 0, true, Vector3.new(P.SwimFastSpeed + 1, 0, 0))
		t.expect(Perception.Noticeable(FRESH, origin, fast)).never.toBeNil()
		local fastButFar = enemy(5, P.SwimFastDistance + 4, 0, true, Vector3.new(40, 0, 0))
		t.expect(Perception.Noticeable(FRESH, origin, fastButFar)).toBeNil()
	end)

	t.it("needs line of sight and prefers the nearest, with stickiness for the current target", function()
		local state = Perception.new()
		local rng = Random.new(1)
		local near = enemy(2, 20, 0)
		local behindWall = enemy(3, -10, 0)
		local list = { near, behindWall }
		-- The wall at x = -5 hides the closer enemy (-10); the one at +20 is picked.
		t.expect(Perception.Think(state, FRESH, origin, list, wallAt(-5), lookupOf(list), 0, rng)).toBe(true)
		t.expect(state.TargetId).toBe(2)
		-- A newcomer slightly closer than the current target does not steal it (4 m stickiness)...
		local newcomer = enemy(4, 0, 12)
		local list2 = { near, newcomer }
		near.Feet = Vector3.new(24, 0, 0)
		t.expect(Perception.Think(state, FRESH, origin, list2, clearSight, lookupOf(list2), 0.2, rng)).toBe(false)
		t.expect(state.TargetId).toBe(2)
		-- ...but a much closer one does.
		newcomer.Feet = Vector3.new(0, 0, 4)
		t.expect(Perception.Think(state, FRESH, origin, list2, clearSight, lookupOf(list2), 0.4, rng)).toBe(true)
		t.expect(state.TargetId).toBe(4)
	end)

	t.it("waits the reaction time before the first shot", function()
		local state = Perception.new()
		local list = { enemy(2, 20, 0) }
		Perception.Think(state, FRESH, origin, list, clearSight, lookupOf(list), 5, Random.new(9))
		t.expect(state.Reaction >= 0.7 * FRESH.Reaction and state.Reaction <= 1.3 * FRESH.Reaction).toBe(true)
		t.expect(Perception.ReactionReady(state, 5)).toBe(state.ReadyAt <= 5)
		t.expect(Perception.ReactionReady(state, 5 + state.Reaction)).toBe(true)
	end)

	t.it("keeps an unseen target visible for SeeMemory and drops it after LoseAfter (seconds, any tick rate)", function()
		for _, interval in { 0.1, 0.2, 0.3 } do
			local state = Perception.new()
			local rng = Random.new(2)
			local target = enemy(2, 20, 0)
			local list = { target }
			Perception.Think(state, FRESH, origin, list, clearSight, lookupOf(list), 0, rng)
			local lostAt: number? = nil
			local invisibleAt: number? = nil
			local now = 0
			while now < 6 do
				now += interval
				Perception.Think(state, FRESH, origin, list, wallAt(10), lookupOf(list), now, rng)
				if invisibleAt == nil and not Perception.IsVisible(state, now) then
					invisibleAt = now
				end
				if lostAt == nil and state.TargetId == nil then
					lostAt = now
				end
			end
			t.expect(invisibleAt).never.toBeNil()
			t.expect(lostAt).never.toBeNil()
			t.expect(math.abs((invisibleAt :: number) - P.SeeMemory) <= interval + 1e-9).toBe(true)
			-- Lost once more than LoseAfter has passed since the first unseen tick.
			t.expect(math.abs((lostAt :: number) - (interval + P.LoseAfter)) <= interval + 1e-9).toBe(true)
		end
	end)

	t.it("believes the last seen position of a hidden target, never its true position", function()
		local state = Perception.new()
		local rng = Random.new(3)
		local target = enemy(2, 20, 0, false, Vector3.new(0, 0, 10))
		local list = { target }
		Perception.Think(state, FRESH, origin, list, clearSight, lookupOf(list), 0, rng)
		local feet = Perception.Believed(state, lookupOf(list), 0)
		t.expect(feet).toEqual(Vector3.new(20, 0, 0))
		-- It walks behind a wall and far away.
		target.Feet = Vector3.new(20, 0, 60)
		Perception.Think(state, FRESH, origin, list, wallAt(10), lookupOf(list), 0.2, rng)
		local believed = Perception.Believed(state, lookupOf(list), 0.2) :: Vector3
		-- Last seen (20, 0, 0) + velocity (0, 0, 10) x 0.2 s of extrapolation.
		t.expect((believed - Vector3.new(20, 0, 2)).Magnitude < 1e-4).toBe(true)
		local later = Perception.Believed(state, lookupOf(list), 3) :: Vector3
		t.expect(later.Z).toBeCloseTo(10 * P.ExtrapolateMax, 1e-4)
	end)

	t.it("drops dead targets at once and far ones on a tick without sightings", function()
		local state = Perception.new()
		local rng = Random.new(4)
		local target = enemy(2, 20, 0)
		local list = { target }
		Perception.Think(state, FRESH, origin, list, clearSight, lookupOf(list), 0, rng)
		target.Alive = false
		Perception.Validate(state, lookupOf(list))
		t.expect(state.TargetId).toBeNil()
		target.Alive = true
		Perception.Think(state, FRESH, origin, list, clearSight, lookupOf(list), 1, rng)
		t.expect(state.TargetId).toBe(2)
		target.Feet = Vector3.new(FRESH.Awareness + P.DropBeyondAwareness + 1, 0, 0)
		Perception.Think(state, FRESH, origin, list, clearSight, lookupOf(list), 1.2, rng)
		t.expect(state.TargetId).toBeNil()
	end)
end
