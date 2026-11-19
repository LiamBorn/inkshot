--!strict
--[[
	InventoryController.InventoryScreen — the Inventory screen's binder (InkShot Inventory build, helper C1, 2026-10-13;
	reference/inventory/build/CONTRACT.md "Client contract" / "C1"; PLAN.md §2, §4, §5). The look and motion are the
	preview's (reference/inventory/preview/src/inventory.js, scenes.js). It binds the TEMP frame InventoryScreen (built by
	reference/inventory/build/C/template/build_template.lua; the user will redesign the art) in its PlayerGui clone, finding
	parts by name. The template is never edited: every runtime instance carries the attribute InventoryRuntime and lives
	only in the clone. The controller (InventoryController, helper C2) owns the data and the requests.

	  InventoryScreen.bind(gui, actions) -> Binder
	  Actions = { Back: () -> (), Open: (itemId, count) -> (), Use: (itemId, slot?) -> (), Seen: (itemId) -> () }
	  binder:SetState(state)        State = InventoryModel.State ({ Crates, Consumables, Boosts (unix until), Now, Coins,
	                                Gems, OwnedSkins, New, Busy }). The grid is rebuilt only when the tab's item set
	                                changes (a crate at 0 dries out, a new item lands); counts, NEW, timers, locks and the
	                                open card update in place. Shown: about once a second (Now ticks the timers).
	  binder:PlayEntrance(now?)     at the wipe's reveal: title Splat, tabs Dot 0.05 apart, panel from x0.94, tiles in a
	                                wave 0.14 + 0.035 (row + col), counts Stamp +0.16, NEW Dot +0.12 (Motion.Entrance)
	  binder:Step(dt)               every frame while shown; the binder's clock is the sum of these dt
	  binder:OpenCard(itemId) / :CloseCard() / :IsCardOpen() / :CardItem()
	                                the pop-up: grows from the tile (or the centre) at 2x, dim 62 %; closing dries it.
	                                Opening a card calls actions.Seen(itemId)
	  binder:Throw(itemId) -> number    OPEN accepted: the crate squashes and leaps out, the card shakes and dries;
	                                    returns the seconds until the card is gone (0 when no card shows that crate)
	  binder:Feedback(kind, itemId, text?)   "OpenRefused" / "UseRefused": the button shakes, `text` (finished, from the
	                                    controller) shows for 3 s; "Used": the ACTIVE! / REROLLED! stamp, the bar fills,
	                                    the count and icon punch, the card closes itself 1.54 s later
	  binder:PunchCount(itemId)     the tile's count punches (x1.35) and its icon (x1.2): nothing is counted down here
	  binder:SetTab(tab) / :CycleTab(direction)   "All" | "Crate" | "Consumable" (tab buttons do this; Q / E can too)
	  binder:Reset()                hidden: the card closes at once, transient motion clears
	  binder:GetDefault() -> GuiObject?   gamepad: the first tile, else the ALL tab
	  binder:Inspect() -> { [string]: any }   binder:Destroy()
	Inside:
	  * tiles are copies of Screen.Templates.Tile in a "Page" frame inside Panel.Grid, laid out in design px x the grid's
	    scale (InventoryModel.layout) and re-laid when the screen resizes; a tab switch dries the old page (2x) while the
	    new one lands 0.12 s later with 0.6x delays;
	  * hover / gamepad selection (UiFx StateChanged "Hot"): the tile lifts 8 px, x1.06 with UiFx's 1.04, shines once,
	    its icon bobs and tilts, its two Ooze drips show (the template's Drip1 / Drip2, coloured like the tile's bottom;
	    hidden at rest, as the preview draws them); a press squashes it (Motion.press), bursts ink and throws droplets;
	  * crate icons are ViewportFrames with the real crate (Client.Crates.CrateModels.build, a 3/4 view; the pop-up's
	    one turns slowly); consumable icons are ConsumableConfig Icon images; contents rows use LobbyController.WeaponModels;
	  * OPEN xN locks when the count is short (grey face, lock, "NEED k MORE", a shake and UiError on press, no request)
	    and every OPEN locks while the controller says Busy or a request is out (until Throw / Feedback, or 4 s);
	  * entrances run on the InkSplat kit at its TimeScale; feedback at full speed (InventoryController.Motion).
	Owner: InkShot Inventory build, helper C1 (reference/inventory/build/C1/CHANGES.md).
]]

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
type Lock = InventoryModel.Lock

export type Actions = {
	Back: () -> (),
	Open: (itemId: string, count: number) -> (),
	Use: (itemId: string, slot: number?) -> (),
	Seen: (itemId: string) -> (),
}

export type Binder = {
	Gui: ScreenGui,
	SetState: (self: Binder, state: State) -> (),
	PlayEntrance: (self: Binder, now: number?) -> (),
	Step: (self: Binder, dt: number) -> (),
	OpenCard: (self: Binder, itemId: string) -> boolean,
	CloseCard: (self: Binder) -> (),
	IsCardOpen: (self: Binder) -> boolean,
	CardItem: (self: Binder) -> string?,
	Throw: (self: Binder, itemId: string) -> number,
	Feedback: (self: Binder, kind: string, itemId: string, text: string?) -> (),
	PunchCount: (self: Binder, itemId: string) -> (),
	SetTab: (self: Binder, tab: string) -> (),
	CycleTab: (self: Binder, direction: number) -> (),
	Reset: (self: Binder) -> (),
	GetDefault: (self: Binder) -> GuiObject?,
	Clock: (self: Binder) -> number,
	Inspect: (self: Binder) -> { [string]: any },
	Destroy: (self: Binder) -> (),
}

local InventoryScreen = {}

InventoryScreen.RuntimeAttribute = "InventoryRuntime"
InventoryScreen.TabButtons = table.freeze({ "AllBtn", "CratesBtn", "ConsumablesBtn" })
InventoryScreen.TabIds = table.freeze({ AllBtn = "All", CratesBtn = "Crate", ConsumablesBtn = "Consumable" })
InventoryScreen.OpenButtons = table.freeze({ { "Open1Btn", 1 }, { "Open5Btn", 5 }, { "Open10Btn", 10 } })
InventoryScreen.SendTimeout = 4 -- s: OPEN / USE unlock again if neither Throw nor Feedback came
InventoryScreen.NoticeColor = Color3.fromRGB(255, 136, 136)

local RUNTIME = InventoryScreen.RuntimeAttribute
local WHITE = Color3.new(1, 1, 1)
local YELLOW = Color3.fromRGB(255, 226, 64)
local LIME = Color3.fromRGB(198, 255, 61)
local LOCKED_TEXT = Color3.fromRGB(214, 212, 230)
local GREY = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 148, 172)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(92, 90, 116)),
})
local DESIGN_H = 1080
local CARD_W, CARD_H = 920, 684
local SHOWCASE_H = 362
local G = InventoryModel.Grid
local LIST = InventoryModel.List
local VIEW_DIR = Vector3.new(0.62, 0.52, -1).Unit -- crate icons: front (-Z) right, from above
local REST = Motion.Rest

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
		error("InventoryScreen: the template has no " .. path, 3)
	end
	return found :: GuiObject
end

-- The label of a "Text"/"Shadow" holder (or the label itself).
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

-- Text (and its outline) see-through: 0 shown .. 1 gone.
local function setTextAlpha(label: TextLabel?, alpha: number)
	if label == nil then
		return
	end
	local t = 1 - math.clamp(alpha, 0, 1)
	if math.abs(label.TextTransparency - t) > 1e-3 then
		label.TextTransparency = t
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke ~= nil then
			stroke.Transparency = t
		end
	end
end

local function mark(instance: Instance): Instance
	instance:SetAttribute(RUNTIME, true)
	return instance
end

-- A runtime UIScale "Pose" on a non-button frame (buttons keep UiFx's own UiFxScale).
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

local function gradientOf(object: Instance?): UIGradient?
	if object == nil then
		return nil
	end
	local g = object:FindFirstChildOfClass("UIGradient")
	return if g ~= nil then g else nil
end

local function strokeOf(object: Instance?): UIStroke?
	if object == nil then
		return nil
	end
	local s = object:FindFirstChildOfClass("UIStroke")
	return if s ~= nil then s else nil
end

local function shade(top: Color3, bottom: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, top:Lerp(WHITE, 0.35)),
		ColorSequenceKeypoint.new(0.45, top),
		ColorSequenceKeypoint.new(1, bottom),
	})
end

