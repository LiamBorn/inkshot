--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge) — Chat 45: bots do not camp the enemy spawn in
	Team Deathmatch (user report 2026-10-04: "the other team comes to my team's spawn and just camps there").
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Bots/Integration/BotSpawnZoneLive" })

	A bots-only NoRewards Team Deathmatch on SpecArena with 2 x RotationConfig.MinTeamSize BotService bots (the
	rotation's fill; the Studio player only watches). After the warm-up the field is inked like late in a round —
	each team's half in its own ink — the picture in which INKWAVE's Turf War goals (enemy ink + progress toward
	the enemy pad) sent every bot into the other half up to the enemy spawn. For SAMPLE_SECONDS every living,
	active bot's feet are sampled: the share of bot-time inside the enemy spawn zone (BotConfig.Tactics
	Deathmatch CampRadius around the enemy pad, horizontal) must stay below MAX_SHARE and no bot may stay inside
	longer than MAX_STAY seconds in a row (a chase may cross its edge, never linger). The bots must still fight:
	at least MIN_SPLATS splats among them.
	Restores everything it sets (match ended, bots removed, MatchService overrides cleared). Skipped in Edit mode.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Support.Live)

local MAP_ID = "SpecArena"
local PER_TEAM = RotationConfig.MinTeamSize
local DEATHMATCH = BotConfig.Tactics.Profiles.Deathmatch
local ZONE = DEATHMATCH.CampRadius
local WARMUP = 4
local SAMPLE_SECONDS = 60
local SAMPLE_INTERVAL = 0.5
local MAX_SHARE = 0.05
local MAX_STAY = DEATHMATCH.MaxLinger + 5
local MIN_SPLATS = 3
local PAINT_EVERY = 3 -- paint at every 3rd nav column in both directions ...
local PAINT_RADIUS = 8 -- ... with splats this large (the nav grid is 4 studs: 12-stud lattice)
local SHORT_PHASES = table.freeze({ Loading = 0.3, Intro = 0.5, Ended = 1.5, Results = 0.6, Resetting = 0.3 })

