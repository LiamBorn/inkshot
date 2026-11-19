--!strict
--[[
	SoftShutdown — (audit 2026-11-14, round 8 C: the plan's "Update day" row; reference/audit_cleanup/soft_shutdown/CHANGES.md)
	the soft-shutdown teleport. On an update or a developer shutdown (BindToClose's close reason DeveloperUpdate or
	DeveloperShutdown) a public LOBBY server sends its players to a fresh server of this place, AFTER their profile saves.
	ShutdownChain (Style "SaveFloor") calls run() once every service's Stop has been called, only when DataService's Stop
	(the saves) ran without an error, and only players whose profile is no longer loaded there (saved and released) are
	sent: one TeleportAsync for the group through MatchmakingService.TeleportAdapter (its own 3 tries), seen through by a
	TeleportWatch of its own ("ToLobby": a failed send or a TeleportInitFailed is retried, alone, every RetryDelay s; never
	a kick). The TeleportData is a hint nothing reads today, { Kind = "SoftShutdown" }: the lobby's trip-back rule
	(MatchReconnect.isTripBack) and the client's travel screen key on "Return" / "Match" only.

	Switch Config.Enabled = false (the default) = today exactly: ShutdownChain does not call run(), nothing is sent or
	logged. Everything run() does not cover keeps today's behaviour (the notice, the saves, then the server closes; on a
	Roblox "Restart Servers for Updates" Roblox itself reconnects the players once BindToClose is over):
	  * match servers (their match ends; Roblox sends a reserved server's players to a public server, i.e. a lobby);
	  * private (VIP) servers (Roblox sends their players back into their private server; a teleport to the place would
	    move them to a public one), unless Config.PrivateServers;
	  * every other close reason (an empty server, Roblox maintenance, ...), Studio, an unpublished place (id 0);
	  * a player whose profile is still loaded after the saves (the save did not finish: a teleport would race the
	    session lock), and a sent player still here when the hold ends (a teleport that kept failing).
	Budget: BindToClose has 30 s, shared by ShutdownChain's Stops, DataService's saves (up to DataConfig.ShutdownTimeout)
	and RankedStop's writes (beside the saves). run() starts no teleport with less than MinTimeLeft s before the chain's
	Deadline, holds the shutdown at most Hold s (never past the Deadline) while the sent players leave, returns as soon as
	they have, and starts no retry after the hold.

		SoftShutdown.run(context) -> Result                  yields (at most Hold s)
		SoftShutdown.eligible(context) -> (boolean, string)  pure: true, "Ok" or false and why not
		SoftShutdown.reasonName(reason) -> string?
		SoftShutdown.Config  Enabled, Reasons, PrivateServers, MinTimeLeft, Hold, Deadline, RetryDelay, FloodedDelay, Poll
	context, from ShutdownChain: Reason, Started, Deadline, Clock, Wait, Poll, IsSaved, Logger, Context. Stand-ins for the
	specs (nil = the live ones): Enabled, Hold, MinTimeLeft, RetryDelay, FloodedDelay, IsStudio, Role, PrivateServer,
	PlaceId, Players, Adapter, OnInitFailed, OnPlayerRemoving, Delay, WatchLog.
	Owner: soft-shutdown chat (round 8), then audit-server.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Log = require(ReplicatedStorage.Shared.Utilities.Log)

export type Logger = (level: "Info" | "Warn", message: string) -> ()
type InitFailedHandler = (player: Player, result: any, message: string?) -> ()

export type Context = {
	Reason: any?, -- BindToClose's close reason (an Enum.CloseReason item; its name in specs)
	Started: number?, -- the shutdown's start, on Clock (default: now)
	Deadline: number?, -- s after Started the chain ends by (default Config.Deadline)
	Clock: (() -> number)?,
	Wait: ((seconds: number) -> ())?,
	Poll: number?,
	IsSaved: ((player: Player) -> boolean)?, -- the save unit no longer holds the player's profile (nil: nobody is sent)
	Logger: Logger?, -- Loader's logger shape; lines start "[Loader:<Context>] soft shutdown"
	Context: string?,
	Enabled: boolean?,
	Hold: number?,
	MinTimeLeft: number?,
	RetryDelay: number?,
	FloodedDelay: number?,
	IsStudio: boolean?,
	Role: string?, -- "Lobby" | "Match" (live: SocialKit.Deployment.Role())
	PrivateServer: boolean?, -- live: a PrivateServerId with an owner (a VIP server)
	PlaceId: number?, -- live: game.PlaceId
	Players: { Player }?,
	Adapter: any?, -- TeleportAdapter shape (TeleportToPlace); live: TeleportAdapter.default()
	OnInitFailed: ((handler: InitFailedHandler) -> () -> ())?,
	OnPlayerRemoving: ((handler: (player: Player) -> ()) -> () -> ())?,
	Delay: ((seconds: number, fn: () -> ()) -> ())?, -- the watch's retry timer (default task.delay)
	WatchLog: any?, -- the adapter's and the watch's Log.Logger (default Log.new("SoftShutdown"))
}

export type Result = {
	Ran: boolean, -- a teleport was sent
	Why: string, -- "Sent", or why not: "Off", "Reason", "Studio", "Match", "Role", "Private", "NoPlace", "NoTime", "NoPlayers", "Unsaved"
	Reason: string, -- the close reason's name ("Unknown" without one)
	Sent: { number }, -- UserIds sent
	Unsaved: { number }, -- UserIds kept: their profile was still loaded after the saves
	Left: { number }, -- sent, and gone before the hold ended
	Stayed: { number }, -- sent, still here when the hold ended (today's behaviour from there)
	Waited: number, -- s run() took
}

local SoftShutdown = {}

SoftShutdown.Config = table.freeze({
	-- The switch. false = today: no teleport (the notice and the saves, then the server closes). true = on an update or a
	-- developer shutdown a public lobby server sends its saved players to a fresh server of this place.
	Enabled = false,
	Reasons = table.freeze({ DeveloperUpdate = true, DeveloperShutdown = true }), -- the close reasons that send
	PrivateServers = false, -- true: a private (VIP) server's players are sent too (to a PUBLIC server)
	MinTimeLeft = 6, -- s before the chain's Deadline: with less left no teleport starts
	-- s at most the shutdown waits for the sent players to leave (never past the Deadline). Short on purpose: a Roblox
	-- restart reconnects whoever is still here only once BindToClose is over, so a teleport that keeps failing must not
	-- eat that time.
	Hold = 10,
	Deadline = 29, -- s: ShutdownChain.Config.Deadline (the chain passes its own)
	RetryDelay = 1, -- s before a failed send or a "Failure" is retried (alone)
	FloodedDelay = 3, -- s before a "Flooded" teleport is retried
	Poll = 0.1, -- s between checks while waiting
})

local DATA_KIND = "SoftShutdown" -- the TeleportData's Kind (a hint nothing reads today)

local function defaultLogger(level: "Info" | "Warn", message: string)
	if level == "Warn" then
		warn(message)
	else
		print(message)
	end
end

local function services(): any
	return (script.Parent :: any).Services
end

-- The close reason's name (an EnumItem's Name, or a spec's string), or nil.
function SoftShutdown.reasonName(reason: any): string?
	if typeof(reason) == "EnumItem" then
		return (reason :: EnumItem).Name
	elseif type(reason) == "string" then
		return reason
	end
	return nil
end

-- Deployment.Role(): "Lobby" or "Match"; "Unknown" if it cannot be read (then nothing is sent).
local function liveRole(): string
	local ok, role = pcall(function(): any
		local Deployment = require(services().PartyService.SocialKit.Deployment) :: any
		return Deployment.Role()
	end)
	return if ok and type(role) == "string" then role else "Unknown"
end

-- Whether this server may send its players, and why not ("Ok" when it may).
function SoftShutdown.eligible(context: Context): (boolean, string)
	local config = SoftShutdown.Config
	local enabled = if context.Enabled ~= nil then context.Enabled else config.Enabled
	if enabled ~= true then
		return false, "Off"
	end
	local name = SoftShutdown.reasonName(context.Reason)
	if name == nil or (config.Reasons :: any)[name] ~= true then
		return false, "Reason"
	end
	local studio = if context.IsStudio ~= nil then context.IsStudio else RunService:IsStudio()
	if studio then
		return false, "Studio"
	end
	local role = context.Role or liveRole()
	if role ~= "Lobby" then
		return false, if role == "Match" then "Match" else "Role"
	end
	local private = if context.PrivateServer ~= nil
		then context.PrivateServer
		else game.PrivateServerId ~= "" and game.PrivateServerOwnerId ~= 0
	if private and config.PrivateServers ~= true then
		return false, "Private"
	end
	if (context.PlaceId or game.PlaceId) == 0 then
		return false, "NoPlace"
	end
	return true, "Ok"
end

function SoftShutdown.run(context: Context): Result
	local config = SoftShutdown.Config
	local clock: () -> number = context.Clock or os.clock
	local wait: (seconds: number) -> () = context.Wait or function(seconds: number)
		task.wait(seconds)
	end
	local poll = context.Poll or config.Poll
	local log: Logger = context.Logger or defaultLogger
	local began = clock()
	local started = context.Started or began
	local deadline = context.Deadline or config.Deadline
	local reason = SoftShutdown.reasonName(context.Reason) or "Unknown"
	local prefix = string.format("[Loader:%s] soft shutdown (%s): ", tostring(context.Context or "Server"), reason)
	local result: Result = { Ran = false, Why = "Off", Reason = reason, Sent = {}, Unsaved = {}, Left = {}, Stayed = {}, Waited = 0 }
	local function finish(why: string): Result
		result.Why = why
		result.Waited = clock() - began
		return result
	end

	local ok, why = SoftShutdown.eligible(context)
	if not ok then
		if why ~= "Off" and why ~= "Reason" then
			log("Info", prefix .. "not used on this server (" .. why .. "): today's shutdown")
		end
		return finish(why)
	end
	local minTimeLeft = context.MinTimeLeft or config.MinTimeLeft
	local timeLeft = started + deadline - began
	if timeLeft < minTimeLeft then
		local line = "%snot used: %.1f s left before the shutdown's %s s deadline (a teleport needs %s s): today's shutdown"
		log("Warn", string.format(line, prefix, timeLeft, tostring(deadline), tostring(minTimeLeft)))
		return finish("NoTime")
	end

	-- Saves first: only players the save unit no longer holds (saved and released) go.
	local sending: { Player } = {}
	local sentIds: { [number]: boolean } = {}
	local isSaved = context.IsSaved
	for _, player in context.Players or Players:GetPlayers() do
		local saved = false
		if isSaved ~= nil then
			local asked, verdict = pcall(isSaved, player)
			saved = asked and verdict == true
		end
		if saved then
			table.insert(sending, player)
			table.insert(result.Sent, player.UserId)
			sentIds[player.UserId] = true
		else
			table.insert(result.Unsaved, player.UserId)
		end
	end
	if #result.Unsaved > 0 then
		local line = "%s%d player(s) kept: their profile is still loaded after the saves (today's shutdown for them)"
		log("Warn", string.format(line, prefix, #result.Unsaved))
	end
	if #sending == 0 then
		return finish(if #result.Unsaved > 0 then "Unsaved" else "NoPlayers")
	end

	local holdUntil = math.min(began + (context.Hold or config.Hold), started + deadline)
	local retryDelay = context.RetryDelay or config.RetryDelay
	local folder = services().MatchmakingService
	local watchLog = context.WatchLog or Log.new("SoftShutdown")
	local adapter = context.Adapter or (require(folder.TeleportAdapter) :: any).default(watchLog)
	local TeleportWatch = require(folder.TeleportWatch) :: any
	local gone: { [number]: boolean } = {}
	local givenUp: { [number]: boolean } = {} -- the watch gave up on them (no retry left in the hold)
	local watch = TeleportWatch.new({
		Teleport = adapter,
		Now = clock,
		FailureDelay = retryDelay,
		FloodedDelay = context.FloodedDelay or config.FloodedDelay,
		LobbyRetry = retryDelay,
		LobbyGiveUp = math.max(0, holdUntil - clock()),
		Delay = context.Delay,
		Kick = function(player: Player, _message: string)
			givenUp[player.UserId] = true -- never a kick here: the player stays for today's shutdown
		end,
		Log = watchLog,
	})

	local onInitFailed: (handler: InitFailedHandler) -> () -> () = context.OnInitFailed
		or function(handler: InitFailedHandler): () -> ()
			local connection = TeleportService.TeleportInitFailed:Connect(function(player: Player, teleportResult: Enum.TeleportResult, message: string)
				handler(player, teleportResult, message)
			end)
			return function()
				connection:Disconnect()
			end
		end
	local onPlayerRemoving: (handler: (player: Player) -> ()) -> () -> () = context.OnPlayerRemoving
		or function(handler: (player: Player) -> ()): () -> ()
			local connection = Players.PlayerRemoving:Connect(handler)
			return function()
				connection:Disconnect()
			end
		end
	local stopInitFailed = onInitFailed(function(player: Player, teleportResult: any, message: string?)
		watch:HandleInitFailed(player, teleportResult, message)
	end)
	local stopLeaving = onPlayerRemoving(function(player: Player)
		if sentIds[player.UserId] then
			gone[player.UserId] = true
		end
		watch:Forget(player)
	end)

	result.Ran = true
	log("Info", string.format("%ssending %d player(s) to a new server, %.1f s into the shutdown", prefix, #sending, began - started))
	task.spawn(function()
		local sent, problem = pcall(watch.Send, watch, {
			Kind = "ToLobby",
			Players = sending,
			PlaceId = context.PlaceId or game.PlaceId,
			Data = { Kind = DATA_KIND },
		})
		if not sent then
			log("Warn", prefix .. "the send failed: " .. tostring(problem))
		end
	end)

	local function waiting(): boolean
		for _, player in sending do
			if not gone[player.UserId] and not givenUp[player.UserId] then
				return true
			end
		end
		return false
	end
	while waiting() and clock() < holdUntil do
		wait(poll)
	end

	for _, player in sending do
		if gone[player.UserId] then
			table.insert(result.Left, player.UserId)
		else
			table.insert(result.Stayed, player.UserId)
			watch:Forget(player) -- no retry after the hold
		end
	end
	stopInitFailed()
	stopLeaving()
	finish("Sent")
	local summary = string.format("%s%d of %d left for a new server in %.1f s", prefix, #result.Left, #sending, result.Waited)
	if #result.Stayed > 0 then
		log("Warn", summary .. string.format("; %d stayed (today's shutdown for them)", #result.Stayed))
	else
		log("Info", summary)
	end
	return result
end

return table.freeze(SoftShutdown)
