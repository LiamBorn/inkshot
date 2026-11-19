--!strict
--[[
	EquipViewV4 — the binder for LoadoutSelect v2 (StarterGui.UI.EquipScreen with Version = "LoadoutSelectNew": Figma
	"LoadoutSelectNew" 1319:24, page InkShot, section 1319:2; reference/loadout_select_v2/PLAN.md; user 2026-10-27:
	"Studio is open, go with the recommendations and make it live"). The look and the motion of the user's RIVALS clip,
	with the user's weapon cards as the list. Picked by the EquipView dispatcher; EquipViewV3 binds the 10-17
	LoadoutSelect (rollback = put it back as EquipScreen: reference/loadout_select_v2/build/rollback.lua).

	  * one row of four slots (Primary, Secondary, Utility, Ability: D1); the white stroke marks the slot being picked;
	  * under it one row of cards, EquipModel.dChoices(state, step) without Random: 125 px, 10 px apart, centred. The
	    card colour is the item's rarity (ItemRarity; D3, PLAN §6: EquipViewV4.Looks). The card you are on (mouse or
	    pad) wears the white Selected frame, else the item already in the slot (D10, D15). Items not owned stay in the
	    list shaded, with a padlock and the coin price (D9);
	  * pictures: the game's renders (EquipViewV4.Images), guns turned 25 degrees, barrel up-right like the user's card
	    art (D2); a gun on another skin, or with no picture, gets a WeaponModels 3D render;
	  * motion (the clip, PLAN §4): after the blur everything appears at once; the stroke pops x1.15 -> 1 in 0.12 s;
	    pictures pop x0.85 -> 1, 0.02 s apart; hover x1.1, press x0.9; a pick swaps at once (the slot's picture pops
	    x1.15 -> 1, the stroke jumps on, the list is the next slot's); one-item slots fill as the stroke passes (D8);
	    the screen is gone 0.3 s after the last pick (D7: :Picked returns that time, and AutoDeployDelay = 0 tells the
	    controller not to wait longer);
	  * SPAWN too early: the empty slot shakes +-7 px for 0.32 s and the toast says what to pick; a locked card shakes
	    and says what it costs; no slime (D4), no key badges (D5), no hint or Back (D6);
	  * phones (under PhoneHeight px tall): Content.Phone scales the whole screen x1.25 (D12).

	  EquipViewV4.new(gui, options) -> View     options = { Ink, OnPick(k), OnSlot(step), OnSpawn(), OnBack(), ... }
	  :Open(state, info, now)   info = { Mode = "Join" | "Respawn", Header = string }
	  :Refresh(state, now)   :Went(state, fromStep, now)   :Picked(state, step, k, result, now) -> number?
	  :Incomplete(state, step, now)   :Refused(now)   :Close(now)   :Step(now, dt)
	  :Category() / :Quick() / :Save() / :Saved() (nothing to do in this design)
	  :HoverTile(k)   :FirstSelectable()   :Inspect()   :Destroy()   .Design = "V4"   .AutoDeployDelay = 0
	Template contract: reference/loadout_select_v2/build/template_v4.lua. Owner: LoadoutSelect v2 build, 2026-10-27.
]]

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EquipModel = require(script.Parent.EquipModel)
local EquipMotion = require(script.Parent.EquipMotion)

local Controllers = script.Parent.Parent -- Controllers (EquipController's parent)
local Client = Controllers.Parent
local UiFx = require(Client.UI.UiFx)
local WeaponModels = require(Controllers.LobbyController.WeaponModels)

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)

local ItemRarity: any = nil
do
	local module = ReplicatedStorage.Shared.Config:FindFirstChild("ItemRarity")
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" and type(result.of) == "function" then
			ItemRarity = result
		end
	end
end

local EquipViewV4 = {}
EquipViewV4.__index = EquipViewV4
EquipViewV4.Design = "V4"
EquipViewV4.Version = "LoadoutSelectNew" -- the template's Version attribute
EquipViewV4.RuntimeAttribute = "EquipV4Runtime" -- every instance the binder makes (Destroy removes them)
EquipViewV4.PhoneHeight = 500 -- px: a shorter screen is a phone
EquipViewV4.PhoneScale = 1.25 -- D12
EquipViewV4.AutoDeployDelay = 0 -- D7: the join deploys when :Picked says the screen is gone

