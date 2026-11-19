--!strict
--[[
	InputBindings — the pure mapping layer: raw Roblox inputs (UserInputType + KeyCode) to abstract,
	device-independent actions, built once from Config/InputConfig. No state, no side effects.
	Wave H (Chat 32): an input may drive several actions when no context enables two of them (1 / 2 / 3
	are weapon slots in Gameplay and Super Jump targets on the map; checked when the module loads):
	ResolveAll returns every action of an input (Resolve keeps returning the first). An action follows
	the ContextRules entry of its Group (Slot1..3 / SlotNext / SlotPrevious: "Slot").
	(2026-10-07) ActionInfo.ToggleOn: the devices whose presses toggle a Hold action (InputConfig; Zoom).
	(2026-10-16, Teleporting D2) ActionInfo.TapLatch: a key / pad press shorter than this latches the action (Map).
	(2026-10-14, GameplayNew) InputConfig KeyGroups: a key that drives its action only where another ContextRules key is
	on too (InputGate; 4 = the Special where the weapon slots are on), so the load check uses that key there (4 is
	Super Jump pin 4's on the held map). LongPress actions (Emote) may share a pad button with one plain action that a
	context also enables (Inspect on d-pad down): InputProcessor tells a hold from a tap.
	(2026-10-15, key rebinding; reference/settings_inkshot/build/rebind/CHANGES.md) Rebuild(overrides) builds the maps
	again with actions' keyboard keys and mouse buttons replaced (Shared/Input/KeyBinds.InputOverrides; pad buttons and
	triggers stay). The shipped bindings are still checked strictly when the module loads (a clash errors); overrides are
	checked softly: an input that would clash is left out (Rebuild returns them), a movement key is never taken, and a key
	the held map's Super Jump pins use (1-9, 0) drives the action only where the weapon slots are on (the KeyGroups "Slot"
	gate 4 has for the Special). Rebuild(nil) restores the shipped maps. KeysFor(action): its keyboard keys and mouse
	buttons now (InputController rebinds ContextActionService from GetInfo(action).CasInputs after a Rebuild).
	Owner: Chat 02 (private helper of InputController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)

export type ActionKind = "Hold" | "Press"
export type Device = "KeyboardMouse" | "Gamepad" | "Touch"
export type Context = "Gameplay" | "Menu" | "Map" | "Disabled"
export type TriggerSide = "Left" | "Right"
export type ResolveKind = "Action" | "Move"
export type CasInput = Enum.KeyCode | Enum.UserInputType

export type ActionInfo = {
	Name: string,
	Kind: ActionKind,
	SuperJumpIndex: number?, -- (2026-10-11) 1..9 for SuperJump1..SuperJump9 (teammate pins), 0 for SuperJump0 (the base)
	Trigger: TriggerSide?, -- analog trigger bound to this action
	CasInputs: { CasInput }, -- everything ContextActionService binds for it
	SlotIndex: number?, -- wave H: 1..3 for Slot1..Slot3
	SlotDelta: number?, -- wave H: +1 SlotNext, -1 SlotPrevious
	Group: string, -- the ContextRules key the action follows (its name unless InputConfig sets Group)
	ToggleOn: { Gamepad: boolean?, Touch: boolean? }?, -- (2026-10-07) pad / touch presses toggle it (Zoom)
	LongPress: number?, -- (2026-10-14, GameplayNew) seconds its pad buttons must be held (Emote)
	TapLatch: number?, -- (2026-10-16, Teleporting D2) a shorter key / pad press latches it, a longer one peeks (Map)
}

local InputBindings = {}

local actionNames: { string } = {}
local actionInfo: { [string]: ActionInfo } = {}
local keyActions: { [Enum.KeyCode]: { string } } = {}
local mouseActions: { [Enum.UserInputType]: { string } } = {}
local buttonActions: { [Enum.KeyCode]: { string } } = {}
local moveKeys: { [Enum.KeyCode]: Vector2 } = {}
local moveCasInputs: { CasInput } = {}
local triggerActions: { [string]: string } = {}
-- (2026-10-14, GameplayNew) per input map and input: the ContextRules key each claiming action uses there
local claimGroups: { [any]: { [any]: { [string]: string } } } = {}
-- (2026-10-14, GameplayNew) InputConfig KeyGroups: key -> action -> the extra ContextRules key that gates it
local keyGates: { [Enum.KeyCode]: { [string]: string } } = {}
local longPress: { [string]: number } = {}

local GAMEPAD_TYPES: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.Gamepad1] = true,
	[Enum.UserInputType.Gamepad2] = true,
	[Enum.UserInputType.Gamepad3] = true,
	[Enum.UserInputType.Gamepad4] = true,
	[Enum.UserInputType.Gamepad5] = true,
	[Enum.UserInputType.Gamepad6] = true,
	[Enum.UserInputType.Gamepad7] = true,
	[Enum.UserInputType.Gamepad8] = true,
}

