--!strict
-- DuelMode: the Mode contract and declared rules, then rounds (no respawn inside a round,
-- elimination / trade / time), intermissions, best-of, forfeit, sudden death and the results on
-- a fake MatchContext.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local DuelMode = require(ServerScriptService.Server.Modes.DuelMode)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local ModeRegistry = require(ServerScriptService.Server.Services.ModeService.ModeRegistry)
local ModeValidator = require(ServerScriptService.Server.Services.ModeService.ModeValidator)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local ModeFakes = require(script.Parent.Parent.TeamDeathmatch.Support.ModeFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local mode = DuelMode

-- A started duel (round 1 live) between 1v1 .. 4v4 fakes.
local function started(perTeam: number, options: ModeFakes.ContextOptions?): ModeFakes.FakeContext
	local fake = ModeFakes.context(mode, ModeFakes.teams(perTeam), options)
	mode.OnMatchStarted(fake.Context)
	return fake
end

local function bannerIds(fake: ModeFakes.FakeContext): { string }
	local ids: { string } = {}
	for _, announcement in fake.Announcements do
		table.insert(ids, announcement.Data.Id)
	end
	return ids
end

-- Kills `victimId` (by `killerId`) and runs one Update step.
local function splat(fake: ModeFakes.FakeContext, victimId: number, killerId: number?)
	ModeFakes.kill(mode, fake, victimId, killerId)
	ModeFakes.step(mode, fake, 0.1)
end

-- Respawns everyone who is down and runs the intermission until the next round starts.
local function nextRound(fake: ModeFakes.FakeContext)
	for id in fake.Roster do
		ModeFakes.respawn(mode, fake, id)
	end
	ModeFakes.step(mode, fake, 4.1)
end

return function(t: TestKit.Context)
	t.describe("definition", function()
		-- (matchmaking 2026-10-20) four Duels playlists, 1v1 to 4v4
		t.it("passes ModeService's validator and matches its catalog entry and all four Duels playlists", function()
			t.expect(ModeValidator.Collect(mode)).toEqual({})
			ModeRegistry.new():Register(mode)
			local entry = ModeCatalog.Get("Duel") :: any
			t.expect(mode.DisplayName).toBe(entry.DisplayName)
			for teamSize, playlistId in { "Duels1v1", "Duels2v2", "Duels3v3", "Duels4v4" } do
				local playlist = QueueConfig.Playlists[playlistId]
				t.expect(playlist.ModeId).toBe(mode.Id)
				t.expect(playlist.TeamSize).toBe(teamSize)
				t.expect(playlist.MaxPlayers <= mode.MaxPlayers).toBe(true)
			end
		end)

		t.it("declares rounds without respawns: best of 5, 5:00, 2 teams of up to 4, sudden death", function()
			t.expect(mode.TeamCount).toBe(2)
			t.expect(mode.MinPlayers).toBe(2)
			t.expect(mode.MaxPlayers).toBe(8)
			t.expect(mode.ScoreLimit).toBe(3)
			t.expect(mode.Duration).toBe(300)
			t.expect(mode.AllowOvertime).toBe(true)
			t.expect(mode.RespawnRules.Enabled).toBe(false)
			t.expect(mode.RespawnRules.Delay).toBe(2)
			t.expect(mode.HideScoreDuringMatch).toBe(false)
		end)
	end)

	t.describe("rounds", function()
		t.it("starts round 1 with respawns off and every fighter alive", function()
			local fake = started(1)
			t.expect(fake.RespawnToggles).toEqual({ false })
			t.expect(bannerIds(fake)).toEqual({ "RoundStart" })
			t.expect(fake.Announcements[1].Data.Text).toBe("ROUND 1")
			-- Chat 28: the round length rides on the banner (the HUD's round clock)
			t.expect(fake.Announcements[1].Data.Duration).toBe(60)
			t.expect(ModeFakes.step(mode, fake, 5)).toBeNil()
			t.expect(fake.TeamScores).toEqual({})
		end)

		t.it("gives the round to the side that wipes the other, then opens respawns for an intermission", function()
			local fake = started(1) -- 1 vs 2
			ModeFakes.step(mode, fake, 3)
			splat(fake, 2, 1)
			t.expect(fake.TeamScores).toEqual({ [1] = 1 })
			t.expect(fake.CombatantScores).toEqual({ [1] = 1 })
			t.expect(fake.RespawnToggles).toEqual({ false, true })
			local over = fake.Announcements[2].Data
			t.expect(over.Id).toBe("RoundOver")
			t.expect(over.WinnerTeamId).toBe(1)
			t.expect(over.Reason).toBe("Elimination")
			-- The next round waits for the intermission and for the splatted to be back.
			ModeFakes.step(mode, fake, 6)
			t.expect(fake.RespawnToggles).toEqual({ false, true })
			ModeFakes.respawn(mode, fake, 2)
			ModeFakes.step(mode, fake, 0.2)
			t.expect(fake.RespawnToggles).toEqual({ false, true, false })
			t.expect(bannerIds(fake)).toEqual({ "RoundStart", "RoundOver", "RoundStart" })
			t.expect(fake.Announcements[3].Data.Round).toBe(2)
		end)

		t.it("calls a trade on the same step a drawn round that scores nothing", function()
			local fake = started(1)
			ModeFakes.kill(mode, fake, 2, 1)
			ModeFakes.kill(mode, fake, 1, 2) -- both down before the next step
			ModeFakes.step(mode, fake, 0.1)
			t.expect(fake.TeamScores).toEqual({})
			t.expect(fake.Announcements[2].Data.Reason).toBe("Trade")
			t.expect(fake.Announcements[2].Data.WinnerTeamId).toBe(0)
			t.expect(fake.Announcements[2].Data.Text).toBe("ROUND DRAW!")
		end)

		t.it("decides a round at 60 s by living fighters, a draw when equal", function()
			local fake = started(2) -- 1,3 vs 2,4
			splat(fake, 4, 1)
			ModeFakes.step(mode, fake, 60)
			t.expect(fake.TeamScores).toEqual({ [1] = 1 })
			t.expect(fake.Announcements[2].Data.Reason).toBe("Time")

			local even = started(1)
			ModeFakes.step(mode, even, 60.2)
			t.expect(even.TeamScores).toEqual({})
			t.expect(even.Announcements[2].Data.Reason).toBe("Time")
			t.expect(even.Announcements[2].Data.WinnerTeamId).toBe(0)
		end)

		t.it("keeps a late joiner out of the live round and does not score intermission splats", function()
			local fake = started(1)
			local joiner = ModeFakes.combatant(3, 1)
			fake:Join(joiner)
			mode.OnPlayerJoined(fake.Context, joiner)
			ModeFakes.respawn(mode, fake, 3)
			splat(fake, 1, 2) -- team 1's only fighter falls: team 2 wins although 3 is alive
			t.expect(fake.TeamScores).toEqual({ [2] = 1 })
			splat(fake, 2, 3) -- during the intermission: no score
			t.expect(fake.CombatantScores).toEqual({ [2] = 1 })
		end)

		t.it("sends survivors back to base when the context offers RespawnCombatant", function()
			local respawned: { number } = {}
			local fake = started(2, {
				Extensions = {
					RespawnCombatant = function(_ctx: any, id: number): boolean
						table.insert(respawned, id)
						return true
					end,
				},
			})
			splat(fake, 2, 1)
			splat(fake, 4, 3)
			table.sort(respawned)
			t.expect(respawned).toEqual({ 1, 3 })
		end)
	end)

	t.describe("the duel", function()
		t.it("is won by the first side to the round target (best of 5 by default)", function()
			local fake = started(1)
			for round = 1, 3 do
				splat(fake, 2, 1)
				if round < 3 then
					t.expect(mode.CheckEndCondition(fake.Context)).toBeNil()
					nextRound(fake)
				end
			end
			t.expect(mode.CheckEndCondition(fake.Context)).toBe("Rounds won")
			local winner, results = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Rounds won" })
			t.expect(results.Teams).toEqual({ { TeamId = 1, Score = 3 }, { TeamId = 2, Score = 0 } })
			t.expect(#results.ModeData.Rounds).toBe(3)
			t.expect(results.ModeData.Rounds[1]).toEqual({ Round = 1, WinnerTeamId = 1, Reason = "Elimination", Duration = 0.1 })
			t.expect(results.ModeData.RoundWins).toEqual({ 3, 0 })
			t.expect(results.ModeData.RoundsToWin).toBe(3)
			t.expect(results.ModeData.TeamSize).toBe(1)
			local rows = ModeFakes.rowsById(results)
			t.expect(rows[1].Score).toBe(3)
			t.expect(rows[2].Deaths).toBe(3)
		end)

		t.it("honours a lobby round target and the Duels 2v2 team size", function()
			local fake = started(2, { Settings = { ScoreLimit = 1, TeamSize = 2 } })
			splat(fake, 2, 1)
			splat(fake, 4, 1)
			t.expect(mode.CheckEndCondition(fake.Context)).toBe("Rounds won")
			local _, results = ModeFakes.finish(mode, fake)
			t.expect(results.ModeData.RoundsToWin).toBe(1)
			t.expect(results.ModeData.TeamSize).toBe(2)
		end)

		-- (matchmaking 2026-10-20) Duels4v4: the round is won only once the whole side of four is down
		t.it("plays a 4v4 round: three splats are not enough, the fourth wins it", function()
			local fake = started(4, { Settings = { ScoreLimit = 1, TeamSize = 4 } })
			splat(fake, 2, 1)
			splat(fake, 4, 1)
			splat(fake, 6, 3)
			t.expect(mode.CheckEndCondition(fake.Context)).toBeNil()
			splat(fake, 8, 5)
			t.expect(mode.CheckEndCondition(fake.Context)).toBe("Rounds won")
			local _, results = ModeFakes.finish(mode, fake)
			t.expect(results.ModeData.TeamSize).toBe(4)
			t.expect(results.ModeData.RoundWins).toEqual({ 1, 0 })
		end)

		t.it("forfeits a side that has nobody left", function()
			local fake = started(1)
			local leaving = fake:Leave(2)
			mode.OnPlayerLeft(fake.Context, leaving)
			t.expect(mode.CheckEndCondition(fake.Context)).toBe("Forfeit")
			local winner, results = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Forfeit" })
			t.expect(results.ModeData.ForfeitTeamId).toBe(2)
		end)

		t.it("goes to sudden death on tied rounds at time; a tie at the overtime cap is a draw", function()
			local fake = started(1)
			splat(fake, 2, 1)
			nextRound(fake)
			splat(fake, 1, 2)
			t.expect(mode.ShouldEnterOvertime(fake.Context)).toBe(true)
			fake.Overtime = true
			t.expect(mode.CheckEndCondition(fake.Context)).toBeNil()
			nextRound(fake)
			splat(fake, 1, 2)
			t.expect(mode.CheckEndCondition(fake.Context)).toBe("Sudden death")
			t.expect((ModeFakes.finish(mode, fake))).toEqual({ Kind = "Team", TeamId = 2, Reason = "Sudden death" })

			local tied = started(1)
			tied.Overtime = true
			local winner, results = ModeFakes.finish(mode, tied)
			t.expect(winner).toEqual({ Kind = "Draw", Reason = "Tie" })
			t.expect(results.ModeData.Overtime).toBe(true)
		end)

		t.it("wins on more rounds at time", function()
			local fake = started(1)
			splat(fake, 2, 1)
			t.expect(mode.ShouldEnterOvertime(fake.Context)).toBe(false)
			t.expect((ModeFakes.finish(mode, fake))).toEqual({ Kind = "Team", TeamId = 1, Reason = "Most rounds" })
		end)
	end)
end
