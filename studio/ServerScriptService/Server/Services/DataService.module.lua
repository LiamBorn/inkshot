--!strict
--[[
	DataService — persistent player profiles on DataStoreService: versioned schema with forward
	migrations, session locking, autosave, save on leave and on shutdown (Stop/BindToClose), retries
	with backoff, request-budget awareness, and an in-memory mock store used automatically in Studio
	when DataStore access is unavailable (clearly logged). The only writer of persistent data:
	other services mutate profiles exclusively through DataService:Update.

	Public API (Documentation/CONTRACTS.md §6):
	  ProfileLoaded: Signal<(Player)>
	  :IsLoaded(player): boolean
	  :GetView(player): ProfileView?                         -- fresh copy, safe to keep
	  :Update(player, mutator): (boolean, string?)           -- server-only mutation path
	Additive: :RequestSave(player), :RequestSync(player), :SaveAsync(player) (yields),
	  :GetStoreKind(), :GetProfileInfo(player).
	(audit 2026-11-12, server_meta#2) :BackupProfile(player, reason) (yields): a copy of the loaded profile to its backup key
	  (ProfileManager:BackupAsync), written by the admin resetdata before it resets.
	(audit 2026-11-12, D3 / server_meta#11) :AppendAdminAudit(entries) (yields): AdminService's audit batches, appended to
	  today's audit key in the profile store (ProfileManager:AppendLogAsync).
	(wave H, Chat 35) :GetProfileData(player) (server-only private copy of the stored profile; schema v15 today, ProfileSchema.CurrentVersion (audit 2026-11-13, round 5: server_meta#55)),
	  :GetItemExists() (the global exists counters + serial pools, DataService/ItemExists),
	  :GetExistsCounts(keys?).
	(weekly quests, 2026-10-10, server helper) ProfileReleasing: Signal<(Player)> fires as a player leaves, right
	before the leave save starts (Update still works inside a handler that does not yield; afterwards it answers
	"Released"). QuestService writes a leaver's last quest progress there, whatever order the engine runs the
	PlayerRemoving handlers in.
	ONE DataStore: the profile store (DataConfig.StoreName / StudioStoreName or the Studio mock) holds
	the profiles (`Player_<UserId>`) and the global item exists record (DataConfig.GlobalKey); nothing
	else in the game opens a DataStore while RankedConfig.Storage.UseDataStores is off
	(audit 2026-11-13, round 5: R5-14) and SecurityConfig.Actions.Kick.Record is off (its kick record store, opened only on a real kick).
	(Lobby HUD, 2026-10-12) each sync also mirrors the view's Stats.Wins into the Player attribute Wins (the lobby's list).
	(2026-10-15, InkShot Settings build: key rebinding; reference/settings_inkshot/build/rebind/CHANGES.md)
	RequestSaveKeyBinds (Net.Server.On + Shared/Input/KeyBinds.validateRequest) stores the rebound keys as the profile's
	KeyBinds (schema v12; only the rows that differ from the defaults).
	(2026-11-04, Shop build shop-systems, shared with the Missions build) :AddGems(player, amount): the gem balance (profile
	Gems, additive at v12; ProfileSchema) changes only by DataService/Gems' rule: Gems.add inside an Update mutator, or this
	one-update wrapper for writers that change nothing else.
	Remotes: RequestSaveSettings (Net.Server.On + Schema validator), PlayerDataSync (Net.Server.Fire to
	the owner after load and after every change, coalesced per frame; the exists counts in
	ProfileView.Inventory refresh at most every autosave tick).
	Owner: Chat 20 (wave H: Chat 35). Internals: ProfileManager (locks/saves), ProfileSchema, Migrations,
	SettingsSchema, MockDataStore, RobloxDataStore, DataConfig, Util, ItemExists.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local PlayerTypes = require(ReplicatedStorage.Shared.Types.Player)
local PlayerUtil = require(ReplicatedStorage.Shared.Utilities.PlayerUtil)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local SecurityService = require(script.Parent.SecurityService)
local DataConfig = require(script.DataConfig)
local MockDataStore = require(script.MockDataStore)
local ProfileManager = require(script.ProfileManager)
local RobloxDataStore = require(script.RobloxDataStore)
local SettingsSchema = require(script.SettingsSchema)
local Util = require(script.Util)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local ItemExists = require(script.ItemExists)
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds) -- (2026-10-15, key rebinding)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local ProfileSchema = require(script.ProfileSchema)
local Gems = require(script.Gems) -- (2026-11-04, Shop build) the gem balance's write rule

type ProfileView = PlayerTypes.ProfileView
type ProfileData = ProfileSchema.ProfileData

export type StoreKind = "Pending" | "Mock" | "DataStore"

export type ProfileInfo = {
	LoadOutcome: string,
	FromVersion: number,
	ReadOnly: boolean,
	Temporary: boolean,
	Revision: number,
	SavedRevision: number,
	StoreKind: StoreKind,
}

local log = Log.new("DataService")

local DataService = {
	Name = "DataService",
	Dependencies = { "SecurityService" },
	-- Fired after a player's profile is loaded and locked (handlers may call Update).
	ProfileLoaded = Signal.new() :: Signal.Signal<Player>,
	-- (2026-11-08, reference/avatar_r6) Fired after a player's saved Settings changed (AvatarService: AvatarRig).
	SettingsChanged = Signal.new() :: Signal.Signal<Player>,
	-- (weekly quests, 2026-10-10) Fired as a player leaves, just before the leave save (handlers may call Update
	-- without yielding: the save starts once every handler has returned or yielded).
	-- (audit 2026-11-13, Lows: server_meta#15) Also at shutdown, first thing in Stop, for every profile still loaded; once
	-- per player either way.
	ProfileReleasing = Signal.new() :: Signal.Signal<Player>,
}

local manager: ProfileManager.ProfileManager? = nil
local itemExists: ItemExists.ItemExists? = nil
local maid = Maid.new()
local storeKind: StoreKind = "Pending"
local running = false
local pendingSync: { [Player]: boolean } = {}
-- (audit 2026-11-13, Lows: server_meta#15) the players Stop fired ProfileReleasing for: their leave (the kicks after a
-- shutdown) skips it, so nobody gets it twice. Cleared at that leave, not on release: at shutdown the release can end
-- before the player's PlayerRemoving
local releasingAtStop: { [Player]: boolean } = {}
local syncScheduled = false
local countsDirty = false -- exists counts changed: every owner view is re-sent at the next tick
-- (weapon showroom, 2026-10-08) every ownable catalog key: the coin shop's keys plus the premium bundle skins
-- (ItemCatalog.ShopKeys leaves those out), so their copies get an Exists count too ("#0042 of N").
local SHOP_KEYS = ItemCatalog.CatalogKeys()

local function flushSyncs()
	syncScheduled = false
	local players = pendingSync
	pendingSync = {}
	local current = manager
	if current == nil then
		return
	end
	for player in players do
		local view = current:GetView(player)
		if view ~= nil and player.Parent ~= nil then
			Net.Server.Fire("PlayerDataSync", player, view)
			-- (Lobby HUD, 2026-10-12) everyone's wins for the lobby's Players list (Keys.PlayerAttributes.Wins)
			local stats = (view :: any).Stats
			local wins = if type(stats) == "table" and type(stats.Wins) == "number" then stats.Wins else 0
			if player:GetAttribute(Keys.PlayerAttributes.Wins) ~= wins then
				player:SetAttribute(Keys.PlayerAttributes.Wins, wins)
			end
		end
	end
end

local function scheduleSync(player: Player)
	pendingSync[player] = true
	if not syncScheduled then
		syncScheduled = true
		task.defer(flushSyncs)
	end
end

local function useMock(reason: string): ProfileManager.Store
	storeKind = "Mock"
	log:Warn(
		"DataStore access is unavailable in Studio (%s). Using the in-memory MOCK store: profiles start fresh every playtest and are NEVER persisted.",
		reason
	)
	return (MockDataStore.new("StudioMock") :: any) :: ProfileManager.Store
end

-- Picks the store. Yields (Studio probes DataStore access). Live servers never use the mock.
local function resolveStore(): ProfileManager.Store
	if not RunService:IsStudio() then
		while true do
			local ok, storeOrError = pcall(RobloxDataStore.new, DataConfig.StoreName)
			if ok then
				storeKind = "DataStore"
				log:Info("using DataStore %q", DataConfig.StoreName)
				return (storeOrError :: any) :: ProfileManager.Store
			end
			log:Error("GetDataStore(%q) failed: %s; retrying", DataConfig.StoreName, tostring(storeOrError))
			task.wait(DataConfig.RetryMaxDelay)
		end
	end

	local mode = DataConfig.StudioStoreMode
	if mode == "Mock" then
		return useMock("forced by DataConfig.StudioStoreMode")
	end
	local ok, storeOrError = pcall(RobloxDataStore.new, DataConfig.StudioStoreName)
	if not ok then
		return useMock(tostring(storeOrError))
	end
	local store = storeOrError :: RobloxDataStore.RobloxDataStore
	local probeOk, probeError = pcall(function()
		return store:GetAsync("__access_probe")
	end)
	if not probeOk then
		return useMock(tostring(probeError))
	end
	storeKind = "DataStore"
	log:Info("using DataStore %q in Studio (live profiles are never touched from Studio)", DataConfig.StudioStoreName)
	return (store :: any) :: ProfileManager.Store
end

-- RequestSaveSettings handler (after Net's rate limit and SettingsSchema.validateRequest).
local function onSaveSettings(player: Player, payload: any)
	local current = manager
	if current == nil then
		return
	end
	local view = current:GetView(player)
	if view == nil then
		return -- not loaded yet: the client re-sends after PlayerDataSync
	end
	local settings, reason = SettingsSchema.sanitize(payload, view.Settings)
	if settings == nil then
		SecurityService:ReportViolation(player, "Data.Settings", "Low", reason)
		DataService:RequestSync(player)
		return
	end
	if Util.deepEqual(settings, view.Settings) then
		return
	end
	local updated = current:Update(player, function(profile)
		profile.Settings = settings
	end)
	if updated then -- (audit 2026-11-12, server_meta#24) only a change that went through
		DataService.SettingsChanged:Fire(player) -- (2026-11-08)
	end
end

-- (2026-10-15, key rebinding) RequestSaveKeyBinds handler (after Net's rate limit and KeyBinds.validateRequest): the
-- profile's KeyBinds become the sent rows, normalised (KeyBinds.sanitize: only the rows that differ from the defaults).
local function onSaveKeyBinds(player: Player, payload: any)
	local current = manager
	if current == nil then
		return
	end
	local view = current:GetView(player)
	if view == nil then
		return -- not loaded yet: the client re-sends after PlayerDataSync
	end
	local binds = KeyBinds.sanitize(payload.Binds)
	local stored = (view :: any).KeyBinds
	if type(stored) == "table" and Util.deepEqual(binds, stored) then
		return
	end
	current:Update(player, function(profile)
		profile.KeyBinds = binds
	end)
end

-- Re-sends every loaded owner's view (the exists counts changed). Called from the autosave loop.
local function syncAll()
	local current = manager
	if current == nil then
		return
	end
	for _, profile in current:GetProfiles() do
		if not profile.Released then
			scheduleSync(profile.Player)
		end
	end
end

function DataService:Init()
	local counter = ItemExists.new({
		Log = log,
		OnCountsChanged = function()
			countsDirty = true
		end,
	})
	itemExists = counter
	local current = ProfileManager.new({
		Log = log,
		JobId = game.JobId,
		PlaceId = game.PlaceId,
		IsStudio = RunService:IsStudio(),
		OnLoaded = function(player: Player, _profile)
			DataService.ProfileLoaded:Fire(player)
			scheduleSync(player)
		end,
		OnChanged = scheduleSync,
		OnReleased = function(player: Player)
			pendingSync[player] = nil
		end,
		ViewExtras = function(): ProfileSchema.ViewExtras
			return { Exists = counter:GetCounts(SHOP_KEYS) }
		end,
	})
	manager = current

	Net.Server.SetValidator("RequestSaveSettings", SettingsSchema.validateRequest)
	maid:Add(Net.Server.On("RequestSaveSettings", onSaveSettings))
	Net.Server.SetValidator("RequestSaveKeyBinds", KeyBinds.validateRequest) -- (2026-10-15, key rebinding)
	maid:Add(Net.Server.On("RequestSaveKeyBinds", onSaveKeyBinds))

	-- Loads wait for the store chosen in Start; players already present are included.
	maid:Add(PlayerUtil.onPlayerAdded(function(player: Player)
		current:LoadAsync(player)
	end))
	maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
		if releasingAtStop[player] then
			releasingAtStop[player] = nil -- (audit 2026-11-13, Lows: server_meta#15) Stop fired it already: never twice
		else
			DataService.ProfileReleasing:Fire(player) -- (weekly quests) last writes before the leave save
		end
		task.spawn(function()
			current:ReleaseAsync(player, "Leave")
		end)
	end))
end

function DataService:Start()
	running = true
	local current = manager :: ProfileManager.ProfileManager
	local counter = itemExists :: ItemExists.ItemExists
	maid:Add(task.spawn(function()
		local store = resolveStore()
		script:SetAttribute("StoreKind", storeKind)
		current:SetStore(store)
		-- The global exists record lives in the same store (DataConfig.GlobalKey).
		counter:SetStore((store :: any) :: ItemExists.Store)
		task.spawn(function()
			counter:RefreshAsync()
		end)
		while running do
			task.wait(DataConfig.AutosaveTick)
			if running then
				-- (audit 2026-11-12, server_meta#16) one error must not end autosaves and lock heartbeats for the whole server
				local ok, problem = pcall(function()
					current:AutosaveStep()
					counter:Step(#current:GetProfiles() > 0)
					if countsDirty then
						countsDirty = false
						syncAll()
					end
				end)
				if not ok then
					log:Error("autosave tick failed: %s", tostring(problem))
				end
			end
		end
	end))
end

-- Server shutdown (Bootstrap's BindToClose through ShutdownChain: after every unit that depends on DataService, at the
-- latest ShutdownChain.Config.BeforeSave s in; DataService has no BindToClose of its own (audit 2026-11-13, round 5: server_meta#55)): save and release
-- every profile. Yields.
function DataService:Stop()
	running = false
	local current = manager
	if current == nil then
		return
	end
	-- (audit 2026-11-13, Lows: server_meta#15) ProfileReleasing for every loaded player first, as on a leave (last writes
	-- before the shutdown saves). A profile already Releasing is in its leave save and had it then. Signal runs each handler
	-- in its own thread under xpcall: a handler that errors or yields can't stop or hold up the saves
	for _, profile in current:GetProfiles() do
		if not profile.Released and not profile.Releasing then
			releasingAtStop[profile.Player] = true
			DataService.ProfileReleasing:Fire(profile.Player)
		end
	end
	local started = os.clock()
	-- The exists flush runs beside the profile saves (both within the BindToClose budget).
	local counter = itemExists
	local countsDone = counter == nil
	local countsOk = true
	if counter ~= nil then
		task.spawn(function()
			countsOk = counter:ShutdownAsync(DataConfig.Exists.ShutdownTimeout)
			countsDone = true
		end)
	end
	local released, failed, pending = current:ShutdownAsync(DataConfig.ShutdownTimeout)
	while not countsDone and os.clock() - started < DataConfig.ShutdownTimeout do
		task.wait(DataConfig.SaveWaitPoll)
	end
	log:Info(
		"shutdown: %d profile(s) saved and released, %d failed, %d still pending; item exists %s (%d ms, store %s)",
		released,
		failed,
		pending,
		if not countsDone then "still writing" elseif countsOk then "flushed" else "NOT flushed",
		math.floor((os.clock() - started) * 1000 + 0.5),
		storeKind
	)
	maid:Cleanup()
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

function DataService:IsLoaded(player: Player): boolean
	local current = manager
	return current ~= nil and current:IsLoaded(player)
end

-- A fresh copy of the owner's profile view, or nil while the profile is not loaded.
function DataService:GetView(player: Player): ProfileView?
	local current = manager
	if current == nil then
		return nil
	end
	return current:GetView(player)
end

--[[
	The server-only mutation path. `mutator(profile)` receives a private copy of the stored profile
	(ProfileSchema v1 fields) and must not yield or keep the table. The change is validated and
	applied atomically, then synced to the owner; nothing is applied if the mutator errors or the
	result is invalid. Returns (true) or (false, reason).
]]
function DataService:Update(player: Player, mutator: (profile: any) -> ()): (boolean, string?)
	if type(mutator) ~= "function" then
		error("DataService:Update: mutator must be a function", 2)
	end
	local current = manager
	if current == nil then
		return false, "NotReady"
	end
	return current:Update(player, mutator)
end

-- Saves this profile at the next autosave tick (e.g. after match rewards). Does not yield.
function DataService:RequestSave(player: Player)
	local current = manager
	if current ~= nil then
		current:RequestSave(player)
	end
end

-- Re-sends PlayerDataSync to the owner (e.g. after a rejected request). Does not yield.
function DataService:RequestSync(player: Player)
	local current = manager
	if current ~= nil and current:IsLoaded(player) then
		scheduleSync(player)
	end
end

-- Saves this profile now. Yields. Returns whether the write succeeded.
function DataService:SaveAsync(player: Player): boolean
	local current = manager
	local profile = if current then current:Get(player) else nil
	if current == nil or profile == nil or profile.Released then
		return false
	end
	local ok = current:SaveAsync(profile, "Manual", false)
	return ok
end

--[[
	(audit 2026-11-12, server_meta#2 / #12) Writes a copy of the player's loaded profile to their backup key in the profile
	store (`Player_<UserId>` .. DataConfig.BackupSuffix, the newest DataConfig.BackupKeep copies; ProfileManager:BackupAsync)
	before a destructive change (the admin resetdata). Yields. Returns (true) or (false, reason).
]]
function DataService:BackupProfile(player: Player, reason: string): (boolean, string?)
	local current = manager
	if current == nil then
		return false, "NotReady"
	end
	return current:BackupAsync(player, reason)
end

--[[
	(audit 2026-11-12, D3 / server_meta#11) Appends AdminService's audit entries (every admin command run or refused, written
	in batches and at shutdown) to today's audit key in the profile store: DataConfig.AdminAuditPrefix .. the UTC date
	("AdminAudit_2026-11-12"), the newest DataConfig.AdminAuditKeep entries. Studio writes its own store (or the mock), like
	profiles. Yields. Returns (true) or (false, reason); the caller keeps the entries for the next try.
]]
function DataService:AppendAdminAudit(entries: { any }): (boolean, string?)
	local current = manager
	if current == nil then
		return false, "NotReady"
	end
	local key = (DataConfig.AdminAuditPrefix or "AdminAudit_") .. os.date("!%Y-%m-%d", os.time())
	return current:AppendLogAsync(key, entries, DataConfig.AdminAuditKeep or 2000)
end

-- (wave H) A private deep copy of the stored profile (ProfileSchema v4), or nil while not loaded.
-- Server-only reads (InventoryService checks); change it only through Update.
function DataService:GetProfileData(player: Player): ProfileData?
	local current = manager
	if current == nil then
		return nil
	end
	return current:GetData(player)
end

-- (wave H) The global item exists counters and serial pools (InventoryService numbers copies with it).
function DataService:GetItemExists(): ItemExists.ItemExists?
	return itemExists
end

-- (wave H) The latest known copies per key (`keys`, default every catalog key: ItemCatalog.CatalogKeys()).
function DataService:GetExistsCounts(keys: { string }?): { [string]: number }
	local counter = itemExists
	if counter == nil then
		return {}
	end
	return counter:GetCounts(keys or SHOP_KEYS)
end

--[[
	(2026-11-04, Shop build shop-systems, shared with the Missions build) Adds `amount` gems to the player's balance (a
	negative amount spends them) in ONE profile update, by DataService/Gems' rule: a grant is clamped at Gems.Max, a spend
	larger than the balance is refused "NotEnough", a non-whole amount "BadAmount"; a refusal changes nothing. Writers
	that also change their own state (a store receipt, a claimed mission) call Gems.add inside their own Update instead.
	Does not yield. Returns (true, nil, balance) or (false, reason, balance?).
]]
function DataService:AddGems(player: Player, amount: number): (boolean, string?, number?)
	local current = manager
	if current == nil then
		return false, "NotReady", nil
	end
	local data = current:GetData(player)
	if data == nil then
		return false, "NotLoaded", nil
	end
	local allowed, why = Gems.check(data, amount)
	if not allowed or amount == 0 then
		return allowed, why, Gems.get(data)
	end
	local refusal: string? = nil
	local balance: number? = nil
	local ok, problem = current:Update(player, function(profile)
		local added, reason = Gems.add(profile, amount)
		refusal = if added then nil else reason
		balance = Gems.get(profile)
	end)
	if not ok then
		return false, problem, nil
	end
	if refusal ~= nil then
		return false, refusal, balance
	end
	return true, nil, balance
end

-- "Pending" until the store is chosen, then "Mock" (Studio without DataStore access) or "DataStore".
function DataService:GetStoreKind(): StoreKind
	return storeKind
end

-- Diagnostics for tools and tests.
function DataService:GetProfileInfo(player: Player): ProfileInfo?
	local current = manager
	local profile = if current then current:Get(player) else nil
	if profile == nil then
		return nil
	end
	return {
		LoadOutcome = profile.LoadOutcome,
		FromVersion = profile.FromVersion,
		ReadOnly = profile.ReadOnly,
		Temporary = profile.Temporary,
		Revision = profile.Revision,
		SavedRevision = profile.SavedRevision,
		StoreKind = storeKind,
	}
end

return DataService
