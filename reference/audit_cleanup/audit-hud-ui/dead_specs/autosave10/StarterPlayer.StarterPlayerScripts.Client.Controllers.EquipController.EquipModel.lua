--!strict
--[[
	EquipModel — the Equip frame's picking rules (reference/equip_frame/PLAN.md §5), pure: no instances, no time.

	A state holds the 4 slots (Primary, Secondary, Utility, Special = the ABILITY), the active step, the owned choices per
	category and a working copy of the 4 saved loadouts. It opens pre-filled with the selected loadout; a pick goes into
	its slot AND into the selected loadout (that is the save, PLAN D3), then the step moves to the next category that
	offers a choice (a category with one owned item is passed). After the last one the state is Ready. Random (PLAN D5)
	is a flag per category, rolled at the lock among the owned items.

	  EquipModel.new(input) -> State                    input = { Loadouts, Selected, Choices = { [key] = { ids } }, Random? }
	  EquipModel.choices(state, step) -> { string }     what the step's tiles show ("Random" first when 2+ are owned)
	  EquipModel.current(state, step) -> string         the slot's pick ("Random" while its flag is on)
	  EquipModel.next(state, from, direction) -> number?   the next step with a choice (nil = none)
	  EquipModel.go(state, step)                        open a category (from Ready too)
	  EquipModel.pick(state, step, itemId) -> PickResult
	  EquipModel.quick(state, index)                    a saved loadout into the slots; Ready
	  EquipModel.lock(state, roll) -> { [key]: string } the rolled Random picks; Locked
	  EquipModel.reset(state, loadouts, selected)       the server's loadouts again (a refused save)
	  EquipModel.loadout(state) -> Loadout              the selected loadout as it will be saved
]]

local EquipModel = {}

EquipModel.Keys = table.freeze({ "Primary", "Secondary", "Utility", "Special" })
EquipModel.Labels = table.freeze({ "PRIMARY", "SECONDARY", "UTILITY", "ABILITY" })
EquipModel.Random = "Random"
EquipModel.LoadoutCount = 4

export type Loadout = {
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string },
}

export type Phase = "Pick" | "Ready" | "Locked"

export type State = {
	Loadouts: { Loadout },
	Selected: number,
	Choices: { [string]: { string } },
	Random: { [string]: boolean },
	Step: number, -- 1..4 while picking, 0 when Ready / Locked
	Phase: Phase,
	Changed: boolean, -- the selected loadout differs from what was last sent
	Revision: number, -- bumps on every visible change (views redraw)
}

export type PickResult = {
	Ok: boolean,
	Item: string?,
	Skipped: { number }, -- single-choice steps passed on the way
	Next: number?, -- the step it moved to (nil = Ready)
	Saved: boolean, -- the selected loadout changed (a save is due)
}

local function copyLoadout(loadout: any): Loadout
	local skins: { [string]: string } = {}
	if type(loadout) == "table" and type(loadout.Skins) == "table" then
		for slot, skin in loadout.Skins do
			if type(slot) == "string" and type(skin) == "string" then
				skins[slot] = skin
			end
		end
	end
	local source = if type(loadout) == "table" then loadout else {}
	return {
		Primary = if type(source.Primary) == "string" then source.Primary else "",
		Secondary = if type(source.Secondary) == "string" then source.Secondary else "",
		Utility = if type(source.Utility) == "string" then source.Utility else "",
		Special = if type(source.Special) == "string" then source.Special else "",
		Skins = skins,
	}
end
EquipModel.copyLoadout = copyLoadout

local function key(step: number): string
	return EquipModel.Keys[step]
end

