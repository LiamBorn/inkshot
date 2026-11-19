"""Equip frame v2 server changes (PLAN.md §10.2, D2 A + D7 A): exact-string edits on the pulled live sources
(build/pull) written to build/code/server. Every edit asserts it matched once."""
import os, shutil
P, O = "pull", "code/server"
os.makedirs(O, exist_ok=True)
def edit(name, pairs):
    src = open(os.path.join(P, name), encoding="utf-8").read()
    for old, new in pairs:
        n = src.count(old)
        assert n == 1, (name, n, old[:80])
        src = src.replace(old, new)
    open(os.path.join(O, name), "w", encoding="utf-8").write(src)
    print("edited", name)

# ------------------------------------------------------------------ Remotes
edit("Remotes.lua", [(
'''	RequestSelectLoadout   = c2s("SelectLoadoutRequest", "InventoryService", 5, 2, "Equip loadout 1-4 (applies on the next spawn)."),''',
'''	RequestSelectLoadout   = c2s("SelectLoadoutRequest", "InventoryService", 5, 2, "Equip loadout 1-4 (applies on the next spawn)."),
	-- (2026-10-14, Equip frame v2; reference/equip_frame_v2/PLAN.md §10.2) the Equip frame's 4 slots for the next spawn of this
	-- match, not saved (Random slots roll at the spawn); InventoryService validates them like a save.
	RequestEquipLoadout    = c2s("EquipLoadoutRequest", "InventoryService", 4, 1, "The Equip frame's slots for the next spawn in this match (not saved); validated like a save, Random slots roll at the spawn."),''')])

# ------------------------------------------------------------------ RequestSchemas
edit("RequestSchemas.lua", [(
'''local RequestSchemas = {}
''',
'''-- (2026-10-14, Equip frame v2) slot names -> true: the slots that roll one owned item at every spawn (PLAN D7 A)
local function randomSlots(): Validator
	return Schema.optional(Schema.table({
		Primary = Schema.optional(Schema.boolean()),
		Secondary = Schema.optional(Schema.boolean()),
		Utility = Schema.optional(Schema.boolean()),
		Special = Schema.optional(Schema.boolean()),
	}))
end

local function slotSkins(): Validator
	return Schema.optional(Schema.table({
		Primary = Schema.optional(id()),
		Secondary = Schema.optional(id()),
		Utility = Schema.optional(id()),
	}))
end

local RequestSchemas = {}
'''), (
'''		Skins = Schema.optional(Schema.table({
			Primary = Schema.optional(id()),
			Secondary = Schema.optional(id()),
			Utility = Schema.optional(id()),
		})),
	}),
	RequestSelectLoadout = Schema.table({ Index = loadoutIndex }),''',
'''		Skins = slotSkins(),
		Random = randomSlots(), -- (2026-10-14, Equip frame v2)
	}),
	RequestSelectLoadout = Schema.table({ Index = loadoutIndex }),
	-- (2026-10-14, Equip frame v2) the Equip frame's slots for the next spawn (InventoryService checks ownership)
	RequestEquipLoadout = Schema.table({
		Primary = id(),
		Secondary = id(),
		Utility = id(),
		Special = id(),
		Skins = slotSkins(),
		Random = randomSlots(),
	}),''')])

# ------------------------------------------------------------------ Types/Net
edit("Net.lua", [(
'''export type SaveLoadoutRequest = {
	Index: number,
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string }?,
}
''',
'''export type SaveLoadoutRequest = {
	Index: number,
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string }?,
	Random: { [string]: boolean }?, -- (2026-10-14, Equip frame v2) slots that roll an owned item at every spawn
}

-- (2026-10-14, Equip frame v2) InventoryService: the Equip frame's slots for the next spawn of this match (not saved).
-- The slots hold real items (a Random slot holds its fallback); Random lists the slots that roll at the spawn.
export type EquipLoadoutRequest = {
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string }?,
	Random: { [string]: boolean }?,
}
''')])

