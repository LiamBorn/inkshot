--!strict
--[[
	DeathScreen — the splatted screen (INKWAVE_Systems.md §9 "Death screen"; GAMEPLAY.md §7), drawn with
	the AUTHORED template StarterGui.UI.SplattedScreen (Figma "Splatoon UI" Group 310) and animated like
	INKWAVE (src/fx/screenfx.js _simFlood / _startReveal, src/ui/hud.js showSplatted) and the reference
	clip:

	* Flood (template Screen.InkBorder, tinted with the KILLER's ink): the ink rushes in from every edge
	  and covers the screen in 0.24 s, holds to 0.5 s, then recedes into the goo frame (the frame grows
	  out of a closed window at the centre while solid ink panels keep the outside covered).
	* Drips (InkBorder.Drips): they ooze out from behind the frame's top edge and keep lengthening until
	  the respawn. A drip with the attributes PixelSize (Vector2, the image's pixel size), StretchFrom and
	  StretchTo (pixel rows of its stem) grows by stretching only that stem, so its drop keeps its shape;
	  without them it only slides out to its authored length.
	* Card (template SplatBanner): springs in at 0.15 s (0.6 s from 40 % scale, -8 deg, transparent); the
	  weapon disc pops at 0.3 s; the killer's name, weapon and pictogram come from the elimination; the
	  splat and the badge take the killer's ink; the badge counts the respawn down with a bump each second.
	* RESPAWN NOW (template SplatBanner.RespawnPrompt, right of the countdown badge): in the player's own
	  ink; the bar fills toward the automatic respawn. The button arms PlayerConfig.Respawn.RespawnNow.
	  MinDelay seconds after the splat; a click / tap or the Jump input (Hud:TryRespawnNow) sends
	  ctx.RequestRespawnNow (UIController -> Net "RequestRespawnNow"; MatchService decides). While it is
	  up, WantsCursor() asks for a free mouse cursor so it can be clicked.
	* Respawn reveal: the player's own ink covers the screen, then the frame opens from the centre past
	  the edges (0.1 -> 0.86 s), as INKWAVE's _startReveal.
	* "Hold [TAB] to plan a Super Jump" (template Screen.SuperJumpHint) under the card from 1.2 s.
	  GetTint() feeds the HUD desaturation.

	The template stays editable in Studio (layout, images, fonts, colours of the authored parts); this
	widget clones it into two ScreenGuis next to the HUD: InkSplatted (full bleed, between InkHudFx and
	InkHud) for the ink and InkSplattedCard (device safe area, above InkHud) for the card. Character
	spawns also copy StarterGui into PlayerGui: that static copy is switched off. Without the template
	there is no splatted screen (warned once) and the HUD keeps working.
	Owner: Chat 14 (HUD); template-based rewrite 2026-10-01.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Catalog = require(script.Parent.Parent.Catalog)
local Create = require(script.Parent.Parent.UI.Create)
local Easing = require(script.Parent.Parent.ViewModels.Easing)
local Fade = require(script.Parent.Parent.UI.Fade)
local HudTypes = require(script.Parent.Parent.HudTypes)
local Icons = require(script.Parent.Parent.UI.Icons)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Theme = require(script.Parent.Parent.Theme)

type Context = HudTypes.Context
type FrameInfo = HudTypes.FrameInfo

local COLOR = Theme.Color
local TIME = Theme.Time
local WHITE = Color3.new(1, 1, 1)
local DESIGN_W, DESIGN_H = 1920, 1080

local TEMPLATE_FOLDER = "UI"
local TEMPLATE_NAME = "SplattedScreen"
local INK_GUI = "InkSplatted"
local CARD_GUI = "InkSplattedCard"

local OFF_SCREEN = 2 -- goo-frame scale at which the frame lies entirely outside the screen
local BASE_SHADE = 204 / 255 -- the template ink's base grey (border edges): the solid panels match it
local FEATHER = 0.035 -- screen fraction over which the solid panels fade into the scaled frame's edge
local DISC_BG = Color3.fromRGB(232, 232, 232) -- the weapon disc face (icon holes)
local WAITING_FACE = Color3.fromRGB(150, 150, 150) -- RESPAWN NOW face before it arms
local CARD_IN, CARD_TIME = 0.15, 0.6 -- INKWAVE iw-spl-in
local DISC_IN, DISC_TIME = 0.3, 0.55 -- INKWAVE iw-pop
local PROMPT_IN, PROMPT_TIME = 0.45, 0.45
local HINT_IN, HINT_TIME = 1.2, 0.5 -- INKWAVE iw-in-up, delay 1.2 s
local BUMP_TIME = 0.32 -- INKWAVE BUMP (countdown number 1.5 -> 1)
local OUT_TIME = 0.2 -- the card fades as the reveal starts
local PRESS_TIME = 0.3
local PENDING_TIMEOUT = 2 -- an unanswered RESPAWN NOW re-arms after this long
-- Drips: length (design px) = speed * (t - start); speed scales with the authored drip length.
local DRIP_SPEED = 0.38 -- authored lengths per second
local DRIP_MIN_SPEED, DRIP_MAX_SPEED = 22, 90 -- design px per second
local DRIP_MAX_STRETCH = 2.8 -- longest drip = this many authored lengths
local DRIP_MAX_LENGTH = 540 -- design px (half the screen height)

export type RespawnNowRules = { Enabled: boolean, MinDelay: number, MinRemaining: number }

local RESPAWN_NOW: RespawnNowRules = PlayerConfig.Respawn.RespawnNow

export type DeathInfo = {
	KillerName: string?,
	WeaponId: string?,
	SubWeaponId: string?,
	SpecialId: string?,
	SourceKind: string?,
	Color: Color3,
	RespawnAt: number?, -- server time
	DiedAt: number, -- server time
}

export type RespawnNowState = "Hidden" | "Waiting" | "Ready"

type DripParts = { Top: ImageLabel, Stem: ImageLabel, Bottom: ImageLabel, Rows: number, From: number, To: number }

type Drip = {
	Image: ImageLabel,
	Ratio: UIAspectRatioConstraint?,
	RestRatio: number,
	RestSize: UDim2,
	Anchor: Vector2,
	Length: number, -- authored length, design px
	Speed: number, -- design px per second
	Start: number, -- seconds after the splat
	MaxStretch: number,
	Parts: DripParts?,
	Shown: number, -- last applied length factor (-1 = never)
}

type View = {
	Ink: ScreenGui,
	Card: ScreenGui,
	Frame: GuiObject,
	FloodScale: UIScale,
	Images: { ImageLabel },
	Drips: { Drip },
	Panels: { Frame }, -- top, bottom, left, right
	Feathers: { UIGradient }, -- the panels' soft inner edges
	Banner: GuiObject?,
	BannerScale: UIScale?,
	BannerParts: { GuiObject },
	Splat: ImageLabel?,
	Disc: GuiObject?,
	DiscScale: UIScale?,
	Icon: Frame?,
	Tag: GuiObject?,
	Name: GuiObject?,
	Weapon: GuiObject?,
	Badge: ImageLabel?,
	Count: GuiObject?,
	CountScale: UIScale?,
	Prompt: GuiObject?,
	PromptScale: UIScale?,
	Button: GuiButton?,
	ButtonScale: UIScale?,
	ButtonFace: GuiObject?,
	ButtonLabel: GuiObject?,
	Bar: GuiObject?,
	Fill: GuiObject?,
	FillHeight: UDim,
	KeyCap: GuiObject?,
	KeyText: TextLabel?,
	Hint: GuiObject,
	HintScale: UIScale,
	HintPrefix: TextLabel?,
	HintKeyCap: GuiObject?,
	HintKey: TextLabel?,
	Strokes: { UIStroke },
	StrokeFactor: number,
	Fades: { [Instance]: number }, -- last Fade.apply value per root (skips unchanged frames)
}

export type Inspection = {
	Built: boolean,
	Flood: number, -- goo-frame scale (0 = fully flooded, 1 = the authored frame)
	RespawnNow: RespawnNowState,
	Pending: boolean,
	Count: string,
	InkColor: Color3?,
	Visible: boolean,
	Drip: number?, -- length factor of the first drip (1 = authored length)
}

export type DeathScreen = {
	Show: (self: DeathScreen, info: DeathInfo, now: number) -> (),
	Update: (self: DeathScreen, info: DeathInfo) -> (),
	Respawn: (self: DeathScreen, now: number) -> (),
	Hide: (self: DeathScreen) -> (),
	IsShowing: (self: DeathScreen) -> boolean,
	GetTint: (self: DeathScreen) -> number,
	GetHeadline: (self: DeathScreen) -> string,
	SetHintKey: (self: DeathScreen, key: string) -> (),
	SetRespawnKey: (self: DeathScreen, key: string) -> (),
	TryRespawnNow: (self: DeathScreen, now: number?) -> boolean,
	WantsCursor: (self: DeathScreen) -> boolean,
	Inspect: (self: DeathScreen) -> Inspection,
	Step: (self: DeathScreen, frame: FrameInfo) -> (),
	Destroy: (self: DeathScreen) -> (),
	_ctx: Context,
	_template: () -> ScreenGui?,
	_view: View?,
	_warned: boolean,
	_guard: RBXScriptConnection?,
	_connections: { RBXScriptConnection },
	_info: DeathInfo?,
	_headline: string,
	_shownAt: number,
	_respawnAt: number?,
	_lastNow: number,
	_tint: number,
	_flood: number,
	_inkColor: Color3?,
	_countText: string,
	_countShown: boolean,
	_bumpAt: number,
	_pendingAt: number?,
	_pressedAt: number,
	_respawnState: RespawnNowState,
	_buttonText: string,
	_hintKey: string,
	_respawnKey: string,
	_promptShown: boolean,
}

local DeathScreenModule = {}

------------------------------------------------------------------------------------------------
-- Pure timeline (unit-tested by Tests/UI/DeathScreen.spec)
------------------------------------------------------------------------------------------------

-- Goo-frame scale `t` seconds after the splat: OFF_SCREEN -> 0 (flooded), hold, -> 1 (the frame).
function DeathScreenModule.floodScale(t: number): number
	if t < TIME.FloodSurge then
		return Easing.lerp(OFF_SCREEN, 0, Easing.inOutSine(t / TIME.FloodSurge))
	elseif t < TIME.FloodHold then
		return 0
	end
	return Easing.outCubic((t - TIME.FloodHold) / TIME.FloodRecede)
end

-- Respawn reveal `t` seconds after the respawn: flooded until IrisStart, then out past the screen.
function DeathScreenModule.irisScale(t: number): number
	if t < TIME.IrisStart then
		return 0
	end
	local k = Easing.progress(t, TIME.IrisStart, TIME.IrisEnd - 0.04 - TIME.IrisStart)
	return (k ^ 1.7 * 0.75 + Easing.outCubic(k) * 0.25) * OFF_SCREEN -- INKWAVE _simFlood 'reveal'
end

-- Drip length as a factor of its authored length, `t` seconds after the splat (0 = hidden).
function DeathScreenModule.dripLength(t: number, start: number, speed: number, length: number, maxStretch: number): number
	if length <= 0 then
		return 0
	end
	return math.clamp(speed * (t - start) / length, 0, maxStretch)
end

-- What RESPAWN NOW shows for `info` at server time `serverNow` (the server decides on its own).
function DeathScreenModule.respawnNowState(info: DeathInfo?, serverNow: number, rules: RespawnNowRules?): RespawnNowState
	local config = rules or RESPAWN_NOW
	if info == nil or not config.Enabled or info.RespawnAt == nil then
		return "Hidden"
	end
	if (info.RespawnAt :: number) - serverNow <= config.MinRemaining then
		return "Hidden" -- the automatic respawn is about to happen anyway
	end
	if serverNow - info.DiedAt < config.MinDelay then
		return "Waiting"
	end
	return "Ready"
end

-- (name line, weapon line, pictogram)
function DeathScreenModule.headlineFor(info: DeathInfo): (string, string, string)
	if info.KillerName ~= nil and info.KillerName ~= "" then
		if info.SpecialId ~= nil and info.SpecialId ~= "" then
			return info.KillerName, Catalog.specialName(info.SpecialId), Icons.forSpecial(info.SpecialId)
		elseif info.SubWeaponId ~= nil and info.SubWeaponId ~= "" and info.SourceKind == "Bomb" then
			return info.KillerName, Catalog.subName(info.SubWeaponId), "Bomb"
		end
		return info.KillerName, Catalog.weapon(info.WeaponId).Name, Icons.forWeapon(info.WeaponId)
	end
	if info.SourceKind == "EnemyInk" then
		return "Enemy ink", "", "Droplet"
	elseif info.SourceKind == "Environment" then
		return "The sea", "", "Skull"
	end
	return "Splatted!", "", "Skull"
end

------------------------------------------------------------------------------------------------
-- Template plumbing
------------------------------------------------------------------------------------------------

local function defaultTemplate(): ScreenGui?
	local folder = StarterGui:FindFirstChild(TEMPLATE_FOLDER)
	local template = if folder ~= nil then folder:FindFirstChild(TEMPLATE_NAME) else nil
	if template ~= nil and template:IsA("ScreenGui") then
		return template
	end
	return nil
end

-- A character spawn copies StarterGui into PlayerGui: keep that static copy of the template off.
local function silenceCopy(instance: Instance)
	local parent = instance.Parent
	if instance:IsA("ScreenGui") and instance.Name == TEMPLATE_NAME and parent ~= nil and parent.Name == TEMPLATE_FOLDER then
		instance.Enabled = false
	end
end

local function guardCopies(host: Instance?): RBXScriptConnection?
	if host == nil or not host:IsA("PlayerGui") then
		return nil
	end
	for _, descendant in host:GetDescendants() do
		silenceCopy(descendant)
	end
	return host.DescendantAdded:Connect(silenceCopy)
end

local function hostOf(ctx: Context): Instance?
	local fx = ctx.Layers.Fx.Parent
	return if fx ~= nil then fx.Parent else nil
end

local function uiScale(parent: Instance, name: string): UIScale
	local existing = parent:FindFirstChild(name)
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = name
	scale.Parent = parent
	return scale
end

local function setTexts(container: Instance?, text: string)
	if container == nil then
		return
	end
	if container:IsA("TextLabel") or container:IsA("TextButton") then
		container.Text = text
	end
	for _, descendant in container:GetDescendants() do
		if descendant:IsA("TextLabel") then
			descendant.Text = text
		end
	end
end

local function guiChild(parent: Instance?, name: string, recursive: boolean?): GuiObject?
	local found = if parent ~= nil then parent:FindFirstChild(name, recursive == true) else nil
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

local function imageChild(parent: Instance?, name: string): ImageLabel?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("ImageLabel") then found else nil
end

local function textChild(parent: Instance?, name: string): TextLabel?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("TextLabel") then found else nil
end

-- A solid flood panel outside the scaled frame; its gradient fades it into the frame's edge
-- (`rotation` points from the screen edge toward the centre).
local function panel(parent: Instance, name: string, anchor: Vector2, position: UDim2, z: number, rotation: number): (Frame, UIGradient)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = COLOR.BravoFallback
	frame.AnchorPoint = anchor
	frame.Position = position
	frame.Size = UDim2.fromScale(0, 0)
	frame.ZIndex = z
	frame.Visible = false
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Parent = frame
	frame.Parent = parent
	return frame, gradient
end

local function label(parent: Instance, name: string, text: string, size: UDim2, z: number, color: Color3): TextLabel
	local textLabel = Instance.new("TextLabel")
	textLabel.Name = name
	textLabel.BackgroundTransparency = 1
	textLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	textLabel.Position = UDim2.fromScale(0.5, 0.5)
	textLabel.Size = size
	textLabel.FontFace = Theme.Font.Display
	textLabel.TextScaled = true
	textLabel.TextColor3 = color
	textLabel.Text = text
	textLabel.ZIndex = z
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 100
	limit.Parent = textLabel
	textLabel.Parent = parent
	return textLabel
end

-- Fallback when the template has no RespawnButton.KeyCap (the authored one is preferred).
local function buildKeyCap(button: Instance): (GuiObject, TextLabel)
	local cap = Instance.new("Frame")
	cap.Name = "KeyCap"
	cap.BorderSizePixel = 0
	cap.BackgroundColor3 = COLOR.Ink
	cap.AnchorPoint = Vector2.new(0.5, 0.5)
	cap.Position = UDim2.fromScale(0.96, 0.06)
	cap.Size = UDim2.fromScale(0.2, 0.46)
	cap.Rotation = 6
	cap.ZIndex = 30
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = cap
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR.White
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke:SetAttribute("BaseThickness", 3)
	stroke.Parent = cap
	local key = label(cap, "Key", "", UDim2.fromScale(0.82, 0.62), 31, COLOR.White)
	cap.Parent = button
	return cap, key
end

-- Fallback when the template has no Screen.SuperJumpHint.
local function buildHint(screen: Instance): GuiObject
	local hint = Instance.new("Frame")
	hint.Name = "SuperJumpHint"
	hint.BorderSizePixel = 0
	hint.BackgroundColor3 = COLOR.Ink
	hint.BackgroundTransparency = 0.1
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.fromScale(0.5, 1 - 14 / DESIGN_H)
	hint.Size = UDim2.fromScale(560 / DESIGN_W, 46 / DESIGN_H)
	hint.ZIndex = 80
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 560 / 46
	ratio.Parent = hint
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = hint
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0.015, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = hint
	local prefix = label(hint, "Prefix", "Hold", UDim2.fromScale(0.1, 0.56), 81, COLOR.White)
	prefix.LayoutOrder = 1
	local cap = Instance.new("Frame")
	cap.Name = "KeyCap"
	cap.BorderSizePixel = 0
	cap.BackgroundColor3 = COLOR.White
	cap.Size = UDim2.fromScale(0.11, 0.66)
	cap.LayoutOrder = 2
	cap.ZIndex = 81
	local capCorner = Instance.new("UICorner")
	capCorner.CornerRadius = UDim.new(0.25, 0)
	capCorner.Parent = cap
	label(cap, "Key", "TAB", UDim2.fromScale(0.8, 0.7), 82, COLOR.Ink)
	cap.Parent = hint
	local suffix = label(hint, "Suffix", "to plan a Super Jump", UDim2.fromScale(0.55, 0.56), 81, COLOR.White)
	suffix.LayoutOrder = 3
	hint.Parent = screen
	return hint
end

local function hashUnit(index: number, salt: number): number
	local x = math.sin(index * 12.9898 + salt * 78.233) * 43758.5453
	return x - math.floor(x)
end

-- Splits a drip into a fixed top, a stretchable stem and a fixed drop (same image, ImageRect parts).
local function splitDrip(image: ImageLabel): DripParts?
	local size = image:GetAttribute("PixelSize")
	local from = image:GetAttribute("StretchFrom")
	local to = image:GetAttribute("StretchTo")
	if typeof(size) ~= "Vector2" or type(from) ~= "number" or type(to) ~= "number" then
		return nil
	end
	local width, rows = math.floor(size.X), math.floor(size.Y)
	if width <= 0 or rows <= 0 or from < 0 or to <= from or to > rows then
		return nil
	end
	local function part(name: string, offset: number, height: number): ImageLabel
		local piece = Instance.new("ImageLabel")
		piece.Name = name
		piece.BackgroundTransparency = 1
		piece.Image = image.Image
		piece.ImageColor3 = image.ImageColor3
		piece.ImageRectOffset = Vector2.new(0, offset)
		piece.ImageRectSize = Vector2.new(width, height)
		piece.ScaleType = Enum.ScaleType.Stretch
		piece.ZIndex = image.ZIndex
		piece.Parent = image
		return piece
	end
	local parts: DripParts = {
		Top = part("InkTop", 0, math.max(from, 1)),
		Stem = part("InkStem", from, to - from),
		Bottom = part("InkDrop", to, rows - to),
		Rows = rows,
		From = from,
		To = to,
	}
	parts.Top.Visible = from > 0
	image.ImageTransparency = 1
	return parts
end

local function collectDrips(frame: GuiObject): { Drip }
	local drips: { Drip } = {}
	local folder = frame:FindFirstChild("Drips")
	if folder == nil then
		return drips
	end
	local list = folder:GetChildren()
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	for index, image in list do
		if not image:IsA("ImageLabel") then
			continue
		end
		local ratio = image:FindFirstChildOfClass("UIAspectRatioConstraint")
		local designHeight = image:GetAttribute("DH")
		local length = if type(designHeight) == "number" then designHeight else image.Size.Y.Scale * DESIGN_H + image.Size.Y.Offset
		local parts = if ratio ~= nil then splitDrip(image) else nil
		local speed = math.clamp(length * DRIP_SPEED, DRIP_MIN_SPEED, DRIP_MAX_SPEED) * (0.85 + 0.3 * hashUnit(index, 1))
		table.insert(drips, {
			Image = image,
			Ratio = ratio,
			RestRatio = if ratio ~= nil then ratio.AspectRatio else 1,
			RestSize = image.Size,
			Anchor = image.AnchorPoint,
			Length = length,
			Speed = speed,
			Start = TIME.FloodSurge + 0.25 * hashUnit(index, 2),
			MaxStretch = if parts ~= nil then math.max(1, math.min(DRIP_MAX_STRETCH, DRIP_MAX_LENGTH / math.max(length, 1))) else 1,
			Parts = parts,
			Shown = -1,
		})
	end
	return drips
end

-- Length factor g: below 1 the drip slides up behind the frame; above 1 its stem stretches.
local function placeDrip(drip: Drip, g: number)
	if math.abs(g - drip.Shown) < 1e-4 then
		return
	end
	drip.Shown = g
	local image = drip.Image
	image.Visible = g > 0
	if g <= 0 then
		return
	end
	local stretch = math.max(g, 1)
	image.AnchorPoint = Vector2.new(drip.Anchor.X, drip.Anchor.Y + math.max(0, 1 - g))
	local rest = drip.RestSize
	image.Size = UDim2.new(rest.X.Scale, rest.X.Offset, rest.Y.Scale * stretch, rest.Y.Offset * stretch)
	if drip.Ratio ~= nil then
		(drip.Ratio :: UIAspectRatioConstraint).AspectRatio = drip.RestRatio / stretch
	end
	local parts = drip.Parts
	if parts ~= nil then
		local total = parts.Rows * stretch
		local top = parts.From / total
		local bottom = (parts.Rows - parts.To) / total
		parts.Top.Size = UDim2.new(1, 0, top, 1)
		parts.Stem.Position = UDim2.fromScale(0, top)
		parts.Stem.Size = UDim2.new(1, 0, 1 - top - bottom, 1)
		parts.Bottom.Position = UDim2.fromScale(0, 1 - bottom)
		parts.Bottom.Size = UDim2.fromScale(1, bottom)
	end
end

local function build(template: ScreenGui, host: Instance?): View?
	local ink = template:Clone()
	ink.Name = INK_GUI
	ink.Enabled = false
	ink.ResetOnSpawn = false
	ink.IgnoreGuiInset = true
	ink.ScreenInsets = Enum.ScreenInsets.None
	ink.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	ink.DisplayOrder = Theme.DisplayOrder.Fx + 1
	for _, descendant in ink:GetDescendants() do
		if descendant:IsA("BaseScript") then
			descendant:Destroy() -- the template's stroke Scaler: this widget scales the strokes itself
		end
	end
	local screen = ink:FindFirstChild("Screen")
	local frame = guiChild(screen, "InkBorder")
	if screen == nil or frame == nil then
		ink:Destroy()
		return nil
	end
	local card = Instance.new("ScreenGui")
	card.Name = CARD_GUI
	card.Enabled = false
	card.ResetOnSpawn = false
	card.IgnoreGuiInset = true
	card.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	card.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	card.DisplayOrder = Theme.DisplayOrder.Hud + 1
	local cardScreen = Instance.new("Frame")
	cardScreen.Name = "Screen"
	cardScreen.BackgroundTransparency = 1
	cardScreen.Size = UDim2.fromScale(1, 1)
	cardScreen.Parent = card
	-- Everything but the ink moves to the card (same layout, inside the device safe area).
	for _, piece in (screen :: Instance):GetChildren() do
		if piece ~= frame and piece:IsA("GuiObject") then
			piece.Parent = cardScreen
		end
	end

	-- Ink
	frame.AnchorPoint = Vector2.new(0.5, 0.5) -- the flood scales the frame about the screen centre
	frame.Position = UDim2.fromScale(0.5, 0.5)
	local drips = collectDrips(frame)
	local images: { ImageLabel } = {}
	for _, descendant in frame:GetDescendants() do
		if descendant:IsA("ImageLabel") then
			table.insert(images, descendant)
		end
	end
	local z = frame.ZIndex + 100
	local panels: { Frame } = {}
	local feathers: { UIGradient } = {}
	for _, spec in {
		{ "FloodTop", Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0), 90 },
		{ "FloodBottom", Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1), 270 },
		{ "FloodLeft", Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5), 0 },
		{ "FloodRight", Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5), 180 },
	} :: { any } do
		local made, gradient = panel(screen, spec[1], spec[2], spec[3], z, spec[4])
		table.insert(panels, made)
		table.insert(feathers, gradient)
	end

	-- Card
	local banner = guiChild(cardScreen, "SplatBanner")
	local prompt = guiChild(cardScreen, "RespawnPrompt", true)
	local bannerParts: { GuiObject } = {}
	if banner ~= nil then
		for _, piece in banner:GetChildren() do
			if piece:IsA("GuiObject") and piece ~= prompt then
				table.insert(bannerParts, piece)
			end
		end
	end
	local disc = guiChild(banner, "WeaponIcon")
	local iconHolder = guiChild(disc, "Icon")
	local icon: Frame? = nil
	if iconHolder ~= nil then
		icon = Icons.create(iconHolder, "Squid", COLOR.Ink, DISC_BG)
	end
	local badge = imageChild(banner, "Badge")
	local count = guiChild(badge, "Count")
	local buttonInstance = if prompt ~= nil then prompt:FindFirstChild("RespawnButton") else nil
	local button: GuiButton? = if buttonInstance ~= nil and buttonInstance:IsA("GuiButton") then buttonInstance else nil
	local bar = guiChild(prompt, "ProgressBar")
	local fill = guiChild(bar, "Fill")
	local keyCap: GuiObject? = nil
	local keyText: TextLabel? = nil
	if button ~= nil then
		button.AutoButtonColor = false
		button.Selectable = false -- gamepads press A (Jump) instead of selecting it
		keyCap = guiChild(button, "KeyCap")
		keyText = textChild(keyCap, "Key")
		if keyCap == nil or keyText == nil then
			keyCap, keyText = buildKeyCap(button)
		end
	end
	local hint = guiChild(cardScreen, "SuperJumpHint") or buildHint(cardScreen)
	local hintCap = guiChild(hint, "KeyCap")

	local view: View = {
		Ink = ink,
		Card = card,
		Frame = frame,
		FloodScale = uiScale(frame, "FloodScale"),
		Images = images,
		Drips = drips,
		Panels = panels,
		Feathers = feathers,
		Banner = banner,
		BannerScale = if banner ~= nil then uiScale(banner, "CardScale") else nil,
		BannerParts = bannerParts,
		Splat = imageChild(banner, "Splat"),
		Disc = disc,
		DiscScale = if disc ~= nil then uiScale(disc, "PopScale") else nil,
		Icon = icon,
		Tag = guiChild(banner, "SplattedBy"),
		Name = guiChild(banner, "PlayerName"),
		Weapon = guiChild(banner, "WeaponName"),
		Badge = badge,
		Count = count,
		CountScale = if count ~= nil then uiScale(count, "BumpScale") else nil,
		Prompt = prompt,
		PromptScale = if prompt ~= nil then uiScale(prompt, "PromptScale") else nil,
		Button = button,
		ButtonScale = if button ~= nil then uiScale(button, "PressScale") else nil,
		ButtonFace = guiChild(button, "Face"),
		ButtonLabel = guiChild(button, "Label"),
		Bar = bar,
		Fill = fill,
		FillHeight = if fill ~= nil then fill.Size.Y else UDim.new(1, 0),
		KeyCap = keyCap,
		KeyText = keyText,
		Hint = hint,
		HintScale = uiScale(hint, "HintScale"),
		HintPrefix = textChild(hint, "Prefix"),
		HintKeyCap = hintCap,
		HintKey = textChild(hintCap, "Key"),
		Strokes = {},
		StrokeFactor = -1,
		Fades = {},
	}
	for _, descendant in card:GetDescendants() do
		if descendant:IsA("UIStroke") and type(descendant:GetAttribute("BaseThickness")) == "number" then
			table.insert(view.Strokes, descendant)
		end
	end
	for _, part in bannerParts do
		Fade.capture(part)
	end
	for _, part in { bar, button, hint } :: { GuiObject? } do
		if part ~= nil then
			Fade.capture(part)
		end
	end
	ink.Parent = host
	card.Parent = host
	return view
