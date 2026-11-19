--!strict
--[[
	InventoryService — the wave H inventory (Documentation/WAVE_H.md §4.5): owned weapon / skin copies
	with serials (numbered from the global exists counter), the four loadouts, the coin shop, level
	unlocks of legacy cosmetics, and the loadout / shop requests.

	Public API (stable; Documentation/handoffs/35-data.md):
	  :GetLoadout(player, index?): LoadoutInfo   -- index 1-4 (default: the selected loadout); the
	      starter loadout while not loaded. LoadoutInfo = { Index, Primary, Secondary, Utility, Special,
	      Skins = { Primary, Secondary, Utility } (skin ids, always filled), WeaponId, SubWeaponId,
	      SpecialId } (the last three: the legacy Types/Combat.Loadout view, WeaponId = Primary).
	  :GetSelectedLoadoutIndex(player): number
	  :SaveLoadout(player, index, slots): (boolean, string?)     -- validated like RequestSaveLoadout
	  :SelectLoadout(player, index): (boolean, string?)
	  :SetLoadout(player, loadout): (boolean, string?)  -- slot shape (to its Index or the selected one)
	      or the legacy { WeaponId, SubWeaponId, SpecialId } (onto the selected loadout)
	  :Owns(player, id): boolean                        -- item id, skin id, special (level), cosmetic
	  :GetNetWorth(player): number
	  :Purchase(player, itemId, skinId?): (boolean, string?, PurchaseResult?)   -- yields
	  :GrantItem(player, itemId, source, skinId?): (boolean, string?)
	  :GrantCopiesAsync(player, grants, apply?): (boolean, string?, CopyGrant?)   -- yields; (weapon showroom,
	      2026-10-08) StoreService's receipt grants: copies + the caller's change in one update, numbered
	  :SyncUnlocks(player): { string }                  -- on load and after level-ups (ProgressionService)
	  :SetPassives(player, itemId, list): (boolean, string?)   -- (2026-10-13, weapons screen build, helper S) equips
	      0..PassiveConfig.Slots unlocked passives on an owned weapon (checked like RequestSetPassives)
	  :MarkSeen(player, keys): number                   -- (weapons screen) NEW-badge keys seen; how many were added
	  :WearSkin(player, itemId, skinId): (boolean, string?)   -- (2026-10-30, minimal Weapons screen W3) wears an owned
	      skin on an owned gun, saved per gun (profile SkinByGun) and on every saved loadout slot holding it
	  .LoadoutChanged: Signal<(Player, LoadoutInfo)>    -- the selected loadout changed (index or contents)
	Remotes: RequestSaveLoadout / RequestSelectLoadout / RequestPurchaseItem (RequestSchemas validators;
	answered with Notify "LoadoutResult" / "PurchaseResult" and PlayerDataSync), legacy
	RequestSetLoadout (old menus). Player attribute Keys.PlayerAttributes.LoadoutIndex = selected loadout.
	(weapons screen build) RequestSetPassives (Notify "PassiveResult" { ItemId, Ok, Reason? }) and RequestMarkSeen (no
	answer), both followed by PlayerDataSync. (2026-10-30, W3) RequestWearSkin (Notify "WearSkinResult" { ItemId, SkinId,
	Ok, Reason? }), followed by PlayerDataSync; GetSpawnLoadout dresses a "Default" slot in its gun's worn skin.
	(2026-11-08, FinalWeapons FAVORITE) RequestSetFavorite (Notify "SetFavoriteResult" { Ok, ItemId?, On?, Reason? }), followed
	by PlayerDataSync: a gun's favourite star, saved in the profile's Favorites.
	The saved loadout is a preference: it never re-equips anyone by itself (WeaponService reads
	GetLoadout at spawn and re-equips outside matches on LoadoutChanged).
	Owner: Chat 20 (wave H: Chat 35).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local PlayerUtil = require(ReplicatedStorage.Shared.Utilities.PlayerUtil)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local DataService = require(script.Parent.DataService)
local DataConfig = require(script.Parent.DataService.DataConfig)
local SecurityService = require(script.Parent.SecurityService)
local Arsenal = require(script.Arsenal)
local Inventory = require(script.Inventory)

export type LoadoutInfo = Arsenal.LoadoutInfo
export type PurchaseResult = Inventory.PurchaseResult
export type CopyGrant = Inventory.CopyGrant

local log = Log.new("InventoryService")

local InventoryService = {
	Name = "InventoryService",
	Dependencies = { "DataService", "SecurityService" },
	-- Fired after the player's selected loadout changes (a request, a repair, another index). Handlers
	-- get a copy.
	LoadoutChanged = Signal.new() :: Signal.Signal<Player, LoadoutInfo>,
}

local inventory: Inventory.Inventory? = nil
local maid = Maid.new()
local running = false

local function fireNotify(player: Player, payload: { Kind: string, Data: { [string]: any } })
	if player.Parent == nil then
		return
	end
	local ok, err = pcall(Net.Server.Fire, "Notify", player, payload)
	if not ok then
		log:Warn("Notify %s to %s failed: %s", payload.Kind, player.Name, tostring(err))
	end
end

function InventoryService:Init()
	local current = Inventory.new({
		Data = {
			GetView = function(player: Player)
				return DataService:GetView(player)
			end,
			GetData = function(player: Player): any
				return DataService:GetProfileData(player)
			end,
			Update = function(player: Player, mutator: (profile: any) -> ())
				return DataService:Update(player, mutator)
			end,
			RequestSync = function(player: Player)
				DataService:RequestSync(player)
			end,
			RequestSave = function(player: Player)
				DataService:RequestSave(player)
			end,
		},
		GetExists = function(): Inventory.ExistsLike?
			return (DataService:GetItemExists() :: any) :: Inventory.ExistsLike?
		end,
		Report = function(player: Player, category: string, severity, detail: string?)
			SecurityService:ReportViolation(player, category, severity, detail)
		end,
		OnLoadoutChanged = function(player: Player, loadout: LoadoutInfo)
			InventoryService.LoadoutChanged:Fire(player, loadout)
		end,
		Notify = fireNotify,
		SetLoadoutIndex = function(player: Player, index: number)
			if player.Parent ~= nil then
				player:SetAttribute(Keys.PlayerAttributes.LoadoutIndex, index)
			end
		end,
		ReserveTimeout = DataConfig.Exists.ReserveTimeout,
		Log = log,
	})
	inventory = current

	maid:Add(DataService.ProfileLoaded:Connect(function(player: Player)
		current:SyncUnlocks(player)
	end))
	maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
		current:Forget(player)
	end))
	-- (2026-10-14, Equip frame v2) the Equip frame's unsaved slots last one match: dropped when it ends
	local phaseKey = (Keys.MatchAttributes :: any).MatchPhase or "MatchPhase"
	local livePhases = { Playing = true, FinalPhase = true }
	local lastPhase = ReplicatedStorage:GetAttribute(phaseKey)
	maid:Add(ReplicatedStorage:GetAttributeChangedSignal(phaseKey):Connect(function()
		local phase = ReplicatedStorage:GetAttribute(phaseKey)
		if livePhases[lastPhase :: any] and not livePhases[phase :: any] then
			current:ClearPending(nil)
		end
		lastPhase = phase
	end))

	-- Legacy one-weapon loadout (old menus) and the wave H requests (Chat 35: handled here).
	Net.Server.SetValidator("RequestSetLoadout", Inventory.validateRequest)
	maid:Add(Net.Server.On("RequestSetLoadout", function(player: Player, payload: any)
		current:HandleSetLoadoutRequest(player, payload)
	end))
	local validators = RequestSchemas.Validators
	Net.Server.SetValidator("RequestSaveLoadout", validators.RequestSaveLoadout)
	maid:Add(Net.Server.On("RequestSaveLoadout", function(player: Player, payload: any)
		current:HandleSaveLoadoutRequest(player, payload)
	end))
	-- (2026-10-14, Equip frame v2) the Equip frame's slots for the next spawn (not saved)
	Net.Server.SetValidator("RequestEquipLoadout", validators.RequestEquipLoadout)
	maid:Add(Net.Server.On("RequestEquipLoadout", function(player: Player, payload: any)
		current:HandleEquipLoadoutRequest(player, payload)
	end))
	Net.Server.SetValidator("RequestSelectLoadout", validators.RequestSelectLoadout)
	maid:Add(Net.Server.On("RequestSelectLoadout", function(player: Player, payload: any)
		current:HandleSelectLoadoutRequest(player, payload)
	end))
	Net.Server.SetValidator("RequestPurchaseItem", validators.RequestPurchaseItem)
	maid:Add(Net.Server.On("RequestPurchaseItem", function(player: Player, payload: any)
		-- Purchases yield (serial reservation): never inside Net's dispatch.
		task.spawn(function()
			current:HandlePurchaseRequest(player, payload)
		end)
	end))
	-- (2026-10-13, weapons screen build, helper S) the passives per weapon and the NEW-badge Seen list (never yield)
	Net.Server.SetValidator("RequestSetPassives", validators.RequestSetPassives)
	maid:Add(Net.Server.On("RequestSetPassives", function(player: Player, payload: any)
		current:HandleSetPassivesRequest(player, payload)
	end))
	Net.Server.SetValidator("RequestMarkSeen", validators.RequestMarkSeen)
	maid:Add(Net.Server.On("RequestMarkSeen", function(player: Player, payload: any)
		current:HandleMarkSeenRequest(player, payload)
	end))
	-- (2026-10-30, minimal Weapons screen W3, lm-weapons) the skin worn per gun (never yields)
	Net.Server.SetValidator("RequestWearSkin", validators.RequestWearSkin)
	maid:Add(Net.Server.On("RequestWearSkin", function(player: Player, payload: any)
		current:HandleWearSkinRequest(player, payload)
	end))
	-- (2026-11-08, FinalWeapons FAVORITE) a gun's favourite star (never yields)
	Net.Server.SetValidator("RequestSetFavorite", validators.RequestSetFavorite)
	maid:Add(Net.Server.On("RequestSetFavorite", function(player: Player, payload: any)
		current:HandleSetFavoriteRequest(player, payload)
	end))
