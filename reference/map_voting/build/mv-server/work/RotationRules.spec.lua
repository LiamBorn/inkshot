--!strict
-- Rotation/RotationRules (Chat 31): team target size, team pick, bot swap math, vote options / tally / ties /
-- no votes, mode choice per map (Documentation/WAVE_H.md §3, §4.1). Pure; seeded randomness.
-- (map voting 2026-10-22, mv-server) The vote's mode options: PickModeOptions (one per mode in VoteModes order, the
-- REPLAY card keeps the map just played, the others avoid it, a mode nobody hosts drops out, the replay switch, the
-- arcade one-map pool), OptionId, ResolveVoteOption, TallyVotes on option ids; the map-only rule unchanged.

local ServerScriptService = game:GetService("ServerScriptService")

local RotationRules = require(ServerScriptService.Server.Services.RotationService.RotationRules)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function bot(id: number, alive: boolean?, managed: boolean?): RotationRules.BotSlot
	return { Id = id, Alive = alive ~= false, Managed = managed ~= false }
end

local function bots(first: number, count: number): { RotationRules.BotSlot }
	local list: { RotationRules.BotSlot } = {}
	for id = first, first + count - 1 do
		table.insert(list, bot(id))
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("TargetTeamSize", function()
		t.it("keeps MinTeamSize while humans fit, grows with ceil(humans / teams), caps at the server size", function()
			t.expect(RotationRules.TargetTeamSize(8, 0, 2, 20)).toBe(8)
			t.expect(RotationRules.TargetTeamSize(8, 1, 2, 20)).toBe(8)
			t.expect(RotationRules.TargetTeamSize(8, 16, 2, 20)).toBe(8)
			t.expect(RotationRules.TargetTeamSize(8, 17, 2, 20)).toBe(9)
			t.expect(RotationRules.TargetTeamSize(8, 20, 2, 20)).toBe(10)
			t.expect(RotationRules.TargetTeamSize(8, 26, 2, 20)).toBe(10) -- above the server size: capped
			-- a server smaller than 2 x MinTeamSize still fills to MinTeamSize ("at least 8 v 8")
			t.expect(RotationRules.TargetTeamSize(8, 3, 2, 12)).toBe(8)
			t.expect(RotationRules.TargetTeamSize(2, 5, 2, 20)).toBe(3)
			-- the shipped numbers (MinTeamSize 5 since 2026-10-04, MaxPlayers 20): 5 v 5 up to 10 humans, then
			-- ceil(humans / 2) per team up to 10 v 10
			t.expect(RotationRules.TargetTeamSize(5, 0, 2, 20)).toBe(5)
			t.expect(RotationRules.TargetTeamSize(5, 10, 2, 20)).toBe(5)
			t.expect(RotationRules.TargetTeamSize(5, 11, 2, 20)).toBe(6)
			t.expect(RotationRules.TargetTeamSize(5, 20, 2, 20)).toBe(10)
			t.expect(function()
				RotationRules.TargetTeamSize(-1, 0, 2, 20)
			end).toThrow("minTeamSize")
		end)
	end)

	t.describe("PickTeam", function()
		t.it("fewer players first, then fewer humans, then the lower score, then the lower TeamId", function()
			t.expect(RotationRules.PickTeam({
				{ TeamId = 1, Players = 8, Humans = 0, Score = 0 },
				{ TeamId = 2, Players = 7, Humans = 3, Score = 9 },
			})).toBe(2)
			t.expect(RotationRules.PickTeam({
				{ TeamId = 1, Players = 8, Humans = 2, Score = 0 },
				{ TeamId = 2, Players = 8, Humans = 1, Score = 9 },
			})).toBe(2)
			t.expect(RotationRules.PickTeam({
				{ TeamId = 1, Players = 8, Humans = 1, Score = 12 },
				{ TeamId = 2, Players = 8, Humans = 1, Score = 3 },
			})).toBe(2)
			t.expect(RotationRules.PickTeam({
				{ TeamId = 2, Players = 8, Humans = 1, Score = 3 },
				{ TeamId = 1, Players = 8, Humans = 1, Score = 3 },
			})).toBe(1)
			t.expect(RotationRules.PickTeam({})).toBeNil()
		end)
	end)

	t.describe("PickTeam with friends (Chat 47)", function()
		local function team(teamId: number, players: number, humans: number, friends: number?, score: number?): RotationRules.TeamCount
			return { TeamId = teamId, Players = players, Humans = humans, Score = score or 0, Friends = friends }
		end

		t.it("joins the friend's team over the balance order; a bot of that team makes room", function()
			-- a friend plays on team 1 (1 human + 4 bots); team 2 has fewer humans, the balance order would pick it
			local teams = { team(1, 5, 1, 1), team(2, 5, 0, 0) }
			local target = RotationRules.TargetTeamSize(5, 2, 2, 20)
			t.expect(RotationRules.PickTeam(teams, target)).toBe(1)
			t.expect(RotationRules.JoinsFriends(teams, 1)).toBe(true)
			t.expect(teams[1].Players + 1 > target).toBe(true) -- so one of team 1's bots leaves
			-- even when the friend's team has more players and a higher score
			t.expect(RotationRules.PickTeam({ team(1, 3, 0, 0), team(2, 6, 3, 1, 50) }, 5)).toBe(2)
		end)

		t.it("friends on both teams: the team with more of them; a tie goes to the balance order", function()
			t.expect(RotationRules.PickTeam({ team(1, 5, 1, 1), team(2, 5, 2, 2) }, 5)).toBe(2)
			t.expect(RotationRules.PickTeam({ team(1, 5, 3, 2), team(2, 5, 1, 1) }, 5)).toBe(1)
			-- 1 v 1 friends: fewer humans
			t.expect(RotationRules.PickTeam({ team(1, 5, 3, 1), team(2, 5, 2, 1) }, 5)).toBe(2)
			-- 1 v 1 friends, equal humans: the lower score, then the lower TeamId
			t.expect(RotationRules.PickTeam({ team(1, 5, 2, 1, 7), team(2, 5, 2, 1, 3) }, 5)).toBe(2)
			t.expect(RotationRules.PickTeam({ team(2, 5, 2, 1), team(1, 5, 2, 1) }, 5)).toBe(1)
			t.expect(RotationRules.JoinsFriends({ team(1, 5, 2, 0), team(2, 5, 2, 1) }, 1)).toBe(false)
			t.expect(RotationRules.JoinsFriends({ team(1, 5, 2, 0) }, nil)).toBe(false)
		end)

		t.it("a team full of humans takes no more: the friends there count for nothing", function()
			-- five friends fill team 1 (target 5 with 6 humans): the sixth goes by the balance order
			local target = RotationRules.TargetTeamSize(5, 6, 2, 20)
			t.expect(target).toBe(5)
			local teams = { team(1, 5, 5, 5), team(2, 5, 0, 0) }
			t.expect(RotationRules.PickTeam(teams, target)).toBe(2)
			t.expect(RotationRules.JoinsFriends(teams, 2)).toBe(false)
			-- a friend on the other team, with room: that team
			t.expect(RotationRules.PickTeam({ team(1, 5, 5, 4), team(2, 5, 1, 1) }, 5)).toBe(2)
			-- above 10 humans the target grows (ceil(humans / 2)): the friends' team of 5 has room again
			t.expect(RotationRules.PickTeam({ team(1, 5, 5, 5), team(2, 5, 5, 0) }, RotationRules.TargetTeamSize(5, 11, 2, 20))).toBe(1)
			t.expect(RotationRules.PickTeam({ team(1, 6, 6, 6), team(2, 6, 5, 0) }, RotationRules.TargetTeamSize(5, 12, 2, 20))).toBe(2)
			-- the balance order skips a full team too (its players could be fewer for a moment, before a refill)
			t.expect(RotationRules.PickTeam({ team(1, 5, 5), team(2, 6, 4) }, 5)).toBe(2)
			-- no team has room (more humans than the server holds): every team, as before
			t.expect(RotationRules.PickTeam({ team(1, 10, 10, 1), team(2, 10, 10, 0) }, 10)).toBe(1)
		end)

		t.it("without friends or a cap it is the balance order (Chat 31) unchanged", function()
			local cases = {
				{ team(1, 8, 0), team(2, 7, 3, nil, 9) },
				{ team(1, 8, 2), team(2, 8, 1, nil, 9) },
				{ team(1, 8, 1, nil, 12), team(2, 8, 1, nil, 3) },
				{ team(2, 8, 1, nil, 3), team(1, 8, 1, nil, 3) },
			}
			for _, teams in cases do
				local plain = RotationRules.PickTeam(teams)
				t.expect(RotationRules.PickTeam(teams, 8)).toBe(plain)
				for _, entry in teams do
					entry.Friends = 0
				end
				t.expect(RotationRules.PickTeam(teams, 8)).toBe(plain)
			end
		end)
	end)

	t.describe("bot swap math", function()
		t.it("takes out a rotation bot that is not alive first, else the newest; never someone else's bot", function()
			t.expect(RotationRules.PickBotToRemove({ bot(5), bot(9), bot(7) })).toBe(9)
			t.expect(RotationRules.PickBotToRemove({ bot(5), bot(9), bot(7, false) })).toBe(7)
			t.expect(RotationRules.PickBotToRemove({ bot(5, true, false), bot(4) })).toBe(4)
			t.expect(RotationRules.PickBotToRemove({ bot(5, true, false) })).toBeNil()
			t.expect(RotationRules.PickBotToRemove({})).toBeNil()
		end)

		t.it("fills short teams and trims teams above the target (humans never leave)", function()
			-- 8 v 8 bots, nothing to do
			local plan = RotationRules.PlanFill({
				{ TeamId = 1, Humans = 0, Bots = bots(1, 8) },
				{ TeamId = 2, Humans = 0, Bots = bots(11, 8) },
			}, 8)
			t.expect(plan.Add).toEqual({})
			t.expect(plan.Remove).toEqual({})
			-- a human left team 1 (7 bots): one bot in
			plan = RotationRules.PlanFill({
				{ TeamId = 1, Humans = 0, Bots = bots(1, 7) },
				{ TeamId = 2, Humans = 1, Bots = bots(11, 7) },
			}, 8)
			t.expect(plan.Add).toEqual({ [1] = 1 })
			t.expect(RotationRules.CountAdds(plan)).toBe(1)
			-- 17 humans: target 9; team 2 (8 humans) gets a bot, team 1 (9 humans) nothing
			plan = RotationRules.PlanFill({
				{ TeamId = 1, Humans = 9, Bots = {} },
				{ TeamId = 2, Humans = 8, Bots = {} },
			}, RotationRules.TargetTeamSize(8, 17, 2, 20))
			t.expect(plan.Add).toEqual({ [2] = 1 })
			-- a team above the target (3 humans + 7 bots = 10) loses its two newest rotation bots
			plan = RotationRules.PlanFill({
				{ TeamId = 1, Humans = 3, Bots = { bot(1), bot(2), bot(3, true, false), bot(4), bot(5), bot(6), bot(7) } },
				{ TeamId = 2, Humans = 0, Bots = bots(11, 8) },
			}, 8)
			t.expect(plan.Remove).toEqual({ 7, 6 })
			t.expect(plan.Add).toEqual({})
			-- a dead rotation bot goes first
			plan = RotationRules.PlanFill({
				{ TeamId = 1, Humans = 1, Bots = { bot(1), bot(2, false), bot(3), bot(4), bot(5), bot(6), bot(7), bot(8) } },
			}, 8)
			t.expect(plan.Remove).toEqual({ 2 })
			-- humans above the target: nobody can leave
			plan = RotationRules.PlanFill({ { TeamId = 1, Humans = 10, Bots = {} } }, 8)
			t.expect(plan.Remove).toEqual({})
			t.expect(plan.Add).toEqual({})
		end)

		t.it("a deploy keeps 8 v 8: the chosen team gives up one bot for the human", function()
			local teams = {
				{ TeamId = 1, Players = 8, Humans = 0, Score = 0 },
				{ TeamId = 2, Players = 8, Humans = 0, Score = 0 },
			}
			local teamId = RotationRules.PickTeam(teams) :: number
			t.expect(teamId).toBe(1)
			local target = RotationRules.TargetTeamSize(8, 1, 2, 20)
			t.expect(teams[teamId].Players + 1 > target).toBe(true) -- so a bot leaves team 1
			-- the second human goes to the other team (equal players, fewer humans)
			t.expect(RotationRules.PickTeam({
				{ TeamId = 1, Players = 8, Humans = 1, Score = 0 },
				{ TeamId = 2, Players = 8, Humans = 0, Score = 0 },
			})).toBe(2)
		end)
	end)

	t.describe("vote", function()
		t.it("offers min(VoteOptions, #maps) distinct maps", function()
			local random = Random.new(7)
			local options = RotationRules.PickVoteOptions({ "A", "B", "C", "D", "E" }, 3, random)
			t.expect(#options).toBe(3)
			local seen: { [string]: boolean } = {}
			for _, mapId in options do
				t.expect(seen[mapId]).toBeNil()
				seen[mapId] = true
			end
			t.expect(#RotationRules.PickVoteOptions({ "A", "B" }, 3, random)).toBe(2)
			t.expect(#RotationRules.PickVoteOptions({}, 3, random)).toBe(0)
			-- same seed, same options
			t.expect(RotationRules.PickVoteOptions({ "A", "B", "C", "D" }, 3, Random.new(11))).toEqual(
				RotationRules.PickVoteOptions({ "A", "B", "C", "D" }, 3, Random.new(11))
			)
		end)

		t.it("the most votes wins; ballots for maps not offered are ignored", function()
			local winner, counts =
				RotationRules.TallyVotes({ "A", "B", "C" }, { p1 = "B", p2 = "B", p3 = "A", p4 = "Z" }, Random.new(1))
			t.expect(winner).toBe("B")
			t.expect(counts).toEqual({ A = 1, B = 2, C = 0 })
		end)

		t.it("ties and no votes go to a random one of the tied options", function()
			local tiedWinners: { [string]: boolean } = {}
			local noVoteWinners: { [string]: boolean } = {}
			for seed = 1, 40 do
				local winner = RotationRules.TallyVotes({ "A", "B", "C" }, { p1 = "A", p2 = "C" }, Random.new(seed))
				t.expect(winner == "A" or winner == "C").toBe(true)
				tiedWinners[winner :: string] = true
				local anyWinner = RotationRules.TallyVotes({ "A", "B", "C" }, {}, Random.new(seed))
				t.expect(anyWinner ~= nil).toBe(true)
				noVoteWinners[anyWinner :: string] = true
			end
			t.expect(tiedWinners).toEqual({ A = true, C = true })
			t.expect(noVoteWinners).toEqual({ A = true, B = true, C = true })
			t.expect((RotationRules.TallyVotes({}, { p1 = "A" }, Random.new(1)))).toBeNil()
		end)
	end)

	t.describe("PickMode", function()
		t.it("never repeats the previous mode when the map hosts another; random otherwise", function()
			for seed = 1, 20 do
				local random = Random.new(seed)
				t.expect(RotationRules.PickMode({ "TeamDeathmatch", "CaptureTheFlag" }, "TeamDeathmatch", random)).toBe(
					"CaptureTheFlag"
				)
				t.expect(RotationRules.PickMode({ "TeamDeathmatch", "CaptureTheFlag" }, "CaptureTheFlag", random)).toBe(
					"TeamDeathmatch"
				)
			end
			t.expect(RotationRules.PickMode({ "TeamDeathmatch" }, "TeamDeathmatch", Random.new(1))).toBe("TeamDeathmatch")
			t.expect(RotationRules.PickMode({}, nil, Random.new(1))).toBeNil()
			local first: { [string]: boolean } = {}
			for seed = 1, 30 do
				first[RotationRules.PickMode({ "TeamDeathmatch", "CaptureTheFlag" }, nil, Random.new(seed)) :: string] = true
			end
			t.expect(first).toEqual({ TeamDeathmatch = true, CaptureTheFlag = true })
		end)
	end)

	t.describe("mode options (map voting 2026-10-22)", function()
		local ALL = { "TeamDeathmatch", "CaptureTheFlag", "FreeForAll" }
		local VOTE_MODES = { "CaptureTheFlag", "TeamDeathmatch", "FreeForAll" } -- RotationConfig.VoteModes (D18 order)

		local function maps(...: string): { RotationRules.ModeCandidate }
			local list: { RotationRules.ModeCandidate } = {}
			for _, mapId in { ... } do
				table.insert(list, { MapId = mapId, Modes = ALL })
			end
			return list
		end

		local function byMode(options: { RotationRules.ModeOption }): { [string]: RotationRules.ModeOption }
			local index: { [string]: RotationRules.ModeOption } = {}
			for _, option in options do
				index[option.ModeId] = option
			end
			return index
		end

		local LAST: RotationRules.LastRound = { MapId = "A", ModeId = "TeamDeathmatch" }

		t.it("one option per mode in VoteModes order (Id = MapId:ModeId); the mode just played keeps its map, the others avoid it", function()
			for seed = 1, 20 do
				local options = RotationRules.PickModeOptions(maps("A", "B"), VOTE_MODES, LAST, Random.new(seed))
				t.expect(options).toEqual({
					{ Id = "B:CaptureTheFlag", MapId = "B", ModeId = "CaptureTheFlag", Replay = false },
					{ Id = "A:TeamDeathmatch", MapId = "A", ModeId = "TeamDeathmatch", Replay = true }, -- REPLAY!
					{ Id = "B:FreeForAll", MapId = "B", ModeId = "FreeForAll", Replay = false },
				})
			end
			t.expect(RotationRules.OptionId("TidewaterPlaza", "TeamDeathmatch")).toBe("TidewaterPlaza:TeamDeathmatch")
		end)

		t.it("the other modes take a random host that is not the map just played; the only host keeps its modes", function()
			local seen: { [string]: boolean } = {}
			for seed = 1, 40 do
				local options = byMode(RotationRules.PickModeOptions(maps("A", "B", "C"), VOTE_MODES, LAST, Random.new(seed)))
				t.expect(options.TeamDeathmatch.MapId).toBe("A")
				for _, modeId in { "CaptureTheFlag", "FreeForAll" } do
					t.expect(options[modeId].MapId ~= "A").toBe(true)
					t.expect(options[modeId].Replay).toBe(false)
					seen[options[modeId].MapId] = true
				end
			end
			t.expect(seen).toEqual({ B = true, C = true })
			-- the map just played is the only host of CTF and FFA: they stay on it
			local only = byMode(RotationRules.PickModeOptions(
				{ { MapId = "A", Modes = ALL }, { MapId = "B", Modes = { "TeamDeathmatch" } } },
				VOTE_MODES,
				LAST,
				Random.new(3)
			))
			t.expect(only.CaptureTheFlag.MapId).toBe("A")
			t.expect(only.FreeForAll.MapId).toBe("A")
			t.expect(only.TeamDeathmatch.MapId).toBe("A") -- the replay
			-- same seed, same options
			t.expect(RotationRules.PickModeOptions(maps("A", "B", "C"), VOTE_MODES, nil, Random.new(9))).toEqual(
				RotationRules.PickModeOptions(maps("A", "B", "C"), VOTE_MODES, nil, Random.new(9))
			)
		end)

		t.it("a mode no map hosts drops out; a mode listed twice counts once; no maps or no modes: no options", function()
			local teamMaps = { { MapId = "A", Modes = { "TeamDeathmatch", "CaptureTheFlag" } }, { MapId = "B", Modes = { "TeamDeathmatch" } } }
			local options = RotationRules.PickModeOptions(teamMaps, VOTE_MODES, { MapId = "B", ModeId = "TeamDeathmatch" }, Random.new(1))
			t.expect(#options).toBe(2) -- nobody hosts FFA: two cards
			t.expect(options[1].Id).toBe("A:CaptureTheFlag")
			t.expect(options[2].Id).toBe("B:TeamDeathmatch")
			t.expect(options[2].Replay).toBe(true)
			t.expect(#RotationRules.PickModeOptions(maps("A"), { "TeamDeathmatch", "TeamDeathmatch", "FreeForAll" }, nil, Random.new(1))).toBe(2)
			t.expect(RotationRules.PickModeOptions({}, VOTE_MODES, LAST, Random.new(1))).toEqual({})
			t.expect(RotationRules.PickModeOptions(maps("A", "B"), {}, LAST, Random.new(1))).toEqual({})
		end)

		t.it("replay off (VoteReplay = false), a map that stopped hosting the last mode, nothing played yet: no forced replay", function()
			for seed = 1, 10 do
				local options = byMode(RotationRules.PickModeOptions(maps("A", "B"), VOTE_MODES, LAST, Random.new(seed), false))
				t.expect(options.TeamDeathmatch.MapId).toBe("B") -- avoids the map just played like the others
				t.expect(options.TeamDeathmatch.Replay).toBe(false)
			end
			-- still tagged when it comes up anyway: the map just played is its only host
			local alone = byMode(RotationRules.PickModeOptions(maps("A"), VOTE_MODES, LAST, Random.new(1), false))
			t.expect(alone.TeamDeathmatch.MapId).toBe("A")
			t.expect(alone.TeamDeathmatch.Replay).toBe(true)
			-- the map just played no longer hosts the mode just played: another host, no Replay
			local moved = byMode(RotationRules.PickModeOptions(
				{ { MapId = "A", Modes = { "CaptureTheFlag" } }, { MapId = "B", Modes = ALL } },
				VOTE_MODES,
				LAST,
				Random.new(1)
			))
			t.expect(moved.TeamDeathmatch.MapId).toBe("B")
			t.expect(moved.TeamDeathmatch.Replay).toBe(false)
			-- nothing played yet: random hosts, never Replay
			for _, option in RotationRules.PickModeOptions(maps("A", "B"), VOTE_MODES, nil, Random.new(4)) do
				t.expect(option.Replay).toBe(false)
			end
		end)

		t.it("the arcade pool (one map hosting all three): three cards on it, REPLAY on the mode just played, no draws", function()
			local pool = { { MapId = "TidewaterPlaza", Modes = ALL } }
			t.expect(RotationRules.PickModeOptions(pool, VOTE_MODES, { MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag" }, Random.new(5))).toEqual({
				{ Id = "TidewaterPlaza:CaptureTheFlag", MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag", Replay = true },
				{ Id = "TidewaterPlaza:TeamDeathmatch", MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch", Replay = false },
				{ Id = "TidewaterPlaza:FreeForAll", MapId = "TidewaterPlaza", ModeId = "FreeForAll", Replay = false },
			})
			-- a one-map pool draws nothing from the Random
			local random = Random.new(77)
			RotationRules.PickModeOptions(pool, VOTE_MODES, nil, random)
			t.expect(random:NextInteger(1, 1000000)).toBe(Random.new(77):NextInteger(1, 1000000))
		end)

		t.it("ResolveVoteOption: an option Id exactly, else the first option on a MapId (the V1 screen); TallyVotes counts option ids", function()
			local options = RotationRules.PickModeOptions(maps("A", "B"), VOTE_MODES, LAST, Random.new(2)) -- B:CTF, A:TDM, B:FFA
			t.expect(RotationRules.ResolveVoteOption(options, "A:TeamDeathmatch", nil)).toBe("A:TeamDeathmatch")
			t.expect(RotationRules.ResolveVoteOption(options, "A:CaptureTheFlag", nil)).toBeNil() -- not offered
			t.expect(RotationRules.ResolveVoteOption(options, "B", nil)).toBeNil() -- an OptionId is never a bare map here
			t.expect(RotationRules.ResolveVoteOption(options, "Lobby", nil)).toBeNil() -- the arcade show's reserved id
			t.expect(RotationRules.ResolveVoteOption(options, nil, "B")).toBe("B:CaptureTheFlag") -- the first card on B
			t.expect(RotationRules.ResolveVoteOption(options, nil, "A")).toBe("A:TeamDeathmatch")
			t.expect(RotationRules.ResolveVoteOption(options, nil, "Z")).toBeNil()
			t.expect(RotationRules.ResolveVoteOption(options, nil, nil)).toBeNil()
			-- map options (VoteModes nil): Id = MapId, both forms name the map
			local mapOptions = { { Id = "A", MapId = "A" }, { Id = "B", MapId = "B" } }
			t.expect(RotationRules.ResolveVoteOption(mapOptions, "B", nil)).toBe("B")
			t.expect(RotationRules.ResolveVoteOption(mapOptions, nil, "B")).toBe("B")
			local ids = { "B:CaptureTheFlag", "A:TeamDeathmatch", "B:FreeForAll" }
			local winner, counts = RotationRules.TallyVotes(ids, { p1 = "B:FreeForAll", p2 = "B:FreeForAll", p3 = "A:TeamDeathmatch", p4 = "B" }, Random.new(1))
			t.expect(winner).toBe("B:FreeForAll")
			t.expect(counts).toEqual({ ["B:CaptureTheFlag"] = 0, ["A:TeamDeathmatch"] = 1, ["B:FreeForAll"] = 2 })
		end)

		t.it("the map-only rule (VoteModes nil, the rollback) is unchanged: maps first, a mode per map after the lock", function()
			t.expect(#RotationRules.PickVoteOptions({ "A", "B" }, 3, Random.new(1))).toBe(2)
			for seed = 1, 10 do
				t.expect(RotationRules.PickMode(ALL, "TeamDeathmatch", Random.new(seed)) ~= "TeamDeathmatch").toBe(true)
			end
		end)
	end)
end
