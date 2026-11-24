--!strict
--[[
	TutorialController/TutorialView — the tutorial's own ScreenGui, built in code (no StarterGui template, so the UIKit
	screen counts stay as they are). (2026-11-23, first-time tutorial; reference/tutorial/PLAN.md, build/CHANGES.md)

	  TUTORIAL PROGRESS (top left, the Figma "Tutorial Progress" 2124:56): the title tilted 3 degrees, one node per step
	  joined by white links. Done = white ring + green check, Current = cyan disc + number + glow, glints and a breathing
	  ring, Locked = white ring on a dark disc. A caption under the nodes names the current step. The tracker slides in,
	  each change pops its node, and the last step plays TUTORIAL COMPLETE with confetti before it slides out.
	  Spotlight: the screen dims except a hole over the live target (the real button: its own hover / press / sounds keep
	  working and the click goes through the hole); a cyan -> white -> pink gradient ring hugs it, pops in, breathes, its
	  gradient flows and a ping ring ripples out; a tooltip bubble with a pointer bobs above it (below when there is no
	  room). A new target makes the hole glide over to it. Several targets (SELECT A MODE's three cards) share one hole,
	  one ring each.

	Every motion is computed from the view's own clock, which only moves with Step(dt) (deterministic in specs).

	API
	  TutorialView.new(parent, options?) -> View   options { Steps = { { Title } }, DisplayOrder?, AllowSkip?, OnSkip? }
	  view:Show() / view:Hide()                     the tracker slides in / out (Hide also drops the spotlight)
	  view:SetProgress(done, animate?)              finished steps; the node after them is Current
	  view:SetFocus(focus?)                         { Key, Targets = { GuiObject }, Tooltip, Passive? } or nil
	  view:Celebrate()                              every node done, TUTORIAL COMPLETE, confetti, slides out after
	  view:Step(dt)                                 every frame (RenderStepped)
	  view:IsLive() -> boolean                      the spotlight is on a live target
	  view:HoleContains(point) -> boolean           point in AbsolutePosition space (InputObject.Position)
	  view:Inspect() -> table                       for specs and the DevBridge
	  view:Destroy()
]]

local GuiService = game:GetService("GuiService")

export type FocusSpec = { Key: string, Targets: { GuiObject }, Tooltip: string?, Passive: boolean? }
export type Options = {
	Steps: { { Title: string } }?,
	DisplayOrder: number?,
	AllowSkip: boolean?,
	OnSkip: (() -> ())?,
}

local TutorialView = {}
TutorialView.__index = TutorialView

-- Look (board px at 1080p; the view scales by the screen's height)
local C = table.freeze({
	Ink = Color3.fromRGB(20, 20, 32),
	DiscDark = Color3.fromRGB(27, 27, 38),
	White = Color3.fromRGB(255, 255, 255),
	Cyan = Color3.fromRGB(70, 240, 255),
	CyanDeep = Color3.fromRGB(28, 196, 226),
	CyanText = Color3.fromRGB(190, 250, 255),
	Pink = Color3.fromRGB(255, 70, 170),
	Green = Color3.fromRGB(70, 222, 110),
	GreenInk = Color3.fromRGB(16, 52, 28),
	Dim = Color3.fromRGB(6, 6, 16),
	Tip = Color3.fromRGB(250, 250, 255),
	TipText = Color3.fromRGB(28, 28, 44),
})

local T = table.freeze({
	DimAlpha = 0.58, -- dim opacity (BackgroundTransparency 0.42)
	SpotRate = 10, -- spotlight fade (1/s, exponential)
	HoleRate = 16, -- the hole's glide to a new target
	Pad = 8, -- ring padding around the target (board px)
	Breathe = 0.95, -- s per breath
	PingEvery = 1.5,
	PingGrow = 0.9,
	PopTime = 0.42,
	TipDelay = 0.12,
	TipPop = 0.35,
	Bob = 1.15,
	Enter = 0.5,
	Exit = 0.45,
	NodePop = 0.42,
	Glow = 1.6,
	CelebrateHold = 3.2,
	Spacing = 106, -- node centre to centre
	Node = 60,
	TrackerW = 400,
	TrackerH = 250,
	Display = 59, -- over the menus (40-57), under the narrator (60), the transitions (70) and the loading screen (1000)
})
TutorialView.Look = T

local LUCKIEST = Font.fromEnum(Enum.Font.LuckiestGuy)
local FREDOKA = Font.new("rbxasset://fonts/families/FredokaOne.json")

local TAU = math.pi * 2

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function outBack(u: number): number
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (u - 1) ^ 3 + c1 * (u - 1) ^ 2
end

local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

local function inCubic(u: number): number
	return u * u * u
end

local function make(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	for key, value in props do
		if key ~= "Parent" then
			(inst :: any)[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	if props.Parent ~= nil then
		inst.Parent = props.Parent
	end
	return inst
end

-- decoration never takes a click: the hole has to let it through to the real button
local function passThrough(gui: GuiObject)
	gui.Active = false
	pcall(function()
		(gui :: any).Interactable = false
	end)
end

local function circle(): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0.5, 0) })
end