local KEYBOARD_MOUSE_TYPES: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.Keyboard] = true,
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.MouseButton2] = true,
	[Enum.UserInputType.MouseButton3] = true,
	[Enum.UserInputType.MouseMovement] = true,
	[Enum.UserInputType.MouseWheel] = true,
}

-- The ContextRules key of an action spec: SuperJump targets share "SuperJump", others their Group or name.
local function groupOf(spec: InputConfig.ActionBinding): string
	if spec.SuperJumpIndex ~= nil then
		return "SuperJump"
	end
	return spec.Group or spec.Name
end

-- Whether some context enables both groups (two such actions may not share an input).
local function overlapping(groupA: string, groupB: string): string?
	for contextName, rules in InputConfig.Contexts do
		if (rules :: any)[groupA] == true and (rules :: any)[groupB] == true then
			return contextName
		end
	end
	return nil
end

local groups: { [string]: string } = {}

-- (2026-10-14, GameplayNew) a pad button may drive a LongPress action and a plain one in one context (held vs tapped)
local function sharesByHold(a: string, b: string): boolean
	return (longPress[a] ~= nil) ~= (longPress[b] ~= nil)
end

-- (2026-10-15, key rebinding) true while Rebuild lays overrides over the shipped bindings: a clash leaves the input out
local softClaims = false