function EquipModel.new(input: { Loadouts: { any }?, Selected: number?, Choices: { [string]: { string } }?, Random: { [string]: boolean }? }): State
	local loadouts: { Loadout } = {}
	for index = 1, EquipModel.LoadoutCount do
		local raw = if input.Loadouts ~= nil then input.Loadouts[index] else nil
		loadouts[index] = copyLoadout(raw)
	end
	local selected = if type(input.Selected) == "number" then math.clamp(math.floor(input.Selected), 1, EquipModel.LoadoutCount) else 1
	local choices: { [string]: { string } } = {}
	for _, k in EquipModel.Keys do
		local list = if input.Choices ~= nil then input.Choices[k] else nil
		choices[k] = if type(list) == "table" then table.clone(list) else {}
	end
	local random: { [string]: boolean } = {}
	if input.Random ~= nil then
		for _, k in EquipModel.Keys do
			-- a sticky Random only where there still is a choice
			if input.Random[k] == true and #choices[k] >= 2 then
				random[k] = true
			end
		end
	end
	local state: State = {
		Loadouts = loadouts,
		Selected = selected,
		Choices = choices,
		Random = random,
		Step = 1,
		Phase = "Pick",
		Changed = false,
		Revision = 1,
	}
	state.Step = EquipModel.next(state, 0, 1) or 1
	return state
end

function EquipModel.loadout(state: State): Loadout
	return state.Loadouts[state.Selected]
end

-- The tiles of a step: the owned items, with Random first when there are two or more.
function EquipModel.choices(state: State, step: number): { string }
	local owned = state.Choices[key(step)] or {}
	if #owned >= 2 then
		local list = { EquipModel.Random }
		for _, id in owned do
			table.insert(list, id)
		end
		return list
	end
	return table.clone(owned)
end

function EquipModel.current(state: State, step: number): string
	local k = key(step)
	if state.Random[k] then
		return EquipModel.Random
	end
	return (EquipModel.loadout(state) :: any)[k]
end

-- The next step after `from` (0 = before the first) with a real choice, going `direction` (1 / -1).
function EquipModel.next(state: State, from: number, direction: number): number?
	local step = from + (if direction < 0 then -1 else 1)
	while step >= 1 and step <= #EquipModel.Keys do
		if #(state.Choices[key(step)] or {}) >= 2 then
			return step
		end
		step += if direction < 0 then -1 else 1
	end
	return nil
end

function EquipModel.go(state: State, step: number)
	if state.Phase == "Locked" or step < 1 or step > #EquipModel.Keys then
		return
	end
	state.Step = step
	state.Phase = "Pick"
	state.Revision += 1
end

local function setItem(state: State, k: string, itemId: string): boolean
	local loadout = EquipModel.loadout(state)
	if (loadout :: any)[k] == itemId then
		return false
	end
	(loadout :: any)[k] = itemId
	if k ~= "Special" then
		loadout.Skins[k] = nil -- a new gun starts on its default skin (LoadoutRules.withItem)
	end
	return true
end

function EquipModel.pick(state: State, step: number, itemId: string): PickResult
	local result: PickResult = { Ok = false, Item = nil, Skipped = {}, Next = nil, Saved = false }
	if state.Phase == "Locked" or step < 1 or step > #EquipModel.Keys then
		return result
	end
	local k = key(step)
	local owned = state.Choices[k] or {}
	if itemId == EquipModel.Random then
		if #owned < 2 then
			return result
		end
		state.Random[k] = true
	else
		if table.find(owned, itemId) == nil then
			return result
		end
		state.Random[k] = nil
		if setItem(state, k, itemId) then
			state.Changed = true
			result.Saved = true
		end
	end
	result.Ok = true
	result.Item = itemId
	-- on to the next category that offers a choice; single-choice ones are passed on the way
	local nextStep: number? = nil
	local probe = step + 1
	while probe <= #EquipModel.Keys do
		if #(state.Choices[key(probe)] or {}) >= 2 then
			nextStep = probe
			break
		end
		table.insert(result.Skipped, probe)
		probe += 1
	end
	if nextStep ~= nil then
		state.Step = nextStep
		state.Phase = "Pick"
	else
		state.Step = 0
		state.Phase = "Ready"
	end
	result.Next = nextStep
	state.Revision += 1
	return result
end

-- A saved loadout into the slots (a QUICK LOADOUT): its picks, no Random; Ready.
function EquipModel.quick(state: State, index: number): boolean
	if state.Phase == "Locked" or index < 1 or index > EquipModel.LoadoutCount then
		return false
	end
	state.Selected = index
	table.clear(state.Random)
	state.Step = 0
	state.Phase = "Ready"
	state.Revision += 1
	return true
