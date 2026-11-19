--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge; up to a few minutes under load:
	start it in a task.spawn and poll, DEV_WORKFLOW §2):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Bots/Integration/BotObjectives" })

	Capture the Flag on SpecArena between four bots (2v2, the roster limited to them so the Studio
	player stays out, NoRewards): the bots read the live ObjectiveService flags, attackers take the
	enemy flag and carriers head home in kid form. Starts from a clean state (Support/Live) and waits
	on conditions with windows scaled by the server's load: done once a flag was taken and then
	captured, or carried for a while (the match is ended then). Checks that a flag is taken and that
	carriers never swim with it; failures name the unmet condition with every bot's state.
	Restores every override it sets. Skipped in Edit mode.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Support.Live)

local MATCH_DURATION = 300 -- long: the spec ends the match once its conditions hold
local PLAY_WINDOW = 90 -- seconds at 60 fps (x the load scale, at most 280)
local CARRY_TICKS = 12 -- samples (0.25 s) of an observed carrier that count as "carried home"
local SHORT_PHASES = { Loading = 0.5, Intro = 1, Ended = 1, Results = 0.5, Resetting = 0.5 }
local PROGRESS_ATTRIBUTE = "BotMatchProgress"

return function(t: TestKit.Context)
	if
		not RunService:IsRunning()
		or not RunService:IsServer()
		or ServerScriptService.Server:GetAttribute(Keys.BootAttributes.BootState) ~= "Ready"
	then
		t.skip("bot objectives integration (needs a playtest: Server datamodel)", function() end)
		return
	end
	local S = Live.Services()
	if S.ModeService:Get("CaptureTheFlag") == nil then
		t.skip("Capture the Flag is not registered", function() end)
		return
	end

	t.it("plays Capture the Flag: bots take the enemy flag and carry it home as kids", function()
		local scale = Live.LoadScale()
		local bots: { number } = {}
		local events: { any } = {}
		local carrierSwims = 0
		local carrierTicks = 0
		local connections: { any } = {}

		local function flagStates(): string
			local parts: { string } = {}
			for _, objectiveId in S.ObjectiveService:GetObjectiveIds() do
				local state = S.ObjectiveService:GetObjectiveState(objectiveId)
				if state ~= nil then
					table.insert(parts, string.format("%s team %s %s carrier %s", tostring(objectiveId), tostring(state.TeamId), tostring(state.Status), tostring(state.CarrierId)))
				end
			end
			return table.concat(parts, "; ")
		end

		local ok, problem = pcall(function()
			local unclean = Live.Clean(S, scale)
			if unclean ~= nil then
				t.fail("clean start: " .. unclean)
			end
			for _, teamId in { 1, 2, 1, 2 } do
				table.insert(bots, S.BotService:SpawnBot(teamId, "Fresh", "InkAK"))
			end
			local missing = Live.WaitAlive(S, bots, 20 * scale)
			if #missing > 0 then
				t.fail("bots did not spawn:\n" .. Live.DescribeAll(S, missing))
			end
			S.MatchService:SetEnvironmentOverrides({
				GetCombatants = function(): { any }
					local list = {}
					for _, id in bots do
						local combatant = S.CharacterService:GetCombatant(id)
						if combatant ~= nil then
							table.insert(list, combatant)
						end
					end
					return list
				end,
			})
			S.MatchService:SetPhaseDurations(SHORT_PHASES)
			table.insert(connections, S.ObjectiveService.ObjectiveEvent:Connect(function(event: any)
				table.insert(events, event)
			end))
			S.MatchService:StartMatch({ ModeId = "CaptureTheFlag", MapId = "SpecArena", Duration = MATCH_DURATION, NoRewards = true })
			if not Live.WaitFor(function()
				return S.MatchService:GetPhase() == "Playing"
			end, 30 * scale) then
				t.fail("the match never reached Playing (phase " .. tostring(S.MatchService:GetPhase()) .. ")")
			end

			local function count(kind: string): number
				local n = 0
				for _, event in events do
					if event.Kind == kind then
						n += 1
					end
				end
				return n
			end
			local window = math.min(PLAY_WINDOW * scale, 280)
			local started = os.clock()
			while os.clock() - started < window do
				local phase = S.MatchService:GetPhase()
				if phase ~= "Playing" and phase ~= "FinalPhase" then
					break -- the mode ended the match (score limit)
				end
				-- Carriers never swim with the flag.
				for _, objectiveId in S.ObjectiveService:GetObjectiveIds() do
					local state = S.ObjectiveService:GetObjectiveState(objectiveId)
					if state ~= nil and state.Status == "Carried" and state.CarrierId ~= nil then
						carrierTicks += 1
						local form = CharacterState.GetInfo(S.CharacterService:GetState(state.CarrierId)).Form
						if form == "Squid" then
							carrierSwims += 1
						end
					end
				end
				local taken, captured = count("FlagTaken"), count("FlagCaptured")
				ServerScriptService.Server:SetAttribute(
					PROGRESS_ATTRIBUTE,
					string.format("CTF %.0f/%.0fs, %d taken, %d captured, carrier ticks %d", os.clock() - started, window, taken, captured, carrierTicks)
				)
				if taken >= 1 and (captured >= 1 or carrierTicks >= CARRY_TICKS) then
					break
				end
				task.wait(0.25)
			end
			local elapsed = os.clock() - started
			local kinds: { [string]: number } = {}
			for _, event in events do
				kinds[event.Kind] = (kinds[event.Kind] or 0) + 1
			end
			local summary = string.format(
				"flag events %s; carrier ticks %d (squid %d) in %.0f s (window %.0f s, load x%.2f); flags: %s",
				HttpService:JSONEncode(kinds),
				carrierTicks,
				carrierSwims,
				elapsed,
				window,
				scale,
				flagStates()
			)
			print("[BotObjectives] " .. summary)
			if (kinds.FlagTaken or 0) < 1 then
				t.fail("no flag was taken: " .. summary .. "\n" .. Live.DescribeAll(S, bots))
			end
			if carrierSwims > 0 then
				t.fail(string.format("a carrier swam with the flag on %d samples: %s\n%s", carrierSwims, summary, Live.DescribeAll(S, bots)))
			end
		end)
		for _, connection in connections do
			connection:Disconnect()
		end
		if not Live.Idle(S) then
			S.MatchService:EndMatch("Integration cleanup")
			Live.WaitFor(function()
				return Live.Idle(S)
			end, 45 * scale, 0.25)
		end
		pcall(function()
			S.MatchService:SetEnvironmentOverrides(nil)
		end)
		pcall(function()
			S.MatchService:SetPhaseDurations(nil)
		end)
		for _, id in bots do
			S.BotService:RemoveBot(id)
		end
		ServerScriptService.Server:SetAttribute(PROGRESS_ATTRIBUTE, nil)
		if not ok then
			error(problem, 0)
		end
	end)
end
