--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Hud/Integration/HudLive" })

	Chat 34: one short Team Deathmatch on TestArena with the Studio player and three registered bots
	(NoRewards, Source "Test": no profile change), driven with real server events so the client's match
	HUD runs on real traffic: MatchStateChanged / MatchScoreUpdated, record attributes (Kills, Alive,
	RespawnAt, HP), CombatFeedback from credited hits of the Studio player, CombatantEliminated (the
	player's splat of a bot, a bot's splat of a bot, a bot's splat of the player -> SplattedScreen and
	RESPAWN NOW), then EndMatch -> Ended -> Results with MatchResults. The spec checks the server facts the
	HUD reads; the client side is read from UIController.DevBridge "Inspect" (Shown, History, kill bar,
	feed, splatted screen, results) while it runs.

	Screenshot holds (opt-in): set the ServerScriptService.Server attribute "HudLiveHold" (seconds) before the
	run. At each checkpoint ("Round", "Splatted", "Results") the spec publishes "HudLiveStage" and waits until
	"HudLiveContinue" equals it (or the hold runs out).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local LiveMatch = require(script.Parent.Parent.Parent.Modes.TeamDeathmatch.Support.LiveMatch)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local SERVER = ServerScriptService.Server
local BOT_NAMES = { "HudBotAlpha", "HudBotBravo", "HudBotCharlie" }

local function holdSeconds(): number
	local value = SERVER:GetAttribute("HudLiveHold")
	return if type(value) == "number" and value == value and value > 0 then math.min(value, 300) else 0
end

local function checkpoint(name: string)
	SERVER:SetAttribute("HudLiveStage", name)
	local hold = holdSeconds()
	if hold <= 0 then
		return
	end
	local deadline = os.clock() + hold
	while SERVER:GetAttribute("HudLiveContinue") ~= name and os.clock() < deadline do
		task.wait(0.1)
	end
end

return function(t: TestKit.Context)
	if not LiveMatch.available() or #Players:GetPlayers() == 0 then
		t.skip("Match HUD live round (needs a playtest with the Studio player: Server datamodel)", function() end)
		return
	end

	t.it("drives the client match HUD through a short real Team Deathmatch round", function()
		local session = LiveMatch.new()
		local services = session.Services
		local match = services.MatchService
		local damage = services.DamageService
		local characters = services.CharacterService
		local teams = services.TeamService
		local results: { any } = {}
		local bots: { number } = {}
		local ok, err = pcall(function()
			t.expect(session:Idle()).toBe(true)
			for _, name in BOT_NAMES do
				local bot = characters:RegisterBot(name)
				table.insert(bots, bot.Id)
			end
			session:Track(match.MatchEnded:Connect(function(payload: any)
				table.insert(results, payload)
			end))
			local holding = holdSeconds() > 0
			match:SetPhaseDurations({
				Loading = 0.5,
				Intro = 1,
				Ended = 1.5,
				Results = if holding then 30 else 4,
				Resetting = 0.5,
			})
			match:StartMatch({
				ModeId = "TeamDeathmatch",
				MapId = "TestArena",
				Duration = 120,
				NoRewards = true,
				Source = "Test",
				BotFill = false,
			})
			t.expect(session:WaitPhase("Playing", 20)).toBe(true)
			local player = Players:GetPlayers()[1]
			local playerId = player:GetAttribute(Keys.PlayerAttributes.CombatantId)
			t.expect(type(playerId)).toBe("number")
			local me = playerId :: number
			t.expect(match:IsInMatch(me)).toBe(true)
			local myTeam = teams:GetTeam(me)
			local enemies: { number } = {}
			local mates: { number } = {}
			for _, id in bots do
				if teams:GetTeam(id) == myTeam then
					table.insert(mates, id)
				else
					table.insert(enemies, id)
				end
			end
			t.expect(#enemies).toBeGreaterThan(0)
			t.expect(session:WaitAlive({ me, table.unpack(bots) }, 10)).toBe(true)
			task.wait(3.5) -- spawn protection ends

			-- The player's credited hits (CombatFeedback -> damage numbers) and splat (Kill! + feed).
			local target = enemies[1]
			local hit = damage:ApplyDamage({
				VictimId = target,
				AttackerId = me,
				Amount = 34,
				SourceKind = "Weapon",
				WeaponId = "InkAK",
			})
			t.expect(hit.Applied).toBeGreaterThan(0)
			damage:Kill(target, "Weapon", me)
			t.expect(session:WaitFor(function(): boolean
				return not damage:IsAlive(target)
			end, 2)).toBe(true)
			t.expect(match:GetStat(me, "Kills")).toBe(1)
			-- A bot splats a bot (a feed line the player is not in), when two are alive on opposite teams.
			if #mates > 0 and #enemies > 1 then
				damage:Kill(enemies[2], "Weapon", mates[1])
			end
			checkpoint("Round")

			-- The player is splatted by a bot (SplattedScreen, RESPAWN NOW), then respawns.
			local killer = enemies[#enemies]
			if not damage:IsAlive(killer) then
				t.expect(session:WaitAlive({ killer }, 12)).toBe(true)
			end
			damage:Kill(me, "Weapon", killer)
			t.expect(session:WaitFor(function(): boolean
				return not damage:IsAlive(me)
			end, 2)).toBe(true)
			local record = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
			local mine = if record ~= nil then record:FindFirstChild(tostring(me)) else nil
			t.expect(mine ~= nil and mine:GetAttribute(Keys.CombatantAttributes.Alive) == false).toBe(true)
			checkpoint("Splatted")
			t.expect(session:WaitAlive({ me }, 15)).toBe(true)

			-- The end: results with every participant's row.
			t.expect(match:EndMatch("HUD live test")).toBe(true)
			t.expect(session:WaitPhase("Results", 10)).toBe(true)
			t.expect(session:WaitFor(function(): boolean
				return #results > 0
			end, 5)).toBe(true)
			local rows = LiveMatch.rowsById(results[1])
			t.expect(rows[me] ~= nil).toBe(true)
			t.expect(rows[me].Kills).toBe(1)
			t.expect(rows[me].Deaths).toBe(1)
			for _, id in bots do
				t.expect(rows[id] ~= nil).toBe(true)
			end
			checkpoint("Results")
			t.expect(session:WaitFor(function(): boolean
				return session:Idle()
			end, if holding then 45 else 15)).toBe(true)
		end)
		session:Cleanup()
		for _, id in bots do
			pcall(function()
				characters:UnregisterBot(id)
			end)
		end
		SERVER:SetAttribute("HudLiveStage", nil)
		if not ok then
			error(err, 0)
		end
	end)
end
