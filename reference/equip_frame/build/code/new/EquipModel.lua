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

return EquipModel
