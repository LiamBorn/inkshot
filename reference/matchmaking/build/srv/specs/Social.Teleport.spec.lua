--!strict
-- Phase 2 reserved servers (Chat 21) with the Studio mocks: TeleportAdapter mock, the
-- reserved-server Launcher (authoritative match record + teleports), MatchPlaceReceiver on the match
-- server, and an end-to-end queue flow across two simulated lobby servers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Services = ServerScriptService.Server.Services
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local Launcher = require(Services.MatchmakingService.Launcher)
local MatchFormer = require(Services.MatchmakingService.MatchFormer)
local MatchPlaceReceiver = require(Services.MatchmakingService.MatchPlaceReceiver)
local MatchPort = require(Services.MatchmakingService.MatchPort)
local MatchReconnect = require(Services.MatchmakingService.MatchReconnect)
local SettingsRules = require(Services.MatchmakingService.SettingsRules)
local TeleportAdapter = require(Services.MatchmakingService.TeleportAdapter)
local MemoryStoreQueuePool = require(Services.QueueService.MemoryStoreQueuePool)
local QueueCore = require(Services.QueueService.QueueCore)
local QueueTypes = require(Services.QueueService.QueueTypes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Fakes.SocialFakes)

local MATCH_PLACE = 777
local LOBBY_PLACE = 555

local function settings(): any
	return {
		ModeId = "TurfWar",
		MapId = "SpecArena",
		BotFill = true,
		Ranked = false,
		TeamAssignments = { [1] = 1, [2] = 2 },
	}
end

local function reserved(store: any, adapter: any, clock: SocialFakes.Clock): Launcher.Launcher
	return Launcher.reservedServer({
		Teleport = adapter,
		Store = store,
		MatchPlaceId = MATCH_PLACE,
		RecordTtl = 600,
		Now = clock.Now,
		Log = SocialFakes.silentLog(),
	})
end