end

-- The lock (the respawn cover / SPAWN): every Random category rolls one owned item; `roll(list)` picks.
function EquipModel.lock(state: State, roll: (list: { string }) -> string): { [string]: string }
	local rolled: { [string]: string } = {}
	if state.Phase == "Locked" then
		return rolled
	end
	for _, k in EquipModel.Keys do
		if state.Random[k] then
			local owned = state.Choices[k] or {}
			if #owned > 0 then
				local choice = roll(owned)
				if table.find(owned, choice) == nil then
					choice = owned[1]
				end
				rolled[k] = choice
				if setItem(state, k, choice) then
					state.Changed = true
				end
			end
		end
	end
	state.Phase = "Locked"
	state.Step = 0
	state.Revision += 1
	return rolled
end

-- The server's loadouts back (a refused save, or a newer profile view while nothing is pending).
function EquipModel.reset(state: State, loadouts: { any }, selected: number?)
	for index = 1, EquipModel.LoadoutCount do
		state.Loadouts[index] = copyLoadout(loadouts[index])
	end
	if type(selected) == "number" then
		state.Selected = math.clamp(math.floor(selected), 1, EquipModel.LoadoutCount)
	end
	state.Changed = false
	state.Revision += 1
end

-- (2026-10-14, Equip frame v2; reference/equip_frame_v2/PLAN.md §5-§7) draft rules
--[[
	D2 A: a pick changes only the SLOTS (this life's loadout, a draft), never a saved card. The highlighted card
	(Selected) shows EDITED while the slots differ from it; Save Loadout writes the slots into it; loading a card drops
	the draft. D7 A: Random is a per-slot flag a card can save too (the server rolls it at the spawn, never the client).
	D6 A: items not owned are LOCKED tiles with their price. D3 A: dSession hands the draft to the next life. The v1
	functions above are unchanged (EquipView V1 and the rollback use them); v1's next / go work on a draft state too.

	  EquipModel.draft(input) -> DraftState          input = { Loadouts, Selected, Choices, All?, Prices?, Slots?, SlotsRandom? }
	  EquipModel.dChoices(state, step) -> { DraftTile }   Random first (2+ owned), then every item of All, locked or not
	  EquipModel.dCurrent(state, step) -> string     the slot's item ("Random" while its flag is on)
	  EquipModel.dPick(state, step, itemId) -> PickResult   into the slots only; Saved = EDITED changed
	  EquipModel.dEdited(state) -> boolean           the slots differ from the highlighted card
	  EquipModel.dQuick(state, index) -> boolean     a card into the slots (the draft is dropped); Ready
	  EquipModel.dSave(state) -> DraftLoadout        the slots into the highlighted card (Save Loadout)
	  EquipModel.dSavePayload(state) / dEquipPayload(state)   RequestSaveLoadout / RequestEquipLoadout payloads
	  EquipModel.dLock(state)                        Locked (the server rolls Random)
	  EquipModel.dReset(state, loadouts, selected?)  the server's cards again; an edit survives it
	  EquipModel.dSession(state) -> DraftSession     the draft for the next life
	  EquipModel.dSavedSkin(state, itemId) -> string?   (2026-10-30, Lobby Minimal W3) the gun's saved skin (input
	                                                 SkinByGun; nil = its default). A gun picked where the card doesn't
	                                                 hold it wears it, as the server's GetSpawnLoadout does

	(2026-10-17, LoadoutSelect; reference/loadout_select/PLAN.md D11 / D13 / D14, build/CONTRACT.md) for the V3 screen,
	additive: with NoRandom off and keepSlots unset every function above behaves as before.
	  state.NoRandom (draft input NoRandom = true)   no Random at all (D13): dChoices never lists it, dPick refuses it, the
	                                                 slots' flags stay empty; dSave, the payloads and dSession carry none
	  EquipModel.Categories = { { 1, 2, 3 }, { 4 } } Weapons (Primary, Secondary, Utility), Abilities (the Special)
	  EquipModel.categoryOf(step) -> number?         1 | 2 (nil for a step outside them, e.g. 0 while Ready)
	  EquipModel.firstChoiceIn(state, category) -> number?   the category's first step with 2+ owned items
	  EquipModel.idle(state)                         no slot open (a category without a choice is on show): Ready, Step 0
	  EquipModel.dReset(state, loadouts, selected?, keepSlots?)   keepSlots = true: the slots stay as they are (V3 saves
	                                                 every pick, so a server view that lags behind a save in flight never
	                                                 moves them)
]]