# ------------------------------------------------------------------ Arsenal
edit("Arsenal.lua", [(
'''export type LoadoutData = {
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string },
}''',
'''export type LoadoutData = {
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string },
	Random: { [string]: boolean }?, -- (2026-10-14, Equip frame v2, profile v11) slots that roll an owned item per spawn
}'''), (
'''	Skins: { [string]: string },
	WeaponId: string,
	SubWeaponId: string,
	SpecialId: string,
}''',
'''	Skins: { [string]: string },
	Random: { [string]: boolean }?, -- (2026-10-14, Equip frame v2) the stored Random slots (GetLoadout: not rolled)
	WeaponId: string,
	SubWeaponId: string,
	SpecialId: string,
}'''), (
'''	for _, slot in SLOTS do
		if chosenSkins[slot] == nil then
			chosenSkins[slot] = DEFAULT_SKIN
		end
	end
	return {
		Primary = chosen.Primary,
		Secondary = chosen.Secondary,
		Utility = chosen.Utility,
		Special = special,
		Skins = chosenSkins,
	},
		nil,
		nil
end''',
'''	for _, slot in SLOTS do
		if chosenSkins[slot] == nil then
			chosenSkins[slot] = DEFAULT_SKIN
		end
	end
	-- (2026-10-14, Equip frame v2) Random slots: slot names (and "Special") -> true; the slot keeps its item as the
	-- fallback (validated above), and rolls among the owned items of that slot at every spawn (Arsenal.rolled)
	local random: { [string]: boolean }? = nil
	if payload.Random ~= nil then
		if type(payload.Random) ~= "table" then
			return nil, "Malformed", "Random must be a table"
		end
		for key, on in payload.Random do
			if not (isSlot(key) or key == "Special") or type(on) ~= "boolean" then
				return nil, "Malformed", "Random must map slot names to true"
			end
			if on then
				random = random or {}
				(random :: { [string]: boolean })[key] = true
			end
		end
	end
	return {
		Primary = chosen.Primary,
		Secondary = chosen.Secondary,
		Utility = chosen.Utility,
		Special = special,
		Skins = chosenSkins,
		Random = random,
	},
		nil,
		nil
end'''), (
'''	for key in skinsB do
		if not isSlot(key) then
			return false
		end
	end
	return true
end
Arsenal.sameLoadout = sameLoadout''',
'''	for key in skinsB do
		if not isSlot(key) then
			return false
		end
	end
	-- (2026-10-14, Equip frame v2) the same Random slots too
	local randomA = if type(a.Random) == "table" then a.Random else {}
	local randomB = if type(b.Random) == "table" then b.Random else {}
	for key, on in randomA do
		if (on == true) ~= (randomB[key] == true) then
			return false
		end
	end
	for key, on in randomB do
		if (on == true) ~= (randomA[key] == true) then
			return false
		end
	end
	return true
end
Arsenal.sameLoadout = sameLoadout'''), (
'''	local legacy = ItemCatalog.LegacyLoadout(loadout)
	return {
		Index = index,
		Primary = loadout.Primary,
		Secondary = loadout.Secondary,
		Utility = loadout.Utility,
		Special = loadout.Special,
		Skins = filled,
		WeaponId = legacy.WeaponId,
		SubWeaponId = legacy.SubWeaponId,
		SpecialId = legacy.SpecialId,
	}
end''',
'''	local legacy = ItemCatalog.LegacyLoadout(loadout)
	local random: { [string]: boolean }? = nil
	if type(loadout.Random) == "table" then
		for key, on in loadout.Random :: { [string]: boolean } do
			if on == true then
				random = random or {}
				(random :: { [string]: boolean })[key] = true
			end
		end
	end
	return {
		Index = index,
		Primary = loadout.Primary,
		Secondary = loadout.Secondary,
		Utility = loadout.Utility,
		Special = loadout.Special,
		Skins = filled,
		Random = random,
		WeaponId = legacy.WeaponId,
		SubWeaponId = legacy.SubWeaponId,
		SpecialId = legacy.SpecialId,
	}
end

--[[
	(2026-10-14, Equip frame v2; reference/equip_frame_v2/PLAN.md D7 A) `loadout` with every Random slot rolled: one of
	the profile's owned items of that slot (arsenal items in shop order, owned specials in SortOrder), picked by
	`roll(list)` (default: uniform). A rolled slot keeps its skin only when the roll kept the same item. The result has
	no Random field (what a spawn equips). A slot with nothing owned keeps its item.
]]
function Arsenal.rolled(profile: any, loadout: LoadoutData, roll: ((list: { string }) -> string)?): LoadoutData
	local result: LoadoutData = {
		Primary = loadout.Primary,
		Secondary = loadout.Secondary,
		Utility = loadout.Utility,
		Special = loadout.Special,
		Skins = table.clone(loadout.Skins),
	}
	local random = loadout.Random
	if type(random) ~= "table" then
		return result
	end
	local pick = roll or function(list: { string }): string
		return list[math.random(1, #list)]
	end
	for key, on in random :: { [string]: boolean } do
		if on ~= true then
			continue
		end
		local candidates: { string } = {}
		if key == "Special" then
			for id, item in ItemCatalog.Items do
				if item.Kind == "Special" and not item.Hidden and Arsenal.ownsSpecial(profile, id) then
					table.insert(candidates, id)
				end
			end
			table.sort(candidates, function(x: string, y: string): boolean
				local ix, iy = ItemCatalog.Items[x], ItemCatalog.Items[y]
				return (ix.SortOrder or 0) < (iy.SortOrder or 0)
			end)
		elseif isSlot(key) then
			for _, id in ItemCatalog.Arsenal do
				if ItemCatalog.SlotOf(id) == key and Arsenal.ownsItem(profile, id) then
					table.insert(candidates, id)
				end
			end
		end
		if #candidates > 0 then
			local choice = pick(candidates)
			if table.find(candidates, choice) == nil then
				choice = candidates[1]
			end
			if (result :: any)[key] ~= choice then
				(result :: any)[key] = choice
				if key ~= "Special" then
					result.Skins[key] = DEFAULT_SKIN
				end
			end
		end
	end
	return result
end''')])