local RANDOM = EquipModel.Random
local DEFAULT_SKIN = (ItemCatalog :: any).DefaultSkinId or "Default"
local W, H = 1920, 1080
local CARD, GAP = 125, 10 -- design px (the user's cards)

-- the clip's motion (PLAN §4): seconds and scales
EquipViewV4.Motion = table.freeze({
	AppearJoin = 0.5, -- join: the world blurs, then everything appears at once
	AppearRespawn = 0.25, -- after a death and the prematch: the lighter blur is up sooner
	StrokeAt = 0.05, StrokePop = 1.15, StrokeTime = 0.12,
	PictureAt = 0.1, PictureStagger = 0.02, PicturePop = 0.85, PictureTime = 0.1,
	FillPop = 1.15, FillTime = 0.12, -- a slot taking its item
	Hover = 1.1, Press = 0.9, HoverTau = 0.035, -- about 0.1 s to settle
	GoneAfter = 0.3, -- D7
	ShakePx = 7, ShakeTime = 0.32, ShakeRate = 2 * math.pi * 9,
	Punch = 0.94, PunchTime = 0.2, -- a refused save
})
local M = EquipViewV4.Motion

EquipViewV4.TierOrder = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary" })
-- today's tiers, used while ReplicatedStorage.Shared.Config.ItemRarity is missing (as EquipViewV3)
EquipViewV4.Tiers = table.freeze({
	InkAK = "Common", InkPistol = "Common", InkGrenade = "Common",
	InkBurstRifle = "Uncommon",
	InkShotgun = "Rare", TidalSlam = "Rare",
	InkSniper = "Epic", InkTempest = "Epic",
	InkRPG = "Legendary",
})
-- The user's five cards (PLAN §6), read from Figma 1319:24 on 2026-10-27: Body = the card (top, 60 %), Bottom = the band
-- (top, Bottom[4], bottom), Pattern = the diamonds' colour (60 % down) and their alpha above the band, Lightning = the
-- lightning band, Outline = the title's outline. The Selected look's panel uses the same colours (its fill = Body).
EquipViewV4.Looks = table.freeze({
	Common = table.freeze({ Body = { "#FFFFFF", "#D2D2D2" }, Bottom = { "#DDDDDD", "#A6A6A6", "#505050", 0.45 },
		Pattern = { "#CACACA", "#B9B9B9", 0.32 }, Lightning = "#737373", Outline = "#565656" }),
	Uncommon = table.freeze({ Body = { "#BDF6C2", "#A8EEA6" }, Bottom = { "#55ECA0", "#2EE16D", "#02C914", 0.45 },
		Pattern = { "#5DC872", "#5DC872", 0.32 }, Lightning = "#02C70E", Outline = "#0B7A22" }),
	Rare = table.freeze({ Body = { "#34D4FF", "#1FB2F8" }, Bottom = { "#2C9BF2", "#30AEFA", "#2ECAFC", 0.5 },
		Pattern = { "#0A6FD8", "#0A6FD8", 0.5 }, Lightning = "#38D2FF", Outline = "#0B5BB4" }),
	Epic = table.freeze({ Body = { "#FFBDFC", "#F8B0FC" }, Bottom = { "#C159FE", "#E560FF", "#FE61FE", 0.45 },
		Pattern = { "#E86AD8", "#E86AD8", 0.3 }, Lightning = "#FF5FFD", Outline = "#8E1AA0" }),
	Legendary = table.freeze({ Body = { "#FFDCA6", "#FFE2A0" }, Bottom = { "#FF9437", "#FFAE3B", "#FFC634", 0.45 },
		Pattern = { "#FFE04A", "#FFE04A", 0.5 }, Lightning = "#FEC535", Outline = "#B85A08" }),
})
-- the uploaded renders (default skins; the same as EquipViewV3's)
EquipViewV4.Images = table.freeze({
	InkAK = "rbxassetid://111065336247886",
	InkBurstRifle = "rbxassetid://124722380147483",
	InkShotgun = "rbxassetid://130211859010797",
	InkSniper = "rbxassetid://93123389535738",
	InkPistol = "rbxassetid://107787265805588",
	InkGrenade = "rbxassetid://111038891178405",
	InkRPG = "rbxassetid://78019984292297",
	TidalSlam = "rbxassetid://124187274230405",
	InkTempest = "rbxassetid://117359846651815",
})
-- Each render's image box (holder scale) that makes its content fill its kind's box (EquipViewV3's measurements: the
-- uploads carry different transparent margins); KindSize is the box for an item without one (a 3D render).
EquipViewV4.PictureSize = table.freeze({
	InkAK = Vector2.new(1.259, 1.101),
	InkBurstRifle = Vector2.new(1.106, 0.968),
	InkShotgun = Vector2.new(1.211, 1.059),
	InkSniper = Vector2.new(1.27, 0.922),
	InkPistol = Vector2.new(0.829, 0.726),
	InkRPG = Vector2.new(1.264, 1.107),
	InkGrenade = Vector2.new(0.948, 0.83),
	TidalSlam = Vector2.new(0.864, 0.76),
	InkTempest = Vector2.new(0.923, 0.807),
})
EquipViewV4.KindSize = table.freeze({
	Gun = Vector2.new(1.22, 0.7),
	Tall = Vector2.new(0.6, 0.8),
	Icon = Vector2.new(0.8, 0.76),
})
-- Where a picture sits: Scale times its size, Centre in its holder's scale, Rotation in Roblox degrees (-25 = the
-- barrel up-right, like the user's card art: D2). On a card the art rises over the card's top edge, as in Figma.
EquipViewV4.Boxes = table.freeze({
	Card = table.freeze({
		Gun = table.freeze({ Scale = 0.85, Centre = Vector2.new(0.5, 0.36), Rotation = -25 }),
		Tall = table.freeze({ Scale = 0.8, Centre = Vector2.new(0.5, 0.38), Rotation = -20 }),
		Icon = table.freeze({ Scale = 0.85, Centre = Vector2.new(0.5, 0.4), Rotation = 0 }),
	}),
	Slot = table.freeze({
		Gun = table.freeze({ Scale = 0.8, Centre = Vector2.new(0.5, 0.5), Rotation = -25 }),
		Tall = table.freeze({ Scale = 0.85, Centre = Vector2.new(0.5, 0.5), Rotation = -20 }),
		Icon = table.freeze({ Scale = 0.95, Centre = Vector2.new(0.5, 0.5), Rotation = 0 }),
	}),
})
EquipViewV4.BlankWords = table.freeze({ "primary", "secondary", "utility", "ability" })

------------------------------------------------------------------------------------------------
-- Items (as EquipViewV3)
------------------------------------------------------------------------------------------------

local function catalogItem(itemId: string?): any
	if itemId == nil then
		return nil
	end
	local item = (ItemCatalog.Items :: any)[itemId]
	return if type(item) == "table" then item else nil
end

local function isSpecial(itemId: string?): boolean
	local item = catalogItem(itemId)
	return item ~= nil and item.Kind == "Special"
end

-- "Gun" (turned up-right), "Tall" (the grenade) or "Icon" (abilities)
local function kindOf(itemId: string?): string
	if itemId == nil or itemId == "" or isSpecial(itemId) then
		return "Icon"
	end
	local item = catalogItem(itemId)
	if itemId == "InkGrenade" or (item ~= nil and item.Kind == "SubWeapon") then
		return "Tall"
	end
	return "Gun"
end

-- "Ink AK" -> "AK": guns drop the "Ink " they all share; abilities keep their whole name ("Ink Tempest")
local function shortName(itemId: string?): string
	if itemId == nil or itemId == "" then
		return ""
	end
	local item = catalogItem(itemId)
	local name = if item ~= nil and type(item.DisplayName) == "string"
		then item.DisplayName
		else (string.gsub(itemId, "(%l)(%u)", "%1 %2"))
	if isSpecial(itemId) then
		return name
	end
	return string.match(name, "^Ink (.+)$") or name
end
EquipViewV4.shortName = shortName

local function rarityOf(itemId: string?): string
	if itemId == nil or itemId == "" then
		return "Common"
	end
	if ItemRarity ~= nil then
		local ok, tier = pcall(ItemRarity.of, itemId)
		if ok and type(tier) == "string" and table.find(EquipViewV4.TierOrder, tier) ~= nil then
			return tier
		end
	end
	return EquipViewV4.Tiers[itemId] or "Common"
end
EquipViewV4.rarityOf = rarityOf

export type Info = { Item: string, Locked: boolean, Price: number?, Pick: number }

-- The cards of a step, never Random. A draft state: dChoices with locked items; a v1 state: the owned ids. Pick = the
-- controller's index for OnPick.
local function itemsOf(state: any, step: number): { Info }
	local list: { Info } = {}
	if state == nil or EquipModel.Keys[step] == nil then
		return list
	end
	if state.Draft == true then
		for k, tile in EquipModel.dChoices(state, step) do
			if tile.Item ~= RANDOM then
				table.insert(list, { Item = tile.Item, Locked = tile.Locked == true, Price = tile.Price, Pick = k })
			end
		end
	else
		for k, id in EquipModel.choices(state, step) do
			if id ~= RANDOM then
				table.insert(list, { Item = id, Locked = false, Price = nil, Pick = k })
			end
		end
	end
	return list
end

-- the item in a step's slot ("" for a slot not picked yet at join: the blank start)
local function slotItem(state: any, step: number): string
	local key = EquipModel.Keys[step]
	if state == nil or key == nil then
		return ""
	end
	if state.Draft == true and type(state.Blank) == "table" and state.Blank[key] == true then
		return ""
	end
	local slots = if state.Draft == true then state.Slots else EquipModel.loadout(state)
	local item = if type(slots) == "table" then slots[key] else nil
	return if type(item) == "string" then item else ""
end

local function slotSkin(state: any, step: number): string?
	local key = EquipModel.Keys[step]
	if state == nil or key == nil or key == "Special" then
		return nil
	end
	if state.Draft == true and type(state.Blank) == "table" and state.Blank[key] == true then
		return nil
	end
	local slots = if state.Draft == true then state.Slots else EquipModel.loadout(state)
	local skins = if type(slots) == "table" then slots.Skins else nil
	return if type(skins) == "table" then skins[key] else nil
end

local function comma(amount: number): string
	local text = tostring(math.floor(amount))
	local out = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function lockedText(info: Info): string
	local name = shortName(info.Item)
	if info.Price ~= nil then
		return string.format("%s is locked: buy it in the Weapons screen for %s coins", name, comma(info.Price))
	end
	return name .. " is locked"
end

------------------------------------------------------------------------------------------------
-- Instances
------------------------------------------------------------------------------------------------

local function mark(instance: Instance): Instance
	instance:SetAttribute(EquipViewV4.RuntimeAttribute, true)
	return instance
end

local function need(root: Instance, path: { string }): Instance
	local node: Instance? = root
	for _, name in path do
		node = if node ~= nil then node:FindFirstChild(name) else nil
	end
	if node == nil then
		error("EquipScreen (V4): missing " .. table.concat(path, "."), 3)
	end
	return node :: Instance
end

-- every TextLabel of a designer label (a TextLabel, or a Frame { Shadow, Text }), so shadows keep the text
local function labels(root: Instance?): { TextLabel }
	local out: { TextLabel } = {}
	if root == nil then
		return out
	end
	if root:IsA("TextLabel") then
		table.insert(out, root)
	end
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") then
			table.insert(out, d)
		end
	end
	return out
end

local function setText(root: Instance?, text: string)
	for _, label in labels(root) do
		if label.Text ~= text then
			label.Text = text
		end
	end
end

local function textOf(root: Instance?): string?
	if root == nil then
		return nil
	end
	local inner = root:FindFirstChild("Text", true)
	if inner ~= nil and inner:IsA("TextLabel") then
		return inner.Text
	end
	local list = labels(root)
	return if #list > 0 then list[1].Text else nil
end

local function scaled(u: UDim2, s: number): UDim2
	return UDim2.new(u.X.Scale * s, u.X.Offset * s, u.Y.Scale * s, u.Y.Offset * s)
end

-- A picture holder (an ImageLabel "Render") on a card or in a slot (`where`): the uploaded render in its kind's box, or
-- a 3D render for a skinned gun / a gun with no picture.
local function setPicture(render: ImageLabel, itemId: string?, skinId: string?, where: string)
	local kind = kindOf(itemId)
	local box = (EquipViewV4.Boxes :: any)[where][kind]
	local picture = if itemId ~= nil then (EquipViewV4.Images :: any)[itemId] else nil
	local gun = itemId ~= nil and itemId ~= "" and kind ~= "Icon"
	local skinned = gun and skinId ~= nil and skinId ~= "" and skinId ~= DEFAULT_SKIN
	local size: Vector2 = (if not skinned and itemId ~= nil then (EquipViewV4.PictureSize :: any)[itemId] else nil)
		or (EquipViewV4.KindSize :: any)[kind]
	size *= box.Scale
	render.Size = UDim2.fromScale(size.X, size.Y)
	render.Position = UDim2.fromScale(box.Centre.X, box.Centre.Y)
	render.Rotation = box.Rotation
	render.ScaleType = Enum.ScaleType.Fit
	if gun and (skinned or picture == nil) then
		render.Image = ""
		local ok = pcall(WeaponModels.icon, render, itemId, skinId, 0)
		if ok then
			local icon = render:FindFirstChildWhichIsA("ViewportFrame")
			if icon ~= nil then
				mark(icon)
			end
		end
	else
		pcall(WeaponModels.icon, render, nil)
		render.Image = picture or ""
	end
end
EquipViewV4.setPicture = setPicture

-- a tier's colours as the UIGradient sequences (built once per tier)
local LOOKS: { [string]: any } = {}
local function lookOf(tier: string): any
	local cached = LOOKS[tier]
	if cached ~= nil then
		return cached
	end
	local raw = (EquipViewV4.Looks :: any)[tier] or EquipViewV4.Looks.Common
	local white = Color3.new(1, 1, 1)
	local a = raw.Pattern[3]
	cached = {
		Body = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex(raw.Body[1])),
			ColorSequenceKeypoint.new(0.6, Color3.fromHex(raw.Body[2])),
			ColorSequenceKeypoint.new(1, Color3.fromHex(raw.Body[2])),
		}),
		Bottom = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex(raw.Bottom[1])),
			ColorSequenceKeypoint.new(raw.Bottom[4], Color3.fromHex(raw.Bottom[2])),
			ColorSequenceKeypoint.new(1, Color3.fromHex(raw.Bottom[3])),
		}),
		Pattern = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex(raw.Pattern[1])),
			ColorSequenceKeypoint.new(0.6, Color3.fromHex(raw.Pattern[2])),
			ColorSequenceKeypoint.new(0.66, white),
			ColorSequenceKeypoint.new(1, white),
		}),
		PatternT = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1 - a),
			NumberSequenceKeypoint.new(0.6, 1 - a),
			NumberSequenceKeypoint.new(0.66, 0.86),
			NumberSequenceKeypoint.new(1, 0.9),
		}),
		Lightning = Color3.fromHex(raw.Lightning),
		Outline = Color3.fromHex(raw.Outline),
	}
	LOOKS[tier] = cached
	return cached
