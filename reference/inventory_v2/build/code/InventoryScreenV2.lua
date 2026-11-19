--!strict
--[[
	InventoryController.InventoryScreenV2 — the binder of the Figma Inventory (797:159), live since 2026-10-14
	(reference/inventory_v2/PLAN.md; template built by reference/inventory_v2/build/template_v2.lua). Same API as the
	temp frame's binder (InventoryScreenV1), so InventoryController is unchanged; InventoryScreen picks this one when
	the screen has Board.Popup.

	  InventoryScreenV2.bind(gui, actions) -> Binder   Actions = { Back, Open(itemId, n), Use(itemId, slot?), Seen(itemId) }
	  binder:SetState(state)     items (NEW first, crates by value, consumables), counts, NEW, boost timers, Busy
	  binder:PlayEntrance(now?)  heading Panel, crate Splat, title / line Stamp, ✖ Stamp, slots Dot wave
	                             0.14 + 0.035 (col + row), counts Stamp +0.16, NEW Dot +0.12 (the InkSplat kit, 1/4 speed)
	  binder:Step(dt)            every frame while shown
	  binder:OpenCard(id) / :CloseCard() / :IsCardOpen() / :CardItem()
	                             the pop-up (RIVALS Backpack flow): the card grows from the slot to the middle over a dim;
	                             Contents / VIEW swaps it for Your Odds (crates) or What it does (consumables) on a
	                             spring; ✖ there goes back to the card, ✖ on the card (or the dim) closes it. CloseCard
	                             steps back the same way (Esc / gamepad B).
	  binder:Throw(id) -> s      a crate open was accepted: the crate leaps out, the card shakes and dries
	  binder:Feedback(kind, id, text?)   "OpenRefused" / "UseRefused" (shake + notice) / "Used" (ACTIVE! / REROLLED!)
	  binder:PunchCount(id) / :Reset() / :GetDefault() / :Inspect() / :Destroy() / :SetTab() / :CycleTab() (no tabs)
	Use buttons (the user's rule): x1 / x5 / x10, the last one is your max when you own fewer than 10, x5 only when it
	isn't your max (InventoryModel.useCounts); the row re-centres. Every Use turns grey while an opening runs.
	Phone mode: on screens under PhoneHeight px, Backpack gets UIScale 1.3 and Popup 1.8 (taps >= 44 px).
	The party bar (Board.SideBar) is on stand-by: never shown or wired here.
	Runtime instances carry the attribute InventoryRuntime and live only in the PlayerGui clone.
]]

local GuiService = game:GetService("GuiService")

local Client = script.Parent.Parent.Parent

local UiFx = require(Client.UI.UiFx)
local InkSplat = require(Client.UI.InkSplat)
local CrateModels = require(Client.Crates.CrateModels)
local WeaponModels = require(Client.Controllers.LobbyController.WeaponModels)

local InventoryModel = require(script.Parent.InventoryModel)
local Motion = require(script.Parent.Motion)

type Item = InventoryModel.Item
type State = InventoryModel.State
type Pose = Motion.Pose

export type Actions = {
	Back: () -> (),
	Open: (itemId: string, count: number) -> (),
	Use: (itemId: string, slot: number?) -> (),
	Seen: (itemId: string) -> (),
}

local InventoryScreenV2 = {}

InventoryScreenV2.RuntimeAttribute = "InventoryRuntime"
InventoryScreenV2.SendTimeout = 4
InventoryScreenV2.PhoneHeight = 500 -- screen px: shorter screens get phone mode
InventoryScreenV2.PhoneScale = table.freeze({ Backpack = 1.3, Popup = 1.8 })
InventoryScreenV2.UseButtons = table.freeze({ "Use1Btn", "Use5Btn", "Use10Btn" })

local RUNTIME = InventoryScreenV2.RuntimeAttribute
local WHITE = Color3.new(1, 1, 1)
local YELLOW = Color3.fromRGB(255, 226, 64)
local LIME = Color3.fromRGB(198, 255, 61)
local NOTICE = Color3.fromRGB(255, 160, 160)
local CW, CH = 600, 400 -- the card (design px)
local S = InventoryModel.Slots
local OL = InventoryModel.OddsList
local VIEW_DIR = Vector3.new(0.62, 0.52, -1).Unit
local REST = Motion.Rest
local SLIDE_DELAY, SLIDE_TIME = 0.18, 0.28 -- a used-up slot dries, then the ones after it slide over

------------------------------------------------------------------------------------------------
-- Instance helpers
------------------------------------------------------------------------------------------------

local function find(root: Instance?, path: string): Instance?
	local current = root
	for part in string.gmatch(path, "[^%.]+") do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(part)
	end
	return current
end
local function guiAt(root: Instance?, path: string): GuiObject?
	local found = find(root, path)
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end
local function need(root: Instance?, path: string): GuiObject
	local found = guiAt(root, path)
	if found == nil then
		error("InventoryScreenV2: the template has no " .. path, 3)
	end
	return found :: GuiObject
end
local function labelAt(root: Instance?, path: string): TextLabel?
	local found = if path == "" then root else find(root, path)
	if found == nil then
		return nil
	end
	if found:IsA("TextLabel") then
		return found
	end
	local text = found:FindFirstChild("Text")
	return if text ~= nil and text:IsA("TextLabel") then text else nil
end
local function setText(label: TextLabel?, text: string)
	if label ~= nil and label.Text ~= text then
		UiFx.SetText(label, text)
	end
end
local function setColor(label: TextLabel?, color: Color3)
	if label ~= nil and label.TextColor3 ~= color then
		label.TextColor3 = color
	end
end
local function setVisible(object: GuiObject?, visible: boolean)
	if object ~= nil and object.Visible ~= visible then
		object.Visible = visible
	end
end
local function setScale(scale: UIScale?, value: number)
	if scale ~= nil then
		local v = math.max(value, 0.001)
		if math.abs(scale.Scale - v) > 1e-4 then
			scale.Scale = v
		end
	end
end
local function setPosition(object: GuiObject?, position: UDim2)
	if object ~= nil and object.Position ~= position then
		object.Position = position
	end
end
local function setRotation(object: GuiObject?, degrees: number)
	if object ~= nil and math.abs(object.Rotation - degrees) > 1e-3 then
		object.Rotation = degrees
	end
end
local function mark(instance: Instance): Instance
	instance:SetAttribute(RUNTIME, true)
	return instance
end
local function poseOf(object: GuiObject?): UIScale?
	if object == nil then
		return nil
	end
	local existing = object:FindFirstChild("Pose")
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = "Pose"
	mark(scale)
	scale.Parent = object
	return scale
end
local function clearRuntime(holder: Instance?)
	if holder == nil then
		return
	end
	for _, child in holder:GetChildren() do
		if child:GetAttribute(RUNTIME) == true or child.Name == WeaponModels.IconName then
			child:Destroy()
		end
	end
end
local function safeCall(callback: any, ...: any)
	if type(callback) ~= "function" then
		return
	end
	local ok, err = pcall(callback, ...)
	if not ok then
		warn("[InventoryScreenV2] action failed: " .. tostring(err))
	end
end
-- a pose: scale + rotation (on top of a base rotation) + visible while its alpha is up (the kit's alpha reaches 1
-- within 0.16 s, so Visible stands in for it, as in the temp frame's binder)
local function apply(object: GuiObject?, scale: UIScale?, pose: Pose, baseRotation: number?, extraScale: number?)
	if object == nil then
		return
	end
	setScale(scale, pose.Scale * (extraScale or 1))
	setRotation(object, (baseRotation or 0) + pose.Rotation)
	setVisible(object, pose.Alpha > 0.05)
end

-- Group fade (the closing card): every see-through property under root, driven by one alpha.
type FadeEntry = { Instance: Instance, Prop: string, Base: number }
local FADE_PROPS: { [string]: { string } } = {
	Frame = { "BackgroundTransparency" },
	ScrollingFrame = { "BackgroundTransparency" },
	ImageLabel = { "BackgroundTransparency", "ImageTransparency" },
	ImageButton = { "BackgroundTransparency", "ImageTransparency" },
	TextLabel = { "BackgroundTransparency", "TextTransparency" },
	ViewportFrame = { "BackgroundTransparency", "ImageTransparency" },
	UIStroke = { "Transparency" },
}
local function captureFade(root: Instance): { FadeEntry }
	local out: { FadeEntry } = {}
	local function add(instance: Instance)
		local props = FADE_PROPS[instance.ClassName]
		if props == nil then
			return
		end
		for _, prop in props do
			local value = (instance :: any)[prop]
			if type(value) == "number" and value < 1 then
				table.insert(out, { Instance = instance, Prop = prop, Base = value })
			end
		end
	end
	add(root)
	for _, d in root:GetDescendants() do
		add(d)
	end
	return out
end
local function applyFade(entries: { FadeEntry }, alpha: number)
	local a = math.clamp(alpha, 0, 1)
	for _, e in entries do
		if e.Instance.Parent ~= nil then
			(e.Instance :: any)[e.Prop] = 1 - (1 - e.Base) * a
		end
	end
end
local function restoreFade(entries: { FadeEntry }?)
	if entries == nil then
		return
	end
	for _, e in entries do
		if e.Instance.Parent ~= nil then
			(e.Instance :: any)[e.Prop] = e.Base
		end
	end
end

-- The Figma face of a Base button (Face > OuterLine, Glow, Main, InnerLine, Shine): its original look, so a state
-- (grey busy, rarity) can be swapped in and back.
type FaceLook = { Main: Frame?, Gradient: UIGradient?, Glow: ImageLabel?, Inner: ImageLabel?, Shine: ImageLabel?, Base: { Color: ColorSequence?, Glow: string, Inner: string, Shine: string } }
local function faceLook(face: Instance?): FaceLook
	local main = find(face, "Main")
	local gradient = if main ~= nil then main:FindFirstChildOfClass("UIGradient") else nil
	local glow, inner, shine = find(face, "Glow"), find(face, "InnerLine"), find(face, "Shine")
	local function img(o: Instance?): ImageLabel?
		return if o ~= nil and o:IsA("ImageLabel") then o else nil
	end
	local look: FaceLook = {
		Main = if main ~= nil and main:IsA("Frame") then main else nil,
		Gradient = gradient,
		Glow = img(glow),
		Inner = img(inner),
		Shine = img(shine),
		Base = { Color = if gradient ~= nil then gradient.Color else nil, Glow = "", Inner = "", Shine = "" },
	}
	look.Base.Glow = if look.Glow ~= nil then look.Glow.Image else ""
	look.Base.Inner = if look.Inner ~= nil then look.Inner.Image else ""
	look.Base.Shine = if look.Shine ~= nil then look.Shine.Image else ""
	return look
end
local function paintFace(look: FaceLook, face: any?)
	if face == nil then
		if look.Gradient ~= nil and look.Base.Color ~= nil and look.Gradient.Color ~= look.Base.Color then
			look.Gradient.Color = look.Base.Color
		end
		if look.Glow ~= nil then look.Glow.Image = look.Base.Glow end
		if look.Inner ~= nil then look.Inner.Image = look.Base.Inner end
		if look.Shine ~= nil then look.Shine.Image = look.Base.Shine end
		return
	end
	if look.Gradient ~= nil then
		look.Gradient.Color = ColorSequence.new(face.Top, face.Bottom)
	end
	if look.Glow ~= nil then look.Glow.Image = face.Glow end
	if look.Inner ~= nil then look.Inner.Image = face.Inner end
	if look.Shine ~= nil then look.Shine.Image = face.Shine end
end

------------------------------------------------------------------------------------------------
-- Records
------------------------------------------------------------------------------------------------

type ButtonRec = {
	Name: string,
	Button: GuiButton,
	Handle: any,
	Face: GuiObject?,
	FacePose: UIScale?,
	Look: FaceLook,
	Caption: TextLabel?,
	Label: TextLabel?,
	Count: number,
	Hot: boolean,
	PressAt: number?,
	ShakeAt: number?,
	Grey: boolean,
}

type SlotRec = {
	Id: string,
	Item: Item,
	Index: number,
	Button: GuiButton,
	Handle: any,
	Body: GuiObject,
	BodyPose: UIScale?,
	Ring: GuiObject?,
	Icon: GuiObject?,
	IconPose: UIScale?,
	IconBase: UDim2,
	NameLabel: TextLabel?,
	Count: GuiObject?,
	CountPose: UIScale?,
	CountLabel: TextLabel?,
	New: GuiObject?,
	NewPose: UIScale?,
	Timer: GuiObject?,
	TimerPose: UIScale?,
	TimerLabel: TextLabel?,
	Delay: number,
	Hot: boolean,
	HoverFrom: number?,
	LeaveAt: number?,
	LeaveFrom: number,
	PressAt: number?,
	PunchAt: number?,
	SeenAt: number?,
	TimerAt: number?,
	GoneAt: number?,
	Born: number?, -- landed outside an entrance (an item added while shown)
	MoveFrom: UDim2?, -- sliding to its new cell after a slot before it ran out
	MoveAt: number?,
	Connections: { any },
}

type RowRec = { Frame: GuiObject, Pose: UIScale?, Index: number, Base: UDim2 }

type Card = {
	Id: string,
	Item: Item,
	View: string, -- "Card" | "Odds" | "Details"
	At: number,
	From: UDim2,
	ViewAt: number,
	PrevView: string?,
	Back: boolean,
	CloseAt: number?,
	ThrowAt: number?,
	UsedAt: number?,
	Fade: { FadeEntry }?,
	Rows: { RowRec },
	RowsBuilt: boolean,
	Counts: { number },
	Notice: { Text: string, Until: number }?,
}

type Burst = { Image: ImageLabel, At: number, Size: UDim2 }
type PendingSpray = { At: number, Top: boolean, Object: GuiObject, Color: Color3, Spec: any }

local Binder = {}
Binder.__index = Binder

local function buttonRec(self: any, button: GuiButton, onActivated: (rec: ButtonRec) -> ()): ButtonRec
	local face = guiAt(button, "Face")
	local rec: ButtonRec = {
		Name = button.Name,
		Button = button,
		Handle = UiFx.Button(button),
		Face = face,
		FacePose = poseOf(face),
		Look = faceLook(face),
		Caption = labelAt(face, "Caption"),
		Label = labelAt(face, "Label"),
		Count = 0,
		Hot = false,
		PressAt = nil,
		ShakeAt = nil,
		Grey = false,
	}
	table.insert(self._connections, rec.Handle.Activated:Connect(function()
		onActivated(rec)
	end))
	table.insert(self._connections, rec.Handle.StateChanged:Connect(function(visual: string)
		rec.Hot = visual == "Hot" or visual == "Pressed"
	end))
	return rec
end

------------------------------------------------------------------------------------------------
-- Bind
------------------------------------------------------------------------------------------------

function InventoryScreenV2.bind(screenGui: ScreenGui, actions: Actions): any
	local root = need(screenGui, "Screen")
	local board = need(root, "Board")
	local backpack = need(board, "Backpack")
	local grid = need(backpack, "Grid")
	assert(grid:IsA("ScrollingFrame"), "InventoryScreenV2: Backpack.Grid must be a ScrollingFrame")
	local popup = need(board, "Popup")
	local card = need(popup, "Card")
	local templates = need(root, "Templates")
	local self: any = setmetatable({}, Binder)
	self.Gui = screenGui
	self._actions = actions
	self._connections = {} :: { RBXScriptConnection }
	self._t = 0
	self._state = {} :: State
	self._items = {} :: { Item }
	self._byId = {} :: { [string]: Item }
	self._order = {} :: { string }
	self._slots = {} :: { [string]: SlotRec }
	self._dying = {} :: { SlotRec }
	self._wells = {} :: { { Frame: GuiObject, Index: number } }
	self._nowBase = os.time()
	self._nowAt = 0
	self._busy = false
	self._sending = nil :: { Kind: string, At: number, Button: ButtonRec? }?
	self._enterAt = nil :: number?
	self._card = nil :: Card?
	self._bursts = {} :: { Burst }
	self._pending = {} :: { PendingSpray }
	self._models = {} :: { [string]: Model | false }
	self._phone = false
	self._destroyed = false

	local P: any = {}
	self._p = P
	P.Root, P.Board, P.Backpack, P.Grid, P.Popup, P.Card = root, board, backpack, grid, popup, card
	P.BackpackPhone = backpack:FindFirstChild("Phone") :: UIScale?
	P.PopupPhone = popup:FindFirstChild("Phone") :: UIScale?
	P.CardPose = poseOf(card)
	P.Dim = guiAt(board, "PopupDim")
	P.SideBar = guiAt(board, "SideBar")
	P.Heading = guiAt(backpack, "Heading")
	P.HeadingPose = poseOf(P.Heading)
	P.HeadingIcon = guiAt(P.Heading, "Icon")
	P.HeadingIconPose = poseOf(P.HeadingIcon)
	P.HeadingTitle = guiAt(P.Heading, "Title")
	P.HeadingTitlePose = poseOf(P.HeadingTitle)
	P.HeadingDesc = guiAt(P.Heading, "Description")
	P.HeadingDescPose = poseOf(P.HeadingDesc)
	P.Templates = { Slot = need(templates, "Slot"), Well = need(templates, "Well"), Row = need(templates, "OddsRow") }
	P.Clip = need(card, "Clip")
	local cardView, oddsView, detailsView = need(P.Clip, "CardView"), need(P.Clip, "OddsView"), need(P.Clip, "DetailsView")
	P.Views = { Card = cardView, Odds = oddsView, Details = detailsView }
	P.CardTitle = labelAt(cardView, "Title")
	P.CardTitlePose = poseOf(guiAt(cardView, "Title"))
	P.CardIcon = guiAt(cardView, "Icon")
	P.CardIconPose = poseOf(P.CardIcon)
	P.CardIconBase = if P.CardIcon ~= nil then P.CardIcon.Position else UDim2.fromScale(0.5, 0.5)
	P.CardCount = guiAt(cardView, "Count")
	P.CardCountPose = poseOf(P.CardCount)
	P.CardCountLabel = labelAt(cardView, "Count")
	P.Stamp = guiAt(cardView, "Stamp")
	P.StampPose = poseOf(P.Stamp)
	P.StampText = labelAt(cardView, "Stamp")
	P.Notice = labelAt(cardView, "Notice")
	P.OddsTitlePose = poseOf(guiAt(oddsView, "Title"))
	P.List = need(oddsView, "List")
	assert(P.List:IsA("ScrollingFrame"), "InventoryScreenV2: OddsView.List must be a ScrollingFrame")
	P.Fine = labelAt(P.List, "Fineprint")
	P.Track = guiAt(oddsView, "ScrollTrack")
	P.Thumb = guiAt(oddsView, "ScrollThumb")
	P.DetailsTitle = labelAt(detailsView, "Title")
	P.DetailsTitlePose = poseOf(guiAt(detailsView, "Title"))
	P.Body = labelAt(detailsView, "Body")
	P.BodyPose = poseOf(guiAt(detailsView, "Body"))
	P.Status = guiAt(detailsView, "Status")
	P.StatusPose = poseOf(P.Status)
	P.StatusFill = guiAt(P.Status, "Fill")
	P.StatusLabel = labelAt(P.Status, "Label")
	P.StatusBg = if P.Status ~= nil then P.Status.BackgroundTransparency else 0.92

	-- ink: droplets over the slots and dim (under the card), and over the card
	self._inkLow = InkSplat.layer(board, "InventoryInk", 55)
	self._inkTop = InkSplat.layer(board, "InventoryInkTop", 70)
	mark(self._inkLow)
	mark(self._inkTop)
	self._sprayLow = InkSplat.Spray.new(self._inkLow)
	self._sprayTop = InkSplat.Spray.new(self._inkTop)

	-- the big ✖ (BACK): closes an open card first
	local closeMain = find(backpack, "CloseBtn")
	if closeMain ~= nil and closeMain:IsA("GuiButton") then
		self._back = buttonRec(self, closeMain, function(r: ButtonRec)
			r.PressAt = self._t
			if self._card ~= nil then
				self:_closeCard()
			else
				safeCall(self._actions.Back)
			end
		end)
	end
	-- each view's ✖: Odds / Details go back to the card, the card's closes
	self._closes = {}
	for name, view in P.Views do
		local button = find(view, "CloseBtn")
		if button ~= nil and button:IsA("GuiButton") then
			self._closes[name] = buttonRec(self, button, function(r: ButtonRec)
				r.PressAt = self._t
				self:CloseCard()
			end)
		end
	end
	-- Contents / Details VIEW
	local contents = find(cardView, "ContentsBtn")
	if contents ~= nil and contents:IsA("GuiButton") then
		self._contents = buttonRec(self, contents, function(r: ButtonRec)
			r.PressAt = self._t
			self:_view()
		end)
		setText(self._contents.Label, "View")
	end
	-- Use x1 / x5 / x-max
	self._uses = {} :: { ButtonRec }
	for _, name in InventoryScreenV2.UseButtons do
		local button = find(cardView, name)
		if button ~= nil and button:IsA("GuiButton") then
			table.insert(self._uses, buttonRec(self, button, function(r: ButtonRec)
				self:_pressUse(r)
			end))
		end
	end
	if P.Dim ~= nil then
		table.insert(self._connections, P.Dim.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				self:_closeCard()
			end
		end))
	end
	table.insert(self._connections, P.List:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		self:_placeThumb()
	end))
	table.insert(self._connections, screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_applyPhone()
	end))

	setVisible(popup, false)
	setVisible(P.Dim, false)
	setVisible(P.Stamp, false)
	setVisible(P.Notice, false)
	setVisible(P.SideBar, false) -- party: stand-by
	for _, view in P.Views do
		setVisible(view, false)
	end
	self:_applyPhone()
	self:SetState({})
	return self
