--!strict
--[[
	InputConfig — bindings, dead zones, response curves, look rates and input contexts.
	Units: degrees, seconds, pixels (mouse/touch deltas), normalised stick deflection (0..1).

	Starting values are INKWAVE @ 53b9aa3 (src/game/player.js, src/core/input.js). Every number is
	listed with its source in Documentation/Reference/INKWAVE_Movement.md §14.6 and §15.
	Owner: Chat 02.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

--[[
	A button action (CONTRACTS §7). Kind "Hold": Pressed and Released events; "Press": edge only.
	Keys = keyboard KeyCodes, MouseButtons = UserInputTypes, Buttons = gamepad KeyCodes,
	Trigger = analog trigger read with Gamepad.TriggerThreshold, SuperJumpIndex = Super Jump target.
	Wave H (Chat 32): SlotIndex = weapon slot 1-3 (Slot1..Slot3), SlotDelta = slot cycle step
	(SlotNext / SlotPrevious; the mouse wheel cycles too, InputController), Group = the ContextRules key
	the action follows (default: its own name). Two actions may share an input only when no context
	enables both (1 / 2 / 3: weapon slots in Gameplay, Super Jump targets on the map; checked at load).
	(2026-10-07) ToggleOn: a Hold action whose pad buttons (Gamepad) and / or touch button (Touch) toggle it
	instead of holding it (InputProcessor; Zoom: holding a stick click or a touch button while aiming is
	impractical). Keyboard and mouse inputs always hold.
	(2026-10-10, gun inspect) Inspect: a Press action (V / D-pad down / the touch INSPECT button) for WeaponController's
	gun inspect, enabled in Gameplay only: D-pad down is SuperJump0's (the base) while the map is held, and V is the
	lobby showroom's own "View" key (Menu context, its own binding above ours).
	(2026-10-11, user request: "if there is multiple bots like 10 vs 10 u should see them all") The map pins every
	teammate: SuperJump1..SuperJump9 pick teammate pins 1-9 (keys 1-9), SuperJump0 the own base (key 0, D-pad down; it
	was SuperJump4 on 4). SuperJump4..SuperJump9 are keyboard only: the held map has no free pad button for them, and
	the pad's map cursor (right stick + A) picks any pin (Tests/CrossPlatform/Coverage and Glyphs allow exactly that).
]]
export type ActionBinding = {
	Name: string,
	Kind: "Hold" | "Press",
	Keys: { Enum.KeyCode },
	MouseButtons: { Enum.UserInputType },
	Buttons: { Enum.KeyCode },
	Trigger: ("Left" | "Right")?,
	SuperJumpIndex: number?,
	SlotIndex: number?,
	SlotDelta: number?,
	Group: string?,
	ToggleOn: { Gamepad: boolean?, Touch: boolean? }?,
}

export type MoveKey = { Key: Enum.KeyCode, X: number, Y: number }

export type ContextRules = {
	Move: boolean,
	Look: boolean,
	Fire: boolean,
	Squid: boolean,
	Jump: boolean,
	SubWeapon: boolean,
	Special: boolean,
	Map: boolean,
	SuperJump: boolean,
	-- Wave H (Chat 32, WAVE_H.md §4.8)
	Slot: boolean, -- Slot1..Slot3, SlotNext, SlotPrevious, the mouse wheel
	Reload: boolean,
	Zoom: boolean, -- (2026-10-07) aim down the sights
	Inspect: boolean, -- (2026-10-10, gun inspect) the mid-match gun inspect
}

-- INKWAVE bindings (Documentation/Reference/INKWAVE_Movement.md §15). List order = event order.
local ACTIONS: { ActionBinding } = {
	{
		Name = "Fire",
		Kind = "Hold",
		Keys = {},
		MouseButtons = { Enum.UserInputType.MouseButton1 },
		Buttons = {},
		Trigger = "Right",
	},
	{
		Name = "Squid",
		Kind = "Hold",
		Keys = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift },
		MouseButtons = {},
		Buttons = {},
		Trigger = "Left",
	},
	{
		Name = "Jump",
		Kind = "Press",
		Keys = { Enum.KeyCode.Space },
		MouseButtons = {},
		Buttons = { Enum.KeyCode.ButtonA },
	},
	-- The quick grenade (hold to aim, release to throw; with an Ink RPG utility it picks slot 3). Wave H
	-- (Chat 32): RB cycles weapon slots now (WAVE_H.md §4.8), so the pad's quick grenade moved to B.
	-- (2026-10-07) The user moved it to G: the right mouse button zooms now, and E no longer throws.
	{
		Name = "SubWeapon",
		Kind = "Hold",
		Keys = { Enum.KeyCode.G },
		MouseButtons = {},
		Buttons = { Enum.KeyCode.ButtonB },
	},
	{
		Name = "Special",
		Kind = "Press",
		Keys = { Enum.KeyCode.F, Enum.KeyCode.Q },
		MouseButtons = {},
		Buttons = { Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonR3 },
	},
	{
		Name = "Map",
		Kind = "Hold",
		-- Wave H (Chat 32, for Chat 34's key hints): M is the primary key. (2026-10-10, user request) M only: Tab
		-- holds the leaderboard now (MatchHud reads Tab itself: a keyboard-only action has no place here, see the
		-- Glyphs and CrossPlatform/Coverage specs).
		Keys = { Enum.KeyCode.M },
		MouseButtons = {},
		Buttons = { Enum.KeyCode.ButtonSelect },
	},
	-- Super Jump targets: 1-3 teammates, 4 spawn; only while the map is held (player.js:104-110).
	-- (2026-10-11) 1-9 teammates (4-9 keyboard only), 0 the spawn (SuperJump0, after SuperJump9).
	{
		Name = "SuperJump1",
		Kind = "Press",
		Keys = { Enum.KeyCode.One },
		MouseButtons = {},
		Buttons = { Enum.KeyCode.DPadLeft },
		SuperJumpIndex = 1,
	},
	{
		Name = "SuperJump2",
		Kind = "Press",
		Keys = { Enum.KeyCode.Two },
		MouseButtons = {},
		Buttons = { Enum.KeyCode.DPadUp },
		SuperJumpIndex = 2,
	},
	{
		Name = "SuperJump3",
		Kind = "Press",
		Keys = { Enum.KeyCode.Three },
		MouseButtons = {},
		Buttons = { Enum.KeyCode.DPadRight },
		SuperJumpIndex = 3,
	},
	{
		Name = "SuperJump4",
		Kind = "Press",
		Keys = { Enum.KeyCode.Four },
		MouseButtons = {},
		Buttons = {}, -- (2026-10-11) D-pad down moved to SuperJump0 (the base)
		SuperJumpIndex = 4,
	},
	{
		Name = "SuperJump5",
		Kind = "Press",
		Keys = { Enum.KeyCode.Five },
		MouseButtons = {},
		Buttons = {},
		SuperJumpIndex = 5,
	},
	{
		Name = "SuperJump6",
		Kind = "Press",
		Keys = { Enum.KeyCode.Six },
		MouseButtons = {},
		Buttons = {},
		SuperJumpIndex = 6,
	},
	{
		Name = "SuperJump7",
		Kind = "Press",
		Keys = { Enum.KeyCode.Seven },
		MouseButtons = {},
		Buttons = {},
		SuperJumpIndex = 7,
	},
	{
		Name = "SuperJump8",
		Kind = "Press",
		Keys = { Enum.KeyCode.Eight },
		MouseButtons = {},
		Buttons = {},
		SuperJumpIndex = 8,
	},
	{
		Name = "SuperJump9",
		Kind = "Press",
		Keys = { Enum.KeyCode.Nine },
		MouseButtons = {},
		Buttons = {},
		SuperJumpIndex = 9,
	},
	-- (2026-10-11) the own base (MapController TargetPins.BaseIndex 0): key 0 and D-pad down
	{
		Name = "SuperJump0",
		Kind = "Press",
		Keys = { Enum.KeyCode.Zero },
		MouseButtons = {},
		Buttons = { Enum.KeyCode.DPadDown },
		SuperJumpIndex = 0,
	},
	-- Wave H (Chat 32, WAVE_H.md §4.8): weapon slots and reload. 1 / 2 / 3 pick a slot (the d-pad left /
	-- up / right too; the map's Super Jump targets share both: never in one context), LB / RB and the mouse
	-- wheel cycle, R / X reload.
	{
		Name = "Slot1",
		Kind = "Press",
		Keys = { Enum.KeyCode.One },
		MouseButtons = {},
		Buttons = { Enum.KeyCode.DPadLeft },
		SlotIndex = 1,
		Group = "Slot",
	},
	{
		Name = "Slot2",
		Kind = "Press",
		Keys = { Enum.KeyCode.Two },
		MouseButtons = {},
		Buttons = { Enum.KeyCode.DPadUp },
		SlotIndex = 2,
		Group = "Slot",
	},
	{
		Name = "Slot3",
		Kind = "Press",
		Keys = { Enum.KeyCode.Three },
		MouseButtons = {},
		Buttons = { Enum.KeyCode.DPadRight },
		SlotIndex = 3,
		Group = "Slot",
	},
	{
		Name = "SlotNext",
		Kind = "Press",
		Keys = {},
		MouseButtons = {},
		Buttons = { Enum.KeyCode.ButtonR1 },
		SlotDelta = 1,
		Group = "Slot",
	},
	{
		Name = "SlotPrevious",
		Kind = "Press",
		Keys = {},
		MouseButtons = {},
		Buttons = { Enum.KeyCode.ButtonL1 },
		SlotDelta = -1,
		Group = "Slot",
	},
	{
		Name = "Reload",
		Kind = "Press",
		Keys = { Enum.KeyCode.R },
		MouseButtons = {},
		Buttons = { Enum.KeyCode.ButtonX },
	},
	-- (2026-10-07) Zoom: hold the right mouse button to aim down the sights (WeaponConfig `Zoom`: a closer,
	-- narrower camera, a tighter spread, a slower walk). A click of the left stick or the touch ZOOM button
	-- toggles it instead (ToggleOn); squid form, a weapon switch or a splat end a toggled zoom (WeaponController).
	{
		Name = "Zoom",
		Kind = "Hold",
		Keys = {},
		MouseButtons = { Enum.UserInputType.MouseButton2 },
		Buttons = { Enum.KeyCode.ButtonL3 },
		ToggleOn = { Gamepad = true, Touch = true },
	},
	-- (2026-10-10, gun inspect; reference/gun_inspect) Inspect: the character shows off the gun in hand
	-- (WeaponController + InspectGate decide when; a press during it restarts it). V is free in matches; D-pad down is
	-- SuperJump0's (the base; SuperJump4's before 2026-10-11) on the held map, so Inspect is off in the Map context
	-- (InputBindings checks it at load).
	{
		Name = "Inspect",
		Kind = "Press",
		Keys = { Enum.KeyCode.V },
		MouseButtons = {},
		Buttons = { Enum.KeyCode.DPadDown },
	},
}

-- Digital movement keys (WASD and arrows); X = right, Y = forward. Normalised to length <= 1.
local MOVE_KEYS: { MoveKey } = {
	{ Key = Enum.KeyCode.W, X = 0, Y = 1 },
	{ Key = Enum.KeyCode.Up, X = 0, Y = 1 },
	{ Key = Enum.KeyCode.S, X = 0, Y = -1 },
	{ Key = Enum.KeyCode.Down, X = 0, Y = -1 },
	{ Key = Enum.KeyCode.A, X = -1, Y = 0 },
	{ Key = Enum.KeyCode.Left, X = -1, Y = 0 },
	{ Key = Enum.KeyCode.D, X = 1, Y = 0 },
	{ Key = Enum.KeyCode.Right, X = 1, Y = 0 },
}

--[[
	What is active in each input context. "Map" is entered explicitly (SetContext) or automatically
	while the Map action is held in Gameplay: the map blocks fire, sub and look (player.js:51-52,
	100-102); Super Jump targets exist only there. Menu and Disabled block everything.
]]
local CONTEXTS: { [string]: ContextRules } = {
	Gameplay = {
		Move = true,
		Look = true,
		Fire = true,
		Squid = true,
		Jump = true,
		SubWeapon = true,
		Special = true,
		Map = true,
		SuperJump = false,
		Slot = true,
		Reload = true,
		Zoom = true,
		Inspect = true, -- (2026-10-10, gun inspect)
	},
	Map = {
		Move = true,
		Look = false,
		Fire = false,
		Squid = true,
		Jump = true,
		SubWeapon = false,
		Special = true,
		Map = true,
		SuperJump = true,
		Slot = false, -- 1 / 2 / 3 pick Super Jump targets here
		Reload = true,
		Zoom = false, -- the map blocks aiming (like fire and look)
		Inspect = false, -- (2026-10-10, gun inspect) D-pad down picks the Super Jump base here (target 0)
	},
	Menu = {
		Move = false,
		Look = false,
		Fire = false,
		Squid = false,
		Jump = false,
		SubWeapon = false,
		Special = false,
		Map = false,
		SuperJump = false,
		Slot = false,
		Reload = false,
		Zoom = false,
		Inspect = false, -- (2026-10-10, gun inspect)
	},
	Disabled = {
		Move = false,
		Look = false,
		Fire = false,
		Squid = false,
		Jump = false,
		SubWeapon = false,
		Special = false,
		Map = false,
		SuperJump = false,
		Slot = false,
		Reload = false,
		Zoom = false,
		Inspect = false, -- (2026-10-10, gun inspect)
	},
}

return Immutable.deepFreeze({
	-- ContextActionService priority of our bindings. Above the default control scripts (2000) so a
	-- conflicting default binding never sees a key we sink.
	ActionPriority = 3000,

	-- The sensitivity multipliers themselves (defaults and 0.2..3 ranges) are player settings:
	-- Shared/Config/SettingsConfig.

	Mouse = {
		-- 0.0021 rad per pixel at sensitivity 1 = 0.1203 degrees/px (player.js:54). Roblox mouse deltas
		-- already include the user's own Roblox camera-sensitivity setting (UserInputService:GetMouseDelta).
		DegreesPerPixel = 0.120321,
		-- Mouse movement of at least this many pixels in one event makes keyboard/mouse the active device.
		DeviceSwitchPixels = 2,
		-- Wave H (Chat 32): the wheel cycles weapon slots (up = SlotPrevious, down = SlotNext), at most one
		-- step per WheelInterval seconds (a free-spinning wheel does not race through the slots).
		WheelCyclesSlots = true,
		WheelInterval = 0.08,
	},

	Touch = {
		-- INKWAVE has no touch input. Chat 23 tuned the drag rate to TouchConfig.Look.DegreesPerPixel
		-- (0.3 degrees/px, touch points are large); MobileController scales by the ratio, so keep them equal.
		DegreesPerPixel = 0.3,
	},

	Gamepad = {
		-- Radial dead zones: inner (ignored) and outer (full deflection) radius (input.js:92-111).
		MoveDeadZone = 0.14,
		MoveOuterDeadZone = 0.95,
		LookDeadZone = 0.11,
		LookOuterDeadZone = 0.96,
		-- Look response on the dead-zoned magnitude m (player.js:21):
		--   m < Knee: KneeOutput * (m / Knee) ^ Exponent;  above: linear from KneeOutput to 1.
		LookCurveKnee = 0.75,
		LookCurveKneeOutput = 0.62,
		LookCurveExponent = 1.6,
		LookSmoothing = 60, -- low-pass lambda (1/s) on the curved stick, about 16 ms
		YawRate = 206.264806, -- degrees/s at full deflection (3.6 rad/s) x GamepadSensitivity
		PitchRate = 137.509871, -- degrees/s (2.4 rad/s) x GamepadSensitivity
		-- Edge boost (player.js:63-64): once the stick has been past Threshold for Delay seconds, yaw
		-- ramps up by Amount over RampTime. The timer caps at TimerCap and decays DecayMultiplier x faster.
		EdgeBoostThreshold = 0.93,
		EdgeBoostDelay = 0.16,
		EdgeBoostRampTime = 0.3,
		EdgeBoostAmount = 0.55,
		EdgeBoostTimerCap = 0.5,
		EdgeBoostDecayMultiplier = 3,
		TriggerThreshold = 0.3, -- analog trigger value that counts as pressed (player.js:96-97)
		DeviceSwitchThreshold = 0.3, -- stick/trigger deflection that makes the gamepad the active device
	},

	Actions = ACTIONS,
	MoveKeys = MOVE_KEYS,

	-- Inputs we read as analog values but still sink from the default bindings (R2 activates tools).
	SinkOnlyButtons = { Enum.KeyCode.ButtonL2, Enum.KeyCode.ButtonR2 },

	-- Still delivered to lower-priority bindings: the default Roblox controls keep moving and jumping
	-- the character until the custom MovementController (Chat 03) disables them.
	PassThroughActions = { Move = true, Jump = true } :: { [string]: boolean },

	Contexts = CONTEXTS,
})
