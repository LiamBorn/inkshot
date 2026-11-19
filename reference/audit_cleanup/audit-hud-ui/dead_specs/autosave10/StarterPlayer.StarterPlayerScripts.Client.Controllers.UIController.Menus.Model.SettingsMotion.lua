--!strict
--[[
	SettingsMotion — every time, easing and distance of the FinalSettings screen in one place (PLAN.md §5, M1-M15;
	the numbers are the preview's, reference/final_settings/preview/settings.js, which the user approved in the videos).
	User request 2026-11-02: "implement the SettingsPlan into Studio ... look at the plan of how its Animated, Tweened,
	and add the effects from the plan". Read by SettingsFinal (screen), FinalRows (rows) and SettingsInk (ink).

	Data: SettingsMotion.T.<Moment>.<Part> = { Time, Style, Dir, Delay?, Stagger?, From?, To?, Peak?, ... } (seconds,
	Enum.EasingStyle / EasingDirection names). Helpers:
	  SettingsMotion.info(spec, delayExtra?) -> TweenInfo
	  SettingsMotion.tween(object, spec, goal, delayExtra?) -> Tween      (created and played)
	  SettingsMotion.ease(spec, alpha) -> number                           (Step-driven motion: TweenService:GetValue)
	  SettingsMotion.at(spec, elapsed, index?) -> number 0..1              (eased progress of a staggered part)
	  SettingsMotion.bump(q) -> number                                     (sin(pi q): 0 -> 1 -> 0, for pops)
	  SettingsMotion.Fade                                                  (UIController.UI.Fade: capture / apply)
	  SettingsMotion.C                                                     (the design's colours)
	Nothing here runs by itself: no connections, no loops.
	Owner: lead session "SettingsPlan" (reference/final_settings/build/coordinator/CHANGES.md).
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

local SettingsMotion = {}

SettingsMotion.T = {
	-- M1 open (from OnReveal, after the SPAWN wipe)
	Open = {
		Background = s(0.15, "Quad", "Out"),
		Fades = s(0.22, "Cubic", "Out", { Delay = 0.04 }),
		TabFade = s(0.16, "Cubic", "Out", { Delay = 0.05, Stagger = 0.05 }),
		TabSlide = s(0.24, "Cubic", "Out", { Delay = 0.05, Stagger = 0.05, From = -26 }), -- px on X
		PanelFade = s(0.22, "Cubic", "Out", { Delay = 0.08 }),
		PanelScale = s(0.28, "Cubic", "Out", { Delay = 0.08, From = 0.97 }),
		HeaderFade = s(0.18, "Cubic", "Out", { Delay = 0.16 }),
		HeaderSlide = s(0.24, "Cubic", "Out", { Delay = 0.16, From = -10 }), -- px on Y
		RowFade = s(0.17, "Cubic", "Out", { Delay = 0.21, Stagger = 0.04 }),
		RowSlide = s(0.24, "Cubic", "Out", { Delay = 0.21, Stagger = 0.04, From = -16 }),
		BackFade = s(0.18, "Cubic", "Out", { Delay = 0.43 }),
		BackSlide = s(0.26, "Cubic", "Out", { Delay = 0.43, From = -30 }),
		FooterFade = s(0.16, "Cubic", "Out", { Delay = 0.47 }),
		FooterScale = s(0.26, "Back", "Out", { Delay = 0.47, From = 0.9 }),
		FocusRing = s(0.15, "Cubic", "Out", { Delay = 0.21 }), -- pad: the ring appears on row 1
	},
	-- M2 tab switch (dir = +1 moving down the rail, -1 up)
	Tab = {
		Grow = s(0.23, "Cubic", "Out"), -- height 117.73 -> 144.07, art cross-fade, the rail restacks
		Arrow = s(0.23, "Cubic", "Out", { From = -16 }),
		Pop = s(0.30, "Sine", "InOut", { Peak = 1.05 }), -- UIScale bump
		OldHeader = s(0.09, "Quad", "In", { To = -8 }), -- px x dir
		OldRows = s(0.09, "Quad", "In", { To = -12 }),
		NewHeaderFade = s(0.17, "Cubic", "Out", { Delay = 0.07 }),
		NewHeaderSlide = s(0.23, "Cubic", "Out", { Delay = 0.07, From = 10 }),
		NewRowFade = s(0.16, "Cubic", "Out", { Delay = 0.09, Stagger = 0.035 }),
		NewRowSlide = s(0.23, "Cubic", "Out", { Delay = 0.09, Stagger = 0.035, From = 16 }),
	},
	-- the splat on the left of the selected tab (user, 2026-11-02): jumps to the new tab and lands (InkSplat Stamp)
	-- Drops = 8 at full size: 6 thrown at the 0.6 splat knob, as the preview's landSel does
	SelectedSplat = { Size = 147, Rotation = -9, OffsetX = 8, OffsetY = 66, Drops = 8, Delay = 0.04, OpenDelay = 0.12 },
	-- M3 hover (mouse)
	Hover = s(0.12, "Quad", "Out", { Peak = 1.05, GlowFrom = 0.6, GlowTo = 0.1, TabNudge = 8, ArtBrighten = 1.3 }),
	-- M4 press (click, tap, A)
	Press = {
		Down = s(0.07, "Quad", "Out", { To = 0.94 }),
		Up = s(0.17, "Back", "Out"),
	},
	-- M5 slider
	Slider = {
		KnobGrow = s(0.12, "Quad", "Out", { Peak = 1.34 }),
		Nudge = s(0.16, "Cubic", "Out", { Steps = 5, RepeatDelay = 0.4, RepeatEvery = 0.08 }), -- +-5 per press (0-100 rows)
		ValuePop = s(0.16, "Sine", "InOut", { Peak = 1.12 }),
	},
	-- M6 toggle
	Toggle = {
		Flip = s(0.24, "Cubic", "Out", { Squash = 1.24 }),
		Flash = s(0.42, "Sine", "InOut", { Peak = 1.4 }), -- turning on: the glow flashes
	},
	-- M7 picker (the pick grows 112.15 x 45.12 -> 140.99 x 56 and turns green; neighbours re-flow every frame)
	Picker = {
		Select = s(0.23, "Cubic", "Out", { FromW = 112.15, FromH = 45.12, ToW = 140.99, ToH = 56, LabelFrom = 17, LabelTo = 26, Gap = 9.7 }),
		Pop = s(0.28, "Sine", "InOut", { Peak = 1.08 }),
	},
	-- M8 stepper (touch)
	Stepper = s(0.24, "Cubic", "Out", { Slide = 0.8, Nudge = 0.96 }),
	-- M10 rebind
	Rebind = {
		Sink = s(0.07, "Quad", "Out", { To = 4 }), -- px down
		Rise = s(0.14, "Quad", "Out"),
		PulseHz = 1.4,
		Timeout = 5,
		Pop = s(0.26, "Sine", "InOut", { Peak = 1.15 }),
		Shake = s(0.30, "Linear", "In", { Amplitude = 7, Swings = 3 }),
		RedGlow = s(0.60, "Sine", "InOut"),
	},
	-- M11 save (auto-save stays, D16; SAVE confirms)
	Save = {
		Pulse = s(0.52, "Sine", "InOut", { Peak = 1.2 }),
		ToastIn = s(0.24, "Back", "Out", { From = 24 }), -- px on Y
		ToastHold = 1.6,
		ToastOut = s(0.20, "Cubic", "In"),
	},
	-- M12 reset (SURE? first)
	Reset = {
		Arm = s(0.14, "Quad", "Out"),
		Stagger = 0.04,
		Slider = s(0.38, "Cubic", "Out"),
		Disarm = 3,
	},
	-- M13 close (no wipe): rows fold up bottom-first, then the screen fades and shrinks (x0.85 with ink on: the Dry)
	Close = {
		RowFold = s(0.11, "Cubic", "In", { Stagger = 0.022, To = -12 }),
		Screen = s(0.17, "Cubic", "In", { Delay = 0.12, To = 0.985, InkTo = 0.85 }),
	},
	-- M14 focus ring (pad)
	Focus = s(0.15, "Cubic", "Out", { Ring = 4 }),
	-- M15 scroll (wheel / D-pad page; touch keeps native momentum); soft edges while rows hide there (E8)
	Scroll = s(0.42, "Cubic", "Out", { MaxTime = 0.52, EdgeTop = 24, EdgeBottom = 30 }),
}

-- switches (read by SettingsFinal; nil counts as on): D25 the ink splats, D28 the corner splats round the frame
SettingsMotion.InkFx = true
SettingsMotion.CornerSplats = true

-- the design's colours (Figma FinalSettings)
SettingsMotion.C = {
	Green = Color3.fromHex("49f365"),
	Dark = Color3.fromHex("1f9c3c"), -- ink: the darker green under a flash
	Red = Color3.fromHex("ff3d5e"),
	Row = Color3.fromHex("262626"),
	RowHi = Color3.fromHex("303030"), -- row hover
	Desc = Color3.fromHex("bdbdbd"),
	Sub = Color3.fromHex("c8c8c8"), -- subtitle, inactive tab label, RESET label
	Off = Color3.fromHex("1a1a1a"), -- toggle off, unselected option
	Track = Color3.fromHex("151515"),
	Version = Color3.fromHex("6a6a6a"),
	DenyText = Color3.fromHex("ff6b7d"), -- a row's description while it denies
}

function SettingsMotion.info(spec: Spec, delayExtra: number?): TweenInfo
	return TweenInfo.new(spec.Time, (Enum.EasingStyle :: any)[spec.Style], (Enum.EasingDirection :: any)[spec.Dir], 0, false, (spec.Delay or 0) + (delayExtra or 0))
end

function SettingsMotion.tween(object: Instance, spec: Spec, goal: { [string]: any }, delayExtra: number?): Tween
	local tween = TweenService:Create(object, SettingsMotion.info(spec, delayExtra), goal)
	tween:Play()
	return tween
end

-- eased value of alpha 0..1 with the spec's curve (for motion stepped by the screen's own clock)
function SettingsMotion.ease(spec: Spec, alpha: number): number
	if alpha <= 0 then
		return 0
	elseif alpha >= 1 then
		return 1
	end
	return TweenService:GetValue(alpha, (Enum.EasingStyle :: any)[spec.Style], (Enum.EasingDirection :: any)[spec.Dir])
end

-- eased progress of part `index` (1-based) of a staggered moment, `elapsed` seconds after the moment began
function SettingsMotion.at(spec: Spec, elapsed: number, index: number?): number
	local start = (spec.Delay or 0) + (spec.Stagger or 0) * ((index or 1) - 1)
	return SettingsMotion.ease(spec, (elapsed - start) / spec.Time)
end

-- 0 -> 1 -> 0 over q = 0..1 (pops: scale = 1 + (Peak - 1) * bump(q))
function SettingsMotion.bump(q: number): number
	if q <= 0 or q >= 1 then
		return 0
	end
	return math.sin(math.pi * q)
end

SettingsMotion.Fade = Fade

return SettingsMotion