end

------------------------------------------------------------------------------------------------
-- Clock, phone mode, ink
------------------------------------------------------------------------------------------------

function Binder.Clock(self: any): number
	return self._t
end
function Binder._now(self: any): number
	return self._nowBase + (self._t - self._nowAt)
end
function Binder._shown(self: any): boolean
	return self.Gui.Enabled and self.Gui.Parent ~= nil
end
function Binder._stageK(self: any): number
	local y = self._p.Board.AbsoluteSize.Y
	return if y > 1 then y / 1080 else 1
end
function Binder._applyPhone(self: any)
	local P = self._p
	local h = self.Gui.AbsoluteSize.Y
	local phone = h > 1 and h < InventoryScreenV2.PhoneHeight
	self._phone = phone
	setScale(P.BackpackPhone, if phone then InventoryScreenV2.PhoneScale.Backpack else 1)
	setScale(P.PopupPhone, if phone then InventoryScreenV2.PhoneScale.Popup else 1)
end

function Binder._burst(self: any, layer: GuiObject, object: GuiObject, size: number, color: Color3, art: number)
	if object.Parent == nil then
		return
	end
	local k = self:_stageK()
	local centre = object.AbsolutePosition + object.AbsoluteSize / 2 - layer.AbsolutePosition
	local image = Instance.new("ImageLabel")
	image.Name = "InkBurst"
	mark(image)
	image.BackgroundTransparency = 1
	image.Image = InkSplat.Art.Splats[math.clamp(art, 1, #InkSplat.Art.Splats)]
	image.ImageColor3 = color
	image.ImageTransparency = 1
	image.ScaleType = Enum.ScaleType.Fit
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromOffset(centre.X, centre.Y)
	local s = UDim2.fromOffset(size * k, size * k)
	image.Size = s
	image.Active = false
	image.ZIndex = 0
	image.Parent = layer
	table.insert(self._bursts, { Image = image, At = self._t, Size = s })
end
function Binder._spray(self: any, delay: number, top: boolean, object: GuiObject, color: Color3, spec: any)
	table.insert(self._pending, { At = self._t + delay, Top = top, Object = object, Color = color, Spec = spec })
end
function Binder._stepInk(self: any, t: number)
	for i = #self._pending, 1, -1 do
		local item: PendingSpray = self._pending[i]
		if t >= item.At then
			table.remove(self._pending, i)
			local layer = if item.Top then self._inkTop else self._inkLow
			local spray = if item.Top then self._sprayTop else self._sprayLow
			if item.Object.Parent ~= nil then
				local centre = item.Object.AbsolutePosition + item.Object.AbsoluteSize / 2 - layer.AbsolutePosition
				spray:Launch(t, centre, item.Spec.Radius * self:_stageK(), item.Color, { Count = item.Spec.Count, Size = item.Spec.Size })
			end
		end
	end
	self._sprayLow:Step(t)
	self._sprayTop:Step(t)
	for i = #self._bursts, 1, -1 do
		local burst: Burst = self._bursts[i]
		local age = t - burst.At
		if age >= Motion.burstEnd() or burst.Image.Parent == nil then
			burst.Image:Destroy()
			table.remove(self._bursts, i)
		else
			local pose = Motion.burst(age)
			local s = burst.Size
			burst.Image.Size = UDim2.fromOffset(s.X.Offset * pose.Scale, s.Y.Offset * pose.Scale)
			burst.Image.ImageTransparency = 1 - pose.Alpha
		end
	end
end

------------------------------------------------------------------------------------------------
-- Icons: crate pictures (InventoryModel.CrateIcons, else the live crate model), consumable pictures
------------------------------------------------------------------------------------------------

function Binder._crateModel(self: any, crateId: string): Model?
	local cached = self._models[crateId]
	if cached == false then
		return nil
	elseif cached ~= nil then
		return cached
	end
	local ok, crate = pcall(CrateModels.build, crateId, CrateModels.BaseSize)
	if ok and crate ~= nil and crate.Model ~= nil then
		self._models[crateId] = crate.Model
		return crate.Model
	end
	self._models[crateId] = false
	return nil
end
function Binder._icon(self: any, holder: GuiObject?, item: Item)
	if holder == nil then
		return
	end
	clearRuntime(holder)
	local image = if item.Kind == "Crate" then (InventoryModel.CrateIcons :: any)[item.Id] else item.Icon
	if holder:IsA("ImageLabel") or holder:IsA("ImageButton") then
		(holder :: any).Image = if type(image) == "string" then image else ""
		;(holder :: any).ScaleType = Enum.ScaleType.Fit
	end
	if type(image) == "string" and image ~= "" or item.Kind ~= "Crate" then
		return
	end
	local source = self:_crateModel(item.Id)
	if source == nil then
		return
	end
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "CrateIcon"
	mark(viewport)
	viewport.BackgroundTransparency = 1
	viewport.BorderSizePixel = 0
	viewport.AnchorPoint = Vector2.new(0.5, 0.5)
	viewport.Position = UDim2.fromScale(0.5, 0.5)
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.ZIndex = holder.ZIndex
	viewport.Ambient = Color3.fromRGB(150, 146, 162)
	viewport.LightColor = Color3.fromRGB(255, 250, 240)
	viewport.LightDirection = Vector3.new(-0.55, -1, 0.65)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local copy = source:Clone()
	copy:PivotTo(CFrame.identity)
	copy.Parent = viewport
	local box, size = copy:GetBoundingBox()
	local distance = WeaponModels.fitDistance(size.Magnitude / 2, camera.FieldOfView, 1.5, 0.08)
	camera.CFrame = CFrame.lookAt(box.Position + VIEW_DIR * distance, box.Position)
	viewport.Parent = holder
end

------------------------------------------------------------------------------------------------
-- Slots
------------------------------------------------------------------------------------------------

local function countText(n: number): string
	return "x" .. tostring(math.max(0, math.floor(n)))
end

function Binder._cellBox(_self: any, index: number, contentH: number): (UDim2, UDim2)
	local cx, cy = InventoryModel.slotCentre(index)
	return UDim2.fromScale(cx / S.GridW, cy / contentH), UDim2.fromScale(S.W / S.GridW, S.H / contentH)
end

function Binder._makeSlot(self: any, item: Item, index: number): SlotRec
	local P = self._p
	local button = (P.Templates.Slot :: GuiObject):Clone() :: any
	button.Name = "Slot_" .. item.Id
	mark(button)
	button.Visible = true
	local body = need(button, "Body")
	local icon = guiAt(body, "Icon")
	local rec: SlotRec = {
		Id = item.Id,
		Item = item,
		Index = index,
		Button = button,
		Handle = nil,
		Body = body,
		BodyPose = poseOf(body),
		Ring = guiAt(body, "Ring"),
		Icon = icon,
		IconPose = poseOf(icon),
		IconBase = if icon ~= nil then icon.Position else UDim2.fromScale(0.5, 0.5),
		NameLabel = labelAt(body, "ItemName"),
		Count = guiAt(body, "Count"),
		CountPose = poseOf(guiAt(body, "Count")),
		CountLabel = labelAt(body, "Count"),
		New = guiAt(body, "New"),
		NewPose = poseOf(guiAt(body, "New")),
		Timer = guiAt(body, "Timer"),
		TimerPose = poseOf(guiAt(body, "Timer")),
		TimerLabel = labelAt(body, "Timer.Text"),
		Delay = 0,
		Hot = false,
		HoverFrom = nil,
		LeaveAt = nil,
		LeaveFrom = 0,
		PressAt = nil,
		PunchAt = nil,
		SeenAt = nil,
		TimerAt = nil,
		GoneAt = nil,
		Born = nil,
		MoveFrom = nil,
		MoveAt = nil,
		Connections = {},
	}
	local hit = button:FindFirstChild("UiFxHitArea")
	if hit ~= nil then
		hit:Destroy() -- UiFx makes its own for this copy
	end
	setText(rec.NameLabel, item.Label)
	setText(rec.CountLabel, countText(item.Count))
	setVisible(rec.Ring, false)
	setVisible(rec.New, false)
	setVisible(rec.Timer, false)
	button.Parent = P.Grid
	self:_icon(icon, item)
	rec.Handle = UiFx.Button(button)
	table.insert(rec.Connections, rec.Handle.Activated:Connect(function()
		self:_pick(rec)
	end))
	table.insert(rec.Connections, rec.Handle.StateChanged:Connect(function(visual: string)
		local hot = visual == "Hot" or visual == "Pressed"
		if hot and not rec.Hot then
			rec.HoverFrom = self._t
			rec.LeaveAt = nil
		elseif not hot and rec.Hot then
			rec.LeaveFrom = if rec.HoverFrom ~= nil then Motion.hoverIn(self._t - rec.HoverFrom) else 0
			rec.LeaveAt = self._t
			rec.HoverFrom = nil
		end
		rec.Hot = hot
	end))
	return rec
end

function Binder._dropSlot(_self: any, rec: SlotRec)
	for _, c in rec.Connections do
		c:Disconnect()
	end
	table.clear(rec.Connections)
	rec.Button:Destroy()
end

-- (Re)lays the slots and wells out for the current order; called when the item set changes.
function Binder._layout(self: any, animated: boolean)
	local P = self._p
	local n = #self._order
	local contentH = InventoryModel.gridHeight(n)
	local grid = P.Grid :: ScrollingFrame
	local parentH = if P.Grid.Size.Y.Scale > 0 then S.GridH / P.Grid.Size.Y.Scale else 409
	grid.CanvasSize = UDim2.fromScale(0, contentH / parentH) -- CanvasSize scale is of the Grid's parent (Backpack)
	local scrolls = contentH > S.GridH + 0.5 -- more than two rows: the bar shows, else none
	grid.ScrollingEnabled = scrolls
	grid.ScrollBarThickness = if scrolls then 6 else 0
	for index, id in self._order do
		local rec = self._slots[id]
		if rec ~= nil then
			local pos, size = self:_cellBox(index, contentH)
			if animated and rec.Index ~= index and rec.Born == nil then
				rec.MoveFrom = rec.Button.Position
				rec.MoveAt = self._t + SLIDE_DELAY
			else
				rec.MoveFrom = nil
				rec.MoveAt = nil
			end
			rec.Index = index
			rec.Button.Position = pos
			rec.Button.Size = size
			rec.Button.LayoutOrder = index
		end
	end
	for _, well in self._wells do
		well.Frame:Destroy()
	end
	table.clear(self._wells)
	for k = 1, InventoryModel.wellCount(n) do
		local index = n + k
		local frame = (P.Templates.Well :: GuiObject):Clone()
		frame.Name = "Well" .. k
		mark(frame)
		frame.Visible = true
		local cx, cy = InventoryModel.slotCentre(index)
		frame.Position = UDim2.fromScale((cx - 5.5) / S.GridW, (cy + 6) / contentH) -- the card part of the slot
		frame.Size = UDim2.fromScale(102 / S.GridW, 102 / contentH)
		frame.ZIndex = 0
		frame.Parent = grid
		poseOf(frame)
		table.insert(self._wells, { Frame = frame, Index = index })
	end
	self._contentH = contentH
	self._animatedLayout = animated
end

function Binder._stepSlot(self: any, rec: SlotRec, t: number)
	local E = self._enterAt
	local col, row = InventoryModel.slotCell(rec.Index)
	local base: Pose = REST
	if rec.GoneAt ~= nil then
		local d = Motion.gridDry(t - rec.GoneAt)
		base = { Scale = d.Scale, Rotation = 0, Alpha = d.Alpha }
	elseif E ~= nil then
		base = Motion.land(t - E - Motion.tileDelay(col, row), "Dot", if (col + row) % 2 == 1 then -1 else 1)
	elseif rec.Born ~= nil then
		base = Motion.land((t - rec.Born) * 2, "Dot", 1)
	end
	local h = if rec.HoverFrom ~= nil then Motion.hoverIn(t - rec.HoverFrom)
		elseif rec.LeaveAt ~= nil then Motion.hoverOut(t - rec.LeaveAt, rec.LeaveFrom)
		else 0
	local press = if rec.PressAt ~= nil then Motion.press(t - rec.PressAt) else 1
	apply(rec.Body, rec.BodyPose, base, 0, (1 + Motion.Hover.Scale * h) * press)
	if rec.MoveFrom ~= nil and rec.MoveAt ~= nil then
		local target = self:_cellBox(rec.Index, self._contentH or S.GridH)
		local u = Motion.outCubic(math.clamp((t - rec.MoveAt) / SLIDE_TIME, 0, 1))
		rec.Button.Position = rec.MoveFrom:Lerp(target, u)
		if u >= 1 then
			rec.MoveFrom = nil
			rec.MoveAt = nil
		end
	end
	setPosition(rec.Body, UDim2.fromScale(0.5, 0.5 - Motion.Hover.Lift * math.min(1, h) / S.H))
	setVisible(rec.Ring, rec.Hot)
	setColor(rec.NameLabel, if rec.Hot then YELLOW else WHITE)
	-- icon: bob / tilt while hovered, punch after a count change
	local bob, tilt = 0, 0
	if h > 0.001 then
		bob, tilt = Motion.iconHover(t - (rec.HoverFrom or rec.LeaveAt or t), h)
	end
	local punch = if rec.PunchAt ~= nil then Motion.iconPunch(t - rec.PunchAt) else 1
	if rec.Icon ~= nil then
		setScale(rec.IconPose, (1 + Motion.Hover.IconScale * math.min(1, h)) * punch)
		setRotation(rec.Icon, tilt)
		setPosition(rec.Icon, rec.IconBase + UDim2.fromScale(0, -bob / S.H))
	end
	-- count: stamps in after the slot, punches on change
	local countPose: Pose = REST
	if E ~= nil then
		countPose = Motion.land(t - E - Motion.tileDelay(col, row) - Motion.Entrance.Count, "Stamp", 1)
	end
	local cp = if rec.PunchAt ~= nil then Motion.countPunch(t - rec.PunchAt) else 1
	apply(rec.Count, rec.CountPose, countPose, 0, cp)
	-- a running boost's timer, else NEW until seen
	local item = rec.Item
	local left = InventoryModel.boostLeft(item, self._state.Boosts, self:_now())
	if left > 0 then
		if rec.TimerAt == nil then
			rec.TimerAt = t
		end
		setText(rec.TimerLabel, InventoryModel.clock(left))
		local tl = if E ~= nil then Motion.land(t - E - Motion.tileDelay(col, row) - Motion.Entrance.Count, "Stamp", 1) else Motion.land((t - rec.TimerAt) * 2, "Stamp", 1)
		apply(rec.Timer, rec.TimerPose, tl, 0)
		setVisible(rec.New, false)
	else
		rec.TimerAt = nil
		setVisible(rec.Timer, false)
		local seen = rec.SeenAt
		if item.New and (seen == nil or t - seen < 0.25) then
			local nl: Pose = REST
			if E ~= nil then
				nl = Motion.land(t - E - Motion.tileDelay(col, row) - Motion.Entrance.Count - Motion.Entrance.New, "Dot", 1)
			end
			local gone = if seen ~= nil then Motion.seenScale(t - seen) else 1
			local since = t - (E or 0)
			apply(rec.New, rec.NewPose, { Scale = nl.Scale * gone, Rotation = nl.Rotation + Motion.newWobble(since), Alpha = nl.Alpha * gone }, -12)
		else
			setVisible(rec.New, false)
		end
	end
end

function Binder._stepSlots(self: any, t: number)
	for _, id in self._order do
		local rec = self._slots[id]
		if rec ~= nil then
			self:_stepSlot(rec, t)
		end
	end
	for i = #self._dying, 1, -1 do
		local rec = self._dying[i]
		if rec.GoneAt == nil or t - rec.GoneAt >= Motion.gridDryEnd() then
			self:_dropSlot(rec)
			table.remove(self._dying, i)
		else
			self:_stepSlot(rec, t)
		end
	end
	local E = self._enterAt
	for _, well in self._wells do
		local col, row = InventoryModel.slotCell(well.Index)
		local pose = if E ~= nil then Motion.land(t - E - Motion.wellDelay(col, row), "Dot", 1) else REST
		apply(well.Frame, well.Frame:FindFirstChild("Pose") :: UIScale?, pose, 0)
	end
end

------------------------------------------------------------------------------------------------
-- State
------------------------------------------------------------------------------------------------

function Binder.SetState(self: any, state: State)
	local s: State = if type(state) == "table" then state else {}
	self._state = s
	self._nowBase = if type(s.Now) == "number" then s.Now else os.time()
	self._nowAt = self._t
	self._busy = s.Busy == true
	local items = InventoryModel.items(s)
	self._items = items
	local byId: { [string]: Item } = {}
	local order: { string } = {}
	for _, item in items do
		byId[item.Id] = item
		table.insert(order, item.Id)
	end
	self._byId = byId
	local changed = #order ~= #self._order
	if not changed then
		for i, id in order do
			if self._order[i] ~= id then
				changed = true
				break
			end
		end
	end
	local shown = self:_shown()
	-- gone: dry out (shown) or drop at once
	for id, rec in self._slots do
		if byId[id] == nil then
			self._slots[id] = nil
			if shown and self._enterAt == nil then
				rec.GoneAt = self._t
				table.insert(self._dying, rec)
			else
				self:_dropSlot(rec)
			end
		end
	end
	for index, item in items do
		local rec = self._slots[item.Id]
		if rec == nil then
			rec = self:_makeSlot(item, index)
			if shown and self._enterAt == nil and #self._order > 0 then
				rec.Born = self._t
			end
			self._slots[item.Id] = rec
		else
			if rec.Item.Count ~= item.Count then
				setText(rec.CountLabel, countText(item.Count))
			end
			rec.Item = item
		end
	end
	self._order = order
	if changed or self._contentH == nil then
		self:_layout(shown)
	end
	local c = self._card
	if c ~= nil then
		local item = byId[c.Id]
		if item ~= nil then
			c.Item = item
		else
			local copy = table.clone(c.Item)
			copy.Count = 0
			c.Item = copy
		end
		self:_fillCard(false)
	end
	self:_applyUses()
	self:_stepSlots(self._t)
end

function Binder.PlayEntrance(self: any, now: number?)
	self:_closeNow()
	self._enterAt = if type(now) == "number" then now else self._t
	for _, rec in self._dying do
		self:_dropSlot(rec)
	end
	table.clear(self._dying)
	for _, rec in self._slots do
		rec.Born = nil
		rec.PressAt = nil
	end
	local grid = self._p.Grid :: ScrollingFrame
	grid.CanvasPosition = Vector2.zero
	self:_stepFrame(self._t)
	self:_stepSlots(self._t)
end

------------------------------------------------------------------------------------------------
-- The pop-up card
------------------------------------------------------------------------------------------------

function Binder._pick(self: any, rec: SlotRec)
	if self._card ~= nil or rec.Button.Parent == nil or rec.GoneAt ~= nil then
		return
	end
	rec.PressAt = self._t
	self:_burst(self._inkLow, rec.Button, Motion.Bursts.Tile.Size * 0.7, rec.Item.Look.Top, Motion.Bursts.Tile.Art)
	self:_spray(Motion.Sprays.Tile.Delay, false, rec.Button, rec.Item.Look.Top, { Count = 6, Radius = 80, Size = { 8, 16 } })
	self:_openCard(rec.Id, rec, self._t + Motion.Card.Lead)
end

function Binder.OpenCard(self: any, itemId: string): boolean
	return self:_openCard(itemId, self._slots[itemId], self._t)
end

function Binder._openCard(self: any, itemId: string, from: SlotRec?, at: number): boolean
	local item = self._byId[itemId]
	if item == nil then
		return false
	end
	if self._card ~= nil then
		self:_closeNow()
	end
	local P = self._p
	local fromPos = UDim2.fromScale(0.5, 0.5)
	if from ~= nil and from.Button.Parent ~= nil then
		local pa, ps = P.Popup.AbsolutePosition, P.Popup.AbsoluteSize
		if ps.X > 1 and ps.Y > 1 then
			local c = from.Button.AbsolutePosition + from.Button.AbsoluteSize / 2
			fromPos = UDim2.fromScale((c.X - pa.X) / ps.X, (c.Y - pa.Y) / ps.Y)
		end
		from.SeenAt = from.SeenAt or at
	end
	local card: Card = {
		Id = itemId,
		Item = item,
		View = "Card",
		At = at,
		From = fromPos,
		ViewAt = at,
		PrevView = nil,
		Back = false,
		CloseAt = nil,
		ThrowAt = nil,
		UsedAt = nil,
		Fade = nil,
		Rows = {},
		RowsBuilt = false,
		Counts = {},
		Notice = nil,
	}
	self._card = card
	for name, view in P.Views do
		setVisible(view, name == "Card")
		setPosition(view, UDim2.fromScale(0.5, 0.5))
	end
	self:_fillCard(true)
	setVisible(P.Stamp, false)
	setVisible(P.Popup, true)
	setVisible(P.Card, false)
	if P.Dim ~= nil then
		P.Dim.BackgroundTransparency = 1
		setVisible(P.Dim, true)
	end
	if GuiService.SelectedObject ~= nil and self._contents ~= nil then
		pcall(UiFx.Select, self._contents.Button)
	end
	self:_applyUses()
	safeCall(self._actions.Seen, itemId)
	return true
end

-- The card's texts, picture, buttons (fresh = a new card).
function Binder._fillCard(self: any, fresh: boolean)
	local c = self._card
	if c == nil then
		return
	end
	local P = self._p
	local item = c.Item
	local have = item.Count
	setText(P.CardTitle, item.Name)
	setText(P.CardCountLabel, countText(have))
	if fresh then
		self:_icon(P.CardIcon, item)
		setText(self._contents and self._contents.Caption, if item.Kind == "Crate" then "Contents" else "Details")
	end
	-- the Use buttons: x1 / x5 / x-max (frozen while a press is out or the crate is thrown)
	if c.ThrowAt == nil and (self._sending == nil or fresh) then
		c.Counts = InventoryModel.useCounts(item, have)
	end
	local shownButtons = 1 + #c.Counts
	local total = shownButtons * 120 + (shownButtons - 1) * 16
	local x0 = 300 - total / 2 + 60
	if self._contents ~= nil then
		self._contents.Button.Position = UDim2.fromScale(x0 / CW, 332 / CH)
	end
	for i, rec in self._uses do
		local n = c.Counts[i]
		setVisible(rec.Button, n ~= nil)
		if n ~= nil then
			rec.Count = n
			rec.Button.Position = UDim2.fromScale((x0 + 136 * i) / CW, 332 / CH)
			setText(rec.Caption, "Use")
			setText(rec.Label, countText(n))
		end
	end
	-- the details view's texts
	setText(P.Body, item.Desc or "")
	self:_refreshStatus()
end

function Binder._refreshStatus(self: any)
	local c = self._card
	local P = self._p
	if c == nil then
		return
	end
	local status = InventoryModel.boostStatus(c.Item, self._state.Boosts, self:_now())
	setVisible(P.Status, status ~= nil)
	if status ~= nil then
		setText(P.StatusLabel, status.Text)
		if P.StatusFill ~= nil then
			local f = math.clamp(status.Fill, 0, 1)
			setVisible(P.StatusFill, f > 0)
			P.StatusFill.Size = UDim2.fromScale(math.max(f, 0.08), 1)
			P.StatusFill.Position = UDim2.fromScale(math.max(f, 0.08) / 2, 0.5)
		end
	end
end

-- Use faces: grey while an opening runs, a request is out, or the card is leaving.
function Binder._applyUses(self: any)
	local c = self._card
	local grey = self._busy or self._sending ~= nil or (c ~= nil and (c.ThrowAt ~= nil or c.CloseAt ~= nil))
	for _, rec in self._uses do
		if rec.Grey ~= grey then
			rec.Grey = grey
			paintFace(rec.Look, if grey then InventoryModel.Faces.Grey else nil)
			UiFx.Button(rec.Button, {
				Sound = if grey then UiFx.Sounds.Error else UiFx.Sounds.Click,
				DripSound = if grey then false else UiFx.Sounds.Drip,
			})
		end
	end
end

function Binder._view(self: any)
	local c = self._card
	if c == nil or c.CloseAt ~= nil or c.View ~= "Card" then
		return
	end
	c.PrevView = c.View
	c.View = if c.Item.Kind == "Crate" then "Odds" else "Details"
	c.ViewAt = self._t + 0.08
	c.Back = false
	if c.View == "Odds" and not c.RowsBuilt then
		self:_buildRows(c)
	end
	setVisible(self._p.Views[c.View], true)
	if c.View == "Odds" then
		(self._p.List :: ScrollingFrame).CanvasPosition = Vector2.zero
	end
end

function Binder._backToCard(self: any)
	local c = self._card
	if c == nil or c.View == "Card" then
		return
	end
	c.PrevView = c.View
	c.View = "Card"
	c.ViewAt = self._t + 0.08
	c.Back = true
	setVisible(self._p.Views.Card, true)
end

function Binder._buildRows(self: any, c: Card)
	local P = self._p
	local list = P.List :: ScrollingFrame
	local rows = InventoryModel.oddsList(c.Id, self._state.OwnedSkins)
	local contentH = InventoryModel.oddsHeight(#rows)
	local viewH = CH -- CanvasSize scale is of the List's parent (OddsView, 600 x 400)
	list.CanvasSize = UDim2.fromScale(0, contentH / viewH)
	for index, data in rows do
		local frame = (P.Templates.Row :: GuiObject):Clone()
		frame.Name = "Row_" .. (data.SkinId or tostring(index))
		mark(frame)
		frame.Visible = true
		local cy = (index - 1) * OL.Pitch + OL.RowH / 2
		local base = UDim2.fromScale((OL.RowW / 2) / OL.Width, cy / contentH)
		frame.Position = base
		frame.Size = UDim2.fromScale(OL.RowW / OL.Width, OL.RowH / contentH)
		local face = InventoryModel.faceOf(data.Tier)
		paintFace(faceLook(find(frame, "Thumb.Back")), face)
		local name = labelAt(frame, "Info.WeaponName")
		setText(name, data.Name)
		if name ~= nil then
			local g = name:FindFirstChildOfClass("UIGradient")
			if g ~= nil then
				local light = data.Color:Lerp(WHITE, 0.45)
				g.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, light),
					ColorSequenceKeypoint.new(0.5, data.Color),
					ColorSequenceKeypoint.new(1, light),
				})
				g.Rotation = 0
			end
		end
		local highlight = find(frame, "Info.Highlight")
		if highlight ~= nil and highlight:IsA("ImageLabel") then
			highlight.ImageColor3 = data.Color
		end
		setText(labelAt(frame, "Info.Description"), data.Description)
		setText(labelAt(frame, "Info.Chance"), data.Pct)
		setVisible(guiAt(frame, "Info.Owned"), data.Owned)
		frame.Parent = list
		local icon = guiAt(frame, "Thumb.Icon")
		if icon ~= nil then
			pcall(WeaponModels.icon, icon, data.ItemId, data.SkinId)
			local made = icon:FindFirstChild(WeaponModels.IconName)
			if made ~= nil then
				mark(made)
			end
		end
		table.insert(c.Rows, { Frame = frame, Pose = poseOf(frame), Index = index, Base = base })
	end
	if P.Fine ~= nil then
		setText(P.Fine, InventoryModel.finePrint(c.Id))
		local top = #rows * OL.Pitch + OL.FineGap
		P.Fine.Position = UDim2.fromScale(265 / OL.Width, (top + OL.FineH / 2) / contentH)
		P.Fine.Size = UDim2.fromScale(530 / OL.Width, OL.FineH / contentH)
	end
	c.RowsBuilt = true
	self:_placeThumb()
