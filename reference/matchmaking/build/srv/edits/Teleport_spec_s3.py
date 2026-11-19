SRC = "../before/specs/Social.Teleport.spec.lua"
OUT = "../after/specs/Social.Teleport.spec.lua"

OLD_RECEIVER = '''	t.describe("match place receiver", function()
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
'''

NEW_RECEIVER = '''	-- (matchmaking 2026-10-20, BACKEND B5: F2 / F3) the receiver of a match server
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
	end)
'''

EDITS = [
    (
        """-- Phase 2 reserved servers (Chat 21) with the Studio mocks: TeleportAdapter mock, the
-- reserved-server Launcher (authoritative match record + teleports), MatchPlaceReceiver on the match
-- server, and an end-to-end queue flow across two simulated lobby servers.""",
        """-- Phase 2 reserved servers (Chat 21) with the Studio mocks: TeleportAdapter mock, the
-- reserved-server Launcher (authoritative match record + teleports), MatchPlaceReceiver on the match
-- server, and an end-to-end queue flow across two simulated lobby servers.
-- (matchmaking 2026-10-20) The receiver cases follow BACKEND B5: the trip back at Resetting, the record deleted after
-- the read, presence = save loaded, the roster attributes, strangers / quitters / failures / aborts sent back.""",
    ),
    (OLD_RECEIVER, NEW_RECEIVER),
]
