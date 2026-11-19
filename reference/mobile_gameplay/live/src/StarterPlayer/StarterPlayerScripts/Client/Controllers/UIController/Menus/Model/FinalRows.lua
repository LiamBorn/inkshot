--!strict
--[[
	FinalRows — the row controls of the FinalSettings screen (Figma FinalSettings General 1467:618, Audio 1508:44,
	Graphics 1508:229, Controls 1508:522 → "FinalSettings · Build", imported as Drafts.SettingsScreen_Final; user request
	2026-11-02 "implement the SettingsPlan into Studio ... look at the plan of how its Animated, Tweened, and add the
	effects from the plan"). reference/final_settings/PLAN.md §5 / §5a / §5b; the preview's slider / toggle / picker /
	stepper / keycap / buildRow (preview/settings.js) are the exact spec; build/CONTRACT.md §4.3.

	  local view = FinalRows.build(kind, prototype, item, binding, ctx)
	    kind       "Slider" | "Toggle" | "Picker" | "Stepper" | "Key" | "Header" | "Preview" (FinalRows.kindOf(item, device))
	    prototype  the template's List.Prototypes.<SliderRow | ToggleRow | PickerRow | KeyRow | HeaderRow | PreviewRow>
	               (a Stepper is built from the PickerRow); nil = FinalRows.prototype(kind), a code-built stand-in with the
	               CONTRACT §3 child names. It is cloned, never changed.
	    item       a FinalLayout item (the InkShotLayout Item shape + Desc, Hint / PadHint, Tint, Invert)
	    binding    the SettingsBinding (app.Settings)
	    ctx        { Ink: SettingsInk?, Motion: SettingsMotion?, Device: "Mouse" | "KeyboardMouse" | "Gamepad" | "Touch",
	                 Scale: number?, OnFocus: ((view) -> ())?, Sounds: any?,
	                 -- optional: PadStyle "Xbox" | "PlayStation", Clock () -> number, Manual true (specs step by hand),
	                 -- KeyBinds / KeyBindsController / Audio / CrosshairPreview (module, or false = the drawn cross),
	                 -- IsHeld (dir) -> boolean (slider repeat) }
	    -> View { Gui, Height, Kind, Item, Hit, Focusables, Step, Refresh, Activate, Adjust, Hover, ResetToDefault,
	              Inspect, IsBusy, Destroy }

	Motion (SettingsMotion.T): hover M3 (row #262626 -> #303030, the control grows / glows, 2 droplets flick off, I4),
	press M4 (0.94 then Back Out), slider M5 (knob x1.34 + glow while hovered or held, the value counts E7, ◀ ▶ +-5 with
	repeat after 0.4 s every 0.08 s, value pop 1.12, tinted fills, a plop of ink on release I7), toggle M6 (knob slide +
	squash 1.24, pill #1A1A1A <-> #49F365, ON / OFF cross-fade, glow flash x1.4, a burst at the knob on ON I5), picker M7
	(the pick grows 112 x 45 -> 141 x 56 and turns green, the others shrink and re-flow every frame, label 17 -> 26 px,
	pop 1.08, the pick lands on a splat I6), stepper M8 (label slides 80 % with a fade, arrows dim at the ends, nudge
	0.96, 3 droplets flick), rebind M10 (the face sinks 4 px, PRESS A KEY + glow pulse at 1.4 Hz E4 until a key comes or
	5 s pass; a reserved key shakes red and keeps listening; a key another action has: that cap shakes red E5 and shows
	its spare; the new key pops 1.15 and lands on a green splat I8), E11 UI sounds through ctx.Sounds.
	Every moment is a pure function of the clock: Step(now) paints it and returns true while something still moves. A
	view steps itself (one Heartbeat that exists only while it moves; ctx.Manual = true leaves stepping to the caller),
	so nothing runs while the screen is idle, except E4's pulse while a key listens.
	Transparency: rows never write Background / Image / Text / UIStroke transparency after build (UiScreens.Transitions
	and the screen's Fade own those). Alpha that changes with state (ON / OFF, glows, PRESS A KEY, option art) goes
	through a UIGradient on the part ("RowAlpha", or the part's own gradient), which neither of them touches.
	Keys: Shared.Input.KeyBinds + KeyBindsController, as SettingsInkShot (the D8 clash rule, reserved keys, the 5 s
	capture); pads show the fixed button glyph (Shared.Input.Glyphs). The crosshair preview is MatchHud's
	CrosshairPreview when it can be found, else a drawn cross (as SettingsInkShot).
	Owner: FinalSettings build, rows session fs-rows (2026-11-02; reference/final_settings/build/rows/CHANGES.md).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local Kit = require(script.Parent.Parent.Kit)
local SettingsLayout = require(script.Parent.SettingsLayout)
local SettingsMotion = require(script.Parent.SettingsMotion)

----------------------------------------------------------------------------------------------------------- design
-- FinalSettings 1467:618 in Figma px (the preview's BOARD.list / BOARD.rin): rows are 1341.89 wide
local ROW_W = 1341.89
local HEIGHT = { Row = 76.8, Header = 44, Preview = 150 }
local RIGHT = 1311.2 -- the controls' right edge, from the row's left
local C = SettingsMotion.C
local WHITE = Color3.new(1, 1, 1)
local INK_ON = Color3.fromHex("151515") -- key-cap text
local FILL_FROM = Color3.fromHex("b3ffc0") -- the fill's gradient runs #B3FFC0 -> #49F365
local HINT_GREY = Color3.fromHex("8a8a8a")
local HEADER_GREY = Color3.fromHex("c8c8c8")
local RULE = Color3.fromHex("333333")
local GLIDE = { Time = 0.32, Style = "Cubic", Dir = "Out" } -- a value changed elsewhere (the preview's set())
local SETTLE = { Time = 0.12, Style = "Quad", Dir = "Out" } -- the knob settles on the snapped value after a drag
local LISTEN = { Time = 0.16, Style = "Quad", Dir = "Out" }
local UNLISTEN = { Time = 0.10, Style = "Quad", Dir = "Out" }
local MOVED_HOLD = 0.45 -- a cap whose key was taken shows it for the shake, then its spare (the preview: 4.05 -> 4.5 s)
local FLICK_COOLDOWN = 0.35
-- volume sliders play a sample on release / nudge, so the player hears the new level (SettingsInkShot's cues)
local SAMPLE_CUE: { [string]: string } = {
	WeaponsVolume = "ShootShooter",
	MovementVolume = "StepInk",
	SfxVolume = "SplatSmall",
	MasterVolume = "ShootShooter",
	UiVolume = "UiClick",
}
-- the design's key-cap names (Figma: LSHIFT, LALT); the rest come from KeyBinds.DisplayName
local KEY_TEXT: { [string]: string } = {
	LeftShift = "LSHIFT",
	RightShift = "RSHIFT",
	LeftAlt = "LALT",
	RightAlt = "RALT",
	LeftControl = "LCTRL",
	RightControl = "RCTRL",
}
local PAD_FACE: { [string]: Color3 } = { -- the preview's face colours (Xbox)
	A = Color3.fromHex("3fb34f"),
	B = Color3.fromHex("e0473f"),
	X = Color3.fromHex("3d7fe0"),
	Y = Color3.fromHex("e6b621"),
}
local PAD_DARK = Color3.fromHex("2b2b2b")
local PAD_ARROW: { [string]: string } = { DPadUp = "▲", DPadDown = "▼", DPadLeft = "◀", DPadRight = "▶" }
local FONT_K = 1.155 -- FredokaOne draws Figma's Fredoka at 1.155 x its px (the importer's TextSize rule)

----------------------------------------------------------------------------------------------------------- small helpers
local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
local function bump(q: number): number
	if q <= 0 or q >= 1 then
		return 0
	end
	return math.sin(math.pi * q)
end
local function hexColor(value: any): Color3?
	if typeof(value) == "Color3" then
		return value
	elseif type(value) == "string" then
		local ok, color = pcall(Color3.fromHex, value)
		if ok then
			return color
		end
	end
	return nil
end
local function lighten(color: Color3, amount: number): Color3
	return Color3.new(math.min(1, color.R + amount), math.min(1, color.G + amount), math.min(1, color.B + amount))
end

local function findModule(root: Instance?, name: string): ModuleScript?
	if root == nil then
		return nil
	end
	local found = root:FindFirstChild(name, true)
	return if found ~= nil and found:IsA("ModuleScript") then found else nil
end
local function tryRequire(module: ModuleScript?): any
	if module == nil then
		return nil
	end
	local ok, result = pcall(function(): any
		return (require :: any)(module)
	end)
	return if ok then result else nil
end
local function playerScripts(): Instance?
	local player = Players.LocalPlayer
	return if player ~= nil then player:FindFirstChild("PlayerScripts") else nil
end
local function shared(): Instance?
	return ReplicatedStorage:FindFirstChild("Shared")
end
local function sharedModule(folder: string, name: string): any
	local root = shared()
	local holder = if root ~= nil then root:FindFirstChild(folder) else nil
	return tryRequire(if holder ~= nil then holder:FindFirstChild(name) :: ModuleScript? else nil)
end

-- a part by name: a direct child first, then anywhere below
local function part(root: Instance, name: string): GuiObject?
	local found = root:FindFirstChild(name) or root:FindFirstChild(name, true)
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

-- text on a TextLabel, or on a holder's Text / Shadow labels (the importer's two-layer text)
local function setText(holder: Instance?, text: string)
	if holder == nil then
		return
	end
	if holder:IsA("TextLabel") or holder:IsA("TextButton") or holder:IsA("TextBox") then
		if (holder :: any).Text ~= text then
			(holder :: any).Text = text
		end
		return
	end
	for _, name in { "Text", "Shadow" } do
		local label = holder:FindFirstChild(name)
		if label ~= nil and label:IsA("TextLabel") and label.Text ~= text then
			label.Text = text
		end
	end
end
local function textLabelOf(holder: Instance?): TextLabel?
	if holder == nil then
		return nil
	end
	if holder:IsA("TextLabel") then
		return holder
	end
	local label = holder:FindFirstChild("Text")
	return if label ~= nil and label:IsA("TextLabel") then label else nil
end

-- the colour a part shows: TextColor3 (text), ImageColor3 (pictures), BackgroundColor3 (frames)
local function colorOf(object: Instance): Color3
	if object:IsA("TextLabel") or object:IsA("TextButton") then
		return object.TextColor3
	elseif object:IsA("ImageLabel") or object:IsA("ImageButton") then
		return object.ImageColor3
	elseif object:IsA("GuiObject") then
		return object.BackgroundColor3
	end
	return WHITE
end
local function tint(object: Instance?, color: Color3)
	if object == nil then
		return
	end
	if object:IsA("TextLabel") or object:IsA("TextButton") then
		if object.TextColor3 ~= color then
			object.TextColor3 = color
		end
	elseif object:IsA("ImageLabel") or object:IsA("ImageButton") then
		if object.ImageColor3 ~= color then
			object.ImageColor3 = color
		end
	elseif object:IsA("GuiObject") then
		if object.BackgroundColor3 ~= color then
			object.BackgroundColor3 = color
		end
	end
end

-- A part's state alpha through a UIGradient (UiScreens.Transitions and Fade never touch gradients).
type Alpha = { Gradient: UIGradient, Base: NumberSequence?, Hide: number }
local function alphaOf(object: Instance): Alpha
	local gradient = object:FindFirstChildOfClass("UIGradient")
	local base: NumberSequence? = nil
	if gradient == nil then
		local made = Instance.new("UIGradient")
		made.Name = "RowAlpha"
		made.Parent = object
		gradient = made
	else
		base = gradient.Transparency
	end
	return { Gradient = gradient :: UIGradient, Base = base, Hide = -1 }
end
local function setHide(alpha: Alpha?, hide: number)
	if alpha == nil then
		return
	end
	local h = if hide == hide then math.floor(clamp01(hide) * 1000 + 0.5) / 1000 else 1
	if h == alpha.Hide then
		return
	end
	alpha.Hide = h
	local base = alpha.Base
	if base == nil then
		alpha.Gradient.Transparency = NumberSequence.new(h)
	else
		local points = {}
		for _, point in base.Keypoints do
			table.insert(points, NumberSequenceKeypoint.new(point.Time, point.Value + (1 - point.Value) * h))
		end
		alpha.Gradient.Transparency = NumberSequence.new(points)
	end
end
-- the same for a part and everything drawn under it (a gradient only reaches its own parent)
local function alphaTree(object: Instance, skip: Instance?): { Alpha }
	local set = { alphaOf(object) }
	for _, d in object:GetDescendants() do
		local skipped = skip ~= nil and (d == skip or d:IsDescendantOf(skip))
		if not skipped and (d:IsA("GuiObject") or d:IsA("UIStroke")) then
			table.insert(set, alphaOf(d))
		end
	end
	return set
end
local function setHideAll(set: { Alpha }?, hide: number)
	if set == nil then
		return
	end
	for _, alpha in set do
		setHide(alpha, hide)
	end
end

-- A UIScale for pops / squashes: the part's own (its authored Scale kept as the base) or a new "RowScale". UiScale's
-- "BigText" (a FitLine label drawn above 100 px) belongs to UiScale and is never taken.
type Scaler = { Scale: UIScale, Base: number }
local function scalerOf(object: Instance): Scaler
	for _, child in object:GetChildren() do
		if child:IsA("UIScale") and child.Name ~= "BigText" then
			return { Scale = child, Base = child.Scale }
		end
	end
	local made = Instance.new("UIScale")
	made.Name = "RowScale"
	made.Parent = object
	return { Scale = made, Base = 1 }
end
local function setScale(scaler: Scaler?, value: number)
	if scaler == nil then
		return
	end
	local v = math.floor(scaler.Base * value * 10000 + 0.5) / 10000
	if scaler.Scale.Scale ~= v then
		scaler.Scale.Scale = v
	end
end

-- A glow (E2): the authored picture is the design's rest look; a stronger copy fades in on top for hover and flashes
-- (a gradient can only take alpha away). level 0 = hidden, 1 = the authored glow, 2 = the brightest.
type Glow = { Base: { Alpha }, Hi: { Alpha }, Scales: { Scaler } }
local function glowOf(glow: GuiObject): Glow
	local hi = glow:Clone()
	hi.Name = "GlowHover"
	if hi:IsA("ImageLabel") or hi:IsA("ImageButton") then
		hi.ImageTransparency = math.min(hi.ImageTransparency, 0.1) -- set at build: the screen's fades read it as authored
	else
		hi.BackgroundTransparency = math.min(hi.BackgroundTransparency, 0.25)
	end
	glow.Visible = true
	hi.Visible = true
	hi.Parent = glow.Parent
	return { Base = alphaTree(glow), Hi = alphaTree(hi), Scales = { scalerOf(glow), scalerOf(hi) } }
end
local function setGlow(glow: Glow?, level: number, scale: number)
	if glow == nil then
		return
	end
	setHideAll(glow.Base, 1 - clamp01(level))
	setHideAll(glow.Hi, 1 - clamp01(level - 1))
	for _, scaler in glow.Scales do
		setScale(scaler, scale)
	end
end

----------------------------------------------------------------------------------------------------------- clock motion
-- An eased value driven by the view's clock (TweenService's curves through SettingsMotion.ease).
type Spec = { Time: number, Style: string, Dir: string, [string]: any }
type Anim = { From: number, To: number, At: number, Spec: Spec? }
local function newAnim(value: number): Anim
	return { From = value, To = value, At = -math.huge, Spec = nil }
end
local function animValue(motion: any, a: Anim, now: number): number
	local spec = a.Spec
	if spec == nil then
		return a.To
	end
	local u = (now - a.At) / math.max(spec.Time, 1e-3)
	if u >= 1 then
		a.Spec = nil
		a.From = a.To
		return a.To
	elseif u <= 0 then
		return a.From
	end
	return a.From + (a.To - a.From) * motion.ease(spec, u)
end
local function animTo(motion: any, a: Anim, to: number, spec: Spec, now: number, delay: number?)
	local current = animValue(motion, a, now)
	if a.Spec == nil and current == to then
		return
	end
	a.From = current
	a.To = to
	a.At = now + (delay or 0)
	a.Spec = spec
end
local function animSet(a: Anim, value: number)
	a.From = value
	a.To = value
	a.Spec = nil
end
local function animBusy(a: Anim, now: number): boolean
	local spec = a.Spec
	return spec ~= nil and now < a.At + spec.Time
end
-- a one-shot 0 -> 1 -> 0 (pops, flashes): { At, Time }
type Pulse = { At: number, Time: number }
local function newPulse(time: number): Pulse
	return { At = -math.huge, Time = time }
end
local function pulseValue(p: Pulse, now: number): number
	return bump((now - p.At) / p.Time)
end
local function pulseBusy(p: Pulse, now: number): boolean
	return now < p.At + p.Time
end
local function play(p: Pulse, now: number, time: number?)
	p.At = now
	if time ~= nil then
		p.Time = time
	end
end

----------------------------------------------------------------------------------------------------------- design boxes
-- Every part is placed in scale units; the maths runs in design px of the row (the preview's numbers).
type Box = { X: number, Y: number, W: number, H: number }
local function localBox(object: GuiObject, pw: number, ph: number): Box
	local size, position, anchor = object.Size, object.Position, object.AnchorPoint
	local w = size.X.Scale * pw + size.X.Offset
	local h = size.Y.Scale * ph + size.Y.Offset
	return {
		X = position.X.Scale * pw + position.X.Offset - anchor.X * w,
		Y = position.Y.Scale * ph + position.Y.Offset - anchor.Y * h,
		W = w,
		H = h,
	}
end

----------------------------------------------------------------------------------------------------------- settings rows
local SettingsConfig = sharedModule("Config", "SettingsConfig")

-- The SettingsLayout row of a field, or one read from SettingsConfig (a new field before its layout row).
local function rowFor(key: string?): any
	if key == nil then
		return nil
	end
	local row = SettingsLayout.findRow(key)
	if row ~= nil then
		return row
	end
	local fields = if SettingsConfig ~= nil then SettingsConfig.Fields else nil
	local field = if fields ~= nil then fields[key] else nil
	if field == nil then
		return nil
	end
	local kind = if field.Kind == "number" then "Slider" elseif field.Kind == "boolean" then "Toggle" else "Choice"
	local range = (field.Max or 1) - (field.Min or 0)
	return {
		Key = key,
		Kind = kind,
		Min = field.Min,
		Max = field.Max,
		Default = field.Default,
		Values = field.Values,
		Step = if kind == "Slider" then (if range >= 10 then 1 else 0.05) else nil,
	}
end

local function deviceName(ctx: any): string
	local device = ctx.Device
	if device == "Gamepad" or device == "Touch" then
		return device
	end
	return "KeyboardMouse"
end

----------------------------------------------------------------------------------------------------------- module
local FinalRows = {}
FinalRows.Kinds = table.freeze({ "Slider", "Toggle", "Picker", "Stepper", "Key", "Header", "Preview" })
FinalRows.Heights = table.freeze({ Row = HEIGHT.Row, Header = HEIGHT.Header, Preview = HEIGHT.Preview })
FinalRows.RowWidth = ROW_W
FinalRows.SampleCue = SAMPLE_CUE

-- The prototype each kind is cloned from (CONTRACT §3; a Stepper is built from the PickerRow).
FinalRows.PrototypeName = table.freeze({
	Slider = "SliderRow",
	Toggle = "ToggleRow",
	Picker = "PickerRow",
	Stepper = "PickerRow",
	Key = "KeyRow",
	Header = "HeaderRow",
	Preview = "PreviewRow",
})

-- The row kind for a FinalLayout item on `device` (pickers become steppers on touch, D13).
function FinalRows.kindOf(item: any, device: string?): string?
	local kind = item.Kind
	if kind == "Header" or kind == "Preview" then
		return kind
	elseif kind == "Bind" or kind == "Key" then
		return "Key"
	elseif kind ~= "Setting" then
		return nil
	end
	if type(item.RowKind) == "string" then
		return item.RowKind
	end
	local row = rowFor(item.Key)
	local touch = device == "Touch"
	if item.OnValue ~= nil then
		return "Toggle"
	elseif item.OptionLabels ~= nil or (row ~= nil and row.Kind == "Choice") then
		return if touch then "Stepper" else "Picker"
	elseif row ~= nil and row.Kind == "Toggle" then
		return "Toggle"
	end
	return "Slider"
end

-- How a slider shows its number: "Percent" (x100), "Decimal" (2 dp in 0.05 steps, "1.00"; FinalLayout's "Decimal2"),
-- "Number" (whole); FinalLayout's "Opacity" is Percent run backwards. No Display: by the SettingsLayout row's Format.
local function displayOf(item: any, row: any): string
	local display = item.Display
	if display == "Opacity" then
		return "Percent"
	elseif display == "Decimal2" then
		return "Decimal"
	elseif display == "Percent" or display == "Decimal" or display == "Number" then
		return display
	end
	if row ~= nil then
		return if row.Format == "Percent" then "Percent" elseif row.Format == "Multiplier" then "Decimal" else "Number"
	end
	return "Number"
end
-- a slider that runs backwards: it shows Min + Max - value (Outline Opacity 80 = CrosshairOutlineT 0.2)
local function invertedOf(item: any): boolean
	return item.Invert == true or item.Display == "Opacity"
end
FinalRows.displayOf = displayOf
FinalRows.invertedOf = invertedOf

-- The number a slider shows, in the game's units (D3).
function FinalRows.format(item: any, row: any, value: any): string
	local number = if type(value) == "number" then value else 0
	if invertedOf(item) then
		number = (if row ~= nil then row.Min or 0 else 0) + (if row ~= nil then row.Max or 1 else 1) - number
	end
	local display = displayOf(item, row)
	if display == "Percent" then
		return tostring(math.floor(number * 100 + 0.5))
	elseif display == "Decimal" then
		return string.format("%.2f", math.floor(number * 20 + 0.5) / 20)
	end
	return tostring(math.floor(number + 0.5))
end

-- Key-cap text for a key name ("LeftShift" -> "LSHIFT", "MouseButton1" -> "LMB").
function FinalRows.keyText(name: string?): string
	if name == nil or name == "" then
		return "—"
	end
	local text = KEY_TEXT[name :: string]
	if text ~= nil then
		return text
	end
	local KeyBinds = sharedModule("Input", "KeyBinds")
	if KeyBinds ~= nil and type(KeyBinds.DisplayName) == "function" then
		local ok, shown = pcall(KeyBinds.DisplayName, name)
		if ok and type(shown) == "string" then
			return shown
		end
	end
	return string.upper(name :: string)
end

-- How a pad glyph's text is drawn: A / B / X / Y round in their colours, the rest on a dark cap, "—" bare.
local function glyphLook(text: string): { Text: string, Round: boolean, Color: Color3? }
	if text == "—" or text == "" then
		return { Text = "—", Round = false, Color = nil }
	end
	local face = PAD_FACE[text]
	if face ~= nil then
		return { Text = text, Round = true, Color = face }
	end
	return { Text = text, Round = false, Color = PAD_DARK }
end
FinalRows.glyphLook = glyphLook

-- The fixed pad button of a bind action: { Text, Round, Color } ("—" for an action pads don't have).
function FinalRows.padGlyph(action: string?, style: string?): { Text: string, Round: boolean, Color: Color3? }
	local Glyphs = sharedModule("Input", "Glyphs")
	local none = { Text = "—", Round = false, Color = nil }
	if action == nil or Glyphs == nil or type(Glyphs.For) ~= "function" then
		return none
	end
	local ok, glyph = pcall(Glyphs.For, action, "Gamepad", style or "Xbox")
	if not ok or type(glyph) ~= "table" or type(glyph.Text) ~= "string" or glyph.Text == "" then
		return none
	end
	local keyCode = glyph.KeyCode
	local codeName = if typeof(keyCode) == "EnumItem" then keyCode.Name else ""
	if PAD_ARROW[codeName] ~= nil then
		return { Text = PAD_ARROW[codeName], Round = false, Color = PAD_DARK }
	end
	if glyph.Kind == "Face" then
		local face = PAD_FACE[glyph.Text]
		return { Text = if face ~= nil then glyph.Text else (glyph.Symbol or glyph.Text), Round = true, Color = face or glyph.Color or PAD_DARK }
	end
	if glyph.Kind == "Stick" and (codeName == "ButtonL3" or codeName == "ButtonR3") then
		return { Text = if codeName == "ButtonL3" then "L3" else "R3", Round = false, Color = PAD_DARK }
	end
	return { Text = glyph.Text, Round = false, Color = PAD_DARK }
end

----------------------------------------------------------------------------------------------------------- stand-in prototypes
-- Code-built rows with the CONTRACT §3 names, laid out like the preview (design px of a 1341.89 px row). Used until the
-- import lands, by specs, and as the fallback when a template misses a row.
local function make(className: string, props: { [string]: any }): any
	local object = Instance.new(className)
	for key, value in props do
		if key ~= "Parent" then
			(object :: any)[key] = value
		end
	end
	if props.Parent ~= nil then
		object.Parent = props.Parent
	end
	return object
end
local function placeIn(object: GuiObject, box: Box, pw: number, ph: number)
	object.AnchorPoint = Vector2.new(0.5, 0.5)
	object.Size = UDim2.fromScale(box.W / pw, box.H / ph)
	object.Position = UDim2.fromScale((box.X + box.W / 2) / pw, (box.Y + box.H / 2) / ph)
end
local function corner(parent: Instance, radius: UDim)
	make("UICorner", { CornerRadius = radius, Parent = parent })
end
local function standText(name: string, text: string, parent: Instance, x: number, centreY: number, w: number, size: number, color: Color3, align: Enum.TextXAlignment, pw: number, ph: number): TextLabel
	local label = make("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = Enum.Font.FredokaOne,
		Text = text,
		TextColor3 = color,
		TextScaled = true,
		TextXAlignment = align,
		Parent = parent,
	})
	local drawn = size * FONT_K -- one line at the importer's TextSize (x1.155)
	placeIn(label, { X = x, Y = centreY - drawn / 2, W = w, H = drawn }, pw, ph)
	return label
end
local function standRow(name: string, height: number): Frame
	local root = make("Frame", {
		Name = name,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(ROW_W, height),
	})
	root:SetAttribute("DesignWidth", ROW_W)
	root:SetAttribute("DesignHeight", height)
	root:SetAttribute("StandIn", true)
	return root
end
local function standBg(root: Frame, height: number)
	local bg = make("Frame", { Name = "Bg", BackgroundColor3 = C.Row, BorderSizePixel = 0, ZIndex = 1, Parent = root })
	placeIn(bg, { X = 0, Y = 0, W = ROW_W, H = height }, ROW_W, height)
	corner(bg, UDim.new(0, 8))
end
local function standTitles(root: Frame, height: number)
	local shift = (height - HEIGHT.Row) / 2 -- taller rows keep their title block centred
	standText("Title", "TITLE", root, 22.8, 14.2 + 0.605 * 24 + shift, 640, 24, WHITE, Enum.TextXAlignment.Left, ROW_W, height).ZIndex = 3
	standText("Desc", "Description", root, 24.68, 46 + 0.605 * 15 + shift, 640, 15, C.Desc, Enum.TextXAlignment.Left, ROW_W, height).ZIndex = 3
end

function FinalRows.prototype(kind: string): GuiObject
	local name = FinalRows.PrototypeName[kind] or kind
	local H = HEIGHT.Row
	if name == "SliderRow" then
		local root = standRow(name, H)
		standBg(root, H)
		standTitles(root, H)
		local valX = RIGHT - 30.46
		local trackX = valX - 47.1 - 445.12
		local ty = H / 2 - 0.55 - 5
		local track = make("Frame", { Name = "Track", BackgroundColor3 = C.Track, BorderSizePixel = 0, ZIndex = 3, Parent = root })
		placeIn(track, { X = trackX, Y = ty, W = 445.12, H = 10 }, ROW_W, H)
		corner(track, UDim.new(0.5, 0))
		local fill = make("Frame", { Name = "Fill", BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 4, Parent = root })
		placeIn(fill, { X = trackX, Y = ty, W = 10, H = 10 }, ROW_W, H)
		corner(fill, UDim.new(0.5, 0))
		make("UIGradient", { Color = ColorSequence.new(FILL_FROM, C.Green), Parent = fill })
		local knob = make("Frame", { Name = "Knob", BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 5, Parent = root })
		placeIn(knob, { X = trackX - 19.07 / 2, Y = H / 2 - 0.6 - 19.07 / 2, W = 19.07, H = 19.07 }, ROW_W, H)
		corner(knob, UDim.new(0.5, 0))
		standText("Value", "0", root, valX, 24.55 + 0.605 * 23, 60, 23, WHITE, Enum.TextXAlignment.Left, ROW_W, H).ZIndex = 3
		return root
	elseif name == "ToggleRow" then
		local root = standRow(name, H)
		standBg(root, H)
		standTitles(root, H)
		local pw, ph = 102.48, 41.28
		local px, py = RIGHT - pw, H / 2 - ph / 2 - 0.5
		local pill = make("Frame", { Name = "Pill", BackgroundColor3 = C.Off, BorderSizePixel = 0, ZIndex = 3, Parent = root })
		placeIn(pill, { X = px, Y = py, W = pw, H = ph }, ROW_W, H)
		corner(pill, UDim.new(0.5, 0))
		local glow = make("Frame", { Name = "Glow", BackgroundColor3 = C.Green, BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 2, Parent = pill })
		placeIn(glow, { X = -6, Y = -6, W = pw + 12, H = ph + 12 }, pw, ph)
		corner(glow, UDim.new(0.5, 0))
		standText("OnLabel", "ON", root, px + 19.56, py + 11.45 + 0.605 * 15, 40, 15, WHITE, Enum.TextXAlignment.Left, ROW_W, H).ZIndex = 4
		standText("OffLabel", "OFF", root, px + 51.36, py + 11.86 + 0.605 * 15, 40, 15, C.Desc, Enum.TextXAlignment.Left, ROW_W, H).ZIndex = 4
		local knob = make("Frame", { Name = "Knob", BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 5, Parent = root })
		placeIn(knob, { X = px + 1, Y = py + (ph - 40) / 2, W = 40, H = 40 }, ROW_W, H)
		corner(knob, UDim.new(0.5, 0))
		return root
	elseif name == "PickerRow" then
		local root = standRow(name, H)
		standBg(root, H)
		standTitles(root, H)
		local cy = H / 2 - 0.5
		local option = make("Frame", { Name = "Option", BackgroundColor3 = C.Off, BorderSizePixel = 0, ZIndex = 3, Parent = root })
		placeIn(option, { X = RIGHT - 140.99 - 9.7 - 112.15, Y = cy - 45.12 / 2, W = 112.15, H = 45.12 }, ROW_W, H)
		corner(option, UDim.new(0, 8))
		standText("Label", "OPTION", option, 0, 45.12 / 2, 112.15, 17, C.Desc, Enum.TextXAlignment.Center, 112.15, 45.12).ZIndex = 4
		local selected = make("Frame", { Name = "OptionSelected", BackgroundColor3 = C.Green, BorderSizePixel = 0, ZIndex = 3, Parent = root })
		placeIn(selected, { X = RIGHT - 140.99, Y = cy - 28, W = 140.99, H = 56 }, ROW_W, H)
		corner(selected, UDim.new(0, 8))
		local glow = make("Frame", { Name = "Glow", BackgroundColor3 = C.Green, BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 2, Parent = selected })
		placeIn(glow, { X = -8, Y = -8, W = 140.99 + 16, H = 56 + 16 }, 140.99, 56)
		corner(glow, UDim.new(0, 12))
		standText("Label", "PICK", selected, 0, 28, 140.99, 26, WHITE, Enum.TextXAlignment.Center, 140.99, 56).ZIndex = 4
		return root
	elseif name == "KeyRow" then
		local root = standRow(name, H)
		standBg(root, H)
		standTitles(root, H)
		local w, fh = 124, 45.84
		local cap = make("Frame", { Name = "Keycap", BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3, Parent = root })
		placeIn(cap, { X = RIGHT - w, Y = H / 2 - (fh + 4) / 2, W = w, H = fh + 4 }, ROW_W, H)
		local lip = make("Frame", { Name = "Lip", BackgroundColor3 = Color3.fromHex("7d7d7d"), BorderSizePixel = 0, ZIndex = 3, Parent = cap })
		placeIn(lip, { X = 0, Y = 4, W = w, H = fh }, w, fh + 4)
		corner(lip, UDim.new(0, 8))
		local face = make("Frame", { Name = "Face", BackgroundColor3 = Color3.fromHex("e9e9e9"), BorderSizePixel = 0, ZIndex = 4, Parent = cap })
		placeIn(face, { X = 0, Y = 0, W = w, H = fh }, w, fh + 4)
		corner(face, UDim.new(0, 8))
		standText("Label", "KEY", cap, 10, fh / 2 + 1, w - 20, 19, INK_ON, Enum.TextXAlignment.Center, w, fh + 4).ZIndex = 5
		return root
	elseif name == "HeaderRow" then
		local Hh = HEIGHT.Header
		local root = standRow(name, Hh)
		standText("Label", "HEADER", root, 22.8, Hh / 2, 400, 20, HEADER_GREY, Enum.TextXAlignment.Left, ROW_W, Hh).ZIndex = 3
		local rule = make("Frame", { Name = "Rule", BackgroundColor3 = RULE, BorderSizePixel = 0, ZIndex = 2, Parent = root })
		placeIn(rule, { X = 200, Y = Hh / 2 - 1, W = 800, H = 1.92 }, ROW_W, Hh)
		standText("Hint", "", root, ROW_W - 22 - 500, Hh / 2, 500, 15, HINT_GREY, Enum.TextXAlignment.Right, ROW_W, Hh).ZIndex = 3
		return root
	elseif name == "PreviewRow" then
		local Hp = HEIGHT.Preview
		local root = standRow(name, Hp)
		standBg(root, Hp)
		standTitles(root, Hp)
		local box = make("Frame", { Name = "PreviewBox", BackgroundColor3 = WHITE, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 3, Parent = root })
		placeIn(box, { X = RIGHT - 320, Y = (Hp - 118) / 2, W = 320, H = 118 }, ROW_W, Hp)
		corner(box, UDim.new(0, 10))
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromHex("7cb6e2"), Color3.fromHex("3a648c")), Parent = box })
		return root
	end
	error("FinalRows.prototype: unknown kind " .. tostring(kind), 2)
end

-- Every stand-in in a Folder named Prototypes (the template's List.Prototypes, until the import lands).
function FinalRows.prototypes(): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Prototypes"
	for _, kind in { "Slider", "Toggle", "Picker", "Key", "Header", "Preview" } do
		FinalRows.prototype(kind).Parent = folder
	end
	return folder
end

----------------------------------------------------------------------------------------------------------- views
-- live key-cap views (weak), so a cap whose key was taken can be found and shaken
local liveKeys: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local View = {}
View.__index = View

-- the screen's clock (ctx.Now; frozen in its previews and specs), else ctx.Clock, else os.clock
local function now(self: any): number
	local ctx = self._ctx
	local clock = if type(ctx.Now) == "function" then ctx.Now else ctx.Clock
	if type(clock) == "function" then
		return clock()
	end
	return os.clock()
end

local function motionOf(self: any): any
	return self._motion
end

-- the design box of `object` in row px (walks up to the row)
local function rowBox(self: any, object: Instance): Box
	if object == self.Gui then
		return { X = 0, Y = 0, W = self._dw, H = self._dh }
	end
	local parent = object.Parent :: Instance
	local pb = rowBox(self, parent)
	local b = localBox(object :: GuiObject, pb.W, pb.H)
	return { X = pb.X + b.X, Y = pb.Y + b.Y, W = b.W, H = b.H }
end
-- Client.UI.UiScale (feature detected): its FitLine re-fits an imported one-line label from the "BaseSize" attribute
local uiScaleModule: any = nil
local function refitLine(label: TextLabel)
	if uiScaleModule == nil then
		local client = script:FindFirstAncestor("Client")
		local ui = if client ~= nil then client:FindFirstChild("UI") else nil
		uiScaleModule = tryRequire(if ui ~= nil then ui:FindFirstChild("UiScale") :: ModuleScript? else nil) or false
	end
	if uiScaleModule and type(uiScaleModule.FitLine) == "function" then
		pcall(uiScaleModule.FitLine, label)
	end
end

-- writes `box` (row px) as scale units of `object`'s parent, keeping its AnchorPoint
local function place(self: any, object: GuiObject, box: Box)
	local parent = object.Parent :: Instance
	local pb = rowBox(self, parent)
	local anchor = object.AnchorPoint
	local size = UDim2.fromScale(box.W / pb.W, box.H / pb.H)
	local position = UDim2.fromScale((box.X - pb.X + anchor.X * box.W) / pb.W, (box.Y - pb.Y + anchor.Y * box.H) / pb.H)
	if object:IsA("TextLabel") and object:GetAttribute("FitLine") == true then
		-- UiScale's watcher re-fits a FitLine label from its BaseSize whenever its parent resizes (and draws text over
		-- 100 px through a "BigText" UIScale at BaseSize / k): BaseSize follows every size written here, and FitLine
		-- owns Size from there, so a live re-fit never snaps a row label back to its imported size
		if object:GetAttribute("BaseSize") ~= size then
			object:SetAttribute("BaseSize", size)
			object.Size = size
			refitLine(object)
		end
	elseif object.Size ~= size then
		object.Size = size
	end
	if object.Position ~= position then
		object.Position = position
	end
end
-- moves `object` into `holder`, keeping where it is on screen
local function adopt(self: any, object: GuiObject, holder: GuiObject)
	local box = rowBox(self, object)
	object.Parent = holder
	place(self, object, box)
end

local function onScreen(self: any): boolean
	local current: Instance? = self.Gui
	while current ~= nil do
		if current:IsA("GuiObject") then
			if not current.Visible then
				return false
			end
		elseif current:IsA("LayerCollector") then
			return current.Enabled
		end
		current = current.Parent
	end
	return false
end

local function sound(self: any, cue: string)
	local sounds = self._ctx.Sounds
	if sounds == nil then
		return
	end
	pcall(function()
		if type(sounds) == "function" then
			sounds(cue)
		elseif type(sounds) == "table" then
			if type(sounds.Play) == "function" then
				sounds:Play(cue)
			elseif type(sounds.Cue) == "function" then
				sounds.Cue(cue)
			end
		end
	end)
end

-- ink (I3-I9) through ctx.Ink; a missing ink, a hidden screen or a failing call never touches the row
local function ink(self: any, verb: string, target: Instance?, ...: any)
	local inkObject = self._ctx.Ink
	if inkObject == nil or target == nil or not onScreen(self) then
		return
	end
	local fn = inkObject[verb]
	if type(fn) ~= "function" then
		return
	end
	local args = table.pack(...)
	pcall(function()
		fn(inkObject, target, table.unpack(args, 1, args.n))
	end)
end

local function focus(self: any)
	local onFocus = self._ctx.OnFocus
	if type(onFocus) == "function" then
		task.spawn(onFocus, self)
	end
end

local function keyController(self: any): any
	local ctx = self._ctx
	if ctx.KeyBindsController ~= nil then
		return if ctx.KeyBindsController == false then nil else ctx.KeyBindsController
	end
	return tryRequire(findModule(playerScripts(), "KeyBindsController"))
end
local function capturing(self: any): boolean
	local controller = self._controller
	if controller == nil or type(controller.IsCapturing) ~= "function" then
		return false
	end
	local ok, busy = pcall(controller.IsCapturing, controller)
	return ok and busy == true
end

-- an item's per-device entry: under the screen's device name ("Mouse"), then the menus' ("KeyboardMouse")
local function perDevice(self: any, map: any): any
	if type(map) ~= "table" then
		return nil
	end
	local ctx = self._ctx
	local name = deviceName(ctx)
	local found = map[ctx.Device] or map[name]
	if found == nil and name == "KeyboardMouse" then
		found = map.Mouse
	end
	return found
end

-- the setting key this row edits on the current device (Sensitivity has one per device)
local function keyOf(self: any): string?
	local item = self.Item
	return perDevice(self, item.DeviceKeys) or item.Key
end
local function descOf(self: any): string
	local item = self.Item
	return perDevice(self, item.DeviceDesc) or item.Desc or ""
end
local function valueOf(self: any): any
	local key = self._key
	if key == nil then
		return nil
	end
	local value = self._binding:Value(key)
	if value == nil and self._row ~= nil then
		return self._row.Default
	end
	return value
end

local function later(self: any, at: number, fn: () -> ())
	table.insert(self._later, { At = at, Fn = fn })
end

-- a motion started: the screen steps this row (ctx.Wake), else the row steps itself while it moves
local function wake(self: any)
	if self._destroyed then
		return
	end
	self._busy = true
	local screenWake = self._ctx.Wake
	if type(screenWake) == "function" then
		local ok, err = pcall(screenWake, self)
		if not ok then
			warn("[FinalRows] ctx.Wake failed: " .. tostring(err))
		end
		return
	end
	if self._ctx.Manual == true or self._beat ~= nil then
		return
	end
	self._beat = RunService.Heartbeat:Connect(function()
		if self._destroyed then
			return
		end
		local ok, busy = pcall(self.Step, self, now(self))
		if (not ok or not busy) and self._beat ~= nil then
			self._beat:Disconnect()
			self._beat = nil
		end
	end)
end

-- M4: press down (0.94, 0.07 s Quad Out) and back (0.17 s Back Out once the down is done)
local function pressDown(self: any, a: Anim, t: number)
	local T = self._motion.T
	animTo(self._motion, a, T.Press.Down.To or 0.94, T.Press.Down, t)
	self._pressAt = t
	wake(self)
end
local function pressUp(self: any, a: Anim, t: number)
	local T = self._motion.T
	local wait = math.max(0, (self._pressAt or -math.huge) + T.Press.Down.Time - t)
	animTo(self._motion, a, 1, T.Press.Up, t + wait)
	wake(self)
end
local function tap(self: any, a: Anim, t: number)
	pressDown(self, a, t)
	pressUp(self, a, t)
end

----------------------------------------------------------------------------------------------------------- slider
local function sliderRow(self: any): any
	return self._row or { Min = 0, Max = 1, Default = 0 }
end
local function visualFraction(self: any, value: number): number
	local f = SettingsLayout.fraction(sliderRow(self), value)
	return if invertedOf(self.Item) then 1 - f else f
end
local function valueAtVisual(self: any, f: number): number
	local row = sliderRow(self)
	local vf = if invertedOf(self.Item) then 1 - f else f
	return (row.Min or 0) + vf * ((row.Max or 1) - (row.Min or 0))
end
-- display units: (value per shown unit, shown units per ◀ ▶ press, shown units per tick sound)
local function sliderUnits(self: any): (number, number, number)
	local row = sliderRow(self)
	local range = (row.Max or 1) - (row.Min or 0)
	local display = displayOf(self.Item, self._row)
	if display == "Percent" then
		return 0.01, self._motion.T.Slider.Nudge.Steps or 5, 5
	elseif display == "Decimal" then
		local step = row.Step or 0.05
		return step, 1, 5
	end
	local step = row.Step or 1
	return step, if range >= 100 then (self._motion.T.Slider.Nudge.Steps or 5) else 1, if range >= 20 then 5 else 1
end
local function shownNumber(self: any, value: number): number
	local row = sliderRow(self)
	local n = value
	if invertedOf(self.Item) then
		n = (row.Min or 0) + (row.Max or 1) - n
	end
	local unit = sliderUnits(self)
	return n / unit
end

local function playSample(self: any)
	local cue = SAMPLE_CUE[self._key or ""]
	if cue == nil then
		return
	end
	local audio = self._ctx.Audio
	if audio == nil then
		audio = tryRequire(findModule(playerScripts(), "AudioController"))
	end
	if type(audio) ~= "table" or type(audio.Play) ~= "function" then
		return
	end
	pcall(audio.Play, audio, cue)
end

local function buildSlider(self: any)
	local root = self.Gui
	local k = self._k
	local track = part(root, "Track")
	local fill = part(root, "Fill")
	local knob = part(root, "Knob")
	assert(track ~= nil and fill ~= nil and knob ~= nil, "SliderRow needs Track, Fill and Knob")
	k.Track, k.Fill, k.Knob = track, fill, knob
	k.Value = part(root, "Value")
	k.TrackBox = rowBox(self, track)
	k.FillBox = rowBox(self, fill)
	k.KnobBox = rowBox(self, knob)
	k.KnobScale = scalerOf(knob)
	k.ValueScale = if k.Value ~= nil then scalerOf(k.Value) else nil
	-- a green ring on the knob while it is hovered or held (M5)
	local ring = Instance.new("Frame")
	ring.Name = "KnobGlow"
	ring.BackgroundTransparency = 1
	ring.BorderSizePixel = 0
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(1, 1)
	ring.ZIndex = knob.ZIndex + 1
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0.5, 0)
	ringCorner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Glow"
	stroke.Color = C.Green
	stroke.Thickness = 0
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Enabled = false
	stroke.Parent = ring
	k.GlowAlpha = alphaOf(stroke)
	k.GlowStroke = stroke
	ring.Parent = knob
	-- tint (the R / G / B crosshair rows): a solid fill in the tint colour
	local tintColor = hexColor(self.Item.Tint)
	if tintColor ~= nil then
		local gradient = fill:FindFirstChildOfClass("UIGradient")
		if gradient ~= nil then
			gradient.Color = ColorSequence.new(tintColor)
			tint(fill, WHITE)
		else
			tint(fill, tintColor)
		end
	end
	k.Frac = newAnim(visualFraction(self, valueOf(self) or 0))
	k.Hov = newAnim(0)
	k.Drag = newAnim(0)
	k.ValuePop = newPulse(self._motion.T.Slider.ValuePop.Time)
	k.LastTick = nil
	k.TickAt = -math.huge
	k.SampleAt = -math.huge
	k.Shown = ""
	-- drags start anywhere on the track (and on the knob): an invisible area over the control, row-tall
	local area = Instance.new("Frame")
	area.Name = "DragArea"
	area.BackgroundTransparency = 1
	area.BorderSizePixel = 0
	area.Active = true
	area.AnchorPoint = Vector2.new(0.5, 0.5)
	area.ZIndex = math.max(knob.ZIndex, track.ZIndex) + 2
	area.Parent = root
	local tb = k.TrackBox
	local pad = math.max(k.KnobBox.W, 12)
	place(self, area, { X = tb.X - pad, Y = 0, W = tb.W + 2 * pad, H = self._dh })
	k.Area = area
	table.insert(self._conns, area.InputBegan:Connect(function(input: InputObject)
		local inputType = input.UserInputType
		if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
			self:_startDrag(input)
		end
	end))
	table.insert(self._conns, area.MouseEnter:Connect(function()
		self:Hover(true)
	end))
end

function View._dragTo(self: any, x: number)
	local k = self._k
	local track = k.Track :: GuiObject
	local width = track.AbsoluteSize.X
	if width <= 0 or self._key == nil then
		return
	end
	local f = clamp01((x - track.AbsolutePosition.X) / width)
	animSet(k.Frac, f) -- the fill follows the pointer with no tween (M5)
	local vf = if invertedOf(self.Item) then 1 - f else f
	self._binding:SetFraction(self._key, vf)
	wake(self)
end

function View._startDrag(self: any, input: InputObject)
	local k = self._k
	if self._destroyed or k.Dragging ~= nil or capturing(self) then
		return
	end
	local t = now(self)
	local T = self._motion.T
	k.Dragging = { Input = input, Mouse = input.UserInputType == Enum.UserInputType.MouseButton1 }
	animTo(self._motion, k.Drag, 1, T.Slider.KnobGrow, t)
	focus(self)
	self:_dragTo(input.Position.X)
	local function release()
		local drag = k.Dragging
		if drag == nil then
			return
		end
		k.Dragging = nil
		for _, connection in k.DragConns or {} do
			connection:Disconnect()
		end
		k.DragConns = nil
		local t2 = now(self)
		animTo(self._motion, k.Drag, 0, { Time = 0.16, Style = "Quad", Dir = "Out" }, t2)
		animTo(self._motion, k.Frac, visualFraction(self, valueOf(self) or 0), SETTLE, t2)
		ink(self, "Dot", k.Knob, C.Green, 3) -- I7: a plop of ink under the knob
		playSample(self)
		wake(self)
	end
	k.DragConns = {
		UserInputService.InputChanged:Connect(function(changed: InputObject)
			local drag = k.Dragging
			if drag == nil then
				return
			end
			if (drag.Mouse and changed.UserInputType == Enum.UserInputType.MouseMovement) or changed == drag.Input then
				self:_dragTo(changed.Position.X)
			end
		end),
		UserInputService.InputEnded:Connect(function(ended: InputObject)
			local drag = k.Dragging
			if drag == nil then
				return
			end
			if ended == drag.Input or (drag.Mouse and ended.UserInputType == Enum.UserInputType.MouseButton1) then
				release()
			end
		end),
	}
	k.Release = release
	wake(self)
end

local function nudgeSlider(self: any, direction: number, t: number, repeating: boolean): boolean
	local key, row = self._key, self._row
	if key == nil or row == nil then
		return false
	end
	local k = self._k
	local unit, perPress = sliderUnits(self)
	local sign = if direction < 0 then -1 else 1
	if invertedOf(self.Item) then
		sign = -sign
	end
	local current = valueOf(self)
	local base = if type(current) == "number" then current else row.Default
	local target = SettingsLayout.snap(row, math.clamp(base + sign * unit * perPress, row.Min or -math.huge, row.Max or math.huge))
	if not repeating then
		local T = self._motion.T.Slider.Nudge
		k.Repeat = { Dir = direction, Next = t + (T.RepeatDelay or 0.4) }
	end
	if target == base then
		return true -- at the end: handled, nothing moves
	end
	k.NextGlide = self._motion.T.Slider.Nudge
	self._binding:SetValue(key, target)
	play(k.ValuePop, t)
	if t - k.SampleAt > 0.25 then
		k.SampleAt = t
		playSample(self)
	end
	wake(self)
	return true
end

local function heldDirection(self: any, direction: number): boolean
	local isHeld = self._ctx.IsHeld
	if type(isHeld) == "function" then
		local ok, held = pcall(isHeld, direction)
		return ok and held == true
	end
	local left = direction < 0
	if UserInputService:IsKeyDown(if left then Enum.KeyCode.Left else Enum.KeyCode.Right) then
		return true
	end
	local ok, pad = pcall(function(): boolean
		return UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, if left then Enum.KeyCode.DPadLeft else Enum.KeyCode.DPadRight)
	end)
	return ok and pad
end

local function paintSlider(self: any, t: number): boolean
	local k = self._k
	local motion = self._motion
	local T = motion.T
	local f = animValue(motion, k.Frac, t)
	local tb, fb, kb = k.TrackBox, k.FillBox, k.KnobBox
	local cx = tb.X + clamp01(f) * tb.W
	place(self, k.Fill, { X = tb.X, Y = fb.Y, W = math.max(fb.H, clamp01(f) * tb.W), H = fb.H })
	place(self, k.Knob, { X = cx - kb.W / 2, Y = kb.Y, W = kb.W, H = kb.H })
	local hov = animValue(motion, k.Hov, t)
	local held = animValue(motion, k.Drag, t)
	local g = math.max(hov, held)
	setScale(k.KnobScale, 1 + ((T.Slider.KnobGrow.Peak or 1.34) - 1) * g)
	local px = self:_px()
	k.GlowStroke.Enabled = g > 0.01
	k.GlowStroke.Thickness = 3.5 * px * g
	setHide(k.GlowAlpha, 1 - 0.85 * g)
	-- E7: the number follows the fill
	local value = valueAtVisual(self, f)
	local text = FinalRows.format(self.Item, sliderRow(self), value)
	if k.Shown ~= text then
		k.Shown = text
		setText(k.Value, text)
	end
	setScale(k.ValueScale, 1 + ((T.Slider.ValuePop.Peak or 1.12) - 1) * pulseValue(k.ValuePop, t))
	-- E11: a tick every 5 (shown units)
	local _, _, tickUnits = sliderUnits(self)
	local tick = math.floor(shownNumber(self, value) / tickUnits + 1e-6)
	if k.LastTick ~= nil and tick ~= k.LastTick and t - k.TickAt > 0.03 then
		k.TickAt = t
		sound(self, "Tick")
	end
	k.LastTick = tick
	-- ◀ ▶ held: repeat after 0.4 s, every 0.08 s
	local busy = animBusy(k.Frac, t) or animBusy(k.Hov, t) or animBusy(k.Drag, t) or pulseBusy(k.ValuePop, t) or k.Dragging ~= nil
	local rep = k.Repeat
	if rep ~= nil then
		if not heldDirection(self, rep.Dir) then
			k.Repeat = nil
		else
			busy = true
			if t >= rep.Next then
				rep.Next = math.max(rep.Next + (T.Slider.Nudge.RepeatEvery or 0.08), t)
				nudgeSlider(self, rep.Dir, t, true)
			end
		end
	end
	return busy
end

----------------------------------------------------------------------------------------------------------- toggle
local function isOn(self: any, value: any): boolean
	local item = self.Item
	if item.OnValue ~= nil then
		if value == item.OnValue then
			return true
		end
		local off = if item.OffValue ~= nil then item.OffValue else false
		if type(value) == "number" and type(item.OnValue) == "number" and type(off) == "number" then
			return math.abs(value - item.OnValue) < math.abs(value - off)
		end
		return false
	end
	return value == true
end
local function onValueOf(self: any, on: boolean): any
	local item = self.Item
	if on then
		return if item.OnValue ~= nil then item.OnValue else true
	end
	return if item.OffValue ~= nil then item.OffValue else false
end

local function buildToggle(self: any)
	local root = self.Gui
	local k = self._k
	local pill = part(root, "Pill")
	local knob = part(root, "Knob")
	assert(pill ~= nil and knob ~= nil, "ToggleRow needs Pill and Knob")
	local onLabel, offLabel = part(root, "OnLabel"), part(root, "OffLabel")
	local glow = pill:FindFirstChild("Glow") or root:FindFirstChild("Glow")
	-- both labels are drawn; the state shows one through its gradient (the template ships the OFF one hidden)
	for _, label in { onLabel, offLabel } do
		if label ~= nil then
			label.Visible = true
		end
	end
	-- one holder for the whole control, so the press (M4) squashes it as one piece
	local holder = Instance.new("Frame")
	holder.Name = "Toggle"
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.ZIndex = pill.ZIndex
	holder.Parent = root
	place(self, holder, rowBox(self, pill))
	for _, object in { pill, knob, onLabel, offLabel } do
		if object ~= nil then
			adopt(self, object, holder)
		end
	end
	if glow ~= nil and glow:IsA("GuiObject") then
		-- the glow sits behind the pill (a child would draw on top of it: ZIndexBehavior Sibling)
		adopt(self, glow, holder)
		glow.ZIndex = pill.ZIndex - 1
	end
	k.Holder, k.Pill, k.Knob, k.On, k.Off = holder, pill, knob, onLabel, offLabel
	k.HolderScale = scalerOf(holder)
	k.KnobScale = scalerOf(knob)
	k.PillBox = rowBox(self, pill)
	k.KnobBox = rowBox(self, knob)
	k.OnAlpha = if onLabel ~= nil then alphaTree(onLabel) else nil
	k.OffAlpha = if offLabel ~= nil then alphaTree(offLabel) else nil
	if glow ~= nil and glow:IsA("GuiObject") then
		k.Glow = glowOf(glow)
	end
	k.State = isOn(self, valueOf(self))
	k.P = newAnim(if k.State then 1 else 0)
	k.Squash = newPulse(self._motion.T.Toggle.Flip.Time)
	k.Flash = newPulse(self._motion.T.Toggle.Flash.Time)
	k.Press = newAnim(1)
	k.PressTarget = k.Press
end

local function flipTo(self: any, on: boolean, t: number, write: boolean)
	local k = self._k
	if k.State == on then
		return
	end
	local T = self._motion.T
	k.State = on
	animTo(self._motion, k.P, if on then 1 else 0, T.Toggle.Flip, t)
	play(k.Squash, t)
	if on then
		play(k.Flash, t)
		later(self, t + 0.13, function()
			ink(self, "Press", k.Knob, C.Green, 6, 2.0) -- I5: a small burst at the knob
		end)
	end
	if write and self._key ~= nil then
		if not self._binding:SetValue(self._key, onValueOf(self, on)) then
			k.State = not on
			animTo(self._motion, k.P, if on then 0 else 1, T.Toggle.Flip, t)
		end
	end
	sound(self, "Toggle")
	wake(self)
end

local function paintToggle(self: any, t: number): boolean
	local k = self._k
	local motion = self._motion
	local T = motion.T
	local p = animValue(motion, k.P, t)
	local sq = pulseValue(k.Squash, t)
	local flash = pulseValue(k.Flash, t)
	local hov = animValue(motion, self._hov, t)
	tint(k.Pill, C.Off:Lerp(C.Green, clamp01(p)))
	local pb, kb = k.PillBox, k.KnobBox
	local inset = pb.H / 41.28
	local w = kb.W * (1 + ((T.Toggle.Flip.Squash or 1.24) - 1) * sq)
	local cx = pb.X + inset + kb.W / 2 + p * (pb.W - kb.W - 2 * inset)
	place(self, k.Knob, { X = cx - w / 2, Y = kb.Y, W = w, H = kb.H })
	setScale(k.KnobScale, 1 + 0.06 * hov)
	setHideAll(k.OnAlpha, 1 - p)
	setHideAll(k.OffAlpha, p)
	-- E2: the ON glow at its authored strength, brighter on hover; turning on flashes it x1.4
	setGlow(k.Glow, p * (1 + hov) + flash, 1 + ((T.Toggle.Flash.Peak or 1.4) - 1) * flash)
	setScale(k.HolderScale, animValue(motion, k.Press, t))
	return animBusy(k.P, t) or pulseBusy(k.Squash, t) or pulseBusy(k.Flash, t) or animBusy(k.Press, t)
end

----------------------------------------------------------------------------------------------------------- picker / stepper values
local function pickerValues(self: any): ({ any }, { string })
	local item, row = self.Item, self._row
	local values: { any } = {}
	if type(item.Values) == "table" then
		values = item.Values
	elseif row ~= nil and row.Kind == "Choice" then
		values = row.Values or {}
	elseif row ~= nil and row.Kind == "Toggle" then
		values = { if item.OffValue ~= nil then item.OffValue else false, if item.OnValue ~= nil then item.OnValue else true }
	end
	local labels: { string } = {}
	for index, value in values do
		local label = if type(item.OptionLabels) == "table" then item.OptionLabels[index] else nil
		if label == nil and row ~= nil and row.ValueLabels ~= nil then
			label = row.ValueLabels[tostring(value)]
		end
		labels[index] = label or string.upper(tostring(value))
	end
	return values, labels
end
local function indexOf(values: { any }, value: any): number
	for index, v in values do
		if v == value then
			return index
		end
	end
	return 1
end

local function textWidth(text: string, size: number): number
	local ok, bounds = pcall(function(): Vector2
		return TextService:GetTextSize(text, math.max(1, math.floor(size * 4 + 0.5)), Enum.Font.FredokaOne, Vector2.new(100000, 100000))
	end)
	return if ok then bounds.X / 4 else #text * size * 0.62
end

-- a label whose size can change (`size` = Figma px): TextScaled boxes are one line tall at the drawn size (x1.155),
-- fixed ones change TextSize
local function sizeLabel(self: any, label: GuiObject, centre: Vector2, width: number, size: number)
	local drawn = size * FONT_K
	local textLabel = textLabelOf(label)
	if textLabel ~= nil and not textLabel.TextScaled then
		textLabel.TextSize = math.max(1, math.floor(drawn * self:_px() + 0.5))
	end
	place(self, label, { X = centre.X - width / 2, Y = centre.Y - drawn / 2, W = width, H = drawn })
end

-- An option's picture: the template's button holds an Art picture (its layout as shares of the option box), a stand-in
-- is the frame itself. Labels and glows stay out (they are drawn on their own).
local function artOf(source: GuiObject, name: string): GuiObject
	local art = source:FindFirstChild("Art")
	local clone: GuiObject
	if art ~= nil and art:IsA("GuiObject") then
		clone = art:Clone()
	else
		clone = source:Clone()
		for _, child in clone:GetChildren() do
			if child.Name == "Label" or child.Name == "Glow" or child.Name == "GlowHover" then
				child:Destroy()
			end
		end
		clone.AnchorPoint = Vector2.new(0.5, 0.5)
		clone.Position = UDim2.fromScale(0.5, 0.5)
		clone.Size = UDim2.fromScale(1, 1)
	end
	clone.Name = name
	clone.Visible = true
	return clone
end

-- buttons inside a part (the template's ImageButtons: Keycap, Option) don't take the row's input away: they press it
local function routeButtons(self: any, root: Instance, fn: () -> ())
	for _, d in root:GetDescendants() do
		if d:IsA("GuiButton") then
			d.Selectable = false
			table.insert(self._conns, d.Activated:Connect(fn))
		end
	end
end

----------------------------------------------------------------------------------------------------------- picker
local function buildPicker(self: any)
	local root = self.Gui
	local k = self._k
	local option = part(root, "Option")
	local selected = part(root, "OptionSelected")
	assert(option ~= nil and selected ~= nil, "PickerRow needs Option and OptionSelected")
	local ob, sb = rowBox(self, option), rowBox(self, selected)
	-- the options end at the controls' right edge (the template's two sample options sit further left)
	k.Right = self._right
	k.CentreY = sb.Y + sb.H / 2
	local spec = self._motion.T.Picker.Select
	k.Kp = sb.H / (spec.ToH or 56) -- the picker's size against the design (1 on the board)
	local values, labels = pickerValues(self)
	k.Values = values
	k.Index = indexOf(values, valueOf(self))
	k.Opts = {}
	local optionLabel = option:FindFirstChild("Label", true)
	for index, value in values do
		local holder = Instance.new("TextButton")
		holder.Name = "Option" .. index
		holder.Text = ""
		holder.AutoButtonColor = false
		holder.BackgroundTransparency = 1
		holder.BorderSizePixel = 0
		holder.Selectable = false
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.ZIndex = math.max(option.ZIndex, selected.ZIndex)
		holder.Parent = root
		place(self, holder, ob)
		-- the template's Option / OptionSelected are buttons holding Art (+ Glow) + Label: only their pictures come
		-- in (a nested button would take the click); each keeps its layout as shares of its option box
		local dark = artOf(option, "Dark")
		local green = artOf(selected, "Green")
		local glow = selected:FindFirstChild("Glow")
		local glowCopy: GuiObject? = nil
		if glow ~= nil and glow:IsA("GuiObject") then
			glowCopy = glow:Clone()
			;(glowCopy :: GuiObject).Name = "Glow"
		end
		local layer = 1
		for _, art in { glowCopy, dark, green } do
			if art ~= nil then
				art.ZIndex = layer -- the glow behind the art (a child would draw on top: ZIndexBehavior Sibling)
				layer += 1
				art.Parent = holder
			end
		end
		local label: GuiObject
		if optionLabel ~= nil and optionLabel:IsA("GuiObject") then
			label = optionLabel:Clone()
		else
			label = make("TextLabel", { BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = C.Desc })
		end
		label.Name = "Label"
		label.Visible = true
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.ZIndex = layer
		label.Parent = holder
		routeButtons(self, holder, function()
			self:Activate(holder)
		end)
		local textLabel = textLabelOf(label)
		if textLabel ~= nil then
			textLabel.TextXAlignment = Enum.TextXAlignment.Center
		end
		setText(label, labels[index])
		-- widths from the text as Roblox draws it (x1.155), with the preview's padding
		local lw17 = textWidth(labels[index], (spec.LabelFrom or 17) * FONT_K)
		local lw26 = textWidth(labels[index], (spec.LabelTo or 26) * FONT_K)
		local o = {
			Holder = holder,
			Dark = dark,
			Green = green,
			Label = label,
			Text = labels[index],
			Value = value,
			DarkAlpha = alphaTree(dark),
			GreenAlpha = alphaTree(green),
			Glow = if glowCopy ~= nil then glowOf(glowCopy) else nil,
			Scale = scalerOf(holder),
			Sel = newAnim(if index == k.Index then 1 else 0),
			Hov = newAnim(0),
			Pop = newPulse(self._motion.T.Picker.Pop.Time),
			Press = newAnim(1),
			WU = math.max(spec.FromW or 112.15, lw17 + 36),
			WS = math.max(spec.ToW or 140.99, lw26 + 40),
		}
		table.insert(k.Opts, o)
		table.insert(self._conns, holder.MouseEnter:Connect(function()
			animTo(self._motion, o.Hov, 1, self._motion.T.Hover, now(self))
			self:Hover(true)
			wake(self)
		end))
		table.insert(self._conns, holder.MouseLeave:Connect(function()
			animTo(self._motion, o.Hov, 0, self._motion.T.Hover, now(self))
			wake(self)
		end))
		table.insert(self._conns, holder.InputBegan:Connect(function(input: InputObject)
			local inputType = input.UserInputType
			if (inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch) and not capturing(self) then
				pressDown(self, o.Press, now(self))
			end
		end))
		table.insert(self._conns, holder.InputEnded:Connect(function(input: InputObject)
			local inputType = input.UserInputType
			if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
				pressUp(self, o.Press, now(self))
			end
		end))
		table.insert(self._conns, holder.Activated:Connect(function()
			self:Activate(holder)
		end))
	end
	option.Visible = false
	selected.Visible = false
end

local function selectOption(self: any, index: number, t: number, write: boolean)
	local k = self._k
	local o = k.Opts[index]
	if o == nil then
		return
	end
	local T = self._motion.T
	if index == k.Index then
		play(o.Pop, t)
		ink(self, "Press", o.Holder, C.Green, 7) -- I3: a press that changes nothing still splats
		wake(self)
		return
	end
	k.Index = index
	for j, other in k.Opts do
		animTo(self._motion, other.Sel, if j == index then 1 else 0, T.Picker.Select, t)
	end
	play(o.Pop, t)
	later(self, t + 0.06, function()
		ink(self, "Land", o.Holder, C.Green, { Size = 1.45, Hold = 0.12, Fade = 0.3, Drops = 6 }) -- I6
	end)
	if write and self._key ~= nil then
		self._binding:SetValue(self._key, o.Value)
	end
	sound(self, "Select")
	wake(self)
end

local function paintPicker(self: any, t: number): boolean
	local k = self._k
	local motion = self._motion
	local spec = motion.T.Picker.Select
	local kp = k.Kp
	local fromH, toH = spec.FromH or 45.12, spec.ToH or 56
	local labelFrom, labelTo = spec.LabelFrom or 17, spec.LabelTo or 26
	local popPeak = (motion.T.Picker.Pop.Peak or 1.08) - 1
	local hoverPeak = (motion.T.Hover.Peak or 1.05) - 1
	local right = k.Right
	local busy = false
	for index = #k.Opts, 1, -1 do
		local o = k.Opts[index]
		local p = animValue(motion, o.Sel, t)
		local hov = animValue(motion, o.Hov, t)
		local w = (o.WU + (o.WS - o.WU) * p) * kp
		local h = (fromH + (toH - fromH) * p) * kp
		local x = right - w
		place(self, o.Holder, { X = x, Y = k.CentreY - h / 2, W = w, H = h })
		setScale(o.Scale, (1 + hoverPeak * hov + popPeak * pulseValue(o.Pop, t)) * animValue(motion, o.Press, t))
		setHideAll(o.DarkAlpha, p)
		setHideAll(o.GreenAlpha, 1 - p)
		setGlow(o.Glow, p * (1 + hov), 1) -- E2: the pick's glow, brighter on hover
		local size = (labelFrom + (labelTo - labelFrom) * p) * kp
		sizeLabel(self, o.Label, Vector2.new(x + w / 2, k.CentreY), w, size)
		local textLabel = textLabelOf(o.Label)
		if textLabel ~= nil then
			tint(textLabel, C.Desc:Lerp(WHITE, math.max(p, hov)))
		end
		right = x - (spec.Gap or 9.7) * kp
		busy = busy or animBusy(o.Sel, t) or animBusy(o.Hov, t) or pulseBusy(o.Pop, t) or animBusy(o.Press, t)
	end
	return busy
end

----------------------------------------------------------------------------------------------------------- stepper (touch)
local function arrowButton(self: any, name: string, glyph: string, holder: GuiObject, box: Box, z: number): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = glyph
	button.Font = Enum.Font.FredokaOne
	button.TextScaled = true
	button.TextColor3 = WHITE
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	button.Selectable = false
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.ZIndex = z
	button.Parent = holder
	place(self, button, box)
	return button
end

local function buildStepper(self: any)
	local root = self.Gui
	local k = self._k
	local option = part(root, "Option")
	assert(option ~= nil, "a stepper needs the PickerRow's Option")
	local selected = part(root, "OptionSelected")
	local ref = if selected ~= nil then rowBox(self, selected) else rowBox(self, option)
	local right = self._right -- the controls' right edge
	local kp = ref.H / 56
	local w, h = 232 * kp, 46 * kp
	local cy = ref.Y + ref.H / 2
	local box: Box = { X = right - w, Y = cy - h / 2, W = w, H = h }
	local holder = Instance.new("Frame")
	holder.Name = "Stepper"
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.ZIndex = option.ZIndex
	holder.Parent = root
	place(self, holder, box)
	local art = artOf(option, "Art")
	art.ZIndex = 1
	art.Parent = holder
	local clip = Instance.new("Frame")
	clip.Name = "Clip"
	clip.BackgroundTransparency = 1
	clip.BorderSizePixel = 0
	clip.ClipsDescendants = true
	clip.AnchorPoint = Vector2.new(0.5, 0.5)
	clip.ZIndex = art.ZIndex + 1
	clip.Parent = holder
	local inner: Box = { X = box.X + 44 * kp, Y = box.Y, W = w - 88 * kp, H = h }
	place(self, clip, inner)
	local values, labels = pickerValues(self)
	k.Values, k.Box, k.Inner, k.Kp, k.Holder = values, box, inner, kp, holder
	k.Index = indexOf(values, valueOf(self))
	k.Labels = {}
	local optionLabel = option:FindFirstChild("Label", true)
	for index, text in labels do
		local label: GuiObject
		if optionLabel ~= nil and optionLabel:IsA("GuiObject") then
			label = optionLabel:Clone()
		else
			label = make("TextLabel", { BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true })
		end
		label.Name = "Label" .. index
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.ZIndex = clip.ZIndex + 1
		label.Parent = clip
		setText(label, text)
		local textLabel = textLabelOf(label)
		if textLabel ~= nil then
			textLabel.TextXAlignment = Enum.TextXAlignment.Center
			tint(textLabel, WHITE)
		end
		table.insert(k.Labels, { Label = label, Alpha = alphaOf(label) })
	end
	local z = clip.ZIndex + 2
	-- each arrow's hit area is half the box and the row's full height (thumb-sized, PLAN §6 touch)
	k.Left = arrowButton(self, "Left", "◀", holder, { X = box.X, Y = 0, W = w / 2, H = self._dh }, z)
	k.Right = arrowButton(self, "Right", "▶", holder, { X = box.X + w / 2, Y = 0, W = w / 2, H = self._dh }, z)
	for _, button in { k.Left, k.Right } do
		local textLabel = button :: TextButton
		textLabel.TextXAlignment = if button == k.Left then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0.5 - 0.5 * (20 * kp) / self._dh, 0)
		pad.PaddingBottom = UDim.new(0.5 - 0.5 * (20 * kp) / self._dh, 0)
		pad.PaddingLeft = UDim.new((14 * kp) / (w / 2), 0)
		pad.PaddingRight = UDim.new((14 * kp) / (w / 2), 0)
		pad.Parent = button
	end
	k.LeftAlpha = alphaOf(k.Left)
	k.RightAlpha = alphaOf(k.Right)
	k.Pos = newAnim(k.Index - 1)
	k.Nudge = newPulse(0.16)
	k.Scale = scalerOf(holder)
	table.insert(self._conns, k.Left.Activated:Connect(function()
		self:Activate(k.Left)
	end))
	table.insert(self._conns, k.Right.Activated:Connect(function()
		self:Activate(k.Right)
	end))
	option.Visible = false
	if selected ~= nil then
		selected.Visible = false
	end
end

local function stepTo(self: any, index: number, t: number, write: boolean)
	local k = self._k
	local T = self._motion.T
	play(k.Nudge, t)
	if index == k.Index or k.Values[index] == nil then
		wake(self)
		return
	end
	k.Index = index
	animTo(self._motion, k.Pos, index - 1, T.Stepper, t)
	ink(self, "Flick", k.Holder, C.Green, 3) -- I6: a stepper flicks 3 droplets
	if write and self._key ~= nil then
		self._binding:SetValue(self._key, k.Values[index])
	end
	sound(self, "Select")
	wake(self)
end

local function paintStepper(self: any, t: number): boolean
	local k = self._k
	local motion = self._motion
	local pos = animValue(motion, k.Pos, t)
	local inner, kp = k.Inner, k.Kp
	local slide = motion.T.Stepper.Slide or 0.8
	local size = 21 * kp
	for index, entry in k.Labels do
		local d = (index - 1) - pos
		local cx = inner.X + inner.W / 2 + d * inner.W * slide
		place(self, entry.Label, { X = cx - inner.W / 2, Y = inner.Y + inner.H / 2 - size * 0.6, W = inner.W, H = size * 1.2 })
		setHide(entry.Alpha, 1 - clamp01(1 - math.abs(d) * 1.5))
	end
	local last = #k.Labels - 1
	setHide(k.LeftAlpha, if k.Pos.To <= 0.01 then 0.7 else 0)
	setHide(k.RightAlpha, if k.Pos.To >= last - 0.01 then 0.7 else 0)
	local hov = animValue(motion, self._hov, t)
	local nudge = 1 - (motion.T.Stepper.Nudge or 0.96)
	setScale(k.Scale, 1 - nudge * pulseValue(k.Nudge, t) + 0.03 * hov)
	return animBusy(k.Pos, t) or pulseBusy(k.Nudge, t)
end

----------------------------------------------------------------------------------------------------------- key
local function keyBindsModule(self: any): any
	local ctx = self._ctx
	if ctx.KeyBinds ~= nil then
		return if ctx.KeyBinds == false then nil else ctx.KeyBinds
	end
	return sharedModule("Input", "KeyBinds")
end
local function currentKeys(self: any): { string }
	local action = self.Item.Action
	local controller = self._controller
	if controller ~= nil and type(controller.Get) == "function" and action ~= nil then
		local ok, keys = pcall(controller.Get, controller, action)
		if ok and type(keys) == "table" then
			return keys
		end
	end
	local KeyBinds = keyBindsModule(self)
	if KeyBinds ~= nil and type(KeyBinds.Get) == "function" and action ~= nil then
		local ok, keys = pcall(KeyBinds.Get, action)
		if ok and type(keys) == "table" then
			return keys
		end
	end
	return (self.Item.Default or {}) :: any
end

local function buildKey(self: any)
	local root = self.Gui
	local k = self._k
	local cap = part(root, "Keycap")
	assert(cap ~= nil, "KeyRow needs Keycap")
	local face = cap:FindFirstChild("Face") :: GuiObject?
	local lip = cap:FindFirstChild("Lip") :: GuiObject?
	local label = cap:FindFirstChild("Label", true) :: GuiObject?
	k.Cap, k.Face, k.Lip, k.Label = cap, face, lip, label
	local cb = rowBox(self, cap)
	local fb = if face ~= nil then rowBox(self, face) else cb
	k.CapBox = cb
	-- the cap's parts as shares of the cap, so a round pad cap and the shake carry them along
	local function rel(b: Box): Box
		return { X = (b.X - cb.X) / cb.W, Y = (b.Y - cb.Y) / cb.H, W = b.W / cb.W, H = b.H / cb.H }
	end
	k.FaceRel = rel(fb)
	k.LabelRel = if label ~= nil then rel(rowBox(self, label)) else nil
	local hintSize = 14 * FONT_K * (fb.H / 45.84) -- "PRESS A KEY" at 14 px
	k.HintRel = rel({ X = fb.X + fb.W * 0.08, Y = fb.Y + fb.H / 2 - hintSize / 2 + 1, W = fb.W * 0.84, H = hintSize })
	k.FaceColor = if face ~= nil then colorOf(face) else WHITE
	k.LipColor = if lip ~= nil then colorOf(lip) else WHITE
	k.LabelColor = if label ~= nil then colorOf(textLabelOf(label) or label) else INK_ON
	k.CapScale = scalerOf(cap)
	k.LabelAlpha = if label ~= nil then alphaTree(label) else nil
	-- "PRESS A KEY" (E4), drawn over the face while it listens
	local hint: TextLabel
	if label ~= nil and textLabelOf(label) ~= nil then
		hint = (textLabelOf(label) :: TextLabel):Clone()
		for _, child in hint:GetChildren() do
			if child:IsA("UIGradient") then
				child:Destroy()
			end
		end
	else
		hint = make("TextLabel", { BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = INK_ON })
	end
	hint.Name = "Hint"
	hint.Text = "PRESS A KEY"
	hint.TextScaled = true
	hint.TextXAlignment = Enum.TextXAlignment.Center
	hint.AnchorPoint = Vector2.new(0.5, 0.5)
	hint.ZIndex = (if label ~= nil then label.ZIndex else cap.ZIndex) + 1
	hint.Parent = cap
	k.Hint = hint
	k.HintAlpha = alphaTree(hint)
	-- the glow: a ring round the face, green while listening / hovered, red on a deny (E2 / E4 / E5)
	local ring = Instance.new("Frame")
	ring.Name = "CapGlow"
	ring.BackgroundTransparency = 1
	ring.BorderSizePixel = 0
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.ZIndex = cap.ZIndex
	ring.Parent = cap
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0.2, 0)
	ringCorner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Glow"
	stroke.Color = C.Green
	stroke.Thickness = 0
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Enabled = false
	stroke.Parent = ring
	k.Ring, k.GlowStroke, k.GlowAlpha = ring, stroke, alphaOf(stroke)
	-- A / B / X / Y on a pad are round: each cap part keeps a corner it can turn into a circle
	k.Corners = {}
	for _, object in { face, lip, ring } do
		if object ~= nil then
			local cornerObject = object:FindFirstChildOfClass("UICorner")
			if cornerObject == nil then
				cornerObject = Instance.new("UICorner")
				cornerObject.Name = "PadRound"
				cornerObject.CornerRadius = UDim.new(0, 0)
				cornerObject.Parent = object
			end
			table.insert(k.Corners, { Corner = cornerObject, Base = cornerObject.CornerRadius })
		end
	end
	k.SinkAt = nil
	k.Listen = newAnim(0)
	k.Pop = newPulse(self._motion.T.Rebind.Pop.Time)
	k.Shake = newPulse(self._motion.T.Rebind.Shake.Time)
	k.Red = newPulse(self._motion.T.Rebind.RedGlow.Time)
	k.Listening = false
	k.ListenAt = -math.huge
	k.HoldUntil = -math.huge
	k.Shown = nil
	liveKeys[self] = true
	-- binds changed elsewhere (a reset, the server, another row's move): show the new key
	local controller = self._controller
	if controller ~= nil and controller.Changed ~= nil then
		local ok, connection = pcall(function(): any
			return controller.Changed:Connect(function(actionId: string)
				if actionId == self.Item.Action and not self._destroyed then
					self:_showKey(true)
				end
			end)
		end)
		if ok and connection ~= nil then
			table.insert(self._conns, connection)
		end
	end
end

-- the cap's look for the device: the key in force (keyboard), or the fixed pad glyph
function View._showKey(self: any, animate: boolean)
	local k = self._k
	local t = now(self)
	if t < k.HoldUntil then
		k.PendingShow = true -- a cap shaking because its key was taken shows its spare once the shake is done
		return
	end
	k.PendingShow = false
	local pad = deviceName(self._ctx) == "Gamepad"
	local text: string
	local round = false
	local faceColor, lipColor, labelColor = k.FaceColor, k.LipColor, k.LabelColor
	if pad then
		-- FinalLayout's fixed text when it gives one (PLAN: RT, L3, X ... VIEW, —), else Shared.Input.Glyphs
		local fixed = self.Item.PadGlyph
		local glyph = if type(fixed) == "string" then glyphLook(fixed) else FinalRows.padGlyph(self.Item.Action, self._ctx.PadStyle)
		text = glyph.Text
		round = glyph.Round
		if glyph.Color ~= nil then
			faceColor = glyph.Color
			lipColor = glyph.Color:Lerp(Color3.new(0, 0, 0), 0.45)
			labelColor = WHITE
		end
	else
		text = FinalRows.keyText(currentKeys(self)[1])
	end
	local look = text .. (if pad then "|pad" else "|kb")
	if k.Shown == look then
		return
	end
	local first = k.Shown == nil
	k.Shown = look
	-- an action pads don't have: a grey dash, no cap (the preview's padglyph "—")
	local blank = pad and text == "—"
	for _, object in { k.Face, k.Lip } do
		if object ~= nil then
			object.Visible = not blank
		end
	end
	if blank then
		labelColor = C.Version
	end
	setText(k.Label, text)
	if k.Face ~= nil then
		tint(k.Face, faceColor)
	end
	if k.Lip ~= nil then
		tint(k.Lip, lipColor)
	end
	if k.Label ~= nil then
		tint(textLabelOf(k.Label) or k.Label, labelColor)
	end
	-- a round face for A / B / X / Y on a pad, else the authored cap
	local cb = k.CapBox
	k.Round = round
	for _, entry in k.Corners or {} do
		entry.Corner.CornerRadius = if round then UDim.new(0.5, 0) else entry.Base
	end
	local w = if round then cb.H else cb.W
	place(self, k.Cap, { X = cb.X + cb.W - w, Y = cb.Y, W = w, H = cb.H })
	if animate and not first then
		play(k.Pop, t)
		wake(self)
	end
end

local function stopListening(self: any, quiet: boolean)
	local k = self._k
	if not k.Listening then
		return
	end
	k.Listening = false
	k.Token = nil
	local cancel = k.Cancel
	k.Cancel = nil
	if quiet and cancel ~= nil then
		pcall(cancel)
	end
	animTo(self._motion, k.Listen, 0, UNLISTEN, now(self))
	wake(self)
end

local function denyKey(self: any, t: number, burst: boolean)
	local k = self._k
	play(k.Shake, t)
	play(k.Red, t)
	play(self._red, t, self._motion.T.Rebind.RedGlow.Time)
	if burst then
		ink(self, "Press", k.Cap, C.Red, 5, 1.3) -- I8: a taken or reserved key bursts red
	end
	sound(self, "Error")
	wake(self)
end

local function landKey(self: any, t: number)
	local k = self._k
	play(k.Pop, t)
	ink(self, "Land", k.Cap, C.Green, { Size = 1.5, Hold = 0.12, Fade = 0.3, Drops = 6 }) -- I8: the new key lands green
	wake(self)
end

-- another cap took this row's key: shake red with the old key shown, then show the spare (M10)
function View._moveAway(self: any, fromKey: string, slot: number?)
	local k = self._k
	local t = now(self)
	stopListening(self, true)
	if slot == nil or slot == 1 then
		k.Shown = FinalRows.keyText(fromKey) .. "|kb"
		setText(k.Label, FinalRows.keyText(fromKey))
	end
	k.HoldUntil = t + MOVED_HOLD
	k.PendingShow = true
	k.Pop.At = -math.huge
	denyKey(self, t, true)
	later(self, t + MOVED_HOLD, function()
		k.HoldUntil = -math.huge
		if k.PendingShow then
			self:_showKey(true)
		end
		landKey(self, now(self))
	end)
end

local function otherKeyView(self: any, action: string): any
	local fallback = nil
	for view in liveKeys do
		if view ~= self and not view._destroyed and view.Item.Action == action then
			if view._ctx == self._ctx then
				return view
			end
			fallback = fallback or view
		end
	end
	return fallback
end

local function capture(self: any)
	local k = self._k
	local controller = self._controller
	local token = {}
	k.Token = token
	local ok, cancel = pcall(controller.Capture, controller, function(keyName: string?)
		if k.Token ~= token or self._destroyed then
			return
		end
		self:_captured(keyName)
	end)
	if ok then
		k.Cancel = cancel
	else
		stopListening(self, false)
	end
end

function View._captured(self: any, keyName: string?)
	local k = self._k
	local t = now(self)
	if keyName == nil then
		stopListening(self, false) -- Escape, the Roblox menu or the 5 s timeout
		return
	end
	local KeyBinds = keyBindsModule(self)
	local reserved = false
	if KeyBinds ~= nil and type(KeyBinds.IsReserved) == "function" then
		local ok, result = pcall(KeyBinds.IsReserved, keyName)
		reserved = ok and result == true
	end
	if reserved then
		denyKey(self, t, true) -- a reserved key shakes and keeps listening
		k.ListenAt = t
		capture(self)
		return
	end
	local controller = self._controller
	local ok, result = pcall(controller.Set, controller, self.Item.Action, 1, keyName)
	if not ok or type(result) ~= "table" or result.Error ~= nil then
		local readOnly = ok and type(result) == "table" and result.Error == "ReadOnly"
		denyKey(self, t, true)
		if readOnly then
			stopListening(self, false)
		else
			k.ListenAt = t
			capture(self)
		end
		return
	end
	k.Listening = false
	k.Token = nil
	k.Cancel = nil
	animTo(self._motion, k.Listen, 0, UNLISTEN, t)
	k.Shown = nil
	self:_showKey(false)
	landKey(self, t)
	sound(self, "Toggle")
	local moved = result.Moved
	if type(moved) == "table" and moved.Action ~= nil and moved.Action ~= self.Item.Action then
		local other = otherKeyView(self, moved.Action)
		if other ~= nil then
			other:_moveAway(keyName, moved.Slot)
		end
	end
end

local function listenKey(self: any, t: number): boolean
	local k = self._k
	if deviceName(self._ctx) == "Gamepad" then
		denyKey(self, t, false) -- pad binds are fixed (PLAN §6)
		return true
	end
	local controller = self._controller
	local enabled = controller ~= nil and type(controller.Capture) == "function"
	if enabled and type(controller.IsEnabled) == "function" then
		local ok, on = pcall(controller.IsEnabled, controller)
		enabled = ok and on == true
	end
	if not enabled then
		denyKey(self, t, false) -- read-only: the shipped keys
		return true
	end
	if k.Listening then
		return true
	end
	for view in liveKeys do
		if view ~= self and not view._destroyed and view._k.Listening then
			stopListening(view, true)
		end
	end
	k.Listening = true
	k.ListenAt = t
	k.SinkAt = t -- M10: the face sinks 4 px, then rises
	animTo(self._motion, k.Listen, 1, LISTEN, t)
	focus(self)
	sound(self, "Select")
	capture(self)
	wake(self)
	return true
end

local function shakeValue(self: any, t: number): number
	local k = self._k
	local spec = self._motion.T.Rebind.Shake
	local q = (t - k.Shake.At) / spec.Time
	if q <= 0 or q >= 1 then
		return 0
	end
	return math.sin(q * math.pi * 2 * (spec.Swings or 3)) * (spec.Amplitude or 7) * (1 - q)
end

local function paintKey(self: any, t: number): boolean
	local k = self._k
	local motion = self._motion
	local T = motion.T.Rebind
	-- the face sinks 4 px and rises (M10)
	local sinkY = 0
	if k.SinkAt ~= nil then
		local age = t - k.SinkAt
		if age < T.Sink.Time then
			sinkY = (T.Sink.To or 4) * motion.ease(T.Sink, age / T.Sink.Time)
		elseif age < T.Sink.Time + T.Rise.Time then
			sinkY = (T.Sink.To or 4) * (1 - motion.ease(T.Rise, (age - T.Sink.Time) / T.Rise.Time))
		else
			k.SinkAt = nil
		end
	end
	-- the cap (square for a round pad glyph, shaken on a deny); its parts follow as shares of it
	local cb = k.CapBox
	local w = if k.Round then cb.H else cb.W
	local capBox: Box = { X = cb.X + cb.W - w + shakeValue(self, t), Y = cb.Y, W = w, H = cb.H }
	place(self, k.Cap, capBox)
	local function at(r: Box, dy: number): Box
		return { X = capBox.X + r.X * capBox.W, Y = capBox.Y + r.Y * capBox.H + dy, W = r.W * capBox.W, H = r.H * capBox.H }
	end
	if k.Face ~= nil then
		place(self, k.Face, at(k.FaceRel, sinkY))
	end
	if k.Label ~= nil and k.LabelRel ~= nil then
		place(self, k.Label, at(k.LabelRel, sinkY))
	end
	place(self, k.Hint, at(k.HintRel, sinkY))
	place(self, k.Ring, at(k.FaceRel, sinkY))
	local listen = animValue(motion, k.Listen, t)
	local pulse = if k.ListenAt > -math.huge then 0.55 + 0.45 * math.cos((t - k.ListenAt) * math.pi * 2 * (T.PulseHz or 1.4)) else 1
	setHideAll(k.LabelAlpha, listen)
	setHideAll(k.HintAlpha, 1 - listen * pulse)
	local hov = animValue(motion, self._hov, t)
	local red = pulseValue(k.Red, t)
	local glow = math.max(listen * (0.6 + 0.4 * pulse), hov * 0.6)
	local px = self:_px()
	if red > 0.01 then
		k.GlowStroke.Color = C.Red
		k.GlowStroke.Thickness = 4 * px * red
		setHide(k.GlowAlpha, 1 - 0.95 * red)
	else
		k.GlowStroke.Color = C.Green
		k.GlowStroke.Thickness = 3.5 * px * glow
		setHide(k.GlowAlpha, 1 - 0.95 * glow)
	end
	k.GlowStroke.Enabled = math.max(red, glow) > 0.01
	setScale(k.CapScale, 1 + ((T.Pop.Peak or 1.15) - 1) * pulseValue(k.Pop, t) + 0.04 * hov)
	local timedOut = k.Listening and t - k.ListenAt > (T.Timeout or 5) + 1 -- the capture always answers; a safety net
	if timedOut then
		stopListening(self, true)
	end
	return k.Listening or animBusy(k.Listen, t) or k.SinkAt ~= nil or pulseBusy(k.Pop, t) or pulseBusy(k.Shake, t) or pulseBusy(k.Red, t) or t < k.HoldUntil
end

----------------------------------------------------------------------------------------------------------- header
-- a label's text width in design px: its drawn bounds once it is on screen, else measured at `size`
local function labelWidth(self: any, label: GuiObject, text: string, size: number): number
	local textLabel = textLabelOf(label)
	local px = self:_px()
	if textLabel ~= nil and textLabel.TextBounds.X > 0 and self.Gui.AbsoluteSize.X > 0 then
		return textLabel.TextBounds.X / px
	end
	return textWidth(text, size)
end

-- the section label, the hint on the right (PadHint on a pad) and the rule between them (the preview's header row)
local function layoutHeader(self: any)
	local k = self._k
	local label = k.Label :: GuiObject?
	local hint = k.Hint :: GuiObject?
	local rule = k.Rule :: GuiObject?
	local item = self.Item
	setText(label, item.Label or "")
	local device = deviceName(self._ctx)
	local hintText = item.Hint
	if device == "Gamepad" and item.PadHint ~= nil then
		hintText = item.PadHint
	elseif device == "Touch" and item.TouchHint ~= nil then
		hintText = item.TouchHint
	end
	setText(hint, hintText or "")
	if hint ~= nil then
		hint.Visible = hintText ~= nil and hintText ~= ""
	end
	if rule == nil or label == nil then
		return
	end
	local lb = k.LabelBox :: Box
	local left = lb.X + math.min(lb.W, labelWidth(self, label, item.Label or "", math.min(lb.H, 20))) + 16
	local rightEdge = self._dw - 22
	if hint ~= nil and hint.Visible then
		local hb = k.HintBox :: Box
		rightEdge = hb.X + hb.W - labelWidth(self, hint, hintText or "", math.min(hb.H, 15)) - 16
	end
	local rb = k.RuleBox :: Box
	place(self, rule, { X = left, Y = rb.Y, W = math.max(10, rightEdge - left), H = rb.H })
end

local function buildHeader(self: any)
	local root = self.Gui
	local k = self._k
	k.Label = part(root, "Label")
	k.Hint = part(root, "Hint")
	k.Rule = part(root, "Rule")
	k.LabelBox = if k.Label ~= nil then rowBox(self, k.Label) else nil
	k.HintBox = if k.Hint ~= nil then rowBox(self, k.Hint) else nil
	k.RuleBox = if k.Rule ~= nil then rowBox(self, k.Rule) else nil
	if k.Hint ~= nil then
		local textLabel = textLabelOf(k.Hint)
		if textLabel ~= nil then
			textLabel.TextXAlignment = Enum.TextXAlignment.Right
		end
	end
	layoutHeader(self)
end

----------------------------------------------------------------------------------------------------------- preview
local CROSSHAIR_KEYS = { "CrosshairDot", "CrosshairWidth", "CrosshairLength", "CrosshairR", "CrosshairG", "CrosshairB", "CrosshairOutline", "CrosshairOutlineT" }

local function drawCross(self: any)
	local k = self._k
	local parts = k.Parts
	if parts == nil then
		return
	end
	local binding = self._binding
	local function value(key: string, fallback: number): number
		local v = binding:Value(key)
		return if type(v) == "number" then v else fallback
	end
	-- the preview's drawing (settings.js buildRow "preview"), in the box's design px
	local box = k.BoxBox :: Box
	local unit = box.H / 118
	local z = 2 * unit
	local dot = value("CrosshairDot", 3) * z
	local width = value("CrosshairWidth", 3)
	local length = value("CrosshairLength", 8) * z * 0.75
	local lw = math.max(0, width * z * 0.5 + 1 * unit)
	local gap = (6 + width) * unit
	local color = Color3.fromRGB(value("CrosshairR", 255), value("CrosshairG", 255), value("CrosshairB", 255))
	local outline = binding:Value("CrosshairOutline") ~= false
	local outlineT = value("CrosshairOutlineT", 0.2)
	local cx, cy = box.X + box.W / 2, box.Y + box.H / 2
	local function set(name: string, x: number, y: number, w: number, h: number)
		local p = parts[name]
		if p == nil then
			return
		end
		local show = w > 0.2 and h > 0.2
		p.Front.Visible = show
		tint(p.Front, color)
		place(self, p.Front, { X = x, Y = y, W = w, H = h })
		if p.Stroke ~= nil then
			-- the outline's opacity through its gradient: 1 - CrosshairOutlineT, on top of the stroke's authored alpha
			p.Stroke.Enabled = outline
			setHide(p.StrokeAlpha, 1 - clamp01((1 - outlineT) / math.max(1 - p.StrokeBase, 1e-3)))
		end
	end
	set("Left", cx - gap - length, cy - lw / 2, length, lw)
	set("Right", cx + gap, cy - lw / 2, length, lw)
	set("Up", cx - lw / 2, cy - gap - length, lw, length)
	set("Down", cx - lw / 2, cy + gap, lw, length)
	set("Dot", cx - dot / 2, cy - dot / 2, dot, dot)
end

-- the template's static Figma crosshair (PreviewBox.Crosshair: LineLeft / LineRight / LineTop / LineBottom / Dot)
local TEMPLATE_LINES = { Left = "LineLeft", Right = "LineRight", Up = "LineTop", Down = "LineBottom", Dot = "Dot" }

local function buildPreview(self: any)
	local root = self.Gui
	local k = self._k
	local box = part(root, "PreviewBox")
	assert(box ~= nil, "PreviewRow needs PreviewBox")
	k.Box = box
	k.BoxBox = rowBox(self, box)
	k.Scale = scalerOf(box)
	k.Flash = newPulse(0.3)
	k.PopAt = -math.huge
	local still = box:FindFirstChild("Crosshair")
	local ctx = self._ctx
	local module: any = ctx.CrosshairPreview
	if module == nil then
		module = tryRequire(findModule(playerScripts(), "CrosshairPreview"))
	end
	if type(module) == "table" and type(module.new) == "function" then
		local binding = self._binding
		local source = {
			GetValue = function(_self: any, key: string): any
				return binding:Value(key)
			end,
			Changed = binding.RowChanged,
		}
		local ok, made = pcall(module.new, box, { Style = "Rifle", Settings = source, DesignHeight = k.BoxBox.H })
		if ok and made ~= nil then
			k.Preview = made
		end
	end
	if k.Preview ~= nil then
		if still ~= nil and still:IsA("GuiObject") then
			still.Visible = false -- the real rig draws it
		end
		return
	end
	-- the drawn cross (SettingsInkShot's fallback, the preview's numbers): the template's lines when it has them
	local parts = {}
	for name, templateName in TEMPLATE_LINES do
		local line = if still ~= nil then still:FindFirstChild(templateName) else nil
		local front: GuiObject
		if line ~= nil and line:IsA("GuiObject") then
			front = line
		else
			local made = Instance.new("Frame")
			made.Name = name
			made.BackgroundColor3 = WHITE
			made.BorderSizePixel = 0
			made.AnchorPoint = Vector2.new(0.5, 0.5)
			made.ZIndex = box.ZIndex + 2
			local round = Instance.new("UICorner")
			round.CornerRadius = if name == "Dot" then UDim.new(0.5, 0) else UDim.new(0, 1)
			round.Parent = made
			local outline = Instance.new("UIStroke")
			outline.Color = Color3.new(0, 0, 0)
			outline.Thickness = 1.5
			outline.Transparency = 0.2
			outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			outline.Parent = made
			made.Parent = box
			front = made
		end
		local stroke = front:FindFirstChildOfClass("UIStroke")
		parts[name] = {
			Front = front,
			Stroke = stroke,
			StrokeAlpha = if stroke ~= nil then alphaOf(stroke) else nil,
			StrokeBase = if stroke ~= nil then stroke.Transparency else 0,
		}
	end
	k.Parts = parts
	drawCross(self)
end

local function previewChanged(self: any)
	local k = self._k
	local t = now(self)
	if k.Preview ~= nil then
		pcall(function()
			k.Preview:Apply(nil)
		end)
		if t - k.PopAt > 0.15 and type(k.Preview.Pop) == "function" then
			k.PopAt = t
			pcall(k.Preview.Pop, k.Preview)
		end
	else
		drawCross(self)
	end
	if t - k.Flash.At > 0.15 then
		play(k.Flash, t)
		wake(self)
	end
end

local function paintPreview(self: any, t: number): boolean
	local k = self._k
	setScale(k.Scale, 1 + 0.03 * pulseValue(k.Flash, t))
	return pulseBusy(k.Flash, t)
end

----------------------------------------------------------------------------------------------------------- the view
local PAINT: { [string]: (any, number) -> boolean } = {
	Slider = paintSlider,
	Toggle = paintToggle,
	Picker = paintPicker,
	Stepper = paintStepper,
	Key = paintKey,
	Preview = paintPreview,
}

-- screen px per design px (stroke widths); ctx.Scale when given, else measured from the row
function View._px(self: any): number
	local measured = self.Gui.AbsoluteSize.X
	if measured > 0 then
		return measured / self._dw
	end
	local scale = self._ctx.Scale
	return if type(scale) == "number" and scale > 0 then scale else 1
end

function View.Step(self: any, t: number?): boolean
	if self._destroyed then
		return false
	end
	local clock = t or now(self)
	local motion = self._motion
	local busy = false
	-- scheduled moments (ink after a delay, the moved cap's spare, a staggered reset)
	if #self._later > 0 then
		local due = {}
		for index = #self._later, 1, -1 do
			local entry = self._later[index]
			if clock >= entry.At then
				table.insert(due, entry)
				table.remove(self._later, index)
			end
		end
		for index = #due, 1, -1 do
			local ok, err = pcall(due[index].Fn)
			if not ok then
				warn("[FinalRows] " .. tostring(err))
			end
		end
		busy = busy or #self._later > 0
	end
	-- M3: the row lightens while hovered
	local hov = animValue(motion, self._hov, clock)
	if self._bg ~= nil then
		tint(self._bg, self._bgColor:Lerp(self._bgHover, hov))
	end
	if self._bgShine ~= nil then
		setHide(self._bgShine, 1 - 0.046 * hov)
	end
	-- E5: the description turns red while the row denies
	local red = pulseValue(self._red, clock)
	if self._descLabel ~= nil then
		tint(self._descLabel, self._descColor:Lerp(C.DenyText, red))
	end
	busy = busy or animBusy(self._hov, clock) or pulseBusy(self._red, clock)
	local paint = PAINT[self.Kind]
	if paint ~= nil then
		busy = paint(self, clock) or busy
	end
	self._busy = busy
	return busy
end

-- true while something on the row still moves (the last Step said so, or a motion just started)
function View.IsBusy(self: any): boolean
	return self._beat ~= nil or self._busy == true
end

-- the binding changed (this row, another screen, the server, a reset): follow it with the kind's motion
local function follow(self: any, animate: boolean)
	local kind = self.Kind
	local k = self._k
	local t = now(self)
	local value = valueOf(self)
	if kind == "Slider" then
		if k.Dragging ~= nil then
			return -- the drag owns the fill
		end
		local f = visualFraction(self, if type(value) == "number" then value else 0)
		if animate then
			animTo(self._motion, k.Frac, f, k.NextGlide or GLIDE, t)
		else
			animSet(k.Frac, f)
		end
		k.NextGlide = nil
	elseif kind == "Toggle" then
		local on = isOn(self, value)
		if animate then
			flipTo(self, on, t, false)
		elseif on ~= k.State then
			k.State = on
			animSet(k.P, if on then 1 else 0)
		end
	elseif kind == "Picker" then
		local index = indexOf(k.Values, value)
		if index ~= k.Index then
			if animate then
				selectOption(self, index, t, false)
			else
				k.Index = index
				for j, o in k.Opts do
					animSet(o.Sel, if j == index then 1 else 0)
				end
			end
		end
	elseif kind == "Stepper" then
		local index = indexOf(k.Values, value)
		if index ~= k.Index then
			if animate then
				stepTo(self, index, t, false)
			else
				k.Index = index
				animSet(k.Pos, index - 1)
			end
		end
	elseif kind == "Preview" then
		previewChanged(self)
	end
	if animate then
		wake(self)
	else
		self:Step(t)
	end
end

function View.Refresh(self: any)
	if self._destroyed then
		return
	end
	local key = keyOf(self)
	if key ~= self._key then
		self._key = key
		self._row = rowFor(key)
	end
	if self._desc ~= nil then
		setText(self._desc, descOf(self)) -- DeviceDesc follows the device
	end
	if self.Kind == "Key" then
		self:_showKey(false)
		self:Step(now(self))
	elseif self.Kind == "Header" then
		layoutHeader(self)
	elseif self.Kind == "Preview" then
		previewChanged(self)
	else
		follow(self, false)
	end
end

function View.Activate(self: any, object: GuiObject?): boolean
	if self._destroyed then
		return false
	end
	local kind = self.Kind
	local k = self._k
	local t = now(self)
	if capturing(self) and not (kind == "Key" and k.Listening) then
		return false -- a key capture runs (or still holds its mouse button): the panel ignores this click
	end
	if t - self._activatedAt < 0.08 then
		return true -- the same press arriving twice (Activated + the facade's Enter / A)
	end
	self._activatedAt = t
	if kind == "Toggle" then
		focus(self)
		tap(self, k.Press, t)
		flipTo(self, not k.State, t, true)
		return true
	elseif kind == "Picker" then
		if #k.Opts == 0 then
			return false
		end
		focus(self)
		local index: number? = nil
		for i, o in k.Opts do
			if o.Holder == object then
				index = i
			end
		end
		if index == nil then
			index = (k.Index % #k.Opts) + 1 -- A / Enter / a row click: the next option
			tap(self, k.Opts[index].Press, t)
		end
		selectOption(self, index :: number, t, true)
		return true
	elseif kind == "Stepper" then
		if #k.Values == 0 then
			return false
		end
		focus(self)
		if object == k.Left then
			stepTo(self, math.max(1, k.Index - 1), t, true)
		elseif object == k.Right then
			stepTo(self, math.min(#k.Values, k.Index + 1), t, true)
		else
			stepTo(self, (k.Index % #k.Values) + 1, t, true)
		end
		return true
	elseif kind == "Key" then
		if k.Listening then
			return true
		end
		return listenKey(self, t)
	end
	return false
end

function View.Adjust(self: any, direction: number): boolean
	if self._destroyed or direction == 0 or capturing(self) then
		return false
	end
	local kind = self.Kind
	local k = self._k
	local t = now(self)
	if kind == "Slider" then
		return nudgeSlider(self, direction, t, false)
	elseif kind == "Toggle" then
		local want = direction > 0
		if want ~= k.State then
			tap(self, k.Press, t)
			flipTo(self, want, t, true)
		end
		return true
	elseif kind == "Picker" then
		local key = self._key
		if key == nil or #k.Opts == 0 then
			return false
		end
		local count = #k.Opts
		local index = ((k.Index - 1 + (if direction < 0 then -1 else 1)) % count) + 1
		selectOption(self, index, t, true)
		return true
	elseif kind == "Stepper" then
		if #k.Values == 0 then
			return false
		end
		local index = math.clamp(k.Index + (if direction < 0 then -1 else 1), 1, #k.Values)
		stepTo(self, index, t, true)
		return true
	end
	return false
end

-- I4 target per kind: the control the droplets flick off
local function flickTarget(self: any): Instance?
	local k = self._k
	local kind = self.Kind
	if kind == "Slider" then
		return k.Knob
	elseif kind == "Toggle" then
		return k.Pill
	elseif kind == "Picker" then
		local o = k.Opts[k.Index]
		return if o ~= nil then o.Holder else nil
	elseif kind == "Stepper" then
		return k.Holder
	elseif kind == "Key" then
		return k.Cap
	end
	return nil
end

function View.Hover(self: any, on: boolean)
	if self._destroyed or self._hovering == on or self.Kind == "Header" then
		return
	end
	self._hovering = on
	local t = now(self)
	local T = self._motion.T
	animTo(self._motion, self._hov, if on then 1 else 0, T.Hover, t)
	if self.Kind == "Slider" then
		animTo(self._motion, self._k.Hov, if on then 1 else 0, if on then T.Slider.KnobGrow else { Time = 0.16, Style = "Quad", Dir = "Out" }, t)
	end
	if on and t - self._flickAt > FLICK_COOLDOWN then
		self._flickAt = t
		ink(self, "Flick", flickTarget(self)) -- I4: a few droplets flick off (SettingsInk's own count and colour)
		sound(self, "Hover")
	end
	wake(self)
end

function View.ResetToDefault(self: any, delay: number?)
	if self._destroyed then
		return
	end
	local wait = if type(delay) == "number" and delay > 0 then delay else 0
	local function apply()
		if self._destroyed then
			return
		end
		if self.Kind == "Key" then
			local controller = self._controller
			if controller ~= nil and type(controller.Reset) == "function" and self.Item.Action ~= nil then
				pcall(controller.Reset, controller, self.Item.Action)
			end
			return
		end
		local key, row = self._key, self._row
		if key == nil or row == nil then
			return
		end
		if self.Kind == "Slider" then
			self._k.NextGlide = self._motion.T.Reset.Slider -- M12: sliders glide back over 0.38 s
		end
		self._binding:SetValue(key, row.Default)
	end
	if wait > 0 then
		later(self, now(self) + wait, apply)
		wake(self)
	else
		apply()
	end
end

-- state for specs and the screen's bridge
function View.Inspect(self: any): { [string]: any }
	local k = self._k
	local t = now(self)
	local out: { [string]: any } = {
		Kind = self.Kind,
		Key = self._key,
		Action = self.Item.Action,
		Value = valueOf(self),
		Height = self.Height,
		Busy = self._beat ~= nil,
		Hover = self._hovering == true,
	}
	if self.Kind == "Slider" then
		out.Fraction = animValue(self._motion, k.Frac, t)
		out.Shown = k.Shown
		out.Dragging = k.Dragging ~= nil
	elseif self.Kind == "Toggle" then
		out.On = k.State
	elseif self.Kind == "Picker" or self.Kind == "Stepper" then
		out.Index = k.Index
		out.Options = #k.Values
	elseif self.Kind == "Key" then
		out.Listening = k.Listening
		out.Shown = k.Shown
		out.Label = if k.Label ~= nil then (textLabelOf(k.Label) or {} :: any).Text else nil
	elseif self.Kind == "Preview" then
		out.Real = k.Preview ~= nil
	end
	return out
end

function View.Destroy(self: any)
	if self._destroyed then
		return
	end
	if self.Kind == "Key" then
		stopListening(self, true)
	end
	local k = self._k
	if k.Release ~= nil and k.Dragging ~= nil then
		pcall(k.Release)
	end
	self._destroyed = true
	liveKeys[self] = nil
	if self._beat ~= nil then
		self._beat:Disconnect()
		self._beat = nil
	end
	for _, connection in self._conns do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(self._conns)
	for _, connection in k.DragConns or {} do
		connection:Disconnect()
	end
	if k.Preview ~= nil and type(k.Preview.Destroy) == "function" then
		pcall(k.Preview.Destroy, k.Preview)
	end
	if self.Hit ~= nil then
		Kit.bindActivate(self.Hit, nil)
	end
	self.Gui:Destroy()
end

----------------------------------------------------------------------------------------------------------- layouts
-- The row interiors per screen layout (the preview's BOARD.rin and touchGeom's rin, settings.js): titles at their own
-- sizes on the left; controls end RightPad from the row's right edge, scaled by K about the row's middle; slider tracks
-- are TrackW long. Heights: rows / headers / the crosshair preview.
local LAYOUT = {
	Board = { Tx = 22.8, Ty = 14.2, Ts = 24, Dx = 24.68, Dy = 46, Ds = 15, K = 1, TrackW = 445.12, RowH = 76.8, HeaderH = 44, PreviewH = 150, RightPad = ROW_W - RIGHT },
	Phone = { Tx = 18, Ty = 10, Ts = 22, Dx = 19, Dy = 39, Ds = 18, K = 0.82, TrackW = 190, RowH = 72, HeaderH = 40, PreviewH = 120, RightPad = 18 },
	Tablet = { Tx = 20, Ty = 13, Ts = 22, Dx = 21, Dy = 44, Ds = 15, K = 0.86, TrackW = 190, RowH = 76, HeaderH = 40, PreviewH = 120, RightPad = 18 },
}
FinalRows.Layouts = LAYOUT

-- the layout, the row width and the row height for this build (ctx.Layout / Width / RowHeight; the prototype's own size
-- on the board). RowHeight may be the standard row's or this row's own: headers take < 60, the preview > 100.
local function layoutFor(ctx: any, kind: string, protoW: number, protoH: number): (any, number, number)
	local L = LAYOUT[ctx.Layout or "Board"] or LAYOUT.Board
	local board = L == LAYOUT.Board
	local width = if type(ctx.Width) == "number" and ctx.Width > 0 then ctx.Width else protoW
	local wanted = ctx.RowHeight
	local height: number
	if kind == "Header" then
		height = if type(wanted) == "number" and wanted > 0 and wanted < 60 then wanted elseif board then protoH else L.HeaderH
	elseif kind == "Preview" then
		height = if type(wanted) == "number" and wanted > 100 then wanted elseif board then protoH else L.PreviewH
	else
		height = if type(wanted) == "number" and wanted >= 50 and wanted <= 100 then wanted elseif board then protoH else L.RowH
	end
	return L, width, height
end

-- Re-places the row's own parts for another layout (phone / tablet rows, or another width): the board prototype's
-- geometry mapped the way the preview's touchGeom draws it. Nested parts follow their parents' scale layout.
local function relayout(self: any, kind: string, L: any, width: number, height: number)
	local root = self.Gui
	local fromW, fromH = self._dw, self._dh
	local fromRight = RIGHT * fromW / ROW_W
	local fromCy = fromH / 2
	local boxes: { [GuiObject]: Box } = {}
	for _, child in root:GetChildren() do
		if child:IsA("GuiObject") then
			boxes[child] = rowBox(self, child)
		end
	end
	local trackPart = root:FindFirstChild("Track")
	local boardTrack = if trackPart ~= nil and boxes[trackPart :: GuiObject] ~= nil then boxes[trackPart :: GuiObject] else nil
	self._dw, self._dh = width, height
	local k = L.K
	local right = width - L.RightPad
	local cy = height / 2
	local tShift = (height - L.RowH) / 2 -- taller rows keep their title block centred
	local function control(b: Box): Box
		return { X = right - (fromRight - b.X) * k, Y = cy + (b.Y - fromCy) * k, W = b.W * k, H = b.H * k }
	end
	local function text(b: Box, x: number, top: number, size: number): Box
		local drawn = size * FONT_K
		return { X = x, Y = top + 0.605 * size + tShift - drawn / 2, W = math.min(b.W, math.max(40, (right - x) * 0.62)), H = drawn }
	end
	for child, b in boxes do
		local name = child.Name
		local box: Box
		if name == "Bg" then
			box = { X = 0, Y = 0, W = width, H = height }
		elseif kind == "Header" and name == "Label" then
			local drawn = 20 * k * FONT_K
			box = { X = L.Tx, Y = cy - drawn / 2, W = b.W, H = drawn }
		elseif kind == "Header" and name == "Hint" then
			local drawn = 15 * k * FONT_K
			box = { X = width - 22 * k - b.W * k, Y = cy - drawn / 2, W = b.W * k, H = drawn }
		elseif kind == "Header" and name == "Rule" then
			box = { X = b.X, Y = cy - b.H / 2, W = b.W, H = b.H } -- laid between the label and the hint later
		elseif name == "Title" then
			box = text(b, L.Tx, L.Ty, L.Ts)
		elseif name == "Desc" then
			box = text(b, L.Dx, L.Dy, L.Ds)
		elseif (name == "Track" or name == "Fill") and boardTrack ~= nil then
			-- the track keeps its right end's place against the controls; its length is the layout's
			local trackRight = right - (fromRight - (boardTrack.X + boardTrack.W)) * k
			local c = control(b)
			box = { X = trackRight - L.TrackW, Y = c.Y, W = if name == "Track" then L.TrackW else b.W * L.TrackW / boardTrack.W, H = c.H }
		else
			box = control(b)
		end
		place(self, child, box)
	end
	self._right = right
end

----------------------------------------------------------------------------------------------------------- build
local function rowName(kind: string, item: any): string
	local id = tostring(item.Key or item.Action or item.Label or kind)
	return kind .. "_" .. (string.gsub(id, "[^%w]", ""))
end

local function addHit(self: any)
	local hit = Instance.new("TextButton")
	hit.Name = "Hit"
	hit.Text = ""
	hit.AutoButtonColor = false
	hit.BackgroundTransparency = 1
	hit.BorderSizePixel = 0
	hit.Selectable = true
	hit.AnchorPoint = Vector2.new(0.5, 0.5)
	hit.Position = UDim2.fromScale(0.5, 0.5)
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 0
	local blank = Instance.new("Frame")
	blank.Name = "NoSelectionImage"
	blank.BackgroundTransparency = 1
	blank.Size = UDim2.fromScale(0, 0)
	hit.SelectionImageObject = blank
	hit.Parent = self.Gui
	self.Hit = hit
	table.insert(self._conns, hit.Activated:Connect(function()
		self:Activate(nil)
	end))
	table.insert(self._conns, hit.MouseEnter:Connect(function()
		self:Hover(true)
	end))
	table.insert(self._conns, hit.MouseLeave:Connect(function()
		self:Hover(false)
	end))
	table.insert(self._conns, hit.InputBegan:Connect(function(input: InputObject)
		local inputType = input.UserInputType
		if (inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch) or capturing(self) then
			return
		end
		local t = now(self)
		if self.Kind == "Toggle" then
			pressDown(self, self._k.Press, t) -- M4 starts on touch-down
		end
	end))
	table.insert(self._conns, hit.InputEnded:Connect(function(input: InputObject)
		local inputType = input.UserInputType
		if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
			if self.Kind == "Toggle" then
				pressUp(self, self._k.Press, now(self))
			end
		end
	end))
	Kit.bindActivate(hit, function()
		self:Activate(nil)
	end)
end

function FinalRows.build(kind: string, prototype: GuiObject?, item: any, binding: any, ctx: any): any
	assert(PAINT[kind] ~= nil or kind == "Header", "FinalRows.build: unknown kind " .. tostring(kind))
	local context = ctx or {}
	local proto = prototype or FinalRows.prototype(kind)
	local root = proto:Clone() :: GuiObject
	root.Name = rowName(kind, item)
	root.Visible = true
	root:SetAttribute("FinalRowKind", kind)
	root:SetAttribute("FinalRowKey", item.Key or item.Action)
	local dw = proto:GetAttribute("DesignWidth")
	local dh = proto:GetAttribute("DesignHeight")
	local defaultH = if kind == "Header" then HEIGHT.Header elseif kind == "Preview" then HEIGHT.Preview else HEIGHT.Row
	local self: any = setmetatable({
		Gui = root,
		Height = if type(dh) == "number" then dh else defaultH,
		Kind = kind,
		Item = item,
		Hit = nil,
		Focusables = {},
		_ctx = context,
		_motion = context.Motion or SettingsMotion,
		_binding = binding,
		_dw = if type(dw) == "number" then dw else ROW_W,
		_dh = if type(dh) == "number" then dh else defaultH,
		_k = {},
		_conns = {},
		_later = {},
		_beat = nil,
		_destroyed = false,
		_hovering = false,
		_flickAt = -math.huge,
		_activatedAt = -math.huge,
		_pressAt = -math.huge,
		_hov = newAnim(0),
		_red = newPulse(0.6),
	}, View)
	-- phone / tablet rows (or another width): re-place the row's parts for that layout first
	self._right = RIGHT * self._dw / ROW_W
	local layout, width, height = layoutFor(context, kind, self._dw, self._dh)
	if math.abs(width - self._dw) > 0.01 or math.abs(height - self._dh) > 0.01 or layout.K ~= 1 then
		relayout(self, kind, layout, width, height)
	end
	self.Height = self._dh
	self._key = keyOf(self)
	self._row = rowFor(self._key)
	self._controller = keyController(self) -- every row: capturing() ignores clicks while a key listens
	routeButtons(self, root, function()
		self:Activate(nil)
	end)

	-- titles
	local title = part(root, "Title")
	setText(title, item.Label or "")
	local desc = part(root, "Desc")
	self._desc = desc
	setText(desc, descOf(self))
	local descLabel = textLabelOf(desc)
	if descLabel ~= nil then
		self._descLabel = descLabel
		self._descColor = descLabel.TextColor3
	end
	-- the screen's text rules (PLAN §6): under 1000 px of canvas only the title shows, centred in the row; on a TV the
	-- description grows 15 -> 18 px (D14), its top kept
	if desc ~= nil and context.HideDesc == true then
		desc.Visible = false
		if title ~= nil then
			local tb = rowBox(self, title)
			place(self, title, { X = tb.X, Y = self._dh / 2 - tb.H / 2, W = tb.W, H = tb.H })
		end
	elseif desc ~= nil and context.TenFoot == true then
		local db = rowBox(self, desc)
		place(self, desc, { X = db.X, Y = db.Y, W = db.W, H = db.H * 18 / 15 })
	end
	-- the row background (M3 lightens it #262626 -> #303030)
	local bg = part(root, "Bg")
	if bg ~= nil and kind ~= "Header" then
		local base = colorOf(bg)
		local image = bg:IsA("ImageLabel") or bg:IsA("ImageButton")
		if image and base.R > 0.9 and base.G > 0.9 and base.B > 0.9 then
			-- baked art can't be lightened by a tint: a faint white sheet over it does the same
			local shine = Instance.new("Frame")
			shine.Name = "HoverShine"
			shine.BackgroundColor3 = WHITE
			shine.BorderSizePixel = 0
			shine.AnchorPoint = Vector2.new(0.5, 0.5)
			shine.Position = bg.Position
			shine.Size = bg.Size
			shine.ZIndex = bg.ZIndex
			local shineCorner = Instance.new("UICorner")
			shineCorner.CornerRadius = UDim.new(0, 8)
			shineCorner.Parent = shine
			shine.Parent = bg.Parent
			self._bgShine = alphaOf(shine)
			setHide(self._bgShine, 1)
		else
			self._bg = bg
			self._bgColor = base
			self._bgHover = lighten(base, 10 / 255)
		end
	end

	if kind ~= "Header" and kind ~= "Preview" then
		addHit(self)
		self.Focusables = { self.Hit }
	end
	if kind == "Slider" then
		buildSlider(self)
	elseif kind == "Toggle" then
		buildToggle(self)
	elseif kind == "Picker" then
		buildPicker(self)
	elseif kind == "Stepper" then
		buildStepper(self)
	elseif kind == "Key" then
		buildKey(self)
		self:_showKey(false)
	elseif kind == "Header" then
		buildHeader(self)
	elseif kind == "Preview" then
		buildPreview(self)
	end

	-- the binding: every setting row follows its key (this screen, another screen, the server)
	if binding ~= nil and binding.RowChanged ~= nil and (kind ~= "Header" and kind ~= "Key") then
		table.insert(self._conns, binding.RowChanged:Connect(function(key: string, _value: any)
			if self._destroyed then
				return
			end
			if kind == "Preview" then
				if table.find(CROSSHAIR_KEYS, key) ~= nil then
					previewChanged(self)
				end
			elseif key == self._key then
				follow(self, true)
			end
		end))
	end
	self:Step(now(self)) -- the resting look, set at build (the screen's fades record it)
	return self
end

return FinalRows
