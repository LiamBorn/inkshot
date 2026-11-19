--!strict
--[[
	LobbyLeave — the match HUD's "Lobby [L]" row (2026-10-11, user request: "Right above the Settings button on the
	right of the screen make a Lobby button allowing the user to teleport to the lobby"). Pure: no Instances.

	L (or a click on the row) once arms it: "Leave?" for ConfirmTime seconds; L again sends RequestLeaveMatch
	{ MatchId } (Menus' QuitModel builds the payload); MatchService answers with Notify LeftMatch. Ok: the rotation
	takes the player to the lobby (RotationMachine.HandleParticipantLeft: Deployed = false, the lobby comes back) and
	the row reads "Leaving..." until the HUD goes. Refused: "In combat" (InCombat: hit within the rotation policy's
	QuitCombatLock) or "Can't now" (anything else) for RefusedHold seconds. No answer after QuitModel.Timeout: "Can't
	now".

		LobbyLeave.new() -> Model
		model:Press(now, matchId, phase) -> request?   -- the payload to send, or nil (armed / busy / refused)
		model:Reply(reply, now)                         -- QuitModel.parseReply of a Notify
		model:Step(now)                                 -- every frame: timeouts
		model:Reset()                                   -- the row went away (HUD hidden, a new match)
		LobbyLeave.label(model) -> (text, tone)         -- tone "Idle" | "Armed" | "Busy" | "Refused"
]]

local QuitModel = require(script.Parent.Parent.Parent.Menus.Model.QuitModel)

export type Stage = "Idle" | "Armed" | "Sending" | "Left" | "Refused"
export type Tone = "Idle" | "Armed" | "Busy" | "Refused"

export type Model = {
	Stage: Stage,
	Until: number, -- Armed: the confirm window's end; Sending: the timeout; Refused: when the message goes
	MatchId: string?, -- the match the request named
	Reason: string?, -- the last refusal
	Sent: number, -- requests sent so far (Inspect)
	Press: (self: Model, now: number, matchId: any, phase: string?) -> { MatchId: string }?,
	Reply: (self: Model, reply: QuitModel.Reply, now: number) -> (),
	Step: (self: Model, now: number) -> (),
	Reset: (self: Model) -> (),
}

local LobbyLeave = {}

LobbyLeave.ConfirmTime = 3 -- seconds the "Leave?" confirm waits for the second press
LobbyLeave.RefusedHold = 2 -- seconds a refusal stays on the row
LobbyLeave.Timeout = QuitModel.Timeout

local IDLE_TEXT = "Lobby"

local function refuse(self: Model, reason: string, now: number)
	self.Stage = "Refused"
	self.Reason = reason
	self.Until = now + LobbyLeave.RefusedHold
end

local function press(self: Model, now: number, matchId: any, phase: string?): { MatchId: string }?
	local stage = self.Stage
	if stage == "Sending" or stage == "Left" then
		return nil
	end
	if stage ~= "Armed" or now > self.Until then
		self.Stage = "Armed"
		self.Until = now + LobbyLeave.ConfirmTime
		self.Reason = nil
		return nil
	end
	local request = QuitModel.request(matchId, phase)
	if request == nil then
		refuse(self, "NoMatch", now)
		return nil
	end
	self.Stage = "Sending"
	self.Until = now + LobbyLeave.Timeout
	self.MatchId = request.MatchId
	self.Sent += 1
	return request
end

local function reply(self: Model, answer: QuitModel.Reply, now: number)
	if self.Stage ~= "Sending" then
		return -- an answer to a request this row did not send (or one that timed out)
	end
	if answer.MatchId ~= nil and answer.MatchId ~= self.MatchId then
		return
	end
	if answer.Ok then
		self.Stage = "Left"
		self.Reason = nil
	else
		refuse(self, answer.Reason or "Failed", now)
	end
end

local function step(self: Model, now: number)
	local stage = self.Stage
	if stage == "Armed" and now > self.Until then
		self.Stage = "Idle"
	elseif stage == "Sending" and now > self.Until then
		refuse(self, "Timeout", now)
	elseif stage == "Refused" and now > self.Until then
		self.Stage = "Idle"
	end
end

local function reset(self: Model)
	self.Stage = "Idle"
	self.Until = 0
	self.MatchId = nil
	self.Reason = nil
end

-- What the row says now: its label and tone (the screen colours Armed yellow, Refused red).
function LobbyLeave.label(model: Model): (string, Tone)
	local stage = model.Stage
	if stage == "Armed" then
		return "Leave?", "Armed"
	elseif stage == "Sending" or stage == "Left" then
		return "Leaving...", "Busy"
	elseif stage == "Refused" then
		return if model.Reason == "InCombat" then "In combat" else "Can't now", "Refused"
	end
	return IDLE_TEXT, "Idle"
end

function LobbyLeave.new(): Model
	return {
		Stage = "Idle",
		Until = 0,
		MatchId = nil,
		Reason = nil,
		Sent = 0,
		Press = press,
		Reply = reply,
		Step = step,
		Reset = reset,
	}
end

return LobbyLeave