export type DraftLoadout = {
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string },
	Random: { [string]: boolean }?, -- the slots that roll at the spawn (only true entries; nil = none)
}

export type DraftState = {
	Loadouts: { Loadout }, -- copies of the cards, each may carry Random (DraftLoadout)
	Selected: number,
	Choices: { [string]: { string } }, -- owned ids per category
	Random: { [string]: boolean }, -- the SLOTS' Random flags (only where 2+ are owned)
	Step: number,
	Phase: Phase,
	Changed: boolean,
	Revision: number,
	Draft: boolean,
	Slots: Loadout, -- this life's 4 picks (no Random field: the flags are in Random)
	All: { [string]: { string } }, -- every id per category in shop order (owned ones always included)
	Prices: { [string]: number },
	Edited: boolean, -- the slots differ from Loadouts[Selected]
	NoRandom: boolean, -- (2026-10-17, LoadoutSelect D13) no Random tile, flag or payload
	Blank: { [string]: boolean }?, -- (2026-10-23, blank join) the slots not picked yet (nil = not a blank-start frame)
	SkinByGun: { [string]: string }, -- (2026-10-30, Lobby Minimal W3) the skin saved per gun (no "Default" entries)
}

export type DraftInput = {
	Loadouts: { any }?,
	Selected: number?,
	Choices: { [string]: { string } }?,
	All: { [string]: { string } }?,
	Prices: { [string]: number }?,
	Slots: any?, -- a session's slots (dSession); default: the selected card
	SlotsRandom: { [string]: boolean }?, -- their Random flags (read only when Slots is given)
	NoRandom: boolean?, -- (2026-10-17, LoadoutSelect D13) true = no Random anywhere (the cards keep theirs until saved)
	Blank: boolean?, -- (2026-10-23, blank join) true = every slot opens empty (see the BLANK section at the end)
	SkinByGun: { [string]: string }?, -- (2026-10-30, Lobby Minimal W3) the profile's skin per gun
}

export type DraftTile = { Item: string, Locked: boolean, Price: number? }

export type DraftSession = { Slots: Loadout, Random: { [string]: boolean }, Selected: number, Edited: boolean }

export type DraftPayload = {
	Index: number?, -- the save only
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string }?,
	Random: { [string]: boolean }?,
}

local function asDraft(state: State): DraftState
	return state :: any
end

-- The true flags whose key is a category (nil = none). Never the input table itself.
local function trueFlags(flags: any): { [string]: boolean }?
	if type(flags) ~= "table" then
		return nil
	end
	local result: { [string]: boolean }? = nil
	for _, k in EquipModel.Keys do
		if flags[k] == true then
			result = result or {}
			(result :: { [string]: boolean })[k] = true
		end
	end
	return result
end

-- copyLoadout plus the Random flags (only true entries of the 4 categories).
local function copyDraftLoadout(loadout: any): DraftLoadout
	local base = copyLoadout(loadout)
	return {
		Primary = base.Primary,
		Secondary = base.Secondary,
		Utility = base.Utility,
		Special = base.Special,
		Skins = base.Skins,
		Random = trueFlags(if type(loadout) == "table" then loadout.Random else nil),
	}
end
EquipModel.copyDraftLoadout = copyDraftLoadout

local function draftKey(step: number): string?
	return EquipModel.Keys[step]
end

local function cardRandom(card: Loadout): { [string]: boolean }?
	local random = (card :: any).Random
	return if type(random) == "table" then random else nil
end

-- `flags` (a card's or a session's) into the slots' Random table, kept only where there is a choice (none with NoRandom).
local function fillRandom(state: DraftState, flags: any)
	table.clear(state.Random)
	if type(flags) ~= "table" or state.NoRandom == true then
		return
	end
	for _, k in EquipModel.Keys do
		if flags[k] == true and #(state.Choices[k] or {}) >= 2 then
			state.Random[k] = true
		end
	end