end

function Binder._placeThumb(self: any)
	local P = self._p
	local list = P.List :: ScrollingFrame
	local thumb, track = P.Thumb, P.Track
	if thumb == nil or track == nil then
		return
	end
	local visible = list.AbsoluteSize.Y
	local content = list.AbsoluteCanvasSize.Y
	local scrollable = content > visible + 1
	setVisible(thumb, scrollable)
	setVisible(track, scrollable)
	if not scrollable then
		return
	end
	local trackH = track.Size.Y.Scale
	local frac = math.clamp(visible / content, 0.15, 1)
	local thumbH = trackH * frac
	local u = math.clamp(list.CanvasPosition.Y / math.max(1, content - visible), 0, 1)
	local top = track.Position.Y.Scale - trackH / 2
	thumb.Size = UDim2.fromScale(track.Size.X.Scale, thumbH)
	thumb.Position = UDim2.fromScale(track.Position.X.Scale, top + thumbH / 2 + (trackH - thumbH) * u)
end

function Binder._clearRows(self: any, c: Card)
	for _, row in c.Rows do
		row.Frame:Destroy()
	end
	table.clear(c.Rows)
	c.RowsBuilt = false
end

function Binder._pressUse(self: any, rec: ButtonRec)
	local c = self._card
	if c == nil or c.View ~= "Card" or c.CloseAt ~= nil or c.ThrowAt ~= nil then
		return
	end
	local t = self._t
	if rec.Grey or rec.Count < 1 then
		rec.ShakeAt = t
		return
	end
	rec.PressAt = t
	self:_burst(self._inkTop, rec.Button, Motion.Bursts.Button.Size * 0.9, LIME, Motion.Bursts.Button.Art)
	self:_spray(Motion.Sprays.Button.Delay, true, rec.Button, LIME, Motion.Sprays.Button)
	self._sending = { Kind = if c.Item.Kind == "Crate" then "Open" else "Use", At = t, Button = rec }
	self:_applyUses()
	if c.Item.Kind == "Crate" then
		safeCall(self._actions.Open, c.Id, rec.Count)
	else
		safeCall(self._actions.Use, c.Id, nil)
	end
