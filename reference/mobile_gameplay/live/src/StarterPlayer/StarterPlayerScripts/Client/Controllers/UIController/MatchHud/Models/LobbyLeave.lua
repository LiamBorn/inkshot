--!strict
--[[
	LobbyLeave — the match HUD's "Lobby [L]" row (2026-10-11, user request: "Right above the Settings button on the
	right of the screen make a Lobby button allowing the user to teleport to the lobby"). Pure: no Instances.

	(2026-10-11, user request: "The Leave - L should be instant once u pressed to be able to go to lobby not to double
	click it") ONE press of L (or a click on the row) sends RequestLeaveMatch { MatchId } at once (Menus' QuitModel
	builds the payload): there is no "Leave?" confirm step any more. MatchService answers with Notify LeftMatch. Ok: the
	rotation takes the player to the lobby (RotationMachine.HandleParticipantLeft: Deployed = false, the lobby comes
	back) and the row reads "Leaving..." until the HUD goes. Refused: "In combat" (InCombat: hit within the rotation
	policy's QuitCombatLock, 5 s) or "Can't now" (anything else) for RefusedHold seconds; a press meanwhile asks again.
	No answer after QuitModel.Timeout: "Can't now". One request at a time, and never faster than the server's rate limit
	for RequestLeaveMatch (Remotes: Burst 2, 0.2 / s; Net drops a request over it WITHOUT an answer): a press with no
	request left in that budget reads "Wait a sec" (RateLimited) at once instead of "Leaving..." until the timeout.

		LobbyLeave.new() -> Model
		model:Press(now, matchId, phase) -> request?   -- the payload to send, or nil (busy / refused)
		model:Reply(reply, now)                         -- QuitModel.parseReply of a Notify
		model:Step(now)                                 -- every frame: timeouts
		model:Reset()                                   -- the row went away (HUD hidden, a new match); keeps the budget
		LobbyLeave.label(model) -> (text, tone)         -- tone "Idle" | "Busy" | "Refused"
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)

local QuitModel = require(script.Parent.Parent.Parent.Menus.Model.QuitModel)

export type Stage = "Idle" | "Sending" | "Left" | "Refused"
export type Tone = "Idle" | "Busy" | "Refused"

export type Model = {
	Stage: Stage,
	Until: number, -- Sending: the timeout; Refused: when the message goes
	MatchId: string?, -- the match the request named
	Reason: string?, -- the last refusal
	Sent: number, -- requests sent so far (Inspect)
	Tokens: number, -- (2026-10-11) requests left in the server's rate budget at TokensAt
	TokensAt: number?, -- when Tokens was written (nil: nothing spent yet, the whole budget)
	Press: (self: Model, now: number, matchId: any, phase: string?) -> { MatchId: string }?,
	Reply: (self: Model, reply: QuitModel.Reply, now: number) -> (),
	Step: (self: Model, now: number) -> (),
	Reset: (self: Model) -> (),
}

local LobbyLeave = {}

LobbyLeave.RefusedHold = 2 -- seconds a refusal stays on the row
LobbyLeave.Timeout = QuitModel.Timeout

-- (2026-10-11) A copy of the server's token bucket for RequestLeaveMatch (Net's RateLimiter per player: Burst requests,
-- refilling PerSecond): the row spends from it so it never sends a request the server would drop unanswered.
-- Margin: seconds of refill kept in hand for the trip to the server (a later request may arrive sooner).
local definition = (Remotes :: any).RequestLeaveMatch
local limit = if definition ~= nil then definition.RateLimit else nil
LobbyLeave.Burst = if limit ~= nil then limit.Burst :: number else 2
LobbyLeave.PerSecond = if limit ~= nil then limit.PerSecond :: number else 0.2
LobbyLeave.Margin = 0.25

local IDLE_TEXT = "Lobby"

local function refuse(self: Model, reason: string, now: number)
	self.Stage = "Refused"
	self.Reason = reason
	self.Until = now + LobbyLeave.RefusedHold
end

-- The rate budget at `now` (refilled since TokensAt, never above Burst).
local function tokensAt(self: Model, now: number): number
	local at = self.TokensAt
	if at == nil then
		return LobbyLeave.Burst
	end
	return math.min(LobbyLeave.Burst, self.Tokens + math.max(0, now - at) * LobbyLeave.PerSecond)
end

-- (2026-10-11, user request: one press leaves) Sends at once: no confirm step.
local function press(self: Model, now: number, matchId: any, phase: string?): { MatchId: string }?
	local stage = self.Stage
	if stage == "Sending" or stage == "Left" then
		return nil -- one request at a time; on its way to the lobby: nothing more to send
	end
	local request = QuitModel.request(matchId, phase)
	if request == nil then
		refuse(self, "NoMatch", now)
		return nil
	end
	local tokens = tokensAt(self, now)
	if tokens + 1e-9 < 1 + LobbyLeave.Margin * LobbyLeave.PerSecond then
		refuse(self, "RateLimited", now) -- the server would drop it unanswered
		return nil
	end
	self.Tokens = tokens - 1
	self.TokensAt = now
	self.Stage = "Sending"
	self.Until = now + LobbyLeave.Timeout
	self.MatchId = request.MatchId
	self.Reason = nil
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
	if stage == "Sending" and now > self.Until then
		refuse(self, "Timeout", now)
	elseif stage == "Refused" and now > self.Until then
		self.Stage = "Idle"
	end
end

-- (the rate budget stays: the server's bucket is the player's, not the row's)
local function reset(self: Model)
	self.Stage = "Idle"
	self.Until = 0
	self.MatchId = nil
	self.Reason = nil
end

-- What the row says now: its label and tone (the screen colours Refused red).
function LobbyLeave.label(model: Model): (string, Tone)
	local stage = model.Stage
	if stage == "Sending" or stage == "Left" then
		return "Leaving...", "Busy"
	elseif stage == "Refused" then
		local reason = model.Reason
		local text = if reason == "InCombat" then "In combat" elseif reason == "RateLimited" then "Wait a sec" else "Can't now"
		return text, "Refused"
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
		Tokens = LobbyLeave.Burst,
		TokensAt = nil,
		Press = press,
		Reply = reply,
		Step = step,
		Reset = reset,
	}
end

return LobbyLeave
