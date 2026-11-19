--!strict
--[[
	Playtest round (Server datamodel, through the DevBridge; NOT part of the Integration filter): a
	bot-filled Team Deathmatch WITH the Studio player (NoRewards), held for screenshots and client
	checks of the bot names, avatars and outlines in a real round (Chat 36):
		task.spawn(function()
			game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Identity/Playtest/BotRound" })
		end)
	then poll ServerScriptService.Server attribute "BotRound" ("starting" -> JSON when Playing ->
	"done"). Holds HOLD seconds ("BotRoundHold" overrides, "BotRoundStop" = true ends it early), then
	ends the match. The fill follows the mode's capacity (TeamSize 8 is capped by the mode / map
	MaxPlayers in this branch). Skipped outside playtests and without a player.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(game:GetService("ReplicatedStorage").Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Parent.Bots.Support.Live)

local HOLD = 90
local STATE = "BotRound"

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
	local player = Players:GetPlayers()[1]
	if
		not RunService:IsRunning()
		or not RunService:IsServer()
		or ServerScriptService.Server:GetAttribute(Keys.BootAttributes.BootState) ~= "Ready"
		or player == nil
	then
		t.skip("bot round (needs a playtest with the Studio player: Server datamodel)", function() end)
		return
	end
	local Services = ServerScriptService.Server.Services
	local AvatarService = require(Services.AvatarService) :: any
	local BotService = require(Services.BotService) :: any
	local CharacterService = require(Services.CharacterService) :: any
	local MatchService = require(Services.MatchService) :: any
	local TeamService = require(Services.TeamService) :: any

	t.it("holds a bot-filled Team Deathmatch with the Studio player (NoRewards)", function()
		local root = ServerScriptService.Server
		root:SetAttribute(STATE, "starting")
		local scale = Live.LoadScale()
		local unclean = Live.Clean(Live.Services(), scale)
		if unclean ~= nil then
			t.fail("clean start: " .. unclean)
		end
		local ok, problem = pcall(function()
			MatchService:SetPhaseDurations({ Loading = 0.5, Intro = 1, Ended = 1, Results = 0.5, Resetting = 0.5 })
			MatchService:StartMatch({
				ModeId = "TeamDeathmatch",
				MapId = "SpecArena",
				Duration = 600,
				TeamSize = 8,
				BotFill = true,
				BotDifficulty = "Fresh",
				NoRewards = true, -- DEV_WORKFLOW: the Studio player's profile never changes
			})
			if not waitFor(function(): boolean
				return MatchService:GetPhase() == "Playing"
			end, 30 * scale) then
				t.fail("the match never reached Playing (phase " .. tostring(MatchService:GetPhase()) .. ")")
			end
			local me = CharacterService:GetCombatantByPlayer(player)
			local rows: { any } = {}
			for _, id in BotService:GetBots() do
				local combatant = CharacterService:GetCombatant(id)
				local look = AvatarService:GetLook(id)
				table.insert(rows, {
					Id = id,
					Name = combatant.DisplayName,
					Team = TeamService:GetTeam(id),
					Look = if look then look.Source else nil,
					AvatarUserId = combatant.Record:GetAttribute(Keys.CombatantAttributes.AvatarUserId),
				})
			end
			root:SetAttribute(STATE, HttpService:JSONEncode({
				Player = me.Id,
				Team = TeamService:GetTeam(me.Id),
				Bots = rows,
			}))
			local holdFor = root:GetAttribute("BotRoundHold")
			local deadline = os.clock() + (if type(holdFor) == "number" then holdFor else HOLD)
			while os.clock() < deadline and root:GetAttribute("BotRoundStop") ~= true and MatchService:GetPhase() == "Playing" do
				task.wait(0.5)
			end
			t.expect(#rows).toBeGreaterThan(0)
		end)
		pcall(function()
			MatchService:EndMatch("BotRound cleanup")
		end)
		waitFor(function(): boolean
			local phase = MatchService:GetPhase()
			return phase == "Waiting" or phase == "Lobby"
		end, 20)
		pcall(function()
			MatchService:SetPhaseDurations(nil)
		end)
		root:SetAttribute("BotRoundStop", nil)
		root:SetAttribute(STATE, "done")
		if not ok then
			error(problem, 0)
		end
	end)
end
