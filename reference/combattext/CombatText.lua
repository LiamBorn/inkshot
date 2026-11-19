--!strict
--[[
	CombatText — the attacker's floating combat text, drawn with the AUTHORED template
	StarterGui.UI.CombatTextScreen (Figma "Splatoon UI" Group 317) and animated from CombatTextModel
	like the reference clip:

	* a damage number at the victim for every hit (crits bigger, in the Crit! colours), lining up to
	  the right while hits keep landing on the same victim;
	* "Crit!" (yellow) and "Kill!" (red) springing up from the hit toward the template's staircase;
	* "<victim> +100p" slamming in at the top right on every splat credited to the viewer.

	Client only: it shows what CombatFeedback (the server's hit confirmation to the attacker) and
	CombatantEliminated say and sends nothing. The template is the source of the look and layout —
	fonts, gradients, outlines (BaseThickness), label sizes, the Crit!/Kill! offsets and tilts, the
	popup's place and its "+100p" text — so editing it in Studio changes the game. It is cloned into its
	own ScreenGui (InkCombatText) just above the HUD's effects layer; labels get a fixed TextSize and
	animate through UIScale (TextScaled stops at 100 px, a UIScale over a fixed size does not). The
	static PlayerGui copy that character spawns make is switched off. Without the template there is no
	combat text (warned once).
	Owner: Group 317 import (2026-10-02).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TextService = game:GetService("TextService")

local CombatTextModel = require(script.Parent.Parent.ViewModels.CombatTextModel)
local HudTypes = require(script.Parent.Parent.HudTypes)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local Theme = require(script.Parent.Parent.Theme)

type Context = HudTypes.Context
type FrameInfo = HudTypes.FrameInfo
type Pose = CombatTextModel.Pose

local NUMBER = CombatTextModel.Number
local DESIGN_W, DESIGN_H = 1920, 1080
local TEMPLATE_FOLDER = "UI"
local TEMPLATE_NAME = "CombatTextScreen"
local GUI_NAME = "InkCombatText"
local MAX_NUMBERS = 16
local MAX_WORDS = 6
local MAX_TEXT_SIZE = 100 -- the engine's TextSize cap; bigger text is the cap under a UIScale
local POOL_SIZE = 12
local LIFT = Vector3.new(0, NUMBER.Lift, 0)
local EDGE = 24 -- px a word's rest point keeps from the screen edge before it flies to the other side
local UNKNOWN_LIFT = Vector2.new(0, -90) -- design px above the crosshair when a hit has no position

type ProtoKind = "Number" | "CritNumber" | "Crit" | "Kill"

type StrokeEntry = { Stroke: UIStroke, Base: number }

type Proto = {
	Label: TextLabel, -- detached copy of the template label, cloned per item
	Height: number, -- design px line height to draw at (crit numbers are bigger)
	LineHeight: number, -- the template label's design line height (stroke widths are relative to it)
	Rest: Vector2, -- design px from the damage number (the words' staircase)
	Rotation: number,
	Text: string,
	Free: { TextLabel },
}

type Item = {
	Kind: ProtoKind,
	Label: TextLabel,
	Scale: UIScale,
	Strokes: { StrokeEntry },
	Height: number,
	LineHeight: number,
	StartedAt: number,
	BumpAt: number,
	Amount: number,
	VictimId: number,
	Slot: number,
	SlotOffset: Vector2, -- design px of the number's slot in its victim's row
	World: Vector3?, -- nil = no hit position: drawn above the crosshair
	Anchor: Vector2?, -- words: gui px they launch from (resolved on the first frame drawn)
	Side: number, -- words: +1 right, -1 left, 0 = not resolved yet
	PreferredSide: number,
	Rest: Vector2,
	Rotation: number,
}

type PopupLabel = {
	Label: TextLabel,
	Scale: UIScale,
	Strokes: { StrokeEntry },
	Rest: UDim2,
	Height: number,
	Pivot: number, -- 0 = keep the text's left edge in place while scaling, 0.5 = its centre
	TextWidth: number, -- px at UIScale 1
	Measured: boolean,
}

type Popup = {
	Section: GuiObject,
	Name: PopupLabel,
	Points: PopupLabel,
	PointsText: string,
	StartedAt: number,
	Active: boolean,
}

type View = {
	Gui: ScreenGui,
	World: Frame,
	Protos: { [ProtoKind]: Proto },
	Popup: Popup?,
}

export type Inspection = {
	Built: boolean,
	Visible: boolean,
	Numbers: { string },
	CritNumbers: number,
	Words: { string },
	Popup: { Visible: boolean, Name: string, Points: string },
}

export type CombatText = {
	OnHit: (self: CombatText, payload: NetTypes.CombatFeedback, now: number) -> (),
	OnSplat: (self: CombatText, victimName: string, now: number) -> (),
	SetVisible: (self: CombatText, visible: boolean) -> (),
	Clear: (self: CombatText) -> (),
	Inspect: (self: CombatText) -> Inspection,
	Step: (self: CombatText, frame: FrameInfo) -> (),
	Destroy: (self: CombatText) -> (),
	_ctx: Context,
	_template: () -> ScreenGui?,
	_view: View?,
	_warned: boolean,
	_guard: RBXScriptConnection?,
	_items: { Item },
	_rows: CombatTextModel.Rows,
	_lastCritAt: number,
	_lastCritSide: number,
	_visible: boolean,
}

local CombatTextModule = {}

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
	local overlay = ctx.Layers.Overlay.Parent
	return if overlay ~= nil then overlay.Parent else nil
end

local function guiChild(parent: Instance?, name: string): GuiObject?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

local function textChild(parent: Instance?, name: string): TextLabel?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("TextLabel") then found else nil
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

local function strokesOf(label: TextLabel): { StrokeEntry }
	local strokes: { StrokeEntry } = {}
	for _, descendant in label:GetDescendants() do
		if descendant:IsA("UIStroke") then
			local base = descendant:GetAttribute("BaseThickness")
			table.insert(strokes, { Stroke = descendant, Base = if type(base) == "number" then base else descendant.Thickness })
		end
	end
	return strokes
end

-- Design size of a section frame (the template sizes sections in scale of the 1920x1080 screen).
local function sectionSize(section: GuiObject): Vector2
	return Vector2.new(section.Size.X.Scale * DESIGN_W, section.Size.Y.Scale * DESIGN_H)
end

-- A template label's centre inside its section, design px.
local function labelCentre(label: GuiObject, size: Vector2): Vector2
	local anchor = label.AnchorPoint
	local width, height = label.Size.X.Scale * size.X, label.Size.Y.Scale * size.Y
	return Vector2.new(
		label.Position.X.Scale * size.X + label.Position.X.Offset + (0.5 - anchor.X) * width,
		label.Position.Y.Scale * size.Y + label.Position.Y.Offset + (0.5 - anchor.Y) * height
	)
end

local function stripSizing(label: TextLabel)
	label.TextScaled = false
	for _, child in label:GetChildren() do
		if child:IsA("UITextSizeConstraint") then
			child:Destroy()
		end
	end
end

local function makeProto(label: TextLabel, size: Vector2, origin: Vector2): Proto
	local copy = label:Clone()
	stripSizing(copy)
	copy.TextWrapped = false
	copy.AnchorPoint = Vector2.new(0.5, 0.5)
	copy.Rotation = 0
	copy.TextXAlignment = Enum.TextXAlignment.Center
	copy.TextYAlignment = Enum.TextYAlignment.Center
	copy.Visible = false
	uiScale(copy, "Pop")
	local height = math.max(1, label.Size.Y.Scale * size.Y)
	return {
		Label = copy,
		Height = height,
		LineHeight = height,
		Rest = labelCentre(label, size) - origin,
		Rotation = label.Rotation,
		Text = label.Text,
		Free = {},
	}
end

-- Give `target` the text colours of `from` (its colour and gradient), keeping its own outline.
local function restyle(target: TextLabel, from: TextLabel)
	target.TextColor3 = from.TextColor3
	for _, child in target:GetChildren() do
		if child:IsA("UIGradient") then
			child:Destroy()
		end
	end
	local gradient = from:FindFirstChildOfClass("UIGradient")
	if gradient ~= nil then
		gradient:Clone().Parent = target
	end
end

local function popupLabel(label: TextLabel, sectionHeight: number, pivot: number): PopupLabel
	stripSizing(label) -- fixed size + UIScale: the slam goes past the 100 px TextScaled cap
	label.TextWrapped = false -- a long name runs out of its box instead of wrapping
	return {
		Label = label,
		Scale = uiScale(label, "Pop"),
		Strokes = strokesOf(label),
		Rest = label.Position,
		Height = math.max(1, label.Size.Y.Scale * sectionHeight),
		Pivot = pivot,
		TextWidth = 0,
		Measured = false,
	}
end

local function buildPopup(section: GuiObject?): Popup?
	local name = textChild(section, "PlayerName")
	local points = textChild(section, "Points")
	if section == nil or name == nil or points == nil then
		return nil
	end
	local height = sectionSize(section).Y
	section.Visible = false
	return {
		Section = section,
		Name = popupLabel(name, height, 0),
		Points = popupLabel(points, height, 0.5),
		PointsText = points.Text,
		StartedAt = -math.huge,
		Active = false,
	}
end

local function build(template: ScreenGui, host: Instance?): View?
	local gui = template:Clone()
	gui.Name = GUI_NAME
	gui.Enabled = false
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = Theme.DisplayOrder.Fx + 1
	for _, descendant in gui:GetDescendants() do
		if descendant:IsA("BaseScript") then
			descendant:Destroy() -- the template's stroke scaler: this widget sizes every stroke itself
		end
	end
	local screen = gui:FindFirstChild("Screen")
	local hit = guiChild(screen, "HitText")
	local damage = textChild(hit, "Damage")
	if screen == nil or hit == nil or damage == nil then
		gui:Destroy()
		return nil
	end
	local size = sectionSize(hit)
	local origin = labelCentre(damage, size)
	local protos: { [ProtoKind]: Proto } = {}
	protos.Number = makeProto(damage, size, origin)
	local critNumber = makeProto(damage, size, origin)
	critNumber.Height *= NUMBER.CritScale
	protos.CritNumber = critNumber
	local critLabel = textChild(hit, "Crit")
	if critLabel ~= nil then
		protos.Crit = makeProto(critLabel, size, origin)
		restyle(critNumber.Label, critLabel)
	end
	local killLabel = textChild(hit, "Kill")
	if killLabel ~= nil then
		protos.Kill = makeProto(killLabel, size, origin)
	end
	hit:Destroy() -- its labels live on as the prototypes

	local world = Instance.new("Frame")
	world.Name = "World"
	world.BackgroundTransparency = 1
	world.Size = UDim2.fromScale(1, 1)
	world.ZIndex = 1
	world.Parent = screen

	local view: View = {
		Gui = gui,
		World = world,
		Protos = protos,
		Popup = buildPopup(guiChild(screen, "PointsPopup")),
	}
	gui.Parent = host
	return view
end

local function ensureView(self: CombatText): View?
	if self._view ~= nil then
		return self._view
	end
	local template = self._template()
	if template == nil then
		if not self._warned then
			self._warned = true
			warn(string.format("[UIController] CombatText: no StarterGui.%s.%s template; combat text is off", TEMPLATE_FOLDER, TEMPLATE_NAME))
		end
		return nil
	end
	local ok, built = pcall(build, template, hostOf(self._ctx))
	if not ok or built == nil then
		if not self._warned then
			self._warned = true
			warn("[UIController] CombatText: the template could not be used: " .. tostring(built))
		end
		return nil
	end
	self._view = built
	return built
end

------------------------------------------------------------------------------------------------
-- Items
------------------------------------------------------------------------------------------------

local function isNumber(item: Item): boolean
	return item.Kind == "Number" or item.Kind == "CritNumber"
end

local function acquire(view: View, kind: ProtoKind): (TextLabel?, Proto?)
	local proto = view.Protos[kind]
	if proto == nil then
		return nil, nil
	end
	local label = table.remove(proto.Free)
	if label == nil then
		label = proto.Label:Clone()
	end
	local found = label :: TextLabel
	found.Visible = false
	found.Parent = view.World
	return found, proto
end

local function release(view: View, item: Item)
	local label = item.Label
	label.Visible = false
	local proto = view.Protos[item.Kind]
	if proto ~= nil and #proto.Free < POOL_SIZE then
		label.Parent = nil
		table.insert(proto.Free, label)
	else
		label:Destroy()
	end
end

local function newItem(kind: ProtoKind, label: TextLabel, proto: Proto, now: number): Item
	return {
		Kind = kind,
		Label = label,
		Scale = uiScale(label, "Pop"),
		Strokes = strokesOf(label),
		Height = proto.Height,
		LineHeight = proto.LineHeight,
		StartedAt = now,
		BumpAt = -math.huge,
		Amount = 0,
		VictimId = 0,
		Slot = 0,
		SlotOffset = Vector2.zero,
		World = nil,
		Anchor = nil,
		Side = 0,
		PreferredSide = 1,
		Rest = proto.Rest,
		Rotation = proto.Rotation,
	}
end

-- Keeps at most `limit` items of one family (numbers or words), dropping the oldest.
local function trim(self: CombatText, view: View, numbers: boolean, limit: number)
	local count = 0
	for _, item in self._items do
		if isNumber(item) == numbers then
			count += 1
		end
	end
	local index = 1
	while count > limit and index <= #self._items do
		local item = self._items[index]
		if isNumber(item) == numbers then
			release(view, item)
			table.remove(self._items, index)
			count -= 1
		else
			index += 1
		end
	end
end

local function spawnNumber(self: CombatText, view: View, crit: boolean, victimId: number, world: Vector3?, amount: number, now: number): Item?
	local kind: ProtoKind = if crit then "CritNumber" else "Number"
	local label, proto = acquire(view, kind)
	if label == nil or proto == nil then
		return nil
	end
	local text = CombatTextModel.amountText(amount)
	label.Text = text
	local item = newItem(kind, label, proto, now)
	item.Amount = amount
	item.VictimId = victimId
	item.World = world
	local slot, x = self._rows:Place(victimId, now, CombatTextModel.textWidth(text, proto.Height))
	item.Slot = slot
	item.SlotOffset = CombatTextModel.slotOffset(slot, x)
	-- the row came round: a number still in this slot from its last pass makes room
	for index = #self._items, 1, -1 do
		local other = self._items[index]
		if isNumber(other) and other.VictimId == victimId and other.Slot == item.Slot then
			release(view, other)
			table.remove(self._items, index)
		end
	end
	table.insert(self._items, item)
	trim(self, view, true, MAX_NUMBERS)
	return item
end

local function spawnWord(self: CombatText, view: View, kind: ProtoKind, number: Item, now: number)
	local label, proto = acquire(view, kind)
	if label == nil or proto == nil then
		return
	end
	label.Text = proto.Text
	local item = newItem(kind, label, proto, now)
	item.VictimId = number.VictimId
	item.World = number.World
	item.SlotOffset = number.SlotOffset
	if kind == "Crit" then
		item.PreferredSide = CombatTextModel.critSide(self._lastCritAt, self._lastCritSide, now)
		self._lastCritAt = now
		self._lastCritSide = item.PreferredSide
	end
	table.insert(self._items, item)
	trim(self, view, false, MAX_WORDS)
end

------------------------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------------------------

local function factorOf(view: View): number
	local size = view.Gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return 1
	end
	return math.min(size.X / DESIGN_W, size.Y / DESIGN_H)
end

-- World point -> px in the World layer (nil when behind the camera or off screen).
local function project(camera: Camera?, world: Vector3, origin: Vector2): Vector2?
	if camera == nil then
		return nil
	end
	local screen, onScreen = camera:WorldToScreenPoint(world)
	if not onScreen or screen.Z <= 0 then
		return nil
	end
	return Vector2.new(screen.X - origin.X, screen.Y - origin.Y)
end

-- Where an item's row sits this frame: its victim's head (or above the crosshair without a position).
local function baseOf(view: View, item: Item, camera: Camera?, factor: number): Vector2?
	local base: Vector2?
	if item.World ~= nil then
		base = project(camera, item.World :: Vector3, view.World.AbsolutePosition)
	else
		base = view.World.AbsoluteSize / 2 + UNKNOWN_LIFT * factor
	end
	if base == nil then
		return nil
	end
	return (base :: Vector2) + item.SlotOffset * factor
end

-- Fixed TextSize for `height` design px (capped at the engine's 100) and the UIScale that makes up the rest.
local function sizing(height: number, factor: number): (number, number)
	local px = math.max(height * factor, 1)
	local textSize = math.clamp(math.floor(px), 1, MAX_TEXT_SIZE)
	return textSize, px / textSize
end

local function setStrokes(strokes: { StrokeEntry }, textSize: number, lineHeight: number)
	for _, entry in strokes do
		entry.Stroke.Thickness = math.max(entry.Base * textSize / lineHeight, 0.75)
	end
end

local function setFade(label: TextLabel, strokes: { StrokeEntry }, alpha: number)
	local transparency = 1 - math.clamp(alpha, 0, 1)
	label.TextTransparency = transparency
	for _, entry in strokes do
		entry.Stroke.Transparency = transparency
	end
end

local function draw(item: Item, at: Vector2, pose: Pose, factor: number)
	local label = item.Label
	local textSize, comp = sizing(item.Height, factor)
	if label.TextSize ~= textSize then
		label.TextSize = textSize
		label.Size = UDim2.fromOffset(textSize * 12, textSize)
		setStrokes(item.Strokes, textSize, item.LineHeight)
	end
	item.Scale.Scale = comp * math.max(pose.Scale, 0.001)
	label.Position = UDim2.fromOffset(at.X, at.Y)
	label.Rotation = pose.Rotation
	setFade(label, item.Strokes, pose.Alpha)
	label.Visible = true
end

-- The side a word flies to: its preferred one unless that would leave the screen.
local function resolveSide(item: Item, anchor: Vector2, width: number, factor: number): number
	local preferred = item.PreferredSide
	local target = anchor.X + item.Rest.X * preferred * factor
	if target > width - EDGE or target < EDGE then
		local other = anchor.X - item.Rest.X * preferred * factor
		if other <= width - EDGE and other >= EDGE then
			return -preferred
		end
	end
	return preferred
end

local function stepItems(self: CombatText, view: View, frame: FrameInfo, factor: number): boolean
	local any = false
	local width = view.World.AbsoluteSize.X
	for index = #self._items, 1, -1 do
		local item = self._items[index]
		local age = frame.Now - item.StartedAt
		local pose: Pose
		if isNumber(item) then
			pose = CombatTextModel.numberPose(age, frame.Now - item.BumpAt)
		else
			pose = CombatTextModel.wordPose(item.Kind :: any, age, item.Rest, if item.Side ~= 0 then item.Side else item.PreferredSide, item.Rotation)
		end
		if pose.Done then
			release(view, item)
			table.remove(self._items, index)
			continue
		end
		local anchor: Vector2?
		if isNumber(item) then
			anchor = baseOf(view, item, frame.Camera, factor)
		else
			if item.Anchor == nil then
				local base = baseOf(view, item, frame.Camera, factor)
				if base ~= nil then
					item.Anchor = base
					item.Side = resolveSide(item, base :: Vector2, width, factor)
					pose = CombatTextModel.wordPose(item.Kind :: any, age, item.Rest, item.Side, item.Rotation)
				end
			end
			anchor = item.Anchor
		end
		if anchor == nil then
			item.Label.Visible = false
			continue
		end
		draw(item, (anchor :: Vector2) + pose.Offset * factor, pose, factor)
		any = true
	end
	return any
end

local function measure(entry: PopupLabel)
	local label = entry.Label
	if label.Font ~= Enum.Font.Unknown then
		entry.TextWidth = TextService:GetTextSize(label.Text, label.TextSize, label.Font, Vector2.new(100000, 100000)).X
	else
		entry.TextWidth = label.TextBounds.X / math.max(entry.Scale.Scale, 0.001)
	end
	entry.Measured = true
end

-- x of the text's pivot relative to the label's Position, at UIScale `scale` (px).
local function pivotX(entry: PopupLabel, boxWidth: number, scale: number): number
	local label = entry.Label
	local anchor = label.AnchorPoint.X
	local text = entry.TextWidth
	local left: number
	if label.TextXAlignment == Enum.TextXAlignment.Left then
		left = -anchor * boxWidth * scale
	elseif label.TextXAlignment == Enum.TextXAlignment.Right then
		left = (1 - anchor) * boxWidth * scale - text * scale
	else
		left = (0.5 - anchor) * boxWidth * scale - text * scale / 2
	end
	return left + entry.Pivot * text * scale
end

local function drawPopupLabel(popup: Popup, entry: PopupLabel, animScale: number, alpha: number, factor: number)
	local label = entry.Label
	local textSize, comp = sizing(entry.Height, factor)
	if label.TextSize ~= textSize or not entry.Measured then
		label.TextSize = textSize
		setStrokes(entry.Strokes, textSize, entry.Height)
		measure(entry)
	end
	local scale = comp * math.max(animScale, 0.001)
	entry.Scale.Scale = scale
	-- scale about the pivot (the name's left edge, the points' centre), not the anchor
	local boxWidth = popup.Section.AbsoluteSize.X * label.Size.X.Scale + label.Size.X.Offset
	local shift = pivotX(entry, boxWidth, comp) - pivotX(entry, boxWidth, scale)
	label.Position = entry.Rest + UDim2.fromOffset(shift, 0)
	label.Visible = animScale > 0.01
	setFade(label, entry.Strokes, alpha)
end

local function stepPopup(view: View, frame: FrameInfo, factor: number): boolean
	local popup = view.Popup
	if popup == nil or not popup.Active then
		return false
	end
	local pose = CombatTextModel.popupPose(frame.Now - popup.StartedAt)
	if pose.Done then
		popup.Active = false
		popup.Section.Visible = false
		return false
	end
	popup.Section.Visible = true
	drawPopupLabel(popup, popup.Name, pose.NameScale, pose.Alpha, factor)
	drawPopupLabel(popup, popup.Points, pose.PointsScale, pose.Alpha, factor)
	return true
end

------------------------------------------------------------------------------------------------
-- Object
------------------------------------------------------------------------------------------------

-- `template` returns the authored ScreenGui (default StarterGui.UI.CombatTextScreen; specs inject one).
function CombatTextModule.new(ctx: Context, template: (() -> ScreenGui?)?): CombatText
	local self: CombatText = {
		OnHit = CombatTextModule.OnHit,
		OnSplat = CombatTextModule.OnSplat,
		SetVisible = function(self: CombatText, visible: boolean)
			self._visible = visible
			local view = self._view
			if view ~= nil and not visible then
				view.Gui.Enabled = false
			end
		end,
		Clear = CombatTextModule.Clear,
		Inspect = CombatTextModule.Inspect,
		Step = CombatTextModule.Step,
		Destroy = function(self: CombatText)
			if self._guard ~= nil then
				self._guard:Disconnect()
				self._guard = nil
			end
			local view = self._view
			if view ~= nil then
				view.Gui:Destroy()
				for _, proto in view.Protos do
					for _, label in proto.Free do
						label:Destroy()
					end
					proto.Label:Destroy()
				end
				self._view = nil
			end
			table.clear(self._items)
		end,
		_ctx = ctx,
		_template = template or defaultTemplate,
		_view = nil,
		_warned = false,
		_guard = guardCopies(hostOf(ctx)),
		_items = {},
		_rows = CombatTextModel.newRows(),
		_lastCritAt = -math.huge,
		_lastCritSide = -1,
		_visible = true,
	}
	return self
end

-- A confirmed hit by the viewer (CombatFeedback): number, plus Crit! / Kill! words.
function CombatTextModule.OnHit(self: CombatText, payload: NetTypes.CombatFeedback, now: number)
	local amount = payload.Amount
	if payload.Blocked or type(amount) ~= "number" or not (amount > 0) then
		return -- an immune target: the crosshair's tick and sound say it
	end
	local view = ensureView(self)
	if view == nil then
		return
	end
	local crit = CombatTextModel.isCrit(amount, payload.Blocked)
	local victimId = payload.VictimId
	local position = payload.Position
	local world: Vector3? = if typeof(position) == "Vector3" and position ~= Vector3.zero then position + LIFT else nil
	-- pellets that land together add into the victim's last number
	local last: Item? = nil
	for _, item in self._items do
		if item.Kind == "Number" and item.VictimId == victimId and (last == nil or item.StartedAt > (last :: Item).StartedAt) then
			last = item
		end
	end
	local number: Item?
	if not crit and last ~= nil and CombatTextModel.merges(last.StartedAt, now) then
		local merged = last :: Item
		merged.Amount += amount
		merged.BumpAt = now
		merged.Label.Text = CombatTextModel.amountText(merged.Amount)
		number = merged
	else
		number = spawnNumber(self, view, crit, victimId, world, amount, now)
	end
	if number == nil then
		return
	end
	if crit then
		spawnWord(self, view, "Crit", number :: Item, now)
	end
	if payload.Killed then
		spawnWord(self, view, "Kill", number :: Item, now)
	end
end

-- A splat credited to the viewer (CombatantEliminated): "<victim> +100p" slams in.
function CombatTextModule.OnSplat(self: CombatText, victimName: string, now: number)
	local view = ensureView(self)
	local popup = if view ~= nil then view.Popup else nil
	if popup == nil then
		return
	end
	popup.Name.Label.Text = victimName
	popup.Points.Label.Text = popup.PointsText
	popup.Name.Measured = false
	popup.Points.Measured = false
	popup.StartedAt = now
	popup.Active = true
end

function CombatTextModule.Clear(self: CombatText)
	local view = self._view
	if view ~= nil then
		for _, item in self._items do
			release(view, item)
		end
		local popup = view.Popup
		if popup ~= nil then
			popup.Active = false
			popup.Section.Visible = false
		end
		view.Gui.Enabled = false
	end
	table.clear(self._items)
	self._rows:Reset()
	self._lastCritAt = -math.huge
end

function CombatTextModule.Step(self: CombatText, frame: FrameInfo)
	local view = self._view
	if view == nil then
		return
	end
	local factor = factorOf(view)
	local items = stepItems(self, view, frame, factor)
	local popup = stepPopup(view, frame, factor)
	view.Gui.Enabled = self._visible and (items or popup)
end

function CombatTextModule.Inspect(self: CombatText): Inspection
	local view = self._view
	local numbers: { string } = {}
	local words: { string } = {}
	local crits = 0
	for _, item in self._items do
		if isNumber(item) then
			table.insert(numbers, item.Label.Text)
			if item.Kind == "CritNumber" then
				crits += 1
			end
		else
			table.insert(words, item.Label.Text)
		end
	end
	local popup = if view ~= nil then view.Popup else nil
	return {
		Built = view ~= nil,
		Visible = view ~= nil and view.Gui.Enabled,
		Numbers = numbers,
		CritNumbers = crits,
		Words = words,
		Popup = {
			Visible = popup ~= nil and popup.Active,
			Name = if popup ~= nil then popup.Name.Label.Text else "",
			Points = if popup ~= nil then popup.Points.Label.Text else "",
		},
	}
end

return CombatTextModule
