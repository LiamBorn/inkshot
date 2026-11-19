--!strict
-- Audit/Server (2026-11-13, round 4) server_match#17: RankedService:Stop no longer drops the running ranked match and the
-- result writes still in flight. The logic lives in RankedService/RankedStop (RankedService needs the live services, so it
-- can't run in Edit mode); this spec pins it with a fake ranked store whose writes yield (task.wait) and can be held, and
-- fake players here or gone:
--   * the rated players who are gone at Stop are rated as abandons, the outcome of a leave whose reconnect grace ran out
--     (ResultResolver.abandonSummary; the remake rule at the moment they left), and the abandon is written; the players
--     still here are not abandoners (RankedService voids the match for them, as before); nobody is rated twice;
--   * Stop waits for a write still running and returns once it lands; it returns by RankedStop.WriteDeadline when a write
--     hangs (an injected clock) and names it; with nothing in flight (ranked off: the sandbox writes at once) it returns
--     at once;
--   * RankedService:Stop's own source (Edit mode only) runs those steps in that order.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) :: any
local RankedFolder = ServerScriptService.Server.Services.RankedService
local MatchTracker = require(RankedFolder.MatchTracker) :: any
local RankedRecord = require(RankedFolder.RankedRecord) :: any
local RankedStop = require(RankedFolder.RankedStop) :: any
local RankedStore = require(RankedFolder.RankedStore) :: any
local ResultResolver = require(RankedFolder.ResultResolver) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local NOW = 1790000000 -- unix seconds the records are written at
local SEASON = 1
local GRACE = 60
local REMAKE = 60
local PLAYING_AT = 100 -- the tracker's clock (os.clock) when the match reached Playing

-- A 2v2 ranked match in Playing: 101 and 102 on team 1, 201 and 202 on team 2.
local function newMatch(): any
	local roster = {}
	for _, userId in { 101, 102, 201, 202 } do
		table.insert(roster, {
			UserId = userId,
			TeamId = if userId < 200 then 1 else 2,
			Rating = if userId < 200 then 1600 else 1400,
			Rd = 100,
		})
	end
	local match = MatchTracker.new({
		MatchId = "M17",
		QueueId = "RankedTurfWar",
		ModeId = "TurfWar",
		SeasonId = SEASON,
		Dev = false,
		Roster = roster,
		LaunchedAt = 0,
		ReconnectGrace = GRACE,
		RemakeWindow = REMAKE,
	})
	match:MarkPlaying(PLAYING_AT)
	return match
end

-- The players in the server (isHere).
local function here(userIds: { number }): ((number) -> boolean)
	local set: { [number]: boolean } = {}
	for _, userId in userIds do
		set[userId] = true
	end
	return function(userId: number): boolean
		return set[userId] == true
	end
end

local function idsOf(abandons: { any }): { number }
	local ids: { number } = {}
	for _, abandon in abandons do
		table.insert(ids, abandon.UserId)
	end
	return ids
end

local function quietLog(): any
	local noop = function() end
	return { Debug = noop, Info = noop, Warn = noop, Error = noop }
end

-- Every gate a test made: released after each test, so a failing expectation never leaves a write waiting.
local gates: { any } = {}

-- A ranked store whose writes yield (task.wait) and then wait while their gate is Held: a DataStore request still running
-- when the server closes. Reads do not wait.
local function heldStore(): (any, any, any)
	local backend: any = RankedStore.newMockBackend()
	local gate = { Held = true, Writes = 0 }
	table.insert(gates, gate)
	local update = backend.UpdateAsync
	backend.UpdateAsync = function(self: any, key: string, transform: any): any
		gate.Writes += 1
		task.wait()
		while gate.Held do
			task.wait()
		end
		return update(self, key, transform)
	end
	local store = RankedStore.new({ Kind = "Mock", Backend = backend, KeyPrefix = "Spec_", Attempts = 1, Log = quietLog() })
	return store, gate, backend
end

-- What RankedService's writeSummary does with one summary: RankedRecord.applyMatch inside the store's atomic update.
local function write(store: any, userId: number, summary: any)
	store:UpdateAsync(userId, function(old: any): any
		local record = RankedRecord.reconcile(old, SEASON, NOW)
		record = (RankedRecord.prepare(record, SEASON, NOW))
		local updated = RankedRecord.applyMatch(record, summary, NOW)
		return updated
	end)
end

return function(t: TestKit.Context)
	t.afterEach(function()
		for _, gate in gates do
			gate.Held = false
		end
		table.clear(gates)
	end)

	t.describe("server_match#17: the running ranked match at Stop", function()
		t.it("rates every rated player who is gone as an abandon; the players still here are not abandoners", function()
			local match = newMatch()
			t.expect(match:Disconnected(102, PLAYING_AT + 300)).toBe(true) -- left; the grace still runs at Stop
			-- 202 is gone without the tracker seeing it leave (still Present); 101 and 201 are here
			local abandons = RankedStop.abandonsAtStop(match, here({ 101, 201 }), PLAYING_AT + 300 + GRACE - 10, {})
			t.expect(idsOf(abandons)).toEqual({ 102, 202 })
			for _, abandon in abandons do
				-- the outcome of a leave whose grace ran out: a loss at the widest margin, flagged Abandon (the penalty)
				t.expect(abandon.Summary).toEqual(ResultResolver.abandonSummary(match, abandon.UserId, {}))
				t.expect(abandon.Summary.MatchId).toBe("M17")
				t.expect(abandon.Summary.Outcome).toBe("Loss")
				t.expect(abandon.Summary.Abandon).toBe(true)
				t.expect(abandon.Summary.MarginFactor).toBe(RankedConfig.Margin.MaxFactor)
				t.expect(match:GetPresence(abandon.UserId)).toBe("Abandoned")
			end
			t.expect(match:GetPresence(101)).toBe("Present")
			t.expect(match:GetPresence(201)).toBe("Present")
			-- both left long after Playing: no remake; each abandoner's team is marked (teammate loss forgiveness)
			t.expect(match.Remade).toBe(false)
			t.expect(match.AbandonTeams).toEqual({ [1] = 1, [2] = 1 })
		end)

		t.it("judges the remake rule at the moment they left, as an expired grace does", function()
			local match = newMatch()
			match:Disconnected(102, PLAYING_AT + REMAKE - 10) -- inside the remake window
			local abandons = RankedStop.abandonsAtStop(match, here({ 101, 201, 202 }), PLAYING_AT + REMAKE + 20, {})
			t.expect(idsOf(abandons)).toEqual({ 102 })
			t.expect(match.Remade).toBe(true)
		end)

		t.it("a grace that ran out is an abandon, also for a player back too late; nobody is rated twice", function()
			local match = newMatch()
			match:Disconnected(102, PLAYING_AT + 200)
			t.expect(match:Reconnected(102, PLAYING_AT + 200 + GRACE + 5)).toBe(false) -- back after the grace: still Disconnected
			t.expect(match:Quit(202, PLAYING_AT + 250)).toBe(true) -- QUIT MATCH: rated as an abandon back then
			local present = here({ 101, 102, 201 })
			local abandons = RankedStop.abandonsAtStop(match, present, PLAYING_AT + 200 + GRACE + 10, {})
			t.expect(idsOf(abandons)).toEqual({ 102 })
			t.expect(match:GetPresence(102)).toBe("Abandoned")
			t.expect(match:GetPresence(101)).toBe("Present")
			t.expect(#RankedStop.abandonsAtStop(match, present, PLAYING_AT + 1000, {})).toBe(0)
		end)

		t.it("gives nothing once the match ended", function()
			local match = newMatch()
			match:Disconnected(102, PLAYING_AT + 10)
			match:End()
			t.expect(#RankedStop.abandonsAtStop(match, here({}), PLAYING_AT + 20, {})).toBe(0)
			t.expect(match:GetPresence(102)).toBe("Disconnected")
		end)
	end)

	t.describe("server_match#17: the result writes in flight at Stop", function()
		t.it("waits for a write still running and returns once the abandon is recorded", function()
			local match = newMatch()
			match:Disconnected(102, PLAYING_AT + 300)
			local abandons = RankedStop.abandonsAtStop(match, here({ 101, 201, 202 }), PLAYING_AT + 310, {})
			t.expect(idsOf(abandons)).toEqual({ 102 })
			local store, gate, backend = heldStore()
			local writes = RankedStop.newWrites()
			writes:Run("102/M17", function()
				write(store, 102, abandons[1].Summary)
			end)
			t.expect(writes:Pending()).toEqual({ "102/M17" })
			local sleeps = 0
			local started = os.clock()
			local still = writes:Wait(RankedStop.WriteDeadline, nil, function(_seconds: number)
				sleeps += 1
				if sleeps == 2 then
					gate.Held = false -- the request completes while Stop waits
				end
				task.wait()
			end)
			t.expect(still).toEqual({})
			t.expect(sleeps >= 2).toBe(true)
			t.expect(os.clock() - started < RankedStop.WriteDeadline).toBe(true)
			t.expect(gate.Writes).toBe(1)
			-- written before Stop returned: a loss and an abandon, the match counted once
			local record = RankedRecord.reconcile(backend.Data["Spec_102"], SEASON, NOW)
			t.expect(record.Career.Abandons).toBe(1)
			t.expect(record.Season.Losses).toBe(1)
			t.expect(table.find(record.RecentMatchIds, "M17") ~= nil).toBe(true)
		end)

		t.it("returns by the deadline when a write hangs and names it; the write itself is not cut off", function()
			local store, gate, backend = heldStore()
			local writes = RankedStop.newWrites()
			writes:Run("202/M17", function()
				write(store, 202, ResultResolver.abandonSummary(newMatch(), 202, {}))
			end)
			local now = 0
			local still = writes:Wait(RankedStop.WriteDeadline, function(): number
				return now
			end, function(seconds: number)
				now += seconds -- an injected clock: the deadline passes without real waiting
			end)
			t.expect(still).toEqual({ "202/M17" })
			t.expect(now >= RankedStop.WriteDeadline).toBe(true)
			t.expect(now < RankedStop.WriteDeadline + RankedStop.PollInterval + 0.001).toBe(true)
			-- the write keeps running: once its request completes it lands
			gate.Held = false
			for _ = 1, 30 do
				if #writes:Pending() == 0 then
					break
				end
				task.wait()
			end
			t.expect(writes:Pending()).toEqual({})
			t.expect(backend.Data["Spec_202"] ~= nil).toBe(true)
		end)

		t.it("returns at once when nothing is in flight (ranked off: the sandbox store writes at once)", function()
			local writes = RankedStop.newWrites()
			local sleeps = 0
			local function sleep(_seconds: number)
				sleeps += 1
			end
			t.expect(writes:Wait(RankedStop.WriteDeadline, nil, sleep)).toEqual({})
			-- RankedStore's in-memory sandbox never yields: the write is done before Run returns
			local backend = RankedStore.newMockBackend()
			local sandbox = RankedStore.new({ Kind = "Mock", Backend = backend, KeyPrefix = "Spec_", Log = quietLog() })
			writes:Run("101/M17", function()
				write(sandbox, 101, ResultResolver.abandonSummary(newMatch(), 101, {}))
			end)
			t.expect(writes:Pending()).toEqual({})
			t.expect(writes:Wait(RankedStop.WriteDeadline, nil, sleep)).toEqual({})
			t.expect(sleeps).toBe(0)
			t.expect(backend.Data["Spec_101"] ~= nil).toBe(true)
		end)

		t.it("a write whose thread died (an error, a cancel) no longer holds Stop", function()
			local store = heldStore()
			local writes = RankedStop.newWrites()
			local thread = writes:Run("201/M17", function()
				write(store, 201, ResultResolver.abandonSummary(newMatch(), 201, {}))
			end)
			t.expect(writes:Pending()).toEqual({ "201/M17" })
			task.cancel(thread)
			local sleeps = 0
			t.expect(writes:Wait(RankedStop.WriteDeadline, nil, function(_seconds: number)
				sleeps += 1
			end)).toEqual({})
			t.expect(sleeps).toBe(0)
		end)

		t.it("waits a few seconds at most: BindToClose's budget is shared with the profile saves after it", function()
			t.expect(RankedStop.WriteDeadline >= 5).toBe(true)
			t.expect(RankedStop.WriteDeadline <= 8).toBe(true)
		end)
	end)

	t.describe("server_match#17: RankedService:Stop", function()
		t.it("rates the gone players, voids the match, then waits for the writes in flight with the deadline", function()
			local ok, source = pcall(function(): string
				return (RankedFolder :: any).Source
			end)
			if not ok or type(source) ~= "string" then
				return -- ModuleScript.Source is readable in Edit mode only (the suite's runs); skipped elsewhere
			end
			local stop = string.match(source, "\nfunction RankedService:Stop%(%)\n(.-)\nend\n")
			if stop == nil then
				t.fail("RankedService:Stop() not found")
				return
			end
			local from = 1
			for _, step in {
				"RankedStop.abandonsAtStop(",
				"queueWrite(",
				"voidActive(\"ServerShutdown\")",
				"maid:Cleanup()",
				"writes:Wait(RankedStop.WriteDeadline)",
				"board:Flush(",
			} do
				local at = string.find(stop, step, from, true)
				if at == nil then
					t.fail("RankedService:Stop no longer runs " .. step .. " in this order")
					return
				end
				from = at + #step
			end
			-- every result write (a first try, a retry) runs as a tracked write
			t.expect(string.find(source, "writes:Run(", 1, true) ~= nil).toBe(true)
		end)
	end)
end