end

local function skinOf(loadout: Loadout, k: string): string
	local skin = loadout.Skins[k]
	return if skin == nil or skin == "Default" then "Default" else skin
end

-- (2026-10-17, LoadoutSelect D13) the slots' Random flags as requests and saves carry them (none with NoRandom)
local function slotFlags(d: DraftState): { [string]: boolean }?
	return if d.NoRandom == true then nil else trueFlags(d.Random)
end

-- the slot's Random flag is on (never with NoRandom)
local function slotRandom(d: DraftState, k: string): boolean
	return d.NoRandom ~= true and d.Random[k] == true
end

function EquipModel.draft(input: DraftInput): DraftState
	local loadouts: { Loadout } = {}
	for index = 1, EquipModel.LoadoutCount do
		local raw = if input.Loadouts ~= nil then input.Loadouts[index] else nil
		loadouts[index] = copyDraftLoadout(raw)
	end
	local selected = if type(input.Selected) == "number" then math.clamp(math.floor(input.Selected), 1, EquipModel.LoadoutCount) else 1
	local choices: { [string]: { string } } = {}
	local all: { [string]: { string } } = {}
	for _, k in EquipModel.Keys do
		local owned = if input.Choices ~= nil then input.Choices[k] else nil
		choices[k] = if type(owned) == "table" then table.clone(owned) else {}
		local list = if input.All ~= nil then input.All[k] else nil
		local order: { string } = {}
		for _, id in (if type(list) == "table" then list else choices[k]) :: { string } do
			if type(id) == "string" and id ~= EquipModel.Random and table.find(order, id) == nil then
				table.insert(order, id)
			end
		end
		-- an owned item the shop list doesn't carry still gets its tile
		for _, id in choices[k] do
			if table.find(order, id) == nil then
				table.insert(order, id)
			end
		end
		all[k] = order
	end
	local prices: { [string]: number } = {}
	if type(input.Prices) == "table" then
		for id, price in input.Prices do
			if type(id) == "string" and type(price) == "number" then
				prices[id] = price
			end
		end
	end
	local skinByGun: { [string]: string } = {}
	if type(input.SkinByGun) == "table" then
		for id, skin in input.SkinByGun do
			if type(id) == "string" and type(skin) == "string" and skin ~= "" and skin ~= "Default" then
				skinByGun[id] = skin
			end
		end
	end
	local fromSession = type(input.Slots) == "table"
	local state: DraftState = {
		Loadouts = loadouts,
		Selected = selected,
		Choices = choices,
		Random = {},
		Step = 1,
		Phase = "Pick",
		Changed = false,
		Revision = 1,
		Draft = true,
		Slots = copyLoadout(if fromSession then input.Slots else loadouts[selected]),
		All = all,
		Prices = prices,
		Edited = false,
		NoRandom = input.NoRandom == true,
		SkinByGun = skinByGun,
	}
	fillRandom(state, if fromSession then input.SlotsRandom else cardRandom(loadouts[selected]))
	state.Step = EquipModel.next(state, 0, 1) or 1
	state.Edited = EquipModel.dEdited(state)
	if input.Blank == true then
		EquipModel.dBlankStart(state)
	end
	return state
end

-- The tiles of a step: Random first when 2+ are owned (never with NoRandom), then every item of the category in shop
-- order; the ones not owned are Locked and carry their price.
function EquipModel.dChoices(state: State, step: number): { DraftTile }
	local d = asDraft(state)
	local k = draftKey(step)
	if k == nil then
		return {}
	end
	local owned = d.Choices[k] or {}
	local tiles: { DraftTile } = {}
	if #owned >= 2 and d.NoRandom ~= true then
		table.insert(tiles, { Item = EquipModel.Random, Locked = false, Price = nil })
	end
	for _, id in d.All[k] or owned do
		local locked = table.find(owned, id) == nil
		table.insert(tiles, { Item = id, Locked = locked, Price = if locked then d.Prices[id] else nil })
	end
	return tiles
end

