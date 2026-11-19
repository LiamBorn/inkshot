--!strict
--[[
	ClientArea — (Chat 46) gets the area a player's next spawn puts the character in to that player's client before
	RespawnService creates the character (user report 2026-10-04: a friend who had just joined fell into the sea right
	after deploying; nobody was credited).

	Why (measured in Studio, handoffs/46-safe-spawn.md): the place runs with Workspace.StreamingEnabled and the active
	map is a Persistent model (MapService). Persistent models travel apart from ordinary replication: they reach a
	client after the experience has loaded (a join), or some time after a new round's map is parented — a character
	created meanwhile can reach the client FIRST, and a client-owned character with no floor falls into the sea.
	  * Workspace.PersistentLoaded(player) fires once that player has been sent every persistent model present at its
	    join. It does NOT fire again for persistent models added later (a new round's map).
	  * Player:RequestStreamAroundAsync does not wait for persistent models (it returned before a just-parented
	    persistent model reached the client); it is cheap (0.01-0.05 s) when the area is already there.

	Prepare(player, position, replacing?) (yields, bounded):
	  1. join: a player is held until its PersistentLoaded (players already present when the tracker started count as
	     loaded);
	  2. map change: a spawn within Respawn.ClientArea.MapSettle seconds of a new persistent map being parented waits
	     for the rest of that time (the engine reports nothing for it; a measured 166-part map took 0.55 s in Studio);
	     both waits together at most MapWait seconds, and only once per player and map (a timeout is not repeated for
	     the same map: a client or an engine that never reports must not slow every later spawn down); never for a
	     spawn that replaces a living character (`replacing`: a match intro / reset re-spawn — holding it would leave
	     the old character over a map that was just removed; the fall guard covers it);
	  3. area: Player:RequestStreamAroundAsync(position, StreamTimeout), protected (non-persistent content).
	Without StreamingEnabled it returns at once; it never raises; the spawn always goes on. The fall guard
	(RespawnModel.HandleWorldFall) is the safety net behind it.

	The live instance listens to the real Workspace / Players; specs pass fakes (Options).
	Owner: Chat 46 (RespawnService, Chat 08).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

local AREA = PlayerConfig.Respawn.ClientArea

local POLL = 0.05 -- seconds between checks while waiting
local LOG_WAIT = 0.25 -- a hold at least this long (a timeout included) is logged

export type Options = {
	Workspace: any?, -- default game.Workspace: StreamingEnabled, PersistentLoaded, ChildAdded
	Players: any?, -- default game.Players: GetPlayers, PlayerRemoving
	Clock: (() -> number)?, -- default os.clock
	Sleep: ((seconds: number) -> ())?, -- default task.wait
	Logger: Log.Logger?,
}

-- What one Prepare did (logged, and returned for specs / diagnostics).
export type Report = {
	Streaming: boolean,
	HadMap: boolean, -- nothing to wait for when Prepare started
	MapSent: boolean, -- ... or it came within MapWait
	MapWaited: number, -- seconds held for the map
	Streamed: boolean, -- RequestStreamAroundAsync returned without an error
	StreamWaited: number, -- seconds it took
}

type Data = {
	_workspace: any,
	_players: any,
	_clock: () -> number,
	_sleep: (seconds: number) -> (),
	_log: Log.Logger,
	_loaded: { [any]: boolean }, -- players whose join's persistent models were sent (or present at Start)
	_mapAt: number, -- Clock() when the newest persistent model was added to Workspace (-inf: none since Start)
	_gaveUp: { [any]: number }, -- player -> the _mapAt its wait timed out for (not held again for that map)
	_connections: { any },
}

local ClientArea = {}
ClientArea.__index = ClientArea

export type ClientArea = typeof(setmetatable({} :: Data, ClientArea))

-- A player's name for the log (fakes in specs are tables with a Name).
local function nameOf(player: any): string
	if type(player) == "table" and type(player.Name) == "string" then
		return player.Name
	end
	return tostring(player)
end

local function isPersistent(instance: Instance): boolean
	return instance:IsA("Model") and (instance :: Model).ModelStreamingMode == Enum.ModelStreamingMode.Persistent
end

function ClientArea.new(options: Options?): ClientArea
	local opts: Options = options or {}
	return setmetatable({
		_workspace = opts.Workspace or game:GetService("Workspace"),
		_players = opts.Players or game:GetService("Players"),
		_clock = opts.Clock or os.clock,
		_sleep = opts.Sleep or function(seconds: number)
			task.wait(seconds)
		end,
		_log = opts.Logger or Log.new("RespawnService"),
		_loaded = {},
		_mapAt = -math.huge,
		_gaveUp = {},
		_connections = {},
	} :: Data, ClientArea)
end

--[[
	Connects the PersistentLoaded / ChildAdded / PlayerRemoving listeners (once, from Init). Players already in the
	game count as loaded: their join happened before anyone listened.
]]
function ClientArea.Start(self: ClientArea)
	for _, player in self._players:GetPlayers() do
		self._loaded[player] = true
	end
	local workspace = self._workspace
	table.insert(
		self._connections,
		workspace.PersistentLoaded:Connect(function(player: any)
			self:NoteSent(player)
		end)
	)
	table.insert(
		self._connections,
		workspace.ChildAdded:Connect(function(child: Instance)
			if isPersistent(child) then
				self:NoteMapAdded()
			end
		end)
	)
	table.insert(
		self._connections,
		self._players.PlayerRemoving:Connect(function(player: any)
			self._loaded[player] = nil
			self._gaveUp[player] = nil
		end)
	)
end

function ClientArea.Destroy(self: ClientArea)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	table.clear(self._loaded)
	table.clear(self._gaveUp)
end

-- Workspace.PersistentLoaded(player): the persistent models present at its join have been sent to `player`.
function ClientArea.NoteSent(self: ClientArea, player: any)
	if not self._loaded[player] then
		self._log:Info("%s: persistent models sent (the map is on its client)", nameOf(player))
	end
	self._loaded[player] = true
end

-- A persistent model (a round's map) was added to Workspace: it is on its way to every client.
function ClientArea.NoteMapAdded(self: ClientArea)
	self._mapAt = self._clock()
end

-- Whether nothing keeps `player`'s client from having the map (true without streaming).
function ClientArea.HasMap(self: ClientArea, player: any): boolean
	if not self._workspace.StreamingEnabled then
		return true
	end
	return self._loaded[player] == true and self._clock() - self._mapAt >= AREA.MapSettle
end

--[[
	(yields) Waits until HasMap(player), the player left, or `timeout` seconds passed. Returns whether the map had
	been sent by then and how long it waited.
]]
function ClientArea.WaitForMap(self: ClientArea, player: any, timeout: number): (boolean, number)
	local started = self._clock()
	while not self:HasMap(player) do
		if self._clock() - started >= timeout or (typeof(player) == "Instance" and player.Parent == nil) then
			return false, self._clock() - started
		end
		self._sleep(POLL)
	end
	return true, self._clock() - started
end

--[[
	(yields, bounded by Respawn.ClientArea.MapWait + StreamTimeout) Gets the area around `position` (the spawn FEET
	point) to `player`'s client before its character is created; `replacing` (a living character is re-spawned) skips
	the map hold. Never raises; returns what it did.
]]
function ClientArea.Prepare(self: ClientArea, player: any, position: Vector3, replacing: boolean?): Report
	local report: Report = {
		Streaming = self._workspace.StreamingEnabled == true,
		HadMap = true,
		MapSent = true,
		MapWaited = 0,
		Streamed = false,
		StreamWaited = 0,
	}
	if not report.Streaming then
		return report
	end
	report.HadMap = self:HasMap(player)
	if not report.HadMap and replacing ~= true then
		if self._gaveUp[player] == self._mapAt then
			report.MapSent = false -- already held the whole MapWait for this map: not again
		else
			report.MapSent, report.MapWaited = self:WaitForMap(player, AREA.MapWait)
			if not report.MapSent then
				self._gaveUp[player] = self._mapAt
			end
		end
	end
	if typeof(player) == "Instance" and player.Parent == nil then
		return report -- left meanwhile: nothing to stream (RespawnModel abandons the spawn)
	end
	local started = self._clock()
	local ok, problem = pcall(function()
		player:RequestStreamAroundAsync(position, AREA.StreamTimeout)
	end)
	report.Streamed = ok
	report.StreamWaited = self._clock() - started
	if not ok then
		self._log:Warn("RequestStreamAroundAsync for %s failed: %s", nameOf(player), tostring(problem))
	end
	if report.MapWaited >= LOG_WAIT then
		self._log:Info(
			"%s: spawn held %.2f s for the map (%s) + %.2f s streaming the spawn area",
			nameOf(player),
			report.MapWaited,
			if report.MapSent then "sent" else "timed out",
			report.StreamWaited
		)
	end
	return report
end

return ClientArea
