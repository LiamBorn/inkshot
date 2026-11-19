--!strict
--[[
	Rotation/AdminRound (match helper, admin panel 2026-10-08; reference/admin_panel PLAN §6): the RotationMachine
	additions the admin round commands use, on RotationFakes (fake MatchService / BotService and clock).
	* StartNextRound(): the round closes (open vote locked, humans back to the lobby, bots retire), the match is
	  abandoned and the next round starts at once; also after an early vote lock (the rotation already "Loading":
	  an abort alone skipped the close and left deployed humans out of the lobby); Busy / Disabled refusals.
	* SetNextRound(mapId?, modeId?): checked against the candidates; honoured at the vote lock (the pinned map is an
	  option and the reveal names it), at a round closed without a vote, and at the start; between rounds it applies
	  at once, while a round loads to the one after; Disable clears it.
	* SkipVote(): opens the vote on the results screen / locks it during the vote, with MatchService's Results
	  phase lined up (Environment.SkipMatchPhase).
	* (map voting 2026-10-22, mv-server) With mode options (RotationFakes.modeConfig): a pinned map + mode replaces its
	  mode's card and wins; a pinned mode is that mode's card; a pinned map is a card on it (not the mode just played);
	  a pin during the vote swaps the card at once (its ballots go); after the lock the reveal names the pin;
	  StartNextRound / SkipVote lock the mode vote with WinnerOptionId. The specs above run the map-only path.
]]