function EquipModel.dCurrent(state: State, step: number): string
	local d = asDraft(state)
	local k = draftKey(step)
	if k == nil then
		return ""
	end
	if slotRandom(d, k) then
		return EquipModel.Random
	end
	if d.Blank ~= nil and d.Blank[k] == true then
		return "" -- (2026-10-23, blank join) not picked yet
	end
	return (d.Slots :: any)[k]
end

-- The slots against the highlighted card: the 4 items, the Random flags (a card's flag counts only where there is
-- still a choice, as on loading it) and the gun skins (nil = "Default").
function EquipModel.dEdited(state: State): boolean
	local d = asDraft(state)
	local card = d.Loadouts[d.Selected] or copyLoadout(nil)
	local flags = cardRandom(card)
	for _, k in EquipModel.Keys do
		if (d.Slots :: any)[k] ~= (card :: any)[k] then
			return true
		end
		local saved = flags ~= nil and flags[k] == true and #(d.Choices[k] or {}) >= 2
		if slotRandom(d, k) ~= saved then
			return true
		end
		if k ~= "Special" and skinOf(d.Slots, k) ~= skinOf(card, k) then
			return true
		end
	end
	return false
end

-- (2026-10-30, Lobby Minimal W3) the gun's saved skin (the profile's SkinByGun); nil = its default skin
function EquipModel.dSavedSkin(state: State, itemId: string?): string?
	local saved = (asDraft(state) :: any).SkinByGun
	if itemId == nil or type(saved) ~= "table" then
		return nil
	end
	return saved[itemId]
end

function EquipModel.dPick(state: State, step: number, itemId: string): PickResult
	local d = asDraft(state)
	local result: PickResult = { Ok = false, Item = nil, Skipped = {}, Next = nil, Saved = false }
	if d.Phase == "Locked" or step < 1 or step > #EquipModel.Keys then
		return result
	end
	local k = key(step)
	local owned = d.Choices[k] or {}
	if itemId == EquipModel.Random then
		if #owned < 2 or d.NoRandom == true then
			return result
		end
		d.Random[k] = true -- the slot keeps its last real item as the fallback
	else
		if table.find(owned, itemId) == nil then
			return result -- locked, not owned or not of this category
		end
		d.Random[k] = nil
		(d.Slots :: any)[k] = itemId
		if k ~= "Special" then
			-- the card's skin when it holds the same item there, else the gun's saved skin (2026-10-30, W3: SkinByGun,
			-- as GetSpawnLoadout gives it), else the default (LoadoutRules.withItem)
			local card = d.Loadouts[d.Selected]
			d.Slots.Skins[k] = if card ~= nil and (card :: any)[k] == itemId then card.Skins[k] else EquipModel.dSavedSkin(d, itemId)
		end
	end
	result.Ok = true
	result.Item = itemId
	-- on to the next category that offers a choice, as v1 pick
	local nextStep: number? = nil
	local probe = step + 1
	while probe <= #EquipModel.Keys do
		if #(d.Choices[key(probe)] or {}) >= 2 then
			nextStep = probe
			break
		end
		table.insert(result.Skipped, probe)
		probe += 1
	end
	if d.Blank ~= nil then
		-- (2026-10-23, blank join) this slot and the one-item slots it passed are filled; on to the next slot still
		-- empty (wrapping round), Ready only when none is left
		local blank = d.Blank :: { [string]: boolean }
		blank[k] = nil
		for _, passed in result.Skipped do
			blank[key(passed)] = nil
		end
		EquipModel.dSettleBlank(d)
		nextStep = EquipModel.dFirstBlank(d, step)
	end
	if nextStep ~= nil then
		d.Step = nextStep
		d.Phase = "Pick"
	else
		d.Step = 0
		d.Phase = "Ready"
	end
	result.Next = nextStep
	local wasEdited = d.Edited
	d.Edited = EquipModel.dEdited(d)
	result.Saved = d.Edited ~= wasEdited
	d.Revision += 1
	return result
end

