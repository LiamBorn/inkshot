--!strict
--[[
	TouchConfig — the on-screen touch controls (MobileController, Chat 23): sizes, dead zones, drag
	rates and positions.

	Units
	* Positions are an Anchor (scale of the touch layer = the device safe area, 0..1 on each axis)
	  plus an Offset in DESIGN UNITS. Sizes are design units too. One design unit is one HUD design
	  pixel of the touch HUD canvas (UIController Layout.computeScale(viewport, true), so the controls
	  scale with the HUD they sit next to), clamped to Scale.Min..Scale.Max so thumbs keep a sane
	  target on phones and buttons do not balloon on tablets. At a 844x390 phone 1 unit = 0.513 px.
	* Dead zones are fractions of the stick travel (Stick.Radius).
	* Look rates are degrees per touch pixel at TouchSensitivity 1.

	The right-hand cluster is anchored to the bottom-right corner and stays below the HUD's kill feed
	(3 lines), right of the bottom-centre prompt / kill cards and away from the crosshair; the move
	stick rests bottom-left, clear of the compact minimap; the MAP column starts below the designer HUD's
	mode label (Chat 41). Tests/CrossPlatform/TouchLayout.spec checks this for phones, tablets and
	portrait screens.
	INKWAVE has no touch input; these values are ours (Documentation/handoffs/23-cross-platform.md).
	(2026-10-14, GameplayNew HUD; reference/gameplay_new/PLAN.md D15, reference/gameplay_new_live/input) MELEE above
	RELOAD and SLIDE above SPECIAL in the right cluster (round buttons), EMOTE and BOARD below the HUD's live map card
	(HUD buttons like INSPECT; BOARD toggles the leaderboard through InputController:ToggleBoard). The right cluster now
	reaches above the old 3-line kill feed band of Chat 14's HUD, which is gone: TouchLayout's KillFeed zone mirrors the
	designer HUD's top-right feed. Off when InputConfig.GameplayNew is false.
	Owner: Chat 23.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)
local InputConfig = require(script.Parent.InputConfig)

local GAMEPLAY_NEW = InputConfig.GameplayNew == true -- (2026-10-14)

export type ButtonSpec = {
	Action: string, -- InputController action fed through SetVirtualAction
	Anchor: Vector2, -- scale of the touch layer
	Offset: Vector2, -- design units from the anchor to the button centre
	Size: number, -- diameter, design units
	DragLook: boolean, -- dragging the finger that holds the button also turns the camera
}

-- Paint / hit order: earlier buttons win when two hit areas overlap at equal distance.
-- Wave H (Chat 32): Reload (right cluster, over the gap between FIRE and SPECIAL). The weapon slots are
-- the match HUD's tappable Item buttons (Chat 34's GameplayHUDScreen -> WeaponController:SwitchSlot), so
-- the touch layer has no slot buttons of its own. (2026-10-07) Zoom (above FIRE, left of RELOAD).
-- (2026-10-14, GameplayNew) + Melee and Slide (the HUD's Quick Melee / Slide).
local BUTTON_ORDER = { "Fire", "Squid", "Jump", "SubWeapon", "Special", "Reload", "Zoom" }
if GAMEPLAY_NEW then
	table.insert(BUTTON_ORDER, "Melee")
	table.insert(BUTTON_ORDER, "Slide")
end

local BUTTONS: { [string]: ButtonSpec } = {
	-- Main thumb position: hold to fire, drag to aim while firing.
	Fire = {
		Action = "Fire",
		Anchor = Vector2.new(1, 1),
		Offset = Vector2.new(-266, -120),
		Size = 180,
		DragLook = true,
	},
	-- Hold to swim (or toggle with the ToggleSquid setting, handled by InputController); drag steers.
	Squid = {
		Action = "Squid",
		Anchor = Vector2.new(1, 1),
		Offset = Vector2.new(-441, -95),
		Size = 130,
		DragLook = true,
	},
	Jump = {
		Action = "Jump",
		Anchor = Vector2.new(1, 1),
		Offset = Vector2.new(-91, -95),
		Size = 130,
		DragLook = false,
	},
	-- Hold to aim (drag turns the camera), release to throw.
	SubWeapon = {
		Action = "SubWeapon",
		Anchor = Vector2.new(1, 1),
		Offset = Vector2.new(-441, -245),
		Size = 116,
		DragLook = true,
	},
	-- Tap; lit while the record's SpecialReady is true, filled by SpecialCharge.
	Special = {
		Action = "Special",
		Anchor = Vector2.new(1, 1),
		Offset = Vector2.new(-91, -245),
		Size = 116,
		DragLook = false,
	},
	-- Wave H (Chat 32, WAVE_H.md §4.8): reload the magazine from the ink tank (tap).
	Reload = {
		Action = "Reload",
		Anchor = Vector2.new(1, 1),
		Offset = Vector2.new(-200, -272),
		Size = 84, -- >= 82: the 44 px hit target on 640x360 phones
		DragLook = false,
	},
	-- (2026-10-07) Aim down the sights: a tap zooms in, the next tap zooms out (InputConfig Zoom ToggleOn;
	-- the ring lights while zoomed). Above FIRE, level with RELOAD (no higher: the kill feed starts just above),
	-- between BOMB and RELOAD: one thumb hop from the trigger.
	Zoom = {
		Action = "Zoom",
		Anchor = Vector2.new(1, 1),
		Offset = Vector2.new(-330, -272),
		Size = 84,
		DragLook = false,
	},
}
-- (2026-10-14, GameplayNew D15) The quick melee (tap; RELOAD's size, right above it) and the slide (tap; above SPECIAL,
-- at the cluster's right edge, a little larger: it is used on the move; 94, not 100, so a thumb on SPECIAL's top edge
-- still hits SPECIAL: TouchLayout.hitTest picks the nearest centre).
if GAMEPLAY_NEW then
	BUTTONS.Melee = {
		Action = "Melee",
		Anchor = Vector2.new(1, 1),
		Offset = Vector2.new(-200, -372),
		Size = 84,
		DragLook = false,
	}
	BUTTONS.Slide = {
		Action = "Slide",
		Anchor = Vector2.new(1, 1),
		Offset = Vector2.new(-91, -372),
		Size = 94,
		DragLook = false,
	}
end

return Immutable.deepFreeze({
	-- Touch pixels per design unit = clamp(HUD touch scale, Min, Max). Min equals the HUD's own floor.
	Scale = {
		Min = 0.35,
		Max = 0.72,
	},

	-- Extra hit radius around every button (design units): the visual stays small, the target does not.
	HitSlop = 14,

	Buttons = BUTTONS,
	ButtonOrder = BUTTON_ORDER,

	-- Dynamic move stick: appears where the left thumb lands (anywhere left of SplitX that is not a
	-- button or the map target); the vector uses a radial dead zone on the knob offset.
	Stick = {
		SplitX = 0.5, -- touches starting left of this fraction of the layer width drive the stick
		Radius = 110, -- knob travel for full deflection, design units
		BaseSize = 250, -- base ring diameter, design units
		KnobSize = 104,
		DeadZone = 0.12, -- inner radial dead zone (fraction of Radius)
		OuterDeadZone = 0.9, -- deflection that already counts as full
		FollowFinger = true, -- the base is dragged along when the finger leaves the ring
		-- Resting hint (drawn faintly while no thumb is down), bottom-left.
		IdleAnchor = Vector2.new(0, 1),
		IdleOffset = Vector2.new(340, -200),
	},

	-- Right-side drag (and drags that start on a DragLook button) turn the camera through
	-- InputController:AddVirtualLook. InputController applies TouchSensitivity, InvertY and its own
	-- InputConfig.Touch.DegreesPerPixel; MobileController pre-scales the pixels by
	-- DegreesPerPixel / InputConfig.Touch.DegreesPerPixel so the rate below is what players get.
	Look = {
		DegreesPerPixel = 0.3, -- yaw; 2.5x the INKWAVE mouse rate (touch points are large)
		PitchScale = 0.8, -- vertical drags turn a little slower than horizontal ones
		ButtonDragSlop = 6, -- touch pixels a held DragLook button ignores (thumb jitter while pressing)
	},

	-- The MAP target is the HUD's compact minimap slot (top-left on touch; Chat 14 Minimap widget).
	-- When the HUD minimap frame is visible its live rect is used; otherwise this slot is used and a
	-- small MAP button (ButtonHeight tall) is drawn at its top.
	-- (Chat 41) The standalone MAP column (and the SETTINGS gear with it) also starts LabelGap HUD design px
	-- below the live bottom edge of the designer HUD's mode label ("CAPTURE THE FLAG" + its "FIRST TO 10!"
	-- goal line) when the label shares its columns: on some screens the slot alone touched the goal line.
	Map = {
		Anchor = Vector2.new(0, 0),
		Offset = Vector2.new(42, 84), -- plus the HUD's TopInset
		Size = Vector2.new(150, 278),
		ButtonHeight = 84,
		Toggle = true, -- tap opens, tap again closes (holding the corner while moving is impractical)
		LabelGap = 14,
	},

	-- (Chat 39) The in-round SETTINGS button (touch has no K / Start key and the HUD hides its key hints):
	-- a square, in HUD design px, Gap below the standalone MAP button in the same column (the old compact
	-- minimap slot, unused in wave H) on landscape screens, Gap right of it on portrait ones. A real
	-- GuiButton (its taps never reach the router); a tap opens the settings panel
	-- (UIController:OpenMenu("Settings")). Shown with the full controls (not while splatted).
	Settings = {
		Gap = 14,
		Size = 112, -- >= the 44 px touch target at the smallest HUD touch scale (0.4 on 640x360 phones)
	},

	-- (2026-10-10, gun inspect) The in-round INSPECT button (touch has no V / d-pad down and the HUD hides its
	-- "Inspect [V]" hint): a square like SETTINGS, in HUD design px, Gap after it: below SETTINGS on landscape
	-- screens, beside it on portrait ones (below would reach the centre banners of a small portrait phone); beside
	-- the HUD's live map card always below SETTINGS (beside it would cover the kill bar on portrait screens). A
	-- real GuiButton (its taps never reach the router); a tap is a press of Action (InputController:
	-- SetVirtualAction(Action, true), then false), so touch goes through V's rules. Shown with the full controls
	-- while the map is closed (not while splatted).
	Inspect = {
		Action = "Inspect",
		Gap = 14,
		Size = 112,
	},

	-- (2026-10-14, GameplayNew D15) The in-round EMOTE and BOARD buttons (touch has no B / Tab): INSPECT's look and size,
	-- in HUD design px, below the HUD's live map card, left-aligned with it, EMOTE first, Gap apart (the SETTINGS /
	-- INSPECT column beside the card would reach the resting move stick on phones). Without the card (the standalone MAP
	-- column: the map open, a HUD without a card) there are none. EMOTE is a press of Action, BOARD calls
	-- InputController:ToggleBoard (the board is Tab, which MatchHud reads; no InputConfig action). Shown with the full
	-- controls while the map is closed, like INSPECT. HudExtras = InputConfig.GameplayNew.
	Emote = {
		Action = "Emote",
		Gap = 14,
		Size = 112,
	},
	Board = {
		Gap = 14,
		Size = 112,
	},
	HudExtras = GAMEPLAY_NEW,

	-- Portrait screens: both clusters move up by this much (design units) to clear the bottom-centre
	-- prompt and kill-card band, which is as wide as a portrait phone; the standalone MAP button
	-- starts no higher than MapMinTop (HUD design px), below the HUD top bar, which is nearly as wide
	-- as the screen there.
	Portrait = {
		Lift = 270,
		MapMinTop = 170,
	},

	-- Actions that have no on-screen button: Super Jump targets are picked on the tactical map
	-- (MapController, Chat 13), which can call InputController:SetVirtualAction("SuperJumpN", ...).
	-- (2026-10-11) every teammate pin (SuperJump1..9) and the base (SuperJump0): the map pins every teammate now
	MapUiActions = {
		"SuperJump1",
		"SuperJump2",
		"SuperJump3",
		"SuperJump4",
		"SuperJump5",
		"SuperJump6",
		"SuperJump7",
		"SuperJump8",
		"SuperJump9",
		"SuperJump0",
	},

	-- (2026-10-10, gun inspect) Actions fed by the touch layer's real HUD buttons (not round buttons, not the MAP
	-- target): INSPECT. Tests/CrossPlatform/Coverage counts them as reachable on touch.
	-- (2026-10-14, GameplayNew) + EMOTE
	HudButtonActions = if GAMEPLAY_NEW then { "Inspect", "Emote" } else { "Inspect" },
})