local function stroke(thickness: number, color: Color3, transparency: number?, contextual: boolean?): UIStroke
	return make("UIStroke", {
		Thickness = thickness,
		Color = color,
		Transparency = transparency or 0,
		ApplyStrokeMode = if contextual then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
	})
end

local function label(name: string, text: string, size: number, font: Font, color: Color3): TextLabel
	local l = make("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		Text = text,
		TextSize = size,
		FontFace = font,
		TextColor3 = color,
		TextWrapped = false,
	})
	passThrough(l)
	return l
end

-- a soft streak: opaque in the middle, clear at both ends
local function glint(name: string, w: number, h: number, rotation: number): Frame
	local f = make("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = C.White,
		BorderSizePixel = 0,
		Rotation = rotation,
		ZIndex = 2,
	}, {
		circle(),
		make("UIGradient", {
			Rotation = if w > h then 0 else 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0.15),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
	passThrough(f)
	return f
end

------------------------------------------------------------------------------------------------
-- Build
------------------------------------------------------------------------------------------------

local function buildNode(index: number, parent: Instance): { [string]: any }
	local x = T.Node / 2 + (index - 1) * T.Spacing
	local holder = make("Frame", {
		Name = "Node" .. index,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, 0),
		Size = UDim2.fromOffset(T.Node, T.Node),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = parent,
	})
	passThrough(holder)
	local glows = {}
	for g, size in { 84, 108, 132 } do
		local glow = make("Frame", {
			Name = "Glow" .. g,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = C.Cyan,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 1,
			Parent = holder,
		}, { circle() })
		passThrough(glow)
		glows[g] = glow
	end
	local glintV = glint("GlintV", 14, 120, 0)
	glintV.Parent = holder
	local glintD = glint("GlintD", 128, 10, 38)
	glintD.Parent = holder
	local discScale = make("UIScale", { Name = "Pop", Scale = 1 })
	local ring = stroke(5, C.White)
	local disc = make("Frame", {
		Name = "Disc",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(T.Node, T.Node),
		BackgroundColor3 = C.DiscDark,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = holder,
	}, { circle(), ring, discScale })
	passThrough(disc)
	local shine = make("UIGradient", {
		Name = "Shine",
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 190, 190)),
		Enabled = false,
		Parent = disc,
	})
	local number = label("Number", tostring(index), 38, LUCKIEST, C.White)
	number.AnchorPoint = Vector2.new(0.5, 0.5)
	number.Position = UDim2.new(0.5, 0, 0.5, 2)
	number.Size = UDim2.fromScale(1, 1)
	number.ZIndex = 4
	stroke(3, C.Ink, 0, true).Parent = number
	number.Parent = disc
	-- the check: two rounded green bars with a dark outline, overhanging the ring's top right like the Figma
	local check = make("Frame", {
		Name = "Check",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 6, 0.5, -6),
		Size = UDim2.fromOffset(56, 56),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Parent = holder,
	}, { make("UIScale", { Name = "Pop", Scale = 0 }) })
	passThrough(check)
	local short = make("Frame", {
		Name = "Short",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(17, 34),
		Size = UDim2.fromOffset(26, 12),
		Rotation = 45,
		BackgroundColor3 = C.Green,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = check,
	}, { make("UICorner", { CornerRadius = UDim.new(0.5, 0) }), stroke(3, C.GreenInk) })
	passThrough(short)
	local long = make("Frame", {
		Name = "Long",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(34, 24),
		Size = UDim2.fromOffset(46, 12),
		Rotation = -52,
		BackgroundColor3 = C.Green,
		BorderSizePixel = 0,
		ZIndex = 7,
		Parent = check,
	}, { make("UICorner", { CornerRadius = UDim.new(0.5, 0) }), stroke(3, C.GreenInk) })
	passThrough(long)
	return {
		Holder = holder,
		Disc = disc,
		DiscPop = discScale,
		Ring = ring,
		Shine = shine,
		Number = number,
		Check = check,
		CheckPop = check:FindFirstChild("Pop"),
		Glows = glows,
		GlintV = glintV,
		GlintD = glintD,
		State = "Locked",
		ChangedAt = -math.huge,
	}
end

