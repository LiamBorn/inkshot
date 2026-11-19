--!strict
-- CustomLobbyCore (Chat 21): room codes, join/leave/kick/close, host-only actions, settings,
-- teams, ready, start through MatchPort + Launcher into a FAKE MatchService (checks the exact
-- MatchSettings), match end, disconnect/reconnect, payload validation.

local ServerScriptService = game:GetService("ServerScriptService")
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only

local Matchmaking = ServerScriptService.Server.Services.MatchmakingService
local Catalog = require(Matchmaking.Catalog)
local CodeRegistry = require(Matchmaking.CodeRegistry)
local CustomLobbyCore = require(Matchmaking.CustomLobbyCore)
local Launcher = require(Matchmaking.Launcher)
local LobbyCodes = require(Matchmaking.LobbyCodes)
local MatchPort = require(Matchmaking.MatchPort)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Fakes.SocialFakes)

type Setup = {
	Core: CustomLobbyCore.CustomLobbyCore,
	Players: SocialFakes.PlayerDirectory,
	Clock: SocialFakes.Clock,
	Recorder: SocialFakes.Recorder,
	Match: SocialFakes.FakeMatchService,
	Port: MatchPort.MatchPort,
	Codes: CodeRegistry.CodeRegistry,
	Found: { { UserIds: { number }, Payload: any } },
	Joined: { number },
}

type Validator = (settings: any) -> (boolean, string?)

local function staticCatalog(validate: Validator?): Catalog.Catalog
	return Catalog.static({
		Modes = {
			TurfWar = { TeamCount = 2, MaxPerTeam = 4, MaxPlayers = 8 },
			FreeForAll = { TeamCount = 0, MaxPerTeam = 0, MaxPlayers = 8 },
			Duel = { TeamCount = 2, MaxPerTeam = 2, MaxPlayers = 4 },
		},
		Maps = { TurfWar = { "SpecArena", "Tidewater" }, FreeForAll = { "SpecArena" }, Duel = { "DuelBox" } },
		Weapons = { "InkAK", "SwellRoller" },
		Validate = validate,
	})
end

local function setup(matchService: any?, validate: Validator?): Setup
	local players = SocialFakes.players()
	for userId = 1, 60 do
		players.Add(userId)
	end
	local clock = SocialFakes.clock()
	local recorder = SocialFakes.recorder()
	local match = SocialFakes.matchService()
	local port = MatchPort.fromService(if matchService ~= nil then matchService else match, SocialFakes.silentLog())
	local launcher = Launcher.inServer(port)
	local codes = CodeRegistry.newLocal()
	local found: { { UserIds: { number }, Payload: any } } = {}
	local joined: { number } = {}
	local core = CustomLobbyCore.new({
		Now = clock.Now,
		Rng = Random.new(5),
		Catalog = staticCatalog(validate),
		Codes = codes,
		Publish = recorder.Publish,
		Launch = function(_lobby, settings, lobbyPlayers): (boolean, string?, boolean?)
			local userIds: { number } = {}
			for _, player in lobbyPlayers do
				table.insert(userIds, player.UserId)
			end
			local ok, result, reason = launcher:Launch({
				Kind = "Custom",
				MatchId = "token",
				Settings = settings,
				UserIds = userIds,
				Players = lobbyPlayers,
			})
			if ok and result then
				return true, result.MatchId, result.Teleporting
			end
			return false, reason, nil
		end,
		NotifyMatchFound = function(lobbyPlayers: { Player }, payload)
			local userIds: { number } = {}
			for _, player in lobbyPlayers do
				table.insert(userIds, player.UserId)
			end
			table.insert(found, { UserIds = userIds, Payload = payload })
		end,
		BeforeJoin = function(player: Player)
			table.insert(joined, player.UserId)
		end,
		Report = recorder.Report,
		Log = SocialFakes.silentLog(),
	})
	port:OnMatchEnded(function(matchId: string?)
		core:OnMatchEnded(matchId)
	end)
	return {
		Core = core,
		Players = players,
		Clock = clock,
		Recorder = recorder,
		Match = match,
		Port = port,
		Codes = codes,
		Found = found,
		Joined = joined,
	}