end
EquipViewV4.lookOf = lookOf

local function grade(part: Instance?, color: ColorSequence, transparency: NumberSequence?)
	local g = if part ~= nil then part:FindFirstChildOfClass("UIGradient") else nil
	if g ~= nil then
		g.Color = color
		if transparency ~= nil then
			g.Transparency = transparency
		end
	end
end

-- a button the binder animates itself: UiFx keeps its sound / selection ring / hit area at scale 1
local function wire(self: any, button: GuiButton, onActivated: () -> (), onVisual: ((string) -> ())?, into: { any }?)
	local hit = button:FindFirstChild("UiFxHitArea")
	if hit ~= nil and button:GetAttribute(EquipViewV4.RuntimeAttribute) == true then
		hit:Destroy() -- a clone's copy (UiFx makes its own)
	end
	local handle = UiFx.Button(button, { HoverScale = 1, PressScale = 1 } :: any)
	local list = into or self.Connections
	table.insert(list, handle.Activated:Connect(onActivated))
	if onVisual ~= nil then
		table.insert(list, handle.StateChanged:Connect(onVisual))
	end
	return handle
end

------------------------------------------------------------------------------------------------
-- Motion curves (pure, on the controller's clock)
------------------------------------------------------------------------------------------------

local function easeOut(u: number): number
	local x = math.clamp(u, 0, 1)
	return 1 - (1 - x) * (1 - x)
end

-- from -> 1 over `time` s from `at` (callers hide the part before `at`)
local function pop(now: number, at: number, from: number, time: number): number
	local age = now - at
	if age >= time then
		return 1
	end
	return from + (1 - from) * easeOut(math.max(age, 0) / time)
end

local function shake(now: number, at: number): number
	local age = now - at
	if age < 0 or age >= M.ShakeTime then
		return 0
	end
	return math.sin(age * M.ShakeRate) * M.ShakePx * (1 - age / M.ShakeTime)
end

local function punch(now: number, at: number): number
	local age = now - at
	if age < 0 or age >= M.PunchTime then
		return 1
	end
	return M.Punch + (1 - M.Punch) * easeOut(age / M.PunchTime)
end
EquipViewV4.pop = pop
EquipViewV4.shake = shake

------------------------------------------------------------------------------------------------
-- Records
------------------------------------------------------------------------------------------------

type Slot = {
	Root: GuiButton,
	Step: number,
	Render: ImageLabel,
	BaseSize: UDim2,
	BasePos: UDim2,
	RenderSize: UDim2,
	Item: string,
	Skin: string?,
	PopAt: number,
	PopFrom: number,
	PopTime: number,
	ShakeAt: number,
	PunchAt: number,
}

type Card = {
	Root: GuiButton,
	Info: Info,
	K: number,
	Pick: number,
	Item: string,
	Tier: string,
	Current: boolean,
	Spent: boolean,
	Dead: boolean,
	Hot: boolean,
	Pressed: boolean,
	Scale: number,
	SelOn: boolean,
	ShakeAt: number,
	PopAt: number,
	BaseSize: UDim2,
	BasePos: UDim2,
	RenderSize: UDim2,
	TitleBase: UDim2,
	TitleSelY: number,
	Body: GuiObject,
	Sel: GuiObject,
	Render: ImageLabel,
	Title: GuiObject,
	Lock: GuiObject,
	Connections: { any },
}

function EquipViewV4.new(gui: ScreenGui, options: any): any
	local screen = gui:FindFirstChild("Screen")
	if screen == nil then
		error("EquipScreen (V4): missing Screen", 2)
	end
	local content = need(screen :: Instance, { "Board", "Content" }) :: GuiObject
	for _, path in {
		{ "Header", "Label" }, { "Stroke" }, { "List" }, { "Toast", "Bar" }, { "Toast", "Label" },
		{ "Templates", "Card", "Body", "Bottom" }, { "Templates", "Card", "Body", "Pattern" },
		{ "Templates", "Card", "Body", "Lightning" }, { "Templates", "Card", "Sel", "Fill" },
		{ "Templates", "Card", "Sel", "Bottom" }, { "Templates", "Card", "Sel", "Pattern" },
		{ "Templates", "Card", "Sel", "Lightning" }, { "Templates", "Card", "Render" }, { "Templates", "Card", "Title" },
		{ "Templates", "Card", "Lock", "Price", "Amount" },
	} do
		need(content, path)
	end
	for i = 1, 4 do
		need(content, { "Slots", "Slot" .. i, "Render" })
	end
	local self = setmetatable({}, EquipViewV4) :: any
	self.Gui = gui
	self.Content = content
	self.Options = options or {}
	self.Ink = self.Options.Ink or Color3.fromRGB(255, 138, 20)
	self.Connections = {}
	self.Cards = {} :: { Card }
	self.State = nil
	self.Mode = "Respawn"
	self.IsOpen = false
	self.OpenedAt = -math.huge
	self.AppearAt = math.huge
	self.Now = 0
	self.ListStep = nil :: number?
	self.StrokeStep = nil :: number?
	self.StrokePopAt = -math.huge
	self.Ready = false
	self.ToastAt = -math.huge
	self.ToastText = ""
	self.Phone = false
	self.ForcePhone = nil :: boolean?
	self.HotCard = nil :: Card?
	self.SelectedCard = nil :: Card?
	self.HeaderLabel = (content :: any).Header.Label

	-- the four slots (steps 1-4)
	local slotsFrame = content:FindFirstChild("Slots") :: GuiObject
	self.SlotsFrame = slotsFrame
	self.SlotsDesign = Vector2.new(slotsFrame.Size.X.Scale * W, slotsFrame.Size.Y.Scale * H)
	self.Slots = {} :: { Slot }
	for i = 1, 4 do
		local root = slotsFrame:FindFirstChild("Slot" .. i) :: GuiButton
		local render = root:FindFirstChild("Render") :: ImageLabel
		render.Visible = false
		local slot: Slot = {
			Root = root,
			Step = i,
			Render = render,
			BaseSize = root.Size,
			BasePos = root.Position,
			RenderSize = render.Size,
			Item = "",
			Skin = nil,
			PopAt = -math.huge,
			PopFrom = 1,
			PopTime = M.PictureTime,
			ShakeAt = -math.huge,
			PunchAt = -math.huge,
		}
		wire(self, root, function()
			self:_slot(slot)
		end)
		self.Slots[i] = slot
	end

	-- the stroke (one part: it jumps to the slot being picked and pops)
	local stroke = content:FindFirstChild("Stroke") :: GuiObject
	self.Stroke = stroke
	self.StrokeBase = stroke.Size
	stroke.Visible = false

	-- the list: runtime copies of Templates.Card ("Card_<itemId>")
	local list = content:FindFirstChild("List") :: GuiObject
	self.List = list
	self.ListDesign = Vector2.new(list.Size.X.Scale * W, list.Size.Y.Scale * H)
	local templates = content:FindFirstChild("Templates") :: GuiObject
	templates.Visible = false
	self.CardProto = (templates:FindFirstChild("Card") :: GuiObject):Clone()

	-- the toast
	local toast = content:FindFirstChild("Toast") :: GuiObject
	self.Toast = toast
	toast.Visible = false
	self.ToastBase = toast.Size
	self.ToastBar = toast:FindFirstChild("Bar") :: GuiObject
	self.ToastLabel = toast:FindFirstChild("Label") :: TextLabel

	-- the item pictures load now, so a card never shows blank the first time it appears (ImageLabels, not id strings:
	-- ContentProvider reports Failure for bare ids)
	task.spawn(function()
		local holders = {}
		for _, id in EquipViewV4.Images do
			local label = Instance.new("ImageLabel")
			label.Image = id
			table.insert(holders, label)
		end
		pcall(function()
			ContentProvider:PreloadAsync(holders)
		end)
		for _, label in holders do
			label:Destroy()
		end
	end)

	-- phones: the whole screen x1.25, now and on every resize
	self.PhoneUIScale = content:FindFirstChild("Phone")
	self:_layout(true)
	table.insert(self.Connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_layout(false)
	end))
	content.Visible = false -- nothing shows until Open lands it
	return self
