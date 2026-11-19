--!strict
-- Rotation/RotationMachine (Chat 31): the rotation state machine on a fake environment and clock
-- (Tests/Rotation/Support/RotationFakes): start at once with 10 bots (5 v 5), deploy (team pick, a bot makes room,
-- teams grow), leavers refilled, results -> vote -> lock -> next map + mode, every human back in the lobby,
-- per-recipient state, QUIT, start retries and disable (Documentation/WAVE_H.md §3, §4.1).
-- (Chat 44) Fresh bots every round: all rotation bots replaced at each round start (new ids, new names), the
-- finished round's bots kept through its results and vote, refills fresh, nothing else replaced mid-round, and
-- the prebuilt-look requests (StageBotLooks) along the round.
-- (Chat 47) Friends on the same team: friend pairs, groups of 3-4, full teams, friends on both teams, two deploys
-- in one frame, FollowUserId through a real FriendLinks, unknown friendships, test pairs (a bot standing in).
-- (2026-10-11, user request) The vote runs its full VoteDuration also when every human voted (EndsAt never moves);
-- Chat 39's early lock only with VoteLockWhenAllVoted = true. Tests/Rotation/VoteCountdown has the countdown itself.
-- (map voting 2026-10-22, mv-server) Mode options (RotationFakes.modeConfig: VoteModes CTF, TDM, FFA): one card per
-- mode on a map, REPLAY on the round just played, ballots / MyVote / Voters by option id, change, leaver, ties and no
-- votes, the winner sets map AND mode, the full vote time, a mode nobody hosts, VoteReplay off, the map-only rollback
-- (VoteModes nil: Id = MapId); free-for-all rounds as one pool (TeamId 0) filled to MinPlayers, deploys and refills.
-- The specs above run on the default fake config: the map-only path (VoteModes nil), unchanged.

local ServerScriptService = game:GetService("ServerScriptService")

local FriendLinks = require(ServerScriptService.Server.Services.RotationService.FriendLinks)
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
	fake:Run(0.45) -- (Chat 44) the round's bots join while it loads, a batch per step
	fake:Advance("Intro")
	fake:Advance("Playing")
	return fake, players
end

-- Plays the round to the end of its results (the vote opens next Step).
local function toResults(fake: Fake)
	fake:Advance("Ended")
	fake:Advance("Results")
end

-- (Chat 44) The rotation's bots now: ids and their names (lowercase).
local function botSet(fake: Fake): ({ [number]: boolean }, { [string]: boolean }, number)
	local ids: { [number]: boolean } = {}
	local names: { [string]: boolean } = {}
	local count = 0
	for _, id in fake.Machine:GetBots() do
		ids[id] = true
		names[string.lower(fake.BotNames[id])] = true
		count += 1
	end
	return ids, names, count
end

-- (Chat 47) The team a player plays on in the running round (nil: not in it).
local function teamOf(fake: Fake, player: any): number?
	local entry = fake.Roster[player.CombatantId]
	return if entry ~= nil then entry.TeamId else nil
end

-- (Chat 47) Everyone in `players` is everyone else's Roblox friend.
local function befriendAll(fake: Fake, players: { any })
	for first = 1, #players do
		for second = first + 1, #players do
			fake:Befriend(players[first], players[second])
		end
	end
end

-- (Chat 47) Deploys every player in order (each must succeed).
local function deployAll(t: TestKit.Context, fake: Fake, players: { any })
	for _, player in players do
		local ok, reason = fake.Machine:Deploy(player)
		t.expect(reason).toBeNil()
		t.expect(ok).toBe(true)
	end
end

-- (map voting 2026-10-22) An enabled rotation on the vote's mode options (both maps host CTF, TDM and FFA), its first
-- round live; `extra` adds fake options (Seed, Candidates, Config).
local function modePlaying(humans: number?, extra: { [string]: any }?): (Fake, { any })
	local options: { [string]: any } = { Config = RotationFakes.modeConfig(), Candidates = RotationFakes.modeCandidates() }
	if extra ~= nil then
		for key, value in extra do
			options[key] = value
		end
	end
	return playing(humans, options)
end

-- (map voting 2026-10-22) The open vote's option for `modeId` (nil when it has none).
local function optionFor(vote: any, modeId: string): any
	for _, option in vote.Options do
		if option.ModeId == modeId then
			return option
		end
	end
	return nil
end

-- (Chat 44) From a live round to the next one's Playing: results, the whole vote, the reset, the new round.
local function nextRound(fake: Fake)
	toResults(fake)
	fake:Run(12.1) -- results -> vote
	fake:Run(10.5) -- the vote locks (margin for the 0.1 s steps)
	fake:Advance("Resetting")
	fake:Run(0.55) -- the finished round's bots leave, two per step
	fake:Advance("Lobby")
	fake:Run(0.1) -- the next round starts ...
	fake:Run(0.45) -- ... and its bots join, a batch per step
	fake:Advance("Intro")
	fake:Advance("Playing")
end