end

function InventoryService:Start()
	running = true
	local current = inventory :: Inventory.Inventory
	-- Copies left unnumbered (the global key did not answer) are retried at the flush cadence.
	maid:Add(task.spawn(function()
		while running do
			task.wait(DataConfig.Exists.FlushInterval)
			if running then
				for _, player in Players:GetPlayers() do
					if DataService:IsLoaded(player) then
						current:ScheduleNumbering(player)
					end
				end
			end
		end
	end))
end

function InventoryService:Stop()
	running = false
	maid:Cleanup()
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

-- Loadout `index` (1-4; default the selected one), or the starter loadout while not loaded.
function InventoryService:GetLoadout(player: Player, index: number?): LoadoutInfo
	local current = inventory
	if current == nil then
		return Arsenal.starterInfo()
	end
	return current:GetLoadout(player, index)
end

-- (2026-10-14, Equip frame v2) What the player's next spawn equips: the Equip frame's unsaved slots for this match
-- (RequestEquipLoadout) or the selected loadout, Random slots rolled (WeaponService at CharacterSpawned).
function InventoryService:GetSpawnLoadout(player: Player): LoadoutInfo
	local current = inventory
	if current == nil then
		return Arsenal.starterInfo()
	end
	return current:GetSpawnLoadout(player)
