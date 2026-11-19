--!strict
--[[
	Rotation/Playtest/FreshBotsRounds (Chat 44) — the two-round proof with the Studio player in the rounds, for
	screenshots of both rounds' kill bars. Playtest only (not in the Integration filter); run it asynchronously:
		task.spawn(function() DevBridge:Invoke("RunTests", { Filter = "Rotation/Playtest/FreshBotsRounds" }) end)
	and watch ServerScriptService's attribute "Chat44Stage": "Round1" / "Round2" = the player is deployed with the
	HUD up for HOLD seconds (screenshot window), "Done" at the end. NoRewards rounds + ProgressionService test mode;
	the rotation's own phase lengths (results 12 s, vote 10 s, Loading / Intro as configured), so the round change is
	the production one. Prints "[FreshBotsRounds] round N: ..." (names, AvatarUserIds, looks) for both rounds.
	Owner: Chat 44.
]]

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(game:GetService("ReplicatedStorage").Shared.Types.Keys)
local ModeCatalog = require(game:GetService("ReplicatedStorage").Shared.Modes.ModeCatalog)
local QaKit = require(script.Parent.Parent.Parent.QA.Support.QaKit)
local RotationConfig = require(game:GetService("ReplicatedStorage").Shared.Config.RotationConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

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
local HOLD = 14 -- seconds the player stays deployed with the HUD up (screenshot window)
local STAGE_ATTRIBUTE = "Chat44Stage"

type Round = { Ids: { [number]: boolean }, Names: { string }, Avatars: { [number]: boolean }, Line: string }

return function(t: TestKit.Context)
	local player = Players:GetPlayers()[1]
	if not QaKit.live() or player == nil then
		t.skip("fresh bots rounds (playtest with the Studio player only)", function() end)
		return
	end
	local S = QaKit.services({ "RotationService", "MatchService", "AvatarService", "CharacterService", "ProgressionService" })

	local function stage(name: string)
		ServerScriptService:SetAttribute(STAGE_ATTRIBUTE, name)
	end

	local function playing(): boolean
		return S.RotationService:GetState(player).Phase == "Round" and S.MatchService:GetPhase() == "Playing"
	end

	local function dressed(): boolean
		local bots = S.RotationService:GetBots()
		if #bots ~= 2 * PER_TEAM then
			return false
		end
		for _, id in bots do
			if S.AvatarService:GetTemplate(id) == nil then
				return false
			end
		end
		return true
	end

	local function describe(label: string): Round
		local round: Round = { Ids = {}, Names = {}, Avatars = {}, Line = "" }
		local parts: { string } = {}
		for _, id in S.RotationService:GetBots() do
			round.Ids[id] = true
			local combatant = S.CharacterService:GetCombatant(id)
			local name = if combatant ~= nil then combatant.DisplayName else "?"
			local avatar = if combatant ~= nil then combatant.Record:GetAttribute(Keys.CombatantAttributes.AvatarUserId) else nil
			local look = S.AvatarService:GetLook(id)
			table.insert(round.Names, name)
			if type(avatar) == "number" then
				round.Avatars[avatar] = true
			end
			table.insert(parts, string.format("%d %s (%s %s)", id, name, if look then look.Source else "None", tostring(avatar)))
		end
		round.Line = string.format("[FreshBotsRounds] %s (match %s): %s", label, tostring(S.MatchService:GetMatchId()), table.concat(parts, ", "))
		print(round.Line)
		return round
	end

	t.afterEach(function()
		if S.RotationService:IsEnabled() then
			S.RotationService:SetEnabled(false)
		end
		S.RotationService:SetTestOverrides(nil)
		S.ProgressionService:SetTestMode(false)
		stage("Done")
	end)

	t.it("two consecutive rounds with the Studio player: new bots (names, avatars) in the second", function()
		stage("Starting")
		task.wait(3) -- the DevBridge just respawned the player (AvatarMood settle)
		S.ProgressionService:SetTestMode(true)
		S.RotationService:SetTestOverrides({ NoRewards = true, Seed = 4402, Maps = teamMaps() }) -- (map voting 2026-10-22) team rounds
		S.RotationService:SetEnabled(true)

		-- Round 1
		t.expect(QaKit.waitFor(playing, 20)).toBe(true)
		t.expect(QaKit.waitFor(dressed, 60)).toBe(true)
		local first = describe("round 1")
		local ok, reason = S.RotationService:Deploy(player)
		t.expect(reason).toBeNil()
		t.expect(ok).toBe(true)
		task.wait(3)
		stage("Round1")
		task.wait(HOLD)
		local firstMatch = S.MatchService:GetMatchId()
		t.expect(S.MatchService:EndMatch("FreshBotsRounds")).toBe(true) -- a NoRewards (Test) round
		stage("Transition")

		-- Round 2 (the rotation's own results 12 s + vote 10 s, then the next round)
		t.expect(QaKit.waitFor(function(): boolean
			return playing() and S.MatchService:GetMatchId() ~= firstMatch
		end, 50)).toBe(true)
		local second = describe("round 2")
		for id in second.Ids do
			t.expect(first.Ids[id]).toBeNil()
		end
		local firstNames: { [string]: boolean } = {}
		for _, name in first.Names do
			firstNames[string.lower(name)] = true
		end
		for _, name in second.Names do
			t.expect(firstNames[string.lower(name)]).toBeNil()
		end
		for avatar in second.Avatars do
			t.expect(first.Avatars[avatar]).toBeNil()
		end
		t.expect(#second.Names).toBe(2 * PER_TEAM)
		ok, reason = S.RotationService:Deploy(player)
		t.expect(reason).toBeNil()
		t.expect(ok).toBe(true)
		task.wait(3)
		stage("Round2")
		task.wait(HOLD)
		print(string.format("[FreshBotsRounds] looks: %s", game:GetService("HttpService"):JSONEncode(S.AvatarService:GetStagedLooks())))
	end)
end