end

------------------------------------------------------------------------------------------------
-- Slots, stroke, cards
------------------------------------------------------------------------------------------------

-- a slot's centre in Content scale (from the scale chain: right before any layout pass, e.g. in ServerStorage specs)
local function slotCentre(self: any, step: number): (number, number)
	local frame = self.SlotsFrame :: GuiObject
	local base = (self.Slots[step] :: Slot).BasePos
	return frame.Position.X.Scale + (base.X.Scale - 0.5) * frame.Size.X.Scale,
		frame.Position.Y.Scale + (base.Y.Scale - 0.5) * frame.Size.Y.Scale
end

-- the slot shows its item (`popAt` / `popFrom`: the picture pops in from that scale; `force`: redraw even if unchanged)
local function drawSlot(self: any, slot: Slot, state: any, popAt: number?, popFrom: number?, force: boolean?)
	local item = slotItem(state, slot.Step)
	local skin = slotSkin(state, slot.Step)
	if item == slot.Item and skin == slot.Skin and not force then
		return
	end
	slot.Item, slot.Skin = item, skin
	if item ~= "" then
		setPicture(slot.Render, item, skin, "Slot")
		slot.RenderSize = slot.Render.Size
	else
		pcall(WeaponModels.icon, slot.Render, nil)
		slot.Render.Image = ""
	end
	if popAt ~= nil then
		local from = popFrom or M.FillPop
		slot.PopAt, slot.PopFrom, slot.PopTime = popAt, from, if from > 1 then M.FillTime else M.PictureTime
	end
