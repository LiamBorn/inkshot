--!strict
--[[
	MapAck — (2026-10-12, live fix: slow devices; reference/live_fix_mapready) tells the server this client has each
	new Workspace.ActiveMap: the MapReady message { MapId }. RespawnService then holds this player's spawn until the
	map is confirmed (instead of the fixed 2 s MapSettle; at most PlayerConfig.Respawn.ClientArea.MapWait) and
	MatchService holds Loading until every player's client confirmed it (MatchConfig.MapReady.MaxWait), so a slow
	device no longer sees the intro over the sea or spawns through a floor it does not have yet.

	PaintController calls Track(map) right after it bound a new ActiveMap (and once at Start for the map already
	there). The map is a Persistent model (it arrives as one unit); it counts as here once no part was added under it
	for Quiet seconds and at least MinFrames frames passed, or Cap seconds after Track at the latest. Then one
	MapReady per map instance: MapId = the MapId match attribute (set before the server parents a round's map), else
	MatchConfig.Map.LobbyMapId (the lobby map has no match). The server ignores a MapId that is not the active map's.

	MapAck.new(options?) -> tracker; :Start() (live: steps on Heartbeat); :Track(map); :Step() -> sent MapId?;
	:Inspect() -> { Watching, Sent = { { MapId, After } } }; :Destroy(). Options replace the live pieces (specs).
	Owner: live fix 2026-10-12 (PaintController: Chat 04).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

local MESSAGE = "MapReady"
local MAP_ID_ATTRIBUTE = Keys.MatchAttributes.MapId
local SENT_LIMIT = 8 -- Inspect keeps the last few sends

export type Options = {
	Root: any?, -- where the MapId match attribute lives (default ReplicatedStorage)
	Send: ((mapId: string) -> ())?, -- default Net.Client.Fire("MapReady", { MapId = mapId }), protected
	Clock: (() -> number)?, -- default os.clock
	LobbyMapId: string?, -- default MatchConfig.Map.LobbyMapId
	Quiet: number?, -- seconds without a new part under the map (default 0.15)
	MinFrames: number?, -- Steps after Track before it may send (default 2)
	Cap: number?, -- seconds after Track at the latest (default 4)
	Logger: Log.Logger?,
}

type Watch = {
	Map: Instance,
	Since: number, -- Clock() at Track
	ChangedAt: number, -- Clock() of the latest part added under it
	Frames: number,
	Connection: any,
}

type Data = {
	_root: any,
	_send: (mapId: string) -> (),
	_clock: () -> number,
	_lobbyMapId: string?,
	_quiet: number,
	_minFrames: number,
	_cap: number,
	_log: Log.Logger,
	_watch: Watch?,
	_done: { [Instance]: boolean }, -- map instances already confirmed ((audit 2026-11-12) a plain table, pruned)
	_sent: { { MapId: string, After: number } },
	_heartbeat: any,
}

local MapAck = {}
MapAck.__index = MapAck

export type MapAck = typeof(setmetatable({} :: Data, MapAck))

local function liveSend(mapId: string)
	local Net = require(ReplicatedStorage.Shared.Networking.Net) :: any
	local ok, problem = pcall(Net.Client.Fire, MESSAGE, { MapId = mapId })
	if not ok then
		warn("[MapAck] MapReady failed: " .. tostring(problem))
	end
end

function MapAck.new(options: Options?): MapAck
	local opts: Options = options or {}
	return setmetatable({
		_root = opts.Root or ReplicatedStorage,
		_send = opts.Send or liveSend,
		_clock = opts.Clock or os.clock,
		_lobbyMapId = if opts.LobbyMapId ~= nil then opts.LobbyMapId else MatchConfig.Map.LobbyMapId,
		_quiet = opts.Quiet or 0.15,
		_minFrames = opts.MinFrames or 2,
		_cap = opts.Cap or 4,
		_log = opts.Logger or Log.new("MapAck"),
		_watch = nil,
		_done = {}, -- (audit 2026-11-12, client_gameplay#45) was weak-keyed: an Instance key could vanish
		_sent = {},
		_heartbeat = nil,
	} :: Data, MapAck)
end

-- Live: Step every frame (Heartbeat).
function MapAck.Start(self: MapAck)
	if self._heartbeat ~= nil then
		return
	end
	self._heartbeat = RunService.Heartbeat:Connect(function()
		self:Step()
	end)
end

function MapAck._stopWatch(self: MapAck)
	local watch = self._watch
	if watch ~= nil then
		watch.Connection:Disconnect()
		self._watch = nil
	end
end

-- A new ActiveMap (nil: none): watch it until it settled (a map instance already confirmed is not sent again).
function MapAck.Track(self: MapAck, map: Instance?)
	self:_stopWatch()
	if map == nil or self._done[map] then
		return
	end
	local now = self._clock()
	local watch: Watch = { Map = map, Since = now, ChangedAt = now, Frames = 0, Connection = nil :: any }
	watch.Connection = map.DescendantAdded:Connect(function(descendant: Instance)
		if descendant:IsA("BasePart") then
			watch.ChangedAt = self._clock()
		end
	end)
	self._watch = watch
end

-- The MapId to confirm: the MapId match attribute, else the lobby map.
function MapAck._mapId(self: MapAck): string?
	local attribute = self._root:GetAttribute(MAP_ID_ATTRIBUTE)
	if type(attribute) == "string" and attribute ~= "" then
		return attribute
	end
	return self._lobbyMapId
end

-- One frame: sends MapReady once the watched map settled (or the cap passed). Returns the MapId sent, if any.
function MapAck.Step(self: MapAck): string?
	local watch = self._watch
	if watch == nil then
		return nil
	end
	local map = watch.Map
	if map.Parent == nil then
		self:_stopWatch() -- gone before it settled: the next map is tracked on its own
		return nil
	end
	watch.Frames += 1
	local now = self._clock()
	local settled = watch.Frames >= self._minFrames and now - watch.ChangedAt >= self._quiet
	if not settled and now - watch.Since < self._cap then
		return nil
	end
	self:_stopWatch()
	for old in self._done do
		if old.Parent == nil then
			self._done[old] = nil -- (audit 2026-11-12) maps that left the place are forgotten
		end
	end
	self._done[map] = true
	local mapId = self:_mapId()
	if mapId == nil then
		return nil
	end
	local after = now - watch.Since
	table.insert(self._sent, { MapId = mapId, After = after })
	if #self._sent > SENT_LIMIT then
		table.remove(self._sent, 1)
	end
	if not settled then
		self._log:Info("map %s still changing %.1f s after it came: confirmed anyway", mapId, after)
	end
	self._send(mapId)
	return mapId
end

function MapAck.Inspect(self: MapAck): { [string]: any }
	local sent = {}
	for _, entry in self._sent do
		table.insert(sent, { MapId = entry.MapId, After = entry.After })
	end
	return { Watching = self._watch ~= nil, Sent = sent }
end

function MapAck.Destroy(self: MapAck)
	self:_stopWatch()
	if self._heartbeat ~= nil then
		self._heartbeat:Disconnect()
		self._heartbeat = nil
	end
end

return MapAck
