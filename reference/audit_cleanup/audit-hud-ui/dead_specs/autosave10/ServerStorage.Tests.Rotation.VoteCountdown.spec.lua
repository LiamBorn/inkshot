--!strict
--[[
	Rotation/VoteCountdown (2026-10-11, user request: "While testing i noticed when voting it skips the actuall time
	like from example 8 seconds goes to 1 second. so it shouldnt do that okay."; reference/vote_timer/CHANGES.md):
	the map vote's countdown as the player sees it, end to end on pure models. The server's RotationMachine (on
	RotationFakes, 10 Hz Steps, with the LIVE RotationConfig's vote numbers and VoteLockWhenAllVoted switch) sends
	RotationState.Vote; a client draws every frame (60 Hz) with VoteModel.build(vote, server time), as
	MapVotingScreen does (the lobby's VOTE plate counts down to the same Vote.EndsAt).
	* a solo human (bots never vote) votes with 8 s on the clock: the shown seconds still go 10, 9, ..., 1, each
	  once, in order, for about a second each, and the vote locks at 0 with that ballot;
	* the same with two humans who both vote, change a ballot, and one who leaves;
	* the cause, kept as a guard: with VoteLockWhenAllVoted = true (Chat 39's early lock) the same ballot moves
	  Vote.EndsAt to 1.5 s away and the countdown jumps from 8 to 2.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local RotationFakes = require(script.Parent.Support.RotationFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local VoteModel = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Models.VoteModel)

type Fake = RotationFakes.Fake

type Action = { At: number, Run: () -> () }

type Watch = {
	Seconds: { number }, -- every second the countdown showed, in order
	Lasted: { number }, -- how long each one showed
	EndsAt: number, -- Vote.EndsAt when the vote opened
	FinalEndsAt: number, -- Vote.EndsAt at the lock
	LockedAt: number?, -- the server time the viewer first got the WinnerMapId
	Winner: string?,
}

local TICK = 0.1 -- the live rotation Steps at 10 Hz
local FRAME = 1 / 60 -- client frames between two Steps

-- The fake rotation with the live RotationConfig's vote numbers (`early` overrides VoteLockWhenAllVoted).
local function liveConfig(early: boolean?): any
	return RotationFakes.config({
		VoteDuration = RotationConfig.VoteDuration,
		VoteEarlyLock = RotationConfig.VoteEarlyLock,
		VoteLockWhenAllVoted = if early ~= nil then early else RotationConfig.VoteLockWhenAllVoted,
		ResultsDuration = RotationConfig.ResultsDuration,
	})
end

-- A rotation whose first round just reached its results, with `humans` players in the lobby.
local function atResults(humans: number, early: boolean?): (Fake, { any })
	local fake = RotationFakes.new({ Config = liveConfig(early) })
	local players: { any } = {}
	for index = 1, humans do
		table.insert(players, fake:AddPlayer("P" .. index))
	end
	fake.Machine:Enable()
	fake:Run(0.45)
	fake:Advance("Intro")
	fake:Advance("Playing")
	fake:Advance("Ended")
	fake:Advance("Results")
	return fake, players
end

--[[
	Runs the results and the vote like the live server (a Step every TICK) while the viewer's client draws six
	frames per Step on the last RotationState it got. Each action runs once, at the first Step where the vote has
	`At` seconds left or fewer. Stops at the lock (the viewer's Vote.WinnerMapId).
]]
local function watch(fake: Fake, viewer: any, actions: { Action }): Watch
	local result: Watch = { Seconds = {}, Lasted = {}, EndsAt = 0, FinalEndsAt = 0, LockedAt = nil, Winner = nil }
	local done: { [number]: boolean } = {}
	local opened = false
	local shown: number? = nil
	local shownSince = 0
	for _ = 1, 1000 do
		fake:Run(TICK)
		local state = fake:LastState(viewer)
		local vote = if state ~= nil then state.Vote else nil
		if vote == nil then
			continue
		end
		if not opened then
			opened = true
			result.EndsAt = vote.EndsAt
		end
		if vote.WinnerMapId ~= nil then
			result.LockedAt = fake.Time
			result.Winner = vote.WinnerMapId
			result.FinalEndsAt = vote.EndsAt
			if shown ~= nil then
				table.insert(result.Lasted, fake.Time - shownSince)
			end
			break
		end
		for frame = 0, 5 do
			local now = fake.Time + frame * FRAME
			local view = VoteModel.build(vote, now, nil)
			if view ~= nil and view.Phase == "Open" and view.SecondsLeft ~= shown then
				if shown ~= nil then
					table.insert(result.Lasted, now - shownSince)
				end
				shown = view.SecondsLeft
				shownSince = now
				table.insert(result.Seconds, view.SecondsLeft)
			end
		end
		local left = vote.EndsAt - fake.Time
		for index, action in actions do
			if not done[index] and left <= action.At then
				done[index] = true
				action.Run()
			end
		end
	end
	return result
end

-- VoteDuration, VoteDuration - 1, ..., 1
local function everySecond(): { number }
	local list: { number } = {}
	for second = math.ceil(RotationConfig.VoteDuration), 1, -1 do
		table.insert(list, second)
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("Rotation vote countdown (2026-10-11, user request)", function()
		t.it("the live config runs the full vote: no early lock", function()
			t.expect(RotationConfig.VoteLockWhenAllVoted == true).toBe(false)
			t.expect(RotationConfig.VoteDuration >= 2).toBe(true)
		end)

		t.it("a solo human votes with 8 s on the clock: 10, 9, ..., 1, a second each, then the lock at 0", function()
			local fake, players = atResults(1)
			local me = players[1]
			local result = watch(fake, me, {
				{
					At = 7.9, -- the countdown shows 8
					Run = function()
						t.expect((fake.Machine:SubmitVote(me, "MapB"))).toBe(true)
					end,
				},
			})
			t.expect(result.Seconds).toEqual(everySecond())
			t.expect(#result.Lasted).toBe(#result.Seconds)
			for _, lasted in result.Lasted do
				t.expect(lasted).toBeCloseTo(1, 0.11)
			end
			t.expect(result.Winner).toBe("MapB")
			t.expect(result.FinalEndsAt).toBe(result.EndsAt) -- the server never moved the deadline
			local lockedAt = result.LockedAt :: number
			t.expect(lockedAt >= result.EndsAt - 1e-6).toBe(true) -- not before 0
			t.expect(lockedAt <= result.EndsAt + TICK + 1e-6).toBe(true) -- at the first Step from 0
		end)

		t.it("two humans who both vote, change a ballot and leave: still every second, locked at 0", function()
			local fake, players = atResults(2)
			local alice, bob = players[1], players[2]
			local result = watch(fake, alice, {
				{
					At = 7.9,
					Run = function()
						t.expect((fake.Machine:SubmitVote(alice, "MapA"))).toBe(true)
					end,
				},
				{
					At = 6.5, -- every human has a ballot now
					Run = function()
						t.expect((fake.Machine:SubmitVote(bob, "MapA"))).toBe(true)
					end,
				},
				{
					At = 4.5,
					Run = function()
						t.expect((fake.Machine:SubmitVote(alice, "MapB"))).toBe(true)
					end,
				},
				{
					At = 3.2, -- a leaver completes nothing either
					Run = function()
						fake:Leave(bob.CombatantId)
					end,
				},
			})
			t.expect(result.Seconds).toEqual(everySecond())
			for _, lasted in result.Lasted do
				t.expect(lasted).toBeCloseTo(1, 0.11)
			end
			t.expect(result.FinalEndsAt).toBe(result.EndsAt)
			t.expect(result.Winner).toBe("MapB") -- bob left with his ballot: alice's last one wins
			t.expect((result.LockedAt :: number) >= result.EndsAt - 1e-6).toBe(true)
		end)

		t.it("guard, the cause: Chat 39's early lock (VoteLockWhenAllVoted = true) jumps the countdown 8 -> 2", function()
			local fake, players = atResults(1, true)
			local me = players[1]
			local result = watch(fake, me, {
				{
					At = 7.9,
					Run = function()
						t.expect((fake.Machine:SubmitVote(me, "MapA"))).toBe(true)
					end,
				},
			})
			local from: number?, to: number? = nil, nil
			for index = 2, #result.Seconds do
				if result.Seconds[index - 1] - result.Seconds[index] > 1 then
					from, to = result.Seconds[index - 1], result.Seconds[index]
					break
				end
			end
			t.expect(from).toBe(8)
			t.expect((to :: number) <= math.ceil(RotationConfig.VoteEarlyLock :: number)).toBe(true)
			t.expect(result.FinalEndsAt < result.EndsAt - 5).toBe(true) -- the server moved the deadline up
		end)
	end)
end
