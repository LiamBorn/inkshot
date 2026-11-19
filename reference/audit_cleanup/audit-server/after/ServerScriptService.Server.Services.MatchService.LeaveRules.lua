--!strict
--[[
	LeaveRules (Chat 27B) — who may QUIT MATCH, pure (no services, no clock).

	RequestLeaveMatch { MatchId } (Types/Net.LeaveMatchRequest) is untrusted: the Net validator
	(`validateRequest`) admits exactly one MatchId string (1..128 bytes); `check` then decides from
	server state only:
	  NoMatch        no match is running (Waiting / Lobby / Resetting)
	  MatchOver      the match already ended (Ended / Results): there is nothing to quit
	  WrongMatch     the request names another match (a stale request must never quit the next one)
	  NoCombatant    the player has no combatant yet
	  NotParticipant the combatant is not on this match's roster (a spectator, or it already left)
	  QuitDisabled   (Chat 44) quitting is off for this server's matches (the wave H rotation: a deployed
	                 player leaves a round only by leaving the server; QUIT MATCH + RequestDeploy would
	                 dodge every splat with full health and the stats kept)
	  InCombat       (2026-10-11, the match HUD's Lobby button) the combatant lost health too recently (the roster
	                 policy's QuitCombatLock: the wave H rotation lets a player leave for the lobby, but not to
	                 dodge a splat mid-fight); checked last
	The answer goes back as Notify { Kind = "LeftMatch", Data = { MatchId, Ok, Reason } }.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases) -- (audit 2026-11-12, modular) the phase sets' one owner

local LeaveRules = {}

LeaveRules.NotifyKind = "LeftMatch"
LeaveRules.MaxMatchIdLength = 128

-- Phases a participant may quit from (the match exists and is not over yet): MatchPhases.IsUnderway (audit 2026-11-12, modular).
local OVER: { [string]: boolean } = { Ended = true, Results = true }

LeaveRules.validateRequest = Schema.table({
	MatchId = Schema.string({ minLength = 1, maxLength = LeaveRules.MaxMatchIdLength }),
})

--[[
	(true, nil) when the combatant may leave the running match, else (false, reason).
	`phase` / `currentMatchId` describe the running match, `requestedMatchId` is the client's
	claim, `combatantId` the requester's combatant (nil when it has none) and `isParticipant` the
	roster query for it. (Chat 44) `quitAllowed` false (MatchService's roster policy AllowQuit) refuses
	every request first; nil / true keep the rules above. (2026-10-11) `inCombat` true (hit within the policy's
	QuitCombatLock) refuses a request that passes every other rule.
]]
function LeaveRules.check(
	phase: string?,
	currentMatchId: string?,
	requestedMatchId: string?,
	combatantId: number?,
	isParticipant: boolean,
	quitAllowed: boolean?,
	inCombat: boolean?
): (boolean, string?)
	if quitAllowed == false then
		return false, "QuitDisabled"
	end
	if phase ~= nil and OVER[phase] then
		return false, "MatchOver"
	end
	if not MatchPhases.IsUnderway(phase) or currentMatchId == nil then
		return false, "NoMatch"
	end
	if requestedMatchId ~= currentMatchId then
		return false, "WrongMatch"
	end
	if combatantId == nil then
		return false, "NoCombatant"
	end
	if not isParticipant then
		return false, "NotParticipant"
	end
	if inCombat == true then
		return false, "InCombat"
	end
	return true, nil
end

-- The Notify payload that answers a RequestLeaveMatch.
function LeaveRules.reply(matchId: string?, ok: boolean, reason: string?): { Kind: string, Data: { [string]: any } }
	return {
		Kind = LeaveRules.NotifyKind,
		Data = { MatchId = matchId, Ok = ok, Reason = reason },
	}
end

return table.freeze(LeaveRules)
