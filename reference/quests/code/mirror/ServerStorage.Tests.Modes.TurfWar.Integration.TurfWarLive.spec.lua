--!strict
--[[
	Integration (playtest, Server datamodel, run through the DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "TurfWar/Integration" })

	On the LIVE services: ModeService has Turf War registered; a real short Turf War on TestArena
	(MatchService, MapService, TurfGridService, PaintService, DamageService, RespawnService,
	SpawnService) between two real bots from CharacterService:RegisterBot (one per team) applies
	Turf War's respawn and spawn rules (5.5 s delay, 1.6 s spawn protection, TeamBase pads, 18-stud
	drop), counts a real DamageService elimination, is won by the team PaintService painted for, and
	ignores paint that lands after time's up (the score lock).
	The roster is limited to the two bots (MatchService:SetEnvironmentOverrides GetCombatants): the
	Studio player watches, so ProgressionService grants nothing into the Studio profile.
	Eight humans/bots end to end come with Chat 17's bots.
	(Chat 41) Self-diagnosing: one full Integration run judged ~980 team-1 cells this spec never painted. The
	match spec records every PaintService.Painted event it did not cause itself (Kind, CombatantId, OwnerId,
	cells claimed / scoreable, match phase, seconds since the start) and who else is in the world at the
	start; the summary is printed and put into the failure message when the judge disagrees.
	Skipped in Edit mode. Restores every override it sets and removes its bots.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local TestKit = require(script.Parent.Parent.Parent.Parent.Parent.DevTools.TestKit)

local SHORT_PHASES = { Loading = 0.3, Intro = 0.5, Ended = 1.5, Results = 0.6, Resetting = 0.3 }
local DURATION = 20
local PROTECTED = CharacterState.Modifier.SpawnProtected

local function waitFor(predicate: () -> boolean, timeout: number): boolean
	local deadline = os.clock() + timeout
	while not predicate() do
		if os.clock() > deadline then
			return false
		end
		task.wait(0.05)
	end
	return true
end