end

local function cellOf(self: any, k: number, n: number): UDim2
	local listW = (self.ListDesign :: Vector2).X
	local total = n * CARD + (n - 1) * GAP
	local x = listW / 2 - total / 2 + CARD / 2 + (k - 1) * (CARD + GAP)
	return UDim2.fromScale(x / listW, 0.5)
end

local function paint(card: Card, tier: string)
	local look = lookOf(tier)
	local body, sel = card.Body, card.Sel
	grade(body, look.Body)
	grade(body:FindFirstChild("Bottom"), look.Bottom)
	grade(body:FindFirstChild("Pattern"), look.Pattern, look.PatternT)
	local lightning = body:FindFirstChild("Lightning") :: ImageLabel?
	if lightning ~= nil then
		lightning.ImageColor3 = look.Lightning
	end
	grade(sel:FindFirstChild("Fill"), look.Body)
	grade(sel:FindFirstChild("Bottom"), look.Bottom)
	grade(sel:FindFirstChild("Pattern"), look.Pattern, look.PatternT)
	local selLightning = sel:FindFirstChild("Lightning") :: ImageLabel?
	if selLightning ~= nil then
		selLightning.ImageColor3 = look.Lightning
	end
	for _, label in labels(card.Title) do
		if label.Name == "Shadow" then
			label.TextColor3 = look.Outline
		end
		local outline = label:FindFirstChildOfClass("UIStroke")
		if outline ~= nil then
			outline.Color = look.Outline
		end
	end
end

local function dropCards(self: any)
	for _, card in self.Cards :: { Card } do
		card.Dead = true
		for _, c in card.Connections do
			pcall(function()
				c:Disconnect()
			end)
		end
		card.Root:Destroy()
	end
	table.clear(self.Cards)
	self.HotCard = nil
	self.SelectedCard = nil
end

