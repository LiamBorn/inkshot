--!strict
--[[
	InputProcessor — the device-independent input state machine. Pure: it never touches Roblox
	services; raw inputs and the clock are passed in. InputController feeds it real InputObjects,
	Tests/InputCamera/InputProcessor.spec feeds it simulated keyboard/mouse, gamepad and touch input
	and checks that every device produces the same abstract actions.

	Model
	* Every button action tracks the set of physical sources holding it (keys, mouse buttons, pad
	  buttons, analog triggers past their threshold, the virtual touch source). The action is logically
	  down while any source holds it AND the action is enabled in the effective context.
	* "Hold" actions report Pressed and Released. "Press" actions (Jump, Special, Super Jump) report
	  Pressed on real presses only: a context change never re-presses them.
	* Holding Map in Gameplay makes the effective context "Map" (INKWAVE: the map blocks fire, sub and
	  look; Super Jump targets exist only there). When a context change re-enables a Hold action whose
	  input is still held, it is pressed again (INKWAVE reads the raw state every frame).
	* LastPress is stamped on every logical press, which is what "most recent press wins" (fire vs
	  squid, INKWAVE actor.js:252-255) compares. ToggleSquid turns Squid into a toggle; disabling the
	  action (menus) clears the toggle.
	* Look deltas accumulate in radians with sensitivity/invert applied, in the camera convention:
	  yaw is a rotation about +Y (positive turns left), pitch positive looks up.
	* Wave H (Chat 32): an input that drives several actions sets a source on each (InputBindings
	  .ResolveAll; only the one enabled in the context presses); HandleWheel turns mouse wheel notches into
	  SlotPrevious / SlotNext presses.
	* (Chat 39) IsPhysicalPress(action): whether the last logical press came from an input event (a key,
	  button, trigger, wheel notch or virtual touch press) rather than from a context / lock change
	  re-pressing a Hold action whose input was still held (e.g. E held in the lobby when a deploy switches
	  Menu -> Gameplay). Consumers that must not act on a re-press (the Ink RPG utility's slot pick) check it.
	* (2026-10-07) Toggle sources: a Hold action with InputConfig ToggleOn (Zoom) is TOGGLED by presses of its
	  pad buttons (ToggleOn.Gamepad) and of the virtual touch source (ToggleOn.Touch): each press flips its
	  latch, releases do nothing. Keyboard / mouse sources still hold, and a hold press clears the latch (so a
	  right-click after a stick-click zoom holds, then releases). The action is down while held OR latched;
	  disabling it (menus, the map, locked phases) or ReleaseAll clears the latch, and Unlatch(action) clears it
	  on request (WeaponController: squid form, a splat, a weapon switch).
	* (2026-10-14, GameplayNew) Long presses: a pad button shared by a LongPress action and a plain one, both enabled
	  (d-pad down: Emote / Inspect), presses neither at once. Held LongPress seconds (Tick), it presses the LongPress
	  action (released with the button); released sooner, it is a tap of the plain one (press and release then). Its
	  other actions (SuperJump0) take it as usual. Gated keys (InputBindings.InputGate: 4 = the Special) take their
	  action only when the gate is on at the press. SetSuppressed(action) turns an action off like a context would
	  (InputController: Fire while Left Alt frees the cursor).
	* (2026-10-15, InkShot Settings ToggleAim; reference/settings_inkshot/build/zoom) settings.ToggleAim (optional, nil =
	  off) makes the mouse buttons and keys of Zoom (AIM_ACTION) toggle sources too, like its pad button and the touch
	  source: a right click zooms in, the next one zooms out. A press held since before it was turned on still ends as
	  the hold it began as; switching it on or off ends a toggled zoom.
	* (2026-10-16, InkShot Teleporting D2; reference/teleport_inkshot/PLAN.md §7) TapLatch actions (InputConfig: Map): a
	  key / pad button press shorter than TapLatch seconds latches the action on (still down after the release), a
	  longer hold is a peek (the release ends it), and a press while it is latched ends it at once (that press is then
	  ignored until it lifts). The virtual touch source is not one (the touch MAP target toggles it itself). A latched
	  Map keeps the effective context "Map"; disabling the action (menus, locked phases), ReleaseAll and Unlatch clear
	  the latch.
	* (2026-10-18, lobby camera; reference/lobby_camera) Menu look: SetMenuLook(true) gives the Menu context the
	  Gameplay look (mouse deltas, the right stick, touch drags, same sensitivity and invert) and nothing else: the
	  walkable lobby turns the match camera with it while its menu stays in Menu (the mouse stays free there: its drags
	  arrive through AddMouseDelta). IsMenuLook() = on while the effective context is Menu.
	* (2026-11-03, mobile gameplay; reference/mobile_gameplay/CHANGES.md, user: "Fix the Gameplay when a user tries to play
	  on Mobile", a phone recording where the touch controls showed for one frame per tap and the HUD snapped back to the
	  PC layout) Hardware-aware device switching (InputConfig.Touch.DeviceGuard): SetHardware({ Mouse, Keyboard }) says
	  what the device has (InputController: UserInputService MouseEnabled / KeyboardEnabled; default both, i.e. the old
	  rules). Mouse input (movement, buttons, wheel, AddMouseDelta) never makes keyboard/mouse the device on hardware
	  without a mouse, and AddMouseDelta is no look there either: a phone's emulated mouse moves with every touch and with
	  Gameplay's centre lock, which is what flipped the device back each frame. Keyboard input never switches on hardware
	  without a keyboard. With a mouse (a touch laptop, a tablet with a trackpad), mouse input within
	  InputConfig.Touch.MouseEchoSeconds of touch activity while Touch is the device is the touch's echo: no switch, no
	  look. Touch activity is NoteDeviceActivity(Touch, _, now) (the stamp needs `now`; callers without it get the old
	  rules). GetHardware() returns what SetHardware set. SetHudAction(action, down, now): a HUD button's hold of an
	  action from its own "Hud" source, the device unchanged (InputController:TapAction: the Ink Grenade icon, which
	  used to fire the signals around the processor, so the grenade's aim, re-checked against IsDown, never threw).
	* (2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems/CHANGES.md) settings.ControllerDeadzone
	  (optional; nil = InputConfig's LookDeadZone) is the right stick's inner dead zone (Processor.lookDeadZone), and
	  settings.ScrollWheelEquip = false stops HandleWheel: the mouse wheel no longer cycles the slots (nil / true: it does).
	Owner: Chat 02 (private helper of InputController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local InputBindings = require(script.Parent.InputBindings)
local InputMath = require(script.Parent.InputMath)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)

type Device = InputBindings.Device
type Context = InputBindings.Context
type TriggerSide = InputBindings.TriggerSide
type ActionKind = InputBindings.ActionKind

export type Callbacks = {
	OnAction: (action: string, pressed: boolean) -> (),
	OnDevice: (device: Device) -> (),
	OnMove: (vector: Vector2) -> (),
}

-- (2026-11-03, mobile gameplay) what the device's hardware has (InputController: UserInputService MouseEnabled /
-- KeyboardEnabled). Without SetHardware both are true: every input switches the device as before.
export type Hardware = { Mouse: boolean, Keyboard: boolean }

export type ProcessorSettings = {
	MouseSensitivity: number,
	GamepadSensitivity: number,
	TouchSensitivity: number,
	InvertY: boolean,
	ToggleSquid: boolean,
	ToggleAim: boolean?, -- (2026-10-15, InkShot Settings) mouse / keyboard presses toggle Zoom (nil = they hold it)
	ControllerDeadzone: number?, -- (2026-11-18, NewInkShot Settings) the look stick's inner dead zone (nil = LookDeadZone)
	ScrollWheelEquip: boolean?, -- (2026-11-18) false = the mouse wheel never cycles the slots (nil = it does)
}

type ActionState = {
	Name: string,
	Kind: ActionKind,
	Sources: { [string]: boolean },
	SourceCount: number,
	Toggled: boolean,
	Down: boolean,
	LastPress: number,
	LastPressPhysical: boolean, -- (Chat 39) the last press came from an input event, not a re-press
	Consumed: number,
	Latched: boolean, -- (2026-10-07) toggled on by a ToggleOn source (pad / touch)
	LatchSources: { [string]: boolean }, -- ToggleOn sources held right now (auto-repeat / duplicate guard)
	TapAt: number?, -- (2026-10-16) when the TapLatch press holding the action began (nil: it can't latch)
}

-- (2026-10-14, GameplayNew) a pad button held down whose LongPress action / tap action is not decided yet (or Fired)
type PendingPress = { Hold: string, Tap: string, At: number, Fired: boolean }

type ProcessorFields = {
	_callbacks: Callbacks,
	_actions: { [string]: ActionState },
	_context: Context,
	_effective: Context,
	_locked: boolean,
	_device: Device,
	_settings: ProcessorSettings,
	_moveKeys: { [string]: Vector2 },
	_leftStick: Vector2,
	_rightStick: Vector2,
	_triggers: { [string]: number },
	_virtualMove: Vector2,
	_move: Vector2,
	_padLook: Vector2,
	_edgeTimer: number,
	_lookYaw: number,
	_lookPitch: number,
	_menuLook: boolean, -- (2026-10-18, lobby camera) SetMenuLook: the Menu context gets the Gameplay look
	_lookFromMouse: boolean, -- (audit 2026-11-13, cg#51) mouse movement fed the look since the last ConsumeLookDelta
	_suppressed: { [string]: boolean }, -- (2026-10-14, GameplayNew) actions SetSuppressed turned off
	_pending: { [string]: PendingPress }, -- (2026-10-14, GameplayNew) long-press buttons held, by source
	_hardware: Hardware, -- (2026-11-03, mobile gameplay) SetHardware: a mouse / keyboard exists
	_touchAt: number, -- (2026-11-03) the `now` of the last touch activity (NoteDeviceActivity(Touch)), -math.huge: none
}

local GAMEPAD = InputConfig.Gamepad
local SETTINGS = SettingsConfig.Fields
local VIRTUAL_SOURCE = "Virtual"
local HUD_SOURCE = "Hud" -- (2026-11-03, mobile gameplay) SetHudAction: a HUD button's press, device unchanged
local TOGGLEABLE_ACTION = "Squid"
local AIM_ACTION = "Zoom" -- (2026-10-15) the action settings.ToggleAim lets mouse / keyboard presses toggle
local MAP_ACTION = "Map"
local MOVE_EPSILON = 1e-4
-- Sources delivered through ContextActionService bindings (cleared when CAS cancels a binding).
local BUTTON_SOURCE_PREFIXES = { "Key.", "Pad.", "Mouse." }

local Processor = {}
Processor.__index = Processor

export type InputProcessor = typeof(setmetatable({} :: ProcessorFields, Processor))

local function isFiniteNumber(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

local function isButtonSource(sourceId: string): boolean
	for _, prefix in BUTTON_SOURCE_PREFIXES do
		if string.sub(sourceId, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

local function isToggle(self: InputProcessor, action: string): boolean
	return action == TOGGLEABLE_ACTION and self._settings.ToggleSquid
end

-- (2026-10-15) A key or a mouse button (Toggle Aim's sources).
local function isKeyboardMouseSource(sourceId: string): boolean
	return string.sub(sourceId, 1, 4) == "Key." or string.sub(sourceId, 1, 6) == "Mouse."
end

-- (2026-10-07) A source whose presses toggle `state`'s action (InputConfig ToggleOn: pad buttons, the virtual
-- touch source) instead of holding it. (2026-10-15) With settings.ToggleAim, Zoom's mouse buttons and keys too.
local function isLatchSource(self: InputProcessor, state: ActionState, sourceId: string): boolean
	if state.Name == AIM_ACTION and self._settings.ToggleAim == true and isKeyboardMouseSource(sourceId) then
		return true
	end
	local toggleOn = InputBindings.GetInfo(state.Name).ToggleOn
	if toggleOn == nil then
		return false
	end
	if sourceId == VIRTUAL_SOURCE then
		return toggleOn.Touch == true
	end
	return toggleOn.Gamepad == true and string.sub(sourceId, 1, 4) == "Pad."
end

-- (2026-10-16, Teleporting D2) The seconds a key / pad button press of `state`'s action must stay under to latch it
-- (InputConfig TapLatch: Map); nil for every other action and for the virtual touch source.
local function tapLatchOf(state: ActionState, sourceId: string): number?
	if not isButtonSource(sourceId) then
		return nil
	end
	return InputBindings.GetInfo(state.Name).TapLatch
end

local function computeEffective(self: InputProcessor): Context
	local context: Context = self._context
	if self._locked and (context == "Gameplay" or context == "Map") then
		return "Disabled" :: Context -- match phase locks gameplay input (menus still work)
	end
	local map = self._actions[MAP_ACTION]
	if context == "Gameplay" and (map.SourceCount > 0 or map.Latched) then -- (2026-10-16) held, or latched by a tap
		return "Map" :: Context
	end
	return context
end

local function setDevice(self: InputProcessor, device: Device?)
	if device ~= nil and device ~= self._device then
		self._device = device
		self._callbacks.OnDevice(device)
	end
end

-- (2026-11-03, mobile gameplay) the mouse's input types (InputBindings' keyboard/mouse types minus Keyboard)
local MOUSE_TYPES: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.MouseButton2] = true,
	[Enum.UserInputType.MouseButton3] = true,
	[Enum.UserInputType.MouseMovement] = true,
	[Enum.UserInputType.MouseWheel] = true,
}

-- (2026-11-03) Mouse input this soon after touch activity, while Touch is the device, is the touch's echo (a touch
-- laptop / a tablet with a trackpad moves its mouse with the finger). Needs `now` (nil: never an echo, the old rules).
local function isTouchEcho(self: InputProcessor, now: number?): boolean
	return InputConfig.Touch.DeviceGuard == true
		and self._device == "Touch"
		and now ~= nil
		and now - self._touchAt < InputConfig.Touch.MouseEchoSeconds
end

-- (2026-11-03) Whether a mouse input may count (switch the device to keyboard/mouse, or turn the camera): never without a
-- mouse (a phone's emulated mouse), never as a touch's echo. With the guard off (InputConfig.Touch.DeviceGuard false)
-- always, as before.
local function mouseCounts(self: InputProcessor, now: number?): boolean
	if InputConfig.Touch.DeviceGuard ~= true then
		return true
	end
	return self._hardware.Mouse and not isTouchEcho(self, now)
end

-- (2026-11-03) The device a keyboard / mouse / pad / touch input makes active, or nil when it says nothing (or must not
-- switch: a mouse input that does not count, a key on hardware without a keyboard).
local function deviceFor(self: InputProcessor, inputType: Enum.UserInputType, now: number?): Device?
	local device: Device? = InputBindings.DeviceOf(inputType) :: Device?
	if device ~= "KeyboardMouse" or InputConfig.Touch.DeviceGuard ~= true then
		return device
	end
	if MOUSE_TYPES[inputType] then
		return if mouseCounts(self, now) then device else nil
	end
	return if self._hardware.Keyboard then device else nil
end

local function recomputeAction(self: InputProcessor, state: ActionState, now: number, allowPress: boolean)
	local enabled = InputBindings.IsEnabled(self._effective, state.Name) and not self._suppressed[state.Name]
	local toggle = isToggle(self, state.Name)
	if toggle and not enabled then
		state.Toggled = false
	end
	if not enabled then
		state.Latched = false
	end
	local want = enabled and ((if toggle then state.Toggled else state.SourceCount > 0) or state.Latched)
	if want and not state.Down then
		if state.Kind == "Press" and not allowPress then
			return
		end
		state.Down = true
		state.LastPress = now
		state.LastPressPhysical = allowPress -- false: a context / lock change re-pressed a held Hold action
		self._callbacks.OnAction(state.Name, true)
	elseif not want and state.Down then
		state.Down = false
		self._callbacks.OnAction(state.Name, false)
	end
end

local function recomputeMove(self: InputProcessor)
	local right, left, forward, back = false, false, false, false
	for _, direction in self._moveKeys do
		if direction.X > 0 then
			right = true
		elseif direction.X < 0 then
			left = true
		end
		if direction.Y > 0 then
			forward = true
		elseif direction.Y < 0 then
			back = true
		end
	end
	local total = InputMath.digitalMove(right, left, forward, back)
	local stick = InputMath.radialDeadZone(self._leftStick, GAMEPAD.MoveDeadZone, GAMEPAD.MoveOuterDeadZone)
	total = InputMath.clampMagnitude(total + stick + self._virtualMove, 1)
	if not InputBindings.IsEnabled(self._effective, "Move") then
		total = Vector2.zero
	end
	local previous = self._move
	if (total - previous).Magnitude > MOVE_EPSILON or (total == Vector2.zero and previous ~= Vector2.zero) then
		self._move = total
		self._callbacks.OnMove(total)
	end
end

-- Re-evaluates every action after a source or context change. The action whose source changed
-- (changedAction) is evaluated first, so causes are reported before their effects (Map pressed,
-- then Fire released). Only a physical press (allowPress) may press a Press action.
local function refresh(self: InputProcessor, now: number, changedAction: string?, allowPress: boolean)
	local effective: Context = computeEffective(self)
	local contextChanged = effective ~= self._effective
	self._effective = effective
	if changedAction ~= nil then
		recomputeAction(self, self._actions[changedAction], now, allowPress)
	end
	for _, name in InputBindings.Actions do
		if name ~= changedAction then
			recomputeAction(self, self._actions[name], now, false)
		end
	end
	if contextChanged then
		recomputeMove(self)
	end
end

local function setSource(self: InputProcessor, action: string, sourceId: string, down: boolean, now: number)
	local state = self._actions[action]
	-- (2026-10-16, Teleporting D2) TapLatch (Map): a tap latches it, a longer hold peeks, a press while latched ends it
	local tapLatch = tapLatchOf(state, sourceId)
	if tapLatch ~= nil then
		if down then
			if state.Sources[sourceId] or state.LatchSources[sourceId] then
				return -- key auto-repeat or a duplicate begin
			end
			if state.Latched and state.SourceCount == 0 then
				state.Latched = false
				state.LatchSources[sourceId] = true -- this press only closes: ignored until it lifts
				state.TapAt = nil
				refresh(self, now, action, false)
				return
			end
			if state.SourceCount == 0 then
				local enabled = InputBindings.IsEnabled(self._effective, action) and not self._suppressed[action]
				state.TapAt = if enabled then now else nil
			end
		elseif state.LatchSources[sourceId] then
			state.LatchSources[sourceId] = nil -- the closing press lifted
			return
		elseif state.Sources[sourceId] and state.SourceCount == 1 then
			local at = state.TapAt
			state.TapAt = nil
			if at ~= nil and now - at < tapLatch and state.Down then
				state.Latched = true -- a tap: the action stays down after the release
			end
		end
	end
	-- (2026-10-15) a source already holding the action (pressed before Toggle Aim was turned on) ends as a hold
	if isLatchSource(self, state, sourceId) and not state.Sources[sourceId] then
		-- (2026-10-07) a toggle source: a press flips the latch, a release only re-arms the source
		if not down then
			state.LatchSources[sourceId] = nil
			return
		end
		if state.LatchSources[sourceId] then
			return -- a duplicate begin
		end
		state.LatchSources[sourceId] = true
		if InputBindings.IsEnabled(self._effective, action) then
			state.Latched = not state.Latched
		end
		refresh(self, now, action, true)
		return
	end
	if down then
		if state.Sources[sourceId] then
			return -- key auto-repeat or a duplicate begin
		end
		state.Sources[sourceId] = true
		state.SourceCount += 1
		if state.SourceCount == 1 then
			if isToggle(self, action) and InputBindings.IsEnabled(self._effective, action) then
				state.Toggled = not state.Toggled
			end
			state.Latched = false -- (2026-10-07) a hold press takes over a toggled action
			refresh(self, now, action, true)
		end
	else
		if not state.Sources[sourceId] then
			return
		end
		state.Sources[sourceId] = nil
		state.SourceCount -= 1
		if state.SourceCount == 0 then
			refresh(self, now, action, false)
		end
	end
end

-- (2026-10-14, GameplayNew) The LongPress action and the plain action among `names` when both are on now.
local function longPressPair(self: InputProcessor, names: { string }): (string?, string?)
	local hold: string?, tap: string? = nil, nil
	for _, name in names do
		if InputBindings.IsEnabled(self._effective, name) then
			if InputBindings.GetInfo(name).LongPress ~= nil then
				hold = name
			else
				tap = name
			end
		end
	end
	if hold ~= nil and tap ~= nil then
		return hold, tap
	end
	return nil, nil
end

--[[
	(2026-10-14, GameplayNew) A pad button shared by a LongPress action and a plain one (see the header). Returns true
	when it handled the input (a pending press began, a duplicate begin, or the pending press ended).
]]
local function handleLongPress(self: InputProcessor, names: { string }, sourceId: string, down: boolean, now: number): boolean
	local pending = self._pending[sourceId]
	if not down then
		if pending == nil then
			return false
		end
		self._pending[sourceId] = nil
		if pending.Fired then
			setSource(self, pending.Hold, sourceId, false, now)
		else
			setSource(self, pending.Tap, sourceId, true, now) -- a tap: the plain action's press and release
			setSource(self, pending.Tap, sourceId, false, now)
		end
		for _, name in names do
			if name ~= pending.Hold and name ~= pending.Tap then
				setSource(self, name, sourceId, false, now)
			end
		end
		return true
	end
	if pending ~= nil then
		return true -- a duplicate begin (the button's second ContextActionService binding)
	end
	local hold, tap = longPressPair(self, names)
	if hold == nil or tap == nil then
		return false
	end
	self._pending[sourceId] = { Hold = hold, Tap = tap, At = now, Fired = false }
	for _, name in names do
		if name ~= hold and name ~= tap then
			setSource(self, name, sourceId, true, now)
		end
	end
	return true
end

-- (2026-10-14, GameplayNew) Drops the pending presses of `action` (nil: all), releasing a fired LongPress action.
local function dropPending(self: InputProcessor, action: string?, now: number)
	for sourceId, pending in table.clone(self._pending) do
		if action == nil or pending.Hold == action or pending.Tap == action then
			self._pending[sourceId] = nil
			if pending.Fired then
				setSource(self, pending.Hold, sourceId, false, now)
			end
		end
	end
end

local function lookSign(self: InputProcessor): number
	return if self._settings.InvertY then -1 else 1
end

-- Whether look input counts now: the context allows it, or (2026-10-18) Menu with SetMenuLook on (the lobby).
local function lookEnabled(self: InputProcessor): boolean
	return InputBindings.IsEnabled(self._effective, "Look") or (self._menuLook and self._effective == "Menu")
end

--[[
	Creates a processor in the Gameplay context. `callbacks` receive every change synchronously:
	OnAction(action, pressed), OnDevice(device), OnMove(vector).
]]
function Processor.new(callbacks: Callbacks, initialDevice: Device?): InputProcessor
	local actions: { [string]: ActionState } = {}
	for _, name in InputBindings.Actions do
		actions[name] = {
			Name = name,
			Kind = InputBindings.GetInfo(name).Kind,
			Sources = {},
			SourceCount = 0,
			Toggled = false,
			Down = false,
			LastPress = -math.huge,
			LastPressPhysical = false,
			Consumed = -math.huge,
			Latched = false,
			LatchSources = {},
		}
	end
	local fields: ProcessorFields = {
		_callbacks = callbacks,
		_actions = actions,
		_context = "Gameplay",
		_effective = "Gameplay",
		_locked = false,
		_device = initialDevice or "KeyboardMouse",
		_settings = {
			MouseSensitivity = SETTINGS.MouseSensitivity.Default,
			GamepadSensitivity = SETTINGS.GamepadSensitivity.Default,
			TouchSensitivity = SETTINGS.TouchSensitivity.Default,
			InvertY = SETTINGS.InvertY.Default,
			ToggleSquid = SETTINGS.ToggleSquid.Default,
			ToggleAim = false, -- (2026-10-15) the mouse holds Zoom (SettingsConfig ToggleAim's default)
		},
		_moveKeys = {},
		_leftStick = Vector2.zero,
		_rightStick = Vector2.zero,
		_triggers = { Left = 0, Right = 0 },
		_virtualMove = Vector2.zero,
		_move = Vector2.zero,
		_padLook = Vector2.zero,
		_edgeTimer = 0,
		_lookYaw = 0,
		_lookPitch = 0,
		_menuLook = false,
		_lookFromMouse = false,
		_suppressed = {},
		_pending = {},
		_hardware = { Mouse = true, Keyboard = true }, -- (2026-11-03) until SetHardware: the old rules
		_touchAt = -math.huge,
	}
	return setmetatable(fields, Processor)
end

--[[
	(2026-11-03, mobile gameplay) What the device's hardware has: { Mouse, Keyboard } (InputController reads
	UserInputService MouseEnabled / KeyboardEnabled, and again whenever they change). Without a mouse no mouse input makes
	keyboard/mouse the device or turns the camera; without a keyboard no key does. A device that loses its mouse or
	keyboard while that is the active device keeps it until other input arrives.
]]
function Processor.SetHardware(self: InputProcessor, hardware: Hardware)
	self._hardware = { Mouse = hardware.Mouse ~= false, Keyboard = hardware.Keyboard ~= false }
end

function Processor.GetHardware(self: InputProcessor): Hardware
	return { Mouse = self._hardware.Mouse, Keyboard = self._hardware.Keyboard }
end

function Processor.SetSettings(self: InputProcessor, settings: ProcessorSettings, now: number)
	local toggleChanged = settings.ToggleSquid ~= self._settings.ToggleSquid
	local toggleAim = settings.ToggleAim == true -- (2026-10-15) optional: nil = the mouse holds Zoom
	local aimChanged = toggleAim ~= (self._settings.ToggleAim == true)
	self._settings = {
		MouseSensitivity = settings.MouseSensitivity,
		GamepadSensitivity = settings.GamepadSensitivity,
		TouchSensitivity = settings.TouchSensitivity,
		InvertY = settings.InvertY,
		ToggleSquid = settings.ToggleSquid,
		ToggleAim = toggleAim,
		ControllerDeadzone = settings.ControllerDeadzone, -- (2026-11-18, NewInkShot Settings) read by Update
		ScrollWheelEquip = settings.ScrollWheelEquip, -- (2026-11-18) read by HandleWheel
	}
	if toggleChanged then
		-- Switching hold <-> toggle starts from "not swimming"; a held key counts again under hold.
		self._actions[TOGGLEABLE_ACTION].Toggled = false
	end
	if aimChanged then
		-- (2026-10-15) Switching Toggle Aim ends a toggled zoom and re-arms the mouse / keyboard toggle sources (a button
		-- held since before keeps holding: setSource)
		local aim = self._actions[AIM_ACTION]
		if aim ~= nil then
			aim.Latched = false
			for sourceId in table.clone(aim.LatchSources) do
				if isKeyboardMouseSource(sourceId) then
					aim.LatchSources[sourceId] = nil
				end
			end
		end
	end
	if toggleChanged or aimChanged then
		refresh(self, now, nil, false)
	end
end

function Processor.SetContext(self: InputProcessor, context: Context, now: number)
	if context == self._context then
		return
	end
	self._context = context
	refresh(self, now, nil, false)
end

function Processor.GetContext(self: InputProcessor): Context
	return self._context
end

--[[
	Match phases that lock controls (MatchPhases.ControlsLocked: loading, intro, time's up, results,
	reset) turn Gameplay and Map into Disabled; Menu keeps working. Unlocking re-presses held Hold
	actions like any other context change.
]]
function Processor.SetControlsLocked(self: InputProcessor, locked: boolean, now: number)
	if locked == self._locked then
		return
	end
	self._locked = locked
	refresh(self, now, nil, false)
end

function Processor.IsControlsLocked(self: InputProcessor): boolean
	return self._locked
end

-- The context actually in force: "Map" while the Map action is held in Gameplay.
function Processor.GetEffectiveContext(self: InputProcessor): Context
	return self._effective
end

-- (2026-10-18, lobby camera) Menu look on / off: while on, the Menu context takes look input as Gameplay does (no
-- other action). Turning it off drops the look not consumed yet.
function Processor.SetMenuLook(self: InputProcessor, on: boolean)
	if self._menuLook == on then
		return
	end
	self._menuLook = on
	if not on then
		self._lookYaw = 0
		self._lookPitch = 0
	end
end

-- (2026-10-18) True while Menu look is on and the effective context is Menu (look input counts there).
function Processor.IsMenuLook(self: InputProcessor): boolean
	return self._menuLook and self._effective == "Menu"
end

function Processor.IsActionEnabled(self: InputProcessor, action: string): boolean
	return InputBindings.IsEnabled(self._effective, action) and not self._suppressed[action]
end

--[[
	(2026-10-14, GameplayNew D13) Turns `action` off while `suppressed` (InputController: Fire while Left Alt frees the
	cursor for HUD clicks): a held input releases it and presses do nothing, as in a context without it; lifting it
	re-presses a Hold action whose input is still held (like any context change).
]]
function Processor.SetSuppressed(self: InputProcessor, action: string, suppressed: boolean, now: number)
	if (self._suppressed[action] == true) == suppressed then
		return
	end
	self._suppressed[action] = if suppressed then true else nil
	refresh(self, now, nil, false)
end

-- (2026-10-14, GameplayNew) Per frame: a long-press button held its action's LongPress seconds presses that action.
function Processor.Tick(self: InputProcessor, now: number)
	for sourceId, pending in table.clone(self._pending) do
		if not pending.Fired and self._pending[sourceId] == pending then
			local seconds = InputBindings.GetInfo(pending.Hold).LongPress or 0
			if now - pending.At >= seconds then
				pending.Fired = true
				setSource(self, pending.Hold, sourceId, true, now)
			end
		end
	end
end

--[[
	A digital input began (down = true) or ended. Returns true when the input is bound (the caller may
	sink it). Mirrors ContextActionService Begin/End.
]]
function Processor.HandleButton(
	self: InputProcessor,
	inputType: Enum.UserInputType,
	keyCode: Enum.KeyCode,
	down: boolean,
	now: number
): boolean
	local kind, action, direction = InputBindings.Resolve(inputType, keyCode)
	if kind == nil then
		return false
	end
	if down then
		setDevice(self, deviceFor(self, inputType, now)) -- (2026-11-03) a phone's emulated mouse never switches
	end
	local sourceId = InputBindings.SourceId(inputType, keyCode)
	if kind == "Move" then
		if down and direction ~= nil then
			self._moveKeys[sourceId] = direction
		else
			self._moveKeys[sourceId] = nil
		end
		recomputeMove(self)
	elseif action ~= nil then
		-- Wave H: an input may drive several actions (never two in one context).
		local names = InputBindings.ResolveAll(inputType, keyCode)
		-- (2026-10-14, GameplayNew) d-pad down: held = Emote, tapped = Inspect (handleLongPress)
		if InputBindings.IsGamepad(inputType) and handleLongPress(self, names, sourceId, down, now) then
			return true
		end
		for _, name in names do
			-- (2026-10-14, GameplayNew) a gated key takes its action only when the gate is on at the press (4 = the
			-- Special in Gameplay; on the held map it is Super Jump pin 4's alone)
			local gate = if down then InputBindings.InputGate(inputType, keyCode, name) else nil
			if gate == nil or InputBindings.IsGroupEnabled(self._effective, gate) then
				setSource(self, name, sourceId, down, now)
			end
		end
	end
	return true
end

--[[
	Wave H (Chat 32): one mouse wheel notch (`delta` = InputObject.Position.Z: > 0 up, < 0 down) presses
	SlotPrevious (up) or SlotNext (down) when slots are enabled, at most one step per
	InputConfig.Mouse.WheelInterval. Returns the action pressed, if any.
]]
function Processor.HandleWheel(self: InputProcessor, delta: number, now: number): string?
	-- (2026-11-18, NewInkShot Settings: SCROLL WHEEL EQUIP) the player's switch: off = the wheel never cycles the slots
	if not isFiniteNumber(delta) or delta == 0 or not InputConfig.Mouse.WheelCyclesSlots or self._settings.ScrollWheelEquip == false then
		return nil
	end
	setDevice(self, deviceFor(self, Enum.UserInputType.MouseWheel, now)) -- (2026-11-03) KeyboardMouse where a mouse counts
	local action = if delta > 0 then "SlotPrevious" else "SlotNext"
	local state = self._actions[action]
	if state == nil or not InputBindings.IsEnabled(self._effective, action) then
		return nil
	end
	if now - state.LastPress < InputConfig.Mouse.WheelInterval then
		return nil
	end
	state.LastPress = now
	state.LastPressPhysical = true
	self._callbacks.OnAction(action, true)
	return action
end

-- ContextActionService cancelled a binding (another binding took the input): release its sources.
function Processor.CancelAction(self: InputProcessor, action: string, now: number)
	local state = self._actions[action]
	local cleared = false
	for sourceId in table.clone(state.Sources) do
		if isButtonSource(sourceId) then
			state.Sources[sourceId] = nil
			state.SourceCount -= 1
			cleared = true
		end
	end
	for sourceId in table.clone(state.LatchSources) do
		if isButtonSource(sourceId) then
			state.LatchSources[sourceId] = nil -- (2026-10-07) re-armed; the latch itself stays
		end
	end
	if cleared then
		refresh(self, now, nil, false)
	end
	dropPending(self, action, now) -- (2026-10-14, GameplayNew) another binding took the button: no tap, no hold
end

function Processor.CancelMove(self: InputProcessor)
	table.clear(self._moveKeys)
	recomputeMove(self)
end

-- Raw thumbstick position (X right, Y up), as InputObject.Position of Thumbstick1/Thumbstick2.
function Processor.SetStick(self: InputProcessor, side: TriggerSide, position: Vector2)
	if not InputMath.isFiniteVector2(position) then
		position = Vector2.zero
	end
	if position.Magnitude > GAMEPAD.DeviceSwitchThreshold then
		setDevice(self, "Gamepad")
	end
	if side == "Left" then
		self._leftStick = position
		recomputeMove(self)
	else
		self._rightStick = position
	end
end

-- Raw analog trigger value 0..1 (InputObject.Position.Z of ButtonL2/ButtonR2).
function Processor.SetTrigger(self: InputProcessor, side: TriggerSide, value: number, now: number)
	local clamped = if isFiniteNumber(value) then math.clamp(value, 0, 1) else 0
	self._triggers[side] = clamped
	if clamped > GAMEPAD.DeviceSwitchThreshold then
		setDevice(self, "Gamepad")
	end
	local action = InputBindings.TriggerAction(side)
	if action ~= nil then
		setSource(self, action, InputBindings.TriggerSource(side), clamped > GAMEPAD.TriggerThreshold, now)
	end
end

-- Any input seen by UserInputService (bound or not) keeps the active device current.
-- `magnitude`: pixels for mouse movement, deflection for gamepad analog input, 1 for presses.
-- (2026-11-03, mobile gameplay) `now` (optional, os.clock()): touch activity is stamped with it, and mouse input within
-- InputConfig.Touch.MouseEchoSeconds of it is a touch's echo; a mouse input on hardware without a mouse (a key without a
-- keyboard) never switches. Without `now` there is no stamp and no echo.
function Processor.NoteDeviceActivity(self: InputProcessor, inputType: Enum.UserInputType, magnitude: number, now: number?)
	if inputType == Enum.UserInputType.Touch and now ~= nil then
		self._touchAt = now
	end
	local device: Device? = deviceFor(self, inputType, now)
	if device == nil then
		return
	end
	if inputType == Enum.UserInputType.MouseMovement then
		if magnitude < InputConfig.Mouse.DeviceSwitchPixels then
			return
		end
	elseif device == "Gamepad" and magnitude <= GAMEPAD.DeviceSwitchThreshold then
		return
	end
	setDevice(self, device)
end

-- Mouse movement in pixels since the last frame (UserInputService:GetMouseDelta while locked).
-- (2026-11-03, mobile gameplay) `now` (optional): nothing at all on hardware without a mouse (a phone's emulated mouse:
-- no device switch and no look) or as a touch's echo (InputConfig.Touch.MouseEchoSeconds).
function Processor.AddMouseDelta(self: InputProcessor, delta: Vector2, now: number?)
	if not InputMath.isFiniteVector2(delta) or delta == Vector2.zero then
		return
	end
	if not mouseCounts(self, now) then
		return
	end
	if delta.Magnitude >= InputConfig.Mouse.DeviceSwitchPixels then
		setDevice(self, "KeyboardMouse")
	end
	if not lookEnabled(self) then
		return
	end
	local scale = math.rad(InputConfig.Mouse.DegreesPerPixel) * self._settings.MouseSensitivity
	self._lookYaw -= delta.X * scale
	self._lookPitch -= delta.Y * scale * lookSign(self)
	self._lookFromMouse = true -- (audit 2026-11-13, cg#51) any size, even below the device switch's 2 px
end

function Processor.SetVirtualAction(self: InputProcessor, action: string, down: boolean, now: number)
	if down then
		setDevice(self, "Touch")
	end
	setSource(self, action, VIRTUAL_SOURCE, down, now)
end

--[[
	(2026-11-03, mobile gameplay) A HUD button holding `action` (the Final HUD's Ink Grenade icon and the "Grenade" hint):
	its own source ("Hud"), so the action keeps every rule of its key (contexts, Pressed / Released, IsDown) and the
	device stays as it is (a mouse click on the icon is still keyboard/mouse; a tap already made it Touch). A plain hold:
	never a toggle or a tap latch.
]]
function Processor.SetHudAction(self: InputProcessor, action: string, down: boolean, now: number)
	setSource(self, action, HUD_SOURCE, down, now)
end

function Processor.SetVirtualMove(self: InputProcessor, vector: Vector2)
	local clamped = if InputMath.isFiniteVector2(vector) then InputMath.clampMagnitude(vector, 1) else Vector2.zero
	self._virtualMove = clamped
	if clamped.Magnitude > 0 then
		setDevice(self, "Touch")
	end
	recomputeMove(self)
end

-- Touch drag delta in pixels (x right, y down); TouchSensitivity and InvertY apply.
function Processor.AddVirtualLook(self: InputProcessor, delta: Vector2)
	if not InputMath.isFiniteVector2(delta) or delta == Vector2.zero then
		return
	end
	setDevice(self, "Touch")
	if not lookEnabled(self) then
		return
	end
	local scale = math.rad(InputConfig.Touch.DegreesPerPixel) * self._settings.TouchSensitivity
	self._lookYaw -= delta.X * scale
	self._lookPitch -= delta.Y * scale * lookSign(self)
end

--[[
	(2026-11-18, NewInkShot Settings: CONTROLLER DEADZONE; reference/settings_newinkshot/build/systems) The right stick's
	inner dead zone for `settings`: its ControllerDeadzone (SettingsConfig 0-0.5; the default 0.11 = InputConfig's
	LookDeadZone, today's), kept 0.05 under the outer edge; nil or not a number = InputConfig's LookDeadZone. The move stick
	and the menus' sticks keep their own dead zones. Pure.
]]
function Processor.lookDeadZone(settings: ProcessorSettings?): number
	local value = if settings ~= nil then settings.ControllerDeadzone else nil
	if type(value) ~= "number" or value ~= value then
		return GAMEPAD.LookDeadZone
	end
	return math.clamp(value, 0, GAMEPAD.LookOuterDeadZone - 0.05)
end

-- Per frame: integrates the right stick (dead zone, response curve, low-pass, edge boost) into look.
function Processor.Update(self: InputProcessor, dt: number)
	if not (dt > 0) or not isFiniteNumber(dt) then
		return
	end
	-- (2026-11-18) the dead zone: the player's CONTROLLER DEADZONE (Processor.lookDeadZone)
	local stick, magnitude = InputMath.radialDeadZone(self._rightStick, Processor.lookDeadZone(self._settings), GAMEPAD.LookOuterDeadZone)
	local boost: number
	self._edgeTimer, boost = InputMath.stepEdgeBoost(
		self._edgeTimer,
		magnitude,
		dt,
		GAMEPAD.EdgeBoostThreshold,
		GAMEPAD.EdgeBoostDelay,
		GAMEPAD.EdgeBoostRampTime,
		GAMEPAD.EdgeBoostAmount,
		GAMEPAD.EdgeBoostTimerCap,
		GAMEPAD.EdgeBoostDecayMultiplier
	)
	local curved = Vector2.zero
	if magnitude > 0 then
		local response =
			InputMath.lookCurve(magnitude, GAMEPAD.LookCurveKnee, GAMEPAD.LookCurveKneeOutput, GAMEPAD.LookCurveExponent)
		curved = stick * (response / magnitude)
	end
	self._padLook = MathUtil.damp(self._padLook, curved, GAMEPAD.LookSmoothing, dt)
	if not lookEnabled(self) then
		return
	end
	local sensitivity = self._settings.GamepadSensitivity
	local yawRate = math.rad(GAMEPAD.YawRate) * sensitivity * boost
	local pitchRate = math.rad(GAMEPAD.PitchRate) * sensitivity
	self._lookYaw -= self._padLook.X * yawRate * dt
	self._lookPitch += self._padLook.Y * pitchRate * dt * lookSign(self)
end

-- Look since the last call, radians (yaw, pitch), sensitivity and invert applied. Clears it.
-- (audit 2026-11-13, cg#51) The second value: true when mouse movement fed that look (any size, even below the device
-- switch's threshold), so pad aim assist can stand down on mouse frames. It clears too.
function Processor.ConsumeLookDelta(self: InputProcessor): (Vector2, boolean)
	local delta = Vector2.new(self._lookYaw, self._lookPitch)
	local fromMouse = self._lookFromMouse
	self._lookYaw = 0
	self._lookPitch = 0
	self._lookFromMouse = false
	return delta, fromMouse
end

function Processor.GetMoveVector(self: InputProcessor): Vector2
	return self._move
end

function Processor.IsDown(self: InputProcessor, action: string): boolean
	return self._actions[action].Down
end

function Processor.GetLastPressTime(self: InputProcessor, action: string): number
	return self._actions[action].LastPress
end

-- (Chat 39) True when the last logical press of `action` came from an input event; false when a
-- context / lock change re-pressed a Hold action whose input was still held (or it was never pressed).
function Processor.IsPhysicalPress(self: InputProcessor, action: string): boolean
	return self._actions[action].LastPressPhysical
end

-- True once per press when `action` was pressed within `window` seconds of `now` (input buffering).
function Processor.ConsumeBufferedPress(self: InputProcessor, action: string, window: number, now: number): boolean
	local state = self._actions[action]
	if state.LastPress > state.Consumed and now - state.LastPress <= window then
		state.Consumed = state.LastPress
		return true
	end
	return false
end

function Processor.GetDevice(self: InputProcessor): Device
	return self._device
end

-- Forgets every held input (window focus lost, text box focused, Roblox menu opened).
function Processor.ReleaseAll(self: InputProcessor, now: number)
	table.clear(self._pending) -- (2026-10-14, GameplayNew) their sources are cleared below
	for _, state in self._actions do
		table.clear(state.Sources)
		state.SourceCount = 0
		state.Toggled = false
		state.Latched = false
		table.clear(state.LatchSources)
		state.TapAt = nil -- (2026-10-16)
	end
	table.clear(self._moveKeys)
	self._leftStick = Vector2.zero
	self._rightStick = Vector2.zero
	self._triggers.Left = 0
	self._triggers.Right = 0
	self._virtualMove = Vector2.zero
	self._padLook = Vector2.zero
	self._edgeTimer = 0
	refresh(self, now, nil, false)
	recomputeMove(self)
end

-- A gamepad disconnected: drop its sticks, triggers and buttons.
function Processor.ResetGamepad(self: InputProcessor, now: number)
	self._leftStick = Vector2.zero
	self._rightStick = Vector2.zero
	self._padLook = Vector2.zero
	self._edgeTimer = 0
	self:SetTrigger("Left", 0, now)
	self:SetTrigger("Right", 0, now)
	table.clear(self._pending) -- (2026-10-14, GameplayNew) pad buttons only; their sources are cleared below
	local cleared = false
	for _, state in self._actions do
		for sourceId in table.clone(state.Sources) do
			if string.sub(sourceId, 1, 4) == "Pad." then
				state.Sources[sourceId] = nil
				state.SourceCount -= 1
				cleared = true
			end
		end
		for sourceId in table.clone(state.LatchSources) do
			if string.sub(sourceId, 1, 4) == "Pad." then
				state.LatchSources[sourceId] = nil
			end
		end
	end
	if cleared then
		refresh(self, now, nil, false)
	end
	recomputeMove(self)
end

-- (2026-10-07) Clears a toggled (latched) action, e.g. a stick-click zoom that squid form ended. Held
-- sources keep it down. Returns whether a latch was cleared.
function Processor.Unlatch(self: InputProcessor, action: string, now: number): boolean
	local state = self._actions[action]
	if state == nil or not state.Latched then
		return false
	end
	state.Latched = false
	refresh(self, now, nil, false)
	return true
end

-- (2026-10-07) Whether a ToggleOn source has `action` toggled on.
function Processor.IsLatched(self: InputProcessor, action: string): boolean
	local state = self._actions[action]
	return state ~= nil and state.Latched
end

return Processor
