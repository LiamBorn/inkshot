--!strict
--[[
	QuestService — the weekly quests on the server (reference/quests/PLAN.md §4, CONTRACT.md §2-§5): every real
	player gets QuestConfig.SlotsPerWeek quests a week (Shared/Quests/QuestDraw), progress counts from server events
	only, and a quest pays its reward the moment it completes. The client sends nothing about quests.

	Public API (CONTRACT.md §3):
	  Completed: Signal<(Player, number, Slot)>   once per paid completion (slot index, a copy of the stored slot)
	  :GetQuests(player) -> { Week, ResetsAt, Slots, LastWeek }?   a copy
	  :Feed(player, event) -> ()                  count one QuestMatch event now (tests, admin; no round checks)
	  :SetProgress(player, index, progress) -> (ok, why?)   clamps; reaching the target completes and pays
	  :Complete(player, index) / :Reroll(player, index) / :Redraw(player) -> (ok, why?)
	  :SetClock(fn?)                               tests / dev; nil = os.time
	Additive: :Ensure(player) -> (ok, why?), :GetTracker() (specs), :DevCommand(options) (Studio DevBridge "Quests").
	(2026-11-04, Missions build, ms-systems) Events: Signal<(Player, { QuestEvent })> fires for every batch the tracker counts
	(QuestTracker deps.OnEvents: live events, damage flushes, the round end and the round's coins, after every check here):
	MissionsService counts the daily missions from the same events.
	(InkShot Inventory build, helper S, 2026-10-13) :RerollWith(player, index, pay) -> (ok, why?): the Quest Reroll
	consumable (ConsumableService): a different quest in an unfinished slot and pay(profile) in the same write
	(QuestTracker.RerollWith). A completion also gives the slot's consumable (QuestTracker, ConsumableConfig.QuestRewards)
	and the QuestComplete Notify then carries it as Data.Item.

	The rules live in QuestService/QuestTracker (profile writes, the draw, the payout, the round-end rules),
	QuestService/QuestFeats (splats -> events) and QuestService/QuestGate (which rounds, players and rows count).
	This module wires them to the game:
	  * Draw: DataService.ProfileLoaded (Ensure); the weekly reset while online: a timer to QuestWeek.resetsAt plus a
	    QuestConfig.SafetyTickSeconds loop (Ensure for everyone loaded). The draw's context: the profile's owned
	    items, the modes of RotationConfig.Maps and whether one of those maps has jump pads (Shared/Movement/JumpPads).
	  * Live counting only for a real player deployed in the round (MatchService:IsInMatch) while the phase is
	    Playing / FinalPhase, never in a round RewardPolicy skips (NoRewards, Custom / Test sources) or the Dummy
	    mode: DamageService.Eliminated (QuestFeats: Splat / DoubleSplat / Dominating / Revenge / Assist; bot victims
	    while QuestConfig.CountBotVictims), DamageService.Damaged (HP removed from someone else, summed and written
	    every DamageFlushSeconds), SpecialService.Activated, SuperJumpService.Landed, ObjectiveService.ObjectiveEvent
	    (FlagCaptured) and MovementValidationService.Launched (jump pads).
	  * Round end: MatchService.MatchEnded, each row still in the round (Left = false) of a real player: RoundPlayed,
	    Win (Rewards.outcome, ModeId), PositiveRound, Turf, Score (Shared/Modes/MatchScore, as the match-end show),
	    TopFive / Mvp (results.Showcase); ProgressionService.Granted: Coins. QuestTracker applies MinRoundSeconds.
	  * Leavers: MatchService.ParticipantLeft (quit / disconnect) and DataService.ProfileReleasing (the leave save is
	    next, whatever order PlayerRemoving handlers run in) count Turf and Score from the stats so far (once per
	    match and combatant) and flush the pending damage before the profile is released.
	  * Round scope: QuestTracker keeps each player's per-slot round value; MatchStarted starts them again.
	  * Completion (QuestTracker, one DataService:Update): Progress = Target, DoneAt, Paid, Currency; then
	    RequestSave, Completed:Fire and Net.Server.FireAll("Notify", { Kind = "QuestComplete", ... }) (CONTRACT.md §4).
	  * (admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §11 D6 A) A player who used an admin
	    power in the round (AdminService.Powers.UsedThisRound, RewardPolicy.isAdminRound) gets no quest progress from it:
	    no live events, damage, round end, leaver count or round coins while that holds.
	Owner: weekly quests build, server helper, 2026-10-10.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local JumpPads = require(ReplicatedStorage.Shared.Movement.JumpPads)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local MatchScore = require(ReplicatedStorage.Shared.Modes.MatchScore)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local PlayerUtil = require(ReplicatedStorage.Shared.Utilities.PlayerUtil)
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local QuestDraw = require(ReplicatedStorage.Shared.Quests.QuestDraw)
local QuestMatch = require(ReplicatedStorage.Shared.Quests.QuestMatch)
local QuestWeek = require(ReplicatedStorage.Shared.Quests.QuestWeek)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local CharacterService = require(script.Parent.CharacterService)
local DamageService = require(script.Parent.DamageService)
local DataService = require(script.Parent.DataService)
local MatchService = require(script.Parent.MatchService)
local MovementValidationService = require(script.Parent.MovementValidationService)
local ObjectiveService = require(script.Parent.ObjectiveService)
local ProgressionService = require(script.Parent.ProgressionService)
local SpecialService = require(script.Parent.SpecialService)
local SuperJumpService = require(script.Parent.SuperJumpService)
local RewardPolicy = require(script.Parent.ProgressionService.RewardPolicy)
-- (admin dashboard 2026-10-14) D6 A: no quest progress for admins who used a power this round
local Powers = require(script.Parent.AdminService.Powers)

local QuestFeats = require(script.QuestFeats)
local QuestGate = require(script.QuestGate)
local QuestTracker = require(script.QuestTracker)

type Slot = QuestDraw.Slot
type QuestEvent = QuestMatch.QuestEvent

local log = Log.new("QuestService")

local PLAYER_ATTRIBUTES = Keys.PlayerAttributes
local SKIP_MODES = QuestGate.SkipModes

local QuestService = {
	Name = "QuestService",
	Dependencies = {
		"DataService",
		"MatchService",
		"ProgressionService",
		"CharacterService",
		"DamageService",
		"SpecialService",
		"SuperJumpService",
		"ObjectiveService",
		"MovementValidationService",
	},
	-- Fired once per paid completion: (player, slot index, a copy of the stored slot).
	Completed = Signal.new() :: Signal.Signal<Player, number, Slot>,
	-- (2026-11-04, Missions build) every batch of quest events the tracker counts: (player, { QuestEvent })
	Events = Signal.new() :: Signal.Signal<Player, { QuestEvent }>,
}

local clock: () -> number = os.time
local tracker: QuestTracker.Tracker = nil :: any
local feats = QuestFeats.new()
local connections: { any } = {}
local running = false
local scheduleGeneration = 0
local rotationCache: QuestTracker.Rotation? = nil
local roundEndDone: { [string]: boolean } = {} -- "<MatchId>:<CombatantId>" already counted at the end / on leave
local deployedAt: { [Player]: number } = {} -- os.clock() a player was last seen deploying (leavers' play time)
-- UserId -> Player until the leave is handled (ParticipantLeft may run after the Player left Players)
local playersById: { [number]: Player } = {}
-- (audit 2026-11-13, Lows: server_meta#43) each player's Deployed watch, kept per player and disconnected when they
-- leave (it was kept in `connections` until Stop: one more per joining player, for the life of the server)
local deployedWatch: { [Player]: RBXScriptConnection } = {}

------------------------------------------------------------------------------------------------
-- Context and checks
------------------------------------------------------------------------------------------------

-- The modes the rotation hosts and whether one of its maps has jump pads (read once; maps do not change).
local function rotation(): QuestTracker.Rotation
	local cached = rotationCache
	if cached ~= nil then
		return cached
	end
	local modes: { [string]: boolean } = {}
	local pads = false
	local found = 0
	local maps = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
	for _, entry in RotationConfig.Maps do
		for _, modeId in entry.Modes do
			modes[modeId] = true
		end
		local map = if maps ~= nil then maps:FindFirstChild(entry.MapId) else nil
		if map ~= nil then
			found += 1
			if not pads then
				local ok, list = pcall(JumpPads.Collect, map)
				pads = ok and #list > 0
			end
		end
	end
	local result: QuestTracker.Rotation = { Modes = modes, JumpPads = pads }
	if pads or found == #RotationConfig.Maps then
		rotationCache = result -- every map was readable (or pads were found): final
	end
	return result
end

-- fn() or nil when it errors (MatchService getters raise before Init).
local function try(fn: () -> any): any
	local ok, value = pcall(fn)
	return if ok then value else nil
end

-- (admin dashboard 2026-10-14, D6 A) `player` used an admin power this round: no quest progress from it.
local function adminRound(player: Player): boolean
	return RewardPolicy.isAdminRound(player, Powers.UsedThisRound)
end

-- The running round counts for quests (QuestGate.liveRound: a live phase, rewards on, a rewarded source, not Dummy).
local function roundCounts(): boolean
	return try(function(): boolean
		return QuestGate.liveRound(MatchService:GetPhase(), MatchService:GetMatchSettings(), MatchService:GetMatchSource())
	end) == true
end

-- The real, loaded player behind a combatant deployed in the running round (QuestGate.player), else nil.
local function deployedPlayer(combatantId: any): Player?
	if type(combatantId) ~= "number" then
		return nil
	end
	local combatant = CharacterService:GetCombatant(combatantId)
	if combatant == nil or combatant.Kind ~= "Player" or combatant.Player == nil then
		return nil
	end
	local player = combatant.Player :: Player
	local inMatch = try(function(): boolean
		return MatchService:IsInMatch(combatantId)
	end) == true
	if not QuestGate.player(combatant, inMatch, DataService:IsLoaded(player)) or adminRound(player) then
		return nil -- (admin dashboard 2026-10-14) adminRound: D6 A
	end
	return player
end

-- A splat of this victim counts: players always, bots while QuestConfig.CountBotVictims (QuestGate.victimCounts).
local function victimCounts(victimId: any): boolean
	local combatant = if type(victimId) == "number" then CharacterService:GetCombatant(victimId) else nil
	return QuestGate.victimCounts(if combatant ~= nil then combatant.Kind else nil)
end

-- The player's combatant id while deployed in the round (the Notify's CombatantId), else nil (lobby).
local function deployedIdOf(player: Player): number?
	local id = player:GetAttribute(PLAYER_ATTRIBUTES.CombatantId)
	if type(id) ~= "number" then
		return nil
	end
	local inMatch = try(function(): boolean
		return MatchService:IsInMatch(id)
	end) == true
	if inMatch or player:GetAttribute(PLAYER_ATTRIBUTES.Deployed) == true then
		return id
	end
	return nil
end

local function feed(player: Player, events: { QuestEvent })
	tracker:Feed(player, events)
end

------------------------------------------------------------------------------------------------
-- Live sources
------------------------------------------------------------------------------------------------

local function onEliminated(event: any)
	if not roundCounts() or type(event) ~= "table" then
		return
	end
	local distance: number? = nil
	local killerId = event.KillerId
	if type(killerId) == "number" and typeof(event.Position) == "Vector3" then
		local position = CharacterService:GetPosition(killerId)
		if position ~= nil then
			distance = (position - event.Position).Magnitude
		end
	end
	for _, credit in feats:Eliminated(event, victimCounts(event.VictimId), distance, os.clock()) do
		local player = deployedPlayer(credit.CombatantId)
		if player ~= nil then
			feed(player, credit.Events)
		end
	end
end

local function onDamaged(request: any, result: any)
	if type(result) ~= "table" or result.Blocked == true or type(result.Applied) ~= "number" or result.Applied <= 0 then
		return
	end
	local attackerId = if type(request) == "table" then request.AttackerId else nil
	if type(attackerId) ~= "number" or attackerId == request.VictimId then
		return
	end
	local attacker = CharacterService:GetCombatant(attackerId)
	if attacker == nil or attacker.Kind ~= "Player" or not roundCounts() or not victimCounts(request.VictimId) then
		return
	end
	local player = deployedPlayer(attackerId)
	if player ~= nil then
		tracker:AddDamage(player, result.Applied)
	end
end

-- One event for a deployed player's combatant (specials, Super Jumps, flags, jump pads).
local function liveEvent(combatantId: any, event: QuestEvent)
	if not roundCounts() then
		return
	end
	local player = deployedPlayer(combatantId)
	if player ~= nil then
		feed(player, { event })
	end
end

local function onObjective(event: any)
	if type(event) ~= "table" or event.Kind ~= "FlagCaptured" or type(event.CombatantId) ~= "number" then
		return
	end
	if roundCounts() then
		feats:Captured(event.CombatantId)
		liveEvent(event.CombatantId, { Source = "FlagCapture" })
	end
end

------------------------------------------------------------------------------------------------
-- Round end and leavers
------------------------------------------------------------------------------------------------

-- The match results count for quests (QuestGate.resultsCount: RewardPolicy as ProgressionService applies it).
local function resultsCount(results: any): boolean
	return try(function(): boolean
		return QuestGate.resultsCount(results, MatchService:GetMatchId(), MatchService:GetMatchSettings(), MatchService:GetMatchSource())
	end) == true
end

local function onMatchEnded(results: any)
	if not resultsCount(results) or type(results.Combatants) ~= "table" then
		return
	end
	for _, row in results.Combatants do
		if type(row) ~= "table" or type(row.CombatantId) ~= "number" or row.Left == true then
			continue -- players who left the server were counted when they left
		end
		local id = row.CombatantId
		local combatant = CharacterService:GetCombatant(id)
		local player = if combatant ~= nil and combatant.Kind == "Player" then combatant.Player else nil
		local key = string.format("%s:%d", tostring(results.MatchId), id)
		if player == nil or roundEndDone[key] or not DataService:IsLoaded(player) or adminRound(player) then
			continue
		end
		roundEndDone[key] = true
		tracker:RoundEnd(player, QuestGate.roundInfo(row, results) :: any)
	end
end

-- (ProgressionService.Granted) the round's coins, by the same rules as the other round-end sources.
local function onGranted(player: Player, grant: any)
	if adminRound(player) then
		return -- (admin dashboard 2026-10-14) D6 A
	end
	if type(grant) ~= "table" or type(grant.Currency) ~= "number" or grant.Currency <= 0 then
		return
	end
	local results: any = try(function(): any
		return MatchService:GetLastResults()
	end)
	if type(results) ~= "table" or results.MatchId ~= grant.MatchId or not resultsCount(results) then
		return
	end
	local id = player:GetAttribute(PLAYER_ATTRIBUTES.CombatantId)
	for _, row in (if type(results.Combatants) == "table" then results.Combatants else {}) do
		if type(row) == "table" and row.CombatantId == id then
			local played = if type(row.PlayedSeconds) == "number" then row.PlayedSeconds else results.DurationPlayed
			tracker:RoundCoins(player, grant.Currency, played, row.Left == true)
			return
		end
	end
end

-- A leaver's play time in this round: since it deployed (Deployed attribute), capped by the round's play time.
local function playedBy(player: Player, elapsed: number?): number
	local since = deployedAt[player]
	local played = if since ~= nil then os.clock() - since else (elapsed or 0)
	if type(elapsed) == "number" then
		played = math.min(played, elapsed)
	end
	return played
end

-- Counts what a leaver did this round (Turf and Score so far), once per match and combatant.
local function countLeaver(player: Player, matchId: string?, combatantId: number, played: number)
	if adminRound(player) then
		return -- (admin dashboard 2026-10-14) D6 A
	end
	local key = string.format("%s:%d", tostring(matchId), combatantId)
	if roundEndDone[key] then
		return
	end
	roundEndDone[key] = true
	local stats: any = try(function(): any
		return {
			Kills = MatchService:GetStat(combatantId, "Kills"),
			Deaths = MatchService:GetStat(combatantId, "Deaths"),
			Assists = MatchService:GetStat(combatantId, "Assists"),
			TurfPoints = MatchService:GetStat(combatantId, "TurfPoints"),
		}
	end) or { Kills = 0, Deaths = 0, Assists = 0, TurfPoints = 0 }
	tracker:RoundEnd(player, {
		PlayedSeconds = played,
		Left = true,
		Kills = stats.Kills,
		Deaths = stats.Deaths,
		TurfPoints = stats.TurfPoints,
		Score = MatchScore.score({
			Kills = stats.Kills,
			Assists = stats.Assists,
			Deaths = stats.Deaths,
			Captures = feats:Captures(combatantId),
		}),
	})
end

local function onParticipantLeft(info: any)
	if type(info) ~= "table" or type(info.UserId) ~= "number" or type(info.CombatantId) ~= "number" then
		return
	end
	if info.NoRewards == true or SKIP_MODES[info.ModeId] or not MatchPhases.IsLive(info.Phase) or QuestConfig.Enabled ~= true then
		return
	end
	local source = try(function(): any
		return if MatchService:GetMatchId() == info.MatchId then MatchService:GetMatchSource() else nil
	end)
	if RewardPolicy.isUnrewardedSource(source) then
		return
	end
	local player = playersById[info.UserId] or Players:GetPlayerByUserId(info.UserId)
	if player == nil or not DataService:IsLoaded(player) then
		return
	end
	tracker:FlushDamage(player)
	countLeaver(player, info.MatchId, info.CombatantId, playedBy(player, info.Elapsed))
end

-- (DataService.ProfileReleasing) the leave save is next: write what is still pending, then forget the player.
local function onProfileReleasing(player: Player)
	tracker:FlushDamage(player)
	local id = player:GetAttribute(PLAYER_ATTRIBUTES.CombatantId)
	if type(id) == "number" and roundCounts() and try(function(): boolean
		return MatchService:IsInMatch(id)
	end) == true then
		countLeaver(player, MatchService:GetMatchId(), id, playedBy(player, nil))
	end
	tracker:Forget(player)
	deployedAt[player] = nil
end

local function onMatchStarted()
	tracker:RoundStarted()
	feats:Reset()
	table.clear(roundEndDone)
	tracker:FlushDamage()
end

local function onPhaseChanged(phase: string, _old: string)
	if phase == "Playing" then
		-- players already deployed when play starts: their time in this round starts now
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			if player:GetAttribute(PLAYER_ATTRIBUTES.Deployed) == true then
				deployedAt[player] = now
			end
		end
	end
end

local function watchPlayer(player: Player)
	playersById[player.UserId] = player
	local function update()
		if player:GetAttribute(PLAYER_ATTRIBUTES.Deployed) == true then
			deployedAt[player] = deployedAt[player] or os.clock()
		else
			deployedAt[player] = nil
		end
	end
	update()
	-- (audit 2026-11-13, Lows: server_meta#43) per player: the leave below (and Stop) disconnects it
	deployedWatch[player] = player:GetAttributeChangedSignal(PLAYER_ATTRIBUTES.Deployed):Connect(update)
end

------------------------------------------------------------------------------------------------
-- Weekly reset
------------------------------------------------------------------------------------------------

local function ensureAll()
	if QuestConfig.Enabled ~= true then
		return
	end
	for _, player in Players:GetPlayers() do
		if DataService:IsLoaded(player) then
			local ok, why = tracker:Ensure(player)
			if not ok and why ~= "NotLoaded" and why ~= "Released" then
				log:Warn("%s (%d): quests not prepared: %s", player.Name, player.UserId, tostring(why))
			end
		end
	end
end

-- A timer to the next reset (one second after it); SetClock schedules again.
local function scheduleReset()
	scheduleGeneration += 1
	local generation = scheduleGeneration
	local now = clock()
	local wait = QuestWeek.resetsAt(QuestWeek.weekOf(now)) - now + 1
	task.delay(math.clamp(wait, 1, 7 * 86400), function()
		if running and generation == scheduleGeneration then
			log:Info("weekly reset: drawing the new week's quests for everyone online")
			ensureAll()
			scheduleReset()
		end
	end)
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function QuestService:Init()
	tracker = QuestTracker.new({
		Data = {
			GetData = function(player: any): any
				return DataService:GetProfileData(player)
			end,
			Update = function(player: any, mutator: (profile: any) -> ()): (boolean, string?)
				return DataService:Update(player, mutator)
			end,
			RequestSave = function(player: any)
				DataService:RequestSave(player)
			end,
		},
		Now = function(): number
			return clock()
		end,
		Rotation = rotation,
		OnCompleted = function(player: any, index: number, slot: Slot, week: number, item: string?)
			log:Info(
				"%s (%d): quest %d complete (%s), +%d %s%s",
				player.Name,
				player.UserId,
				index,
				slot.Text,
				slot.Reward.Amount,
				slot.Reward.Kind,
				if item ~= nil then " + 1 " .. item else ""
			)
			QuestService.Completed:Fire(player, index, slot)
			-- (Inventory build) item: the consumable the completion gave (Data.Item)
			Net.Server.FireAll("Notify", QuestTracker.notifyPayload(player.UserId, deployedIdOf(player), index, slot, week, item))
		end,
		-- (2026-11-04, Missions build) the daily missions count the same events (MissionsService)
		OnEvents = function(player: any, events: { QuestEvent })
			QuestService.Events:Fire(player, events)
		end,
		Log = log,
	})

	local function connect(signal: any, handler: (...any) -> ())
		if type(signal) == "table" and type(signal.Connect) == "function" then
			table.insert(connections, signal:Connect(handler))
		else
			log:Warn("a quest source signal is missing; that source counts nothing")
		end
	end
	connect(DataService.ProfileLoaded, function(player: Player)
		local ok, why = tracker:Ensure(player)
		if not ok and why ~= "Disabled" then
			log:Warn("%s (%d): quests not drawn on load: %s", player.Name, player.UserId, tostring(why))
		end
	end)
	connect((DataService :: any).ProfileReleasing, onProfileReleasing)
	connect(DamageService.Eliminated, onEliminated)
	connect(DamageService.Damaged, onDamaged)
	connect(SpecialService.Activated, function(combatantId: any)
		liveEvent(combatantId, { Source = "Special" })
	end)
	connect(SuperJumpService.Landed, function(combatantId: any)
		liveEvent(combatantId, { Source = "SuperJump" })
	end)
	connect(ObjectiveService.ObjectiveEvent, onObjective)
	connect((MovementValidationService :: any).Launched, function(combatantId: any)
		liveEvent(combatantId, { Source = "JumpPad" })
	end)
	connect(MatchService.MatchStarted, onMatchStarted)
	connect(MatchService.PhaseChanged, onPhaseChanged)
	connect(MatchService.MatchEnded, onMatchEnded)
	connect(MatchService.ParticipantLeft, onParticipantLeft)
	connect((ProgressionService :: any).Granted, onGranted)
	table.insert(connections, PlayerUtil.onPlayerAdded(watchPlayer))
	table.insert(
		connections,
		PlayerUtil.onPlayerRemoving(function(player: Player)
			task.delay(1, function() -- after ParticipantLeft and the leave hook, whatever order they run in
				-- (audit 2026-11-13, Lows: server_meta#43) the player's Deployed watch goes with the rest of their state
				local watch = deployedWatch[player]
				deployedWatch[player] = nil
				if watch ~= nil then
					watch:Disconnect()
				end
				tracker:Forget(player)
				deployedAt[player] = nil
				if playersById[player.UserId] == player then
					playersById[player.UserId] = nil
				end
			end)
		end)
	)
end

function QuestService:Start()
	running = true
	rotation()
	scheduleReset()
	task.spawn(function()
		local sinceSafety = 0
		while running do
			local step = math.max(0.25, QuestConfig.DamageFlushSeconds)
			task.wait(step)
			if not running then
				break
			end
			tracker:FlushDamage()
			sinceSafety += step
			if sinceSafety >= QuestConfig.SafetyTickSeconds then
				sinceSafety = 0
				ensureAll()
			end
		end
	end)
end

function QuestService:Stop()
	-- Server shutdown: the pending damage goes in before DataService saves (Loader stops in reverse order).
	if tracker ~= nil then
		tracker:FlushDamage()
		-- (audit 2026-11-13, Lows: server_meta#15) the running match's leavers are counted here, as on a leave: this unit
		-- stops before DataService:Stop fires ProfileReleasing (this handler is disconnected by then) and before MatchService
		-- ends the match. countLeaver counts a player once per match, so one already counted is skipped
		for _, player in Players:GetPlayers() do
			local ok, problem = pcall(onProfileReleasing, player)
			if not ok then
				log:Warn("%s (%d): leaver count at shutdown failed: %s", player.Name, player.UserId, tostring(problem))
			end
		end
	end
	running = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	-- (audit 2026-11-13, Lows: server_meta#43) and every player's Deployed watch
	for _, watch in deployedWatch do
		watch:Disconnect()
	end
	table.clear(deployedWatch)
end

------------------------------------------------------------------------------------------------
-- Public API (CONTRACT.md §3)
------------------------------------------------------------------------------------------------

function QuestService:GetQuests(player: Player): QuestTracker.QuestsCopy?
	if tracker == nil then
		return nil
	end
	return tracker:Get(player)
end

function QuestService:Feed(player: Player, event: QuestEvent)
	if tracker ~= nil and type(event) == "table" then
		tracker:Feed(player, { event })
	end
end

function QuestService:SetProgress(player: Player, index: number, progress: number): (boolean, string?)
	if tracker == nil then
		return false, "NotReady"
	end
	return tracker:SetProgress(player, index, progress)
end

function QuestService:Complete(player: Player, index: number): (boolean, string?)
	if tracker == nil then
		return false, "NotReady"
	end
	return tracker:Complete(player, index)
end

function QuestService:Reroll(player: Player, index: number): (boolean, string?)
	if tracker == nil then
		return false, "NotReady"
	end
	return tracker:Reroll(player, index)
end

-- (Inventory build) The Quest Reroll consumable: a different quest in the unfinished slot `index` (progress 0) and
-- pay(profile) (ConsumableService takes the consumable; a returned reason cancels it) in the same write.
function QuestService:RerollWith(player: Player, index: number, pay: (profile: any) -> string?): (boolean, string?)
	if tracker == nil then
		return false, "NotReady"
	end
	return tracker:RerollWith(player, index, pay)
end

function QuestService:Redraw(player: Player): (boolean, string?)
	if tracker == nil then
		return false, "NotReady"
	end
	return tracker:Redraw(player)
end

function QuestService:Ensure(player: Player): (boolean, string?)
	if tracker == nil then
		return false, "NotReady"
	end
	return tracker:Ensure(player)
end

-- Tests / dev: the clock every week and completion time comes from (nil = os.time); the reset timer follows it.
function QuestService:SetClock(fn: (() -> number)?)
	if fn ~= nil and type(fn) ~= "function" then
		error("QuestService:SetClock: fn must be a function or nil", 2)
	end
	clock = fn or os.time
	if running then
		scheduleReset()
	end
end

-- Specs / diagnostics.
function QuestService:GetTracker(): QuestTracker.Tracker?
	return tracker
end

--[[
	Studio-only DevBridge "Quests" helper (Bootstrap): DevBridge:Invoke("Quests", { Action, UserId?, Slot?, Value?,
	Event? }). Actions: "Get" (the stored quests), "Ensure", "Feed" (Event = a QuestMatch event), "Set" (Slot, Value),
	"Complete" (Slot), "Reroll" (Slot), "Redraw". UserId defaults to the first player. Returns { Ok, Reason?, Quests? }.
]]
function QuestService:DevCommand(options: any): any
	if not RunService:IsStudio() then
		error("QuestService:DevCommand is Studio-only", 2)
	end
	if tracker == nil then
		return { Ok = false, Reason = "NotReady" }
	end
	local opts: { [string]: any } = if type(options) == "table" then options else {}
	local player = if type(opts.UserId) == "number" then Players:GetPlayerByUserId(opts.UserId) else Players:GetPlayers()[1]
	if player == nil then
		return { Ok = false, Reason = "NoPlayer" }
	end
	if not DataService:IsLoaded(player) then
		return { Ok = false, Reason = "NotLoaded" }
	end
	local action = opts.Action
	local ok, why = true, nil
	if action == "Ensure" then
		ok, why = tracker:Ensure(player)
	elseif action == "Feed" then
		if type(opts.Event) ~= "table" then
			return { Ok = false, Reason = "NoEvent" }
		end
		tracker:Feed(player, { opts.Event })
	elseif action == "Set" then
		ok, why = tracker:SetProgress(player, opts.Slot, opts.Value)
	elseif action == "Complete" then
		ok, why = tracker:Complete(player, opts.Slot)
	elseif action == "Reroll" then
		ok, why = tracker:Reroll(player, opts.Slot)
	elseif action == "Redraw" then
		ok, why = tracker:Redraw(player)
	elseif action ~= nil and action ~= "Get" then
		return { Ok = false, Reason = "UnknownAction" }
	end
	return { Ok = ok, Reason = why, Quests = tracker:Get(player) }
end

return QuestService
