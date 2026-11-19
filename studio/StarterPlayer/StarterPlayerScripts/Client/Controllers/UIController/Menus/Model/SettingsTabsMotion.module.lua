--!strict
--[[
	SettingsTabsMotion — every time, easing and distance of the NewInkShot Settings screen (five top tabs; Figma Splatoon UI ›
	NewInkShot 2400:367 / 728 / 1131 / 1386 / 1602) in one place: reference/settings_newinkshot/PLAN.md §5 (M1–M15), with the
	preview's numbers (reference/settings_newinkshot/preview/settingsnew.js, the videos the user approved). User, 2026-11-18:
	"Build it". The pace is the live SettingsMotion's (★ D3): the moments both screens have keep those numbers; the top tabs,
	the info panel, − / +, the dropdown, the swatch and the foot plates are new and use the same vocabulary.
	Read by Menus.Screens.SettingsTabs.

	Data: SettingsTabsMotion.T.<Moment>.<Part> = { Time, Style, Dir, Delay?, Stagger?, From?, To?, Peak?, ... } (seconds,
	Enum.EasingStyle / EasingDirection names; From / To are design px or scales as each comment says). Helpers (the same as
	SettingsMotion's):
	  SettingsTabsMotion.info(spec, delayExtra?) -> TweenInfo
	  SettingsTabsMotion.tween(object, spec, goal, delayExtra?) -> Tween      (created and played)
	  SettingsTabsMotion.ease(spec, alpha) -> number                           (Step-driven motion)
	  SettingsTabsMotion.at(spec, elapsed, index?) -> number 0..1              (eased progress of a staggered part)
	  SettingsTabsMotion.bump(q) -> number                                     (sin(pi q): pops are 1 + (Peak - 1) * bump)
	  SettingsTabsMotion.Fade                                                  (UIController.UI.Fade)
	  SettingsTabsMotion.C                                                     (the design's colours)
	Switches: InkFx = false (★ D4: no ink on NewInkShot screens), Blur = true (E2), HideSystems = true (★ D14).
	Nothing here runs by itself: no connections, no loops.
	Owner: the build's lead (reference/settings_newinkshot/build/lead/CHANGES.md).
]]

local TweenService = game:GetService("TweenService")

local Fade = require(script.Parent.Parent.Parent.UI.Fade) -- Model < Menus < UIController > UI.Fade

export type Spec = {
	Time: number,
	Style: string,
	Dir: string,
	Delay: number?,
	Stagger: number?,
	From: number?,
	To: number?,
	Peak: number?,
}

local function s(time: number, style: string, dir: string, extra: { [string]: any }?): Spec
	local spec: { [string]: any } = { Time = time, Style = style, Dir = dir }
	if extra ~= nil then
		for k, v in extra do
			spec[k] = v
		end
	end
	return spec :: any
end

local SettingsTabsMotion = {}

SettingsTabsMotion.T = {
	-- M1 open, from UiScreens' OnReveal (the SPAWN wipe's reveal; Speed 3, Hold 0.1)
	Open = {
		Squares = s(0.15, "Quad", "Out"), -- E1 the square overlay fades in
		Status = s(0.22, "Cubic", "Out", { Delay = 0.04 }), -- the status line (PC / console)
		TabFade = s(0.16, "Quad", "Out", { Delay = 0.05, Stagger = 0.05 }),
		TabSlide = s(0.24, "Cubic", "Out", { Delay = 0.05, Stagger = 0.05, From = -26 }), -- px on Y (the tabs drop in)
		PanelFade = s(0.22, "Cubic", "Out", { Delay = 0.08 }), -- the list, the divider and the info panel
		PanelScale = s(0.28, "Cubic", "Out", { Delay = 0.08, From = 0.97 }), -- UIScale, pivot at the top
		InfoFade = s(0.18, "Quad", "Out", { Delay = 0.16 }), -- the info header (title, underline, description)
		InfoSlide = s(0.24, "Cubic", "Out", { Delay = 0.16, From = -10 }), -- px on Y
		RowFade = s(0.17, "Quad", "Out", { Delay = 0.21, Stagger = 0.04 }),
		RowSlide = s(0.24, "Cubic", "Out", { Delay = 0.21, Stagger = 0.04, From = -16 }), -- px on Y
		CloseFade = s(0.18, "Quad", "Out", { Delay = 0.43 }), -- the X
		ClosePop = s(0.26, "Back", "Out", { Delay = 0.43, From = 0.9 }),
		FootFade = s(0.16, "Quad", "Out", { Delay = 0.47 }), -- LOBBY / RESET TAB when shown, the pad hint line
		FootPop = s(0.26, "Back", "Out", { Delay = 0.47, From = 0.9 }),
		Focus = s(0.15, "Cubic", "Out", { Delay = 0.21 }), -- pad: row 1 takes the outline
	},
	-- M2 tab switch (click, Q / E, LB / RB)
	Tab = {
		Swap = s(0.23, "Cubic", "Out"), -- plates white <-> #0A0514 42 %, labels navy <-> white (cross-fade), the shadow moves
		Pop = s(0.30, "Sine", "InOut", { Peak = 1.05 }), -- the new tab's UIScale
		OldRows = s(0.09, "Quad", "In", { To = -12 }), -- px on Y + fade
		NewRowFade = s(0.16, "Quad", "Out", { Delay = 0.09, Stagger = 0.035 }),
		NewRowSlide = s(0.23, "Cubic", "Out", { Delay = 0.09, Stagger = 0.035, From = 16 }), -- px on Y; the list scrolls to the top
		InfoOut = s(0.09, "Quad", "In", { To = -8 }), -- px on Y + fade
		InfoFade = s(0.17, "Quad", "Out", { Delay = 0.09 }), -- the tab's first row (★ D22)
		InfoSlide = s(0.23, "Cubic", "Out", { Delay = 0.09, From = 10 }),
		Preview = s(0.17, "Quad", "Out", { Delay = 0.07 }), -- CROSSHAIR's preview box fades in / out
	},
	-- M3 row hover (mouse) / M14 pad focus: the white 3 px outline (your TOGGLE MATCH INFO frame); the info header swaps (Tab.Info*)
	Hover = s(0.12, "Quad", "Out", { Peak = 1.05 }), -- outline fade in / out; M4 tabs and M5 the X / foot plates grow to Peak
	Focus = s(0.15, "Cubic", "Out"),
	-- M5 press (click, tap, A): the X, − / +, the toggle pill, the foot plates, a key
	Press = {
		Down = s(0.07, "Quad", "Out", { To = 0.94 }),
		Up = s(0.17, "Back", "Out"),
	},
	-- M6 toggle: the knob slides to the other end, stretches to 1.24 wide mid-way, pink <-> green cross at the middle
	Toggle = s(0.24, "Cubic", "Out", { Squash = 1.24 }),
	-- M7 slider − / +: the fill eases to the value, the value pops; held: repeats after 0.4 s every 0.08 s; drag: no tween
	Slider = {
		Nudge = s(0.16, "Cubic", "Out", { RepeatDelay = 0.4, RepeatEvery = 0.08 }),
		ValuePop = s(0.16, "Sine", "InOut", { Peak = 1.12 }),
		Release = s(0.10, "Quad", "Out"), -- a drag's fill settles on the stepped value
	},
	-- M9 dropdown: the list grows from the box (Y scale 0.92 -> 1 + fade), the arrow turns 180, options fade in 35 ms apart;
	-- the rows near the bottom open upward; a pick: highlight, fold (scale 0.96 + fade, +0.09), the value swaps and pops 1.08
	Dropdown = {
		Open = s(0.23, "Cubic", "Out", { From = 0.92 }),
		Option = s(0.16, "Quad", "Out", { Stagger = 0.035 }),
		Arrow = s(0.23, "Cubic", "Out", { To = 180 }),
		Fold = s(0.11, "Cubic", "In", { Delay = 0.09, To = 0.96 }),
		Pop = s(0.28, "Sine", "InOut", { Peak = 1.08 }),
		OptionH = 40, -- px per option
		Gap = 6, -- px between the box and the list
		Highlight = 0.88, -- the picked / current option's tint transparency (#040519 at 12 %)
	},
	-- M10 rebind (the live Rebind numbers)
	Rebind = {
		Sink = s(0.07, "Quad", "Out", { To = 4 }), -- px down
		Rise = s(0.14, "Quad", "Out"),
		PulseHz = 1.4, -- "PRESS A KEY": transparency 0 .. 0.56 (0.72 + 0.28 cos)
		Timeout = 5,
		Pop = s(0.26, "Sine", "InOut", { Peak = 1.15 }),
		Shake = s(0.30, "Linear", "In", { Amplitude = 7, Swings = 3 }), -- a key another action held moves here
		Unbind = s(0.12, "Quad", "In"), -- the trash: the keys shrink away
		Dash = s(0.17, "Quad", "Out"), -- "—" fades in
		Cancel = s(0.20, "Sine", "InOut", { Peak = 1.08 }), -- Esc / B: the old key comes back with a small pop
	},
	-- M11 scroll: a wheel notch = 90 px; drag follows the finger; the thumb only when the tab is longer than the panel (★ D17)
	Scroll = s(0.42, "Cubic", "Out", { Step = 90, Margin = 18 }),
	-- M12 close (X, K, Backspace, pad B), no wipe: the visible rows fold bottom-first, then the window fades + shrinks
	Close = {
		RowFold = s(0.11, "Cubic", "In", { Stagger = 0.022, To = -12 }),
		Window = s(0.17, "Cubic", "In", { Delay = 0.12, To = 0.985 }),
		Lobby = s(0.15, "Quad", "Out"), -- the lobby HUD comes back, the blur lifts
	},
	-- M13 the COLOR swatch: a palette of 8 colours pops out under it; a pick recolours the swatch and the preview crosshair
	Palette = {
		Open = s(0.28, "Back", "Out", { From = 0.9 }),
		Fade = s(0.12, "Quad", "Out"),
		Fold = s(0.11, "Cubic", "In", { Delay = 0.08 }),
		Chip = 28, -- chip width (px), 30 tall, 34 apart, 8 px padding
	},
	-- M15 RESET TAB / LOBBY: pop in when usable; the first press arms SURE? / LEAVE? in pink, back after 3 s; RESET's second press
	-- glides every control back 40 ms apart (sliders 0.38 s), then RESET TAB leaves
	Foot = {
		In = s(0.28, "Back", "Out", { From = 0 }), -- UIScale 0 -> 1 + fade (Fade below)
		Fade = s(0.12, "Quad", "Out"),
		Arm = s(0.14, "Quad", "Out"),
		Disarm = 3,
		Stagger = 0.04,
		Slider = s(0.38, "Cubic", "Out"),
		Out = s(0.11, "Cubic", "In"),
	},
	-- E2 the world behind blurs (Lighting BlurEffect, Size from the gui attribute Blur, 12) and the lobby HUD hides
	Blur = s(0.15, "Quad", "Out", { Size = 12 }),
}

-- switches (read by SettingsTabs; nil counts as the default)
SettingsTabsMotion.InkFx = false -- ★ D4: no ink splats on this screen (the 11-17 NewInkShot rule); the SPAWN wipe stays
SettingsTabsMotion.Blur = true -- ★ D18 / E2
SettingsTabsMotion.HideSystems = true -- ★ D14: AUTO FIRE, SAFE AREA, SHOW VERIFIED BADGE, VISUALIZE SOUND EFFECTS stay unlisted

-- the design's colours (Figma NewInkShot Settings boards)
SettingsTabsMotion.C = {
	TabOn = Color3.fromHex("ffffff"), -- selected plate
	TabOff = Color3.fromHex("0a0514"), -- other plates, at TabOffAlpha
	TabOffAlpha = 0.42,
	TabLabelOn = Color3.fromHex("040a51"), -- navy
	TabLabelOff = Color3.fromHex("ffffff"),
	TabLabelShadow = Color3.fromHex("1c0a17"), -- 2, 2 at 80 % (white labels only)
	Face = Color3.fromHex("353545"), -- rows, foot plates
	Rim = Color3.fromHex("4a495e"),
	Title = Color3.fromHex("ffffff"),
	Caption = Color3.fromHex("9c9ba6"),
	Outline = Color3.fromHex("ffffff"), -- hover / focus
	Button = Color3.fromHex("fefefd"), -- − / + shapes, the trash
	Glyph = Color3.fromHex("020414"),
	Track = Color3.fromHex("22202c"),
	FillFrom = Color3.fromHex("02c3fe"),
	FillTo = Color3.fromHex("a6f2ff"), -- the fill's last ~21 px
	ValueText = Color3.fromHex("060707"),
	Pill = Color3.fromHex("00051a"),
	KnobOff = Color3.fromHex("f5017c"),
	KnobOnFrom = Color3.fromHex("04f3ae"),
	KnobOnTo = Color3.fromHex("0aec5d"),
	DropText = Color3.fromHex("040519"), -- dropdown value + arrow
	Panel = Color3.fromHex("00051b"), -- at PanelAlpha
	PanelAlpha = 0.45,
	Divider = Color3.fromHex("ffffff"), -- at 45 %
	Thumb = Color3.fromHex("adacb3"),
	InfoTitle = Color3.fromHex("ffffff"),
	Underline = Color3.fromHex("ffffff"), -- at 29 %
	Description = Color3.fromHex("b9b6bd"),
	Sure = Color3.fromHex("f5017c"), -- SURE? / LEAVE? (your pink)
	CloseRim = Color3.fromHex("f21b52"),
	CloseFace = Color3.fromHex("c21143"),
	PalettePanel = Color3.fromHex("00051a"),
}

-- the COLOR palette (M13), in order; the first is the default crosshair colour
SettingsTabsMotion.Swatches = {
	Color3.fromHex("ffffff"), Color3.fromHex("49f365"), Color3.fromHex("02c3fe"), Color3.fromHex("ffd21f"),
	Color3.fromHex("f5017c"), Color3.fromHex("ff8a1f"), Color3.fromHex("b07cff"), Color3.fromHex("000000"),
}

function SettingsTabsMotion.info(spec: Spec, delayExtra: number?): TweenInfo
	return TweenInfo.new(spec.Time, (Enum.EasingStyle :: any)[spec.Style], (Enum.EasingDirection :: any)[spec.Dir], 0, false, (spec.Delay or 0) + (delayExtra or 0))
end

function SettingsTabsMotion.tween(object: Instance, spec: Spec, goal: { [string]: any }, delayExtra: number?): Tween
	local tween = TweenService:Create(object, SettingsTabsMotion.info(spec, delayExtra), goal)
	tween:Play()
	return tween
end

-- eased value of alpha 0..1 with the spec's curve (for motion stepped by the screen's own clock)
function SettingsTabsMotion.ease(spec: Spec, alpha: number): number
	if alpha <= 0 then
		return 0
	elseif alpha >= 1 then
		return 1
	end
	return TweenService:GetValue(alpha, (Enum.EasingStyle :: any)[spec.Style], (Enum.EasingDirection :: any)[spec.Dir])
end

-- eased progress of part `index` (1-based) of a staggered moment, `elapsed` seconds after the moment began
function SettingsTabsMotion.at(spec: Spec, elapsed: number, index: number?): number
	local start = (spec.Delay or 0) + (spec.Stagger or 0) * ((index or 1) - 1)
	return SettingsTabsMotion.ease(spec, (elapsed - start) / spec.Time)
end

-- 0 -> 1 -> 0 over q = 0..1 (pops: scale = 1 + (Peak - 1) * bump(q))
function SettingsTabsMotion.bump(q: number): number
	if q <= 0 or q >= 1 then
		return 0
	end
	return math.sin(math.pi * q)
end

SettingsTabsMotion.Fade = Fade

return SettingsTabsMotion
