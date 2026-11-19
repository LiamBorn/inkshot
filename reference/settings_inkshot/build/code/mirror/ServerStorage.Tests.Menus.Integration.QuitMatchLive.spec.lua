--!strict
--[[
	(Chat 27B) Integration (playtest, Server datamodel, through the DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Menus/Integration/QuitMatchLive" })

	QUIT MATCH on the LIVE services with the Studio player in a bots-only, NoRewards Turf War on
	TestArena (BotService fills it): the RequestLeaveMatch handler (MatchService:HandleLeaveRequest,
	the code behind the remote once Net validated the payload) refuses a stale MatchId, then takes the
	player out (off the roster, benched without a character, ParticipantLeft "Quit"), keeps it out,
	and after the match resets the player respawns in the lobby with an unchanged profile (NoRewards,
	and a quitter has no results entry). The real client receives the Notify LeftMatch answer and its
	menu flow goes to Home (checked by the playtest through PlayerGui.InkMenu.DevBridge).

	MANUAL (only when ServerStorage has the attribute Chat27BManualQuit = true, set from the Server
	datamodel right before the run): starts the same match and waits up to 90 s for the player to
	press QUIT MATCH on the pause screen (a real client request), then checks the same outcome.
	Skipped in Edit mode or without a player. Restores phase durations and ends the match it started.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local SHORT_PHASES = { Loading = 0.3, Intro = 0.5, Ended = 1, Results = 0.6, Resetting = 0.3 }
local DURATION = 90
local MANUAL_FLAG = "Chat27BManualQuit"

local function waitFor(predicate: () -> boolean, timeout: number): boolean
	local deadline = os.clock() + timeout
	while not predicate() do
		if os.clock() > deadline then
			return false
		end
		task.wait(0.1)
	end
	return true
end

return function(t: TestKit.Context)
	if
		not RunService:IsRunning()
		or not RunService:IsServer()
		or ServerScriptService.Server:GetAttribute(Keys.BootAttributes.BootState) ~= "Ready"
		or #Players:GetPlayers() == 0
	then
		t.skip("QUIT MATCH integration (needs a playtest with the Studio player: Server datamodel)", function() end)
		return
	end

	local Services = ServerScriptService.Server.Services
	local CharacterService = require(Services.CharacterService) :: any
	local DataService = require(Services.DataService) :: any
	local MatchService = require(Services.MatchService) :: any

	local connections: { any } = {}

	local function idle(): boolean
		local phase = MatchService:GetPhase()
		return phase == "Waiting" or phase == "Lobby"
	end

	-- What a NoRewards match must never change in the Studio profile.
	local function progress(player: Player): { [string]: any }?
		local view = DataService:GetView(player)
		if view == nil then
			return nil
		end
		return {
			Level = view.Level,
			Xp = view.Xp,
			Currency = view.Currency,
			Matches = view.Stats.Matches,
			Recent = if view.RecentMatches ~= nil then #view.RecentMatches else -1,
		}
	end

	-- A bots-only NoRewards Turf War with the Studio player, running (Playing). Returns its id.
	local function startMatch(): string
		MatchService:SetPhaseDurations(SHORT_PHASES)
		local matchId = MatchService:StartMatch({
			ModeId = "TurfWar",
			MapId = "TestArena",
			Duration = DURATION,
			BotFill = true,
			NoRewards = true,
		})
		assert(waitFor(function()
			return MatchService:GetPhase() == "Playing"
		end, 15), "the match never reached Playing")
		return matchId
	end

	-- After the quit: out of the match, no character, then back in the lobby after the reset.
	local function checkQuitAndReturn(player: Player, combatantId: number, leaves: { any }, before: { [string]: any }?)
		t.expect(MatchService:IsInMatch(combatantId)).toBe(false)
		t.expect(MatchService:IsBenched(combatantId)).toBe(true)
		t.expect(#leaves).toBe(1)
		t.expect(leaves[1].Reason).toBe("Quit")
		t.expect(leaves[1].NoRewards).toBe(true)
		t.expect(leaves[1].UserId).toBe(player.UserId)
		t.expect(CharacterService:GetCharacter(combatantId)).toBeNil()
		task.wait(2) -- nothing brings it back while the match runs
		t.expect(CharacterService:GetCharacter(combatantId)).toBeNil()
		t.expect(MatchService:IsBenched(combatantId)).toBe(true)

		t.expect(MatchService:EndMatch("QuitMatchLive")).toBe(true)
		t.expect(waitFor(idle, 20)).toBe(true)
		t.expect(MatchService:IsBenched(combatantId)).toBe(false)
		t.expect(waitFor(function()
			return CharacterService:GetCharacter(combatantId) ~= nil
		end, 15)).toBe(true)
		t.expect(progress(player)).toEqual(before)
	end

	t.afterEach(function()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if not idle() then
			pcall(function()
				MatchService:EndMatch("QuitMatchLive cleanup")
			end)
			waitFor(idle, 20)
		end
		pcall(function()
			MatchService:SetPhaseDurations(nil)
		end)
	end)

	local function prepare(): (Player, number, { any }, { [string]: any }?)
		local player = Players:GetPlayers()[1]
		assert(waitFor(function()
			return DataService:IsLoaded(player)
		end, 20), "the Studio player's profile never loaded")
		assert(idle(), "a match is already running")
		local leaves: { any } = {}
		table.insert(
			connections,
			MatchService.ParticipantLeft:Connect(function(info: any)
				table.insert(leaves, info)
			end)
		)
		local combatant = CharacterService:GetCombatantByPlayer(player)
		assert(combatant ~= nil, "the Studio player has no combatant")
		return player, combatant.Id, leaves, progress(player)
	end

	t.it("quits a bots-only NoRewards match through the request handler and comes back after the reset", function()
		local player, combatantId, leaves, before = prepare()
		local matchId = startMatch()
		t.expect(MatchService:IsInMatch(combatantId)).toBe(true)
		t.expect(waitFor(function()
			return CharacterService:GetCharacter(combatantId) ~= nil
		end, 10)).toBe(true)
		-- A stale request (another match id) changes nothing.
		MatchService:HandleLeaveRequest(player, { MatchId = "not-" .. matchId })
		t.expect(MatchService:IsInMatch(combatantId)).toBe(true)
		t.expect(#leaves).toBe(0)
		-- Chat 28: a bot takes the quitter's slot (bot-filled match), like after a disconnect
		local teamId = CharacterService:GetCombatant(combatantId).TeamId
		local function inMatchOnTeam(): (number, number)
			local count, bots = 0, 0
			for _, combatant in CharacterService:GetCombatants() do
				if combatant.TeamId == teamId and MatchService:IsInMatch(combatant.Id) then
					count += 1
					if combatant.Kind == "Bot" then
						bots += 1
					end
				end
			end
			return count, bots
		end
		local teamBefore, botsBefore = inMatchOnTeam()
		-- The real request.
		MatchService:HandleLeaveRequest(player, { MatchId = matchId })
		t.expect((inMatchOnTeam())).toBe(teamBefore - 1)
		t.expect(waitFor(function()
			local count, bots = inMatchOnTeam()
			return count == teamBefore and bots == botsBefore + 1
		end, 6)).toBe(true)
		checkQuitAndReturn(player, combatantId, leaves, before)
	end)

	-- Chat 28: a quitter who was splatted (respawn pending) is held out: never respawned mid-match
	t.it("never respawns a splatted quitter whose respawn was pending (RespawnService hold)", function()
		local DamageService = require(Services.DamageService) :: any
		local RespawnService = require(Services.RespawnService) :: any
		local player, combatantId, leaves, before = prepare()
		local matchId = startMatch()
		t.expect(waitFor(function()
			return CharacterService:GetCharacter(combatantId) ~= nil and DamageService:IsAlive(combatantId)
		end, 10)).toBe(true)
		local respawns = 0
		table.insert(
			connections,
			RespawnService.Respawned:Connect(function(combatant: any)
				if combatant.Id == combatantId then
					respawns += 1
				end
			end)
		)
		DamageService:Kill(combatantId, "System")
		t.expect(waitFor(function()
			return RespawnService:GetRespawnTime(combatantId) ~= nil
		end, 3)).toBe(true)
		MatchService:HandleLeaveRequest(player, { MatchId = matchId })
		t.expect(MatchService:IsBenched(combatantId)).toBe(true)
		t.expect(RespawnService:IsHeld(combatantId)).toBe(true)
		t.expect(RespawnService:GetRespawnTime(combatantId)).toBeNil()
		-- past the moment the old respawn was due ((2026-10-11) a player's comes RespawnNow.AutoGrace s after the delay)
		local grace = (require(ReplicatedStorage.Shared.Config.PlayerConfig) :: any).Respawn.RespawnNow.AutoGrace :: number
		task.wait(RespawnService:GetDelay() + grace + 1)
		t.expect(respawns).toBe(0)
		t.expect(CharacterService:GetCharacter(combatantId)).toBeNil()
		checkQuitAndReturn(player, combatantId, leaves, before)
		t.expect(RespawnService:IsHeld(combatantId)).toBe(false)
	end)

	if ServerStorage:GetAttribute(MANUAL_FLAG) == true then
		t.it("MANUAL: the Studio player presses QUIT MATCH on the pause screen", function()
			local player, combatantId, leaves, before = prepare()
			startMatch()
			t.expect(waitFor(function()
				return MatchService:IsBenched(combatantId)
			end, 90)).toBe(true)
			checkQuitAndReturn(player, combatantId, leaves, before)
		end)
	end
end