end

------------------------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------------------------

local function fade(view: View, root: GuiObject, amount: number)
	if view.Fades[root] == amount then
		return
	end
	view.Fades[root] = amount
	Fade.apply(root, amount)
end

local function setFlood(view: View, scale: number)
	view.FloodScale.Scale = math.max(scale, 0.0005)
	local band = 0.5 - 0.5 * scale -- uncovered strip outside the frame on each side (screen fraction)
	local show = band > 0.0005
	for _, frame in view.Panels do
		if frame.Visible ~= show then
			frame.Visible = show
		end
	end
	if show then
		-- The panels reach a little into the frame and fade there, so its edge never shows.
		local middle = math.max(scale, 0)
		local depth = band + math.min(FEATHER, band * 1.5)
		view.Panels[1].Size = UDim2.new(1, 0, depth, 2)
		view.Panels[2].Size = UDim2.new(1, 0, depth, 2)
		view.Panels[3].Size = UDim2.new(depth, 2, middle, 2)
		view.Panels[4].Size = UDim2.new(depth, 2, middle, 2)
		local solid = math.clamp(band / depth, 0.001, 0.999)
		local fadeOut = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(solid, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		for _, gradient in view.Feathers do
			gradient.Transparency = fadeOut
		end
	end
end

local function paint(view: View, ink: Color3)
	for _, image in view.Images do
		image.ImageColor3 = ink
	end
	local base = Color3.new(ink.R * BASE_SHADE, ink.G * BASE_SHADE, ink.B * BASE_SHADE)
	for _, frame in view.Panels do
		frame.BackgroundColor3 = base
	end
end

local function applyInfo(self: DeathScreen, info: DeathInfo)
	local nameLine, weaponLine, iconName = DeathScreenModule.headlineFor(info)
	self._headline = nameLine
	local view = self._view
	if view == nil then
		return
	end
	local ink = info.Color
	if self._respawnAt == nil then
		paint(view, ink)
		self._inkColor = ink
	end
	setTexts(view.Name, nameLine)
	setTexts(view.Weapon, weaponLine)
	if view.Weapon ~= nil then
		view.Weapon.Visible = weaponLine ~= ""
	end
	if view.Tag ~= nil then
		view.Tag.Visible = nameLine ~= "Splatted!"
	end
	if view.Splat ~= nil then
		view.Splat.ImageColor3 = ink:Lerp(WHITE, 0.12)
	end
	if view.Badge ~= nil then
		view.Badge.ImageColor3 = ink
	end
	local disc = view.Disc
	if view.Icon ~= nil and disc ~= nil then
		-- Icons.set rebuilds the pictogram: re-record the disc's authored transparency around it.
		Fade.apply(disc, 0)
		Icons.set(view.Icon :: Frame, iconName, Create.shade(ink, 0.45), DISC_BG) -- a dark shade of the killer's ink
		Fade.capture(disc)
		view.Fades[disc] = nil
	end
end

local function ensureView(self: DeathScreen): View?
	if self._view ~= nil then
		return self._view
	end
	local template = self._template()
	if template == nil then
		if not self._warned then
			self._warned = true
			warn(string.format("[UIController] DeathScreen: no StarterGui.%s.%s template; the splatted screen is off", TEMPLATE_FOLDER, TEMPLATE_NAME))
		end
		return nil
	end
	local ok, built = pcall(build, template, hostOf(self._ctx))
	if not ok or built == nil then
		if not self._warned then
			self._warned = true
			warn("[UIController] DeathScreen: the template could not be used: " .. tostring(built))
		end
		return nil
	end
	local view = built :: View
	self._view = view
	local button = view.Button
	if button ~= nil then
		table.insert(
			self._connections,
			button.Activated:Connect(function()
				self:TryRespawnNow(nil)
			end)
		)
	end
	self:SetHintKey(self._hintKey)
	self:SetRespawnKey(self._respawnKey)
	return view
end

------------------------------------------------------------------------------------------------
-- Object
------------------------------------------------------------------------------------------------

-- `template` returns the authored ScreenGui (default StarterGui.UI.SplattedScreen; specs inject one).
function DeathScreenModule.new(ctx: Context, template: (() -> ScreenGui?)?): DeathScreen
	local self: DeathScreen = {
		Show = DeathScreenModule.Show,
		Update = DeathScreenModule.Update,
		Respawn = DeathScreenModule.Respawn,
		Hide = DeathScreenModule.Hide,
		IsShowing = function(self: DeathScreen): boolean
			return self._info ~= nil
		end,
		GetTint = function(self: DeathScreen): number
			return self._tint
		end,
		GetHeadline = function(self: DeathScreen): string
			return self._headline
		end,
		SetHintKey = DeathScreenModule.SetHintKey,
		SetRespawnKey = DeathScreenModule.SetRespawnKey,
		TryRespawnNow = DeathScreenModule.TryRespawnNow,
		WantsCursor = function(self: DeathScreen): boolean
			return self._promptShown and self._respawnAt == nil
		end,
		Inspect = DeathScreenModule.Inspect,
		Step = DeathScreenModule.Step,
		Destroy = DeathScreenModule.Destroy,
		_ctx = ctx,
		_template = template or defaultTemplate,
		_view = nil,
		_warned = false,
		_guard = guardCopies(hostOf(ctx)),
		_connections = {},
		_info = nil,
		_headline = "",
		_shownAt = -math.huge,
		_respawnAt = nil,
		_lastNow = 0,
		_tint = 0,
		_flood = OFF_SCREEN,
		_inkColor = nil,
		_countText = "",
		_countShown = false,
		_bumpAt = -math.huge,
		_pendingAt = nil,
		_pressedAt = -math.huge,
		_respawnState = "Hidden",
		_buttonText = "",
		_hintKey = Catalog.key("KeyboardMouse", "Map"),
		_respawnKey = Catalog.key("KeyboardMouse", "Jump"),
		_promptShown = false,
	}
	ensureView(self)
	return self
end

function DeathScreenModule.Show(self: DeathScreen, info: DeathInfo, now: number)
	self._info = info
	self._shownAt = now
	self._lastNow = now
	self._respawnAt = nil
	self._pendingAt = nil
	self._pressedAt = -math.huge
	self._countShown = false
	self._countText = ""
	self._bumpAt = -math.huge
	self._tint = 0
	self._flood = OFF_SCREEN
	self._respawnState = "Hidden"
	self._promptShown = false
	local view = ensureView(self)
	if view ~= nil then
		setFlood(view, OFF_SCREEN)
		for _, drip in view.Drips do
			placeDrip(drip, 0)
		end
		table.clear(view.Fades)
	end
	applyInfo(self, info)
end

function DeathScreenModule.Update(self: DeathScreen, info: DeathInfo)
	if self._info == nil then
		return
	end
	if self._respawnAt ~= nil then
		-- splatted again while the reveal was still opening: a new splatted screen
		self:Show(info, self._lastNow)
		return
	end
	self._info = info
	applyInfo(self, info)
end

-- The local combatant is alive again: own-colour ink covers the screen, then the frame opens.
function DeathScreenModule.Respawn(self: DeathScreen, now: number)
	if self._respawnAt ~= nil or self._info == nil then
		return
	end
	self._respawnAt = now
	self._pendingAt = nil
	local view = self._view
	if view ~= nil then
		local own = self._ctx.LocalColor()
		paint(view, own)
		self._inkColor = own
		for _, drip in view.Drips do
			placeDrip(drip, 0)
		end
	end
end

function DeathScreenModule.Hide(self: DeathScreen)
	self._info = nil
	self._respawnAt = nil
	self._pendingAt = nil
	self._tint = 0
	self._flood = OFF_SCREEN
	self._respawnState = "Hidden"
	self._promptShown = false
	local view = self._view
	if view ~= nil then
		view.Ink.Enabled = false
		view.Card.Enabled = false
		setFlood(view, OFF_SCREEN)
	end
end

function DeathScreenModule.SetHintKey(self: DeathScreen, key: string)
	self._hintKey = key
	local view = self._view
	if view == nil then
		return
	end
	-- Touch has no key: the map opens from the MAP button.
	if view.HintKey ~= nil then
		(view.HintKey :: TextLabel).Text = if key ~= "" then key else "MAP"
	end
	if view.HintPrefix ~= nil then
		(view.HintPrefix :: TextLabel).Text = if key ~= "" then "Hold" else "Tap"
	end
end

function DeathScreenModule.SetRespawnKey(self: DeathScreen, key: string)
	self._respawnKey = key
	local view = self._view
	if view == nil then
		return
	end
	if view.KeyText ~= nil then
		(view.KeyText :: TextLabel).Text = key
	end
	if view.KeyCap ~= nil then
		(view.KeyCap :: GuiObject).Visible = key ~= ""
	end
end

-- RESPAWN NOW (button, tap, or the Jump input through Hud:TryRespawnNow): true when a request left.
function DeathScreenModule.TryRespawnNow(self: DeathScreen, now: number?): boolean
	if self._info == nil or self._respawnAt ~= nil or self._respawnState ~= "Ready" then
		return false
	end
	local at = now or self._lastNow
	local pendingAt = self._pendingAt
	if pendingAt ~= nil and at - pendingAt < PENDING_TIMEOUT then
		return false
	end
	local request = self._ctx.RequestRespawnNow
	if request == nil then
		return false
	end
	self._pendingAt = at
	self._pressedAt = at
	local ok, err = pcall(request)
	if not ok then
		warn("[UIController] RESPAWN NOW request failed: " .. tostring(err))
	end
	return true
end

function DeathScreenModule.Inspect(self: DeathScreen): Inspection
	local view = self._view
	local firstDrip = if view ~= nil then view.Drips[1] else nil
	return {
		Built = view ~= nil,
		Flood = self._flood,
		RespawnNow = self._respawnState,
		Pending = self._pendingAt ~= nil,
		Count = self._countText,
		InkColor = self._inkColor,
		Visible = view ~= nil and view.Ink.Enabled,
		Drip = if firstDrip ~= nil then math.max(firstDrip.Shown, 0) else nil,
	}
end

local function stepStrokes(view: View)
	local size = view.Card.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local factor = math.min(size.X / DESIGN_W, size.Y / DESIGN_H)
	if math.abs(factor - view.StrokeFactor) < 0.001 then
		return
	end
	view.StrokeFactor = factor
	for _, stroke in view.Strokes do
		local base = stroke:GetAttribute("BaseThickness")
		if type(base) == "number" then
			stroke.Thickness = math.max(base * factor, 0.75)
		end
	end
end

local function stepPrompt(self: DeathScreen, view: View, state: RespawnNowState, t: number, now: number, out: number, progress: number)
	local prompt = view.Prompt
	local pending = self._pendingAt ~= nil
	local shown = state ~= "Hidden" and out < 1
	self._promptShown = shown
	if prompt == nil then
		return
	end
	prompt.Visible = shown
	if not shown then
		return
	end
	local p = Easing.progress(t, PROMPT_IN, PROMPT_TIME)
	if view.PromptScale ~= nil then
		view.PromptScale.Scale = math.max(0.001, Easing.lerp(0.6, 1, Easing.outBack(p, 2)))
	end
	local appear = math.max(out, 1 - math.clamp(p * 2.5, 0, 1))
	if view.Bar ~= nil then
		fade(view, view.Bar :: GuiObject, appear)
	end
	if view.Fill ~= nil then
		local fill = view.Fill :: GuiObject
		fill.Size = UDim2.new(math.clamp(progress, 0, 1), 0, view.FillHeight.Scale, view.FillHeight.Offset)
		fill.BackgroundColor3 = self._ctx.LocalColor():Lerp(WHITE, 0.15)
	end
	local button = view.Button
	if button == nil then
		return
	end
	local ready = state == "Ready" and not pending
	local dim = if ready then 0 else 0.45
	fade(view, button, 1 - (1 - appear) * (1 - dim))
	button.Active = ready
	if view.ButtonFace ~= nil then
		(view.ButtonFace :: GuiObject).BackgroundColor3 = if ready then self._ctx.LocalColor() else WAITING_FACE
	end
	local text = if pending then "RESPAWNING..." else "RESPAWN NOW"
	if text ~= self._buttonText then
		self._buttonText = text
		setTexts(view.ButtonLabel, text)
	end
	if view.ButtonScale ~= nil then
		local press = Easing.progress(now, self._pressedAt, PRESS_TIME)
		local pulse = if ready then 1 + 0.035 * math.sin(now * math.pi * 2.4) else 1
		view.ButtonScale.Scale = (if press < 1 then Easing.lerp(0.88, 1, Easing.outBack(press, 2)) else 1) * pulse
	end
end

function DeathScreenModule.Step(self: DeathScreen, frame: FrameInfo)
	local info = self._info
	local view = self._view
	if info == nil then
		if view ~= nil and (view.Ink.Enabled or view.Card.Enabled) then
			view.Ink.Enabled = false
			view.Card.Enabled = false
		end
		return
	end
	local now = frame.Now
	self._lastNow = now
	local t = now - self._shownAt
	local respawnAt = self._respawnAt
	local revealT: number? = if respawnAt ~= nil then now - respawnAt else nil
	if revealT ~= nil and revealT >= TIME.IrisEnd + 0.05 then
		self:Hide()
		return
	end
	self._tint = if revealT ~= nil then 1 - Easing.progress(revealT, 0, 0.4) else Easing.progress(t, 0, 0.3)

	-- RESPAWN NOW from the server clock (the button shows it; the server decides).
	local state: RespawnNowState = if revealT ~= nil then "Hidden" else DeathScreenModule.respawnNowState(info, frame.ServerNow)
	self._respawnState = state
	local pendingAt = self._pendingAt
	if pendingAt ~= nil and now - pendingAt >= PENDING_TIMEOUT then
		self._pendingAt = nil
	end

	-- Countdown (same clock as the respawn timer).
	local total = PlayerConfig.Respawn.Time
	local target = info.RespawnAt
	if target ~= nil then
		total = math.max(0.5, target - info.DiedAt)
	else
		target = info.DiedAt + total
	end
	local remaining = math.max(0, (target :: number) - frame.ServerNow)
	local whole = math.ceil(remaining)
	local countText = if whole > 0 then tostring(whole) else "GO"

	local scale = if revealT ~= nil then DeathScreenModule.irisScale(revealT) else DeathScreenModule.floodScale(t)
	self._flood = scale
	if view == nil then
		self._countText = countText
		self._promptShown = false
		return
	end

	-- Ink (mirrors the HUD's visibility through its effects layer)
	local fxGui = self._ctx.Layers.Fx.Parent
	local visible = fxGui == nil or not fxGui:IsA("ScreenGui") or fxGui.Enabled
	if view.Ink.Enabled ~= visible then
		view.Ink.Enabled = visible
	end
	if view.Card.Enabled ~= visible then
		view.Card.Enabled = visible
	end
	setFlood(view, scale)
	if revealT == nil then
		for _, drip in view.Drips do
			placeDrip(drip, DeathScreenModule.dripLength(t, drip.Start, drip.Speed, drip.Length, drip.MaxStretch))
		end
	end

	-- Card: spring in, fade out with the reveal.
	local out = if revealT ~= nil then Easing.progress(revealT, 0, OUT_TIME) else 0
	local cardIn = Easing.progress(t, CARD_IN, CARD_TIME)
	local banner = view.Banner
	if banner ~= nil then
		banner.Visible = cardIn > 0 and out < 1
		local spring = Easing.outBack(cardIn, 2.4)
		if view.BannerScale ~= nil then
			view.BannerScale.Scale = math.max(0.001, Easing.lerp(0.4, 1, spring) * (1 - 0.1 * out))
		end
		banner.Rotation = Easing.lerp(-8, 0, spring)
		local amount = math.max(out, 1 - math.clamp(cardIn * 2.5, 0, 1))
		for _, part in view.BannerParts do
			fade(view, part, amount)
		end
	end
	if view.DiscScale ~= nil then
		view.DiscScale.Scale = math.max(0.001, Easing.lerp(0.5, 1, Easing.outBack(Easing.progress(t, DISC_IN, DISC_TIME), 2.4)))
	end
	if countText ~= self._countText then
		self._countText = countText
		setTexts(view.Count, countText)
		if self._countShown then
			self._bumpAt = now
		end
		self._countShown = true
	end
	if view.CountScale ~= nil then
		local p = Easing.progress(now, self._bumpAt, BUMP_TIME)
		view.CountScale.Scale = if p < 1 then Easing.lerp(1.5, 1, Easing.outBack(p, 2.2)) else 1
	end

	stepPrompt(self, view, state, t, now, out, 1 - remaining / total)

	-- Super Jump hint
	local hintIn = Easing.progress(t, HINT_IN, HINT_TIME)
	local hint = view.Hint
	hint.Visible = hintIn > 0 and out < 1
	if hint.Visible then
		view.HintScale.Scale = Easing.lerp(0.94, 1, Easing.outBack(hintIn, 1.6))
		fade(view, hint, math.max(out, 1 - math.clamp(hintIn * 2, 0, 1)))
	end

	stepStrokes(view)
end

function DeathScreenModule.Destroy(self: DeathScreen)
	if self._guard ~= nil then
		self._guard:Disconnect()
		self._guard = nil
	end
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	local view = self._view
	if view ~= nil then
		Fade.forget(view.Card)
		view.Ink:Destroy()
		view.Card:Destroy()
		self._view = nil
	end
	self._info = nil
	self._promptShown = false
end

return DeathScreenModule
