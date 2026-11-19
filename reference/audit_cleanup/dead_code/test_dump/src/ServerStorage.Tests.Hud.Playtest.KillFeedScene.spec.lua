--!strict
--[[
	Playtest scene (Server datamodel, through the DevBridge; NOT part of the Integration filter) for the kill
	feed's screenshots (Chat 42): the Studio player deployed in a fresh NoRewards Team Deathmatch round (Chat 37's
	RoundScenario: rotation off -> NoRewards overrides -> on -> deploy), invulnerable for the scene, sees every
	kind of splat of Tests/Hud/Support/KillFeedCases in batches of up to five feed rows:
		task.spawn(function()
			game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Hud/Playtest/KillFeedScene" })
		end)
	Batch N runs once ServerScriptService."KillFeedSceneContinue" = N - 1 (0 for the first; "KillFeedScene" says
	"ready:N" while it waits, at most HOLD seconds); after it the scene sets the replicated attribute
	Workspace."Chat42KillFeedBatch" = N (the client check, already waiting, freezes the HUD and captures it) and
	"KillFeedScene" = JSON of that batch's events. After the last batch it holds until Continue = the batch
	count. Skipped outside playtests and without a player. The round keeps running afterwards (overrides
	cleared: the next round is a normal one and the player goes back to the lobby then).
	Owner: Chat 42.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(game:GetService("ReplicatedStorage").Shared.Types.CharacterState)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Parent.Bombs.Support.Live)
local KillFeedCases = require(script.Parent.Parent.Support.KillFeedCases)

local STATE = "KillFeedScene"
local CONTINUE = "KillFeedSceneContinue"
local BATCH = "Chat42KillFeedBatch"
local HOLD = 120
local GAP = 0.35 -- seconds between the splats of a batch (the feed keeps their order)

return function(t: TestKit.Context)
	local S, why = Live.services()
	local player = Players:GetPlayers()[1]
	if S == nil or player == nil then
		t.skip("kill feed scene (" .. tostring(why or "needs the Studio player") .. ")", function() end)
		return
	end

	t.it("shows every kind of splat in the deployed player's kill feed", function()
		ServerScriptService:SetAttribute(STATE, "starting")
		ServerScriptService:SetAttribute(CONTINUE, nil)
		Workspace:SetAttribute(BATCH, 0)
		local RoundScenario = (require :: any)(ServerStorage.DevTools.Perf.RoundScenario)
		local round = RoundScenario.Start({ ModeId = "TeamDeathmatch", Deploy = true })
		local combatant = S.CharacterService:GetCombatantByPlayer(player)
		Live.waitFor(function()
			return combatant ~= nil and S.DamageService:IsAlive(combatant.Id) and player:GetAttribute("Deployed") == true
		end, 15)
		if combatant ~= nil then
			S.CharacterService:AddModifier(combatant.Id, CharacterState.Modifier.Invulnerable, 600)
		end
		task.wait(2) -- the deploy splatter clears, the HUD is up
		local cases = KillFeedCases.new(S, { Prefix = "" })
		local log: { { [string]: any } } = {}
		local ok, err = pcall(function()
			cases.Begin()
			for index, batch in KillFeedCases.Batches do
				local events: { { [string]: any } } = {}
				cases.Prepare(batch)
				-- batch N runs once Continue = N - 1 (the client check is already waiting for it), so its
				-- rows are on screen together when the HUD is frozen for the capture
				ServerScriptService:SetAttribute(STATE, "ready:" .. index)
				local start = os.clock() + HOLD
				while os.clock() < start and ServerScriptService:GetAttribute(CONTINUE) ~= index - 1 do
					task.wait(0.1)
				end
				for _, name in batch do
					local event = cases.Run(name)
					table.insert(events, {
						Case = name,
						Kind = if event ~= nil then event.SourceKind else nil,
						Killer = if event ~= nil then event.KillerName else nil,
						Victim = if event ~= nil then event.VictimName else nil,
					})
					task.wait(GAP)
				end
				table.insert(log, { Batch = index, Events = events })
				ServerScriptService:SetAttribute(STATE, HttpService:JSONEncode({ Batch = index, Round = round, Events = events }))
				Workspace:SetAttribute(BATCH, index)
			end
			-- the last batch's capture
			local deadline = os.clock() + HOLD
			while os.clock() < deadline and ServerScriptService:GetAttribute(CONTINUE) ~= #KillFeedCases.Batches do
				task.wait(0.2)
			end
		end)
		cases.Cleanup()
		if combatant ~= nil then
			pcall(function()
				S.CharacterService:RemoveModifier(combatant.Id, CharacterState.Modifier.Invulnerable)
			end)
		end
		RoundScenario.Stop()
		Workspace:SetAttribute(BATCH, nil)
		ServerScriptService:SetAttribute(STATE, if ok then "done" else "ERROR " .. tostring(err))
		if not ok then
			t.fail("kill feed scene: " .. tostring(err))
			return
		end
		t.expect(#log).toBe(#KillFeedCases.Batches)
	end)
end
