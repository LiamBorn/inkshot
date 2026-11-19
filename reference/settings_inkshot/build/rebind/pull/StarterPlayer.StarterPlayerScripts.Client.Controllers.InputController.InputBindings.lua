--!strict
--[[
	InputBindings — the pure mapping layer: raw Roblox inputs (UserInputType + KeyCode) to abstract,
	device-independent actions, built once from Config/InputConfig. No state, no side effects.
	Wave H (Chat 32): an input may drive several actions when no context enables two of them (1 / 2 / 3
	are weapon slots in Gameplay and Super Jump targets on the map; checked when the module loads):
	ResolveAll returns every action of an input (Resolve keeps returning the first). An action follows
	the ContextRules entry of its Group (Slot1..3 / SlotNext / SlotPrevious: "Slot").
	(2026-10-07) ActionInfo.ToggleOn: the devices whose presses toggle a Hold action (InputConfig; Zoom).
	(2026-10-14, GameplayNew) InputConfig KeyGroups: a key that drives its action only where another ContextRules key is
	on too (InputGate; 4 = the Special where the weapon slots are on), so the load check uses that key there (4 is
	Super Jump pin 4's on the held map). LongPress actions (Emote) may share a pad button with one plain action that a
	context also enables (Inspect on d-pad down): InputProcessor tells a hold from a tap.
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

-- `group`: the ContextRules key the action uses on this input (its own, or the key's KeyGroups gate); `pad`: a pad button
local function claim(map: { [any]: { string } }, input: any, action: string, group: string?, pad: boolean?)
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
			return
		end
		local both = overlapping(here[existing] or groups[existing], mine)
		if both ~= nil and not (pad == true and sharesByHold(existing, action)) then
			error(string.format("InputConfig: %s is bound to both %s and %s (both enabled in %s)", tostring(input), existing, action, both), 0)
		end
	end
	here[action] = mine
	table.insert(list, action)
end

for _, spec in InputConfig.Actions do
	groups[spec.Name] = groupOf(spec)
	if spec.LongPress ~= nil then
		longPress[spec.Name] = spec.LongPress
	end
end

for _, spec in InputConfig.Actions do
	local name = spec.Name
	local casInputs: { CasInput } = {}
	local keyGroups = spec.KeyGroups -- (2026-10-14, GameplayNew)
	for _, key in spec.Keys do
		-- (2026-10-14, GameplayNew) a gated key (KeyGroups) is checked against its gate's contexts
		local gate = if keyGroups ~= nil then keyGroups[key] else nil
		if gate ~= nil then
			if (InputConfig.Contexts.Gameplay :: any)[gate] == nil then
				error(string.format("InputConfig: %s's KeyGroups names an unknown ContextRules key %s", name, tostring(gate)), 0)
			end
			local gates = keyGates[key]
			if gates == nil then
				gates = {}
				keyGates[key] = gates
			end
			gates[name] = gate
		end
		claim(keyActions, key, name, gate)
		table.insert(casInputs, key)
	end
	for _, mouseButton in spec.MouseButtons do
		claim(mouseActions, mouseButton, name)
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
	}
end

for _, spec in InputConfig.MoveKeys do
	local taken = keyActions[spec.Key]
	if taken ~= nil then
		error(string.format("InputConfig: %s is bound to both Move and %s", tostring(spec.Key), taken[1]), 0)
	end
	moveKeys[spec.Key] = Vector2.new(spec.X, spec.Y)
	table.insert(moveCasInputs, spec.Key)
end

local NO_ACTIONS: { string } = table.freeze({})

-- Button actions in event order (CONTRACTS §7 minus the continuous Move and Look).
InputBindings.Actions = table.freeze(table.clone(actionNames))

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