end

function Binder.CloseCard(self: any)
	local c = self._card
	if c == nil then
		return
	end
	if c.View ~= "Card" and c.CloseAt == nil then
		self:_backToCard()
	else
		self:_closeCard()
	end
end
function Binder._closeCard(self: any)
	local c = self._card
	if c ~= nil and c.CloseAt == nil then
		c.CloseAt = self._t
		c.Fade = captureFade(self._p.Card)
		self:_applyUses()
	end
end
function Binder.IsCardOpen(self: any): boolean
	local c = self._card
	return c ~= nil and c.CloseAt == nil
end
function Binder.CardItem(self: any): string?
	local c = self._card
	return if c ~= nil then c.Id else nil
end

function Binder._closeNow(self: any)
	local c = self._card
	if c == nil then
		return
	end
	local P = self._p
	restoreFade(c.Fade)
	self:_clearRows(c)
	clearRuntime(P.CardIcon)
	self._card = nil
	setVisible(P.Popup, false)
	setVisible(P.Dim, false)
	setVisible(P.Stamp, false)
	setVisible(P.Notice, false)
	for _, view in P.Views do
		setVisible(view, false)
	end
	setScale(P.CardPose, 1)
	setPosition(P.Card, UDim2.fromScale(0.5, 0.5))
	if P.CardIcon ~= nil then
		setPosition(P.CardIcon, P.CardIconBase)
	end
	self:_applyUses()
