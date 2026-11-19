SRC = "../before/specs/Social.Structure.spec.lua"
OUT = "../after/specs/Social.Structure.spec.lua"

EDITS = [
    (
        """				"Duels1v1",
				"Duels2v2",
				"Custom",
			} do
				t.expect(QueueConfig.Playlists[id]).never.toBeNil()
			end
			t.expect(QueueConfig.Playlists.Custom.Queueable).toBe(false)
		end)
""",
        """				"Duels1v1",
				"Duels2v2",
				"Duels3v3", -- (matchmaking 2026-10-20)
				"Duels4v4",
				"Custom",
			} do
				t.expect(QueueConfig.Playlists[id]).never.toBeNil()
			end
			t.expect(QueueConfig.Playlists.Custom.Queueable).toBe(false)
		end)

		-- (matchmaking 2026-10-20) reference/matchmaking/build/CONTRACT.md "Shared values"
		t.it("matches the matchmaking contract: Duels on starter maps, arcade drop-in, Solo", function()
			local playlists = QueueConfig.Playlists
			for teamSize, id in { "Duels1v1", "Duels2v2", "Duels3v3", "Duels4v4" } do
				local playlist = playlists[id]
				t.expect(playlist.ModeId).toBe("Duel")
				t.expect(playlist.Kind).toBe("Duels")
				t.expect(playlist.TeamSize).toBe(teamSize)
				t.expect(playlist.MaxPartySize).toBe(teamSize)
				t.expect(playlist.MapPool).toEqual({ "Starter" .. teamSize .. "v" .. teamSize })
				t.expect(playlist.BotFill).toBe(QueueConfig.Matchmaking.CompetitiveFill ~= "HumansOnly")
				t.expect(playlist.Solo).toBeNil()
			end
			t.expect(table.find({ "Bots", "BotsAfter", "HumansOnly" }, QueueConfig.Matchmaking.CompetitiveFill)).never.toBeNil()
			for _, id in { "QuickCaptureTheFlag", "QuickTeamDeathmatch", "QuickFreeForAll" } do
				local playlist = playlists[id]
				t.expect(playlist.MaxHumans).toBe(4)
				t.expect(type(playlist.JoinInProgress)).toBe("boolean")
				t.expect(playlist.BotFill).toBe(true)
				t.expect(playlist.MaxPlayers).toBe(8)
				t.expect(playlist.MapPool).toBeNil() -- today's quick-play maps
			end
			t.expect(playlists.QuickFreeForAll.MaxPartySize).toBe(1)
			local solos = 0
			for id, playlist in playlists do
				if playlist.MaxHumans ~= nil then
					t.expect(playlist.MaxHumans >= 1 and playlist.MaxHumans <= playlist.MaxPlayers).toBe(true)
				end
				if playlist.Solo then
					solos += 1
					t.expect(playlist.Queueable).toBe(true)
					t.expect(playlist.MaxPartySize).toBe(1)
					t.expect(playlist.BotFill).toBe(true)
					t.expect(playlist.Ranked).never.toBe(true)
				end
			end
			t.expect(solos).toBe(1)
			t.expect(playlists.DevSolo.Solo).toBe(true)
			t.expect(playlists.DevSolo.StudioOnly).toBe(true)
			local mm = QueueConfig.Matchmaking
			t.expect(mm.TeleportDelay).toBe(3)
			t.expect(mm.TeleportHold).toBe(30)
			t.expect(mm.MatchRecordTtl).toBe(300)
			t.expect(mm.RosterWait).toBe(20)
			t.expect(QueueConfig.Deployment.Places).toBe("Same")
		end)
""",
    ),
]