local RotationFakes = require(script.Parent.Support.RotationFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Fake = RotationFakes.Fake

-- An enabled rotation whose first round is live (Playing), with `humans` players in the lobby.
local function playing(humans: number?, options: any?): (Fake, { any })
	local fake = RotationFakes.new(options)
	local players: { any } = {}
	for index = 1, humans or 0 do
		table.insert(players, fake:AddPlayer("P" .. index))
	end
	fake.Machine:Enable()
	fake:Run(0.45)
	fake:Advance("Intro")
	fake:Advance("Playing")
	return fake, players
end

local function toResults(fake: Fake)
	fake:Advance("Ended")
	fake:Advance("Results")
end

-- Records Environment.SkipMatchPhase calls (the live one is MatchService:SkipPhase).
local function recordSkips(fake: Fake): { any }
	local skips: { any } = {}
	local env: any = fake.Env
	env.SkipMatchPhase = function(after: number?): boolean
		table.insert(skips, after or 0)
		return true
	end
	return skips
end

local function optionIds(fake: Fake): { string }
	local vote = fake.Machine:GetState(nil).Vote
	local ids: { string } = {}
	if vote ~= nil then
		for _, option in vote.Options do
			table.insert(ids, option.MapId)
		end
	end
	return ids
end

local THREE_MAPS = {
	{ MapId = "MapA", DisplayName = "Map A", Modes = { "TeamDeathmatch", "CaptureTheFlag" } },
	{ MapId = "MapB", DisplayName = "Map B", Modes = { "TeamDeathmatch" } },
	{ MapId = "MapC", DisplayName = "Map C", Modes = { "TeamDeathmatch", "CaptureTheFlag" } },
}

local function threeMaps(voteOptions: number): any
	return {
		Candidates = THREE_MAPS,
		Config = RotationFakes.config({
			VoteOptions = voteOptions,
			Maps = {
				{ MapId = "MapA", Modes = { "TeamDeathmatch", "CaptureTheFlag" } },
				{ MapId = "MapB", Modes = { "TeamDeathmatch", "CaptureTheFlag" } },
				{ MapId = "MapC", Modes = { "TeamDeathmatch", "CaptureTheFlag" } },
			},
		}),
	}
end

return function(t: TestKit.Context)
	t.describe("StartNextRound", function()
		t.it("abandons the running round and starts the next at once; humans go back to the lobby", function()
			local fake, players = playing(1)
			local alice = players[1]
			t.expect(fake.Machine:Deploy(alice)).toBe(true)
			local oldBots = fake.Machine:GetBots()
			t.expect(#oldBots).toBe(9) -- Alice took a bot's slot
			local ok, reason = fake.Machine:StartNextRound()
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(fake.Aborted).toEqual({ "Next round (admin)" })
			t.expect(#fake.Started).toBe(2)
			t.expect(fake.Phase).toBe("Loading")
			t.expect(fake.Machine:GetPhase()).toBe("Loading")
			t.expect(fake.Machine:IsDeployed(alice)).toBe(false)
			t.expect(fake.Held[alice]).toBe(true)
			t.expect(fake.DeployedAttribute[alice]).toBe(false)
			for _, id in oldBots do
				t.expect(table.find(fake.RemoveLog, id)).never.toBeNil() -- the finished round's bots left
			end
			fake:Run(0.45)
			t.expect(fake:BotCount()).toBe(10) -- the new round's fresh bots
			t.expect(fake.Started[2].NoRewards).toBeNil() -- a regular rotation round
		end)

		t.it("still closes the round after an early vote lock (the rotation is already Loading)", function()
			-- (2026-10-11) the early lock is off by default (the vote runs its full time): switched on here
			local fake, players = playing(2, { Config = RotationFakes.config({ VoteLockWhenAllVoted = true }) })
			local alice, bob = players[1], players[2]
			t.expect(fake.Machine:Deploy(alice)).toBe(true)
			toResults(fake)
			fake:Run(12.1) -- results -> vote
			t.expect(fake.Machine:GetPhase()).toBe("Voting")
			local options = optionIds(fake)
			t.expect(fake.Machine:SubmitVote(alice, options[1])).toBe(true)
			t.expect(fake.Machine:SubmitVote(bob, options[1])).toBe(true)
			fake:Run(1.7) -- everyone voted: the lock comes 1.5 s later
			t.expect(fake.Machine:GetPhase()).toBe("Loading")
			t.expect(fake.Phase).toBe("Results") -- MatchService still shows the results
			t.expect(fake.Machine:IsDeployed(alice)).toBe(true) -- deployed until the round closes
			t.expect(fake.Machine:StartNextRound()).toBe(true)
			t.expect(fake.Machine:IsDeployed(alice)).toBe(false)
			t.expect(fake.Held[alice]).toBe(true)
			t.expect(fake.DeployedAttribute[alice]).toBe(false)
			t.expect(#fake.Started).toBe(2)
			t.expect(fake.Started[2].MapId).toBe(options[1]) -- the vote's pick
		end)

		t.it("locks an open vote with the ballots cast so far", function()
			local fake, players = playing(1)
			toResults(fake)
			fake:Run(12.1)
			local options = optionIds(fake)
			local wanted = options[#options]
			t.expect(fake.Machine:SubmitVote(players[1], wanted)).toBe(true)
			t.expect(fake.Machine:StartNextRound()).toBe(true)
			t.expect(fake.Started[2].MapId).toBe(wanted)
		end)

		t.it("starts straight away when MatchService is already idle (nothing to abandon)", function()
			local fake = RotationFakes.new()
			fake.StartError = "the map failed to load"
			fake.Machine:Enable()
			t.expect(#fake.Started).toBe(0)
			fake.StartError = nil
			t.expect(fake.Machine:StartNextRound()).toBe(true)
			t.expect(#fake.Started).toBe(1)
			t.expect(fake.Aborted).toEqual({})
		end)

		t.it("refuses while disabled or while MatchService is in a transition, and changes nothing", function()
			local off = RotationFakes.new()
			local ok, reason = off.Machine:StartNextRound()
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Disabled")
			t.expect(#off.Started).toBe(0)

			local fake, players = playing(1)
			t.expect(fake.Machine:Deploy(players[1])).toBe(true)
			local env: any = fake.Env
			env.IsMatchBusy = function(): boolean
				return true
			end
			ok, reason = fake.Machine:StartNextRound()
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Busy")
			t.expect(fake.Aborted).toEqual({})
			t.expect(fake.Machine:IsDeployed(players[1])).toBe(true)
			t.expect(#fake.Started).toBe(1)
		end)
	end)

	t.describe("SetNextRound", function()
		t.it("checks the pin against the rotation's candidates", function()
			local fake = playing(0, threeMaps(3))
			local function check(mapId: string?, modeId: string?): any
				return table.pack(fake.Machine:SetNextRound(mapId, modeId))
			end
			t.expect(check("Nowhere", nil)[2]).toBe("UnknownMap")
			t.expect(check("MapB", "CaptureTheFlag")[2]).toBe("MapCannotHostMode")
			t.expect(check(nil, "TurfWar")[2]).toBe("UnknownMode")
			t.expect(fake.Machine:Describe().Pick).toBeNil()
			t.expect(check("MapB", "TeamDeathmatch")[1]).toBe(true)
			t.expect(fake.Machine:Describe().Pick).toEqual({ MapId = "MapB", ModeId = "TeamDeathmatch" })
			t.expect(fake.Machine:GetNextRound()).toEqual({ MapId = "MapB", ModeId = "TeamDeathmatch", Pinned = true })
			t.expect(check(nil, nil)[1]).toBe(true) -- clears it
			t.expect(fake.Machine:GetNextRound()).toBeNil()
			t.expect(function()
				fake.Machine:SetNextRound(5 :: any, nil)
			end).toThrow("strings or nil")
			local off = RotationFakes.new()
			local ok, reason = off.Machine:SetNextRound("MapA", nil)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Disabled")
		end)

		t.it("a pinned map is one of the vote's options and wins the lock; the reveal names it", function()
			for _ = 1, 4 do -- the vote options are random: the pin must be offered every time
				local fake, players = playing(1, threeMaps(1))
				t.expect(fake.Machine:SetNextRound("MapC", nil)).toBe(true)
				toResults(fake)
				fake:Run(12.1)
				t.expect(optionIds(fake)).toEqual({ "MapC" })
				fake:Run(10.5)
				local vote = fake.Machine:GetState(nil).Vote
				t.expect(vote.WinnerMapId).toBe("MapC")
				fake:Advance("Resetting")
				fake:Run(0.55)
				fake:Advance("Lobby")
				fake:Run(0.1)
				t.expect(fake.Started[2].MapId).toBe("MapC")
				t.expect(players[1]).never.toBeNil()
			end
		end)

		t.it("a pinned map beats the ballots, and a pinned map + mode is played as pinned", function()
			local fake, players = playing(1, threeMaps(3))
			t.expect(fake.Machine:SetNextRound("MapC", "CaptureTheFlag")).toBe(true)
			toResults(fake)
			fake:Run(12.1)
			t.expect(table.find(optionIds(fake), "MapC")).never.toBeNil()
			t.expect(fake.Machine:SubmitVote(players[1], "MapB")).toBe(true)
			fake:Run(10.5) -- the vote's full time (2026-10-11: no early lock)
			local vote = fake.Machine:GetState(nil).Vote
			t.expect(vote.WinnerMapId).toBe("MapC")
			t.expect(fake.Machine:GetNextRound()).toEqual({ MapId = "MapC", ModeId = "CaptureTheFlag", Pinned = false })
			fake:Advance("Resetting")
			fake:Advance("Lobby")
			fake:Run(0.1)
			t.expect(fake.Started[2].MapId).toBe("MapC")
			t.expect(fake.Started[2].ModeId).toBe("CaptureTheFlag")
		end)

		t.it("a pinned mode keeps the vote's map when it hosts the mode, else picks a map that does", function()
			local fake, players = playing(1, threeMaps(3))
			t.expect(fake.Machine:SetNextRound(nil, "CaptureTheFlag")).toBe(true)
			toResults(fake)
			fake:Run(12.1)
			t.expect(fake.Machine:SubmitVote(players[1], "MapA")).toBe(true)
			fake:Run(10.5) -- the vote's full time (2026-10-11: no early lock)
			t.expect(fake.Machine:GetNextRound()).toEqual({ MapId = "MapA", ModeId = "CaptureTheFlag", Pinned = false })

			local other, others = playing(1, threeMaps(3))
			t.expect(other.Machine:SetNextRound(nil, "CaptureTheFlag")).toBe(true)
			toResults(other)
			other:Run(12.1)
			if table.find(optionIds(other), "MapB") ~= nil then
				t.expect(other.Machine:SubmitVote(others[1], "MapB")).toBe(true) -- MapB hosts no CTF
			end
			other:Run(10.5)
			local nextRound = other.Machine:GetNextRound()
			t.expect(nextRound.ModeId).toBe("CaptureTheFlag")
			t.expect(nextRound.MapId == "MapA" or nextRound.MapId == "MapC").toBe(true)
		end)

		t.it("is used by a round closed without a vote (StartNextRound mid-round)", function()
			local fake = playing(0, threeMaps(3))
			t.expect(fake.Machine:SetNextRound("MapB", "TeamDeathmatch")).toBe(true)
			t.expect(fake.Machine:StartNextRound()).toBe(true)
			t.expect(fake.Started[2].MapId).toBe("MapB")
			t.expect(fake.Started[2].ModeId).toBe("TeamDeathmatch")
			t.expect(fake.Machine:Describe().Pick).toBeNil() -- used up
		end)

		t.it("between rounds it applies at once; while a round loads it waits for the round after", function()
			local fake = playing(0, threeMaps(3))
			toResults(fake)
			fake:Run(12.1)
			fake:Run(10.5) -- the vote locked; MatchService still in Results
			t.expect(fake.Machine:GetPhase()).toBe("Loading")
			t.expect(fake.Machine:SetNextRound("MapB", "TeamDeathmatch")).toBe(true)
			t.expect(fake.Machine:GetNextRound()).toEqual({ MapId = "MapB", ModeId = "TeamDeathmatch", Pinned = false })
			t.expect(fake.Machine:GetState(nil).MapId).toBe("MapB")
			fake:Advance("Resetting")
			fake:Advance("Lobby")
			fake:Run(0.1)
			t.expect(fake.Started[2].MapId).toBe("MapB")

			t.expect(fake.Phase).toBe("Loading") -- the new round is loading
			local loadingMap = fake.Machine:Describe().MapId
			t.expect(fake.Machine:SetNextRound("MapC", nil)).toBe(true)
			t.expect(fake.Machine:Describe().MapId).toBe(loadingMap) -- this round is not changed
			t.expect(fake.Machine:GetNextRound()).toEqual({ MapId = "MapC", Pinned = true })
		end)

		t.it("is cleared when the rotation stops", function()
			local fake = playing(0)
			t.expect(fake.Machine:SetNextRound("MapA", nil)).toBe(true)
			fake.Machine:Disable("Tests")
			fake.Machine:Enable()
			t.expect(fake.Machine:Describe().Pick).toBeNil()
		end)
	end)

	t.describe("SkipVote", function()
		t.it("on the results screen it opens the vote now and MatchService's Results end with it", function()
			local fake = playing(1)
			local skips = recordSkips(fake)
			toResults(fake)
			local ok, what = fake.Machine:SkipVote()
			t.expect(ok).toBe(true)
			t.expect(what).toBe("Opened")
			t.expect(fake.Machine:GetPhase()).toBe("Voting")
			local vote = fake.Machine:GetState(nil).Vote
			t.expect(vote.EndsAt).toBeCloseTo(fake.Time + 10, 1e-6)
			t.expect(#skips).toBe(1)
			t.expect(skips[1]).toBeCloseTo(10, 1e-6)
		end)

		t.it("during the vote it locks now and the next round loads after the reveal", function()
			local fake = playing(1)
			local skips = recordSkips(fake)
			toResults(fake)
			fake:Run(12.1)
			local ok, what = fake.Machine:SkipVote()
			t.expect(ok).toBe(true)
			t.expect(what).toBe("Locked")
			t.expect(fake.Machine:GetPhase()).toBe("Loading")
			t.expect(fake.Machine:GetState(nil).Vote.WinnerMapId).never.toBeNil()
			t.expect(skips).toEqual({ 1.5 }) -- RotationConfig.VoteEarlyLock (the fake config's)
		end)

		t.it("refuses outside the results and the vote, and when disabled; works without SkipMatchPhase", function()
			local fake = playing(1)
			local ok, reason = fake.Machine:SkipVote()
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotVoting")
			toResults(fake)
			t.expect(fake.Machine:SkipVote()).toBe(true) -- no SkipMatchPhase in the fake: only the vote opens
			t.expect(fake.Machine:SkipVote()).toBe(true) -- locks
			ok, reason = fake.Machine:SkipVote()
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotVoting")
			local off = RotationFakes.new()
			ok, reason = off.Machine:SkipVote()
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Disabled")
		end)
	end)

	t.describe("pins and skips with mode options (map voting 2026-10-22)", function()
		local MODE_ORDER = { "CaptureTheFlag", "TeamDeathmatch", "FreeForAll" }

		local function modeRound(humans: number?, seed: number?): (Fake, { any })
			return playing(humans, {
				Config = RotationFakes.modeConfig(),
				Candidates = RotationFakes.modeCandidates(),
				Seed = seed,
			})
		end

		local function cardIds(fake: Fake): { string }
			local vote = fake.Machine:GetState(nil).Vote
			local ids: { string } = {}
			if vote ~= nil then
				for _, option in vote.Options do
					table.insert(ids, option.Id)
				end
			end
			return ids
		end

		t.it("a pinned map + mode replaces its mode's card (in its place) and wins over the ballots; the reveal names it", function()
			local fake, players = modeRound(1)
			local first = fake.Started[1]
			local other = if first.MapId == "MapA" then "MapB" else "MapA"
			local pinnedId = other .. ":" .. first.ModeId -- the mode just played, on the other map (not the REPLAY card)
			t.expect(fake.Machine:SetNextRound(other, first.ModeId)).toBe(true)
			toResults(fake)
			fake:Run(12.1)
			local ids = cardIds(fake)
			t.expect(#ids).toBe(3)
			t.expect(ids[table.find(MODE_ORDER, first.ModeId) :: number]).toBe(pinnedId)
			t.expect(table.find(ids, first.MapId .. ":" .. first.ModeId)).toBeNil() -- the REPLAY card it replaced
			local voted = if ids[1] ~= pinnedId then ids[1] else ids[2]
			t.expect(fake.Machine:SubmitVote(players[1], voted)).toBe(true)
			fake:Run(10.5)
			local locked = fake.Machine:GetState(nil).Vote
			t.expect(locked.WinnerOptionId).toBe(pinnedId)
			t.expect(locked.WinnerMapId).toBe(other)
			t.expect(fake.Machine:GetNextRound()).toEqual({ MapId = other, ModeId = first.ModeId, Pinned = false })
			t.expect(fake.Machine:Describe().Pick).toBeNil() -- used up
			fake:Advance("Resetting")
			fake:Run(0.55)
			fake:Advance("Lobby")
			fake:Run(0.1)
			t.expect(fake.Started[2].MapId).toBe(other)
			t.expect(fake.Started[2].ModeId).toBe(first.ModeId)
		end)

		t.it("a pinned mode is that mode's card; a pinned map is a card on it, not the mode just played", function()
			local fake = modeRound(1)
			t.expect(fake.Machine:SetNextRound(nil, "FreeForAll")).toBe(true)
			toResults(fake)
			fake:Run(12.1)
			local vote = fake.Machine:GetState(nil).Vote
			local ffa = vote.Options[3]
			t.expect(ffa.ModeId).toBe("FreeForAll")
			t.expect(fake.Machine:Describe().Pick).toEqual({ MapId = ffa.MapId, ModeId = "FreeForAll" }) -- the card the lock plays
			fake:Run(10.5)
			t.expect(fake.Machine:GetState(nil).Vote.WinnerOptionId).toBe(ffa.Id)
			for seed = 1, 6 do
				local round = modeRound(1, seed)
				local first = round.Started[1]
				t.expect(round.Machine:SetNextRound(first.MapId, nil)).toBe(true)
				toResults(round)
				round:Run(12.1)
				round:Run(10.5)
				local locked = round.Machine:GetState(nil).Vote
				t.expect(locked.WinnerMapId).toBe(first.MapId)
				local winner: any = nil
				for _, option in locked.Options do
					if option.Id == locked.WinnerOptionId then
						winner = option
					end
				end
				t.expect(winner).never.toBeNil() -- the pinned round is one of the cards
				t.expect(winner.MapId).toBe(first.MapId)
				t.expect(winner.ModeId ~= first.ModeId).toBe(true) -- not the previous mode while the map hosts another
				t.expect(#locked.Options).toBe(3)
			end
		end)

		t.it("a pin during the vote swaps its mode's card at once (the ballots on the old card go) and wins", function()
			local fake, players = modeRound(2)
			local first = fake.Started[1]
			toResults(fake)
			fake:Run(12.1)
			-- a card of another mode: it is on the other map (the cards avoid the map just played)
			local modeId = if first.ModeId == "TeamDeathmatch" then "CaptureTheFlag" else "TeamDeathmatch"
			local index = table.find(MODE_ORDER, modeId) :: number
			local old = fake.Machine:GetState(nil).Vote.Options[index]
			t.expect(old.MapId ~= first.MapId).toBe(true)
			t.expect(fake.Machine:SubmitVote(players[1], old.Id)).toBe(true)
			t.expect(fake.Machine:SubmitVote(players[2], cardIds(fake)[(index % 3) + 1])).toBe(true)
			t.expect(fake.Machine:SetNextRound(first.MapId, modeId)).toBe(true)
			local pinnedId = first.MapId .. ":" .. modeId
			local now = fake.Machine:GetState(players[1]).Vote
			t.expect(now.Options[index].Id).toBe(pinnedId)
			t.expect(now.Options[index].Votes).toBe(0)
			t.expect(now.MyVote).toBeNil() -- the card voted for is gone
			t.expect(fake.Machine:GetState(players[2]).Vote.MyVote).never.toBeNil() -- another card's ballot stays
			fake:Run(0.1)
			t.expect(fake:LastState(players[1]).Vote.Options[index].Id).toBe(pinnedId) -- broadcast on the next step
			fake:Run(10.5)
			t.expect(fake.Machine:GetState(nil).Vote.WinnerOptionId).toBe(pinnedId)
			t.expect(fake.Machine:GetState(nil).ModeId).toBe(modeId)
		end)

		t.it("after the lock (between rounds) a pin applies at once and the reveal names it", function()
			local fake = modeRound(0)
			toResults(fake)
			fake:Run(12.1)
			fake:Run(10.5)
			t.expect(fake.Machine:GetPhase()).toBe("Loading")
			local winner = fake.Machine:GetState(nil).Vote.WinnerOptionId :: string
			local mapId, modeId = "MapA", "FreeForAll"
			if winner == "MapA:FreeForAll" then
				mapId = "MapB"
			end
			t.expect(fake.Machine:SetNextRound(mapId, modeId)).toBe(true)
			local state = fake.Machine:GetState(nil)
			t.expect(state.Vote.WinnerOptionId).toBe(mapId .. ":" .. modeId)
			t.expect(state.Vote.WinnerMapId).toBe(mapId)
			t.expect(state.MapId).toBe(mapId)
			t.expect(state.ModeId).toBe(modeId)
			local listed = false
			for _, option in state.Vote.Options do
				listed = listed or option.Id == mapId .. ":" .. modeId
			end
			t.expect(listed).toBe(true)
		end)

		t.it("StartNextRound locks an open mode vote with its ballots; SkipVote opens and locks it", function()
			local fake, players = modeRound(1)
			toResults(fake)
			fake:Run(12.1)
			local wanted = cardIds(fake)[2]
			t.expect(fake.Machine:SubmitVote(players[1], wanted)).toBe(true)
			t.expect(fake.Machine:StartNextRound()).toBe(true)
			local option = string.split(wanted, ":")
			t.expect(fake.Started[2].MapId).toBe(option[1])
			t.expect(fake.Started[2].ModeId).toBe(option[2])
			local skipped = modeRound(1)
			local skips = recordSkips(skipped)
			toResults(skipped)
			local ok, what = skipped.Machine:SkipVote()
			t.expect(ok).toBe(true)
			t.expect(what).toBe("Opened")
			t.expect(#cardIds(skipped)).toBe(3)
			ok, what = skipped.Machine:SkipVote()
			t.expect(what).toBe("Locked")
			t.expect(skipped.Machine:GetState(nil).Vote.WinnerOptionId).never.toBeNil()
			t.expect(skips[1]).toBeCloseTo(10, 1e-6)
			t.expect(skips[2]).toBe(1.5)
		end)
	end)
end