local function buildRing(index: number, parent: Instance): { [string]: any }
	local function layer(name: string, thickness: number, color: Color3, transparency: number, z: number): (Frame, UIStroke, UICorner)
		local corner = make("UICorner", { CornerRadius = UDim.new(0, 14) })
		local s = stroke(thickness, color, transparency)
		local f = make("Frame", {
			Name = name,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = z,
			Parent = parent,
		}, { corner, s })
		passThrough(f)
		return f, s, corner
	end
	local halo, haloStroke, haloCorner = layer("Halo" .. index, 12, C.Cyan, 0.8, 4)
	local ping, pingStroke, pingCorner = layer("Ping" .. index, 4, C.Cyan, 1, 4)
	local ring, ringStroke, ringCorner = layer("Ring" .. index, 5, C.White, 0, 5)
	local gradient = make("UIGradient", {
		Name = "Flow",
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C.Cyan),
			ColorSequenceKeypoint.new(0.42, Color3.fromRGB(200, 250, 255)),
			ColorSequenceKeypoint.new(0.6, Color3.fromRGB(255, 200, 235)),
			ColorSequenceKeypoint.new(1, C.Pink),
		}),
		Parent = ringStroke,
	})
	return {
		Ring = ring,
		RingStroke = ringStroke,
		RingCorner = ringCorner,
		Flow = gradient,
		Halo = halo,
		HaloStroke = haloStroke,
		HaloCorner = haloCorner,
		Ping = ping,
		PingStroke = pingStroke,
		PingCorner = pingCorner,
	}
end

