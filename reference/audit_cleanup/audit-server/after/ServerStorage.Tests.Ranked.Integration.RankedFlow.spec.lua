--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Ranked/Integration" })

	The real ranked pipeline on the LIVE services with the Studio-only DevRanked playlist (sandbox
	store, NoRewards, bot fill):
	  RequestJoinQueue (Net.Server._Dispatch: rate limit -> schema -> QueueService) -> RankedService
	  check + hold -> RankedFormer (DevRanked bot fill) -> MatchService:StartMatch(Ranked = true,
	  BotFill = true) -> BotService fills the match with real bots -> a real short Turf War (the
	  player's team gets a large painted area so it wins) -> MatchEnded -> ResultResolver ->
	  RankedRecord in the sandbox store -> RankedStatus with LastResult (rank change / placement
	  progress) -> after five placements a placed rank and a ladder entry -> a reconnect inside the
	  grace window (override 1 s) keeps the match, a longer absence is an abandon: loss + queue
	  lockout, and a new ranked search is refused with RankedPenalty; a QUIT MATCH is the same
	  abandon at once, without the grace (Chat 28).
	The Studio player's DataService profile is compared before and after: unchanged (NoRewards,
	ranked data only in the sandbox). Restores every override (match bots leave with the match
	reset) and resets the sandbox. Skipped in Edit mode.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local SHORT_PHASES = { Loading = 0.3, Intro = 0.5, Ended = 1.2, Results = 0.6, Resetting = 0.3 }
