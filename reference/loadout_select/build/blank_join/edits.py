"""Blank join (2026-10-23): applies the edits to pull/ copies -> code/. Run: python3 edits.py"""
def rep(s, old, new, label):
    assert s.count(old) == 1, (label, s.count(old))
    return s.replace(old, new, 1)

# ---------------- EquipModel ----------------
m = open('pull/EquipModel.lua', encoding='utf-8').read()
m = rep(m, '''	NoRandom: boolean, -- (2026-10-17, LoadoutSelect D13) no Random tile, flag or payload
}
''', '''	NoRandom: boolean, -- (2026-10-17, LoadoutSelect D13) no Random tile, flag or payload
	Blank: { [string]: boolean }?, -- (2026-10-23, blank join) the slots not picked yet (nil = not a blank-start frame)
}
''', 'type')
m = rep(m, '''	NoRandom: boolean?, -- (2026-10-17, LoadoutSelect D13) true = no Random anywhere (the cards keep theirs until saved)
}
''', '''	NoRandom: boolean?, -- (2026-10-17, LoadoutSelect D13) true = no Random anywhere (the cards keep theirs until saved)
	Blank: boolean?, -- (2026-10-23, blank join) true = every slot opens empty (see the BLANK section at the end)
}
''', 'input')
m = rep(m, '''	fillRandom(state, if fromSession then input.SlotsRandom else cardRandom(loadouts[selected]))
	state.Step = EquipModel.next(state, 0, 1) or 1
	state.Edited = EquipModel.dEdited(state)
	return state
end
''', '''	fillRandom(state, if fromSession then input.SlotsRandom else cardRandom(loadouts[selected]))
	state.Step = EquipModel.next(state, 0, 1) or 1
	state.Edited = EquipModel.dEdited(state)
	if input.Blank == true then
		EquipModel.dBlankStart(state)
	end
	return state
end
''', 'draft')
m = rep(m, '''	if slotRandom(d, k) then
		return EquipModel.Random
	end
	return (d.Slots :: any)[k]
end
''', '''	if slotRandom(d, k) then
		return EquipModel.Random
	end
	if d.Blank ~= nil and d.Blank[k] == true then
		return "" -- (2026-10-23, blank join) not picked yet
	end
	return (d.Slots :: any)[k]
end
''', 'dCurrent')
m = rep(m, '''		table.insert(result.Skipped, probe)
		probe += 1
	end
	if nextStep ~= nil then
		d.Step = nextStep''', '''		table.insert(result.Skipped, probe)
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
		d.Step = nextStep''', 'pick')
m = rep(m, '''	d.Selected = index
	local card = d.Loadouts[index]
	d.Slots = copyLoadout(card)
''', '''	d.Selected = index
	local card = d.Loadouts[index]
	d.Slots = copyLoadout(card)
	d.Blank = nil -- (2026-10-23) a whole card loaded: nothing left empty
''', 'quick')
m = rep(m, '''	state.Step = 0
	state.Phase = "Ready"
	state.Revision += 1
end

return EquipModel''', '''	state.Step = 0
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

return EquipModel''', 'section')
open('code/EquipModel.lua', 'w', encoding='utf-8').write(m)

# ---------------- EquipViewV3 ----------------
v = open('pull/EquipViewV3.lua', encoding='utf-8').read()
v = rep(v, '''	local slots = if state.Draft == true then state.Slots else EquipModel.loadout(state)
	local item = if type(slots) == "table" then slots[key] else nil
	return if type(item) == "string" then item else ""
end
''', '''	if state.Draft == true and type(state.Blank) == "table" and state.Blank[key] == true then
		return "" -- (2026-10-23, blank join) not picked yet: the slot shows empty
	end
	local slots = if state.Draft == true then state.Slots else EquipModel.loadout(state)
	local item = if type(slots) == "table" then slots[key] else nil
	return if type(item) == "string" then item else ""
end
''', 'slotItem')
v = rep(v, '''	if state == nil or key == nil or key == "Special" then
		return nil
	end
''', '''	if state == nil or key == nil or key == "Special" then
		return nil
	end
	if state.Draft == true and type(state.Blank) == "table" and state.Blank[key] == true then
		return nil -- (2026-10-23, blank join)
	end
''', 'slotSkin')
v = rep(v, '''-- a refused save / equip (the controller restored the server's loadout and played the error cue)
function EquipViewV3.Refused(self: any, now: number)''', '''-- (2026-10-23, blank join) SPAWN with a slot still empty: that slot shakes and the toast says what to pick (the
-- controller has moved the stroke to it first)
EquipViewV3.BlankWords = table.freeze({ "primary", "secondary", "utility", "ability" })
function EquipViewV3.Incomplete(self: any, _state: any, step: number, now: number)
	self.Now = math.max(self.Now or now, now)
	local slot = slotFor(self, step)
	if slot ~= nil then
		slot.Anim.ShakeAt = now
	end
	local word = EquipViewV3.BlankWords[step]
	toast(self, if word ~= nil then "Pick your " .. word .. " first" else "Pick your loadout first")
	UiFx.PlaySound(UiFx.Sounds.Error)
end

-- a refused save / equip (the controller restored the server's loadout and played the error cue)
function EquipViewV3.Refused(self: any, now: number)''', 'incomplete')
v = rep(v, '''	OWNED", SOON slots with "SOON" (D3 A).''', '''	OWNED", SOON slots with "SOON" (D3 A). (2026-10-23) A blank-start frame (join / prematch) draws the slots the
	player has not picked yet empty (state.Blank), and :Incomplete(state, step, now) shakes the empty slot SPAWN found.''', 'header')