function TutorialView.new(parent: Instance?, options: Options?)
	local opts: Options = options or {}
	local steps = opts.Steps or { { Title = "STEP 1" }, { Title = "STEP 2" }, { Title = "STEP 3" } }
	local self: any = setmetatable({}, TutorialView)
	self.Clock = 0
	self.StepsInfo = steps
	self.Total = #steps
	self.Options = opts
	self.Destroyed = false

	local gui = make("ScreenGui", {
		Name = "TutorialScreen",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = opts.DisplayOrder or T.Display,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = true,
	})
	pcall(function()
		(gui :: any).ScreenInsets = Enum.ScreenInsets.None
	end)
	gui:SetAttribute("Tutorial", true)
	self.Gui = gui

	local root = make("Frame", {
		Name = "Root",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	passThrough(root)
	self.Root = root

	-- the dim: four slabs around the hole; Active so a click outside the hole goes nowhere
	self.Dims = {}
	for _, name in { "DimTop", "DimBottom", "DimLeft", "DimRight" } do
		local d = make("Frame", {
			Name = name,
			BackgroundColor3 = C.Dim,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Active = true,
			Visible = false,
			ZIndex = 1,
			Parent = root,
		})
		table.insert(self.Dims, d)
	end

	local rings = make("Frame", { Name = "Rings", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4, Parent = root })
	passThrough(rings)
	self.RingParts = {}
	for i = 1, 3 do
		self.RingParts[i] = buildRing(i, rings)
	end

	-- tooltip
	local tip = make("Frame", {
		Name = "Tip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 8,
		Parent = root,
	})
	passThrough(tip)
	self.TipScale = make("UIScale", { Name = "Scale", Parent = tip })
	local bubble = make("Frame", {
		Name = "Bubble",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -12),
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = C.Tip,
		BorderSizePixel = 0,
		ZIndex = 9,
		Parent = tip,
	}, {
		make("UICorner", { CornerRadius = UDim.new(0, 12) }),
		stroke(3, C.Ink),
		make("UIPadding", {
			PaddingLeft = UDim.new(0, 16),
			PaddingRight = UDim.new(0, 16),
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 6),
		}),
	})
	passThrough(bubble)
	local tipLabel = label("Label", "", 28, LUCKIEST, C.TipText)
	tipLabel.AutomaticSize = Enum.AutomaticSize.XY
	tipLabel.Size = UDim2.fromOffset(0, 0)
	tipLabel.ZIndex = 10
	tipLabel.Parent = bubble
	local pointer = make("Frame", {
		Name = "Pointer",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, -12),
		Size = UDim2.fromOffset(20, 20),
		Rotation = 45,
		BackgroundColor3 = C.Tip,
		BorderSizePixel = 0,
		ZIndex = 8,
		Parent = tip,
	}, { stroke(3, C.Ink) })
	passThrough(pointer)
	self.Tip, self.Bubble, self.TipLabel, self.Pointer = tip, bubble, tipLabel, pointer
	self.TipStrokes = { bubble:FindFirstChildOfClass("UIStroke"), pointer:FindFirstChildOfClass("UIStroke") }

	-- tracker
	local tracker = make("Frame", {
		Name = "Tracker",
		Size = UDim2.fromOffset(T.TrackerW, T.TrackerH),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 10,
		Parent = root,
	})
	passThrough(tracker)
	self.TrackerFrame = tracker
	self.TrackerScale = make("UIScale", { Name = "Scale", Parent = tracker })
	local title = label("Title", "TUTORIAL\nPROGRESS", 42, LUCKIEST, C.White)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromOffset(122, 52)
	title.Size = UDim2.fromOffset(236, 96)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.LineHeight = 0.86
	title.Rotation = -3
	title.ZIndex = 12
	stroke(4, C.Ink, 0, true).Parent = title
	self.TitleScale = make("UIScale", { Name = "Pop", Parent = title })
	title.Parent = tracker
	self.Title = title

	local stepsFrame = make("Frame", {
		Name = "Steps",
		Position = UDim2.fromOffset(4, 150),
		Size = UDim2.fromOffset(T.Node + (self.Total - 1) * T.Spacing, 0),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = tracker,
	})
	passThrough(stepsFrame)
	self.Links = {}
	for i = 1, self.Total - 1 do
		local link = make("Frame", {
			Name = "Link" .. i,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(T.Node / 2 + (i - 1) * T.Spacing, 0),
			Size = UDim2.fromOffset(T.Spacing, 16),
			BackgroundColor3 = C.White,
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = stepsFrame,
		}, { make("UICorner", { CornerRadius = UDim.new(0.5, 0) }), stroke(2, C.Ink, 0.4) })
		passThrough(link)
		self.Links[i] = link
	end
	self.Nodes = {}
	for i = 1, self.Total do
		self.Nodes[i] = buildNode(i, stepsFrame)
	end

	local caption = label("Caption", "", 24, LUCKIEST, C.CyanText)
	caption.AnchorPoint = Vector2.new(0, 0.5)
	caption.Position = UDim2.fromOffset(8, 206)
	caption.Size = UDim2.fromOffset(T.TrackerW - 8, 30)
	caption.TextXAlignment = Enum.TextXAlignment.Left
	caption.ZIndex = 12
	stroke(3, C.Ink, 0, true).Parent = caption
	caption.Parent = tracker
	self.Caption = caption

	local skip = make("TextButton", {
		Name = "SkipBtn",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(8, 236),
		Size = UDim2.fromOffset(170, 22),
		BackgroundTransparency = 1,
		Text = "SKIP TUTORIAL",
		TextSize = 16,
		FontFace = FREDOKA,
		TextColor3 = C.White,
		TextTransparency = 0.35,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutoButtonColor = false,
		Visible = opts.AllowSkip ~= false,
		ZIndex = 12,
		Parent = tracker,
	}, { stroke(2, C.Ink, 0.3, true) })
	self.Skip = skip
	self.SkipArmedAt = -math.huge
	self.SkipConn = skip.Activated:Connect(function()
		self:_skipPressed()
	end)

	local confetti = make("Frame", { Name = "Confetti", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 14, Parent = root })
	passThrough(confetti)
	self.ConfettiLayer = confetti
	self.Bits = {}

	-- state
	self.Shown = false
	self.EnterAt = -math.huge
	self.ExitAt = nil :: number?
	self.Done = 0
	self.TitleAt = -math.huge
	self.Focus = nil :: FocusSpec?
	self.FocusAt = -math.huge
	self.Live = false
	self.SpotA = 0
	self.Hole = nil :: { number }? -- x, y, w, h (root px)
	self.Rects = {} :: { { number } }
	self.TipSide = "Above"
	self.CelebrateAt = nil :: number?
	self.Rng = Random.new(1123)

	self:SetProgress(0, false) -- node 1 Current, the rest Locked, the caption

	if parent ~= nil then
		gui.Parent = parent
	end
	return self
end

------------------------------------------------------------------------------------------------
-- Tracker
------------------------------------------------------------------------------------------------

function TutorialView._applyNode(self: any, node: { [string]: any }, state: string, animate: boolean)
	if node.State ~= state then
		node.ChangedAt = if animate then self.Clock else -math.huge
	end
	node.State = state
	local current = state == "Current"
	node.Disc.BackgroundColor3 = if current then C.CyanDeep else C.DiscDark
	node.Shine.Enabled = current
	node.Ring.Color = if current then C.Cyan else C.White
	node.Number.Visible = current
	node.Check.Visible = state == "Done"
	node.GlintV.Visible = current
	node.GlintD.Visible = current
	for _, glow in node.Glows do
		glow.Visible = current
	end
end

