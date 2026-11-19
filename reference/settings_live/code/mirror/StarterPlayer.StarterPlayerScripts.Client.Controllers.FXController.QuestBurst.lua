--!strict
--[[
	QuestBurst — the weekly-quest reward eruption (reference/quests/PLAN.md §5, CONTRACT.md §6). FXController owns one
	(the Notify "QuestComplete" handler, FXController:QuestBurst(data), Studio DevBridge "QuestBurst"); everything it
	needs from the game comes in through Effects, so specs run it on detached instances with a fake clock.

	What a completion shows (PLAN §5.1), from the player's character (their chest):
	  0 s        the pop: the coin flare (CoinDrop's burst sprite), a big CoinBurst sparkle, the CoinPickup cue pitched
	             up (Effects.Pop)
	  0-0.8 s    the fountain: pieces(Amount) coins (QuestConfig.Burst: Amount x PiecesPerCoin within MinPieces..MaxPieces,
	             250 -> 25, 500 -> 50, 1,000 -> 60) in Timing.Waves quick waves, each piece launched like a splat's
	             bonus coin (CoinDrop's second fountain: higher, a little bigger)
	  0.6-1.8 s  the rain: they land around the player (within about 8 studs), bounce, splat gold and hover (CoinDrop)
	  1.8 s ->   the pour back: every coin streams into the player (CoinDrop's homing), quickest first; the owner hears a
	             pickup tick per coin, at most Timing.TickRate a second, the pitch rising (Effects.Pickup)
	The pieces are only the look: the server has paid the real amount already. The burst runs its own CoinDrop copies
	(one per wave, so each streams in at its own pace) with its own limits (Burst.MaxPieces a burst, Burst.MaxConcurrent
	bursts at once); the splat coins' CoinDrop and its caps (MaxPieces 24 a drop, MaxLive 96) are never touched.
	Particles go through FXController's recipes (its per-frame particle slots); the coins are billboard sprites
	(CoinDrop), so no new particle texture (AudioFX/Quality.spec).

	Who and when (PLAN §5.2):
	  mine, deployed and alive    at once, from my character; the coins pour back into it
	  mine, splatted              waits for the respawn
	  mine, round-end show        waits until it is over (Effects.ShowRunning: MatchPhase Ended / Results or a round-end
	                              screen showing)
	  mine, in the lobby          from the lobby's display puppet once the main lobby screen shows (Effects.LobbyAnchor:
	                              nil under the shop, loadouts, the bundle card or the showroom); the coins hover around it
	  someone else's              only while I'm deployed, on their character, the coins pouring into them; the pop only
	                              (positional), no pickup ticks; skipped beyond Burst.ViewDistance from my camera, during
	                              the round-end show, or when their character doesn't show within Timing.OtherWait
	  several                     per player one after another, Burst.Gap apart (start to start), smallest reward first
	                              (two quests one splat finished arrive together: Timing.Settle); at most
	                              Burst.MaxConcurrent at once, mine first
	My own completion holds its coins off the lobby's coin counter (QuestEvents.hold, from the Notify) until the burst's
	coins have landed (or Timing.HoldSeconds), and drives the HUD call-out (QuestEvents.Started / Counted / Finished).

		QuestBurst.new({ Parent, Effects, Random? }) -> QuestBurst
		:Notify(payload) -> boolean      the server's Notify { Kind = "QuestComplete", Text, Data = { UserId, CombatantId?,
		                                 Slot, Tier, Week, Reward = { Kind, Amount } } } (CONTRACT.md §4): queued
		:Queue(data) -> boolean          { Amount, Kind?, Text?, UserId?, CombatantId?, Owner?, Position? (a fixed spot),
		                                 Key?, Slot? }: previews / FXController:QuestBurst
		:Step(dt)   :Clear()   :GetState() -> State   :Destroy()
		QuestBurst.pieces(amount) -> number    QuestBurst.waves(pieces) -> { number }    (pure)

	Owner: weekly quests build, client helper, 2026-10-10.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)

local CoinDrop = require(script.Parent.CoinDrop)

-- QuestController.QuestEvents (the HUD call-out and the lobby counter's hold listen there); optional.
local function findEvents(): any
	local controllers = script.Parent.Parent
	local unit = if controllers ~= nil then controllers:FindFirstChild("QuestController") else nil
	local module = if unit ~= nil then unit:FindFirstChild("QuestEvents") else nil
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			return result
		end
	end
	return nil
end

local QuestEvents = findEvents()

local BURST = QuestConfig.Burst
local COIN = FXConfig.CoinDrop

export type GroundCast = CoinDrop.GroundCast

export type Effects = {
	Now: () -> number,
	LocalUserId: () -> number?,
	LocalId: () -> number?, -- my CombatantId
	Deployed: () -> boolean, -- I'm in the running round
	ShowRunning: () -> boolean, -- the round-end show / results
	Alive: (combatantId: number) -> boolean,
	Anchor: (combatantId: number) -> Vector3?, -- a combatant's chest (nil: no puppet)
	LobbyAnchor: () -> Vector3?, -- the lobby display puppet's chest while the main lobby screen shows, else nil
	Camera: () -> Vector3?,
	Floor: (position: Vector3) -> number?, -- the ground's height under a point (nil: none)
	Ground: GroundCast?, -- the coins' collision with the map
	Pop: (position: Vector3, owner: boolean) -> (),
	Pickup: (position: Vector3, chain: number) -> (), -- the owner's tick (already throttled)
	Land: (position: Vector3, normal: Vector3) -> (), -- a coin's first landing (already throttled)
	Trace: ((effect: string, position: Vector3?, detail: string?) -> ())?,
}

export type Options = {
	Parent: Instance,
	Effects: Effects,
	Random: Random?,
}

export type QueueData = {
	Amount: number,
	Kind: string?,
	Text: string?,
	UserId: number?,
	CombatantId: number?,
	Owner: boolean?,
	Position: Vector3?,
	Key: string?,
	Slot: number?,
}

type Entry = {
	Key: string,
	UserId: number?,
	CombatantId: number?,
	Owner: boolean,
	Amount: number,
	Kind: string,
	Text: string,
	Slot: number,
	Pieces: number,
	QueuedAt: number,
	Position: Vector3?,
}

type Active = {
	Entry: Entry,
	Folder: Folder,
	Drops: { CoinDrop.CoinDrop },
	Waves: { number },
	NextWave: number,
	Age: number,
	Origin: Vector3,
	Lobby: boolean,
	Poured: boolean,
	Spawned: number,
	Collected: number,
	Counted: number,
	LandAt: number,
	Live: number,
}

export type BurstInfo = {
	Key: string,
	Owner: boolean,
	Amount: number,
	Pieces: number,
	Spawned: number,
	Collected: number,
	Live: number,
	Age: number,
	Lobby: boolean,
	Poured: boolean,
}

export type State = {
	Queued: number,
	Active: number,
	Played: number,
	Skipped: number,
	Spawned: number, -- pieces launched, all bursts
	Collected: number, -- pieces poured back, all bursts
	Ticks: number, -- the owner's pickup ticks played
	Live: number, -- coins of the running bursts
	Queue: { { Key: string, Owner: boolean, Amount: number, Waited: number } },
	Bursts: { BurstInfo },
}

local QuestBurst = {}
QuestBurst.__index = QuestBurst

QuestBurst.Timing = table.freeze({
	Waves = 3, -- the fountain's quick waves (more when MaxPieces outgrows CoinDrop's per-drop cap)
	WaveGap = 0.15, -- seconds between two waves
	PourAt = 1.8, -- seconds after the pop: every coin pours back in (Edit-mode preview: the last wave lands ~1.8 s)
	MaxTime = 6, -- a burst ends by then whatever happens
	Settle = 0.1, -- a queued burst waits this long (quests one splat finished arrive together: smallest first)
	TickRate = 12, -- the owner's pickup ticks per second at most
	ChainGap = 0.5, -- a pause this long starts the tick's pitch over
	LandRate = 10, -- landing splats (gold drops + SplatSmall) per second and burst at most
	OtherWait = 6, -- someone else's burst waits at most this long for their character
	HoldSeconds = 6, -- my coins stay off the lobby's counter at most this long once the eruption starts
	-- (lead, playtest 2026-10-10) ... and at most this long while it waits in the queue (a quest paid during the
	-- round-end show erupts in the lobby ~25 s later; a 6 s hold from the Notify had run out by then)
	HoldQueuedSeconds = 90,
	QueueMax = 8,
})

local TIMING = QuestBurst.Timing

type Fields = {
	_parent: Instance,
	_effects: Effects,
	_rng: Random,
	_queue: { Entry },
	_active: { Active },
	_lastStart: { [string]: number },
	_keys: { [string]: boolean },
	_serial: number,
	_played: number,
	_skipped: number,
	_spawned: number,
	_collected: number,
	_ticks: number,
	_tickAt: number,
	_tickChain: number,
	_destroyed: boolean,
}

export type QuestBurst = typeof(setmetatable({} :: Fields, QuestBurst))

------------------------------------------------------------------------------------------------
-- Pure helpers
------------------------------------------------------------------------------------------------

local function num(value: any): number?
	return if type(value) == "number" and value == value and math.abs(value) ~= math.huge then value else nil
end

local function str(value: any): string?
	return if type(value) == "string" and value ~= "" then value else nil
end

-- Coin pieces for a reward of `amount`: Amount x PiecesPerCoin, kept within MinPieces..MaxPieces (0 for nothing).
function QuestBurst.pieces(amount: number): number
	local value = num(amount)
	if value == nil or value <= 0 then
		return 0
	end
	return math.clamp(math.floor(value * BURST.PiecesPerCoin + 0.5), BURST.MinPieces, BURST.MaxPieces)
end

-- The fountain's waves: `pieces` split as evenly as can be, the first waves taking the remainder; never more in a
-- wave than one CoinDrop spawn allows (FXConfig.CoinDrop.MaxPieces).
function QuestBurst.waves(pieces: number): { number }
	local n = math.max(0, math.floor(num(pieces) or 0))
	if n == 0 then
		return {}
	end
	local count = math.min(math.max(TIMING.Waves, math.ceil(n / COIN.MaxPieces)), n)
	local base = n // count
	local extra = n % count
	local list: { number } = {}
	for index = 1, count do
		list[index] = base + (if index <= extra then 1 else 0)
	end
	return list
end

local function ownerKey(entry: Entry): string
	return if entry.UserId ~= nil then tostring(entry.UserId) else entry.Key
end

------------------------------------------------------------------------------------------------
-- Life cycle
------------------------------------------------------------------------------------------------

function QuestBurst.new(options: Options): QuestBurst
	local fields: Fields = {
		_parent = options.Parent,
		_effects = options.Effects,
		_rng = options.Random or Random.new(),
		_queue = {},
		_active = {},
		_lastStart = {},
		_keys = {},
		_serial = 0,
		_played = 0,
		_skipped = 0,
		_spawned = 0,
		_collected = 0,
		_ticks = 0,
		_tickAt = -math.huge,
		_tickChain = 0,
		_destroyed = false,
	}
	return setmetatable(fields, QuestBurst)
end

local function trace(self: QuestBurst, effect: string, position: Vector3?, detail: string?)
	local fn = self._effects.Trace
	if fn ~= nil then
		pcall(fn, effect, position, detail)
	end
end

function QuestBurst.Queue(self: QuestBurst, data: QueueData): boolean
	if self._destroyed or type(data) ~= "table" then
		return false
	end
	local amount = num(data.Amount) or 0
	local pieces = QuestBurst.pieces(amount)
	if pieces <= 0 then
		return false
	end
	self._serial += 1
	local key = str(data.Key) or ("Burst:" .. self._serial)
	if self._keys[key] then
		return false -- the same quest twice (a repeated message)
	end
	local userId = num(data.UserId)
	local owner = if data.Owner ~= nil then data.Owner == true else (userId ~= nil and userId == self._effects.LocalUserId())
	if #self._queue >= TIMING.QueueMax then
		-- full: someone else's oldest burst gives way, never mine
		local dropped = false
		for index, entry in self._queue do
			if not entry.Owner then
				table.remove(self._queue, index)
				self._skipped += 1
				dropped = true
				break
			end
		end
		if not dropped then
			return false
		end
	end
	self._keys[key] = true
	local position = data.Position
	local entry: Entry = {
		Key = key,
		UserId = userId,
		CombatantId = num(data.CombatantId),
		Owner = owner,
		Amount = amount,
		Kind = str(data.Kind) or "Coins",
		Text = if type(data.Text) == "string" then data.Text else "",
		Slot = num(data.Slot) or 0,
		Pieces = pieces,
		QueuedAt = self._effects.Now(),
		Position = if typeof(position) == "Vector3" then position else nil,
	}
	table.insert(self._queue, entry)
	trace(self, "QuestBurstQueued", entry.Position, string.format("%s %d (%d pieces)%s", key, amount, pieces, if owner then " mine" else ""))
	return true
end

function QuestBurst.Notify(self: QuestBurst, payload: any): boolean
	if type(payload) ~= "table" or payload.Kind ~= "QuestComplete" then
		return false
	end
	local data = if type(payload.Data) == "table" then payload.Data else {}
	local reward = if type(data.Reward) == "table" then data.Reward else {}
	local userId = num(data.UserId)
	local kind = str(reward.Kind) or "Coins"
	local amount = num(reward.Amount) or 0
	local key = string.format("Quest:%s:%s:%s", tostring(userId), tostring(data.Week), tostring(data.Slot))
	local queued = self:Queue({
		Amount = amount,
		Kind = kind,
		Text = str(payload.Text) or str(data.Text) or "",
		UserId = userId,
		CombatantId = num(data.CombatantId),
		Key = key,
		Slot = num(data.Slot),
	})
	if queued and userId ~= nil and userId == self._effects.LocalUserId() and kind == "Coins" and QuestEvents ~= nil then
		QuestEvents.hold(key, amount, TIMING.HoldQueuedSeconds) -- the lobby's counter waits for the coins to land
	end
	return queued
end

-- "Now" (with the spot it erupts from and whether that is the lobby puppet), "Wait" or "Skip".
function QuestBurst._Readiness(self: QuestBurst, entry: Entry, now: number): (string, Vector3?, boolean)
	local effects = self._effects
	local fixed = entry.Position
	if fixed ~= nil then
		if not entry.Owner then
			local camera = effects.Camera()
			if camera ~= nil and (fixed - camera).Magnitude > BURST.ViewDistance then
				return "Skip", nil, false
			end
		end
		return "Now", fixed, false
	end
	if entry.Owner then
		if effects.ShowRunning() then
			return "Wait", nil, false
		end
		if effects.Deployed() then
			local id = effects.LocalId()
			if id ~= nil and effects.Alive(id) then
				local anchor = effects.Anchor(id)
				if anchor ~= nil then
					return "Now", anchor, false
				end
			end
			return "Wait", nil, false -- splatted: after the respawn
		end
		local lobby = effects.LobbyAnchor()
		if lobby ~= nil then
			return "Now", lobby, true
		end
		return "Wait", nil, false
	end
	local id = entry.CombatantId
	if id == nil or not effects.Deployed() or effects.ShowRunning() or now - entry.QueuedAt > TIMING.OtherWait then
		return "Skip", nil, false
	end
	if not effects.Alive(id) then
		return "Wait", nil, false
	end
	local anchor = effects.Anchor(id)
	if anchor == nil then
		return "Wait", nil, false
	end
	local camera = effects.Camera()
	if camera ~= nil and (anchor - camera).Magnitude > BURST.ViewDistance then
		return "Skip", nil, false
	end
	return "Now", anchor, false
end

-- Where the coins pour (the player now), nil when nowhere (they fade).
function QuestBurst._Target(self: QuestBurst, active: Active): Vector3?
	local effects = self._effects
	local entry = active.Entry
	if entry.Position ~= nil then
		return entry.Position
	end
	if active.Lobby then
		return effects.LobbyAnchor() or active.Origin -- (a screen over the lobby: the puppet's spot)
	end
	local id = if entry.Owner then effects.LocalId() else entry.CombatantId
	if id == nil or not effects.Alive(id) then
		return nil
	end
	return effects.Anchor(id)
end

function QuestBurst._Collected(self: QuestBurst, active: Active, position: Vector3)
	active.Collected += 1
	self._collected += 1
	local entry = active.Entry
	if not entry.Owner then
		return -- someone else's: no ticks
	end
	local counted = math.min(entry.Amount, math.floor(entry.Amount * active.Collected / math.max(active.Spawned, 1) + 0.5))
	if counted > active.Counted then
		active.Counted = counted
		if QuestEvents ~= nil then
			QuestEvents.Counted:Fire(entry.Key, counted, entry.Amount)
		end
	end
	local now = self._effects.Now()
	if now - self._tickAt >= 1 / TIMING.TickRate - 1e-6 then
		if now - self._tickAt > TIMING.ChainGap then
			self._tickChain = 0
		end
		self._tickAt = now
		self._tickChain += 1
		self._ticks += 1
		self._effects.Pickup(position, self._tickChain)
	end
end

function QuestBurst._Landed(self: QuestBurst, active: Active, position: Vector3, normal: Vector3)
	local now = self._effects.Now()
	if now - active.LandAt >= 1 / TIMING.LandRate - 1e-6 then
		active.LandAt = now
		self._effects.Land(position, normal)
	end
end

function QuestBurst._Start(self: QuestBurst, entry: Entry, origin: Vector3, lobby: boolean, now: number)
	local folder = Instance.new("Folder")
	folder.Name = "QuestBurst"
	folder.Parent = self._parent
	local active: Active = {
		Entry = entry,
		Folder = folder,
		Drops = {},
		Waves = QuestBurst.waves(entry.Pieces),
		NextWave = 1,
		Age = 0,
		Origin = origin,
		Lobby = lobby,
		Poured = false,
		Spawned = 0,
		Collected = 0,
		Counted = 0,
		LandAt = -math.huge,
		Live = 0,
	}
	local effects = self._effects
	for _ = 1, #active.Waves do
		local drop = CoinDrop.new({
			Parent = folder,
			-- the lobby's puppet stands on a pedestal in the air: its coins hover around it (no ground)
			Ground = if lobby then nil else effects.Ground,
			Random = self._rng,
			OnCollect = function(position: Vector3, _chain: number)
				self:_Collected(active, position)
			end,
			OnLand = function(position: Vector3, normal: Vector3)
				self:_Landed(active, position, normal)
			end,
		})
		table.insert(active.Drops, drop)
	end
	table.insert(self._active, active)
	self._lastStart[ownerKey(entry)] = now
	pcall(effects.Pop, origin, entry.Owner)
	if entry.Owner and QuestEvents ~= nil then
		if QuestEvents.extend ~= nil then
			QuestEvents.extend(entry.Key, TIMING.HoldSeconds) -- from now on the coins land within HoldSeconds
		end
		QuestEvents.Started:Fire({ Key = entry.Key, Text = entry.Text, Amount = entry.Amount, Kind = entry.Kind, Lobby = lobby })
	end
	trace(self, "QuestBurst", origin, string.format("%s %d (%d pieces)%s%s", entry.Key, entry.Amount, entry.Pieces, if entry.Owner then " mine" else "", if lobby then " lobby" else ""))
end

-- The waves due by now, each from where the player is (every piece a bonus piece: the higher fountain).
function QuestBurst._SpawnWaves(self: QuestBurst, active: Active)
	while active.NextWave <= #active.Waves and active.Age >= (active.NextWave - 1) * TIMING.WaveGap - 1e-6 do
		local index = active.NextWave
		active.NextWave += 1
		local count = active.Waves[index]
		local floorY = if active.Lobby then nil else self._effects.Floor(active.Origin)
		local spawned = active.Drops[index]:Spawn(active.Origin, count, floorY, count)
		active.Spawned += spawned
		self._spawned += spawned
	end
end

function QuestBurst._Finish(self: QuestBurst, active: Active)
	for _, drop in active.Drops do
		drop:Destroy()
	end
	active.Folder:Destroy()
	self._played += 1
	local entry = active.Entry
	if entry.Owner and QuestEvents ~= nil then
		if active.Counted < entry.Amount then
			active.Counted = entry.Amount
			QuestEvents.Counted:Fire(entry.Key, entry.Amount, entry.Amount)
		end
		QuestEvents.Finished:Fire(entry.Key)
		QuestEvents.release(entry.Key) -- the lobby's counter counts the coins in
	end
end

function QuestBurst._Pick(self: QuestBurst, now: number)
	local queue = self._queue
	if #queue == 0 then
		return
	end
	table.sort(queue, function(a: Entry, b: Entry): boolean
		if a.Owner ~= b.Owner then
			return a.Owner
		end
		local ka, kb = ownerKey(a), ownerKey(b)
		if ka ~= kb then
			return ka < kb
		end
		if a.Amount ~= b.Amount then
			return a.Amount < b.Amount -- smallest reward first
		end
		if a.Slot ~= b.Slot then
			return a.Slot < b.Slot
		end
		return a.QueuedAt < b.QueuedAt
	end)
	local considered: { [string]: boolean } = {}
	local index = 1
	while index <= #queue do
		local entry = queue[index]
		local who = ownerKey(entry)
		local remove = false
		if not considered[who] and now - entry.QueuedAt >= TIMING.Settle - 1e-6 then
			considered[who] = true -- one per player at a time: theirs go in order
			local verdict, origin, lobby = self:_Readiness(entry, now)
			if verdict == "Skip" then
				remove = true
				self._skipped += 1
				trace(self, "QuestBurstSkipped", nil, entry.Key)
			elseif verdict == "Now" and origin ~= nil and #self._active < BURST.MaxConcurrent
				and now - (self._lastStart[who] or -math.huge) >= BURST.Gap - 1e-6 then
				remove = true
				self:_Start(entry, origin :: Vector3, lobby, now)
			end
		elseif not considered[who] then
			considered[who] = true
		end
		if remove then
			table.remove(queue, index)
		else
			index += 1
		end
	end
end

function QuestBurst.Step(self: QuestBurst, dt: number)
	if self._destroyed then
		return
	end
	local now = self._effects.Now()
	self:_Pick(now)
	local step = math.max(dt, 0)
	local index = 1
	while index <= #self._active do
		local active = self._active[index]
		active.Age += step
		local target = self:_Target(active)
		if target ~= nil and active.NextWave <= #active.Waves then
			active.Origin = target -- the later waves leave from where the player is now
		end
		self:_SpawnWaves(active)
		if not active.Poured and active.Age >= TIMING.PourAt - 1e-6 then
			active.Poured = true
			for _, drop in active.Drops do
				drop:CollectAll()
			end
		end
		local pull = if active.Poured then target else nil
		local live = 0
		for _, drop in active.Drops do
			drop:Step(step, pull)
			live += drop:GetState().Live
		end
		active.Live = live
		local finished = active.NextWave > #active.Waves and active.Poured and live == 0
		if finished or active.Age >= TIMING.MaxTime then
			self:_Finish(active)
			table.remove(self._active, index)
		else
			index += 1
		end
	end
end

-- Everything stops: running bursts end (their call-outs finish, the lobby counter gets its coins), the queue empties.
function QuestBurst.Clear(self: QuestBurst)
	for _, active in self._active do
		self:_Finish(active)
	end
	table.clear(self._active)
	for _, entry in self._queue do
		if entry.Owner and QuestEvents ~= nil then
			QuestEvents.release(entry.Key)
		end
	end
	table.clear(self._queue)
end

function QuestBurst.GetState(self: QuestBurst): State
	local now = self._effects.Now()
	local queue = {}
	for _, entry in self._queue do
		table.insert(queue, { Key = entry.Key, Owner = entry.Owner, Amount = entry.Amount, Waited = now - entry.QueuedAt })
	end
	local bursts: { BurstInfo } = {}
	local live = 0
	for _, active in self._active do
		live += active.Live
		table.insert(bursts, {
			Key = active.Entry.Key,
			Owner = active.Entry.Owner,
			Amount = active.Entry.Amount,
			Pieces = active.Entry.Pieces,
			Spawned = active.Spawned,
			Collected = active.Collected,
			Live = active.Live,
			Age = active.Age,
			Lobby = active.Lobby,
			Poured = active.Poured,
		})
	end
	return {
		Queued = #self._queue,
		Active = #self._active,
		Played = self._played,
		Skipped = self._skipped,
		Spawned = self._spawned,
		Collected = self._collected,
		Ticks = self._ticks,
		Live = live,
		Queue = queue,
		Bursts = bursts,
	}
end

function QuestBurst.Destroy(self: QuestBurst)
	self:Clear()
	self._destroyed = true
end

return QuestBurst