-- Load card `index` (click or key 1-4): its items, skins and Random into the slots; any edit is dropped. Ready.
function EquipModel.dQuick(state: State, index: number): boolean
	local d = asDraft(state)
	if d.Phase == "Locked" or type(index) ~= "number" or index ~= math.floor(index) or index < 1 or index > EquipModel.LoadoutCount then
		return false
	end
	d.Selected = index
	local card = d.Loadouts[index]
	d.Slots = copyLoadout(card)
	d.Blank = nil -- (2026-10-23) a whole card loaded: nothing left empty
	fillRandom(d, cardRandom(card))
	d.Step = 0
	d.Phase = "Ready"
	d.Edited = d.NoRandom == true and EquipModel.dEdited(d) -- (2026-10-17) NoRandom: the card may still hold Random
	d.Revision += 1
	return true
end

-- Save Loadout: the slots (and their Random flags) become the highlighted card. Returns a copy of it.
function EquipModel.dSave(state: State): DraftLoadout
	local d = asDraft(state)
	local saved = copyDraftLoadout(d.Slots)
	saved.Random = slotFlags(d)
	d.Loadouts[d.Selected] = saved
	d.Edited = false
	d.Revision += 1
	return copyDraftLoadout(saved)
end

-- The slots as a request: non-default gun skins only, true Random flags only (nil when none), as
-- LobbyController.LoadoutRules.payload.
local function payloadOf(d: DraftState, index: number?): DraftPayload
	local skins: { [string]: string }? = nil
	for _, k in { "Primary", "Secondary", "Utility" } do
		local skin = d.Slots.Skins[k]
		if skin ~= nil and skin ~= "Default" then
			skins = skins or {}
			(skins :: { [string]: string })[k] = skin
		end
	end
	return {
		Index = index,
		Primary = d.Slots.Primary,
		Secondary = d.Slots.Secondary,
		Utility = d.Slots.Utility,
		Special = d.Slots.Special,
		Skins = skins,
		Random = slotFlags(d),
	}
end

-- RequestSaveLoadout: the slots into card Selected.
function EquipModel.dSavePayload(state: State): DraftPayload
	local d = asDraft(state)
	return payloadOf(d, d.Selected)
end

-- RequestEquipLoadout: the slots for the next spawn (not saved).
function EquipModel.dEquipPayload(state: State): DraftPayload
	return payloadOf(asDraft(state), nil)
end

-- The lock (the respawn cover / SPAWN). No roll here: the server rolls the Random slots at the spawn (D7 A).
function EquipModel.dLock(state: State)
	state.Phase = "Locked"
	state.Step = 0
	state.Revision += 1
end

-- The server's cards back (a save answered or refused, a newer profile view). Unedited slots follow the (new)
-- highlighted card; an edit stays (D3 A) and EDITED is worked out again. (2026-10-17, LoadoutSelect D11) keepSlots =
-- true: the slots stay as they are, edited or not.
function EquipModel.dReset(state: State, loadouts: { any }, selected: number?, keepSlots: boolean?)
	local d = asDraft(state)
	local wasEdited = EquipModel.dEdited(d)
	local list: { any } = if type(loadouts) == "table" then loadouts else {}
	for index = 1, EquipModel.LoadoutCount do
		d.Loadouts[index] = copyDraftLoadout(list[index])
	end
	if type(selected) == "number" then
		d.Selected = math.clamp(math.floor(selected), 1, EquipModel.LoadoutCount)
	end
	if not wasEdited and keepSlots ~= true then
		local card = d.Loadouts[d.Selected]
		d.Slots = copyLoadout(card)
		fillRandom(d, cardRandom(card))
	end
	d.Edited = EquipModel.dEdited(d)
	d.Changed = false
	d.Revision += 1
end

-- What the controller keeps to reopen next life with the same draft: draft{ Slots = .Slots, SlotsRandom = .Random,
-- Selected = .Selected, ... }.
function EquipModel.dSession(state: State): DraftSession
	local d = asDraft(state)
	return {
		Slots = copyLoadout(d.Slots),
		Random = slotFlags(d) or {},
		Selected = d.Selected,
		Edited = d.Edited,
	}
end

------------------------------------------------------------------------------------------------
-- (2026-10-17, LoadoutSelect; PLAN §5.3, D14) the two categories of the V3 screen
------------------------------------------------------------------------------------------------

