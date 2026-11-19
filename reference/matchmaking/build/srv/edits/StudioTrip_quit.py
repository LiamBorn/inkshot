SRC = "../after/StudioTrip.lua"  # live (8177 / 539391958)
OUT = "../after/StudioTrip.quit.lua"

EDITS = [
    # header
    (
        """	  * A player sent back alone ("NotInMatch", "Quit") cannot leave a Studio server: logged only.
	One trip at a time: a teleport to another reserved server while one runs is refused ("StudioTripBusy"; TeleportWatch
	retries, then the search starts again). Studio only (MatchmakingService wraps the mock adapter in Studio).""",
        """	  * A trip player sent back alone (QUIT MATCH: Reason "Quit") leaves the trip as a real match server would teleport
	    them: the last human out ends the whole trip as above (the match is abandoned: no results, no rewards); anyone
	    else gets their own Notify Return now while the others play on. A trip player who leaves the server counts the
	    same. A player sent back who is not on the trip (a stranger, "NotInMatch") is only logged.
	  * The teardown is always deferred (Defer, default task.defer): a return can come from inside a MatchService call
	    (QUIT MATCH fires ParticipantLeft from LeaveMatch), and ending the match must wait until that call is done.
	One trip at a time: a teleport to another reserved server while one runs is refused ("StudioTripBusy"; TeleportWatch
	retries, then the search starts again). Studio only (MatchmakingService wraps the mock adapter in Studio).""",
    ),
    # hooks: Defer
    (
        """	Spawn: ((fn: () -> ()) -> ())?, -- default task.spawn
	Log: Log.Logger?,
}""",
        """	Spawn: ((fn: () -> ()) -> ())?, -- default task.spawn
	Defer: ((fn: () -> ()) -> ())?, -- the trip's teardown, after the current call (default task.defer)
	Log: Log.Logger?,
}""",
    ),
    # API: HandlePlayerRemoving
    (
        """	Arrive: (self: StudioTrip, players: { Player }, hint: any) -> (),
	Return: (self: StudioTrip, reason: string?) -> boolean,
}""",
        """	Arrive: (self: StudioTrip, players: { Player }, hint: any) -> (),
	Return: (self: StudioTrip, reason: string?) -> boolean,
	-- a trip player left the server: the trip ends once no trip player is left
	HandlePlayerRemoving: (self: StudioTrip, player: Player) -> (),
}""",
    ),
    (
        """	local spawn: (fn: () -> ()) -> () = hooks.Spawn or function(fn: () -> ())
		task.spawn(fn)
	end""",
        """	local spawn: (fn: () -> ()) -> () = hooks.Spawn or function(fn: () -> ())
		task.spawn(fn)
	end
	local defer: (fn: () -> ()) -> () = hooks.Defer or function(fn: () -> ())
		task.defer(fn)
	end""",
    ),
    (
        """	adapter.TeleportToReserved = function(self: any, players: { Player }, placeId: number, accessCode: string, data: any?): (boolean, string?)""",
        """	-- The trip ends after the current call (deferred): everyone on it hears Return.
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

	adapter.TeleportToReserved = function(self: any, players: { Player }, placeId: number, accessCode: string, data: any?): (boolean, string?)""",
    ),
    # TeleportToReserved: a trip that is ending takes no new arrivals
    (
        """		if state.Active then
			arrive(players, data) -- another group of the same match (or a late joiner)
			return true, nil
		end""",
        """		if state.Active then
			if state.Phase == "Returning" then
				return false, "StudioTripBusy" -- the trip is ending: TeleportWatch retries, then searches again
			end
			arrive(players, data) -- another group of the same match (or a late joiner)
			return true, nil
		end""",
    ),
    # TeleportToPlace: everyone vs. one player
    (
        """		local reason = if type(data) == "table" and data.Kind == "Return" then data.Reason else nil
		if state.Active and type(reason) == "string" and TRIP_ENDS[reason] then
			finish(reason, data)
		elseif state.Active then
			for _, player in players do
				log:Info("Studio trip: user %d would go back to a lobby (%s); a Studio player stays", player.UserId, tostring(reason))
			end
		end
		return true, nil""",
        """		local reason = if type(data) == "table" and data.Kind == "Return" then data.Reason else nil
		if state.Active and state.Phase ~= "Returning" then
			if type(reason) == "string" and TRIP_ENDS[reason] then
				schedule(reason, data)
			else
				leave(players, tostring(reason), data)
			end
		end
		return true, nil""",
    ),
    # manual Return + HandlePlayerRemoving
    (
        """	function trip.Return(_self: StudioTrip, reason: string?): boolean
		if not state.Active then
			return false
		end
		finish(reason or "Manual", { Kind = "Return", FromMatchId = state.MatchId, Reason = reason or "Manual" })
		return true
	end""",
        """	function trip.Return(_self: StudioTrip, reason: string?): boolean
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
	end""",
    ),
]