-- the step's cards, at once (the clip swaps lists instantly); the pictures pop in from `popAt`, 0.02 s apart
local function buildCards(self: any, state: any, step: number, popAt: number)
	local selected = GuiService.SelectedObject
	local hadSelection = selected ~= nil and selected:IsDescendantOf(self.List)
	dropCards(self)
	self.ListStep = step
	local infos = itemsOf(state, step)
	local n = #infos
	local design = self.ListDesign :: Vector2
	local current = slotItem(state, step)
	for k, info in infos do
		local root = (self.CardProto :: GuiObject):Clone() :: GuiButton
		root.Name = "Card_" .. info.Item
		root.Archivable = false
		mark(root)
		local card: Card = {
			Root = root,
			Info = info,
			K = k,
			Pick = info.Pick,
			Item = info.Item,
			Tier = rarityOf(info.Item),
			Current = current ~= "" and info.Item == current,
			Spent = false,
			Dead = false,
			Hot = false,
			Pressed = false,
			Scale = 1,
			SelOn = false,
			ShakeAt = -math.huge,
			PopAt = popAt + (k - 1) * M.PictureStagger,
			BaseSize = UDim2.fromScale(CARD / design.X, CARD / design.Y),
			BasePos = cellOf(self, k, n),
			RenderSize = UDim2.fromScale(1, 1),
			TitleBase = UDim2.new(),
			TitleSelY = 0,
			Body = root:FindFirstChild("Body") :: GuiObject,
			Sel = root:FindFirstChild("Sel") :: GuiObject,
			Render = root:FindFirstChild("Render") :: ImageLabel,
			Title = root:FindFirstChild("Title") :: GuiObject,
			Lock = root:FindFirstChild("Lock") :: GuiObject,
			Connections = {},
		}
		root.Size = card.BaseSize
		root.Position = card.BasePos
		root.ZIndex = 1
		root.Visible = true
		card.TitleBase = card.Title.Position
		local selY = card.Sel:GetAttribute("TitleY")
		card.TitleSelY = if type(selY) == "number" then selY else card.TitleBase.Y.Scale
		paint(card, card.Tier)
		setText(card.Title, string.upper(shortName(info.Item)))
		-- (2026-10-30, Lobby Minimal W3) a gun that isn't the slot's pick shows its saved skin (SkinByGun)
		setPicture(card.Render, info.Item, if card.Current then slotSkin(state, step) else EquipModel.dSavedSkin(state, info.Item), "Card")
		card.RenderSize = card.Render.Size
		card.Render.Visible = false
		card.Body.Visible = true
		card.Sel.Visible = false
		card.Lock.Visible = info.Locked
		local price = card.Lock:FindFirstChild("Price") :: GuiObject?
		if price ~= nil then
			price.Visible = info.Price ~= nil
			setText(price:FindFirstChild("Amount"), if info.Price ~= nil then comma(info.Price) else "")
		end
		root.Parent = self.List
		wire(self, root, function()
			self:_card(card)
		end, function(visual: string)
			card.Hot = visual == "Hot" or visual == "Pressed"
			card.Pressed = visual == "Pressed"
			if card.Hot then
				self.HotCard = card
			elseif self.HotCard == card then
				self.HotCard = nil
			end
		end, card.Connections)
		table.insert(self.Cards, card)
	end
	if hadSelection then
		-- a pad was on the old list: it stays on the list (the first card it can take)
		GuiService.SelectedObject = self:FirstSelectable()
	end
end