open('code/EquipViewV3.lua', 'w', encoding='utf-8').write(v)

# ---------------- EquipController ----------------
c = open('pull/EquipController.lua', encoding='utf-8').read()
c = rep(c, '''local function draftState(): any
	local carried = sessionDraft
	local state = EquipModel.draft({''', '''-- (2026-10-23, blank join) blank = true: every slot opens empty (EquipModel BLANK section); the carried slots don't apply
local function draftState(blank: boolean?): any
	local carried = if blank == true then nil else sessionDraft
	local state = EquipModel.draft({''', 'draftState sig')
c = rep(c, '''		NoRandom = loadoutSelect(), -- (2026-10-17, LoadoutSelect D13) no Random tile, flag or payload
	})''', '''		NoRandom = loadoutSelect(), -- (2026-10-17, LoadoutSelect D13) no Random tile, flag or payload
		Blank = blank == true,
	})''', 'draftState blank')
c = rep(c, '''	local v2 = drafting()
	local state = if v2
		then draftState()''', '''	local v2 = drafting()
	-- (2026-10-23, user: "when a player joins in a match ... It should all be blank/empty, a user should be able to
	-- select it") the join and the prematch frames open with every slot empty; after a death the loadout is there.
	-- The module attribute BlankJoin = false switches it off (rollback).
	local blank = loadoutSelect() and (s.Mode == "Join" or s.Mode == "Prematch") and script:GetAttribute("BlankJoin") ~= false
	local state = if v2
		then draftState(blank)''', 'show')
c = rep(c, '''	if s == nil or state == nil or s.Locked then
		return
	end
	s.Locked = true
	cancelDeploy(s)
	local t = now()
	if (state :: any).Draft == true then''', '''	if s == nil or state == nil or s.Locked then
		return
	end
	if reason == "Spawn" and (state :: any).Draft == true then
		-- (2026-10-23, blank join) SPAWN / F / pad X with a slot still empty: no deploy; the stroke goes to that slot
		-- and the view says what to pick. (A forced lock, e.g. the prematch timer, sends the card's items there.)
		local empty = EquipModel.dFirstBlank(state, 0)
		if empty ~= nil then
			onSlot(empty)
			if view ~= nil and view.Incomplete ~= nil then
				view:Incomplete(state, empty, now())
			end
			return
		end
	end
	s.Locked = true
	cancelDeploy(s)
	local t = now()
	if (state :: any).Draft == true then''', 'lock')
c = rep(c, '''			NoRandom = (state :: any).NoRandom, -- (2026-10-17, LoadoutSelect D13)''', '''			NoRandom = (state :: any).NoRandom, -- (2026-10-17, LoadoutSelect D13)
			Blank = if (state :: any).Draft == true then EquipModel.dBlankKeys(state) else nil, -- (2026-10-23) empty slots''', 'inspect')
open('code/EquipController.lua', 'w', encoding='utf-8').write(c)
print("ok")

# (fix after the first spec run) passSlot redraws an empty one-item slot as the flow passes it
v = open('code/EquipViewV3.lua', encoding='utf-8').read()
if 'an empty one-item slot fills as the flow passes it' not in v:
    v = rep(v, """local function passSlot(self: any, slot: Slot, text: string)
	slot.Anim.PunchAt = self.Now
""", """local function passSlot(self: any, slot: Slot, text: string)
	-- (2026-10-23, blank join) an empty one-item slot fills as the flow passes it
	if slot.Soon == nil and slot.Step ~= nil and self.State ~= nil and slot.Item ~= slotItem(self.State, slot.Step :: number) then
		drawSlot(self, slot, self.State)
	end
	slot.Anim.PunchAt = self.Now
""", 'passSlot')
    open('code/EquipViewV3.lua', 'w', encoding='utf-8').write(v)
