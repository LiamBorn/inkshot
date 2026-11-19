--!strict
--[[
	QuitModel (Chat 27B) — QUIT MATCH on the pause overlay, pure. The client sends
	RequestLeaveMatch { MatchId } (the MatchId attribute of the match it is quitting); MatchService
	answers with Notify { Kind = "LeftMatch", Data = { MatchId, Ok, Reason? } }. Ok moves the menu
	flow to Menu:Home "benched" until that match is over (MenuFlow LeftMatch); a refusal shows a toast.
	A request with no answer after Timeout seconds is dropped (the player may try again).
	(2026-11-10, weapon inspect build, decision D2; reference/weapon_inspect/build/settings/CHANGES.md) The match HUD's
	"L Lobby" pill made way for "V Inspect" and L no longer leaves a match while alive, so the SETTINGS screen has a
	LOBBY button (Screens/SettingsFinal) on the same request. Its rules are here, pure: canLeave (is there a match this
	player can leave: the button shows only then), the button's state (newLeave, pressLeave: one press sends, as the
	pill did, or with `confirm` the first press asks LEAVE? for ArmTime; replyLeave, refuseLeave, stepLeave,
	resetLeave), a copy of the server's rate budget so no request is dropped unanswered, and what the button says
	(leaveLabel; a refusal has no words: the button shakes).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)

export type Reply = { MatchId: string?, Ok: boolean, Reason: string? }

-- (2026-11-10) the SETTINGS screen's LOBBY button (its rules are at the end of this module)
export type LeaveStage = "Idle" | "Armed" | "Sending" | "Left" | "Refused"
export type LeaveTone = "Idle" | "Armed" | "Busy" | "Refused"
export type Leave = {
	Stage: LeaveStage,
	Until: number, -- Armed: the second press's deadline; Sending / Left: the timeout; Refused: when the shake is over
	Reason: string?, -- the last refusal (until the next press)
	Sent: number, -- requests sent so far
	Tokens: number, -- requests left in the server's rate budget at TokensAt
	TokensAt: number?, -- when Tokens was written (nil: nothing spent yet, the whole budget)
}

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

------------------------------------------------------------------------------------------------
-- (2026-11-10, weapon inspect build D2) The SETTINGS screen's LOBBY button
------------------------------------------------------------------------------------------------

QuitModel.ArmTime = 3 -- with `confirm`: seconds LEAVE? waits for the second press (the pause overlay's, Settings' SURE?)
QuitModel.RefusedHold = 0.4 -- seconds a refusal is the button's state (its shake); then it is idle again

-- A copy of the server's token bucket for RequestLeaveMatch (Net's RateLimiter per player: Burst requests, refilling
-- PerSecond; a request over it is dropped WITHOUT an answer), as the HUD row keeps one (MatchHud/Models/LobbyLeave):
-- the button never sends a request the server would drop. RateMargin: seconds of refill kept in hand for the trip.
local definition = (Remotes :: any).RequestLeaveMatch
local limit = if type(definition) == "table" then definition.RateLimit else nil
QuitModel.Burst = if type(limit) == "table" and type(limit.Burst) == "number" then limit.Burst else 2
QuitModel.PerSecond = if type(limit) == "table" and type(limit.PerSecond) == "number" then limit.PerSecond else 0.2
QuitModel.RateMargin = 0.25