local function band(width: number, strength: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5 - width, 1),
		NumberSequenceKeypoint.new(0.5, 1 - strength),
		NumberSequenceKeypoint.new(0.5 + width, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local HOVER_BAND = band(Motion.Hover.ShineWidth, Motion.Hover.ShineStrength)
local NEW_BAND = band(Motion.NewShine.Width, Motion.NewShine.Strength)

-- Group fade: every see-through property under `root` (base values captured once), driven by one alpha.
type FadeEntry = { Instance: Instance, Prop: string, Base: number }
local FADE_PROPS: { [string]: { string } } = {
	Frame = { "BackgroundTransparency" },
	ScrollingFrame = { "BackgroundTransparency", "ScrollBarImageTransparency" },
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
	for _, descendant in root:GetDescendants() do
		add(descendant)
	end
	return out
end

local function applyFade(entries: { FadeEntry }, alpha: number)
	local a = math.clamp(alpha, 0, 1)
	for _, entry in entries do
		if entry.Instance.Parent ~= nil then
			(entry.Instance :: any)[entry.Prop] = 1 - (1 - entry.Base) * a
		end
	end
end

local function restoreFade(entries: { FadeEntry }?)
	if entries == nil then
		return
	end
	for _, entry in entries do
		if entry.Instance.Parent ~= nil then
			(entry.Instance :: any)[entry.Prop] = entry.Base
		end
	end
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
		warn("[InventoryScreen] action failed: " .. tostring(err))
	end
end

------------------------------------------------------------------------------------------------
-- Records
------------------------------------------------------------------------------------------------

type ButtonRec = {
	Name: string,
	Button: GuiButton,
	Handle: UiFx.ButtonHandle,
	Face: GuiObject?,
	FacePose: UIScale?,
	Gradient: UIGradient?,
	BaseGradient: ColorSequence?,
	Small: TextLabel?,
	Big: TextLabel?,
	LockIcon: GuiObject?,
	Need: GuiObject?,
	NeedText: TextLabel?,
	BasePosition: UDim2,
	Count: number,
	Hot: boolean,
	PressAt: number?,
	ShakeAt: number?,
	Lock: Lock,
	Faded: boolean,
}

type Showcase = {
	Frame: GuiObject,
	Clips: boolean,
	Rays: GuiObject?,
	RayFrames: { GuiObject },
	Glow: ImageLabel?,
	Item: GuiObject?,
	ItemPose: UIScale?,
	ItemBase: UDim2,
	Sparkles: { { Image: ImageLabel, Pose: UIScale? } },
	Own: GuiObject?,
	OwnPose: UIScale?,
	OwnText: TextLabel?,
	OwnStroke: UIStroke?,
}

type TileRec = {
	Id: string,
	Item: Item,
	Slot: InventoryModel.Slot,
	Delay: number,
	Button: GuiButton,
	Handle: UiFx.ButtonHandle?,
	Body: GuiObject,
	BodyBase: UDim2,
	Pose: UIScale?,
	Hover: GuiObject?,
	HoverBase: UDim2,
	Drips: { GuiObject },
	Icon: GuiObject?,
	IconBase: UDim2,
	IconPose: UIScale?,
	NameLabel: TextLabel?,
	Count: GuiObject?,
	CountPose: UIScale?,
	CountLabel: TextLabel?,
	New: GuiObject?,
	NewPose: UIScale?,
	Timer: GuiObject?,
	TimerPose: UIScale?,
	TimerLabel: TextLabel?,
	Band: GuiObject?,
	BandGradient: UIGradient?,
	BandKind: string?,
	HoverFrom: number?,
	LeaveAt: number?,
	LeaveFrom: number,
	PressAt: number?,
	PunchAt: number?,
	SeenAt: number?,
	TimerAt: number?,
	TimerOn: boolean,
	Stepped: boolean, -- false until its first pose (a boost already running then shows without a landing)
	Connections: { any }, -- its handle's signals: dropped with its page
}

type WellRec = { Frame: GuiObject, Slot: InventoryModel.Slot, Delay: number, Stroke: UIStroke?, BaseBg: number, BaseStroke: number }
type SectionRec = { Frame: GuiObject, Pose: UIScale?, Kind: string, Y: number, Badge: TextLabel? }

type Page = {
	Tab: string,
	Key: string,
	Frame: Frame,
	Scale: UIScale,
	Layout: InventoryModel.Layout,
	Base: number, -- when its landing started (entrance / tab switch / build)
	Factor: number, -- delay scale (1 entrance, 0.6 tab switch)
	Animated: boolean, -- false: built at rest
	GoneAt: number?,
	Fade: { FadeEntry }?,
	Tiles: { TileRec },
	ById: { [string]: TileRec },
	Wells: { WellRec },
	Sections: { SectionRec },
	Order: { string },
}

type RowRec = { Frame: GuiObject, Data: InventoryModel.Row, Y: number, Index: number, Highlight: GuiObject? }

type Card = {
	Id: string,
	Item: Item,
	View: string, -- "Crate" | "Contents" | "Consumable"
	At: number,
	From: UDim2,
	ViewAt: number,
	ViewSign: number,
	CloseAt: number?,
	ThrowAt: number?,
	UsedAt: number?,
	Fade: { FadeEntry }?,
	StampFade: { FadeEntry }?,
	Model: Model?,
	Rows: { RowRec },
	ListHeight: number,
	BoostAt: number?,
	BoostOn: boolean,
	Thrown: boolean,
	Connections: { RBXScriptConnection }, -- the contents rows' hover
}

type Burst = { Image: ImageLabel, At: number, Size: UDim2 }
type PendingSpray = { At: number, Top: boolean, Object: GuiObject, Color: Color3, Spec: any }

local Binder = {}
Binder.__index = Binder

------------------------------------------------------------------------------------------------
-- Bind
------------------------------------------------------------------------------------------------

local function buttonRec(self: any, button: GuiButton, onActivated: (rec: ButtonRec) -> ()): ButtonRec
	local face = guiAt(button, "Face")
	local gradient = gradientOf(face)
	local rec: ButtonRec = {
		Name = button.Name,
		Button = button,
		Handle = UiFx.Button(button),
		Face = face,
		FacePose = poseOf(face),
		Gradient = gradient,
		BaseGradient = if gradient ~= nil then gradient.Color else nil,
		Small = labelAt(face, "Small"),
		Big = labelAt(face, "Big"),
		LockIcon = guiAt(button, "Lock"),
		Need = guiAt(button, "Need"),
		NeedText = labelAt(button, "Need"),
		BasePosition = button.Position,
		Count = 0,
		Hot = false,
		PressAt = nil,
		ShakeAt = nil,
		Lock = { Locked = false, Need = 0 },
		Faded = false,
	}
	table.insert(
		self._connections,
		rec.Handle.Activated:Connect(function()
			onActivated(rec)
		end)
	)
	table.insert(
		self._connections,
		rec.Handle.StateChanged:Connect(function(visual: string)
			rec.Hot = visual == "Hot" or visual == "Pressed"
		end)
	)
	return rec
end

local function showcaseOf(view: GuiObject?): Showcase?
	local frame = guiAt(view, "Showcase")
	if frame == nil then
		return nil
	end
	local rays = guiAt(frame, "Rays")
	local rayFrames: { GuiObject } = {}
	if rays ~= nil then
		for _, child in rays:GetChildren() do
			if child:IsA("GuiObject") then
				table.insert(rayFrames, child)
			end
		end
		table.sort(rayFrames, function(a: GuiObject, b: GuiObject): boolean
			return a.Name < b.Name
		end)
	end
	local glow = find(frame, "Glow")
	local item = guiAt(frame, "Item")
	local sparkles = {}
	for i = 1, 3 do
		local image = find(frame, "Sparkle" .. i)
		if image ~= nil and image:IsA("ImageLabel") then
			table.insert(sparkles, { Image = image, Pose = poseOf(image) })
		end
	end
	local own = guiAt(frame, "Own")
	return {
		Frame = frame,
		Clips = frame.ClipsDescendants,
		Rays = rays,
		RayFrames = rayFrames,
		Glow = if glow ~= nil and glow:IsA("ImageLabel") then glow else nil,
		Item = item,
		ItemPose = poseOf(item),
		ItemBase = if item ~= nil then item.Position else UDim2.fromScale(0.5, 0.5),
		Sparkles = sparkles,
		Own = own,
		OwnPose = poseOf(own),
		OwnText = labelAt(own, "Title"),
		OwnStroke = strokeOf(own),
	}
end

function InventoryScreen.bind(screenGui: ScreenGui, actions: Actions): Binder
	local root = need(screenGui, "Screen")
	local stage = need(root, "Stage")
	local popupStage = guiAt(root, "PopupStage") or stage
	local popup = guiAt(popupStage, "Popup") or need(stage, "Popup")
	local card = need(popup, "Card")
	local templates = need(root, "Templates")
	local panel = need(stage, "Panel")
	local grid = need(panel, "Grid")
	assert(grid:IsA("ScrollingFrame"), "InventoryScreen: Panel.Grid must be a ScrollingFrame")
	local self: any = setmetatable({}, Binder)
	self.Gui = screenGui
	self._actions = actions
	self._connections = {} :: { RBXScriptConnection }
	self._t = 0
	self._tab = "All"
	self._state = {} :: State
	self._items = {} :: { Item }
	self._byId = {} :: { [string]: Item }
	self._nowBase = os.time()
	self._nowAt = 0
	self._busy = false
	self._sending = nil :: { Kind: string, At: number, Button: ButtonRec? }?
	self._enterAt = nil :: number?
	self._page = nil :: Page?
	self._dying = {} :: { Page }
	self._card = nil :: Card?
	self._bursts = {} :: { Burst }
	self._pending = {} :: { PendingSpray }
	self._notice = nil :: { Text: string, Until: number, Where: string }?
	self._models = {} :: { [string]: Model | false }
	self._coins = { Shown = 0, From = 0, To = -1, At = -1 }
	self._destroyed = false

	local P: any = {}
	self._p = P
	P.Root = root
	P.Stage = stage
	P.PopupStage = popupStage
	P.Popup = popup
	P.Card = card
	P.CardBase = card.Position
	P.CardPose = poseOf(card)
	P.Rim = guiAt(card, "Rim")
	P.Dim = guiAt(root, "PopupDim")
	P.DimBase = if P.Dim ~= nil then P.Dim.BackgroundTransparency else 0.38
	P.Heading = guiAt(stage, "Heading")
	P.HeadingPose = poseOf(P.Heading)
	P.HeadingRot = if P.Heading ~= nil then P.Heading.Rotation else 0
	P.Currency = guiAt(stage, "Currency")
	P.CurrencyPose = poseOf(P.Currency)
	P.CoinsText = labelAt(stage, "Currency.Coins.Counter")
	P.GemsText = labelAt(stage, "Currency.Gems.Counter")
	P.Panel = panel
	P.PanelPose = poseOf(panel)
	P.Grid = grid
	P.Empty = guiAt(panel, "Empty")
	P.Footer = guiAt(stage, "Footer")
	P.FooterText = labelAt(stage, "Footer")
	P.Templates = {
		Section = need(templates, "Section"),
		Tile = need(templates, "Tile"),
		Well = need(templates, "Well"),
		TierRow = need(templates, "TierRow"),
		SkinRow = need(templates, "SkinRow"),
	}
	-- the ink layers: droplets under the pop-up (tiles, tabs) and over it (card buttons)
	self._inkLow = InkSplat.layer(root, "InventoryInk", 19)
	self._inkTop = InkSplat.layer(root, "InventoryInkTop", 40)
	mark(self._inkLow)
	mark(self._inkTop)
	self._sprayLow = InkSplat.Spray.new(self._inkLow)
	self._sprayTop = InkSplat.Spray.new(self._inkTop)

	-- tabs
	self._tabs = {}
	local tabsFrame = guiAt(stage, "Tabs")
	P.SelectedGradient = if tabsFrame ~= nil then tabsFrame:GetAttribute("SelectedGradient") else nil
	P.IdleGradient = if tabsFrame ~= nil then tabsFrame:GetAttribute("IdleGradient") else nil
	for index, name in InventoryScreen.TabButtons do
		local button = find(tabsFrame, name)
		if button ~= nil and button:IsA("GuiButton") then
			local tabId = button:GetAttribute("Tab")
			local id = if type(tabId) == "string" then tabId else (InventoryScreen.TabIds :: any)[name]
			local rec = buttonRec(self, button, function(r: ButtonRec)
				self:_pressTab(id, r)
			end)
			rec.Small = labelAt(rec.Face, "Title")
			table.insert(self._tabs, { Id = id, Rec = rec, Index = index })
		end
	end

	-- back
	local back = find(stage, "BackBtn")
	if back ~= nil and back:IsA("GuiButton") then
		local scales = {}
		for _, child in back:GetChildren() do
			if child:IsA("GuiObject") then
				table.insert(scales, poseOf(child))
			end
		end
		self._back = {
			Rec = buttonRec(self, back, function()
				if self:IsCardOpen() then
					self:CloseCard()
				else
					safeCall(self._actions.Back)
				end
			end),
			Scales = scales,
			Rotation = back.Rotation,
			Title = labelAt(back, "Title"),
		}
	end

	-- the card
	local crateView = guiAt(card, "CrateView")
	local contentsView = guiAt(card, "ContentsView")
	local consumableView = guiAt(card, "ConsumableView")
	P.Views = { Crate = crateView, Contents = contentsView, Consumable = consumableView }
	P.ViewBase = {
		Crate = if crateView ~= nil then crateView.Position else UDim2.fromScale(0.5, 0.5),
		Contents = if contentsView ~= nil then contentsView.Position else UDim2.fromScale(0.5, 0.5),
		Consumable = if consumableView ~= nil then consumableView.Position else UDim2.fromScale(0.5, 0.5),
	}
	local CV: any = { View = crateView }
	P.Crate = CV
	CV.Title = guiAt(crateView, "Title")
	CV.TitlePose = poseOf(CV.Title)
	CV.TitleText = labelAt(crateView, "Title")
	CV.SubText = labelAt(crateView, "Sub")
	CV.Showcase = showcaseOf(crateView)
	CV.Rows = {}
	for i = 1, 5 do
		local row = guiAt(crateView, "Odds.Row" .. i)
		if row ~= nil then
			local pill = guiAt(row, "Pill")
			table.insert(CV.Rows, {
				Row = row,
				Pill = pill,
				PillPose = poseOf(pill),
				PillText = labelAt(row, "Pill"),
				Fill = guiAt(row, "Track.Fill"),
				Pct = labelAt(row, "Pct"),
				Data = nil,
			})
		end
	end
	CV.Refund = guiAt(crateView, "Odds.Refund")
	CV.RefundText = labelAt(crateView, "Odds.Refund.Line")
	CV.RefundCoin = find(crateView, "Odds.Refund.Coin")
	CV.Hint = guiAt(crateView, "Hint")
	CV.HintText = labelAt(crateView, "Hint")
	CV.HintColor = if CV.HintText ~= nil then CV.HintText.TextColor3 else WHITE
	CV.Buttons = {}
	local contentsBtn = find(crateView, "Buttons.ContentsBtn")
	if contentsBtn ~= nil and contentsBtn:IsA("GuiButton") then
		CV.Contents = buttonRec(self, contentsBtn, function(r: ButtonRec)
			r.PressAt = self._t
			self:_openContents()
		end)
		setText(CV.Contents.Small, "CONTENTS")
		setText(CV.Contents.Big, "VIEW")
		table.insert(CV.Buttons, CV.Contents)
	end
	CV.Open = {}
	for _, def in InventoryScreen.OpenButtons do
		local button = find(crateView, "Buttons." .. def[1])
		if button ~= nil and button:IsA("GuiButton") then
			local rec = buttonRec(self, button, function(r: ButtonRec)
				self:_pressOpen(r)
			end)
			rec.Count = def[2]
			setText(rec.Small, "OPEN")
			setText(rec.Big, InventoryModel.countText(def[2]))
			table.insert(CV.Open, rec)
			table.insert(CV.Buttons, rec)
		end
	end

	local TV: any = { View = contentsView }
	P.Contents = TV
	TV.Title = guiAt(contentsView, "Title")
	TV.TitlePose = poseOf(TV.Title)
	TV.SubText = labelAt(contentsView, "Sub")
	TV.FineText = labelAt(contentsView, "Fineprint")
	local list = guiAt(contentsView, "List")
	TV.List = if list ~= nil and list:IsA("ScrollingFrame") then list else nil
	local backPill = find(contentsView, "BackPill")
	if backPill ~= nil and backPill:IsA("GuiButton") then
		TV.Back = buttonRec(self, backPill, function(r: ButtonRec)
			r.PressAt = self._t
			self:_backToCrate()
		end)
		TV.BackPose = TV.Back.FacePose
	end

	local UV: any = { View = consumableView }
	P.Consumable = UV
	UV.Title = guiAt(consumableView, "Title")
	UV.TitlePose = poseOf(UV.Title)
	UV.TitleText = labelAt(consumableView, "Title")
	UV.SubText = labelAt(consumableView, "Sub")
	UV.Showcase = showcaseOf(consumableView)
	UV.DescText = labelAt(consumableView, "What.Desc")
	UV.Status = guiAt(consumableView, "What.Status")
	UV.StatusFill = guiAt(consumableView, "What.Status.Fill")
	UV.StatusText = labelAt(consumableView, "What.Status.Label")
	UV.StatusColor = if UV.StatusText ~= nil then UV.StatusText.TextColor3 else WHITE
	UV.Stamp = guiAt(consumableView, "Stamp")
	UV.StampPose = poseOf(UV.Stamp)
	UV.StampRot = if UV.Stamp ~= nil then UV.Stamp.Rotation else -10
	UV.StampText = labelAt(consumableView, "Stamp.Title")
	local useBtn = find(consumableView, "UseBtn")
	if useBtn ~= nil and useBtn:IsA("GuiButton") then
		UV.Use = buttonRec(self, useBtn, function(r: ButtonRec)
			self:_pressUse(r)
		end)
		setText(UV.Use.Small, "USE")
		setText(UV.Use.Big, InventoryModel.countText(1))
	end

	local close = find(card, "CloseBtn")
	if close ~= nil and close:IsA("GuiButton") then
		local scales = {}
		for _, child in close:GetChildren() do
			if child:IsA("GuiObject") then
				table.insert(scales, poseOf(child))
			end
		end
		self._close = {
			Rec = buttonRec(self, close, function()
				self:CloseCard()
			end),
			Scales = scales,
		}
	end
	if P.Dim ~= nil then
		table.insert(
			self._connections,
			P.Dim.InputBegan:Connect(function(input: InputObject)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					self:CloseCard()
				end
			end)
		)
	end
	table.insert(
		self._connections,
		grid:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			self:_relayout()
		end)
	)
	if TV.List ~= nil then
		table.insert(
			self._connections,
			TV.List:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
				self:_placeRows()
			end)
		)
	end

	setVisible(popup, false)
	setVisible(P.Dim, false)
	setVisible(UV.Stamp, false)
	self:_applyTabLooks()
	self:SetState({})
	return self :: Binder
