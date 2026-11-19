--!strict
--[[
	Social integration (Chat 21) — runs INSIDE the game VM during a playtest, through the Studio-only
	DevBridge (Server datamodel):
		game:GetService("ServerScriptService").Server.DevBridge:Invoke("RunTests", { Filter = "Social/Integration" })

	Drives the LIVE PartyService / QueueService / MatchmakingService for the playtest's real Player
	through the real network pipeline — Net.Server._Dispatch runs exactly what a RemoteEvent from the
	client runs: rate limit -> Schema validator -> handler — and checks the outcomes on the services
	and on the live SecurityService.
	* "fake" tests install a fake MatchService (MatchmakingService:SetMatchServiceOverride) to assert
	  the exact MatchSettings handed to StartMatch.
	* "real" tests run short matches on the REAL MatchService (Chat 09) in the Dummy mode — the only
	  registered mode today — end them early with EndMatch and wait for Results / the lobby phase.
	  They run with ProgressionService in test mode (Chat 09B): the matchmaker builds the settings,
	  so NoRewards cannot be set, and test matches must never grant XP to the Studio profile.
	Skipped outside a playtest or when this VM cannot see the booted services.
	(matchmaking 2026-10-20) The queue and custom-lobby cases launch IN this server, which is phase 1
	(QueueConfig.Deployment.Mode "SinglePlace", the rollback): they run only then. In phase 2 ("LobbyAndMatch") the
	"[phase 2]" case runs instead: a DevDummy search becomes a reserved (mock) match server with its record, the player
	sees Found then, TeleportDelay later, Joining, and the Studio trip starts the recorded match on MatchService (the
	fake here) as this server plays the match server; the DevBridge's Return ends the trip.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Net = require(ReplicatedStorage.Shared.Networking.Net)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Fakes.SocialFakes)

local Services = ServerScriptService.Server.Services
local MapService = (require :: any)(Services.MapService)
local MatchService = (require :: any)(Services.MatchService)
local MatchmakingService = (require :: any)(Services.MatchmakingService)
local ModeService = (require :: any)(Services.ModeService)
local PartyService = (require :: any)(Services.PartyService)
local ProgressionService = (require :: any)(Services.ProgressionService)
local QueueService = (require :: any)(Services.QueueService)
local SecurityService = (require :: any)(Services.SecurityService)

-- Short phases for the real-match tests (restored afterwards; only settable while idle).
local QUICK_PHASES = { Loading = 0.1, Intro = 0.2, Ended = 0.2, Results = 0.3, Resetting = 0.2 }

local function send(player: Player, name: string, payload: any)
	Net.Server._Dispatch(player, name, payload)
end

local function waitFor(predicate: () -> boolean, timeout: number): boolean
	local deadline = os.clock() + timeout
	while not predicate() do
		if os.clock() > deadline then
			return false
		end
		task.wait(0.05)
	end
	return true
end

local function matchIdle(): boolean
	local phase = MatchService:GetPhase()
	return phase == "Waiting" or phase == "Lobby"
end

return function(t: TestKit.Context)
	local live = RunService:IsRunning() and RunService:IsServer() and MatchmakingService:IsRunning()
	local it: (name: string, body: () -> ()) -> () = if live then t.it else t.skip
	-- (matchmaking 2026-10-20) in-server launches (phase 1) vs reserved match servers (phase 2)
	local phase1 = QueueConfig.Deployment.Mode == "SinglePlace"
	local it1: (name: string, body: () -> ()) -> () = if live and phase1 then t.it else t.skip
	local it2: (name: string, body: () -> ()) -> () = if live and not phase1 then t.it else t.skip
	local player: Player = Players:GetPlayers()[1] :: Player
	local fake: SocialFakes.FakeMatchService = SocialFakes.matchService()

	local function violations(category: string): number
		return SecurityService:GetViolationCount(player, category)
	end

	-- Real-match tests: the real MatchService with short phases.
	local function useRealMatchService()
		MatchmakingService:SetMatchServiceOverride(nil)
		assert(waitFor(matchIdle, 30), "MatchService is busy")
		MatchService:SetPhaseDurations(QUICK_PHASES)
		ProgressionService:SetTestMode(true) -- rewards of these matches are dry runs (Chat 09B)
	end

	t.beforeEach(function()
		if not live then
			return
		end
		assert((player :: Player?) ~= nil, "the playtest needs one player")
		Net.Server._RemovePlayer(player) -- fresh rate-limit buckets for this player
		fake = SocialFakes.matchService()
		MatchmakingService:SetMatchServiceOverride(fake)
	end)

	t.afterEach(function()
		if not live then
			return
		end
		pcall(function()
			MatchmakingService:LeaveCustomLobby(player)
		end)
		pcall(function()
			QueueService:Leave(player)
		end)
		pcall(function()
			PartyService:LeaveParty(player)
		end)
		MatchmakingService:SetMatchServiceOverride(nil)
		if not matchIdle() then
			pcall(MatchService.EndMatch, MatchService, "SocialSpec cleanup")
			waitFor(matchIdle, 30)
		end
		pcall(MatchService.SetPhaseDurations, MatchService, nil)
		pcall(ProgressionService.SetTestMode, ProgressionService, false)
	end)

	t.describe("social flow (live services, real Net pipeline)", function()
		it("booted the social services behind the initialised Net layer", function()
			t.expect(Net.Server.IsInitialized()).toBe(true)
			t.expect(PartyService:IsRunning()).toBe(true)
			t.expect(QueueService:IsRunning()).toBe(true)
			t.expect(MatchmakingService:IsRunning()).toBe(true)
			t.expect(MatchmakingService:IsUsingMatchServiceOverride()).toBe(true)
		end)

		it("handles party requests and reports schema and rule violations", function()
			local schemaBefore = violations("Net.Schema")
			local selfBefore = violations("Party.SelfTarget")
			send(player, "RequestPartyAction", { Action = "Create" })
			local view = PartyService:GetParty(player)
			t.expect(view).never.toBeNil()
			t.expect(view.Leader).toBe(player)
			send(player, "RequestPartyAction", { Action = "Explode" })
			t.expect(violations("Net.Schema")).toBe(schemaBefore + 1)
			send(player, "RequestPartyAction", { Action = "Kick", TargetUserId = player.UserId })
			t.expect(violations("Party.SelfTarget")).toBe(selfBefore + 1)
			send(player, "RequestSetReady", { Ready = true })
			t.expect(PartyService:AreAllReady(view.Id)).toBe(true)
			send(player, "RequestPartyAction", { Action = "Leave" })
			t.expect(PartyService:GetParty(player)).toBeNil()
		end)

		it1("[fake] queues, forms a bot-filled match and hands MatchService the playlist's settings", function()
			local schemaBefore = violations("Net.Schema")
			local rejectedBefore = violations("Queue.Rejected")
			-- A playlist whose mode is not registered on this build is refused, not crashed on. The
			-- playlist is picked dynamically because modes land over time (Turf War is registered now).
			local unregisteredQueue: string? = nil
			local queueIds: { string } = {}
			for queueId in QueueConfig.Playlists do
				table.insert(queueIds, queueId)
			end
			table.sort(queueIds)
			for _, queueId in queueIds do
				local modeId = QueueConfig.Playlists[queueId].ModeId
				if modeId ~= nil and ModeService:Get(modeId) == nil then
					unregisteredQueue = queueId
					break
				end
			end
			if unregisteredQueue ~= nil then
				send(player, "RequestJoinQueue", { QueueId = unregisteredQueue })
				t.expect(QueueService:IsSearching(player.UserId)).toBe(false)
				t.expect(violations("Queue.Rejected")).toBe(rejectedBefore + 1)
			end
			send(player, "RequestJoinQueue", { QueueId = 5 })
			t.expect(violations("Net.Schema")).toBe(schemaBefore + 1)

			send(player, "RequestJoinQueue", { QueueId = "DevDummy" })
			t.expect(QueueService:GetStatus(player.UserId).State).toBe("Searching")
			t.expect(MatchmakingService:RunFormationPass()).toBe(1)
			t.expect(#fake.Started).toBe(1)
			local settings = fake.Started[1]
			t.expect(settings.ModeId).toBe("Dummy")
			t.expect(MapService:SupportsMode(settings.MapId, "Dummy")).toBe(true)
			t.expect(settings.Duration).toBe(60)
			t.expect(settings.BotFill).toBe(true)
			t.expect(settings.Ranked).toBe(false)
			t.expect(settings.TeamAssignments).toEqual({ [player.UserId] = 1 })
			t.expect(QueueService:GetStatus(player.UserId).State).toBe("Found")
			t.expect(MatchmakingService:IsInMatch(player.UserId)).toBe(true)
			fake:EndMatch("FAKE-MATCH-1")
			t.expect(MatchmakingService:IsInMatch(player.UserId)).toBe(false)
		end)

		it1("[fake] runs a custom lobby from Create to StartMatch and back to the room", function()
			local settingsBefore = violations("Lobby.Settings")
			local queueBefore = violations("Queue.Rejected")
			send(player, "RequestCustomLobbyAction", {
				Action = "Create",
				Settings = { ModeId = "Dummy", MapId = "SpecArena", Duration = 999, BotDifficulty = "Fierce", TimeOfDay = "Dusk" },
			})
			local lobby = MatchmakingService:GetCustomLobbyOf(player)
			t.expect(lobby).never.toBeNil()
			t.expect(#lobby.Id).toBe(5)
			t.expect(lobby.HostUserId).toBe(player.UserId)
			t.expect(lobby.Settings.ModeId).toBe("Dummy")
			t.expect(lobby.Settings.Duration).toBe(600) -- clamped

			send(player, "RequestCustomLobbyAction", {
				Action = "UpdateSettings",
				Settings = {
					ModeId = "Dummy",
					MapId = "SpecArena",
					Duration = 120,
					BotDifficulty = "Fierce",
					TimeOfDay = "Dusk",
					Ranked = true,
				},
			})
			t.expect(lobby.Settings.Duration).toBe(120)
			t.expect(lobby.Settings.Ranked).toBe(false)
			t.expect(violations("Lobby.Settings")).toBe(settingsBefore + 1)

			send(player, "RequestCustomLobbyAction", { Action = "AssignTeam", TeamId = 2 })
			send(player, "RequestSetReady", { Ready = true }) -- routed to the lobby, not a party
			send(player, "RequestCustomLobbyAction", { Action = "Start" })
			t.expect(#fake.Started).toBe(1)
			local settings = fake.Started[1]
			t.expect(settings.ModeId).toBe("Dummy")
			t.expect(settings.MapId).toBe("SpecArena")
			t.expect(settings.Duration).toBe(120)
			t.expect(settings.BotFill).toBe(true)
			t.expect(settings.BotDifficulty).toBe("Fierce")
			t.expect(settings.TimeOfDay).toBe("Dusk")
			t.expect(settings.Ranked).toBe(false)
			t.expect(settings.TeamAssignments).toEqual({ [player.UserId] = 2 })
			t.expect(lobby.State).toBe("InMatch")
			t.expect(MatchmakingService:IsInMatch(player.UserId)).toBe(true)

			send(player, "RequestJoinQueue", { QueueId = "DevDummy" })
			t.expect(QueueService:IsSearching(player.UserId)).toBe(false)
			t.expect(violations("Queue.Rejected")).toBe(queueBefore + 1) -- InCustomLobby

			fake:EndMatch("FAKE-MATCH-1")
			t.expect(lobby.State).toBe("Open")
			t.expect(MatchmakingService:IsInMatch(player.UserId)).toBe(false)

			send(player, "RequestCustomLobbyAction", { Action = "Leave" })
			t.expect(MatchmakingService:GetCustomLobbyOf(player)).toBeNil()
			t.expect(MatchmakingService:GetCustomLobby(lobby.Id)).toBeNil()
		end)

		it1("[real] plays a custom lobby match on the real MatchService and reopens the room at Results", function()
			useRealMatchService()
			send(player, "RequestCustomLobbyAction", {
				Action = "Create",
				Settings = { ModeId = "Dummy", MapId = "SpecArena", Duration = 60 },
			})
			local lobby = MatchmakingService:GetCustomLobbyOf(player)
			t.expect(lobby).never.toBeNil()
			send(player, "RequestCustomLobbyAction", { Action = "AssignTeam", TeamId = 1 })
			send(player, "RequestCustomLobbyAction", { Action = "Start" })
			t.expect(lobby.State).toBe("InMatch")
			local matchId = lobby.MatchId
			t.expect(matchId).never.toBeNil()
			t.expect(MatchService:GetMatchId()).toBe(matchId)
			local resolved = MatchService:GetMatchSettings()
			t.expect(resolved.ModeId).toBe("Dummy")
			t.expect(resolved.MapId).toBe("SpecArena")
			t.expect(resolved.TeamAssignments).toEqual({ [player.UserId] = 1 })

			t.expect(waitFor(function(): boolean
				return MatchService:GetPhase() == "Playing"
			end, 20)).toBe(true)
			t.expect(MatchService:EndMatch("SocialSpec")).toBe(true)
			t.expect(waitFor(function(): boolean
				return lobby.State == "Open"
			end, 20)).toBe(true)
			t.expect(MatchService:GetLastResults().MatchId).toBe(matchId)
			t.expect(MatchmakingService:IsInMatch(player.UserId)).toBe(false)
			t.expect(waitFor(matchIdle, 20)).toBe(true)
			send(player, "RequestCustomLobbyAction", { Action = "Leave" })
			t.expect(MatchmakingService:GetCustomLobbyOf(player)).toBeNil()
		end)

		it1("[real] forms a DevDummy match from the queue on the real MatchService", function()
			useRealMatchService()
			send(player, "RequestJoinQueue", { QueueId = "DevDummy" })
			t.expect(QueueService:IsSearching(player.UserId)).toBe(true)
			t.expect(MatchmakingService:RunFormationPass()).toBe(1)
			local matchId = MatchService:GetMatchId()
			t.expect(matchId).never.toBeNil()
			local resolved = MatchService:GetMatchSettings()
			t.expect(resolved.ModeId).toBe("Dummy")
			t.expect(resolved.BotFill).toBe(true)
			t.expect(resolved.TeamAssignments).toEqual({ [player.UserId] = 1 })
			t.expect(QueueService:GetStatus(player.UserId).State).toBe("Found")
			t.expect(MatchmakingService:IsInMatch(player.UserId)).toBe(true)

			t.expect(waitFor(function(): boolean
				return MatchService:GetPhase() == "Playing"
			end, 20)).toBe(true)
			t.expect(MatchService:EndMatch("SocialSpec")).toBe(true)
			t.expect(waitFor(function(): boolean
				return not MatchmakingService:IsInMatch(player.UserId)
			end, 20)).toBe(true)
			t.expect(MatchService:GetLastResults().MatchId).toBe(matchId)
			t.expect(waitFor(matchIdle, 20)).toBe(true)
		end)

		it2("[phase 2] queues DevDummy into a reserved match server and plays the Studio trip", function()
			local bridge = Services.MatchmakingService:FindFirstChild("DevBridge") :: BindableFunction
			t.expect(bridge).never.toBeNil()
			send(player, "RequestJoinQueue", { QueueId = "DevDummy" })
			t.expect(QueueService:GetStatus(player.UserId).State).toBe("Searching")
			t.expect(MatchmakingService:RunFormationPass()).toBe(1)
			-- the ticket poll (every TicketPollInterval s) finds it: MATCH FOUND!, then Joining TeleportDelay s later
			t.expect(waitFor(function(): boolean
				return QueueService:GetStatus(player.UserId).State == "Found"
			end, QueueConfig.Matchmaking.TicketPollInterval + 2)).toBe(true)
			t.expect(waitFor(function(): boolean
				return QueueService:GetStatus(player.UserId).State == "Joining"
			end, QueueConfig.Matchmaking.TeleportDelay + 2)).toBe(true)
			-- the Studio trip: this server plays the match server and starts the recorded match (the fake MatchService)
			t.expect(waitFor(function(): boolean
				return #fake.Started == 1
			end, 15)).toBe(true)
			local settings = fake.Started[1]
			t.expect(settings.ModeId).toBe("Dummy")
			t.expect(settings.TeamSize).toBe(1)
			t.expect(settings.TeamAssignments).toEqual({ [player.UserId] = 1 })
			t.expect(ReplicatedStorage:GetAttribute("ServerRole")).toBe("Match")
			local state = bridge:Invoke("State")
			t.expect(state.Trip.Active).toBe(true)
			t.expect(state.Receiver.Phase).toBe("Started")
			t.expect(state.Mock.LastTeleport.Data.Kind).toBe("Match")
			t.expect(state.Mock.LastTeleport.Data.QueueId).toBe("DevDummy")
			t.expect(bridge:Invoke("Return", { Reason = "SocialSpec" }).Trip).toBe(true)
			-- the trip's teardown is deferred (never inside a MatchService call)
			t.expect(waitFor(function(): boolean
				return ReplicatedStorage:GetAttribute("ServerRole") == "Lobby"
			end, 3)).toBe(true)
			t.expect(bridge:Invoke("State").Trip.Active).toBe(false)
		end)
	end)
end