local function flat(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

return function(t: TestKit.Context)
	local live = RunService:IsRunning()
		and RunService:IsServer()
		and ServerScriptService:FindFirstChild("Server") ~= nil
		and ServerScriptService.Server:GetAttribute("BootState") == "Ready"
	if not live then
		t.skip("bots and the enemy spawn zone (needs a playtest: Server datamodel via the DevBridge)", function() end)
		return
	end
	local services = ServerScriptService.Server.Services
	local BotService = (require :: any)(services.BotService)
	local CharacterService = (require :: any)(services.CharacterService)
	local DamageService = (require :: any)(services.DamageService)
	local MapService = (require :: any)(services.MapService)
	local MatchService = (require :: any)(services.MatchService)
	local PaintService = (require :: any)(services.PaintService)
	local SpawnService = (require :: any)(services.SpawnService)
	if not MapService:HasMap(MAP_ID) then
		t.skip("bots and the enemy spawn zone (no " .. MAP_ID .. " in this place)", function() end)
		return
	end

	t.it("keeps a rotation-size bots-only Team Deathmatch out of the enemy spawn zone (late-round ink)", function()
		local scale = Live.LoadScale()
		local unclean = Live.Clean(Live.Services(), scale)
		if unclean ~= nil then
			t.fail("clean start: " .. unclean)
			return
		end
		local bots: { number } = {}
		local isBot: { [number]: boolean } = {}
		local connections: { any } = {}
		local samples, inside = 0, 0
		local longest, longestBot = 0, "-"
		local splats, painted = 0, 0
		local stays: { string } = {}
		local ok, problem = pcall(function()
			MatchService:SetPhaseDurations(SHORT_PHASES)
			for index = 1, PER_TEAM * 2 do
				local id = BotService:SpawnBot(if index % 2 == 0 then 2 else 1, "Fresh")
				table.insert(bots, id)
				isBot[id] = true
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
			MatchService:StartMatch({
				ModeId = "TeamDeathmatch",
				MapId = MAP_ID,
				Duration = WARMUP + SAMPLE_SECONDS + 60,
				NoRewards = true,
			})
			if not Live.WaitFor(function()
				return MatchService:GetPhase() == "Playing"
			end, 40 * scale) then
				error("the match never reached Playing (" .. tostring(MatchService:GetPhase()) .. ")", 0)
			end
			if not Live.WaitFor(function()
				return BotService:IsNavReady()
			end, 30 * scale, 0.2) then
				error("no nav graph for " .. MAP_ID, 0)
			end
			table.insert(connections, DamageService.Eliminated:Connect(function(event: any)
				if isBot[event.VictimId] then
					splats += 1
				end
			end))
			task.wait(WARMUP)

			-- The pads, and every team's paint owner (its bots').
			local pads: { [number]: Vector3 } = {}
			for teamId = 1, 2 do
				local pad = SpawnService:GetTeamSpawnPad(teamId)
				if pad == nil then
					error("no spawn pad for team " .. teamId, 0)
				end
				pads[teamId] = MapQuery.getPadTop(pad)
			end
			local owners: { [number]: number } = {}
			for _, id in bots do
				local combatant = CharacterService:GetCombatant(id)
				if combatant ~= nil and combatant.TeamId ~= 0 then
					owners[combatant.TeamId] = combatant.PaintOwnerId
				end
			end
			if owners[1] == nil or owners[2] == nil then
				error("both teams need bots (" .. tostring(owners[1]) .. ", " .. tostring(owners[2]) .. ")", 0)
			end
			-- Late-round ink: every walkable spot in the ink of the team whose pad is nearer.
			local graph = BotService:GetNavGraph()
			for _, node in graph.ValidIds do
				if graph.I[node] % PAINT_EVERY ~= 0 or graph.J[node] % PAINT_EVERY ~= 0 then
					continue
				end
				local position = Vector3.new(graph.X[node], graph.Y[node], graph.Z[node])
				local team = if flat(position, pads[1]) < flat(position, pads[2]) then 1 else 2
				PaintService:Paint(
					{ OwnerId = owners[team], Kind = "System" },
					{ Position = position + Vector3.new(0, 0.1, 0), Radius = PAINT_RADIUS, Normal = Vector3.yAxis }
				)
				painted += 1
			end
			BotService:ResetStats()

			type Track = { Since: number? }
			local tracks: { [number]: Track } = {}
			local stop = os.clock() + SAMPLE_SECONDS
			while os.clock() < stop do
				task.wait(SAMPLE_INTERVAL)
				local now = os.clock()
				for _, id in bots do
					local info = BotService:GetBotInfo(id)
					local combatant = CharacterService:GetCombatant(id)
					local track = tracks[id]
					if track == nil then
						track = { Since = nil }
						tracks[id] = track
					end
					local feet = if info ~= nil then info.Feet else nil
					if info == nil or combatant == nil or not info.Alive or not info.Active or info.Scripted or feet == nil then
						track.Since = nil
						continue
					end
					local enemyPad: Vector3? = pads[3 - combatant.TeamId]
					if enemyPad == nil then
						continue
					end
					samples += 1
					if flat(feet, enemyPad) < ZONE then
						inside += 1
						track.Since = track.Since or now
						local stay = now - (track.Since :: number)
						if stay > longest then
							longest, longestBot = stay, tostring(id)
						end
						if stay > MAX_STAY and #stays < 6 then
							table.insert(stays, string.format("bot %d: %.1f s inside, %s", id, stay, Live.Describe(Live.Services(), id)))
							track.Since = now -- report a long stay once per MAX_STAY
						end
					else
						track.Since = nil
					end
				end
			end
		end)
		local stats = BotService:GetStats()
		-- cleanup (always)
		for _, connection in connections do
			connection:Disconnect()
		end
		pcall(function()
			MatchService:EndMatch("BotSpawnZoneLive")
		end)
		Live.WaitFor(function()
			return Live.Idle(Live.Services())
		end, 15 * scale)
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
		local share = inside / math.max(samples, 1)
		print(
			string.format(
				"[BotSpawnZoneLive] %d bots, %d s, %d splats painted: enemy spawn zone (%d studs) %.1f %% of %d bot samples, longest stay %.1f s (bot %s); %d splats; tick avg %.3f p95 %.3f ms",
				#bots,
				SAMPLE_SECONDS,
				painted,
				ZONE,
				share * 100,
				samples,
				longest,
				longestBot,
				splats,
				tonumber(stats.Tick.AverageMs) or 0,
				tonumber(stats.Tick.P95Ms) or 0
			)
		)
		t.expect(samples > SAMPLE_SECONDS).toBe(true)
		if share > MAX_SHARE then
			t.fail(string.format("%.1f %% of the bot-time inside the enemy spawn zone (max %.0f %%)", share * 100, MAX_SHARE * 100))
		end
		if #stays > 0 then
			t.fail("bots lingered in the enemy spawn zone:\n" .. table.concat(stays, "\n"))
		end
		t.expect(splats >= MIN_SPLATS).toBe(true)
	end)
end