function TutorialView._caption(self: any)
	if self.CelebrateAt ~= nil then
		self.Caption.Text = "YOU'RE READY!"
		return
	end
	local i = math.clamp(self.Done + 1, 1, self.Total)
	local info = self.StepsInfo[i]
	self.Caption.Text = string.format("STEP %d: %s", i, if info ~= nil then info.Title else "")
end

function TutorialView.SetProgress(self: any, done: number, animate: boolean?)
	local d = math.clamp(math.floor(done), 0, self.Total)
	local changed = d ~= self.Done
	self.Done = d
	for i, node in self.Nodes do
		local state = if i <= d then "Done" elseif i == d + 1 then "Current" else "Locked"
		self:_applyNode(node, state, animate == true)
	end
	if changed and animate == true then
		self.TitleAt = self.Clock
	end
	self:_caption()
end

function TutorialView.Show(self: any)
	if self.Shown and self.ExitAt == nil then
		return
	end
	self.Shown = true
	self.ExitAt = nil
	self.EnterAt = self.Clock
	self.TrackerFrame.Visible = true
	self.Gui.Enabled = true
end

function TutorialView.Hide(self: any)
	self:SetFocus(nil)
	if self.Shown and self.ExitAt == nil then
		self.ExitAt = self.Clock
	end
end

function TutorialView.Celebrate(self: any)
	if self.CelebrateAt ~= nil then
		return
	end
	self:SetFocus(nil)
	self.CelebrateAt = self.Clock
	self.Done = self.Total
	for i, node in self.Nodes do
		self:_applyNode(node, "Done", true)
		node.ChangedAt = self.Clock + (i - 1) * 0.12
	end
	self.Title.Text = "TUTORIAL\nCOMPLETE!"
	self.TitleAt = self.Clock
	self.Skip.Visible = false
	self:_caption()
	self:_burst()
end

function TutorialView._skipPressed(self: any)
	if self.Clock - self.SkipArmedAt <= 3 then
		self.SkipArmedAt = -math.huge
		self.Skip.Text = "SKIP TUTORIAL"
		local onSkip = self.Options.OnSkip
		if onSkip ~= nil then
			onSkip()
		end
		return
	end
	self.SkipArmedAt = self.Clock
	self.Skip.Text = "PRESS AGAIN TO SKIP"
end

------------------------------------------------------------------------------------------------
-- Spotlight
------------------------------------------------------------------------------------------------

function TutorialView.SetFocus(self: any, focus: FocusSpec?)
	local old = self.Focus
	if focus == nil then
		self.Focus = nil
		return
	end
	local f = focus :: FocusSpec
	if old == nil or old.Key ~= f.Key then
		self.FocusAt = self.Clock
	end
	self.Focus = f
	self.TipLabel.Text = f.Tooltip or ""
end

-- the target is on screen: parented, its ScreenGui on, every ancestor visible, a real size
local function liveTarget(target: GuiObject?): boolean
	if target == nil or target.Parent == nil then
		return false
	end
	local size = target.AbsoluteSize
	if size.X < 2 or size.Y < 2 then
		return false
	end
	local node: Instance? = target
	while node ~= nil do
		if node:IsA("GuiObject") then
			if not (node :: GuiObject).Visible then
				return false
			end
		elseif node:IsA("LayerCollector") then
			return (node :: any).Enabled == true and node:IsDescendantOf(game)
		end
		node = node.Parent
	end
	return false
end
TutorialView.liveTarget = liveTarget

local function cornerOf(target: GuiObject): number?
	local corner = target:FindFirstChildOfClass("UICorner")
	if corner == nil then
		return nil
	end
	local radius = corner.CornerRadius
	local short = math.min(target.AbsoluteSize.X, target.AbsoluteSize.Y)
	return radius.Scale * short + radius.Offset
end

function TutorialView._scale(self: any): number
	local h = self.Root.AbsoluteSize.Y
	if h <= 0 then
		h = 1080
	end
	return math.clamp(h / 1080, 0.55, 1.4)
end

