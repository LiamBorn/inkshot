--!strict
--[[
	Rotation/Integration/FriendsLive (Chat 47, owner request 2026-10-05: "Friends who join together should be kept
	on the same team") — the deploy's friend rule on the LIVE services (playtest, Server datamodel, through the
	DevBridge, which pauses the rotation; this spec switches it on with test overrides: NoRewards, short phases, a
	fixed seed):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Rotation/Integration/FriendsLive" })
	  1. FriendLinks knows the Studio player from its join (Play Solo: followed nobody, alone in the server, no
	     request pending); the real friendship request (FriendLinks.robloxCheck: Player:IsFriendsWith in a pcall)
	     never says "not friends" for one of the Studio account's friends (Players:GetFriendsAsync) — that part is
	     skipped when Roblox's web is unreachable or the account has no friends;
	  2. one Studio player, so a BOT stands in for a deployed friend (TestOverrides.Friends { { player, bot } }) on
	     the team the balance order would NOT pick: RequestDeploy (the real Net pipeline) puts the player on the
	     friend's team, one of THAT team's bots makes room, the other team is untouched, both stay at 5;
	     RotationService:Describe().LastDeploy says Rule "Friends"; the player spawns;
	  3. off again: no rotation bot, overrides cleared, the Studio profile unchanged.
	Leave the Studio player's input alone while it runs (about 20 s). Owner: Chat 47.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local FriendLinks = require(ServerScriptService.Server.Services.RotationService.FriendLinks)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local QaKit = require(script.Parent.Parent.Parent.QA.Support.QaKit)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local RotationRules = require(ServerScriptService.Server.Services.RotationService.RotationRules)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

-- Bots per team while no human plays (5 v 5).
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
	Seed = 47,
	Maps = teamMaps(), -- (map voting 2026-10-22)
}

return function(t: TestKit.Context)
	local player = Players:GetPlayers()[1]
	if not QaKit.live() or player == nil then
		t.skip("friends live (needs a running playtest with the Studio player)", function() end)
		return
	end
	local S = QaKit.services({
		"RotationService",
		"MatchService",
		"CharacterService",
		"ProgressionService",
		"DataService",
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

	local function isAlive(id: number): boolean
		return CharacterState.GetInfo(S.CharacterService:GetState(id)).Alive
	end

	local function rotationPlaying(): boolean
		return S.RotationService:GetState(player).Phase == "Round" and S.MatchService:GetPhase() == "Playing"
	end

	local function ensureStarted()
		if started then
			return
		end
		started = true
		if S.RotationService:IsEnabled() then
			-- a round started without these overrides (an earlier spec left the rotation on): abandon it (no
			-- results, no rewards) so the next one is a NoRewards round
			S.RotationService:SetEnabled(false)
		end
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

	t.it("FriendLinks knows the Studio player from its join; a real friend is never 'not friends'", function()
		local bridge = ServerScriptService.Server.Services.RotationService:FindFirstChild(Keys.Instances.DevBridge)
		t.expect(bridge).never.toBeNil()
		local described = (bridge :: BindableFunction):Invoke("Friends")
		t.expect(type(described)).toBe("table")
		local mine = described.Players[tostring(player.UserId)]
		t.expect(mine).never.toBeNil()
		t.expect(mine.CameWith).toEqual(if player.FollowUserId ~= 0 then { player.FollowUserId } else {})
		t.expect(mine.Together).toEqual({}) -- nobody else in the server
		t.expect(described.Stats.Pending).toBe(0)
		t.expect(S.RotationService:Describe().FriendLinks.Players).toBe(#Players:GetPlayers())
		-- the real request (Roblox's web): one of the account's friends from its friend list
		local friendId: number? = nil
		local listed, pages = pcall(function(): any
			return Players:GetFriendsAsync(player.UserId)
		end)
		if listed and typeof(pages) == "Instance" then
			local paged, items = pcall(function(): any
				return (pages :: any):GetCurrentPage()
			end)
			if paged and type(items) == "table" and type(items[1]) == "table" and type(items[1].Id) == "number" then
				friendId = items[1].Id
			end
		end
		if friendId == nil or player.UserId <= 0 then
			print("[FriendsLive] the real friendship request was skipped (no friend list from Roblox's web)")
			return
		end
		local began = os.clock()
		local answer = FriendLinks.robloxCheck(player, friendId :: number)
		print(
			string.format(
				"[FriendsLive] Player:IsFriendsWith(a friend from the account's list) -> %s in %.0f ms",
				tostring(answer),
				(os.clock() - began) * 1000
			)
		)
		t.expect(answer ~= false).toBe(true) -- true, or nil when the web failed (FriendLinks then asks again later)
	end)

	t.it("a bot standing in for a deployed friend: RequestDeploy puts the player on the friend's team, one of its bots makes room", function()
		ensureStarted()
		t.expect(QaKit.waitFor(rotationPlaying, 15)).toBe(true)
		local before = teams()
		t.expect(before[1]).toEqual({ Players = PER_TEAM, Humans = 0, Bots = PER_TEAM })
		t.expect(before[2]).toEqual({ Players = PER_TEAM, Humans = 0, Bots = PER_TEAM })
		local balance = RotationRules.PickTeam({
			{ TeamId = 1, Players = before[1].Players, Humans = before[1].Humans, Score = S.MatchService:GetTeamScore(1) },
			{ TeamId = 2, Players = before[2].Players, Humans = before[2].Humans, Score = S.MatchService:GetTeamScore(2) },
		}) :: number
		local friendTeam = 3 - balance
		-- the stand-in: the friend team's oldest living bot (a deploy takes out a dead bot first, else the newest)
		local standIn: number? = nil
		for _, member in S.MatchService:GetRoster()[friendTeam] or {} do
			if member.Kind == "Bot" and isAlive(member.Id) and (standIn == nil or member.Id < (standIn :: number)) then
				standIn = member.Id
			end
		end
		t.expect(standIn).never.toBeNil()
		local id = combatantId()
		local overrides = table.clone(OVERRIDES) :: any
		overrides.Friends = { { id, standIn :: number } }
		S.RotationService:SetTestOverrides(overrides)
		Net.Server._RemovePlayer(player) -- fresh token buckets
		Net.Server._Dispatch(player, "RequestDeploy", {})
		Net.Server._RemovePlayer(player)
		t.expect(S.RotationService:IsDeployed(player)).toBe(true)
		t.expect(S.CharacterService:GetCombatant(id).TeamId).toBe(friendTeam)
		local after = teams()
		t.expect(after[friendTeam]).toEqual({ Players = PER_TEAM, Humans = 1, Bots = PER_TEAM - 1 })
		t.expect(after[balance]).toEqual(before[balance])
		local last = S.RotationService:Describe().LastDeploy
		t.expect(last.Rule).toBe("Friends")
		t.expect(last.TeamId).toBe(friendTeam)
		t.expect(last.Target).toBe(PER_TEAM)
		t.expect(last.Friends).toEqual({ [tostring(friendTeam)] = 1 })
		print(
			string.format(
				"[FriendsLive] balance order -> team %d; friend (bot %d) on team %d -> deployed on team %d (%s); teams %d / %d",
				balance,
				standIn :: number,
				friendTeam,
				S.CharacterService:GetCombatant(id).TeamId,
				tostring(last.Rule),
				after[1].Players,
				after[2].Players
			)
		)
		t.expect(QaKit.waitFor(function(): boolean
			return S.CharacterService:GetRootPart(id) ~= nil
		end, 10)).toBe(true)
		t.expect(player:GetAttribute(Keys.PlayerAttributes.Deployed)).toBe(true)
	end)

	t.it("switches off cleanly: no rotation bots, overrides cleared, the Studio profile unchanged", function()
		ensureStarted()
		S.RotationService:SetEnabled(false)
		S.RotationService:SetTestOverrides(nil)
		t.expect(S.RotationService:IsEnabled()).toBe(false)
		t.expect(S.RotationService:GetBots()).toEqual({})
		t.expect(S.RotationService:Describe().Overrides).toEqual({})
		t.expect(S.MatchService:GetRosterPolicy()).toEqual({})
		local id = combatantId()
		t.expect(QaKit.waitFor(function(): boolean
			return S.CharacterService:GetRootPart(id) ~= nil
		end, 10)).toBe(true)
		if profileBefore ~= nil then
			t.expect(progress()).toEqual(profileBefore)
		end
	end)
end
