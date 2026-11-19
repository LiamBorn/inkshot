--!strict
--[[
	SoonBubble — how a button whose feature is not built yet answers a press (LobbyHUDNew build, 2026-10-19;
	reference/lobby_hud_new/PLAN.md M12, decision D6 ★): the button shakes ±10° for 0.45 s and a dark "Soon!" ink
	bubble lands above it, holds, and dries away 1.35 s after the press. It replaces the lobby's old notice line
	"… - coming soon" for the coins +, gems + and party + buttons, and answers the not-yet-playable cards of the
	lobby's Gamemodes screen. One bubble per button: pressing again restarts it.

	  SoonBubble.show(button, options?) -> boolean   options { Text: string?, Shake: boolean? (default true),
	                                                 Layer: Instance? (where the bubble goes; default the button's
	                                                 ScreenGui, so a fit-to-topbar root never sees it), Now: number?,
	                                                 Side: "Above" | "Right"? (default "Above"; 2026-11-02 "Right":
	                                                 the bubble lands right of the button, tail pointing left, for a
	                                                 button with another row above it: the lobby's gems +) }
	  SoonBubble.clear(button?)                      removes a button's bubble and ends its shake (nil: all)
	  SoonBubble.pose(t, reduced?) -> Pose?          pure: the bubble t real seconds after the press (nil: gone)
	  SoonBubble.shake(t, reduced?) -> number        pure: the button's extra rotation in degrees
	  SoonBubble.endTime(reduced?) -> number         real seconds until the bubble is gone
	  SoonBubble.Inspect() -> { Live: number, Buttons: { string } }
	  SoonBubble.Manual = true                       (specs) no RenderStepped loop: SoonBubble.Step(now) moves it
	The bubble is runtime-only (attribute LobbyRuntime) and never Active, so it blocks no input. The button's own
	rotation is kept once in its attribute SoonRotation and restored when the shake ends. Reduced motion
	(UiFx.IsReducedMotion, off game-wide since 2026-10-12): no shake, and the bubble fades in and out.
	Owner: LobbyHUDNew build (lead), 2026-10-19.
]]

local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local InkSplat = require(script.Parent.InkSplat)
local UiFx = require(script.Parent.UiFx)

local SoonBubble = {}

SoonBubble.Text = "Soon!"
SoonBubble.ShakeTime = 0.45 -- s
SoonBubble.ShakeDegrees = 10
SoonBubble.ShakeHz = 14
SoonBubble.Hold = 1.35 -- s after the press the bubble starts to dry
SoonBubble.LandScale = 2.4 -- the landing runs at InkSplat time x2.4 (snappier than the kit's x4)
SoonBubble.DryScale = 2.2
SoonBubble.Rise = 10 -- design px between the button's top and the tail's tip
SoonBubble.TextSize = 26 -- design px
SoonBubble.PadX = 14
SoonBubble.Height = 44
SoonBubble.Tail = 16 -- design px (the square turned 45°)
SoonBubble.ZIndex = 60
SoonBubble.Fill = ColorSequence.new(Color3.fromRGB(43, 36, 73), Color3.fromRGB(17, 13, 34))
SoonBubble.TailColor = Color3.fromRGB(17, 13, 34)
SoonBubble.Ink = Color3.fromRGB(10, 7, 18)
SoonBubble.TextColor = Color3.fromRGB(255, 226, 64)
SoonBubble.Manual = false

local DESIGN_HEIGHT = 1080
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
-- (2026-11-18, LobbyHUD new lobby build/newlobby) a screen whose gui says TextFont = "Luckiest" gets Luckiest Guy bubbles
local FONT_LUCKIEST = Font.fromEnum(Enum.Font.LuckiestGuy)
local function luckiest(layer: Instance?): boolean
	return layer ~= nil and layer:GetAttribute("TextFont") == "Luckiest"
end
local ROTATION_ATTRIBUTE = "SoonRotation"

export type Pose = { Scale: number, Alpha: number }
export type Options = { Text: string?, Shake: boolean?, Layer: Instance?, Now: number?, Side: string? }

type Entry = {
	Button: GuiObject,
	Started: number,
	Shake: boolean,
	Shaking: boolean,
	Reduced: boolean,
	Holder: Frame,
	Scale: UIScale,
	Pill: Frame,
	Tail: Frame,
	Label: TextLabel,
	Strokes: { UIStroke },
	Layer: Instance,
	Width: number, -- design px
	Side: string, -- "Above" | "Right" (2026-11-02)
}

local entries: { [GuiObject]: Entry } = {}
local loop: RBXScriptConnection? = nil

local function reducedMotion(): boolean
	local ok, reduced = pcall(UiFx.IsReducedMotion)
	return ok and reduced == true
end

-- Pure: the bubble `t` real seconds after the press; nil once it is gone.
function SoonBubble.pose(t: number, reduced: boolean?): Pose?
	if t < 0 or t >= SoonBubble.endTime(reduced) then
		return nil
	end
	local land = InkSplat.land(t * InkSplat.TimeScale / SoonBubble.LandScale, InkSplat.Presets.Dot, 1, nil, reduced)
	local scale, alpha = land.Scale, land.Alpha
	if t > SoonBubble.Hold then
		local dry = InkSplat.dry((t - SoonBubble.Hold) * InkSplat.TimeScale / SoonBubble.DryScale, reduced)
		scale *= dry.Scale
		alpha *= dry.Alpha
	end
	return { Scale = scale, Alpha = alpha }
end

function SoonBubble.endTime(reduced: boolean?): number
	return SoonBubble.Hold + InkSplat.dryEnd(reduced) * SoonBubble.DryScale / InkSplat.TimeScale
end

-- Pure: the button's extra rotation (degrees) `t` real seconds after the press.
function SoonBubble.shake(t: number, reduced: boolean?): number
	if reduced or t <= 0 or t >= SoonBubble.ShakeTime then
		return 0
	end
	return SoonBubble.ShakeDegrees * (1 - t / SoonBubble.ShakeTime) * math.sin(2 * math.pi * SoonBubble.ShakeHz * t)
end

local function baseRotation(button: GuiObject): number
	local base = button:GetAttribute(ROTATION_ATTRIBUTE)
	if type(base) ~= "number" then
		base = button.Rotation
		button:SetAttribute(ROTATION_ATTRIBUTE, base)
	end
	return base :: number
end

local function layerOf(button: GuiObject, options: Options?): Instance?
	if options ~= nil and options.Layer ~= nil then
		return options.Layer
	end
	return button:FindFirstAncestorWhichIsA("LayerCollector")
end

local function textWidth(text: string, lg: boolean?): number
	local ok, size = pcall(function(): Vector2
		return TextService:GetTextSize(text, SoonBubble.TextSize, if lg then Enum.Font.LuckiestGuy else Enum.Font.FredokaOne, Vector2.new(1000, 200))
	end)
	return if ok then size.X else #text * SoonBubble.TextSize * 0.62
end

local function build(layer: Instance, text: string): (Frame, UIScale, Frame, Frame, TextLabel, { UIStroke })
	local holder = Instance.new("Frame")
	holder.Name = "SoonBubble"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Active = false
	holder.ZIndex = SoonBubble.ZIndex
	holder:SetAttribute("LobbyRuntime", true)
	local scale = Instance.new("UIScale")
	scale.Parent = holder

	local tail = Instance.new("Frame")
	tail.Name = "Tail"
	tail.AnchorPoint = Vector2.new(0.5, 0.5)
	tail.Rotation = 45
	tail.BorderSizePixel = 0
	tail.BackgroundColor3 = SoonBubble.TailColor
	tail.ZIndex = SoonBubble.ZIndex
	tail.Parent = holder

	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.Size = UDim2.fromScale(1, 1)
	pill.BorderSizePixel = 0
	pill.BackgroundColor3 = Color3.new(1, 1, 1)
	pill.ZIndex = SoonBubble.ZIndex + 1
	pill.Parent = holder
	local gradient = Instance.new("UIGradient")
	gradient.Color = SoonBubble.Fill
	gradient.Rotation = 90
	gradient.Parent = pill
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.45, 0)
	corner.Parent = pill

	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.47)
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = if luckiest(layer) then FONT_LUCKIEST else FONT
	label.Text = text
	label.TextColor3 = SoonBubble.TextColor
	label.TextScaled = false
	label.ZIndex = SoonBubble.ZIndex + 2
	label.Parent = holder

	local strokes: { UIStroke } = {}
	for _, target in { pill, tail } :: { GuiObject } do
		local stroke = Instance.new("UIStroke")
		stroke.Color = SoonBubble.Ink
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = target
		table.insert(strokes, stroke)
	end
	local textStroke = Instance.new("UIStroke")
	textStroke.Color = SoonBubble.Ink
	textStroke.Parent = label
	table.insert(strokes, textStroke)

	holder.Parent = layer
	return holder, scale, pill, tail, label, strokes
end

local function finish(entry: Entry)
	if entries[entry.Button] == entry then
		entries[entry.Button] = nil
	end
	if entry.Shaking and entry.Button.Parent ~= nil then
		entry.Button.Rotation = baseRotation(entry.Button)
	end
	entry.Holder:Destroy()
end

local function place(entry: Entry, pose: Pose)
	local layer = entry.Layer
	local button = entry.Button
	local origin = Vector2.zero
	local height = DESIGN_HEIGHT
	if layer:IsA("GuiBase2d") then
		origin = layer.AbsolutePosition
		height = math.max(layer.AbsoluteSize.Y, 1)
	end
	local px = height / DESIGN_HEIGHT
	local w, h, tail = entry.Width * px, SoonBubble.Height * px, SoonBubble.Tail * px
	local corner = button.AbsolutePosition - origin
	entry.Holder.Size = UDim2.fromOffset(w, h)
	if entry.Side == "Right" then
		-- (2026-11-02) right of the button, tail pointing left; it grows from the tail's tip the same way
		local tipX = corner.X + button.AbsoluteSize.X + SoonBubble.Rise * px
		local tipY = corner.Y + button.AbsoluteSize.Y / 2
		local push = (w / 2 + tail * 0.5) * pose.Scale
		entry.Holder.Position = UDim2.fromOffset(tipX + push, tipY)
		entry.Tail.Position = UDim2.new(0, tail * 0.15, 0.5, 0)
	else
		local tipX = corner.X + button.AbsoluteSize.X / 2
		local tipY = corner.Y - SoonBubble.Rise * px
		-- grows from its tail's tip: the centre rides up as the bubble scales
		local lift = (h / 2 + tail * 0.5) * pose.Scale
		entry.Holder.Position = UDim2.fromOffset(tipX, tipY - lift)
		entry.Tail.Position = UDim2.new(0.5, 0, 1, -tail * 0.15)
	end
	entry.Scale.Scale = math.max(pose.Scale, 0.001)
	entry.Tail.Size = UDim2.fromOffset(tail, tail)
	entry.Label.TextSize = math.max(1, math.floor(SoonBubble.TextSize * px + 0.5))
	local fade = 1 - pose.Alpha
	entry.Pill.BackgroundTransparency = fade
	entry.Tail.BackgroundTransparency = fade
	entry.Label.TextTransparency = fade
	for index, stroke in entry.Strokes do
		stroke.Thickness = (if index == 3 then 2.5 else 3) * px
		stroke.Transparency = fade
	end
end

local function stepEntry(entry: Entry, now: number): boolean
	local button = entry.Button
	if button.Parent == nil or entry.Holder.Parent == nil then
		finish(entry)
		return false
	end
	local t = now - entry.Started
	if entry.Shake and not entry.Reduced then
		if t < SoonBubble.ShakeTime then
			button.Rotation = baseRotation(button) + SoonBubble.shake(t)
			entry.Shaking = true
		elseif entry.Shaking then
			button.Rotation = baseRotation(button)
			entry.Shaking = false
		end
	end
	local pose = SoonBubble.pose(t, entry.Reduced)
	if pose == nil then
		finish(entry)
		return false
	end
	place(entry, pose)
	return true
end

function SoonBubble.Step(now: number?)
	local clock = now or os.clock()
	local live = 0
	for _, entry in entries do
		if stepEntry(entry, clock) then
			live += 1
		end
	end
	if live == 0 and loop ~= nil then
		(loop :: RBXScriptConnection):Disconnect()
		loop = nil
	end
end

local function ensureLoop()
	if loop ~= nil or SoonBubble.Manual or not RunService:IsClient() then
		return
	end
	loop = RunService.RenderStepped:Connect(function()
		SoonBubble.Step(os.clock())
	end)
end

function SoonBubble.show(button: GuiObject, options: Options?): boolean
	if typeof(button) ~= "Instance" or not button:IsA("GuiObject") or button.Parent == nil then
		return false
	end
	local layer = layerOf(button, options)
	if layer == nil then
		return false
	end
	local old = entries[button]
	if old ~= nil then
		finish(old)
	end
	local text = if options ~= nil and type(options.Text) == "string" then options.Text else SoonBubble.Text
	local holder, scale, pill, tail, label, strokes = build(layer, text)
	local entry: Entry = {
		Button = button,
		Started = if options ~= nil and type(options.Now) == "number" then options.Now else os.clock(),
		Shake = not (options ~= nil and options.Shake == false),
		Shaking = false,
		Reduced = reducedMotion(),
		Holder = holder,
		Scale = scale,
		Pill = pill,
		Tail = tail,
		Label = label,
		Strokes = strokes,
		Layer = layer,
		Width = textWidth(text, luckiest(layer)) + SoonBubble.PadX * 2,
		Side = if options ~= nil and options.Side == "Right" then "Right" else "Above",
	}
	if entry.Shake then
		baseRotation(button)
	end
	entries[button] = entry
	stepEntry(entry, entry.Started)
	ensureLoop()
	return true
end

function SoonBubble.clear(button: GuiObject?)
	if button ~= nil then
		local entry = entries[button]
		if entry ~= nil then
			finish(entry)
		end
		return
	end
	local all = {}
	for _, entry in entries do
		table.insert(all, entry)
	end
	for _, entry in all do
		finish(entry)
	end
end

function SoonBubble.Inspect(): { Live: number, Buttons: { string } }
	local names = {}
	for button in entries do
		table.insert(names, button:GetFullName())
	end
	table.sort(names)
	return { Live = #names, Buttons = names }
end

return SoonBubble
