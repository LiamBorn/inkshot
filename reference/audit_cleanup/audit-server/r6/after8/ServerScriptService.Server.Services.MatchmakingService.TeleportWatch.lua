--!strict
--[[
	TeleportWatch — (matchmaking 2026-10-20, reference/matchmaking/build/CONTRACT.md; BACKEND.md D2 / F5) sends the
	matchmaking teleports and sees them through. TeleportAsync can fail late without throwing
	(TeleportService.TeleportInitFailed); before this nothing listened and a failed player silently stayed behind.

	  * Send(request): registers every player of the request as pending, then calls the adapter (TeleportToReserved for
	    "ToMatch", TeleportToPlace for "ToLobby"). The adapter's own 3 tries cover a TeleportAsync that throws; a false
	    result counts as a "Failure".
	  * HandleInitFailed(player, result, message): only players this watch sent. Flooded -> retry after FloodedDelay
	    (5 s; Roblox's guide waits 15 s, 5 s keeps the retry inside the match server's 20 s roster wait); Failure ->
	    after FailureDelay (1 s); IsTeleporting is not a failure (a teleport is on its way); anything else
	    (Unauthorized, GameNotFound, GameEnded, GameFull, ...) is final. At most `Retries` retries.
	  * "ToMatch": a retry only while the match server can still take the player (Since + Deadline: RosterWait, or
	    the arcade seat's OpenMatchAdmitTtl for a late join); each retry calls OnRetry (MatchmakingService publishes
	    Joining + Reason "TeleportRetry"); the final failure calls OnGiveUp (MatchmakingService re-queues the player
	    with the ORIGINAL search start + Reason "TeleportFailed"; the match server fills the seat with a bot).
	  * "ToLobby" (a match server sending players back): never gives up on its own: a retry every LobbyRetry (5 s);
	    after LobbyGiveUp (60 s) the player is kicked with "Please rejoin" (a match server must not keep anyone).
	  * Forget(player): the player left this server (the teleport worked, or a disconnect): nothing more to do.
	  * (audit 2026-11-14, round 6: server_match#37) Track(request): registers a teleport sent elsewhere (the custom-lobby
	    launch) as pending like Send, without sending it: a late TeleportInitFailed is then retried as for any watched
	    send. Option LobbyGiveUpTimer (nil = off, today): every "ToLobby" Send / Track starts one give-up timer per
	    player; still pending LobbyGiveUp later (no failure reported, the player still here) = given up (the kick).
	Every callback runs in its own thread; Send and the retries yield (the adapter does).
	Owner: matchmaking build (mm-srv).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local RobloxEvents = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RobloxEvents) -- (audit 2026-11-13, rules + scale) analytics

export type Kind = "ToMatch" | "ToLobby"

export type Request = {
	Kind: Kind,
	Players: { Player },
	PlaceId: number,
	AccessCode: string?, -- "ToMatch": the reserved server's access code (server-side only)
	Data: any, -- TeleportData (a display hint)
	QueueId: string?, -- "ToMatch": the playlist (the requeue)
	EnqueuedAt: { [number]: number }?, -- "ToMatch": UserId -> the original search start (the requeue)
	Deadline: number?, -- "ToMatch": seconds after Send a retry may still start (default RosterWait)
}

export type Pending = {
	Kind: Kind,
	Player: Player,
	PlaceId: number,
	AccessCode: string?,
	Data: any,
	QueueId: string?,
	EnqueuedAt: number?,
	Since: number,
	Deadline: number,
	Attempts: number, -- teleports called for this player (the first send counts)
	Retrying: boolean, -- a retry is scheduled
	LastResult: string?,
}

export type Adapter = {
	TeleportToReserved: (self: any, players: { Player }, placeId: number, accessCode: string, data: any?) -> (boolean, string?),
	TeleportToPlace: (self: any, players: { Player }, placeId: number, data: any?) -> (boolean, string?),
}

export type Options = {
	Teleport: Adapter,
	Now: () -> number,
	Retries: number?, -- default 3
	RosterWait: number?, -- default 20: a "ToMatch" retry must start within this of the send
	FloodedDelay: number?, -- default 5
	FailureDelay: number?, -- default 1
	LobbyRetry: number?, -- default 5
	LobbyGiveUp: number?, -- default 60
	Delay: ((seconds: number, fn: () -> ()) -> ())?, -- default task.delay
	Spawn: ((fn: () -> ()) -> ())?, -- default task.spawn
	OnRetry: ((players: { Player }, pending: Pending, reason: string) -> ())?,
	OnGiveUp: ((player: Player, pending: Pending, reason: string) -> ())?,
	Kick: ((player: Player, message: string) -> ())?, -- default player:Kick(message)
	LobbyGiveUpTimer: boolean?, -- (audit 2026-11-14, round 6: server_match#37) "ToLobby": the kick also when nothing failed
	Log: Log.Logger?,
}

export type TeleportWatch = {
	Send: (self: TeleportWatch, request: Request) -> boolean,
	Track: (self: TeleportWatch, request: Request) -> (), -- (audit 2026-11-14, round 6: server_match#37)
	HandleInitFailed: (self: TeleportWatch, player: Player, result: any, message: string?) -> (),
	Forget: (self: TeleportWatch, player: Player) -> (),
	GetPending: (self: TeleportWatch, userId: number) -> Pending?,
	Count: (self: TeleportWatch) -> number,
}

local DEFAULT_RETRIES = 3
local DEFAULT_ROSTER_WAIT = 20
local FLOODED_DELAY = 5
local FAILURE_DELAY = 1
local LOBBY_RETRY = 5
local LOBBY_GIVE_UP = 60
local REJOIN_MESSAGE = "Please rejoin INKSHOT: we could not send you back to a lobby."

local TeleportWatch = {}

-- The name of a TeleportResult (an EnumItem or, in specs, a string).
function TeleportWatch.resultName(result: any): string
	if typeof(result) == "EnumItem" then
		return (result :: EnumItem).Name
	end
	return tostring(result)
end

-- "Retry" after `delay` s, "Ignore" (not a failure), or "Final".
function TeleportWatch.classify(result: any, options: Options?): ("Retry" | "Ignore" | "Final", number)
	local name = TeleportWatch.resultName(result)
	if name == "Flooded" then
		return "Retry", if options and options.FloodedDelay then options.FloodedDelay else FLOODED_DELAY
	elseif name == "Failure" then
		return "Retry", if options and options.FailureDelay then options.FailureDelay else FAILURE_DELAY
	elseif name == "IsTeleporting" then
		return "Ignore", 0
	end
	return "Final", 0
end

function TeleportWatch.new(options: Options): TeleportWatch
	local log = options.Log or Log.new("TeleportWatch")
	local retries = options.Retries or DEFAULT_RETRIES
	local rosterWait = options.RosterWait or DEFAULT_ROSTER_WAIT
	local lobbyRetry = options.LobbyRetry or LOBBY_RETRY
	local lobbyGiveUp = options.LobbyGiveUp or LOBBY_GIVE_UP
	local delay: (seconds: number, fn: () -> ()) -> () = options.Delay or function(seconds: number, fn: () -> ())
		task.delay(seconds, fn)
	end
	local spawn: (fn: () -> ()) -> () = options.Spawn or function(fn: () -> ())
		task.spawn(fn)
	end
	local kick: (player: Player, message: string) -> () = options.Kick or function(player: Player, message: string)
		RobloxEvents.kick(player, "LobbyReturnFailed") -- (audit 2026-11-13, rules + scale)
		player:Kick(message)
	end
	local pending: { [number]: Pending } = {}
	local watch = {}

	local function call(group: { Player }, first: Pending): (boolean, string?)
		local ok, sent, err = pcall(function(): (boolean, string?)
			if first.Kind == "ToMatch" then
				return options.Teleport:TeleportToReserved(group, first.PlaceId, first.AccessCode :: string, first.Data)
			end
			return options.Teleport:TeleportToPlace(group, first.PlaceId, first.Data)
		end)
		if not ok then
			return false, tostring(sent)
		end
		return sent == true, err
	end

	local giveUp: (player: Player, entry: Pending, reason: string) -> ()
	local retry: (player: Player, entry: Pending, reason: string, after: number) -> ()

	-- One player's teleport attempt (a retry: alone; the group went together the first time).
	local function attempt(player: Player, entry: Pending)
		if pending[player.UserId] ~= entry then
			return -- forgotten (left, or a newer send) meanwhile
		end
		entry.Retrying = false
		entry.Attempts += 1
		local sent, err = call({ player }, entry)
		if not sent and pending[player.UserId] == entry then
			entry.LastResult = "Failure"
			log:Warn("teleport of user %d (%s) failed: %s", player.UserId, entry.Kind, tostring(err))
			retry(player, entry, "Failure", if options.FailureDelay then options.FailureDelay else FAILURE_DELAY)
		end
	end

	function retry(player: Player, entry: Pending, reason: string, after: number)
		if entry.Retrying then
			return
		end
		local now = options.Now()
		if entry.Kind == "ToLobby" then
			if now - entry.Since >= lobbyGiveUp then
				giveUp(player, entry, reason)
				return
			end
			entry.Retrying = true
			delay(math.max(after, lobbyRetry), function()
				attempt(player, entry)
			end)
			return
		end
		local retriesUsed = entry.Attempts - 1
		if retriesUsed >= retries or now + after - entry.Since > entry.Deadline then
			giveUp(player, entry, reason)
			return
		end
		entry.Retrying = true
		local onRetry = options.OnRetry
		if onRetry ~= nil then
			spawn(function()
				onRetry({ player }, entry, reason)
			end)
		end
		delay(after, function()
			attempt(player, entry)
		end)
	end

	function giveUp(player: Player, entry: Pending, reason: string)
		if pending[player.UserId] ~= entry then
			return
		end
		pending[player.UserId] = nil
		if entry.Kind == "ToLobby" then
			log:Warn("user %d could not be sent back to a lobby in %d s: kicked", player.UserId, lobbyGiveUp)
			spawn(function()
				pcall(kick, player, REJOIN_MESSAGE)
			end)
			return
		end
		log:Warn("teleport of user %d to match failed for good (%s)", player.UserId, reason)
		local onGiveUp = options.OnGiveUp
		if onGiveUp ~= nil then
			spawn(function()
				onGiveUp(player, entry, reason)
			end)
		end
	end

	-- (audit 2026-11-14, round 6: server_match#37) Every player of `request` as pending (Since = now, the first try counted),
	-- in request order; the group and its first entry (nil without players). Send and Track share it.
	local function register(request: Request): ({ Player }, Pending?)
		local now = options.Now()
		local group: { Player } = {}
		local first: Pending? = nil
		for _, player in request.Players do
			local entry: Pending = {
				Kind = request.Kind,
				Player = player,
				PlaceId = request.PlaceId,
				AccessCode = request.AccessCode,
				Data = request.Data,
				QueueId = request.QueueId,
				EnqueuedAt = if request.EnqueuedAt then request.EnqueuedAt[player.UserId] else nil,
				Since = now,
				Deadline = request.Deadline or rosterWait,
				Attempts = 1,
				Retrying = false,
				LastResult = nil,
			}
			pending[player.UserId] = entry
			table.insert(group, player)
			first = first or entry
		end
		return group, first
	end

	-- (audit 2026-11-14, round 6: server_match#37) LobbyGiveUpTimer: a "ToLobby" entry still pending LobbyGiveUp s after its
	-- send (no failure reported, the player still on this server) is given up like a failed one: the rejoin kick.
	local function startLobbyTimers(request: Request, group: { Player })
		if options.LobbyGiveUpTimer ~= true or request.Kind ~= "ToLobby" then
			return
		end
		for _, player in group do
			local entry = pending[player.UserId]
			if entry ~= nil then
				delay(lobbyGiveUp, function()
					if pending[player.UserId] == entry then
						giveUp(player, entry, "Timeout")
					end
				end)
			end
		end
	end

	function watch.Send(_self: TeleportWatch, request: Request): boolean
		local group, first = register(request) -- (audit 2026-11-14, round 6: server_match#37) shared with Track
		if first == nil then
			return true
		end
		if request.Kind == "ToMatch" and type(request.AccessCode) ~= "string" then
			error("TeleportWatch.Send: a ToMatch request needs the access code", 2)
		end
		startLobbyTimers(request, group) -- (audit 2026-11-14, round 6: server_match#37) LobbyGiveUpTimer only
		local sent, err = call(group, first)
		if not sent then
			log:Warn("teleport of %d player(s) (%s) failed: %s", #group, request.Kind, tostring(err))
			for _, player in group do
				local entry = pending[player.UserId]
				if entry ~= nil then
					entry.LastResult = "Failure"
					retry(player, entry, "Failure", if options.FailureDelay then options.FailureDelay else FAILURE_DELAY)
				end
			end
		end
		return sent
	end

	-- (audit 2026-11-14, round 6: server_match#37) A teleport sent elsewhere (the custom-lobby launch), registered as pending
	-- without sending it: a late TeleportInitFailed is retried like any watched send; Forget clears it.
	function watch.Track(_self: TeleportWatch, request: Request)
		local group, first = register(request)
		if first == nil then
			return
		end
		if request.Kind == "ToMatch" and type(request.AccessCode) ~= "string" then
			error("TeleportWatch.Track: a ToMatch request needs the access code", 2)
		end
		startLobbyTimers(request, group)
	end

	function watch.HandleInitFailed(_self: TeleportWatch, player: Player, result: any, message: string?)
		local entry = pending[player.UserId]
		if entry == nil or entry.Player ~= player then
			return -- not one of ours (another system's teleport)
		end
		local verdict, after = TeleportWatch.classify(result, options)
		local name = TeleportWatch.resultName(result)
		entry.LastResult = name
		log:Info("teleport of user %d failed: %s %s (%s)", player.UserId, name, tostring(message or ""), verdict)
		if verdict == "Ignore" then
			return
		elseif verdict == "Final" then
			if entry.Kind == "ToLobby" then
				retry(player, entry, name, lobbyRetry) -- back to a lobby: keep trying until LobbyGiveUp
			else
				giveUp(player, entry, name)
			end
			return
		end
		retry(player, entry, name, after)
	end

	function watch.Forget(_self: TeleportWatch, player: Player)
		local entry = pending[player.UserId]
		if entry ~= nil and entry.Player == player then
			pending[player.UserId] = nil
		end
	end

	function watch.GetPending(_self: TeleportWatch, userId: number): Pending?
		return pending[userId]
	end

	function watch.Count(_self: TeleportWatch): number
		local count = 0
		for _ in pending do
			count += 1
		end
		return count
	end

	return watch :: any
end

return TeleportWatch