end

local function p(s: Setup, userId: number): Player
	return s.Players.Find(userId) :: Player
end

-- Lobby hosted by 1 with members 2..count joined (not ready).
local function lobby(s: Setup, count: number, patch: any?): string
	local code = s.Core:Create(p(s, 1), patch) :: string
	for userId = 2, count do
		assert(s.Core:Join(p(s, userId), code))
	end
	return code
end

local function readyAll(s: Setup, count: number)
	for userId = 2, count do
		assert(s.Core:SetReady(p(s, userId), true))
	end
end

local function teams(s: Setup, code: string): { [string]: number }
	return s.Core:BuildUpdate(s.Core:GetLobby(code)).Teams :: { [string]: number }
end

return function(t: TestKit.Context)
	t.describe("creation and codes", function()
		t.it("creates a lobby with a valid code and publishes it to the host", function()
			local s = setup()
			local code, reason = s.Core:Create(p(s, 1))
			t.expect(reason).toBeNil()
			t.expect(LobbyCodes.IsValid(code)).toBe(true)
			t.expect(s.Codes:IsTaken(code :: string)).toBe(true)
			local update = s.Recorder.Last(1)
			t.expect(update.LobbyId).toBe(code)
			t.expect(update.HostUserId).toBe(1)
			t.expect(update.Members[1].Ready).toBe(true) -- the host counts as ready
			t.expect(update.Teams).toEqual({ ["1"] = 0 })
			t.expect(update.Settings.ModeId).toBe("TurfWar")
			t.expect(s.Joined).toEqual({ 1 })
		end)

		t.it("gives every open lobby a unique code", function()
			local s = setup()
			local seen: { [string]: boolean } = {}
			for userId = 1, 60 do
				local code = s.Core:Create(p(s, userId)) :: string
				t.expect(seen[code]).toBeNil()
				seen[code] = true
			end
			t.expect(s.Core:CountLobbies()).toBe(60)
		end)

		t.it("validates the initial settings", function()
			local s = setup()
			local code, _, rejected = s.Core:Create(p(s, 1), { ModeId = "Duel", Duration = 5, Ranked = true })
			local current = s.Core:GetLobby(code) :: CustomLobbyCore.Lobby
			t.expect(current.Settings.ModeId).toBe("Duel")
			t.expect(current.Settings.MapId).toBe("DuelBox")
			t.expect(current.Settings.Duration).toBe(60)
			t.expect(current.Settings.Ranked).toBe(false)
			t.expect(rejected).toEqual({ "Ranked" })
		end)

		t.it("keeps each player in at most one lobby", function()
			local s = setup()
			local first = s.Core:Create(p(s, 1)) :: string
			local code, reason = s.Core:Create(p(s, 1))
			t.expect(code).toBeNil()
			t.expect(reason).toBe("AlreadyInLobby")
			local second = s.Core:Create(p(s, 2)) :: string
			local ok, why = s.Core:Join(p(s, 1), second)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("AlreadyInLobby")
			t.expect(s.Core:GetLobbyOf(1)).toBe(s.Core:GetLobby(first))
		end)
	end)

	t.describe("joining and leaving", function()
		t.it("joins by code in any case and tells every member", function()
			local s = setup()
			local code = s.Core:Create(p(s, 1)) :: string
			t.expect((s.Core:Join(p(s, 2), string.lower(code)))).toBe(true)
			t.expect(#s.Recorder.Last(1).Members).toBe(2)
			t.expect(s.Recorder.Last(2).LobbyId).toBe(code)
			t.expect(s.Joined).toEqual({ 1, 2 })
		end)

		t.it("explains why a join fails", function()
			local s = setup()
			local code = lobby(s, 8)
			local cases: { { any } } = {
				{ "ZZZZZ", "RoomNotFound" },
				{ "O0I1A", "InvalidCode" },
				{ code, "RoomFull" },
			}
			for _, case in cases do
				local ok, reason = s.Core:Join(p(s, 20), case[1])
				t.expect(ok).toBe(false)
				t.expect(reason).toBe(case[2])
			end
			local s2 = setup()
			local open = lobby(s2, 1)
			s2.Core:Start(p(s2, 1))
			local ok, reason = s2.Core:Join(p(s2, 2), open)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("MatchInProgress")
		end)

		t.it("rate-limits wrong code guesses", function()
			local s = setup()
			local code = s.Core:Create(p(s, 1)) :: string
			local wrong = if code == "BBBBB" then "CCCCC" else "BBBBB"
			for _ = 1, 5 do
				local _, reason = s.Core:Join(p(s, 2), wrong)
				t.expect(reason).toBe("RoomNotFound")
			end
			local ok, reason = s.Core:Join(p(s, 2), code)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TooManyAttempts")
			s.Clock.Advance(5) -- 0.2 tokens/s
			t.expect((s.Core:Join(p(s, 2), code))).toBe(true)
		end)

		t.it("migrates the host to the oldest member and frees the code when the last member leaves", function()
			local s = setup()
			local code = lobby(s, 3)
			t.expect((s.Core:Leave(p(s, 1)))).toBe(true)
			t.expect((s.Core:GetLobby(code) :: CustomLobbyCore.Lobby).HostUserId).toBe(2)
			t.expect(s.Recorder.Last(1).LobbyId).toBeNil()
			s.Core:Leave(p(s, 2))
			s.Core:Leave(p(s, 3))
			t.expect(s.Core:CountLobbies()).toBe(0)
			t.expect(s.Codes:IsTaken(code)).toBe(false)
		end)

		t.it("kick is host-only, never self, members only", function()
			local s = setup()
			local code = lobby(s, 3)
			local ok, reason = s.Core:Kick(p(s, 2), 3)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotHost")
			ok, reason = s.Core:Kick(p(s, 1), 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TargetIsSelf")
			ok, reason = s.Core:Kick(p(s, 1), 9)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TargetNotMember")
			t.expect((s.Core:Kick(p(s, 1), 3))).toBe(true)
			t.expect(s.Recorder.Last(3).LobbyId).toBeNil()
			t.expect(#(s.Core:GetLobby(code) :: CustomLobbyCore.Lobby).Members).toBe(2)
			-- Chat 24B (L3): the kicked player cannot come back with the code
			local rejoined, why = s.Core:Join(p(s, 3), code)
			t.expect(rejoined).toBe(false)
			t.expect(why).toBe("Kicked")
			t.expect(#(s.Core:GetLobby(code) :: CustomLobbyCore.Lobby).Members).toBe(2)
		end)

		t.it("close is host-only and empties the room", function()
			local s = setup()
			local code = lobby(s, 3)
			local ok, reason = s.Core:Close(p(s, 2))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotHost")
			t.expect((s.Core:Close(p(s, 1)))).toBe(true)
			for userId = 1, 3 do
				t.expect(s.Recorder.Last(userId).LobbyId).toBeNil()
			end
			t.expect(s.Codes:IsTaken(code)).toBe(false)
			t.expect(s.Core:IsInLobby(2)).toBe(false)
		end)
	end)

	t.describe("settings and teams", function()
		t.it("only the host changes settings; a change un-readies the guests", function()
			local s = setup()
			local code = lobby(s, 2)
			s.Core:SetReady(p(s, 2), true)
			local ok, reason = s.Core:UpdateSettings(p(s, 2), { Duration = 300 })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotHost")
			local updated, _, rejected = s.Core:UpdateSettings(p(s, 1), { Duration = 300, BotDifficulty = "Nope" })
			t.expect(updated).toBe(true)
			t.expect(rejected).toEqual({ "BotDifficulty" })
			local current = s.Core:GetLobby(code) :: CustomLobbyCore.Lobby
			t.expect(current.Settings.Duration).toBe(300)
			t.expect(current.Members[2].Ready).toBe(false)
			t.expect(s.Recorder.Last(2).Settings.Duration).toBe(300)
		end)

		t.it("a mode change drops team picks the new mode cannot honour", function()
			local s = setup()
			local code = lobby(s, 3)
			s.Core:AssignTeam(p(s, 2), nil, 2)
			s.Core:AssignTeam(p(s, 3), nil, 2)
			s.Core:UpdateSettings(p(s, 1), { ModeId = "FreeForAll" })
			t.expect(teams(s, code)).toEqual({ ["1"] = 0, ["2"] = 0, ["3"] = 0 })
		end)

		t.it("players pick their own team; only the host moves others; full teams are refused", function()
			local s = setup()
			local code = lobby(s, 6, { ModeId = "Duel" }) -- 2 per team
			t.expect((s.Core:AssignTeam(p(s, 2), nil, 1))).toBe(true)
			t.expect((s.Core:AssignTeam(p(s, 3), 3, 1))).toBe(true)
			local ok, reason = s.Core:AssignTeam(p(s, 4), nil, 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TeamFull")
			ok, reason = s.Core:AssignTeam(p(s, 2), 4, 2)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotHost")
			t.expect((s.Core:AssignTeam(p(s, 1), 4, 2))).toBe(true)
			ok, reason = s.Core:AssignTeam(p(s, 5), nil, 3)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TeamUnavailable") -- Chat 24B (L3): a race with a mode change, not a forgery
			ok, reason = s.Core:AssignTeam(p(s, 1), 42, 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TargetNotMember")
			t.expect(teams(s, code)["4"]).toBe(2)
			t.expect((s.Core:AssignTeam(p(s, 2), nil, 0))).toBe(true) -- back to AUTO
		end)

		t.it("balances AUTO players into the smaller team", function()
			local s = setup()
			local code = lobby(s, 5)
			s.Core:AssignTeam(p(s, 1), nil, 1)
			s.Core:AssignTeam(p(s, 2), nil, 1)
			local assignments = s.Core:ResolveTeams(s.Core:GetLobby(code) :: CustomLobbyCore.Lobby) :: { [number]: number }
			t.expect(assignments).toEqual({ [1] = 1, [2] = 1, [3] = 2, [4] = 2, [5] = 1 })
		end)
	end)

	t.describe("start", function()
		t.it("requires every guest to be ready and the host to start", function()
			local s = setup()
			lobby(s, 3)
			s.Core:SetReady(p(s, 2), true)
			local ok, reason = s.Core:Start(p(s, 1))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotAllReady")
			s.Core:SetReady(p(s, 3), true)
			ok, reason = s.Core:Start(p(s, 2))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotHost")
			t.expect(#s.Match.Started).toBe(0)
		end)

		t.it("starts the match through MatchService:StartMatch with the lobby's MatchSettings", function()
			local s = setup()
			local code = lobby(s, 4)
			s.Core:UpdateSettings(p(s, 1), {
				MapId = "Tidewater",
				Duration = 120,
				ScoreLimit = 7,
				TimeOfDay = "Dusk",
				BotDifficulty = "Fierce",
				FriendlyFire = true,
				SpecialsEnabled = false,
				WeaponRestrictions = { "InkAK" },
			})
			s.Core:AssignTeam(p(s, 1), nil, 1)
			s.Core:AssignTeam(p(s, 4), nil, 1)
			readyAll(s, 4)
			local ok, matchId = s.Core:Start(p(s, 1))
			t.expect(ok).toBe(true)
			t.expect(matchId).toBe("FAKE-MATCH-1")
			t.expect(#s.Match.Started).toBe(1)
			local settings = s.Match.Started[1]
			t.expect(settings.ModeId).toBe("TurfWar")
			t.expect(settings.MapId).toBe("Tidewater")
			t.expect(settings.Duration).toBe(120)
			t.expect(settings.ScoreLimit).toBe(7)
			t.expect(settings.TimeOfDay).toBe("Dusk")
			t.expect(settings.BotFill).toBe(true)
			t.expect(settings.BotDifficulty).toBe("Fierce")
			t.expect(settings.FriendlyFire).toBe(true)
			t.expect(settings.SpecialsEnabled).toBe(false)
			t.expect(settings.WeaponRestrictions).toEqual({ "InkAK" })
			t.expect(settings.Ranked).toBe(false)
			t.expect(settings.TeamAssignments).toEqual({ [1] = 1, [4] = 1, [2] = 2, [3] = 2 })
			local current = s.Core:GetLobby(code) :: CustomLobbyCore.Lobby
			t.expect(current.State).toBe("InMatch")
			t.expect(current.MatchId).toBe("FAKE-MATCH-1")
			t.expect(current.Members[2].Ready).toBe(false)
			t.expect(#s.Found).toBe(1)
			t.expect(s.Found[1].UserIds).toEqual({ 1, 2, 3, 4 })
			t.expect(s.Found[1].Payload).toEqual({
				MatchId = "FAKE-MATCH-1",
				ModeId = "TurfWar",
				MapId = "Tidewater",
				Teleporting = false,
			})
		end)

		t.it("with bots off needs enough humans and one per team", function()
			local s = setup()
			lobby(s, 1, { BotFill = false })
			local ok, reason = s.Core:Start(p(s, 1))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotEnoughPlayers")
			local s2 = setup()
			lobby(s2, 2, { BotFill = false })
			s2.Core:AssignTeam(p(s2, 1), nil, 1)
			s2.Core:AssignTeam(p(s2, 2), nil, 1)
			readyAll(s2, 2)
			ok, reason = s2.Core:Start(p(s2, 1))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NeedPlayersOnEveryTeam")
			s2.Core:AssignTeam(p(s2, 2), nil, 0)
			s2.Core:SetReady(p(s2, 2), true)
			t.expect((s2.Core:Start(p(s2, 1)))).toBe(true)
			t.expect(s2.Match.Started[1].BotFill).toBe(false)
			t.expect(s2.Match.Started[1].TeamAssignments).toEqual({ [1] = 1, [2] = 2 })
		end)

		t.it("refuses a roster the mode cannot hold", function()
			local s = setup()
			lobby(s, 5, { ModeId = "Duel" })
			readyAll(s, 5)
			local ok, reason = s.Core:Start(p(s, 1))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TooManyPlayers")
		end)

		t.it("free-for-all keeps everyone on team 0 and sends no team map", function()
			local s = setup()
			local code = lobby(s, 3, { ModeId = "FreeForAll" })
			readyAll(s, 3)
			t.expect(teams(s, code)).toEqual({ ["1"] = 0, ["2"] = 0, ["3"] = 0 })
			t.expect((s.Core:Start(p(s, 1)))).toBe(true)
			t.expect(s.Match.Started[1].ModeId).toBe("FreeForAll")
			t.expect(s.Match.Started[1].TeamAssignments).toBeNil()
		end)

		t.it("refuses settings the mode registry rejects", function()
			local s = setup(nil, function(): (boolean, string?)
				return false, "unknown mode"
			end)
			local code = lobby(s, 1)
			local ok, reason = s.Core:Start(p(s, 1))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InvalidSettings")
			t.expect(#s.Match.Started).toBe(0)
			t.expect((s.Core:GetLobby(code) :: CustomLobbyCore.Lobby).State).toBe("Open")
		end)

		t.it("does not start while the server runs another match", function()
			local s = setup()
			local code = lobby(s, 1)
			s.Match.Phase = "Playing"
			local ok, reason = s.Core:Start(p(s, 1))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("ServerBusy")
			t.expect((s.Core:GetLobby(code) :: CustomLobbyCore.Lobby).State).toBe("Open")
		end)

		t.it("stays open when StartMatch fails", function()
			local s = setup()
			local code = lobby(s, 1)
			s.Match.FailWith = "map missing"
			local ok, reason = s.Core:Start(p(s, 1))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("StartFailed")
			t.expect((s.Core:GetLobby(code) :: CustomLobbyCore.Lobby).State).toBe("Open")
		end)

		t.it("reports MatchService as unavailable on skeleton builds", function()
			local s = setup({ Name = "MatchService" })
			lobby(s, 1)
			local ok, reason = s.Core:Start(p(s, 1))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("MatchServiceUnavailable")
		end)

		t.it("locks the room while its match runs and reopens it when the match ends", function()
			local s = setup()
			local code = lobby(s, 2)
			readyAll(s, 2)
			local _, matchId = s.Core:Start(p(s, 1))
			for _, result in {
				{ s.Core:SetReady(p(s, 2), true) },
				{ s.Core:AssignTeam(p(s, 2), nil, 1) },
				{ s.Core:UpdateSettings(p(s, 1), { Duration = 90 }) },
				{ s.Core:Start(p(s, 1)) },
			} do
				t.expect(result[1]).toBe(false)
				t.expect(result[2]).toBe("MatchInProgress")
			end
			s.Match:EndMatch(matchId :: string)
			local current = s.Core:GetLobby(code) :: CustomLobbyCore.Lobby
			t.expect(current.State).toBe("Open")
			t.expect(current.MatchId).toBeNil()
			readyAll(s, 2)
			-- Chat 24B (L2): not again at once (phase 1 shares the server's only match with the queue).
			t.expect(select(2, s.Core:Start(p(s, 1)))).toBe("StartCooldown")
			s.Clock.Advance(SecurityConfig.Validation.Lobbies.StartCooldown)
			t.expect((s.Core:Start(p(s, 1)))).toBe(true)
			t.expect(#s.Match.Started).toBe(2)
		end)

		t.it("reopens a room whose match silently ended once the grace passes", function()
			local s = setup()
			local code = lobby(s, 1)
			s.Core:Start(p(s, 1))
			local idle = false
			local isIdle = function(): boolean
				return idle
			end
			s.Clock.Advance(60)
			t.expect(#s.Core:ReopenStale(isIdle, 30)).toBe(0)
			idle = true
			t.expect(#s.Core:ReopenStale(isIdle, 30)).toBe(1)
			t.expect((s.Core:GetLobby(code) :: CustomLobbyCore.Lobby).State).toBe("Open")
		end)
	end)

	t.describe("disconnects", function()
		t.it("a disconnected member rejoins within the grace with their team", function()
			local s = setup()
			local code = lobby(s, 3)
			s.Core:AssignTeam(p(s, 2), nil, 2)
			s.Core:RemovePlayer(p(s, 2))
			t.expect(s.Core:IsInLobby(2)).toBe(false)
			s.Clock.Advance(10)
			t.expect(s.Core:RestorePlayer(p(s, 2))).toBe(true)
			t.expect(teams(s, code)["2"]).toBe(2)
		end)

		t.it("the host's disconnect migrates the host", function()
			local s = setup()
			local code = lobby(s, 3)
			s.Core:RemovePlayer(p(s, 1))
			t.expect((s.Core:GetLobby(code) :: CustomLobbyCore.Lobby).HostUserId).toBe(2)
		end)

		t.it("does not restore after the grace or into a closed room", function()
			local s = setup()
			lobby(s, 2)
			s.Core:RemovePlayer(p(s, 2))
			s.Clock.Advance(1000)
			t.expect(s.Core:RestorePlayer(p(s, 2))).toBe(false)
			local s2 = setup()
			lobby(s2, 2)
			s2.Core:RemovePlayer(p(s2, 2))
			s2.Core:Close(p(s2, 1))
			t.expect(s2.Core:RestorePlayer(p(s2, 2))).toBe(false)
			s2.Core:Sweep()
		end)

		t.it("lets a member back into the room while its match runs", function()
			local s = setup()
			local code = lobby(s, 2)
			readyAll(s, 2)
			s.Core:Start(p(s, 1))
			s.Core:RemovePlayer(p(s, 2))
			t.expect(s.Core:RestorePlayer(p(s, 2))).toBe(true)
			t.expect((s.Core:GetLobby(code) :: CustomLobbyCore.Lobby).State).toBe("InMatch")
		end)
	end)

	t.describe("client payloads", function()
		t.it("drops malformed payloads and reports them", function()
			local s = setup()
			local bad: { any } = {
				"Start",
				{ Action = "Launch" },
				{ Action = "Kick", TargetUserId = 0 / 0 },
				{ Action = "AssignTeam", TeamId = 1.5 },
				{ Action = "AssignTeam", TeamId = 99 },
				{ Action = "Join", Code = 12345 },
				{ Action = "Join", Code = string.rep("B", 40) },
				{ Action = "Create", A = 1, B = 2, C = 3, D = 4, E = 5, F = 6, G = 7, H = 8 },
			}
			for _, payload in bad do
				t.expect((s.Core:HandleAction(p(s, 1), payload))).toBe(false)
			end
			t.expect(s.Core:CountLobbies()).toBe(0)
			t.expect(s.Recorder.ReportCount("Lobby.Payload")).toBe(#bad)
		end)

		t.it("runs a full room flow from payloads", function()
			local s = setup()
			t.expect((s.Core:HandleAction(p(s, 1), { Action = "Create", Settings = { ModeId = "TurfWar", MapId = "SpecArena" } }))).toBe(
				true
			)
			local code = (s.Core:GetLobbyOf(1) :: CustomLobbyCore.Lobby).Id
			t.expect((s.Core:HandleAction(p(s, 2), { Action = "Join", Code = code }))).toBe(true)
			t.expect((s.Core:HandleAction(p(s, 2), { Action = "AssignTeam", TeamId = 2 }))).toBe(true)
			t.expect((s.Core:HandleAction(p(s, 1), { Action = "UpdateSettings", Settings = { ModeId = "TurfWar", MapId = "SpecArena", Duration = 150 } }))).toBe(
				true
			)
			s.Core:SetReady(p(s, 2), true)
			t.expect((s.Core:HandleAction(p(s, 1), { Action = "Start" }))).toBe(true)
			t.expect(s.Match.Started[1].Duration).toBe(150)
			t.expect(s.Recorder.ReportCount()).toBe(0)
		end)

		t.it("reports rejected settings fields and non-host actions", function()
			local s = setup()
			lobby(s, 2)
			s.Core:HandleAction(p(s, 1), { Action = "UpdateSettings", Settings = { ModeId = "TurfWar", MapId = "SpecArena", Ranked = true } })
			t.expect(s.Recorder.ReportCount("Lobby.Settings")).toBe(1)
			s.Core:HandleAction(p(s, 2), { Action = "Start" })
			s.Core:HandleAction(p(s, 2), { Action = "Kick", TargetUserId = 1 })
			t.expect(s.Recorder.ReportCount("Lobby.NotHost")).toBe(2)
			local ok, reason = s.Core:HandleAction(p(s, 1), { Action = "UpdateSettings" })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InvalidPayload")
		end)

		t.it("reports code guessing", function()
			local s = setup()
			for _ = 1, 6 do
				s.Core:HandleAction(p(s, 1), { Action = "Join", Code = "BBBBB" })
			end
			t.expect(s.Recorder.ReportCount("Lobby.CodeGuess")).toBe(1)
		end)
	end)

	t.describe("phase 2 rename", function()
		t.it("moves a lobby to a new code and tells its members", function()
			local s = setup()
			local code = lobby(s, 2)
			s.Core:AssignTeam(p(s, 2), nil, 2)
			local renamed = s.Core:Rename(code) :: string
			t.expect(renamed).never.toBe(code)
			t.expect(LobbyCodes.IsValid(renamed)).toBe(true)
			t.expect(s.Core:GetLobby(code)).toBeNil()
			t.expect(s.Core:GetLobby(renamed)).never.toBeNil()
			t.expect(s.Recorder.Last(2).LobbyId).toBe(renamed)
			t.expect(s.Codes:IsTaken(code)).toBe(false)
			t.expect(s.Codes:IsTaken(renamed)).toBe(true)
			t.expect(teams(s, renamed)["2"]).toBe(2)
		end)
	end)
end
