--!strict
--[[
	KeyBinds — key rebinding for keyboard and mouse (2026-10-15, InkShot Settings build, session settings-rebind;
	reference/settings_inkshot/PLAN.md §5.4 and D7-D9, build/CONTRACT.md "Key rebinding", build/rebind/CHANGES.md).

	The CONTROLS tab rebinds 18 actions, two keys each (a main key and a spare). Keys are named by their
	Enum.KeyCode name ("R", "LeftShift", "Four") or mouse button ("MouseButton1" .. "MouseButton3").
	  COMBAT     Fire (Shoot) LMB · Zoom (Aim) RMB · Reload R · Melee F · SubWeapon (Grenade) G · Inspect V
	  MOVEMENT   Squid (Squid Form) LeftShift / RightShift · Jump Space · Slide (Crouch / Slide) C / LeftControl
	  EQUIPMENT  Slot1 (Primary) 1 · Slot2 (Secondary) 2 · Slot3 (Utility) 3 · Special X (2026-10-16, GameplayHUDNew;
	             4 / Q with InputConfig's HudNewInput = false)
	  INTERFACE  Emote B · Map M · Leaderboard (Score-Board) Tab · Lobby L · FreeCursor (Free Cursor) LeftAlt ·
	             CameraView (Camera View) P (2026-11-03, FPS template port: CameraController/ViewToggle; 19 rows)
	Ids are InputConfig action names where one exists; Leaderboard, Lobby and FreeCursor are read straight from
	UserInputService by MatchHud and InputController. A row's defaults are InputConfig's keyboard keys and mouse buttons
	(so the GameplayNewInput rollback changes them too: Special F / Q, no Emote / Slide / Melee / FreeCursor rows; the
	design's LeftControl spare for Slide, PLAN C8, is in InputConfig). WASD and the arrows (movement), Escape, K
	(Settings), Roblox's own keys and the map's Super Jump 1-9 / 0 stay fixed. Gamepad and touch keep their layouts (D7).

	The clash rule (D8 A): a key belongs to one action. Setting a key that another action holds moves it: that action
	loses it (its spare moves up when it was its main). If that leaves it with no key, its default keys come back when
	they are free ("Restored"), otherwise it has none ("NoKey"). (2026-11-18, NewInkShot Settings D24, the trash; reference/
	settings_newinkshot/build/systems) Clear(id, 1) empties the whole row: the action has no keyboard / mouse key ("—"),
	stored as {}, until a key is set or the row is reset; Clear(id, 2) empties the spare.

	Pure part (server and client)
	  KeyBinds.Version                         the RequestSaveKeyBinds payload version (1)
	  KeyBinds.Actions                         ordered rows { Id, Label, Group, Default = { main, spare? }, Hint, Source }
	                                           (Source "Input" = an InputConfig action, "Hud" = read from UserInputService)
	  KeyBinds.ById[id]                        the row
	  KeyBinds.Groups                          { "COMBAT", "MOVEMENT", "EQUIPMENT", "INTERFACE" }
	  KeyBinds.MaxKeys / MaxActions / CaptureSeconds   2 / 24 / 5
	  KeyBinds.IsKeyName(name)                 a keyboard KeyCode name or MouseButton1-3
	  KeyBinds.IsReserved(name)  ReservedReason(name)   fixed keys (Escape, K, F9-F12, the system keys, "/", "\", "]",
	                                           WASD and the arrows)
	  KeyBinds.DisplayName(name)               key-cap text: "LMB", "RMB", "MMB", "SHIFT", "RSHIFT", "SPACE", "LCTRL",
	                                           "TAB", "ALT", "1", "R" ...
	  KeyBinds.InputOf(name)                   the Enum.KeyCode / Enum.UserInputType, or nil
	  KeyBinds.NameOf(input)                   an InputObject's key name (keyboard / mouse button 1-3), or nil
	  KeyBinds.Defaults() / Today()            every row's default keys (= the shipped keys, what Enabled = false uses)
	  KeyBinds.Resolve(overrides)              the keys in force: defaults overlaid with the stored rows (soft: bad
	                                           names, reserved keys and repeats are dropped; stored rows win a key)
	  KeyBinds.Compact(binds)                  only the rows that differ from the defaults (what is stored)
	  KeyBinds.sanitize(raw)                   Compact(Resolve(raw)): a clean stored table from anything
	  KeyBinds.validateBinds(value)            strict Net / profile check: (ok, reason)
	  KeyBinds.validateRequest(payload)        RequestSaveKeyBinds' Net validator: { Version = 1, Binds }
	  KeyBinds.Set(overrides, id, slot, key)   -> (newOverrides, Result)   the D8 rule
	  KeyBinds.Clear(overrides, id, slot)      -> (newOverrides, Result)   slot 2 = the spare; slot 1 = the whole row (D24)
	  KeyBinds.Reset(overrides, id)            -> (newOverrides, Result)   the row's defaults (D8 for their keys)
	    Result = { Changed: { id }, Moved: { Action, Slot }?, Restored: { Action, Key }?, NoKey: id?, Error: string? }
	    Error: "UnknownAction" | "BadSlot" | "BadKey" | "Reserved" ("MainRequired": never since 2026-11-18, D24)
	Live part (client; the server never sets it and reads the defaults)
	  KeyBinds.SetOverrides(overrides?)        the stored rows in force (sanitised); fires Changed with the ids whose
	                                           keys changed. KeyBindsController is the only caller in the game.
	  KeyBinds.Overrides()                     a copy of the stored rows in force
	  KeyBinds.Get(id)  KeyBinds.All()         the keys in force (Today's when Enabled is false)
	  KeyBinds.Rebound(id)                     the keys in force when they differ from Today's, else nil (readers keep
	                                           their own code path while nothing is rebound)
	  KeyBinds.Matches(id, input)  IsHeld(id)  input tests for the Hud rows' readers (MatchHud: Tab, L; InputController:
	                                           Left Alt)
	  KeyBinds.InputOverrides()                InputBindings.Rebuild's table: { [action] = { Keys, MouseButtons } } for
	                                           the InputConfig actions whose keys differ from InputConfig's; nil if none
	  KeyBinds.GlyphInputs(action)             Glyphs: a rebound InputConfig action's inputs in slot order, else nil
	  KeyBinds.Changed: Signal<({ string })>   the ids whose keys in force changed
	  KeyBinds.IsEnabled()                     the module's Enabled attribute (false = the rollback: Today's keys
	                                           everywhere; KeyBindsController is read-only)
	  KeyBinds.Refresh()                       re-reads Enabled and fires Changed for what that changed
	  KeyBinds._TestEnabled                    (specs) true / false forces IsEnabled; nil reads the attribute
	Owner: InkShot Settings build, session settings-rebind (2026-10-15).
]]