# ------------------------------------------------------------------ Inventory
edit("Inventory.lua", [(
'''	_buying: { [Player]: boolean },
	_numbering: { [Player]: boolean },
}''',
'''	_buying: { [Player]: boolean },
	_numbering: { [Player]: boolean },
	_pending: { [Player]: LoadoutData }, -- (2026-10-14, Equip frame v2) the Equip frame's slots for the next spawn
	_rolls: { [Player]: { At: number, Loadout: LoadoutInfo } }, -- (Equip frame v2) one Random roll per spawn
}'''), (
'''		_buying = {},
		_numbering = {},
	}
	return setmetatable(fields, Inventory)''',
'''		_buying = {},
		_numbering = {},
		_pending = {},
		_rolls = {},
	}
	return setmetatable(fields, Inventory)'''), (
'''	local before = self:_info(player, data)
	local ok, why = self._data.Update(player, function(profile)
		profile.Loadouts[index] = table.clone(chosen)
		profile.Loadouts[index].Skins = table.clone(chosen.Skins)
	end)''',
'''	local before = self:_info(player, data)
	local ok, why = self._data.Update(player, function(profile)
		profile.Loadouts[index] = table.clone(chosen)
		profile.Loadouts[index].Skins = table.clone(chosen.Skins)
		-- (2026-10-14, Equip frame v2, profile v11) a saved loadout may hold Random slots; none = no field
		profile.Loadouts[index].Random = if chosen.Random ~= nil then table.clone(chosen.Random :: { [string]: boolean }) else nil
	end)'''), (
'''	if data.SelectedLoadout ~= index then
		local before = self:_info(player, data)''',
'''	-- (2026-10-14, Equip frame v2) choosing a saved loadout drops the Equip frame's unsaved slots
	self._pending[player] = nil
	self._rolls[player] = nil
	if data.SelectedLoadout ~= index then
		local before = self:_info(player, data)'''), (
'''function Inventory.Forget(self: Inventory, player: Player)
	self._buying[player] = nil
	self._numbering[player] = nil
end''',
'''function Inventory.Forget(self: Inventory, player: Player)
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
	rolled (Arsenal.rolled; one roll per RollWindow, so the two equips of a first spawn agree). The starter loadout
	while the profile is not loaded. `roll(list)` picks (specs); default uniform.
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
	local info = Arsenal.info(Arsenal.rolled(data, base, roll), index)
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
end''')])

