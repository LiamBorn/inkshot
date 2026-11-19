FILE = "ClientArea.lua"
EDITS = [
(
"""	  3. area: Player:RequestStreamAroundAsync(position, StreamTimeout), protected (non-persistent content).
	Without StreamingEnabled it returns at once; it never raises; the spawn always goes on. The fall guard
	(RespawnModel.HandleWorldFall) is the safety net behind it.
""",
"""	  3. area: Player:RequestStreamAroundAsync(position, StreamTimeout), protected (non-persistent content).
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
""",
),
(
"""local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

local AREA = PlayerConfig.Respawn.ClientArea
""",
"""local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

local AREA = PlayerConfig.Respawn.ClientArea
local ACTIVE_MAP = Keys.Instances.ActiveMap -- (2026-10-12) the persistent model clients confirm
""",
),
(
"""	Sleep: ((seconds: number) -> ())?, -- default task.wait
	Logger: Log.Logger?,
}
""",
"""	Sleep: ((seconds: number) -> ())?, -- default task.wait
	Logger: Log.Logger?,
	-- (2026-10-12) default PlayerConfig.Respawn.ClientArea (specs: a copy with MapAck switched off)
	Config: { MapWait: number, MapSettle: number, StreamTimeout: number, MapAck: boolean? }?,
}
""",
),
(
"""	_gaveUp: { [any]: number }, -- player -> the _mapAt its wait timed out for (not held again for that map)
	_connections: { any },
}
""",
"""	_gaveUp: { [any]: number }, -- player -> the _mapAt its wait timed out for (not held again for that map)
	_connections: { any },
	-- (2026-10-12, live fix: map confirmations)
	_config: { MapWait: number, MapSettle: number, StreamTimeout: number, MapAck: boolean? },
	_mapSerial: number, -- maps (persistent ActiveMap models) added since Start: the map a confirmation is for
	_confirmed: { [any]: number }, -- player -> the _mapSerial its client last confirmed (current MapReady)
	_confirming: { [any]: number }, -- player -> the _mapSerial when its first MapReady came (it confirms maps)
}
""",
),
(
"""		_log = opts.Logger or Log.new("RespawnService"),
		_loaded = {},
		_mapAt = -math.huge,
		_gaveUp = {},
		_connections = {},
	} :: Data, ClientArea)
end
""",
"""		_log = opts.Logger or Log.new("RespawnService"),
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
""",
),
(
"""		workspace.ChildAdded:Connect(function(child: Instance)
			if isPersistent(child) then
				self:NoteMapAdded()
			end
		end)
""",
"""		workspace.ChildAdded:Connect(function(child: Instance)
			-- (2026-10-12) only the map: characters (Persistent since the streaming fix), walkers and plates never count
			if child.Name == ACTIVE_MAP and isPersistent(child) then
				self:NoteMapAdded()
			end
		end)
""",
),
(
"""		self._players.PlayerRemoving:Connect(function(player: any)
			self._loaded[player] = nil
			self._gaveUp[player] = nil
		end)
""",
"""		self._players.PlayerRemoving:Connect(function(player: any)
			self._loaded[player] = nil
			self._gaveUp[player] = nil
			self._confirmed[player] = nil
			self._confirming[player] = nil
		end)
""",
),
(
"""	table.clear(self._connections)
	table.clear(self._loaded)
	table.clear(self._gaveUp)
end
""",
"""	table.clear(self._connections)
	table.clear(self._loaded)
	table.clear(self._gaveUp)
	table.clear(self._confirmed)
	table.clear(self._confirming)
end
""",
),
(
"""-- A persistent model (a round's map) was added to Workspace: it is on its way to every client.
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
""",
"""-- A persistent Workspace.ActiveMap (a round's map) was added: it is on its way to every client.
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
""",
),
(
"""	report.HadMap = self:HasMap(player)
	if not report.HadMap and replacing ~= true then
		if self._gaveUp[player] == self._mapAt then
			report.MapSent = false -- already held the whole MapWait for this map: not again
		else
			report.MapSent, report.MapWaited = self:WaitForMap(player, AREA.MapWait)
""",
"""	report.HadMap = self:HasMap(player)
	if not report.HadMap and replacing ~= true then
		if self._gaveUp[player] == self._mapAt then
			report.MapSent = false -- already held the whole MapWait for this map: not again
		else
			report.MapSent, report.MapWaited = self:WaitForMap(player, self._config.MapWait)
""",
),
(
"""	local ok, problem = pcall(function()
		player:RequestStreamAroundAsync(position, AREA.StreamTimeout)
	end)
""",
"""	local ok, problem = pcall(function()
		player:RequestStreamAroundAsync(position, self._config.StreamTimeout)
	end)
""",
),
(
"""		self._log:Info(
			"%s: spawn held %.2f s for the map (%s) + %.2f s streaming the spawn area",
			nameOf(player),
			report.MapWaited,
			if report.MapSent then "sent" else "timed out",
			report.StreamWaited
		)
""",
"""		self._log:Info(
			"%s: spawn held %.2f s for the map (%s) + %.2f s streaming the spawn area",
			nameOf(player),
			report.MapWaited,
			if not report.MapSent then "timed out" elseif self:IsConfirmed(player) then "confirmed" else "sent",
			report.StreamWaited
		)
""",
),
]