function TutorialView._stepSpot(self: any, dt: number, s: number)
	local f = self.Focus
	local rects: { { number } } = {}
	local origin = self.Root.AbsolutePosition
	if f ~= nil then
		for i, target in f.Targets do
			if i > #self.RingParts then
				break
			end
			if liveTarget(target) then
				local p, z = target.AbsolutePosition - origin, target.AbsoluteSize
				table.insert(rects, { p.X, p.Y, z.X, z.Y, cornerOf(target) or 14 * s })
			end
		end
	end
	self.Rects = rects
	local live = #rects > 0
	self.Live = live
	local a = 1 - math.exp(-dt * T.SpotRate)
	self.SpotA += ((if live then 1 else 0) - self.SpotA) * a

	local W, H = self.Root.AbsoluteSize.X, self.Root.AbsoluteSize.Y
	if live then
		local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
		for _, r in rects do
			x0, y0 = math.min(x0, r[1]), math.min(y0, r[2])
			x1, y1 = math.max(x1, r[1] + r[3]), math.max(y1, r[2] + r[4])
		end
		local pad = (T.Pad + 6) * s
		local want = { x0 - pad, y0 - pad, x1 - x0 + 2 * pad, y1 - y0 + 2 * pad }
		local hole = self.Hole
		if hole == nil or self.SpotA < 0.05 then
			self.Hole = want
		else
			local g = 1 - math.exp(-dt * T.HoleRate)
			for k = 1, 4 do
				hole[k] += (want[k] - hole[k]) * g
			end
		end
	end
	local hole = self.Hole
	local showDim = live or self.SpotA > 0.02
	for _, d in self.Dims do
		d.Visible = showDim and hole ~= nil
		d.BackgroundTransparency = 1 - T.DimAlpha * self.SpotA
	end
	if hole ~= nil and showDim then
		local hx, hy, hw, hh = hole[1], hole[2], hole[3], hole[4]
		local top, bottom, left, right = self.Dims[1], self.Dims[2], self.Dims[3], self.Dims[4]
		top.Position, top.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(W, math.max(0, hy))
		bottom.Position, bottom.Size = UDim2.fromOffset(0, hy + hh), UDim2.fromOffset(W, math.max(0, H - hy - hh))
		left.Position, left.Size = UDim2.fromOffset(0, hy), UDim2.fromOffset(math.max(0, hx), hh)
		right.Position, right.Size = UDim2.fromOffset(hx + hw, hy), UDim2.fromOffset(math.max(0, W - hx - hw), hh)
	end

	-- rings
	local t = self.Clock - self.FocusAt
	local passive = f ~= nil and f.Passive == true
	local popU = clamp01(t / T.PopTime)
	local pop = 1 + 0.5 * (1 - outBack(popU)) -- 1.5 -> a dip under 1 -> 1
	local fadeIn = clamp01(t / 0.2) * self.SpotA
	local breath = 0.5 + 0.5 * math.sin(TAU * self.Clock / T.Breathe)
	local pingU = ((t % T.PingEvery) / T.PingGrow)
	for i, part in self.RingParts do
		local r = rects[i]
		local on = r ~= nil
		part.Ring.Visible, part.Halo.Visible = on, on
		part.Ping.Visible = on and not passive and pingU <= 1 and t > T.PopTime
		if on then
			local rx, ry, rw, rh, radius = r[1], r[2], r[3], r[4], r[5]
			local cx, cy = rx + rw / 2, ry + rh / 2
			local pad = (T.Pad + (if passive then 2 else 5) * breath) * s
			local function place(frame: Frame, corner: UICorner, extra: number, scale: number)
				local w = (rw + 2 * (pad + extra)) * scale
				local h = (rh + 2 * (pad + extra)) * scale
				frame.Position = UDim2.fromOffset(cx - w / 2, cy - h / 2)
				frame.Size = UDim2.fromOffset(w, h)
				corner.CornerRadius = UDim.new(0, (radius + pad + extra) * scale)
			end
			place(part.Ring, part.RingCorner, 0, pop)
			part.RingStroke.Thickness = (4.5 + 1.5 * breath) * s
			part.RingStroke.Transparency = 1 - fadeIn
			part.Flow.Offset = Vector2.new(0, 0.12 * math.sin(TAU * self.Clock / 2.4))
			part.Flow.Rotation = 90 + 14 * math.sin(TAU * self.Clock / 3.1)
			place(part.Halo, part.HaloCorner, 4 * s, pop)
			part.HaloStroke.Thickness = 12 * s
			part.HaloStroke.Transparency = 1 - (0.2 + 0.14 * breath) * fadeIn
			if part.Ping.Visible then
				local u = clamp01(pingU)
				place(part.Ping, part.PingCorner, 26 * s * outCubic(u), 1)
				part.PingStroke.Thickness = 4 * s
				part.PingStroke.Transparency = 1 - (1 - u) * 0.75 * self.SpotA
			end
		end
	end

	-- tooltip
	local tipOn = live and hole ~= nil and self.TipLabel.Text ~= ""
	self.Tip.Visible = tipOn
	if tipOn and hole ~= nil then
		local tu = clamp01((t - T.TipDelay) / T.TipPop)
		self.TipScale.Scale = s * (0.6 + 0.4 * outBack(tu))
		local bob = if passive then 0 else 7 * s * math.sin(TAU * self.Clock / T.Bob)
		local bubbleH = (self.Bubble.AbsoluteSize.Y > 0 and self.Bubble.AbsoluteSize.Y) or 44 * s
		local above = hole[2] - bubbleH - 28 * s > 8
		self.TipSide = if above then "Above" else "Below"
		local halfW = math.max(self.Bubble.AbsoluteSize.X / 2, 60 * s) + 10 * s
		local x = math.clamp(hole[1] + hole[3] / 2, halfW, math.max(halfW, W - halfW))
		if above then
			self.Tip.Position = UDim2.fromOffset(x, hole[2] - 6 * s + bob)
			self.Bubble.AnchorPoint = Vector2.new(0.5, 1)
			self.Bubble.Position = UDim2.new(0.5, 0, 0, -12)
			self.Pointer.Position = UDim2.new(0.5, 0, 0, -12)
		else
			self.Tip.Position = UDim2.fromOffset(x, hole[2] + hole[4] + 6 * s + bob)
			self.Bubble.AnchorPoint = Vector2.new(0.5, 0)
			self.Bubble.Position = UDim2.new(0.5, 0, 0, 12)
			self.Pointer.Position = UDim2.new(0.5, 0, 0, 12)
		end
		local alpha = clamp01((t - T.TipDelay) / 0.15) * self.SpotA
		self.Bubble.BackgroundTransparency = 1 - alpha
		self.Pointer.BackgroundTransparency = 1 - alpha
		self.TipLabel.TextTransparency = 1 - alpha
		for _, edge in self.TipStrokes do
			edge.Transparency = 1 - alpha
		end
	end
