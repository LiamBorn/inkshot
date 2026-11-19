--!strict
-- Phase 2 reserved servers (Chat 21) with the Studio mocks: TeleportAdapter mock, the
-- reserved-server Launcher (authoritative match record + teleports), MatchPlaceReceiver on the match
-- server, and an end-to-end queue flow across two simulated lobby servers.
-- (matchmaking 2026-10-20) The receiver cases follow BACKEND B5: the trip back at Resetting, the record deleted after
-- the read, presence = save loaded, the roster attributes, strangers / quitters / failures / aborts sent back.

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

	-- (matchmaking 2026-10-20, BACKEND B5: F2 / F3) the receiver of a match server
	t.describe("match place receiver", function()
		type World = {
			Clock: SocialFakes.Clock,
			Store: any,
			Adapter: any,
			Players: SocialFakes.PlayerDirectory,
			Fake: any,
			Attributes: { [string]: any },
			PlayerAttributes: { [number]: { [string]: any } },
			Ready: { [number]: boolean },
		}
		local function world(): World
			local clock = SocialFakes.clock()
			return {
				Clock = clock,
				Store = MockMemoryStore.new(clock.Now),
				Adapter = TeleportAdapter.mock(),
				Players = SocialFakes.players(),
				Fake = SocialFakes.matchService(),
				Attributes = {},
				PlayerAttributes = {},
				Ready = {},
			}
		end
		local function launch(w: World, matchId: string, userIds: { number }, extra: { [string]: any }?): Launcher.LaunchResult
			local request: any = { Kind = "Queue", MatchId = matchId, Settings = settings(), UserIds = userIds, Players = {} }
			for key, value in extra or {} do
				request[key] = value
			end
			local ok, result = reserved(w.Store, w.Adapter, w.Clock):Launch(request)
			assert(ok and result, "launch failed")
			return result :: Launcher.LaunchResult
		end
		local function receiver(w: World, serverId: string, options: { [string]: any }?): MatchPlaceReceiver.MatchPlaceReceiver
			local base: any = {
				Store = w.Store,
				PrivateServerId = serverId,
				Port = MatchPort.fromService(w.Fake),
				Teleport = w.Adapter,
				LobbyPlaceId = LOBBY_PLACE,
				RosterWait = 5,
				Now = w.Clock.Now,
				GetPlayers = w.Players.List,
				Wait = function(seconds: number)
					w.Clock.Advance(seconds)
				end,
				Delay = function(_seconds: number, fn: () -> ())
					fn() -- the trip back at once (ReturnDelay is the live wait)
				end,
				SetAttribute = function(name: string, value: any)
					w.Attributes[name] = value
				end,
				SetPlayerAttribute = function(player: Player, name: string, value: any)
					local bag = w.PlayerAttributes[player.UserId] or {}
					bag[name] = value
					w.PlayerAttributes[player.UserId] = bag
				end,
				Log = SocialFakes.silentLog(),
			}
			for key, value in options or {} do
				base[key] = value
			end
			return MatchPlaceReceiver.new(base)
		end
		local function lastTeleport(w: World): any
			return w.Adapter.Teleports[#w.Adapter.Teleports]
		end

		t.it("waits for the roster, starts the recorded match and sends everyone back at Resetting", function()
			local w = world()
			launch(w, "M4", { 1, 2 })
			local reconnect = MatchReconnect.new({ Store = w.Store, Ttl = 600 })
			reconnect:RememberAsync({ 1, 2 }, { MatchId = "M4", PlaceId = MATCH_PLACE, AccessCode = "mock-access-1" })
			local arrivals = 0
			local r = receiver(w, "mock-server-1", {
				Reconnect = reconnect,
				RosterWait = 20,
				Wait = function(seconds: number)
					w.Clock.Advance(seconds)
					arrivals += 1
					w.Players.Add(arrivals) -- one player arrives per poll
				end,
			})
			local ok, reason = r:Run()
			t.expect(ok).toBe(true)
			t.expect(reason).toBeNil()
			t.expect(arrivals).toBe(2)
			t.expect(w.Fake.Started[1].ModeId).toBe("TurfWar")
			t.expect(w.Fake.Started[1].TeamAssignments).toEqual({ [1] = 1, [2] = 2 })
			t.expect(r:GetState().Phase).toBe("Started")
			-- MatchEnded (= the Results begin) only forgets the reconnect records: nobody leaves before the show
			local before = #w.Adapter.Teleports
			r:HandleMatchEnded("FAKE-MATCH-1")
			t.expect(#w.Adapter.Teleports).toBe(before)
			t.expect(reconnect:LookupAsync(1)).toBeNil()
			r:HandlePhaseChanged("Resetting", "Results")
			local back = lastTeleport(w)
			t.expect(back.Kind).toBe("Place")
			t.expect(back.PlaceId).toBe(LOBBY_PLACE)
			t.expect(back.UserIds).toEqual({ 1, 2 })
			t.expect(back.Data).toEqual({ Kind = "Return", FromMatchId = "M4", Reason = "MatchEnded" })
			t.expect(r:GetState().Phase).toBe("Returning")
		end)

		t.it("deletes the record once read, so a restarted server cannot replay the match", function()
			local w = world()
			local launched = launch(w, "M6", { 1 })
			w.Players.Add(1)
			t.expect((receiver(w, launched.PrivateServerId :: string):Run())).toBe(true)
			t.expect(w.Store:GetSortedMap(Launcher.MATCH_RECORDS_MAP):GetAsync(launched.PrivateServerId)).toBeNil()
			local again = receiver(w, launched.PrivateServerId :: string)
			local ok, reason = again:Run()
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoMatchRecord")
			t.expect(#w.Fake.Started).toBe(1)
			t.expect(lastTeleport(w).Data.Reason).toBe("NoMatchRecord") -- the player here is sent back, not stranded
		end)

		t.it("starts without absentees after the roster wait; nobody here = NobodyArrived", function()
			local w = world()
			w.Players.Add(1)
			launch(w, "M5", { 1, 2 })
			t.expect((receiver(w, "mock-server-1"):Run())).toBe(true)
			t.expect(#w.Fake.Started).toBe(1)
			t.expect(w.Attributes.MatchRosterReady).toBe(1)
			t.expect(w.Attributes.MatchBots).toBe(1) -- seats 2 (TeamSize-less settings: the roster), one human here
			local _, reason = receiver(w, "unknown"):Run()
			t.expect(reason).toBe("NoMatchRecord")
			launch(w, "M7", { 3 })
			local nobody = receiver(w, "mock-server-2", {
				GetPlayers = function(): { Player }
					return {}
				end,
			})
			_, reason = nobody:Run()
			t.expect(reason).toBe("NobodyArrived")
		end)

		t.it("counts a player only once their save is loaded, and publishes the roster for the arrival screen", function()
			local w = world()
			local duel = MatchFormer.BuildSettings(
				MatchFormer.Form(QueueConfig.Playlists.Duels2v2, {
					{ EntryId = "S:1", QueueId = "Duels2v2", LeaderUserId = 1, UserIds = { 1 }, EnqueuedAt = 0 },
					{ EntryId = "S:2", QueueId = "Duels2v2", LeaderUserId = 2, UserIds = { 2 }, EnqueuedAt = 0.1 },
				}, 1) :: MatchFormer.Plan,
				"SpecArena",
				QueueConfig.Playlists.Duels2v2,
				"Day"
			)
			local result = reserved(w.Store, w.Adapter, w.Clock):Launch({
				Kind = "Queue",
				MatchId = "M8",
				Settings = duel,
				UserIds = { 1, 2 },
				Players = {},
				QueueId = "Duels2v2",
				Seats = 4,
			})
			t.expect(result).toBe(true)
			w.Players.Add(1)
			w.Players.Add(2)
			w.Ready[1] = true -- 2 is here, still loading its save
			local polls = 0
			local r = receiver(w, "mock-server-1", {
				RosterWait = 20,
				IsReady = function(player: Player): boolean
					return w.Ready[player.UserId] == true
				end,
				Wait = function(seconds: number)
					w.Clock.Advance(seconds)
					polls += 1
					if polls == 3 then
						w.Ready[2] = true
					end
				end,
			})
			t.expect((r:Run())).toBe(true)
			t.expect(polls).toBe(3) -- it waited for the save, not just the arrival
			t.expect(w.Attributes.MatchQueueId).toBe("Duels2v2")
			t.expect(w.Attributes.MatchTeamSize).toBe(2)
			t.expect(w.Attributes.MatchSize).toBe(4)
			t.expect(w.Attributes.MatchRosterExpected).toBe(2)
			t.expect(w.Attributes.MatchRosterReady).toBe(2)
			t.expect(w.Attributes.MatchBots).toBe(2)
			t.expect(w.PlayerAttributes[1].MatchTeamId).toBe(duel.TeamAssignments[1])
			t.expect(w.PlayerAttributes[2].MatchTeamId).toBe(duel.TeamAssignments[2])
			t.expect(w.Fake.Started[1].TeamSize).toBe(2)
		end)

		-- (matchmaking 2026-10-20) mm-tp's opening loadout frame: Intro no sooner than formation + PrematchHold
		t.it("stretches Loading so Intro starts no sooner than formation + PrematchHold, capped", function()
			local w = world()
			local durations: { any } = {}
			w.Fake.SetPhaseDurations = function(_self: any, overrides: any)
				table.insert(durations, overrides)
			end
			launch(w, "M13", { 1 }) -- formed now
			w.Players.Add(1)
			w.Clock.Advance(6) -- the roster is in 6 s later
			local r = receiver(w, "mock-server-1", { PrematchHold = 21, PrematchHoldMax = 20 })
			t.expect((r:Run())).toBe(true)
			t.expect(durations).toEqual({ { Loading = 15 } })
			t.expect(r:GetState().LoadingHold).toBe(15)
			launch(w, "M14", { 2 })
			w.Players.Add(2)
			local capped = receiver(w, "mock-server-2", { PrematchHold = 40, PrematchHoldMax = 20 })
			t.expect((capped:Run())).toBe(true)
			t.expect(durations[2]).toEqual({ Loading = 20 })
			launch(w, "M15", { 3 })
			w.Players.Add(3)
			w.Clock.Advance(25) -- too late for a hold: MatchService's own Loading
			local late = receiver(w, "mock-server-3", { PrematchHold = 21, PrematchHoldMax = 20 })
			t.expect((late:Run())).toBe(true)
			t.expect(#durations).toBe(2)
			t.expect(late:GetState().LoadingHold).toBeNil()
		end)

		-- (2026-11-08, the round's countdown) Loading is held open, then cut once everyone has loaded in
		local COUNTED = { RoundCountdown = 10, RoundCountdownWait = 20, RoundCountdownLead = 0.5 }
		local function counted(w: World): ({ any }, { number }, { any })
			local durations: { any } = {}
			local skips: { number } = {}
			local delays: { any } = {}
			w.Fake.SetPhaseDurations = function(_self: any, overrides: any)
				table.insert(durations, overrides)
			end
			w.Fake.SkipPhase = function(_self: any, after: number): boolean
				table.insert(skips, after)
				return true
			end
			w.Fake.GetPhase = function(): string
				return "Loading"
			end
			return durations, skips, delays
		end
		local function countOptions(delays: { any }, extra: { [string]: any }?): { [string]: any }
			local options: { [string]: any } = table.clone(COUNTED)
			options.Delay = function(seconds: number, fn: () -> ())
				table.insert(delays, { Seconds = seconds, Run = fn })
			end
			for key, value in extra or {} do
				options[key] = value
			end
			return options
		end

		t.it("the round's countdown: Loading held open, the count starts when everyone has loaded in, gone at Intro", function()
			local w = world()
			local durations, skips, delays = counted(w)
			launch(w, "M20", { 1, 2 })
			local one = w.Players.Add(1)
			local two = w.Players.Add(2)
			local r = receiver(w, "mock-server-1", countOptions(delays))
			t.expect((r:Run())).toBe(true)
			t.expect(durations).toEqual({ { Loading = 30.5 } }) -- the 20 s wait + 10 s + the 0.5 s lock lead
			t.expect(w.Attributes.RoundCountdown).toBe("Waiting")
			t.expect(r:GetState().Countdown).toBe("Waiting")
			t.expect(#skips).toBe(0)
			r:HandleLoadedIn(one)
			t.expect(#skips).toBe(0)
			r:HandleLoadedIn(one) -- once is enough
			t.expect(#skips).toBe(0)
			r:HandleLoadedIn(two)
			t.expect(skips).toEqual({ 10.5 })
			t.expect(w.Attributes.RoundCountdown).toBe("Running")
			r:HandleLoadedIn(two)
			t.expect(#skips).toBe(1)
			r:HandlePhaseChanged("Intro", "Loading")
			t.expect(w.Attributes.RoundCountdown).toBeNil()
			t.expect(r:GetState().Countdown).toBeNil()
		end)

		t.it("the round's countdown: a player already in when the match starts counts; a slow one holds it only for the wait", function()
			local w = world()
			local _, skips, delays = counted(w)
			launch(w, "M21", { 1 })
			local one = w.Players.Add(1)
			local r = receiver(w, "mock-server-1", countOptions(delays))
			r:HandleLoadedIn(one) -- before the match started
			t.expect((r:Run())).toBe(true)
			t.expect(skips).toEqual({ 10.5 })
			t.expect(w.Attributes.RoundCountdown).toBe("Running")

			local w2 = world()
			local _, skips2, delays2 = counted(w2)
			launch(w2, "M22", { 1, 2 })
			local first = w2.Players.Add(1)
			w2.Players.Add(2)
			local r2 = receiver(w2, "mock-server-1", countOptions(delays2))
			t.expect((r2:Run())).toBe(true)
			r2:HandleLoadedIn(first)
			t.expect(#skips2).toBe(0)
			t.expect(delays2[1].Seconds).toBe(20)
			delays2[1].Run() -- the wait is over: the count starts without player 2
			t.expect(skips2).toEqual({ 10.5 })
			t.expect(w2.Attributes.RoundCountdown).toBe("Running")
			delays2[1].Run() -- only once
			t.expect(#skips2).toBe(1)
		end)

		t.it("the round's countdown: a player who leaves no longer holds it up; a refused skip tries again, then gives up", function()
			local w = world()
			local _, skips, delays = counted(w)
			launch(w, "M23", { 1, 2 })
			local one = w.Players.Add(1)
			local two = w.Players.Add(2)
			local r = receiver(w, "mock-server-1", countOptions(delays))
			t.expect((r:Run())).toBe(true)
			r:HandleLoadedIn(one)
			r:HandlePlayerRemoving(two)
			t.expect(skips).toEqual({ 10.5 })

			local w2 = world()
			local _, _, delays2 = counted(w2)
			local tried = 0
			w2.Fake.SkipPhase = function(): boolean
				tried += 1
				return tried >= 3 -- inside a phase transition twice
			end
			launch(w2, "M24", { 1 })
			local solo = w2.Players.Add(1)
			local r2 = receiver(w2, "mock-server-1", countOptions(delays2))
			t.expect((r2:Run())).toBe(true)
			r2:HandleLoadedIn(solo)
			t.expect(tried).toBe(1)
			t.expect(w2.Attributes.RoundCountdown).toBe("Waiting")
			delays2[#delays2].Run()
			t.expect(tried).toBe(2)
			delays2[#delays2].Run()
			t.expect(tried).toBe(3)
			t.expect(w2.Attributes.RoundCountdown).toBe("Running")

			local w3 = world()
			local _, _, delays3 = counted(w3)
			w3.Fake.SkipPhase = function(): boolean
				return false
			end
			w3.Fake.GetPhase = function(): string
				return "Intro" -- too late: no countdown
			end
			launch(w3, "M25", { 1 })
			local late = w3.Players.Add(1)
			local r3 = receiver(w3, "mock-server-1", countOptions(delays3))
			t.expect((r3:Run())).toBe(true)
			r3:HandleLoadedIn(late)
			t.expect(w3.Attributes.RoundCountdown).toBeNil()
		end)

		t.it("the round's countdown: off (RoundCountdown 0) is PrematchHold as before, with no attribute", function()
			local w = world()
			local durations, skips, delays = counted(w)
			launch(w, "M26", { 1 })
			local one = w.Players.Add(1)
			w.Clock.Advance(6)
			local r = receiver(w, "mock-server-1", countOptions(delays, { RoundCountdown = 0, PrematchHold = 21, PrematchHoldMax = 20 }))
			t.expect((r:Run())).toBe(true)
			t.expect(durations).toEqual({ { Loading = 15 } })
			t.expect(w.Attributes.RoundCountdown).toBeNil()
			r:HandleLoadedIn(one)
			t.expect(#skips).toBe(0)
		end)

		t.it("sends a stranger back at once and keeps a player the Admit hook lets in", function()
			local w = world()
			launch(w, "M10", { 1 })
			w.Players.Add(1)
			local r = receiver(w, "mock-server-1", {
				Admit = function(player: Player): boolean
					return player.UserId == 3
				end,
			})
			t.expect((r:Run())).toBe(true)
			local stranger = w.Players.Add(2)
			r:HandlePlayerAdded(stranger)
			local back = lastTeleport(w)
			t.expect(back.UserIds).toEqual({ 2 })
			t.expect(back.Data.Reason).toBe("NotInMatch")
			local late = w.Players.Add(3)
			local count = #w.Adapter.Teleports
			r:HandlePlayerAdded(late)
			t.expect(#w.Adapter.Teleports).toBe(count)
			t.expect(r:IsMember(3)).toBe(true)
			t.expect(w.PlayerAttributes[3].MatchTeamId).toBe(0)
		end)

		t.it("sends a QUIT MATCH player straight back, and everyone back after an aborted match", function()
			local w = world()
			launch(w, "M11", { 1, 2 })
			w.Players.Add(1)
			w.Players.Add(2)
			local r = receiver(w, "mock-server-1")
			t.expect((r:Run())).toBe(true)
			r:HandleParticipantLeft({ UserId = 2, Reason = "Disconnected" })
			local count = #w.Adapter.Teleports
			t.expect(count).toBe(0)
			r:HandleParticipantLeft({ UserId = 2, Reason = "Quit" })
			t.expect(lastTeleport(w).UserIds).toEqual({ 2 })
			t.expect(lastTeleport(w).Data.Reason).toBe("Quit")
			r:HandlePhaseChanged("Lobby", "Playing") -- AbortMatch: straight back to idle, no Resetting
			t.expect(lastTeleport(w).UserIds).toEqual({ 1, 2 })
			t.expect(lastTeleport(w).Data.Reason).toBe("Aborted")
			local late = w.Players.Add(1)
			r:HandlePlayerAdded(late) -- anyone arriving afterwards goes back too
			t.expect(lastTeleport(w).UserIds).toEqual({ 1 })
		end)

		t.it("a start failure sends everyone back instead of stranding them", function()
			local w = world()
			launch(w, "M12", { 1 })
			w.Players.Add(1)
			local broken = SocialFakes.matchService()
			broken.FailWith = "no map"
			local r = receiver(w, "mock-server-1", { Port = MatchPort.fromService(broken) })
			local ok, reason = r:Run()
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("StartFailed")
			t.expect(lastTeleport(w).UserIds).toEqual({ 1 })
			t.expect(lastTeleport(w).Data).toEqual({ Kind = "Return", FromMatchId = "M12", Reason = "StartFailed" })
			t.expect(r:GetState().Phase).toBe("Failed")
		end)

		-- (bug batch 2026-11-06, join loop) a reconnect record that outlived the player's seat bounced them lobby <-> match
		-- for 15 min: whoever a match server sends back loses the record, and a server that closes forgets all its members
		t.it("forgets the reconnect record of anyone it sends back (no lobby <-> match loop)", function()
			local w = world()
			local reconnect = MatchReconnect.new({ Store = w.Store, Ttl = 900 })
			local info = { MatchId = "M13", PlaceId = MATCH_PLACE, AccessCode = "mock-access-1" }
			-- a new instance of a reserved server whose match is gone (the old instance closed mid-match): NoMatchRecord
			reconnect:RememberAsync({ 1 }, info)
			w.Players.Add(1)
			local _, reason = receiver(w, "closed-server", { Reconnect = reconnect }):Run()
			t.expect(reason).toBe("NoMatchRecord")
			t.expect(lastTeleport(w).UserIds).toEqual({ 1 })
			t.expect(reconnect:LookupAsync(1)).toBeNil()
			-- a stranger and a QUIT MATCH player lose theirs; a member who only disconnected keeps theirs
			local w2 = world()
			local reconnect2 = MatchReconnect.new({ Store = w2.Store, Ttl = 900 })
			launch(w2, "M14", { 1, 2 })
			-- (audit 2026-11-12, server_match#3) records of this match (M14): the end clean-up only removes those
			reconnect2:RememberAsync({ 1, 2, 3 }, { MatchId = "M14", PlaceId = MATCH_PLACE, AccessCode = "mock-access-1" })
			w2.Players.Add(1)
			w2.Players.Add(2)
			local r = receiver(w2, "mock-server-1", { Reconnect = reconnect2 })
			t.expect((r:Run())).toBe(true)
			r:HandlePlayerAdded(w2.Players.Add(3))
			t.expect(lastTeleport(w2).Data.Reason).toBe("NotInMatch")
			t.expect(reconnect2:LookupAsync(3)).toBeNil()
			r:HandleParticipantLeft({ UserId = 1, Reason = "Disconnected" })
			t.expect(reconnect2:LookupAsync(1)).never.toBeNil()
			r:HandleParticipantLeft({ UserId = 2, Reason = "Quit" })
			t.expect(lastTeleport(w2).Data.Reason).toBe("Quit")
			t.expect(reconnect2:LookupAsync(2)).toBeNil()
			t.expect(reconnect2:LookupAsync(1)).never.toBeNil()
			-- the server closes (MatchmakingService's BindToClose calls HandleMatchEnded(nil)): every member's record goes
			r:HandleMatchEnded(nil)
			t.expect(reconnect2:LookupAsync(1)).toBeNil()
		end)

		t.it("a lobby never reconnects a player a match server sent back (TeleportData Kind Return)", function()
			t.expect(MatchReconnect.isTripBack({ TeleportData = { Kind = "Return", Reason = "NoMatchRecord" } })).toBe(true)
			t.expect(MatchReconnect.isTripBack({ TeleportData = { Kind = "Match", Reconnect = true } })).toBe(false)
			t.expect(MatchReconnect.isTripBack({ TeleportData = "Return" })).toBe(false)
			t.expect(MatchReconnect.isTripBack({})).toBe(false)
			t.expect(MatchReconnect.isTripBack(nil)).toBe(false)
		end)

		-- (2026-11-06, live audit #6) one MemoryStore error used to cancel the whole match (everyone sent back)
		t.it("retries a failed match-record read before giving up", function()
			local w = world()
			local launched = launch(w, "M15", { 1 })
			w.Players.Add(1)
			local failures = 0
			w.Store:SetFailureHook(function(operation: string, mapName: string): string?
				if operation == "GetAsync" and mapName == Launcher.MATCH_RECORDS_MAP and failures < 2 then
					failures += 1
					return "throttled"
				end
				return nil
			end)
			local ok, reason = receiver(w, launched.PrivateServerId :: string):Run()
			t.expect(failures).toBe(2)
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(#w.Fake.Started).toBe(1)
			-- always down: RecordUnavailable after three reads, and the player here is sent back
			local w2 = world()
			local launched2 = launch(w2, "M16", { 1 })
			w2.Players.Add(1)
			local reads = 0
			w2.Store:SetFailureHook(function(operation: string, mapName: string): string?
				if operation == "GetAsync" and mapName == Launcher.MATCH_RECORDS_MAP then
					reads += 1
					return "down"
				end
				return nil
			end)
			local ok2, reason2 = receiver(w2, launched2.PrivateServerId :: string):Run()
			t.expect(ok2).toBe(false)
			t.expect(reason2).toBe("RecordUnavailable")
			t.expect(reads).toBe(3)
			t.expect(lastTeleport(w2).Data.Reason).toBe("RecordUnavailable")
		end)

		-- (2026-11-06, live audit) a trip back that means "your match is not here" names the playlist the player came for,
		-- so the lobby searches it again; a match end (they played) does not
		t.it("names the playlist to search again when it had no match for the player", function()
			local w = world()
			w.Players.Add(1)
			local _, reason = receiver(w, "closed-server", {
				JoinQueueOf = function(): string?
					return "Duels1v1"
				end,
			}):Run()
			t.expect(reason).toBe("NoMatchRecord")
			t.expect(lastTeleport(w).Data).toEqual({ Kind = "Return", Reason = "NoMatchRecord", Requeue = "Duels1v1" })
			-- a stranger whose seat is gone is searched again; one with no playlist (a reconnect) just goes back
			local w2 = world()
			launch(w2, "M17", { 1 })
			w2.Players.Add(1)
			local r = receiver(w2, "mock-server-1", {
				JoinQueueOf = function(player: Player): string?
					return if player.UserId == 2 then "QuickTDM" else nil
				end,
			})
			t.expect((r:Run())).toBe(true)
			r:HandlePlayerAdded(w2.Players.Add(2))
			t.expect(lastTeleport(w2).Data.Reason).toBe("NotInMatch")
			t.expect(lastTeleport(w2).Data.Requeue).toBe("QuickTDM")
			r:HandlePlayerAdded(w2.Players.Add(3))
			t.expect(lastTeleport(w2).UserIds).toEqual({ 3 })
			t.expect(lastTeleport(w2).Data.Requeue).toBeNil()
			-- the match end: everyone played, nobody searches again
			r:HandlePhaseChanged("Resetting", "Results")
			t.expect(lastTeleport(w2).Data.Reason).toBe("MatchEnded")
			t.expect(lastTeleport(w2).Data.Requeue).toBeNil()
		end)

		t.it("reads the playlist from a Match arrival only, and the lobby reads it from a trip back only", function()
			t.expect(MatchPlaceReceiver.joinQueueFromData({ Kind = "Match", QueueId = "Duels1v1" })).toBe("Duels1v1")
			t.expect(MatchPlaceReceiver.joinQueueFromData({ Kind = "Match", QueueId = "Duels1v1", Reconnect = true })).toBeNil()
			t.expect(MatchPlaceReceiver.joinQueueFromData({ Kind = "Return", QueueId = "Duels1v1" })).toBeNil()
			t.expect(MatchPlaceReceiver.joinQueueFromData({ Kind = "Match", QueueId = string.rep("x", 65) })).toBeNil()
			t.expect(MatchPlaceReceiver.joinQueueFromData(nil)).toBeNil()
			t.expect(MatchPlaceReceiver.REQUEUE_REASONS.MatchEnded).toBeNil()
			t.expect(MatchPlaceReceiver.REQUEUE_REASONS.Quit).toBeNil()
			t.expect(MatchReconnect.requeueOf({ TeleportData = { Kind = "Return", Reason = "NoMatchRecord", Requeue = "Duels1v1" } })).toBe("Duels1v1")
			t.expect(MatchReconnect.requeueOf({ TeleportData = { Kind = "Return", Reason = "MatchEnded" } })).toBeNil()
			t.expect(MatchReconnect.requeueOf({ TeleportData = { Kind = "Match", Requeue = "Duels1v1" } })).toBeNil()
			t.expect(MatchReconnect.requeueOf({ TeleportData = { Kind = "Return", Requeue = 5 } })).toBeNil()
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
			-- (matchmaking 2026-10-20, D4) each ticket is addressed to its player's lobby server (the entry's SourceJobId)
			for _, planEntry in plan.Entries do
				for _, userId in planEntry.UserIds do
					serverA.Pool:PostTicket(userId, {
						MatchId = "M9",
						QueueId = "Duels2v2",
						ModeId = matchSettings.ModeId,
						MapId = matchSettings.MapId,
						PlaceId = launched.PlaceId :: number,
						AccessCode = launched.AccessCode :: string,
						TeamId = plan.Assignments[userId],
						CreatedAt = clock.Now(),
						TeamSize = matchSettings.TeamSize,
					}, planEntry.SourceJobId)
				end
			end
			serverA.Pool:Remove("Duels2v2", plan.EntryIds)

			-- Each server reads all of its tickets in one call and teleports its own searching players.
			for index, lobbyServer in { serverA, serverB } do
				local group: { Player } = {}
				local entryIds: { string } = {}
				local tickets = lobbyServer.Pool:TakeTickets(if index == 1 then "A" else "B")
				for _, userId in lobbyServer.Users do
					local searching = lobbyServer.Core:GetEntryOf(userId)
					local ticket = tickets[userId]
					if searching and ticket then
						table.insert(group, players.Find(userId) :: Player)
						table.insert(entryIds, searching.EntryId)
						t.expect(ticket.AccessCode).toBe(launched.AccessCode)
						t.expect(ticket.TeamSize).toBe(2)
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