local UserInputService = game:GetService("UserInputService")

local InputConfig = require(script.Parent.Parent.Config.InputConfig)
local Signal = require(script.Parent.Parent.Utilities.Signal)

export type Row = {
	Id: string,
	Label: string,
	Group: string,
	Default: { string },
	Hint: string,
	Source: "Input" | "Hud",
}

export type Binds = { [string]: { string } }

export type Result = {
	Changed: { string },
	Moved: { Action: string, Slot: number }?,
	Restored: { Action: string, Key: string }?,
	NoKey: string?,
	Error: string?,
}

export type InputOverride = { Keys: { Enum.KeyCode }, MouseButtons: { Enum.UserInputType } }

local KeyBinds = {}

KeyBinds.Version = 1
KeyBinds.MaxKeys = 2
KeyBinds.MaxActions = 24
KeyBinds.CaptureSeconds = 5
KeyBinds.Groups = table.freeze({ "COMBAT", "MOVEMENT", "EQUIPMENT", "INTERFACE" })

------------------------------------------------------------------------------------------------
-- Key names
------------------------------------------------------------------------------------------------

local MOUSE: { [string]: Enum.UserInputType } = {
	MouseButton1 = Enum.UserInputType.MouseButton1,
	MouseButton2 = Enum.UserInputType.MouseButton2,
	MouseButton3 = Enum.UserInputType.MouseButton3,
}