end

------------------------------------------------------------------------------------------------
-- Tracker motion and confetti
------------------------------------------------------------------------------------------------

function TutorialView._stepTracker(self: any, s: number)
	local tracker = self.TrackerFrame :: Frame
	self.TrackerScale.Scale = s
	local inset = 0
	pcall(function()
		inset = GuiService.TopbarInset.Max.Y
	end)
	local slide = 0
	if self.ExitAt ~= nil then
		local u = clamp01((self.Clock - self.ExitAt) / T.Exit)
		slide = -(T.TrackerW + 40) * inCubic(u)
		if u >= 1 then
			tracker.Visible = false
			self.Shown = false
		end
	else
		local u = clamp01((self.Clock - self.EnterAt) / T.Enter)
		slide = -(T.TrackerW + 40) * (1 - outBack(u))
	end
	tracker.Position = UDim2.fromOffset(18 * s + slide * s, inset + 4 * s)

	-- title punch on a change
	local tu = clamp01((self.Clock - self.TitleAt) / 0.32)
	self.TitleScale.Scale = 1 + 0.12 * math.sin(math.pi * tu)
	self.Title.Rotation = -3 + 3 * math.sin(math.pi * tu) * (1 - tu)

	local tglow = self.Clock
	for i, node in self.Nodes do
		local age = self.Clock - node.ChangedAt
		local u = clamp01(age / T.NodePop)
		if node.State == "Done" then
			node.CheckPop.Scale = if age < 0 then 0 else outBack(u)
			node.DiscPop.Scale = 1
			node.Ring.Thickness = 5
		elseif node.State == "Current" then
			node.CheckPop.Scale = 0
			node.DiscPop.Scale = 0.7 + 0.3 * outBack(u)
			local b = 0.5 + 0.5 * math.sin(TAU * tglow / T.Glow)
			node.Ring.Thickness = 5 + 1.2 * b
			for g, glow in node.Glows do
				local k = (g - 1) / 2
				glow.BackgroundTransparency = 1 - (0.42 - 0.14 * k) * (0.75 + 0.25 * b) * clamp01(age / 0.3 + 0.0001)
				local scale = 1 + 0.07 * math.sin(TAU * tglow / T.Glow + g * 0.6)
				local base = ({ 84, 108, 132 })[g]
				glow.Size = UDim2.fromOffset(base * scale, base * scale)
			end
			node.GlintV.Rotation = 12 * math.sin(TAU * tglow / 3)
			node.GlintD.Rotation = 38 + 10 * math.sin(TAU * tglow / 2.3 + 1)
			local tw = 0.5 + 0.5 * math.sin(TAU * tglow / 1.3)
			node.GlintV.BackgroundTransparency = 0.25 + 0.4 * tw
			node.GlintD.BackgroundTransparency = 0.45 + 0.4 * (1 - tw)
		else
			node.CheckPop.Scale = 0
			node.DiscPop.Scale = 1
			node.Ring.Thickness = 5
		end
	end

	-- skip confirmation times out
	if self.SkipArmedAt > -math.huge and self.Clock - self.SkipArmedAt > 3 then
		self.SkipArmedAt = -math.huge
		self.Skip.Text = "SKIP TUTORIAL"
	end

	if self.CelebrateAt ~= nil and self.ExitAt == nil and self.Clock - self.CelebrateAt >= T.CelebrateHold then
		self.ExitAt = self.Clock
	end
