--!strict
--[[
	MusicDirector — match phase -> music track, and the results stingers (pure; INKWAVE @ 53b9aa3
	main.js:482-495 and 808/846):

	  * Playing: the battle track; from the "1 minute left!" callout, in FinalPhase and in overtime the
	    final track; every other phase: silence (nothing plays in the lobby or at playtest start).
	  * Results (team modes, judged by the HUD: turf or team scores): drumroll while the bars race, the
	    reveal hit, then the victory / defeat jingle when the results screen opens (the HUD's
	    JudgeModel timeline, measured from MatchResults). Free-for-all modes (no teams in the results,
	    no judge) get the jingle at once.

	Owner: Chat 19.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)

type MatchResults = MatchTypes.MatchResults

export type Outcome = "Win" | "Lose" | "Draw" | "None"

export type Timing = {
	DrumrollAt: number,
	RevealAt: number,
	ScreenAt: number,
}

export type ScheduledCue = { At: number, Cue: string }

local MusicDirector = {}

local BATTLE = "MusicBattle"
local FINAL = "MusicFinal"

-- Track wanted for a phase (nil = no music).
function MusicDirector.track(phase: any, finalStretch: boolean, overtime: boolean): string?
	if phase == "FinalPhase" then
		return FINAL
	end
	if phase == "Playing" then
		return if finalStretch or overtime then FINAL else BATTLE
	end
	return nil
end

-- The HUD judges every result with two or more teams (JudgeModel.fromResults).
function MusicDirector.hasJudge(results: any): boolean
	if type(results) ~= "table" or type(results.Teams) ~= "table" then
		return false
	end
	local teams = 0
	for _, team in results.Teams do
		if type(team) == "table" and type(team.TeamId) == "number" then
			teams += 1
		end
	end
	return teams >= 2
end

-- The local combatant's outcome ("None" = spectator / not in the results).
function MusicDirector.outcome(results: any, localTeam: number?, localId: number?): Outcome
	if type(results) ~= "table" or type(results.Winner) ~= "table" then
		return "None"
	end
	local participant = false
	local myTeam = localTeam
	if type(results.Combatants) == "table" and localId ~= nil then
		for _, entry in results.Combatants do
			if type(entry) == "table" and entry.CombatantId == localId then
				participant = true
				if type(entry.TeamId) == "number" then
					myTeam = entry.TeamId
				end
			end
		end
	end
	if not participant then
		return "None"
	end
	local winner = results.Winner
	if winner.Kind == "Draw" then
		return "Draw"
	elseif winner.Kind == "Team" then
		return if myTeam ~= nil and myTeam ~= 0 and winner.TeamId == myTeam then "Win" else "Lose"
	elseif winner.Kind == "Combatant" then
		return if winner.CombatantId == localId then "Win" else "Lose"
	end
	return "None"
end

--[[
	Cues to play after MatchResults arrives, as offsets in seconds. The judge part only for judged
	(team) results; the jingle only for participants.
]]
function MusicDirector.resultsCues(results: any, localTeam: number?, localId: number?, timing: Timing): { ScheduledCue }
	local cues: { ScheduledCue } = {}
	local judge = MusicDirector.hasJudge(results)
	if judge then
		table.insert(cues, { At = timing.DrumrollAt, Cue = "JudgeDrumroll" })
		table.insert(cues, { At = timing.RevealAt, Cue = "JudgeReveal" })
	end
	local outcome = MusicDirector.outcome(results, localTeam, localId)
	local jingle = if outcome == "Win" then "Victory" elseif outcome == "Lose" then "Defeat" elseif outcome == "Draw"
		then "DrawJingle"
		else nil
	if jingle ~= nil then
		table.insert(cues, { At = if judge then timing.ScreenAt else 0, Cue = jingle })
	end
	return cues
end

return table.freeze(MusicDirector)