return function(t: TestKit.Context)
	t.describe("TeleportAdapter mock", function()
		t.it("records reservations and teleports and can fail on demand", function()
			local players = SocialFakes.players()
			local adapter = TeleportAdapter.mock()
			t.expect(adapter.IsMock).toBe(true)
			local ok, code, serverId = adapter:ReserveServer(MATCH_PLACE)
			t.expect(ok).toBe(true)
			t.expect(code).toBe("mock-access-1")
			t.expect(serverId).toBe("mock-server-1")
			t.expect((adapter:TeleportToReserved({ players.Add(1), players.Add(2) }, MATCH_PLACE, code :: string, { MatchId = "M" }))).toBe(true)
			t.expect(adapter.Teleports[1].UserIds).toEqual({ 1, 2 })
			t.expect(adapter.Teleports[1].Kind).toBe("Reserved")
			adapter.FailReserve = "quota"
			local reservedOk, reason = adapter:ReserveServer(MATCH_PLACE)
			t.expect(reservedOk).toBe(false)
			t.expect(reason).toBe("quota")
			adapter.FailTeleport = "offline"
			t.expect((adapter:TeleportToPlace({ players.Add(3) }, LOBBY_PLACE))).toBe(false)
		end)

		t.it("is what Studio gets by default", function()
			if RunService:IsStudio() and QueueConfig.Deployment.UseMocksInStudio then
				t.expect(TeleportAdapter.default().IsMock).toBe(true)
			end
		end)
	end)

	t.describe("reserved-server launcher", function()
		t.it("reserves a server, writes the authoritative match record and teleports a custom lobby", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local adapter = TeleportAdapter.mock()
			local players = SocialFakes.players()
			local launcher = reserved(store, adapter, clock)
			t.expect(launcher.Kind).toBe("ReservedServer")
			local ok, result = launcher:Launch({
				Kind = "Custom",
				MatchId = "M1",
				Settings = settings(),
				UserIds = { 1, 2 },
				Players = { players.Add(1), players.Add(2) },
			})
			t.expect(ok).toBe(true)
			local launched = result :: Launcher.LaunchResult
			t.expect(launched.Teleporting).toBe(true)
			t.expect(launched.PlaceId).toBe(MATCH_PLACE)
			t.expect(launched.AccessCode).toBe("mock-access-1")
			local record = MatchPlaceReceiver.parseRecord((store:GetSortedMap(Launcher.MATCH_RECORDS_MAP):GetAsync("mock-server-1")))
			t.expect(record).never.toBeNil()
			t.expect((record :: any).MatchId).toBe("M1")
			t.expect((record :: any).Settings.TeamAssignments).toEqual({ [1] = 1, [2] = 2 })
			t.expect(adapter.Teleports[1].AccessCode).toBe("mock-access-1")
			t.expect(adapter.Teleports[1].UserIds).toEqual({ 1, 2 })
		end)

		t.it("does not teleport queue matches itself (tickets do)", function()
			local clock = SocialFakes.clock()
			local adapter = TeleportAdapter.mock()
			local launcher = reserved(MockMemoryStore.new(clock.Now), adapter, clock)
			local ok = launcher:Launch({ Kind = "Queue", MatchId = "M2", Settings = settings(), UserIds = { 1 }, Players = {} })
			t.expect(ok).toBe(true)
			t.expect(#adapter.Teleports).toBe(0)
		end)

		t.it("reports each failure step", function()
			local clock = SocialFakes.clock()
			local players = SocialFakes.players()
			local request = {
				Kind = "Custom" :: "Custom",
				MatchId = "M3",
				Settings = settings(),
				UserIds = { 1 },
				Players = { players.Add(1) },
			}
			local adapter = TeleportAdapter.mock()
			adapter.FailReserve = "quota"
			local _, _, reason = reserved(MockMemoryStore.new(clock.Now), adapter, clock):Launch(request)
			t.expect(reason).toBe("ReserveFailed")

			local brokenStore = MockMemoryStore.new(clock.Now)
			brokenStore:SetFailureHook(function(): string?
				return "down"
			end)
			local _, _, recordReason = reserved(brokenStore, TeleportAdapter.mock(), clock):Launch(request)
			t.expect(recordReason).toBe("RecordFailed")

			local offline = TeleportAdapter.mock()
			offline.FailTeleport = "offline"
			local _, _, teleportReason = reserved(MockMemoryStore.new(clock.Now), offline, clock):Launch(request)
			t.expect(teleportReason).toBe("TeleportFailed")

			local noPlace = Launcher.reservedServer({
				Teleport = TeleportAdapter.mock(),
				Store = MockMemoryStore.new(clock.Now),
				MatchPlaceId = 0,
				RecordTtl = 600,
				Now = clock.Now,
			})
			local can, why = noPlace:CanLaunch()
			t.expect(can).toBe(false)
			t.expect(why).toBe("NoMatchPlace")
		end)
	end)

	t.describe("match place receiver", function()
		t.it("waits for the roster, starts the recorded match and sends everyone back afterwards", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local adapter = TeleportAdapter.mock()
			local players = SocialFakes.players()
			reserved(store, adapter, clock):Launch({ Kind = "Queue", MatchId = "M4", Settings = settings(), UserIds = { 1, 2 }, Players = {} })
			local reconnect = MatchReconnect.new({ Store = store, Ttl = 600 })
			reconnect:RememberAsync({ 1, 2 }, { MatchId = "M4", PlaceId = MATCH_PLACE, AccessCode = "mock-access-1" })
			local fake = SocialFakes.matchService()
			local arrivals = 0
			local receiver = MatchPlaceReceiver.new({
				Store = store,
				PrivateServerId = "mock-server-1",
				Port = MatchPort.fromService(fake),
				Teleport = adapter,
				Reconnect = reconnect,
				LobbyPlaceId = LOBBY_PLACE,
				RosterWait = 20,
				Now = clock.Now,
				GetPlayers = players.List,
				Wait = function(seconds: number)
					clock.Advance(seconds)
					arrivals += 1
					players.Add(arrivals) -- one player arrives per poll
				end,
			})
			local ok, reason = receiver:Run()
			t.expect(ok).toBe(true)
			t.expect(reason).toBeNil()
			t.expect(arrivals).toBe(2)
			t.expect(fake.Started[1].ModeId).toBe("TurfWar")
			t.expect(fake.Started[1].TeamAssignments).toEqual({ [1] = 1, [2] = 2 })
			receiver:HandleMatchEnded("FAKE-MATCH-1")
			local back = adapter.Teleports[#adapter.Teleports]
			t.expect(back.Kind).toBe("Place")
			t.expect(back.PlaceId).toBe(LOBBY_PLACE)
			t.expect(back.UserIds).toEqual({ 1, 2 })
			t.expect(reconnect:LookupAsync(1)).toBeNil()
		end)

		t.it("starts without absentees after the roster wait and refuses bad records", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local players = SocialFakes.players()
			players.Add(1)
			reserved(store, TeleportAdapter.mock(), clock):Launch({ Kind = "Queue", MatchId = "M5", Settings = settings(), UserIds = { 1, 2 }, Players = {} })
			local fake = SocialFakes.matchService()
			local function receiver(serverId: string, list: () -> { Player })
				return MatchPlaceReceiver.new({
					Store = store,
					PrivateServerId = serverId,
					Port = MatchPort.fromService(fake),
					Teleport = TeleportAdapter.mock(),
					LobbyPlaceId = LOBBY_PLACE,
					RosterWait = 5,
					Now = clock.Now,
					GetPlayers = list,
					Wait = function(seconds: number)
						clock.Advance(seconds)
					end,
				})
			end
			t.expect((receiver("mock-server-1", players.List):Run())).toBe(true)
			t.expect(#fake.Started).toBe(1)
			local _, reason = receiver("unknown", players.List):Run()
			t.expect(reason).toBe("NoMatchRecord")
			local nobody = function(): { Player }
				return {}
			end
			_, reason = receiver("mock-server-1", nobody):Run()
			t.expect(reason).toBe("NobodyArrived")
		end)
	end)

	t.describe("end-to-end queue flow across two lobby servers", function()
		t.it("forms one match from both servers and teleports each server's own players", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local adapter = TeleportAdapter.mock()
			local players = SocialFakes.players()

			type Server = { Core: QueueCore.QueueCore, Pool: QueueTypes.QueuePool, Users: { number } }
			local function server(jobId: string, users: { number }): Server
				local serverPool = MemoryStoreQueuePool.new({
					Store = store,
					JobId = jobId,
					Now = clock.Now,
					EntryTtl = 600,
					LeaseDuration = 10,
					TicketTtl = 60,
					RetryDelay = 0,
				})
				local core = QueueCore.new({
					Now = clock.Now,
					FindPlayer = function(userId: number): Player?
						return if table.find(users, userId) then players.Find(userId) else nil
					end,
					Publish = function() end,
					Parties = {
						GetPartyIdOf = function(): string?
							return nil
						end,
						GetLeaderUserId = function(): number?
							return nil
						end,
						GetMemberUserIds = function(): { number }?
							return nil
						end,
						AreAllReady = function(): boolean
							return true
						end,
					},
					Pool = serverPool,
					JobId = jobId,
				})
				for _, userId in users do
					players.Add(userId)
				end
				return { Core = core, Pool = serverPool, Users = users }
			end

			local serverA = server("A", { 1, 2, 3 })
			local serverB = server("B", { 4, 5 })
			for _, userId in serverA.Users do
				assert(serverA.Core:Join(players.Find(userId) :: Player, "Duels2v2"))
				clock.Advance(0.1)
			end
			for _, userId in serverB.Users do
				assert(serverB.Core:Join(players.Find(userId) :: Player, "Duels2v2"))
				clock.Advance(0.1)
			end

			-- Server A wins the lease and runs the matchmaker for the playlist.
			t.expect(serverA.Pool:AcquireLease("Duels2v2")).toBe(true)
			t.expect(serverB.Pool:AcquireLease("Duels2v2")).toBe(false)
			local playlist = QueueConfig.Playlists.Duels2v2
			local entries = serverA.Pool:Snapshot("Duels2v2", 64)
			t.expect(#entries).toBe(5)
			local plan = MatchFormer.Form(playlist, entries, clock.Now()) :: MatchFormer.Plan
			t.expect(plan.HumanCount).toBe(4) -- the four oldest: 1, 2, 3 (A) and 4 (B)
			t.expect(serverA.Pool:Claim("Duels2v2", plan.EntryIds, "M9")).toBe(true)
			local matchSettings = MatchFormer.BuildSettings(plan, "DuelBox", playlist, "Day")
			local ok, result = reserved(store, adapter, clock):Launch({
				Kind = "Queue",
				MatchId = "M9",
				Settings = matchSettings,
				UserIds = plan.UserIds,
				Players = {},
			})
			t.expect(ok).toBe(true)
			local launched = result :: Launcher.LaunchResult
			for _, userId in plan.UserIds do
				serverA.Pool:PostTicket(userId, {
					MatchId = "M9",
					QueueId = "Duels2v2",
					ModeId = matchSettings.ModeId,
					MapId = matchSettings.MapId,
					PlaceId = launched.PlaceId :: number,
					AccessCode = launched.AccessCode :: string,
					TeamId = plan.Assignments[userId],
					CreatedAt = clock.Now(),
				})
			end
			serverA.Pool:Remove("Duels2v2", plan.EntryIds)

			-- Each server polls tickets for its own searching players and teleports them.
			for _, lobbyServer in { serverA, serverB } do
				local group: { Player } = {}
				local entryIds: { string } = {}
				for _, userId in lobbyServer.Users do
					local searching = lobbyServer.Core:GetEntryOf(userId)
					if searching then
						local ticket = lobbyServer.Pool:TakeTicket(userId)
						if ticket then
							table.insert(group, players.Find(userId) :: Player)
							table.insert(entryIds, searching.EntryId)
							t.expect(ticket.AccessCode).toBe(launched.AccessCode)
						end
					end
				end
				lobbyServer.Core:MarkFound(entryIds, { MatchId = "M9", Teleporting = true })
				if #group > 0 then
					adapter:TeleportToReserved(group, MATCH_PLACE, launched.AccessCode :: string, { MatchId = "M9" })
				end
			end

			t.expect(adapter.Teleports[1].UserIds).toEqual({ 1, 2, 3 })
			t.expect(adapter.Teleports[2].UserIds).toEqual({ 4 })
			t.expect(serverB.Core:IsSearching(5)).toBe(true) -- the fifth player keeps searching
			t.expect(serverA.Core:IsSearching(1)).toBe(false)
			local record = MatchPlaceReceiver.parseRecord((store:GetSortedMap(Launcher.MATCH_RECORDS_MAP):GetAsync(
				launched.PrivateServerId :: string
			))) :: any
			t.expect(record.UserIds).toEqual(plan.UserIds)
			t.expect(SettingsRules.Equal(record.Settings, matchSettings)).toBe(true)
		end)
	end)
end
