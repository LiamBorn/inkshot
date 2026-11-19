--!strict
--[[
	QuitModel (Chat 27B) — QUIT MATCH on the pause overlay, pure. The client sends
	RequestLeaveMatch { MatchId } (the MatchId attribute of the match it is quitting); MatchService
	answers with Notify { Kind = "LeftMatch", Data = { MatchId, Ok, Reason? } }. Ok moves the menu
	flow to Menu:Home "benched" until that match is over (MenuFlow LeftMatch); a refusal shows a toast.
	A request with no answer after Timeout seconds is dropped (the player may try again).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)

export type Reply = { MatchId: string?, Ok: boolean, Reason: string? }

local QuitModel = {}

QuitModel.NotifyKind = "LeftMatch"
QuitModel.Timeout = 6
QuitModel.MaxMatchIdLength = 128 -- the RequestLeaveMatch schema's limit (MatchService)

-- Phases in which a match can be quit (Ended / Results: it is over; use MAIN MENU instead).
local QUITTABLE: { [string]: boolean } = { Loading = true, Intro = true, Playing = true, FinalPhase = true }

-- MatchService's refusal reasons (MatchService/LeaveRules) -> what the player reads.
local REASON_TEXT: { [string]: string } = {
	NoMatch = "There's no match to quit",
	MatchOver = "The match is already over",
	WrongMatch = "That match already ended",
	NotParticipant = "You're not playing in this match",
	NoCombatant = "You're not playing in this match",
	InCombat = "You can't leave mid-fight", -- (2026-10-11) the roster policy's QuitCombatLock
	Failed = "Couldn't quit the match — try again",
	Timeout = "The server didn't answer — try again",
}

function QuitModel.canQuit(phase: string?): boolean
	return phase ~= nil and QUITTABLE[phase] == true and MatchPhases.IsInMatch(phase)
end

function QuitModel.reasonText(reason: string?): string
	return if reason ~= nil and REASON_TEXT[reason] ~= nil then REASON_TEXT[reason] else REASON_TEXT.Failed
end

function QuitModel.knownReasons(): { [string]: string }
	return table.clone(REASON_TEXT)
end

-- The LeftMatch answer inside a Notify payload, or nil for any other notification.
function QuitModel.parseReply(payload: any): Reply?
	if type(payload) ~= "table" or payload.Kind ~= QuitModel.NotifyKind or type(payload.Data) ~= "table" then
		return nil
	end
	local data = payload.Data
	return {
		MatchId = if type(data.MatchId) == "string" then data.MatchId else nil,
		Ok = data.Ok == true,
		Reason = if type(data.Reason) == "string" then data.Reason else nil,
	}
end

-- The request payload for `matchId` (the replicated MatchId attribute), or nil when not quittable.
function QuitModel.request(matchId: any, phase: string?): { MatchId: string }?
	if type(matchId) ~= "string" or #matchId == 0 or #matchId > QuitModel.MaxMatchIdLength or not QuitModel.canQuit(phase) then
		return nil
	end
	return { MatchId = matchId }
end

return table.freeze(QuitModel)