-- `group`: the ContextRules key the action uses on this input (its own, or the key's KeyGroups gate); `pad`: a pad button.
-- (2026-10-15, key rebinding) Returns whether the action got the input (false: a clash while softClaims).
local function claim(map: { [any]: { string } }, input: any, action: string, group: string?, pad: boolean?): boolean
	local list = map[input]
	if list == nil then
		list = {}
		map[input] = list
	end
	local byInput = claimGroups[map]
	if byInput == nil then
		byInput = {}
		claimGroups[map] = byInput
	end
	local here = byInput[input]
	if here == nil then
		here = {}
		byInput[input] = here
	end
	local mine = group or groups[action]
	for _, existing in list do
		if existing == action then
			return true
		end
		local both = overlapping(here[existing] or groups[existing], mine)
		if both ~= nil and not (pad == true and sharesByHold(existing, action)) then
			if softClaims then
				return false -- (2026-10-15, key rebinding) an override's clash: left out
			end
			error(string.format("InputConfig: %s is bound to both %s and %s (both enabled in %s)", tostring(input), existing, action, both), 0)
		end
	end
	here[action] = mine
	table.insert(list, action)
	return true
end

for _, spec in InputConfig.Actions do
	groups[spec.Name] = groupOf(spec)
	if spec.LongPress ~= nil then
		longPress[spec.Name] = spec.LongPress
	end
end

-- (2026-10-15, key rebinding) the held map's Super Jump keys (1-9, 0) and the movement keys
local superJumpKeys: { [Enum.KeyCode]: boolean } = {}
for _, spec in InputConfig.Actions do
	if spec.SuperJumpIndex ~= nil then
		for _, key in spec.Keys do
			superJumpKeys[key] = true
		end
	end
end
local moveKeySet: { [Enum.KeyCode]: boolean } = {}
for _, spec in InputConfig.MoveKeys do
	moveKeySet[spec.Key] = true
end
-- the gate an override's Super Jump key gets: on where the weapon slots are (Gameplay), off on the held map
local OVERRIDE_GATE = "Slot"

-- (2026-10-15, key rebinding) an action's rebound keyboard keys and mouse buttons (Shared/Input/KeyBinds.InputOverrides)
export type Override = { Keys: { Enum.KeyCode }, MouseButtons: { Enum.UserInputType } }

--[[
	(2026-10-15, key rebinding) Builds every map from InputConfig (once at load, again on Rebuild), `overrides` replacing
	actions' keys and mouse buttons. Returns the override inputs left out ("Action:Input").
]]
local function build(overrides: { [string]: Override }?): { string }
	table.clear(actionNames)
	table.clear(actionInfo)
	table.clear(keyActions)
	table.clear(mouseActions)
	table.clear(buttonActions)
	table.clear(moveKeys)
	table.clear(moveCasInputs)
	table.clear(triggerActions)
	table.clear(claimGroups)
	table.clear(keyGates)
	local dropped: { string } = {}
	softClaims = overrides ~= nil
	for _, spec in InputConfig.Actions do
		local name = spec.Name
		local casInputs: { CasInput } = {}
		local override = if overrides ~= nil then overrides[name] else nil
		local keys: { Enum.KeyCode } = if override ~= nil then override.Keys else spec.Keys
		local mouseButtons: { Enum.UserInputType } = if override ~= nil then override.MouseButtons else spec.MouseButtons
		local keyGroups = spec.KeyGroups -- (2026-10-14, GameplayNew)
		for _, key in keys do
			-- (2026-10-14, GameplayNew) a gated key (KeyGroups) is checked against its gate's contexts
			local gate = if keyGroups ~= nil then keyGroups[key] else nil
			if override ~= nil then
				-- (2026-10-15, key rebinding) never a movement key; a Super Jump key drives it where the slots are on only
				if moveKeySet[key] then
					table.insert(dropped, name .. ":" .. key.Name)
					continue
				end
				if gate == nil and superJumpKeys[key] and groups[name] ~= OVERRIDE_GATE and groups[name] ~= "SuperJump" then
					gate = OVERRIDE_GATE
				end
			end
			if gate ~= nil and (InputConfig.Contexts.Gameplay :: any)[gate] == nil then
				error(string.format("InputConfig: %s's KeyGroups names an unknown ContextRules key %s", name, tostring(gate)), 0)
			end
			if not claim(keyActions, key, name, gate) then
				table.insert(dropped, name .. ":" .. key.Name)
				continue
			end
			if gate ~= nil then
				local gates = keyGates[key]
				if gates == nil then
					gates = {}
					keyGates[key] = gates
				end
				gates[name] = gate
			end
			table.insert(casInputs, key)
		end
		for _, mouseButton in mouseButtons do
			if not claim(mouseActions, mouseButton, name) then
				table.insert(dropped, name .. ":" .. mouseButton.Name)
				continue
			end
			table.insert(casInputs, mouseButton)
		end
		for _, button in spec.Buttons do
			claim(buttonActions, button, name, nil, true)
			table.insert(casInputs, button)
		end
		local trigger: TriggerSide? = spec.Trigger :: TriggerSide?
		if trigger ~= nil then
			local existing = triggerActions[trigger]
			if existing ~= nil and existing ~= name then
				error(string.format("InputConfig: trigger %s is bound to both %s and %s", trigger, existing, name), 0)
			end
			triggerActions[trigger] = name
		end
		table.insert(actionNames, name)
		actionInfo[name] = {
			Name = name,
			Kind = spec.Kind,
			SuperJumpIndex = spec.SuperJumpIndex,
			Trigger = trigger,
			CasInputs = casInputs,
			SlotIndex = spec.SlotIndex,
			SlotDelta = spec.SlotDelta,
			Group = groups[name],
			ToggleOn = spec.ToggleOn,
			LongPress = spec.LongPress, -- (2026-10-14, GameplayNew)
			TapLatch = spec.TapLatch, -- (2026-10-16, Teleporting D2)
		}
	end
	softClaims = false

	for _, spec in InputConfig.MoveKeys do
		local taken = keyActions[spec.Key]
		if taken ~= nil then
			error(string.format("InputConfig: %s is bound to both Move and %s", tostring(spec.Key), taken[1]), 0)
		end
		moveKeys[spec.Key] = Vector2.new(spec.X, spec.Y)
		table.insert(moveCasInputs, spec.Key)
	end
	return dropped
end

build(nil)

local NO_ACTIONS: { string } = table.freeze({})

-- Button actions in event order (CONTRACTS §7 minus the continuous Move and Look).
InputBindings.Actions = table.freeze(table.clone(actionNames))

--[[
	(2026-10-15, key rebinding) Builds the maps again with `overrides` ({ [action] = { Keys, MouseButtons } }: those
	actions' keyboard keys and mouse buttons; nil = the shipped bindings). Soft: an override input that would clash is left
	out and returned ("Action:Input"). Actions, contexts, pad buttons and triggers never change. The caller rebinds
	ContextActionService (InputController) and lets go of held inputs first.
]]
function InputBindings.Rebuild(overrides: { [string]: Override }?): { string }
	local ok, result = pcall(build, overrides)
	softClaims = false
	if ok then
		return result
	end
	build(nil) -- unexpected: back to the shipped bindings (they loaded, so this can't fail)
	return { "error: " .. tostring(result) }
end

-- (2026-10-15, key rebinding) `action`'s keyboard keys and mouse buttons now (empty for an unknown action).
function InputBindings.KeysFor(action: string): { CasInput }
	local list: { CasInput } = {}
	local info = actionInfo[action]
	if info ~= nil then
		for _, input in info.CasInputs do
			local item = input :: EnumItem
			if item.EnumType == Enum.UserInputType or item.Value < 1000 then
				table.insert(list, input)
			end
		end
	end
	return list
end

function InputBindings.IsAction(name: any): boolean
	return type(name) == "string" and actionInfo[name] ~= nil
end

function InputBindings.IsContext(name: any): boolean
	return type(name) == "string" and InputConfig.Contexts[name] ~= nil
end

function InputBindings.GetInfo(action: string): ActionInfo
	local info = actionInfo[action]
	if info == nil then
		error(string.format("InputBindings: unknown action %s", tostring(action)), 2)
	end
	return info
end

function InputBindings.IsGamepad(inputType: Enum.UserInputType): boolean
	return GAMEPAD_TYPES[inputType] == true
end

-- The device that produced an input, or nil for inputs that say nothing about the device.
function InputBindings.DeviceOf(inputType: Enum.UserInputType): Device?
	if KEYBOARD_MOUSE_TYPES[inputType] then
		return "KeyboardMouse"
	elseif GAMEPAD_TYPES[inputType] then
		return "Gamepad"
	elseif inputType == Enum.UserInputType.Touch then
		return "Touch"
	end
	return nil
end

--[[
	Maps one digital input to ("Action", actionName, nil) or ("Move", nil, direction), or nil when the
	input is not bound. Gamepad inputs from any Gamepad1..8 slot map identically.
]]
function InputBindings.Resolve(inputType: Enum.UserInputType, keyCode: Enum.KeyCode): (ResolveKind?, string?, Vector2?)
	if inputType == Enum.UserInputType.Keyboard then
		local direction: Vector2? = moveKeys[keyCode]
		if direction ~= nil then
			return "Move", nil, direction
		end
	end
	local actions = InputBindings.ResolveAll(inputType, keyCode)
	if #actions > 0 then
		return "Action", actions[1], nil
	end
	return nil, nil, nil
end

-- Every action a digital input drives (wave H: 1 / 2 / 3 drive a weapon slot and a Super Jump target).
function InputBindings.ResolveAll(inputType: Enum.UserInputType, keyCode: Enum.KeyCode): { string }
	local list: { string }?
	if inputType == Enum.UserInputType.Keyboard then
		list = keyActions[keyCode]
	elseif GAMEPAD_TYPES[inputType] then
		list = buttonActions[keyCode]
	else
		list = mouseActions[inputType]
	end
	return list or NO_ACTIONS
end

-- A stable id for one physical source, so the same key pressed twice (auto-repeat) is ignored and
-- an action held by two sources (W and Up, mouse and trigger) stays down until both are released.
function InputBindings.SourceId(inputType: Enum.UserInputType, keyCode: Enum.KeyCode): string
	if inputType == Enum.UserInputType.Keyboard then
		return "Key." .. keyCode.Name
	elseif GAMEPAD_TYPES[inputType] then
		return "Pad." .. keyCode.Name
	end
	return "Mouse." .. inputType.Name
end

function InputBindings.TriggerSource(side: TriggerSide): string
	return "Trigger." .. side
end

function InputBindings.TriggerAction(side: TriggerSide): string?
	return triggerActions[side]
end

-- Whether `action` ("Move", "Look" or a button action) is active in `context`.
function InputBindings.IsEnabled(context: Context, action: string): boolean
	local rules: InputConfig.ContextRules? = InputConfig.Contexts[context]
	if rules == nil then
		return false
	end
	local info = actionInfo[action]
	if info ~= nil then
		return (rules :: any)[info.Group] == true
	end
	return (rules :: any)[action] == true
end

-- (2026-10-14, GameplayNew) Whether ContextRules key `group` is on in `context` (an InputGate).
function InputBindings.IsGroupEnabled(context: Context, group: string): boolean
	local rules: InputConfig.ContextRules? = InputConfig.Contexts[context]
	return rules ~= nil and (rules :: any)[group] == true
end

-- (2026-10-14, GameplayNew) The extra ContextRules key that must be on for this input to drive `action` (InputConfig
-- KeyGroups: key 4 drives the Special only where the weapon slots are on), or nil.
function InputBindings.InputGate(inputType: Enum.UserInputType, keyCode: Enum.KeyCode, action: string): string?
	if inputType ~= Enum.UserInputType.Keyboard then
		return nil
	end
	local gates = keyGates[keyCode]
	return if gates ~= nil then gates[action] else nil
end

function InputBindings.GetMoveCasInputs(): { CasInput }
	return table.clone(moveCasInputs)
end

function InputBindings.GetSinkOnlyInputs(): { CasInput }
	local list: { CasInput } = {}
	for _, button in InputConfig.SinkOnlyButtons do
		table.insert(list, button)
	end
	return list
end

function InputBindings.IsPassThrough(action: string): boolean
	return InputConfig.PassThroughActions[action] == true
end

return InputBindings
