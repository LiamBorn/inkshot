--!strict
--[[
	RotationService.MatchLeave — (2026-11-06, live audit #2; reference/live_audit_2026-11-06/fixes/lobby_button/CHANGES.md)
	The round-end show's LOBBY on a match server that runs no next-match vote (a Duel). Before this, LOBBY only dismissed
	the results there: LobbyController is off on match servers, Menus is settings-only, and MatchTripController asked to
	leave only on an arcade vote server. The player stood on the bare match world until the trip back at Resetting +
	ReturnDelay (up to ~18 s).
	Now the client sends the arcade vote's own leave-now request, RequestMapVote { OptionId = "Lobby" }, and
	RotationService:HandleVoteRequest (no vote delegate on such a server) hands it here: the match server's receiver
	(MatchmakingService:GetMatchReceiver()):Leave, the same call MatchVote makes on an arcade vote server. The receiver
	answers Notify MatchTrip { Phase = "Leave", Hint } and sends the player back to a lobby LeaveLead s later ("Quit").
	A refusal is answered here with Notify MatchTrip { Phase = "LeaveRefused", Reason } and never reported (it is not a
	ballot, as in MatchVote): MatchLive (QUIT MATCH is the way out then), Returning (the server already sends everyone
	back), NotStarted, NotInMatch (already on the way back), Failed (the receiver threw).
	Not handled (false: RotationService answers NotAnOption, as before): a lobby server, or no receiver running.
	No new remote: RequestMapVote keeps its validator, rate limit (burst 5, 2 / s) and RemoteFuzz entry.
	Pure: everything comes through `hooks` (RotationService passes the live ones; Tests/MatchEnd/MatchServerLobby fakes).
]]

export type Hooks = {
	IsMatchServer: () -> boolean,
	GetReceiver: () -> any, -- the match server's MatchPlaceReceiver (nil: none running)
	Reply: (player: any, kind: string, data: { [string]: any }) -> (), -- Notify { Kind = kind, Data = data }
	Warn: ((message: string) -> ())?,
}

local MatchLeave = {}

MatchLeave.Option = "Lobby" -- the reserved leave-now option (MatchmakingService.MatchVote.LEAVE)
MatchLeave.NotifyKind = "MatchTrip"

local function warnWith(hooks: Hooks, message: string)
	local warnHook = hooks.Warn
	if warnHook ~= nil then
		pcall(warnHook, message)
	end
end

-- The "Lobby" request of `player`: true = answered here (the receiver's Leave notice, or LeaveRefused), false = this
-- is not a match server with a receiver (the caller answers as before).
function MatchLeave.handle(player: any, hooks: Hooks): boolean
	local okRole, isMatch = pcall(hooks.IsMatchServer)
	if not okRole or isMatch ~= true then
		return false
	end
	local okReceiver, receiver = pcall(hooks.GetReceiver)
	if not okReceiver then
		warnWith(hooks, "no match receiver: " .. tostring(receiver))
		return false
	end
	if type(receiver) ~= "table" or type(receiver.Leave) ~= "function" then
		return false
	end
	local called, ok, reason = pcall(receiver.Leave, receiver, player)
	if not called then
		warnWith(hooks, "Leave failed: " .. tostring(ok))
		ok, reason = false, "Failed"
	end
	if ok ~= true then
		pcall(hooks.Reply, player, MatchLeave.NotifyKind, {
			Phase = "LeaveRefused",
			Reason = if type(reason) == "string" then reason else "Refused",
		})
	end
	return true
end

return table.freeze(MatchLeave)
