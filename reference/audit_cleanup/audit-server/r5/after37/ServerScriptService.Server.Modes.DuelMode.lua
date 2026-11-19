--!strict
--[[
	DuelMode — Duels 1v1 to 4v4: short rounds without respawns; wiping out the other side wins the
	round; the first side to the round target wins the duel (Documentation/MODE_API.md §6).

	INKWAVE has no duels, so these are standard round-based rules (decisions recorded in
	Documentation/handoffs/15-modes.md):
	  * 1v1 to 4v4 (MatchSettings.TeamSize from the Duels playlists; MaxPlayers 8, (matchmaking 2026-10-20) was 4:
	    Duels3v3 / Duels4v4). The duel clock is
	    5:00; ScoreLimit = rounds to win (default 3: best of 5).
	  * A round starts with every fighter alive and respawns OFF (RespawnRules.Enabled = false).
	    Fighters = the team members alive when it starts; late joiners wait for the next round.
	  * A side with no living fighter left loses the round ("Elimination"). Both sides wiped on the
	    same server step (a trade) = a drawn round ("Trade"). A round that reaches 60 s goes to the
	    side with more living fighters ("Time"), equal = a drawn round. Drawn rounds score nothing.
	  * Between rounds: a 4 s intermission with respawns ON (2 s respawn delay), so the splatted come
	    back at their base; the next round starts once everyone is back (at most 12 s). Survivors are
	    sent back to their base too when the MatchContext offers `RespawnCombatant(id)` (requested
	    from Chat 09); until then they start the next round where they stand.
	  * The first side to the round target wins ("Rounds won"). At time, more round wins ("Most
	    rounds"); a tie goes to sudden-death overtime: the next round win decides ("Sudden death");
	    still tied at the overtime cap = draw ("Tie"). A side left with no members forfeits
	    ("Forfeit").
	  * Round events are announced (Notify "Banner", Data.Id RoundStart / RoundOver). Team scores
	    shown live are round wins.
	  * Results: Teams[i].Score = round wins; Combatants[i].Score = splats of enemies while a round
	    was live; K/D/A from MatchService; whole TurfPoints; INKWAVE medals ranked with
	    Awards.MVP_SPLATS; ModeData = { RoundsToWin, RoundDuration, TeamSize, RoundWins = { a, b },
	    Rounds = { { Round, WinnerTeamId (0 = drawn), Reason, Duration } }, Overtime, ForfeitTeamId }.
	Callbacks never yield and touch the match only through MatchContext.
	Owner: Chat 15.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Awards = require(game:GetService("ServerScriptService").Server.Services.ModeService.Awards) -- (audit 2026-11-13, round 4: shared#37) server only
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)

type MatchContext = Match.MatchContext
type Combatant = Core.Combatant
type EliminationEvent = Combat.EliminationEvent
type WinnerResult = Match.WinnerResult
type MatchResults = Match.MatchResults

export type RoundRecord = {
	Round: number,
	WinnerTeamId: number, -- 0 = drawn round
	Reason: string, -- "Elimination" | "Trade" | "Time"
	Duration: number,
}

export type Judge = {
	RoundWins: { number },
	RoundsToWin: number,
	Overtime: boolean,
	ForfeitTeamId: number?,
}

export type DuelState = {
	Phase: "Idle" | "Live" | "Intermission",
	Round: number,
	RoundStartedAt: number,
	IntermissionStartedAt: number,
	Alive: { [number]: boolean },
	Fighters: { [number]: number }, -- this round's fighters: CombatantId -> TeamId
	WipeCheck: boolean, -- a fighter went down: resolve the round in the next Update (trades)
	RoundWins: { number }, -- index = TeamId
	Rounds: { RoundRecord },
	ForfeitTeamId: number?,
	Judge: Judge?,
}

local MODE_ID = "Duel"
local TEAM_IDS = table.freeze({ 1, 2 })

local RULES = table.freeze({
	Duration = 300, -- the whole duel (5:00)
	RoundsToWin = 3, -- ScoreLimit default: first to 3 round wins (best of 5)
	RoundDuration = 60, -- seconds per round
	Intermission = 4, -- seconds between rounds (respawns on)
	IntermissionMax = 12, -- the next round starts even if someone is not back yet
	RespawnDelay = 2, -- seconds (only matters between rounds)
	MaxPlayers = 8, -- 4v4 ((matchmaking 2026-10-20) was 4: 2v2)
})

local REASON = table.freeze({
	RoundsWon = "Rounds won",
	Time = "Most rounds",
	SuddenDeath = "Sudden death",
	Forfeit = "Forfeit",
	Tie = "Tie",
})

local ROUND_REASON = table.freeze({
	Elimination = "Elimination",
	Trade = "Trade",
	Time = "Time",
})

local catalogEntry = ModeCatalog.Get(MODE_ID)
local log = Log.new("DuelMode")

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function isId(value: any): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value > 0 and value < math.huge
end

local function isTeam(value: any): boolean
	return type(value) == "number" and table.find(TEAM_IDS, value) ~= nil
end

local function stateOf(ctx: MatchContext): DuelState?
	local state = ctx.State
	return if type(state) == "table" then state :: DuelState else nil
end

-- Rounds needed to win the duel (MatchSettings.ScoreLimit or the definition default), >= 1.
local function roundsToWin(ctx: MatchContext): number
	local settings = ctx.Settings
	local limit = if type(settings) == "table" then settings.ScoreLimit else nil
	if type(limit) == "number" and limit == limit and limit >= 1 and limit < math.huge then
		return math.floor(limit)
	end
	return RULES.RoundsToWin
end

local function aliveFighters(state: DuelState, teamId: number): number
	local count = 0
	for id, fighterTeam in state.Fighters do
		if fighterTeam == teamId and state.Alive[id] == true then
			count += 1
		end
	end
	return count
end

-- Everyone on a team is back, or IntermissionMax has passed: (audit 2026-11-13, Lows: server_match#48) then the next
-- round starts even while a side has nobody alive (it waited for one before, so a fighter whose respawn never came
-- stalled the duel); that round plays out under the round rules (a side without fighters loses it by Time).
local function readyForRound(ctx: MatchContext, state: DuelState, waited: number): boolean
	local allAlive = true
	for _, teamId in TEAM_IDS do
		local members = ctx:GetTeamCombatants(teamId)
		local alive = 0
		for _, combatant in members do
			if state.Alive[combatant.Id] == true then
				alive += 1
			else
				allAlive = false
			end
		end
		if #members > 0 and alive == 0 and waited < RULES.IntermissionMax then -- (audit 2026-11-13, Lows: server_match#48)
			return false
		end
	end
	return allAlive or waited >= RULES.IntermissionMax
end

-- Optional MatchContext extension (requested from Chat 09): respawn a living participant at its base.
local function respawnSurvivors(ctx: MatchContext, state: DuelState)
	local respawn = (ctx :: any).RespawnCombatant
	if type(respawn) ~= "function" then
		return
	end
	for id in state.Fighters do
		if state.Alive[id] == true then
			respawn(ctx, id)
		end
	end
end

local function startRound(ctx: MatchContext, state: DuelState)
	state.Round += 1
	state.Phase = "Live"
	state.RoundStartedAt = ctx:GetElapsed()
	state.WipeCheck = false
	state.Fighters = {}
	for _, combatant in ctx:GetCombatants() do
		if isTeam(combatant.TeamId) and state.Alive[combatant.Id] == true then
			state.Fighters[combatant.Id] = combatant.TeamId
		end
	end
	ctx:SetRespawnEnabled(false)
	-- (Chat 28) Duration: the HUD's round clock (DuelModel) counts down from the real round length
	ctx:Announce("Banner", {
		Id = "RoundStart",
		Round = state.Round,
		Text = "ROUND " .. tostring(state.Round),
		Duration = RULES.RoundDuration,
	})
end

local function endRound(ctx: MatchContext, state: DuelState, winnerTeamId: number, reason: string)
	local now = ctx:GetElapsed()
	table.insert(state.Rounds, {
		Round = state.Round,
		WinnerTeamId = winnerTeamId,
		Reason = reason,
		Duration = math.max(0, now - state.RoundStartedAt),
	})
	if winnerTeamId ~= 0 then
		state.RoundWins[winnerTeamId] += 1
		ctx:AddTeamScore(winnerTeamId, 1)
	end
	state.Phase = "Intermission"
	state.IntermissionStartedAt = now
	state.WipeCheck = false
	ctx:SetRespawnEnabled(true)
	respawnSurvivors(ctx, state)
	ctx:Announce("Banner", {
		Id = "RoundOver",
		Round = state.Round,
		WinnerTeamId = winnerTeamId,
		Reason = reason,
		Text = if winnerTeamId == 0 then "ROUND DRAW!" else "ROUND OVER!",
	})
end

local function roundWins(state: DuelState?): { number }
	if state == nil then
		return { 0, 0 }
	end
	return { state.RoundWins[1], state.RoundWins[2] }
end

local function judge(ctx: MatchContext): Judge
	local state = stateOf(ctx)
	return {
		RoundWins = roundWins(state),
		RoundsToWin = roundsToWin(ctx),
		Overtime = ctx:IsOvertime(),
		ForfeitTeamId = if state ~= nil then state.ForfeitTeamId else nil,
	}
end

local function currentJudge(ctx: MatchContext): Judge
	local state = stateOf(ctx)
	if state ~= nil and state.Judge ~= nil then
		return state.Judge
	end
	return judge(ctx)
end

------------------------------------------------------------------------------------------------
-- Definition
------------------------------------------------------------------------------------------------

local DuelMode: Match.ModeDefinition = {
	Id = MODE_ID,
	DisplayName = if catalogEntry then catalogEntry.DisplayName else "Duels",
	Description = if catalogEntry then catalogEntry.Description else "Short rounds of 1v1 to 4v4. Win the rounds, win the duel.",
	TeamType = "Teams",
	TeamCount = #TEAM_IDS,
	MinPlayers = 2, -- a duel needs an opponent
	MaxPlayers = RULES.MaxPlayers,
	Duration = RULES.Duration,
	ScoreLimit = RULES.RoundsToWin,
	FinalPhaseDuration = MatchConfig.DefaultFinalPhaseDuration,
	AllowOvertime = true, -- a tie on rounds at time: the next round win decides
	HideScoreDuringMatch = false,
	UsesTurf = false,
	UsesObjectives = false,
	RespawnRules = {
		Enabled = false, -- no respawn within a round; the mode opens respawns between rounds
		Delay = RULES.RespawnDelay,
		SpawnProtection = PlayerConfig.Respawn.SpawnProtection,
		SuperJumpOnRespawn = false,
	},
	SpawnRules = { Strategy = "TeamBase", DropHeight = PlayerConfig.Respawn.DropHeight },
	WeaponRules = { Mode = "Loadout", AllowSubWeapons = true, AllowSpecials = true },

	CreateState = function(_ctx: MatchContext): any
		local initial: DuelState = {
			Phase = "Idle",
			Round = 0,
			RoundStartedAt = 0,
			IntermissionStartedAt = 0,
			Alive = {},
			Fighters = {},
			WipeCheck = false,
			RoundWins = { 0, 0 },
			Rounds = {},
			ForfeitTeamId = nil,
			Judge = nil,
		}
		return initial
	end,

	-- Everyone was spawned by MatchService in Intro: round 1 starts with the whole roster.
	OnMatchStarted = function(ctx: MatchContext)
		local state = stateOf(ctx)
		if state == nil then
			return
		end
		for _, combatant in ctx:GetCombatants() do
			state.Alive[combatant.Id] = true
		end
		startRound(ctx, state)
	end,

	OnPlayerJoined = function(ctx: MatchContext, combatant: Combatant)
		local state = stateOf(ctx)
		if state ~= nil then
			state.Alive[combatant.Id] = false -- alive once RespawnService has spawned it
		end
	end,

	OnPlayerLeft = function(ctx: MatchContext, combatant: Combatant)
		local state = stateOf(ctx)
		if state == nil then
			return
		end
		state.Alive[combatant.Id] = nil
		if state.Fighters[combatant.Id] ~= nil then
			state.Fighters[combatant.Id] = nil
			state.WipeCheck = true
		end
	end,

	OnPlayerKilled = function(ctx: MatchContext, event: EliminationEvent)
		local state = stateOf(ctx)
		if state == nil or type(event) ~= "table" or not isId(event.VictimId) then
			return
		end
		local victimId = event.VictimId
		state.Alive[victimId] = false
		if state.Phase ~= "Live" then
			return
		end
		if state.Fighters[victimId] ~= nil then
			state.WipeCheck = true
		end
		local killerId = event.KillerId
		if not isId(killerId) or killerId == victimId then
			return
		end
		local killer = ctx:GetCombatant(killerId :: number)
		local victim = ctx:GetCombatant(victimId)
		if killer ~= nil and victim ~= nil and isTeam(killer.TeamId) and killer.TeamId ~= victim.TeamId then
			ctx:AddCombatantScore(killer.Id, 1)
		end
	end,

	OnPlayerRespawned = function(ctx: MatchContext, combatant: Combatant)
		local state = stateOf(ctx)
		if state ~= nil then
			state.Alive[combatant.Id] = true
		end
	end,

	OnObjectiveEvent = function(_ctx: MatchContext, _event: Match.ObjectiveEvent) end,

	Update = function(ctx: MatchContext, _dt: number)
		local state = stateOf(ctx)
		if state == nil then
			return
		end
		local now = ctx:GetElapsed()
		if state.Phase == "Live" then
			local aliveA, aliveB = aliveFighters(state, TEAM_IDS[1]), aliveFighters(state, TEAM_IDS[2])
			if state.WipeCheck then
				state.WipeCheck = false
				if aliveA == 0 and aliveB == 0 then
					endRound(ctx, state, 0, ROUND_REASON.Trade)
				elseif aliveA == 0 then
					endRound(ctx, state, TEAM_IDS[2], ROUND_REASON.Elimination)
				elseif aliveB == 0 then
					endRound(ctx, state, TEAM_IDS[1], ROUND_REASON.Elimination)
				end
			elseif now - state.RoundStartedAt >= RULES.RoundDuration then
				local winner = if aliveA > aliveB then TEAM_IDS[1] elseif aliveB > aliveA then TEAM_IDS[2] else 0
				endRound(ctx, state, winner, ROUND_REASON.Time)
			end
		elseif state.Phase == "Intermission" then
			local target = roundsToWin(ctx)
			if state.RoundWins[1] >= target or state.RoundWins[2] >= target then
				return -- decided: CheckEndCondition ends the duel
			end
			local waited = now - state.IntermissionStartedAt
			if waited >= RULES.Intermission and readyForRound(ctx, state, waited) then
				startRound(ctx, state)
			end
		end
	end,

	CheckEndCondition = function(ctx: MatchContext): string?
		local state = stateOf(ctx)
		if state == nil then
			return nil
		end
		local target = roundsToWin(ctx)
		if state.RoundWins[1] >= target or state.RoundWins[2] >= target then
			return REASON.RoundsWon
		end
		local counts = { #ctx:GetTeamCombatants(TEAM_IDS[1]), #ctx:GetTeamCombatants(TEAM_IDS[2]) }
		if (counts[1] == 0) ~= (counts[2] == 0) then
			state.ForfeitTeamId = if counts[1] == 0 then TEAM_IDS[1] else TEAM_IDS[2]
			return REASON.Forfeit
		end
		if ctx:IsOvertime() and state.RoundWins[1] ~= state.RoundWins[2] then
			return REASON.SuddenDeath
		end
		return nil
	end,

	ShouldEnterOvertime = function(ctx: MatchContext): boolean
		local wins = roundWins(stateOf(ctx))
		return wins[1] == wins[2]
	end,

	DetermineWinner = function(ctx: MatchContext): WinnerResult
		local judged = judge(ctx)
		local state = stateOf(ctx)
		if state ~= nil then
			state.Judge = judged
		end
		local wins = judged.RoundWins
		local winner: WinnerResult
		if judged.ForfeitTeamId ~= nil then
			winner = { Kind = "Team", TeamId = 3 - judged.ForfeitTeamId, Reason = REASON.Forfeit }
		elseif wins[1] == wins[2] then
			winner = { Kind = "Draw", Reason = REASON.Tie }
		else
			local lead = if wins[1] > wins[2] then TEAM_IDS[1] else TEAM_IDS[2]
			local reason = if math.max(wins[1], wins[2]) >= judged.RoundsToWin
				then REASON.RoundsWon
				elseif judged.Overtime then REASON.SuddenDeath
				else REASON.Time
			winner = { Kind = "Team", TeamId = lead, Reason = reason }
		end
		log:Info(
			"match %s on %s: rounds %d-%d after %d round(s) -> %s",
			ctx.MatchId,
			ctx.MapId,
			wins[1],
			wins[2],
			if state ~= nil then #state.Rounds else 0,
			if winner.Kind == "Team" then "team " .. tostring(winner.TeamId) .. " (" .. winner.Reason .. ")" else "draw"
		)
		return winner
	end,

	BuildResults = function(ctx: MatchContext, winner: WinnerResult): MatchResults
		local judged = currentJudge(ctx)
		local state = stateOf(ctx)
		local teams: { Match.TeamResult } = {}
		local teamSize = 0
		for index, teamId in TEAM_IDS do
			local wins = judged.RoundWins[index]
			ctx:SetTeamScore(teamId, wins)
			table.insert(teams, { TeamId = teamId, Score = wins })
			teamSize = math.max(teamSize, #ctx:GetTeamCombatants(teamId))
		end
		local settings = ctx.Settings
		if type(settings) == "table" and type(settings.TeamSize) == "number" then
			teamSize = settings.TeamSize
		end

		local rows = Awards.collectRows(ctx)
		for _, row in rows do
			row.Score = Awards.roundPoints(Awards.count(ctx:GetCombatantScore(row.CombatantId)))
		end
		local medals = Awards.compute(rows, winner, { TeamIds = TEAM_IDS, Mvp = Awards.MVP_SPLATS })
		local combatants: { Match.CombatantResult } = {}
		for _, row in rows do
			local score = row.Score or 0
			ctx:SetCombatantScore(row.CombatantId, score)
			table.insert(combatants, {
				CombatantId = row.CombatantId,
				TeamId = row.TeamId,
				Score = score,
				Kills = row.Kills,
				Deaths = row.Deaths,
				Assists = row.Assists,
				TurfPoints = row.TurfPoints,
				Medals = medals[row.CombatantId] or {},
			})
		end

		local rounds: { { [string]: any } } = {}
		if state ~= nil then
			for _, record in state.Rounds do
				table.insert(rounds, table.clone(record))
			end
		end
		return {
			MatchId = ctx.MatchId,
			ModeId = ctx.ModeId,
			MapId = ctx.MapId,
			DurationPlayed = ctx:GetElapsed(),
			Winner = winner,
			Teams = teams,
			Combatants = combatants,
			ModeData = {
				RoundsToWin = judged.RoundsToWin,
				RoundDuration = RULES.RoundDuration,
				TeamSize = teamSize,
				RoundWins = table.clone(judged.RoundWins),
				Rounds = rounds,
				Overtime = judged.Overtime,
				ForfeitTeamId = judged.ForfeitTeamId,
			},
		}
	end,
}

return DuelMode
