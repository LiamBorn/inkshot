--!strict
--[[
	QuestService/QuestGate — which rounds, combatants and result rows count for quests (reference/quests/PLAN.md §4.4,
	CONTRACT.md §3). Pure: QuestService passes what MatchService / CharacterService report; specs pass fakes.

	  QuestGate.liveRound(phase, settings, source, enabled?) -> boolean
	      Playing / FinalPhase (overtime included) of a round whose settings are not NoRewards, whose source
	      RewardPolicy rewards (not "Custom" / "Test") and whose mode is not skipped (the Dummy test mode)
	  QuestGate.resultsCount(results, currentMatchId, currentSettings, currentSource, enabled?) -> boolean
	      MatchEnded results as ProgressionService judges them (RewardPolicy) and not of a skipped mode
	  QuestGate.player(combatant, inMatch, loaded) -> boolean
	      a real player (Kind "Player" with a Player) deployed in the round (inMatch) whose profile is loaded
	  QuestGate.victimCounts(kind, countBots?) -> boolean       players always, bots while QuestConfig.CountBotVictims
	  QuestGate.roundInfo(row, results) -> QuestTracker.RoundInfo
	      a result row as the tracker's round-end input: PlayedSeconds (else the round's DurationPlayed), Left, Win
	      (ProgressionService/Rewards.outcome), ModeId, Kills, Deaths, TurfPoints, Score (the Showcase entry's, else
	      Shared/Modes/MatchScore over the row and Capture the Flag's captures), TopFive (in Showcase.Top), Mvp
	Owner: weekly quests build, server helper, 2026-10-10.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local MatchScore = require(ReplicatedStorage.Shared.Modes.MatchScore)
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local RewardPolicy = require(script.Parent.Parent.ProgressionService.RewardPolicy)
local Rewards = require(script.Parent.Parent.ProgressionService.Rewards)

local QuestGate = {}

-- Modes whose rounds never count (the framework test mode, the rotation's fallback).
QuestGate.SkipModes = table.freeze({ Dummy = true }) :: { [string]: boolean }

local function enabledOr(enabled: boolean?): boolean
	if enabled == nil then
		return QuestConfig.Enabled == true
	end
	return enabled == true
end

function QuestGate.liveRound(phase: string?, settings: any, source: string?, enabled: boolean?): boolean
	if not enabledOr(enabled) or not MatchPhases.IsLive(phase) then
		return false
	end
	if type(settings) ~= "table" or settings.NoRewards == true or QuestGate.SkipModes[settings.ModeId] then
		return false
	end
	return not RewardPolicy.isUnrewardedSource(source)
end

function QuestGate.resultsCount(results: any, currentMatchId: string?, currentSettings: any, currentSource: string?, enabled: boolean?): boolean
	if not enabledOr(enabled) or type(results) ~= "table" or QuestGate.SkipModes[results.ModeId] then
		return false
	end
	if RewardPolicy.isNoRewardsMatch(results, currentMatchId, currentSettings) then
		return false
	end
	return not RewardPolicy.isUnrewardedSource(RewardPolicy.sourceOf(results, currentMatchId, currentSource))
end

function QuestGate.player(combatant: any, inMatch: boolean, loaded: boolean): boolean
	return type(combatant) == "table" and combatant.Kind == "Player" and combatant.Player ~= nil and inMatch and loaded
end

function QuestGate.victimCounts(kind: string?, countBots: boolean?): boolean
	if kind == "Player" then
		return true
	end
	if countBots == nil then
		return QuestConfig.CountBotVictims == true
	end
	return countBots == true
end

-- Capture the Flag's captures per combatant (results.ModeData.Players[i].Captures); empty in other modes.
function QuestGate.capturesOf(modeData: any): { [number]: number }
	local captures: { [number]: number } = {}
	local list = if type(modeData) == "table" then modeData.Players else nil
	if type(list) == "table" then
		for _, entry in list do
			if type(entry) == "table" and type(entry.CombatantId) == "number" and type(entry.Captures) == "number" then
				captures[entry.CombatantId] = entry.Captures
			end
		end
	end
	return captures
end

function QuestGate.roundInfo(row: any, results: any): { [string]: any }
	local id = row.CombatantId
	local showcase = if type(results.Showcase) == "table" then results.Showcase else {}
	local entry: any = nil
	for _, candidate in (if type(showcase.Top) == "table" then showcase.Top else {}) do
		if type(candidate) == "table" and candidate.CombatantId == id then
			entry = candidate
			break
		end
	end
	local score = if entry ~= nil and type(entry.Score) == "number"
		then entry.Score
		else MatchScore.score({
			Kills = row.Kills,
			Assists = row.Assists,
			Deaths = row.Deaths,
			Captures = QuestGate.capturesOf(results.ModeData)[id] or 0,
		})
	return {
		PlayedSeconds = if type(row.PlayedSeconds) == "number" then row.PlayedSeconds else results.DurationPlayed,
		Left = row.Left == true,
		Win = Rewards.outcome(row, results.Winner) == "Win",
		ModeId = results.ModeId,
		Kills = row.Kills,
		Deaths = row.Deaths,
		TurfPoints = row.TurfPoints,
		Score = score,
		TopFive = entry ~= nil,
		Mvp = showcase.Mvp ~= nil and showcase.Mvp == id,
	}
end

return table.freeze(QuestGate)
