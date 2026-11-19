--!strict
--[[
	Rotation/Integration/RotationLive (Chat 31) — the wave H rotation on the LIVE services (playtest, Server
	datamodel, through the DevBridge, which pauses the rotation for the run; this spec switches it back on
	with test overrides: NoRewards (Source "Test"), short phases, a fixed seed):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Rotation/Integration" })
	  1. a round starts at once with 2 x MinTeamSize bots (5 v 5) and the Studio player held in the lobby;
	  2. RequestDeploy (the real Net pipeline): the player joins the team with fewer players (ties: fewer
	     humans, then the lower score) and one of that team's bots leaves;
	  3. the round ends -> results (the player's row) -> the vote (a forged ballot through RequestMapVote)
	     -> the voted map with the other mode starts the next round; the player is back in the lobby;
	     (map voting 2026-10-22) the cards are modes on maps (VoteModes): { MapId } names the first card on a map,
	     { OptionId } a card, the reserved "Lobby" is refused unreported, the card's map AND mode play next; the rounds
	     here use the maps' team modes only (FreeForAll joined the rotation; these checks count two teams);
	  (Chat 44) while the rotation runs, queue / custom-lobby requests start nothing (refused "RotationRunning",
	     Security reports at Info); (matchmaking 2026-10-20) in phase 2 a lobby player may queue, so a DEPLOYED
	     player's search is refused "InRound" (phase 1: still "RotationRunning"); (2026-10-11, the match HUD's Lobby button) a deployed player's QUIT MATCH takes
	     it to the lobby (a deploy brings it back), but is refused "InCombat" right after a hit (it stays in the round);
	  4. a lobby player is never in the world during a round (a stray spawn is undone at once);
	  5. a short-duration override (RoundDuration 3 s): the round ends by time -> results -> vote -> next round;
	  6. off again: rotation bots gone, MatchService idle with its default policy, the player respawned,
	     the Studio profile unchanged.
	Leave the Studio player's input alone while it runs (about 45 s). Owner: Chat 31.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local QaKit = require(script.Parent.Parent.Parent.QA.Support.QaKit)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local RotationRules = require(ServerScriptService.Server.Services.RotationService.RotationRules)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

-- Bots per team while no human plays (5 v 5 since 2026-10-04; the overrides below keep it).
local PER_TEAM = RotationConfig.MinTeamSize

-- (map voting 2026-10-22) FreeForAll joined the rotation (RotationConfig, D3) and these checks count two teams: the
-- rounds here use the rotation's maps with their team modes only (TestOverrides.Maps; MinTeamSize per map as live).
local function teamMaps(): { any }
	local maps: { any } = {}
	for _, entry in RotationConfig.Maps do
		local modes: { string } = {}
		for _, modeId in entry.Modes do
			local mode = ModeCatalog.Get(modeId)
			if mode ~= nil and mode.TeamType == "Teams" then
				table.insert(modes, modeId)
			end
		end
		table.insert(maps, { MapId = entry.MapId, Modes = modes, MinTeamSize = entry.MinTeamSize })
	end
	return maps
end

local OVERRIDES = {
	NoRewards = true,
	ResultsDuration = 1.5,
	VoteDuration = 2.5,
	Phases = { Loading = 0.3, Intro = 0.6, Ended = 0.4, Resetting = 0.3 },
	Seed = 31,
	Maps = teamMaps(), -- (map voting 2026-10-22)
}

return function(t: TestKit.Context)
	local player = Players:GetPlayers()[1]
	if not QaKit.live() or player == nil then
		t.skip("rotation live (needs a running playtest with the Studio player)", function() end)
		return
	end
	local S = QaKit.services({
		"RotationService",
		"MatchService",
		"BotService",
		"CharacterService",
		"RespawnService",
		"ProgressionService",
		"DataService",
		"QueueService", -- (Chat 44) the guards
		"MatchmakingService",
		"SecurityService",
		"DamageService", -- (2026-10-11) a hit before the in-combat QUIT MATCH
	})
	local started = false
	local profileBefore: { [string]: any }? = nil

	local function combatantId(): number
		local combatant = S.CharacterService:GetCombatantByPlayer(player)
		assert(combatant ~= nil, "the Studio player has no combatant")
		return combatant.Id
	end

	local function progress(): { [string]: any }?
		local view = S.DataService:GetView(player)
		if view == nil then
			return nil
		end
		return { Level = view.Level, Xp = view.Xp, Currency = view.Currency, Matches = view.Stats.Matches }
	end

	-- Team 1 / 2: { Players, Humans, Bots } in the running round.
	local function teams(): { [number]: { Players: number, Humans: number, Bots: number } }
		local sizes = { [1] = { Players = 0, Humans = 0, Bots = 0 }, [2] = { Players = 0, Humans = 0, Bots = 0 } }
		for teamId, members in S.MatchService:GetRoster() do
			local size = sizes[teamId]
			if size ~= nil then
				for _, member in members do
					size.Players += 1
					if member.Kind == "Player" then
						size.Humans += 1
					else
						size.Bots += 1
					end
				end
			end
		end
		return sizes
	end

	local function rotationPhase(): string
		return S.RotationService:GetState(player).Phase
	end

	local function inLobby(): boolean
		local id = combatantId()
		return S.RespawnService:IsHeld(id)
			and S.CharacterService:GetRootPart(id) == nil
			and not S.MatchService:IsInMatch(id)
			and player:GetAttribute(Keys.PlayerAttributes.Deployed) == false
			and not S.RotationService:IsDeployed(player)
	end

	local function ensureStarted()
		if started then
			return
		end
		started = true
		-- The DevBridge just respawned the player (rotation paused): let the new character settle first
		-- (removing a character within a second of its spawn trips Roblox's AvatarMood core script).
		task.wait(3)
		profileBefore = progress()
		S.RotationService:SetTestOverrides(OVERRIDES)
		S.RotationService:SetEnabled(true)
	end

	t.beforeEach(function()
		S.ProgressionService:SetTestMode(true) -- belt and braces: the rounds are NoRewards anyway
	end)

	t.afterEach(function()
		S.ProgressionService:SetTestMode(false)
	end)

	t.it("starts a round at once with MinTeamSize bots per team (5 v 5) and the Studio player in the lobby", function()
		ensureStarted()
		t.expect(S.RotationService:IsEnabled()).toBe(true)
		t.expect(QaKit.waitFor(function(): boolean
			return rotationPhase() == "Round" and S.MatchService:GetPhase() == "Playing"
		end, 15)).toBe(true)
		local sizes = teams()
		t.expect(sizes[1]).toEqual({ Players = PER_TEAM, Humans = 0, Bots = PER_TEAM })
		t.expect(sizes[2]).toEqual({ Players = PER_TEAM, Humans = 0, Bots = PER_TEAM })
		t.expect(#S.RotationService:GetBots()).toBe(2 * PER_TEAM)
		t.expect(inLobby()).toBe(true)
		local state = S.RotationService:GetState(player)
		t.expect(state.Deployed).toBe(false)
		t.expect(table.find(S.RotationService:GetCandidates(), state.MapId) ~= nil).toBe(true)
		t.expect(state.ModeId == "TeamDeathmatch" or state.ModeId == "CaptureTheFlag").toBe(true)
		t.expect(type(state.RoundEndsAt)).toBe("number")
		local settings = S.MatchService:GetMatchSettings()
		t.expect(settings.MapId).toBe(state.MapId)
		t.expect(settings.ModeId).toBe(state.ModeId)
		t.expect(settings.Duration).toBe(600)
		t.expect(settings.ScoreLimit).toBe(RotationConfig.Modes[state.ModeId].ScoreLimit) -- TDM 100, CTF 10
		t.expect(settings.NoRewards).toBe(true)
		t.expect(S.MatchService:GetMatchSource()).toBe("Test")
	end)

	t.it("RequestDeploy: the player joins the team with fewer players and one of its bots leaves", function()
		ensureStarted()
		t.expect(QaKit.waitFor(function(): boolean
			return rotationPhase() == "Round" and S.MatchService:GetPhase() == "Playing"
		end, 15)).toBe(true)
		local before = teams()
		local expected = RotationRules.PickTeam({
			{ TeamId = 1, Players = before[1].Players, Humans = before[1].Humans, Score = S.MatchService:GetTeamScore(1) },
			{ TeamId = 2, Players = before[2].Players, Humans = before[2].Humans, Score = S.MatchService:GetTeamScore(2) },
		}) :: number
		local other = 3 - expected
		Net.Server._RemovePlayer(player) -- fresh token buckets
		Net.Server._Dispatch(player, "RequestDeploy", {})
		t.expect(S.RotationService:IsDeployed(player)).toBe(true)
		local id = combatantId()
		t.expect(S.MatchService:IsInMatch(id)).toBe(true)
		t.expect(S.CharacterService:GetCombatant(id).TeamId).toBe(expected)
		local after = teams()
		t.expect(after[expected]).toEqual({ Players = before[expected].Players, Humans = 1, Bots = before[expected].Bots - 1 })
		t.expect(after[other]).toEqual(before[other])
		t.expect(#S.RotationService:GetBots()).toBe(2 * PER_TEAM - 1)
		t.expect(player:GetAttribute(Keys.PlayerAttributes.Deployed)).toBe(true)
		t.expect(S.RotationService:GetState(player).Deployed).toBe(true)
		t.expect(QaKit.waitFor(function(): boolean
			return S.CharacterService:GetRootPart(id) ~= nil
		end, 10)).toBe(true)
		t.expect(S.RespawnService:IsHeld(id)).toBe(false)
		-- a second deploy is refused and changes nothing
		Net.Server._RemovePlayer(player)
		Net.Server._Dispatch(player, "RequestDeploy", { LoadoutIndex = 1 })
		t.expect(teams()[expected]).toEqual(after[expected])
		Net.Server._RemovePlayer(player)
	end)

	t.it("(Chat 44) QUIT MATCH leaves for the lobby, not mid-fight (2026-10-11); queue and custom-lobby requests start nothing", function()
		ensureStarted()
		t.expect(QaKit.waitFor(function(): boolean
			return rotationPhase() == "Round" and S.MatchService:GetPhase() == "Playing"
		end, 15)).toBe(true)
		if not S.RotationService:IsDeployed(player) then
			Net.Server._RemovePlayer(player)
			Net.Server._Dispatch(player, "RequestDeploy", {})
		end
		t.expect(S.RotationService:IsDeployed(player)).toBe(true)
		local id = combatantId()
		local policy = S.MatchService:GetRosterPolicy()
		t.expect(policy.AllowQuit).toBe(true) -- (2026-10-11) the match HUD's Lobby button
		t.expect(policy.QuitCombatLock).toBe(5)
		t.expect(policy.Owner).toBe("Rotation")
		local function reports(category: string): number
			return S.SecurityService:GetViolationCount(player, category)
		end
		-- (2026-10-11) Lobby [L] out of combat (just deployed: no hit since the spawn): the player leaves the round for
		-- the lobby (benched, Deployed false)
		Net.Server._RemovePlayer(player)
		Net.Server._Dispatch(player, "RequestLeaveMatch", { MatchId = S.MatchService:GetMatchId() })
		t.expect(QaKit.waitFor(function(): boolean
			return not S.RotationService:IsDeployed(player)
		end, 3)).toBe(true)
		t.expect(S.MatchService:IsInMatch(id)).toBe(false)
		t.expect(S.MatchService:IsBenched(id)).toBe(true)
		t.expect(player:GetAttribute(Keys.PlayerAttributes.Deployed)).toBe(false)
		-- a deploy brings the player back into the same round
		Net.Server._RemovePlayer(player)
		Net.Server._Dispatch(player, "RequestDeploy", {})
		t.expect(QaKit.waitFor(function(): boolean
			return S.RotationService:IsDeployed(player) and S.MatchService:IsInMatch(id)
		end, 5)).toBe(true)
		t.expect(S.MatchService:IsBenched(id)).toBe(false)
		-- mid-fight (an enemy bot's hit, once the spawn protection is over): refused "InCombat", the player stays in
		-- the round
		local own = S.CharacterService:GetCombatant(id)
		local enemy: number? = nil
		for _, other in S.CharacterService:GetCombatants() do
			if other.Kind == "Bot" and other.TeamId ~= own.TeamId and S.MatchService:IsInMatch(other.Id) then
				enemy = other.Id
				break
			end
		end
		t.expect(enemy).never.toBeNil()
		t.expect(QaKit.waitFor(function(): boolean
			local hit = S.DamageService:ApplyDamage({ VictimId = id, AttackerId = enemy, Amount = 5, SourceKind = "Weapon" })
			return type(hit) == "table" and (hit.Applied or 0) > 0
		end, 4)).toBe(true)
		local leaves = reports("Match.LeaveRejected")
		Net.Server._RemovePlayer(player)
		Net.Server._Dispatch(player, "RequestLeaveMatch", { MatchId = S.MatchService:GetMatchId() })
		t.expect(reports("Match.LeaveRejected")).toBe(leaves + 1)
		t.expect(S.MatchService:IsInMatch(id)).toBe(true)
		t.expect(S.MatchService:IsBenched(id)).toBe(false)
		t.expect(S.RotationService:IsDeployed(player)).toBe(true)
		t.expect(player:GetAttribute(Keys.PlayerAttributes.Deployed)).toBe(true)
		-- a queue search: refused, no entry
		local queues = reports("Queue.Rejected")
		Net.Server._RemovePlayer(player)
		Net.Server._Dispatch(player, "RequestJoinQueue", { QueueId = "DevDummy" })
		t.expect(reports("Queue.Rejected")).toBe(queues + 1)
		t.expect(S.QueueService:GetEntryOf(player.UserId)).toBeNil()
		local joined, why = S.QueueService:Join(player, "DevDummy")
		t.expect(joined).toBe(false)
		-- (matchmaking 2026-10-20) phase 2: the lobby queues during the rotation, a deployed player does not
		t.expect(why).toBe(if QueueConfig.Deployment.Mode == "LobbyAndMatch" then "InRound" else "RotationRunning")
		-- a custom lobby: refused, none made
		local lobbies = reports("Lobby.Rejected")
		Net.Server._RemovePlayer(player)
		Net.Server._Dispatch(player, "RequestCustomLobbyAction", { Action = "Create" })
		t.expect(reports("Lobby.Rejected")).toBe(lobbies + 1)
		t.expect(S.MatchmakingService:GetCustomLobbyOf(player)).toBeNil()
		Net.Server._RemovePlayer(player)
		t.expect(S.MatchService:IsInMatch(id)).toBe(true)
	end)

	t.it("round end -> results -> a forged vote -> the voted map with the other mode; the player back in the lobby", function()
		ensureStarted()
		t.expect(QaKit.waitFor(function(): boolean
			return rotationPhase() == "Round" and S.MatchService:GetPhase() == "Playing"
		end, 15)).toBe(true)
		local previous = S.RotationService:GetState(player)
		local wasDeployed = S.RotationService:IsDeployed(player)
		t.expect(S.MatchService:EndMatch("RotationLive")).toBe(true)
		t.expect(QaKit.waitFor(function(): boolean
			return rotationPhase() == "Results"
		end, 8)).toBe(true)
		local results = S.MatchService:GetLastResults()
		t.expect(results.Source).toBe("Test")
		local id = combatantId()
		local row: any = nil
		for _, entry in results.Combatants do
			t.expect(type(entry.DisplayName)).toBe("string")
			t.expect(type(entry.Left)).toBe("boolean")
			if entry.CombatantId == id then
				row = entry
			end
		end
		if wasDeployed then
			t.expect(row).never.toBeNil()
			t.expect(row.DisplayName).toBe(player.DisplayName)
			t.expect(row.Left).toBe(false)
		end
		t.expect(#results.Combatants >= 2 * PER_TEAM).toBe(true)
		-- the vote: (map voting 2026-10-22) its cards are modes on maps (RotationConfig.VoteModes; the team maps here host
		-- CTF and TDM), else maps (VoteModes nil, the rollback); forged ballots through RequestMapVote both ways
		t.expect(QaKit.waitFor(function(): boolean
			return rotationPhase() == "Voting"
		end, 6)).toBe(true)
		local vote = S.RotationService:GetState(player).Vote
		t.expect(vote).never.toBeNil()
		local voteModes = (RotationConfig :: any).VoteModes
		local byMode = type(voteModes) == "table" and #voteModes > 0
		local choice: any = vote.Options[1]
		if byMode then
			local offered: { string } = {}
			for _, modeId in voteModes do
				for _, entry in OVERRIDES.Maps do
					if table.find(entry.Modes, modeId) ~= nil and table.find(offered, modeId) == nil then
						table.insert(offered, modeId)
					end
				end
			end
			t.expect(#vote.Options).toBe(#offered) -- one card per mode a map hosts, in VoteModes order
			for index, option in vote.Options do
				t.expect(option.ModeId).toBe(offered[index])
				t.expect(option.Id).toBe(option.MapId .. ":" .. option.ModeId)
				t.expect(option.Replay == true).toBe(option.MapId == previous.MapId and option.ModeId == previous.ModeId)
			end
		else
			t.expect(#vote.Options).toBe(math.min(3, #S.RotationService:GetCandidates()))
		end
		for _, option in vote.Options do
			if option.MapId ~= previous.MapId then
				choice = option -- a different map, so the change is visible
			end
		end
		local function dispatch(payload: { [string]: any })
			Net.Server._RemovePlayer(player)
			Net.Server._Dispatch(player, "RequestMapVote", payload)
			Net.Server._RemovePlayer(player)
		end
		-- the V1 screen's { MapId }: the first card on that map
		local firstOnMap: string? = nil
		for _, option in vote.Options do
			if firstOnMap == nil and option.MapId == choice.MapId then
				firstOnMap = option.Id
			end
		end
		dispatch({ MapId = choice.MapId })
		t.expect(S.RotationService:GetState(player).Vote.MyVote).toBe(firstOnMap)
		-- the reserved "Lobby" (the arcade show's LOBBY) is no card here: refused unreported, the ballot stays
		local rejected = S.SecurityService:GetViolationCount(player, "Rotation.VoteRejected")
		dispatch({ OptionId = "Lobby" })
		t.expect(S.SecurityService:GetViolationCount(player, "Rotation.VoteRejected")).toBe(rejected)
		t.expect(S.RotationService:GetState(player).Vote.MyVote).toBe(firstOnMap)
		-- the vote screen's { OptionId }
		dispatch({ OptionId = choice.Id })
		local mine = S.RotationService:GetState(player).Vote
		t.expect(mine.MyVote).toBe(choice.Id)
		for _, option in mine.Options do
			t.expect(option.Voters).toEqual(if option.Id == choice.Id then { player.UserId } else {}) -- bots never vote
		end
		t.expect(QaKit.waitFor(function(): boolean
			local state = S.RotationService:GetState(player)
			return state.Vote ~= nil and state.Vote.WinnerMapId ~= nil
		end, 6)).toBe(true)
		local locked = S.RotationService:GetState(player)
		t.expect(locked.Vote.WinnerOptionId).toBe(choice.Id)
		t.expect(locked.Vote.WinnerMapId).toBe(choice.MapId)
		t.expect(locked.MapId).toBe(choice.MapId)
		if byMode then
			t.expect(locked.ModeId).toBe(choice.ModeId) -- the card's mode: no pick after the lock
		else
			t.expect(locked.ModeId).never.toBe(previous.ModeId) -- both maps host both modes
		end
		-- the next round
		t.expect(QaKit.waitFor(function(): boolean
			return rotationPhase() == "Round" and S.MatchService:GetPhase() == "Playing"
		end, 12)).toBe(true)
		local settings = S.MatchService:GetMatchSettings()
		t.expect(settings.MapId).toBe(choice.MapId)
		t.expect(settings.ModeId).toBe(locked.ModeId)
		t.expect(settings.NoRewards).toBe(true)
		t.expect(inLobby()).toBe(true)
		local sizes = teams()
		t.expect(sizes[1]).toEqual({ Players = PER_TEAM, Humans = 0, Bots = PER_TEAM })
		t.expect(sizes[2]).toEqual({ Players = PER_TEAM, Humans = 0, Bots = PER_TEAM })
	end)

	t.it("a lobby player is never in the world during a round; a stray spawn is undone at once", function()
		ensureStarted()
		t.expect(QaKit.waitFor(function(): boolean
			return rotationPhase() == "Round" and S.MatchService:GetPhase() == "Playing"
		end, 15)).toBe(true)
		local id = combatantId()
		local deadline = os.clock() + 2.5
		local outside = true
		while os.clock() < deadline do
			if not inLobby() then
				outside = false
				break
			end
			task.wait(0.1)
		end
		t.expect(outside).toBe(true)
		-- a spawn from elsewhere (a stray SpawnNow) puts it in the world; the rotation sends it back
		S.RespawnService:SpawnNow(id)
		t.expect(QaKit.waitFor(function(): boolean
			return S.CharacterService:GetRootPart(id) ~= nil or S.RespawnService:IsHeld(id)
		end, 10)).toBe(true)
		t.expect(QaKit.waitFor(inLobby, 10)).toBe(true)
	end)

	t.it("a short-duration override: the round ends by time -> results -> vote -> the next round", function()
		ensureStarted()
		local overrides = table.clone(OVERRIDES) :: any
		overrides.RoundDuration = 3
		S.RotationService:SetTestOverrides(overrides)
		t.expect(S.MatchService:EndMatch("RotationLive short")).toBe(true) -- the next round is the short one
		t.expect(QaKit.waitFor(function(): boolean
			local settings = S.MatchService:GetMatchSettings()
			return rotationPhase() == "Round" and settings ~= nil and settings.Duration == 3
		end, 15)).toBe(true)
		local shortRound = S.MatchService:GetMatchId()
		S.RotationService:SetTestOverrides(OVERRIDES) -- only this round is short
		-- 3 s later time is up: Ended at once, or sudden-death overtime on a tie (TDM / CTF allow overtime,
		-- which can last minutes in Capture the Flag: end it then)
		t.expect(QaKit.waitFor(function(): boolean
			local phase = S.MatchService:GetPhase()
			return phase == "Ended" or phase == "Results" or S.MatchService:IsOvertime()
		end, 8)).toBe(true)
		if S.MatchService:IsOvertime() then
			S.MatchService:EndMatch("RotationLive overtime")
		end
		t.expect(QaKit.waitFor(function(): boolean
			return rotationPhase() == "Results"
		end, 10)).toBe(true)
		local results = S.MatchService:GetLastResults()
		t.expect(results.MatchId).toBe(shortRound)
		t.expect(results.DurationPlayed >= 2.5).toBe(true) -- ended by time, not by a call
		t.expect(QaKit.waitFor(function(): boolean
			return rotationPhase() == "Voting"
		end, 5)).toBe(true)
		t.expect(QaKit.waitFor(function(): boolean
			return rotationPhase() == "Round" and S.MatchService:GetMatchId() ~= shortRound
		end, 15)).toBe(true)
		t.expect(inLobby()).toBe(true)
		t.expect(S.MatchService:GetMatchSettings().Duration).toBe(600)
	end)

	t.it("switches off cleanly: no rotation bots, MatchService idle with its defaults, the player back, no rewards", function()
		ensureStarted()
		S.RotationService:SetEnabled(false)
		S.RotationService:SetTestOverrides(nil)
		t.expect(S.RotationService:IsEnabled()).toBe(false)
		local phase = S.MatchService:GetPhase()
		t.expect(phase == "Lobby" or phase == "Waiting").toBe(true)
		t.expect(S.RotationService:GetBots()).toEqual({})
		t.expect(#S.BotService:GetBots()).toBe(0)
		t.expect(S.MatchService:GetRosterPolicy()).toEqual({})
		t.expect(ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MapId)).toBe("SpecArena")
		local id = combatantId()
		t.expect(QaKit.waitFor(function(): boolean
			return S.CharacterService:GetRootPart(id) ~= nil
		end, 10)).toBe(true)
		t.expect(S.RespawnService:IsHeld(id)).toBe(false)
		t.expect(player:GetAttribute(Keys.PlayerAttributes.Deployed)).toBe(true)
		if profileBefore ~= nil then
			t.expect(progress()).toEqual(profileBefore)
		end
	end)
end
