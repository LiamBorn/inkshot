--!strict
-- CaptureTheFlagMode: the Mode contract and declared rules, then scoring from objective events,
-- the capture limit, sudden-death overtime, winner / draw and the results on a fake MatchContext.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CaptureTheFlagMode = require(ServerScriptService.Server.Modes.CaptureTheFlagMode)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local ModeRegistry = require(ServerScriptService.Server.Services.ModeService.ModeRegistry)
local ModeValidator = require(ServerScriptService.Server.Services.ModeService.ModeValidator)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local ModeFakes = require(script.Parent.Parent.TeamDeathmatch.Support.ModeFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local mode = CaptureTheFlagMode

local function event(kind: string, combatantId: number?, teamId: number?, flagTeamId: number, extra: { [string]: any }?): any
	local data: { [string]: any } = { FlagTeamId = flagTeamId }
	if extra ~= nil then
		for key, value in extra do
			data[key] = value
		end
	end
	return {
		ObjectiveId = "Flag" .. tostring(flagTeamId),
		Kind = kind,
		CombatantId = combatantId,
		TeamId = teamId,
		Position = Vector3.zero,
		Data = data,
	}
end

local function capture(fake: ModeFakes.FakeContext, combatantId: number, teamId: number)
	mode.OnObjectiveEvent(fake.Context, event("FlagCaptured", combatantId, teamId, if teamId == 1 then 2 else 1))
end

return function(t: TestKit.Context)
	t.describe("definition", function()
		t.it("passes ModeService's validator and matches its catalog entry and playlist", function()
			t.expect(ModeValidator.Collect(mode)).toEqual({})
			ModeRegistry.new():Register(mode)
			local entry = ModeCatalog.Get("CaptureTheFlag") :: any
			t.expect(mode.DisplayName).toBe(entry.DisplayName)
			t.expect(QueueConfig.Playlists.QuickCaptureTheFlag.ModeId).toBe(mode.Id)
		end)

		t.it("declares 4v4, 5:00, 3 captures, objectives, sudden-death overtime and 5 s respawns", function()
			t.expect(mode.TeamType).toBe("Teams")
			t.expect(mode.TeamCount).toBe(2)
			-- (Chat 31) room for the wave H rotation (8 v 8 bots, teams grow with humans); playlists cap at 4v4
			t.expect(mode.MaxPlayers).toBe(RotationConfig.MaxPlayers)
			t.expect(mode.MaxPlayers >= 2 * RotationConfig.MinTeamSize).toBe(true)
			t.expect(mode.Duration).toBe(300)
			t.expect(mode.ScoreLimit).toBe(3)
			t.expect(mode.UsesObjectives).toBe(true)
			t.expect(mode.UsesTurf).toBe(false)
			t.expect(mode.AllowOvertime).toBe(true)
			t.expect(mode.HideScoreDuringMatch).toBe(false)
			t.expect(mode.RespawnRules.Delay).toBe(5) -- (Chat 40) the wave H rotation modes respawn after 5 s
			t.expect(mode.SpawnRules.Strategy).toBe("TeamBase")
		end)
	end)

	t.describe("objective events", function()
		t.it("scores a capture for the capturing team and the capturer, and announces every flag event", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(2))
			mode.OnObjectiveEvent(fake.Context, event("FlagTaken", 1, 1, 2, { FromBase = true }))
			mode.OnObjectiveEvent(fake.Context, event("FlagDropped", 1, 1, 2, { Reason = "Splatted" }))
			mode.OnObjectiveEvent(fake.Context, event("FlagReturned", 2, 2, 2, { Reason = "Touch" }))
			mode.OnObjectiveEvent(fake.Context, event("FlagTaken", 3, 1, 2, { FromBase = true }))
			capture(fake, 3, 1)
			t.expect(fake.TeamScores).toEqual({ [1] = 1 })
			t.expect(fake.CombatantScores).toEqual({ [3] = 1 })
			local ids: { string } = {}
			for _, announcement in fake.Announcements do
				t.expect(announcement.Kind).toBe("Banner")
				table.insert(ids, announcement.Data.Id)
			end
			t.expect(ids).toEqual({ "FlagTaken", "FlagDropped", "FlagReturned", "FlagTaken", "FlagCaptured" })
			local last = fake.Announcements[5].Data
			t.expect(last.Text).toBe("FLAG CAPTURED!")
			t.expect(last.TeamId).toBe(1)
			t.expect(last.CombatantId).toBe(3)
			t.expect(last.FlagTeamId).toBe(2)
		end)

		t.it("ignores captures without a valid capturer, and unknown event kinds", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(2))
			capture(fake, 99, 1) -- not a participant
			mode.OnObjectiveEvent(fake.Context, event("FlagCaptured", 2, 1, 2)) -- 2 is on team 2, not 1
			mode.OnObjectiveEvent(fake.Context, event("FlagCaptured", nil, 1, 2))
			mode.OnObjectiveEvent(fake.Context, event("ZoneTouched", 1, 1, 2))
			mode.OnObjectiveEvent(fake.Context, nil :: any)
			t.expect(fake.TeamScores).toEqual({})
			t.expect(fake.Announcements).toEqual({})
		end)

		t.it("ignores splats: only the flags score", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(1))
			ModeFakes.kill(mode, fake, 2, 1)
			t.expect(fake.TeamScores).toEqual({})
		end)
	end)

	t.describe("end conditions", function()
		t.it("ends at the capture limit (lobby override honoured)", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(2), { Settings = { ScoreLimit = 2 } })
			capture(fake, 1, 1)
			t.expect(mode.CheckEndCondition(fake.Context)).toBeNil()
			capture(fake, 3, 1)
			t.expect(mode.CheckEndCondition(fake.Context)).toBe("Capture limit")
			local winner = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Capture limit" })
		end)

		t.it("wins on more captures at time", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(2))
			capture(fake, 2, 2)
			t.expect(mode.ShouldEnterOvertime(fake.Context)).toBe(false)
			t.expect((ModeFakes.finish(mode, fake))).toEqual({ Kind = "Team", TeamId = 2, Reason = "Most captures" })
		end)

		t.it("plays sudden-death overtime on a tie; the next capture wins; a tie at the cap is a draw", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(2))
			capture(fake, 1, 1)
			capture(fake, 2, 2)
			t.expect(mode.ShouldEnterOvertime(fake.Context)).toBe(true)
			fake.Overtime = true
			t.expect(mode.CheckEndCondition(fake.Context)).toBeNil()
			capture(fake, 4, 2)
			t.expect(mode.CheckEndCondition(fake.Context)).toBe("Sudden death")
			t.expect((ModeFakes.finish(mode, fake))).toEqual({ Kind = "Team", TeamId = 2, Reason = "Sudden death" })

			local tied = ModeFakes.context(mode, ModeFakes.teams(2))
			tied.Overtime = true
			t.expect((ModeFakes.finish(mode, tied))).toEqual({ Kind = "Draw", Reason = "Tie" })
		end)
	end)

	t.describe("results", function()
		t.it("reports captures per team and per combatant, the flag stats and objective-first medals", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(2), { Elapsed = 240 })
			fake:SetStats(1, { TurfPoints = 50, Kills = 1 })
			fake:SetStats(2, { TurfPoints = 300, Kills = 4, Deaths = 1 })
			fake:SetStats(3, { TurfPoints = 20, Deaths = 2 })
			mode.OnObjectiveEvent(fake.Context, event("FlagTaken", 3, 1, 2, { FromBase = true }))
			capture(fake, 3, 1)
			mode.OnObjectiveEvent(fake.Context, event("FlagTaken", 1, 1, 2, { FromBase = true }))
			mode.OnObjectiveEvent(fake.Context, event("FlagReturned", 4, 2, 2, { Reason = "Touch" }))
			local winner, results = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Most captures" })
			t.expect(results.Teams).toEqual({ { TeamId = 1, Score = 1 }, { TeamId = 2, Score = 0 } })
			t.expect(results.DurationPlayed).toBe(240)
			t.expect(results.ModeData.CaptureLimit).toBe(3)
			t.expect(results.ModeData.Captures).toEqual({ 1, 0 })
			t.expect(results.ModeData.Overtime).toBe(false)
			t.expect(results.ModeData.Players).toEqual({
				{ CombatantId = 1, Captures = 0, Returns = 0, Pickups = 1 },
				{ CombatantId = 2, Captures = 0, Returns = 0, Pickups = 0 },
				{ CombatantId = 3, Captures = 1, Returns = 0, Pickups = 1 },
				{ CombatantId = 4, Captures = 0, Returns = 1, Pickups = 0 },
			})
			local rows = ModeFakes.rowsById(results)
			t.expect(rows[3].Score).toBe(1)
			t.expect(rows[1].Score).toBe(0)
			-- MVP_OBJECTIVE: the capturer beats the winning team's splatter.
			t.expect(rows[3].Medals).toContain("MVP")
			t.expect(rows[1].Medals).never.toContain("MVP")
			t.expect(fake.TeamScores).toEqual({ [1] = 1, [2] = 0 })
			t.expect(fake.CombatantScores[3]).toBe(1)
			t.expect(fake.CombatantScores[4]).toBe(0)
		end)
	end)
end