local QUEUE = "DevRanked"
local PAINT_SPACING = 10
local PAINT_RADIUS = 7
local MAX_SPLATS = 160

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
	-- (audit 2026-11-13, round 4: Remove Ranked) no ranked queue while ranked is removed
	if RankedConfig.Enabled == false then
		t.skip("Ranked integration (ranked is removed: RankedConfig.Enabled = false)", function() end)
		return
	end
	if
		not RunService:IsRunning()
		or not RunService:IsServer()
		or ServerScriptService.Server:GetAttribute(Keys.BootAttributes.BootState) ~= "Ready"
	then
		t.skip("Ranked integration (needs a playtest: Server datamodel)", function() end)
		return
	end
	local player = Players:GetPlayers()[1]
	if player == nil then
		t.skip("Ranked integration (needs the Studio player in the playtest)", function() end)
		return
	end

	local Services = ServerScriptService.Server.Services
	local CharacterService = require(Services.CharacterService) :: any
	local DataService = require(Services.DataService) :: any
	local MatchService = require(Services.MatchService) :: any
	local PaintService = require(Services.PaintService) :: any
	local QueueService = require(Services.QueueService) :: any
	local RankedService = require(Services.RankedService) :: any
	local SecurityService = require(Services.SecurityService) :: any
	local TurfGridService = require(Services.TurfGridService) :: any

	local userId = player.UserId
	local profileBefore: any = nil

	local function idle(): boolean
		local phase = MatchService:GetPhase()
		return phase == "Waiting" or phase == "Lobby"
	end

	local function profileSnapshot(): any
		local view = DataService:GetView(player)
		if view == nil then
			return nil
		end
		return {
			Level = view.Level,
			Xp = view.Xp,
			Currency = view.Currency,
			Matches = view.Stats.Matches,
			Wins = view.Stats.Wins,
			Kills = view.Stats.Kills,
			TurfInked = view.Stats.TurfInked,
		}
	end

	-- Covers the largest scoreable floors with `ownerId` ink (far more than bots paint in seconds).
	local function paintFor(ownerId: number)
		local floors: { any } = {}
		for _, surface in TurfGridService:GetSurfaces() do
			if surface.Scoreable and surface.Kind == "Floor" then
				table.insert(floors, surface)
			end
		end
		table.sort(floors, function(a, b)
			return a.SizeU * a.SizeV > b.SizeU * b.SizeV
		end)
		assert(#floors > 0, "no scoreable floor")
		local combatantId = player:GetAttribute(Keys.PlayerAttributes.CombatantId)
		local splats = 0
		for index = 1, math.min(3, #floors) do
			local surface = floors[index]
			for u = PAINT_SPACING / 2, surface.SizeU, PAINT_SPACING do
				for v = PAINT_SPACING / 2, surface.SizeV, PAINT_SPACING do
					if splats >= MAX_SPLATS then
						return
					end
					splats += 1
					PaintService:Paint(
						{ OwnerId = ownerId, CombatantId = combatantId, Kind = "System" },
						{ Position = surface.Frame:PointToWorldSpace(Vector3.new(u, v, 0)), Radius = PAINT_RADIUS, Normal = surface.Normal }
					)
				end
			end
		end
	end

	-- Queues through the real Net pipeline and waits until RankedService launched the match.
	local function queueAndStart(): string?
		task.wait(1.05) -- RequestJoinQueue refills at 1 per second
		Net.Server._Dispatch(player, "RequestJoinQueue", { QueueId = QUEUE })
		local ok = waitFor(function()
			RankedService:RunFormationPass()
			return RankedService:GetActiveMatch() ~= nil
		end, 10)
		if not ok then
			local queued = QueueService:GetStatus(userId)
			error(
				string.format(
					"no ranked match formed: searching=%s queue=%s/%s reason=%s block=%s phase=%s",
					tostring(QueueService:IsSearching(userId)),
					tostring(queued.QueueId),
					tostring(queued.State),
					tostring(queued.Reason),
					tostring(RankedService:GetStatus(player).BlockReason),
					tostring(MatchService:GetPhase())
				),
				0
			)
		end
		return RankedService:GetActiveMatch().MatchId
	end

	local function waitPlaying(): boolean
		return waitFor(function()
			local phase = MatchService:GetPhase()
			return phase == "Playing" or phase == "FinalPhase"
		end, 15)
	end

	local function teamOf(): number
		local id = player:GetAttribute(Keys.PlayerAttributes.CombatantId)
		local combatant = if type(id) == "number" then CharacterService:GetCombatant(id) else nil
		return if combatant then combatant.TeamId else 1
	end

	-- One ranked Turf War the player's team wins; returns the player's ranked result.
	local function playWin(): (string?, any)
		local matchId = queueAndStart()
		if matchId == nil then
			return nil, nil
		end
		assert(waitPlaying(), "the ranked match never reached Playing")
		paintFor(teamOf())
		MatchService:EndMatch("Ranked integration")
		local result: any = nil
		waitFor(function()
			result = RankedService:GetLastResult(player)
			return result ~= nil and result.MatchId == matchId
		end, 15)
		waitFor(idle, 15)
		return matchId, result
	end

	t.beforeEach(function()
		local _, level = SecurityService:GetSuspicion(player)
		if table.find(RankedConfig.AntiFarm.ExcludedLevels, level) then
			SecurityService:ResetPlayer(player) -- earlier specs send forged traffic from this player
		end
		if not idle() then
			MatchService:EndMatch("Ranked integration setup")
			waitFor(idle, 15)
		end
		MatchService:SetPhaseDurations(SHORT_PHASES)
		RankedService:SetTestOverrides({ ReconnectGrace = 1, RemakeWindow = 0 })
		RankedService:ResetSandbox()
		waitFor(function()
			return RankedService:GetRecord(userId) ~= nil
		end, 10)
		profileBefore = profileSnapshot()
	end)

	t.afterEach(function()
		pcall(function()
			QueueService:Leave(player)
		end)
		if not idle() then
			MatchService:EndMatch("Ranked integration cleanup")
			waitFor(idle, 15)
		end
		pcall(function()
			MatchService:SetPhaseDurations(nil)
		end)
		RankedService:SetTestOverrides(nil)
		RankedService:ResetSandbox()
	end)

	t.it("runs on the sandbox store with the Studio-only DevRanked playlist", function()
		t.expect(RankedService:IsSandbox()).toBe(true)
		t.expect(RunService:IsStudio()).toBe(true)
		local status = RankedService:GetStatus(player)
		t.expect(status.Loaded).toBe(true)
		t.expect(status.Sandbox).toBe(true)
		t.expect(status.CanQueue).toBe(true)
		t.expect(status.PlacementPlayed).toBe(0)
	end)

	t.it("rates a bot-filled ranked Turf War through the real pipeline and returns the rank change", function()
		local formed: any = nil
		local connection = RankedService.MatchFormed:Connect(function(info: any)
			formed = info
		end)
		local matchId, result = playWin()
		connection:Disconnect()
		t.expect(matchId).never.toBeNil()
		t.expect(formed).never.toBeNil()
		t.expect(formed.Settings.Ranked).toBe(true)
		t.expect(formed.Settings.NoRewards).toBe(true)
		t.expect(formed.Settings.BotFill).toBe(true)
		t.expect(formed.Dev).toBe(true)
		t.expect(RankedService:IsRankedMatch(matchId)).toBe(true)
		t.expect(result).never.toBeNil()
		t.expect(result.Rated).toBe(true)
		t.expect(result.Outcome).toBe("Win")
		t.expect(result.PlacementPlayed).toBe(1)
		t.expect(result.PlacementRequired).toBe(RankedConfig.Placement.Matches)
		t.expect(result.RatingDelta).toBeGreaterThan(0)
		local record = RankedService:LoadRecordAsync(userId)
		t.expect(record).never.toBeNil()
		t.expect(record.Season.Matches).toBe(1)
		t.expect(record.Season.Wins).toBe(1)
		t.expect(table.find(record.RecentMatchIds, matchId)).never.toBeNil()
		-- the Studio profile is untouched (NoRewards; ranked data lives in the sandbox)
		t.expect(profileSnapshot()).toEqual(profileBefore)
	end)

	t.it("places the player after the placement matches and lists them on the ladder", function()
		local last: any = nil
		for _ = 1, RankedConfig.Placement.Matches do
			local _, result = playWin()
			t.expect(result).never.toBeNil()
			last = result
		end
		t.expect(last.JustPlaced).toBe(true)
		t.expect(last.After.Tier).toBeGreaterThan(0)
		local status = RankedService:GetStatus(player)
		t.expect(status.Placed).toBe(true)
		t.expect(status.Rank).toEqual(last.After)
		-- (Chat 28) the visible rank is published on the Player for lobby / scoreboard UI
		local deadline = os.clock() + 2
		while player:GetAttribute(Keys.PlayerAttributes.RankTier) ~= last.After.Tier and os.clock() < deadline do
			task.wait()
		end
		t.expect(player:GetAttribute(Keys.PlayerAttributes.RankTier)).toBe(last.After.Tier)
		t.expect(player:GetAttribute(Keys.PlayerAttributes.RankDivision)).toBe(last.After.Division)
		local board = RankedService:RefreshLeaderboardAsync()
		t.expect(board.Sandbox).toBe(true)
		local found = false
		for _, entry in board.Entries do
			if entry.UserId == userId then
				found = true
				t.expect(entry.Tier).toBe(last.After.Tier)
			end
		end
		t.expect(found).toBe(true)
		t.expect(profileSnapshot()).toEqual(profileBefore)
	end)

	t.it("keeps a player who reconnects in time, rates an abandon with a lockout and refuses the next search", function()
		local abandoned: any = nil
		local connection = RankedService.AbandonApplied:Connect(function(id: number, matchId: string, lockout: number)
			if id == userId then
				abandoned = { MatchId = matchId, Lockout = lockout }
			end
		end)
		local matchId = queueAndStart()
		t.expect(matchId).never.toBeNil()
		t.expect(waitPlaying()).toBe(true)
		-- a reconnect inside the grace window keeps the match (no abandon)
		t.expect(RankedService:SimulateDisconnect(userId)).toBe(true)
		t.expect(RankedService:GetActiveMatch().Presence[userId]).toBe("Disconnected")
		t.expect(RankedService:SimulateReconnect(userId)).toBe(true)
		task.wait(1.6) -- longer than the 1 s grace override
		t.expect(abandoned).toBeNil()
		t.expect(RankedService:GetActiveMatch().Presence[userId]).toBe("Present")
		-- leaving for longer than the grace is an abandon
		t.expect(RankedService:SimulateDisconnect(userId)).toBe(true)
		t.expect(waitFor(function()
			return abandoned ~= nil
		end, 10)).toBe(true)
		connection:Disconnect()
		t.expect(abandoned.MatchId).toBe(matchId)
		t.expect(abandoned.Lockout).toBe(RankedConfig.Abandon.Cooldowns[1])
		local record = RankedService:LoadRecordAsync(userId)
		t.expect(record.Season.Abandons).toBe(1)
		t.expect(record.Season.Losses).toBe(1)
		t.expect(record.Penalty.Until).toBeGreaterThan(os.time())
		local result = RankedService:GetLastResult(player)
		t.expect(result.Abandoned).toBe(true)
		t.expect(result.Outcome).toBe("Loss")
		t.expect(result.PenaltySeconds).toBe(RankedConfig.Abandon.Cooldowns[1])
		local canQueue, reason = RankedService:CanQueue(player)
		t.expect(canQueue).toBe(false)
		t.expect(reason).toBe(RankedConfig.Reasons.Penalty)

		-- the match ends without rating the abandoner twice
		MatchService:EndMatch("Ranked integration")
		t.expect(waitFor(idle, 15)).toBe(true)
		local after = RankedService:LoadRecordAsync(userId)
		t.expect(after.Season.Matches).toBe(1)

		-- a new ranked search is refused with the lockout reason
		task.wait(1.05)
		Net.Server._Dispatch(player, "RequestJoinQueue", { QueueId = QUEUE })
		t.expect(waitFor(function()
			RankedService:RunFormationPass()
			return not QueueService:IsSearching(userId)
		end, 5)).toBe(true)
		t.expect(RankedService:GetActiveMatch()).toBeNil()
		t.expect(RankedService:GetStatus(player).BlockReason).toBe(RankedConfig.Reasons.Penalty)
		-- (Chat 28) refused before the search starts: QueueService:Join itself says why
		local joined, why = QueueService:Join(player, QUEUE)
		t.expect(joined).toBe(false)
		t.expect(why).toBe(RankedConfig.Reasons.Penalty)
		t.expect(QueueService:IsSearching(userId)).toBe(false)
		t.expect(profileSnapshot()).toEqual(profileBefore)
	end)

	-- Chat 28: QUIT MATCH (MatchService.ParticipantLeft, Reason "Quit") is an abandon at once
	t.it("rates a QUIT MATCH as an abandon at once (no reconnect grace) with a lockout", function()
		RankedService:SetTestOverrides({ ReconnectGrace = 120, RemakeWindow = 0 })
		local abandoned: any = nil
		local connection = RankedService.AbandonApplied:Connect(function(id: number, matchId: string, lockout: number)
			if id == userId then
				abandoned = { MatchId = matchId, Lockout = lockout }
			end
		end)
		local matchId = queueAndStart()
		t.expect(matchId).never.toBeNil()
		t.expect(waitPlaying()).toBe(true)
		task.wait(0.1) -- past the (zero) remake window
		local ok, reason = MatchService:LeaveMatch(player, matchId)
		t.expect(ok).toBe(true)
		t.expect(reason).toBeNil()
		t.expect(RankedService:GetActiveMatch().Presence[userId]).toBe("Abandoned")
		-- rated long before the 120 s grace could run out
		t.expect(waitFor(function()
			return abandoned ~= nil
		end, 10)).toBe(true)
		connection:Disconnect()
		t.expect(abandoned.MatchId).toBe(matchId)
		t.expect(abandoned.Lockout).toBe(RankedConfig.Abandon.Cooldowns[1])
		local record = RankedService:LoadRecordAsync(userId)
		t.expect(record.Season.Abandons).toBe(1)
		t.expect(record.Season.Losses).toBe(1)
		local result = RankedService:GetLastResult(player)
		t.expect(result.Abandoned).toBe(true)
		t.expect(result.Outcome).toBe("Loss")
		local canQueue, blocked = RankedService:CanQueue(player)
		t.expect(canQueue).toBe(false)
		t.expect(blocked).toBe(RankedConfig.Reasons.Penalty)
		-- the match ends without rating the quitter twice
		MatchService:EndMatch("Ranked integration")
		t.expect(waitFor(idle, 15)).toBe(true)
		t.expect(RankedService:LoadRecordAsync(userId).Season.Matches).toBe(1)
		t.expect(profileSnapshot()).toEqual(profileBefore)
		-- (integrator, Chat 28 gate) the reset's SpawnNow brings the benched quitter back in the same frame
		-- as the Lobby phase, so the Studio player is still dropping onto the lobby pad here: leave it
		-- landed for the next spec (Security/ExploitSimulations W1 fired mid-drop in full runs)
		t.expect(waitFor(function()
			local id = player:GetAttribute(Keys.PlayerAttributes.CombatantId)
			return type(id) == "number" and CharacterService:GetState(id) == CharacterState.Id.KidGround
		end, 10)).toBe(true)
	end)
end
