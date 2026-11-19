--!strict
-- FreeForAllMode: the Mode contract and declared rules, then scoring, the splat limit, the
-- tie-breaks at time, draws and the results on a fake MatchContext.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local FreeForAllMode = require(ServerScriptService.Server.Modes.FreeForAllMode)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local ModeRegistry = require(ServerScriptService.Server.Services.ModeService.ModeRegistry)
local ModeValidator = require(ServerScriptService.Server.Services.ModeService.ModeValidator)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local ModeFakes = require(script.Parent.Parent.TeamDeathmatch.Support.ModeFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local mode = FreeForAllMode

return function(t: TestKit.Context)
	t.describe("definition", function()
		t.it("passes ModeService's validator and matches its catalog entry and playlist", function()
			t.expect(ModeValidator.Collect(mode)).toEqual({})
			local registry = ModeRegistry.new()
			registry:Register(mode)
			local entry = ModeCatalog.Get("FreeForAll") :: any
			t.expect(entry).never.toBeNil()
			t.expect(mode.DisplayName).toBe(entry.DisplayName)
			t.expect(mode.TeamType).toBe("FreeForAll")
			t.expect(mode.TeamCount).toBe(0)
			t.expect(QueueConfig.Playlists.QuickFreeForAll.ModeId).toBe(mode.Id)
			t.expect(QueueConfig.Playlists.QuickFreeForAll.MaxPlayers <= mode.MaxPlayers).toBe(true)
			-- Free-for-all takes no team assignments.
			t.expect(function()
				registry:ResolveSettings({ ModeId = "FreeForAll", MapId = "SpecArena", TeamAssignments = { [1] = 1 } })
			end).toThrow("free-for-all")
		end)

		t.it("declares 6-10 players, 5:00, 15 splats, no overtime, quick respawns far from enemies", function()
			t.expect(mode.MaxPlayers).toBe(10)
			t.expect(mode.Duration).toBe(300)
			t.expect(mode.ScoreLimit).toBe(15)
			t.expect(mode.AllowOvertime).toBe(false)
			t.expect(mode.HideScoreDuringMatch).toBe(false)
			t.expect(mode.UsesTurf).toBe(false)
			-- (2026-11-07, FFA on Testing Map) 3 s protection that an attack ends, random spawn points, no safe zones
			t.expect(mode.RespawnRules).toEqual({
				Enabled = true,
				Delay = 3,
				SpawnProtection = 3,
				SuperJumpOnRespawn = false,
				ProtectionEndsOnAttack = true,
			})
			t.expect(mode.SpawnRules).toEqual({ Strategy = "Random", DropHeight = 3 })
			t.expect(mode.MapRules).toEqual({ RemoveFolders = { "TeamForcefields" } })
			t.expect(PlayerConfig.Respawn.SpawnProtection).toBe(1.6) -- the other modes keep theirs
		end)
	end)

	t.describe("scoring and the splat limit", function()
		t.it("scores every splat of another participant; self-splats and outsiders score nothing", function()
			local fake = ModeFakes.context(mode, ModeFakes.ffa(4))
			ModeFakes.kill(mode, fake, 2, 1)
			ModeFakes.kill(mode, fake, 3, 1)
			ModeFakes.kill(mode, fake, 1, 4, "Environment") -- credited sea splat
			ModeFakes.kill(mode, fake, 2, nil, "Environment")
			ModeFakes.kill(mode, fake, 3, 3)
			ModeFakes.kill(mode, fake, 99, 1)
			ModeFakes.kill(mode, fake, 1, 99)
			t.expect(fake.CombatantScores).toEqual({ [1] = 2, [4] = 1 })
			t.expect(fake.TeamScores).toEqual({})
		end)

		t.it("ends when anyone reaches the splat limit (lobby override honoured)", function()
			local fake = ModeFakes.context(mode, ModeFakes.ffa(3), { Settings = { ScoreLimit = 2 } })
			ModeFakes.kill(mode, fake, 2, 3)
			t.expect(mode.CheckEndCondition(fake.Context)).toBeNil()
			ModeFakes.kill(mode, fake, 1, 3)
			t.expect(mode.CheckEndCondition(fake.Context)).toBe("Score limit")
			local winner = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Combatant", CombatantId = 3, Reason = "Score limit" })
			t.expect(mode.ShouldEnterOvertime(fake.Context)).toBe(false)
		end)
	end)

	t.describe("winner at time", function()
		t.it("gives the most splats the win", function()
			local fake = ModeFakes.context(mode, ModeFakes.ffa(3))
			ModeFakes.kill(mode, fake, 1, 2)
			ModeFakes.kill(mode, fake, 3, 2)
			ModeFakes.kill(mode, fake, 2, 1)
			local winner = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Combatant", CombatantId = 2, Reason = "Most splats" })
		end)

		t.it("breaks a splat tie by fewer deaths, then by who reached the count first", function()
			local fake = ModeFakes.context(mode, ModeFakes.ffa(3))
			fake.Elapsed = 10
			ModeFakes.kill(mode, fake, 3, 1)
			fake.Elapsed = 20
			ModeFakes.kill(mode, fake, 3, 2)
			fake.Elapsed = 30
			ModeFakes.kill(mode, fake, 1, nil, "Environment") -- 1 and 2 have one splat each; 1 fell once
			local winner = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Combatant", CombatantId = 2, Reason = "Fewer deaths" })

			local second = ModeFakes.context(mode, ModeFakes.ffa(3))
			second.Elapsed = 40
			ModeFakes.kill(mode, second, 3, 2)
			second.Elapsed = 50
			ModeFakes.kill(mode, second, 3, 1) -- 1 and 2: one splat, no deaths; 2 got there first
			local secondWinner = ModeFakes.finish(mode, second)
			t.expect(secondWinner).toEqual({ Kind = "Combatant", CombatantId = 2, Reason = "First to score" })
		end)

		t.it("calls a draw when the top records are identical or nobody splatted anyone", function()
			local fake = ModeFakes.context(mode, ModeFakes.ffa(3))
			fake.Elapsed = 12
			ModeFakes.kill(mode, fake, 3, 1)
			ModeFakes.kill(mode, fake, 3, 2) -- same second, same splats, same deaths
			local winner, results = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Draw", Reason = "Tie" })
			t.expect(results.ModeData.Standings).toEqual({
				{ CombatantId = 1, Place = 1, Splats = 1, Deaths = 0 },
				{ CombatantId = 2, Place = 1, Splats = 1, Deaths = 0 },
				{ CombatantId = 3, Place = 3, Splats = 0, Deaths = 2 },
			})

			local quiet = ModeFakes.context(mode, ModeFakes.ffa(4))
			local quietWinner = ModeFakes.finish(mode, quiet)
			t.expect(quietWinner).toEqual({ Kind = "Draw", Reason = "Tie" })
			local empty = ModeFakes.context(mode, {})
			t.expect((ModeFakes.finish(mode, empty))).toEqual({ Kind = "Draw", Reason = "Tie" })
		end)
	end)

	t.describe("results", function()
		t.it("reports no teams, splats as the score, standings and free-for-all medals", function()
			local fake = ModeFakes.context(mode, ModeFakes.ffa(4), { Elapsed = 95 })
			fake:SetStats(1, { TurfPoints = 80.5 })
			fake:SetStats(2, { TurfPoints = 200 })
			fake:SetStats(3, { TurfPoints = 31 })
			ModeFakes.kill(mode, fake, 2, 1)
			ModeFakes.kill(mode, fake, 3, 1)
			ModeFakes.kill(mode, fake, 4, 3)
			local winner, results = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Combatant", CombatantId = 1, Reason = "Most splats" })
			t.expect(results.Teams).toEqual({})
			t.expect(results.DurationPlayed).toBe(95)
			t.expect(results.ModeData.ScoreLimit).toBe(15)
			t.expect(results.ModeData.Standings[1]).toEqual({ CombatantId = 1, Place = 1, Splats = 2, Deaths = 0 })
			t.expect(results.ModeData.Standings[2]).toEqual({ CombatantId = 3, Place = 2, Splats = 1, Deaths = 1 })
			local rows = ModeFakes.rowsById(results)
			t.expect(rows[1]).toEqual({
				CombatantId = 1,
				TeamId = 0,
				Score = 2,
				Kills = 2,
				Deaths = 0,
				Assists = 0,
				TurfPoints = 81,
				Medals = { "MVP", "TopSplatter", "Untouchable" },
			})
			-- Turf King with no splat: also a Pure Painter; free-for-all has no Top Inker.
			t.expect(rows[2].Medals).toEqual({ "TurfKing", "PurePainter" })
			for _, entry in results.Combatants do
				t.expect(entry.Medals).never.toContain("TopInker")
				t.expect(fake.CombatantScores[entry.CombatantId]).toBe(entry.Score)
			end
		end)

		t.it("lets everyone compete for MVP on a draw", function()
			local fake = ModeFakes.context(mode, ModeFakes.ffa(3))
			fake:SetStats(3, { TurfPoints = 500 })
			fake.Elapsed = 5
			ModeFakes.kill(mode, fake, 2, 1)
			ModeFakes.kill(mode, fake, 3, 2)
			ModeFakes.kill(mode, fake, 1, 3) -- a three-way tie: one splat and one death each
			local winner, results = ModeFakes.finish(mode, fake)
			t.expect(winner.Kind).toBe("Draw")
			local rows = ModeFakes.rowsById(results)
			local mvps = 0
			for _, entry in results.Combatants do
				if table.find(entry.Medals, "MVP") then
					mvps += 1
				end
			end
			t.expect(mvps).toBe(1)
			t.expect(rows[3].Medals).toContain("MVP") -- the same record plus the most turf
		end)
	end)
end
