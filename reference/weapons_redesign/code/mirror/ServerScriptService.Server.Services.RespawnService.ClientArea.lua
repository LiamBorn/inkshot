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
	(2026-10-12, live fix: slow devices; reference/live_fix_mapready) A "map" is a persistent model named ActiveMap
	(Keys.Instances.ActiveMap) added to Workspace; other persistent models (characters since the streaming fix, lobby
	walkers, the plate) never count. The client confirms each new map: its PaintController
	sends MapReady { MapId } once a new Workspace.ActiveMap is bound and settled, and MatchService (which checked the
	MapId against the active map) calls NoteMapReady(player, current). A client that has confirmed a map once is
	"confirming": for every ActiveMap added after that, HasMap waits for its confirmation instead of the MapSettle timer
	(a slow device took longer than 2 s: the intro over the sea, spawns through the floor); Prepare's MapWait still caps
	the hold. Players that never confirmed anything keep the timers above. Respawn.ClientArea.MapAck = false restores
	the timers for everyone. MatchService's Loading reads HasMap too (RespawnService:HasClientMap).

	The live instance listens to the real Workspace / Players; specs pass fakes (Options).
	Owner: Chat 46 (RespawnService, Chat 08).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

local AREA = PlayerConfig.Respawn.ClientArea
local ACTIVE_MAP = Keys.Instances.ActiveMap -- (2026-10-12) the persistent model clients confirm

local POLL = 0.05 -- seconds between checks while waiting
local LOG_WAIT = 0.25 -- a hold at least this long (a timeout included) is logged

export type Options = {
	Workspace: any?, -- default game.Workspace: StreamingEnabled, PersistentLoaded, ChildAdded
	Players: any?, -- default game.Players: GetPlayers, PlayerRemoving
	Clock: (() -> number)?, -- default os.clock
	Sleep: ((seconds: number) -> ())?, -- default task.wait
	Logger: Log.Logger?,
	-- (2026-10-12) default PlayerConfig.Respawn.ClientArea (specs: a copy with MapAck switched off)
	Config: { MapWait: number, MapSettle: number, StreamTimeout: number, MapAck: boolean? }?,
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
	-- (2026-10-12, live fix: map confirmations)
	_config: { MapWait: number, MapSettle: number, StreamTimeout: number, MapAck: boolean? },
	_mapSerial: number, -- maps (persistent ActiveMap models) added since Start: the map a confirmation is for
	_confirmed: { [any]: number }, -- player -> the _mapSerial its client last confirmed (current MapReady)
	_confirming: { [any]: number }, -- player -> the _mapSerial when its first MapReady came (it confirms maps)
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
		_config = (opts.Config or AREA) :: any,
		_mapSerial = 0,
		_confirmed = {},
		_confirming = {},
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
			-- (2026-10-12) only the map: characters (Persistent since the streaming fix), walkers and plates never count
			if child.Name == ACTIVE_MAP and isPersistent(child) then
				self:NoteMapAdded()
			end
		end)
	)
	table.insert(
		self._connections,
		self._players.PlayerRemoving:Connect(function(player: any)
			self._loaded[player] = nil
			self._gaveUp[player] = nil
			self._confirmed[player] = nil
			self._confirming[player] = nil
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
	table.clear(self._confirmed)
	table.clear(self._confirming)
end

-- Workspace.PersistentLoaded(player): the persistent models present at its join have been sent to `player`.
function ClientArea.NoteSent(self: ClientArea, player: any)
	if not self._loaded[player] then
		self._log:Info("%s: persistent models sent (the map is on its client)", nameOf(player))
	end
	self._loaded[player] = true
end

-- A persistent Workspace.ActiveMap (a round's map) was added: it is on its way to every client.
function ClientArea.NoteMapAdded(self: ClientArea)
	self._mapAt = self._clock()
	self._mapSerial += 1 -- (2026-10-12) the map a confirmation is for
end

--[[
	(2026-10-12, live fix: slow devices) `player`'s client sent MapReady: `current` = its MapId named the active map
	(MatchService checked it; a stale or foreign one is false). Any MapReady makes the client a confirming one; a
	current one confirms the newest ActiveMap.
]]
function ClientArea.NoteMapReady(self: ClientArea, player: any, current: boolean)
	if self._confirming[player] == nil then
		self._confirming[player] = self._mapSerial
	end
	if current and self._confirmed[player] ~= self._mapSerial then
		self._confirmed[player] = self._mapSerial
		local since = self._clock() - self._mapAt
		if since >= LOG_WAIT and since < self._config.MapWait * 4 then
			self._log:Info("%s: map confirmed by its client %.2f s after it was added", nameOf(player), since)
		end
	end
end

-- (2026-10-12) Whether `player`'s client confirmed the newest ActiveMap (diagnostics, specs).
function ClientArea.IsConfirmed(self: ClientArea, player: any): boolean
	return self._confirmed[player] == self._mapSerial
end

--[[
	Whether nothing keeps `player`'s client from having the map (true without streaming). (2026-10-12) A confirming
	client has it once it confirmed the newest ActiveMap; one added after its first confirmation waits for that (no
	timer: slow devices take longer than MapSettle). Everyone else: joined (PersistentLoaded) and MapSettle passed.
]]
function ClientArea.HasMap(self: ClientArea, player: any): boolean
	if not self._workspace.StreamingEnabled then
		return true
	end
	local config = self._config
	if config.MapAck ~= false then
		if self._confirmed[player] == self._mapSerial then
			return true
		end
		local since = self._confirming[player]
		if since ~= nil and since ~= self._mapSerial then
			return false
		end
	end
	return self._loaded[player] == true and self._clock() - self._mapAt >= config.MapSettle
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
			report.MapSent, report.MapWaited = self:WaitForMap(player, self._config.MapWait)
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
		player:RequestStreamAroundAsync(position, self._config.StreamTimeout)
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
			if not report.MapSent then "timed out" elseif self:IsConfirmed(player) then "confirmed" else "sent",
			report.StreamWaited
		)
	end
	return report
end

return ClientArea