end

function InventoryService:GetSelectedLoadoutIndex(player: Player): number
	local current = inventory
	return if current ~= nil then current:GetSelectedIndex(player) else 1
end

--[[
	Validates and saves loadout `index` from { Primary, Secondary, Utility, Special, Skins? }.
	Reasons: NotLoaded | BadIndex | Malformed | UnknownItem | WrongSlot | Hidden | NotOwned | UnknownSkin |
	WrongSkin | SkinNotOwned | UpdateFailed.
]]
function InventoryService:SaveLoadout(player: Player, index: number, slots: any): (boolean, string?)
	local current = inventory
	if current == nil then
		return false, "NotLoaded"
	end
	local ok, reason = current:SaveLoadout(player, index, slots)
	return ok, reason
end

function InventoryService:SelectLoadout(player: Player, index: number): (boolean, string?)
	local current = inventory
	if current == nil then
		return false, "NotLoaded"
	end
	return current:SelectLoadout(player, index)
end

--[[
	Slot shape (written to its Index or the selected loadout) or the legacy one-weapon shape (applied
	onto the selected loadout). Reasons as SaveLoadout.
]]
function InventoryService:SetLoadout(player: Player, loadout: any): (boolean, string?)
	local current = inventory
	if current == nil then
		return false, "NotLoaded"
	end
	local ok, reason = current:SetLoadout(player, loadout)
	return ok, reason
