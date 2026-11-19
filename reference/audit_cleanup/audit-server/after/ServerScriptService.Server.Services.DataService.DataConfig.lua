--!strict
--[[
	DataService/DataConfig — server-only persistence settings (store names, autosave cadence, session
	lock timings, retry/backoff and request-budget policy). Gameplay/progression numbers live in
	Shared/Config/ProgressionConfig; this file never replicates to clients.
	Owner: Chat 20 (wave H: Chat 35, GlobalKey + Exists + inventory limits).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Immutable = require(ReplicatedStorage.Shared.Core.Immutable)

export type StudioStoreMode = "Auto" | "Mock" | "DataStore"

-- (wave H, Chat 35) The global item exists counters (DataService/ItemExists).
export type ExistsConfig = {
	FlushInterval: number,
	RefreshInterval: number,
	ReserveTimeout: number,
	BlockGrowWindow: number,
	BlockMax: number,
	BudgetReserve: number,
	WritePoll: number,
	ShutdownTimeout: number,
}

export type DataConfig = {
	StoreName: string,
	StudioStoreName: string,
	StudioStoreMode: StudioStoreMode,
	KeyPrefix: string,
	RecordFormat: number,
	AutosaveInterval: number,
	AutosaveTick: number,
	SessionLockTimeout: number,
	LockRetryInterval: number,
	LockRetryFast: number?, -- (matchmaking 2026-10-20) see the config below
	LockRetryFastFor: number?,
	LockWaitMax: number,
	LockStealAge: number?, -- (audit 2026-11-12, server_meta#3) see the config below
	BackupSuffix: string?, -- (audit 2026-11-12, server_meta#2) see the config below
	BackupKeep: number?,
	AdminAuditPrefix: string?, -- (audit 2026-11-12, server_meta#11) see the config below
	AdminAuditKeep: number?,
	RetryAttempts: number,
	RetryBaseDelay: number,
	RetryMaxDelay: number,
	RetryJitter: number?, -- (audit 2026-11-13, Lows: server_meta#18) see the config below
	BudgetPollInterval: number,
	CriticalBudgetWait: number,
	ShutdownRetry: { Attempts: number, BaseDelay: number, MaxDelay: number, BudgetWait: number }?, -- (audit 2026-11-13, decision 8)
	MigrationBackupKeepDays: number?, -- (audit 2026-11-13, decision 8) see the config below
	AutosaveBudgetReserve: number,
	AutosaveBudgetRetryDelay: number,
	SaveWaitPoll: number,
	ShutdownTimeout: number,
	KickOnLoadFailure: boolean,
	MaxOwnedItems: number,
	MaxInventoryItems: number,
	MaxFavorites: number,
	GlobalKey: string,
	Exists: ExistsConfig,
	Messages: {
		LoadFailed: string,
		LockLost: string,
		FutureVersion: string,
		StillSaving: string?, -- (audit 2026-11-12, server_meta#3)
	},
}

local config: DataConfig = {
	-- DataStore names. Studio never touches the live store: it uses StudioStoreName (or the mock).
	StoreName = "InkwaveProfiles",
	StudioStoreName = "InkwaveProfiles_Studio",
	-- "Auto": in Studio probe DataStore access and fall back to the in-memory mock when it is
	-- unavailable (API access off / unpublished place). "Mock"/"DataStore" force one. Live servers
	-- always use the real DataStore.
	StudioStoreMode = "Auto",
	KeyPrefix = "Player_",
	RecordFormat = 1, -- version of the stored envelope { Format, Profile, Session, ... }

	-- Autosave: every loaded profile is written (data + lock heartbeat) once per interval.
	AutosaveInterval = 60,
	AutosaveTick = 2, -- how often the autosave loop looks for due profiles

	-- Session lock: a lock whose heartbeat is older than SessionLockTimeout belongs to a dead server
	-- and is stolen at once. A live lock is waited on (LockRetryInterval) for at most LockWaitMax
	-- seconds, then stolen only when its heartbeat is LockStealAge old (audit 2026-11-12; a fresher one: the player is
	-- asked to rejoin); the previous owner detects a steal on its next save and stops.
	SessionLockTimeout = 180,
	LockRetryInterval = 5,
	-- (matchmaking 2026-10-20, DC1) a player arriving from another server of this place (a matchmaking teleport, the
	-- trip back to a lobby) often finds that server's lock for a moment (it releases at PlayerRemoving): retry every
	-- LockRetryFast s during the first LockRetryFastFor s of waiting, then every LockRetryInterval
	LockRetryFast = 1,
	LockRetryFastFor = 10,
	LockWaitMax = 30,
	-- (audit 2026-11-12, server_meta#3) After LockWaitMax a foreign lock is taken only when its heartbeat is at least this
	-- old: that server missed its autosaves (AutosaveInterval) plus a margin for a slow final save and our wait. A younger
	-- lock belongs to a healthy server still saving: the player is asked to rejoin in a minute (Messages.StillSaving)
	-- instead of loading an older copy, which would throw that server's last save away.
	LockStealAge = 120,
	-- (audit 2026-11-12, server_meta#2) ProfileManager:BackupAsync (before an admin resetdata) keeps the newest BackupKeep
	-- copies of a profile under its key .. BackupSuffix in the profile store, for support (nothing reads them).
	BackupSuffix = "_Backup",
	BackupKeep = 3,
	-- (audit 2026-11-13, decision 8 / server_meta#22) a profile's MigrationBackup (the pre-migration copy in its record) is
	-- dropped by the first save this many days after it was taken; 0 keeps it forever.
	MigrationBackupKeepDays = 30,
	-- (audit 2026-11-12, D3 / server_meta#11) AdminService's audit (every admin command run or refused) is appended in
	-- batches and at shutdown to AdminAuditPrefix .. the UTC date ("AdminAudit_2026-11-12") in the profile store, keeping
	-- the newest AdminAuditKeep entries of each day (DataService:AppendAdminAudit; nothing in the game reads them back).
	AdminAuditPrefix = "AdminAudit_",
	AdminAuditKeep = 2000,

	-- Retries with exponential backoff: RetryBaseDelay * 2^(attempt-1), capped at RetryMaxDelay.
	RetryAttempts = 5,
	RetryBaseDelay = 1,
	RetryMaxDelay = 8,
	-- (audit 2026-11-13, Lows: server_meta#18) jitter: each retry delay (ShutdownRetry's too) is shortened by a random part
	-- of up to RetryJitter of it (0.5: 4 s becomes 2-4 s), so servers that failed together (an outage) do not all retry at
	-- the same moments; never longer than without it. 0 = the exact delays. ProfileManager and ItemExists draw it from
	-- deps.Random, by default only with the real wait (a caller with its own Wait, the specs' fake clock, gets exact delays).
	RetryJitter = 0.5,

	-- Request budget: autosaves keep AutosaveBudgetReserve (+1 per loaded profile) requests free for
	-- joins/leaves and are postponed when the budget is short; critical requests (load, leave,
	-- shutdown) wait up to CriticalBudgetWait for budget and then try anyway.
	BudgetPollInterval = 0.5,
	CriticalBudgetWait = 10,
	-- (audit 2026-11-13, decision 8 / server_meta#19) saves on shutdown race BindToClose's 30 s, so they use this shorter
	-- policy (2 tries, 1 s apart, at most 2 s waiting for budget) instead of the one above. nil = the normal policy.
	ShutdownRetry = { Attempts = 2, BaseDelay = 1, MaxDelay = 1, BudgetWait = 2 },
	AutosaveBudgetReserve = 2,
	AutosaveBudgetRetryDelay = 10,

	SaveWaitPoll = 0.1, -- polling step while waiting for an in-flight save of the same profile
	ShutdownTimeout = 25, -- BindToClose allows 30 s in total

	-- Live servers kick a player whose profile cannot be loaded (never play on unsaved data).
	-- Studio instead gives a temporary read-only profile so testing can continue.
	KickOnLoadFailure = true,

	MaxOwnedItems = 500,
	-- (wave H, Chat 35) Profile v4: item instances (one copy of each item / skin today) and favourites.
	MaxInventoryItems = 200,
	MaxFavorites = 50,

	-- (wave H, Chat 35) Global data lives in the SAME store as the profiles, under this one key:
	-- { Format = 1, Items = { [catalogKey] = { Exists, Serial } }, UpdatedAt } (DataService/ItemExists).
	GlobalKey = "Global_ItemExists",
	Exists = {
		-- Committed copies (pending deltas) are written at most this often, and at shutdown (BindToClose).
		-- A serial reservation (a purchase or grant whose serial is not pooled) writes at once and
		-- carries the pending deltas with it.
		FlushInterval = 60,
		-- While profiles are loaded, other servers' counts are re-read when nothing was written for this long.
		RefreshInterval = 120,
		-- A purchase waits at most this long for its serial; after that the copy is numbered later.
		ReserveTimeout = 8,
		-- A key reserved again within BlockGrowWindow reserves twice the previous block (<= BlockMax), so
		-- busy keys (starter items) are served from the pool; unused serials are returned at shutdown
		-- when no other server reserved after this one.
		BlockGrowWindow = 300,
		BlockMax = 8,
		-- Flushes (not reservations) need more request budget than this.
		BudgetReserve = 4,
		WritePoll = 0.1, -- while another write of the global key is in flight
		ShutdownTimeout = 10, -- part of the BindToClose budget for the final flush (runs beside the profile saves)
	},

	Messages = {
		LoadFailed = "We couldn't load your save data. Please rejoin in a moment.",
		LockLost = "Your save data was opened on another server. Please rejoin.",
		FutureVersion = "This server is out of date. Please rejoin to get the latest version.",
		StillSaving = "Your save data is still saving on another server. Please rejoin in a minute.", -- (audit 2026-11-12)
	},
}

return Immutable.deepFreeze(config)
