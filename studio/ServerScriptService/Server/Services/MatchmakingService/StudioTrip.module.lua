--!strict
--[[
	StudioTrip — (matchmaking 2026-10-20, BACKEND.md §F; reference/matchmaking/build/CONTRACT.md "Studio trip")
	TeleportService does not work in Studio, so the Studio mock adapter only RECORDS a teleport. The trip plays, in this
	one server, what a real teleport does:

	  * Leave — a matched group's teleport to its reserved server (TeleportData Kind "Match"): the players hear
	    Notify { Kind = "MatchTrip", Data = { Phase = "Arrive", Hint = <TeleportData> } } (their client covers the
	    screen with the arrival screen), this server plays a match server (SetRole "Match": Deployment's role override +
	    ReplicatedStorage ServerRole), the lobby rotation pauses (Suspend = RotationService:SuspendForTests: no results,
	    rotation bots leave, the classic flow, MatchService idle with its default policy), then a MatchPlaceReceiver
	    reads the match record from the mock store under that reservation's PrivateServerId and starts the match here.
	    Players of the same match teleported later (other lobby groups, late joiners) simply arrive into it.
	  * Return — when the receiver sends everyone back (TeleportData Kind "Return" with a trip-ending Reason: the match
	    ended, was aborted or never started), the receiver stops, the role goes back to "Lobby", the players hear
	    Notify { Phase = "Return", Hint } (their client plays the lobby's full opening) and the rotation resumes.
	  * A trip player sent back alone (QUIT MATCH: Reason "Quit") leaves the trip as a real match server would teleport
	    them: the last human out ends the whole trip as above (the match is abandoned: no results, no rewards); anyone
	    else gets their own Notify Return now while the others play on. A trip player who leaves the server counts the
	    same. A player sent back who is not on the trip (a stranger, "NotInMatch") is only logged.
	  * The teardown is always deferred (Defer, default task.defer): a return can come from inside a MatchService call
	    (QUIT MATCH fires ParticipantLeft from LeaveMatch), and ending the match must wait until that call is done.
	One trip at a time: a teleport to another reserved server while one runs is refused ("StudioTripBusy"; TeleportWatch
	retries, then the search starts again). Studio only (MatchmakingService wraps the mock adapter in Studio).
	Owner: matchmaking build (mm-srv).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Utilities.Log)

export type Hooks = {
	Suspend: () -> (() -> ()), -- pauses the lobby rotation; returns the resume function (both may yield)
	SetRole: (role: "Lobby" | "Match") -> (),
	Notify: (players: { Player }, data: { [string]: any }) -> (),
	StartReceiver: (privateServerId: string) -> any,
	StopReceiver: () -> (),
	Forget: ((player: Player) -> ())?, -- the teleport "worked": nothing for TeleportWatch to retry
	Spawn: ((fn: () -> ()) -> ())?, -- default task.spawn
	Defer: ((fn: () -> ()) -> ())?, -- the trip's teardown, after the current call (default task.defer)
	Log: Log.Logger?,
}

export type TripState = {
	Active: boolean,
	Phase: "Idle" | "Starting" | "Playing" | "Returning",
	PrivateServerId: string?,
	MatchId: string?,
	UserIds: { number },
	Trips: number, -- trips started since the server booted
	LastReturn: string?, -- the Reason of the last trip's end
}

export type StudioTrip = {
	GetState: (self: StudioTrip) -> TripState,
	-- DevBridge: plays an arrival / a return without a formed match (the client half's own tests)
	Arrive: (self: StudioTrip, players: { Player }, hint: any) -> (),
	Return: (self: StudioTrip, reason: string?) -> boolean,
	-- a trip player left the server: the trip ends once no trip player is left
	HandlePlayerRemoving: (self: StudioTrip, player: Player) -> (),
}

-- Reasons a receiver sends EVERYONE back with (the trip ends); anything else is a single player.
local TRIP_ENDS: { [string]: boolean } = {
	MatchEnded = true,
	Aborted = true,
	NoMatchRecord = true,
	RecordUnavailable = true,
	NobodyArrived = true,
	StartFailed = true,
}

local StudioTrip = {}

StudioTrip.TRIP_ENDS = TRIP_ENDS

--[[
	(2026-10-21) The rotation state clients should see while a trip pauses the lobby rotation: no round (Phase "Round"
	becomes "Loading") and no round clock. A paused RotationMachine broadcasts nothing, and the match HUD prefers a
	"Round" state's RoundEndsAt over the match's own MatchEndsAt (GameplayScreen.remaining), so the trip's duel showed
	the paused lobby round's time (8:40 instead of 5:00). Deployed = the player's real attribute (true: the classic
	flow), never the paused rotation's false (the HUD and the lobby read it).
]]
function StudioTrip.pausedRotationState(state: { [string]: any }, deployed: boolean): { [string]: any }
	local view = table.clone(state)
	if view.Phase == "Round" then
		view.Phase = "Loading"
	end
	view.RoundEndsAt = nil
	view.Vote = nil
	view.Deployed = deployed
	return view
end

--[[
	Wraps `adapter` (the Studio mock: Reservations, TeleportToReserved, TeleportToPlace) in place and returns the trip.
	The adapter keeps recording every teleport; FailTeleport still fails it (no trip then).
]]
function StudioTrip.wrap(adapter: any, hooks: Hooks): StudioTrip
	local log = hooks.Log or Log.new("StudioTrip")
	local spawn: (fn: () -> ()) -> () = hooks.Spawn or function(fn: () -> ())
		task.spawn(fn)
	end
	local defer: (fn: () -> ()) -> () = hooks.Defer or function(fn: () -> ())
		task.defer(fn)
	end
	local toReserved = adapter.TeleportToReserved
	local toPlace = adapter.TeleportToPlace
	local state: TripState = { Active = false, Phase = "Idle", PrivateServerId = nil, MatchId = nil, UserIds = {}, Trips = 0, LastReturn = nil }
	local tripPlayers: { Player } = {}
	local resume: (() -> ())? = nil
	local trip = {}

	local function serverIdOf(accessCode: string): string?
		for _, reservation in adapter.Reservations do
			if reservation.AccessCode == accessCode then
				return reservation.PrivateServerId
			end
		end
		return nil
	end

	local function arrive(players: { Player }, hint: any)
		for _, player in players do
			if table.find(tripPlayers, player) == nil then
				table.insert(tripPlayers, player)
				table.insert(state.UserIds, player.UserId)
			end
			local forget = hooks.Forget
			if forget ~= nil then
				forget(player)
			end
		end
		hooks.Notify(players, { Phase = "Arrive", Hint = hint })
	end

	local function finish(reason: string, hint: any)
		if not state.Active then
			return
		end
		state.Phase = "Returning"
		state.LastReturn = reason
		local players = table.clone(tripPlayers)
		log:Info("Studio trip %s ends (%s): back to the lobby", tostring(state.MatchId), reason)
		hooks.StopReceiver()
		hooks.SetRole("Lobby")
		hooks.Notify(players, { Phase = "Return", Hint = hint })
		local resumeRotation = resume
		resume = nil
		state.Active = false
		state.Phase = "Idle"
		state.PrivateServerId = nil
		state.MatchId = nil
		state.UserIds = {}
		table.clear(tripPlayers)
		if resumeRotation ~= nil then
			spawn(function()
				local ok, problem = pcall(resumeRotation)
				if not ok then
					log:Warn("the rotation did not resume after the Studio trip: %s", tostring(problem))
				end
			end)
		end
	end

	-- The trip ends after the current call (deferred): everyone on it hears Return.
	local function schedule(reason: string, hint: any)
		if not state.Active or state.Phase == "Returning" then
			return
		end
		state.Phase = "Returning"
		defer(function()
			finish(reason, hint)
		end)
	end

	-- A fake player in a spec has no Parent: it counts as here.
	local function present(player: Player): boolean
		return typeof(player) ~= "Instance" or player.Parent ~= nil
	end

	local function drop(player: Player)
		local index = table.find(tripPlayers, player)
		if index ~= nil then
			table.remove(tripPlayers, index)
		end
		local idIndex = table.find(state.UserIds, player.UserId)
		if idIndex ~= nil then
			table.remove(state.UserIds, idIndex)
		end
	end

	-- Trip players sent back alone (QUIT MATCH): they leave the trip; the last human out ends it for everyone.
	local function leave(players: { Player }, reason: string, hint: any)
		local leaving: { Player } = {}
		for _, player in players do
			if table.find(tripPlayers, player) ~= nil then
				table.insert(leaving, player)
			else
				log:Info("Studio trip: user %d is not on the trip (%s): nothing to simulate", player.UserId, reason)
			end
		end
		if #leaving == 0 then
			return
		end
		local others = 0
		for _, player in tripPlayers do
			if table.find(leaving, player) == nil and present(player) then
				others += 1
			end
		end
		if others == 0 then
			log:Info("Studio trip: the last player left the match (%s): the trip ends", reason)
			schedule(reason, hint)
			return
		end
		for _, player in leaving do
			drop(player)
			log:Info("Studio trip: user %d goes back to the lobby (%s); %d player(s) play on", player.UserId, reason, others)
		end
		hooks.Notify(leaving, { Phase = "Return", Hint = hint })
	end

	adapter.TeleportToReserved = function(self: any, players: { Player }, placeId: number, accessCode: string, data: any?): (boolean, string?)
		local isMatch = type(data) == "table" and data.Kind == "Match"
		local serverId = if isMatch then serverIdOf(accessCode) else nil
		if isMatch and state.Active and serverId ~= state.PrivateServerId then
			log:Warn("a Studio trip runs already (%s): the teleport to %s waits", tostring(state.PrivateServerId), tostring(serverId))
			return false, "StudioTripBusy"
		end
		local ok, err = toReserved(self, players, placeId, accessCode, data)
		if not ok or not isMatch or serverId == nil then
			return ok, err
		end
		if state.Active then
			if state.Phase == "Returning" then
				return false, "StudioTripBusy" -- the trip is ending: TeleportWatch retries, then searches again
			end
			arrive(players, data) -- another group of the same match (or a late joiner)
			return true, nil
		end
		state.Active = true
		state.Phase = "Starting"
		state.Trips += 1
		state.PrivateServerId = serverId
		state.MatchId = if type((data :: any).MatchId) == "string" then (data :: any).MatchId else nil
		log:Info("Studio trip to %s (match %s) for %d player(s)", serverId, tostring(state.MatchId), #players)
		arrive(players, data)
		hooks.SetRole("Match")
		spawn(function()
			local ok2, result = pcall(hooks.Suspend)
			if ok2 then
				resume = result
			else
				log:Warn("the lobby rotation could not be paused for the Studio trip: %s", tostring(result))
			end
			if state.Active and state.PrivateServerId == serverId then
				state.Phase = "Playing"
				hooks.StartReceiver(serverId)
			end
		end)
		return true, nil
	end

	adapter.TeleportToPlace = function(self: any, players: { Player }, placeId: number, data: any?): (boolean, string?)
		local ok, err = toPlace(self, players, placeId, data)
		if not ok then
			return ok, err
		end
		local reason = if type(data) == "table" and data.Kind == "Return" then data.Reason else nil
		if state.Active and state.Phase ~= "Returning" then
			if type(reason) == "string" and TRIP_ENDS[reason] then
				schedule(reason, data)
			else
				leave(players, tostring(reason), data)
			end
		end
		return true, nil
	end

	function trip.GetState(_self: StudioTrip): TripState
		local copy = table.clone(state)
		copy.UserIds = table.clone(state.UserIds)
		return copy
	end

	function trip.Arrive(_self: StudioTrip, players: { Player }, hint: any)
		hooks.Notify(players, { Phase = "Arrive", Hint = hint })
	end

	function trip.Return(_self: StudioTrip, reason: string?): boolean
		if not state.Active or state.Phase == "Returning" then
			return false
		end
		schedule(reason or "Manual", { Kind = "Return", FromMatchId = state.MatchId, Reason = reason or "Manual" })
		return true
	end

	function trip.HandlePlayerRemoving(_self: StudioTrip, player: Player)
		if not state.Active or table.find(tripPlayers, player) == nil then
			return
		end
		drop(player)
		for _, other in tripPlayers do
			if present(other) then
				return
			end
		end
		log:Info("Studio trip: the last player left the server: the trip ends")
		schedule("Left", { Kind = "Return", FromMatchId = state.MatchId, Reason = "Left" })
	end

	return trip :: any
end

return StudioTrip
