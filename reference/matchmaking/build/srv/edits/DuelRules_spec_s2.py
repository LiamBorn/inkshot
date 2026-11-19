SRC = "../before/specs/Modes.Duel.DuelRules.spec.lua"
OUT = "../after/specs/Modes.Duel.DuelRules.spec.lua"

EDITS = [
    (
        """-- A started duel (round 1 live) between 1v1 or 2v2 fakes.""",
        """-- A started duel (round 1 live) between 1v1 .. 4v4 fakes.""",
    ),
    (
        """		t.it("passes ModeService's validator and matches its catalog entry and both Duels playlists", function()
			t.expect(ModeValidator.Collect(mode)).toEqual({})
			ModeRegistry.new():Register(mode)
			local entry = ModeCatalog.Get("Duel") :: any
			t.expect(mode.DisplayName).toBe(entry.DisplayName)
			for _, playlistId in { "Duels1v1", "Duels2v2" } do
				local playlist = QueueConfig.Playlists[playlistId]
				t.expect(playlist.ModeId).toBe(mode.Id)
				t.expect(playlist.MaxPlayers <= mode.MaxPlayers).toBe(true)
			end
		end)

		t.it("declares rounds without respawns: best of 5, 5:00, 2 teams of up to 2, sudden death", function()
			t.expect(mode.TeamCount).toBe(2)
			t.expect(mode.MinPlayers).toBe(2)
			t.expect(mode.MaxPlayers).toBe(4)""",
        """		-- (matchmaking 2026-10-20) four Duels playlists, 1v1 to 4v4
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
			t.expect(mode.MaxPlayers).toBe(8)""",
    ),
    (
        """		t.it("honours a lobby round target and the Duels 2v2 team size", function()
			local fake = started(2, { Settings = { ScoreLimit = 1, TeamSize = 2 } })
			splat(fake, 2, 1)
			splat(fake, 4, 1)
			t.expect(mode.CheckEndCondition(fake.Context)).toBe("Rounds won")
			local _, results = ModeFakes.finish(mode, fake)
			t.expect(results.ModeData.RoundsToWin).toBe(1)
			t.expect(results.ModeData.TeamSize).toBe(2)
		end)
""",
        """		t.it("honours a lobby round target and the Duels 2v2 team size", function()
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
""",
    ),
]