return function(t: TestKit.Context)
	t.describe("starting", function()
		t.it("starts a round at once: a map and mode, the round settings, 5 v 5 bots, humans in the lobby", function()
			local fake = RotationFakes.new()
			local alice = fake:AddPlayer("Alice")
			t.expect(fake.DeployedAttribute[alice]).toBe(true) -- rotation off: the classic flow
			fake.Machine:Enable()
			t.expect(fake.Machine:IsEnabled()).toBe(true)
			t.expect(fake.Policy).toBe(true)
			t.expect(fake.Held[alice]).toBe(true)
			t.expect(fake.DeployedAttribute[alice]).toBe(false)
			t.expect(#fake.Started).toBe(1)
			local settings = fake.Started[1]
			t.expect(settings.MapId == "MapA" or settings.MapId == "MapB").toBe(true)
			t.expect(settings.ModeId == "TeamDeathmatch" or settings.ModeId == "CaptureTheFlag").toBe(true)
			t.expect(settings.Duration).toBe(600)
			t.expect(settings.ScoreLimit).toBe(if settings.ModeId == "TeamDeathmatch" then 100 else 10)
			t.expect(settings.NoRewards).toBeNil()
			t.expect(settings.Source).toBeNil()
			-- results screen + vote; (Chat 39) the sudden-death cap of the mode (RotationConfig OvertimeMax)
			t.expect(fake.PhaseDurations).toEqual({ Results = 22, Overtime = 60 })
			-- the bots join as the round loads: (Chat 44) a batch per step after the map-loading frame, 5 v 5
			t.expect(fake:BotCount()).toBe(0)
			fake:Run(0.45)
			t.expect(fake:BotCount()).toBe(10)
			t.expect(fake:RosterCount()).toBe(10)
			local sizes = fake:TeamSizes()
			t.expect(sizes[1].Players).toBe(5)
			t.expect(sizes[2].Players).toBe(5)
			t.expect(#fake.Machine:GetBots()).toBe(10)
			-- the state: Loading, then Round from Intro on (RoundEndsAt once Playing)
			t.expect(fake:LastState(alice).Phase).toBe("Loading")
			t.expect(fake:LastState(alice).MapId).toBe(settings.MapId)
			fake:Advance("Intro")
			t.expect(fake:LastState(alice).Phase).toBe("Round")
			t.expect(fake:LastState(alice).RoundEndsAt).toBeNil()
			fake:Advance("Playing")
			local state = fake:LastState(alice)
			t.expect(state.Phase).toBe("Round")
			t.expect(state.RoundEndsAt).toBe(fake.EndsAt)
			t.expect(state.Deployed).toBe(false)
			t.expect(state.Vote).toBeNil()
			t.expect(state.ModeId).toBe(settings.ModeId)
		end)

		t.it("a joiner goes to the lobby and hears the state; enabling twice changes nothing", function()
			local fake = playing(0)
			local bob = fake:AddPlayer("Bob")
			t.expect(fake.Held[bob]).toBe(true)
			t.expect(fake.DeployedAttribute[bob]).toBe(false)
			t.expect(fake:LastState(bob).Phase).toBe("Round")
			fake.Machine:Enable()
			t.expect(#fake.Started).toBe(1)
		end)

		t.it("abandons a running match before its first round", function()
			local fake = RotationFakes.new()
			fake.Phase = "Playing" -- someone else's match
			fake.Machine:Enable()
			t.expect(fake.Aborted).toEqual({ "Rotation starts" })
			t.expect(#fake.Started).toBe(1)
		end)

		t.it("retries a round that does not start, with a growing delay, on a random map", function()
			local fake = RotationFakes.new()
			fake.StartError = "boom"
			fake.Machine:Enable()
			t.expect(#fake.Started).toBe(0)
			fake:Run(2.9)
			t.expect(#fake.Started).toBe(0)
			fake.StartError = nil
			fake:Run(0.3)
			t.expect(#fake.Started).toBe(1)
		end)

		t.it("waits while no rotation map can host a mode", function()
			local fake = RotationFakes.new({ Candidates = {} })
			fake.Machine:Enable()
			t.expect(#fake.Started).toBe(0)
			fake.Candidates = RotationFakes.defaultCandidates()
			fake:Run(3.2)
			t.expect(#fake.Started).toBe(1)
		end)
	end)

	t.describe("deploy", function()
		t.it("joins the team with fewer players, a bot of that team makes room, the state follows", function()
			local fake, players = playing(2)
			local alice, bob = players[1], players[2]
			t.expect((fake.Machine:Deploy(alice, 3))).toBe(true)
			t.expect(fake.Loadouts[alice]).toBe(3)
			t.expect(fake.Roster[alice.CombatantId].TeamId).toBe(1) -- tie: fewer humans, score, lower id
			local sizes = fake:TeamSizes()
			t.expect(sizes[1]).toEqual({ Players = 5, Humans = 1, Bots = 4 })
			t.expect(sizes[2]).toEqual({ Players = 5, Humans = 0, Bots = 5 })
			t.expect(fake:BotCount()).toBe(9)
			t.expect(fake.Held[alice]).toBeNil()
			t.expect(fake.DeployedAttribute[alice]).toBe(true)
			t.expect(fake:LastState(alice).Deployed).toBe(true)
			t.expect(fake:LastState(bob).Deployed).toBe(false)
			t.expect(fake.Machine:IsDeployed(alice)).toBe(true)
			-- the second human: equal players, fewer humans -> team 2
			t.expect((fake.Machine:Deploy(bob))).toBe(true)
			t.expect(fake.Roster[bob.CombatantId].TeamId).toBe(2)
			t.expect(fake:TeamSizes()[2]).toEqual({ Players = 5, Humans = 1, Bots = 4 })
			local ok, reason = fake.Machine:Deploy(alice)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("AlreadyDeployed")
		end)

		t.it("a bot named like the deploying player leaves first, even on the other team (no duplicate names)", function()
			local fake, players = playing(1)
			local alice = players[1]
			-- the newest bot of team 2 happens to carry the player's name (a late-joining namesake)
			local twin: number? = nil
			for id, entry in fake.Roster do
				if entry.TeamId == 2 and (twin == nil or id > (twin :: number)) then
					twin = id
				end
			end
			fake.BotNames[twin :: number] = string.lower(alice.Name) -- case-insensitive
			t.expect((fake.Machine:Deploy(alice))).toBe(true)
			t.expect(fake.Roster[twin :: number]).toBeNil()
			t.expect(fake.Bots[twin :: number]).toBeNil()
			-- the player took the namesake's slot: team 2 had one player less
			t.expect(fake.Roster[alice.CombatantId].TeamId).toBe(2)
			t.expect(fake:TeamSizes()[1]).toEqual({ Players = 5, Humans = 0, Bots = 5 })
			t.expect(fake:TeamSizes()[2]).toEqual({ Players = 5, Humans = 1, Bots = 4 })
		end)

		t.it("ties on players and humans go to the team with the lower score", function()
			local fake, players = playing(1)
			fake.TeamScores[1] = 12
			fake.TeamScores[2] = 4
			t.expect((fake.Machine:Deploy(players[1]))).toBe(true)
			t.expect(fake.Roster[players[1].CombatantId].TeamId).toBe(2)
		end)

		t.it("refuses outside a joinable round", function()
			local fake = RotationFakes.new()
			local alice = fake:AddPlayer("Alice")
			local ok, reason = fake.Machine:Deploy(alice)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Disabled")
			fake.Machine:Enable() -- Loading until Intro
			ok, reason = fake.Machine:Deploy(alice)
			t.expect(reason).toBe("Loading")
			fake:Advance("Intro")
			fake:Advance("Playing")
			fake:Advance("Ended")
			ok, reason = fake.Machine:Deploy(alice)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("RoundOver")
			fake:Advance("Results")
			ok, reason = fake.Machine:Deploy(alice)
			t.expect(reason).toBe("RoundOver")
			local ghost = { Name = "Ghost", UserId = 99, CombatantId = nil }
			local fake2 = playing(0)
			ok, reason = fake2.Machine:Deploy(ghost)
			t.expect(reason).toBe("NoCombatant")
		end)

		t.it("a refused AddParticipant leaves the player in the lobby and refills the team", function()
			local fake, players = playing(1)
			fake.AddError = "Full"
			local ok, reason = fake.Machine:Deploy(players[1])
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Full")
			t.expect(fake.Machine:IsDeployed(players[1])).toBe(false)
			t.expect(fake.DeployedAttribute[players[1]]).toBe(false)
			fake:Run(0.1)
			t.expect(fake:RosterCount()).toBe(10) -- the bot that made room came back
		end)

		t.it("teams grow above 5 v 5 with humans, up to the server size", function()
			local fake, players = playing(11)
			for _, player in players do
				t.expect((fake.Machine:Deploy(player))).toBe(true)
			end
			local sizes = fake:TeamSizes()
			-- 11 humans: target ceil(11 / 2) = 6 per team, bots fill the rest
			t.expect(sizes[1].Players).toBe(6)
			t.expect(sizes[2].Players).toBe(6)
			t.expect(sizes[1].Humans + sizes[2].Humans).toBe(11)
			t.expect(sizes[1].Bots + sizes[2].Bots).toBe(1)
		end)

		t.it("a leaving human is replaced by a bot; a returning target shrinks the bots again", function()
			local fake, players = playing(1)
			t.expect((fake.Machine:Deploy(players[1]))).toBe(true)
			t.expect(fake:BotCount()).toBe(9)
			fake:Leave(players[1].CombatantId)
			fake:Run(0.1)
			t.expect(fake:RosterCount()).toBe(10)
			t.expect(fake:TeamSizes()[1].Players).toBe(5)
			t.expect(fake:BotCount()).toBe(10)
		end)

		t.it("a QUIT MATCH sends the player back to the lobby (and a bot fills its slot)", function()
			local fake, players = playing(1)
			local alice = players[1]
			t.expect((fake.Machine:Deploy(alice))).toBe(true)
			fake.Roster[alice.CombatantId] = nil -- MatchService benched it
			fake.Machine:HandleParticipantLeft({ Reason = "Quit", CombatantId = alice.CombatantId })
			t.expect(fake.Machine:IsDeployed(alice)).toBe(false)
			t.expect(fake.DeployedAttribute[alice]).toBe(false)
			t.expect(fake:LastState(alice).Deployed).toBe(false)
			fake:Run(0.1)
			t.expect(fake:RosterCount()).toBe(10)
			-- and it may deploy again
			t.expect((fake.Machine:Deploy(alice))).toBe(true)
		end)

		t.it("a spawn of a human who is not deployed sends it back to the lobby", function()
			local fake, players = playing(1)
			fake.Held[players[1]] = nil
			fake.Machine:HandleRespawned(players[1])
			t.expect(fake.Held[players[1]]).toBe(true)
			t.expect((fake.Machine:Deploy(players[1]))).toBe(true)
			fake.Machine:HandleRespawned(players[1])
			t.expect(fake.Held[players[1]]).toBeNil()
		end)
	end)

	t.describe("results, vote and the next round", function()
		t.it("results -> vote -> lock -> next map and a different mode; everyone back in the lobby", function()
			local fake, players = playing(2)
			local alice, bob = players[1], players[2]
			t.expect((fake.Machine:Deploy(alice))).toBe(true)
			local first = fake.Started[1]
			toResults(fake)
			t.expect(fake:LastState(alice).Phase).toBe("Round") -- the Results state follows MatchResults (next step)
			fake:Run(0.1)
			t.expect(fake:LastState(alice).Phase).toBe("Results")
			t.expect(fake:LastState(alice).Vote).toBeNil()
			local ok, reason = fake.Machine:SubmitVote(alice, "MapA")
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotVoting")
			fake:Run(11.7) -- 11.8 s into the 12 s results
			t.expect(fake.Machine:GetPhase()).toBe("Results")
			fake:Run(0.4)
			t.expect(fake.Machine:GetPhase()).toBe("Voting")
			local vote = fake:LastState(alice).Vote
			t.expect(#vote.Options).toBe(2) -- two maps: min(VoteOptions 3, 2)
			t.expect(vote.EndsAt > fake.Time + 9.6 and vote.EndsAt <= fake.Time + 10).toBe(true) -- opened 12 s in, 10 s long
			t.expect(vote.WinnerMapId).toBeNil()
			-- one ballot per player, changeable; only offered maps
			t.expect((fake.Machine:SubmitVote(alice, "MapA"))).toBe(true)
			t.expect((fake.Machine:SubmitVote(bob, "MapB"))).toBe(true)
			t.expect((fake.Machine:SubmitVote(bob, "MapA"))).toBe(true)
			ok, reason = fake.Machine:SubmitVote(bob, "Nowhere")
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotAnOption")
			fake:Run(0.1) -- counts are broadcast on the next step
			local mine = fake:LastState(bob).Vote
			t.expect(mine.MyVote).toBe("MapA")
			for _, option in mine.Options do
				t.expect(option.Votes).toBe(if option.MapId == "MapA" then 2 else 0)
				t.expect(option.DisplayName).toBe(if option.MapId == "MapA" then "Map A" else "Map B")
				-- the voters' UserIds in vote order (bob's changed ballot is the newer one on MapA)
				t.expect(option.Voters).toEqual(if option.MapId == "MapA" then { alice.UserId, bob.UserId } else {})
			end
			t.expect(fake:LastState(alice).Vote.Options).toEqual(mine.Options) -- the same lists for every recipient
			fake:Run(10)
			-- locked: MapA wins, a mode other than the last one, phase Loading naming the next round
			local state = fake:LastState(alice)
			t.expect(state.Phase).toBe("Loading")
			t.expect(state.Vote.WinnerMapId).toBe("MapA")
			t.expect(state.MapId).toBe("MapA")
			t.expect(state.ModeId).never.toBe(first.ModeId)
			ok, reason = fake.Machine:SubmitVote(alice, "MapB")
			t.expect(reason).toBe("NotVoting")
			-- MatchService resets: every human back in the lobby; idle: the next round starts
			fake:Advance("Resetting")
			t.expect(fake.Machine:IsDeployed(alice)).toBe(false)
			t.expect(fake.Held[alice]).toBe(true)
			t.expect(fake.DeployedAttribute[alice]).toBe(false)
			t.expect(fake:LastState(alice).Deployed).toBe(false)
			fake:Advance("Lobby")
			fake:Run(0.1)
			t.expect(#fake.Started).toBe(2)
			t.expect(fake.Started[2].MapId).toBe("MapA")
			t.expect(fake.Started[2].ModeId).toBe(state.ModeId)
			fake:Run(0.45) -- (Chat 44) the new round's bots join a batch per step
			t.expect(fake:RosterCount()).toBe(10) -- 5 v 5 again (the human is in the lobby)
			fake:Advance("Intro")
			t.expect(fake:LastState(alice).Phase).toBe("Round")
			t.expect(fake:LastState(alice).Vote).toBeNil()
		end)

		t.it("no votes: a random option wins; a voter who leaves takes the ballot along", function()
			local winners: { [string]: boolean } = {}
			for seed = 1, 12 do
				local fake = playing(1, { Seed = seed })
				toResults(fake)
				fake:Run(12.1)
				fake:Run(10)
				local winner = fake:LastState(fake.Players[1]).Vote.WinnerMapId
				t.expect(winner == "MapA" or winner == "MapB").toBe(true)
				winners[winner] = true
			end
			t.expect(winners).toEqual({ MapA = true, MapB = true })
			-- a leaver's ballot no longer counts
			local fake, players = playing(2)
			toResults(fake)
			fake:Run(12.1)
			t.expect((fake.Machine:SubmitVote(players[1], "MapB"))).toBe(true)
			t.expect((fake.Machine:SubmitVote(players[2], "MapB"))).toBe(true)
			fake:Leave(players[2].CombatantId)
			fake:Run(0.1)
			local counts: { [string]: number } = {}
			local voters: { [string]: { number } } = {}
			for _, option in fake:LastState(players[1]).Vote.Options do
				counts[option.MapId] = option.Votes
				voters[option.MapId] = option.Voters :: { number }
			end
			t.expect(counts.MapB).toBe(1)
			t.expect(voters.MapB).toEqual({ players[1].UserId })
		end)

		t.it("Voters lists each map's voters in vote order; a changed ballot moves to the end of its new map", function()
			local fake, players = playing(3)
			toResults(fake)
			fake:Run(12.1)
			t.expect(fake.Machine:GetPhase()).toBe("Voting")
			for _, option in fake:LastState(players[1]).Vote.Options do
				t.expect(option.Voters).toEqual({}) -- nobody voted yet: empty lists, never nil
			end
			t.expect((fake.Machine:SubmitVote(players[1], "MapA"))).toBe(true)
			t.expect((fake.Machine:SubmitVote(players[2], "MapA"))).toBe(true)
			t.expect((fake.Machine:SubmitVote(players[3], "MapB"))).toBe(true)
			t.expect((fake.Machine:SubmitVote(players[1], "MapB"))).toBe(true) -- changed: now the newest on MapB
			t.expect((fake.Machine:SubmitVote(players[1], "MapA"))).toBe(true) -- and back: the newest on MapA
			t.expect((fake.Machine:SubmitVote(players[3], "MapB"))).toBe(true) -- the same ballot again: no change
			fake:Run(0.1)
			local byMap: { [string]: any } = {}
			for _, option in fake:LastState(players[3]).Vote.Options do
				byMap[option.MapId] = option
			end
			t.expect(byMap.MapA.Voters).toEqual({ players[2].UserId, players[1].UserId })
			t.expect(byMap.MapA.Votes).toBe(2)
			t.expect(byMap.MapB.Voters).toEqual({ players[3].UserId })
			t.expect(byMap.MapB.Votes).toBe(1)
			-- the lock keeps the lists (phase Loading shows the winner with its voters)
			fake:Run(10)
			local locked = fake:LastState(players[2]).Vote
			t.expect(locked.WinnerMapId).toBe("MapA")
			for _, option in locked.Options do
				t.expect(option.Voters).toEqual(byMap[option.MapId].Voters)
			end
		end)

		t.it("(2026-10-11, user request) the vote runs its full VoteDuration, also when every human voted", function()
			-- the user's report: a solo human voted with 8 s left and the countdown jumped to 1 s (Chat 39's early lock)
			local fake, players = playing(1)
			local alice = players[1]
			toResults(fake)
			fake:Run(12.1)
			t.expect(fake.Machine:GetPhase()).toBe("Voting")
			local opened = fake:LastState(alice).Vote.EndsAt
			t.expect(opened).toBeCloseTo(fake.Time + 10, 0.15)
			fake:Run(1.9) -- about 8 s left
			t.expect((fake.Machine:SubmitVote(alice, "MapB"))).toBe(true)
			fake:Run(0.1)
			t.expect(fake:LastState(alice).Vote.EndsAt).toBe(opened) -- the only human voted: EndsAt stays
			t.expect((fake.Machine:SubmitVote(alice, "MapA"))).toBe(true) -- a changed ballot moves nothing either
			fake:Run(opened - fake.Time - 0.05) -- just before 0
			t.expect(fake:LastState(alice).Vote.EndsAt).toBe(opened)
			t.expect(fake.Machine:GetPhase()).toBe("Voting")
			t.expect(fake:LastState(alice).Vote.WinnerMapId).toBeNil()
			fake:Run(0.1) -- 0: the lock, with the last ballot
			t.expect(fake.Machine:GetPhase()).toBe("Loading")
			t.expect(fake:LastState(alice).Vote.WinnerMapId).toBe("MapA")
			t.expect(fake:LastState(alice).Vote.EndsAt).toBe(opened)
			-- two humans, both voted, and a leaver: still the full time
			local fake2, two = playing(2)
			toResults(fake2)
			fake2:Run(12.1)
			local full = fake2:LastState(two[1]).Vote.EndsAt
			t.expect((fake2.Machine:SubmitVote(two[1], "MapA"))).toBe(true)
			t.expect((fake2.Machine:SubmitVote(two[2], "MapB"))).toBe(true)
			fake2:Run(2)
			fake2:Leave(two[2].CombatantId)
			fake2:Run(2)
			t.expect(fake2:LastState(two[1]).Vote.EndsAt).toBe(full)
			t.expect(fake2.Machine:GetPhase()).toBe("Voting")
		end)

		t.it("VoteLockWhenAllVoted = true (Chat 39, off since 2026-10-11): every human voted -> the lock VoteEarlyLock (1.5 s) later, never extended", function()
			-- one human: the first ballot arms the lock (EndsAt moves up), the reveal is not instant
			local fake, players = playing(1, { Config = RotationFakes.config({ VoteLockWhenAllVoted = true }) })
			local alice = players[1]
			toResults(fake)
			fake:Run(12.1)
			t.expect(fake.Machine:GetPhase()).toBe("Voting")
			local opened = fake:LastState(alice).Vote.EndsAt
			local votedAt = fake.Time
			t.expect((fake.Machine:SubmitVote(alice, "MapB"))).toBe(true)
			fake:Run(0.1)
			local vote = fake:LastState(alice).Vote
			t.expect(vote.EndsAt).toBeCloseTo(votedAt + 1.5, 1e-6)
			t.expect(vote.EndsAt < opened).toBe(true)
			t.expect(vote.WinnerMapId).toBeNil()
			-- a changed ballot inside the grace changes the winner but never the lock time
			t.expect((fake.Machine:SubmitVote(alice, "MapA"))).toBe(true)
			fake:Run(0.1)
			t.expect(fake:LastState(alice).Vote.EndsAt).toBeCloseTo(votedAt + 1.5, 1e-6)
			fake:Run(1.4)
			t.expect(fake.Machine:GetPhase()).toBe("Loading")
			t.expect(fake:LastState(alice).Vote.WinnerMapId).toBe("MapA")
			-- two humans: one ballot waits for the other; a leaver without a ballot completes the set
			local fake2, two = playing(2, { Config = RotationFakes.config({ VoteLockWhenAllVoted = true }) })
			toResults(fake2)
			fake2:Run(12.1)
			local full = fake2:LastState(two[1]).Vote.EndsAt
			t.expect((fake2.Machine:SubmitVote(two[1], "MapA"))).toBe(true)
			fake2:Run(0.5)
			t.expect(fake2:LastState(two[1]).Vote.EndsAt).toBe(full)
			fake2:Leave(two[2].CombatantId)
			fake2:Run(0.1)
			t.expect(fake2:LastState(two[1]).Vote.EndsAt < full - 7).toBe(true)
			fake2:Run(1.7)
			t.expect(fake2:LastState(two[1]).Vote.WinnerMapId).toBe("MapA")
			-- without VoteEarlyLock the vote always runs to its end
			local fake3 = playing(1, { Config = RotationFakes.config({ VoteLockWhenAllVoted = true, VoteEarlyLock = false }) })
			toResults(fake3)
			fake3:Run(12.1)
			local endsAt = fake3:LastState(fake3.Players[1]).Vote.EndsAt
			t.expect((fake3.Machine:SubmitVote(fake3.Players[1], "MapA"))).toBe(true)
			fake3:Run(2)
			t.expect(fake3:LastState(fake3.Players[1]).Vote.EndsAt).toBe(endsAt)
			t.expect(fake3.Machine:GetPhase()).toBe("Voting")
		end)

		t.it("three of four maps are offered; a reset before the vote picks a random next round", function()
			local candidates = RotationFakes.defaultCandidates()
			table.insert(candidates, { MapId = "MapC", DisplayName = "Map C", Modes = { "TeamDeathmatch" } })
			table.insert(candidates, { MapId = "MapD", DisplayName = "Map D", Modes = { "CaptureTheFlag" } })
			local config = RotationFakes.config({
				Maps = {
					{ MapId = "MapA", Modes = {} },
					{ MapId = "MapB", Modes = {} },
					{ MapId = "MapC", Modes = {} },
					{ MapId = "MapD", Modes = {} },
				},
			})
			local fake = playing(1, { Candidates = candidates, Config = config })
			toResults(fake)
			fake:Run(12.1)
			t.expect(#fake:LastState(fake.Players[1]).Vote.Options).toBe(3)
			-- a round cut short: no vote at all, still a next round
			local quick = playing(1, { Candidates = candidates, Config = config })
			toResults(quick)
			quick:Advance("Resetting")
			quick:Advance("Lobby")
			quick:Run(0.1)
			t.expect(#quick.Started).toBe(2)
		end)

		t.it("a match abandoned from outside ends the round: lobby, then a new round", function()
			local fake, players = playing(1)
			t.expect((fake.Machine:Deploy(players[1]))).toBe(true)
			fake.Roster = {}
			fake:Advance("Waiting") -- e.g. MatchService recovered from an internal error
			t.expect(fake.Machine:IsDeployed(players[1])).toBe(false)
			fake:Run(0.1)
			t.expect(#fake.Started).toBe(2)
		end)
	end)

	t.describe("disable and overrides", function()
		t.it("disable: bots leave, the round is abandoned, defaults back, humans in the classic flow", function()
			local fake, players = playing(2)
			t.expect((fake.Machine:Deploy(players[1]))).toBe(true)
			local sent = #fake.Sent
			fake.Machine:Disable("Tests")
			t.expect(fake.Machine:IsEnabled()).toBe(false)
			t.expect(fake:BotCount()).toBe(0)
			t.expect(fake.Policy).toBe(false)
			t.expect(fake.Aborted).toEqual({ "Tests" })
			t.expect(fake.PhaseDurations).toBeNil()
			for _, player in players do
				t.expect(fake.Held[player]).toBeNil()
				t.expect(fake.DeployedAttribute[player]).toBe(true)
			end
			t.expect(#fake.Sent).toBe(sent) -- nothing is broadcast while off
			t.expect(fake.Machine:GetState(nil).Phase).toBe("Loading")
			local ok, reason = fake.Machine:SubmitVote(players[1], "MapA")
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Disabled")
			fake:Run(5)
			t.expect(#fake.Started).toBe(1)
			-- and on again: a fresh round, humans back to the lobby
			fake.Machine:Enable()
			t.expect(#fake.Started).toBe(2)
			t.expect(fake.Held[players[1]]).toBe(true)
		end)

		t.it("test overrides shape the round settings, the vote timing and the bot fill", function()
			local fake = RotationFakes.new()
			fake.Machine:SetTestOverrides({
				RoundDuration = 5,
				ScoreLimit = 2,
				ResultsDuration = 1,
				VoteDuration = 2,
				MinTeamSize = 2,
				NoRewards = true,
				Phases = { Intro = 0.5 },
				Seed = 5,
			})
			local alice = fake:AddPlayer("Alice")
			fake.Machine:Enable()
			local settings = fake.Started[1]
			t.expect(settings.Duration).toBe(5)
			t.expect(settings.ScoreLimit).toBe(2)
			t.expect(settings.NoRewards).toBe(true)
			t.expect(settings.Source).toBe("Test")
			t.expect(fake.PhaseDurations).toEqual({ Intro = 0.5, Results = 3, Overtime = 60 })
			fake:Run(0.25)
			t.expect(fake:BotCount()).toBe(4)
			fake:Advance("Intro")
			fake:Advance("Playing")
			toResults(fake)
			fake:Run(1.05)
			t.expect(fake.Machine:GetPhase()).toBe("Voting")
			fake:Run(2.05)
			t.expect(fake:LastState(alice).Vote.WinnerMapId).never.toBeNil()
			t.expect(function()
				fake.Machine:SetTestOverrides({ Nope = 1 } :: any)
			end).toThrow("unknown field")
			t.expect(function()
				fake.Machine:SetTestOverrides({ VoteDuration = -1 })
			end).toThrow("finite number")
			fake.Machine:SetTestOverrides(nil)
			t.expect(fake.Machine:GetTestOverrides()).toEqual({})
		end)

		t.it("a smaller MinTeamSize at the next round: fewer new bots (and fewer prebuilt looks)", function()
			local fake = playing(0)
			t.expect(fake:BotCount()).toBe(10)
			fake.Machine:SetTestOverrides({ MinTeamSize = 3 })
			toResults(fake)
			t.expect(fake.StagedLooks[#fake.StagedLooks]).toBe(6)
			fake:Advance("Resetting")
			fake:Advance("Lobby")
			fake:Run(0.1)
			t.expect(#fake.Started).toBe(2)
			fake:Run(0.3)
			t.expect(fake:BotCount()).toBe(6)
		end)
	end)

	t.describe("fresh bots every round (Chat 44)", function()
		t.it("every round starts with all-new bots (new ids, new names); the finished round's stay through results and vote", function()
			local fake = playing(1)
			local firstIds, firstNames, firstCount = botSet(fake)
			t.expect(firstCount).toBe(10)
			toResults(fake)
			fake:Run(12.1)
			t.expect(fake.Machine:GetPhase()).toBe("Voting")
			local duringVote, _, voteCount = botSet(fake)
			t.expect(voteCount).toBe(10)
			for id in duringVote do
				t.expect(firstIds[id]).toBe(true) -- the results and the vote still have the round's bots
			end
			fake:Run(10.5)
			t.expect(fake.Machine:GetPhase()).toBe("Loading") -- the vote locked
			t.expect(#fake.Machine:GetBots()).toBe(10)
			fake:Advance("Resetting")
			t.expect(#fake.Machine:GetBots()).toBe(10) -- they leave from the next step on, after MatchService's reset
			t.expect(#fake.RemoveLog).toBe(0)
			fake:Run(0.55)
			t.expect(fake.Machine:GetBots()).toEqual({})
			t.expect(fake:BotCount()).toBe(0)
			t.expect(#fake.RemoveLog).toBe(10)
			fake:Advance("Lobby")
			fake:Run(0.1)
			t.expect(#fake.Started).toBe(2)
			fake:Run(0.45) -- the new round's bots join while it loads
			local secondIds, secondNames, secondCount = botSet(fake)
			t.expect(secondCount).toBe(10)
			for id in secondIds do
				t.expect(firstIds[id]).toBeNil()
			end
			for name in secondNames do
				t.expect(firstNames[name]).toBeNil()
			end
			fake:Advance("Intro")
			fake:Advance("Playing")
			t.expect(fake:TeamSizes()[1]).toEqual({ Players = 5, Humans = 0, Bots = 5 })
			t.expect(fake:TeamSizes()[2]).toEqual({ Players = 5, Humans = 0, Bots = 5 })
			-- and a third round: new again, never a name of the two before
			nextRound(fake)
			t.expect(#fake.Started).toBe(3)
			local thirdIds, thirdNames, thirdCount = botSet(fake)
			t.expect(thirdCount).toBe(10)
			for id in thirdIds do
				t.expect(firstIds[id] or secondIds[id]).toBeNil()
			end
			for name in thirdNames do
				t.expect(firstNames[name] or secondNames[name]).toBeNil()
			end
			t.expect(#fake.SpawnLog).toBe(30)
			t.expect(fake:RosterCount()).toBe(10)
		end)

		t.it("the prebuilt looks follow the round: next round's bots when it ends, none while it loads, spares in play, none off", function()
			local fake = RotationFakes.new()
			fake.Machine:Enable()
			t.expect(fake.StagedLooks).toEqual({}) -- the boot round's bots are still to join (nothing prebuilt yet)
			fake:Run(0.45)
			t.expect(fake.StagedLooks).toEqual({ 0 }) -- all joined: no stock while the round loads
			fake:Advance("Intro")
			t.expect(fake.StagedLooks).toEqual({ 0 })
			fake:Advance("Playing")
			t.expect(fake.StagedLooks).toEqual({ 0, 2 }) -- spares: a refill appears with its look at once
			fake:Advance("Ended")
			t.expect(fake.StagedLooks).toEqual({ 0, 2, 10 }) -- the next round's 5 v 5, built during results and vote
			fake:Advance("Results")
			fake:Run(12.1)
			fake:Run(10.5) -- the vote locks: the chosen mode's count again
			t.expect(fake.StagedLooks).toEqual({ 0, 2, 10, 10, 10 })
			fake:Advance("Resetting")
			fake:Run(0.55)
			fake:Advance("Lobby")
			fake:Run(0.1)
			t.expect(fake.StagedLooks).toEqual({ 0, 2, 10, 10, 10 }) -- kept while the new bots join ...
			fake:Run(0.45)
			t.expect(fake.StagedLooks).toEqual({ 0, 2, 10, 10, 10, 0 }) -- ... and dropped once they all took theirs
			t.expect(fake.Machine:Describe().StagedLooks).toBe(0)
			fake:Advance("Intro")
			fake:Advance("Playing")
			t.expect(fake.StagedLooks[#fake.StagedLooks]).toBe(2)
			fake.Machine:Disable("Tests")
			t.expect(fake.StagedLooks[#fake.StagedLooks]).toBe(0) -- nothing prebuilt while the rotation is off
			local swap = fake.Machine:Describe().LastSwap
			t.expect(swap.Spawned).toBe(10)
			t.expect(swap.Wanted).toBe(10)
			t.expect(swap.Stale).toBe(0) -- they had left during the reset already
			t.expect(fake.Machine:Describe().LastRetire.Retired).toBe(10)
		end)

		t.it("bots leave two and join three per step, never in the frame of MatchService's reset or round start", function()
			local fake = playing(0)
			toResults(fake)
			fake:Run(12.1)
			fake:Run(10.5)
			fake:Advance("Resetting")
			t.expect(#fake.RemoveLog).toBe(0) -- nothing in the reset's own frame
			fake.Machine:Step() -- the deferred Step of the same frame (live: after every PhaseChanged)
			t.expect(#fake.RemoveLog).toBe(0)
			local removed: { number } = {}
			for _ = 1, 5 do
				fake:Run(0.1)
				fake.Machine:Step() -- a removal's deferred Step at the same time: no extra batch
				fake.Machine:Step()
				table.insert(removed, #fake.RemoveLog)
			end
			t.expect(removed).toEqual({ 2, 4, 6, 8, 10 })
			fake:Advance("Lobby")
			fake:Run(0.1) -- the next round starts (MatchStarted): no bot in that frame
			t.expect(#fake.Started).toBe(2)
			t.expect(#fake.SpawnLog).toBe(10) -- only round 1's
			local joined: { number } = {}
			for _ = 1, 4 do
				fake:Run(0.1)
				fake.Machine:Step() -- extra Steps at the same time never add an extra batch
				table.insert(joined, #fake.SpawnLog - 10)
			end
			t.expect(joined).toEqual({ 3, 6, 9, 10 })
			t.expect(fake:RosterCount()).toBe(10) -- all in the Loading roster (they spawn at the Intro)
			local described = fake.Machine:Describe()
			t.expect(described.LastSwap.Batches).toBe(4)
			t.expect(described.LastRetire.Batches).toBe(5)
			t.expect(#described.LastRetire.At).toBe(5)
			t.expect(type(described.LastSwap.MaxBatchMs)).toBe("number")
			-- a Loading shorter than the batches: the rest join during the Intro (each spawns as it is admitted);
			-- a deploy lets every one still missing join first
			fake:Advance("Intro")
			fake:Advance("Playing")
			toResults(fake)
			fake:Run(12.1)
			fake:Run(10.5)
			fake:Advance("Resetting")
			fake:Run(0.55)
			fake:Advance("Lobby")
			fake:Run(0.1)
			fake:Run(0.1) -- one batch
			t.expect(#fake.Machine:GetBots()).toBe(3)
			fake:Advance("Intro")
			t.expect(#fake.Machine:GetBots()).toBe(3) -- not inside MatchService's Intro transition
			fake:Run(0.1)
			t.expect(#fake.Machine:GetBots()).toBe(6)
			local alice = fake:AddPlayer("Alice")
			t.expect((fake.Machine:Deploy(alice))).toBe(true)
			t.expect(#fake.SpawnLog).toBe(30) -- the last four joined before the team pick
			t.expect(fake:TeamSizes()[1].Players + fake:TeamSizes()[2].Players).toBe(10) -- one made room for Alice
			t.expect(fake.StagedLooks[#fake.StagedLooks]).toBe(0)
		end)

		t.it("within a round only refills add bots (new ones); deploys take one out; nothing else is replaced", function()
			local fake, players = playing(2)
			local startIds, startNames = botSet(fake)
			local spawned = #fake.SpawnLog
			t.expect(spawned).toBe(10)
			t.expect((fake.Machine:Deploy(players[1]))).toBe(true)
			t.expect((fake.Machine:Deploy(players[2]))).toBe(true)
			fake:Run(20) -- team fills every 2 s
			t.expect(#fake.SpawnLog).toBe(spawned)
			t.expect(#fake.RemoveLog).toBe(2) -- the two that made room
			for _, id in fake.Machine:GetBots() do
				t.expect(startIds[id]).toBe(true)
			end
			-- a deployed human leaves: a NEW bot takes the slot
			local team = fake.Roster[players[1].CombatantId].TeamId
			fake:Leave(players[1].CombatantId)
			fake:Run(0.1)
			t.expect(#fake.SpawnLog).toBe(spawned + 1)
			local refill = fake.SpawnLog[#fake.SpawnLog]
			t.expect(startIds[refill]).toBeNil()
			t.expect(startNames[string.lower(fake.BotNames[refill])]).toBeNil()
			t.expect(fake.Roster[refill].TeamId).toBe(team)
			t.expect(fake:TeamSizes()[team].Players).toBe(5)
			fake:Run(20)
			t.expect(#fake.SpawnLog).toBe(spawned + 1)
			t.expect(#fake.RemoveLog).toBe(2)
			t.expect(fake:RosterCount()).toBe(10)
		end)

		t.it("a round abandoned from outside: its bots leave too and the next round has new ones", function()
			local fake = playing(1)
			local firstIds = botSet(fake)
			fake.Roster = {}
			fake:Advance("Waiting") -- e.g. MatchService recovered from an internal error
			fake:Run(0.1)
			t.expect(#fake.Started).toBe(2)
			fake:Run(0.45)
			local secondIds, _, count = botSet(fake)
			t.expect(count).toBe(10)
			for id in secondIds do
				t.expect(firstIds[id]).toBeNil()
			end
			t.expect(fake:BotCount()).toBe(10)
		end)

		t.it("bots that are not the rotation's stay and count toward the 5 v 5 (fewer new ones, fewer looks)", function()
			local fake = playing(0)
			fake.Bots[999] = true -- someone else's bot (a spec, a dev tool)
			fake.BotNames[999] = "outsider"
			toResults(fake)
			t.expect(fake.StagedLooks[#fake.StagedLooks]).toBe(9)
			fake:Run(12.1)
			fake:Run(10.5)
			fake:Advance("Resetting")
			fake:Run(0.55)
			t.expect(fake.Bots[999]).toBe(true) -- not retired
			t.expect(#fake.RemoveLog).toBe(10)
			fake:Advance("Lobby")
			fake:Run(0.1)
			fake:Run(0.45)
			t.expect(#fake.Machine:GetBots()).toBe(9)
			t.expect(fake.Roster[999]).never.toBeNil()
			t.expect(fake:RosterCount()).toBe(10)
		end)
	end)

	t.describe("friends on the same team (Chat 47)", function()
		t.it("a friend pair: the second joins the first's team, a bot of that team makes room, 5 v 5 kept", function()
			local fake, players = playing(2)
			local alice, bob = players[1], players[2]
			fake:Befriend(alice, bob)
			t.expect((fake.Machine:Deploy(alice))).toBe(true)
			t.expect(teamOf(fake, alice)).toBe(1) -- no friend plays yet: the balance order (tie: team 1)
			t.expect(fake.Machine:Describe().LastDeploy.Rule).toBe("Balance")
			t.expect(fake.FriendAsks).toBe(0) -- only humans are asked about, never bots
			t.expect((fake.Machine:Deploy(bob))).toBe(true)
			t.expect(teamOf(fake, bob)).toBe(1) -- the balance order alone would pick team 2 (fewer humans)
			t.expect(fake.FriendAsks).toBe(1)
			t.expect(fake:TeamSizes()[1]).toEqual({ Players = 5, Humans = 2, Bots = 3 })
			t.expect(fake:TeamSizes()[2]).toEqual({ Players = 5, Humans = 0, Bots = 5 })
			t.expect(fake:BotCount()).toBe(8)
			local last = fake.Machine:Describe().LastDeploy
			t.expect(last.Rule).toBe("Friends")
			t.expect(last.TeamId).toBe(1)
			t.expect(last.Target).toBe(5)
			t.expect(last.Friends).toEqual({ ["1"] = 1 })
			t.expect(last.CombatantId).toBe(bob.CombatantId)
			fake:Run(5) -- the team fills (every 2 s) keep it so
			t.expect(fake:TeamSizes()[1]).toEqual({ Players = 5, Humans = 2, Bots = 3 })
			t.expect(fake:TeamSizes()[2]).toEqual({ Players = 5, Humans = 0, Bots = 5 })
			-- a stranger balances against them
			local carol = fake:AddPlayer("P3")
			t.expect((fake.Machine:Deploy(carol))).toBe(true)
			t.expect(teamOf(fake, carol)).toBe(2)
			t.expect(fake.Machine:Describe().LastDeploy.Rule).toBe("Balance")
		end)

		t.it("two friends deploying in the same frame land together, also as a round opens with its bots still joining", function()
			local fake = RotationFakes.new()
			local alice = fake:AddPlayer("P1")
			local bob = fake:AddPlayer("P2")
			local carol = fake:AddPlayer("P3")
			fake:Befriend(alice, bob)
			fake.Machine:Enable()
			fake:Run(0.1) -- one batch of the round's new bots joined
			fake:Advance("Intro") -- deploys open, the other bots still to join
			t.expect(#fake.Machine:GetBots() < 10).toBe(true)
			-- three requests in one frame: no Step and no time in between
			t.expect((fake.Machine:Deploy(bob))).toBe(true)
			t.expect((fake.Machine:Deploy(carol))).toBe(true)
			t.expect((fake.Machine:Deploy(alice))).toBe(true)
			local friendsTeam = teamOf(fake, bob) :: number
			t.expect(teamOf(fake, alice)).toBe(friendsTeam)
			t.expect(teamOf(fake, carol)).toBe(3 - friendsTeam)
			t.expect(fake:TeamSizes()[friendsTeam]).toEqual({ Players = 5, Humans = 2, Bots = 3 })
			t.expect(fake:TeamSizes()[3 - friendsTeam]).toEqual({ Players = 5, Humans = 1, Bots = 4 })
		end)

		t.it("a group of three, then four: one team while it has room; strangers balance against them", function()
			local fake, players = playing(6)
			local a, b, c, d, stranger, stranger2 = players[1], players[2], players[3], players[4], players[5], players[6]
			-- b and c are friends of a and of each other; d is only a's friend
			befriendAll(fake, { a, b, c })
			fake:Befriend(a, d)
			deployAll(t, fake, { b, stranger, c })
			t.expect(teamOf(fake, b)).toBe(1)
			t.expect(teamOf(fake, stranger)).toBe(2)
			t.expect(teamOf(fake, c)).toBe(1)
			deployAll(t, fake, { a })
			t.expect(teamOf(fake, a)).toBe(1)
			t.expect(fake.Machine:Describe().LastDeploy.Friends).toEqual({ ["1"] = 2 })
			t.expect(fake:TeamSizes()[1]).toEqual({ Players = 5, Humans = 3, Bots = 2 })
			-- d's only friend (a) plays on team 1: the group of four is complete
			deployAll(t, fake, { d })
			t.expect(teamOf(fake, d)).toBe(1)
			t.expect(fake:TeamSizes()[1]).toEqual({ Players = 5, Humans = 4, Bots = 1 })
			t.expect(fake:TeamSizes()[2]).toEqual({ Players = 5, Humans = 1, Bots = 4 })
			deployAll(t, fake, { stranger2 })
			t.expect(teamOf(fake, stranger2)).toBe(2)
			t.expect(fake:TeamSizes()[2]).toEqual({ Players = 5, Humans = 2, Bots = 3 })
			fake:Run(5)
			t.expect(fake:RosterCount()).toBe(10)
		end)

		t.it("a team full of humans takes no more: the next friend goes by the balance order, 5 v 5 kept", function()
			local fake, players = playing(7)
			local friends = { players[1], players[2], players[3], players[4], players[5], players[6] }
			befriendAll(fake, friends)
			deployAll(t, fake, { players[1], players[2], players[3], players[4], players[5] })
			t.expect(fake:TeamSizes()[1]).toEqual({ Players = 5, Humans = 5, Bots = 0 })
			t.expect(fake:TeamSizes()[2]).toEqual({ Players = 5, Humans = 0, Bots = 5 })
			-- the sixth friend: 6 humans keep the target at 5, team 1 is full of humans
			deployAll(t, fake, { players[6] })
			t.expect(teamOf(fake, players[6])).toBe(2)
			local last = fake.Machine:Describe().LastDeploy
			t.expect(last.Rule).toBe("FriendsFull")
			t.expect(last.Friends).toEqual({ ["1"] = 5 })
			t.expect(fake:TeamSizes()[2]).toEqual({ Players = 5, Humans = 1, Bots = 4 })
			deployAll(t, fake, { players[7] }) -- a stranger: team 1 is full anyway
			t.expect(teamOf(fake, players[7])).toBe(2)
			t.expect(fake:TeamSizes()[1]).toEqual({ Players = 5, Humans = 5, Bots = 0 })
			t.expect(fake:TeamSizes()[2]).toEqual({ Players = 5, Humans = 2, Bots = 3 })
		end)

		t.it("above 10 humans the teams grow as before, and the friends' team takes another friend once it has room", function()
			local fake, players = playing(12)
			-- players 1-7 are friends, 8-12 strangers
			befriendAll(fake, { players[1], players[2], players[3], players[4], players[5], players[6], players[7] })
			deployAll(t, fake, { players[1], players[2], players[3], players[4], players[5], players[6] })
			t.expect(teamOf(fake, players[6])).toBe(2) -- team 1 full of friends
			deployAll(t, fake, { players[8], players[9], players[10], players[11] })
			t.expect(fake:TeamSizes()[1]).toEqual({ Players = 5, Humans = 5, Bots = 0 })
			t.expect(fake:TeamSizes()[2]).toEqual({ Players = 5, Humans = 5, Bots = 0 })
			-- the 11th human: the target grows to 6, team 1 (five friends) has room again
			deployAll(t, fake, { players[7] })
			t.expect(teamOf(fake, players[7])).toBe(1)
			local last = fake.Machine:Describe().LastDeploy
			t.expect(last.Target).toBe(6)
			t.expect(last.Friends).toEqual({ ["1"] = 5, ["2"] = 1 })
			t.expect(fake:TeamSizes()[1]).toEqual({ Players = 6, Humans = 6, Bots = 0 })
			t.expect(fake:TeamSizes()[2]).toEqual({ Players = 6, Humans = 5, Bots = 1 }) -- a bot fills team 2 to 6
			-- the 12th: team 1 is full again (6 of 6), the stranger takes team 2's bot slot
			deployAll(t, fake, { players[12] })
			t.expect(teamOf(fake, players[12])).toBe(2)
			t.expect(fake:TeamSizes()[2]).toEqual({ Players = 6, Humans = 6, Bots = 0 })
			t.expect(fake:BotCount()).toBe(0)
		end)

		t.it("friends on both teams: the team with more of them; a tie goes to the balance order", function()
			local fake, players = playing(6)
			local a, b, c, d, e, f = players[1], players[2], players[3], players[4], players[5], players[6]
			deployAll(t, fake, { a, b, c, d }) -- strangers: a, c on team 1; b, d on team 2
			t.expect({ teamOf(fake, a), teamOf(fake, b), teamOf(fake, c), teamOf(fake, d) }).toEqual({ 1, 2, 1, 2 })
			fake.TeamScores[2] = 5 -- the balance order would now pick team 1 (lower score)
			fake:Befriend(e, a) -- one friend on team 1
			fake:Befriend(e, b) -- two on team 2
			fake:Befriend(e, d)
			deployAll(t, fake, { e })
			t.expect(teamOf(fake, e)).toBe(2)
			t.expect(fake.Machine:Describe().LastDeploy.Friends).toEqual({ ["1"] = 1, ["2"] = 2 })
			-- one friend on each team: the balance order (team 1 has fewer humans now)
			fake:Befriend(f, a)
			fake:Befriend(f, b)
			deployAll(t, fake, { f })
			t.expect(teamOf(fake, f)).toBe(1)
			local last = fake.Machine:Describe().LastDeploy
			t.expect(last.Friends).toEqual({ ["1"] = 1, ["2"] = 1 })
			t.expect(last.Rule).toBe("Friends")
		end)

		t.it("FollowUserId (a real FriendLinks): the follower joins the one it followed; a chain is one group", function()
			local fake = RotationFakes.new()
			local links = FriendLinks.new({
				IsFriendsWith = function(_player: any, _userId: number): boolean?
					return false
				end,
			})
			fake.FriendLookup = function(player: any, other: any): boolean
				return links:AreFriends(player.UserId, other.UserId)
			end
			-- (two-letter names: never a bot's username, so no namesake bot leaves first)
			local host = fake:AddPlayer("H1")
			local follower = fake:AddPlayer("F1", { FollowUserId = host.UserId })
			local stranger = fake:AddPlayer("S1")
			local late = fake:AddPlayer("L1", { FollowUserId = follower.UserId }) -- followed the follower
			for _, player in fake.Players do
				links:AddPlayer(player)
			end
			fake.Machine:Enable()
			fake:Run(0.45)
			fake:Advance("Intro")
			fake:Advance("Playing")
			deployAll(t, fake, { host, follower, stranger })
			t.expect(teamOf(fake, host)).toBe(1)
			t.expect(teamOf(fake, follower)).toBe(1) -- the balance order alone: team 2
			t.expect(teamOf(fake, stranger)).toBe(2)
			-- in the next round L1 deploys first; the host (whom L1 never followed: L1 followed F1, who followed the
			-- host) joins it where the balance order would pick the other team: one group
			nextRound(fake)
			deployAll(t, fake, { late, host })
			t.expect(teamOf(fake, late)).toBe(1)
			t.expect(teamOf(fake, host)).toBe(1)
			t.expect(fake.Machine:Describe().LastDeploy.Rule).toBe("Friends")
			deployAll(t, fake, { stranger })
			t.expect(teamOf(fake, stranger)).toBe(2)
		end)

		t.it("an unknown friendship (request not answered yet, or failed) is 'not friends': a deploy never waits, never asks the web", function()
			local asked = 0
			local links = FriendLinks.new({
				IsFriendsWith = function(_player: any, _userId: number): boolean?
					asked += 1
					return true
				end,
			})
			local fake = RotationFakes.new()
			fake.FriendLookup = function(player: any, other: any): boolean
				return links:AreFriends(player.UserId, other.UserId)
			end
			local alice = fake:AddPlayer("P1")
			local bob = fake:AddPlayer("P2")
			links:AddPlayer(alice)
			links:AddPlayer(bob)
			fake.Machine:Enable()
			fake:Run(0.45)
			fake:Advance("Intro")
			fake:Advance("Playing")
			deployAll(t, fake, { alice, bob })
			t.expect(teamOf(fake, alice)).toBe(1)
			t.expect(teamOf(fake, bob)).toBe(2) -- their friendship is not known yet
			t.expect(asked).toBe(0)
			t.expect(fake.FriendAsks).toBe(1) -- the deploy read the cache once (Alice)
			-- the background request answers; from the next round on they play together
			t.expect(links:Step()).toBe(true)
			t.expect(asked).toBe(1)
			nextRound(fake)
			deployAll(t, fake, { alice, bob })
			t.expect(teamOf(fake, bob)).toBe(teamOf(fake, alice))
			t.expect(asked).toBe(1)
		end)

		t.it("a friend in the lobby or gone counts for nothing; a failing lookup is 'not friends'", function()
			local fake, players = playing(3)
			local alice, bob, carol = players[1], players[2], players[3]
			fake:Befriend(alice, bob)
			deployAll(t, fake, { carol, alice }) -- bob still in the lobby
			t.expect(teamOf(fake, alice)).toBe(2)
			t.expect(fake.Machine:Describe().LastDeploy.Rule).toBe("Balance")
			fake:Leave(alice.CombatantId)
			fake:Run(0.1) -- a bot takes alice's slot
			deployAll(t, fake, { bob })
			t.expect(fake.Machine:Describe().LastDeploy.Rule).toBe("Balance")
			t.expect(fake.Machine:Describe().LastDeploy.Friends).toEqual({})
			t.expect(teamOf(fake, bob)).toBe(2) -- fewer humans
			-- the lookup raises: the deploy goes on with the balance order
			local fake2, two = playing(2)
			fake2.FriendLookup = function(_player: any, _other: any): boolean
				error("lookup down")
			end
			deployAll(t, fake2, { two[1], two[2] })
			t.expect(teamOf(fake2, two[1])).toBe(1)
			t.expect(teamOf(fake2, two[2])).toBe(2)
		end)

		t.it("a test pair (TestOverrides.Friends) makes any combatant a friend: a bot stands in for a deployed friend", function()
			local fake, players = playing(1)
			local alice = players[1]
			local standIn: number? = nil -- team 2's oldest bot (the balance order picks team 1)
			for id, entry in fake.Roster do
				if entry.TeamId == 2 and entry.Kind == "Bot" and (standIn == nil or id < (standIn :: number)) then
					standIn = id
				end
			end
			fake.Machine:SetTestOverrides({ Friends = { { alice.CombatantId, standIn :: number } } })
			t.expect((fake.Machine:Deploy(alice))).toBe(true)
			t.expect(teamOf(fake, alice)).toBe(2)
			t.expect(fake.Roster[standIn :: number]).never.toBeNil() -- the newest bot made room, not the stand-in
			t.expect(fake:TeamSizes()[2]).toEqual({ Players = 5, Humans = 1, Bots = 4 })
			t.expect(fake:TeamSizes()[1]).toEqual({ Players = 5, Humans = 0, Bots = 5 })
			t.expect(fake.Machine:Describe().LastDeploy.Rule).toBe("Friends")
			t.expect(function()
				fake.Machine:SetTestOverrides({ Friends = { { 1 } } } :: any)
			end).toThrow("Friends must be")
			t.expect(function()
				fake.Machine:SetTestOverrides({ Friends = { "x" } } :: any)
			end).toThrow("Friends must be")
			t.expect(function()
				fake.Machine:SetTestOverrides({ Friends = 3 } :: any)
			end).toThrow("Friends must be a table")
			fake.Machine:SetTestOverrides(nil)
			t.expect(fake.Machine:GetTestOverrides().Friends).toBeNil()
		end)
	end)

	t.describe("mode options (map voting 2026-10-22)", function()
		t.it("one card per mode, CTF · TDM · FFA, each on a map: the round just played keeps its map (REPLAY), the others avoid it", function()
			local fake, players = modePlaying(1)
			local first = fake.Started[1]
			local other = if first.MapId == "MapA" then "MapB" else "MapA"
			toResults(fake)
			fake:Run(12.1)
			t.expect(fake.Machine:GetPhase()).toBe("Voting")
			local vote = fake:LastState(players[1]).Vote
			t.expect(#vote.Options).toBe(3)
			for index, modeId in { "CaptureTheFlag", "TeamDeathmatch", "FreeForAll" } do
				local option = vote.Options[index]
				local replay = modeId == first.ModeId
				t.expect(option.ModeId).toBe(modeId)
				t.expect(option.MapId).toBe(if replay then first.MapId else other)
				t.expect(option.Id).toBe(option.MapId .. ":" .. modeId)
				t.expect(option.Replay).toBe(replay)
				t.expect(option.DisplayName).toBe(if option.MapId == "MapA" then "Map A" else "Map B")
				t.expect(option.Votes).toBe(0)
				t.expect(option.Voters).toEqual({})
			end
			t.expect(vote.MyVote).toBeNil()
			t.expect(vote.WinnerOptionId).toBeNil()
			t.expect(vote.WinnerMapId).toBeNil()
			t.expect(fake.Machine:Describe().PreviousMapId).toBe(first.MapId)
		end)

		t.it("ballots by option id: change, the same ballot again, a bare map id is no option, the first card on a map", function()
			local fake, players = modePlaying(3)
			local alice, bob, carol = players[1], players[2], players[3]
			toResults(fake)
			fake:Run(12.1)
			local options = fake:LastState(alice).Vote.Options
			local ctf, tdm, ffa = options[1].Id, options[2].Id, options[3].Id
			t.expect((fake.Machine:SubmitVote(alice, ctf))).toBe(true)
			t.expect((fake.Machine:SubmitVote(bob, ffa))).toBe(true)
			t.expect((fake.Machine:SubmitVote(carol, ffa))).toBe(true)
			t.expect((fake.Machine:SubmitVote(bob, tdm))).toBe(true) -- changed
			t.expect((fake.Machine:SubmitVote(alice, ffa))).toBe(true) -- changed: now the newest on FFA
			t.expect((fake.Machine:SubmitVote(carol, ffa))).toBe(true) -- the same ballot again: no change
			local ok, reason = fake.Machine:SubmitVote(bob, options[1].MapId)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotAnOption") -- a map id names no card: the request is resolved first
			ok, reason = fake.Machine:SubmitVote(bob, "Lobby")
			t.expect(reason).toBe("NotAnOption")
			-- ResolveVoteOption: an option id as it is, a map id = the first card on that map, else nothing
			local id, mapId = fake.Machine:ResolveVoteOption(nil, options[1].MapId)
			t.expect(id).toBe(ctf)
			t.expect(mapId).toBe(options[1].MapId)
			t.expect((fake.Machine:ResolveVoteOption(tdm, nil))).toBe(tdm)
			t.expect((fake.Machine:ResolveVoteOption("MapZ:TeamDeathmatch", nil))).toBeNil()
			t.expect((fake.Machine:ResolveVoteOption(nil, "MapZ"))).toBeNil()
			fake:Run(0.1) -- counts are broadcast on the next step
			local mine = fake:LastState(bob).Vote
			t.expect(mine.MyVote).toBe(tdm)
			t.expect(fake:LastState(alice).Vote.MyVote).toBe(ffa)
			t.expect(fake:LastState(carol).Vote.MyVote).toBe(ffa)
			local byId: { [string]: any } = {}
			for _, option in mine.Options do
				byId[option.Id] = option
			end
			t.expect(byId[ctf].Votes).toBe(0)
			t.expect(byId[ctf].Voters).toEqual({})
			t.expect(byId[tdm].Votes).toBe(1)
			t.expect(byId[tdm].Voters).toEqual({ bob.UserId })
			t.expect(byId[ffa].Votes).toBe(2)
			t.expect(byId[ffa].Voters).toEqual({ carol.UserId, alice.UserId }) -- vote order: alice's changed ballot is newer
			t.expect(fake:LastState(carol).Vote.Options).toEqual(mine.Options) -- the same lists for every recipient
			-- a leaver takes the ballot along
			fake:Leave(carol.CombatantId)
			fake:Run(0.1)
			local after: { [string]: any } = {}
			for _, option in fake:LastState(alice).Vote.Options do
				after[option.Id] = option
			end
			t.expect(after[ffa].Votes).toBe(1)
			t.expect(after[ffa].Voters).toEqual({ alice.UserId })
		end)

		t.it("the winner sets the map AND the mode (no pick after the lock): the REPLAY card plays the same round again", function()
			local fake, players = modePlaying(1)
			local first = fake.Started[1]
			toResults(fake)
			fake:Run(12.1)
			local replay = optionFor(fake:LastState(players[1]).Vote, first.ModeId)
			t.expect(replay.Replay).toBe(true)
			t.expect((fake.Machine:SubmitVote(players[1], replay.Id))).toBe(true)
			fake:Run(10.5)
			local state = fake:LastState(players[1])
			t.expect(state.Phase).toBe("Loading")
			t.expect(state.Vote.WinnerOptionId).toBe(replay.Id)
			t.expect(state.Vote.WinnerMapId).toBe(first.MapId)
			t.expect(state.Vote.MyVote).toBe(replay.Id)
			t.expect(state.MapId).toBe(first.MapId)
			t.expect(state.ModeId).toBe(first.ModeId) -- the map-only lock's PickMode would have changed the mode
			t.expect(fake.Machine:GetNextRound()).toEqual({ MapId = first.MapId, ModeId = first.ModeId, Pinned = false })
			local ok, reason = fake.Machine:SubmitVote(players[1], replay.Id)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotVoting")
			fake:Advance("Resetting")
			fake:Run(0.55)
			fake:Advance("Lobby")
			fake:Run(0.1)
			t.expect(#fake.Started).toBe(2)
			t.expect(fake.Started[2].MapId).toBe(first.MapId)
			t.expect(fake.Started[2].ModeId).toBe(first.ModeId)
			fake:Run(0.5)
			fake:Advance("Intro")
			t.expect(fake:LastState(players[1]).Vote).toBeNil() -- the next round's Intro clears the reveal
		end)

		t.it("another card wins: its map and mode next (free-for-all as one pool of 8), and the next vote's REPLAY follows it", function()
			local fake, players = modePlaying(1)
			local first = fake.Started[1]
			toResults(fake)
			fake:Run(12.1)
			local vote = fake:LastState(players[1]).Vote
			local pick = optionFor(vote, if first.ModeId == "FreeForAll" then "TeamDeathmatch" else "FreeForAll")
			t.expect(pick.Replay).toBe(false)
			t.expect((fake.Machine:SubmitVote(players[1], pick.Id))).toBe(true)
			fake:Run(10.5)
			t.expect(fake:LastState(players[1]).Vote.WinnerOptionId).toBe(pick.Id)
			-- (Chat 44) the next round's bot looks: the chosen mode's count (FFA: one pool of MinPlayers 8; TDM: 5 v 5)
			t.expect(fake.StagedLooks[#fake.StagedLooks]).toBe(if pick.ModeId == "FreeForAll" then 8 else 10)
			fake:Advance("Resetting")
			fake:Run(0.55)
			fake:Advance("Lobby")
			fake:Run(0.1)
			t.expect(fake.Started[2].MapId).toBe(pick.MapId)
			t.expect(fake.Started[2].ModeId).toBe(pick.ModeId)
			fake:Run(0.5)
			fake:Advance("Intro")
			fake:Advance("Playing")
			if pick.ModeId == "FreeForAll" then
				t.expect(fake:TeamSizes()[0]).toEqual({ Players = 8, Humans = 0, Bots = 8 })
				t.expect(fake.Started[2].Duration).toBe(300)
				t.expect(fake.Started[2].ScoreLimit).toBe(15)
			else
				t.expect(fake:TeamSizes()[1].Players + fake:TeamSizes()[2].Players).toBe(10)
			end
			toResults(fake)
			fake:Run(12.1)
			local again = fake:LastState(players[1]).Vote
			t.expect(#again.Options).toBe(3)
			for _, option in again.Options do
				t.expect(option.Replay).toBe(option.ModeId == pick.ModeId)
				if option.ModeId == pick.ModeId then
					t.expect(option.MapId).toBe(pick.MapId)
				else
					t.expect(option.MapId ~= pick.MapId).toBe(true)
				end
			end
		end)

		t.it("no votes: a random card wins (every mode can); a tie: a random one of the tied", function()
			local winners: { [string]: boolean } = {}
			for seed = 1, 24 do
				local fake = modePlaying(1, { Seed = seed })
				toResults(fake)
				fake:Run(12.1)
				fake:Run(10)
				local vote = fake:LastState(fake.Players[1]).Vote
				local winner: any = nil
				for _, option in vote.Options do
					if option.Id == vote.WinnerOptionId then
						winner = option
					end
				end
				t.expect(winner).never.toBeNil()
				t.expect(vote.WinnerMapId).toBe(winner.MapId)
				t.expect(fake:LastState(fake.Players[1]).ModeId).toBe(winner.ModeId)
				winners[winner.ModeId] = true
			end
			t.expect(winners).toEqual({ CaptureTheFlag = true, TeamDeathmatch = true, FreeForAll = true })
			local tied: { [string]: boolean } = {}
			for seed = 1, 16 do
				local fake, players = modePlaying(2, { Seed = seed })
				toResults(fake)
				fake:Run(12.1)
				local options = fake:LastState(players[1]).Vote.Options
				t.expect((fake.Machine:SubmitVote(players[1], options[1].Id))).toBe(true)
				t.expect((fake.Machine:SubmitVote(players[2], options[3].Id))).toBe(true)
				fake:Run(10)
				local winner = fake:LastState(players[1]).Vote.WinnerOptionId
				t.expect(winner == options[1].Id or winner == options[3].Id).toBe(true)
				tied[if winner == options[1].Id then "first" else "third"] = true
			end
			t.expect(tied).toEqual({ first = true, third = true })
		end)

		t.it("the vote runs its full VoteDuration (EndsAt never moves); a mode nobody hosts drops out", function()
			local fake, players = modePlaying(1)
			toResults(fake)
			fake:Run(12.1)
			local opened = fake:LastState(players[1]).Vote.EndsAt
			t.expect(opened).toBeCloseTo(fake.Time + 10, 0.15)
			fake:Run(1.9)
			t.expect((fake.Machine:SubmitVote(players[1], fake:LastState(players[1]).Vote.Options[2].Id))).toBe(true)
			fake:Run(opened - fake.Time - 0.05)
			t.expect(fake.Machine:GetPhase()).toBe("Voting")
			t.expect(fake:LastState(players[1]).Vote.EndsAt).toBe(opened)
			fake:Run(0.1)
			t.expect(fake.Machine:GetPhase()).toBe("Loading")
			-- the maps host TDM and CTF only: two cards, in VoteModes order
			local teamOnly = modePlaying(1, { Candidates = RotationFakes.defaultCandidates() })
			toResults(teamOnly)
			teamOnly:Run(12.1)
			local options = teamOnly:LastState(teamOnly.Players[1]).Vote.Options
			t.expect(#options).toBe(2)
			t.expect(options[1].ModeId).toBe("CaptureTheFlag")
			t.expect(options[2].ModeId).toBe("TeamDeathmatch")
		end)

		t.it("VoteReplay = false: the mode just played takes the other map like the others (no REPLAY card)", function()
			local fake, players = modePlaying(1, { Config = RotationFakes.modeConfig({ VoteReplay = false }) })
			local first = fake.Started[1]
			toResults(fake)
			fake:Run(12.1)
			for _, option in fake:LastState(players[1]).Vote.Options do
				t.expect(option.MapId ~= first.MapId).toBe(true)
				t.expect(option.Replay).toBe(false)
			end
		end)

		t.it("VoteModes nil (the rollback): map cards as before, Id = MapId, no ModeId / Replay; WinnerOptionId = WinnerMapId", function()
			local fake, players = playing(1)
			toResults(fake)
			fake:Run(12.1)
			local vote = fake:LastState(players[1]).Vote
			t.expect(#vote.Options).toBe(2)
			for _, option in vote.Options do
				t.expect(option.Id).toBe(option.MapId)
				t.expect(option.ModeId).toBeNil()
				t.expect(option.Replay).toBeNil()
			end
			t.expect((fake.Machine:ResolveVoteOption(nil, "MapB"))).toBe("MapB")
			t.expect((fake.Machine:ResolveVoteOption("MapB", nil))).toBe("MapB")
			t.expect((fake.Machine:SubmitVote(players[1], "MapB"))).toBe(true)
			fake:Run(10.5)
			local locked = fake:LastState(players[1]).Vote
			t.expect(locked.MyVote).toBe("MapB")
			t.expect(locked.WinnerMapId).toBe("MapB")
			t.expect(locked.WinnerOptionId).toBe("MapB")
		end)

		t.it("free-for-all rounds: one pool (TeamId 0) of MinPlayers 8, a deploy joins it and a bot makes room, leavers are refilled", function()
			local fake, players = playing(2, {
				Config = RotationFakes.modeConfig({ Maps = { { MapId = "MapA", Modes = { "FreeForAll" } } } }),
				Candidates = { { MapId = "MapA", DisplayName = "Map A", Modes = { "FreeForAll" } } },
			})
			local settings = fake.Started[1]
			t.expect(settings.ModeId).toBe("FreeForAll")
			t.expect(settings.Duration).toBe(300) -- the arcade FFA's 5:00 and 15 splats
			t.expect(settings.ScoreLimit).toBe(15)
			t.expect(fake.PhaseDurations).toEqual({ Results = 22 }) -- results + vote; free-for-all has no overtime cap
			t.expect(fake:BotCount()).toBe(8)
			t.expect(fake:TeamSizes()[0]).toEqual({ Players = 8, Humans = 0, Bots = 8 })
			t.expect(fake:TeamSizes()[1].Players + fake:TeamSizes()[2].Players).toBe(0)
			local alice, bob = players[1], players[2]
			local ok, reason = fake.Machine:Deploy(alice)
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(fake.Roster[alice.CombatantId].TeamId).toBe(0)
			t.expect(fake:TeamSizes()[0]).toEqual({ Players = 8, Humans = 1, Bots = 7 })
			local last = fake.Machine:Describe().LastDeploy
			t.expect(last.Rule).toBe("FreeForAll")
			t.expect(last.TeamId).toBe(0)
			t.expect(last.Target).toBe(8)
			t.expect(fake.FriendAsks).toBe(0) -- no friends rule without teams
			t.expect((fake.Machine:Deploy(bob))).toBe(true)
			t.expect(fake:TeamSizes()[0]).toEqual({ Players = 8, Humans = 2, Bots = 6 })
			fake:Run(5) -- the team fills (every 2 s) keep it so
			t.expect(fake:TeamSizes()[0]).toEqual({ Players = 8, Humans = 2, Bots = 6 })
			fake:Leave(alice.CombatantId)
			fake:Run(0.1)
			t.expect(fake:TeamSizes()[0]).toEqual({ Players = 8, Humans = 1, Bots = 7 }) -- a new bot took alice's place
			-- the admin's bots override (TestOverrides.MinTeamSize) sizes the pool too
			fake.Machine:SetTestOverrides({ MinTeamSize = 4 })
			fake:Run(2.1)
			t.expect(fake:TeamSizes()[0]).toEqual({ Players = 4, Humans = 1, Bots = 3 })
		end)
	end)
end