-- Weapons = Primary, Secondary, Utility; Abilities = the Special (Abilities 2-3 are SOON slots of the view only)
EquipModel.Categories = table.freeze({ table.freeze({ 1, 2, 3 }), table.freeze({ 4 }) })

-- The category a step belongs to (nil for a step outside them, e.g. 0 while Ready).
function EquipModel.categoryOf(step: number): number?
	for category, steps in EquipModel.Categories do
		if table.find(steps, step) ~= nil then
			return category
		end
	end
	return nil
end

-- The category's first step with a real choice (2+ owned items), nil when it has none. Works on v1 and draft states.
function EquipModel.firstChoiceIn(state: State, category: number): number?
	local steps = EquipModel.Categories[category]
	if steps == nil then
		return nil
	end
	for _, step in steps do
		if #(state.Choices[key(step)] or {}) >= 2 then
			return step
		end
	end
	return nil
end

-- No slot is being edited (the view shows a category without a choice): Ready, Step 0. A slot click (go) or a pick
-- opens one again. Nothing after the lock.
function EquipModel.idle(state: State)
	if state.Phase == "Locked" then
		return
	end
	state.Step = 0
	state.Phase = "Ready"
	state.Revision += 1
end

------------------------------------------------------------------------------------------------
-- (2026-10-23, user: "For the Loadout Select when a player joins in a match it currently shows preset weapons &
-- Abilities to select from. It should all be blank/empty, a user should be able to select it") BLANK slots.
-- The join / prematch frame opens with every slot empty: Blank[key] = true until the player picks that slot. A blank
-- slot still holds the selected card's item underneath (what a forced lock sends, e.g. the prematch timer), but
-- dCurrent gives "" (the view shows it empty, no tile is checked) and the draft never reaches Ready while a slot with a
-- choice is empty. A slot with one owned item fills itself when the flow passes it (or when nothing else is empty).
------------------------------------------------------------------------------------------------

local function hasChoice(d: DraftState, k: string): boolean
	return #(d.Choices[k] or {}) >= 2
end

-- Empty every slot; the one-item slots before the first slot with a choice pass at once (the frame opens on that one).
function EquipModel.dBlankStart(state: State)
	local d = asDraft(state)
	local blank: { [string]: boolean } = {}
	for _, k in EquipModel.Keys do
		blank[k] = true
	end
	d.Blank = blank
	if d.Phase == "Pick" then
		for s = 1, d.Step - 1 do
			blank[key(s)] = nil
		end
	end
	EquipModel.dSettleBlank(d)
	d.Revision += 1
end

-- No empty slot with a choice left: the one-item slots fill themselves too.
function EquipModel.dSettleBlank(state: State)
	local d = asDraft(state)
	if d.Blank ~= nil and EquipModel.dFirstBlank(d, 0) == nil then
		table.clear(d.Blank :: { [string]: boolean })
	end
end

-- The first empty slot with a choice after step `after` (0 = from the start), wrapping round; nil = none.
function EquipModel.dFirstBlank(state: State, after: number?): number?
	local d = asDraft(state)
	local blank = d.Blank
	if blank == nil then
		return nil
	end
	local n = #EquipModel.Keys
	local from = if type(after) == "number" then after else 0
	for i = 1, n do
		local s = (from + i - 1) % n + 1
		local k = key(s)
		if blank[k] == true and hasChoice(d, k) then
			return s
		end
	end
	return nil
end

-- Is the slot of `step` still empty?
function EquipModel.dIsBlank(state: State, step: number): boolean
	local d = asDraft(state)
	local k = draftKey(step)
	return k ~= nil and d.Blank ~= nil and (d.Blank :: { [string]: boolean })[k] == true
end

-- The empty slots' keys in step order (Inspect, specs).
function EquipModel.dBlankKeys(state: State): { string }
	local d = asDraft(state)
	local list: { string } = {}
	if d.Blank ~= nil then
		for _, k in EquipModel.Keys do
			if (d.Blank :: { [string]: boolean })[k] == true then
				table.insert(list, k)
			end
		end
	end
	return list
end

return EquipModel
