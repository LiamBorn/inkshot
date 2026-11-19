--!strict
--[[
	MusicDirector — match phase -> music track (pure; INKWAVE @ 53b9aa3 main.js:482-495 and 808/846):

	  * Playing: the battle track; from the "1 minute left!" callout, in FinalPhase and in overtime the
	    final track; every other phase: silence (nothing plays in the lobby or at playtest start).
	  * (Chat 39, wave H) A player who is NOT deployed (Player attribute Deployed == false: the rotation's
	    lobby) hears the calm lobby track whatever the running round does (no battle / final track, no
	    stop at TIME'S UP); only the round's end (Ended / Results: the round-end sequence) is silent for
	    everyone. trackFor(phase, finalStretch, overtime, inLobby) is the rule; track() the round's.
	  * (Chat 43) The results stingers are no longer scheduled from here: the HUD's round-end sequence
	    (UIController MatchHud/RoundEnd on Models/ResultsTimeline) plays the drumroll, the reveal hit and the
	    jingle from the frames that show those beats. outcome() stays the rule for who gets a jingle
	    (players in the results: Win / Lose / Draw; anyone else: None), the same as ResultsBoard's title.

	Owner: Chat 19 (round-end change: Chat 43).
]]

export type Outcome = "Win" | "Lose" | "Draw" | "None"

local MusicDirector = {}

local BATTLE = "MusicBattle"
local FINAL = "MusicFinal"
local LOBBY = "MusicLobby"

MusicDirector.LobbyTrack = LOBBY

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

-- (Chat 39) The track for this client: the lobby's own calm track while not deployed (except during the
-- round's end: Ended / Results keep silence for the round-end sequence), else the round's track.
function MusicDirector.trackFor(phase: any, finalStretch: boolean, overtime: boolean, inLobby: boolean): string?
	if inLobby and phase ~= "Ended" and phase ~= "Results" then
		return LOBBY
	end
	return MusicDirector.track(phase, finalStretch, overtime)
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

return table.freeze(MusicDirector)