end

function InventoryService:Owns(player: Player, id: string): boolean
	local current = inventory
	return current ~= nil and current:Owns(player, id)
end

function InventoryService:GetNetWorth(player: Player): number
	local current = inventory
	return if current ~= nil then current:GetNetWorth(player) else 0
end

-- Grants missing starter items / cosmetic unlocks and repairs loadouts. Returns the granted keys.
function InventoryService:SyncUnlocks(player: Player): { string }
	local current = inventory
	if current == nil then
		return {}
	end
	return current:SyncUnlocks(player)
end

-- Grants a copy (rewards, events, admin tools). Returns (true) or (false, reason).
function InventoryService:GrantItem(player: Player, itemId: string, source: string, skinId: string?): (boolean, string?)
	local current = inventory
	if current == nil then
		return false, "NotLoaded"
	end
	return current:GrantItem(player, itemId, source, skinId)
end

--[[
	(weapon showroom, 2026-10-08) StoreService's grant path: a copy of every grant the profile lacks plus the
	caller's `apply(profile)` (runs first inside the update, must not yield; false = change nothing) in ONE
	profile update, numbered from reserved serials. Yields. Returns (true, nil, CopyGrant) or (false, reason).
]]
function InventoryService:GrantCopiesAsync(
	player: Player,
	grants: { Arsenal.Grant },
	apply: ((profile: any) -> boolean)?
): (boolean, string?, CopyGrant?)
	local current = inventory
	if current == nil then
		return false, "NotLoaded", nil
	end
	return current:GrantCopiesAsync(player, grants, apply)
end

--[[
	(2026-10-13, weapons screen build, helper S) Equips `list` (0..PassiveConfig.Slots passive ids of that weapon, each
	unlocked by the profile's WeaponKills) on the owned weapon `itemId`; an empty list takes them all off. Server API;
	clients use RequestSetPassives. Reasons: NotLoaded | Malformed | UnknownItem | NotOwned | UnknownPassive | Duplicate |
	TooMany | Locked | UpdateFailed.
]]
function InventoryService:SetPassives(player: Player, itemId: string, list: { string }): (boolean, string?)
	local current = inventory
	if current == nil then
		return false, "NotLoaded"
	end
	local ok, reason = current:SetPassives(player, itemId, list)
	return ok, reason
end

-- (weapons screen) Marks NEW-badge keys as seen (unknown keys ignored). Returns how many were added.
function InventoryService:MarkSeen(player: Player, keys: { string }): number
	local current = inventory
	return if current ~= nil then current:MarkSeen(player, keys) else 0
end

--[[
	(2026-10-30, minimal Weapons screen W3, lm-weapons) Wears `skinId` on the owned gun `itemId` ("Default" takes the worn
	skin off): the profile's SkinByGun and every saved loadout slot holding the gun. Server API; clients use
	RequestWearSkin. Reasons: NotLoaded | Malformed | UnknownItem | NotOwned | UnknownSkin | WrongSkin | SkinNotOwned |
	UpdateFailed.
]]
function InventoryService:WearSkin(player: Player, itemId: string, skinId: string): (boolean, string?)
	local current = inventory
	if current == nil then
		return false, "NotLoaded"
	end
	local ok, reason = current:WearSkin(player, itemId, skinId)
	return ok, reason
end

--[[
	Buys an arsenal item or one of its skins with coins (server API; clients use RequestPurchaseItem).
	Yields. Reasons: NotLoaded | Busy | UnknownItem | UnknownSkin | NotForSale | AlreadyOwned |
	ItemNotOwned | InsufficientFunds | PriceChanged | UpdateFailed.
]]
function InventoryService:Purchase(player: Player, itemId: string, skinId: string?): (boolean, string?, PurchaseResult?)
	local current = inventory
	if current == nil then
		return false, "NotLoaded", nil
	end
	return current:Purchase(player, itemId, skinId)
end

return InventoryService
