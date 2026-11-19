--!strict
--[[
	InputController — device-independent input actions for keyboard/mouse and gamepad, with virtual
	hooks for touch (MobileController, Chat 23). All mapping and state live in the pure
	InputProcessor (unit-tested with simulated input); this unit wires Roblox input to it.

	Actions (CONTRACTS §7): Move, Look, Fire, Squid, Jump, SubWeapon, Special, Map,
	SuperJump1..SuperJump4. Bindings: Config/InputConfig (INKWAVE: WASD/mouse, Shift squid, Space
	jump, RMB/E sub (2026-10-07: G sub), F/Q special, Tab/M map, 1-4 super jump; pad LT squid, RT fire, A jump,
	Y/R3 special, View map, d-pad super jump). (2026-10-11) SuperJump1..SuperJump9 (keys 1-9, the d-pad's left / up /
	right for 1-3) pick teammate pins and SuperJump0 (key 0, d-pad down) the base: the map pins every teammate.
	Wave H (Chat 32, WAVE_H.md §4.8): Slot1..Slot3 (1 / 2 / 3 in Gameplay; the map keeps them for Super
	Jump targets), SlotNext / SlotPrevious (RB / LB, mouse wheel down / up), Reload (R / ButtonX); touch
	slot and reload buttons feed SetVirtualAction. Signals SlotPressed(index), SlotCyclePressed(delta),
	ReloadPressed. The pad's RB moved from SubWeapon to SlotNext.
	(2026-10-07) Zoom: hold RMB to aim down the sights; a left-stick click or the touch ZOOM button toggles it
	(InputConfig ToggleOn, InputProcessor latches). Signals ZoomPressed / ZoomReleased; :Unlatch(action) clears a
	toggled zoom (WeaponController, when zooming became impossible). The quick grenade moved from RMB / E to G.
	(2026-10-10, gun inspect) Inspect: V / D-pad down, a Press action enabled in Gameplay only (D-pad down is
	SuperJump0's while the map is held); the touch INSPECT button feeds SetVirtualAction("Inspect", true / false).
	Signal InspectPressed (WeaponController's gun inspect).
	(2026-10-14, GameplayNew HUD; reference/gameplay_new/PLAN.md D6 / D13-D15, reference/gameplay_new_live/input) Emote
	(B / hold d-pad down 0.3 s, a tap stays Inspect / touch EMOTE), Slide (C / LB / touch SLIDE) and Melee (F / R3 /
	touch MELEE) fire EmotePressed / SlidePressed / MeleePressed (EmoteController, MovementController, WeaponController).
	The Special is 4 / Q / pad Y now (4 only in Gameplay: the held map keeps it for Super Jump pin 4, the Equip frame
	binds 1-4 above us). Holding Left Alt frees the cursor in Gameplay so the HUD's buttons can be clicked (keyboard
	only, read here outside InputConfig like L / Tab / K): one more SetCursorFree reason (UiScreens' menus are another,
	so neither undoes the other), Fire off meanwhile (InputProcessor:SetSuppressed). The touch BOARD button calls
	:ToggleBoard (MatchHud toggles the leaderboard on BoardToggled). All of it off when InputConfig.GameplayNew is false
	(InputConfig's GameplayNewInput attribute): the signals then never fire.
	(2026-10-15, InkShot Settings; reference/settings_inkshot/build/zoom) The ToggleAim setting lets a right click toggle
	Zoom like the pad's stick click and the touch ZOOM button (InputProcessor settings.ToggleAim), applied live on
	SettingsController.Changed; WeaponController.AimSettings' attribute AimSettingsEnabled = false turns it off at once.
	(2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems) ControllerDeadzone (the look stick's dead
	zone) and ScrollWheelEquip (the wheel cycles the slots) reach the processor the same way, live on Changed.
	(2026-10-15, key rebinding; reference/settings_inkshot/build/rebind/CHANGES.md) The keyboard / mouse keys in force come
	from Shared/Input/KeyBinds (KeyBindsController sets them): on KeyBinds.Changed held inputs are let go, InputBindings is
	rebuilt from KeyBinds.InputOverrides() and every Inkwave.<Action> ContextActionService binding is bound again with its
	new inputs (pads and touch keep theirs). The free cursor's key is KeyBinds' "FreeCursor" (Left Alt unless rebound).
	With KeyBinds' Enabled attribute false nothing is rebound (the shipped keys).
	(2026-10-16, GameplayHUDNew HUD; reference/gameplay_hud_new/PLAN.md D6 / D8, build/input/CHANGES.md) The Special is X
	(pad Y, touch SPECIAL; 4 and Q are free). The Emote action (B / held d-pad down / touch EMOTE) drops the CTF flag
	while the local player carries one (InputController.FlagCarry sends RequestObjectiveAction "DropFlag") instead of
	firing EmotePressed; :PressEmote() does the same for the HUD's Emote / Drop button. All of it off when
	InputConfig.HudNew is false (its HudNewInput attribute: the Special on 4 / Q, B always emotes).
	(2026-10-18, lobby camera; reference/lobby_camera/CHANGES.md, user: "Fix the camera movement within the lobby to match
	how the gameplay looks", then "just be free mouse allowing a user to be able to interact with all buttons")
	:SetMenuLook(reason, on): while any reason is set, the Menu context takes the Gameplay look input (InputProcessor menu
	look: the right stick, touch drags, :AddMouseLook) at the match's sensitivity / invert; the mouse stays free (Menu
	never locks it) and every other action keeps the Menu rules. :AddMouseLook(pixels) = a free-cursor mouse drag
	(MouseSensitivity, InvertY). LobbyController.LobbyWalk uses both while the player walks the lobby plate.
	(2026-11-03, lobby Roblox camera; reference/lobby_camera/roblox/CHANGES.md, user: "Fix the camera movement in the lobby,
	have it be a traditional Roblox movement") :SetRobloxMouse(reason, on): while any reason is set and the mouse is not
	locked (not Gameplay), this controller stops writing UserInputService.MouseBehavior and leaves it to the stock Roblox
	camera (its right-button orbit holds the cursor in place with LockCurrentPosition). The icon rules are unchanged.
	(2026-11-03, mobile gameplay; reference/mobile_gameplay/CHANGES.md, user: "Fix the Gameplay when a user tries to play on
	Mobile") On a phone the touch controls showed for one frame per tap and the HUD snapped back to the PC layout: the phone
	has no mouse, but Roblox moves an emulated one with every touch and with Gameplay's LockCenter, and those MouseMovement
	events / GetMouseDelta made keyboard/mouse the device again at once. Now (InputConfig.Touch.DeviceGuard): the
	processor knows the hardware (UserInputService MouseEnabled / KeyboardEnabled, read every frame, InputProcessor
	SetHardware) and a mouse never switches or turns the camera without one; Gameplay does not lock the mouse while
	Touch is the device (no LockCenter echo, and no GetMouseDelta read); touch began / changed / ended stamp the touch
	activity, so on a touch screen with a mouse the mouse's echo of a touch is ignored for Touch.MouseEchoSeconds; the
	first device prefers UserInputService.PreferredInput, and PreferredInput turning Touch makes Touch the device.
	Rollback: InputConfig's TouchDeviceGuard attribute = false (the next join). Studio only: this module's DevHardware
	attribute "Phone" plays a phone's hardware (no mouse / keyboard) for playtests; ignored in live games.

	Public API
		MoveVectorChanged: Signal<(Vector2)>        x = right, y = forward, magnitude <= 1
		FirePressed, FireReleased, SquidPressed, SquidReleased, JumpPressed, SubWeaponPressed,
		SubWeaponReleased, SpecialPressed, MapPressed, MapReleased: Signal<()>
		InspectPressed: Signal<()>                  (2026-10-10, gun inspect) V / D-pad down / touch INSPECT
		EmotePressed, SlidePressed, MeleePressed: Signal<()>   (2026-10-14, GameplayNew) B / held d-pad down / EMOTE,
		                                             C / LB / SLIDE, F / R3 / MELEE
		CursorFreeChanged: Signal<(free: boolean)>   (2026-10-14, GameplayNew) Left Alt freed / locked the cursor
		BoardToggled: Signal<()>                     (2026-10-14, GameplayNew) the touch BOARD button (MatchHud: board)
		SuperJumpTargetPressed: Signal<(index: number)>   only while the map is held / Map context
		DeviceChanged: Signal<("KeyboardMouse" | "Gamepad" | "Touch")>
		:GetMoveVector(): Vector2
		:ConsumeLookDelta(): Vector2                 radians (yaw, pitch) since the last call, sensitivity
		                                             and invert applied; yaw about +Y (positive = turn
		                                             left), pitch positive = look up. CameraController
		                                             is the consumer.
		:IsDown(action): boolean                     "Move" = move vector non-zero; "Look" = false
		:GetLastPressTime(action): number            os.clock() of the last logical press, -math.huge if never
		:IsPhysicalPress(action): boolean            (additive, Chat 39) the last press came from an input
		                                             event, not a context change re-pressing a held input
		:ConsumeBufferedPress(action, window): bool  (additive) true once per press within `window` seconds
		:GetDevice(): "KeyboardMouse" | "Gamepad" | "Touch"
		:GetContext(): context                       (additive) the context set by SetContext
		:IsControlsLocked(): boolean                 (additive) the match phase locks gameplay input
		:SetContext("Gameplay" | "Menu" | "Map" | "Disabled")
		:SetCursorFree(reason, free)                 (additive) while any reason is set, Gameplay leaves the
		                                             mouse free with the cursor shown (keyboard/mouse only;
		                                             mouse look pauses): the splatted screen's RESPAWN NOW
		:IsCursorFree(): boolean                     (2026-10-14, GameplayNew) Left Alt holds the cursor free for
		                                             HUD clicks (keyboard/mouse; Fire is off meanwhile)
		:SetMenuLook(reason, on)                     (2026-10-18, lobby camera) while any reason is set, Menu takes
		                                             look input like Gameplay (nothing else; the mouse stays free)
		:AddMouseLook(pixels)                        (2026-10-18) a free-cursor mouse drag in pixels (x right, y down):
		                                             MouseSensitivity and InvertY, where look counts (Gameplay / menu look)
		:SetRobloxMouse(reason, on)                  (2026-11-03, lobby Roblox camera) while any reason is set, a free
		                                             mouse's MouseBehavior is left to the stock Roblox camera
		:SetCursorIconHidden(reason, hidden)         (2026-10-16, Teleporting D6) while any reason is set, the OS
		                                             arrow stays hidden even where the mouse is free (keyboard/mouse
		                                             only; the Roblox menu keeps its own): the stage map draws its ring
		:ToggleBoard()                               (2026-10-14, GameplayNew) fires BoardToggled (touch BOARD)
	:PressEmote(): "Drop" | "Emote"              (2026-10-16, GameplayHUDNew D6) what B does: drops the carried flag,
	                                             else fires EmotePressed (the HUD's Emote / Drop button)
	FlagCarry                                    (2026-10-16) the FlagCarry module: IsCarryingFlag(), CanDrop(),
	                                             Hint() "Drop" | "Emote", Changed (the HUD's B hint)
		:SetVirtualAction(action, down)              touch buttons (Chat 23)
		:TapAction(action, hold?)                    (2026-11-03, mobile gameplay) a HUD button's tap: the action held
		                                             `hold` s (0.1) from its own source, the device unchanged
		:Unlatch(action): boolean                    (2026-10-07) clears a pad / touch toggled Hold action
		:Release(action): boolean                    (2026-10-16, Teleporting D2) ends `action` now: its latch (a tapped
		                                             Map) and the keys / pad buttons holding it (each counts again on
		                                             its next press); the touch source stays the caller's
		:SetVirtualMove(vector)                      touch stick, x right / y forward, clamped to length 1
		:AddVirtualLook(delta)                       touch drag in pixels (x right, y down)

	Contexts: Gameplay (everything; mouse locked to the centre, cursor hidden), Map (entered while
	the Map action is held or by SetContext: move, squid, jump, special, super jump; no fire, sub or
	look; mouse free), Menu and Disabled (nothing; mouse free). Leaving a context releases held
	actions; returning re-presses Hold actions whose input is still held. While the replicated match
	phase locks controls (MatchPhases.ControlsLocked: Loading, Intro, Ended, Results, Resetting),
	Gameplay and Map behave as Disabled; Menu is unaffected.

	Roblox conflicts handled here: Backpack and PlayerList CoreGuis off (the number keys and Tab are ours), our
	bindings sit above the default controls (ContextActionService priority) and sink conflicting
	defaults while their action is active, gamepad Select does not auto-select GUI during play.
	Shift lock is disabled by the place property StarterPlayer.EnableMouseLockOption = false. Move and
	Jump are passed through so the default character controls keep working until MovementController
	(Chat 03) takes over.
	Owner: Chat 02.
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local CoreTypes = require(ReplicatedStorage.Shared.Types.Core)
local FlagCarry = require(script.FlagCarry) -- (2026-10-16, GameplayHUDNew D6) B drops the carried flag
local InputBindings = require(script.InputBindings)
local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local InputMath = require(script.InputMath)
local InputProcessor = require(script.InputProcessor)
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds) -- (2026-10-15, key rebinding)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local SettingsController = require(script.Parent.SettingsController)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local AimSettings = require(script.Parent.WeaponController.AimSettings) -- (2026-10-15, InkShot Settings) Toggle Aim

type Signal<T...> = CoreTypes.Signal<T...>
type Device = InputBindings.Device
type Context = InputBindings.Context

local RENDER_STEP_NAME = "InkwaveInput"
local CAS_PREFIX = "Inkwave."
local CAS_MOVE = "Inkwave.Move"
local CAS_TRIGGERS = "Inkwave.Triggers"

-- Settings that change how look input is scaled or how Squid behaves.
local INPUT_SETTING_KEYS: { [string]: boolean } = {
	MouseSensitivity = true,
	GamepadSensitivity = true,
	TouchSensitivity = true,
	InvertY = true,
	ToggleSquid = true,
	ToggleAim = true, -- (2026-10-15, InkShot Settings) a right click toggles Zoom
	ControllerDeadzone = true, -- (2026-11-18, NewInkShot Settings) the look stick's dead zone
	ScrollWheelEquip = true, -- (2026-11-18) the mouse wheel cycles the slots
}

local InputController = {
	Name = "InputController",
	Dependencies = { "SettingsController" } :: { string },

	MoveVectorChanged = Signal.new() :: Signal<Vector2>,
	FirePressed = Signal.new() :: Signal<()>,
	FireReleased = Signal.new() :: Signal<()>,
	SquidPressed = Signal.new() :: Signal<()>,
	SquidReleased = Signal.new() :: Signal<()>,
	JumpPressed = Signal.new() :: Signal<()>,
	SubWeaponPressed = Signal.new() :: Signal<()>,
	SubWeaponReleased = Signal.new() :: Signal<()>,
	SpecialPressed = Signal.new() :: Signal<()>,
	MapPressed = Signal.new() :: Signal<()>,
	MapReleased = Signal.new() :: Signal<()>,
	SuperJumpTargetPressed = Signal.new() :: Signal<number>,
	DeviceChanged = Signal.new() :: Signal<Device>,
	-- Wave H (Chat 32, additive; WAVE_H.md §4.8): weapon slot 1-3 (1 / 2 / 3, touch slot buttons), a slot
	-- cycle step (+1 RB / wheel down, -1 LB / wheel up) and reload (R / ButtonX / touch reload button).
	SlotPressed = Signal.new() :: Signal<number>,
	SlotCyclePressed = Signal.new() :: Signal<number>,
	ReloadPressed = Signal.new() :: Signal<()>,
	-- (2026-10-07, additive) aim down the sights: RMB held, or toggled by a left-stick click / the touch ZOOM button
	ZoomPressed = Signal.new() :: Signal<()>,
	ZoomReleased = Signal.new() :: Signal<()>,
	-- (2026-10-10, gun inspect, additive) the gun inspect: V, D-pad down, or the touch INSPECT button
	InspectPressed = Signal.new() :: Signal<()>,
	-- (2026-10-14, GameplayNew, additive) the emote wheel, the slide and the quick melee (InputConfig Emote / Slide /
	-- Melee); Left Alt's cursor (true = free); the touch BOARD button
	EmotePressed = Signal.new() :: Signal<()>,
	SlidePressed = Signal.new() :: Signal<()>,
	MeleePressed = Signal.new() :: Signal<()>,
	CursorFreeChanged = Signal.new() :: Signal<boolean>,
	BoardToggled = Signal.new() :: Signal<()>,
	-- (2026-10-16, GameplayHUDNew D6, additive) whether the local player carries a CTF flag (the HUD's B hint)
	FlagCarry = FlagCarry,
}

local log = Log.new("InputController")

local function fireEdge(pressed: boolean, pressedSignal: Signal<()>, releasedSignal: Signal<()>)
	if pressed then
		pressedSignal:Fire()
	else
		releasedSignal:Fire()
	end
end

local function onAction(action: string, pressed: boolean)
	if action == "Fire" then
		fireEdge(pressed, InputController.FirePressed, InputController.FireReleased)
	elseif action == "Squid" then
		fireEdge(pressed, InputController.SquidPressed, InputController.SquidReleased)
	elseif action == "SubWeapon" then
		fireEdge(pressed, InputController.SubWeaponPressed, InputController.SubWeaponReleased)
	elseif action == "Map" then
		fireEdge(pressed, InputController.MapPressed, InputController.MapReleased)
	elseif action == "Zoom" then
		fireEdge(pressed, InputController.ZoomPressed, InputController.ZoomReleased)
	elseif not pressed then
		return -- Press actions only report presses
	elseif action == "Jump" then
		InputController.JumpPressed:Fire()
	elseif action == "Special" then
		InputController.SpecialPressed:Fire()
	elseif action == "Reload" then
		InputController.ReloadPressed:Fire()
	elseif action == "Inspect" then
		InputController.InspectPressed:Fire() -- (2026-10-10, gun inspect)
	elseif action == "Emote" then
		-- (2026-10-16, GameplayHUDNew D6) while the local player carries a CTF flag, B drops it instead
		if not FlagCarry.Drop() then
			InputController.EmotePressed:Fire() -- (2026-10-14, GameplayNew)
		end
	elseif action == "Slide" then
		InputController.SlidePressed:Fire()
	elseif action == "Melee" then
		InputController.MeleePressed:Fire()
	else
		local info = InputBindings.GetInfo(action)
		if info.SuperJumpIndex ~= nil then
			InputController.SuperJumpTargetPressed:Fire(info.SuperJumpIndex)
		elseif info.SlotIndex ~= nil then
			InputController.SlotPressed:Fire(info.SlotIndex)
		elseif info.SlotDelta ~= nil then
			InputController.SlotCyclePressed:Fire(info.SlotDelta)
		end
	end
end

-- (2026-10-14, GameplayNew D13) Left Alt's cursor (defined once the processor exists)
local applyAltCursor: (() -> ())? = nil

local callbacks: InputProcessor.Callbacks = {
	OnAction = onAction,
	OnDevice = function(device: Device)
		InputController.DeviceChanged:Fire(device)
		local applyAlt = applyAltCursor
		if applyAlt ~= nil then
			applyAlt() -- (2026-10-14, GameplayNew) keyboard/mouse only
		end
	end,
	OnMove = function(vector: Vector2)
		InputController.MoveVectorChanged:Fire(vector)
	end,
}

local processor = InputProcessor.new(callbacks)
-- The controller lives for the whole client session; the maid owns every connection and binding.
local maid = Maid.new()
local actionByCasName: { [string]: string } = {}
-- Mouse look only counts while the game window has focus (the lock is not in effect otherwise and
-- stray desktop mouse movement must not turn the camera). Assumed focused until told otherwise.
local windowFocused = true
-- SetCursorFree reasons: Gameplay keeps the mouse free while any is set (keyboard/mouse only).
local cursorReasons: { [string]: boolean } = {}
-- (2026-10-16, Teleporting D6) SetCursorIconHidden reasons: the OS arrow stays hidden while any is set (keyboard/mouse)
local iconHiddenReasons: { [string]: boolean } = {}
-- (2026-10-18, lobby camera) SetMenuLook reasons: Menu takes the Gameplay look input while any is set (mouse free)
local menuLookReasons: { [string]: boolean } = {}
-- (2026-11-03, lobby Roblox camera) SetRobloxMouse reasons: a free mouse's MouseBehavior is the stock camera's
local robloxMouseReasons: { [string]: boolean } = {}
-- (2026-10-14, GameplayNew D13) Left Alt held frees the cursor for HUD clicks: one more cursor reason, Fire off meanwhile.
-- (2026-10-15, key rebinding) its key is KeyBinds' "FreeCursor" (Left Alt unless rebound)
local ALT_ACTION = "FreeCursor"
local ALT_REASON = "HudAlt"
local altHeld = false
local altFree = false

local function refreshAltCursor()
	local free = altHeld and InputConfig.GameplayNew == true and processor:GetDevice() == "KeyboardMouse"
	cursorReasons[ALT_REASON] = if free then true else nil
	processor:SetSuppressed("Fire", free, os.clock())
	if free ~= altFree then
		altFree = free
		InputController.CursorFreeChanged:Fire(free)
	end
end
applyAltCursor = refreshAltCursor

local function setAltHeld(held: boolean)
	if held ~= altHeld then
		altHeld = held
		refreshAltCursor()
	end
end

local function checkAction(action: any, method: string)
	if not InputBindings.IsAction(action) then
		error(string.format("InputController:%s: unknown action %s", method, tostring(action)), 3)
	end
end

-- (2026-11-03, mobile gameplay) Touch.DeviceGuard: the hardware rules below (InputConfig's TouchDeviceGuard attribute)
local DEVICE_GUARD = InputConfig.Touch.DeviceGuard == true

-- (2026-11-03) What the hardware has right now (UserInputService MouseEnabled / KeyboardEnabled); both with the guard off.
local function readHardware(): InputProcessor.Hardware
	if not DEVICE_GUARD then
		return { Mouse = true, Keyboard = true }
	end
	return { Mouse = UserInputService.MouseEnabled, Keyboard = UserInputService.KeyboardEnabled }
end

-- (2026-11-03) UserInputService.PreferredInput as one of our devices, or nil (no such property, or nothing we map).
local function preferredDevice(): Device?
	local ok, preferred = pcall(function(): any
		return (UserInputService :: any).PreferredInput
	end)
	if not ok or typeof(preferred) ~= "EnumItem" then
		return nil
	end
	local name = (preferred :: EnumItem).Name
	if name == "Touch" then
		return "Touch"
	elseif name == "Gamepad" or name == "MicroGamepad" then
		return "Gamepad"
	elseif name == "KeyboardAndMouse" then
		return "KeyboardMouse"
	end
	return nil
end

local function detectInitialDevice(): Device
	-- (2026-11-03, mobile gameplay) Roblox's own pick first: on a phone the last input type can be the emulated mouse's
	if DEVICE_GUARD then
		local preferred = preferredDevice()
		if preferred ~= nil then
			return preferred
		end
	end
	local device: Device? = InputBindings.DeviceOf(UserInputService:GetLastInputType()) :: Device?
	-- (2026-11-03) a mouse / keyboard last input on hardware without one is the emulated mouse: not a device
	local hardware = readHardware()
	if device == "KeyboardMouse" and not (hardware.Mouse or hardware.Keyboard) then
		device = nil
	end
	if device ~= nil then
		return device
	elseif UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "Touch"
	elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		return "Gamepad"
	end
	return "KeyboardMouse"
end

-- (2026-11-03) Keeps the processor's hardware current (a keyboard / mouse plugged into a tablet, unplugged again). Every
-- frame: two property reads, a table only when something changed. Studio only: this module's DevHardware attribute
-- "Phone" plays a phone's hardware (no mouse, no keyboard; Studio always has both), so a playtest can check the touch
-- rules with Studio's own mouse standing in for the phone's emulated one. Ignored in live games.
local IS_STUDIO = RunService:IsStudio()
local hardwareSet = false
local hardwareMouse = true
local hardwareKeyboard = true
local function refreshHardware()
	local mouseOn = not DEVICE_GUARD or UserInputService.MouseEnabled
	local keyboardOn = not DEVICE_GUARD or UserInputService.KeyboardEnabled
	if IS_STUDIO and DEVICE_GUARD and script:GetAttribute("DevHardware") == "Phone" then
		mouseOn, keyboardOn = false, false
	end
	if hardwareSet and mouseOn == hardwareMouse and keyboardOn == hardwareKeyboard then
		return
	end
	hardwareSet, hardwareMouse, hardwareKeyboard = true, mouseOn, keyboardOn
	processor:SetHardware({ Mouse = mouseOn, Keyboard = keyboardOn })
end

local function applySettings()
	local settings = SettingsController:Get()
	processor:SetSettings({
		MouseSensitivity = settings.MouseSensitivity,
		GamepadSensitivity = settings.GamepadSensitivity,
		TouchSensitivity = settings.TouchSensitivity,
		InvertY = settings.InvertY,
		ToggleSquid = settings.ToggleSquid,
		ToggleAim = select(3, AimSettings.Read(function(key: string): any
			return (settings :: any)[key]
		end, AimSettings.IsEnabled())),
		-- (2026-11-18, NewInkShot Settings) nil when SettingsConfig lacks them: the processor keeps today's behaviour
		ControllerDeadzone = settings.ControllerDeadzone,
		ScrollWheelEquip = settings.ScrollWheelEquip,
	}, os.clock())
end

local function applyContextSideEffects()
	-- Gamepad Select opens the map during play; only menus may auto-select GUI with it.
	local wantAutoSelect = processor:GetContext() == "Menu"
	if GuiService.AutoSelectGuiEnabled ~= wantAutoSelect then
		GuiService.AutoSelectGuiEnabled = wantAutoSelect
	end
end

-- Thumbsticks and analog triggers are read from UserInputService as values (the triggers are also
-- bound through ContextActionService, but only to keep them from the default bindings).
local function handleAnalog(input: InputObject, ended: boolean): boolean
	local keyCode = input.KeyCode
	if keyCode == Enum.KeyCode.Thumbstick1 or keyCode == Enum.KeyCode.Thumbstick2 then
		local position = if ended then Vector2.zero else Vector2.new(input.Position.X, input.Position.Y)
		processor:SetStick(if keyCode == Enum.KeyCode.Thumbstick1 then "Left" else "Right", position)
		return true
	elseif keyCode == Enum.KeyCode.ButtonL2 or keyCode == Enum.KeyCode.ButtonR2 then
		local value = if ended then 0 else input.Position.Z
		processor:SetTrigger(if keyCode == Enum.KeyCode.ButtonL2 then "Left" else "Right", value, os.clock())
		return true
	end
	return false
end

local function onCasAction(casName: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult?
	if casName == CAS_TRIGGERS then
		local active = processor:IsActionEnabled("Fire") or processor:IsActionEnabled("Squid")
		return if active then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
	end
	local now = os.clock()
	local action = actionByCasName[casName]
	if state == Enum.UserInputState.Cancel then
		if casName == CAS_MOVE then
			processor:CancelMove()
		elseif action ~= nil then
			processor:CancelAction(action, now)
		end
		return Enum.ContextActionResult.Pass
	end
	if state == Enum.UserInputState.Begin or state == Enum.UserInputState.End then
		processor:HandleButton(input.UserInputType, input.KeyCode, state == Enum.UserInputState.Begin, now)
	end
	if casName == CAS_MOVE or action == nil or InputBindings.IsPassThrough(action) then
		return Enum.ContextActionResult.Pass
	end
	return if processor:IsActionEnabled(action) then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
end

-- (2026-10-15, key rebinding) the CAS names the maid unbinds at cleanup (once each, however often they are rebound)
local casCleanup: { [string]: boolean } = {}

local function bindAction(casName: string, inputs: { InputBindings.CasInput })
	ContextActionService:BindActionAtPriority(casName, onCasAction, false, InputConfig.ActionPriority, table.unpack(inputs))
	if casCleanup[casName] then
		return
	end
	casCleanup[casName] = true
	maid:Add(function()
		ContextActionService:UnbindAction(casName)
	end)
end

local function bindActions()
	for _, action in InputBindings.Actions do
		local inputs = InputBindings.GetInfo(action).CasInputs
		if #inputs > 0 then
			local casName = CAS_PREFIX .. action
			actionByCasName[casName] = action
			bindAction(casName, inputs)
		end
	end
	bindAction(CAS_MOVE, InputBindings.GetMoveCasInputs())
	bindAction(CAS_TRIGGERS, InputBindings.GetSinkOnlyInputs())
end

local function releaseAll()
	processor:ReleaseAll(os.clock())
	setAltHeld(false) -- (2026-10-14, GameplayNew) its release is not reported either
end

--[[
	(2026-10-15, key rebinding) Puts KeyBinds' keys in force: held inputs are let go (a key that moved to another action
	would never release the old one), InputBindings is rebuilt and every action's ContextActionService binding is bound
	again with its inputs now (an action left without inputs stays unbound). Nothing happens while the shipped keys are
	in force and were never rebound (Init with nothing rebound, or KeyBinds' Enabled attribute false).
]]
local keyBindsApplied = false
local function applyKeyBinds()
	local overrides = KeyBinds.InputOverrides()
	if overrides == nil and not keyBindsApplied then
		return -- the shipped keys, as bindActions bound them
	end
	keyBindsApplied = overrides ~= nil
	releaseAll()
	local dropped = InputBindings.Rebuild(overrides)
	if #dropped > 0 then
		log:Warn("rebinding left out %s", table.concat(dropped, ", "))
	end
	for _, action in InputBindings.Actions do
		local casName = CAS_PREFIX .. action
		ContextActionService:UnbindAction(casName)
		actionByCasName[casName] = nil
		local inputs = InputBindings.GetInfo(action).CasInputs
		if #inputs > 0 then
			actionByCasName[casName] = action
			bindAction(casName, inputs)
		end
	end
end

local function connectInput()
	maid:Add(UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if InputBindings.IsGamepad(input.UserInputType) and handleAnalog(input, false) then
			return
		end
		processor:NoteDeviceActivity(input.UserInputType, 1, os.clock()) -- (2026-11-03) `now`: touch stamps, mouse echoes
		if not gameProcessed and KeyBinds.Matches(ALT_ACTION, input) then
			setAltHeld(true) -- (2026-10-14, GameplayNew D13)
		end
	end))
	maid:Add(UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			processor:NoteDeviceActivity(input.UserInputType, input.Delta.Magnitude, os.clock())
		elseif input.UserInputType == Enum.UserInputType.Touch then
			-- (2026-11-03, mobile gameplay) a dragging finger is touch activity too (its mouse echo is ignored)
			processor:NoteDeviceActivity(input.UserInputType, 1, os.clock())
		elseif input.UserInputType == Enum.UserInputType.MouseWheel then
			-- Wave H (Chat 32): the wheel cycles weapon slots (not while it scrolls a GUI).
			if not gameProcessed then
				processor:HandleWheel(input.Position.Z, os.clock())
			end
		elseif InputBindings.IsGamepad(input.UserInputType) then
			handleAnalog(input, false)
		end
	end))
	maid:Add(UserInputService.InputEnded:Connect(function(input: InputObject)
		if InputBindings.IsGamepad(input.UserInputType) then
			handleAnalog(input, true)
		elseif input.UserInputType == Enum.UserInputType.Touch then
			-- (2026-11-03, mobile gameplay) a lifted finger is the last touch activity (its mouse echo is ignored)
			processor:NoteDeviceActivity(input.UserInputType, 1, os.clock())
		elseif KeyBinds.Matches(ALT_ACTION, input) then
			setAltHeld(false) -- (2026-10-14, GameplayNew D13)
		end
	end))
	-- (2026-11-03, mobile gameplay) Roblox's PreferredInput turning Touch (a pad unplugged from a phone) makes Touch the
	-- device; other changes wait for that device's own input
	if DEVICE_GUARD then
		local ok, signal = pcall(function(): RBXScriptSignal
			return UserInputService:GetPropertyChangedSignal("PreferredInput")
		end)
		if ok and typeof(signal) == "RBXScriptSignal" then
			maid:Add(signal:Connect(function()
				if preferredDevice() == "Touch" then
					processor:NoteDeviceActivity(Enum.UserInputType.Touch, 1, os.clock())
				end
			end))
		end
	end
	-- Released keys are not reported while the window is unfocused, typing, or in the Roblox menu.
	maid:Add(UserInputService.WindowFocusReleased:Connect(function()
		windowFocused = false
		releaseAll()
	end))
	maid:Add(UserInputService.WindowFocused:Connect(function()
		windowFocused = true
	end))
	maid:Add(UserInputService.TextBoxFocused:Connect(releaseAll))
	maid:Add(GuiService.MenuOpened:Connect(releaseAll))
	maid:Add(UserInputService.GamepadDisconnected:Connect(function()
		processor:ResetGamepad(os.clock())
	end))
end

local function onRenderStep(dt: number)
	refreshHardware() -- (2026-11-03, mobile gameplay) a keyboard / mouse plugged in or out
	local playing = processor:GetEffectiveContext() == "Gameplay"
	local cursorFree = next(cursorReasons) ~= nil and processor:GetDevice() == "KeyboardMouse"
	-- (2026-11-03, mobile gameplay) no centre lock while Touch is the device: on a phone it moves the emulated mouse
	-- (MouseMovement + GetMouseDelta), which used to flip the device back to keyboard/mouse every frame
	local touchFree = DEVICE_GUARD and processor:GetDevice() == "Touch"
	local locked = playing and not cursorFree and not touchFree
	if not GuiService.MenuIsOpen then
		-- (2026-11-03, lobby Roblox camera) a SetRobloxMouse reason leaves a free mouse to the stock camera (RMB orbit)
		if locked or next(robloxMouseReasons) == nil then
			local behavior = if locked then Enum.MouseBehavior.LockCenter else Enum.MouseBehavior.Default
			if UserInputService.MouseBehavior ~= behavior then
				UserInputService.MouseBehavior = behavior
			end
		end
		-- (2026-10-16, Teleporting D6) a free mouse without the OS arrow while a reason hides it (the stage map's ring)
		local iconHidden = next(iconHiddenReasons) ~= nil and processor:GetDevice() == "KeyboardMouse"
		local iconVisible = not locked and not iconHidden
		if UserInputService.MouseIconEnabled ~= iconVisible then
			UserInputService.MouseIconEnabled = iconVisible
		end
	end
	if locked and windowFocused then
		processor:AddMouseDelta(UserInputService:GetMouseDelta(), os.clock()) -- (2026-11-03) `now`: a touch's echo
	end
	processor:Tick(os.clock()) -- (2026-10-14, GameplayNew) long presses (d-pad down held = Emote)
	-- (audit 2026-11-12, client_gameplay#16) a long frame (a hitch, an app resume) never turns the pad view by a whole
	-- second: the look integrates at most 0.1 s per frame
	processor:Update(math.min(dt, 0.1))
end

local function disableConflictingCoreGuis()
	for _, coreGui in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.PlayerList } do
		local ok, err = pcall(function()
			StarterGui:SetCoreGuiEnabled(coreGui, false)
		end)
		if not ok then
			log:Warn("could not disable %s: %s", coreGui.Name, tostring(err))
		end
	end
end

-- Match phases that lock controls (MatchPhases.ControlsLocked on the replicated MatchPhase attribute).
local function applyMatchPhase()
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	local locked = MatchPhases.ControlsLocked(if type(phase) == "string" then phase else nil)
	processor:SetControlsLocked(locked, os.clock())
end

function InputController:Init()
	processor = InputProcessor.new(callbacks, detectInitialDevice())
	hardwareSet = false -- (2026-11-03, mobile gameplay) the new processor gets the hardware
	refreshHardware()
	processor:SetMenuLook(next(menuLookReasons) ~= nil) -- (2026-10-18) a reason set before Init
	applySettings()
	maid:Add(SettingsController.Changed:Connect(function(key: string)
		if INPUT_SETTING_KEYS[key] then
			applySettings()
		end
	end))
	maid:Add(AimSettings.SwitchChanged(applySettings)) -- (2026-10-15) the rollback switch applies at once
	applyMatchPhase()
	maid:Add(ReplicatedStorage:GetAttributeChangedSignal(Keys.MatchAttributes.MatchPhase):Connect(applyMatchPhase))
	bindActions()
	-- (2026-10-15, key rebinding) the keys in force now, and again whenever they change
	applyKeyBinds()
	maid:Add(KeyBinds.Changed:Connect(applyKeyBinds))
	connectInput()
	applyContextSideEffects()
	FlagCarry.Start() -- (2026-10-16, GameplayHUDNew D6) the carried flag, from ObjectiveUpdated
end

function InputController:Start()
	disableConflictingCoreGuis()
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Input.Value, PerfProbe.Wrap("InputController", onRenderStep))
	maid:Add(function()
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	end)
end

function InputController:GetMoveVector(): Vector2
	return processor:GetMoveVector()
end

function InputController:ConsumeLookDelta(): (Vector2, boolean)
	return processor:ConsumeLookDelta() -- (audit 2026-11-13, cg#51) + whether mouse movement fed it
end

function InputController:IsDown(action: string): boolean
	if action == "Move" then
		return processor:GetMoveVector().Magnitude > 0
	elseif action == "Look" then
		return false
	end
	checkAction(action, "IsDown")
	return processor:IsDown(action)
end

function InputController:GetLastPressTime(action: string): number
	checkAction(action, "GetLastPressTime")
	return processor:GetLastPressTime(action)
end

-- (Chat 39, additive) Whether the last logical press of `action` came from an input event (false: a
-- context change re-pressed a Hold action still held, e.g. E held in the lobby when a deploy starts play).
function InputController:IsPhysicalPress(action: string): boolean
	checkAction(action, "IsPhysicalPress")
	return processor:IsPhysicalPress(action)
end

function InputController:ConsumeBufferedPress(action: string, window: number): boolean
	checkAction(action, "ConsumeBufferedPress")
	if type(window) ~= "number" or not (window >= 0) or window == math.huge then
		error(string.format("InputController:ConsumeBufferedPress: window must be a finite number >= 0 (got %s)", tostring(window)), 2)
	end
	return processor:ConsumeBufferedPress(action, window, os.clock())
end

function InputController:GetDevice(): Device
	return processor:GetDevice()
end

function InputController:GetContext(): Context
	return processor:GetContext()
end

-- True while the match phase locks gameplay input (MatchPhases.ControlsLocked).
function InputController:IsControlsLocked(): boolean
	return processor:IsControlsLocked()
end

function InputController:SetContext(context: Context)
	if not InputBindings.IsContext(context) then
		error(string.format("InputController:SetContext: unknown context %s", tostring(context)), 2)
	end
	processor:SetContext(context, os.clock())
	applyContextSideEffects()
end

-- (additive) Keeps the mouse cursor free in Gameplay while `reason` is set (UIController: the
-- splatted screen's RESPAWN NOW button). Keyboard/mouse only; mouse look pauses meanwhile.
function InputController:SetCursorFree(reason: string, free: boolean)
	if type(reason) ~= "string" or reason == "" then
		error("InputController:SetCursorFree: reason must be a non-empty string", 2)
	end
	if free == true then
		cursorReasons[reason] = true
	else
		cursorReasons[reason] = nil
	end
end

-- (2026-10-16, Teleporting D6, additive) Hides the OS mouse arrow while `reason` is set, even where the mouse is free
-- (MapController: the open stage map, whose ring is the cursor). Keyboard/mouse only; the Roblox menu keeps its arrow.
function InputController:SetCursorIconHidden(reason: string, hidden: boolean)
	if type(reason) ~= "string" or reason == "" then
		error("InputController:SetCursorIconHidden: reason must be a non-empty string", 2)
	end
	iconHiddenReasons[reason] = if hidden == true then true else nil
end

-- (2026-10-18, additive; lobby camera) While any `reason` is set, the Menu context takes look input (the right stick,
-- touch drags, AddMouseLook) like Gameplay; the mouse stays free and every other action keeps the Menu rules (LobbyWalk).
function InputController:SetMenuLook(reason: string, on: boolean)
	if type(reason) ~= "string" or reason == "" then
		error("InputController:SetMenuLook: reason must be a non-empty string", 2)
	end
	menuLookReasons[reason] = if on == true then true else nil
	processor:SetMenuLook(next(menuLookReasons) ~= nil)
end

-- (2026-11-03, additive; lobby Roblox camera) While any `reason` is set and the mouse is not locked (not Gameplay),
-- UserInputService.MouseBehavior is left to the stock Roblox camera (LobbyWalk's "Roblox" style: its right-button orbit
-- sets LockCurrentPosition while held); Gameplay's LockCenter is still written. The icon rules are unchanged.
function InputController:SetRobloxMouse(reason: string, on: boolean)
	if type(reason) ~= "string" or reason == "" then
		error("InputController:SetRobloxMouse: reason must be a non-empty string", 2)
	end
	robloxMouseReasons[reason] = if on == true then true else nil
end

-- (2026-10-18, additive; lobby camera) A mouse drag with the cursor free, in pixels (x right, y down): the locked mouse
-- look's MouseSensitivity and InvertY, where look counts (Gameplay already takes the locked mouse; LobbyWalk's drags).
function InputController:AddMouseLook(delta: Vector2)
	if typeof(delta) ~= "Vector2" then
		error("InputController:AddMouseLook: delta must be a Vector2", 2)
	end
	processor:AddMouseDelta(delta)
end

-- (2026-10-14, GameplayNew D13) Whether Left Alt holds the cursor free for HUD clicks (keyboard/mouse only; Fire is off
-- meanwhile). CursorFreeChanged fires on every change.
function InputController:IsCursorFree(): boolean
	return altFree
end

-- (2026-10-14, GameplayNew D15) The touch BOARD button: toggles the leaderboard (MatchHud listens on BoardToggled; the
-- keyboard holds Tab, which MatchHud reads itself).
function InputController:ToggleBoard()
	InputController.BoardToggled:Fire()
end

-- (2026-10-16, GameplayHUDNew D6) What B does, for the HUD's Emote / Drop button: drops the CTF flag the local player
-- carries (FlagCarry; nothing is sent while a drop waits for the server), else fires EmotePressed (the emote wheel).
function InputController:PressEmote(): "Drop" | "Emote"
	if FlagCarry.Drop() then
		return "Drop"
	end
	InputController.EmotePressed:Fire()
	return "Emote"
end

function InputController:SetVirtualAction(action: string, down: boolean)
	checkAction(action, "SetVirtualAction")
	if type(down) ~= "boolean" then
		error(string.format("InputController:SetVirtualAction: down must be a boolean (got %s)", typeof(down)), 2)
	end
	processor:SetVirtualAction(action, down, os.clock())
end

--[[
	(2026-11-03, mobile gameplay; reference/mobile_gameplay/CHANGES.md) A HUD button's tap of `action`: pressed now from
	the processor's "Hud" source and released `hold` seconds later (default HUD_TAP_HOLD), so it goes through the action's
	own rules like its key (contexts, Pressed / Released, IsDown) and the device stays as it is. The Final HUD's Ink
	Grenade icon and the "Grenade" hint use it: SubSpecialController aims while IsDown("SubWeapon") and throws on the
	release, which the old signal-only tap never reached. A tap while one is held is ignored (its release ends both).
]]
local HUD_TAP_HOLD = 0.1
local hudTapsHeld: { [string]: boolean } = {}
function InputController:TapAction(action: string, hold: number?)
	checkAction(action, "TapAction")
	if hudTapsHeld[action] then
		return
	end
	local seconds = if type(hold) == "number" and hold >= 0 and hold < math.huge then hold else HUD_TAP_HOLD
	hudTapsHeld[action] = true
	processor:SetHudAction(action, true, os.clock())
	task.delay(seconds, function()
		hudTapsHeld[action] = nil
		processor:SetHudAction(action, false, os.clock())
	end)
end

-- (2026-10-07, additive) Clears a Hold action toggled on by a pad / touch press (InputConfig ToggleOn: Zoom);
-- held keys and buttons keep it down. Returns whether a toggle was cleared.
function InputController:Unlatch(action: string): boolean
	checkAction(action, "Unlatch")
	return processor:Unlatch(action, os.clock())
end

-- (2026-10-16, Teleporting D2, additive) Ends `action` now: clears its latch (a tapped Map, a toggled zoom) and lets go of
-- the keys / pad buttons holding it, which count again on their next press (MapController.Close: the map's X, damage).
-- The touch source is the caller's (SetVirtualAction). Returns whether the action was down.
function InputController:Release(action: string): boolean
	checkAction(action, "Release")
	local now = os.clock()
	local wasDown = processor:IsDown(action)
	processor:Unlatch(action, now)
	processor:CancelAction(action, now)
	return wasDown
end

function InputController:SetVirtualMove(vector: Vector2)
	if not InputMath.isFiniteVector2(vector) then
		error(string.format("InputController:SetVirtualMove: vector must be a finite Vector2 (got %s)", tostring(vector)), 2)
	end
	processor:SetVirtualMove(vector)
end

function InputController:AddVirtualLook(delta: Vector2)
	if not InputMath.isFiniteVector2(delta) then
		error(string.format("InputController:AddVirtualLook: delta must be a finite Vector2 (got %s)", tostring(delta)), 2)
	end
	processor:AddVirtualLook(delta)
end

return InputController