end

------------------------------------------------------------------------------------------------
-- Clock, sizes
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

-- Screen px per Grid design px.
function Binder._gridK(self: any): number
	local y = self._p.Grid.AbsoluteSize.Y
	return if y > 1 then y / G.Height else 1
end

-- Screen px per stage design px (1920 x 1080).
function Binder._stageK(self: any): number
	local y = self._p.PopupStage.AbsoluteSize.Y
	return if y > 1 then y / DESIGN_H else 1
end

-- The centre of `object` as a scale position in the pop-up's stage.
function Binder._stagePoint(self: any, object: GuiObject): UDim2
	local stage = self._p.PopupStage :: GuiObject
	local size = stage.AbsoluteSize
	if size.X < 1 or size.Y < 1 then
		return self._p.CardBase
	end
	local centre = object.AbsolutePosition + object.AbsoluteSize / 2 - stage.AbsolutePosition
	return UDim2.fromScale(centre.X / size.X, centre.Y / size.Y)
end

------------------------------------------------------------------------------------------------
-- Ink: bursts and droplet sprays
------------------------------------------------------------------------------------------------

function Binder._burst(self: any, parent: GuiObject, position: UDim2, size: UDim2, color: Color3, art: number, zIndex: number)
	local image = Instance.new("ImageLabel")
	image.Name = "InkBurst"
	mark(image)
	image.BackgroundTransparency = 1
	image.Image = InkSplat.Art.Splats[math.clamp(art, 1, #InkSplat.Art.Splats)]
	image.ImageColor3 = color
	image.ImageTransparency = 1
	image.ScaleType = Enum.ScaleType.Fit
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = position
	image.Size = size
	image.ZIndex = zIndex
	image.Active = false
	image.Parent = parent
	table.insert(self._bursts, { Image = image, At = self._t, Size = size })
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
			burst.Image.Size = UDim2.new(s.X.Scale * pose.Scale, s.X.Offset * pose.Scale, s.Y.Scale * pose.Scale, s.Y.Offset * pose.Scale)
			burst.Image.ImageTransparency = 1 - pose.Alpha
		end
	end
end

------------------------------------------------------------------------------------------------
-- Crate / consumable icons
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
	warn("[InventoryScreen] no crate model for " .. crateId .. ": " .. tostring(crate))
	self._models[crateId] = false
	return nil
end

-- Puts the item's picture in `holder` (a crate: a ViewportFrame in a 3/4 view; a consumable: its image). Returns the
-- crate copy (the pop-up turns it).
function Binder._icon(self: any, holder: GuiObject, item: Item, aspect: number, margin: number): Model?
	clearRuntime(holder)
	if item.Kind == "Crate" then
		local source = self:_crateModel(item.Id)
		if source == nil then
			return nil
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
		viewport.Active = false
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
		local centre = box.Position
		local distance = WeaponModels.fitDistance(size.Magnitude / 2, camera.FieldOfView, aspect, margin)
		camera.CFrame = CFrame.lookAt(centre + VIEW_DIR * distance, centre)
		viewport.Parent = holder
		return copy
	end
	local image = Instance.new("ImageLabel")
	image.Name = "ItemIcon"
	mark(image)
	image.BackgroundTransparency = 1
	image.BorderSizePixel = 0
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Size = UDim2.fromScale(1, 1)
	image.ScaleType = Enum.ScaleType.Fit
	image.Image = item.Icon or ""
	image.ZIndex = holder.ZIndex
	image.Active = false
	image.Parent = holder
	return nil
end

------------------------------------------------------------------------------------------------
-- Tiles and pages
------------------------------------------------------------------------------------------------

function Binder._hoverAmount(_self: any, rec: TileRec, t: number): number
	if rec.HoverFrom ~= nil then
		return Motion.hoverIn(t - rec.HoverFrom)
	elseif rec.LeaveAt ~= nil then
		return Motion.hoverOut(t - rec.LeaveAt, rec.LeaveFrom)
	end
	return 0
end

function Binder._makeTile(self: any, page: Page, item: Item, slot: InventoryModel.Slot, delay: number): TileRec
	local button = (self._p.Templates.Tile :: GuiObject):Clone() :: GuiButton
	button.Name = "Tile_" .. item.Id
	mark(button)
	button:SetAttribute("ItemId", item.Id)
	button.Visible = true
	local hit = button:FindFirstChild("UiFxHitArea")
	if hit ~= nil then
		hit:Destroy() -- UiFx makes its own for this copy
	end
	local body = need(button, "Body")
	local look = item.Look
	local drips: { GuiObject } = {}
	for _, child in button:GetChildren() do
		if child:IsA("GuiObject") and string.match(child.Name, "^Drip%d*$") ~= nil then
			child.BackgroundColor3 = look.Bottom
			child.Visible = true -- UiFx records it shown; the binder hides it at rest
			table.insert(drips, child)
		end
	end
	local cardFrame = guiAt(body, "Card")
	local cardGradient = gradientOf(cardFrame)
	if cardGradient ~= nil then
		cardGradient.Color = ColorSequence.new(look.Top, look.Bottom)
	end
	local rimStroke = strokeOf(find(body, "RimLine"))
	if rimStroke ~= nil then
		rimStroke.Color = look.Rim
	end
	-- the light band (hover-enter sweep, NEW tiles every 3 s): a white frame under a moving UIGradient band
	local bandFrame: Frame? = nil
	local bandGradient: UIGradient? = nil
	if cardFrame ~= nil then
		local b = Instance.new("Frame")
		b.Name = "ShineBand"
		mark(b)
		b.BackgroundColor3 = WHITE
		b.BackgroundTransparency = 0
		b.BorderSizePixel = 0
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.fromScale(0.5, 0.5)
		b.Size = UDim2.fromScale(1, 1)
		b.ZIndex = cardFrame.ZIndex + 3
		b.Visible = false
		local corner = cardFrame:FindFirstChildOfClass("UICorner")
		if corner ~= nil then
			corner:Clone().Parent = b
		end
		local g = Instance.new("UIGradient")
		g.Rotation = 20
		g.Transparency = HOVER_BAND
		g.Offset = Vector2.new(-1.1, 0)
		g.Parent = b
		b.Parent = cardFrame
		bandFrame = b
		bandGradient = g
	end
	local icon = guiAt(body, "Icon")
	local rec: TileRec = {
		Id = item.Id,
		Item = item,
		Slot = slot,
		Delay = delay,
		Button = button,
		Handle = nil,
		Body = body,
		BodyBase = body.Position,
		Pose = poseOf(body),
		Hover = guiAt(button, "Hover"),
		HoverBase = (guiAt(button, "Hover") or body).Position,
		Drips = drips,
		Icon = icon,
		IconBase = if icon ~= nil then icon.Position else UDim2.fromScale(0.5, 0.4),
		IconPose = poseOf(icon),
		NameLabel = labelAt(body, "ItemName"),
		Count = guiAt(body, "Count"),
		CountPose = poseOf(guiAt(body, "Count")),
		CountLabel = labelAt(body, "Count.Title"),
		New = guiAt(body, "New"),
		NewPose = poseOf(guiAt(body, "New")),
		Timer = guiAt(body, "Timer"),
		TimerPose = poseOf(guiAt(body, "Timer")),
		TimerLabel = labelAt(body, "Timer"),
		Band = bandFrame,
		BandGradient = bandGradient,
		BandKind = "Hover",
		HoverFrom = nil,
		LeaveAt = nil,
		LeaveFrom = 0,
		PressAt = nil,
		PunchAt = nil,
		SeenAt = nil,
		TimerAt = nil,
		TimerOn = false,
		Stepped = false,
		Connections = {},
	}
	setText(rec.NameLabel, item.Label)
	setText(rec.CountLabel, InventoryModel.countText(item.Count))
	if icon ~= nil then
		local w, h = G.TileW - 28, G.TileH - 80
		self:_icon(icon, item, w / h, 0.92)
	end
	button.Parent = page.Frame
	local handle = UiFx.Button(button)
	rec.Handle = handle
	for _, drip in drips do
		drip.Visible = false
	end
	table.insert(
		rec.Connections,
		handle.StateChanged:Connect(function(visual: string)
			local t = self._t
			if visual == "Hot" or visual == "Pressed" then
				if rec.HoverFrom == nil then
					rec.HoverFrom = t
					rec.LeaveAt = nil
				end
			elseif rec.HoverFrom ~= nil then
				rec.LeaveFrom = self:_hoverAmount(rec, t)
				rec.LeaveAt = t
				rec.HoverFrom = nil
			end
		end)
	)
	table.insert(
		rec.Connections,
		handle.Activated:Connect(function()
			self:_pick(rec)
		end)
	)
	return rec
end

function Binder._buildPage(self: any, tab: string, base: number, factor: number, animated: boolean): Page
	local P = self._p
	local items = InventoryModel.visible(self._items, tab)
	local layout = InventoryModel.layout(items, tab)
	local frame = Instance.new("Frame")
	frame.Name = "Page_" .. tab
	mark(frame)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.ZIndex = P.Grid.ZIndex
	local scale = Instance.new("UIScale")
	scale.Name = "Pose"
	scale.Parent = frame
	local page: Page = {
		Tab = tab,
		Key = InventoryModel.setKey(self._items, tab),
		Frame = frame,
		Scale = scale,
		Layout = layout,
		Base = base,
		Factor = factor,
		Animated = animated,
		GoneAt = nil,
		Fade = nil,
		Tiles = {},
		ById = {},
		Wells = {},
		Sections = {},
		Order = {},
	}
	frame.Parent = P.Grid
	for _, section in layout.Sections do
		local copy = (P.Templates.Section :: GuiObject):Clone()
		copy.Name = "Section_" .. section.Kind
		mark(copy)
		copy.Visible = true
		copy.AnchorPoint = Vector2.new(0.5, 0.5)
		setText(labelAt(copy, "Label"), section.Label)
		local badge = labelAt(copy, "Badge.Count")
		setText(badge, tostring(section.Count))
		copy.Parent = frame
		table.insert(page.Sections, { Frame = copy, Pose = poseOf(copy), Kind = section.Kind, Y = section.Y, Badge = badge })
	end
	for _, slot in layout.Wells do
		local copy = (P.Templates.Well :: GuiObject):Clone()
		copy.Name = "Well"
		mark(copy)
		copy.Visible = true
		copy.Parent = frame
		local stroke = strokeOf(copy)
		table.insert(page.Wells, {
			Frame = copy,
			Slot = slot,
			Delay = Motion.wellDelay(slot.Col, slot.Row),
			Stroke = stroke,
			BaseBg = copy.BackgroundTransparency,
			BaseStroke = if stroke ~= nil then stroke.Transparency else 1,
		})
	end
	local byId: { [string]: Item } = {}
	for _, item in items do
		byId[item.Id] = item
	end
	local rows: { { GuiObject } } = {}
	local rowIndex: { [string]: number } = {}
	for _, slot in layout.Tiles do
		local item = byId[slot.Id :: string]
		if item ~= nil then
			local rec = self:_makeTile(page, item, slot, Motion.tileDelay(slot.Col, slot.Row, slot.Section))
			table.insert(page.Tiles, rec)
			page.ById[item.Id] = rec
			table.insert(page.Order, item.Id)
			local key = slot.Section .. ":" .. slot.Row
			local index = rowIndex[key]
			if index == nil then
				table.insert(rows, {})
				index = #rows
				rowIndex[key] = index
			end
			table.insert(rows[index], rec.Button)
		end
	end
	if #rows > 0 then
		pcall(UiFx.LinkGrid, rows, false)
	end
	self:_placePage(page)
	return page
end

function Binder._placePage(self: any, page: Page)
	local k = self:_gridK()
	local w, h = G.Width * k, page.Layout.Height * k
	page.Frame.Size = UDim2.fromOffset(w, h)
	page.Frame.Position = UDim2.fromOffset(w / 2, h / 2)
	-- children in scale of the page (design px / the page's design size): exact at any screen size
	local H = page.Layout.Height
	for _, section in page.Sections do
		section.Frame.Size = UDim2.fromScale(1, G.SectionH / H)
		section.Frame.Position = UDim2.fromScale(0.5, (section.Y + G.SectionH / 2) / H)
	end
	for _, well in page.Wells do
		well.Frame.AnchorPoint = Vector2.zero
		well.Frame.Position = UDim2.fromScale(well.Slot.X / G.Width, well.Slot.Y / H)
		well.Frame.Size = UDim2.fromScale(G.TileW / G.Width, G.TileH / H)
	end
	for _, rec in page.Tiles do
		rec.Button.AnchorPoint = Vector2.zero
		rec.Button.Position = UDim2.fromScale(rec.Slot.X / G.Width, rec.Slot.Y / H)
		rec.Button.Size = UDim2.fromScale(G.TileW / G.Width, G.TileH / H)
	end
	if page == self._page then
		local grid = self._p.Grid :: ScrollingFrame
		grid.CanvasSize = UDim2.fromOffset(0, h)
		setVisible(self._p.Empty, page.Layout.Empty)
	end
end

function Binder._relayout(self: any)
	if self._page ~= nil then
		self:_placePage(self._page)
	end
	for _, page in self._dying do
		self:_placePage(page)
	end
end

function Binder._destroyPage(_self: any, page: Page)
	for _, rec in page.Tiles do
		for _, connection in rec.Connections do
			connection:Disconnect()
		end
		table.clear(rec.Connections)
	end
	page.Frame:Destroy()
	table.clear(page.Tiles)
	table.clear(page.ById)
end

-- A new page for the current tab: lands (a tab switch / a changed item set while shown) or rests.
function Binder._replacePage(self: any, animated: boolean)
	local old = self._page
	local t = self._t
	if animated then
		self._page = self:_buildPage(self._tab, t + Motion.TabSwitch.Lead, Motion.TabSwitch.DelayScale, true)
	else
		self._page = self:_buildPage(self._tab, t, 1, false)
	end
	if old ~= nil then
		if animated then
			old.GoneAt = t
			table.insert(self._dying, old)
		else
			self:_destroyPage(old)
		end
	end
	self:_placePage(self._page)
	self:_stepPage(self._page, t)
end

function Binder._updateTile(self: any, rec: TileRec, item: Item)
	local was = rec.Item
	rec.Item = item
	setText(rec.CountLabel, InventoryModel.countText(item.Count))
	setText(rec.NameLabel, item.Label)
	if was.New and not item.New and rec.SeenAt == nil then
		rec.SeenAt = self._t
	elseif item.New then
		rec.SeenAt = nil
	end
end

function Binder._stepTile(self: any, page: Page, rec: TileRec, t: number)
	local item = rec.Item
	-- landing (entrance / tab switch)
	local landT: number? = nil
	if page.Animated then
		landT = t - page.Base - rec.Delay * page.Factor
	end
	local l = if landT ~= nil then Motion.land(landT, "Dot") else REST
	local h = self:_hoverAmount(rec, t)
	if rec.HoverFrom == nil and rec.LeaveAt ~= nil and t - rec.LeaveAt >= Motion.HoverOutEnd then
		rec.LeaveAt = nil
		h = 0
	end
	local hk = math.min(1, h)
	local press = if rec.PressAt ~= nil then Motion.press(t - rec.PressAt) else 1
	setScale(rec.Pose, l.Scale * (1 + Motion.Hover.Scale * hk) * press)
	local shown = l.Alpha > 0
	setVisible(rec.Body, shown)
	local lift = Motion.Hover.Lift * h / G.TileH -- design px -> the tile's height
	local base = rec.BodyBase
	setPosition(rec.Body, UDim2.new(base.X.Scale, base.X.Offset, base.Y.Scale - lift, base.Y.Offset))
	if rec.Hover ~= nil then
		local hb = rec.HoverBase
		setPosition(rec.Hover, UDim2.new(hb.X.Scale, hb.X.Offset, hb.Y.Scale - lift, hb.Y.Offset))
	end
	for _, drip in rec.Drips do
		setVisible(drip, shown and h > 0.02)
	end
	setColor(rec.NameLabel, if h > 0.5 then YELLOW else WHITE)
	-- the icon: bobs and tilts while hovered, punches when used / opened
	local since = if rec.HoverFrom ~= nil then t - rec.HoverFrom elseif rec.LeaveAt ~= nil then t - rec.LeaveAt + 0.18 else 0
	local bob, tilt = Motion.iconHover(since, hk)
	local punch = if rec.PunchAt ~= nil then Motion.iconPunch(t - rec.PunchAt, 1.2) else 1
	setScale(rec.IconPose, (1 + Motion.Hover.IconScale * hk) * punch)
	local ib = rec.IconBase
	setPosition(rec.Icon, UDim2.new(ib.X.Scale, ib.X.Offset, ib.Y.Scale - bob / G.TileH, ib.Y.Offset))
	setRotation(rec.Icon, tilt)
	-- the count stamps in after its tile; punches on PunchCount / Used
	local countAt = page.Base + rec.Delay + Motion.Entrance.Count
	local cl = if page.Animated then Motion.land(t - countAt, "Stamp") else REST
	local countPunch = if rec.PunchAt ~= nil then Motion.countPunch(t - rec.PunchAt) else 1
	if rec.PunchAt ~= nil and t - rec.PunchAt > Motion.punchEnd() then
		rec.PunchAt = nil
	end
	setScale(rec.CountPose, cl.Scale * countPunch)
	setVisible(rec.Count, shown and cl.Alpha > 0)
	-- NEW: pops after the count, wobbles every 3 s; shrinks away once seen
	local newOn = item.New or rec.SeenAt ~= nil
	if newOn then
		local nl = if page.Animated then Motion.land(t - countAt - Motion.Entrance.New, "Dot", -1) else REST
		local gone = if rec.SeenAt ~= nil then Motion.seenScale(t - rec.SeenAt) else 1
		if rec.SeenAt ~= nil and gone <= 0 then
			rec.SeenAt = nil
			newOn = false
		end
		setScale(rec.NewPose, nl.Scale * gone)
		setRotation(rec.New, -12 + (if item.New then Motion.newWobble(t - countAt) else 0))
		setVisible(rec.New, newOn and shown and nl.Alpha > 0)
	else
		setVisible(rec.New, false)
	end
	-- the light band: once on hover-enter, every 3 s on NEW tiles
	local sweep: number? = nil
	local kind = "Hover"
	if rec.HoverFrom ~= nil then
		sweep = Motion.hoverShine(t - rec.HoverFrom)
	elseif item.New and h < 0.05 then
		sweep = Motion.newShine(t - countAt)
		kind = "New"
	end
	if rec.Band ~= nil and rec.BandGradient ~= nil then
		if sweep ~= nil and shown then
			if rec.BandKind ~= kind then
				rec.BandKind = kind
				rec.BandGradient.Transparency = if kind == "New" then NEW_BAND else HOVER_BAND
			end
			rec.BandGradient.Offset = Vector2.new(Motion.shineOffset(sweep), 0)
			setVisible(rec.Band, true)
		else
			setVisible(rec.Band, false)
		end
	end
	-- a running boost's timer chip
	local left = if item.Boost ~= nil then InventoryModel.boostLeft(item, self._state.Boosts, self:_now()) else 0
	if left > 0 then
		if not rec.TimerOn then
			rec.TimerOn = true
			rec.TimerAt = if rec.Stepped and self:_shown() and (not page.Animated or t > countAt) then t else nil
		end
		local tl = if rec.TimerAt ~= nil then Motion.land(t - (rec.TimerAt :: number), "Stamp") else cl
		setScale(rec.TimerPose, tl.Scale)
		setText(rec.TimerLabel, InventoryModel.clock(left))
		setVisible(rec.Timer, shown and tl.Alpha > 0)
	else
		rec.TimerOn = false
		rec.TimerAt = nil
		setVisible(rec.Timer, false)
	end
	rec.Stepped = true
end

-- One page's sections, wells and tiles at time `t` (also right after a build / an in-place update, so the screen is
-- right before the next frame).
function Binder._stepPage(self: any, page: Page, t: number)
	do
		for _, section in page.Sections do
			local l = if page.Animated
				then Motion.land(t - page.Base - Motion.Entrance.Section * page.Factor, "Panel", 1, 0.85)
				else REST
			setScale(section.Pose, l.Scale)
			setVisible(section.Frame, l.Alpha > 0)
		end
		for _, well in page.Wells do
			local alpha = if page.Animated then Motion.land(t - page.Base - well.Delay * page.Factor, "Dot").Alpha else 1
			setVisible(well.Frame, alpha > 0)
			local bg = 1 - (1 - well.BaseBg) * alpha
			if math.abs(well.Frame.BackgroundTransparency - bg) > 1e-3 then
				well.Frame.BackgroundTransparency = bg
				if well.Stroke ~= nil then
					well.Stroke.Transparency = 1 - (1 - well.BaseStroke) * alpha
				end
			end
		end
		for _, rec in page.Tiles do
			self:_stepTile(page, rec, t)
		end
	end
end

function Binder._stepPages(self: any, t: number)
	local page = self._page
	if page ~= nil then
		self:_stepPage(page, t)
	end
	for i = #self._dying, 1, -1 do
		local old: Page = self._dying[i]
		local age = t - (old.GoneAt or t)
		if age >= Motion.gridDryEnd() then
			self:_destroyPage(old)
			table.remove(self._dying, i)
		else
			local d = Motion.gridDry(age)
			setScale(old.Scale, d.Scale)
			if old.Fade == nil then
				old.Fade = captureFade(old.Frame)
			end
			applyFade(old.Fade :: { FadeEntry }, d.Alpha)
		end
	end
end

------------------------------------------------------------------------------------------------
-- Tabs
------------------------------------------------------------------------------------------------

function Binder._applyTabLooks(self: any)
	local P = self._p
	for _, tab in self._tabs do
		local rec: ButtonRec = tab.Rec
		local selected = tab.Id == self._tab
		if rec.Gradient ~= nil then
			local seq = if selected then P.SelectedGradient else P.IdleGradient
			if typeof(seq) == "ColorSequence" then
				rec.Gradient.Color = seq
			end
		end
	end
end

function Binder._pressTab(self: any, tab: string, rec: ButtonRec)
	rec.PressAt = self._t
	if tab ~= self._tab then
		self:_spray(Motion.Sprays.Tab.Delay, false, rec.Button, LIME, Motion.Sprays.Tab)
	end
	self:SetTab(tab)
end

function Binder.SetTab(self: any, tab: string)
	if tab == self._tab or table.find(InventoryModel.Tabs, tab :: any) == nil then
		return
	end
	self._tab = tab
	self:_applyTabLooks()
	self:_replacePage(self:_shown() and self._page ~= nil)
end

function Binder.CycleTab(self: any, direction: number)
	local tabs = InventoryModel.Tabs
	local index = table.find(tabs, self._tab :: any) or 1
	local nextIndex = ((index - 1 + (if direction < 0 then -1 else 1)) % #tabs) + 1
	self:SetTab(tabs[nextIndex])
end

------------------------------------------------------------------------------------------------
-- Entrance (the screen's frame parts)
------------------------------------------------------------------------------------------------

function Binder._ent(self: any, delay: number, preset: string, sign: number?, from: number?): Pose
	local at = self._enterAt
	if at == nil then
		return REST
	end
	return Motion.land(self._t - at - delay, preset, sign, from)
end

function Binder._stepFrame(self: any, t: number)
	local P = self._p
	local E = Motion.Entrance
	local entering = self._enterAt ~= nil
	if entering and t - self._enterAt > 3 then
		self._enterAt = nil
		entering = false
		self._frameDirty = true
	end
	if entering or self._frameDirty then
		self._frameDirty = false
		local title = self:_ent(E.Title, "Splat", 1)
		setScale(P.HeadingPose, title.Scale)
		setRotation(P.Heading, P.HeadingRot + title.Rotation)
		setVisible(P.Heading, title.Alpha > 0)
		local currency = self:_ent(E.Currency, "Panel", 1, 0.8)
		setScale(P.CurrencyPose, currency.Scale)
		setVisible(P.Currency, currency.Alpha > 0)
		local panel = self:_ent(E.Panel, "Panel", 1, 0.94)
		setScale(P.PanelPose, panel.Scale)
		setVisible(P.Panel, panel.Alpha > 0)
		if self._back ~= nil then
			local back = self:_ent(E.Back, "Splat", -1)
			for _, scale in self._back.Scales do
				setScale(scale, back.Scale)
			end
			setRotation(self._back.Rec.Button, self._back.Rotation + back.Rotation)
			setVisible(self._back.Rec.Button, back.Alpha > 0)
		end
		local footer = if self._enterAt ~= nil then Motion.footerAlpha(t - self._enterAt) else 1
		setTextAlpha(P.FooterText, footer)
	end
	-- tabs: entrance x press, the hovered idle tab's label turns yellow
	for _, tab in self._tabs do
		local rec: ButtonRec = tab.Rec
		local l = self:_ent(Motion.tabDelay(tab.Index), "Dot", if tab.Index % 2 == 0 then -1 else 1)
		local press = if rec.PressAt ~= nil then Motion.press(t - rec.PressAt) else 1
		setScale(rec.FacePose, l.Scale * press)
		setVisible(rec.Face, l.Alpha > 0)
		setColor(rec.Small, if rec.Hot and tab.Id ~= self._tab then YELLOW else WHITE)
	end
end

------------------------------------------------------------------------------------------------
-- Currency
------------------------------------------------------------------------------------------------

function Binder._setCoins(self: any, value: number)
	local c = self._coins
	local target = math.max(0, math.floor(value))
	if target == c.To then
		return
	end
	if self:_shown() and c.At >= 0 then
		c.From = c.Shown
		c.At = self._t
	else
		c.From = target
		c.Shown = target
		c.At = self._t
		setText(self._p.CoinsText, InventoryModel.commas(target))
	end
	c.To = target
end

function Binder._stepCoins(self: any, t: number)
	local c = self._coins
	if c.Shown == c.To then
		return
	end
	local value = math.floor(Motion.countTo(c.From, c.To, t - c.At) + 0.5)
	if t - c.At >= 0.6 then
		value = c.To
	end
	c.Shown = value
	setText(self._p.CoinsText, InventoryModel.commas(value))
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
	for _, item in items do
		byId[item.Id] = item
	end
	self._byId = byId
	self:_setCoins(if type(s.Coins) == "number" then s.Coins else 0)
	setText(self._p.GemsText, InventoryModel.commas(if type(s.Gems) == "number" then s.Gems else 0))
	local key = InventoryModel.setKey(items, self._tab)
	local page = self._page
	if page == nil or page.Key ~= key then
		self:_replacePage(self:_shown() and page ~= nil)
	else
		for id, rec in page.ById do
			local item = byId[id]
			if item ~= nil then
				self:_updateTile(rec, item)
			end
		end
		local totals: { [string]: number } = {}
		for _, item in items do
			totals[item.Kind] = (totals[item.Kind] or 0) + item.Count
		end
		for _, section in page.Sections do
			setText(section.Badge, tostring(totals[section.Kind] or 0))
		end
		self:_stepPage(page, self._t)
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
		self:_refreshCard()
	end
	self:_applyLocks()
end

function Binder.PlayEntrance(self: any, now: number?)
	local at = if type(now) == "number" then now else self._t
	self:_closeNow()
	self._enterAt = at
	for _, old in self._dying do
		self:_destroyPage(old)
	end
	table.clear(self._dying)
	local old = self._page
	self._page = self:_buildPage(self._tab, at, 1, true)
	if old ~= nil then
		self:_destroyPage(old)
	end
	self:_placePage(self._page)
	self:_stepPage(self._page, self._t)
	self._frameDirty = true
end

------------------------------------------------------------------------------------------------
-- The pop-up card
------------------------------------------------------------------------------------------------

function Binder._pick(self: any, rec: TileRec)
	if self._card ~= nil or rec.Button.Parent == nil then
		return
	end
	local t = self._t
	rec.PressAt = t
	local k = self:_gridK()
	local slot = rec.Slot
	local spec = Motion.Bursts.Tile
	local height = if self._page ~= nil then self._page.Layout.Height else G.Height
	self:_burst(
		rec.Button.Parent :: GuiObject,
		UDim2.fromScale((slot.X + G.TileW / 2) / G.Width, (slot.Y + G.TileH / 2) / height),
		UDim2.fromOffset(spec.Size * k, spec.Size * k),
		rec.Item.Look.Top,
		spec.Art,
		rec.Button.ZIndex - 1
	)
	self:_spray(Motion.Sprays.Tile.Delay, false, rec.Button, rec.Item.Look.Top, Motion.Sprays.Tile)
	self:_openCard(rec.Id, rec, t + Motion.Card.Lead)
end

function Binder.OpenCard(self: any, itemId: string): boolean
	local page = self._page
	local rec = if page ~= nil then page.ById[itemId] else nil
	return self:_openCard(itemId, rec, self._t)
end

function Binder._openCard(self: any, itemId: string, from: TileRec?, at: number): boolean
	local item = self._byId[itemId]
	if item == nil then
		return false
	end
	if self._card ~= nil then
		self:_closeNow()
	end
	local P = self._p
	local card: Card = {
		Id = itemId,
		Item = item,
		View = if item.Kind == "Crate" then "Crate" else "Consumable",
		At = at,
		From = if from ~= nil then self:_stagePoint(from.Button) else P.CardBase,
		ViewAt = at,
		ViewSign = 0,
		CloseAt = nil,
		ThrowAt = nil,
		UsedAt = nil,
		Fade = nil,
		StampFade = nil,
		Model = nil,
		Rows = {},
		ListHeight = 0,
		BoostAt = nil,
		BoostOn = false,
		Thrown = false,
		Connections = {},
	}
	self._card = card
	for name, view in P.Views do
		setVisible(view, name == card.View)
		setPosition(view, P.ViewBase[name])
	end
	if P.Rim ~= nil then
		local g = gradientOf(P.Rim)
		if g ~= nil then
			g.Color = shade(item.Look.Top, item.Look.Bottom)
		end
	end
	if card.View == "Crate" then
		self:_fillCrate(card)
	else
		self:_fillConsumable(card)
	end
	setVisible(P.Popup, true)
	setVisible(P.Card, false)
	if P.Dim ~= nil then
		P.Dim.BackgroundTransparency = 1
		setVisible(P.Dim, true)
	end
	self:_applyLocks()
	safeCall(self._actions.Seen, itemId)
	return true
end

function Binder._fillShowcase(self: any, S: Showcase?, card: Card, aspect: number)
	if S == nil then
		return
	end
	local look = card.Item.Look
	for i, ray in S.RayFrames do
		ray.BackgroundColor3 = look.Top
		ray.BackgroundTransparency = if i % 2 == 0 then 0.84 else 0.95
	end
	if S.Glow ~= nil then
		S.Glow.ImageColor3 = look.Top
	end
	if S.OwnStroke ~= nil then
		S.OwnStroke.Color = look.Rim
	end
	setText(S.OwnText, InventoryModel.ownText(card.Item.Count))
	if S.Item ~= nil then
		card.Model = self:_icon(S.Item, card.Item, aspect, 0.95)
	end
end

function Binder._fillCrate(self: any, card: Card)
	local CV = self._p.Crate
	local item = card.Item
	setText(CV.TitleText, string.upper(item.Name))
	setText(CV.SubText, InventoryModel.crateSub(item.Id))
	self:_fillShowcase(CV.Showcase, card, 320 / 270)
	local odds = InventoryModel.odds(item.Id)
	for i, row in CV.Rows do
		local data = odds[i]
		row.Data = data
		setVisible(row.Row, data ~= nil)
		if data ~= nil then
			if row.Pill ~= nil then
				row.Pill.BackgroundColor3 = data.Color
			end
			setText(row.PillText, data.Label)
			if row.Fill ~= nil then
				row.Fill.BackgroundColor3 = data.Color
			end
			setText(row.Pct, data.Text)
		end
	end
	setText(CV.RefundText, InventoryModel.refundText(item.Id))
	self:_setNotice(nil)
end

function Binder._fillConsumable(self: any, card: Card)
	local UV = self._p.Consumable
	local item = card.Item
	setText(UV.TitleText, string.upper(item.Name))
	setText(UV.SubText, InventoryModel.consumableSub(item))
	setText(UV.DescText, item.Desc or "")
	setText(UV.StampText, InventoryModel.stampText(item))
	setVisible(UV.Stamp, false)
	self:_fillShowcase(UV.Showcase, card, 320 / 270)
	local status = InventoryModel.boostStatus(item, self._state.Boosts, self:_now())
	card.BoostOn = status ~= nil and status.Active
	card.BoostAt = nil
	self:_setNotice(nil)
	self:_refreshStatus(card)
end

function Binder._refreshStatus(self: any, card: Card)
	local UV = self._p.Consumable
	local notice = self._notice
	if notice ~= nil and notice.Where == "Status" then
		return
	end
	local status = InventoryModel.boostStatus(card.Item, self._state.Boosts, self:_now())
	setVisible(UV.Status, status ~= nil)
	if status ~= nil then
		setText(UV.StatusText, status.Text)
		setColor(UV.StatusText, UV.StatusColor)
		if status.Active and not card.BoostOn then
			card.BoostOn = true
			card.BoostAt = self._t
		elseif not status.Active then
			card.BoostOn = false
			card.BoostAt = nil
		end
	end
end

function Binder._refreshCard(self: any)
	local c = self._card
	if c == nil then
		return
	end
	local P = self._p
	local showcase = if c.Item.Kind == "Crate" then P.Crate.Showcase else P.Consumable.Showcase
	if showcase ~= nil then
		setText(showcase.OwnText, InventoryModel.ownText(c.Item.Count))
	end
	if c.Item.Kind == "Consumable" then
		self:_refreshStatus(c)
	end
end

function Binder._applyLocks(self: any)
	local c = self._card
	local have = if c ~= nil then c.Item.Count else 0
	local busy = self._busy or self._sending ~= nil
	local CV = self._p.Crate
	for _, rec in CV.Open do
		self:_setLock(rec, InventoryModel.openLock(have, rec.Count, busy))
	end
	local use = self._p.Consumable.Use
	if use ~= nil then
		local used = c ~= nil and c.UsedAt ~= nil
		self:_setLock(use, InventoryModel.useLock(have, busy or used))
	end
end

function Binder._setLock(_self: any, rec: ButtonRec, lock: Lock)
	local was = rec.Lock
	rec.Lock = lock
	if was.Locked == lock.Locked and was.Text == lock.Text then
		return
	end
	if rec.Gradient ~= nil and rec.BaseGradient ~= nil then
		rec.Gradient.Color = if lock.Locked then GREY else rec.BaseGradient
	end
	setText(rec.NeedText, lock.Text or "")
	setColor(rec.Big, if lock.Locked then LOCKED_TEXT else WHITE)
	if rec.Small ~= nil then
		rec.Small.TextTransparency = if lock.Locked then 0.25 else 0
	end
	UiFx.Button(rec.Button, {
		Sound = if lock.Locked then UiFx.Sounds.Error else UiFx.Sounds.Click,
		DripSound = if lock.Locked then false else UiFx.Sounds.Drip,
	})
end

function Binder._pressOpen(self: any, rec: ButtonRec)
	local c = self._card
	if c == nil or c.View ~= "Crate" or c.CloseAt ~= nil then
		return
	end
	local t = self._t
	if rec.Lock.Locked then
		rec.ShakeAt = t
		return
	end
	rec.PressAt = t
	local spec = Motion.Bursts.Button
	local view = self._p.Crate.View :: GuiObject
	self:_burst(
		guiAt(view, "Buttons") or view,
		self:_cardPoint(rec.Button),
		UDim2.fromScale(spec.Size / CARD_W, spec.Size / CARD_H),
		LIME,
		spec.Art,
		rec.Button.ZIndex - 1
	)
	self:_spray(Motion.Sprays.Button.Delay, true, rec.Button, LIME, Motion.Sprays.Button)
	self._sending = { Kind = "Open", At = t, Button = rec }
	self:_applyLocks()
	safeCall(self._actions.Open, c.Id, rec.Count)
end

function Binder._pressUse(self: any, rec: ButtonRec)
	local c = self._card
	if c == nil or c.View ~= "Consumable" or c.CloseAt ~= nil then
		return
	end
	local t = self._t
	if rec.Lock.Locked then
		rec.ShakeAt = t
		return
	end
	rec.PressAt = t
	local spec = Motion.Bursts.Use
	local view = self._p.Consumable.View :: GuiObject
	self:_burst(view, self:_cardPoint(rec.Button), UDim2.fromScale(spec.Size / CARD_W, spec.Size / CARD_H), LIME, spec.Art, rec.Button.ZIndex - 1)
	self:_spray(Motion.Sprays.Use.Delay, true, rec.Button, LIME, Motion.Sprays.Use)
	self._sending = { Kind = "Use", At = t, Button = rec }
	self:_applyLocks()
	safeCall(self._actions.Use, c.Id, nil)
end

-- A button's centre as a scale position in the card (its views are card-sized).
function Binder._cardPoint(self: any, object: GuiObject): UDim2
	local card = self._p.Card :: GuiObject
	local size = card.AbsoluteSize
	if size.X < 1 or size.Y < 1 then
		return UDim2.fromScale(0.5, 0.5)
	end
	local centre = object.AbsolutePosition + object.AbsoluteSize / 2 - card.AbsolutePosition
	return UDim2.fromScale(centre.X / size.X, centre.Y / size.Y)
end

function Binder._openContents(self: any)
	local c = self._card
	if c == nil or c.View ~= "Crate" or c.CloseAt ~= nil then
		return
	end
	local P = self._p
	local TV = P.Contents
	c.View = "Contents"
	c.ViewAt = self._t
	c.ViewSign = 1
	setVisible(P.Views.Crate, false)
	setVisible(P.Views.Contents, true)
	setText(TV.SubText, InventoryModel.contentsSub(c.Id))
	setText(TV.FineText, InventoryModel.finePrint(c.Id))
	if #c.Rows == 0 and TV.List ~= nil then
		self:_buildRows(c)
	end
	if TV.List ~= nil then
		TV.List.CanvasPosition = Vector2.zero
	end
end

function Binder._backToCrate(self: any)
	local c = self._card
	if c == nil or c.View ~= "Contents" or c.CloseAt ~= nil then
		return
	end
	local P = self._p
	c.View = "Crate"
	c.ViewAt = self._t
	c.ViewSign = -1
	setVisible(P.Views.Contents, false)
	setVisible(P.Views.Crate, true)
end

function Binder._buildRows(self: any, c: Card)
	local P = self._p
	local list = P.Contents.List :: ScrollingFrame
	local contents = InventoryModel.contents(c.Id, self._state.OwnedSkins)
	local y = LIST.Pad
	for index, data in contents.Rows do
		local template = if data.Kind == "Tier" then P.Templates.TierRow else P.Templates.SkinRow
		local frame = (template :: GuiObject):Clone()
		frame.Name = if data.Kind == "Tier" then "Tier_" .. data.Tier else "Skin_" .. (data.SkinId or tostring(index))
		mark(frame)
		frame.Visible = true
		frame.AnchorPoint = Vector2.zero
		local rec: RowRec = { Frame = frame, Data = data, Y = y, Index = index, Highlight = nil }
		if data.Kind == "Tier" then
			local pill = guiAt(frame, "Pill")
			if pill ~= nil then
				pill.BackgroundColor3 = data.Color
			end
			setText(labelAt(frame, "Pill"), data.Label or "")
			setText(labelAt(frame, "Info"), data.Info or "")
			local stars = labelAt(frame, "Stars")
			setText(stars, string.rep("\u{2605}", data.Stars or 1))
			setColor(stars, InventoryModel.Gold)
		else
			local well = guiAt(frame, "Well")
			if well ~= nil then
				well.BackgroundColor3 = data.Color:Lerp(Color3.new(0, 0, 0), 0.72)
				local stroke = strokeOf(well)
				if stroke ~= nil then
					stroke.Color = data.Color
					stroke.Transparency = 0.25
				end
			end
			local name = labelAt(frame, "SkinName")
			setText(name, data.Name or "")
			setColor(name, data.Color:Lerp(WHITE, 0.2))
			setText(labelAt(frame, "Sub"), data.Sub or "")
			setText(labelAt(frame, "Pct"), data.Pct or "")
			local owned = guiAt(frame, "Owned")
			setVisible(owned, data.Owned == true)
			setText(labelAt(frame, "Owned.Line"), data.OwnedText or "")
			local highlight = guiAt(frame, "Highlight")
			if highlight ~= nil then
				highlight.BackgroundColor3 = data.Color
				highlight.BackgroundTransparency = 0.86
				rec.Highlight = highlight
				table.insert(
					c.Connections,
					frame.MouseEnter:Connect(function()
						setVisible(highlight, true)
					end)
				)
				table.insert(
					c.Connections,
					frame.MouseLeave:Connect(function()
						setVisible(highlight, false)
					end)
				)
			end
		end
		frame.Parent = list
		if data.Kind == "Skin" then
			local gun = guiAt(frame, "Well.Gun")
			if gun ~= nil and data.ItemId ~= nil then
				pcall(WeaponModels.icon, gun, data.ItemId, data.SkinId)
				local icon = gun:FindFirstChild(WeaponModels.IconName)
				if icon ~= nil then
					mark(icon)
				end
			end
		end
		table.insert(c.Rows, rec)
		y += data.Height
	end
	c.ListHeight = y + LIST.Pad
	self:_placeRows()
end

function Binder._placeRows(self: any)
	local c = self._card
	local list = self._p.Contents.List
	if c == nil or list == nil or #c.Rows == 0 then
		return
	end
	local y = list.AbsoluteSize.Y
	local k = if y > 1 then y / LIST.Height else 1
	local w = list.AbsoluteSize.X
	for _, row in c.Rows do
		row.Frame.Size = UDim2.fromOffset(w, row.Data.Height * k)
		row.Frame.Position = UDim2.fromOffset(0, row.Y * k)
	end
	list.CanvasSize = UDim2.fromOffset(0, c.ListHeight * k)
end

function Binder.CloseCard(self: any)
	local c = self._card
	if c ~= nil and c.CloseAt == nil then
		c.CloseAt = math.max(self._t, c.At)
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

-- Closes the card at once (end of its dry, Reset, a new card).
function Binder._closeNow(self: any)
	local c = self._card
	if c == nil then
		return
	end
	self._card = nil
	local P = self._p
	restoreFade(c.Fade)
	restoreFade(c.StampFade)
	for _, connection in c.Connections do
		connection:Disconnect()
	end
	table.clear(c.Connections)
	for _, row in c.Rows do
		row.Frame:Destroy()
	end
	table.clear(c.Rows)
	local list = P.Contents.List
	if list ~= nil then
		list.CanvasSize = UDim2.fromOffset(0, 0)
	end
	for _, showcase in { P.Crate.Showcase, P.Consumable.Showcase } do
		local S = showcase :: Showcase?
		if S ~= nil then
			clearRuntime(S.Item)
			S.Frame.ClipsDescendants = S.Clips
			setVisible(S.Rays, true)
			setPosition(S.Item, S.ItemBase)
			setScale(S.ItemPose, 1)
			setRotation(S.Item, 0)
		end
	end
	setVisible(P.Consumable.Stamp, false)
	for name, view in P.Views do
		setPosition(view, P.ViewBase[name])
	end
	for _, rec in self:_cardButtons() do
		setPosition(rec.Button, rec.BasePosition)
		rec.ShakeAt = nil
		rec.PressAt = nil
	end
	setPosition(P.Card, P.CardBase)
	setScale(P.CardPose, 1)
	setVisible(P.Card, true)
	setVisible(P.Popup, false)
	if P.Dim ~= nil then
		P.Dim.BackgroundTransparency = P.DimBase
		setVisible(P.Dim, false)
	end
	self:_setNotice(nil)
	if self._sending ~= nil and self._sending.Kind == "Use" then
		self._sending = nil
	end
	self:_applyLocks()
end

function Binder._cardButtons(self: any): { ButtonRec }
	local out: { ButtonRec } = {}
	for _, rec in self._p.Crate.Buttons do
		table.insert(out, rec)
	end
	if self._p.Consumable.Use ~= nil then
		table.insert(out, self._p.Consumable.Use)
	end
	return out
end

function Binder._setNotice(self: any, notice: { Text: string, Until: number, Where: string }?)
	local P = self._p
	local old = self._notice
	self._notice = notice
	if old ~= nil and (notice == nil or notice.Where ~= old.Where) then
		if old.Where == "Hint" then
			setText(P.Crate.HintText, InventoryModel.HintText)
			setColor(P.Crate.HintText, P.Crate.HintColor)
		elseif self._card ~= nil and self._card.Item.Kind == "Consumable" then
			self:_refreshStatus(self._card)
		end
	end
	if notice ~= nil then
		if notice.Where == "Hint" then
			setText(P.Crate.HintText, notice.Text)
			setColor(P.Crate.HintText, InventoryScreen.NoticeColor)
		else
			setVisible(P.Consumable.Status, true)
			setText(P.Consumable.StatusText, notice.Text)
			setColor(P.Consumable.StatusText, InventoryScreen.NoticeColor)
		end
	end
end

function Binder._stepShowcase(self: any, S: Showcase?, c: Card, age: number, t: number, closing: boolean)
	if S == nil then
		return
	end
	local C = Motion.Card
	local throwScale, lift, bobOn = 1, 0, true
	if c.ThrowAt ~= nil then
		local th = Motion.throw(t - c.ThrowAt)
		throwScale, lift, bobOn = th.Scale, th.Lift, th.Bob
		if not c.Thrown then
			c.Thrown = true
			S.Frame.ClipsDescendants = false -- the crate leaps out of the box
			setVisible(S.Rays, false)
		end
	end
	local l = if closing then REST else Motion.cardPart(age, C.Item, "Splat")
	local usePunch = if c.UsedAt ~= nil then Motion.iconPunch(t - c.UsedAt, 1.25) else 1
	setScale(S.ItemPose, l.Scale * throwScale * usePunch)
	setRotation(S.Item, l.Rotation)
	setVisible(S.Item, closing or l.Alpha > 0)
	local bob = if bobOn then Motion.bob(t) else 0
	local base = S.ItemBase
	setPosition(S.Item, UDim2.new(base.X.Scale, base.X.Offset, base.Y.Scale - (bob + lift) / SHOWCASE_H, base.Y.Offset))
	if c.Model ~= nil and c.Model.Parent ~= nil then
		c.Model:PivotTo(CFrame.Angles(0, t * C.Turn, 0))
	end
	if closing then
		return
	end
	setRotation(S.Rays, Motion.raysTurn(t))
	if S.Glow ~= nil then
		S.Glow.ImageTransparency = 1 - 0.75 * Motion.glow(t)
	end
	for i, sparkle in S.Sparkles do
		local sp = Motion.sparkle(t, i)
		setScale(sparkle.Pose, sp.Scale)
		sparkle.Image.Rotation = sp.Rotation
		sparkle.Image.ImageTransparency = 1 - sp.Alpha
	end
	local own = Motion.cardPart(age, C.Own, "Dot")
	setScale(S.OwnPose, own.Scale)
	setVisible(S.Own, own.Alpha > 0)
end

function Binder._stepButton(self: any, rec: ButtonRec, l: Pose, t: number, kStage: number)
	local press = if rec.PressAt ~= nil then Motion.press(t - rec.PressAt) else 1
	setScale(rec.FacePose, l.Scale * press)
	setVisible(rec.Face, l.Alpha > 0)
	local landed = l.Alpha > 0
	setVisible(rec.LockIcon, landed and rec.Lock.Locked)
	setVisible(rec.Need, landed and rec.Lock.Text ~= nil)
	setColor(rec.Big, if rec.Lock.Locked then LOCKED_TEXT elseif rec.Hot then YELLOW else WHITE)
	local dx = 0
	if rec.ShakeAt ~= nil then
		local age = t - rec.ShakeAt
		if age >= Motion.ShakeEnd then
			rec.ShakeAt = nil
		else
			dx = Motion.lockShake(age) * kStage
		end
	end
	local b = rec.BasePosition
	setPosition(rec.Button, UDim2.new(b.X.Scale, b.X.Offset + dx, b.Y.Scale, b.Y.Offset))
end

function Binder._stepCard(self: any, t: number)
	local c = self._card
	if c == nil then
		return
	end
	local P = self._p
	local C = Motion.Card
	local age = t - c.At
	local closeAge = if c.CloseAt ~= nil then t - c.CloseAt else nil
	local closing = closeAge ~= nil and closeAge >= 0
	if c.UsedAt ~= nil and c.CloseAt == nil and t - c.UsedAt >= C.UseCloseAfter then
		c.CloseAt = t
		closeAge = 0
		closing = true
	end
	local pose = Motion.popup(age, closeAge)
	if pose.Done then
		self:_closeNow()
		return
	end
	local kStage = self:_stageK()
	setVisible(P.Card, age >= 0)
	setScale(P.CardPose, pose.Scale)
	local from, to = c.From, P.CardBase :: UDim2
	local u = pose.Move
	local shake = if c.ThrowAt ~= nil then Motion.cardShake(t - c.ThrowAt) * kStage else 0
	setPosition(
		P.Card,
		UDim2.new(
			from.X.Scale + (to.X.Scale - from.X.Scale) * u,
			from.X.Offset + (to.X.Offset - from.X.Offset) * u + shake,
			from.Y.Scale + (to.Y.Scale - from.Y.Scale) * u,
			from.Y.Offset + (to.Y.Offset - from.Y.Offset) * u
		)
	)
	if P.Dim ~= nil then
		local dim = 1 - pose.Dim
		if math.abs(P.Dim.BackgroundTransparency - dim) > 1e-3 then
			P.Dim.BackgroundTransparency = dim
		end
	end
	if closing then
		if c.Fade == nil then
			c.Fade = captureFade(P.Card)
		end
		applyFade(c.Fade :: { FadeEntry }, pose.Alpha)
	end
	-- the close button
	if self._close ~= nil and not closing then
		local cl = Motion.cardPart(age, C.Close, "Dot")
		for _, scale in self._close.Scales do
			setScale(scale, cl.Scale)
		end
		setVisible(self._close.Rec.Button, cl.Alpha > 0)
	end
	local vAge = t - c.ViewAt
	-- the open view slides in (VIEW / back)
	local view = P.Views[c.View]
	if view ~= nil then
		local slide = if c.ViewSign ~= 0 then Motion.viewSlide(vAge, c.ViewSign) else 0
		local base = P.ViewBase[c.View] :: UDim2
		setPosition(view, UDim2.new(base.X.Scale + slide / CARD_W, base.X.Offset, base.Y.Scale, base.Y.Offset))
	end
	if c.View == "Crate" then
		self:_stepCrateView(c, vAge, t, closing, kStage)
	elseif c.View == "Contents" then
		self:_stepContents(c, vAge, t, closing)
	else
		self:_stepConsumableView(c, vAge, t, closing, kStage)
	end
	local notice = self._notice
	if notice ~= nil and t >= notice.Until then
		self:_setNotice(nil)
	end
end

function Binder._stepTitle(_self: any, frame: GuiObject?, pose: UIScale?, sub: TextLabel?, age: number, delay: number)
	local C = Motion.Card
	local l = Motion.cardPart(age, delay, "Stamp")
	setScale(pose, l.Scale)
	setVisible(frame, l.Alpha > 0)
	setTextAlpha(sub, Motion.cardFade(age, C.Sub, C.SubFade))
end

function Binder._stepCrateView(self: any, c: Card, age: number, t: number, closing: boolean, kStage: number)
	local CV = self._p.Crate
	local C = Motion.Card
	self:_stepShowcase(CV.Showcase, c, age, t, closing)
	if closing then
		return
	end
	self:_stepTitle(CV.Title, CV.TitlePose, CV.SubText, age, C.Title)
	for i, row in CV.Rows do
		if row.Data ~= nil then
			local l = Motion.cardPart(age, C.OddsBase + (i - 1) * C.OddsStep, "Dot")
			setScale(row.PillPose, l.Scale)
			setVisible(row.Pill, l.Alpha > 0)
			local fill = Motion.oddsFill(age, i) * row.Data.Fill
			if row.Fill ~= nil then
				local size = UDim2.fromScale(math.max(fill, 0.001), 1)
				if row.Fill.Size ~= size then
					row.Fill.Size = size
				end
				setVisible(row.Fill, fill > 0.01)
			end
		end
	end
	local refund = Motion.cardFade(age, C.Refund, C.RefundFade)
	setTextAlpha(CV.RefundText, refund)
	local coin = CV.RefundCoin
	if coin ~= nil and coin:IsA("ImageLabel") then
		coin.ImageTransparency = 1 - refund
	end
	for i, rec in CV.Buttons do
		local delay = C.Buttons[math.min(i, #C.Buttons)]
		local l = Motion.cardPart(age, delay, "Stamp", if i == 3 then -1 else 1)
		self:_stepButton(rec, l, t, kStage)
	end
end

function Binder._stepContents(self: any, c: Card, age: number, t: number, closing: boolean)
	local TV = self._p.Contents
	if closing then
		return
	end
	local l = Motion.cardPart(age, Motion.Card.ContentsTitle, "Stamp")
	setScale(TV.TitlePose, l.Scale)
	setVisible(TV.Title, l.Alpha > 0)
	if TV.Back ~= nil then
		local b = Motion.cardPart(age, Motion.Card.BackPill, "Dot", -1)
		local press = if TV.Back.PressAt ~= nil then Motion.press(t - TV.Back.PressAt) else 1
		setScale(TV.Back.FacePose, b.Scale * press)
		setVisible(TV.Back.Face, b.Alpha > 0)
	end
	local list = TV.List
	local k = if list ~= nil and list.AbsoluteSize.Y > 1 then list.AbsoluteSize.Y / LIST.Height else 1
	for index, row in c.Rows do
		local r = Motion.rowIn(age, index)
		setVisible(row.Frame, r.Alpha > 0)
		setPosition(row.Frame, UDim2.fromOffset(r.Slide * k, row.Y * k))
	end
end

function Binder._stepConsumableView(self: any, c: Card, age: number, t: number, closing: boolean, kStage: number)
	local UV = self._p.Consumable
	local C = Motion.Card
	self:_stepShowcase(UV.Showcase, c, age, t, closing)
	if closing then
		return
	end
	self:_stepTitle(UV.Title, UV.TitlePose, UV.SubText, age, C.Title)
	-- the boost bar: live time left; fills over 0.6 s when it starts
	if self._notice == nil or self._notice.Where ~= "Status" then
		local status = InventoryModel.boostStatus(c.Item, self._state.Boosts, self:_now())
		if status ~= nil then
			setText(UV.StatusText, status.Text)
			if status.Active and not c.BoostOn then
				c.BoostOn = true
				c.BoostAt = t
			elseif not status.Active then
				c.BoostOn = false
			end
			local grow = if c.BoostAt ~= nil then Motion.statusFill(t - c.BoostAt) else 1
			local fill = 0.98 * status.Fill * grow
			if UV.StatusFill ~= nil then
				local size = UDim2.new(math.max(fill, 0.001), 0, UV.StatusFill.Size.Y.Scale, UV.StatusFill.Size.Y.Offset)
				if UV.StatusFill.Size ~= size then
					UV.StatusFill.Size = size
				end
				setVisible(UV.StatusFill, fill > 0.01)
			end
		end
	end
	if UV.Use ~= nil then
		self:_stepButton(UV.Use, Motion.cardPart(age, C.Use, "Stamp"), t, kStage)
	end
	-- ACTIVE! / REROLLED!
	if c.UsedAt ~= nil and UV.Stamp ~= nil then
		local sp = Motion.stamp(t - c.UsedAt)
		setScale(UV.StampPose, sp.Scale)
		setRotation(UV.Stamp, sp.Rotation)
		setVisible(UV.Stamp, sp.Alpha > 0.01)
		if c.StampFade == nil then
			c.StampFade = captureFade(UV.Stamp)
		end
		applyFade(c.StampFade :: { FadeEntry }, sp.Alpha)
	end
end

------------------------------------------------------------------------------------------------
-- Results from the controller
------------------------------------------------------------------------------------------------

function Binder.Throw(self: any, itemId: string): number
	local c = self._card
	if self._sending ~= nil and self._sending.Kind == "Open" then
		self._sending = nil
	end
	if c == nil or c.Id ~= itemId or c.Item.Kind ~= "Crate" then
		self:_applyLocks()
		return 0
	end
	local t = self._t
	if c.View ~= "Crate" then
		self:_backToCrate()
	end
	if c.ThrowAt == nil then
		c.ThrowAt = t
		c.CloseAt = t + Motion.Throw.CloseAfter
	end
	self:_applyLocks()
	return math.max(0, (c.CloseAt :: number) + Motion.closeEnd() - t)
end

function Binder.Feedback(self: any, kind: string, itemId: string, text: string?)
	local t = self._t
	local c = self._card
	local P = self._p
	if kind == "OpenRefused" then
		local sending = self._sending
		self._sending = nil
		local rec: ButtonRec? = if sending ~= nil then sending.Button else nil
		if rec == nil then
			rec = P.Crate.Open[1]
		end
		if rec ~= nil then
			rec.ShakeAt = t
		end
		if c ~= nil and c.Id == itemId then
			self:_setNotice({ Text = text or "Couldn't open it - try again.", Until = t + Motion.Card.NoticeFor, Where = "Hint" })
		end
	elseif kind == "UseRefused" then
		self._sending = nil
		local use = P.Consumable.Use
		if use ~= nil then
			use.ShakeAt = t
		end
		if c ~= nil and c.Id == itemId then
			self:_setNotice({ Text = text or "Couldn't use it - try again.", Until = t + Motion.Card.NoticeFor, Where = "Status" })
		end
	elseif kind == "Used" then
		self._sending = nil
		if c ~= nil and c.Id == itemId and c.View == "Consumable" and c.UsedAt == nil then
			c.UsedAt = t
			setText(P.Consumable.StampText, InventoryModel.stampText(c.Item))
		end
		local page = self._page
		local rec = if page ~= nil then page.ById[itemId] else nil
		if rec ~= nil then
			rec.PunchAt = t
		end
	end
	self:_applyLocks()
end

function Binder.PunchCount(self: any, itemId: string)
	local page = self._page
	local rec = if page ~= nil then page.ById[itemId] else nil
	if rec ~= nil then
		rec.PunchAt = self._t
	end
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
	if sending ~= nil and t - sending.At > InventoryScreen.SendTimeout then
		self._sending = nil
		self:_applyLocks()
	end
	self:_stepFrame(t)
	self:_stepPages(t)
	self:_stepCard(t)
	self:_stepCoins(t)
	self:_stepInk(t)
	if self._back ~= nil then
		setColor(self._back.Title, if self._back.Rec.Hot then YELLOW else WHITE)
	end
end

function Binder.Reset(self: any)
	self:_closeNow()
	self._sending = nil
	self._enterAt = nil
	self._frameDirty = true
	for _, old in self._dying do
		self:_destroyPage(old)
	end
	table.clear(self._dying)
	local page = self._page
	if page ~= nil then
		page.Animated = false
		for _, rec in page.Tiles do
			rec.HoverFrom = nil
			rec.LeaveAt = nil
			rec.PressAt = nil
			rec.PunchAt = nil
		end
	end
	for _, burst in self._bursts do
		burst.Image:Destroy()
	end
	table.clear(self._bursts)
	table.clear(self._pending)
	self._sprayLow:Clear()
	self._sprayTop:Clear()
	for _, tab in self._tabs do
		tab.Rec.PressAt = nil
	end
	self:_applyLocks()
	self:_stepFrame(self._t)
	self:_stepPages(self._t)
end

function Binder.GetDefault(self: any): GuiObject?
	local page = self._page
	if page ~= nil and #page.Tiles > 0 then
		return page.Tiles[1].Button
	end
	local first = self._tabs[1]
	return if first ~= nil then first.Rec.Button else nil
end

function Binder.Inspect(self: any): { [string]: any }
	local P = self._p
	local page: Page? = self._page
	local items = {}
	local counts, timers, news = {}, {}, {}
	if page ~= nil then
		for _, rec in page.Tiles do
			table.insert(items, { Id = rec.Id, Kind = rec.Item.Kind, Count = rec.Item.Count, New = rec.Item.New })
			counts[rec.Id] = if rec.CountLabel ~= nil then rec.CountLabel.Text else nil
			news[rec.Id] = rec.New ~= nil and rec.New.Visible
			if rec.Timer ~= nil and rec.Timer.Visible and rec.TimerLabel ~= nil then
				timers[rec.Id] = rec.TimerLabel.Text
			end
		end
	end
	local sections = {}
	if page ~= nil then
		for _, section in page.Sections do
			table.insert(sections, {
				Kind = section.Kind,
				Label = (labelAt(section.Frame, "Label") :: TextLabel).Text,
				Count = if section.Badge ~= nil then section.Badge.Text else nil,
			})
		end
	end
	local locks = {}
	for _, rec in P.Crate.Open do
		locks[rec.Name] = { Locked = rec.Lock.Locked, Text = rec.Lock.Text }
	end
	if P.Consumable.Use ~= nil then
		locks.UseBtn = { Locked = P.Consumable.Use.Lock.Locked, Text = P.Consumable.Use.Lock.Text }
	end
	local c: Card? = self._card
	local cardInfo = nil
	if c ~= nil then
		local view = if c.Item.Kind == "Crate" then P.Crate else P.Consumable
		cardInfo = {
			Item = c.Id,
			View = c.View,
			Closing = c.CloseAt ~= nil,
			Throwing = c.ThrowAt ~= nil,
			Used = c.UsedAt ~= nil,
			Title = if view.TitleText ~= nil then view.TitleText.Text else nil,
			Sub = if view.SubText ~= nil then view.SubText.Text else nil,
			Own = if view.Showcase ~= nil and view.Showcase.OwnText ~= nil then view.Showcase.OwnText.Text else nil,
			Rows = #c.Rows,
			Status = if P.Consumable.StatusText ~= nil and P.Consumable.Status ~= nil and P.Consumable.Status.Visible
				then P.Consumable.StatusText.Text
				else nil,
			Model = c.Model ~= nil,
		}
	end
	return {
		Tab = self._tab,
		Items = items,
		Order = if page ~= nil then table.clone(page.Order) else {},
		Tiles = if page ~= nil then #page.Tiles else 0,
		Wells = if page ~= nil then #page.Wells else 0,
		Sections = sections,
		Empty = P.Empty ~= nil and P.Empty.Visible,
		Pages = (if page ~= nil then 1 else 0) + #self._dying,
		Animated = page ~= nil and page.Animated,
		Counts = counts,
		Timers = timers,
		New = news,
		Card = cardInfo,
		Locks = locks,
		Busy = self._busy,
		Sending = if self._sending ~= nil then self._sending.Kind else nil,
		Coins = if P.CoinsText ~= nil then P.CoinsText.Text else nil,
		Gems = if P.GemsText ~= nil then P.GemsText.Text else nil,
		Notice = if self._notice ~= nil then self._notice.Text else nil,
		Entrance = self._enterAt ~= nil,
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
	for _, old in self._dying do
		self:_destroyPage(old)
	end
	table.clear(self._dying)
	if self._page ~= nil then
		self:_destroyPage(self._page)
		self._page = nil
	end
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
end

return table.freeze(InventoryScreen)
