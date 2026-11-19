--!strict
-- Structure (Chat 21): the social services expose the CONTRACTS.md API and valid Dependencies, and
-- QueueConfig is internally consistent (playlists, party sizes, expansion, custom lobby rules).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) -- (audit 2026-11-13, round 4: Remove Ranked)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Services = ServerScriptService.Server.Services

local function collectBadNumbers(value: any, path: string, out: { string })
	if type(value) == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			table.insert(out, path)
		end
	elseif type(value) == "table" then
		for key, child in value do
			collectBadNumbers(child, path .. "." .. tostring(key), out)
		end
	end
end

return function(t: TestKit.Context)
	t.describe("services", function()
		t.it("expose the CONTRACTS.md API", function()
			local PartyService = (require :: any)(Services.PartyService)
			local QueueService = (require :: any)(Services.QueueService)
			local MatchmakingService = (require :: any)(Services.MatchmakingService)
			t.expect(PartyService.Name).toBe("PartyService")
			t.expect(QueueService.Name).toBe("QueueService")
			t.expect(MatchmakingService.Name).toBe("MatchmakingService")
			t.expect(type(PartyService.PartyChanged.Connect)).toBe("function")
			t.expect(type(PartyService.PartyChanged.Fire)).toBe("function")
			t.expect(type(PartyService.GetParty)).toBe("function")
			t.expect(type(QueueService.Join)).toBe("function")
			t.expect(type(QueueService.Leave)).toBe("function")
			t.expect(type(MatchmakingService.CreateCustomLobby)).toBe("function")
			for _, unit in { PartyService, QueueService, MatchmakingService } do
				t.expect(type(unit.Init)).toBe("function")
				t.expect(type(unit.Start)).toBe("function")
				t.expect(type(unit.Stop)).toBe("function")
			end
		end)

		t.it("depend only on existing services, in the planned direction", function()
			local names: { [string]: boolean } = {}
			for _, child in Services:GetChildren() do
				if child:IsA("ModuleScript") then
					names[child.Name] = true
				end
			end
			local expected = {
				PartyService = { "SecurityService" },
				QueueService = { "PartyService", "MatchService", "SecurityService" },
				MatchmakingService = { "QueueService", "PartyService", "MatchService", "ModeService", "MapService", "SecurityService" },
			}
			for serviceName, dependencies in expected do
				local unit = (require :: any)((Services :: any)[serviceName])
				t.expect(unit.Dependencies).toEqual(dependencies)
				for _, dependency in unit.Dependencies do
					t.expect(names[dependency]).toBe(true)
				end
			end
		end)

		t.it("own the social remotes listed in Remotes", function()
			local owned: { [string]: string } = {
				RequestJoinQueue = "QueueService",
				RequestLeaveQueue = "QueueService",
				QueueStatus = "QueueService",
				RequestPartyAction = "PartyService",
				RequestSetReady = "PartyService",
				PartyUpdated = "PartyService",
				RequestCustomLobbyAction = "MatchmakingService",
				CustomLobbyUpdated = "MatchmakingService",
				MatchFound = "MatchmakingService",
			}
			for name, owner in owned do
				t.expect(Remotes[name]).never.toBeNil()
				t.expect(Remotes[name].Owner).toBe(owner)
				t.expect(Remotes[name].Reliability).toBe("Reliable")
			end
		end)
	end)

	t.describe("QueueConfig", function()
		t.it("is frozen and finite", function()
			local bad: { string } = {}
			collectBadNumbers(QueueConfig, "QueueConfig", bad)
			t.expect(bad).toEqual({})
			t.expect(table.isfrozen(QueueConfig)).toBe(true)
			t.expect(table.isfrozen(QueueConfig.Playlists.QuickTurfWar)).toBe(true)
		end)

		t.it("offers the planned playlists", function()
			for _, id in {
				"QuickTurfWar",
				"QuickTeamDeathmatch",
				"QuickCaptureTheFlag",
				"QuickFreeForAll",
				"QuickGunGame",
				"Duels1v1",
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
			t.expect(table.find({ "RealFirst", "Bots", "BotsAfter", "HumansOnly" }, QueueConfig.Matchmaking.CompetitiveFill)).never.toBeNil()
			-- (real players first 2026-11-06) the Duels under "RealFirst" and the arcade cards wait for a real opponent
			local wait = QueueConfig.Matchmaking.RealPlayerWait
			t.expect(type(wait) == "number" and wait >= 10 and wait <= 15).toBe(true)
			local function expectWait(playlist: any, on: boolean)
				if on then
					t.expect(playlist.RealPlayerWait).toBe(wait)
				else
					t.expect(playlist.RealPlayerWait).toBeNil()
				end
			end
			for _, id in { "Duels1v1", "Duels2v2", "Duels3v3", "Duels4v4" } do
				expectWait(playlists[id], QueueConfig.Matchmaking.CompetitiveFill == "RealFirst")
			end
			for _, id in { "QuickCaptureTheFlag", "QuickTeamDeathmatch", "QuickFreeForAll" } do
				local playlist = playlists[id]
				expectWait(playlist, QueueConfig.Matchmaking.ArcadeRealPlayerFirst == true)
				t.expect(playlist.MaxHumans).toBe(4)
				t.expect(type(playlist.JoinInProgress)).toBe("boolean")
				t.expect(playlist.BotFill).toBe(true)
				t.expect(playlist.MaxPlayers).toBe(8)
				if id == "QuickFreeForAll" then
					-- (2026-11-07, user request) FFA plays on Testing Map only
					t.expect(playlist.MapPool).toEqual({ "TestingMap" })
				else
					t.expect(playlist.MapPool).toBeNil() -- today's quick-play maps
				end
			end
			t.expect(playlists.QuickFreeForAll.MaxPartySize).toBe(4) -- (2026-11-08, PartyUI D8) parties may queue Free-for-all (QueueConfig FFA_PARTY_SIZE; was 1)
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

		t.it("keeps every queueable playlist consistent", function()
			for id, playlist in QueueConfig.Playlists do
				t.expect(playlist.Id).toBe(id)
				if not playlist.Queueable then
					continue
				end
				t.expect(type(playlist.ModeId)).toBe("string")
				t.expect(playlist.TeamCount == 0 or playlist.TeamCount == 2).toBe(true)
				if playlist.TeamCount > 0 then
					t.expect(playlist.MaxPlayers).toBe(playlist.TeamCount * playlist.TeamSize)
					t.expect(playlist.MaxPartySize <= playlist.TeamSize).toBe(true)
				else
					t.expect(playlist.MaxPlayers).toBeGreaterThan(1)
				end
				t.expect(playlist.MaxPartySize >= 1).toBe(true)
				t.expect(playlist.MaxPartySize <= QueueConfig.Party.MaxSize).toBe(true)
				t.expect(table.find(QueueConfig.BotDifficulties, playlist.BotDifficulty)).never.toBeNil()
				local previousAfter, previousFraction = -1, 2
				for _, stage in playlist.SearchExpansion do
					t.expect(stage.After > previousAfter).toBe(true)
					t.expect(stage.MinHumansFraction <= previousFraction).toBe(true)
					t.expect(stage.MinHumansFraction >= 0 and stage.MinHumansFraction <= 1).toBe(true)
					previousAfter, previousFraction = stage.After, stage.MinHumansFraction
				end
				t.expect(#playlist.SearchExpansion).toBeGreaterThan(0)
				t.expect(playlist.SearchExpansion[1].After).toBe(0)
			end
		end)

		t.it("uses canonical ModeCatalog mode ids", function()
			for id, playlist in QueueConfig.Playlists do
				local modeId = playlist.ModeId
				if playlist.Queueable and modeId ~= nil then
					local entry = ModeCatalog.Get(modeId)
					t.expect(entry).never.toBeNil()
					if entry and not playlist.StudioOnly then
						t.expect(entry.Hidden).toBe(false)
					end
					if entry then
						t.expect(entry.TeamCount).toBe(playlist.TeamCount)
					end
				end
				if playlist.StudioOnly then
					-- dev playlists are for exercising the queue; (audit 2026-11-13, round 4: Remove Ranked) DevRanked follows RankedConfig.Enabled
					t.expect(playlist.Queueable).toBe(playlist.Ranked ~= true or RankedConfig.Enabled ~= false)
					-- DevDummy (Chat 21) and DevTurfWar (Chat 27, queue -> Turf War in Studio).
					t.expect(string.sub(id, 1, 3)).toBe("Dev")
				end
			end
			for _, modeId in QueueConfig.Custom.Modes do
				local entry = ModeCatalog.Get(modeId)
				t.expect(entry).never.toBeNil()
				t.expect((entry :: any).TeamCount).toBe(QueueConfig.Custom.ModeLimits[modeId].TeamCount)
			end
		end)

		t.it("keeps custom lobby rules consistent", function()
			local custom = QueueConfig.Custom
			t.expect(custom.MaxPlayers).toBe(8)
			t.expect(custom.DurationMin).toBe(60)
			t.expect(custom.DurationMax).toBe(600)
			t.expect(custom.Defaults.Duration >= custom.DurationMin and custom.Defaults.Duration <= custom.DurationMax).toBe(true)
			t.expect(table.find(custom.Modes, custom.Defaults.ModeId)).never.toBeNil()
			t.expect(table.find(QueueConfig.BotDifficulties, custom.Defaults.BotDifficulty)).never.toBeNil()
			for _, modeId in custom.Modes do
				local limits = custom.ModeLimits[modeId]
				t.expect(limits).never.toBeNil()
				if limits.TeamCount > 0 then
					t.expect(limits.MaxPlayers).toBe(limits.TeamCount * limits.MaxPerTeam)
				end
				t.expect(limits.MaxPlayers <= custom.MaxPlayers).toBe(true)
			end
			-- (matchmaking 2026-10-20) phase 2 on reserved servers of this place (rollback: "SinglePlace")
			t.expect(QueueConfig.Deployment.Mode).toBe("LobbyAndMatch")
		end)
	end)
end
