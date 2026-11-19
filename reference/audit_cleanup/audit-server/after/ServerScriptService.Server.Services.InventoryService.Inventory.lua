--!strict
--[[
	InventoryService/Inventory — wave H inventory for one server on top of a DataService-like object
	(GetView / GetData / Update) and an exists counter (DataService/ItemExists): the four loadouts,
	owned copies with serials, grants, the shop, and the request handlers. InventoryService creates one
	with the real DataService; specs create their own with a ProfileManager on a MockDataStore.

	Copies are numbered from the exists counter's serial pool: a grant takes pooled serials where it
	can (never yields) and leaves the rest at Serial 0; NumberCopiesAsync then reserves serials (one
	write of the global key), writes them into the profile and commits them to the counter. A purchase
	reserves first (bounded by ReserveTimeout) so its copy is normally numbered in the same update as
	the coins. A serial is committed only after the profile update that holds it succeeded, and
	returned to the pool otherwise.
	(weapon showroom, 2026-10-08) GrantCopiesAsync: the Robux store's grant path (StoreService receipts and
	gifts): copies plus the caller's own change (the receipt id) in ONE profile update, numbered from freshly
	reserved serials, so a receipt is granted once and its copies carry their serials.
	(2026-10-13, weapons screen build, helper S) SetPassives / RequestSetPassives (the passives equipped on one weapon,
	profile v9 Passives; answered on Notify "PassiveResult") and MarkSeen / RequestMarkSeen (the NEW-badge keys seen,
	profile v9 Seen; no answer), on the pure rules in InventoryService/Passives.
	(2026-10-30, minimal Weapons screen W3, lm-weapons) WearSkin / RequestWearSkin: the skin worn per gun (the profile's
	SkinByGun, additive at v12, plus every saved loadout slot holding the gun; answered on Notify "WearSkinResult"), on the
	pure rules in InventoryService/SkinWear; GetSpawnLoadout dresses a slot showing "Default" in its gun's worn skin.
	(2026-11-08, FinalWeapons FAVORITE) SetFavorite / RequestSetFavorite: a gun's favourite star (the profile's Favorites,
	the owned copy's instance id, at most DataConfig.MaxFavorites; answered on Notify "SetFavoriteResult").
	Owner: Chat 20 (wave H rewrite: Chat 35; GrantCopiesAsync: weapon showroom stream B; passives / Seen: weapons screen
	build, helper S; SkinByGun: lm-weapons).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local PlayerTypes = require(ReplicatedStorage.Shared.Types.Player)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local Arsenal = require(script.Parent.Arsenal)
local Ownership = require(script.Parent.Ownership)
local Passives = require(script.Parent.Passives)
local SkinWear = require(script.Parent.SkinWear) -- (2026-10-30, W3) the skin worn per gun
local DataConfig = require(script.Parent.Parent.DataService.DataConfig) -- (2026-11-08, FAVORITE) MaxFavorites

type ProfileView = PlayerTypes.ProfileView
type LoadoutInfo = Arsenal.LoadoutInfo
type LoadoutData = Arsenal.LoadoutData
type Grant = Arsenal.Grant

export type DataLike = {
	GetView: (player: Player) -> ProfileView?,
	GetData: (player: Player) -> any, -- a private copy of the stored profile (ProfileSchema v4), or nil
	Update: (player: Player, mutator: (profile: any) -> ()) -> (boolean, string?),
	RequestSync: ((player: Player) -> ())?,
	RequestSave: ((player: Player) -> ())?,
}

-- The exists counter surface used here (DataService/ItemExists satisfies it).
export type ExistsLike = {
	TakeSerial: (self: any, key: string) -> number?,
	ReturnSerial: (self: any, key: string, serial: number) -> (),
	Commit: (self: any, key: string, count: number?) -> (),
	EnsureSerialsAsync: (self: any, needs: { [string]: number }, timeout: number?) -> boolean,
}

export type Logger = {
	Info: (self: any, format: string, ...any) -> (),
	Warn: (self: any, format: string, ...any) -> (),
}

export type Severity = "Info" | "Low" | "Medium" | "High"

export type Deps = {
	Data: DataLike,
	GetExists: (() -> ExistsLike?)?,
	-- SecurityService:ReportViolation shape.
	Report: ((player: Player, category: string, severity: Severity, detail: string?) -> ())?,
	-- Fires when the player's selected (effective) loadout changes: a different index or new contents.
	OnLoadoutChanged: ((player: Player, loadout: LoadoutInfo) -> ())?,
	-- Answers to the client (Net Notify).
	Notify: ((player: Player, payload: { Kind: string, Data: { [string]: any } }) -> ())?,
	-- Writes Keys.PlayerAttributes.LoadoutIndex.
	SetLoadoutIndex: ((player: Player, index: number) -> ())?,
	Now: (() -> number)?,
	Spawn: ((fn: () -> ()) -> ())?,
	ReserveTimeout: number?,
	-- Sellable skins (default ItemCatalog.Skins, empty today); specs pass future skins.
	Skins: Arsenal.Skins?,
	Log: Logger?,
}

-- (weapon showroom) What GrantCopiesAsync did.
export type CopyGrant = {
	Applied: boolean, -- false: the caller's `apply` declined (nothing changed)
	InstanceIds: { string }, -- the new copies, in grant order
	Keys: { string }, -- their catalog keys (ItemCatalog.KeyOf), in grant order
	Serials: { [string]: number }, -- key -> the new copy's serial (0 = numbered shortly)
}

-- One answered purchase (also the Notify "PurchaseResult" Data).
export type PurchaseResult = {
	ItemId: string,
	SkinId: string?,
	InstanceId: string, -- the bought copy
	Serial: number, -- its serial (0 = numbered shortly)
	Price: number,
	Coins: number, -- coins left
}

local Inventory = {}
Inventory.__index = Inventory

type InventoryFields = {
	_data: DataLike,
	_getExists: () -> ExistsLike?,
	_report: ((Player, string, Severity, string?) -> ())?,
	_onLoadoutChanged: ((Player, LoadoutInfo) -> ())?,
	_notify: ((Player, { Kind: string, Data: { [string]: any } }) -> ())?,
	_setLoadoutIndex: ((Player, number) -> ())?,
	_now: () -> number,
	_spawn: (() -> ()) -> (),
	_reserveTimeout: number,
	_log: Logger?,
	_skins: Arsenal.Skins,
	_buying: { [Player]: boolean },
	_numbering: { [Player]: boolean },
	_pending: { [Player]: LoadoutData }, -- (2026-10-14, Equip frame v2) the Equip frame's slots for the next spawn
	_rolls: { [Player]: { At: number, Loadout: LoadoutInfo } }, -- (Equip frame v2) one Random roll per spawn
}

export type Inventory = typeof(setmetatable({} :: InventoryFields, Inventory))

-- Violation categories.
Inventory.ViolationCategory = "Inventory.SetLoadout" -- legacy RequestSetLoadout
Inventory.SaveCategory = "Inventory.SaveLoadout"
Inventory.PurchaseCategory = "Inventory.Purchase"
Inventory.PassiveCategory = "Inventory.Passives" -- (weapons screen build)
Inventory.WearCategory = "Inventory.WearSkin" -- (2026-10-30, W3)
Inventory.FavoriteCategory = "Inventory.SetFavorite" -- (2026-11-08, FAVORITE)
-- Notify kinds of the answers.
Inventory.LoadoutNotify = "LoadoutResult"
Inventory.PurchaseNotify = "PurchaseResult"
Inventory.PassiveNotify = "PassiveResult" -- (weapons screen build) { ItemId, Ok, Reason? }
Inventory.WearNotify = "WearSkinResult" -- (2026-10-30, W3) { ItemId, SkinId, Ok, Reason? }
Inventory.FavoriteNotify = "SetFavoriteResult" -- (2026-11-08, FAVORITE) { Ok, ItemId?, On?, Reason? }

-- Net validator for the legacy RequestSetLoadout (shape only; Arsenal checks the rest).
local itemId = Schema.string({ minLength = 1, maxLength = ItemCatalog.MaxIdLength })
Inventory.validateRequest = Schema.table({
	WeaponId = itemId,
	SubWeaponId = itemId,
	SpecialId = itemId,
})

function Inventory.new(deps: Deps): Inventory
	assert(type(deps) == "table" and type(deps.Data) == "table", "Inventory.new: deps.Data is required")
	local getExists = deps.GetExists or function(): ExistsLike?
		return nil
	end
	local fields: InventoryFields = {
		_data = deps.Data,
		_getExists = getExists,
		_report = deps.Report,
		_onLoadoutChanged = deps.OnLoadoutChanged,
		_notify = deps.Notify,
		_setLoadoutIndex = deps.SetLoadoutIndex,
		_now = deps.Now or os.time,
		_spawn = deps.Spawn or function(fn: () -> ())
			task.spawn(fn)
		end,
		_reserveTimeout = deps.ReserveTimeout or 8,
		_log = deps.Log,
		_skins = deps.Skins or ItemCatalog.Skins,
		_buying = {},
		_numbering = {},
		_pending = {},
		_rolls = {},
	}
	return setmetatable(fields, Inventory)
end

local function validIndex(index: any): boolean
	return type(index) == "number" and index == index and math.floor(index) == index and index >= 1 and index <= ItemCatalog.LoadoutCount
end

function Inventory._info(self: Inventory, player: Player, profile: any?): LoadoutInfo?
	local data = profile or self._data.GetData(player)
	if data == nil then
		return nil
	end
	local index = data.SelectedLoadout
	return Arsenal.info(data.Loadouts[index], index)
end

function Inventory._fireChanged(self: Inventory, player: Player, before: LoadoutInfo?)
	local after = self:_info(player)
	if after == nil then
		return
	end
	if before ~= nil and before.Index == after.Index and Arsenal.sameLoadout(before, after) then
		return
	end
	local callback = self._onLoadoutChanged
	if callback ~= nil then
		callback(player, after)
	end
end

function Inventory._answer(self: Inventory, player: Player, kind: string, data: { [string]: any })
	local notify = self._notify
	if notify ~= nil then
		notify(player, { Kind = kind, Data = data })
	end
end

function Inventory._resync(self: Inventory, player: Player)
	local resync = self._data.RequestSync
	if resync ~= nil then
		resync(player)
	end
end

------------------------------------------------------------------------------------------------
-- Reading
------------------------------------------------------------------------------------------------

-- Loadout `index` (default: the selected one) with every slot's skin and the legacy fields; the
-- starter loadout while the profile is not loaded.
function Inventory.GetLoadout(self: Inventory, player: Player, index: number?): LoadoutInfo
	local data = self._data.GetData(player)
	if data == nil then
		return Arsenal.starterInfo()
	end
	local chosen = if validIndex(index) then index :: number else data.SelectedLoadout
	return Arsenal.info(data.Loadouts[chosen], chosen)
end

-- The selected loadout index (1 while the profile is not loaded).
function Inventory.GetSelectedIndex(self: Inventory, player: Player): number
	local data = self._data.GetData(player)
	return if data ~= nil then data.SelectedLoadout else 1
end

-- An item id, skin id, special or cosmetic the player owns.
function Inventory.Owns(self: Inventory, player: Player, id: string): boolean
	local data = self._data.GetData(player)
	return data ~= nil and Arsenal.owns(data, id, self._skins)
end

-- The value of everything the player owns (0 while not loaded).
function Inventory.GetNetWorth(self: Inventory, player: Player): number
	local view = self._data.GetView(player)
	local inventory = if view ~= nil then view.Inventory else nil
	return if inventory ~= nil then inventory.NetWorth else 0
end

------------------------------------------------------------------------------------------------
-- Loadouts
------------------------------------------------------------------------------------------------

--[[
	Validates and stores loadout `index` (1-4) from slots { Primary, Secondary, Utility, Special,
	Skins? }. Returns (true) or (false, reason, detail): "NotLoaded" | "BadIndex" | Arsenal reasons |
	"UpdateFailed".
]]
function Inventory.SaveLoadout(self: Inventory, player: Player, index: any, payload: any): (boolean, string?, string?)
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded", nil
	end
	if not validIndex(index) then
		return false, "BadIndex", tostring(index)
	end
	local loadout, reason, detail = Arsenal.validateSlots(data, payload, self._skins)
	if loadout == nil then
		return false, reason, detail
	end
	local chosen = loadout :: LoadoutData
	if Arsenal.sameLoadout(chosen, data.Loadouts[index]) then
		return true, nil, nil
	end
	local before = self:_info(player, data)
	local ok, why = self._data.Update(player, function(profile)
		profile.Loadouts[index] = table.clone(chosen)
		profile.Loadouts[index].Skins = table.clone(chosen.Skins)
		-- (2026-10-14, Equip frame v2, profile v11) a saved loadout may hold Random slots; none = no field
		profile.Loadouts[index].Random = if chosen.Random ~= nil then table.clone(chosen.Random :: { [string]: boolean }) else nil
	end)
	if not ok then
		return false, "UpdateFailed", why
	end
	if index == data.SelectedLoadout then
		self._rolls[player] = nil -- (audit 2026-11-12, server_meta#36) the next spawn / re-equip reads the saved slots
	end
	self:_fireChanged(player, before)
	return true, nil, nil
end

-- Makes loadout `index` the one used on the next spawn. Returns (true) or (false, reason).
function Inventory.SelectLoadout(self: Inventory, player: Player, index: any): (boolean, string?)
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded"
	end
	if not validIndex(index) then
		return false, "BadIndex"
	end
	-- (2026-10-14, Equip frame v2) choosing ANOTHER saved loadout drops the Equip frame's unsaved slots; the same one
	-- (the lobby's RequestDeploy re-selects it right after the frame sent its slots) keeps them. A card loaded again in
	-- the frame is still exact: the frame's lock sends its slots after the select.
	if data.SelectedLoadout ~= index then
		self._pending[player] = nil
		self._rolls[player] = nil
		local before = self:_info(player, data)
		local ok, why = self._data.Update(player, function(profile)
			profile.SelectedLoadout = index
		end)
		if not ok then
			return false, "UpdateFailed: " .. tostring(why)
		end
		self:_fireChanged(player, before)
	end
	local setIndex = self._setLoadoutIndex
	if setIndex ~= nil then
		setIndex(player, index)
	end
	return true, nil
end

--[[
	Server callers and the legacy RequestSetLoadout. `loadout` is either the slot shape (a LoadoutInfo
	from GetLoadout or { Primary, Secondary, Utility, Special, Skins? }; written to its Index when it
	has a valid one, else the selected loadout) or the legacy { WeaponId, SubWeaponId, SpecialId }
	(applied onto the selected loadout: Arsenal.fromLegacy). Returns (true) or (false, reason, detail).
]]
function Inventory.SetLoadout(self: Inventory, player: Player, loadout: any): (boolean, string?, string?)
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded", nil
	end
	if type(loadout) == "table" and loadout.Primary ~= nil then
		local index = if validIndex(loadout.Index) then loadout.Index else data.SelectedLoadout
		return self:SaveLoadout(player, index, {
			Primary = loadout.Primary,
			Secondary = loadout.Secondary,
			Utility = loadout.Utility,
			Special = loadout.Special,
			Skins = loadout.Skins,
		})
	end
	local index = data.SelectedLoadout
	local next, reason, detail = Arsenal.fromLegacy(data, loadout, data.Loadouts[index])
	if next == nil then
		return false, reason, detail
	end
	return self:SaveLoadout(player, index, next)
end

-- Reports a refused request (except NotLoaded / UpdateFailed) and re-syncs the client.
function Inventory._refuse(self: Inventory, player: Player, category: string, reason: string?, detail: string?)
	if reason == "NotLoaded" then
		return
	end
	local report = self._report
	if report ~= nil and reason ~= "UpdateFailed" then
		local severity: Severity = if reason == "Malformed" then "Medium" else "Low"
		report(player, category, severity, string.format("%s: %s", tostring(reason), detail or ""))
	end
	self:_resync(player)
end

-- RequestSetLoadout (legacy one-weapon loadout): every rejection but NotLoaded is reported.
function Inventory.HandleSetLoadoutRequest(self: Inventory, player: Player, payload: any): (boolean, string?)
	local ok, reason, detail = self:SetLoadout(player, payload)
	if not ok then
		self:_refuse(player, Inventory.ViolationCategory, reason, detail)
	end
	return ok, reason
end

-- RequestSaveLoadout { Index, Primary, Secondary, Utility, Special, Skins? } (Net validated the shape).
function Inventory.HandleSaveLoadoutRequest(self: Inventory, player: Player, payload: any): (boolean, string?)
	local index = if type(payload) == "table" then payload.Index else nil
	local ok, reason, detail = self:SaveLoadout(player, index, payload)
	if not ok then
		self:_refuse(player, Inventory.SaveCategory, reason, detail)
	end
	if reason ~= "NotLoaded" then
		self:_answer(player, Inventory.LoadoutNotify, { Action = "Save", Index = index, Ok = ok, Reason = reason })
	end
	return ok, reason
end

-- RequestSelectLoadout { Index }.
function Inventory.HandleSelectLoadoutRequest(self: Inventory, player: Player, payload: any): (boolean, string?)
	local index = if type(payload) == "table" then payload.Index else nil
	local ok, reason = self:SelectLoadout(player, index)
	if not ok and reason ~= "NotLoaded" then
		self:_resync(player)
	end
	if reason ~= "NotLoaded" then
		self:_answer(player, Inventory.LoadoutNotify, { Action = "Select", Index = index, Ok = ok, Reason = reason })
	end
	return ok, reason
end

------------------------------------------------------------------------------------------------
-- Grants and numbering
------------------------------------------------------------------------------------------------

type Taken = { Key: string, Serial: number, Used: boolean }

-- Takes a pooled serial per grant (0 when none). Never yields.
function Inventory._take(self: Inventory, grants: { Grant }): { Taken }
	local exists = self._getExists()
	local taken: { Taken } = {}
	for index, grant in grants do
		local key = ItemCatalog.KeyOf(grant.ItemId, grant.SkinId)
		local serial = if exists ~= nil then exists:TakeSerial(key) else nil
		taken[index] = { Key = key, Serial = serial or 0, Used = false }
	end
	return taken
end

-- Commits the serials an applied update used, returns the others to the pool.
function Inventory._settle(self: Inventory, taken: { Taken }, applied: boolean)
	local exists = self._getExists()
	if exists == nil then
		return
	end
	for _, entry in taken do
		if entry.Serial > 0 then
			if applied and entry.Used then
				exists:Commit(entry.Key, 1)
			else
				exists:ReturnSerial(entry.Key, entry.Serial)
			end
		end
	end
end

function Inventory._hasUnnumbered(self: Inventory, player: Player): boolean
	local data = self._data.GetData(player)
	return data ~= nil and next(Arsenal.unnumbered(data, self._skins)) ~= nil
end

-- Numbers the player's unnumbered copies in the background (one pass at a time per player).
function Inventory.ScheduleNumbering(self: Inventory, player: Player)
	if self._numbering[player] then
		return
	end
	self._numbering[player] = true
	self._spawn(function()
		local ok, err = pcall(function()
			self:NumberCopiesAsync(player)
		end)
		self._numbering[player] = nil
		if not ok and self._log ~= nil then
			self._log:Warn("%s: numbering failed: %s", player.Name, tostring(err))
		end
	end)
end

--[[
	Gives every unnumbered copy of the player a serial: reserves what the pool lacks (yields), writes
	the serials in one profile update, commits them. Returns how many copies are still unnumbered
	(numbering is retried by SyncUnlocks / InventoryService's loop).
]]
function Inventory.NumberCopiesAsync(self: Inventory, player: Player): number
	local data = self._data.GetData(player)
	if data == nil then
		return 0
	end
	local pending = Arsenal.unnumbered(data, self._skins)
	if next(pending) == nil then
		return 0
	end
	local exists = self._getExists()
	if exists == nil then
		return -1
	end
	local needs: { [string]: number } = {}
	for _, key in pending do
		needs[key] = (needs[key] or 0) + 1
	end
	exists:EnsureSerialsAsync(needs, self._reserveTimeout)
	local taken: { [string]: Taken } = {}
	for id, key in pending do
		local serial = exists:TakeSerial(key)
		if serial ~= nil then
			taken[id] = { Key = key, Serial = serial, Used = false }
		end
	end
	if next(taken) == nil then
		return -1
	end
	local ok = self._data.Update(player, function(profile)
		for id, entry in taken do
			local copy = profile.Inventory.Items[id]
			if copy ~= nil and copy.Serial == 0 and ItemCatalog.KeyOf(copy.ItemId, copy.SkinId) == entry.Key then
				copy.Serial = entry.Serial
				entry.Used = true
			end
		end
	end)
	local list: { Taken } = {}
	for _, entry in taken do
		table.insert(list, entry)
	end
	self:_settle(list, ok)
	local after = self._data.GetData(player)
	local left = 0
	if after ~= nil then
		for _ in Arsenal.unnumbered(after, self._skins) do
			left += 1
		end
	end
	return left
end

-- Adds copies (non-yielding; pooled serials where available). Returns (ok, reason, instance ids).
function Inventory._grant(self: Inventory, player: Player, grants: { Grant }): (boolean, string?, { string })
	local taken = self:_take(grants)
	local ids: { string } = {}
	local now = self._now()
	local ok, why = self._data.Update(player, function(profile)
		table.clear(ids)
		for index, grant in grants do
			if Arsenal.findCopy(profile, grant.ItemId, grant.SkinId) == nil then
				table.insert(ids, Arsenal.addCopy(profile, grant, taken[index].Serial, now))
				taken[index].Used = true
			end
		end
	end)
	self:_settle(taken, ok)
	if not ok then
		return false, why, {}
	end
	if self:_hasUnnumbered(player) then
		self:ScheduleNumbering(player)
	end
	return true, nil, ids
end

--[[
	Grants owned copies (rewards, events, admin): an arsenal item, one of its catalog skins (`skinId`;
	with the item when it is not owned yet), a hidden weapon, or a legacy cosmetic. Idempotent. Returns
	(true) or (false, reason).
]]
function Inventory.GrantItem(self: Inventory, player: Player, itemId: string, source: string, skinId: string?): (boolean, string?)
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded"
	end
	local item = if type(itemId) == "string" then ItemCatalog.Items[itemId] else nil
	if item == nil then
		return false, "UnknownItem"
	end
	if item.Kind == "Cosmetic" then
		if table.find(data.OwnedCosmetics, itemId) ~= nil then
			return true, nil
		end
		return self._data.Update(player, function(profile)
			if table.find(profile.OwnedCosmetics, itemId) == nil then
				table.insert(profile.OwnedCosmetics, itemId)
			end
		end)
	end
	if item.Kind == "Special" then
		return false, "NotGrantable" -- specials unlock by level
	end
	local grants: { Grant } = {}
	if not Arsenal.ownsItem(data, itemId) then
		table.insert(grants, { ItemId = itemId })
	end
	if skinId ~= nil then
		local skin = self._skins[skinId]
		if skin == nil or skin.ItemId ~= itemId then
			return false, "UnknownSkin"
		end
		table.insert(grants, { ItemId = itemId, SkinId = skinId })
	end
	if (skinId == nil and #grants == 0) or (skinId ~= nil and Arsenal.ownsSkin(data, skinId, self._skins)) then
		return true, nil -- already owned
	end
	local ok, why, ids = self:_grant(player, grants)
	if ok and #ids > 0 and self._log ~= nil then
		self._log:Info("%s (%d): granted %s%s (%s)", player.Name, player.UserId, itemId, if skinId then " " .. skinId else "", source)
	end
	return ok, why
end

--[[
	(weapon showroom, 2026-10-08) The store's grant: adds a copy of every grant the profile does not hold yet (an
	arsenal item or a catalog skin of it; copies already owned are skipped) in ONE profile update together with
	`apply(profile)`, the caller's own change, which runs first inside the update (it must not yield) and
	returns false to leave the profile unchanged (e.g. a receipt that was already granted). Serials are reserved
	first (yields: one EnsureSerialsAsync bounded by ReserveTimeout); copies they could not cover are numbered
	shortly after (ScheduleNumbering). A serial is committed only when the update applied its copy. Returns
	(true, nil, CopyGrant) or (false, "NotLoaded" | "UpdateFailed", nil).
]]
function Inventory.GrantCopiesAsync(
	self: Inventory,
	player: Player,
	grants: { Grant },
	apply: ((profile: any) -> boolean)?
): (boolean, string?, CopyGrant?)
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded", nil
	end
	local exists = self._getExists()
	if exists ~= nil then
		local needs: { [string]: number } = {}
		for _, grant in grants do
			if Arsenal.findCopy(data, grant.ItemId, grant.SkinId) == nil then
				local key = ItemCatalog.KeyOf(grant.ItemId, grant.SkinId)
				needs[key] = (needs[key] or 0) + 1
			end
		end
		if next(needs) ~= nil then
			local ok, err = pcall(function()
				exists:EnsureSerialsAsync(needs, self._reserveTimeout)
			end)
			if not ok and self._log ~= nil then
				self._log:Warn("%s: serial reservation failed: %s", player.Name, tostring(err))
			end
		end
	end
	local taken = self:_take(grants)
	local now = self._now()
	local result: CopyGrant = { Applied = false, InstanceIds = {}, Keys = {}, Serials = {} }
	local ok, why = self._data.Update(player, function(profile)
		result.Applied = false
		table.clear(result.InstanceIds)
		table.clear(result.Keys)
		table.clear(result.Serials)
		for _, entry in taken do
			entry.Used = false
		end
		if apply ~= nil and apply(profile) == false then
			return
		end
		for index, grant in grants do
			if Arsenal.findCopy(profile, grant.ItemId, grant.SkinId) == nil then
				local entry = taken[index]
				local id = Arsenal.addCopy(profile, grant, entry.Serial, now)
				entry.Used = true
				table.insert(result.InstanceIds, id)
				table.insert(result.Keys, entry.Key)
				result.Serials[entry.Key] = entry.Serial
			end
		end
		result.Applied = true
	end)
	self:_settle(taken, ok and result.Applied)
	if not ok then
		if self._log ~= nil then
			self._log:Warn("%s: copies not granted: %s", player.Name, tostring(why))
		end
		return false, "UpdateFailed", nil
	end
	if result.Applied and #result.Keys > 0 then
		if self._log ~= nil then
			self._log:Info("%s (%d): granted %s", player.Name, player.UserId, table.concat(result.Keys, ", "))
		end
		if self:_hasUnnumbered(player) then
			self:ScheduleNumbering(player)
		end
	end
	return true, nil, result
end

--[[
	On load and after level-ups (never yields): writes legacy cosmetic unlocks, grants missing starter
	items, repairs the four loadouts, publishes LoadoutIndex, starts numbering.
	Returns the granted keys.
]]
function Inventory.SyncUnlocks(self: Inventory, player: Player): { string }
	local data = self._data.GetData(player)
	if data == nil then
		return {}
	end
	local before = self:_info(player, data)
	local cosmetics = Ownership.pendingUnlocks({ Level = data.Level, OwnedWeapons = {}, OwnedCosmetics = data.OwnedCosmetics })
	local cosmeticIds: { string } = {}
	for _, id in cosmetics do
		local item = ItemCatalog.Items[id]
		if item ~= nil and item.Kind == "Cosmetic" then
			table.insert(cosmeticIds, id)
		end
	end
	local grants = Arsenal.missingGrants(data)
	local granted: { string } = {}
	if #grants > 0 then
		local ok, why = self:_grant(player, grants)
		if not ok then
			if self._log ~= nil then
				self._log:Warn("%s: starter grant failed: %s", player.Name, tostring(why))
			end
			return {}
		end
		for _, grant in grants do
			table.insert(granted, ItemCatalog.KeyOf(grant.ItemId, grant.SkinId))
		end
	end
	local repaired: { number } = {}
	local ok, why = self._data.Update(player, function(profile)
		for _, id in cosmeticIds do
			if table.find(profile.OwnedCosmetics, id) == nil then
				table.insert(profile.OwnedCosmetics, id)
			end
		end
		repaired = Arsenal.repairAll(profile, self._skins)
	end)
	if not ok then
		if self._log ~= nil then
			self._log:Warn("%s: unlock sync failed: %s", player.Name, tostring(why))
		end
		return granted
	end
	for _, id in cosmeticIds do
		table.insert(granted, id)
	end
	if #granted > 0 and self._log ~= nil then
		self._log:Info("%s (%d): granted %s", player.Name, player.UserId, table.concat(granted, ", "))
	end
	if #repaired > 0 and self._log ~= nil then
		local list: { string } = {}
		for _, index in repaired do
			table.insert(list, tostring(index))
		end
		self._log:Warn("%s (%d): repaired loadout(s) %s", player.Name, player.UserId, table.concat(list, ", "))
	end
	local setIndex = self._setLoadoutIndex
	local after = self._data.GetData(player)
	if setIndex ~= nil and after ~= nil then
		setIndex(player, after.SelectedLoadout)
	end
	self:_fireChanged(player, before)
	if self:_hasUnnumbered(player) then
		self:ScheduleNumbering(player)
	end
	return granted
end

------------------------------------------------------------------------------------------------
-- Shop
------------------------------------------------------------------------------------------------

--[[
	Buys `itemId` (or its skin `skinId`) with coins: price from ItemCatalog, one copy of each, coins and
	copies in ONE profile update, the bought copy numbered from a freshly reserved serial when the
	global key answers within ReserveTimeout (else numbered shortly after). Yields. Returns
	(true, nil, PurchaseResult) or (false, reason): "NotLoaded" | "Busy" | Arsenal.PurchaseReason |
	"UpdateFailed".
]]
function Inventory.Purchase(self: Inventory, player: Player, itemId: any, skinId: any): (boolean, string?, PurchaseResult?)
	if self._buying[player] then
		return false, "Busy", nil
	end
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded", nil
	end
	local plan, reason = Arsenal.purchasePlan(data, itemId, skinId, self._skins)
	if plan == nil then
		return false, reason, nil
	end
	self._buying[player] = true
	-- (audit 2026-11-13, Lows: server_meta#33) the locked section runs in a pcall so the lock is always released: a raise
	-- from the serial counter or from DataService:Update itself kept it set (the player got "Busy" until rejoin). The raise
	-- is passed on after the release, as before; the normal path is unchanged.
	local taken: { Taken } = {}
	local refused: string? = nil
	local result: PurchaseResult? = nil
	local ran, ok, why = pcall(function(): (boolean, string?)
		local exists = self._getExists()
		if exists ~= nil then
			local needs: { [string]: number } = {}
			for _, grant in plan.Grants do
				local key = ItemCatalog.KeyOf(grant.ItemId, grant.SkinId)
				needs[key] = (needs[key] or 0) + 1
			end
			local ok, err = pcall(function()
				exists:EnsureSerialsAsync(needs, self._reserveTimeout)
			end)
			if not ok and self._log ~= nil then
				self._log:Warn("%s: serial reservation failed: %s", player.Name, tostring(err))
			end
		end
		local grants = plan.Grants
		taken = self:_take(grants)
		local now = self._now()
		return self._data.Update(player, function(profile)
			refused = nil
			result = nil
			-- Re-checked on the stored profile: coins or copies may have changed while we waited.
			local again, againReason = Arsenal.purchasePlan(profile, itemId, skinId, self._skins)
			if again == nil or again.Price ~= plan.Price then
				refused = againReason or "PriceChanged"
				return
			end
			profile.Currency -= again.Price
			local boughtId: string? = nil
			for index, grant in grants do
				if Arsenal.findCopy(profile, grant.ItemId, grant.SkinId) == nil then
					local id = Arsenal.addCopy(profile, grant, taken[index].Serial, now)
					taken[index].Used = true
					if index == 1 then
						boughtId = id
					end
				end
			end
			local id = boughtId :: string
			result = {
				ItemId = again.ItemId,
				SkinId = again.SkinId,
				InstanceId = id,
				Serial = profile.Inventory.Items[id].Serial,
				Price = again.Price,
				Coins = profile.Currency,
			}
		end)
	end)
	self._buying[player] = nil
	if not ran then
		error(ok, 0) -- (audit 2026-11-13, Lows: server_meta#33) the lock is released above; the raise goes on as it did
	end
	self:_settle(taken, ok and refused == nil)
	if not ok then
		if self._log ~= nil then
			self._log:Warn("%s: purchase of %s not applied: %s", player.Name, plan.Key, tostring(why))
		end
		return false, "UpdateFailed", nil
	end
	if refused ~= nil then
		return false, refused, nil
	end
	local save = self._data.RequestSave
	if save ~= nil then
		save(player)
	end
	local bought = result :: PurchaseResult
	if self._log ~= nil then
		self._log:Info(
			"%s (%d): bought %s for %d coins (serial %d, %d coins left)",
			player.Name,
			player.UserId,
			plan.Key,
			bought.Price,
			bought.Serial,
			bought.Coins
		)
	end
	if self:_hasUnnumbered(player) then
		self:ScheduleNumbering(player)
	end
	return true, nil, bought
end

-- RequestPurchaseItem { ItemId, SkinId? } (Net validated the shape). Yields: run it in its own thread.
function Inventory.HandlePurchaseRequest(self: Inventory, player: Player, payload: any): (boolean, string?)
	local itemIdValue = if type(payload) == "table" then payload.ItemId else nil
	local skinIdValue = if type(payload) == "table" then payload.SkinId else nil
	local ok, reason, result = self:Purchase(player, itemIdValue, skinIdValue)
	if reason == "NotLoaded" then
		return ok, reason
	end
	if not ok then
		if reason == "UnknownItem" or reason == "UnknownSkin" or reason == "NotForSale" then
			local report = self._report
			if report ~= nil then
				report(player, Inventory.PurchaseCategory, "Low", string.format("%s: %s %s", tostring(reason), tostring(itemIdValue), tostring(skinIdValue)))
			end
		end
		self:_resync(player)
	end
	local answer: { [string]: any } = { ItemId = itemIdValue, SkinId = skinIdValue, Ok = ok, Reason = reason }
	if result ~= nil then
		answer.InstanceId = result.InstanceId
		answer.Serial = result.Serial
		answer.Price = result.Price
		answer.Coins = result.Coins
	end
	self:_answer(player, Inventory.PurchaseNotify, answer)
	return ok, reason
end

------------------------------------------------------------------------------------------------
-- (2026-10-13, weapons screen build, helper S) Passives and the NEW-badge Seen list
------------------------------------------------------------------------------------------------

--[[
	Equips `list` (0..PassiveConfig.Slots passive ids) on weapon `itemId`, after Passives.plan's checks (an empty list
	takes them all off), in the profile's Passives (kept in every loadout). Never yields. Returns (true) or
	(false, reason, detail): "NotLoaded" | Passives.Reason | "UpdateFailed".
]]
function Inventory.SetPassives(self: Inventory, player: Player, itemId: any, list: any): (boolean, string?, string?)
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded", nil
	end
	local clean, reason, detail = Passives.plan(data, itemId, list)
	if clean == nil then
		return false, reason, detail
	end
	local chosen: { string } = clean
	local stored = if type(data.Passives) == "table" then data.Passives[itemId] else nil
	if Passives.same(stored, chosen) then
		return true, nil, nil
	end
	local ok, why = self._data.Update(player, function(profile)
		Passives.apply(profile, itemId, chosen)
	end)
	if not ok then
		return false, "UpdateFailed", why
	end
	return true, nil, nil
end

-- RequestSetPassives { ItemId, Passives } (Net validated the shape): answered on Notify "PassiveResult"
-- { ItemId, Ok, Reason? }; a refusal re-syncs, and UnknownItem / UnknownPassive are reported (Low) like a purchase's
-- NotForSale.
function Inventory.HandleSetPassivesRequest(self: Inventory, player: Player, payload: any): (boolean, string?)
	local itemIdValue = if type(payload) == "table" then payload.ItemId else nil
	local listValue = if type(payload) == "table" then payload.Passives else nil
	local ok, reason, detail = self:SetPassives(player, itemIdValue, listValue)
	if reason == "NotLoaded" then
		return ok, reason
	end
	if not ok then
		if reason == "UnknownItem" or reason == "UnknownPassive" then
			local report = self._report
			if report ~= nil then
				report(player, Inventory.PassiveCategory, "Low", string.format("%s: %s", tostring(reason), detail or tostring(itemIdValue)))
			end
		end
		self:_resync(player)
	end
	self:_answer(player, Inventory.PassiveNotify, { ItemId = itemIdValue, Ok = ok, Reason = reason })
	return ok, reason
end

--[[
	Marks NEW badges as seen: the known keys (Passives.isSeenKey) among the first PassiveConfig.MaxSeenPerRequest of
	`keys` that Seen lacks are appended (unique) and Seen keeps the newest PassiveConfig.MaxSeen. Unknown keys are
	ignored. Never yields. Returns how many keys were added (0 while not loaded, when nothing is new or the update fails).
]]
function Inventory.MarkSeen(self: Inventory, player: Player, keys: any): number
	local data = self._data.GetData(player)
	if data == nil then
		return 0
	end
	local fresh = Passives.newSeen(data, keys, self._skins)
	if #fresh == 0 then
		return 0
	end
	local added = 0
	local ok = self._data.Update(player, function(profile)
		added = Passives.addSeen(profile, fresh)
	end)
	return if ok then added else 0
end

-- RequestMarkSeen { Keys } (Net validated the shape): no answer (the PlayerDataSync after the update carries Seen).
function Inventory.HandleMarkSeenRequest(self: Inventory, player: Player, payload: any): number
	return self:MarkSeen(player, if type(payload) == "table" then payload.Keys else nil)
end

------------------------------------------------------------------------------------------------
-- (2026-10-30, minimal Weapons screen W3, lm-weapons) the skin worn per gun
------------------------------------------------------------------------------------------------

--[[
	Wears `skinId` on the owned gun `itemId` after SkinWear.plan's checks ("Default" takes the worn skin off): the
	profile's SkinByGun and the skin of every saved loadout slot holding the gun, plus the Equip frame's unsaved slots of
	this match. Never yields. Returns (true) or (false, reason, detail): "NotLoaded" | SkinWear.Reason | "UpdateFailed".
]]
function Inventory.WearSkin(self: Inventory, player: Player, itemId: any, skinId: any): (boolean, string?, string?)
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded", nil
	end
	local fits, reason, detail = SkinWear.plan(data, itemId, skinId, self._skins)
	if not fits then
		return false, reason, detail
	end
	if not SkinWear.same(data, itemId, skinId) then
		local before = self:_info(player)
		local ok, why = self._data.Update(player, function(profile)
			SkinWear.apply(profile, itemId, skinId)
		end)
		if not ok then
			return false, "UpdateFailed", why
		end
		self:_fireChanged(player, before)
	end
	local pending = self._pending[player]
	if pending ~= nil and SkinWear.applyLoadout(pending, itemId, skinId) > 0 then
		self._rolls[player] = nil
	end
	return true, nil, nil
end

-- RequestWearSkin { ItemId, SkinId } (Net validated the shape): answered on Notify "WearSkinResult"
-- { ItemId, SkinId, Ok, Reason? }; a refusal re-syncs, and UnknownItem / UnknownSkin / WrongSkin are reported (Low)
-- like SetPassives' unknown ids.
function Inventory.HandleWearSkinRequest(self: Inventory, player: Player, payload: any): (boolean, string?)
	local itemIdValue = if type(payload) == "table" then payload.ItemId else nil
	local skinIdValue = if type(payload) == "table" then payload.SkinId else nil
	local ok, reason, detail = self:WearSkin(player, itemIdValue, skinIdValue)
	if reason == "NotLoaded" then
		return ok, reason
	end
	if not ok then
		if reason == "UnknownItem" or reason == "UnknownSkin" or reason == "WrongSkin" then
			local report = self._report
			if report ~= nil then
				report(player, Inventory.WearCategory, "Low", string.format("%s: %s", tostring(reason), detail or tostring(itemIdValue)))
			end
		end
		self:_resync(player)
	end
	self:_answer(player, Inventory.WearNotify, { ItemId = itemIdValue, SkinId = skinIdValue, Ok = ok, Reason = reason })
	return ok, reason
end

------------------------------------------------------------------------------------------------
-- (2026-11-08, FinalWeapons FAVORITE; reference/final_weapons/build_v2/favorite) a gun's favourite star
------------------------------------------------------------------------------------------------

-- RequestSetFavorite's checks, in order: Malformed (not a 1..MaxIdLength ItemId and a boolean On), UnknownItem (not a shown
-- arsenal item: specials, hidden and unknown ids), NotOwned (on or off), Full (a new favourite over DataConfig.MaxFavorites).
-- Returns the instance id of the gun's owned copy, or (nil, reason, detail).
local function planFavorite(profile: any, gun: any, on: any): (string?, string?, string?)
	if type(gun) ~= "string" or #gun == 0 or #gun > ItemCatalog.MaxIdLength or type(on) ~= "boolean" then
		return nil, "Malformed", nil
	end
	if ItemCatalog.SlotOf(gun) == nil then
		return nil, "UnknownItem", gun
	end
	local copy = Arsenal.findCopy(profile, gun, nil)
	if copy == nil then
		return nil, "NotOwned", gun
	end
	if on and #profile.Favorites >= DataConfig.MaxFavorites and table.find(profile.Favorites, copy) == nil then
		return nil, "Full", gun
	end
	return copy, nil, nil
end

--[[
	Saves whether the owned gun `itemId` is a favourite, after planFavorite's checks: `on` adds its owned copy's instance id
	to the profile's Favorites, off removes it (already so: nothing is written). Never yields. Returns (true) or
	(false, reason, detail): "NotLoaded" | "Malformed" | "UnknownItem" | "NotOwned" | "Full" | "UpdateFailed".
]]
function Inventory.SetFavorite(self: Inventory, player: Player, itemId: any, on: any): (boolean, string?, string?)
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded", nil
	end
	local planned, reason, detail = planFavorite(data, itemId, on)
	if planned == nil then
		return false, reason, detail
	end
	local copy = planned :: string
	if (table.find(data.Favorites, copy) ~= nil) == on then
		return true, nil, nil
	end
	local ok, why = self._data.Update(player, function(profile)
		local index = table.find(profile.Favorites, copy)
		if on and index == nil then
			table.insert(profile.Favorites, copy)
		elseif not on and index ~= nil then
			table.remove(profile.Favorites, index)
		end
	end)
	if not ok then
		return false, "UpdateFailed", why
	end
	return true, nil, nil
end

-- RequestSetFavorite { ItemId, On } (Net validated the shape): answered on Notify "SetFavoriteResult"
-- { Ok, ItemId?, On?, Reason? }; a refusal re-syncs, and UnknownItem is reported (Low) like WearSkin's unknown ids.
function Inventory.HandleSetFavoriteRequest(self: Inventory, player: Player, payload: any): (boolean, string?)
	local itemIdValue = if type(payload) == "table" then payload.ItemId else nil
	local onValue = if type(payload) == "table" then payload.On else nil
	local ok, reason, detail = self:SetFavorite(player, itemIdValue, onValue)
	if reason == "NotLoaded" then
		return ok, reason
	end
	if not ok then
		if reason == "UnknownItem" then
			local report = self._report
			if report ~= nil then
				report(player, Inventory.FavoriteCategory, "Low", string.format("%s: %s", tostring(reason), detail or tostring(itemIdValue)))
			end
		end
		self:_resync(player)
	end
	self:_answer(player, Inventory.FavoriteNotify, {
		Ok = ok,
		ItemId = if type(itemIdValue) == "string" then itemIdValue else nil,
		On = if type(onValue) == "boolean" then onValue else nil,
		Reason = reason,
	})
	return ok, reason
end

-- Forgets per-player state (the player left).
function Inventory.Forget(self: Inventory, player: Player)
	self._buying[player] = nil
	self._numbering[player] = nil
	self._pending[player] = nil
	self._rolls[player] = nil
end

------------------------------------------------------------------------------------------------
-- (2026-10-14, Equip frame v2; reference/equip_frame_v2/PLAN.md §10.2, D2 A / D7 A) the next spawn
------------------------------------------------------------------------------------------------

Inventory.EquipCategory = "Inventory.EquipLoadout"
Inventory.RollWindow = 2 -- seconds: calls within this of the first (equipInitial + CharacterSpawned) share one roll

--[[
	The Equip frame's 4 slots for the player's next spawn in this match (RequestEquipLoadout): validated like a save
	(ownership, slots, skins, Random), kept in memory only (never written to the profile). Returns (true) or
	(false, reason, detail). Cleared by SelectLoadout, Forget and ClearPending (match end).
]]
function Inventory.EquipNextSpawn(self: Inventory, player: Player, payload: any): (boolean, string?, string?)
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded", nil
	end
	local loadout, reason, detail = Arsenal.validateSlots(data, payload, self._skins)
	if loadout == nil then
		return false, reason, detail
	end
	self._pending[player] = loadout :: LoadoutData
	self._rolls[player] = nil
	return true, nil, nil
end

-- Drops the unsaved slots of one player (nil = everyone: the match ended).
function Inventory.ClearPending(self: Inventory, player: Player?)
	if player == nil then
		table.clear(self._pending)
		table.clear(self._rolls)
	else
		self._pending[player] = nil
		self._rolls[player] = nil
	end
end

-- Whether the player has unsaved Equip frame slots waiting (specs, DevBridge).
function Inventory.HasPending(self: Inventory, player: Player): boolean
	return self._pending[player] ~= nil
end

--[[
	What a spawn equips: the Equip frame's slots when they are waiting, else the selected saved loadout; Random slots
	rolled (Arsenal.rolled; one roll per RollWindow, so the two equips of a first spawn agree), and (2026-10-30, W3) every
	slot showing "Default" dressed in its gun's worn skin (SkinWear.dress: SkinByGun). The starter loadout while the
	profile is not loaded. `roll(list)` picks (specs); default uniform.
]]
function Inventory.GetSpawnLoadout(self: Inventory, player: Player, roll: ((list: { string }) -> string)?): LoadoutInfo
	local data = self._data.GetData(player)
	if data == nil then
		return Arsenal.starterInfo()
	end
	local now = os.clock()
	local cached = self._rolls[player]
	if cached ~= nil and now - cached.At <= Inventory.RollWindow then
		return cached.Loadout
	end
	local index = data.SelectedLoadout
	local base = self._pending[player] or data.Loadouts[index]
	local info = Arsenal.info(SkinWear.dress(data, Arsenal.rolled(data, base, roll), self._skins), index)
	self._rolls[player] = { At = now, Loadout = info }
	return info
end

-- RequestEquipLoadout { Primary, Secondary, Utility, Special, Skins?, Random? } (Net validated the shape). Refusals are
-- reported like a save and answered on Notify LoadoutResult { Action = "Equip", Ok = false, Reason }.
function Inventory.HandleEquipLoadoutRequest(self: Inventory, player: Player, payload: any): (boolean, string?)
	local ok, reason, detail = self:EquipNextSpawn(player, payload)
	if not ok then
		self:_refuse(player, Inventory.EquipCategory, reason, detail)
		if reason ~= "NotLoaded" then
			self:_answer(player, Inventory.LoadoutNotify, { Action = "Equip", Ok = false, Reason = reason })
		end
	end
	return ok, reason
end

return Inventory