end

-- one button's stamp-in (2x kit), hover, press, shake
function Binder._stepButton(self: any, rec: ButtonRec?, pose: Pose, t: number)
	if rec == nil then
		return
	end
	local press = if rec.PressAt ~= nil then Motion.press(t - rec.PressAt) else 1
	apply(rec.Face, rec.FacePose, pose, 0, press)
	local dx = if rec.ShakeAt ~= nil then Motion.lockShake(t - rec.ShakeAt) else 0
	if rec.Face ~= nil then
		setPosition(rec.Face, UDim2.new(0.5, 0, 0.5, 0) + UDim2.fromScale(dx / 120, 0))
	end
	setColor(rec.Label, if rec.Hot and not rec.Grey then YELLOW else WHITE)
end

function Binder._stepCard(self: any, t: number)
	local c = self._card
	if c == nil then
		return
	end
	local P = self._p
	local age = t - c.At
	local closeAge = if c.CloseAt ~= nil then t - c.CloseAt else nil
	local pp = Motion.popup(age, closeAge)
	if pp.Done then
		self:_closeNow()
		return
	end
	-- the card grows from the slot to the middle; shakes while its crate is thrown
	local shake = if c.ThrowAt ~= nil then Motion.cardShake(t - c.ThrowAt) else 0
	local pos = UDim2.fromScale(
		c.From.X.Scale + (0.5 - c.From.X.Scale) * pp.Move + shake / CW,
		c.From.Y.Scale + (0.5 - c.From.Y.Scale) * pp.Move
	)
	setPosition(P.Card, pos)
	setScale(P.CardPose, pp.Scale)
	setVisible(P.Card, pp.Alpha > 0.05)
	if c.Fade ~= nil then
		applyFade(c.Fade, pp.Alpha)
	end
	if P.Dim ~= nil then
		P.Dim.BackgroundTransparency = 1 - pp.Dim
	end
	-- views: the old one slides out, the new one in (the kill-feed spring, full card width)
	local vAge = t - c.ViewAt
	local sign = if c.Back then -1 else 1
	for name, view in P.Views do
		local isNew = name == c.View
		local isOld = name == c.PrevView and vAge < 0.6
		if isNew then
			local k = if c.PrevView ~= nil and vAge >= 0 then math.exp(-14 * vAge) * (1 + 14 * vAge) else (if c.PrevView ~= nil then 1 else 0)
			setVisible(view, vAge >= 0 or c.PrevView == nil)
			setPosition(view, UDim2.fromScale(0.5 + sign * k, 0.5))
		elseif isOld then
			local k = if vAge >= 0 then math.exp(-14 * vAge) * (1 + 14 * vAge) else 1
			setVisible(view, true)
			setPosition(view, UDim2.fromScale(0.5 - sign * (1 - k), 0.5))
		else
			setVisible(view, false)
		end
	end
	local viewAge = math.max(0, t - c.ViewAt)
	local C = Motion.Card
	-- card view parts
	if c.View == "Card" or c.PrevView == "Card" then
		local a = if c.View == "Card" then viewAge else 99
		apply(guiAt(P.Views.Card, "Title"), P.CardTitlePose, Motion.cardPart(a, C.Title, "Stamp", 1), 0)
		local ip = Motion.cardPart(a, C.Item, "Splat", -1)
		local throw = Motion.throw(if c.ThrowAt ~= nil then t - c.ThrowAt else 0)
		local bob = if throw.Bob then Motion.bob(t) * 0.6 else 0
		local usedPunch = if c.UsedAt ~= nil then Motion.iconPunch(t - c.UsedAt, 1.25) else 1
		if P.CardIcon ~= nil then
			apply(P.CardIcon, P.CardIconPose, ip, 0, throw.Scale * usedPunch)
			setPosition(P.CardIcon, P.CardIconBase + UDim2.fromScale(0, (-throw.Lift - bob) / CH))
			if c.ThrowAt ~= nil and t - c.ThrowAt > Motion.Throw.Squash then
				setVisible(P.CardIcon, throw.Lift < 300)
			end
		end
		local cp = Motion.cardPart(a, C.Own, "Stamp", 1)
		apply(P.CardCount, P.CardCountPose, cp, 0)
		if self._contents ~= nil then
			self:_stepButton(self._contents, Motion.cardPart(a, C.Buttons[1], "Stamp", 1), t)
		end
		for i, rec in self._uses do
			if rec.Button.Visible then
				self:_stepButton(rec, Motion.cardPart(a, C.Buttons[math.min(i + 1, #C.Buttons)], "Stamp", if i == 2 then -1 else 1), t)
			end
		end
		self:_stepButton(self._closes.Card, Motion.cardPart(a, C.Close, "Stamp", -1), t)
		-- ACTIVE! / REROLLED!
		if c.UsedAt ~= nil then
			local sp = Motion.stamp(t - c.UsedAt)
			apply(P.Stamp, P.StampPose, { Scale = sp.Scale, Rotation = 0, Alpha = sp.Alpha }, sp.Rotation)
		end
		-- a refusal's notice
		local notice = c.Notice
		if notice ~= nil and t < notice.Until then
			setText(P.Notice, notice.Text)
			setColor(P.Notice, NOTICE)
			setVisible(P.Notice, true)
		else
			setVisible(P.Notice, false)
		end
	end
	if c.View == "Odds" or c.PrevView == "Odds" then
		local a = if c.View == "Odds" then viewAge else 99
		apply(guiAt(P.Views.Odds, "Title"), P.OddsTitlePose, Motion.cardPart(a, C.ContentsTitle, "Stamp", 1), 0)
		self:_stepButton(self._closes.Odds, Motion.cardPart(a, C.Close, "Stamp", -1), t)
		for _, row in c.Rows do
			local rp = Motion.rowIn(a, row.Index)
			setScale(row.Pose, rp.Scale)
			setVisible(row.Frame, rp.Alpha > 0.05)
			setPosition(row.Frame, row.Base + UDim2.fromScale(rp.Slide / OL.Width, 0))
		end
	end
	if c.View == "Details" or c.PrevView == "Details" then
		local a = if c.View == "Details" then viewAge else 99
		apply(guiAt(P.Views.Details, "Title"), P.DetailsTitlePose, Motion.cardPart(a, C.ContentsTitle, "Stamp", 1), 0)
		self:_stepButton(self._closes.Details, Motion.cardPart(a, C.Close, "Stamp", -1), t)
		apply(guiAt(P.Views.Details, "Body"), P.BodyPose, Motion.cardPart(a, C.Sub, "Stamp", -1), 0)
		if P.Status ~= nil and P.Status.Visible ~= false then
			local sp = Motion.cardPart(a, C.Use, "Stamp", 1)
			setScale(P.StatusPose, sp.Scale)
		end
		self:_refreshStatus()
	end
end

------------------------------------------------------------------------------------------------
-- The heading and the big ✖
------------------------------------------------------------------------------------------------

function Binder._stepFrame(self: any, t: number)
	local P = self._p
	local E = self._enterAt
	local function at(delay: number, preset: string, sign: number?): Pose
		return if E ~= nil then Motion.land(t - E - delay, preset, sign) else REST
	end
	apply(P.Heading, P.HeadingPose, at(0, "Panel", 1), 0)
	apply(P.HeadingIcon, P.HeadingIconPose, at(0.08, "Splat", -1), 0)
	apply(P.HeadingTitle, P.HeadingTitlePose, at(0.16, "Stamp", 1), 0)
	apply(P.HeadingDesc, P.HeadingDescPose, at(0.24, "Stamp", -1), 0)
	if self._back ~= nil then
		self:_stepButton(self._back, at(0.2, "Stamp", -1), t)
	end
	-- the entrance is over once every slot has landed
	if E ~= nil and t - E > Motion.tileDelay(S.Cols, 4) + Motion.Entrance.Count + Motion.Entrance.New + Motion.landEnd("Dot") + 0.5 then
		self._enterAt = nil
	end
end

------------------------------------------------------------------------------------------------
-- Controller feedback
------------------------------------------------------------------------------------------------

function Binder.Throw(self: any, itemId: string): number
	local c = self._card
	if self._sending ~= nil and self._sending.Kind == "Open" then
		self._sending = nil
	end
	if c == nil or c.Id ~= itemId or c.Item.Kind ~= "Crate" then
		self:_applyUses()
		return 0
	end
	local t = self._t
	if c.View ~= "Card" then
		self:_backToCard()
	end
	if c.ThrowAt == nil then
		c.ThrowAt = t
		c.CloseAt = t + Motion.Throw.CloseAfter
		c.Fade = captureFade(self._p.Card)
	end
	self:_applyUses()
	return math.max(0, (c.CloseAt :: number) + Motion.closeEnd() - t)
end

function Binder.Feedback(self: any, kind: string, itemId: string, text: string?)
	local t = self._t
	local c = self._card
	if kind == "OpenRefused" or kind == "UseRefused" then
		local sending = self._sending
		self._sending = nil
		local rec: ButtonRec? = if sending ~= nil then sending.Button else self._uses[1]
		if rec ~= nil then
			rec.ShakeAt = t
		end
		if c ~= nil and c.Id == itemId then
			local fallback = if kind == "OpenRefused" then "Couldn't open it - try again." else "Couldn't use it - try again."
			c.Notice = { Text = text or fallback, Until = t + Motion.Card.NoticeFor }
		end
	elseif kind == "Used" then
		self._sending = nil
		if c ~= nil and c.Id == itemId and c.UsedAt == nil then
			if c.View ~= "Card" then
				self:_backToCard()
			end
			c.UsedAt = t
			setText(self._p.StampText, InventoryModel.stampText(c.Item))
			setVisible(self._p.Stamp, true)
			c.CloseAt = t + Motion.Card.UseCloseAfter
			c.Fade = nil
		end
		local rec = self._slots[itemId]
		if rec ~= nil then
			rec.PunchAt = t
		end
	end
	self:_applyUses()
end

function Binder.PunchCount(self: any, itemId: string)
	local rec = self._slots[itemId]
	if rec ~= nil then
		rec.PunchAt = self._t
	end
end

function Binder.SetTab(_self: any, _tab: string)
	-- one grid (D4): no tabs
end
function Binder.CycleTab(_self: any, _direction: number)
	-- one grid (D4): no tabs
end

------------------------------------------------------------------------------------------------
-- Frame loop, reset, inspect
------------------------------------------------------------------------------------------------

function Binder.Step(self: any, dt: number)
	if self._destroyed then
		return
	end
	local step = if type(dt) == "number" and dt == dt then math.clamp(dt, 0, 0.25) else 0
	self._t += step
	local t = self._t
	local sending = self._sending
	if sending ~= nil and t - sending.At > InventoryScreenV2.SendTimeout then
		self._sending = nil
		self:_applyUses()
	end
	local c = self._card
	if c ~= nil and c.CloseAt ~= nil and c.Fade == nil and t >= c.CloseAt then
		c.Fade = captureFade(self._p.Card) -- a used consumable's card starts drying now
	end
	self:_stepFrame(t)
	self:_stepSlots(t)
	self:_stepCard(t)
	self:_stepInk(t)
end

function Binder.Reset(self: any)
	self:_closeNow()
	self._sending = nil
	self._enterAt = nil
	for _, rec in self._dying do
		self:_dropSlot(rec)
	end
	table.clear(self._dying)
	for _, rec in self._slots do
		rec.HoverFrom = nil
		rec.LeaveAt = nil
		rec.PressAt = nil
		rec.PunchAt = nil
		rec.Born = nil
		rec.Hot = false
		if rec.MoveFrom ~= nil then
			rec.MoveFrom = nil
			rec.MoveAt = nil
			rec.Button.Position = (self:_cellBox(rec.Index, self._contentH or S.GridH))
		end
	end
	for _, burst in self._bursts do
		burst.Image:Destroy()
	end
	table.clear(self._bursts)
	table.clear(self._pending)
	self._sprayLow:Clear()
	self._sprayTop:Clear()
	self:_applyUses()
	self:_stepFrame(self._t)
	self:_stepSlots(self._t)
end

function Binder.GetDefault(self: any): GuiObject?
	local first = self._order[1]
	local rec = if first ~= nil then self._slots[first] else nil
	if rec ~= nil then
		return rec.Button
	end
	return if self._back ~= nil then self._back.Button else nil
end

function Binder.Inspect(self: any): { [string]: any }
	local P = self._p
	local counts, timers, news = {}, {}, {}
	local items = {}
	for _, id in self._order do
		local rec = self._slots[id]
		if rec ~= nil then
			table.insert(items, { Id = id, Kind = rec.Item.Kind, Count = rec.Item.Count, New = rec.Item.New })
			counts[id] = if rec.CountLabel ~= nil then rec.CountLabel.Text else nil
			news[id] = rec.New ~= nil and rec.New.Visible
			if rec.Timer ~= nil and rec.Timer.Visible and rec.TimerLabel ~= nil then
				timers[id] = rec.TimerLabel.Text
			end
		end
	end
	local c: Card? = self._card
	local cardInfo = nil
	if c ~= nil then
		local buttons = {}
		for _, rec in self._uses do
			if rec.Button.Visible and rec.Label ~= nil then
				table.insert(buttons, rec.Label.Text)
			end
		end
		cardInfo = {
			Item = c.Id,
			View = c.View,
			Closing = c.CloseAt ~= nil,
			Throwing = c.ThrowAt ~= nil,
			Used = c.UsedAt ~= nil,
			Title = if P.CardTitle ~= nil then P.CardTitle.Text else nil,
			Count = if P.CardCountLabel ~= nil then P.CardCountLabel.Text else nil,
			Buttons = buttons,
			Counts = table.clone(c.Counts),
			Rows = #c.Rows,
			Status = if P.Status ~= nil and P.Status.Visible and P.StatusLabel ~= nil then P.StatusLabel.Text else nil,
			Notice = if c.Notice ~= nil then c.Notice.Text else nil,
		}
	end
	local grey = false
	for _, rec in self._uses do
		grey = grey or rec.Grey
	end
	return {
		Design = "V2",
		Items = items,
		Order = table.clone(self._order),
		Slots = #self._order,
		Wells = #self._wells,
		Dying = #self._dying,
		Counts = counts,
		Timers = timers,
		New = news,
		Card = cardInfo,
		Busy = self._busy,
		Grey = grey,
		Sending = if self._sending ~= nil then self._sending.Kind else nil,
		Entrance = self._enterAt ~= nil,
		Phone = self._phone,
		PartyShown = self._p.SideBar ~= nil and self._p.SideBar.Visible,
		Bursts = #self._bursts,
		Droplets = self._sprayLow:Count() + self._sprayTop:Count(),
		Clock = self._t,
	}
end

function Binder.Destroy(self: any)
	if self._destroyed then
		return
	end
	self._destroyed = true
	self:_closeNow()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, rec in self._slots do
		self:_dropSlot(rec)
	end
	table.clear(self._slots)
	for _, rec in self._dying do
		self:_dropSlot(rec)
	end
	table.clear(self._dying)
	for _, well in self._wells do
		well.Frame:Destroy()
	end
	table.clear(self._wells)
	for _, burst in self._bursts do
		burst.Image:Destroy()
	end
	table.clear(self._bursts)
	self._sprayLow:Destroy()
	self._sprayTop:Destroy()
	self._inkLow:Destroy()
	self._inkTop:Destroy()
	for _, model in self._models do
		if typeof(model) == "Instance" then
			model:Destroy()
		end
	end
	table.clear(self._models)
	for _, holder in { self._p.CardIcon } do
		clearRuntime(holder)
	end
end

return table.freeze(InventoryScreenV2)