return function(t: TestKit.Context)
	if
		not RunService:IsRunning()
		or not RunService:IsServer()
		or ServerScriptService.Server:GetAttribute(Keys.BootAttributes.BootState) ~= "Ready"
	then
		t.skip("Turf War integration (needs a playtest: Server datamodel)", function() end)
		return
	end

	local Services = ServerScriptService.Server.Services
	local CharacterService = require(Services.CharacterService) :: any
	local DamageService = require(Services.DamageService) :: any
	local MatchService = require(Services.MatchService) :: any
	local ModeService = require(Services.ModeService) :: any
	local MapService = require(Services.MapService) :: any
	local PaintService = require(Services.PaintService) :: any
	local RespawnService = require(Services.RespawnService) :: any
	local SpawnService = require(Services.SpawnService) :: any
	local TurfGridService = require(Services.TurfGridService) :: any
	local RespawnAdapter = require(Services.RespawnService.Adapter) :: any

	local BotService = require(Services.BotService) :: any

	local bots: { number } = {}
	local connections: { any } = {}
	-- (Chat 41) > 0 while this spec paints itself (paint() and the victim burst of its own splat)
	local ownPaint = 0
	-- (Chat 41) the running watch's summary until the match spec printed it (afterEach prints it otherwise)
	local pendingDiagnosis: (() -> string)? = nil

	local function idle(): boolean
		local phase = MatchService:GetPhase()
		return phase == "Waiting" or phase == "Lobby"
	end

	-- Two real bots are the whole roster of the next match (TeamService balances them 1v1).
	local function enterBots()
		for _, name in { "TurfBotA", "TurfBotB" } do
			table.insert(bots, CharacterService:RegisterBot(name).Id)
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
	end

	-- The bot the match put on team 1 (Alpha) and on team 2 (Bravo).
	local function sides(): (number?, number?)
		local byTeam: { [number]: number } = {}
		for _, id in bots do
			local combatant = CharacterService:GetCombatant(id)
			if combatant ~= nil and MatchService:IsInMatch(id) and byTeam[combatant.TeamId] == nil then
				byTeam[combatant.TeamId] = id
			end
		end
		return byTeam[1], byTeam[2]
	end

	local function captureResults(): { any }
		local ended: { any } = {}
		table.insert(
			connections,
			MatchService.MatchEnded:Connect(function(results: any)
				table.insert(ended, results)
			end)
		)
		return ended
	end

	-- TestArena's scoreable floor faces, largest first.
	local function scoreableFloors(): { any }
		local list = {}
		for _, surface in TurfGridService:GetSurfaces() do
			if surface.Scoreable and surface.Kind == "Floor" then
				table.insert(list, surface)
			end
		end
		table.sort(list, function(a, b)
			return a.SizeU * a.SizeV > b.SizeU * b.SizeV
		end)
		return list
	end

	local function paint(ownerId: number, combatantId: number, surface: any, u: number, v: number, radius: number): number
		local position = surface.Frame:PointToWorldSpace(Vector3.new(surface.SizeU * u, surface.SizeV * v, 0))
		ownPaint += 1
		local ok, result = pcall(function(): any
			return PaintService:Paint(
				{ OwnerId = ownerId, CombatantId = combatantId, Kind = "System" },
				{ Position = position, Radius = radius, Normal = surface.Normal }
			)
		end)
		ownPaint -= 1
		if not ok then
			error(result, 0)
		end
		return result.CellsClaimed
	end

	-- (Chat 41) Who a combatant id is, for the diagnosis.
	local function describe(id: number?): string
		if id == nil then
			return "none"
		end
		local combatant = CharacterService:GetCombatant(id)
		if combatant == nil then
			return string.format("c%d (gone)", id)
		end
		local managed = select(2, pcall(function(): any
			return BotService:IsBot(id)
		end))
		return string.format(
			"c%d %s (%s%s, team %s, paint %s, in match %s)",
			id,
			tostring(combatant.Name),
			tostring(combatant.Kind),
			if managed == true then ", BotService brain" else "",
			tostring(combatant.TeamId),
			tostring(combatant.PaintOwnerId),
			tostring(MatchService:IsInMatch(id))
		)
	end

	type PaintEvent = {
		Kind: string,
		CombatantId: number?,
		OwnerId: number,
		Cells: number,
		Scoreable: number,
		Phase: string,
		T: number,
	}

	--[[
		(Chat 41) Records every PaintService.Painted event this spec did not cause (ownPaint) from now on; the
		returned summarize() groups them by source (Kind, combatant, owner) with cells claimed, scoreable cells,
		the phases and the time span (seconds since the watch started), plus the combatants outside `roster`
		that were in the world when the watch started.
	]]
	local function watchForeignPaint(roster: { number }): () -> string
		local startedAt = os.clock()
		local events: { PaintEvent } = {}
		local inRoster: { [number]: boolean } = {}
		for _, id in roster do
			inRoster[id] = true
		end
		local others: { string } = {}
		for _, combatant in CharacterService:GetCombatants() do
			if not inRoster[combatant.Id] then
				table.insert(others, describe(combatant.Id))
			end
		end
		table.insert(
			connections,
			PaintService.Painted:Connect(function(source: any, result: any)
				if ownPaint > 0 then
					return
				end
				table.insert(events, {
					Kind = tostring(source.Kind),
					CombatantId = source.CombatantId,
					OwnerId = source.OwnerId,
					Cells = result.CellsClaimed or 0,
					Scoreable = result.ScoreableCellsClaimed or 0,
					Phase = tostring(MatchService:GetPhase()),
					T = os.clock() - startedAt,
				})
			end)
		)
		return function(): string
			type Group = { Key: string, Id: number?, Events: number, Cells: number, Scoreable: number, First: number, Last: number, Phases: { [string]: boolean } }
			local groups: { [string]: Group } = {}
			local order: { Group } = {}
			local cells, scoreable = 0, 0
			for _, event in events do
				local key = string.format("%s/c%s/owner %d", event.Kind, tostring(event.CombatantId), event.OwnerId)
				local group = groups[key]
				if group == nil then
					group = { Key = key, Id = event.CombatantId, Events = 0, Cells = 0, Scoreable = 0, First = event.T, Last = event.T, Phases = {} }
					groups[key] = group
					table.insert(order, group)
				end
				group.Events += 1
				group.Cells += event.Cells
				group.Scoreable += event.Scoreable
				group.Last = event.T
				group.Phases[event.Phase] = true
				cells += event.Cells
				scoreable += event.Scoreable
			end
			table.sort(order, function(a: Group, b: Group): boolean
				return a.Cells > b.Cells
			end)
			local lines: { string } = {}
			for index, group in order do
				if index > 6 then
					table.insert(lines, string.format("... %d more sources", #order - 6))
					break
				end
				local phases: { string } = {}
				for phase in group.Phases do
					table.insert(phases, phase)
				end
				table.sort(phases)
				table.insert(
					lines,
					string.format(
						"%s = %s: %d events, %d cells (%d scoreable), t %.1f-%.1f s, %s",
						group.Key,
						describe(group.Id),
						group.Events,
						group.Cells,
						group.Scoreable,
						group.First,
						group.Last,
						table.concat(phases, "/")
					)
				)
			end
			return string.format(
				"foreign paint during the match: %d events, %d cells claimed (%d scoreable)%s; others in the world at the start: %s",
				#events,
				cells,
				scoreable,
				if #lines > 0 then " [" .. table.concat(lines, "; ") .. "]" else "",
				if #others > 0 then table.concat(others, ", ") else "none"
			)
		end
	end

	local function rowsById(results: any): { [number]: any }
		local map: { [number]: any } = {}
		for _, entry in results.Combatants do
			map[entry.CombatantId] = entry
		end
		return map
	end

	t.afterEach(function()
		local diagnose = pendingDiagnosis
		pendingDiagnosis = nil
		if diagnose ~= nil then
			-- the match spec stopped before its judge check: still say who painted
			local ok, text = pcall(diagnose)
			print("[TurfWarLive] (stopped early) " .. (if ok then text else "diagnosis failed: " .. tostring(text)))
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if not idle() then
			MatchService:EndMatch("Integration cleanup")
			waitFor(idle, 10)
		end
		pcall(function()
			MatchService:SetEnvironmentOverrides(nil)
		end)
		pcall(function()
			MatchService:SetPhaseDurations(nil)
		end)
		for _, id in bots do
			CharacterService:UnregisterBot(id)
		end
		table.clear(bots)
	end)

	t.it("ModeService registered Turf War at boot, and TestArena supports it", function()
		local definition = ModeService:Get("TurfWar")
		t.expect(definition).never.toBeNil()
		t.expect(definition).toBe(require(ServerScriptService.Server.Modes.TurfWarMode))
		t.expect(table.isfrozen(definition)).toBe(true)
		t.expect(definition.Duration).toBe(180)
		t.expect(definition.TeamCount).toBe(2)
		t.expect(definition.MaxPlayers).toBe(8)
		t.expect(definition.HideScoreDuringMatch).toBe(true)
		t.expect(definition.UsesTurf).toBe(true)
		local ids: { string } = {}
		for _, mode in ModeService:GetAll() do
			table.insert(ids, mode.Id)
		end
		t.expect(ids).toContain("TurfWar")
		t.expect(MapService:SupportsMode("TestArena", "TurfWar")).toBe(true)
	end)

	t.it("plays a short Turf War on TestArena: live rules, a real splat, the painted team wins, late paint locked out", function()
		t.expect(idle()).toBe(true)
		enterBots()
		local ended = captureResults()
		local phases: { string } = {}
		table.insert(
			connections,
			MatchService.PhaseChanged:Connect(function(phase: string)
				table.insert(phases, phase)
			end)
		)
		MatchService:SetPhaseDurations(SHORT_PHASES)
		local matchId = MatchService:StartMatch({ ModeId = "TurfWar", MapId = "TestArena", Duration = DURATION })
		-- (Chat 41) from the match's own paint reset on: every paint this spec does not make itself
		local foreignPaint = watchForeignPaint(bots)
		pendingDiagnosis = foreignPaint
		t.expect(ReplicatedStorage:GetAttribute(Keys.MatchAttributes.ModeId)).toBe("TurfWar")
		t.expect(MatchService:GetMatchSettings().Duration).toBe(DURATION)
		local alpha, bravo = sides()
		t.expect(alpha).never.toBeNil()
		t.expect(bravo).never.toBeNil()
		local alphaId, bravoId = alpha :: number, bravo :: number
		t.expect(waitFor(function()
			return MatchService:GetPhase() == "Playing"
		end, 5)).toBe(true)

		-- Turf War's rules are what RespawnService and SpawnService apply now.
		t.expect(RespawnService:IsEnabled()).toBe(true)
		t.expect(RespawnService:GetDelay()).toBe(5.5)
		t.expect(RespawnAdapter.spawnProtection(RespawnAdapter.activeMode(ModeService, ReplicatedStorage))).toBe(1.6)
		t.expect(SpawnService:GetRules()).toEqual({ Strategy = "TeamBase", DropHeight = 18 })
		local pad = SpawnService:GetSpawnPad(bravoId)
		t.expect(pad).toBe(SpawnService:GetTeamSpawnPad(2))
		local feet = SpawnService:GetSpawnCFrame(bravoId).Position
		t.expect(feet.Y - MapQuery.getPadTop(pad).Y).toBeCloseTo(18, 0.01)

		-- A real splat: Alpha splats Bravo through DamageService; Bravo respawns after 5.5 s, protected 1.6 s.
		local respawnedAt: number? = nil
		table.insert(
			connections,
			RespawnService.Respawned:Connect(function(combatant: any)
				if combatant.Id == bravoId and respawnedAt == nil then
					respawnedAt = os.clock()
				end
			end)
		)
		t.expect(waitFor(function()
			return DamageService:IsAlive(bravoId) -- spawned by MatchService's Intro SpawnNow
		end, 3)).toBe(true)
		ownPaint += 1 -- the splat's victim burst (Alpha's ink at Bravo) is this spec's own paint
		local killed, killProblem = pcall(DamageService.Kill, DamageService, bravoId, "Weapon", alphaId)
		ownPaint -= 1
		if not killed then
			error(killProblem, 0)
		end
		t.expect(DamageService:IsAlive(bravoId)).toBe(false)
		local respawnAt = RespawnService:GetRespawnTime(bravoId)
		t.expect(respawnAt).never.toBeNil()
		t.expect((respawnAt :: number) - Workspace:GetServerTimeNow()).toBeCloseTo(5.5, 0.3)

		-- Live paint on the largest scoreable floor: a little for Alpha, much more for Bravo.
		local floors = scoreableFloors()
		t.expect(#floors > 0).toBe(true)
		local floor = floors[1]
		local alphaClaimed = paint(1, alphaId, floor, 0.2, 0.15, 6)
		local bravoClaimed = 0
		for _, spot in { { 0.35, 0.5 }, { 0.65, 0.5 }, { 0.5, 0.3 }, { 0.5, 0.72 } } do
			bravoClaimed += paint(2, bravoId, floor, spot[1], spot[2], 10)
		end
		t.expect(alphaClaimed >= 16).toBe(true) -- at least one turf point
		t.expect(bravoClaimed >= 480).toBe(true) -- at least 30 points: an "active" painter
		local live = TurfGridService:GetCoverage()
		t.expect((live.ByOwner[2] or 0) > (live.ByOwner[1] or 0)).toBe(true)

		t.expect(waitFor(function()
			return respawnedAt ~= nil
		end, 8)).toBe(true)
		local protectedFrom = respawnedAt :: number
		t.expect(CharacterService:HasModifier(bravoId, PROTECTED)).toBe(true)
		t.expect(waitFor(function()
			return not CharacterService:HasModifier(bravoId, PROTECTED)
		end, 3)).toBe(true)
		t.expect(os.clock() - protectedFrom).toBeCloseTo(1.6, 0.35)

		t.expect(waitFor(function()
			return MatchService:GetPhase() == "Ended"
		end, DURATION + 5)).toBe(true)
		t.expect(RespawnService:IsEnabled()).toBe(false)
		local frozen = TurfGridService:GetCoverage()
		local alphaPoints = PaintService:GetTurfPoints(alphaId)
		local bravoPoints = PaintService:GetTurfPoints(bravoId)
		-- After time's up Alpha floods the floor: it would win if the count were still open.
		for _, spot in { { 0.5, 0.5 }, { 0.25, 0.25 }, { 0.75, 0.25 }, { 0.25, 0.75 }, { 0.75, 0.75 } } do
			paint(1, alphaId, floor, spot[1], spot[2], 40)
		end
		local flooded = TurfGridService:GetCoverage()
		t.expect((flooded.ByOwner[1] or 0) > (flooded.ByOwner[2] or 0)).toBe(true)
		t.expect(PaintService:GetTurfPoints(alphaId) > alphaPoints).toBe(true)

		t.expect(waitFor(function()
			return #ended > 0
		end, 5)).toBe(true)
		local results = ended[1]
		-- (Chat 41) the diagnosis: printed every run, in the failure message when the judge disagrees
		local diagnosis = string.format(
			"judged team 1 %d vs team 2 %d scoreable cells (this spec claimed %d / %d cells on any face); %s",
			frozen.ByOwner[1] or 0,
			frozen.ByOwner[2] or 0,
			alphaClaimed,
			bravoClaimed,
			foreignPaint()
		)
		print("[TurfWarLive] " .. diagnosis)
		pendingDiagnosis = nil
		local winner = results.Winner
		if type(winner) ~= "table" or winner.TeamId ~= 2 then
			t.fail(string.format("winner %s, expected team 2 (Most turf): %s", tostring(winner and winner.TeamId), diagnosis))
		end
		t.expect(results.MatchId).toBe(matchId)
		t.expect(MatchService:GetLastResults()).toBe(results)
		t.expect(results.ModeId).toBe("TurfWar")
		t.expect(results.MapId).toBe("TestArena")
		t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = 2, Reason = "Most turf" })
		t.expect(results.DurationPlayed).toBeCloseTo(DURATION, 0.5)
		local total = frozen.TotalScoreableCells
		local alphaCells, bravoCells = frozen.ByOwner[1] or 0, frozen.ByOwner[2] or 0
		t.expect(results.Teams).toEqual({
			{ TeamId = 1, Score = alphaCells, TurfFraction = alphaCells / total },
			{ TeamId = 2, Score = bravoCells, TurfFraction = bravoCells / total },
		})
		t.expect(results.ModeData.TotalScoreableCells).toBe(total)
		t.expect(results.ModeData.TeamCells).toEqual({ alphaCells, bravoCells })

		local rows = rowsById(results)
		local alphaRow, bravoRow = rows[alphaId], rows[bravoId]
		t.expect(alphaRow.TeamId).toBe(1)
		t.expect(bravoRow.TeamId).toBe(2)
		-- Personal points were locked at time's up (the flood above is not in them); the victim
		-- burst DamageService painted for the splat is Alpha's.
		t.expect(alphaRow.TurfPoints).toBe(math.floor(alphaPoints + 0.5))
		t.expect(bravoRow.TurfPoints).toBe(math.floor(bravoPoints + 0.5))
		t.expect(bravoRow.Score).toBe(bravoRow.TurfPoints)
		t.expect(alphaRow.Kills).toBe(1)
		t.expect(alphaRow.Deaths).toBe(0)
		t.expect(bravoRow.Kills).toBe(0)
		t.expect(bravoRow.Deaths).toBe(1)
		-- (match end 2026-10-09) the "MVP" medal follows the match-score MVP (results.Showcase.Mvp): Alpha's splat
		-- (100) beats Bravo's painting (match score 0)
		t.expect(results.Showcase and results.Showcase.Mvp).toBe(alphaId)
		t.expect(bravoRow.Medals).toEqual({ "TurfKing", "PurePainter" })
		t.expect(alphaRow.Medals).toEqual({ "MVP", "TopSplatter", "TopInker", "Untouchable" })

		t.expect(waitFor(idle, 10)).toBe(true)
		for _, phase in { "Loading", "Intro", "Playing", "FinalPhase", "Ended", "Results", "Resetting" } do
			t.expect(phases).toContain(phase)
		end
	end)

	t.it("calls a match nobody painted a 0 % draw, also when the host ends it early", function()
		t.expect(idle()).toBe(true)
		enterBots()
		local ended = captureResults()
		MatchService:SetPhaseDurations(SHORT_PHASES)
		MatchService:StartMatch({ ModeId = "TurfWar", MapId = "TestArena", Duration = DURATION })
		t.expect(waitFor(function()
			return MatchService:GetPhase() == "Playing"
		end, 5)).toBe(true)
		t.expect(MatchService:EndMatch("Integration host ended")).toBe(true)
		t.expect(waitFor(function()
			return #ended > 0
		end, 5)).toBe(true)
		local results = ended[1]
		t.expect(results.Winner).toEqual({ Kind = "Draw", Reason = "Tie" })
		t.expect(results.Teams[1].Score).toBe(0)
		t.expect(results.Teams[2].Score).toBe(0)
		t.expect(results.Teams[1].TurfFraction).toBe(0)
		t.expect(results.ModeData.TotalScoreableCells > 0).toBe(true)
		t.expect(waitFor(idle, 10)).toBe(true)
	end)
end
