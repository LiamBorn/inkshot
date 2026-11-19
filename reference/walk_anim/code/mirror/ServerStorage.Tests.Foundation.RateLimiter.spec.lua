--!strict
-- Tests for Shared/Utilities/RateLimiter (Chat 01). Deterministic: every limiter uses a fake clock.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RateLimiter = require(ReplicatedStorage.Shared.Utilities.RateLimiter)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Clock = { now: number, read: () -> number }

local function fakeClock(start: number?): Clock
	local clock = { now = start or 100 } :: any
	clock.read = function(): number
		return clock.now
	end
	return clock
end

return function(t: TestKit.Context)
	t.describe("token bucket", function()
		t.it("allows a full burst, then rejects", function()
			local clock = fakeClock()
			local limiter = RateLimiter.new(3, 1, clock.read)
			t.expect(limiter:Consume("k")).toBe(true)
			t.expect(limiter:Consume("k")).toBe(true)
			t.expect(limiter:Consume("k")).toBe(true)
			t.expect(limiter:Consume("k")).toBe(false)
			t.expect(limiter:Consume("k")).toBe(false)
		end)

		t.it("refills continuously at PerSecond", function()
			local clock = fakeClock()
			local limiter = RateLimiter.new(2, 2, clock.read)
			t.expect(limiter:Consume("k")).toBe(true)
			t.expect(limiter:Consume("k")).toBe(true)
			t.expect(limiter:Consume("k")).toBe(false)
			clock.now += 0.25 -- half a token
			t.expect(limiter:Consume("k")).toBe(false)
			clock.now += 0.25 -- one token in total (the failed attempt spent nothing)
			t.expect(limiter:Consume("k")).toBe(true)
			t.expect(limiter:Consume("k")).toBe(false)
			clock.now += 1 -- two tokens
			t.expect(limiter:GetTokens("k")).toBeCloseTo(2)
		end)

		t.it("never holds more than the burst", function()
			local clock = fakeClock()
			local limiter = RateLimiter.new(2, 10, clock.read)
			limiter:Consume("k")
			clock.now += 1000
			t.expect(limiter:GetTokens("k")).toBe(2)
			t.expect(limiter:Consume("k")).toBe(true)
			t.expect(limiter:Consume("k")).toBe(true)
			t.expect(limiter:Consume("k")).toBe(false)
		end)

		t.it("honours exact refill boundaries despite floating-point drift", function()
			local clock = fakeClock()
			-- RequestPaintSnapshot's limit: burst 2, 0.2/s -> one token every 5 s.
			local limiter = RateLimiter.new(2, 0.2, clock.read)
			t.expect(limiter:Consume("k")).toBe(true)
			t.expect(limiter:Consume("k")).toBe(true)
			for _ = 1, 50 do
				clock.now += 0.1
				if clock.now < 104.95 then
					t.expect(limiter:Consume("k")).toBe(false)
				end
			end
			t.expect(limiter:Consume("k")).toBe(true)
			t.expect(limiter:Consume("k")).toBe(false)
		end)

		t.it("supports costs", function()
			local clock = fakeClock()
			local limiter = RateLimiter.new(5, 1, clock.read)
			t.expect(limiter:Consume("k", 3)).toBe(true)
			t.expect(limiter:Consume("k", 3)).toBe(false)
			t.expect(limiter:GetTokens("k")).toBe(2)
			t.expect(limiter:Consume("k", 2)).toBe(true)
			t.expect(limiter:Consume("k", 0)).toBe(true)
			t.expect(limiter:Consume("other", 6)).toBe(false)
			t.expect(limiter:GetTokens("other")).toBe(5)
		end)

		t.it("keeps keys independent", function()
			local clock = fakeClock()
			local limiter = RateLimiter.new(1, 1, clock.read)
			local playerA, playerB = {}, {}
			t.expect(limiter:Consume(playerA)).toBe(true)
			t.expect(limiter:Consume(playerA)).toBe(false)
			t.expect(limiter:Consume(playerB)).toBe(true)
			t.expect(limiter:Consume(42)).toBe(true)
		end)

		t.it("forgets keys with Reset and Clear", function()
			local clock = fakeClock()
			local limiter = RateLimiter.new(1, 0, clock.read)
			limiter:Consume("a")
			limiter:Consume("b")
			limiter:Reset("a")
			t.expect(limiter:Consume("a")).toBe(true)
			t.expect(limiter:Consume("b")).toBe(false)
			limiter:Clear()
			t.expect(limiter:Consume("b")).toBe(true)
		end)

		t.it("treats PerSecond = 0 as a fixed budget", function()
			local clock = fakeClock()
			local limiter = RateLimiter.new(2, 0, clock.read)
			limiter:Consume("k")
			limiter:Consume("k")
			clock.now += 1e6
			t.expect(limiter:Consume("k")).toBe(false)
		end)

		t.it("adds no tokens while the clock runs backwards", function()
			local clock = fakeClock(50)
			local limiter = RateLimiter.new(1, 1, clock.read)
			t.expect(limiter:Consume("k")).toBe(true)
			clock.now = 40
			t.expect(limiter:Consume("k")).toBe(false)
			clock.now = 50.5
			t.expect(limiter:Consume("k")).toBe(false)
			clock.now = 51
			t.expect(limiter:Consume("k")).toBe(true)
		end)

		t.it("exposes its configuration", function()
			local limiter = RateLimiter.new(4, 2.5)
			t.expect(limiter.Burst).toBe(4)
			t.expect(limiter.PerSecond).toBe(2.5)
		end)

		t.it("uses os.clock by default", function()
			local limiter = RateLimiter.new(1, 0.001)
			t.expect(limiter:Consume("k")).toBe(true)
			t.expect(limiter:Consume("k")).toBe(false)
		end)
	end)

	t.describe("validation", function()
		t.it("rejects bad constructor arguments", function()
			t.expect(function()
				RateLimiter.new(0, 1)
			end).toThrow("burst must be a finite number > 0")
			t.expect(function()
				RateLimiter.new(0 / 0, 1)
			end).toThrow("burst must be")
			t.expect(function()
				RateLimiter.new(1, -1)
			end).toThrow("perSecond must be a finite number >= 0")
			t.expect(function()
				RateLimiter.new(1, math.huge)
			end).toThrow("perSecond must be")
			t.expect(function()
				RateLimiter.new(1, 1, 5 :: any)
			end).toThrow("clock must be a function")
		end)

		t.it("rejects nil keys and bad costs", function()
			local limiter = RateLimiter.new(1, 1)
			t.expect(function()
				limiter:Consume(nil)
			end).toThrow("key must not be nil")
			t.expect(function()
				limiter:Consume("k", -1)
			end).toThrow("cost must be a finite number >= 0")
			t.expect(function()
				limiter:Consume("k", 0 / 0)
			end).toThrow("cost must be")
		end)
	end)
end
