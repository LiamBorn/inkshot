--!strict
-- FireValidator specs: sequence, clock skew, fire rate (spacing + arrival budget) and view delay.
-- (2026-10-12, live fix: shots; reference/live_fix_shots) hiccup bursts (BurstSeconds) and the origin lead (LeadPoint).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local FireValidator =
	(require :: any)(ServerScriptService:WaitForChild("Server"):WaitForChild("Services"):WaitForChild("WeaponService"):WaitForChild("FireValidator"))

local INTERVAL = WeaponData.Require("InkAK").FireInterval
local VALIDATION = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon -- (audit 2026-11-12, D4 / shared#3) server only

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
		local function fireAt(entry: any, clientTime: number, now: number, interval: number): (boolean, string?)
			local ok, reason = FireValidator.CheckRate(entry, clientTime, now, interval)
			if ok then
				FireValidator.CommitShot(entry, clientTime, now, interval)
			end
			return ok, reason
		end

		local function fire(entry: any, clientTime: number, now: number): boolean
			return (fireAt(entry, clientTime, now, INTERVAL))
		end

		-- (2026-10-12, live fix: shots) Steady fire at `interval` (0.1 s latency) for 1 s, then nothing arrives for
		-- `stall` seconds while the client keeps firing, then the queued shots land together: (queued, accepted).
		local function hiccup(interval: number, stall: number): (number, number)
			local entry = FireValidator.newEntry()
			local latency = 0.1
			local steady = math.floor(1 / interval + 1e-9)
			local lastFired = 0
			for shot = 0, steady - 1 do
				lastFired = 50 + shot * interval
				assert((fireAt(entry, lastFired, lastFired + latency, interval)), "steady fire refused")
			end
			local landing = lastFired + latency + stall
			local queued, accepted = 0, 0
			for shot = 1, math.floor(stall / interval + 1e-9) do
				local clientTime = lastFired + shot * interval
				assert((FireValidator.CheckClock(clientTime, landing)), "a queued shot fails the clock check")
				queued += 1
				if fireAt(entry, clientTime, landing, interval) then
					accepted += 1
				end
			end
			return queued, accepted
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

		-- (2026-10-12, live fix: shots) was "caps it at BurstShots + 1": 4 intervals (0.4 s InkAK, 0.26 s Splatling)
		-- refused the shots queued during any longer hiccup as FireBurst
		t.it("accepts every shot an InkAK queued during a 0.8 s hiccup", function()
			local queued, accepted = hiccup(INTERVAL, 0.8)
			t.expect(queued).toBe(8)
			t.expect(accepted).toBe(queued)
		end)

		t.it("accepts every shot a Gyre Splatling stream queued during a 0.8 s hiccup", function()
			local queued, accepted = hiccup(WeaponData.Require("GyreSplatling").FireInterval, 0.8)
			t.expect(queued).toBe(12)
			t.expect(accepted).toBe(queued)
		end)

		t.it("caps a burst claiming more than BurstSeconds of queued shots (FireBurst)", function()
			local entry = FireValidator.newEntry()
			local now = 200
			local accepted = 0
			local refusals: { [string]: number } = {}
			-- 30 shots claiming the last 3 s at the fire rate, all arriving at once (a fresh entry = a full gap)
			for shot = 0, 29 do
				local ok, reason = fireAt(entry, now - 3 + shot * INTERVAL, now, INTERVAL)
				if ok then
					accepted += 1
				else
					refusals[reason :: string] = (refusals[reason :: string] or 0) + 1
				end
			end
			local most = VALIDATION.BurstShots + 1 + math.ceil(VALIDATION.BurstSeconds / INTERVAL - 1e-9)
			t.expect(accepted).toBeLessThanOrEqual(most)
			t.expect(accepted).toBeGreaterThanOrEqual(most - 1)
			t.expect(refusals).toEqual({ FireBurst = 30 - accepted })
		end)

		t.it("keeps the old BurstShots + 1 burst for shots arriving with no gap", function()
			local entry = FireValidator.newEntry()
			local arrival = 0
			for shot = 0, 19 do -- 2 s of steady fire
				arrival = 80 + shot * INTERVAL + 0.1
				t.expect(fire(entry, 80 + shot * INTERVAL, arrival)).toBe(true)
			end
			local accepted = 0
			local refusals: { [string]: number } = {}
			for shot = 20, 29 do -- ten more together, right behind the last one
				local ok, reason = fireAt(entry, 80 + shot * INTERVAL, arrival, INTERVAL)
				if ok then
					accepted += 1
				else
					refusals[reason :: string] = (refusals[reason :: string] or 0) + 1
				end
			end
			t.expect(accepted).toBe(VALIDATION.BurstShots + 1)
			t.expect(refusals).toEqual({ FireBurst = 10 - accepted })
		end)

		t.it("refuses a sustained stream faster than the fire rate on the client's clock (FireRate)", function()
			local entry = FireValidator.newEntry()
			local accepted = 0
			local refusals: { [string]: number } = {}
			for shot = 0, 39 do -- 2 s at twice the fire rate, arriving in real time
				local clientTime = 60 + shot * INTERVAL * 0.5
				local ok, reason = fireAt(entry, clientTime, clientTime + 0.1, INTERVAL)
				if ok then
					accepted += 1
				else
					refusals[reason :: string] = (refusals[reason :: string] or 0) + 1
				end
			end
			t.expect(accepted).toBe(20)
			t.expect(refusals).toEqual({ FireRate = 20 })
		end)

		t.it("holds a spammer with honest-looking ClientTimes to the real rate", function()
			local entry = FireValidator.newEntry()
			local accepted = 0
			local serverTime = 300
			local clientTime = 300
			-- 60 requests/s for 2 s, each claiming the next interval; the clock check runs first, as in WeaponService
			for _ = 1, 120 do
				serverTime += 1 / 60
				if FireValidator.CheckClock(clientTime, serverTime) and fire(entry, clientTime, serverTime) then
					accepted += 1
					clientTime += INTERVAL
				end
			end
			-- (2026-10-12, live fix: shots) a fresh entry's first second of credit is a hiccup's worth: what bounds the
			-- run is the fire rate on the client clock plus the future-skew lead
			t.expect(accepted).toBeLessThanOrEqual(math.floor((2 + VALIDATION.MaxFutureSkew) / INTERVAL) + 1)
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

	-- (2026-10-12, live fix: shots) the origin carry WeaponService's muzzle check and BombService's throw check use
	t.describe("origin lead", function()
		t.it("returns the point of the carried path nearest the origin, and its distance", function()
			local from = Vector3.new(0, 10, 0)
			local launch = Vector3.new(0, 89, 0) -- a jump pad, carried 0.2 s: 17.8 studs up
			local point, distance = FireValidator.LeadPoint(from, launch, 0.2, 36, Vector3.new(2, 23, 0))
			t.expect(((point :: Vector3) - Vector3.new(0, 23, 0)).Magnitude).toBeLessThan(1e-4)
			t.expect(distance).toBeCloseTo(2, 1e-4)
			-- behind the start: the start; past the end: the end
			local behind, behindDistance = FireValidator.LeadPoint(from, launch, 0.2, 36, Vector3.new(0, 5, 0))
			t.expect(((behind :: Vector3) - from).Magnitude).toBeLessThan(1e-4)
			t.expect(behindDistance).toBeCloseTo(5, 1e-4)
			local past, pastDistance = FireValidator.LeadPoint(from, launch, 0.2, 36, Vector3.new(0, 40, 0))
			t.expect((past :: Vector3).Y).toBeCloseTo(27.8, 1e-4)
			t.expect(pastDistance).toBeCloseTo(12.2, 1e-4)
		end)

		t.it("caps the carry at maxDistance", function()
			local point = FireValidator.LeadPoint(Vector3.zero, Vector3.new(0, -160, 0), 0.35, 36, Vector3.new(0, -100, 0))
			t.expect((point :: Vector3).Y).toBeCloseTo(-36, 1e-4)
		end)

		t.it("has no carry without a lead, motion or a finite velocity", function()
			local cases: { { Velocity: Vector3, Lead: number } } = {
				{ Velocity = Vector3.new(0, 89, 0), Lead = 0 },
				{ Velocity = Vector3.zero, Lead = 0.2 },
				{ Velocity = Vector3.new(0 / 0, 0, 0), Lead = 0.2 },
				{ Velocity = Vector3.new(math.huge, 0, 0), Lead = 0.2 },
			}
			for _, case in cases do
				local point, distance = FireValidator.LeadPoint(Vector3.zero, case.Velocity, case.Lead, 36, Vector3.one)
				t.expect(point).toBeNil()
				t.expect(distance).toBe(math.huge)
			end
		end)
	end)
end