-- the toast under the list (the picking frame 1319:102): at least 460 px, wider for longer words
local function toast(self: any, text: string)
	self.ToastAt = self.Now
	self.ToastText = text
	setText(self.ToastLabel, text)
	local width = math.clamp(#text * 13 + 160, 460, 1400)
	local base = self.ToastBase :: UDim2
	self.Toast.Size = UDim2.new(width / W, 0, base.Y.Scale, base.Y.Offset)
end

------------------------------------------------------------------------------------------------
-- Input
------------------------------------------------------------------------------------------------

function EquipViewV4._live(self: any): boolean
	return self.IsOpen and self.Now >= self.AppearAt
end

function EquipViewV4._card(self: any, card: Card)
	if card.Dead or card.Spent or not self:_live() then
		return
	end
	if card.Info.Locked then
		card.ShakeAt = self.Now
		UiFx.PlaySound(UiFx.Sounds.Error)
		toast(self, lockedText(card.Info))
		return
	end
	if self.Options.OnPick ~= nil then
		self.Options.OnPick(card.Pick)
	end
end

function EquipViewV4._slot(self: any, slot: Slot)
	if not self:_live() then
		return
	end
	if self.Options.OnSlot ~= nil then
		self.Options.OnSlot(slot.Step)
	end
end

------------------------------------------------------------------------------------------------
-- Flows (the controller's calls)
------------------------------------------------------------------------------------------------

function EquipViewV4._reset(self: any)
	dropCards(self)
	self.ListStep = nil
	self.StrokeStep = nil
	self.StrokePopAt = -math.huge
	self.Ready = false
	self.ToastAt = -math.huge
	for _, slot in self.Slots :: { Slot } do
		slot.ShakeAt, slot.PunchAt = -math.huge, -math.huge
	end
end

function EquipViewV4.Open(self: any, state: any, info: { Mode: string, Header: string }, now: number): ()
	self:_reset()
	self.State = state
	self.Mode = if info ~= nil and info.Mode == "Join" then "Join" else "Respawn"
	self.IsOpen = true
	self.Now = now
	self.OpenedAt = now
	self.AppearAt = now + (if self.Mode == "Join" then M.AppearJoin else M.AppearRespawn)
	setText(self.HeaderLabel, if info ~= nil and type(info.Header) == "string" then info.Header else "")
	local pictureAt = self.AppearAt + M.PictureAt
	for i, slot in self.Slots :: { Slot } do
		drawSlot(self, slot, state, pictureAt + (i - 1) * M.PictureStagger, M.PicturePop, true)
	end
	local step: number? = if state ~= nil and state.Phase == "Pick" and EquipModel.Keys[state.Step] ~= nil then state.Step else nil
	self.StrokeStep = step
	self.StrokePopAt = self.AppearAt + M.StrokeAt
	if step ~= nil then
		buildCards(self, state, step, pictureAt)
	end
	self.Ready = state ~= nil and state.Phase == "Ready"
	self:Step(now, 0)
end

function EquipViewV4.Refresh(self: any, state: any, now: number)
	self.State = state
	for _, slot in self.Slots :: { Slot } do
		drawSlot(self, slot, state)
	end
	local step = self.ListStep
	if step ~= nil and self.IsOpen then
		local want = itemsOf(state, step)
		local same = #want == #self.Cards
		if same then
			for k, info in want do
				local card = self.Cards[k] :: Card
				if card.Item ~= info.Item or card.Info.Locked ~= info.Locked then
					same = false
					break
				end
			end
		end
		if same then
			local current = slotItem(state, step)
			for k, info in want do
				local card = self.Cards[k] :: Card
				card.Info = info
				card.Pick = info.Pick
				card.Current = current ~= "" and card.Item == current
			end
		else
			buildCards(self, state, step, math.max(now, self.AppearAt + M.PictureAt))
		end
	end
	self.Ready = state ~= nil and state.Phase == "Ready"
end

-- A slot opened by hand (a click, Q / E, SPAWN finding an empty slot): the stroke jumps there, the list swaps.
function EquipViewV4.Went(self: any, state: any, _fromStep: number?, now: number)
	self.State = state
	if not self.IsOpen or state == nil or state.Phase ~= "Pick" or EquipModel.Keys[state.Step] == nil then
		return
	end
	self.Ready = false
	self.StrokeStep = state.Step
	self.StrokePopAt = math.max(now, self.AppearAt + M.StrokeAt)
	buildCards(self, state, state.Step, math.max(now, self.AppearAt + M.PictureAt))
end

-- A pick: the slot takes the item at once (its picture pops x1.15 -> 1), one-item slots passed on the way fill too
-- (D8), the stroke jumps to the next slot and the list is that slot's. Returns the time the screen is gone (0.3 s on,
-- D7) when the pick left the state Ready, else nil.
function EquipViewV4.Picked(self: any, state: any, step: number, k: number, result: any, now: number): number?
	self.State = state
	if not self.IsOpen then
		return nil
	end
	self.Now = math.max(self.Now, now)
	for _, card in self.Cards :: { Card } do
		card.Spent = true -- the controller moved on: this list takes no more clicks
	end
	local filled = { step }
	if type(result) == "table" and type(result.Skipped) == "table" then
		for _, passed in result.Skipped do
			table.insert(filled, passed)
		end
	end
	for n, s in filled do
		local slot = (self.Slots :: { Slot })[s]
		if slot ~= nil then
			drawSlot(self, slot, state, now + (n - 1) * 2 * M.PictureStagger, M.FillPop, true)
		end
	end
	for _, slot in self.Slots :: { Slot } do
		drawSlot(self, slot, state, now, M.FillPop) -- anything else that changed (a blank start settling)
	end
	local ready = state ~= nil and state.Phase == "Ready"
	self.Ready = ready
	if not ready and state ~= nil and state.Phase == "Pick" and EquipModel.Keys[state.Step] ~= nil then
		self.StrokeStep = state.Step
		self.StrokePopAt = now
		buildCards(self, state, state.Step, now)
	else
		-- all set: the picked card is the one in the slot now; the screen is gone 0.3 s later
		local current = slotItem(state, step)
		for _, card in self.Cards :: { Card } do
			card.Current = current ~= "" and card.Item == current
		end
	end
	return if ready then now + M.GoneAfter else nil
end

-- (2026-10-23 blank join rule) SPAWN with a slot still empty: that slot shakes and the toast says what to pick (the
-- controller has moved the stroke to it first)
function EquipViewV4.Incomplete(self: any, _state: any, step: number, now: number)
	self.Now = math.max(self.Now, now)
	local slot = (self.Slots :: { Slot })[step]
	if slot ~= nil then
		slot.ShakeAt = now
	end
	local word = EquipViewV4.BlankWords[step]
	toast(self, if word ~= nil then "Pick your " .. word .. " first" else "Pick your loadout first")
	UiFx.PlaySound(UiFx.Sounds.Error)
end

-- a refused save / equip (the controller restored the server's loadout and played the error cue)
function EquipViewV4.Refused(self: any, now: number)
	for _, slot in self.Slots :: { Slot } do
		slot.PunchAt = now
	end
end

-- gone at once (the clip); the wipes cover after it
function EquipViewV4.Close(self: any, now: number)
	self.IsOpen = false
	self.Now = math.max(self.Now, now)
	for _, card in self.Cards :: { Card } do
		card.Spent = true
		card.Hot = false
		card.Pressed = false
	end
	self.HotCard = nil
	self.ToastAt = -math.huge
	self.Content.Visible = false
	self.Toast.Visible = false
end

-- (V3 only) categories, quick loadouts and the Save button do not exist in this design
function EquipViewV4.Category(_self: any, _state: any, _cat: number, _now: number) end
function EquipViewV4.Quick(self: any, state: any, _index: number, now: number)
	self:Refresh(state, now)
end
function EquipViewV4.Save(_self: any, _state: any, _index: number?, _changed: boolean?, _now: number?) end
function EquipViewV4.Saved(_self: any, _index: number?, _now: number?) end

------------------------------------------------------------------------------------------------
-- Step (everything moves here, on the controller's clock)
------------------------------------------------------------------------------------------------

function EquipViewV4._layout(self: any, force: boolean?)
	local size = self.Gui.AbsoluteSize
	local phone = size.Y > 1 and size.Y < EquipViewV4.PhoneHeight
	if self.ForcePhone ~= nil then
		phone = self.ForcePhone == true -- (specs) the phone layout on any screen
	end
	if phone == self.Phone and not force then
		return
	end
	self.Phone = phone
	local scale = self.PhoneUIScale
	if scale ~= nil and scale:IsA("UIScale") then
		scale.Scale = if phone then EquipViewV4.PhoneScale else 1
	end
end

local function stepToast(self: any, now: number)
	local alpha = if self.IsOpen then EquipMotion.toast(now - self.ToastAt) else 0
	local on = alpha > 0.01
	if self.Toast.Visible ~= on then
		self.Toast.Visible = on
	end
	if on then
		self.ToastBar.BackgroundTransparency = 1 - alpha
		self.ToastLabel.TextTransparency = 1 - alpha
	end
end

function EquipViewV4.Step(self: any, now: number, dt: number)
	if dt ~= dt then
		dt = 0 -- NaN
	end
	dt = math.clamp(dt, 0, 0.25)
	self.Now = now
	self:_layout(false)
	local shown = self.IsOpen and now >= self.AppearAt
	if self.Content.Visible ~= shown then
		self.Content.Visible = shown
	end
	if not shown then
		if self.Toast.Visible then
			self.Toast.Visible = false
		end
		return
	end
	-- slots: a refused save punches them, SPAWN too early shakes one, pictures pop in
	local slotsW = (self.SlotsDesign :: Vector2).X
	for _, slot in self.Slots :: { Slot } do
		slot.Root.Size = scaled(slot.BaseSize, punch(now, slot.PunchAt))
		slot.Root.Position = slot.BasePos + UDim2.fromScale(shake(now, slot.ShakeAt) / slotsW, 0)
		local on = slot.Item ~= "" and now >= slot.PopAt
		if slot.Render.Visible ~= on then
			slot.Render.Visible = on
		end
		if on then
			slot.Render.Size = scaled(slot.RenderSize, pop(now, slot.PopAt, slot.PopFrom, slot.PopTime))
		end
	end
	-- the stroke on the slot being picked (it shakes with it)
	local strokeStep = self.StrokeStep
	local strokeOn = strokeStep ~= nil and now >= self.StrokePopAt
	if self.Stroke.Visible ~= strokeOn then
		self.Stroke.Visible = strokeOn
	end
	if strokeOn then
		local x, y = slotCentre(self, strokeStep :: number)
		local slot = (self.Slots :: { Slot })[strokeStep :: number]
		self.Stroke.Position = UDim2.fromScale(x + shake(now, slot.ShakeAt) / W, y)
		self.Stroke.Size = scaled(self.StrokeBase, pop(now, self.StrokePopAt, M.StrokePop, M.StrokeTime))
	end
	-- cards: hover / press ease, the Selected look on the card you are on (else the one in the slot), pictures pop in
	local selected: Card? = self.HotCard
	if selected ~= nil and (selected.Dead or selected.Spent) then
		selected = nil
	end
	if selected == nil then
		for _, card in self.Cards :: { Card } do
			if card.Current then
				selected = card
			end
		end
	end
	self.SelectedCard = selected
	local listW = (self.ListDesign :: Vector2).X
	local ease = 1 - math.exp(-dt / M.HoverTau)
	for _, card in self.Cards :: { Card } do
		local target = if card.Pressed then M.Press elseif card.Hot then M.Hover else 1
		card.Scale += (target - card.Scale) * (if dt > 0 then ease else 0)
		card.Root.Size = scaled(card.BaseSize, card.Scale)
		card.Root.Position = card.BasePos + UDim2.fromScale(shake(now, card.ShakeAt) / listW, 0)
		local on = card == selected
		if card.SelOn ~= on then
			card.SelOn = on
			card.Body.Visible = not on
			card.Sel.Visible = on
			local base = card.TitleBase
			card.Title.Position = UDim2.new(base.X.Scale, base.X.Offset, if on then card.TitleSelY else base.Y.Scale, base.Y.Offset)
		end
		-- the card you are on and the selected one draw over their neighbours (their art spills over them)
		local z = if on then 3 elseif card.Hot then 2 else 1
		if card.Root.ZIndex ~= z then
			card.Root.ZIndex = z
		end
		local picture = now >= card.PopAt
		if card.Render.Visible ~= picture then
			card.Render.Visible = picture
		end
		if picture then
			card.Render.Size = scaled(card.RenderSize, pop(now, card.PopAt, M.PicturePop, M.PictureTime))
		end
	end
	stepToast(self, now)
end

------------------------------------------------------------------------------------------------
-- Gamepad, Inspect, Destroy
------------------------------------------------------------------------------------------------

-- the gamepad / keyboard hover: card k as the one you are on (k = 0: none)
function EquipViewV4.HoverTile(self: any, k: number)
	self.HotCard = nil
	for _, card in self.Cards :: { Card } do
		card.Hot = card.K == k
		if card.Hot then
			self.HotCard = card
		end
	end
end

function EquipViewV4.FirstSelectable(self: any): GuiObject?
	for _, card in self.Cards :: { Card } do
		if not card.Info.Locked and not card.Spent and not card.Dead then
			return card.Root
		end
	end
	local slot = (self.Slots :: { Slot })[self.StrokeStep or 1]
	return if slot ~= nil then slot.Root else nil
end

function EquipViewV4.Inspect(self: any): { [string]: any }
	local cards, titles, locked, prices, tiers = {}, {}, {}, {}, {}
	local current: string?, selected: string? = nil, nil
	for _, card in self.Cards :: { Card } do
		table.insert(cards, card.Item)
		table.insert(titles, textOf(card.Title) or "")
		tiers[card.Item] = card.Tier
		if card.Info.Locked then
			table.insert(locked, card.Item)
			local price = card.Lock:FindFirstChild("Price")
			prices[card.Item] = if price ~= nil then textOf(price:FindFirstChild("Amount")) or "" else ""
		end
		if card.Current then
			current = card.Item
		end
		if card.SelOn then
			selected = card.Item
		end
	end
	local slots, pictures = {}, {}
	for i, slot in self.Slots :: { Slot } do
		slots[i] = slot.Item
		pictures[i] = slot.Render.Visible
	end
	return {
		Design = "V4",
		Open = self.IsOpen,
		Mode = self.Mode,
		Shown = self.Content.Visible,
		AppearDelay = if self.OpenedAt > -math.huge then math.floor((self.AppearAt - self.OpenedAt) * 1000 + 0.5) / 1000 else nil,
		Header = textOf(self.HeaderLabel),
		StrokeStep = self.StrokeStep,
		Stroke = self.Stroke.Visible,
		ListStep = self.ListStep,
		Cards = cards,
		Titles = titles,
		Locked = locked,
		Prices = prices,
		Tiers = tiers,
		Current = current,
		Selected = selected,
		Slots = slots,
		SlotPictures = pictures,
		Ready = self.Ready,
		Toast = if self.Toast.Visible then self.ToastText else nil,
		Phone = self.Phone,
		PhoneScale = if self.PhoneUIScale ~= nil then (self.PhoneUIScale :: any).Scale else 1,
		Rarity = if ItemRarity ~= nil then "ItemRarity" else "fallback",
	}
end

function EquipViewV4.Destroy(self: any)
	for _, c in self.Connections do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(self.Connections)
	dropCards(self)
	for _, slot in self.Slots :: { Slot } do
		pcall(WeaponModels.icon, slot.Render, nil)
		slot.Render.Image = ""
		slot.Render.Visible = false
		slot.Root.Size = slot.BaseSize
		slot.Root.Position = slot.BasePos
	end
	for _, d in self.Gui:GetDescendants() do
		if d:GetAttribute(EquipViewV4.RuntimeAttribute) == true then
			d:Destroy()
		end
	end
	self.IsOpen = false
end

return table.freeze(EquipViewV4)
