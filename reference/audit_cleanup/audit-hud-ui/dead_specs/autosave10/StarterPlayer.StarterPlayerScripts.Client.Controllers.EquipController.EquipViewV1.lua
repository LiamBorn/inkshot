--!strict
--[[
	EquipView — the binder for StarterGui.UI.EquipScreen (reference/equip_frame/PLAN.md §4, §6). It reads the template's
	parts, copies its Tile prototype per choice, and draws an EquipModel state every frame with the EquipMotion curves:
	entrance (InkSplat look, 1/4 speed), hover / press / pick flight / slot landing / outline pop / row swap / quick
	loadout flip / ready / close (full speed), team-ink droplets (InkSplat.Spray) and rings.

	  EquipView.new(gui, options) -> View        options = { Ink: Color3, OnPick(k), OnSlot(step), OnQuick(i), OnSpawn(), OnBack() }
	  :Open(state, info, now)     info = { Mode = "Respawn" | "Join", Header = string }
	  :Refresh(state, now)        state changed outside a pick (a profile view, a reset)
	  :Picked(state, step, k, result, now)       the motion of a pick (flight, landing, skips, next row / ready)
	  :Quick(state, index, now)   :Saved(index, now)   :Refused(now)   :Close(now)   :Step(now, dt)   :Destroy()
	  :Inspect() -> { ... }

	Motion lives on a UIScale named "EquipMotion" on each part's root (never a second UIScale on one object: the UiFx
	buttons keep theirs on the Face). Authored positions, sizes and rotations are read once at bind.

	Phones (the gui under EquipView.PhoneHeight px tall, LobbyScreen.Hud's rule; re-checked when its size changes): every
	part with a "TouchPosition" / "TouchSize" (UDim2) attribute moves / resizes there, "TouchHidden" parts hide (the
	Description line), like GameplayScreen's device layouts; the slot and tile centres follow (Choices "TouchSpacing").
	The phone layout keeps the frame above the death card even when Roblox's top bar shrinks the board
	(reference/equip_frame/build/B_phone/NOTES.md).
	Owner: equip frame build, 2026-10-13.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local EquipModel = require(script.Parent.EquipModel)
local EquipMotion = require(script.Parent.EquipMotion)

local Controllers = script.Parent.Parent -- Controllers (EquipController's parent)
local Client = Controllers.Parent
local UiFx = require(Client.UI.UiFx)
local InkSplat = require(Client.UI.InkSplat)
local WeaponModels = require(Controllers.LobbyController.WeaponModels)
local Common = require(Controllers.LobbyController.Common) -- fitScreenTopbar: clear of Roblox's top bar
local Icons = require(Controllers.UIController.UI.Icons)
local Catalog = require(Controllers.UIController.Catalog)

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)

local EquipView = {}
EquipView.__index = EquipView

local T = EquipMotion.T
local P = EquipMotion.Presets
local W, H = 1920, 1080

EquipView.PhoneHeight = 500 -- px: a shorter screen is a phone (LobbyScreen.Hud.PhoneHeight)
-- the desktop layout of the slot row and the choice row (design px; phones read the template's Touch* attributes)
local DESK_GRID = table.freeze({ X = 960, Y = 582, W = 1150, H = 190, Spacing = 190 }) -- (2026-10-13) 22 px up: a hovered tile cleared the death card's top

-- Pictures that are not gun renders: the HUD ability bar's white icons and the shop's dice.
EquipView.Images = {
	InkTempest = "rbxassetid://91607049072825", -- the rain cloud (HUD ability slot 1)
	TidalSlam = "rbxassetid://77976707559129", -- the splash (HUD ability slots 2-3)
	Random = "rbxassetid://93019946411126", -- the shop's dice (WeaponShopScreen Owned1Btn.Icon)
}
EquipView.Tilt = { Tile = -8, Slot = -6, Card = -8 }
-- The Description line's class word and the lines UIController.Catalog has no entry for.
EquipView.Classes = {
	InkAK = "Assault Rifle", InkBurstRifle = "Burst Rifle", InkShotgun = "Shotgun", InkSniper = "Sniper",
	InkPistol = "Pistol", InkGrenade = "Grenade", InkRPG = "Launcher", TidalSlam = "Ability", InkTempest = "Ability",
}
EquipView.Lines = {
	InkGrenade = "Bounces, then bursts a second after landing. Costs half your ink.",
	TidalSlam = "Leap up and slam down: big damage close in.",
	InkTempest = "Throw a storm cloud that rains ink on everyone under it.",
	Random = "Rolls one of your owned picks for this category every life.",
}

type Anim = {
	Root: GuiObject,
	ParentHeight: number, -- the root's parent in design px (its Position.Y scale is relative to it)
	Scale: UIScale,
	BasePos: UDim2,
	BaseSize: UDim2, -- the layout's size (phone or desktop); the flip squeezes its width
	Squeezed: boolean,
	Hidden: boolean, -- a "TouchHidden" part on a phone
	BaseRot: number,
	Appear: { At: number, Preset: any, Ts: number, Sign: number, From: number? }?,
	Leave: { At: number, Ts: number }?,
	Hover: number,
	HoverTarget: number,
	PressAt: number,
	PunchAt: number,
	Peak: number,
	FlipAt: number,
	OnFlip: (() -> ())?,
	Lift: number,
	HoverScale: number,
}

local function anim(root: GuiObject, parentHeight: number?): Anim
	local scale = root:FindFirstChild("EquipMotion")
	if scale == nil or not scale:IsA("UIScale") then
		local made = Instance.new("UIScale")
		made.Name = "EquipMotion"
		made.Parent = root
		scale = made
	end
	return {
		Root = root,
		ParentHeight = parentHeight or H,
		Scale = scale :: UIScale,
		BasePos = root.Position,
		BaseSize = root.Size,
		Squeezed = false,
		Hidden = false,
		BaseRot = root.Rotation,
		Appear = nil,
		Leave = nil,
		Hover = 0,
		HoverTarget = 0,
		PressAt = -math.huge,
		PunchAt = -math.huge,
		Peak = 1.12,
		FlipAt = -math.huge,
		OnFlip = nil,
		Lift = T.HoverLift,
		HoverScale = T.HoverScale - 1,
	}
end

local function land(a: Anim, at: number, preset: any, ts: number, sign: number?, from: number?)
	a.Appear = { At = at, Preset = preset, Ts = ts, Sign = sign or 1, From = from }
	a.Leave = nil
end

-- a text pair (Shadow + Text), or a plain label
local function setText(holder: Instance?, text: string)
	if holder == nil then
		return
	end
	if holder:IsA("TextLabel") or holder:IsA("TextButton") then
		(holder :: any).Text = text
		return
	end
	for _, child in holder:GetChildren() do
		if child:IsA("TextLabel") then
			child.Text = text
		end
	end
end

local function textColor(holder: Instance?, color: Color3)
	local text = if holder ~= nil then holder:FindFirstChild("Text") else nil
	if text ~= nil and text:IsA("TextLabel") then
		text.TextColor3 = color
	end
end

local function itemName(itemId: string): string
	if itemId == EquipModel.Random then
		return "Random"
	end
	local item = (ItemCatalog.Items :: any)[itemId]
	if type(item) == "table" and type(item.DisplayName) == "string" then
		return item.DisplayName
	end
	return (string.gsub(itemId, "(%l)(%u)", "%1 %2"))
end
EquipView.itemName = itemName

local function isSpecial(itemId: string): boolean
	local item = (ItemCatalog.Items :: any)[itemId]
	return type(item) == "table" and item.Kind == "Special"
end

-- a face's picture: a gun render, or an image (abilities, Random), or a pictogram
local function setPicture(face: Instance, itemId: string, skinId: string?, tilt: number)
	local render = face:FindFirstChild("Render")
	local icon = face:FindFirstChild("Icon")
	local image = EquipView.Images[itemId]
	local special = isSpecial(itemId)
	if render ~= nil and render:IsA("GuiObject") then
		local pictogram = render:FindFirstChild("Pictogram")
		if itemId == EquipModel.Random or special then
			WeaponModels.icon(render, nil)
			if image == nil and special then
				if pictogram == nil then
					local made = Icons.create(render, Icons.forSpecial(itemId), Color3.new(1, 1, 1))
					made.Name = "Pictogram"
				else
					Icons.set(pictogram :: Frame, Icons.forSpecial(itemId), Color3.new(1, 1, 1))
				end
			elseif pictogram ~= nil then
				pictogram:Destroy()
			end
		else
			if pictogram ~= nil then
				pictogram:Destroy()
			end
			WeaponModels.icon(render, itemId, skinId, tilt)
		end
	end
	if icon ~= nil and icon:IsA("ImageLabel") then
		icon.Image = image or ""
		icon.Visible = image ~= nil
	end
end
EquipView.setPicture = setPicture

local function setCurrent(face: Instance, on: boolean)
	local check = face:FindFirstChild("Check")
	if check ~= nil and check:IsA("GuiObject") then
		check.Visible = on
	end
	local glow = face:FindFirstChild("Glow")
	if glow ~= nil then
		(glow :: any).Transparency = if on then 0.55 else 1
	end
	local outline = face:FindFirstChild("Outline")
	local stroke = if outline ~= nil then outline:FindFirstChildOfClass("UIStroke") else nil
	if outline ~= nil and stroke ~= nil then
		local color = outline:GetAttribute(if on then "SelectedColor" else "NormalColor")
		local transparency = outline:GetAttribute(if on then "SelectedTransparency" else "NormalTransparency")
		if typeof(color) == "Color3" then
			stroke.Color = color
		end
		if type(transparency) == "number" then
			stroke.Transparency = transparency
		end
	end
end

-- descendants' authored transparencies, for fading runtime copies (strong table, cleared when they go)
local function fadeTree(cache: { [Instance]: { [string]: number } }, root: Instance, alpha: number)
	for _, d in root:GetDescendants() do
		local base = cache[d]
		if base == nil then
			base = {}
			if d:IsA("GuiObject") then
				base.BackgroundTransparency = d.BackgroundTransparency
			end
			if d:IsA("ImageLabel") or d:IsA("ImageButton") then
				base.ImageTransparency = (d :: any).ImageTransparency
			end
			if d:IsA("TextLabel") then
				base.TextTransparency = d.TextTransparency
			end
			if d:IsA("UIStroke") then
				base.Transparency = d.Transparency
			end
			if d:IsA("ViewportFrame") then
				base.ImageTransparency = d.ImageTransparency
			end
			cache[d] = base
		end
		for prop, value in base do
			(d :: any)[prop] = 1 - (1 - value) * alpha
		end
	end
end

-- (B_phone) a part's two layouts: as authored, and its "TouchPosition" / "TouchSize" / "TouchHidden" attributes
type Layout = {
	Frame: GuiObject,
	Position: UDim2,
	Size: UDim2,
	TouchPosition: UDim2,
	TouchSize: UDim2,
	Hidden: boolean,
	Path: { string }, -- names from the collected root (the tile prototype's parts are found again in each copy)
}

local function layoutOf(object: GuiObject, path: { string }): Layout?
	local position, size = object:GetAttribute("TouchPosition"), object:GetAttribute("TouchSize")
	local hidden = object:GetAttribute("TouchHidden") == true
	if typeof(position) ~= "UDim2" and typeof(size) ~= "UDim2" and not hidden then
		return nil
	end
	return {
		Frame = object,
		Position = object.Position,
		Size = object.Size,
		TouchPosition = if typeof(position) == "UDim2" then position else object.Position,
		TouchSize = if typeof(size) == "UDim2" then size else object.Size,
		Hidden = hidden,
		Path = table.clone(path),
	}
end

-- every part under `root` (itself included) with a phone layout; `skip`'s subtree is left out
local function collectLayouts(root: Instance, skip: Instance?): { Layout }
	local list: { Layout } = {}
	local path: { string } = {}
	local function visit(object: Instance)
		if object == skip then
			return
		end
		if object:IsA("GuiObject") then
			local layout = layoutOf(object, path)
			if layout ~= nil then
				table.insert(list, layout)
			end
		end
		for _, child in object:GetChildren() do
			table.insert(path, child.Name)
			visit(child)
			table.remove(path)
		end
	end
	visit(root)
	return list
end

local function resolve(root: Instance, path: { string }): Instance?
	local current: Instance? = root
	for _, name in path do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(name)
	end
	return current
end

-- a board child's position / size in design px
local function designPoint(position: UDim2): Vector2
	return Vector2.new(position.X.Scale * W + position.X.Offset, position.Y.Scale * H + position.Y.Offset)
end

export type Options = {
	Ink: Color3?,
	OnPick: ((k: number) -> ())?,
	OnSlot: ((step: number) -> ())?,
	OnQuick: ((index: number) -> ())?,
	OnSpawn: (() -> ())?,
	OnBack: (() -> ())?,
}

function EquipView.new(gui: ScreenGui, options: Options): any
	local screen = gui:WaitForChild("Screen", 5) :: Frame
	local board = screen:FindFirstChild("Board") :: Frame
	assert(board ~= nil, "EquipScreen: Screen.Board missing")
	local self = setmetatable({}, EquipView) :: any
	self.Gui = gui
	self.Board = board
	self.Backdrop = screen:FindFirstChild("Backdrop")
	self.Options = options
	self.Ink = options.Ink or Color3.fromRGB(255, 138, 20)
	self.Connections = {}
	self.Anims = {} :: { Anim }
	self.Tiles = {} :: { any }
	self.Dying = {} :: { any }
	self.Flyers = {} :: { any }
	self.Rings = {} :: { any }
	self.Tags = {} :: { any }
	self.Timers = {} :: { { At: number, Fn: () -> () } }
	self.FadeCache = {} :: { [Instance]: { [string]: number } }
	self.State = nil
	self.Mode = "Respawn"
	self.IsOpen = false
	self.HoverIndex = 0
	self.AnimOf = {} :: { [GuiObject]: Anim }
	self.Phone = false
	self.Grid = DESK_GRID
	self.SlotScale = 1 -- slot / tile size against the desktop's 128 / 164 px (rings, flyer, tags, droplets)
	self.TileScale = 1

	local function keep(a: Anim): Anim
		table.insert(self.Anims, a)
		self.AnimOf[a.Root] = a
		return a
	end

	self.Header = keep(anim(board:FindFirstChild("Header") :: GuiObject))
	self.Slots = {}
	for i = 1, 4 do
		local root = board:FindFirstChild("Slot" .. i) :: GuiObject
		local a = keep(anim(root))
		a.HoverScale = 0.06
		a.Lift = 3
		local face = root:FindFirstChild("Face") :: GuiButton
		self.Slots[i] = { Anim = a, Root = root, Face = face, Caption = root:FindFirstChild("Caption"), Name = root:FindFirstChild("ItemName") }
		local handle = UiFx.Button(face, { HoverScale = 1, PressScale = 1 })
		table.insert(self.Connections, handle.Activated:Connect(function()
			a.PressAt = self.Now or 0
			if options.OnSlot ~= nil then
				options.OnSlot(i)
			end
		end))
		table.insert(self.Connections, handle.StateChanged:Connect(function(visual: string)
			a.HoverTarget = if visual == "Hot" or visual == "Pressed" then 1 else 0
		end))
	end
	self.Outline = keep(anim(board:FindFirstChild("Outline") :: GuiObject))
	self.Outline.Lift = 0
	self.Outline.HoverScale = 0
	self.OutlineFrom = nil :: UDim2?
	self.OutlineMoveAt = -math.huge
	self.Category = keep(anim(board:FindFirstChild("Category") :: GuiObject))
	self.Description = keep(anim(board:FindFirstChild("Description") :: GuiObject))
	local choices = board:FindFirstChild("Choices") :: Frame
	self.Choices = choices
	local proto = choices:FindFirstChild("Tile") :: Frame
	self.TileProto = proto:Clone() -- copied before any fade can record it (Transitions gotcha)
	self.TileProto.Visible = true
	proto.Visible = false
	self.TileSize = proto.Size
	self.QuickPanel = keep(anim(board:FindFirstChild("QuickLoadouts") :: GuiObject))
	local quick = board:FindFirstChild("QuickLoadouts") :: Frame
	self.QuickTitle = quick:FindFirstChild("Title")
	self.QuickHint = quick:FindFirstChild("Hint")
	self.Cards = {}
	local looks = screen:FindFirstChild("Looks")
	local selectedLook = if looks ~= nil then looks:FindFirstChild("CardSelected") else nil
	for i = 1, 4 do
		local root = quick:FindFirstChild("Loadout" .. i) :: GuiObject
		local a = keep(anim(root, 460))
		a.HoverScale = 0.05
		a.Lift = 2
		local face = root:FindFirstChild("Face") :: GuiButton
		local card = { Anim = a, Root = root, Face = face, Look = {} :: { [string]: any } }
		-- the normal look (as authored) and the LOADOUTS screen's selected one (Looks.CardSelected)
		local gradient = face:FindFirstChildOfClass("UIGradient")
		local outline = face:FindFirstChild("Outline")
		local stroke = if outline ~= nil then outline:FindFirstChildOfClass("UIStroke") else nil
		local glow = face:FindFirstChild("Glow")
		card.Look.Normal = {
			Gradient = if gradient ~= nil then gradient.Color else nil,
			Stroke = if stroke ~= nil then { stroke.Color, stroke.Transparency, stroke:GetAttribute("BaseThickness") } else nil,
			Glow = if glow ~= nil then (glow :: any).Transparency else nil,
		}
		if selectedLook ~= nil then
			local sg = selectedLook:FindFirstChildOfClass("UIGradient")
			local so = selectedLook:FindFirstChild("Outline")
			local ss = if so ~= nil then so:FindFirstChildOfClass("UIStroke") else nil
			local sglow = selectedLook:FindFirstChild("Glow")
			card.Look.Selected = {
				Gradient = if sg ~= nil then sg.Color else nil,
				Stroke = if ss ~= nil then { ss.Color, ss.Transparency, ss:GetAttribute("BaseThickness") } else nil,
				Glow = if sglow ~= nil then (sglow :: any).Transparency else nil,
			}
		end
		local handle = UiFx.Button(face, { HoverScale = 1, PressScale = 1 })
		table.insert(self.Connections, handle.Activated:Connect(function()
			a.PressAt = self.Now or 0
			if options.OnQuick ~= nil then
				options.OnQuick(i)
			end
		end))
		table.insert(self.Connections, handle.StateChanged:Connect(function(visual: string)
			a.HoverTarget = if visual == "Hot" or visual == "Pressed" then 1 else 0
		end))
		self.Cards[i] = card
	end
	local spawnBtn = board:FindFirstChild("SpawnBtn")
	local backBtn = board:FindFirstChild("BackBtn")
	self.SpawnBtn = if spawnBtn ~= nil then keep(anim(spawnBtn :: GuiObject)) else nil
	self.BackBtn = if backBtn ~= nil then keep(anim(backBtn :: GuiObject)) else nil
	if spawnBtn ~= nil and spawnBtn:IsA("GuiButton") then
		local handle = UiFx.Button(spawnBtn, { HoverScale = 1.04, PressScale = 0.95, DripStyle = "Ooze" } :: any)
		table.insert(self.Connections, handle.Activated:Connect(function()
			if options.OnSpawn ~= nil then
				options.OnSpawn()
			end
		end))
	end
	if backBtn ~= nil and backBtn:IsA("GuiButton") then
		local handle = UiFx.Button(backBtn, { Sound = UiFx.Sounds.Back } :: any)
		table.insert(self.Connections, handle.Activated:Connect(function()
			if options.OnBack ~= nil then
				options.OnBack()
			end
		end))
	end
	-- (B_phone) phones: the parts' Touch* layouts (the tile prototype's apply to each copy), now and on every resize
	self.Layouts = collectLayouts(screen, proto)
	self.TileLayouts = collectLayouts(self.TileProto)
	self:_layout(true)
	table.insert(self.Connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_layout(false)
	end))
	-- like the lobby screens: when a part would sit under Roblox's top bar (phones), the whole content moves below it
	local okTop, topbar = pcall(Common.fitScreenTopbar, gui, {})
	self.Topbar = if okTop then topbar else nil
	-- droplets and rings go on a layer over the board
	self.InkLayer = InkSplat.layer(board, "EquipInk", 30)
	self.Spray = InkSplat.Spray.new(self.InkLayer)
	return self
end

-- design px (1920x1080 board) -> layer px
local function toLayer(self: any, x: number, y: number): Vector2
	local size = self.Board.AbsoluteSize
	return Vector2.new(x * size.X / W, y * size.Y / H)
end

local function designOf(self: any, object: GuiObject): Vector2
	local boardPos, boardSize = self.Board.AbsolutePosition, self.Board.AbsoluteSize
	local centre = object.AbsolutePosition + object.AbsoluteSize / 2
	return Vector2.new((centre.X - boardPos.X) * W / math.max(boardSize.X, 1), (centre.Y - boardPos.Y) * H / math.max(boardSize.Y, 1))
end

local function after(self: any, at: number, fn: () -> ())
	table.insert(self.Timers, { At = at, Fn = fn })
end

local function ring(self: any, x: number, y: number, size: number, color: Color3, at: number)
	local holder = Instance.new("Frame")
	holder.Name = "EquipRing"
	holder.Archivable = false
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromScale(x / W, y / H)
	holder.Size = UDim2.fromScale(size / W, size / H)
	holder.ZIndex = 31
	holder.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = holder
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.Parent = holder
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = math.max(2, 12 * self.Board.AbsoluteSize.Y / H)
	stroke.Parent = holder
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	holder.Parent = self.InkLayer
	table.insert(self.Rings, { Frame = holder, Stroke = stroke, Scale = scale, At = at })
end

local function spray(self: any, x: number, y: number, radius: number, count: number, at: number, options: any?)
	local o = { Count = count, Distance = { 0.35, 0.95 }, Size = { 10, 20 }, Hold = 0.12 }
	if options ~= nil then
		for k, v in options do
			o[k] = v
		end
	end
	local px = self.Board.AbsoluteSize.Y / H
	self.Spray:Launch(at, toLayer(self, x, y), radius * px, self.Ink, o)
end

local function tag(self: any, text: string, x: number, y: number, at: number)
	local label = Instance.new("TextLabel")
	label.Name = "EquipTag"
	label.Archivable = false
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(x / W, y / H)
	label.Size = UDim2.fromScale(180 * self.SlotScale / W, 28 * self.SlotScale / H)
	label.BackgroundColor3 = Color3.fromRGB(10, 7, 18)
	label.BackgroundTransparency = 0
	label.TextColor3 = Color3.fromRGB(207, 201, 240)
	label.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	label.TextScaled = true
	label.Text = text
	label.ZIndex = 32
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = label
	label.Parent = self.InkLayer
	table.insert(self.Tags, { Label = label, At = at })
end

-- slot / tile centres in design px (phones: the slots' TouchPosition, the Choices row's TouchPosition / TouchSpacing)
local function slotCentre(self: any, step: number): Vector2
	if self.Phone then
		return designPoint(self.Slots[step].Anim.BasePos)
	end
	return Vector2.new(960 + (step - 2.5) * 156, 282)
end
local function tileCentre(self: any, k: number, n: number): Vector2
	local g = self.Grid
	return Vector2.new(g.X + (k - (n + 1) / 2) * g.Spacing, g.Y)
end

-- a tile copy's parts sized for the current layout, and its place in the row (k of n)
local function placeTile(self: any, tile: any, n: number)
	local root = tile.Root
	for _, item in self.TileLayouts do
		local object = resolve(root, item.Path)
		if object ~= nil and object:IsA("GuiObject") then
			object.Size = if self.Phone then item.TouchSize else item.Size
			if object ~= root then
				object.Position = if self.Phone then item.TouchPosition else item.Position
			end
		end
	end
	local g = self.Grid
	local centre = tileCentre(self, tile.K, n)
	local position = UDim2.fromScale(0.5 + (centre.X - g.X) / g.W, 0.5 + (centre.Y - g.Y) / g.H)
	root.Position = position
	tile.Anim.BasePos = position
	tile.Anim.BaseSize = root.Size
	tile.Anim.ParentHeight = g.H
end

local function skinFor(state: any, key: string, itemId: string): string?
	local loadout = EquipModel.loadout(state)
	if (loadout :: any)[key] == itemId then
		return loadout.Skins[key]
	end
	return nil
end

local function drawSlot(self: any, state: any, step: number)
	local slot = self.Slots[step]
	local key = EquipModel.Keys[step]
	local current = EquipModel.current(state, step)
	setPicture(slot.Face, current, skinFor(state, key, current), EquipView.Tilt.Slot)
	setText(slot.Name, itemName(current))
	setText(slot.Caption, EquipModel.Labels[step])
	setCurrent(slot.Face, state.Phase == "Ready" or state.Phase == "Locked")
end

local function drawCard(self: any, state: any, index: number)
	local card = self.Cards[index]
	local face = card.Face
	local loadout = state.Loadouts[index]
	local function put(name: string, itemId: string, skin: string?)
		local holder = face:FindFirstChild(name)
		if holder == nil then
			return
		end
		local image = EquipView.Images[itemId]
		if image ~= nil or isSpecial(itemId) then
			WeaponModels.icon(holder :: GuiObject, nil)
			local icon = holder:FindFirstChild("EquipIcon")
			if icon == nil then
				local made = Instance.new("ImageLabel")
				made.Name = "EquipIcon"
				made.AnchorPoint = Vector2.new(0.5, 0.5)
				made.Position = UDim2.fromScale(0.5, 0.5)
				made.Size = UDim2.fromScale(1, 1)
				made.BackgroundTransparency = 1
				made.ScaleType = Enum.ScaleType.Fit
				made.ZIndex = (holder :: GuiObject).ZIndex + 1
				made.Parent = holder
				icon = made
			end
			(icon :: ImageLabel).Image = image or ""
		else
			local icon = holder:FindFirstChild("EquipIcon")
			if icon ~= nil then
				icon:Destroy()
			end
			WeaponModels.icon(holder :: GuiObject, itemId, skin, EquipView.Tilt.Card)
		end
	end
	put("Primary", loadout.Primary, loadout.Skins.Primary)
	put("Secondary", loadout.Secondary, loadout.Skins.Secondary)
	put("Utility", loadout.Utility, loadout.Skins.Utility)
	put("Ability", loadout.Special, nil)
	setText(face:FindFirstChild("ItemName"), itemName(loadout.Primary))
	local selected = index == state.Selected
	local look = if selected then card.Look.Selected else card.Look.Normal
	if look ~= nil then
		local gradient = face:FindFirstChildOfClass("UIGradient")
		if gradient ~= nil and look.Gradient ~= nil then
			gradient.Color = look.Gradient
		end
		local outline = face:FindFirstChild("Outline")
		local stroke = if outline ~= nil then outline:FindFirstChildOfClass("UIStroke") else nil
		if stroke ~= nil and look.Stroke ~= nil then
			stroke.Color = look.Stroke[1]
			stroke.Transparency = look.Stroke[2]
			if type(look.Stroke[3]) == "number" then
				stroke:SetAttribute("BaseThickness", look.Stroke[3])
			end
		end
		local glow = face:FindFirstChild("Glow")
		if glow ~= nil and look.Glow ~= nil then
			(glow :: any).Transparency = look.Glow
		end
	end
	local check = face:FindFirstChild("Check")
	if check ~= nil and check:IsA("GuiObject") then
		check.Visible = selected
	end
end

local function drawCategory(self: any, state: any, now: number)
	local root = self.Category.Root
	if state.Phase == "Ready" or state.Phase == "Locked" then
		setText(root:FindFirstChild("Title"), "READY!")
		textColor(root:FindFirstChild("Title"), Color3.fromRGB(174, 238, 34))
		local pad = string.sub(UserInputService:GetLastInputType().Name, 1, 7) == "Gamepad"
		setText(self.Description.Root, if self.Mode == "Join"
			then (if pad then "Press X to join with this loadout." else "Press F or SPAWN to join with this loadout. Click a slot to change it.")
			else (if pad then "Press X to respawn now with this loadout." else "You respawn with this loadout. Click a slot to change it."))
	else
		setText(root:FindFirstChild("Title"), EquipModel.Labels[state.Step] or "")
		textColor(root:FindFirstChild("Title"), Color3.new(1, 1, 1))
		self:Describe(EquipModel.current(state, state.Step))
	end
end

-- the Description line: the hovered or current item
function EquipView.Describe(self: any, itemId: string)
	local line = EquipView.Lines[itemId]
	if line == nil then
		local ok, info = pcall(Catalog.weapon, itemId)
		local text = if ok and type(info) == "table" and type(info.Description) == "string" then info.Description else ""
		line = string.match(text, "^[^%.]+%.") or text -- the first sentence fits the line
	end
	local parts = { itemName(itemId) }
	local class = if itemId == EquipModel.Random then "Random pick" else EquipView.Classes[itemId]
	if class ~= nil then
		table.insert(parts, class)
	end
	if line ~= nil and line ~= "" then
		table.insert(parts, line)
	end
	setText(self.Description.Root, table.concat(parts, "  •  "))
end

local function clearTiles(self: any, now: number)
	for _, tile in self.Tiles do
		tile.Anim.Leave = { At = now, Ts = 1 }
		tile.Dying = true
		table.insert(self.Dying, tile)
	end
	table.clear(self.Tiles)
	self.HoverIndex = 0
end

local function buildTiles(self: any, state: any, step: number, at: number, ts: number)
	clearTiles(self, at)
	local list = EquipModel.choices(state, step)
	local n = #list
	local current = EquipModel.current(state, step)
	local key = EquipModel.Keys[step]
	for k, itemId in list do
		local root = self.TileProto:Clone()
		root.Name = "Tile" .. k
		local centre = tileCentre(self, k, n)
		root.Visible = true
		local face = root:FindFirstChild("Face") :: GuiButton
		local a = anim(root, self.Grid.H)
		local tile = { Anim = a, Root = root, Face = face, Item = itemId, K = k }
		placeTile(self, tile, n)
		root.Parent = self.Choices
		setPicture(face, itemId, skinFor(state, key, itemId), EquipView.Tilt.Tile)
		setText(face:FindFirstChild("ItemName"), itemName(itemId))
		setCurrent(face, itemId == current)
		land(a, at + 0.06 + (k - 1) * T.TileStagger, P.Splat, ts, if k % 2 == 0 then -1 else 1)
		local handle = UiFx.Button(face, { HoverScale = 1, PressScale = 1 })
		table.insert(self.Connections, handle.Activated:Connect(function()
			if tile.Dying then
				return
			end
			a.PressAt = self.Now or 0
			if self.Options.OnPick ~= nil then
				self.Options.OnPick(k)
			end
		end))
		table.insert(self.Connections, handle.StateChanged:Connect(function(visual: string)
			if tile.Dying then
				return
			end
			local hot = visual == "Hot" or visual == "Pressed"
			a.HoverTarget = if hot then 1 else 0
			if hot then
				self.HoverIndex = k
				self:Describe(itemId)
			elseif self.HoverIndex == k then
				self.HoverIndex = 0
				if self.State ~= nil and self.State.Phase == "Pick" then
					self:Describe(EquipModel.current(self.State, self.State.Step))
				end
			end
		end))
		table.insert(self.Tiles, tile)
		spray(self, centre.X, centre.Y + 30 * self.TileScale, 64 * self.TileScale, 3, at + 0.08 + (k - 1) * T.TileStagger, { Hold = 0.12 })
	end
	land(self.Category, at, P.Stamp, 2)
end

local function moveOutline(self: any, step: number, at: number, fromStep: number?)
	local outline = self.Outline
	outline.Root.Visible = true
	local target = slotCentre(self, step)
	outline.BasePos = UDim2.fromScale(target.X / W, target.Y / H)
	if fromStep ~= nil then
		local from = slotCentre(self, fromStep)
		self.OutlineFrom = UDim2.fromScale(from.X / W, from.Y / H)
		self.OutlineMoveAt = at
		land(outline, at + T.OutlineSlide - 0.02, P.Dot, 1, 1, T.OutlineFrom)
	else
		self.OutlineFrom = nil
		land(outline, at, P.Dot, 2)
	end
end

-- (B_phone) the phone or desktop layout for the gui's current size (`force`: apply even if unchanged, at bind)
function EquipView._layout(self: any, force: boolean?)
	local size = self.Gui.AbsoluteSize
	local phone = size.Y > 0 and size.Y < EquipView.PhoneHeight
	if phone == self.Phone and not force then
		return
	end
	self.Phone = phone
	for _, item in self.Layouts do
		local position = if phone then item.TouchPosition else item.Position
		local extent = if phone then item.TouchSize else item.Size
		item.Frame.Size = extent
		item.Frame.Position = position
		local a = self.AnimOf[item.Frame]
		if a ~= nil then
			a.BasePos = position
			a.BaseSize = extent
			a.Squeezed = false
			a.Hidden = phone and item.Hidden
		elseif item.Hidden then
			item.Frame.Visible = not phone
		end
	end
	if phone then
		local choices = self.Choices
		local spacing = choices:GetAttribute("TouchSpacing")
		local centre = designPoint(choices.Position)
		local extent = designPoint(choices.Size)
		self.Grid = {
			X = centre.X,
			Y = centre.Y,
			W = extent.X,
			H = extent.Y,
			Spacing = if type(spacing) == "number" then spacing else DESK_GRID.Spacing,
		}
		self.SlotScale = designPoint(self.Slots[1].Anim.BaseSize).X / 128
		local tileSize = self.TileSize
		for _, item in self.TileLayouts do
			if #item.Path == 0 then
				tileSize = item.TouchSize
			end
		end
		self.TileScale = tileSize.X.Scale * extent.X / 164
	else
		self.Grid = DESK_GRID
		self.SlotScale = 1
		self.TileScale = 1
	end
	-- the quick cards' hover lift is relative to their panel's height
	local panelHeight = if phone then designPoint(self.QuickPanel.BaseSize).Y else 460
	for _, card in self.Cards do
		card.Anim.ParentHeight = panelHeight
	end
	-- an open frame follows: the live tiles and the outline on the current slot
	for _, tile in self.Tiles do
		placeTile(self, tile, #self.Tiles)
	end
	local state = self.State
	if state ~= nil and state.Phase == "Pick" and type(state.Step) == "number" and self.Slots[state.Step] ~= nil then
		local target = slotCentre(self, state.Step)
		self.Outline.BasePos = UDim2.fromScale(target.X / W, target.Y / H)
		self.OutlineFrom = nil
	end
end

function EquipView.Open(self: any, state: any, info: { Mode: string, Header: string }, now: number)
	self.State = state
	self.Mode = info.Mode
	self.IsOpen = true
	self.Now = now
	setText(self.Header.Root:FindFirstChild("Label"), info.Header)
	local join = info.Mode == "Join"
	if self.Backdrop ~= nil and self.Backdrop:IsA("GuiObject") then
		self.Backdrop.Visible = join -- over the lobby HUD; the death screen stays visible on respawn
	end
	if self.SpawnBtn ~= nil then
		self.SpawnBtn.Root.Visible = join
		land(self.SpawnBtn, now + 0.25, P.Splat, 4)
	end
	if self.BackBtn ~= nil then
		self.BackBtn.Root.Visible = join
		land(self.BackBtn, now + 0.3, P.Panel, 4)
	end
	setText(self.QuickHint, if join then "Tap a loadout, then SPAWN" else "Tap a loadout to respawn with it")
	land(self.Header, now, P.Panel, 4)
	land(self.QuickPanel, now + 0.1, P.Panel, 4)
	for i = 1, 4 do
		drawSlot(self, state, i)
		land(self.Slots[i].Anim, now + 0.08 + (i - 1) * T.SlotStagger, P.Splat, 4, if i % 2 == 0 then -1 else 1)
		drawCard(self, state, i)
		land(self.Cards[i].Anim, now + 0.12 + (i - 1) * T.CardStagger, P.Panel, 4)
	end
	land(self.Description, now + 0.2, P.Panel, 4)
	if state.Phase == "Pick" then
		buildTiles(self, state, state.Step, now + 0.18, 4)
		moveOutline(self, state.Step, now + 0.42, nil)
	else
		clearTiles(self, now)
		self.Outline.Root.Visible = false
		self.Outline.Appear = nil
		self.Outline.Leave = { At = now - EquipMotion.dryEnd(1), Ts = 1 } -- already dried: Step keeps it hidden
	end
	drawCategory(self, state, now)
	land(self.Category, now + 0.2, P.Stamp, 2)
end

function EquipView.Refresh(self: any, state: any, now: number)
	self.State = state
	for i = 1, 4 do
		drawSlot(self, state, i)
		drawCard(self, state, i)
	end
	if state.Phase == "Pick" then
		local current = EquipModel.current(state, state.Step)
		for _, tile in self.Tiles do
			setCurrent(tile.Face, tile.Item == current)
		end
	end
	drawCategory(self, state, now)
end

-- A category opened by hand (a slot click, Q / E).
function EquipView.Went(self: any, state: any, fromStep: number?, now: number)
	self.State = state
	for i = 1, 4 do
		setCurrent(self.Slots[i].Face, false)
	end
	buildTiles(self, state, state.Step, now, T.RowTimeScale)
	moveOutline(self, state.Step, now, fromStep)
	drawCategory(self, state, now)
end

local function becomeReady(self: any, state: any, at: number)
	after(self, at, function()
		if not self.IsOpen then
			return
		end
		local now = self.Now or at
		clearTiles(self, now)
		self.Outline.Leave = { At = now, Ts = 1 }
		drawCategory(self, state, now)
		land(self.Category, now, P.Stamp, 1.5)
		land(self.Description, now + 0.05, P.Panel, 1)
		for i = 1, 4 do
			after(self, now + 0.05 + (i - 1) * T.ReadyStagger, function()
				if not self.IsOpen then
					return
				end
				setCurrent(self.Slots[i].Face, true)
				local a = self.Slots[i].Anim
				a.PunchAt = self.Now or now
				a.Peak = T.ReadyPunch
			end)
		end
		if self.Mode == "Join" and self.SpawnBtn ~= nil then
			self.SpawnBtn.PunchAt = now + 0.3
			self.SpawnBtn.Peak = 1.1
		end
		UiFx.PlaySound(UiFx.Sounds.Confirm)
	end)
end

-- The motion of a pick: the picture flies into its slot, the slot lands, single-choice slots pulse, then the next row.
function EquipView.Picked(self: any, state: any, step: number, k: number, result: any, now: number)
	self.State = state
	local tile = self.Tiles[k]
	local from = if tile ~= nil then designOf(self, tile.Root) else tileCentre(self, k, #self.Tiles)
	local to = slotCentre(self, step)
	for _, other in self.Tiles do
		setCurrent(other.Face, other == tile)
	end
	-- the flyer: a copy of the tile's face picture
	if tile ~= nil then
		local flyer = Instance.new("Frame")
		flyer.Name = "EquipFlyer"
		flyer.Archivable = false
		flyer.AnchorPoint = Vector2.new(0.5, 0.5)
		flyer.BackgroundTransparency = 1
		flyer.Size = UDim2.fromScale(140 * self.TileScale / W, 140 * self.TileScale / H)
		flyer.ZIndex = 33
		flyer.Visible = false
		local render = Instance.new("Frame")
		render.Name = "Render"
		render.AnchorPoint = Vector2.new(0.5, 0.5)
		render.Position = UDim2.fromScale(0.5, 0.5)
		render.Size = UDim2.fromScale(1, 1)
		render.BackgroundTransparency = 1
		render.ZIndex = 33
		render.Parent = flyer
		local icon = Instance.new("ImageLabel")
		icon.Name = "Icon"
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Size = UDim2.fromScale(0.62, 0.62)
		icon.BackgroundTransparency = 1
		icon.ScaleType = Enum.ScaleType.Fit
		icon.ZIndex = 34
		icon.Parent = flyer
		flyer.Parent = self.InkLayer
		setPicture(flyer, tile.Item, skinFor(state, EquipModel.Keys[step], tile.Item), EquipView.Tilt.Tile)
		table.insert(self.Flyers, { Frame = flyer, From = from, To = to, At = now + 0.06, Trail = 0 })
	end
	local landAt = now + 0.06 + T.Fly
	after(self, landAt, function()
		if not self.IsOpen then
			return
		end
		local t = self.Now or landAt
		drawSlot(self, state, step)
		local a = self.Slots[step].Anim
		a.PunchAt = t
		a.Peak = T.LandPunch
		ring(self, to.X, to.Y, 168 * self.SlotScale, self.Ink, t)
		spray(self, to.X, to.Y, 80 * self.SlotScale, 6, t, { Hold = 0.2 })
		drawCard(self, state, state.Selected)
		local card = self.Cards[state.Selected].Anim
		card.PunchAt = t
		card.Peak = T.CardPunch
		UiFx.PlaySound(UiFx.Sounds.SplatIn)
	end)
	local skipAt = landAt + 0.12
	for n, skipped in result.Skipped do
		after(self, skipAt + (n - 1) * 0.18, function()
			if not self.IsOpen then
				return
			end
			local a = self.Slots[skipped].Anim
			a.PunchAt = self.Now or skipAt
			a.Peak = T.SkipPunch
			local centre = slotCentre(self, skipped)
			tag(self, "ONLY ONE OWNED", centre.X, centre.Y - 104 * self.SlotScale, self.Now or skipAt)
		end)
	end
	local nextAt = landAt + 0.1 + #result.Skipped * 0.18
	if result.Next ~= nil then
		after(self, nextAt, function()
			if not self.IsOpen then
				return
			end
			local t = self.Now or nextAt
			buildTiles(self, state, result.Next, t, T.RowTimeScale)
			moveOutline(self, result.Next, t, step)
			drawCategory(self, state, t)
		end)
	else
		becomeReady(self, state, nextAt)
	end
end

-- A QUICK LOADOUT: the 4 slots flip to its picks.
function EquipView.Quick(self: any, state: any, index: number, now: number)
	self.State = state
	for i = 1, 4 do
		drawCard(self, state, i)
	end
	local card = self.Cards[index]
	card.Anim.PunchAt = now + 0.05
	card.Anim.Peak = 1.08
	local centre = designOf(self, card.Root)
	ring(self, centre.X, centre.Y, 220, Color3.fromRGB(31, 147, 255), now + 0.05)
	for i = 1, 4 do
		local a = self.Slots[i].Anim
		a.FlipAt = now + 0.08 + (i - 1) * T.FlipStagger
		a.OnFlip = function()
			drawSlot(self, state, i)
		end
	end
	becomeReady(self, state, now + 0.08 + 4 * T.FlipStagger + 0.1)
end

function EquipView.Saved(self: any, index: number, now: number)
	local card = self.Cards[index]
	if card == nil then
		return
	end
	local saved = card.Face:FindFirstChild("Saved")
	if saved ~= nil and saved:IsA("GuiObject") then
		saved.Visible = true
		card.SavedUntil = now + T.Saved
	end
end

function EquipView.Close(self: any, now: number)
	self.IsOpen = false
	-- a pick's landing, next row or READY still pending must not play after the close
	table.clear(self.Timers)
	if self.Backdrop ~= nil and self.Backdrop:IsA("GuiObject") then
		self.Backdrop.Visible = false
	end
	local list = { self.Header, self.Category, self.Description, self.QuickPanel, self.Outline }
	if self.SpawnBtn ~= nil then
		table.insert(list, self.SpawnBtn)
	end
	if self.BackBtn ~= nil then
		table.insert(list, self.BackBtn)
	end
	-- a part already drying (the outline after READY) keeps its Leave: a later one would show it again until then
	for n, a in list do
		if a.Leave == nil then
			a.Leave = { At = now + math.min(n, 12) * T.CloseStagger, Ts = T.CloseTimeScale }
		end
	end
	for i, slot in self.Slots do
		if slot.Anim.Leave == nil then
			slot.Anim.Leave = { At = now + 0.05 + (i - 1) * 0.03, Ts = T.CloseTimeScale }
		end
	end
	for _, card in self.Cards do
		if card.Anim.Leave == nil then
			card.Anim.Leave = { At = now, Ts = T.CloseTimeScale }
		end
	end
	clearTiles(self, now)
end

local function pose(a: Anim, now: number, dt: number): (number, number, number)
	local s, r, alpha = 1, 0, 1
	if a.Appear ~= nil then
		local p = a.Appear
		local l = EquipMotion.land(now - p.At, p.Preset, p.Ts, p.Sign, p.From)
		s *= l.Scale
		r += l.Rotation
		alpha *= l.Alpha
	end
	if a.Leave ~= nil then
		local d = EquipMotion.dry(now - a.Leave.At, a.Leave.Ts)
		s *= d.Scale
		alpha *= d.Alpha
	end
	a.Hover = EquipMotion.ease(a.Hover, a.HoverTarget, dt, T.HoverIn, T.HoverOut)
	s *= 1 + a.HoverScale * a.Hover
	s *= EquipMotion.press(now - a.PressAt)
	s *= EquipMotion.punch(now - a.PunchAt, a.Peak, 1)
	return s, r, alpha
end

local function apply(self: any, a: Anim, now: number, dt: number): number
	local s, r, alpha = pose(a, now, dt)
	local sx = 1
	if now - a.FlipAt >= 0 then
		local scaleX, swapped = EquipMotion.flip(now - a.FlipAt)
		sx = scaleX
		if swapped and a.OnFlip ~= nil then
			local fn = a.OnFlip
			a.OnFlip = nil
			fn()
		end
	end
	a.Scale.Scale = math.max(s, 0.001)
	local base = a.BasePos
	local lift = a.Lift * a.Hover / a.ParentHeight
	a.Root.Position = UDim2.new(base.X.Scale, base.X.Offset, base.Y.Scale - lift, base.Y.Offset)
	a.Root.Rotation = a.BaseRot + r
	-- UIScale is uniform: the flip squeezes the root's width (from the layout's size), and gives it back at the end
	if sx < 1 then
		local size = a.BaseSize
		local k = math.max(sx, 0.001)
		a.Root.Size = UDim2.new(size.X.Scale * k, size.X.Offset * k, size.Y.Scale, size.Y.Offset)
		a.Squeezed = true
	elseif a.Squeezed then
		a.Root.Size = a.BaseSize
		a.Squeezed = false
	end
	return alpha
end

function EquipView.Step(self: any, now: number, dt: number)
	self.Now = now
	-- (B_phone) also re-checked here: an AbsoluteSize change signal is not guaranteed to arrive (none fire in Edit mode)
	self:_layout(false)
	-- timers
	if #self.Timers > 0 then
		local due = {}
		local keep = {}
		for _, item in self.Timers do
			if item.At <= now then
				table.insert(due, item)
			else
				table.insert(keep, item)
			end
		end
		self.Timers = keep
		table.sort(due, function(a, b)
			return a.At < b.At
		end)
		for _, item in due do
			item.Fn()
		end
	end
	local outlineLeave = self.Outline.Leave
	local outlineDry = outlineLeave ~= nil and now - outlineLeave.At >= EquipMotion.dryEnd(outlineLeave.Ts)
	for _, a in self.Anims do
		local alpha = apply(self, a, now, dt)
		a.Root.Visible = alpha > 0.02 and not a.Hidden and (a ~= self.Outline or not outlineDry)
			and (a ~= self.SpawnBtn or self.Mode == "Join") and (a ~= self.BackBtn or self.Mode == "Join")
	end
	-- the outline slides between slots
	if self.OutlineFrom ~= nil then
		local u = math.clamp((now - self.OutlineMoveAt) / T.OutlineSlide, 0, 1)
		local k = EquipMotion.outCubic(u)
		local from, to = self.OutlineFrom :: UDim2, self.Outline.BasePos
		self.Outline.Root.Position = UDim2.fromScale(from.X.Scale + (to.X.Scale - from.X.Scale) * k, from.Y.Scale + (to.Y.Scale - from.Y.Scale) * k)
		if u >= 1 then
			self.OutlineFrom = nil
		end
	end
	for _, tile in self.Tiles do
		local alpha = apply(self, tile.Anim, now, dt)
		tile.Root.Visible = alpha > 0.02
	end
	for index = #self.Dying, 1, -1 do
		local tile = self.Dying[index]
		local alpha = apply(self, tile.Anim, now, dt)
		fadeTree(self.FadeCache, tile.Root, alpha)
		if tile.Anim.Leave ~= nil and now - tile.Anim.Leave.At >= EquipMotion.dryEnd(tile.Anim.Leave.Ts) then
			for _, d in tile.Root:GetDescendants() do
				self.FadeCache[d] = nil
			end
			tile.Root:Destroy()
			table.remove(self.Dying, index)
		end
	end
	for index = #self.Flyers, 1, -1 do
		local f = self.Flyers[index]
		local u = (now - f.At) / T.Fly
		if u >= 1 then
			f.Frame:Destroy()
			table.remove(self.Flyers, index)
		elseif u >= 0 then
			local p, rot = EquipMotion.fly(u, f.From, f.To, T.FlyRise)
			f.Frame.Visible = true
			f.Frame.Position = UDim2.fromScale(p.X / W, p.Y / H)
			f.Frame.Rotation = rot
			if u > f.Trail * 0.25 + 0.15 and f.Trail < 3 then
				f.Trail += 1
				spray(self, p.X, p.Y, 18, 1, now, { Distance = { 0.1, 0.4 }, Size = { 9, 14 } })
			end
		end
	end
	for index = #self.Rings, 1, -1 do
		local item = self.Rings[index]
		local b = EquipMotion.burst(now - item.At, 1)
		if now - item.At >= 0.4 then
			item.Frame:Destroy()
			table.remove(self.Rings, index)
		else
			item.Frame.Visible = now >= item.At
			item.Scale.Scale = b.Scale
			item.Stroke.Transparency = 1 - b.Alpha
		end
	end
	for index = #self.Tags, 1, -1 do
		local item = self.Tags[index]
		local age = now - item.At
		if age >= T.SkipTag then
			item.Label:Destroy()
			table.remove(self.Tags, index)
		else
			local fade = if age < 0.1 then age / 0.1 elseif age > T.SkipTag - 0.2 then (T.SkipTag - age) / 0.2 else 1
			item.Label.TextTransparency = 1 - fade
			item.Label.BackgroundTransparency = 1 - 0.9 * fade
		end
	end
	for _, card in self.Cards do
		if card.SavedUntil ~= nil and now >= card.SavedUntil then
			card.SavedUntil = nil
			local saved = card.Face:FindFirstChild("Saved")
			if saved ~= nil and saved:IsA("GuiObject") then
				saved.Visible = false
			end
		end
	end
	self.Spray:Step(now)
end

-- the gamepad / keyboard hover: tile k as the hot one
function EquipView.HoverTile(self: any, k: number)
	for _, tile in self.Tiles do
		tile.Anim.HoverTarget = if tile.K == k then 1 else 0
	end
	self.HoverIndex = k
	local tile = self.Tiles[k]
	if tile ~= nil then
		self:Describe(tile.Item)
	end
end

function EquipView.FirstSelectable(self: any): GuiObject?
	local tile = self.Tiles[1]
	return if tile ~= nil then tile.Face else self.Slots[1].Face
end

function EquipView.Inspect(self: any): { [string]: any }
	local tiles = {}
	for _, tile in self.Tiles do
		table.insert(tiles, tile.Item)
	end
	return {
		Open = self.IsOpen,
		Mode = self.Mode,
		Tiles = tiles,
		Dying = #self.Dying,
		Flyers = #self.Flyers,
		Droplets = self.Spray:Count(),
		Timers = #self.Timers,
		Phone = self.Phone,
	}
end

function EquipView.Destroy(self: any)
	table.clear(self.Timers)
	for _, c in self.Connections do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(self.Connections)
	for _, tile in self.Tiles do
		tile.Root:Destroy()
	end
	for _, tile in self.Dying do
		tile.Root:Destroy()
	end
	self.Spray:Destroy()
	if self.Topbar ~= nil then
		pcall(function()
			self.Topbar:Disconnect()
		end)
	end
	if self.InkLayer ~= nil then
		self.InkLayer:Destroy()
	end
end

return EquipView