# ------------------------------------------------------------------ InventoryService
edit("InventoryService.lua", [(
'''	maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
		current:Forget(player)
	end))''',
'''	maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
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
	end))'''), (
'''	Net.Server.SetValidator("RequestSelectLoadout", validators.RequestSelectLoadout)
	maid:Add(Net.Server.On("RequestSelectLoadout", function(player: Player, payload: any)
		current:HandleSelectLoadoutRequest(player, payload)''',
'''	-- (2026-10-14, Equip frame v2) the Equip frame's slots for the next spawn (not saved)
	Net.Server.SetValidator("RequestEquipLoadout", validators.RequestEquipLoadout)
	maid:Add(Net.Server.On("RequestEquipLoadout", function(player: Player, payload: any)
		current:HandleEquipLoadoutRequest(player, payload)
	end))
	Net.Server.SetValidator("RequestSelectLoadout", validators.RequestSelectLoadout)
	maid:Add(Net.Server.On("RequestSelectLoadout", function(player: Player, payload: any)
		current:HandleSelectLoadoutRequest(player, payload)'''), (
'''function InventoryService:GetSelectedLoadoutIndex(player: Player): number''',
'''-- (2026-10-14, Equip frame v2) What the player's next spawn equips: the Equip frame's unsaved slots for this match
-- (RequestEquipLoadout) or the selected loadout, Random slots rolled (WeaponService at CharacterSpawned).
function InventoryService:GetSpawnLoadout(player: Player): LoadoutInfo
	if current == nil then
		return Arsenal.starterInfo()
	end
	return current:GetSpawnLoadout(player)
end

function InventoryService:GetSelectedLoadoutIndex(player: Player): number''')])

# ------------------------------------------------------------------ WeaponService
edit("WeaponService.lua", [(
'''local function equipInitial(combatant: Combatant)
	local player = combatant.Player
	if player ~= nil then
		if not equipSlots(combatant.Id, savedSlots(player, nil)) then''',
'''-- (2026-10-14, Equip frame v2; reference/equip_frame_v2/PLAN.md §10.2) what a spawn equips: the Equip frame's unsaved
-- slots for this match or the selected loadout, Random slots rolled (InventoryService:GetSpawnLoadout); the selected
-- loadout when that is missing. Outside a spawn (reequipOutsideMatch) the saved preference stays savedSlots.
local function spawnSlots(player: Player, current: SlotLoadout?): SlotLoadout
	local getter = (InventoryService :: any).GetSpawnLoadout
	if type(getter) ~= "function" then
		return savedSlots(player, current)
	end
	local ok, loadout = pcall(getter, InventoryService, player)
	return if ok then slotsOf(loadout, current) else savedSlots(player, current)
end

local function equipInitial(combatant: Combatant)
	local player = combatant.Player
	if player ~= nil then
		if not equipSlots(combatant.Id, spawnSlots(player, nil)) then'''), (
'''	if player ~= nil and player.Parent ~= nil and ownLoadoutsAllowed() then
		local wanted = savedSlots(player, record.Slots)''',
'''	if player ~= nil and player.Parent ~= nil and ownLoadoutsAllowed() then
		local wanted = spawnSlots(player, record.Slots) -- (2026-10-14, Equip frame v2)''')])
print("done")
