--!strict
--[[
	EquipViewV2 — the binder for the Figma Equip frame (StarterGui.UI.EquipScreen with Version = "EquipV2": Figma
	"EquipScreen v2 · Import" 840:146, reference/equip_frame_v2/PLAN.md; user 2026-10-14 "make it live"). Picked by the
	EquipView dispatcher; EquipViewV1 binds the old temp template (the rollback).

	It draws an EquipModel DRAFT state (EquipModel.draft / d* functions: the slots are this life's loadout, the
	highlighted card is the saved one, EDITED when they differ, Save Loadout writes the card) with the EquipMotion curves:
	  entrance   pill, slots, cards, card ring, tiles, buttons splat / slide in at the game's 1/4-speed ink look
	  feedback   hover x1.1 + lift + ring, press, pick flight tile -> slot, slot landing (ink ring + droplets), the ring
	             and its category tab slide on, rows swap (old tiles dry, new ones splat), ONLY ONE OWNED tag, READY
	             (ring leaves, tiles dim, slots punch), quick card (card ring slides, 4 pictures deal into the slots, each
	             slot flips), Save (4 pictures fly into the card, ring flashes green, SAVED! stamp), EDITED tag pop, a
	             gentle breathe on Save Loadout while edited, one shine sweep per tile (landing, hover)
	Tiles are runtime copies of the template's Tile2 (named "Tile_<itemId>"); the template's Tile1-5 stay hidden.
	Tile faces are the Figma tier faces (Looks.Tier*, EquipViewV2.Tiers); pictures are the uploaded Figma renders
	(EquipViewV2.Images), or a WeaponModels 3D render for a gun on a non-default skin. Names drop the "Ink " every gun
	shares (PLAN D5 A). Not-owned items show locked with their coin price (D6 A). Motion is size-based (no second UIScale
	next to UiFx's own on the buttons). Phones (< PhoneHeight px tall): the template's Touch* attributes (as V1).

	  EquipViewV2.new(gui, options) -> View   options = { Ink, OnPick(k), OnSlot(step), OnQuick(i), OnSave(), OnSpawn(), OnBack() }
	  :Open(state, info, now)   info = { Mode = "Respawn" | "Join", Header = string }
	  :Refresh(state, now)   :Went(state, fromStep, now)   :Picked(state, step, k, result, now)   :Quick(state, i, now)
	  :Save(state, index, changed, now)   :Saved(index, now)   :Refused(now)   :Close(now)   :Step(now, dt)
	  :HoverTile(k)   :FirstSelectable()   :Inspect()   :Destroy()   .Design = "V2"
	Owner: Equip frame v2 build, 2026-10-14.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EquipModel = require(script.Parent.EquipModel)
local EquipMotion = require(script.Parent.EquipMotion)

local Controllers = script.Parent.Parent -- Controllers (EquipController's parent)
local Client = Controllers.Parent
local UiFx = require(Client.UI.UiFx)
local InkSplat = require(Client.UI.InkSplat)
local WeaponModels = require(Controllers.LobbyController.WeaponModels)
local Common = require(Controllers.LobbyController.Common) -- fitScreenTopbar: clear of Roblox's top bar

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)

local EquipViewV2 = {}
EquipViewV2.__index = EquipViewV2
EquipViewV2.Design = "V2"

local T = EquipMotion.T
local P = EquipMotion.Presets
local W, H = 1920, 1080
local RANDOM = EquipModel.Random
local DEFAULT_SKIN = (ItemCatalog :: any).DefaultSkinId or "Default"

EquipViewV2.RuntimeAttribute = "EquipV2Runtime" -- every instance the binder makes (Destroy removes them)
EquipViewV2.PhoneHeight = 500 -- px: a shorter screen is a phone (LobbyScreen.Hud.PhoneHeight)
-- v2 motion numbers (PLAN.md §8); the shared ones are EquipMotion.T
EquipViewV2.V2 = table.freeze({
	TileStep = 142, -- design px between tile centres (Figma)
	JoinSaveScale = 0.92, -- the Figma join layout's Save / Spawn scale; respawn shows Save at 1, centred
	SaveFly = 0.32, SaveStagger = 0.05, SaveRise = 70,
	DealFly = 0.3, DealStagger = 0.05, DealRise = 90,
	CardSlide = 0.18,
	Stamp = 1.3, GreenFlash = 0.35,
	Sweep = 0.45, HoverSweep = 0.35,
	BreatheAmp = 0.035, BreathePeriod = 1.1,
	ReadyDim = 0.38, -- tiles dim to 62 % when all four are set
	HoverRing = 0.45, -- the hover ring's stroke transparency (the current pick's ring is 0)
	HoverTilt = -5, -- degrees: a hovered tile's gun tilts
	SaveSweep = 0.4, -- Save's white stripe across the face on a press
	SaveBright = 0.3, -- while EDITED, Save's face gradient is this far toward white
	BrightIn = 0.25, -- seconds to brighten / dim
})
local V2 = EquipViewV2.V2

-- The uploaded Figma pictures (default skins; reference/equip_v2_figma_export, FIT). Abilities and Random are
-- white art.
EquipViewV2.Images = {
	InkAK = "rbxassetid://111065336247886",
	InkBurstRifle = "rbxassetid://124722380147483",
	InkShotgun = "rbxassetid://130211859010797",
	InkSniper = "rbxassetid://93123389535738",
	InkPistol = "rbxassetid://107787265805588",
	InkGrenade = "rbxassetid://111038891178405",
	InkRPG = "rbxassetid://78019984292297",
	TidalSlam = "rbxassetid://124187274230405",
	InkTempest = "rbxassetid://117359846651815",
	Random = "rbxassetid://134007797322667",
}
-- Tile colour per item on the Figma's five rarity faces (PLAN D4 A). LoadoutSelect D5 A (2026-10-17): the tiers are
-- Shared/Config/ItemRarity.Tiers (each weapon's and ability's ItemCatalog Rarity field) plus the Random tile; the copy
-- below (the shop-price tiers) is used only if ItemRarity can't be required. An item missing here is Common.
EquipViewV2.Tiers = (function(): { [string]: string }
	local tiers: { [string]: string } = {
		Random = "Common",
		InkAK = "Common", InkPistol = "Common", InkGrenade = "Common", -- starters
		InkBurstRifle = "Uncommon", -- 1,500
		InkShotgun = "Rare", -- 2,000
		InkSniper = "Epic", -- 3,000
		InkRPG = "Legendary", -- 3,500
		TidalSlam = "Rare", InkTempest = "Epic", -- abilities (free): picked for looks
	}
	local ok, ItemRarity = pcall(require, ReplicatedStorage.Shared.Config:FindFirstChild("ItemRarity") :: any)
	if ok and type(ItemRarity) == "table" and type((ItemRarity :: any).Tiers) == "table" then
		tiers = { Random = "Common" }
		for id, tier in (ItemRarity :: any).Tiers do
			tiers[id] = tier
		end
	end
	return tiers
end)()
EquipViewV2.Tilt = { Tile = -8, Slot = -6, Card = -8 }
-- Pictures shaped for the 80 x 70 card cells: in the bigger slot / tile boxes they fill the width (Crop; their
-- transparent margins are 28+ px), as the Figma (helper C's render check: Fit drew them ~17 % small there)
EquipViewV2.CropInBig = { InkAK = true, InkBurstRifle = true, InkShotgun = true, InkRPG = true }

local function isSpecial(itemId: string): boolean
	local item = (ItemCatalog.Items :: any)[itemId]
	return type(item) == "table" and item.Kind == "Special"
end

-- "Ink AK" -> "AK" (PLAN D5 A); "Random" stays.
local function shortName(itemId: string): string
	if itemId == RANDOM then
		return "Random"
	end
	local item = (ItemCatalog.Items :: any)[itemId]
	local name = if type(item) == "table" and type(item.DisplayName) == "string"
		then item.DisplayName
		else (string.gsub(itemId, "(%l)(%u)", "%1 %2"))
	return string.match(name, "^Ink (.+)$") or name
end
EquipViewV2.shortName = shortName

local function mark(instance: Instance): Instance
	instance:SetAttribute(EquipViewV2.RuntimeAttribute, true)
	return instance
end

local function setText(label: Instance?, text: string)
	if label ~= nil and (label:IsA("TextLabel") or label:IsA("TextButton")) and (label :: any).Text ~= text then
		(label :: any).Text = text
	end
end

local function show(object: Instance?, on: boolean)
	if object ~= nil and object:IsA("GuiObject") then
		object.Visible = on
	end
end

-- A picture holder (an ImageLabel "Render"): the uploaded render, or a 3D one for a gun wearing a skin.
local function setPicture(render: Instance?, itemId: string, skinId: string?, tilt: number, big: boolean?)
	if render == nil or not render:IsA("ImageLabel") then
		return
	end
	local label = render :: ImageLabel
	local image = EquipViewV2.Images[itemId]
	local gun = itemId ~= RANDOM and not isSpecial(itemId)
	local skinned = gun and skinId ~= nil and skinId ~= "" and skinId ~= DEFAULT_SKIN
	if gun and (skinned or image == nil) then
		label.Image = ""
		local ok = pcall(WeaponModels.icon, label, itemId, skinId, tilt)
		if ok then
			local icon = label:FindFirstChildWhichIsA("ViewportFrame")
			if icon ~= nil then
				mark(icon)
			end
		end
	else
		pcall(WeaponModels.icon, label, nil)
		label.Image = image or ""
	end
	label.ScaleType = if big == true and EquipViewV2.CropInBig[itemId] then Enum.ScaleType.Crop else Enum.ScaleType.Fit
end
EquipViewV2.setPicture = setPicture

------------------------------------------------------------------------------------------------
-- Motion records (size-based: a part's pose scales its Size; no UIScale next to UiFx's own)
------------------------------------------------------------------------------------------------

type Anim = {
	Root: GuiObject,
	ParentHeight: number, -- the root's parent in design px (Position.Y scale is relative to it)
	BasePos: UDim2,
	BaseSize: UDim2,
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
	Hidden: boolean, -- a "TouchHidden" part on a phone, or a part the mode leaves out
	Breathe: number,
}

local function anim(root: GuiObject, parentHeight: number?): Anim
	return {
		Root = root,
		ParentHeight = parentHeight or H,
		BasePos = root.Position,
		BaseSize = root.Size,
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
		Hidden = false,
		Breathe = 0,
	}
end

local function land(a: Anim, at: number, preset: any, ts: number, sign: number?, from: number?)
	a.Appear = { At = at, Preset = preset, Ts = ts, Sign = sign or 1, From = from }
	a.Leave = nil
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
	if a.Breathe > 0 then
		s *= 1 + V2.BreatheAmp * a.Breathe * (0.5 - 0.5 * math.cos(now * 2 * math.pi / V2.BreathePeriod))
	end
	return s, r, alpha
end

-- applies the pose; returns its alpha (Visible follows it: the kit reaches 1 within ~0.16 s)
local function apply(a: Anim, now: number, dt: number): number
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
	local base = a.BasePos
	local lift = a.Lift * a.Hover / a.ParentHeight
	a.Root.Position = UDim2.new(base.X.Scale, base.X.Offset, base.Y.Scale - lift, base.Y.Offset)
	a.Root.Rotation = a.BaseRot + r
	local size = a.BaseSize
	local k = math.max(s, 0.001)
	local kx = k * math.max(sx, 0.001)
	a.Root.Size = UDim2.new(size.X.Scale * kx, size.X.Offset * kx, size.Y.Scale * k, size.Y.Offset * k)
	return alpha
end

-- descendants' authored transparencies, for fading runtime copies
local function fadeTree(cache: { [Instance]: { [string]: number } }, root: Instance, alpha: number)
	for _, d in root:GetDescendants() do
		local base = cache[d]
		if base == nil then
			base = {}
			if d:IsA("GuiObject") then
				base.BackgroundTransparency = d.BackgroundTransparency
			end
			if d:IsA("ImageLabel") or d:IsA("ImageButton") or d:IsA("ViewportFrame") then
				base.ImageTransparency = (d :: any).ImageTransparency
			end
			if d:IsA("TextLabel") then
				base.TextTransparency = d.TextTransparency
			end
			if d:IsA("UIStroke") then
				base.Transparency = d.Transparency
			end
			cache[d] = base
		end
		for prop, value in base do
			(d :: any)[prop] = 1 - (1 - value) * alpha
		end
	end
end

-- (phones) a top-level part's two layouts: as authored, and its TouchPosition / TouchSize / TouchHidden attributes
type Layout = { Frame: GuiObject, Position: UDim2, Size: UDim2, TouchPosition: UDim2, TouchSize: UDim2, Hidden: boolean }

local function layoutsOf(board: Instance): { Layout }
	local list: { Layout } = {}
	for _, object in board:GetChildren() do
		if object:IsA("GuiObject") then
			local position, size = object:GetAttribute("TouchPosition"), object:GetAttribute("TouchSize")
			local hidden = object:GetAttribute("TouchHidden") == true
			if typeof(position) == "UDim2" or typeof(size) == "UDim2" or hidden then
				table.insert(list, {
					Frame = object,
					Position = object.Position,
					Size = object.Size,
					TouchPosition = if typeof(position) == "UDim2" then position else object.Position,
					TouchSize = if typeof(size) == "UDim2" then size else object.Size,
					Hidden = hidden,
				})
			end
		end
	end
	return list
end

local function need(root: Instance, path: { string }): Instance
	local node: Instance? = root
	for _, name in path do
		node = if node ~= nil then node:FindFirstChild(name) else nil
	end
	if node == nil then
		error("EquipScreen (V2): missing " .. table.concat(path, "."), 2)
	end
	return node :: Instance
end

export type Options = {
	Ink: Color3?,
	OnPick: ((k: number) -> ())?,
	OnSlot: ((step: number) -> ())?,
	OnQuick: ((index: number) -> ())?,
	OnSave: (() -> ())?,
	OnSpawn: (() -> ())?,
	OnBack: (() -> ())?,
}

-- a button the binder animates itself: UiFx keeps its sound / selection ring / hit area at scale 1
local function wire(self: any, button: GuiButton, onActivated: () -> (), onVisual: ((string) -> ())?, options: any?)
	local hit = button:FindFirstChild("UiFxHitArea")
	if hit ~= nil and button:GetAttribute(EquipViewV2.RuntimeAttribute) == true then
		hit:Destroy() -- a clone's copy (UiFx makes its own)
	end
	local opts = { HoverScale = 1, PressScale = 1 }
	if options ~= nil then
		for k, v in options do
			opts[k] = v
		end
	end
	local handle = UiFx.Button(button, opts :: any)
	table.insert(self.Connections, handle.Activated:Connect(onActivated))
	if onVisual ~= nil then
		table.insert(self.Connections, handle.StateChanged:Connect(onVisual))
	end
	return handle
end

function EquipViewV2.new(gui: ScreenGui, options: Options): any
	local screen = gui:WaitForChild("Screen", 5) :: Frame
	assert(screen ~= nil, "EquipScreen (V2): Screen missing")
	local board = need(screen, { "Board" }) :: Frame
	for _, path in {
		{ "Header", "Label" }, { "Slot1", "Render" }, { "Slot4", "ItemName" }, { "Outline" }, { "Tab", "Label" },
		{ "QuickLoadouts", "Loadout4", "Item4", "Render" }, { "QuickLoadouts", "CardRing" }, { "Choices", "Tile1", "Render" },
		{ "Choices", "Tile2", "Face" }, { "Looks", "TierLegendary" }, { "SaveBtn", "Target", "Number" }, { "SpawnBtn" },
		{ "BackBtn" }, { "SkipTag", "Label" },
	} do
		need(board, path)
	end
	local self = setmetatable({}, EquipViewV2) :: any
	self.Gui = gui
	self.Board = board
	self.Options = options
	self.Ink = options.Ink or Color3.fromRGB(255, 138, 20)
	self.Connections = {}
	self.Anims = {} :: { Anim }
	self.AnimOf = {} :: { [GuiObject]: Anim }
	self.Tiles = {} :: { any }
	self.Dying = {} :: { any }
	self.Flyers = {} :: { any }
	self.Rings = {} :: { any }
	self.Tags = {} :: { any }
	self.Sweeps = {} :: { any }
	self.Timers = {} :: { { At: number, Fn: () -> () } }
	self.FadeCache = {} :: { [Instance]: { [string]: number } }
	self.State = nil
	self.Mode = "Respawn"
	self.IsOpen = false
	self.HoverIndex = 0
	self.Phone = false
	self.Now = 0

	local function keep(a: Anim): Anim
		table.insert(self.Anims, a)
		self.AnimOf[a.Root] = a
		return a
	end

	self.Header = keep(anim(board:FindFirstChild("Header") :: GuiObject))
	self.Slots = {}
	for i = 1, 4 do
		local root = board:FindFirstChild("Slot" .. i) :: GuiButton
		local a = keep(anim(root))
		a.HoverScale = 0.05
		a.Lift = 3
		self.Slots[i] = { Anim = a, Root = root, Render = root:FindFirstChild("Render"), Name = root:FindFirstChild("ItemName") }
		wire(self, root, function()
			a.PressAt = self.Now
			if options.OnSlot ~= nil then
				options.OnSlot(i)
			end
		end, function(visual: string)
			a.HoverTarget = if visual == "Hot" or visual == "Pressed" then 1 else 0
		end)
	end
	self.Outline = keep(anim(board:FindFirstChild("Outline") :: GuiObject))
	self.Outline.Lift = 0
	self.Outline.HoverScale = 0
	self.OutlineFrom = nil :: UDim2?
	self.OutlineMoveAt = -math.huge
	self.Tab = keep(anim(board:FindFirstChild("Tab") :: GuiObject))
	self.Tab.Lift = 0
	self.Tab.HoverScale = 0
	self.TabFrom = nil :: UDim2?

	-- choices: runtime copies of Tile2 (a gun tile); Tile1 lends the dice's picture box
	local choices = board:FindFirstChild("Choices") :: Frame
	self.Choices = choices
	local gunTile = choices:FindFirstChild("Tile2") :: GuiObject
	local diceTile = choices:FindFirstChild("Tile1") :: GuiObject
	self.TileProto = gunTile:Clone() -- copied before any fade can record it
	self.TileProto.Visible = true
	local diceRender = diceTile:FindFirstChild("Render") :: GuiObject
	local gunRender = gunTile:FindFirstChild("Render") :: GuiObject
	self.RenderBox = {
		Dice = { Position = diceRender.Position, Size = diceRender.Size },
		Gun = { Position = gunRender.Position, Size = gunRender.Size },
	}
	self.TileSize = gunTile.Size
	for k = 1, 5 do
		show(choices:FindFirstChild("Tile" .. k), false)
	end
	local looks = board:FindFirstChild("Looks") :: Frame
	looks.Visible = false
	self.Faces = {}
	for _, tier in { "Common", "Uncommon", "Rare", "Epic", "Legendary" } do
		local face = looks:FindFirstChild("Tier" .. tier)
		self.Faces[tier] = if face ~= nil and face:IsA("ImageLabel") then face.Image else ""
	end

	-- quick loadout cards
	local quick = board:FindFirstChild("QuickLoadouts") :: Frame
	self.QuickFrame = quick
	self.Cards = {}
	for i = 1, 4 do
		local root = quick:FindFirstChild("Loadout" .. i) :: GuiButton
		local a = keep(anim(root, 572))
		a.HoverScale = 0.03
		a.Lift = 2
		local saved = root:FindFirstChild("Saved") :: TextLabel
		local stamp = anim(saved, 128)
		stamp.Lift = 0
		stamp.HoverScale = 0
		local card = { Anim = a, Root = root, Saved = saved, Stamp = stamp, StampUntil = nil :: number?, Edited = root:FindFirstChild("Edited") }
		show(card.Edited, false)
		saved.Visible = false
		wire(self, root, function()
			a.PressAt = self.Now
			if options.OnQuick ~= nil then
				options.OnQuick(i)
			end
		end, function(visual: string)
			a.HoverTarget = if visual == "Hot" or visual == "Pressed" then 1 else 0
		end)
		self.Cards[i] = card
	end
	self.CardRing = keep(anim(quick:FindFirstChild("CardRing") :: GuiObject, 572))
	self.CardRing.Lift = 0
	self.CardRing.HoverScale = 0
	self.CardRingFrom = nil :: UDim2?
	self.CardRingMoveAt = -math.huge
	self.CardRingGreenAt = -math.huge

	-- buttons
	local saveBtn = board:FindFirstChild("SaveBtn") :: GuiButton
	self.SaveBtn = keep(anim(saveBtn))
	self.SaveBtn.HoverScale = 0.05
	self.SaveBtn.Lift = 2
	self.SaveJoin = { Position = saveBtn.Position, Size = saveBtn.Size }
	-- the face's green gradient (brighter while EDITED) and its Main frame (the press stripe)
	local face = saveBtn:FindFirstChild("Face")
	local main = if face ~= nil then face:FindFirstChild("Main") else nil
	self.SaveMain = if main ~= nil and main:IsA("GuiObject") then main else nil
	local gradient = if main ~= nil then main:FindFirstChildOfClass("UIGradient") else nil
	self.SaveGradient = gradient
	self.SaveColors = if gradient ~= nil then gradient.Color else nil
	self.SaveBright = 0
	self.SaveBrightShown = 0
	wire(self, saveBtn, function()
		if options.OnSave ~= nil then
			options.OnSave()
		end
	end, function(visual: string)
		self.SaveBtn.HoverTarget = if visual == "Hot" or visual == "Pressed" then 1 else 0
	end, { Sound = UiFx.Sounds.Confirm })
	local spawnBtn = board:FindFirstChild("SpawnBtn") :: GuiButton
	self.SpawnBtn = keep(anim(spawnBtn))
	self.SpawnBtn.HoverScale = 0.05
	self.SpawnBtn.Lift = 2
	wire(self, spawnBtn, function()
		self.SpawnBtn.PressAt = self.Now
		if options.OnSpawn ~= nil then
			options.OnSpawn()
		end
	end, function(visual: string)
		self.SpawnBtn.HoverTarget = if visual == "Hot" or visual == "Pressed" then 1 else 0
	end)
	local backBtn = board:FindFirstChild("BackBtn") :: GuiButton
	self.BackBtn = keep(anim(backBtn))
	self.BackBtn.HoverScale = 0.05
	wire(self, backBtn, function()
		self.BackBtn.PressAt = self.Now
		if options.OnBack ~= nil then
			options.OnBack()
		end
	end, function(visual: string)
		self.BackBtn.HoverTarget = if visual == "Hot" or visual == "Pressed" then 1 else 0
	end, { Sound = UiFx.Sounds.Back })
	self.SkipProto = (board:FindFirstChild("SkipTag") :: GuiObject):Clone()
	show(board:FindFirstChild("SkipTag"), false)

	-- phones: the template's Touch* layouts, now and on every resize
	self.Layouts = layoutsOf(board)
	self:_layout(true)
	table.insert(self.Connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_layout(false)
	end))
	local okTop, topbar = pcall(Common.fitScreenTopbar, gui, {})
	self.Topbar = if okTop then topbar else nil
	-- droplets and rings go on a layer over the board
	self.InkLayer = mark(InkSplat.layer(board, "EquipInk", 30))
	self.Spray = InkSplat.Spray.new(self.InkLayer)
	return self
end

------------------------------------------------------------------------------------------------
-- Geometry (design px on the 1920x1080 board)
------------------------------------------------------------------------------------------------

local function designOf(self: any, object: GuiObject): Vector2
	local boardPos, boardSize = self.Board.AbsolutePosition, self.Board.AbsoluteSize
	if boardSize.X < 1 or boardSize.Y < 1 then -- not laid out (ServerStorage, specs): walk the scale chain
		local x, y = 0.5, 0.5
		local node: Instance? = object
		local chain = {}
		while node ~= nil and node ~= self.Board do
			table.insert(chain, 1, node)
			node = node.Parent
		end
		local px, py, pw, ph = 0, 0, W, H
		for _, item in chain do
			if item:IsA("GuiObject") then
				local cx = px + item.Position.X.Scale * pw
				local cy = py + item.Position.Y.Scale * ph
				local w, h = item.Size.X.Scale * pw, item.Size.Y.Scale * ph
				px, py, pw, ph = cx - w / 2, cy - h / 2, w, h
				x, y = cx, cy
			end
		end
		return Vector2.new(x, y)
	end
	local centre = object.AbsolutePosition + object.AbsoluteSize / 2
	return Vector2.new((centre.X - boardPos.X) * W / boardSize.X, (centre.Y - boardPos.Y) * H / boardSize.Y)
end

local function toLayer(self: any, p: Vector2): Vector2
	local size = self.Board.AbsoluteSize
	return Vector2.new(p.X * size.X / W, p.Y * size.Y / H)
end

local function after(self: any, at: number, fn: () -> ())
	table.insert(self.Timers, { At = at, Fn = fn })
end

local function pxScale(self: any): number
	return math.max(self.Board.AbsoluteSize.Y, 1) / H
end

local function ring(self: any, at: Vector2, size: number, color: Color3, startAt: number)
	local holder = mark(Instance.new("Frame")) :: Frame
	holder.Name = "EquipRing"
	holder.Archivable = false
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromScale(at.X / W, at.Y / H)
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
	stroke.Thickness = math.max(2, 12 * pxScale(self))
	stroke.Parent = holder
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	holder.Parent = self.InkLayer
	table.insert(self.Rings, { Frame = holder, Stroke = stroke, Scale = scale, At = startAt })
end

local function spray(self: any, at: Vector2, radius: number, count: number, startAt: number, color: Color3?, options: any?)
	local o = { Count = count, Distance = { 0.35, 0.95 }, Size = { 10, 20 }, Hold = 0.12 }
	if options ~= nil then
		for k, v in options do
			o[k] = v
		end
	end
	self.Spray:Launch(startAt, toLayer(self, at), radius * pxScale(self), color or self.Ink, o)
end

-- the ONLY ONE OWNED tag under a slot (a copy of the template's SkipTag)
local function skipTag(self: any, step: number, startAt: number)
	local proto = self.SkipProto :: GuiObject
	local tag = mark(proto:Clone()) :: GuiObject
	tag.Name = "SkipTag_" .. step
	local slot = self.Slots[step].Anim.BasePos
	-- its own row under the slots (the template's spot, or its TouchPosition / TouchSize on a phone)
	local touchPos, touchSize = proto:GetAttribute("TouchPosition"), proto:GetAttribute("TouchSize")
	local y = if self.Phone and typeof(touchPos) == "UDim2" then touchPos.Y.Scale else proto.Position.Y.Scale
	tag.Size = if self.Phone and typeof(touchSize) == "UDim2" then touchSize else proto.Size
	tag.Position = UDim2.new(slot.X.Scale, 0, y, 0)
	tag.Visible = false
	tag.Parent = self.Board
	table.insert(self.Tags, { Frame = tag, At = startAt })
end

------------------------------------------------------------------------------------------------
-- Drawing the state
------------------------------------------------------------------------------------------------

local function slotSkin(state: any, key: string): string?
	if key == "Special" then
		return nil
	end
	return state.Slots.Skins[key]
end

local function drawSlot(self: any, state: any, step: number)
	local slot = self.Slots[step]
	local key = EquipModel.Keys[step]
	local current = EquipModel.dCurrent(state, step)
	setPicture(slot.Render, current, if current == RANDOM then nil else slotSkin(state, key), EquipViewV2.Tilt.Slot, true)
	setText(slot.Name, shortName(current))
end

local function drawCard(self: any, state: any, index: number)
	local card = self.Cards[index]
	local loadout = state.Loadouts[index]
	local random = if type(loadout.Random) == "table" then loadout.Random else {}
	for k, key in EquipModel.Keys do
		local item = card.Root:FindFirstChild("Item" .. k)
		if item ~= nil then
			local itemId = if random[key] == true then RANDOM else (loadout :: any)[key]
			local skin = if key ~= "Special" and itemId ~= RANDOM then loadout.Skins[key] else nil
			setPicture(item:FindFirstChild("Render"), itemId, skin, EquipViewV2.Tilt.Card)
			setText(item:FindFirstChild("ItemName"), shortName(itemId))
		end
	end
	show(card.Edited, index == state.Selected and state.Edited == true)
end

local function placeCardRing(self: any, index: number)
	local card = self.Cards[index].Anim
	local ringPos = self.CardRing.BasePos
	self.CardRing.BasePos = UDim2.new(ringPos.X.Scale, ringPos.X.Offset, card.BasePos.Y.Scale, card.BasePos.Y.Offset)
end

local function drawCards(self: any, state: any)
	for i = 1, 4 do
		drawCard(self, state, i)
	end
end

local function tierFace(self: any, itemId: string): string
	local tier = EquipViewV2.Tiers[itemId] or "Common"
	return self.Faces[tier] or self.Faces.Common or ""
end

local function setTile(self: any, tile: any, state: any, step: number)
	local root = tile.Root
	local info = tile.Info
	local itemId = info.Item
	local face = root:FindFirstChild("Face")
	if face ~= nil and face:IsA("ImageLabel") then
		face.Image = tierFace(self, itemId)
	end
	local render = root:FindFirstChild("Render")
	if render ~= nil and render:IsA("GuiObject") then
		local box = if itemId == RANDOM then self.RenderBox.Dice else self.RenderBox.Gun
		render.Position = box.Position
		render.Size = box.Size
	end
	local key = EquipModel.Keys[step]
	local skin = if itemId ~= RANDOM and key ~= "Special" and state.Slots[key] == itemId then state.Slots.Skins[key] else nil
	setPicture(render, itemId, skin, EquipViewV2.Tilt.Tile, true)
	if render ~= nil and render:IsA("ImageLabel") then
		render.ImageTransparency = if info.Locked then 0.55 else 0
	end
	setText(root:FindFirstChild("ItemName"), shortName(itemId))
	show(root:FindFirstChild("ItemName"), not info.Locked)
	show(root:FindFirstChild("Dim"), info.Locked)
	show(root:FindFirstChild("Lock"), info.Locked)
	local price = root:FindFirstChild("Price")
	show(price, info.Locked and info.Price ~= nil)
	if price ~= nil and info.Price ~= nil then
		local amount = math.floor(info.Price)
		local text = tostring(amount):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
		setText(price:FindFirstChild("Amount"), text)
	end
end

local function setCurrent(tile: any, current: boolean, hot: boolean)
	local ringFrame = tile.Root:FindFirstChild("Ring")
	local check = tile.Root:FindFirstChild("Check")
	show(check, current)
	if ringFrame ~= nil and ringFrame:IsA("GuiObject") then
		ringFrame.Visible = current or (hot and not tile.Info.Locked)
		local stroke = ringFrame:FindFirstChildOfClass("UIStroke")
		if stroke ~= nil then
			stroke.Transparency = if current then 0 else V2.HoverRing
		end
	end
end

local function refreshCurrent(self: any, state: any)
	local current = if state.Phase == "Pick" then EquipModel.dCurrent(state, state.Step) else nil
	for _, tile in self.Tiles do
		tile.Current = tile.Info.Item == current
		setCurrent(tile, tile.Current, tile.Anim.HoverTarget > 0)
	end
end

-- the shine band across one tile (a full-size white frame under a moving UIGradient, inside the tile's inner box)
local function sweep(self: any, tile: any, startAt: number, duration: number, holder: GuiObject?, fill: number?, radius: UDim?)
	local root = holder or tile.Root
	local clip = root:FindFirstChild("EquipSweep")
	if clip == nil then
		local frame = mark(Instance.new("Frame")) :: Frame
		frame.Name = "EquipSweep"
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.Size = UDim2.fromScale(fill or 0.86, fill or 0.86)
		frame.BackgroundColor3 = Color3.new(1, 1, 1)
		frame.BackgroundTransparency = 0
		frame.BorderSizePixel = 0
		frame.ZIndex = 2
		frame.Visible = false
		local corner = Instance.new("UICorner")
		corner.CornerRadius = radius or UDim.new(0.12, 0)
		corner.Parent = frame
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 20
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.42, 1),
			NumberSequenceKeypoint.new(0.5, 0.55),
			NumberSequenceKeypoint.new(0.58, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Parent = frame
		frame.Parent = root
		clip = frame
	end
	table.insert(self.Sweeps, { Frame = clip, Gradient = (clip :: Frame):FindFirstChildOfClass("UIGradient"), At = startAt, Duration = duration })
end

local function tileX(self: any, k: number, n: number): number
	local width = self.Choices.Size.X.Scale * W -- design px of the Choices box (phones: its TouchSize)
	local spacing = self.Choices:GetAttribute("TouchSpacing")
	local stepPx = if self.Phone and type(spacing) == "number" then spacing else V2.TileStep * width / 696
	return 0.5 + (k - (n + 1) / 2) * stepPx / math.max(width, 1)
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
	local list = EquipModel.dChoices(state, step)
	local n = #list
	local current = EquipModel.dCurrent(state, step)
	local height = self.Choices.Size.Y.Scale * H
	for k, info in list do
		local root = mark(self.TileProto:Clone()) :: GuiButton
		root.Name = "Tile_" .. info.Item
		root:SetAttribute("Index", k)
		root.Position = UDim2.fromScale(tileX(self, k, n), 0.5)
		root.Size = self.TileSize
		root.Visible = false
		local a = anim(root, height)
		local tile = { Anim = a, Root = root, Info = info, K = k, Current = info.Item == current, Dying = false }
		root.Parent = self.Choices
		setTile(self, tile, state, step)
		setCurrent(tile, tile.Current, false)
		local landAt = at + 0.06 + (k - 1) * T.TileStagger
		land(a, landAt, P.Splat, ts, if k % 2 == 0 then -1 else 1)
		sweep(self, tile, landAt + EquipMotion.landEnd(P.Splat, ts) * 0.55, V2.Sweep)
		wire(self, root, function()
			if tile.Dying then
				return
			end
			a.PressAt = self.Now
			if info.Locked then
				a.PunchAt = self.Now + 0.02
				a.Peak = 0.94
				UiFx.PlaySound(UiFx.Sounds.Error)
				return
			end
			if self.Options.OnPick ~= nil then
				self.Options.OnPick(k)
			end
		end, function(visual: string)
			if tile.Dying then
				return
			end
			local hot = visual == "Hot" or visual == "Pressed"
			a.HoverTarget = if hot and not info.Locked then 1 else 0
			setCurrent(tile, tile.Current, hot)
			if hot then
				self.HoverIndex = k
				if not info.Locked then
					sweep(self, tile, self.Now, V2.HoverSweep)
				end
			elseif self.HoverIndex == k then
				self.HoverIndex = 0
			end
		end, if info.Locked then { Sound = false } else nil)
		table.insert(self.Tiles, tile)
		spray(self, designOf(self, root) + Vector2.new(0, 30), 64, 3, at + 0.08 + (k - 1) * T.TileStagger, nil, { Hold = 0.12 })
	end
	self.Dim = 0
	self.DimAt = nil
end

local function moveOutline(self: any, step: number, at: number, fromStep: number?)
	local outline, tab = self.Outline, self.Tab
	outline.Root.Visible = true
	outline.Hidden = false
	tab.Hidden = false
	local slot = self.Slots[step].Anim.BasePos
	local target = UDim2.new(slot.X.Scale, slot.X.Offset, slot.Y.Scale, slot.Y.Offset)
	local tabY = tab.BasePos.Y
	if fromStep ~= nil then
		local from = self.Slots[fromStep].Anim.BasePos
		self.OutlineFrom = UDim2.new(from.X.Scale, from.X.Offset, from.Y.Scale, from.Y.Offset)
		self.TabFrom = UDim2.new(from.X.Scale, from.X.Offset, tabY.Scale, tabY.Offset)
		self.OutlineMoveAt = at
		land(outline, at + T.OutlineSlide - 0.02, P.Dot, 1, 1, T.OutlineFrom)
		land(tab, at, P.Stamp, 1.5)
	else
		self.OutlineFrom = nil
		self.TabFrom = nil
		land(outline, at, P.Dot, 2)
		land(tab, at + 0.08, P.Stamp, 2)
	end
	outline.BasePos = target
	tab.BasePos = UDim2.new(slot.X.Scale, slot.X.Offset, tabY.Scale, tabY.Offset)
	setText(tab.Root:FindFirstChild("Label"), EquipModel.Labels[step] or "")
end

local function saveGeometry(self: any)
	local save = self.SaveBtn
	local join = self.SaveJoin
	local base = if self.Phone then self.SaveTouch or join else join
	if self.Mode == "Join" then
		save.BasePos = base.Position
		save.BaseSize = base.Size
	else
		-- respawn: alone, centred, at full size (the join layout is the Figma's 0.92 pair)
		local k = 1 / V2.JoinSaveScale
		save.BasePos = UDim2.new(0.5, 0, base.Position.Y.Scale, base.Position.Y.Offset)
		save.BaseSize = UDim2.new(base.Size.X.Scale * k, base.Size.X.Offset * k, base.Size.Y.Scale * k, base.Size.Y.Offset * k)
	end
end

-- (phones) the phone or desktop layout for the gui's current size (`force`: apply even if unchanged)
function EquipViewV2._layout(self: any, force: boolean?)
	local size = self.Gui.AbsoluteSize
	local phone = size.Y > 1 and size.Y < EquipViewV2.PhoneHeight
	if self.ForcePhone ~= nil then
		phone = self.ForcePhone == true -- (specs) the phone layout on any screen
	end
	if phone == self.Phone and not force then
		return
	end
	self.Phone = phone
	self.SaveTouch = nil
	for _, item in self.Layouts do
		local position = if phone then item.TouchPosition else item.Position
		local extent = if phone then item.TouchSize else item.Size
		item.Frame.Size = extent
		item.Frame.Position = position
		local a = self.AnimOf[item.Frame]
		if a ~= nil then
			a.BasePos = position
			a.BaseSize = extent
			a.Hidden = phone and item.Hidden
		elseif item.Hidden then
			item.Frame.Visible = not phone
		end
		if item.Frame == self.SaveBtn.Root then
			self.SaveTouch = { Position = item.TouchPosition, Size = item.TouchSize }
		end
	end
	local quickHeight = self.QuickFrame.Size.Y.Scale * H
	for _, card in self.Cards do
		card.Anim.ParentHeight = quickHeight
	end
	self.CardRing.ParentHeight = quickHeight
	saveGeometry(self)
	-- an open frame follows: the live tiles, the ring on the current slot, the card ring on the selected card
	for _, tile in self.Tiles do
		tile.Root.Position = UDim2.fromScale(tileX(self, tile.K, #self.Tiles), 0.5)
		tile.Anim.BasePos = tile.Root.Position
		tile.Anim.ParentHeight = self.Choices.Size.Y.Scale * H
	end
	local state = self.State
	if state ~= nil then
		if state.Phase == "Pick" and self.Slots[state.Step] ~= nil then
			local slot = self.Slots[state.Step].Anim.BasePos
			self.Outline.BasePos = slot
			self.Tab.BasePos = UDim2.new(slot.X.Scale, slot.X.Offset, self.Tab.BasePos.Y.Scale, self.Tab.BasePos.Y.Offset)
			self.OutlineFrom = nil
			self.TabFrom = nil
		end
		placeCardRing(self, state.Selected)
	end
end

------------------------------------------------------------------------------------------------
-- Flows
------------------------------------------------------------------------------------------------

function EquipViewV2.Open(self: any, state: any, info: { Mode: string, Header: string }, now: number)
	self.State = state
	self.Mode = if info.Mode == "Join" then "Join" else "Respawn"
	self.IsOpen = true
	self.Now = now
	table.clear(self.Timers)
	setText(self.Header.Root:FindFirstChild("Label"), info.Header)
	local join = self.Mode == "Join"
	self.SpawnBtn.Hidden = not join
	self.BackBtn.Hidden = not join
	saveGeometry(self)
	land(self.Header, now, P.Panel, 4)
	for i = 1, 4 do
		drawSlot(self, state, i)
		land(self.Slots[i].Anim, now + 0.08 + (i - 1) * T.SlotStagger, P.Splat, 4, if i % 2 == 0 then -1 else 1)
		local card = self.Cards[i]
		land(card.Anim, now + 0.12 + (i - 1) * T.CardStagger, P.Panel, 4)
		card.Saved.Visible = false
		card.StampUntil = nil
	end
	drawCards(self, state)
	placeCardRing(self, state.Selected)
	self.CardRingFrom = nil
	self.CardRing.Hidden = false
	land(self.CardRing, now + 0.5, P.Dot, 2)
	land(self.SaveBtn, now + 0.25, P.Splat, 4)
	land(self.SpawnBtn, now + 0.3, P.Splat, 4)
	land(self.BackBtn, now + 0.35, P.Panel, 4)
	self.SaveBtn.Breathe = if state.Edited then 1 else 0
	setText(self.SaveBtn.Root:FindFirstChild("Target") and self.SaveBtn.Root.Target:FindFirstChild("Number"), tostring(state.Selected))
	if state.Phase == "Pick" then
		buildTiles(self, state, state.Step, now + 0.18, 4)
		moveOutline(self, state.Step, now + 0.42, nil)
	else
		clearTiles(self, now)
		self.Outline.Hidden = true
		self.Tab.Hidden = true
	end
	self.Dim = 0
end

function EquipViewV2.Refresh(self: any, state: any, now: number)
	self.State = state
	for i = 1, 4 do
		drawSlot(self, state, i)
	end
	drawCards(self, state)
	placeCardRing(self, state.Selected)
	refreshCurrent(self, state)
	self.SaveBtn.Breathe = if state.Edited then 1 else 0
	setText(self.SaveBtn.Root.Target:FindFirstChild("Number"), tostring(state.Selected))
end

-- A category opened by hand (a slot click, Q / E).
function EquipViewV2.Went(self: any, state: any, fromStep: number?, now: number)
	self.State = state
	buildTiles(self, state, state.Step, now, T.RowTimeScale)
	moveOutline(self, state.Step, now, fromStep)
end

local function becomeReady(self: any, state: any, at: number)
	after(self, at, function()
		if not self.IsOpen then
			return
		end
		local now = self.Now
		self.Outline.Leave = { At = now, Ts = 1 }
		self.Tab.Leave = { At = now, Ts = 1 }
		self.DimAt = now
		refreshCurrent(self, state)
		for i = 1, 4 do
			after(self, now + 0.05 + (i - 1) * T.ReadyStagger, function()
				if not self.IsOpen then
					return
				end
				local a = self.Slots[i].Anim
				a.PunchAt = self.Now
				a.Peak = T.ReadyPunch
			end)
		end
		if self.Mode == "Join" then
			self.SpawnBtn.PunchAt = now + 0.3
			self.SpawnBtn.Peak = 1.1
			self.SpawnBtn.Breathe = 1
		end
		if state.Edited then
			self.SaveBtn.PunchAt = now + 0.36
			self.SaveBtn.Peak = 1.08
		end
		UiFx.PlaySound(UiFx.Sounds.Confirm)
	end)
end

local function flyer(self: any, itemId: string, skin: string?, from: Vector2, to: Vector2, size0: number, size1: number, startAt: number, duration: number, rise: number, onLand: (() -> ())?)
	local frame = mark(Instance.new("ImageLabel")) :: ImageLabel
	frame.Name = "EquipFlyer"
	frame.Archivable = false
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(size0 / W, size0 / H)
	frame.ZIndex = 33
	frame.Visible = false
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.Parent = frame
	frame.Parent = self.InkLayer
	setPicture(frame, itemId, skin, EquipViewV2.Tilt.Tile)
	table.insert(self.Flyers, { Frame = frame, From = from, To = to, Size0 = size0, Size1 = size1, At = startAt, Duration = duration, Rise = rise, Trail = 0, OnLand = onLand })
end

-- The motion of a pick: the picture flies into its slot, the slot lands, single-choice slots pulse, then the next row.
function EquipViewV2.Picked(self: any, state: any, step: number, k: number, result: any, now: number)
	self.State = state
	local tile = self.Tiles[k]
	local slot = self.Slots[step]
	local to = designOf(self, slot.Root)
	if tile ~= nil then
		local from = designOf(self, tile.Root)
		for _, other in self.Tiles do
			other.Current = other == tile
			setCurrent(other, other.Current, false)
		end
		local key = EquipModel.Keys[step]
		local skin = if tile.Info.Item ~= RANDOM and key ~= "Special" then state.Slots.Skins[key] else nil
		flyer(self, tile.Info.Item, skin, from, to, 120, 116, now + 0.06, T.Fly, T.FlyRise, nil)
	end
	local landAt = now + 0.06 + T.Fly
	after(self, landAt, function()
		if not self.IsOpen then
			return
		end
		local t = self.Now
		drawSlot(self, state, step)
		local a = slot.Anim
		a.PunchAt = t
		a.Peak = T.LandPunch
		ring(self, to, 168, self.Ink, t)
		spray(self, to, 80, 6, t, nil, { Hold = 0.2 })
		drawCard(self, state, state.Selected)
		if result.Saved then -- the slots and the card now differ (or match again)
			local card = self.Cards[state.Selected]
			card.Anim.PunchAt = t
			card.Anim.Peak = 1.04
			if state.Edited and card.Edited ~= nil then
				local tag = self.EditedPop or {}
				self.EditedPop = tag
				tag[state.Selected] = t
			end
		end
		self.SaveBtn.Breathe = if state.Edited then 1 else 0
		UiFx.PlaySound(UiFx.Sounds.SplatIn)
	end)
	local skipAt = landAt + 0.12
	for n, skipped in result.Skipped do
		after(self, skipAt + (n - 1) * 0.18, function()
			if not self.IsOpen then
				return
			end
			local a = self.Slots[skipped].Anim
			a.PunchAt = self.Now
			a.Peak = T.SkipPunch
			skipTag(self, skipped, self.Now)
		end)
	end
	local nextAt = landAt + 0.1 + #result.Skipped * 0.18
	if result.Next ~= nil then
		after(self, nextAt, function()
			if not self.IsOpen then
				return
			end
			local t = self.Now
			buildTiles(self, state, result.Next, t, T.RowTimeScale)
			moveOutline(self, result.Next, t, step)
		end)
	else
		becomeReady(self, state, nextAt)
	end
end

-- A card loaded (1-4 or a click): the card ring slides over, the card's 4 pictures deal into the slots (each flips).
function EquipViewV2.Quick(self: any, state: any, index: number, now: number)
	local before = self.State
	self.State = state
	local from = self.CardRing.BasePos
	placeCardRing(self, index)
	if from ~= self.CardRing.BasePos then
		self.CardRingFrom = from
		self.CardRingMoveAt = now + 0.04
		land(self.CardRing, now + 0.04 + V2.CardSlide - 0.02, P.Dot, 1, 1, 0.9)
	end
	drawCards(self, state)
	local card = self.Cards[index]
	card.Anim.PunchAt = now + 0.06
	card.Anim.Peak = 1.06
	for k, key in EquipModel.Keys do
		local item = card.Root:FindFirstChild("Item" .. k)
		local fromPoint = if item ~= nil then designOf(self, item :: GuiObject) else designOf(self, card.Root)
		local slot = self.Slots[k]
		local itemId = EquipModel.dCurrent(state, k)
		local skin = if itemId ~= RANDOM and key ~= "Special" then state.Slots.Skins[key] else nil
		flyer(self, itemId, skin, fromPoint, designOf(self, slot.Root), 80, 116, now + 0.08 + (k - 1) * V2.DealStagger, V2.DealFly, V2.DealRise, function()
			if not self.IsOpen then
				return
			end
			local a = slot.Anim
			a.FlipAt = self.Now - 0.12
			a.OnFlip = function()
				drawSlot(self, state, k)
			end
			a.PunchAt = self.Now
			a.Peak = 1.12
			spray(self, designOf(self, slot.Root), 70, 3, self.Now)
		end)
	end
	self.SaveBtn.Breathe = 0
	setText(self.SaveBtn.Root.Target:FindFirstChild("Number"), tostring(index))
	local doneAt = now + 0.08 + 3 * V2.DealStagger + V2.DealFly + 0.02
	if before ~= nil and before.Phase == "Pick" then
		becomeReady(self, state, doneAt)
	else
		after(self, doneAt, function()
			refreshCurrent(self, state)
		end)
	end
end

-- Save Loadout: the 4 slot pictures fly into the highlighted card, its ring flashes green, SAVED! stamps.
function EquipViewV2.Save(self: any, state: any, index: number, changed: boolean, now: number)
	self.State = state
	self.SaveBtn.PressAt = now
	self.SaveBtn.Breathe = 0
	if self.SaveMain ~= nil then
		local corner = self.SaveMain:FindFirstChildOfClass("UICorner")
		sweep(self, nil, now, V2.SaveSweep, self.SaveMain, 1, if corner ~= nil then corner.CornerRadius else nil)
	end
	local card = self.Cards[index]
	if card == nil then
		return
	end
	if changed then
		for k, key in EquipModel.Keys do
			local item = card.Root:FindFirstChild("Item" .. k)
			local to = if item ~= nil then designOf(self, item :: GuiObject) else designOf(self, card.Root)
			local itemId = EquipModel.dCurrent(state, k)
			local skin = if itemId ~= RANDOM and key ~= "Special" then state.Slots.Skins[key] else nil
			flyer(self, itemId, skin, designOf(self, self.Slots[k].Root), to, 100, 80, now + 0.08 + (k - 1) * V2.SaveStagger, V2.SaveFly, -V2.SaveRise, function()
				if self.IsOpen then
					spray(self, to, 40, 2, self.Now, Color3.fromRGB(126, 255, 96), { Size = { 8, 14 } })
				end
			end)
		end
	end
	local doneAt = now + (if changed then 0.08 + 3 * V2.SaveStagger + V2.SaveFly + 0.02 else 0.05)
	after(self, doneAt, function()
		if not self.IsOpen then
			return
		end
		local t = self.Now
		drawCard(self, state, index)
		card.Anim.PunchAt = t
		card.Anim.Peak = 1.07
		self.CardRingGreenAt = t
		card.Saved.Visible = true
		land(card.Stamp, t, P.Stamp, 1)
		card.StampUntil = t + V2.Stamp
		spray(self, designOf(self, card.Root), 190, 8, t, Color3.fromRGB(126, 255, 96), { Size = { 10, 18 }, Distance = { 0.08, 0.3 } })
	end)
end

function EquipViewV2.Saved(_self: any, _index: number, _now: number)
	-- V2 shows the save when it is pressed (Save); the send itself needs no extra beat
end

function EquipViewV2.Refused(self: any, now: number)
	local card = if self.State ~= nil then self.Cards[self.State.Selected] else nil
	if card ~= nil then
		card.Anim.PunchAt = now
		card.Anim.Peak = 0.94
	end
end

function EquipViewV2.Close(self: any, now: number)
	self.IsOpen = false
	table.clear(self.Timers)
	local list = { self.Header, self.CardRing, self.SaveBtn, self.SpawnBtn, self.BackBtn, self.Outline, self.Tab }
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
	self.SpawnBtn.Breathe = 0
	self.SaveBtn.Breathe = 0
	clearTiles(self, now)
end

------------------------------------------------------------------------------------------------
-- The clock
------------------------------------------------------------------------------------------------

function EquipViewV2.Step(self: any, now: number, dt: number)
	self.Now = now
	self:_layout(false)
	if #self.Timers > 0 then
		local due, keep = {}, {}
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
	for _, a in self.Anims do
		local alpha = apply(a, now, dt)
		local dried = a.Leave ~= nil and now - a.Leave.At >= EquipMotion.dryEnd(a.Leave.Ts)
		a.Root.Visible = alpha > 0.02 and not a.Hidden and not dried
	end
	-- the ring and its tab slide between slots; the card ring between cards
	if self.OutlineFrom ~= nil then
		local u = math.clamp((now - self.OutlineMoveAt) / T.OutlineSlide, 0, 1)
		local k = EquipMotion.outCubic(u)
		local function lerp(from: UDim2, to: UDim2): UDim2
			return UDim2.fromScale(from.X.Scale + (to.X.Scale - from.X.Scale) * k, from.Y.Scale + (to.Y.Scale - from.Y.Scale) * k)
		end
		self.Outline.Root.Position = lerp(self.OutlineFrom, self.Outline.BasePos)
		if self.TabFrom ~= nil then
			self.Tab.Root.Position = lerp(self.TabFrom, self.Tab.BasePos)
		end
		if u >= 1 then
			self.OutlineFrom = nil
			self.TabFrom = nil
		end
	end
	if self.CardRingFrom ~= nil then
		local u = math.clamp((now - self.CardRingMoveAt) / V2.CardSlide, 0, 1)
		local k = EquipMotion.outCubic(u)
		local from, to = self.CardRingFrom :: UDim2, self.CardRing.BasePos
		self.CardRing.Root.Position = UDim2.fromScale(from.X.Scale + (to.X.Scale - from.X.Scale) * k, from.Y.Scale + (to.Y.Scale - from.Y.Scale) * k)
		if u >= 1 then
			self.CardRingFrom = nil
		end
	end
	local green = math.clamp(1 - (now - self.CardRingGreenAt) / V2.GreenFlash, 0, 1)
	local ringImage = self.CardRing.Root :: ImageLabel
	ringImage.ImageColor3 = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(126, 255, 96), green)
	-- tiles: live, dimmed once READY, and the dying ones drying away
	local dim = if self.DimAt ~= nil then math.clamp((now - self.DimAt) / 0.2, 0, 1) * V2.ReadyDim else 0
	for _, tile in self.Tiles do
		local alpha = apply(tile.Anim, now, dt)
		tile.Root.Visible = alpha > 0.02
		local face = tile.Root:FindFirstChild("Face")
		if face ~= nil and face:IsA("ImageLabel") then
			local shade = 1 - (if tile.Anim.HoverTarget > 0 then 0 else dim)
			face.ImageColor3 = Color3.new(shade, shade, shade)
		end
		local render = tile.Root:FindFirstChild("Render")
		if render ~= nil and render:IsA("GuiObject") then
			render.Rotation = V2.HoverTilt * tile.Anim.Hover
		end
	end
	for index = #self.Dying, 1, -1 do
		local tile = self.Dying[index]
		local alpha = apply(tile.Anim, now, dt)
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
		local u = (now - f.At) / f.Duration
		if u >= 1 then
			f.Frame:Destroy()
			table.remove(self.Flyers, index)
			if f.OnLand ~= nil then
				f.OnLand()
			end
		elseif u >= 0 then
			local p, rot = EquipMotion.fly(u, f.From, f.To, f.Rise)
			local size = f.Size0 + (f.Size1 - f.Size0) * EquipMotion.outCubic(u)
			f.Frame.Visible = true
			f.Frame.Position = UDim2.fromScale(p.X / W, p.Y / H)
			f.Frame.Size = UDim2.fromScale(size / W, size / H)
			f.Frame.Rotation = rot
			if u > f.Trail * 0.25 + 0.15 and f.Trail < 3 then
				f.Trail += 1
				spray(self, p, 18, 1, now, nil, { Distance = { 0.1, 0.4 }, Size = { 9, 14 } })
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
			item.Frame:Destroy()
			table.remove(self.Tags, index)
		else
			item.Frame.Visible = age >= 0
		end
	end
	for index = #self.Sweeps, 1, -1 do
		local s = self.Sweeps[index]
		local u = (now - s.At) / s.Duration
		if s.Frame.Parent == nil or u >= 1 then
			if s.Frame.Parent ~= nil then
				s.Frame.Visible = false
			end
			table.remove(self.Sweeps, index)
		elseif u >= 0 and s.Gradient ~= nil then
			s.Frame.Visible = true
			s.Gradient.Offset = Vector2.new(-1 + 2 * EquipMotion.outCubic(u), 0)
		end
	end
	-- Save Loadout's face: brighter while EDITED
	local colors = self.SaveColors
	if colors ~= nil and self.SaveGradient ~= nil then
		self.SaveBright = EquipMotion.ease(self.SaveBright, if self.SaveBtn.Breathe > 0 then 1 else 0, dt, V2.BrightIn, V2.BrightIn)
		if math.abs(self.SaveBright - self.SaveBrightShown) > 0.01 or (self.SaveBright == 0 and self.SaveBrightShown ~= 0) then
			self.SaveBrightShown = self.SaveBright
			local k = V2.SaveBright * self.SaveBright
			local points = {}
			for _, point in (colors :: ColorSequence).Keypoints do
				table.insert(points, ColorSequenceKeypoint.new(point.Time, point.Value:Lerp(Color3.new(1, 1, 1), k)))
			end
			self.SaveGradient.Color = ColorSequence.new(points)
		end
	end
	-- cards: the EDITED tag pop, the SAVED! stamp
	local pops = self.EditedPop
	for i, card in self.Cards do
		local popAt = if pops ~= nil then pops[i] else nil
		local tag = card.Edited
		if tag ~= nil and tag:IsA("GuiObject") and popAt ~= nil then
			local l = EquipMotion.land(now - popAt, P.Stamp, 1, 1, nil)
			local base = tag:GetAttribute("EquipBaseSize")
			if typeof(base) ~= "UDim2" then
				tag:SetAttribute("EquipBaseSize", tag.Size)
				base = tag.Size
			end
			local b = base :: UDim2
			tag.Size = UDim2.new(b.X.Scale * l.Scale, 0, b.Y.Scale * l.Scale, 0)
			if now - popAt > EquipMotion.landEnd(P.Stamp, 1) then
				tag.Size = b
				pops[i] = nil
			end
		end
		if card.StampUntil ~= nil then
			if now >= card.StampUntil then
				card.StampUntil = nil
				card.Saved.Visible = false
			else
				apply(card.Stamp, now, dt)
				card.Saved.Visible = true
			end
		end
	end
	self.Spray:Step(now)
end

-- the gamepad / keyboard hover: tile k as the hot one
function EquipViewV2.HoverTile(self: any, k: number)
	for _, tile in self.Tiles do
		local hot = tile.K == k and not tile.Info.Locked
		tile.Anim.HoverTarget = if hot then 1 else 0
		setCurrent(tile, tile.Current, tile.K == k)
	end
	self.HoverIndex = k
end

function EquipViewV2.FirstSelectable(self: any): GuiObject?
	for _, tile in self.Tiles do
		if not tile.Info.Locked then
			return tile.Root
		end
	end
	return self.Slots[1].Root
end

function EquipViewV2.Inspect(self: any): { [string]: any }
	local tiles, locked = {}, {}
	for _, tile in self.Tiles do
		table.insert(tiles, tile.Info.Item)
		if tile.Info.Locked then
			table.insert(locked, tile.Info.Item)
		end
	end
	local edited = {}
	for i, card in self.Cards do
		if card.Edited ~= nil and card.Edited.Visible then
			table.insert(edited, i)
		end
	end
	return {
		Design = "V2",
		Open = self.IsOpen,
		Mode = self.Mode,
		Tiles = tiles,
		Locked = locked,
		EditedCards = edited,
		SaveBreathing = self.SaveBtn.Breathe > 0,
		SaveBright = math.floor(self.SaveBrightShown * 100 + 0.5) / 100,
		Dying = #self.Dying,
		Flyers = #self.Flyers,
		Droplets = self.Spray:Count(),
		Timers = #self.Timers,
		Phone = self.Phone,
	}
end

function EquipViewV2.Destroy(self: any)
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
	table.clear(self.Tiles)
	table.clear(self.Dying)
	for _, f in self.Flyers do
		f.Frame:Destroy()
	end
	table.clear(self.Flyers)
	for _, item in self.Tags do
		item.Frame:Destroy()
	end
	table.clear(self.Tags)
	self.Spray:Destroy()
	if self.Topbar ~= nil then
		pcall(function()
			self.Topbar:Disconnect()
		end)
	end
	-- every runtime instance left (sweeps inside template slots / cards, 3D renders)
	for _, d in self.Gui:GetDescendants() do
		if d:GetAttribute(EquipViewV2.RuntimeAttribute) == true then
			d:Destroy()
		end
	end
end

return table.freeze(EquipViewV2)