end

local CONFETTI = { C.Cyan, C.Pink, Color3.fromRGB(255, 220, 70), C.Green, C.White }

function TutorialView._burst(self: any)
	local s = self:_scale()
	local tracker = self.TrackerFrame :: Frame
	local origin = tracker.AbsolutePosition - self.Root.AbsolutePosition
	local cx = origin.X + (T.Node / 2 + (self.Total - 1) * T.Spacing / 2 + 4) * s
	local cy = origin.Y + 150 * s
	for i = 1, 26 do
		local angle = math.rad(self.Rng:NextNumber(-160, -20))
		local speed = self.Rng:NextNumber(380, 760) * s
		local f = make("Frame", {
			Name = "Bit" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(9 * s, 15 * s),
			BackgroundColor3 = CONFETTI[(i % #CONFETTI) + 1],
			BorderSizePixel = 0,
			ZIndex = 14,
			Parent = self.ConfettiLayer,
		})
		passThrough(f)
		table.insert(self.Bits, {
			Frame = f,
			X = cx,
			Y = cy,
			VX = math.cos(angle) * speed,
			VY = math.sin(angle) * speed,
			R = self.Rng:NextNumber(0, 360),
			VR = self.Rng:NextNumber(-540, 540),
			Born = self.Clock,
		})
	end
end

function TutorialView._stepConfetti(self: any, dt: number, s: number)
	local keep = {}
	for _, bit in self.Bits do
		local age = self.Clock - bit.Born
		if age > 1.7 then
			bit.Frame:Destroy()
		else
			bit.VY += 1100 * s * dt
			bit.VX *= math.exp(-dt * 1.2)
			bit.X += bit.VX * dt
			bit.Y += bit.VY * dt
			bit.R += bit.VR * dt
			bit.Frame.Position = UDim2.fromOffset(bit.X, bit.Y)
			bit.Frame.Rotation = bit.R
			bit.Frame.BackgroundTransparency = clamp01((age - 1.0) / 0.7)
			table.insert(keep, bit)
		end
	end
	self.Bits = keep
end

------------------------------------------------------------------------------------------------
-- Frame
------------------------------------------------------------------------------------------------

function TutorialView.Step(self: any, dt: number)
	if self.Destroyed then
		return
	end
	self.Clock += math.max(0, dt)
	local s = self:_scale()
	self:_stepSpot(dt, s)
	self:_stepTracker(s)
	self:_stepConfetti(dt, s)
end

function TutorialView.IsLive(self: any): boolean
	return self.Live == true
end

function TutorialView.HoleContains(self: any, point: Vector2): boolean
	if not self.Live then
		return false
	end
	local origin = self.Root.AbsolutePosition
	local x, y = point.X - origin.X, point.Y - origin.Y
	for _, r in self.Rects do
		if x >= r[1] and x <= r[1] + r[3] and y >= r[2] and y <= r[2] + r[4] then
			return true
		end
	end
	return false
end

function TutorialView.Inspect(self: any): { [string]: any }
	local states = {}
	for i, node in self.Nodes do
		states[i] = node.State
	end
	local hole = self.Hole
	return {
		Shown = self.Shown,
		Exiting = self.ExitAt ~= nil,
		Clock = self.Clock,
		Done = self.Done,
		States = states,
		Title = self.Title.Text,
		Caption = self.Caption.Text,
		Focus = if self.Focus ~= nil then self.Focus.Key else nil,
		Live = self.Live,
		Rects = #self.Rects,
		SpotAlpha = self.SpotA,
		Hole = if hole ~= nil then { X = hole[1], Y = hole[2], W = hole[3], H = hole[4] } else nil,
		Tooltip = if self.Tip.Visible then self.TipLabel.Text else nil,
		TipSide = self.TipSide,
		Celebrating = self.CelebrateAt ~= nil,
		Confetti = #self.Bits,
		Skip = { Visible = self.Skip.Visible, Text = self.Skip.Text },
		DisplayOrder = self.Gui.DisplayOrder,
	}
end

function TutorialView.Destroy(self: any)
	if self.Destroyed then
		return
	end
	self.Destroyed = true
	if self.SkipConn ~= nil then
		self.SkipConn:Disconnect()
	end
	self.Gui:Destroy()
end

return TutorialView
