--!strict
--[[
	Characters/Playtest/AvatarPreloadRounds (Chat 48; user request 2026-10-05: "preload the bots' avatars during
	the vote, which removes a small stutter at round start") — the server half of the client measurement: three
	short rotation rounds with the Studio player deployed the moment each round's Intro starts (the owner's
	"round start": the deploy streams the spawn area in and the new bots' puppets bind at once), and a bot taken
	out mid-round 2 so the rotation refills its slot with a fresh bot (a prebuilt spare look).
	Playtest only, opt-in (never part of a filter run by accident): set ServerScriptService attribute
	"AvatarPreloadRounds" = true, then run it asynchronously from the Server datamodel:
		task.spawn(function() DevBridge:Invoke("RunTests", { Filter = "Characters/Playtest/AvatarPreloadRounds" }) end)
	and follow ServerScriptService attribute "Chat48Stage": "Starting", "Round1", "Intro2", "Refill" (attribute
	"Chat48Refill" = the refill bot's CombatantId), "Intro3", "Done". The client side (frame times, the avatar
	cache's counters, the puppets' looks) is read from the Client datamodel meanwhile (CharacterVisuals
	DevCommand "AvatarCache" / "Describe"). NoRewards rounds + ProgressionService test mode. Prints
	"[AvatarPreloadRounds] ..." lines. Owner: Chat 48.
]]

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local QaKit = require(script.Parent.Parent.Parent.QA.Support.QaKit)
local RotationConfig = require(game:GetService("ReplicatedStorage").Shared.Config.RotationConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local PER_TEAM = RotationConfig.MinTeamSize
local ROUND_SECONDS = 40
-- a round tied at time plays its sudden death (Modes.<Mode>.OvertimeMax, 60 s) before results + vote (22 s)
local NEXT_INTRO_WITHIN = ROUND_SECONDS + 60 + 60
local OPT_IN = "AvatarPreloadRounds"
local STAGE = "Chat48Stage"
local REFILL = "Chat48Refill"
local HOLD = 8 -- seconds the client has to read each stage

return function(t: TestKit.Context)
	local player = Players:GetPlayers()[1]
	if not QaKit.live() or player == nil or ServerScriptService:GetAttribute(OPT_IN) ~= true then
		t.skip("avatar preload rounds (playtest with the Studio player, opt-in attribute AvatarPreloadRounds)", function() end)
		return
	end
	local S = QaKit.services({ "RotationService", "MatchService", "AvatarService", "BotService", "ProgressionService" })

	local function stage(name: string)
		ServerScriptService:SetAttribute(STAGE, name)
		print(string.format("[AvatarPreloadRounds] stage %s (match %s, phase %s)", name, tostring(S.MatchService:GetMatchId()), tostring(S.MatchService:GetPhase())))
	end

	local function botSet(): { [number]: boolean }
		local set: { [number]: boolean } = {}
		for _, id in S.RotationService:GetBots() do
			set[id] = true
		end
		return set
	end

	-- Waits for the next round's Intro (a match other than `previous`) and deploys the player at once.
	local function deployAtIntro(previous: string?, label: string): string?
		local reached = QaKit.waitFor(function(): boolean
			return S.MatchService:GetPhase() == "Intro" and S.MatchService:GetMatchId() ~= previous
		end, NEXT_INTRO_WITHIN)
		t.expect(reached).toBe(true)
		if not reached then
			return nil
		end
		local ok, reason = S.RotationService:Deploy(player)
		t.expect(reason).toBeNil()
		t.expect(ok).toBe(true)
		local looks = S.AvatarService:GetStagedLooks()
		print(string.format("[AvatarPreloadRounds] %s: deployed at the Intro; bots %d; looks Handed %d Adopted %d Ready %d", label, #S.RotationService:GetBots(), looks.Handed, looks.Adopted, looks.Ready))
		stage(label)
		return S.MatchService:GetMatchId()
	end

	t.afterEach(function()
		if S.RotationService:IsEnabled() then
			S.RotationService:SetEnabled(false)
		end
		S.RotationService:SetTestOverrides(nil)
		S.ProgressionService:SetTestMode(false)
		ServerScriptService:SetAttribute(OPT_IN, nil)
		stage("Done")
	end)

	t.it("three rounds, the player deployed at each Intro, a refill bot mid-round", function()
		stage("Starting")
		task.wait(3) -- the DevBridge just respawned the player
		S.ProgressionService:SetTestMode(true)
		S.RotationService:SetTestOverrides({ NoRewards = true, RoundDuration = ROUND_SECONDS, Seed = 4803 })
		S.RotationService:SetEnabled(true)

		-- Round 1 (looks built on demand: the first round after the rotation starts)
		t.expect(QaKit.waitFor(function(): boolean
			return S.RotationService:GetState(player).Phase == "Round" and S.MatchService:GetPhase() == "Playing"
		end, 20)).toBe(true)
		local ok, reason = S.RotationService:Deploy(player)
		t.expect(reason).toBeNil()
		t.expect(ok).toBe(true)
		stage("Round1")
		local first = S.MatchService:GetMatchId()

		-- Round 2: its bots wear prebuilt looks; the player deploys at the Intro
		local second = deployAtIntro(first, "Intro2")
		if second == nil then
			return
		end
		task.wait(HOLD)

		-- A bot taken out mid-round: the rotation refills its slot with a fresh bot (a prebuilt spare look)
		t.expect(QaKit.waitFor(function(): boolean
			return S.MatchService:GetPhase() == "Playing"
		end, 10)).toBe(true)
		task.wait(2)
		local before = botSet()
		local looksBefore = S.AvatarService:GetStagedLooks()
		local victim = S.RotationService:GetBots()[1]
		t.expect(victim).never.toBeNil()
		S.BotService:RemoveBot(victim)
		local refill: number? = nil
		t.expect(QaKit.waitFor(function(): boolean
			for _, id in S.RotationService:GetBots() do
				if not before[id] then
					refill = id
					return true
				end
			end
			return false
		end, 10)).toBe(true)
		local looksAfter = S.AvatarService:GetStagedLooks()
		local taken = (looksAfter.Handed - looksBefore.Handed) + (looksAfter.Adopted - looksBefore.Adopted)
		print(string.format("[AvatarPreloadRounds] refill: bot %s out, bot %s in; prebuilt looks taken %d (Ready before %d)", tostring(victim), tostring(refill), taken, looksBefore.Ready))
		t.expect(taken >= 1).toBe(true) -- the refill wears a spare prebuilt look
		ServerScriptService:SetAttribute(REFILL, refill)
		stage("Refill")
		task.wait(HOLD)
		t.expect(#S.RotationService:GetBots()).toBe(2 * PER_TEAM - 1) -- the player has one bot's slot

		-- Round 3: the same at its Intro
		local third = deployAtIntro(second, "Intro3")
		t.expect(third).never.toBeNil()
		task.wait(HOLD)
	end)
end
