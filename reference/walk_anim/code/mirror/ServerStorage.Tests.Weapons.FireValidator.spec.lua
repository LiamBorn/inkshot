--!strict
-- FireValidator specs: sequence, clock skew, fire rate (spacing + arrival budget) and view delay.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local FireValidator =
	(require :: any)(ServerScriptService:WaitForChild("Server"):WaitForChild("Services"):WaitForChild("WeaponService"):WaitForChild("FireValidator"))

local INTERVAL = WeaponData.Require("InkAK").FireInterval
local VALIDATION = WeaponData.Framework.Validation

return function(t: TestKit.Context)
	t.describe("sequence", function()
		t.it("accepts strictly increasing Seqs and flags gaps as non-contiguous", function()
			local entry = FireValidator.newEntry()
			local ok, reason, contiguous = FireValidator.CheckSequence(entry, "Fire", 1)
			t.expect(ok).toBe(true)
			t.expect(reason).toBeNil()
			t.expect(contiguous).toBe(true)
			ok, reason, contiguous = FireValidator.CheckSequence(entry, "Fire", 2)
			t.expect(contiguous).toBe(true)
			ok, reason, contiguous = FireValidator.CheckSequence(entry, "Fire", 7)
			t.expect(ok).toBe(true)
			t.expect(contiguous).toBe(false)
		end)

		t.it("drops duplicates, replays and huge jumps; streams are independent", function()
			local entry = FireValidator.newEntry()
			FireValidator.CheckSequence(entry, "Fire", 5)
			t.expect(select(2, FireValidator.CheckSequence(entry, "Fire", 5))).toBe("Duplicate")
			t.expect(select(2, FireValidator.CheckSequence(entry, "Fire", 3))).toBe("Duplicate")
			t.expect(select(2, FireValidator.CheckSequence(entry, "Fire", 5 + NetworkConfig.MaxSequenceJump + 1))).toBe("SequenceJump")
			t.expect((FireValidator.CheckSequence(entry, "Action", 1))).toBe(true)
			t.expect((FireValidator.CheckSequence(entry, "Fire", 6))).toBe(true)
		end)
	end)

	t.describe("clock", function()
		t.it("rejects ClientTimes outside the skew window or too far in the future", function()
			local now = 1000
			t.expect((FireValidator.CheckClock(now - 0.2, now))).toBe(true)
			t.expect((FireValidator.CheckClock(now - NetworkConfig.MaxClientTimeSkew - 0.01, now))).toBe(false)
			t.expect((FireValidator.CheckClock(now + VALIDATION.MaxFutureSkew - 0.01, now))).toBe(true)
			t.expect((FireValidator.CheckClock(now + VALIDATION.MaxFutureSkew + 0.01, now))).toBe(false)
			t.expect((FireValidator.CheckClock(0 / 0, now))).toBe(false)
		end)

		t.it("rewinds victims by the measured latency plus interpolation, capped", function()
			t.expect(FireValidator.ViewDelay(99.9, 100)).toBeCloseTo(0.1 + VALIDATION.InterpolationDelay, 1e-5)
			t.expect(FireValidator.ViewDelay(99, 100)).toBe(NetworkConfig.MaxLagCompensation)
			t.expect(FireValidator.ViewDelay(100.2, 100)).toBe(0)
		end)
	end)

	t.describe("rate", function()
		local function fire(entry: any, clientTime: number, now: number): boolean
			local ok = FireValidator.CheckRate(entry, clientTime, now, INTERVAL)
			if ok then
				FireValidator.CommitShot(entry, clientTime, now, INTERVAL)
			end
			return ok
		end

		t.it("accepts a steady 10 shots/s stream with network jitter", function()
			local entry = FireValidator.newEntry()
			local rng = Random.new(11)
			local accepted = 0
			for shot = 0, 99 do
				local clientTime = 50 + shot * INTERVAL
				local arrival = clientTime + 0.08 + rng:NextNumber() * 0.06 -- 80..140 ms latency
				if fire(entry, clientTime, arrival) then
					accepted += 1
				end
			end
			t.expect(accepted).toBe(100)
		end)

		t.it("rejects a shot closer than one interval to the previous one (cooldown)", function()
			local entry = FireValidator.newEntry()
			t.expect(fire(entry, 10, 10.05)).toBe(true)
			t.expect(fire(entry, 10 + INTERVAL * 0.5, 10.1)).toBe(false)
			t.expect(fire(entry, 10 + INTERVAL, 10.15)).toBe(true)
		end)

		t.it("lets a network-bunched burst through but caps it at BurstShots + 1", function()
			local entry = FireValidator.newEntry()
			local now = 200
			local accepted = 0
			-- a client claiming 10 shots from the last second, all arriving at once
			for shot = 0, 9 do
				if fire(entry, now - 1 + shot * INTERVAL, now) then
					accepted += 1
				end
			end
			t.expect(accepted).toBe(VALIDATION.BurstShots + 1)
		end)

		t.it("holds a spammer with honest-looking ClientTimes to the real rate", function()
			local entry = FireValidator.newEntry()
			local accepted = 0
			local serverTime = 300
			local clientTime = 300
			-- 60 requests/s for 2 s, each claiming the next interval
			for _ = 1, 120 do
				serverTime += 1 / 60
				if fire(entry, clientTime, serverTime) then
					accepted += 1
					clientTime += INTERVAL
				end
			end
			t.expect(accepted).toBeLessThanOrEqual(math.floor(2 / INTERVAL) + VALIDATION.BurstShots + 1)
			t.expect(accepted).toBeGreaterThanOrEqual(math.floor(2 / INTERVAL) - 1)
		end)

		t.it("keeps sequences but forgets rate state on ResetRate", function()
			local entry = FireValidator.newEntry()
			FireValidator.CheckSequence(entry, "Fire", 3)
			fire(entry, 10, 10)
			FireValidator.ResetRate(entry)
			t.expect(entry.LastShotTime).toBeNil()
			t.expect(entry.LastSeq.Fire).toBe(3)
		end)

		-- Chat 28: a weapon swap (Gun Game) restarts the cadence: the client's new weapon fires at once
		t.it("judges a swapped weapon's first shot on its own after ResetRate (no false FireRate)", function()
			local slow = 0.62 -- a roller flick after a 10 shots/s shooter
			local entry = FireValidator.newEntry()
			for shot = 0, 5 do
				t.expect(fire(entry, 20 + shot * INTERVAL, 20.1 + shot * INTERVAL)).toBe(true)
			end
			local last = 20 + 5 * INTERVAL
			-- without the reset the new weapon's first shot 30 ms later is a spacing violation
			t.expect((FireValidator.CheckRate(entry, last + 0.03, last + 0.13, slow))).toBe(false)
			FireValidator.ResetRate(entry)
			t.expect((FireValidator.CheckRate(entry, last + 0.03, last + 0.13, slow))).toBe(true)
			FireValidator.CommitShot(entry, last + 0.03, last + 0.13, slow)
			-- the new interval applies from there
			local tooSoon, reason = FireValidator.CheckRate(entry, last + 0.03 + slow * 0.5, last + 0.13 + slow * 0.5, slow)
			t.expect(tooSoon).toBe(false)
			t.expect(reason).toBe("FireRate")
			t.expect((FireValidator.CheckRate(entry, last + 0.03 + slow, last + 0.13 + slow, slow))).toBe(true)
		end)
	end)
end