-- Keyboard KeyCodes only: no Unknown, no pad buttons / sticks / d-pad (1000 and up), no legacy World keys.
-- (audit 2026-11-13, Round 5, shared#21) built on the first lookup, not at require time
local keyTable: { [string]: Enum.KeyCode }? = nil
local function keys(): { [string]: Enum.KeyCode }
	local found = keyTable
	if found == nil then
		local built: { [string]: Enum.KeyCode } = {}
		for _, item in Enum.KeyCode:GetEnumItems() do
			local name = item.Name
			if item.Value > 0 and item.Value < 1000 and string.sub(name, 1, 5) ~= "World" then
				built[name] = item
			end
		end
		keyTable = built
		found = built
	end
	return found :: { [string]: Enum.KeyCode }
end

-- Fixed keys and why (the panel shows "RESERVED").
local RESERVED: { [string]: string } = {
	Escape = "Roblox menu",
	K = "Settings",
	F9 = "Roblox console",
	F10 = "Roblox graphics",
	F11 = "full screen",
	F12 = "Roblox",
	LeftSuper = "system",
	RightSuper = "system",
	LeftMeta = "system",
	RightMeta = "system",
	Menu = "system",
	Print = "system",
	Slash = "Roblox chat",
	BackSlash = "admin bar",
	RightBracket = "admin dashboard",
	W = "move",
	A = "move",
	S = "move",
	D = "move",
	Up = "move",
	Down = "move",
	Left = "move",
	Right = "move",
}

local DISPLAY: { [string]: string } = {
	MouseButton1 = "LMB",
	MouseButton2 = "RMB",
	MouseButton3 = "MMB",
	LeftShift = "SHIFT",
	RightShift = "RSHIFT",
	LeftControl = "LCTRL",
	RightControl = "RCTRL",
	LeftAlt = "ALT",
	RightAlt = "RALT",
	Space = "SPACE",
	Tab = "TAB",
	Return = "ENTER",
	Backspace = "BKSP",
	CapsLock = "CAPS",
	Escape = "ESC",
	Zero = "0",
	One = "1",
	Two = "2",
	Three = "3",
	Four = "4",
	Five = "5",
	Six = "6",
	Seven = "7",
	Eight = "8",
	Nine = "9",
	Minus = "-",
	Equals = "=",
	LeftBracket = "[",
	RightBracket = "]",
	BackSlash = "\\",
	Semicolon = ";",
	Quote = "'",
	Comma = ",",
	Period = ".",
	Slash = "/",
	Backquote = "`",
	Insert = "INS",
	Delete = "DEL",
	Home = "HOME",
	End = "END",
	PageUp = "PGUP",
	PageDown = "PGDN",
	Up = "UP",
	Down = "DOWN",
	Left = "LEFT",
	Right = "RIGHT",
	LeftSuper = "WIN",
	RightSuper = "WIN",
	LeftMeta = "CMD",
	RightMeta = "CMD",
	KeypadZero = "NUM0",
	KeypadOne = "NUM1",
	KeypadTwo = "NUM2",
	KeypadThree = "NUM3",
	KeypadFour = "NUM4",
	KeypadFive = "NUM5",
	KeypadSix = "NUM6",
	KeypadSeven = "NUM7",
	KeypadEight = "NUM8",
	KeypadNine = "NUM9",
	KeypadPeriod = "NUM.",
	KeypadDivide = "NUM/",
	KeypadMultiply = "NUM*",
	KeypadMinus = "NUM-",
	KeypadPlus = "NUM+",
	KeypadEnter = "NUMENTER",
	KeypadEquals = "NUM=",
}

function KeyBinds.IsKeyName(name: any): boolean
	return type(name) == "string" and (keys()[name] ~= nil or MOUSE[name] ~= nil)
end

function KeyBinds.IsReserved(name: any): boolean
	return type(name) == "string" and RESERVED[name] ~= nil
end

function KeyBinds.ReservedReason(name: any): string?
	return if type(name) == "string" then RESERVED[name] else nil
end

-- A key that can be bound: a known name that isn't fixed.
local function bindable(name: any): boolean
	return KeyBinds.IsKeyName(name) and not KeyBinds.IsReserved(name)
end

function KeyBinds.DisplayName(name: string): string
	local text = DISPLAY[name]
	if text ~= nil then
		return text
	end
	return string.upper(tostring(name))
end

function KeyBinds.InputOf(name: string): EnumItem?
	return keys()[name] or MOUSE[name]
end

-- The key name of an InputObject (a keyboard key or mouse button 1-3), or nil.
function KeyBinds.NameOf(input: InputObject): string?
	local inputType = input.UserInputType
	if inputType == Enum.UserInputType.Keyboard then
		local name = input.KeyCode.Name
		return if keys()[name] ~= nil then name else nil
	end
	local name = inputType.Name
	return if MOUSE[name] ~= nil then name else nil
end

------------------------------------------------------------------------------------------------
-- Rows
------------------------------------------------------------------------------------------------

type RowSpec = { Id: string, Label: string, Group: string, Hint: string, Hud: { string }? }

local ROW_SPECS: { RowSpec } = {
	{ Id = "Fire", Label = "Shoot", Group = "COMBAT", Hint = "Fire the weapon in your hand. Hold to keep firing." },
	{ Id = "Zoom", Label = "Aim", Group = "COMBAT", Hint = "Hold to aim down the sights: a closer view and a tighter spread." },
	{ Id = "Reload", Label = "Reload", Group = "COMBAT", Hint = "Refill the magazine from your ink tank." },
	{ Id = "Melee", Label = "Melee", Group = "COMBAT", Hint = "A quick swing with the gun at close range." },
	{ Id = "SubWeapon", Label = "Grenade", Group = "COMBAT", Hint = "Hold to aim the grenade, let go to throw it." },
	{ Id = "Inspect", Label = "Inspect", Group = "COMBAT", Hint = "Show off the gun in your hand." },
	{ Id = "Squid", Label = "Squid Form", Group = "MOVEMENT", Hint = "Hold to swim as a squid: fast through your own ink, and it refills your tank." },
	{ Id = "Jump", Label = "Jump", Group = "MOVEMENT", Hint = "Jump." },
	{ Id = "Slide", Label = "Crouch / Slide", Group = "MOVEMENT", Hint = "Drop into a fast slide along the ground." },
	{ Id = "Slot1", Label = "Primary", Group = "EQUIPMENT", Hint = "Switch to your primary weapon." },
	{ Id = "Slot2", Label = "Secondary", Group = "EQUIPMENT", Hint = "Switch to your secondary weapon." },
	{ Id = "Slot3", Label = "Utility", Group = "EQUIPMENT", Hint = "Switch to your utility." },
	{ Id = "Special", Label = "Special", Group = "EQUIPMENT", Hint = "Use your special once it is charged." },
	-- (2026-10-16, GameplayHUDNew D6) B drops a carried CTF flag (InputController.FlagCarry)
	{
		Id = "Emote",
		Label = "Emote",
		Group = "INTERFACE",
		Hint = if InputConfig.HudNew then "Open the emote wheel. While you carry the flag, drop it." else "Open the emote wheel.",
	},
	-- (2026-10-16, Teleporting D2) the map is a tap-latch now (InputConfig TapLatch): a tap opens it, a hold peeks
	{ Id = "Map", Label = "Map", Group = "INTERFACE", Hint = "Tap to open the stage map (it stays open), hold to peek; 1-9 Super Jump to a teammate, 0 to your base." },
	{ Id = "Leaderboard", Label = "Score-Board", Group = "INTERFACE", Hint = "Hold to show the score-board.", Hud = { "Tab" } },
	-- (2026-11-10, weapon inspect build D2) with the V Inspect pill (KeyBar LastPill = "Inspect") L no longer leaves a
	-- running round while you are alive: the death screen, the results and LOBBY in Settings do
	{
		Id = "Lobby",
		Label = "Lobby",
		Group = "INTERFACE",
		Hint = "Leave for the lobby once you are splatted or the round is over. While alive, use LOBBY in Settings.",
		Hud = { "L" },
	},
	{ Id = "FreeCursor", Label = "Free Cursor", Group = "INTERFACE", Hint = "Hold to free the mouse cursor and click the HUD's buttons.", Hud = { "LeftAlt" } },
	-- (2026-11-03, FPS template port; user: "switch from 3rd person to 1st person shooting") read by CameraController/ViewToggle
	{ Id = "CameraView", Label = "Camera View", Group = "INTERFACE", Hint = "Switch between first and third person.", Hud = { "P" } },
}

local specs: { [string]: InputConfig.ActionBinding } = {}
for _, spec in InputConfig.Actions do
	specs[spec.Name] = spec
end

-- InputConfig's own keyboard keys then mouse buttons (the order Glyphs and InputBindings use).
local function inputConfigKeys(spec: InputConfig.ActionBinding): { string }
	local list: { string } = {}
	for _, key in spec.Keys do
		table.insert(list, key.Name)
	end
	for _, button in spec.MouseButtons do
		table.insert(list, button.Name)
	end
	return list
end

local rows: { Row } = {}
local byId: { [string]: Row } = {}
local today: Binds = {}
local defaults: Binds = {}

for _, rowSpec in ROW_SPECS do
	local base: { string }
	local source: "Input" | "Hud"
	if rowSpec.Hud ~= nil then
		-- (Free Cursor exists with the GameplayNew inputs only, like InputController's Left Alt)
		if rowSpec.Id == "FreeCursor" and InputConfig.GameplayNew ~= true then
			continue
		end
		base = table.clone(rowSpec.Hud)
		source = "Hud"
	else
		local spec = specs[rowSpec.Id]
		if spec == nil then
			continue -- the GameplayNewInput rollback has no Emote / Slide / Melee
		end
		base = inputConfigKeys(spec)
		source = "Input"
	end
	while #base > KeyBinds.MaxKeys do
		table.remove(base)
	end
	local full = table.clone(base)
	local row: Row = {
		Id = rowSpec.Id,
		Label = rowSpec.Label,
		Group = rowSpec.Group,
		Default = table.freeze(table.clone(full)),
		Hint = rowSpec.Hint,
		Source = source,
	}
	table.insert(rows, table.freeze(row))
	byId[row.Id] = row
	today[row.Id] = base
	defaults[row.Id] = full
end

KeyBinds.Actions = table.freeze(rows)
KeyBinds.ById = table.freeze(byId)

local function copy(binds: Binds): Binds
	local out: Binds = {}
	for id, list in binds do
		out[id] = table.clone(list)
	end
	return out
end

local function sameList(a: { string }, b: { string }): boolean
	if #a ~= #b then
		return false
	end
	for i = 1, #a do
		if a[i] ~= b[i] then
			return false
		end
	end
	return true
end

function KeyBinds.Defaults(): Binds
	return copy(defaults)
end

function KeyBinds.Today(): Binds
	return copy(today)
end

------------------------------------------------------------------------------------------------
-- Resolve / store
------------------------------------------------------------------------------------------------

-- An array of strings (keys 1..n only), or nil.
local function stringArray(value: any): { string }?
	if type(value) ~= "table" then
		return nil
	end
	local count = 0
	for key in value do
		if type(key) ~= "number" then
			return nil
		end
		count += 1
	end
	local list: { string } = {}
	for i = 1, count do
		local item = value[i]
		if type(item) ~= "string" then
			return nil
		end
		list[i] = item
	end
	return list
end

--[[
	The keys in force for stored rows `overrides`: every row's defaults, with the stored rows laid over them. Soft:
	unknown ids, bad names, reserved keys, keys past MaxKeys and repeats are dropped (a stored row left with nothing usable
	keeps its defaults; a stored {} is "no key"); a key a stored row holds is taken from the rows left at their defaults
	(the stored rows win; among stored rows, the first in Actions order).
]]
function KeyBinds.Resolve(overrides: any): Binds
	local stored: { [string]: { string } } = {}
	if type(overrides) == "table" then
		for _, row in rows do
			local list = stringArray(overrides[row.Id])
			if list ~= nil then
				stored[row.Id] = list
			end
		end
	end
	local binds: Binds = {}
	local owner: { [string]: string } = {}
	for _, row in rows do
		local list = stored[row.Id]
		if list ~= nil then
			local clean: { string } = {}
			for _, name in list do
				if #clean >= KeyBinds.MaxKeys then
					break
				end
				if bindable(name) and owner[name] == nil then
					owner[name] = row.Id
					table.insert(clean, name)
				end
			end
			if #clean == 0 and #list > 0 then
				stored[row.Id] = nil -- nothing usable: the row keeps its defaults (only a stored {} means "no key")
			else
				binds[row.Id] = clean
			end
		end
	end
	for _, row in rows do
		if stored[row.Id] == nil then
			local clean: { string } = {}
			for _, name in defaults[row.Id] do
				if owner[name] == nil then
					owner[name] = row.Id
					table.insert(clean, name)
				end
			end
			binds[row.Id] = clean
		end
	end
	return binds
end

-- Only the rows of `binds` that differ from their defaults (the stored form).
function KeyBinds.Compact(binds: Binds): Binds
	local out: Binds = {}
	for _, row in rows do
		local list = binds[row.Id]
		if list ~= nil and not sameList(list, defaults[row.Id]) then
			out[row.Id] = table.clone(list)
		end
	end
	return out
end

function KeyBinds.sanitize(raw: any): Binds
	return KeyBinds.Compact(KeyBinds.Resolve(raw))
end

--[[
	Strict check of a stored / sent KeyBinds table (RequestSaveKeyBinds' Binds and ProfileSchema.validate): known
	action ids only (at most MaxActions), each an array of 0..MaxKeys bindable key names, no key twice anywhere.
]]
function KeyBinds.validateBinds(value: any): (boolean, string?)
	if type(value) ~= "table" then
		return false, "KeyBinds must be a table"
	end
	local count = 0
	local seen: { [string]: boolean } = {}
	for id, list in value do
		count += 1
		if count > KeyBinds.MaxActions then
			return false, "KeyBinds has too many actions"
		end
		if type(id) ~= "string" or byId[id] == nil then
			return false, "KeyBinds keys must be action ids"
		end
		local keys = stringArray(list)
		if keys == nil then
			return false, "KeyBinds." .. id .. " must be an array of key names"
		end
		if #keys > KeyBinds.MaxKeys then
			return false, "KeyBinds." .. id .. " holds too many keys"
		end
		for _, name in keys do
			if not KeyBinds.IsKeyName(name) then
				return false, "KeyBinds." .. id .. " holds an unknown key"
			end
			if KeyBinds.IsReserved(name) then
				return false, "KeyBinds." .. id .. " holds a reserved key"
			end
			if seen[name] then
				return false, "KeyBinds binds a key twice"
			end
			seen[name] = true
		end
	end
	return true, nil
end

-- The RequestSaveKeyBinds payload { Version = KeyBinds.Version, Binds = { [id] = { key names } } } (Net validator).
function KeyBinds.validateRequest(payload: any): (boolean, string?)
	if type(payload) ~= "table" then
		return false, "payload must be a table"
	end
	for key in payload do
		if key ~= "Version" and key ~= "Binds" then
			return false, "unknown field " .. tostring(key)
		end
	end
	if payload.Version ~= KeyBinds.Version then
		return false, "Version must be " .. KeyBinds.Version
	end
	return KeyBinds.validateBinds(payload.Binds)
end

------------------------------------------------------------------------------------------------
-- The clash rule (D8 A)
------------------------------------------------------------------------------------------------

local function emptyResult(): Result
	return { Changed = {}, Moved = nil, Restored = nil, NoKey = nil, Error = nil }
end

local function holderOf(binds: Binds, name: string, except: string?): (string?, number?)
	for _, row in rows do
		if row.Id ~= except then
			local at = table.find(binds[row.Id], name)
			if at ~= nil then
				return row.Id, at
			end
		end
	end
	return nil, nil
end

-- `id` lost its last key: its default keys come back when they are free, else it has none.
local function restore(binds: Binds, id: string, result: Result)
	for _, name in defaults[id] do
		if holderOf(binds, name, id) == nil and table.find(binds[id], name) == nil then
			table.insert(binds[id], name)
			if result.Restored == nil then
				result.Restored = { Action = id, Key = name }
			end
		end
	end
	if #binds[id] == 0 and result.NoKey == nil then
		result.NoKey = id
	end
end

-- Takes `name` from whoever holds it (other than `id`): their spare moves up, an emptied row gets its defaults back.
local function take(binds: Binds, name: string, id: string, result: Result, after: { () -> () })
	local holder, at = holderOf(binds, name, id)
	if holder == nil or at == nil then
		return
	end
	table.remove(binds[holder], at)
	if result.Moved == nil then
		result.Moved = { Action = holder, Slot = at }
	end
	if #binds[holder] == 0 then
		-- after `id` has its new keys, so a default it just took is not handed back
		table.insert(after, function()
			restore(binds, holder, result)
		end)
	end
end

local function finish(before: Binds, binds: Binds, result: Result): (Binds, Result)
	for _, row in rows do
		if not sameList(before[row.Id], binds[row.Id]) then
			table.insert(result.Changed, row.Id)
		end
	end
	return KeyBinds.Compact(binds), result
end

local function failed(overrides: any, reason: string): (Binds, Result)
	local result = emptyResult()
	result.Error = reason
	return KeyBinds.sanitize(overrides), result
end

--[[
	Puts key `name` in slot `slot` (1 main, 2 spare) of action `id` (D8). The key moves from whoever had it; the key
	that was in the slot is let go. A key already in the other slot of the same action swaps slots (a lone main key
	stays the main). Slot 2 of an action without keys sets its main.
]]
function KeyBinds.Set(overrides: any, id: string, slot: number, name: string): (Binds, Result)
	if byId[id] == nil then
		return failed(overrides, "UnknownAction")
	end
	if slot ~= 1 and slot ~= 2 then
		return failed(overrides, "BadSlot")
	end
	if not KeyBinds.IsKeyName(name) then
		return failed(overrides, "BadKey")
	end
	if KeyBinds.IsReserved(name) then
		return failed(overrides, "Reserved")
	end
	local before = KeyBinds.Resolve(overrides)
	local binds = copy(before)
	local result = emptyResult()
	local mine = binds[id]
	local at = table.find(mine, name)
	if at == slot then
		return finish(before, binds, result)
	elseif at ~= nil then
		if at == 2 then
			binds[id] = { name, mine[1] }
		elseif mine[2] ~= nil then
			binds[id] = { mine[2], name }
		end
		return finish(before, binds, result)
	end
	local after: { () -> () } = {}
	take(binds, name, id, result, after)
	mine = binds[id]
	if slot == 1 or #mine == 0 then
		mine[1] = name
	else
		mine[2] = name
	end
	for _, step in after do
		step()
	end
	return finish(before, binds, result)
end

--[[
	Empties keys of `id`: slot 2 (the default) = its spare. Slot 1 = (2026-11-18, NewInkShot Settings D24: the trash) the
	whole row: the action has no keyboard / mouse key at all (stored as {}, shown "—"; its fixed pad button stays) until a
	key is set or the row is reset (Reset gives its defaults back). The freed keys stay free: nobody else takes them.
]]
function KeyBinds.Clear(overrides: any, id: string, slot: number?): (Binds, Result)
	if byId[id] == nil then
		return failed(overrides, "UnknownAction")
	end
	local which = slot or 2
	if which ~= 1 and which ~= 2 then
		return failed(overrides, "BadSlot")
	end
	local before = KeyBinds.Resolve(overrides)
	local binds = copy(before)
	if which == 1 then
		binds[id] = {}
	elseif binds[id][2] ~= nil then
		table.remove(binds[id], 2)
	end
	return finish(before, binds, emptyResult())
end

-- Gives `id` its default keys back; actions holding them lose them (D8: their defaults come back when free).
function KeyBinds.Reset(overrides: any, id: string): (Binds, Result)
	if byId[id] == nil then
		return failed(overrides, "UnknownAction")
	end
	local before = KeyBinds.Resolve(overrides)
	local binds = copy(before)
	local result = emptyResult()
	local after: { () -> () } = {}
	for _, name in defaults[id] do
		take(binds, name, id, result, after)
	end
	binds[id] = table.clone(defaults[id])
	for _, step in after do
		step()
	end
	return finish(before, binds, result)
end

------------------------------------------------------------------------------------------------
-- Live (client)
------------------------------------------------------------------------------------------------

KeyBinds.Changed = Signal.new() :: Signal.Signal<{ string }>

local liveOverrides: Binds = {}
local liveResolved: Binds = copy(defaults)
local cache: Binds? = nil -- the keys in force for cacheEnabled
local cacheEnabled = true
local watching = false

-- (specs) forces IsEnabled without touching the module's attribute; nil = read the attribute
KeyBinds._TestEnabled = nil :: boolean?

function KeyBinds.IsEnabled(): boolean
	local forced = KeyBinds._TestEnabled
	if forced ~= nil then
		return forced
	end
	return script:GetAttribute("Enabled") ~= false
end

local function current(): Binds
	local enabled = KeyBinds.IsEnabled()
	local now = cache
	if now == nil or enabled ~= cacheEnabled then
		now = if enabled then liveResolved else today
		cache = now
		cacheEnabled = enabled
	end
	return now :: Binds
end

-- What the last Changed told the listeners (readers may refresh `cache` in between).
local published: Binds = current()

-- Recomputes the keys in force and fires Changed with the ids that changed since the last publish.
local function publish(): { string }
	cache = nil
	local now = current()
	local changed: { string } = {}
	for _, row in rows do
		if not sameList(published[row.Id], now[row.Id]) then
			table.insert(changed, row.Id)
		end
	end
	published = now
	if #changed > 0 then
		KeyBinds.Changed:Fire(table.clone(changed))
	end
	return changed
end

-- Re-reads Enabled (and the stored rows in force); fires Changed with the ids whose keys changed.
function KeyBinds.Refresh(): { string }
	return publish()
end

local function watch()
	if watching then
		return
	end
	watching = true
	script:GetAttributeChangedSignal("Enabled"):Connect(function()
		KeyBinds.Refresh()
	end)
end

-- The stored rows in force (nil = none: the defaults). Returns the ids whose keys changed (Changed fired with them).
function KeyBinds.SetOverrides(overrides: any): { string }
	watch()
	liveOverrides = KeyBinds.sanitize(overrides)
	liveResolved = KeyBinds.Resolve(liveOverrides)
	return publish()
end

function KeyBinds.Overrides(): Binds
	return copy(liveOverrides)
end

function KeyBinds.All(): Binds
	return copy(current())
end

function KeyBinds.Get(id: string): { string }
	local list = current()[id]
	if list == nil then
		error(string.format("KeyBinds.Get: unknown action %s", tostring(id)), 2)
	end
	return table.clone(list)
end

function KeyBinds.Rebound(id: string): { string }?
	local list = current()[id]
	local base = today[id]
	if list == nil or base == nil or sameList(list, base) then
		return nil
	end
	return table.clone(list)
end

-- Whether `input` is one of the keys in force for `id` (keyboard key or mouse button).
function KeyBinds.Matches(id: string, input: InputObject): boolean
	local list = current()[id]
	if list == nil then
		return false
	end
	local name = KeyBinds.NameOf(input)
	return name ~= nil and table.find(list, name) ~= nil
end

-- Whether a key in force for `id` is held right now (UserInputService).
function KeyBinds.IsHeld(id: string): boolean
	local list = current()[id]
	if list == nil then
		return false
	end
	for _, name in list do
		local mouse = MOUSE[name]
		if mouse ~= nil then
			if UserInputService:IsMouseButtonPressed(mouse) then
				return true
			end
		else
			local key = keys()[name]
			if key ~= nil and UserInputService:IsKeyDown(key) then
				return true
			end
		end
	end
	return false
end

function KeyBinds.InputOverrides(): { [string]: InputOverride }?
	local now = current()
	local out: { [string]: InputOverride }? = nil
	for _, row in rows do
		if row.Source == "Input" and not sameList(now[row.Id], today[row.Id]) then
			local entry: InputOverride = { Keys = {}, MouseButtons = {} }
			for _, name in now[row.Id] do
				local mouse = MOUSE[name]
				if mouse ~= nil then
					table.insert(entry.MouseButtons, mouse)
				else
					table.insert(entry.Keys, keys()[name])
				end
			end
			local map = out or {}
			map[row.Id] = entry
			out = map
		end
	end
	return out
end

function KeyBinds.GlyphInputs(action: string): { EnumItem }?
	local row = byId[action]
	if row == nil or row.Source ~= "Input" then
		return nil
	end
	local list = current()[action]
	if sameList(list, today[action]) then
		return nil
	end
	local inputs: { EnumItem } = {}
	for _, name in list do
		local input = KeyBinds.InputOf(name)
		if input ~= nil then
			table.insert(inputs, input)
		end
	end
	return inputs
end

return KeyBinds
