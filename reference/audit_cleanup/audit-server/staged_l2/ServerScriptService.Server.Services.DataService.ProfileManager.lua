--!strict
--[[
	DataService/ProfileManager — loads, locks, mutates and saves player profiles on a store
	(RobloxDataStore or MockDataStore). DataService wires it to Players/Net; specs drive it directly
	with a MockDataStore and a fake clock. Every dependency (store, clocks, wait, spawn, kick, ids) is
	injected, so nothing here touches Roblox services.

	Stored value per key (the "record", format DataConfig.RecordFormat):
	  { Format, Profile, Session = { SessionId, JobId, PlaceId, LockedAt, Heartbeat }?,
	    CreatedAt, SavedAt, SaveCount, LoadCount, MigrationBackup? }
	A value without Format is a legacy (version 0) profile and is wrapped on load.

	Session lock (all through UpdateAsync, so check-and-set is atomic):
	  * load: free or own lock -> take it; foreign lock with a heartbeat older than SessionLockTimeout
	    -> steal it; otherwise wait LockRetryInterval and retry. After LockWaitMax (audit 2026-11-12, server_meta#3) a
	    lock whose heartbeat is LockStealAge old is stolen; a fresher one fails the load (the player is kicked with
	    Messages.StillSaving, "rejoin in a minute"): that healthy server's last save must not be thrown away.
	  * every save refreshes the heartbeat and only writes while the lock is still ours; a save that
	    finds a foreign lock marks the session lost, stops saving and kicks the player.
	  * leave/shutdown: final save that clears the lock.
	Requests: retried with exponential backoff (non-retryable errors fail at once), budget-aware
	(autosaves keep a reserve for joins/leaves), one save in flight per profile.
	(audit 2026-11-12, server_meta#2 / #4) BackupAsync writes a copy of a loaded profile to KeyFor(UserId) .. BackupSuffix
	(the admin resetdata, before it resets); a load that throws releases its lock and fails like every other failed load.
	(audit 2026-11-12, D3 / server_meta#11) AppendLogAsync appends entries to a list key (the admin audit), keeping the newest.
	Owner: Chat 20 (wave H: ViewExtras + GetData, Chat 35).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local PlayerTypes = require(ReplicatedStorage.Shared.Types.Player)
local TableUtil = require(ReplicatedStorage.Shared.Utilities.TableUtil)
local DataConfig = require(script.Parent.DataConfig)
local ProfileSchema = require(script.Parent.ProfileSchema)
local Util = require(script.Parent.Util)
local RobloxEvents = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RobloxEvents) -- (audit 2026-11-13, rules + scale) analytics

type ProfileView = PlayerTypes.ProfileView
type ProfileData = ProfileSchema.ProfileData
export type DataConfig = DataConfig.DataConfig

-- The logging surface used here (Shared/Utilities/Log loggers satisfy it; specs pass recorders).
export type Logger = {
	Debug: (self: any, format: string, ...any) -> (),
	Info: (self: any, format: string, ...any) -> (),
	Warn: (self: any, format: string, ...any) -> (),
	Error: (self: any, format: string, ...any) -> (),
}

export type RequestKind = "Get" | "Update"

-- Anything with the store shape (RobloxDataStore, MockDataStore, fakes).
export type Store = {
	Name: string,
	Kind: string,
	GetAsync: (self: any, key: string) -> any,
	-- `userIds` are associated with the key on write (GDPR); stores may ignore them.
	UpdateAsync: (self: any, key: string, transform: (any) -> any, userIds: { number }?) -> any,
	GetRequestBudget: (self: any, kind: RequestKind) -> number,
}

export type SessionInfo = {
	SessionId: string,
	JobId: string,
	PlaceId: number,
	LockedAt: number,
	Heartbeat: number,
}

export type Record = {
	Format: number,
	Profile: any,
	Session: SessionInfo?,
	CreatedAt: number,
	SavedAt: number,
	SaveCount: number,
	LoadCount: number,
	MigrationBackup: any?,
}

export type SaveReason = "Autosave" | "Leave" | "Shutdown" | "Manual"

export type Profile = {
	Player: Player,
	UserId: number,
	Key: string,
	SessionId: string,
	Data: ProfileData,
	ReadOnly: boolean, -- never written back (future schema or Studio fallback)
	Temporary: boolean, -- Studio fallback created after a failed load (no lock held)
	LoadOutcome: string, -- "New" | "Existing" | "Migrated" | "Future" | "Fallback"
	FromVersion: number,
	StolenFrom: string?,
	LoadedAt: number, -- monotonic
	NextAutosaveAt: number, -- monotonic
	Revision: number,
	SavedRevision: number,
	Saving: boolean,
	Releasing: boolean,
	Released: boolean,
	LockLost: boolean,
	PendingBackup: any?, -- pre-migration profile, written once as MigrationBackup
}

export type Deps = {
	Store: Store?, -- may be supplied later with SetStore (DataService probes access first)
	Config: DataConfig?,
	Now: (() -> number)?, -- unix seconds (os.time)
	Clock: (() -> number)?, -- monotonic seconds (os.clock)
	Wait: ((seconds: number) -> ())?, -- yields (task.wait)
	Random: (() -> number)?, -- (audit 2026-11-13, Lows: server_meta#18) [0, 1), the retry jitter's source (default: see new)
	Spawn: ((fn: () -> ()) -> ())?, -- runs fn in a new thread (task.spawn)
	NewId: (() -> string)?, -- unique session ids
	Kick: ((player: Player, message: string) -> ())?,
	Log: Logger?,
	JobId: string?,
	PlaceId: number?,
	IsStudio: boolean?,
	OnLoaded: ((player: Player, profile: Profile) -> ())?,
	OnChanged: ((player: Player) -> ())?,
	OnReleased: ((player: Player) -> ())?,
	ViewExtras: (() -> ProfileSchema.ViewExtras)?, -- (wave H) server data merged into GetView (exists counts)
}

type Outcome = {
	Kind: string, -- "Acquired" | "Locked" | "Saved" | "LockLost" | "Corrupt" | "TransformError" | "Failed"
	Record: Record?,
	Session: SessionInfo?,
	Detail: string?,
}

local ProfileManager = {}
ProfileManager.__index = ProfileManager

type ManagerFields = {
	_store: Store?,
	_config: DataConfig,
	_now: () -> number,
	_clock: () -> number,
	_wait: (number) -> (),
	_random: (() -> number)?, -- (audit 2026-11-13, Lows: server_meta#18) the retry jitter's source; nil = exact delays
	_spawn: (() -> ()) -> (),
	_newId: () -> string,
	_kick: (Player, string) -> (),
	_log: Logger,
	_jobId: string,
	_placeId: number,
	_isStudio: boolean,
	_onLoaded: ((Player, Profile) -> ())?,
	_onChanged: ((Player) -> ())?,
	_onReleased: ((Player) -> ())?,
	_viewExtras: (() -> ProfileSchema.ViewExtras)?,
	_profiles: { [Player]: Profile },
	_loading: { [Player]: boolean },
	_left: { [Player]: boolean },
	_closing: boolean,
	_idCounter: number,
}

export type ProfileManager = typeof(setmetatable({} :: ManagerFields, ProfileManager))

-- Error codes that retrying cannot fix (invalid key/name/value, value too large). (audit 2026-11-12, modular): the one list
-- and test live in DataService/Util.
local isRetryable = Util.isRetryable

-- (audit 2026-11-13, Lows: server_meta#18) the retry jitter's default random source: [0, 1), unseeded (differs per server)
local jitterRandom = Random.new()
local function defaultRandom(): number
	return jitterRandom:NextNumber()
end

-- UserIds to associate with a profile key (only real accounts; Studio test players are negative).
local function userIdsFor(userId: number): { number }?
	if userId > 0 then
		return { userId }
	end
	return nil
end

local function noopLogger(): Logger
	local logger = {}
	function logger.Debug(_self: Logger, _f: string, ...: any) end
	function logger.Info(_self: Logger, _f: string, ...: any) end
	function logger.Warn(_self: Logger, _f: string, ...: any) end
	function logger.Error(_self: Logger, _f: string, ...: any) end
	return (logger :: any) :: Logger
end

function ProfileManager.new(deps: Deps): ProfileManager
	local config = deps.Config or DataConfig
	assert(
		config.SessionLockTimeout > config.AutosaveInterval * 2,
		"ProfileManager: SessionLockTimeout must exceed two autosave intervals (heartbeat)"
	)
	local fields: ManagerFields = {
		_store = deps.Store,
		_config = config,
		_now = deps.Now or os.time,
		_clock = deps.Clock or os.clock,
		_wait = deps.Wait or function(seconds: number)
			task.wait(seconds)
		end,
		-- (audit 2026-11-13, Lows: server_meta#18) the retry jitter's source: deps.Random, else a per-server stream, but only
		-- with the real wait: a caller with its own Wait (the specs' fake clock) keeps exact delays unless it passes Random too
		_random = deps.Random or (if deps.Wait == nil then defaultRandom else nil),
		_spawn = deps.Spawn or function(fn: () -> ())
			task.spawn(fn)
		end,
		_newId = deps.NewId or function()
			return game:GetService("HttpService"):GenerateGUID(false)
		end,
		_kick = deps.Kick or function(player: Player, message: string)
			RobloxEvents.kick(player, "DataLoad") -- (audit 2026-11-13, rules + scale)
			player:Kick(message)
		end,
		_log = deps.Log or noopLogger(),
		_jobId = deps.JobId or "",
		_placeId = deps.PlaceId or 0,
		_isStudio = deps.IsStudio == true,
		_onLoaded = deps.OnLoaded,
		_onChanged = deps.OnChanged,
		_onReleased = deps.OnReleased,
		_viewExtras = deps.ViewExtras,
		_profiles = {},
		_loading = {},
		_left = {},
		_closing = false,
		_idCounter = 0,
	}
	return setmetatable(fields, ProfileManager)
end

------------------------------------------------------------------------------------------------
-- Store access
------------------------------------------------------------------------------------------------

function ProfileManager.SetStore(self: ProfileManager, store: Store)
	self._store = store
end

function ProfileManager.GetStore(self: ProfileManager): Store?
	return self._store
end

-- Waits (polling) until a store has been supplied. Returns nil when shutting down first.
function ProfileManager._waitForStore(self: ProfileManager): Store?
	while self._store == nil do
		if self._closing then
			return nil
		end
		self._wait(self._config.SaveWaitPoll)
	end
	return self._store
end

function ProfileManager.KeyFor(self: ProfileManager, userId: number): string
	return self._config.KeyPrefix .. tostring(userId)
end

--[[
	Waits for request budget. Critical requests wait up to CriticalBudgetWait and then proceed anyway;
	autosaves need a reserve (AutosaveBudgetReserve + 1 per loaded profile) and give up at once.
]]
function ProfileManager._haveBudget(self: ProfileManager, store: Store, kind: RequestKind, critical: boolean, maxWait: number?): boolean
	local config = self._config
	if not critical then
		local reserve = config.AutosaveBudgetReserve + TableUtil.count(self._profiles)
		return store:GetRequestBudget(kind) > reserve
	end
	local waited = 0
	while store:GetRequestBudget(kind) < 1 and waited < (maxWait or config.CriticalBudgetWait) do -- (audit 2026-11-13, decision 8)
		self._wait(config.BudgetPollInterval)
		waited += config.BudgetPollInterval
	end
	return true
end

--[[
	Runs `request` with retries and exponential backoff. Returns (true, result) or (false, error).
	`critical` requests wait for budget; others return (false, "Budget") when the budget is short.
]]
function ProfileManager._call(
	self: ProfileManager,
	store: Store,
	kind: RequestKind,
	label: string,
	critical: boolean,
	request: () -> any,
	policy: { Attempts: number, BaseDelay: number, MaxDelay: number, BudgetWait: number }? -- (audit 2026-11-13, decision 8) e.g. shutdown saves
): (boolean, any)
	local config = self._config
	local attempts = if policy ~= nil then policy.Attempts else config.RetryAttempts
	local baseDelay = if policy ~= nil then policy.BaseDelay else config.RetryBaseDelay
	local maxDelay = if policy ~= nil then policy.MaxDelay else config.RetryMaxDelay
	local lastError = "no attempts"
	for attempt = 1, attempts do
		if not self:_haveBudget(store, kind, critical, if policy ~= nil then policy.BudgetWait else nil) then
			return false, "Budget"
		end
		local ok, result = pcall(request)
		if ok then
			return true, result
		end
		lastError = tostring(result)
		if not isRetryable(lastError) then
			self._log:Warn("%s failed (not retryable): %s", label, lastError)
			return false, lastError
		end
		if attempt < attempts then
			-- (audit 2026-11-13, Lows: server_meta#18) jittered (DataConfig.RetryJitter, self._random); never above maxDelay
			local delay = Util.retryDelay(baseDelay, maxDelay, attempt, config.RetryJitter, self._random)
			self._log:Warn(
				"%s failed (attempt %d/%d): %s; retrying in %.1f s",
				label,
				attempt,
				attempts,
				lastError,
				delay
			)
			self._wait(delay)
		end
	end
	self._log:Warn("%s failed after %d attempts: %s", label, attempts, lastError)
	return false, lastError
end

------------------------------------------------------------------------------------------------
-- Records
------------------------------------------------------------------------------------------------

-- Normalises a stored value into a record. nil -> (nil, nil); garbage -> (nil, reason).
function ProfileManager._normalizeRecord(self: ProfileManager, value: any): (Record?, string?)
	if value == nil then
		return nil, nil
	end
	if type(value) ~= "table" then
		return nil, "stored value is a " .. type(value)
	end
	local now = self._now()
	if value.Format ~= nil then
		if not Util.isInteger(value.Format) or value.Format < 1 then
			return nil, "invalid record Format"
		end
		if value.Format > self._config.RecordFormat then
			return nil, string.format("record Format %d is newer than this server", value.Format)
		end
		if type(value.Profile) ~= "table" then
			return nil, "record has no Profile table"
		end
		local session = value.Session
		if session ~= nil and (type(session) ~= "table" or type(session.SessionId) ~= "string") then
			value.Session = nil -- unreadable lock: treat as free (it can never be refreshed by anyone)
		end
		value.SaveCount = if Util.isInteger(value.SaveCount) then value.SaveCount else 0
		value.LoadCount = if Util.isInteger(value.LoadCount) then value.LoadCount else 0
		value.CreatedAt = if MathUtil.isFinite(value.CreatedAt) then value.CreatedAt else now
		value.SavedAt = if MathUtil.isFinite(value.SavedAt) then value.SavedAt else 0
		return value :: Record, nil
	end
	-- Legacy: the whole value is an unversioned (v0) profile.
	return {
		Format = self._config.RecordFormat,
		Profile = value,
		Session = nil,
		CreatedAt = now,
		SavedAt = 0,
		SaveCount = 0,
		LoadCount = 0,
	}, nil
end

function ProfileManager._newSession(self: ProfileManager, sessionId: string): SessionInfo
	local now = self._now()
	return { SessionId = sessionId, JobId = self._jobId, PlaceId = self._placeId, LockedAt = now, Heartbeat = now }
end

-- Human-readable lock owner. Tolerates malformed fields (the record may come from anywhere).
local function describeSession(session: SessionInfo, now: number): string
	local heartbeat = session.Heartbeat
	local age = if MathUtil.isFinite(heartbeat) then tostring(math.floor(now - heartbeat)) else "?"
	return string.format(
		"session %s (job %q, place %s, heartbeat %s s ago)",
		string.sub(tostring(session.SessionId), 1, 8),
		tostring(session.JobId),
		tostring(session.PlaceId),
		age
	)
end

--[[
	One UpdateAsync that takes the lock. Outcome Kind: "Acquired" (Record = what was written),
	"Locked" (Session = the live foreign lock), "Corrupt", "TransformError" or "Failed".
]]
function ProfileManager._tryAcquire(
	self: ProfileManager,
	store: Store,
	key: string,
	sessionId: string,
	forceSteal: boolean,
	label: string,
	userIds: { number }?
): Outcome
	local outcome: Outcome = { Kind = "Failed" }
	local config = self._config
	local ok, err = self:_call(store, "Update", label, true, function()
		return store:UpdateAsync(key, function(current: any): any
			local transformOk, result = pcall(function(): any
				local record, corrupt = self:_normalizeRecord(current)
				if corrupt then
					outcome = { Kind = "Corrupt", Detail = corrupt }
					return nil
				end
				local now = self._now()
				local stolen: SessionInfo? = nil
				if record then
					local session = record.Session
					if session and session.SessionId ~= sessionId then
						local age = now - (if MathUtil.isFinite(session.Heartbeat) then session.Heartbeat else 0)
						if age < config.SessionLockTimeout and not forceSteal then
							outcome = { Kind = "Locked", Session = table.clone(session) }
							return nil
						end
						stolen = table.clone(session)
					end
				else
					record = {
						Format = config.RecordFormat,
						Profile = ProfileSchema.new(now),
						Session = nil,
						CreatedAt = now,
						SavedAt = 0,
						SaveCount = 0,
						LoadCount = 0,
					}
				end
				local written = record :: Record
				written.Session = self:_newSession(sessionId)
				written.LoadCount += 1
				outcome = { Kind = "Acquired", Record = Util.deepCopy(written), Session = stolen }
				return written
			end)
			if not transformOk then
				outcome = { Kind = "TransformError", Detail = tostring(result) }
				return nil
			end
			return result
		end, userIds)
	end)
	if not ok then
		return { Kind = "Failed", Detail = tostring(err) }
	end
	return outcome
end

------------------------------------------------------------------------------------------------
-- Loading
------------------------------------------------------------------------------------------------

function ProfileManager.IsLoaded(self: ProfileManager, player: Player): boolean
	local profile = self._profiles[player]
	return profile ~= nil and not profile.Released
end

function ProfileManager.Get(self: ProfileManager, player: Player): Profile?
	return self._profiles[player]
end

function ProfileManager.GetProfiles(self: ProfileManager): { Profile }
	local list = {}
	for _, profile in self._profiles do
		table.insert(list, profile)
	end
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	return list
end

function ProfileManager.IsClosing(self: ProfileManager): boolean
	return self._closing
end

function ProfileManager._makeProfile(
	self: ProfileManager,
	player: Player,
	key: string,
	sessionId: string,
	data: ProfileData,
	outcome: string
): Profile
	local now = self._clock()
	local interval = self._config.AutosaveInterval
	-- Spread autosaves of different players across the interval (deterministic per user).
	local offset = ((math.abs(player.UserId) % 97) / 97) * interval * 0.5
	return {
		Player = player,
		UserId = player.UserId,
		Key = key,
		SessionId = sessionId,
		Data = data,
		ReadOnly = false,
		Temporary = false,
		LoadOutcome = outcome,
		FromVersion = data.SchemaVersion,
		StolenFrom = nil,
		LoadedAt = now,
		NextAutosaveAt = now + interval + offset,
		Revision = 0,
		SavedRevision = 0,
		Saving = false,
		Releasing = false,
		Released = false,
		LockLost = false,
		PendingBackup = nil,
	}
end

--[[
	A temporary read-only profile (default data, never written, no lock held) so a failed load does
	not block play: always in Studio, and in live servers when KickOnLoadFailure is false.
]]
function ProfileManager._fallbackProfile(self: ProfileManager, player: Player, key: string, reason: string): Profile
	local profile = self:_makeProfile(player, key, "", ProfileSchema.new(self._now()), "Fallback")
	profile.ReadOnly = true
	profile.Temporary = true
	self._log:Warn(
		"%s (%d): load failed (%s); fallback: TEMPORARY read-only profile, nothing will be saved",
		player.Name,
		player.UserId,
		reason
	)
	return profile
end

--[[
	Loads (and locks) the player's profile. Yields. Returns the profile or nil and a reason:
	"ShuttingDown", "Left", "Locked", "Corrupt", "MigrationFailed", "FutureVersion", "Failed".
	Concurrent calls for the same player wait for the first one.
]]
function ProfileManager.LoadAsync(self: ProfileManager, player: Player): (Profile?, string?)
	local existing = self._profiles[player]
	if existing then
		return existing, nil
	end
	if self._loading[player] then
		while self._loading[player] do
			self._wait(self._config.SaveWaitPoll)
		end
		local loaded = self._profiles[player]
		return loaded, if loaded then nil else "Failed"
	end
	if self._closing then
		return nil, "ShuttingDown"
	end

	self._loading[player] = true
	self._left[player] = nil
	local ok, profileOrError, reason = pcall(self._load, self, player)
	self._loading[player] = nil
	local left = self._left[player] == true
	self._left[player] = nil
	if not ok then
		self._log:Error("%s (%d): load crashed: %s", player.Name, player.UserId, tostring(profileOrError))
		-- (audit 2026-11-12, server_meta#4) fail like every other failed load (a kick on live servers, a temporary profile in
		-- Studio): never leave the player here with no profile. _load releases a lock it took before it can crash.
		profileOrError, reason = self:_failLoad(player, self:KeyFor(player.UserId), "Crashed", tostring(profileOrError))
	end
	local profile = profileOrError :: Profile?
	if profile == nil then
		return nil, reason
	end

	if left or self._closing then
		-- The player left (or the server began closing) while we were loading: release right away.
		self._profiles[player] = profile
		self:ReleaseAsync(player, if self._closing then "Shutdown" else "Leave")
		return nil, "Left"
	end

	self._profiles[player] = profile
	if self._onLoaded then
		self._onLoaded(player, profile)
	end
	return profile, nil
end

-- Studio (or KickOnLoadFailure = false): temporary read-only profile. Live default: kick (with `kickText`, default
-- Messages.LoadFailed).
function ProfileManager._failLoad(
	self: ProfileManager,
	player: Player,
	key: string,
	reason: string,
	message: string,
	kickText: string?
): (Profile?, string?)
	if self._isStudio or not self._config.KickOnLoadFailure then
		return self:_fallbackProfile(player, key, reason .. ": " .. message), nil
	end
	self._log:Error("%s (%d): profile load failed (%s: %s)", player.Name, player.UserId, reason, message)
	self._kick(player, kickText or self._config.Messages.LoadFailed)
	return nil, reason
end

function ProfileManager._load(self: ProfileManager, player: Player): (Profile?, string?)
	local config = self._config
	local key = self:KeyFor(player.UserId)
	local store = self:_waitForStore()
	if store == nil then
		return nil, "ShuttingDown"
	end
	local label = string.format("load %s (%d)", player.Name, player.UserId)
	local sessionId = self._newId()
	local waited = 0
	local forceSteal = false
	local outcome: Outcome

	while true do
		if self._left[player] then
			return nil, "Left"
		end
		if self._closing then
			return nil, "ShuttingDown"
		end
		outcome = self:_tryAcquire(store, key, sessionId, forceSteal, label, userIdsFor(player.UserId))
		if outcome.Kind ~= "Locked" then
			break
		end
		local session = outcome.Session :: SessionInfo
		if waited >= config.LockWaitMax then
			-- (audit 2026-11-12, server_meta#3) never take a healthy server's lock: its last save may still be on its way, and
			-- the older copy loaded here would throw it away. A heartbeat younger than LockStealAge = that server still saves:
			-- the player is asked to rejoin in a minute. An older one = it stopped saving: taken below.
			local heartbeat = session.Heartbeat
			local age = self._now() - (if MathUtil.isFinite(heartbeat) then heartbeat else 0)
			if age < (config.LockStealAge or config.SessionLockTimeout) then
				return self:_failLoad(
					player,
					key,
					"Locked",
					string.format("still saving: %s after %g s", describeSession(session, self._now()), waited),
					config.Messages.StillSaving
				)
			end
			self._log:Warn(
				"%s (%d): still locked by %s after %g s; stealing the lock",
				player.Name,
				player.UserId,
				describeSession(session, self._now()),
				waited
			)
			forceSteal = true
		else
			-- (matchmaking 2026-10-20, DC1) a teleport's old server releases at PlayerRemoving: retry fast at first
			local fastFor = config.LockRetryFastFor or 0
			local interval = if waited < fastFor then (config.LockRetryFast or config.LockRetryInterval) else config.LockRetryInterval
			self._log:Info(
				"%s (%d): profile locked by %s; retrying in %g s",
				player.Name,
				player.UserId,
				describeSession(session, self._now()),
				interval
			)
			self._wait(interval)
			waited += interval
		end
	end

	if outcome.Kind ~= "Acquired" then
		return self:_failLoad(player, key, outcome.Kind, outcome.Detail or "")
	end
	local record = outcome.Record :: Record
	if outcome.Session then
		self._log:Warn(
			"%s (%d): took over the session lock from %s",
			player.Name,
			player.UserId,
			describeSession(outcome.Session, self._now())
		)
	end

	-- (audit 2026-11-12, server_meta#4) a stored profile that makes the load throw: release our lock and fail the load like
	-- every other failure (a kick on live servers) instead of leaving the player here with no profile and the lock held
	local loadOk, loadedOrError = pcall(ProfileSchema.load, record.Profile, self._now())
	if not loadOk then
		self:_releaseOnly(store, key, sessionId, label, userIdsFor(player.UserId))
		return self:_failLoad(player, key, "LoadCrashed", tostring(loadedOrError))
	end
	local loaded: ProfileSchema.LoadedProfile = loadedOrError
	if loaded.Error ~= nil or loaded.Data == nil then
		-- Never save over data we could not migrate: release our lock and refuse the load.
		self:_releaseOnly(store, key, sessionId, label, userIdsFor(player.UserId))
		return self:_failLoad(player, key, "MigrationFailed", loaded.Error or "no data")
	end
	local data = loaded.Data :: ProfileData
	local outcomeName = if record.SaveCount == 0 and record.LoadCount <= 1 and loaded.FromVersion == ProfileSchema.CurrentVersion
		then "New"
		elseif loaded.Future then "Future"
		elseif loaded.Migrated then "Migrated"
		else "Existing"

	if loaded.Future and not self._isStudio then
		self:_releaseOnly(store, key, sessionId, label, userIdsFor(player.UserId))
		self._log:Warn(
			"%s (%d): profile schema v%d is newer than this server (v%d); asking the player to rejoin",
			player.Name,
			player.UserId,
			loaded.FromVersion,
			ProfileSchema.CurrentVersion
		)
		self._kick(player, config.Messages.FutureVersion)
		return nil, "FutureVersion"
	end

	data.Logins += 1
	data.LastLoginAt = self._now()
	local profile = self:_makeProfile(player, key, sessionId, data, outcomeName)
	profile.FromVersion = loaded.FromVersion
	profile.StolenFrom = if outcome.Session then outcome.Session.SessionId else nil
	profile.ReadOnly = loaded.Future
	if loaded.Migrated then
		profile.PendingBackup = { FromVersion = loaded.FromVersion, At = self._now(), Profile = Util.deepCopy(record.Profile) }
		profile.Revision = 1 -- the migrated data differs from what is stored
	end
	if #loaded.Repairs > 0 and not loaded.Migrated then
		self._log:Warn("%s (%d): repaired profile fields: %s", player.Name, player.UserId, table.concat(loaded.Repairs, ", "))
		profile.Revision = 1
	end

	self._log:Info(
		"%s (%d): loaded profile [%s] (schema v%d%s, level %d, store %s%s)",
		player.Name,
		player.UserId,
		outcomeName,
		ProfileSchema.CurrentVersion,
		if loaded.Migrated then string.format(", migrated from v%d", loaded.FromVersion) else "",
		data.Level,
		store.Kind,
		if profile.ReadOnly then ", READ-ONLY" else ""
	)
	return profile, nil
end

-- Clears our lock without touching the profile (used when a load is abandoned).
function ProfileManager._releaseOnly(
	self: ProfileManager,
	store: Store,
	key: string,
	sessionId: string,
	label: string,
	userIds: { number }?
)
	self:_call(store, "Update", label .. " release", true, function()
		return store:UpdateAsync(key, function(current: any): any
			if type(current) ~= "table" or type(current.Session) ~= "table" then
				return nil
			end
			if current.Session.SessionId ~= sessionId then
				return nil
			end
			current.Session = nil
			return current
		end, userIds)
	end)
end

--[[
	(audit 2026-11-12, server_meta#2 / #12) Writes a copy of `player`'s loaded profile to the key KeyFor(UserId) ..
	BackupSuffix: a list of the newest BackupKeep copies { At, Reason, Profile }, oldest first (one UpdateAsync, retried like
	a save). Nothing reads it back: it is for support (restoring by hand). A Studio fallback profile has nothing to back up.
	Yields. Returns (true) or (false, reason).
]]
function ProfileManager.BackupAsync(self: ProfileManager, player: Player, reason: string): (boolean, string?)
	local profile = self._profiles[player]
	if profile == nil or profile.Released then
		return false, "NotLoaded"
	end
	if profile.Temporary then
		return true, nil
	end
	local store = self._store
	if store == nil then
		return false, "NoStore"
	end
	local config = self._config
	local keep = config.BackupKeep or 3
	local key = profile.Key .. (config.BackupSuffix or "_Backup")
	local entry = { At = self._now(), Reason = string.sub(tostring(reason), 1, 200), Profile = Util.deepCopy(profile.Data) }
	local label = string.format("backup %s (%d)", player.Name, player.UserId)
	local ok, err = self:_call(store, "Update", label, true, function()
		return store:UpdateAsync(key, function(current: any): any
			local list: { any } = if Util.isArray(current) then current else {}
			table.insert(list, entry)
			while #list > keep do
				table.remove(list, 1)
			end
			return list
		end, userIdsFor(profile.UserId))
	end)
	if not ok then
		self._log:Error("%s: failed: %s", label, tostring(err))
		return false, if err == "Budget" then "Budget" else "Failed"
	end
	self._log:Info("%s: written to %s (%s)", label, key, entry.Reason)
	return true, nil
end

--[[
	(audit 2026-11-12, D3 / server_meta#11) Appends `entries` to the list stored at `key` in the profile store, keeping the
	newest `keep` (DataService:AppendAdminAudit: AdminService's audit, one key per UTC day). Not critical: it leaves the
	request budget's reserve to profile loads and saves. Yields. Returns (true) or (false, "NoStore" | "Budget" | "Failed").
]]
function ProfileManager.AppendLogAsync(self: ProfileManager, key: string, entries: { any }, keep: number): (boolean, string?)
	local store = self._store
	if store == nil then
		return false, "NoStore"
	end
	if #entries == 0 then
		return true, nil
	end
	local limit = math.max(1, math.floor(keep))
	local label = string.format("log %s (%d entries)", key, #entries)
	local ok, err = self:_call(store, "Update", label, false, function()
		return store:UpdateAsync(key, function(current: any): any
			local list: { any } = if Util.isArray(current) then current else {}
			for _, entry in entries do
				table.insert(list, entry)
			end
			local extra = #list - limit
			if extra > 0 then
				list = table.move(list, extra + 1, #list, 1, table.create(limit))
			end
			return list
		end)
	end)
	if not ok then
		self._log:Warn("%s: failed: %s", label, tostring(err))
		return false, if err == "Budget" then "Budget" else "Failed"
	end
	return true, nil
end

------------------------------------------------------------------------------------------------
-- Reading and mutating
------------------------------------------------------------------------------------------------

function ProfileManager.GetView(self: ProfileManager, player: Player): ProfileView?
	local profile = self._profiles[player]
	if profile == nil or profile.Released then
		return nil
	end
	local extras = self._viewExtras
	return ProfileSchema.toView(profile.Data, if extras ~= nil then extras() else nil)
end

-- (wave H) A private deep copy of the stored profile (server-only reads), or nil when not loaded.
function ProfileManager.GetData(self: ProfileManager, player: Player): ProfileData?
	local profile = self._profiles[player]
	if profile == nil or profile.Released then
		return nil
	end
	return Util.deepCopy(profile.Data)
end

-- Runs fn(arg) and fails if it errors or yields.
local function runNoYield(fn: (any) -> (), arg: any): (boolean, string?)
	local thread = coroutine.create(fn)
	local ok, err = coroutine.resume(thread, arg)
	if not ok then
		return false, tostring(err)
	end
	if coroutine.status(thread) ~= "dead" then
		coroutine.close(thread)
		return false, "mutator yielded (mutators must not yield)"
	end
	return true, nil
end

--[[
	The only mutation path. Runs mutator(copy) without yielding, validates the result and swaps it
	in, or discards everything when the mutator errors/yields or produces an invalid profile.
	Returns (true) or (false, reason): "NotLoaded", "Released", "LockLost", "MutatorError: ...",
	"Invalid: ...".
]]
function ProfileManager.Update(self: ProfileManager, player: Player, mutator: (profile: any) -> ()): (boolean, string?)
	if type(mutator) ~= "function" then
		error("DataService:Update: mutator must be a function", 3)
	end
	local profile = self._profiles[player]
	if profile == nil then
		return false, "NotLoaded"
	end
	if profile.Releasing or profile.Released then
		return false, "Released"
	end
	if profile.LockLost then
		return false, "LockLost"
	end
	local working = Util.deepCopy(profile.Data)
	local ok, err = runNoYield(mutator, working)
	if not ok then
		self._log:Error("%s (%d): profile mutator failed: %s", player.Name, player.UserId, tostring(err))
		return false, "MutatorError: " .. tostring(err)
	end
	local valid, why = ProfileSchema.validate(working)
	if not valid then
		self._log:Error("%s (%d): profile mutation rejected: %s", player.Name, player.UserId, tostring(why))
		return false, "Invalid: " .. tostring(why)
	end
	-- Store a copy: a table the mutator kept a reference to must never alias live data.
	profile.Data = Util.deepCopy(working)
	profile.Revision += 1
	if self._onChanged then
		self._onChanged(player)
	end
	return true, nil
end

-- Brings the next autosave of this profile forward to the next autosave tick.
function ProfileManager.RequestSave(self: ProfileManager, player: Player)
	local profile = self._profiles[player]
	if profile then
		profile.NextAutosaveAt = math.min(profile.NextAutosaveAt, self._clock())
	end
end

------------------------------------------------------------------------------------------------
-- Saving
------------------------------------------------------------------------------------------------

function ProfileManager._onLockLost(self: ProfileManager, profile: Profile, detail: string)
	if profile.LockLost then
		return
	end
	profile.LockLost = true
	self._log:Warn(
		"%s (%d): session lock lost (%s); stopped saving and removing the player",
		profile.Player.Name,
		profile.UserId,
		detail
	)
	self._kick(profile.Player, self._config.Messages.LockLost)
end

-- (audit 2026-11-13, decision 8 / server_meta#22) Drops a record's pre-migration MigrationBackup once it is older than
-- `keepDays` days (0 / nil keeps it); one saved without a time gets `now`.
function ProfileManager.expireBackup(record: any, now: number, keepDays: number?)
	local backup = record.MigrationBackup
	if type(backup) ~= "table" then
		return
	end
	if type(backup.At) ~= "number" then
		backup.At = now
	elseif (keepDays or 0) > 0 and now - backup.At > (keepDays :: number) * 86400 then
		record.MigrationBackup = nil
	end
end

--[[
	Writes the profile (and refreshes or releases the lock). Yields. Waits for any save of the same
	profile already in flight. Returns (true) or (false, reason).
]]
function ProfileManager.SaveAsync(self: ProfileManager, profile: Profile, reason: SaveReason, release: boolean): (boolean, string?)
	while profile.Saving do
		self._wait(self._config.SaveWaitPoll)
	end
	if profile.LockLost then
		return false, "LockLost"
	end
	if profile.Temporary then
		return true, nil -- Studio fallback: nothing was locked, nothing is saved
	end
	local store = self._store
	if store == nil then
		return false, "NoStore"
	end
	local critical = reason ~= "Autosave"
	local started = self._clock()
	local label = string.format("save %s (%d) [%s]", profile.Player.Name, profile.UserId, reason)
	local revision = profile.Revision
	local outcome: Outcome = { Kind = "Failed" }
	local config = self._config

	-- (audit 2026-11-13, Lows: server_meta#17) Saving is set right before the request (nothing above yields) and the request
	-- runs protected, so the flag always clears below: if anything in it threw (a budget read, say), every later save of
	-- this profile would wait for it forever. A throw is a failed save.
	profile.Saving = true
	local called, ok, err = pcall(self._call, self, store, "Update" :: RequestKind, label, critical, function()
		return store:UpdateAsync(profile.Key, function(current: any): any
			local transformOk, result = pcall(function(): any
				if type(current) ~= "table" or current.Format == nil or type(current.Session) ~= "table" then
					outcome = { Kind = "LockLost", Detail = "record has no session lock" }
					return nil
				end
				if current.Session.SessionId ~= profile.SessionId then
					outcome = {
						Kind = "LockLost",
						Detail = "locked by " .. describeSession(current.Session :: SessionInfo, self._now()),
					}
					return nil
				end
				local now = self._now()
				local record = current :: Record
				revision = profile.Revision
				if not profile.ReadOnly then
					record.Profile = Util.deepCopy(profile.Data)
					if profile.PendingBackup ~= nil then
						record.MigrationBackup = profile.PendingBackup
					else
						ProfileManager.expireBackup(record, now, self._config.MigrationBackupKeepDays) -- (audit 2026-11-13, decision 8)
					end
				end
				record.SavedAt = now
				record.SaveCount += 1
				local session = record.Session :: SessionInfo
				if release then
					record.Session = nil
				else
					session.Heartbeat = now
				end
				outcome = { Kind = "Saved" }
				return record
			end)
			if not transformOk then
				outcome = { Kind = "TransformError", Detail = tostring(result) }
				return nil
			end
			return result
		end, userIdsFor(profile.UserId))
	end, if reason == "Shutdown" then self._config.ShutdownRetry else nil) -- (audit 2026-11-13, decision 8 / server_meta#19)
	profile.Saving = false
	if not called then
		err = "save crashed: " .. tostring(ok) -- (audit 2026-11-13, Lows: server_meta#17) pcall's error
		ok = false
	end

	if not ok then
		if err == "Budget" then
			return false, "Budget"
		end
		self._log:Error("%s: failed: %s", label, tostring(err))
		RobloxEvents.saveFailed(profile.Player, reason, "Failed") -- (audit 2026-11-13, rules + scale)
		return false, "Failed"
	end
	if outcome.Kind == "LockLost" then
		self:_onLockLost(profile, outcome.Detail or "")
		RobloxEvents.saveFailed(profile.Player, reason, "LockLost") -- (audit 2026-11-13, rules + scale)
		return false, "LockLost"
	end
	if outcome.Kind ~= "Saved" then
		self._log:Error("%s: %s %s", label, outcome.Kind, outcome.Detail or "")
		RobloxEvents.saveFailed(profile.Player, reason, outcome.Kind) -- (audit 2026-11-13, rules + scale)
		return false, outcome.Kind
	end
	profile.SavedRevision = revision
	profile.PendingBackup = nil
	self._log:Info(
		"%s: saved%s in %d ms (level %d, revision %d)",
		label,
		if release then " and released" else "",
		math.floor((self._clock() - started) * 1000 + 0.5),
		profile.Data.Level,
		revision
	)
	if config.AutosaveInterval > 0 then
		profile.NextAutosaveAt = self._clock() + config.AutosaveInterval
	end
	return true, nil
end

--[[
	Final save + lock release for a leaving player (also used by shutdown). Yields. Safe to call
	twice: the second call waits for the first. Returns whether the final save succeeded.
]]
function ProfileManager.ReleaseAsync(self: ProfileManager, player: Player, reason: SaveReason): boolean
	if self._loading[player] then
		self._left[player] = true -- LoadAsync releases as soon as it finishes
		return true
	end
	local profile = self._profiles[player]
	if profile == nil then
		return true
	end
	if profile.Releasing then
		while not profile.Released do
			self._wait(self._config.SaveWaitPoll)
		end
		return true
	end
	profile.Releasing = true
	local ok = true
	if not profile.LockLost then
		local saved, why = self:SaveAsync(profile, reason, true)
		ok = saved
		if not saved then
			self._log:Error(
				"%s (%d): final save failed (%s); changes since the last save are lost and the lock expires in %g s",
				player.Name,
				player.UserId,
				tostring(why),
				self._config.SessionLockTimeout
			)
		end
	end
	profile.Released = true
	if self._profiles[player] == profile then
		self._profiles[player] = nil
	end
	if self._onReleased then
		self._onReleased(player)
	end
	return ok
end

--[[
	Starts the saves that are due (called every AutosaveTick). Profiles whose save was postponed for
	lack of budget are retried after AutosaveBudgetRetryDelay.
]]
function ProfileManager.AutosaveStep(self: ProfileManager)
	if self._closing then
		return
	end
	local now = self._clock()
	for _, profile in self:GetProfiles() do
		if profile.NextAutosaveAt <= now and not profile.Saving and not profile.Releasing and not profile.LockLost then
			profile.NextAutosaveAt = now + self._config.AutosaveInterval
			self._spawn(function()
				local ok, why = self:SaveAsync(profile, "Autosave", false)
				if not ok and why == "Budget" then
					profile.NextAutosaveAt = self._clock() + self._config.AutosaveBudgetRetryDelay
					self._log:Warn(
						"%s (%d): autosave postponed (DataStore budget low)",
						profile.Player.Name,
						profile.UserId
					)
				end
			end)
		end
	end
end

--[[
	Server shutdown: stop loading, release every profile (in parallel) and wait for all of them, at
	most `timeout` seconds. Yields. Returns (released, failed, pending) counts.
]]
function ProfileManager.ShutdownAsync(self: ProfileManager, timeout: number): (number, number, number)
	self._closing = true
	local released, failed = 0, 0
	local started = self._clock()
	for _, profile in self:GetProfiles() do
		local player = profile.Player
		self._spawn(function()
			if self:ReleaseAsync(player, "Shutdown") then
				released += 1
			else
				failed += 1
			end
		end)
	end
	while (next(self._profiles) ~= nil or next(self._loading) ~= nil) and self._clock() - started < timeout do
		self._wait(self._config.SaveWaitPoll)
	end
	local pending = TableUtil.count(self._profiles) + TableUtil.count(self._loading)
	return released, failed, pending
end

return ProfileManager
