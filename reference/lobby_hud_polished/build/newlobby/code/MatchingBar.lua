--!strict
--[[
	MatchmakingController.Banner.MatchingBar (2026-11-02, LobbyHUDNewPolished build, session lhp-matchbar; plan
	reference/lobby_hud_polished/PLAN.md "The Matching Bar", §6 M11, §8, §10 D16 / D25-D27; contract build/CONTRACT.md
	§3.3; record build/matchbar/CHANGES.md) — the binder of the user's Matching Bar (Figma "Splatoon UI" › InkShot ›
	LobbyHUDNewPolished › Matching Bar 1528:1946): StarterGui.UI.MatchmakingScreen with gui Version "MatchingBar" (built
	by build/matchbar/template_v2.lua). The parent module Banner hands it the screen when Screen.Bar exists; the old
	banner (Screen.Banner, Figma 1160:242) keeps Banner's own binder: that is the rollback (the old template back as
	MatchmakingScreen, no code change).
	The motion is the preview engine's renderBanner (reference/lobby_hud_polished/preview/hud.js) beat for beat, on the
	game's InkSplat curves (x4 = the 1/4-speed ink look; hover / press feedback at full speed). Everything moves from
	Step(dt): no tweens, so specs and Edit previews see what a player sees.
	  Same API as Banner (MatchmakingController calls it through pcalls):
	  MatchingBar.bind(gui, actions) -> binder?   actions.Cancel() = the ✖ (click, tap, pad A; UiFx's Activated)
	  binder:Land(mode, status, color, timer)   B1: an ink splat land (x4, 6° tilt) + a white ring + 9 dark drops; the
	                                            card slides in, the character rises out of it, the mode stamps, the
	                                            status slides in, the clock stamps, the ✖ pops while its X spins in
	  binder:SetStatus(text, color)             a new line stamps (x1.18 -> 0.97 -> 1); a searching line's dots cycle
	                                            3x a second (Matching / Adding bots / Searching again; Teleporting... stays)
	  binder:SetTimer(seconds, frozen)          B2: m:ss, a x1.12 punch on each new second unless frozen
	  binder:SetMode(mode)                      B10: the mode flips (old squashes, new springs open), the clock punches
	  binder:Found()                            B7: punch x1.05, the character hops 14 px, the pill flashes lime, a lime
	                                            ring + 14 drops; D25: the X spins out, the face turns lime and a dark ✓
	                                            pops in (gui FoundButton = "Dry": the ✖ dries away as before)
	  binder:Cancel()                           B4: press dip, a pink ring + 8 drops at the ✖, the bar shakes ±9 px
	                                            (13 Hz, 0.4 s) and dries at +0.85 (the controller writes the status)
	  binder:HideCancel() / ShowCancel()        the ✖ dries away / comes back (after Found() with "Check" the ✓ stays)
	  binder:Dry(delay?)   binder:SetDock(on)   binder:Hover(on)   binder:IsShown()   binder:IsGone()
	  binder:GetCancel()   binder:Press(name)   binder:Step(dt)   binder:Refit()   binder:Reset()   binder:Inspect()
	  binder:Destroy()
	Texts: the model's lines in the frame's case ("MATCHMAKING..." -> "Matching...", "MATCH FOUND!" -> "Match found!",
	the others in sentence case; "1V1" -> "1v1"), white / lime / #FF4F6D for the model's grey / lime / red. D27: the
	mode keeps "1v1"'s left edge and shrinks to fit ModeFit (gui attribute, 100) design px; "Match found!" and
	"Teleporting..." shrink to 154 px, clear of the ✖. The "1v1" look (black 52 % + a 5 px white outline OUTSIDE the
	letters): Roblox draws a UIStroke centred on the letter edge, so the fill is opaque and pre-mixed (52 % black over the
	card's grey, or over the pill without the card) and the outline is 10 px (5 px shows). Texts are sized here (not
	TextScaled): screen px = design px x height / 1080, over 100 px through the label's own UIScale (Roblox's cap).
	D26: the character is the player's own avatar (rbxthumb AvatarBust; gui Character = "None" hides it), the card is
	its shape in grey (CardArt = "None" hides it): the Figma pictures are another studio's art and are not shipped.
	Layout (B11 / B12, §8): one rule, scale = screen height / 1080, from the screen's top centre; Phone x PhoneScale
	(1.25), TV x TvScale (1.12) inside the TvSafe (90 %) area, PC / tablet as drawn (device rule of CONTRACT §3.1, gui
	ForceDevice for previews); never under Roblox's top bar (6 px below it); over a menu it docks x0.8 from its top,
	62 px up (0.32 s Back Out 1.4, back after 0.06 s). FinalSettings' UI SCALE (0.8 - 1.2) is one more factor from the
	top centre, drawn here (gui UiScaleSelf = true, set at bind: DisplaySettingsController.UiScaler leaves the screen
	alone; the value = gui attribute UiScale, else SettingsController's while the game runs, as HudPolished does). Gamepad: the controller links the lobby's party + Up to the ✖
	(D18); the ✖'s Up is the lobby top bar's gear while it shows (PLAN §3). The rings and drops draw over the bar on a
	runtime layer (BarInkFx). Owner: LobbyHUDNewPolished build, session lhp-matchbar.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local UiFolder = script.Parent.Parent.Parent.Parent.UI
local InkSplat = require(UiFolder.InkSplat)
local UiFx = require(UiFolder.UiFx)

local MatchingBar = {}
MatchingBar.__index = MatchingBar

MatchingBar.Design = "MatchingBar"
MatchingBar.LandPreset = table.freeze({ From = 0.2, Peak = 1.12, Hit = 0.09, Settle = 0.14, Turn = 6 }) -- the Splat, 6°
MatchingBar.DockScale = 0.8 -- B11
MatchingBar.DockUp = 62 -- design px the docked bar moves up (it is taller than the old box)
MatchingBar.DockTime = 0.32 -- s, Back Out 1.4 (the preview's showMenu / hideMenu)
MatchingBar.DockBackDelay = 0.06
MatchingBar.TopbarMargin = 6 -- px under Roblox's top bar (B12)
MatchingBar.PhoneHeight = 500 -- px: a touch screen this short is a phone (gui PhoneHeight overrides)
MatchingBar.PhoneScale = 1.25 -- §8 (gui PhoneScale overrides)
MatchingBar.TvScale = 1.12 -- §8 (gui TvScale)
MatchingBar.TvSafe = 0.9 -- the title-safe area (gui TvSafe)
MatchingBar.ModeFit = 100 -- D27: design px the mode may use (gui ModeFit)
MatchingBar.StatusFit = 154 -- design px "Match found!" / "Teleporting..." may use (the preview's fit)
MatchingBar.Avatar = "rbxthumb://type=AvatarBust&id=%d&w=420&h=420" -- D26 default character
MatchingBar.GearPath = table.freeze({ "LobbyScreen", "Screen", "TopBar", "SettingsBtn" }) -- the ✖'s Up (PLAN §3)
MatchingBar.Colors = table.freeze({
	White = Color3.new(1, 1, 1),
	Lime = Color3.fromRGB(178, 240, 44), -- #B2F02C (Match found! / Teleporting..., the ring, the flash)
	Red = Color3.fromRGB(255, 79, 109), -- #FF4F6D (Cancelled and the reason lines)
	Pink = Color3.fromRGB(255, 45, 149), -- #FF2D95 (the ✖'s ring and drops)
	Dark = Color3.fromRGB(30, 30, 30), -- #1E1E1E (the land's drops: the panel's ink)
	ModelGrey = Color3.fromRGB(140, 143, 156), -- MatchmakingModel.Colors.Grey -> White
	ModelRed = Color3.fromRGB(255, 80, 64), -- MatchmakingModel.Colors.Red -> Red
} :: { [string]: Color3 })
-- the ink rings: white ellipse pictures (build/matchbar/art/ring_*.png, tools/make_rings.py) whose centre line is the
-- ellipse rx = R, ry = 0.42 R; Ext = picture size / rx
MatchingBar.Rings = table.freeze({
	Land = { Image = "rbxassetid://113176741583193", Ext = { 2.04618, 0.88554 }, R = 320, Ts = 1.4 },
	Found = { Image = "rbxassetid://107156430925665", Ext = { 2.06275, 0.90081 }, R = 330, Ts = 1.6 },
	Cancel = { Image = "rbxassetid://85315381444017", Ext = { 2.11411, 0.95436 }, R = 96, Ts = 1 },
})
-- the frame's words for the model's lines (anything else in capitals reads in sentence case)
MatchingBar.Words = table.freeze({
	["MATCHMAKING..."] = "Matching...",
} :: { [string]: string })
-- the searching lines whose dots cycle 3x a second (B2); the others stay still ("Teleporting..." in the preview)
MatchingBar.Dots = table.freeze({
	["Matching..."] = true,
	["Adding bots..."] = true,
	["Searching again..."] = true,
} :: { [string]: boolean })

-- design px (the 1920 x 1080 frame; Figma 1528:1946 and the preview's pivots)
local SEC_X, SEC_Y, SEC_W, SEC_H = 661, 77, 582, 167 -- the Bar section (the Figma group: 661-1243 x 77-244)
local SCREEN_CX = 960
local CENTRE = Vector2.new(952, 168.5) -- the land / found pivot and their rings (the group's centre x, the pill's y)
local PIVOT = table.freeze({
	Mode = Vector2.new(801.8, 170.7), -- "1v1"'s centre (the stamp)
	Status = Vector2.new(928.84, 152.38), -- the status's left edge (the stamp grows to the right)
})
local SIZE = table.freeze({ Mode = 69.3, Status = 34.65, Clock = 46.2 }) -- FredokaOne px (Figma 60 / 30 / 40 x 1.155)
-- (2026-11-18, LobbyHUD new lobby build/newlobby) gui TextFont = "Luckiest": Luckiest Guy at Figma's own sizes (Roblox's
-- Luckiest Guy measures as Figma's, so no x1.155)
local SIZE_LUCKIEST = table.freeze({ Mode = 60, Status = 30, Clock = 40 })
local REF = table.freeze({ -- Figma's glyph widths, to turn design px of ink into FredokaOne advances
	Mode = { Text = "1v1", Ink = 76.8, LgSize = 60 },
	Status = { Text = "Matching...", Ink = 145.47, LgSize = 30 },
})
local STROKE = 10 -- the mode's white outline, design px (centred on the letter edge: 5 px shows)
local MIX = 0.52 -- the mode's fill: black at 52 % over what is behind it
local HOVER_GLOW = 0.12 -- B3: 12 % brighter
local NEVER = -1e9
local TEXT_CAP = 100 -- Roblox draws text at most this many px tall

------------------------------------------------------------------------------------------------
-- Pure curves (the preview engine's helpers; t = real seconds since the beat, <= 0 = not started)
------------------------------------------------------------------------------------------------

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function u01(t: number, d: number): number
	return math.clamp(t / d, 0, 1)
end

local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end

local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

local function outBack(u: number, s: number): number
	return 1 + (s + 1) * (u - 1) ^ 3 + s * (u - 1) ^ 2
end

-- a stamp / pop: `from` -> `peak` (55 % of `dur`, outQuart) -> 1 (outCubic)
function MatchingBar.pop(t: number, dur: number, from: number, peak: number): number
	if t <= 0 then
		return from
	end
	local u = t / dur
	if u >= 1 then
		return 1
	end
	if u < 0.55 then
		return lerp(from, peak, outQuart(u / 0.55))
	end
	return lerp(peak, 1, outCubic((u - 0.55) / 0.45))
end

-- the press dip 0.93 -> 1.06 -> 1 over 0.26 s (HudMotion.press, full speed)
function MatchingBar.press(t: number): number
	if t <= 0 or t >= 0.26 then
		return 1
	end
	if t < 0.05 then
		return lerp(1, 0.93, outQuart(t / 0.05))
	elseif t < 0.12 then
		return lerp(0.93, 1.06, outQuart((t - 0.05) / 0.07))
	end
	return lerp(1.06, 1, outCubic((t - 0.12) / 0.14))
end

-- a shake that decays to 0 over `dur`
function MatchingBar.shake(t: number, dur: number, amp: number, hz: number): number
	if t <= 0 or t >= dur then
		return 0
	end
	return amp * (1 - t / dur) * math.sin(2 * math.pi * hz * t)
end

-- a decaying wobble (the ✖'s hover)
function MatchingBar.wob(t: number, amp: number, hz: number, decay: number): number
	if t <= 0 then
		return 0
	end
	return amp * math.exp(-decay * t) * math.sin(2 * math.pi * hz * t)
end

-- an InkSplat curve at the plan's time scale `ts` (InkSplat runs at InkSplat.TimeScale)
local function at(t: number, ts: number): number
	return t * InkSplat.TimeScale / ts
end

function MatchingBar.landPose(t: number, reduced: boolean?): InkSplat.Pose
	return InkSplat.land(at(t, InkSplat.TimeScale), MatchingBar.LandPreset :: any, 1, nil, reduced)
end

function MatchingBar.punch(t: number, peak: number, ts: number, reduced: boolean?): number
	return InkSplat.punch(at(t, ts), peak, reduced)
end

function MatchingBar.dry(t: number, reduced: boolean?): InkSplat.Pose
	return InkSplat.dry(at(t, 2), reduced)
end

function MatchingBar.burst(t: number, ts: number, reduced: boolean?): InkSplat.Pose
	return InkSplat.burst(at(t, ts), reduced)
end

-- seconds the bar takes to dry (InkSplat dry at x2)
function MatchingBar.dryTime(): number
	return InkSplat.dryEnd() * 2 / InkSplat.TimeScale
end

-- the ✖ / ✓ fade-in of the parts: shown 0.08 s after they start
local function fade(u: number): number
	return if u <= 0 then 0 else math.clamp(u / 0.08, 0, 1)
end

------------------------------------------------------------------------------------------------
-- Texts (pure)
------------------------------------------------------------------------------------------------

-- the model's mode label in the frame's case: "1V1" -> "1v1" (TDM / CTF / FFA / SOLO stay)
function MatchingBar.modeText(mode: string): string
	local a, b = string.match(mode, "^(%d+)V(%d+)$")
	if a ~= nil then
		return a .. "v" .. b
	end
	return mode
end

-- the model's status line in the frame's words: "MATCHMAKING..." -> "Matching...", other capitals in sentence case
function MatchingBar.statusText(text: string): string
	local word = MatchingBar.Words[text]
	if word ~= nil then
		return word
	end
	if string.find(text, "%l") ~= nil or string.find(text, "%u") == nil then
		return text
	end
	return string.upper(string.sub(text, 1, 1)) .. string.lower(string.sub(text, 2))
end

-- the model's colours in the frame's: grey -> white, red -> #FF4F6D, lime stays
function MatchingBar.statusColor(color: Color3): Color3
	local function near(a: Color3, b: Color3): boolean
		return math.abs(a.R - b.R) < 0.02 and math.abs(a.G - b.G) < 0.02 and math.abs(a.B - b.B) < 0.02
	end
	local c = MatchingBar.Colors
	if near(color, c.ModelGrey) then
		return c.White
	elseif near(color, c.ModelRed) then
		return c.Red
	end
	return color
end

local function dots(text: string, since: number): string
	if not MatchingBar.Dots[text] then
		return text
	end
	local n = 1 + (math.floor(math.max(0, since) * 3) % 3)
	return string.sub(text, 1, -4) .. string.rep(".", n)
end

-- (2026-11-13, audit Modular) the "m:ss" clock's one owner: Shared.Utilities.Format.clock (the same output)
local formatClock = (require(game:GetService("ReplicatedStorage").Shared.Utilities.Format) :: any).clock
local function clock(seconds: number): string
	return formatClock(seconds)
end

-- FredokaOne advance of `text` per px of TextSize (TextService works anywhere, Edit and specs included)
local widths: { [string]: number } = {}
function MatchingBar.advance(text: string, font: string?): number
	local key = (font or "") .. "|" .. text
	local cached = widths[key]
	if cached ~= nil then
		return cached
	end
	local ok, size = pcall(function(): Vector2
		return TextService:GetTextSize(text, 100, if font == "Luckiest" then Enum.Font.LuckiestGuy else Enum.Font.FredokaOne, Vector2.new(1e5, 1e5))
	end)
	local value = if ok then size.X / 100 else #text * 0.55
	widths[key] = value
	return value
end

-- D27 / the status fit: the TextSize (design px) for `text` so its advance stays within `fit` design px of Figma ink
-- (measured on the reference string, "1v1" / "Matching...")
function MatchingBar.fitSize(text: string, size: number, fit: number?, ref: { Text: string, Ink: number, LgSize: number? }?, font: string?): number
	if fit == nil or ref == nil or text == "" then
		return size
	end
	-- (2026-11-18) Luckiest Guy draws as Figma does: the fit is advance px at the size the reference is drawn at
	local limit = if font == "Luckiest" then fit * size / (ref.LgSize or size) else fit * MatchingBar.advance(ref.Text) * size / ref.Ink -- the fit in advance px
	local width = MatchingBar.advance(text, font) * size
	if width <= limit then
		return size
	end
	return size * limit / width
end

------------------------------------------------------------------------------------------------
-- Layout (pure, B11 / B12 / §8)
------------------------------------------------------------------------------------------------

export type Layout = {
	Device: string,
	Unit: number, -- screen px per design px (height / 1080)
	Factor: number, -- the device's section factor
	CentreX: number, -- gui px from the gui's centre
	CentreY: number, -- gui px from the gui's top
	UiScale: number, -- the FinalSettings UI SCALE drawn on top (UiScaler's SettingsUiScale), 1 without it
	Width: number, -- the section's px size before its UIScales
	Height: number,
	Scale: number, -- its "Fit" UIScale (device x dock)
	Drawn: number, -- the scale it is drawn at (Fit x the UI scale)
	Top: number, -- its drawn top, gui px
}

-- The device rule of CONTRACT §3.1: TV, else touch (or gui ForceDevice "Touch") -> Phone under PhoneHeight, else
-- Tablet; else PC. ForceDevice may also name the device.
function MatchingBar.device(gui: Instance?, height: number): string
	local forced = if gui ~= nil then gui:GetAttribute("ForceDevice") else nil
	if forced == "PC" or forced == "TV" or forced == "Tablet" or forced == "Phone" then
		return forced
	end
	local okTv, tv = pcall(function(): boolean
		return GuiService:IsTenFootInterface()
	end)
	if okTv and tv then
		return "TV"
	end
	local touch = forced == "Touch" or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
	if touch then
		local phoneHeight = if gui ~= nil then gui:GetAttribute("PhoneHeight") else nil
		return if height < (if type(phoneHeight) == "number" then phoneHeight else MatchingBar.PhoneHeight) then "Phone" else "Tablet"
	end
	return "PC"
end

--[[
	Where the bar sits: `size` = the gui's AbsoluteSize, `guiTop` = its top in device px (AbsolutePosition.Y + the
	inset), `inset` = Roblox's top bar height, `dock` 0 (rest) .. 1 (docked; it overshoots on its Back Out), `device`,
	`o` = gui overrides { PhoneScale, TvScale, TvSafe }, UiScale = the FinalSettings UI SCALE (0.8 - 1.2) and SelfScale.
	The preview scales the section from the frame's top centre (960, 0), placed at the screen's top centre (TV: the safe
	area's top); the setting is one more factor of that, so the bar keeps its top centre. Drawn = the scale it shows at;
	Scale = what the binder writes into Fit: Drawn when it scales itself (gui UiScaleSelf = true, the default), else
	without the setting (DisplaySettingsController.UiScaler then draws it through its own SettingsUiScale).
]]
function MatchingBar.layout(size: Vector2, guiTop: number, inset: number, dock: number, device: string, o: { [string]: any }?): Layout?
	local w, h = size.X, size.Y
	if w <= 0 or h <= 0 then
		return nil
	end
	local opts = o or {}
	local unit = h / 1080
	local factor = 1
	local safeTop = 0
	if device == "Phone" then
		factor = if type(opts.PhoneScale) == "number" and opts.PhoneScale > 0 then opts.PhoneScale else MatchingBar.PhoneScale
	elseif device == "TV" then
		factor = if type(opts.TvScale) == "number" and opts.TvScale > 0 then opts.TvScale else MatchingBar.TvScale
		local safe = if type(opts.TvSafe) == "number" and opts.TvSafe > 0 then opts.TvSafe else MatchingBar.TvSafe
		safeTop = (1 - safe) / 2 * h
	end
	local setting = if type(opts.UiScale) == "number" and opts.UiScale == opts.UiScale and opts.UiScale > 0 then opts.UiScale else 1
	local k = unit * factor * setting
	local restTop = safeTop + SEC_Y * k
	if inset > 0 then
		restTop = math.max(restTop, inset + MatchingBar.TopbarMargin - guiTop)
	end
	local dockTop = safeTop + (SEC_Y - MatchingBar.DockUp) * k
	local top = lerp(restTop, dockTop, dock)
	local drawn = factor * setting * lerp(1, MatchingBar.DockScale, dock)
	local height = SEC_H * unit
	return {
		Device = device,
		Unit = unit,
		Factor = factor,
		UiScale = setting,
		CentreX = (SEC_X + SEC_W / 2 - SCREEN_CX) * k,
		CentreY = top + height * drawn / 2,
		Width = SEC_W * unit,
		Height = height,
		Scale = if opts.SelfScale == true then drawn else drawn / setting,
		Drawn = drawn,
		Top = top,
	}
end

------------------------------------------------------------------------------------------------
-- The binder
------------------------------------------------------------------------------------------------

type Box = { X: number, Y: number, W: number, H: number } -- design px: left, top, width, height

type Part = {
	Inst: GuiObject,
	Parent: Box, -- the parent's design box
	Box: Box, -- its own design box at rest
	Position: UDim2,
	Size: UDim2,
	Scale: UIScale?,
}

type Fade = { Inst: Instance, Prop: string, Base: number, Last: number? }

type Ring = { Inst: ImageLabel, Kind: string, At: number }

type Fx = { At: number, Kind: string }

local function find(root: Instance, path: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

-- a part's own UIScale by name ("Fit" on the section, "Pose" on the moving parts; only UIScales count)
local function scaleOf(inst: Instance?, name: string?): UIScale?
	if inst == nil then
		return nil
	end
	local wanted = name or "Pose"
	for _, child in inst:GetChildren() do
		if child:IsA("UIScale") and child.Name == wanted then
			return child
		end
	end
	return nil
end

local function childBox(parent: Box, inst: GuiObject): Box
	local p, s = inst.Position, inst.Size
	local w, h = s.X.Scale * parent.W, s.Y.Scale * parent.H
	local cx, cy = parent.X + p.X.Scale * parent.W, parent.Y + p.Y.Scale * parent.H
	return { X = cx - w * inst.AnchorPoint.X, Y = cy - h * inst.AnchorPoint.Y, W = w, H = h }
end

-- the paths a Matching Bar template must have (CONTRACT §3.3)
MatchingBar.Paths = table.freeze({
	"Pose", "Pose.Pill", "Pose.PillLime", "Pose.Card", "Pose.Card.Shape", "Pose.Card.Mode", "Pose.Character",
	"Pose.Panel", "Pose.Panel.Plate", "Pose.Panel.Hourglass", "Pose.Panel.Status", "Pose.Panel.Clock",
	"Pose.CancelBtn", "Pose.CancelBtn.Base", "Pose.CancelBtn.BaseLime", "Pose.CancelBtn.X", "Pose.CancelBtn.Check",
})

-- Binds a Matching Bar template's clone. nil when it isn't one (Screen.Bar and its parts).
function MatchingBar.bind(gui: ScreenGui, actions: any): any
	local screen = gui:FindFirstChild("Screen")
	local section = if screen ~= nil then screen:FindFirstChild("Bar") else nil
	if section == nil or not section:IsA("GuiObject") then
		return nil
	end
	for _, path in MatchingBar.Paths do
		if find(section, path) == nil then
			return nil
		end
	end
	local self = setmetatable({}, MatchingBar) :: any
	self.Gui = gui
	self.Font = if gui:GetAttribute("TextFont") == "Luckiest" then "Luckiest" else nil -- (2026-11-18) the new lobby's Luckiest Guy
	self.Screen = screen
	self.Section = section
	self.FitScale = scaleOf(section, "Fit")
	self.Actions = actions or {}
	self.SectionBase = { Position = section.Position, Size = section.Size }
	local secBox: Box = { X = SEC_X, Y = SEC_Y, W = SEC_W, H = SEC_H }
	self.Parts = {} :: { [string]: Part }
	local function part(key: string, path: string, parentBox: Box): Part
		local inst = find(section, path) :: GuiObject
		local entry: Part = {
			Inst = inst,
			Parent = parentBox,
			Box = childBox(parentBox, inst),
			Position = inst.Position,
			Size = inst.Size,
			Scale = scaleOf(inst, "Pose"),
		}
		self.Parts[key] = entry
		return entry
	end
	local pose = part("Pose", "Pose", secBox)
	part("Pill", "Pose.Pill", pose.Box)
	part("PillLime", "Pose.PillLime", pose.Box)
	local card = part("Card", "Pose.Card", pose.Box)
	part("Shape", "Pose.Card.Shape", card.Box)
	part("Mode", "Pose.Card.Mode", card.Box)
	part("Character", "Pose.Character", pose.Box)
	local panel = part("Panel", "Pose.Panel", pose.Box)
	part("Plate", "Pose.Panel.Plate", panel.Box)
	part("Hourglass", "Pose.Panel.Hourglass", panel.Box)
	part("Status", "Pose.Panel.Status", panel.Box)
	part("Clock", "Pose.Panel.Clock", panel.Box)
	local cancel = part("Cancel", "Pose.CancelBtn", pose.Box)
	part("Base", "Pose.CancelBtn.Base", cancel.Box)
	part("BaseLime", "Pose.CancelBtn.BaseLime", cancel.Box)
	part("X", "Pose.CancelBtn.X", cancel.Box)
	part("Check", "Pose.CancelBtn.Check", cancel.Box)
	if find(section, "Pose.CancelBtn.Hi") ~= nil then
		part("Hi", "Pose.CancelBtn.Hi", cancel.Box)
	end
	local p = self.Parts
	self.PoseFrame = p.Pose.Inst
	self.PoseScale = p.Pose.Scale
	self.CancelButton = p.Cancel.Inst
	self.ModeLabel = p.Mode.Inst
	self.StatusLabel = p.Status.Inst
	self.ClockLabel = p.Clock.Inst
	self.ModeStroke = (p.Mode.Inst :: Instance):FindFirstChildOfClass("UIStroke")
	self.CancelUp = (p.Cancel.Inst :: any).NextSelectionUp
	self.Written = {} :: { [string]: any } -- last values written (writes only on change)
	-- transparency: every part's authored value, multiplied by its group's alpha
	self.Fades = {} :: { [string]: { Fade } }
	local function fadeOf(group: string, inst: Instance?, prop: string, base: number?)
		if inst == nil then
			return
		end
		local list = self.Fades[group]
		if list == nil then
			list = {}
			self.Fades[group] = list
		end
		table.insert(list, { Inst = inst, Prop = prop, Base = base or (inst :: any)[prop] :: number, Last = nil })
	end
	fadeOf("Body", p.Pill.Inst, "ImageTransparency")
	fadeOf("Body", p.Plate.Inst, "ImageTransparency")
	fadeOf("Card", p.Shape.Inst, "ImageTransparency")
	fadeOf("Mode", p.Mode.Inst, "TextTransparency", 0)
	fadeOf("Mode", self.ModeStroke, "Transparency", 0)
	fadeOf("Character", p.Character.Inst, "ImageTransparency", 0)
	fadeOf("Status", p.Hourglass.Inst, "ImageTransparency")
	fadeOf("Status", p.Status.Inst, "TextTransparency", 0)
	fadeOf("Clock", p.Clock.Inst, "TextTransparency", 0)
	fadeOf("Cancel", p.Base.Inst, "ImageTransparency")
	fadeOf("X", p.X.Inst, "ImageTransparency")
	-- these start hidden in the template: full strength when shown
	fadeOf("Lime", p.BaseLime.Inst, "ImageTransparency", 0)
	fadeOf("Check", p.Check.Inst, "ImageTransparency", 0)
	fadeOf("Flash", p.PillLime.Inst, "ImageTransparency", 0)
	if p.Hi ~= nil then
		fadeOf("Hi", p.Hi.Inst, "BackgroundTransparency", 0)
	end
	-- the ink layer over the bar (rings and drops); runtime only. They live in a full-size "Ink" frame inside it, so
	-- UiScaler (it scales the parts of each root frame, and leaves full-size ones alone) never scales them a second
	-- time: their sizes come from the bar's drawn size already
	self.Layer = InkSplat.layer(gui, "BarInkFx", 3)
	self.Ink = InkSplat.layer(self.Layer, "Ink", 1)
	self.Sprays = {
		Land = { Spray = InkSplat.Spray.new(self.Ink), Ts = 1.4 },
		Found = { Spray = InkSplat.Spray.new(self.Ink), Ts = 1.6 },
		Cancel = { Spray = InkSplat.Spray.new(self.Ink), Ts = 1 },
	}
	self.Rings = {} :: { Ring }
	self.Pending = {} :: { Fx }
	self.Connections = {} :: { RBXScriptConnection }
	self.T = 0
	self.Dock = 0
	self.DockFrom = 0
	self.DockTarget = 0
	self.DockAt = NEVER
	self.Hov = 0
	self.HovFrom = 0
	self.HovTarget = 0
	self.HovChangedAt = NEVER
	self.HovAt = NEVER
	self.LastSize = Vector2.zero
	self.LastInset = -1
	self.LastDevice = ""
	self.LastSetting = 1
	self.LastSelf = false
	self.SettingReadAt = NEVER
	self.SettingValue = nil :: number?
	self.LastLayout = nil :: Layout?
	-- FinalSettings' UI SCALE: this binder draws it from the bar's top centre, so UiScaler (DisplaySettingsController)
	-- leaves the screen alone; a template that says UiScaleSelf = false lets UiScaler draw it (read back in the layout)
	if gui:GetAttribute("UiScaleSelf") == nil then
		gui:SetAttribute("UiScaleSelf", true)
	end
	self.Unit = 1
	self.GearLinked = nil :: GuiObject?
	-- the ✖ (UiFx: sounds, gamepad ring, the touch hit area; its own hover / press scale off: B3 / B4 are ours)
	local button = self.CancelButton
	if button:IsA("GuiButton") then
		local handle = UiFx.Button(button, { HoverScale = 1, PressScale = 1 })
		self.Handle = handle
		table.insert(self.Connections, (handle.Activated :: any):Connect(function()
			if self.Shown and self:CanCancel() then
				local cancelAction = self.Actions.Cancel
				if cancelAction ~= nil then
					cancelAction()
				end
			end
		end))
		table.insert(self.Connections, (handle.StateChanged :: any):Connect(function(visual: string)
			self:Hover(visual == "Hot" or visual == "Pressed")
		end))
	end
	self:Refit()
	self:Reset()
	return self
end

-- Everything away at once (no bar up).
function MatchingBar.Reset(self: any)
	self.Shown = false
	self.LandAt = NEVER
	self.HideAt = nil
	self.Mode = ""
	self.PrevMode = nil
	self.ModeAt = NEVER
	self.Status = ""
	self.StatusColor = MatchingBar.Colors.White
	self.StatusAt = NEVER
	self.StatusSlide = true
	self.Seconds = 0
	self.Frozen = true
	self.SecondAt = NEVER
	self.FoundAt = NEVER
	self.Won = false
	self.ShakeAt = NEVER
	self.XPressAt = NEVER
	self.XGoneAt = nil
	self.ButtonAt = NEVER
	self.Hov = 0
	self.HovFrom = 0
	self.HovTarget = 0
	self.HovChangedAt = NEVER
	table.clear(self.Pending)
	self:Render()
end

-- B1: the bar lands with these texts (again after a cancel: B5).
function MatchingBar.Land(self: any, mode: string, status: string, color: Color3, timer: number?)
	local t = self.T
	self.Shown = true
	self.LandAt = t
	self.HideAt = nil
	self.Mode = MatchingBar.modeText(mode)
	self.PrevMode = nil
	self.ModeAt = NEVER
	self.Status = MatchingBar.statusText(status)
	self.StatusColor = MatchingBar.statusColor(color)
	self.StatusAt = t + 0.38
	self.StatusSlide = true
	self.Seconds = math.max(0, math.floor(timer or 0))
	self.Frozen = true
	self.SecondAt = NEVER
	self.FoundAt = NEVER
	self.Won = false
	self.ShakeAt = NEVER
	self.XPressAt = NEVER
	self.XGoneAt = nil
	self.ButtonAt = t + 0.48
	table.clear(self.Pending)
	-- the white ring and the dark drops at the hit (the land's peak, 3/4 of the way there)
	table.insert(self.Pending, { At = t + InkSplat.scaled(MatchingBar.LandPreset.Hit) * 0.75, Kind = "Land" })
	self:Render()
end

function MatchingBar.SetStatus(self: any, text: string, color: Color3)
	local line = MatchingBar.statusText(text)
	if line ~= self.Status then
		self.Status = line
		self.StatusAt = self.T
		self.StatusSlide = false
	end
	self.StatusColor = MatchingBar.statusColor(color)
end

function MatchingBar.SetTimer(self: any, seconds: number, frozen: boolean)
	local whole = math.max(0, math.floor(seconds))
	if whole ~= self.Seconds then
		if not frozen and whole >= 1 then
			self.SecondAt = self.T
		end
		self.Seconds = whole
	end
	self.Frozen = frozen
end

-- B10: one request switched the search: the mode flips, the clock restarts with a punch.
function MatchingBar.SetMode(self: any, mode: string)
	local text = MatchingBar.modeText(mode)
	if text == self.Mode then
		return
	end
	self.PrevMode = self.Mode
	self.Mode = text
	self.ModeAt = self.T
	self.SecondAt = NEVER
end

local function foundButton(self: any): string
	return if self.Gui:GetAttribute("FoundButton") == "Dry" then "Dry" else "Check"
end

-- the ✖'s hover look eases to `target` (0.15 s Cubic Out)
local function setHover(self: any, target: number)
	if target == self.HovTarget then
		return
	end
	self.HovFrom = self.Hov
	self.HovTarget = target
	self.HovChangedAt = self.T
	if target == 1 then
		self.HovAt = self.T
	end
end

-- B7: Match found!'s extras (the controller writes the status). D25: the ✖ becomes a lime ✓ and stays.
function MatchingBar.Found(self: any)
	local t = self.T
	self.FoundAt = t
	if foundButton(self) == "Check" then
		self.Won = true
		if self.XGoneAt ~= nil then
			-- a ✖ dried by an earlier HideCancel (a land with nothing to cancel) comes back as the ✓: it pops in again
			self.XGoneAt = nil
			if t > self.ButtonAt then
				self.ButtonAt = t
			end
		end
	elseif self.XGoneAt == nil then
		self.XGoneAt = t + 0.12
	end
	setHover(self, 0)
	table.insert(self.Pending, { At = t, Kind = "Found" })
end

-- B4: the ✖ press: dip, a pink ring + drops, the shake, then the bar dries at +0.85 (the controller writes Cancelled).
function MatchingBar.Cancel(self: any)
	local t = self.T
	self.XPressAt = t
	self.ShakeAt = t
	self.HideAt = t + 0.85
	setHover(self, 0)
	table.insert(self.Pending, { At = t + 0.02, Kind = "Cancel" })
end

-- Nothing to cancel any more: the ✖ dries away; after Found() with "Check" the ✓ stays (it closes the pill's end).
function MatchingBar.HideCancel(self: any)
	if self.Won then
		return
	end
	if self.XGoneAt == nil then
		self.XGoneAt = self.T
	end
end

-- The search can be cancelled again (a switch, a failed teleport): the ✖ comes back (it pops in again if it was gone).
function MatchingBar.ShowCancel(self: any)
	local back = self.XGoneAt ~= nil or self.Won
	self.XGoneAt = nil
	if self.Won then
		self.Won = false
		self.FoundAt = NEVER
	end
	if back and self.Shown and self.T >= self.ButtonAt then
		self.ButtonAt = self.T
	end
end

-- The bar dries away `delay` s from now (an earlier dry is kept).
function MatchingBar.Dry(self: any, delay: number?)
	local when = self.T + (delay or 0)
	if self.HideAt == nil or when < self.HideAt then
		self.HideAt = when
	end
end

local function dockValue(self: any, t: number): number
	local u = u01(t - self.DockAt, MatchingBar.DockTime)
	return lerp(self.DockFrom, self.DockTarget, outBack(u, 1.4))
end

-- B11: over a menu the bar docks (x0.8 from its top, 62 px up); back on Back. Gui Dock = false: never.
function MatchingBar.SetDock(self: any, on: boolean)
	local target = if on and self.Gui:GetAttribute("Dock") ~= false then 1 else 0
	if target == self.DockTarget then
		return
	end
	self.DockFrom = dockValue(self, self.T)
	self.DockTarget = target
	self.DockAt = self.T + (if target == 0 then MatchingBar.DockBackDelay else 0)
end

-- the ✖ can be pressed now
function MatchingBar.CanCancel(self: any): boolean
	return self.XGoneAt == nil and self.HideAt == nil and not self.Won
end

-- B3: the ✖ hovered / selected: x1.06, 12 % brighter, a wobble, the X turns 90° (0.15 s Cubic Out)
function MatchingBar.Hover(self: any, on: boolean)
	setHover(self, if on and self:CanCancel() then 1 else 0)
end

function MatchingBar.IsShown(self: any): boolean
	return self.Shown
end

-- Dried away (or never up): the controller hides the screen.
function MatchingBar.IsGone(self: any): boolean
	if not self.Shown then
		return true
	end
	return self.HideAt ~= nil and self.T - self.HideAt >= MatchingBar.dryTime()
end

function MatchingBar.GetCancel(self: any): GuiButton?
	return self.CancelButton
end

-- Specs / DevBridge: "CancelBtn" pressed like a click. true = it was there to press (the ✓ can't be pressed).
function MatchingBar.Press(self: any, name: string): boolean
	local button = self.CancelButton
	if name ~= "CancelBtn" or button == nil or not button.Visible or not self:CanCancel() then
		return false
	end
	return UiFx.Activate(button)
end

------------------------------------------------------------------------------------------------
-- Step and render
------------------------------------------------------------------------------------------------

local function reducedMotion(): boolean
	local ok, value = pcall(UiFx.IsReducedMotion)
	return ok and value == true
end

-- writes a property only when it changed (by more than eps for numbers)
local function put(self: any, key: string, inst: Instance?, prop: string, value: any, eps: number?)
	if inst == nil then
		return
	end
	local last = self.Written[key]
	if last ~= nil then
		if type(value) == "number" and type(last) == "number" then
			if math.abs(value - last) <= (eps or 1e-4) then
				return
			end
		elseif last == value then
			return
		end
	end
	self.Written[key] = value;
	(inst :: any)[prop] = value
end

local function fadeGroup(self: any, group: string, alpha: number)
	for _, f in self.Fades[group] or {} do
		local value = 1 - (1 - f.Base) * math.clamp(alpha, 0, 1)
		if f.Last == nil or math.abs(f.Last - value) > 1e-4 then
			f.Last = value;
			(f.Inst :: any)[f.Prop] = value
		end
	end
end

-- a part scaled by `s` about `pivot` (design px; default its centre), moved by (tx, ty) design px
local function place(self: any, key: string, s: number, tx: number, ty: number, pivot: Vector2?)
	local p: Part = self.Parts[key]
	local box = p.Box
	local cx, cy = box.X + box.W / 2, box.Y + box.H / 2
	local px, py = if pivot ~= nil then pivot.X else cx, if pivot ~= nil then pivot.Y else cy
	local nx, ny = px + (cx - px) * s + tx, py + (cy - py) * s + ty
	local parent = p.Parent
	local value = UDim2.fromScale((nx - parent.X) / parent.W, (ny - parent.Y) / parent.H)
	put(self, key .. ".Pos", p.Inst, "Position", value)
end

local function inset(): number
	local ok, topLeft = pcall(function(): Vector2
		return (GuiService:GetGuiInset())
	end)
	return if ok then topLeft.Y else 0
end

-- the FinalSettings UI SCALE setting (0.8 - 1.2): the gui attribute UiScale (specs, previews), else the live
-- SettingsController's value (read only while the game runs: requiring it pulls in the networking); as HudPolished
local settingsModule: any = nil
local function liveSetting(gui: Instance): number
	local value = gui:GetAttribute("UiScale")
	if type(value) ~= "number" and RunService:IsRunning() then
		if settingsModule == nil then
			settingsModule = false
			local controllers = script.Parent.Parent.Parent
			local found = if controllers ~= nil then controllers:FindFirstChild("SettingsController") else nil
			if found ~= nil and found:IsA("ModuleScript") then
				local ok, loaded = pcall(require, found)
				if ok and type(loaded) == "table" then
					settingsModule = loaded
				end
			end
		end
		if settingsModule then
			local ok, current = pcall(function(): any
				return settingsModule:GetValue("UiScale")
			end)
			if ok then
				value = current
			end
		end
	end
	return if type(value) == "number" and value == value and value > 0 then math.clamp(value, 0.5, 2) else 1
end

-- The UI SCALE this section shows and whether the binder draws it (gui UiScaleSelf = true: the setting, re-read every
-- 0.5 s and on Refit). With UiScaleSelf = false, UiScaler draws it: its SettingsUiScale goes first and carries the
-- setting x our Fit (followed through a deferred Changed handler): divide by the Fit we wrote before.
local function settingScale(self: any): (number, boolean)
	if self.Gui:GetAttribute("UiScaleSelf") == true then
		if self.SettingValue == nil or self.T - self.SettingReadAt >= 0.5 then
			self.SettingReadAt = self.T
			self.SettingValue = liveSetting(self.Gui)
		end
		return self.SettingValue, true
	end
	local applied = self.Section:FindFirstChild("SettingsUiScale")
	if applied == nil or not applied:IsA("UIScale") then
		return 1, false
	end
	local fit = self.Written.SecScale
	if type(fit) ~= "number" then
		fit = if self.FitScale ~= nil then self.FitScale.Scale else 1
	end
	local k = if fit > 0 then (applied :: UIScale).Scale / fit else 1
	return (if k == k and k > 0.05 and k < 20 then k else 1), false
end

local function layoutStep(self: any, force: boolean?)
	local gui = self.Gui
	-- the Screen frame fills the gui (a preview / dump may size it to any screen)
	local root = self.Screen :: GuiObject
	local size = root.AbsoluteSize
	local top = inset()
	local device = MatchingBar.device(gui, size.Y)
	local setting, selfScale = settingScale(self)
	local moving = self.T - self.DockAt < MatchingBar.DockTime + 0.05
	if not force and not moving and size == self.LastSize and top == self.LastInset and device == self.LastDevice
		and math.abs(setting - self.LastSetting) < 1e-4 and selfScale == self.LastSelf then
		return
	end
	self.LastSize = size
	self.LastInset = top
	self.LastDevice = device
	self.LastSetting = setting
	self.LastSelf = selfScale
	self.Dock = dockValue(self, self.T)
	local layout = MatchingBar.layout(size, root.AbsolutePosition.Y + top, top, self.Dock, device, {
		PhoneScale = gui:GetAttribute("PhoneScale"),
		TvScale = gui:GetAttribute("TvScale"),
		TvSafe = gui:GetAttribute("TvSafe"),
		UiScale = setting,
		SelfScale = selfScale,
	})
	self.LastLayout = layout
	if layout == nil then
		-- no size (detached in a spec): the authored spot, only the dock's scale
		self.Unit = 1
		put(self, "SecPos", self.Section, "Position", self.SectionBase.Position)
		put(self, "SecSize", self.Section, "Size", self.SectionBase.Size)
		put(self, "SecScale", self.FitScale, "Scale", lerp(1, MatchingBar.DockScale, self.Dock))
		return
	end
	self.Unit = layout.Unit
	-- (UDim offsets are whole px and Roblox truncates them: round, so the 582:167 box keeps its aspect)
	local function px(v: number): number
		return math.floor(v + 0.5)
	end
	put(self, "SecPos", self.Section, "Position", UDim2.new(0.5, px(layout.CentreX), 0, px(layout.CentreY)))
	put(self, "SecSize", self.Section, "Size", UDim2.fromOffset(px(layout.Width), px(layout.Height)))
	put(self, "SecScale", self.FitScale, "Scale", layout.Scale)
end

-- the switches and the avatar (bind, and any time the gui's attributes may have changed)
function MatchingBar.Refit(self: any)
	local gui = self.Gui
	local p = self.Parts
	-- D26: the character = the player's avatar (gui AvatarUserId for previews), or none
	local image = ""
	if gui:GetAttribute("Character") ~= "None" then
		local id = gui:GetAttribute("AvatarUserId")
		if type(id) ~= "number" or id <= 0 then
			local player = Players.LocalPlayer
			id = if player ~= nil then player.UserId else 0
		end
		if type(id) == "number" and id > 0 then
			image = string.format(MatchingBar.Avatar, id)
		end
	end
	self.AvatarImage = image
	put(self, "CharImage", p.Character.Inst, "Image", image)
	local cardOn = gui:GetAttribute("CardArt") ~= "None"
	self.CardOn = cardOn
	put(self, "ShapeVis", p.Shape.Inst, "Visible", cardOn)
	-- the mode's fill: black at 52 % over what is behind it (the card's grey, else the pill)
	local behind = if cardOn then (p.Shape.Inst :: any).ImageColor3 else (p.Pill.Inst :: any).ImageColor3
	put(self, "ModeFill", self.ModeLabel, "TextColor3", (behind :: Color3):Lerp(Color3.new(0, 0, 0), MIX))
	local fit = gui:GetAttribute("ModeFit")
	self.ModeFitPx = if type(fit) == "number" and fit > 0 then fit else MatchingBar.ModeFit
	self.SettingValue = nil -- (the UI SCALE is read again)
	layoutStep(self, true)
end

-- a binder-sized label: TextSize = design px x unit x the fit shrink; over Roblox's 100 px cap the label is drawn
-- at 100 px in a box 1/big the size and enlarged by its own UIScale (with the stamp `s`)
local function sizeText(self: any, key: string, text: string, design: number, s: number, pivot: Vector2?, tx: number, ty: number)
	local p: Part = self.Parts[key]
	local px = design * self.Unit
	local big = if px > TEXT_CAP then px / TEXT_CAP else 1
	put(self, key .. ".Text", p.Inst, "Text", text)
	put(self, key .. ".TextSize", p.Inst, "TextSize", px / big, 1e-3)
	put(self, key .. ".Size", p.Inst, "Size", UDim2.fromScale(p.Size.X.Scale / big, p.Size.Y.Scale / big))
	put(self, key .. ".Scale", p.Scale, "Scale", s * big)
	place(self, key, s, tx, ty, pivot)
	return big
end

local function stepGear(self: any, on: boolean)
	local button = self.CancelButton :: any
	local gear: GuiObject? = nil
	if on then
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the gear and the lobby gui found once per PlayerGui (again
		-- when the gear is gone or the lobby gui left): the path was five FindFirstChild every frame of a search
		local holder = self.Gui.Parent
		local found = self.GearFound
		if found == nil or found.Holder ~= holder or found.Gear.Parent == nil or found.Lobby.Parent ~= holder then
			local node: Instance? = holder
			for _, name in MatchingBar.GearPath do
				node = if node ~= nil then node:FindFirstChild(name) else nil
			end
			local lobby = if holder ~= nil then holder:FindFirstChild(MatchingBar.GearPath[1]) else nil
			found = if node ~= nil and lobby ~= nil then { Holder = holder, Gear = node, Lobby = lobby } else nil
			self.GearFound = found
		end
		local node = if found ~= nil then found.Gear else nil
		local lobby = if found ~= nil then found.Lobby else nil
		if node ~= nil and node:IsA("GuiObject") and node.Visible and lobby ~= nil and (lobby :: any).Enabled then
			gear = node
		end
	end
	if gear ~= nil then
		if button.NextSelectionUp ~= gear then
			button.NextSelectionUp = gear
		end
		self.GearLinked = gear
	elseif self.GearLinked ~= nil then
		if button.NextSelectionUp == self.GearLinked then
			button.NextSelectionUp = self.CancelUp
		end
		self.GearLinked = nil
	end
end

-- B1-B12 at the binder's time (no clock reads: Step moves self.T).
function MatchingBar.Render(self: any)
	local t = self.T
	local reduced = reducedMotion()
	local p = self.Parts
	if not self.Shown then
		for group in self.Fades do
			fadeGroup(self, group, 0)
		end
		put(self, "XVis", self.CancelButton, "Visible", false)
		put(self, "CharVis", p.Character.Inst, "Visible", false)
		stepGear(self, false)
		return
	end
	local lt = t - self.LandAt
	-- the whole bar: the land (x4, 6° tilt), Match found!'s punch, the cancel shake, the dry
	local L = MatchingBar.landPose(lt, reduced)
	local s, alpha = L.Scale, L.Alpha
	if lt < 0 then
		alpha = 0
	end
	s *= MatchingBar.punch(t - self.FoundAt, 1.05, 2, reduced)
	local tx = if reduced then 0 else MatchingBar.shake(t - self.ShakeAt, 0.4, 9, 13)
	if self.HideAt ~= nil then
		local D = MatchingBar.dry(t - self.HideAt, reduced)
		s *= D.Scale
		alpha *= D.Alpha
	end
	put(self, "PoseScale", self.PoseScale, "Scale", s)
	put(self, "PoseRot", self.PoseFrame, "Rotation", L.Rotation, 1e-3)
	place(self, "Pose", s, tx, 0, CENTRE)
	fadeGroup(self, "Body", alpha)
	-- the card slides in 30 px (+0.18, 0.25 s Cubic Out)
	local u = lt - 0.18
	place(self, "Card", 1, if reduced then 0 else -30 * (1 - outCubic(u01(u, 0.25))), 0)
	local cardAlpha = fade(u) * alpha
	fadeGroup(self, "Card", cardAlpha)
	-- the character rises 26 px out of it (+0.26, 0.32 s Back Out 1.8); it hops 14 px on Match found! (0.45 s)
	u = lt - 0.26
	local hop = if self.FoundAt > NEVER then -14 * math.sin(math.pi * u01(t - self.FoundAt, 0.45)) else 0
	if reduced then
		hop = 0
	end
	local rise = if reduced then 0 else 26 * (1 - outBack(u01(u, 0.32), 1.8))
	place(self, "Character", 1, 0, rise + hop)
	put(self, "CharVis", p.Character.Inst, "Visible", self.AvatarImage ~= "")
	fadeGroup(self, "Character", fade(u) * alpha)
	-- the mode stamps (+0.32, x1.5 -> 0.95 -> 1, 0.28 s); a switch flips it (old squashes 0.09 s, new springs 0.2 s)
	u = lt - 0.32
	local text = self.Mode
	local modeScale = if u <= 0 then 0 else MatchingBar.pop(u, 0.28, 1.5, 0.95)
	local fu = t - self.ModeAt
	if self.PrevMode ~= nil and fu >= 0 and fu < 0.3 then
		if fu < 0.09 then
			text = self.PrevMode
			modeScale *= 1 - outQuart(fu / 0.09)
		else
			modeScale *= math.max(0, outBack(u01(fu - 0.09, 0.2), 2.2))
		end
	end
	if reduced then
		modeScale = 1
	end
	local sizes = if self.Font == "Luckiest" then SIZE_LUCKIEST else SIZE -- (2026-11-18)
	local modeSize = MatchingBar.fitSize(text, sizes.Mode, self.ModeFitPx, REF.Mode, self.Font)
	local big = sizeText(self, "Mode", text, modeSize, modeScale, PIVOT.Mode, 0, 0)
	if self.ModeStroke ~= nil then
		put(self, "ModeStroke", self.ModeStroke, "Thickness", math.max(1, STROKE * self.Unit / big), 1e-3)
	end
	fadeGroup(self, "Mode", fade(u) * cardAlpha)
	-- the status slides in 16 px with its hourglass (+0.38, 0.25 s Cubic Out); a new line stamps (x1.18 -> 0.97, 0.28 s)
	local line = dots(self.Status, t - self.StatusAt)
	local statusAlpha, slide, statusScale = 1, 0, 1
	if self.StatusSlide then
		local su = t - self.StatusAt
		statusAlpha = fade(su)
		slide = if reduced then 0 else -16 * (1 - outCubic(u01(su, 0.25)))
	elseif not reduced then
		statusScale = MatchingBar.pop(t - self.StatusAt, 0.28, 1.18, 0.97)
	end
	local statusSize = MatchingBar.fitSize(line, sizes.Status, MatchingBar.StatusFit, REF.Status, self.Font)
	sizeText(self, "Status", line, statusSize, statusScale, PIVOT.Status, slide, 0)
	put(self, "StatusColor", self.StatusLabel, "TextColor3", self.StatusColor)
	place(self, "Hourglass", 1, slide, 0)
	fadeGroup(self, "Status", statusAlpha * alpha)
	-- the clock stamps (+0.44, x1.5 -> 0.95, 0.28 s); a x1.12 punch on each new second; a switch punches it x1.2
	u = lt - 0.44
	local clockScale = if u <= 0 then 0 elseif reduced then 1 else MatchingBar.pop(u, 0.28, 1.5, 0.95)
	if not self.Frozen then
		clockScale *= MatchingBar.punch(t - self.SecondAt, 1.12, 1.5, reduced)
	end
	clockScale *= MatchingBar.punch(t - self.ModeAt, 1.2, 1.2, reduced)
	sizeText(self, "Clock", clock(self.Seconds), sizes.Clock, clockScale, nil, 0, 0)
	fadeGroup(self, "Clock", fade(u) * alpha)
	-- the ✖: pops in (+0.48, 0 -> 1.15 -> 1, 0.3 s) while its X spins in from -90° (Back Out 1.4); hover x1.06 + a
	-- wobble + 12 % brighter + the X turns 90°; the press dip; Match found!: punch x1.1, the X spins out (0.16 s), the
	-- face turns lime (0.2 s) and the ✓ pops (+0.1, 0 -> 1.2 -> 1, 0.3 s); or it dries away (HideCancel / "Dry")
	local hu = u01(t - self.HovChangedAt, 0.15)
	self.Hov = lerp(self.HovFrom, self.HovTarget, outCubic(hu))
	local bu = t - self.ButtonAt
	local won = self.Won
	local wu = if won then t - self.FoundAt else -1
	local bsc = if bu <= 0 then 0 elseif reduced then 1 else MatchingBar.pop(bu, 0.3, 0, 1.15)
	local ba = if bu > 0 then 1 else 0
	bsc *= 1 + 0.06 * self.Hov + (if reduced then 0 else MatchingBar.wob(t - self.HovAt, 0.04, 5, 6))
	if won then
		bsc *= MatchingBar.punch(wu, 1.1, 2, reduced)
	end
	if not reduced then
		bsc *= MatchingBar.press(t - self.XPressAt)
	end
	if self.XGoneAt ~= nil then
		local D = MatchingBar.dry(t - self.XGoneAt, reduced)
		bsc *= D.Scale
		ba *= D.Alpha
	end
	local cancelPart: Part = self.Parts.Cancel
	put(self, "XSize", self.CancelButton, "Size", UDim2.fromScale(cancelPart.Size.X.Scale * bsc, cancelPart.Size.Y.Scale * bsc))
	local buttonAlpha = ba * alpha
	put(self, "XVis", self.CancelButton, "Visible", buttonAlpha > 0.02 and bsc > 0.01)
	fadeGroup(self, "Cancel", buttonAlpha)
	local xOut = if won then u01(wu, 0.16) else 0
	local spin = if reduced then 0 else -90 * (1 - outBack(u01(bu, 0.3), 1.4))
	put(self, "XRot", p.X.Inst, "Rotation", spin + 90 * outBack(self.Hov, 1.2) + 90 * xOut, 1e-3)
	put(self, "XScale", p.X.Scale, "Scale", 1 - xOut)
	fadeGroup(self, "X", (if xOut < 1 then 1 else 0) * buttonAlpha)
	fadeGroup(self, "Lime", (if won then outCubic(u01(wu, 0.2)) else 0) * buttonAlpha)
	local checkOn = won and wu > 0.1
	put(self, "CheckScale", p.Check.Scale, "Scale", if checkOn then (if reduced then 1 else MatchingBar.pop(wu - 0.1, 0.3, 0, 1.2)) else 0)
	fadeGroup(self, "Check", (if checkOn then 1 else 0) * buttonAlpha)
	if p.Hi ~= nil then
		fadeGroup(self, "Hi", (if won then 0 else HOVER_GLOW * self.Hov) * buttonAlpha)
	end
	-- Match found!: the white pill flashes lime (0.8 s)
	local flash = u01(t - self.FoundAt, 0.8)
	fadeGroup(self, "Flash", (if flash > 0 and flash < 1 then math.sin(math.pi * flash) else 0) * alpha)
	stepGear(self, self:CanCancel() and buttonAlpha > 0.5)
end

-- the bar's centre and the ✖'s centre in the ink layer (px), and px per design px of the bar at rest
local function anchors(self: any): (Vector2?, Vector2?, number)
	local layer = self.Ink
	local pose = self.PoseFrame :: GuiObject
	local section = self.Section :: GuiObject
	if layer.AbsoluteSize.X <= 0 or pose.AbsoluteSize.X <= 0 then
		return nil, nil, 0
	end
	local box: Box = self.Parts.Pose.Box
	local f = section.AbsoluteSize.X / SEC_W
	local origin = layer.AbsolutePosition
	local rel = Vector2.new((CENTRE.X - box.X) / box.W, (CENTRE.Y - box.Y) / box.H)
	local centre = pose.AbsolutePosition + pose.AbsoluteSize * rel - origin
	local cancel = self.CancelButton :: GuiObject
	local x = cancel.AbsolutePosition + cancel.AbsoluteSize / 2 - origin
	return centre, x, f
end

local function launch(self: any, fx: Fx, reduced: boolean)
	if reduced then
		return
	end
	local centre, x, f = anchors(self)
	if centre == nil or f <= 0 then
		return
	end
	local colors = MatchingBar.Colors
	local kind = fx.Kind
	local spray = self.Sprays[kind]
	local now = at(self.T, spray.Ts)
	-- droplet sizes are 1080p px: grow them with the bar's own scale (phone / TV / dock)
	local k = f / math.max(self.Ink.AbsoluteSize.Y / 1080, 1e-6)
	if kind == "Land" then
		spray.Spray:Launch(now, centre, 300 * f, colors.Dark, { Count = 9, Distance = { 0.25, 0.9 }, Size = { 10 * k, 18 * k }, Squash = 0.45, Seed = 23 })
	elseif kind == "Found" then
		spray.Spray:Launch(now, centre, 300 * f, colors.Lime, { Count = 14, Distance = { 0.25, 0.9 }, Size = { 10 * k, 20 * k }, Squash = 0.45, Seed = 41 })
	elseif kind == "Cancel" then
		spray.Spray:Launch(now, x :: Vector2, 90 * f, colors.Pink, { Count = 8, Distance = { 0.25, 0.9 }, Size = { 9 * k, 16 * k }, Seed = 9 })
	end
	local spec = MatchingBar.Rings[kind]
	local ring = Instance.new("ImageLabel")
	ring.Name = kind .. "Ring"
	ring.Archivable = false
	ring.BackgroundTransparency = 1
	ring.BorderSizePixel = 0
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Image = spec.Image
	ring.ImageColor3 = if kind == "Land" then colors.White elseif kind == "Found" then colors.Lime else colors.Pink
	ring.ImageTransparency = 1
	ring.ScaleType = Enum.ScaleType.Stretch
	ring.Visible = false
	ring.ZIndex = 2
	ring.Parent = self.Ink
	table.insert(self.Rings, { Inst = ring, Kind = kind, At = self.T })
end

local function stepFx(self: any, reduced: boolean)
	local t = self.T
	for index = #self.Pending, 1, -1 do
		local fx = self.Pending[index]
		if t >= fx.At then
			table.remove(self.Pending, index)
			launch(self, fx, reduced)
		end
	end
	for _, entry in self.Sprays do
		entry.Spray:Step(at(t, entry.Ts))
	end
	if #self.Rings == 0 then
		return
	end
	local centre, x, f = anchors(self)
	for index = #self.Rings, 1, -1 do
		local ring = self.Rings[index]
		local spec = MatchingBar.Rings[ring.Kind]
		local age = t - ring.At
		local pose = MatchingBar.burst(age, spec.Ts)
		if pose.Alpha <= 0.001 and age > 0.05 then
			ring.Inst:Destroy()
			table.remove(self.Rings, index)
			continue
		end
		local where = if ring.Kind == "Cancel" then x else centre
		if where == nil or f <= 0 then
			ring.Inst.Visible = false
			continue
		end
		local rx = spec.R * f * pose.Scale
		ring.Inst.Visible = true
		ring.Inst.Position = UDim2.fromOffset(where.X, where.Y)
		ring.Inst.Size = UDim2.fromOffset(spec.Ext[1] * rx, spec.Ext[2] * rx)
		ring.Inst.ImageTransparency = 1 - pose.Alpha
	end
end

function MatchingBar.Step(self: any, dt: number)
	if dt ~= dt or dt < 0 then
		dt = 0
	end
	self.T += dt
	layoutStep(self, false)
	self:Render()
	stepFx(self, reducedMotion())
end

-- Specs / DevBridge: what is on the bar.
function MatchingBar.Inspect(self: any): { [string]: any }
	local layout = self.LastLayout
	local p = self.Parts
	return {
		Design = MatchingBar.Design,
		Shown = self.Shown,
		Gone = self:IsGone(),
		Mode = self.Mode,
		ModeText = self.ModeLabel.Text,
		ModeTextSize = self.ModeLabel.TextSize,
		Status = self.Status,
		StatusText = self.StatusLabel.Text,
		StatusColor = self.StatusLabel.TextColor3,
		StatusTextSize = self.StatusLabel.TextSize,
		Timer = self.ClockLabel.Text,
		Seconds = self.Seconds,
		Frozen = self.Frozen,
		Cancel = self.CancelButton.Visible and self:CanCancel(),
		CancelShown = self.CancelButton.Visible,
		CancelGone = self.XGoneAt ~= nil,
		Won = self.Won,
		Check = self.Won and (p.Check.Inst :: any).ImageTransparency < 0.5,
		FoundButton = foundButton(self),
		Drying = self.HideAt ~= nil,
		Dock = self.Dock,
		DockTarget = self.DockTarget,
		Scale = if self.FitScale ~= nil then self.FitScale.Scale else 1,
		PoseScale = if self.PoseScale ~= nil then self.PoseScale.Scale else 1,
		Rotation = self.PoseFrame.Rotation,
		Device = if layout ~= nil then layout.Device else nil,
		Phone = layout ~= nil and layout.Device == "Phone",
		CentreY = if layout ~= nil then layout.CentreY else nil,
		Top = if layout ~= nil then layout.Top else nil,
		UiScale = if layout ~= nil then layout.UiScale else 1,
		Drawn = if layout ~= nil then layout.Drawn else nil,
		Hover = self.Hov,
		Character = self.AvatarImage,
		CardArt = if self.CardOn then "Shape" else "None",
		GearLinked = self.GearLinked ~= nil,
		Rings = #self.Rings,
		Drops = self.Sprays.Land.Spray:Count() + self.Sprays.Found.Spray:Count() + self.Sprays.Cancel.Spray:Count(),
		Time = self.T,
	}
end

function MatchingBar.Destroy(self: any)
	stepGear(self, false)
	for _, connection in self.Connections do
		connection:Disconnect()
	end
	table.clear(self.Connections)
	for _, ring in self.Rings do
		ring.Inst:Destroy()
	end
	table.clear(self.Rings)
	for _, entry in self.Sprays do
		entry.Spray:Destroy()
	end
	if self.Layer ~= nil then
		self.Layer:Destroy()
	end
end

return MatchingBar
