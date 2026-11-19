--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge) — Chat 37: at the rotation's bot fill
	every bot keeps moving. A NoRewards Team Deathmatch on TidewaterPlaza with 2 x RotationConfig.MinTeamSize
	BotService bots (10 since the 5 v 5 decision of 2026-10-04; Chat 37 ran it with 16; the Studio player only
	watches); for SAMPLE_SECONDS every bot's feet are sampled and no bot may stay within STILL_STUDS of one
	spot for more than STILL_SECONDS while it is alive, active (its match is live) and not scripted (super jump,
	special). Before the fix (BotService's path searches starved by the tick budget) 30 such incidents in 120 s,
	the longest 111 s. Also checks that the guaranteed path budget is used and the tick stays measurable.
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Perf/Integration/BotProgressLive" })
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local PER_TEAM = RotationConfig.MinTeamSize
local MAP_ID = "TidewaterPlaza"
local WARMUP = 6
local SAMPLE_SECONDS = 45
local SAMPLE_INTERVAL = 0.5
local STILL_STUDS = 3
local STILL_SECONDS = 10
local SHORT_PHASES = table.freeze({ Loading = 0.3, Intro = 0.5, Ended = 1.5, Results = 0.6, Resetting = 0.3 })

return function(t: TestKit.Context)
	local live = RunService:IsRunning()
		and RunService:IsServer()
		and ServerScriptService:FindFirstChild("Server") ~= nil
		and ServerScriptService.Server:GetAttribute("BootState") == "Ready"
	if not live then
		t.skip("bot progress (needs a playtest: Server datamodel via the DevBridge)", function() end)
		return
	end
	local services = ServerScriptService.Server.Services
	local BotService = (require :: any)(services.BotService)
	local MatchService = (require :: any)(services.MatchService)
	local CharacterService = (require :: any)(services.CharacterService)
	local MapService = (require :: any)(services.MapService)
	if not MapService:HasMap(MAP_ID) then
		t.skip("bot progress at the rotation fill (no " .. MAP_ID .. " in this place)", function() end)
		return
	end

	t.it("keeps every bot of a rotation-size bots-only TDM moving (none still 10 s while alive)", function()
		local phase = MatchService:GetPhase()
		if phase ~= "Waiting" and phase ~= "Lobby" then
			t.fail("a match is running (" .. tostring(phase) .. "); the run needs an idle MatchService")
			return
		end
		local bots: { number } = {}
		local incidents: { string } = {}
		local longest, longestBot = 0, "-"
		local ok, problem = pcall(function()
			MatchService:SetPhaseDurations(SHORT_PHASES)
			for index = 1, PER_TEAM * 2 do
				table.insert(bots, BotService:SpawnBot(if index % 2 == 0 then 2 else 1, "Fresh"))
			end
			MatchService:SetEnvironmentOverrides({
				GetCombatants = function(): { any }
					local list = {}
					for _, id in bots do
						local combatant = CharacterService:GetCombatant(id)
						if combatant ~= nil then
							table.insert(list, combatant)
						end
					end
					return list
				end,
			})
			MatchService:StartMatch({ ModeId = "TeamDeathmatch", MapId = MAP_ID, Duration = WARMUP + SAMPLE_SECONDS + 60, NoRewards = true })
			local deadline = os.clock() + 40
			while MatchService:GetPhase() ~= "Playing" and os.clock() < deadline do
				task.wait(0.1)
			end
			if MatchService:GetPhase() ~= "Playing" then
				error("the match never reached Playing (" .. tostring(MatchService:GetPhase()) .. ")", 0)
			end
			deadline = os.clock() + 30
			while not BotService:IsNavReady() and os.clock() < deadline do
				task.wait(0.2)
			end
			task.wait(WARMUP)
			BotService:ResetStats()
			-- sampling
			type Track = { Anchor: Vector3?, Since: number, Reported: boolean }
			local tracks: { [number]: Track } = {}
			local stop = os.clock() + SAMPLE_SECONDS
			while os.clock() < stop do
				task.wait(SAMPLE_INTERVAL)
				local now = os.clock()
				for _, id in bots do
					local info = BotService:GetBotInfo(id)
					local track = tracks[id]
					if track == nil then
						track = { Anchor = nil, Since = now, Reported = false }
						tracks[id] = track
					end
					local feet = if info ~= nil then info.Feet else nil
					if info == nil or not info.Alive or not info.Active or info.Scripted or feet == nil then
						track.Anchor = nil
						track.Reported = false
						continue
					end
					if track.Anchor == nil or (feet - (track.Anchor :: Vector3)).Magnitude > STILL_STUDS then
						track.Anchor = feet
						track.Since = now
						track.Reported = false
						continue
					end
					local still = now - track.Since
					if still > longest then
						longest, longestBot = still, tostring(id)
					end
					if still > STILL_SECONDS and not track.Reported then
						track.Reported = true
						table.insert(
							incidents,
							string.format(
								"bot %d still %.1f s at (%.0f, %.0f, %.0f): mode %s, path %s, searching %s, move %.2f",
								id,
								still,
								feet.X,
								feet.Y,
								feet.Z,
								tostring(info.Mode),
								tostring(info.HasPath),
								tostring(info.Searching),
								tonumber(info.IntentMove) or -1
							)
						)
					end
				end
			end
		end)
		local stats = BotService:GetStats()
		-- cleanup (always)
		pcall(function()
			MatchService:EndMatch("BotProgressLive")
		end)
		local deadline = os.clock() + 15
		while MatchService:GetPhase() ~= "Waiting" and MatchService:GetPhase() ~= "Lobby" and os.clock() < deadline do
			task.wait(0.1)
		end
		pcall(function()
			MatchService:SetEnvironmentOverrides(nil)
			MatchService:SetPhaseDurations(nil)
		end)
		for _, id in bots do
			pcall(function()
				BotService:RemoveBot(id)
			end)
		end
		if not ok then
			t.fail("run failed: " .. tostring(problem))
			return
		end
		print(
			string.format(
				"[BotProgressLive] %d bots, %d s: longest still %.1f s (bot %s), %d incident(s); tick avg %.3f p95 %.3f ms, A* %s expansions",
				#bots,
				SAMPLE_SECONDS,
				longest,
				longestBot,
				#incidents,
				tonumber(stats.Tick.AverageMs) or 0,
				tonumber(stats.Tick.P95Ms) or 0,
				tostring(stats.Tick.PathExpansions)
			)
		)
		if #incidents > 0 then
			t.fail(table.concat(incidents, "\n"))
		end
		-- the guaranteed share keeps the path searches moving
		t.expect((tonumber(stats.Tick.PathExpansions) or 0) > SAMPLE_SECONDS * 30).toBe(true)
	end)
end