-- (2026-11-13, audit client_ui_hud#36) The bucket's rules, ONE copy for the two buttons that send this request (this
-- module's LOBBY button and the match HUD's / death screen's LOBBY row, MatchHud/Models/LobbyLeave): a holder is any
-- table with Tokens / TokensAt (each button's state keeps its own, as before).
export type Budget = { Tokens: number, TokensAt: number? }

-- The rate budget at `now` (refilled since TokensAt, never above Burst).
function QuitModel.budgetAt(budget: Budget, now: number): number
	local at = budget.TokensAt
	if at == nil then
		return QuitModel.Burst
	end
	return math.min(QuitModel.Burst, budget.Tokens + math.max(0, now - at) * QuitModel.PerSecond)
end

-- Spends one request at `now` when the server would take it (RateMargin s of refill kept in hand for the trip); false:
-- it would be dropped unanswered (the caller refuses it "RateLimited" instead).
function QuitModel.trySpend(budget: Budget, now: number): boolean
	local tokens = QuitModel.budgetAt(budget, now)
	if tokens + 1e-9 < 1 + QuitModel.RateMargin * QuitModel.PerSecond then
		return false
	end
	budget.Tokens = tokens - 1
	budget.TokensAt = now
	return true
end

-- A request that never left this client gives its place in the budget back.
function QuitModel.refund(budget: Budget)
	budget.Tokens = math.min(QuitModel.Burst, budget.Tokens + 1)
end

-- Whether the player is in a match they can leave: a running match (its id and a quittable phase, as `request`) that
-- they are in. `deployed` is the rotation's Player attribute (Keys.PlayerAttributes.Deployed): false in the lobby of a
-- lobby server, whose round runs without them; true in the round and on a match server; nil where nothing writes it.
function QuitModel.canLeave(matchId: any, phase: string?, deployed: any): boolean
	return deployed ~= false and QuitModel.request(matchId, phase) ~= nil
end

function QuitModel.newLeave(): Leave
	return { Stage = "Idle", Until = 0, Reason = nil, Sent = 0, Tokens = QuitModel.Burst, TokensAt = nil }
end

-- The request was refused (the server's reason, "Timeout", "RateLimited") or, `unsent`, never left this client (no
-- match any more, the facade busy, Net down): its place in the rate budget comes back.
function QuitModel.refuseLeave(leave: Leave, reason: string?, now: number, unsent: boolean?)
	if unsent and leave.Stage == "Sending" then
		QuitModel.refund(leave) -- (2026-11-13, audit client_ui_hud#36) the shared bucket rules
		leave.Sent -= 1
	end
	leave.Stage = "Refused"
	leave.Reason = reason or "Failed"
	leave.Until = now + QuitModel.RefusedHold
end

-- A press at `now`. One press leaves, as the HUD's Lobby pill did: "Send" (the caller sends the request now, and tells
-- refuseLeave(..., true) if it could not). With `confirm` (the plan's "asks first") the first press only asks, "Arm"
-- (LEAVE? for ArmTime), and a second one in time sends. nil: nothing to do (a request is out, the player is on the
-- way to the lobby, or the rate budget is spent: Refused "RateLimited").
function QuitModel.pressLeave(leave: Leave, now: number, confirm: boolean?): ("Arm" | "Send")?
	local stage = leave.Stage
	if stage == "Sending" or stage == "Left" then
		return nil
	end
	if confirm and not (stage == "Armed" and now <= leave.Until) then
		leave.Stage = "Armed"
		leave.Until = now + QuitModel.ArmTime
		leave.Reason = nil
		return "Arm"
	end
	if not QuitModel.trySpend(leave, now) then -- (2026-11-13, audit client_ui_hud#36) the shared bucket rules
		QuitModel.refuseLeave(leave, "RateLimited", now)
		return nil
	end
	leave.Stage = "Sending"
	leave.Until = now + QuitModel.Timeout
	leave.Reason = nil
	leave.Sent += 1
	return "Send"
end

-- The server's answer (Notify LeftMatch through the facade). Only a request this button sent is answered.
function QuitModel.replyLeave(leave: Leave, ok: boolean, reason: string?, now: number)
	if leave.Stage ~= "Sending" then
		return
	end
	if ok then
		leave.Stage = "Left"
		leave.Reason = nil
		leave.Until = now + QuitModel.Timeout -- the screen closes on it; still up after that, the button comes back
	else
		QuitModel.refuseLeave(leave, reason, now)
	end
end

-- Every frame while the button is up: LEAVE? runs out, a request gets no answer ("Timeout"), a refusal's shake is
-- over. Returns whether the stage changed.
function QuitModel.stepLeave(leave: Leave, now: number): boolean
	local stage = leave.Stage
	if stage == "Idle" or now <= leave.Until then
		return false
	end
	if stage == "Sending" then
		QuitModel.refuseLeave(leave, "Timeout", now)
	else
		leave.Stage = "Idle"
	end
	return true
end

-- The button went away (the screen closed, the match ended). The rate budget stays: it is the player's.
function QuitModel.resetLeave(leave: Leave)
	leave.Stage = "Idle"
	leave.Until = 0
	leave.Reason = nil
end

-- What the button says now, and its tone: Armed / Busy light it red; Refused has no words (the button shakes).
function QuitModel.leaveLabel(leave: Leave): (string, LeaveTone)
	local stage = leave.Stage
	if stage == "Armed" then
		return "LEAVE?", "Armed"
	elseif stage == "Sending" or stage == "Left" then
		return "LEAVING...", "Busy"
	elseif stage == "Refused" then
		return "LOBBY", "Refused"
	end
	return "LOBBY", "Idle"
end

return table.freeze(QuitModel)
