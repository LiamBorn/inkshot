--!strict
--[[
	EquipViewV5 — the binder for GameLoadout (StarterGui.UI.EquipScreen with Version = "GameLoadout": Figma "GameLoadout"
	1848:98, page InkShot; reference/game_loadout/build/CHANGES.md; user 2026-11-08: "Now replace the current LoadoutSelect
	Plan with the new one"). Picked by the EquipView dispatcher; EquipViewV4 binds the 10-27 design (rollback: put it back
	as EquipScreen, reference/game_loadout/build/rollback.lua). Every timing and rule of V4 stays (EquipViewV4.Motion):
	appears 0.5 s after a join (0.25 s after a death), selection pop x1.15 -> 1 in 0.12 s, pictures pop x0.85 -> 1 0.02 s
	apart, hover x1.1, press x0.9, picks swap at once, gone 0.3 s after the last pick, shake + toast on SPAWN too early.

	  * a column of four slots on the left (Primary, Secondary, Utility, Ability): the slot being picked wears the white
	    slanted border and grows to 125.5 px, the others go by distance from it (92 / 81 / 72, Figma), easing in 0.12 s;
	    its word and "Selecting..." sit on its left; the Glow lies under it;
	  * the Glow takes the rarity colour of the gun under the pointer (card or slot), else of the slot's own item, else
	    the design's purple (user: "a different color depending on what color gun is being hovered over");
	  * the list: every item the player owns for the slot (user: "show all the weapons & Abilities a player has"), 175 px
	    cards, 5 a row, each row centred; the card you are on (mouse, finger or pad) wears the white-outlined hover look,
	    else the slot's item; the card colour is the item's rarity (the user's five layers). Items not owned stay out
	    unless the gui attribute ShowLocked is true (then shaded with a padlock and price, the 10-27 rule);
	  * RANDOM: the two splats appear while it is hovered (pad: selected; touch: pressed); a press picks a random owned
	    item for the slot being picked, through the normal pick (OnPick), never the one already there when there is
	    another; hidden when nothing is being picked. It sits right under the last row of cards: at Figma's spot (the very
	    bottom) it would cover the lobby's PLAY and the death screen's SPAWN / LOBBY. The gui attribute RandomAtDesign = true
	    puts it (and the toast) back at the design's spot;
	  * the round's countdown on a match server's opening pick (user 2026-11-08; the controller's :Countdown, every frame): the
	    user's Figma ring and number (Countdown 965:1805), a pop on every second, red for the last three;
	  * phones (under PhoneHeight px tall): per section (PhoneLayout), the slots bigger, the rest shifted right of them.
	    (audit 2026-11-14, round 7, client_ui_meta#36) the ModuleScript's attribute PhoneTouchOnly (unset = height only):
	    a short screen is a phone only on a touch-first device (EquipViewV5.touchScreen), so a short PC window keeps PC.

	  EquipViewV5.new(gui, options) -> View     options = { Ink, OnPick(k), OnSlot(step), Rng? }
	  the same API as EquipViewV4: :Open :Refresh :Went :Picked :Incomplete :Refused :Close :Step :Category :Quick :Save
	  :Saved :HoverTile :FirstSelectable :Inspect :Destroy   .Design = "V5"   .AutoDeployDelay = 0
	Template: reference/game_loadout/build/template_v5.lua.
]]

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EquipModel = require(script.Parent.EquipModel)
local EquipMotion = require(script.Parent.EquipMotion)
local EquipViewV4 = require(script.Parent.EquipViewV4) :: any -- its item pictures, rarity lookup and motion numbers

local Controllers = script.Parent.Parent -- Controllers (EquipController's parent)
local Client = Controllers.Parent
local UiFx = require(Client.UI.UiFx)
local CardShine = require(Client.UI.CardShine)
local WeaponModels = require(Controllers.LobbyController.WeaponModels)
local WeaponsFinalModel = require(Controllers.LobbyController.WeaponsFinalModel) :: any -- the rarity card's accent colours

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)

local EquipViewV5 = {}
EquipViewV5.__index = EquipViewV5
EquipViewV5.Design = "V5"
EquipViewV5.Version = "GameLoadout" -- the template's Version attribute
EquipViewV5.RuntimeAttribute = "EquipV5Runtime" -- every instance the binder makes (Destroy removes them)
EquipViewV5.PhoneHeight = 500 -- px: a shorter screen is a phone
EquipViewV5.AutoDeployDelay = 0 -- the join deploys when :Picked says the screen is gone
EquipViewV5.PerRow = 5

local RANDOM = EquipModel.Random
local DEFAULT_SKIN = (ItemCatalog :: any).DefaultSkinId or "Default"
local W, H = 1920, 1080
local CARD, GAP = 175, 28 -- design px (the user's cards)

local motion = table.clone(EquipViewV4.Motion) :: any
motion.Reflow = 0.12 -- the column easing to the new selected slot
motion.SplatIn = 0.18 -- RANDOM's splats popping out
motion.SplatOut = 0.1
motion.CountPop = 1.3 -- the round's countdown: the number pops from this on every second
motion.CountPopLast = 1.5 -- ... in the last seconds
motion.CountPopTime = 0.2
motion.CountRingPop = 1.08
EquipViewV5.Motion = table.freeze(motion)
local M = EquipViewV5.Motion

-- the column, in Slots-frame design px (Figma 1848:315): slot sizes by distance from the selected one
local COLUMN_X, COLUMN_Y = 147.05, 197.5
local SIZES = { [0] = Vector2.new(125.5, 124.5), [1] = Vector2.new(92, 91), [2] = Vector2.new(81, 80), [3] = Vector2.new(72, 71) }
local PHONE_SIZES = { [0] = Vector2.new(125.5, 124.5), [1] = Vector2.new(92, 91), [2] = Vector2.new(92, 91), [3] = Vector2.new(92, 91) }
local GAP_SELECTED, GAP_SLOTS = -0.5, 14.5
local LABEL_BELOW = 9.6 -- the word's centre under the selected slot's centre
-- RANDOM under the cards (design px): the gap under the last row, the white panel's half height, the group's centre under
-- the panel's; then the toast. The last row ends above BOTTOM_LIMIT so RANDOM always clears PLAY (the lobby: y 796)
local RANDOM_GAP, RANDOM_HALF, RANDOM_DROP = 36, 36, 7.5
local TOAST_GAP, TOAST_HALF = 12, 23
local BOTTOM_LIMIT = { Pc = 682, Phone = 664 }
local KEY_SELECTED = { Position = UDim2.fromScale(0.864, 0.2), Size = UDim2.fromScale(0.12, 0.14) }
local KEY_NORMAL = { Position = UDim2.fromScale(0.924, 0.157), Size = UDim2.fromScale(0.147, 0.191) }

EquipViewV5.SlotWords = table.freeze({ "Primary", "Secondary", "Utility", "Ability" })
-- each tier's colour (RaritiesMain, Figma 1850:45) for the Glow; the design's own purple with no gun to go by
EquipViewV5.GlowColors = table.freeze({
	Common = Color3.fromHex("#E9E9E9"),
	Uncommon = Color3.fromHex("#01F511"),
	Rare = Color3.fromHex("#0192F5"),
	Epic = Color3.fromHex("#BC01F5"),
	Legendary = Color3.fromHex("#F58F01"),
})
EquipViewV5.GlowDefault = Color3.fromHex("#BEA0FA")
-- the round's countdown: the ring's colour (Figma 965:1807), the last seconds' colour, how many seconds that is, its words
EquipViewV5.CountdownRing = Color3.fromHex("#D8FFCA")
EquipViewV5.CountdownLastColor = Color3.fromHex("#FF5A4F")
EquipViewV5.CountdownLast = 3
EquipViewV5.CountdownWords = table.freeze({ Waiting = "WAITING FOR PLAYERS", Running = "ROUND STARTS IN" })
-- Legendary cards (2026-11-08): a band of light flows through the card on the lobby PLAY button's timing, a 0.8 s linear
-- pass every 2 s, the first one `After` s after the pictures start popping. It runs behind the gun and the name, as the
-- bundle pop-up's runs behind its chest. The band
-- is the card's LegendaryShine picture (LegendaryShineHover: the hover look's shape) in the template; its ImageTransparency
-- is how strong the shine is.
EquipViewV5.LegendaryShine = table.freeze({ Tier = CardShine.Tier, Period = CardShine.Period, Pass = CardShine.Pass, After = 0.2 })
-- Where a picture sits: Scale times its size (EquipViewV4.PictureSize), Centre in its holder's scale, Rotation in degrees.
-- On a card the gun lies level above its name, as in Figma; in a slot it is turned up-right, as on the 10-27 slots.
EquipViewV5.Boxes = table.freeze({
	Card = table.freeze({
		Gun = table.freeze({ Scale = 0.71, Centre = Vector2.new(0.5, 0.41), Rotation = 0 }),
		Tall = table.freeze({ Scale = 0.66, Centre = Vector2.new(0.5, 0.39), Rotation = 0 }),
		Icon = table.freeze({ Scale = 0.7, Centre = Vector2.new(0.5, 0.38), Rotation = 0 }),
	}),
	Slot = table.freeze({
		Gun = table.freeze({ Scale = 0.8, Centre = Vector2.new(0.5, 0.5), Rotation = -25 }),
		Tall = table.freeze({ Scale = 0.85, Centre = Vector2.new(0.5, 0.5), Rotation = -20 }),
		Icon = table.freeze({ Scale = 0.95, Centre = Vector2.new(0.5, 0.5), Rotation = 0 }),
	}),
})
-- phones: design px on the 1920 x 1080 board
EquipViewV5.PhoneLayout = table.freeze({
	CardScale = 1.25, ListX = 1112, ListTop = 215,
	SlotsScale = 1.4, SlotsX = 198,
	TitleScale = 1.25, TitleX = 1112,
	RandomScale = 1.25, RandomX = 1112,
	ToastScale = 1.25, ToastX = 1112, ToastY = 830,
	CountdownScale = 1, CountdownX = 1112, CountdownY = 930,
})

------------------------------------------------------------------------------------------------
-- Items (as EquipViewV4)
------------------------------------------------------------------------------------------------

local shortName: (string?) -> string = EquipViewV4.shortName
local rarityOf: (string?) -> string = EquipViewV4.rarityOf

local function catalogItem(itemId: string?): any
	if itemId == nil then
		return nil
	end
	local item = (ItemCatalog.Items :: any)[itemId]
	return if type(item) == "table" then item else nil
end

local function kindOf(itemId: string?): string
	local item = catalogItem(itemId)
	if itemId == nil or itemId == "" or (item ~= nil and item.Kind == "Special") then
		return "Icon"
	end
	if itemId == "InkGrenade" or (item ~= nil and item.Kind == "SubWeapon") then
		return "Tall"
	end
	return "Gun"
end

export type Info = { Item: string, Locked: boolean, Price: number?, Pick: number }

-- The cards of a step, never Random: what the player owns (+ the shop's locked items with ShowLocked). Pick = the
-- controller's index for OnPick.
local function itemsOf(self: any, state: any, step: number): { Info }
	local list: { Info } = {}
	if state == nil or EquipModel.Keys[step] == nil then
		return list
	end
	if state.Draft == true then
		local showLocked = self.Gui:GetAttribute("ShowLocked") == true
		for k, tile in EquipModel.dChoices(state, step) do
			if tile.Item ~= RANDOM and (showLocked or tile.Locked ~= true) then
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
	instance:SetAttribute(EquipViewV5.RuntimeAttribute, true)
	return instance
end

local function need(root: Instance, path: { string }): Instance
	local node: Instance? = root
	for _, name in path do
		node = if node ~= nil then node:FindFirstChild(name) else nil
	end
	if node == nil then
		error("EquipScreen (V5): missing " .. table.concat(path, "."), 3)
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
	local box = (EquipViewV5.Boxes :: any)[where][kind]
	local picture = if itemId ~= nil then EquipViewV4.Images[itemId] else nil
	local gun = itemId ~= nil and itemId ~= "" and kind ~= "Icon"
	local skinned = gun and skinId ~= nil and skinId ~= "" and skinId ~= DEFAULT_SKIN
	local size: Vector2 = (if not skinned and itemId ~= nil then EquipViewV4.PictureSize[itemId] else nil) or EquipViewV4.KindSize[kind]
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

-- only the tier's own background and main layers show (the user's rarity layers)
local function setTier(look: Instance, tier: string)
	for _, name in { "RaritiesBackground", "RaritiesMain" } do
		local holder = look:FindFirstChild(name)
		if holder ~= nil then
			for _, layer in holder:GetChildren() do
				if layer:IsA("GuiObject") then
					layer.Visible = layer.Name == tier
				end
			end
		end
	end
	-- (2026-11-14) the new rarity card: the sunburst texture's corner stripe (Texture.Accent, white art) takes the tier's light
	-- colour, the same as the Weapons screen's cards
	local texture = look:FindFirstChild("Texture")
	local accent = if texture ~= nil then texture:FindFirstChild("Accent") else nil
	if accent ~= nil and (accent:IsA("ImageLabel") or accent:IsA("ImageButton")) then
		accent.ImageColor3 = WeaponsFinalModel.accent(tier)
	end
end

-- a button the binder animates itself: UiFx keeps its sound / selection ring / hit area at scale 1
local function wire(self: any, button: GuiButton, onActivated: () -> (), onVisual: ((string) -> ())?, into: { any }?): any
	local hit = button:FindFirstChild("UiFxHitArea")
	if hit ~= nil and button:GetAttribute(EquipViewV5.RuntimeAttribute) == true then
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

local function outBack(u: number): number
	local x = math.clamp(u, 0, 1) - 1
	local c = 1.70158
	return 1 + (c + 1) * x * x * x + c * x * x
end

local pop: (number, number, number, number) -> number = EquipViewV4.pop
local shake: (number, number) -> number = EquipViewV4.shake

local function punch(now: number, at: number): number
	local age = now - at
	if age < 0 or age >= M.PunchTime then
		return 1
	end
	return M.Punch + (1 - M.Punch) * easeOut(age / M.PunchTime)
end

-- the column for a selected slot (pure, specs): each slot's size and centre y in Slots-frame design px
function EquipViewV5.column(focus: number, phone: boolean?): { { Size: Vector2, Y: number } }
	local sizes = if phone == true then PHONE_SIZES else SIZES
	local function gap(i: number): number
		return if i == focus or i + 1 == focus then GAP_SELECTED else GAP_SLOTS
	end
	local total = 0
	local out = {}
	for i = 1, 4 do
		local size = sizes[math.abs(i - focus)]
		out[i] = { Size = size, Y = 0 }
		total += size.Y + (if i < 4 then gap(i) else 0)
	end
	local y = COLUMN_Y - total / 2
	for i = 1, 4 do
		out[i].Y = y + out[i].Size.Y / 2
		y += out[i].Size.Y + (if i < 4 then gap(i) else 0)
	end
	return out
end

------------------------------------------------------------------------------------------------
-- Records
------------------------------------------------------------------------------------------------

type Slot = {
	Root: GuiButton, Step: number, Base: GuiObject, Border: GuiObject, Panel: GuiObject, Render: ImageLabel, Key: GuiObject,
	Outline: UIStroke?, BaseSize: UDim2, BasePos: UDim2, BorderSize: UDim2, PanelSize: UDim2, RenderSize: UDim2, BaseZ: number,
	Item: string, Skin: string?, PopAt: number, PopFrom: number, PopTime: number, ShakeAt: number, PunchAt: number,
	W: number, H: number, Y: number, FromW: number, FromH: number, FromY: number, ToW: number, ToH: number, ToY: number,
	Hot: boolean, Selected: boolean?,
	Drawn: { [string]: any }, -- (2026-11-13, round 4 perf, audit client_ui_meta#14) the inputs of what Step last wrote
}

type Card = {
	Root: GuiButton, Info: Info, K: number, Pick: number, Item: string, Tier: string, Current: boolean, Spent: boolean,
	Dead: boolean, Hot: boolean, Pressed: boolean, Scale: number, SelOn: boolean, ShakeAt: number, PopAt: number,
	BaseSize: UDim2, BasePos: UDim2, RenderSize: UDim2, Normal: GuiObject, Selected: GuiObject, Render: ImageLabel,
	Title: GuiObject, Lock: GuiObject, Connections: { any }, Shines: { { Picture: GuiObject, Hover: boolean } }, ShineFrom: number,
	Drawn: { [string]: any }, -- (2026-11-13, round 4 perf, audit client_ui_meta#14) the inputs of what Step last wrote
}

function EquipViewV5.new(gui: ScreenGui, options: any): any
	local screen = gui:FindFirstChild("Screen")
	if screen == nil then
		error("EquipScreen (V5): missing Screen", 2)
	end
	local content = need(screen :: Instance, { "Board", "Content" }) :: GuiObject
	for _, path in {
		{ "Title", "MapName" }, { "Title", "Subtitle" }, { "Slots", "Glow" }, { "Slots", "SlotLabel", "SlotType" },
		{ "Slots", "SlotLabel", "Status" }, { "List" }, { "Random", "Group", "Hit" }, { "Random", "Group", "Panel" },
		{ "Random", "Group", "SplatLeft" }, { "Random", "Group", "SplatRight" }, { "Random", "Group", "Pose" },
		{ "Toast", "Bar" }, { "Toast", "Label" }, { "Templates", "Card", "Normal", "RaritiesBackground" },
		{ "Templates", "Card", "Normal", "RaritiesMain" }, { "Templates", "Card", "Highlight", "RaritiesBackground" },
		{ "Templates", "Card", "Highlight", "RaritiesMain" }, { "Templates", "Card", "Render" }, { "Templates", "Card", "Title" },
		{ "Templates", "Card", "Lock", "Price", "Amount" }, { "Countdown", "Ring" }, { "Countdown", "Number", "Text" }, { "Countdown", "Caption" },
	} do
		need(content, path)
	end
	for i = 1, 4 do
		for _, part in { "Base", "Border", "Panel", "Render", "Key" } do
			need(content, { "Slots", "Slot" .. i, part })
		end
	end
	local self = setmetatable({}, EquipViewV5) :: any
	self.Gui = gui
	self.Content = content
	self.Options = options or {}
	self.Ink = self.Options.Ink or Color3.fromRGB(255, 138, 20)
	self.Rng = self.Options.Rng or Random.new()
	self.Connections = {}
	self.Handles = {}
	self.Cards = {} :: { Card }
	self.State = nil
	self.Mode = "Respawn"
	self.IsOpen = false
	self.OpenedAt = -math.huge
	self.AppearAt = math.huge
	self.Now = 0
	self.ListStep = nil :: number?
	self.StrokeStep = nil :: number?
	self.FocusStep = 1
	self.StrokePopAt = -math.huge
	self.ReflowAt = -math.huge
	self.Ready = false
	self.ToastAt = -math.huge
	self.ToastText = ""
	self.Phone = false
	self.ForcePhone = nil :: boolean?
	self.CardScale = 1
	self.CardFit = 1
	self.HotCard = nil :: Card?
	self.SelectedCard = nil :: Card?

	-- the title
	local title = content:FindFirstChild("Title") :: GuiObject
	self.Title, self.TitleBase = title, title.Position
	self.HeaderLabel = title:FindFirstChild("MapName")

	-- the column: four slots, the glow and the word
	local slotsFrame = content:FindFirstChild("Slots") :: GuiObject
	self.SlotsFrame, self.SlotsBase = slotsFrame, slotsFrame.Position
	self.SlotsDesign = Vector2.new(slotsFrame.Size.X.Scale * W, slotsFrame.Size.Y.Scale * H)
	local glow = slotsFrame:FindFirstChild("Glow") :: ImageLabel
	self.Glow, self.GlowPos, self.GlowSize = glow, glow.Position, glow.Size
	self.GlowColor, self.GlowSnap = EquipViewV5.GlowDefault, true
	local word = slotsFrame:FindFirstChild("SlotLabel") :: GuiObject
	self.SlotLabel, self.SlotLabelPos = word, word.Position
	self.SlotType, self.SlotStatus = word:FindFirstChild("SlotType"), word:FindFirstChild("Status")
	self.Slots = {} :: { Slot }
	for i = 1, 4 do
		local root = slotsFrame:FindFirstChild("Slot" .. i) :: GuiButton
		local base = root:FindFirstChild("Base") :: GuiObject
		local border = root:FindFirstChild("Border") :: GuiObject
		local panel = root:FindFirstChild("Panel") :: GuiObject
		local render = root:FindFirstChild("Render") :: ImageLabel
		render.Visible = false
		local slot: Slot = {
			Root = root, Step = i, Base = base, Border = border, Panel = panel, Render = render,
			Key = root:FindFirstChild("Key") :: GuiObject, Outline = base:FindFirstChild("HoverOutline") :: any,
			BaseSize = root.Size, BasePos = root.Position, BorderSize = border.Size, PanelSize = panel.Size,
			RenderSize = render.Size, BaseZ = root.ZIndex, Item = "", Skin = nil, PopAt = -math.huge, PopFrom = 1,
			PopTime = M.PictureTime, ShakeAt = -math.huge, PunchAt = -math.huge, W = 0, H = 0, Y = 0, FromW = 0, FromH = 0,
			FromY = 0, ToW = 0, ToH = 0, ToY = 0, Hot = false, Selected = nil,
			Drawn = {}, -- (2026-11-13, round 4 perf, audit client_ui_meta#14) nothing written yet
		}
		table.insert(self.Handles, wire(self, root, function()
			self:_slot(slot)
		end, function(visual: string)
			slot.Hot = visual == "Hot" or visual == "Pressed"
		end))
		self.Slots[i] = slot
	end

	-- the list: runtime copies of Templates.Card ("Card_<itemId>")
	local list = content:FindFirstChild("List") :: GuiObject
	self.List, self.ListBase = list, list.Position
	self.ListDesign = Vector2.new(list.Size.X.Scale * W, list.Size.Y.Scale * H)
	local templates = content:FindFirstChild("Templates") :: GuiObject
	templates.Visible = false
	self.CardProto = (templates:FindFirstChild("Card") :: GuiObject):Clone()

	-- RANDOM
	local random = content:FindFirstChild("Random") :: GuiObject
	local group = random:FindFirstChild("Group") :: GuiObject
	self.RandomFrame, self.RandomBase = random, random.Position
	self.RandomPose = group:FindFirstChild("Pose") :: UIScale
	self.SplatLeft, self.SplatRight = group:FindFirstChild("SplatLeft") :: GuiObject, group:FindFirstChild("SplatRight") :: GuiObject
	self.SplatLeftSize, self.SplatRightSize = self.SplatLeft.Size, self.SplatRight.Size
	self.SplatLeft.Visible, self.SplatRight.Visible = false, false
	self.RandomHot, self.RandomPressed, self.RandomScale, self.SplatT = false, false, 1, 0
	table.insert(self.Handles, wire(self, group:FindFirstChild("Hit") :: GuiButton, function()
		self:_random()
	end, function(visual: string)
		self.RandomHot = visual == "Hot" or visual == "Pressed"
		self.RandomPressed = visual == "Pressed"
	end))

	-- the toast
	local toast = content:FindFirstChild("Toast") :: GuiObject
	self.Toast, self.ToastPos, self.ToastBase = toast, toast.Position, toast.Size
	toast.Visible = false
	self.ToastBar = toast:FindFirstChild("Bar") :: GuiObject
	self.ToastLabel = toast:FindFirstChild("Label") :: TextLabel

	-- the round's countdown
	local count = content:FindFirstChild("Countdown") :: GuiObject
	self.CountFrame, self.CountBase = count, count.Position
	self.CountRing = count:FindFirstChild("Ring") :: ImageLabel
	self.CountNumber = count:FindFirstChild("Number") :: GuiObject
	self.CountCaption = count:FindFirstChild("Caption") :: TextLabel
	self.CountRingSize, self.CountNumberSize = self.CountRing.Size, self.CountNumber.Size
	self.CountMode, self.CountLeft, self.CountShown, self.CountPopAt = nil, 0, nil, -math.huge
	count.Visible = false
	-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the inputs of what Step last wrote to the glow, the word, RANDOM
	-- and the countdown (every Open forgets them); the caption's labels, kept for Step instead of walking its descendants
	-- every frame and collected again after a descendant comes or goes; the countdown's digits label, kept the same way
	self.Drawn = {}
	self.CaptionLabels = nil :: { TextLabel }?
	self.CountDigits = nil :: TextLabel?
	for _, signal in { self.CountCaption.DescendantAdded, self.CountCaption.DescendantRemoving } do
		table.insert(self.Connections, signal:Connect(function()
			self.CaptionLabels = nil
		end))
	end

	-- the item pictures load now, so a card never shows blank the first time it appears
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

	self:_layout(true)
	table.insert(self.Connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_layout(false)
	end))
	content.Visible = false -- nothing shows until Open lands it
	return self
end

------------------------------------------------------------------------------------------------
-- Column, cards
------------------------------------------------------------------------------------------------

-- the selected slot moves to `step` (the column eases there, or jumps with `snap`)
local function setFocus(self: any, step: number, now: number, snap: boolean?)
	self.FocusStep = step
	local layout = EquipViewV5.column(step, self.Phone)
	for i, slot in self.Slots :: { Slot } do
		local target = layout[i]
		slot.ToW, slot.ToH, slot.ToY = target.Size.X, target.Size.Y, target.Y
		if snap then
			slot.W, slot.H, slot.Y = slot.ToW, slot.ToH, slot.ToY
		end
		slot.FromW, slot.FromH, slot.FromY = slot.W, slot.H, slot.Y
	end
	self.ReflowAt = if snap then -math.huge else now
end

-- the words beside the selected slot
local function drawWord(self: any)
	setText(self.SlotType, EquipViewV5.SlotWords[self.FocusStep] or "")
	setText(self.SlotStatus, if self.Ready then "Ready!" else "Selecting...")
end

-- the slot shows its item (`popAt` / `popFrom`: the picture pops in from that scale; `force`: redraw even if unchanged)
local function drawSlot(self: any, slot: Slot, state: any, popAt: number?, popFrom: number?, force: boolean?)
	local item = slotItem(state, slot.Step)
	local skin = slotSkin(state, slot.Step)
	if item == slot.Item and skin == slot.Skin and not force then
		return
	end
	slot.Item, slot.Skin = item, skin
	slot.Drawn.Pop = nil -- (2026-11-13, round 4 perf, audit client_ui_meta#14) redrawn below: Step sizes the picture again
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

-- every card in its cell: 5 a row, each row centred, the first row on the list's top; a list that would not fit shrinks
local function placeCards(self: any)
	local cards = self.Cards :: { Card }
	local n = #cards
	if n == 0 then
		return
	end
	local design = self.ListDesign :: Vector2
	local perRow = EquipViewV5.PerRow
	local rows = math.ceil(n / perRow)
	local cols = math.min(n, perRow)
	local top = self.List.Position.Y.Scale * H - design.Y / 2
	local room = (if self.Phone then BOTTOM_LIMIT.Phone else BOTTOM_LIMIT.Pc) - top
	local s = self.CardScale :: number
	s *= math.min(1, design.X / ((cols * CARD + (cols - 1) * GAP) * s), room / ((rows * CARD + (rows - 1) * GAP) * s))
	self.CardFit = s
	local step = (CARD + GAP) * s
	local size = CARD * s
	for k, card in cards do
		local row = math.floor((k - 1) / perRow)
		local inRow = if row < rows - 1 then perRow else n - perRow * (rows - 1)
		local col = (k - 1) % perRow
		local x = design.X / 2 + (col - (inRow - 1) / 2) * step
		local y = size / 2 + row * step
		card.BaseSize = UDim2.fromScale(size / design.X, size / design.Y)
		card.BasePos = UDim2.fromScale(x / design.X, y / design.Y)
		card.Root.Size = card.BaseSize
		card.Root.Position = card.BasePos
		table.clear(card.Drawn) -- (2026-11-13, round 4 perf, audit client_ui_meta#14) laid out again: Step writes it once more
	end
	-- RANDOM and the toast follow the last row
	if self.Gui:GetAttribute("RandomAtDesign") ~= true then
		local L = EquipViewV5.PhoneLayout
		local r = if self.Phone then L.RandomScale else 1
		local panelY = top + rows * size + (rows - 1) * GAP * s + RANDOM_GAP + RANDOM_HALF * r
		local randomX = if self.Phone then L.RandomX / W else self.RandomBase.X.Scale
		self.RandomFrame.Position = UDim2.fromScale(randomX, (panelY + RANDOM_DROP * r) / H)
		local toastX = if self.Phone then L.ToastX / W else self.ToastPos.X.Scale
		local t = if self.Phone then L.ToastScale else 1
		self.Toast.Position = UDim2.fromScale(toastX, (panelY + RANDOM_HALF * r + TOAST_GAP + TOAST_HALF * t) / H)
	end
end

-- a Legendary card's bands, one in each look's shape so a hover doesn't cut a pass short; none for the other tiers
local function legendaryShines(card: Card): { { Picture: GuiObject, Hover: boolean } }
	local list = {}
	if card.Tier ~= EquipViewV5.LegendaryShine.Tier or UiFx.IsReducedMotion() then
		return list
	end
	for name, hover in { LegendaryShine = false, LegendaryShineHover = true } do
		local picture = card.Root:FindFirstChild(name)
		if picture ~= nil and picture:IsA("GuiObject") then
			table.insert(list, { Picture = picture, Hover = hover })
		end
	end
	return list
end

local function stepShine(card: Card, now: number)
	for _, part in card.Shines do
		CardShine.step(part.Picture, now - card.ShineFrom, part.Hover == card.SelOn)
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

-- the step's cards, at once; the pictures pop in from `popAt`, 0.02 s apart
local function buildCards(self: any, state: any, step: number, popAt: number)
	local selected = GuiService.SelectedObject
	local hadSelection = selected ~= nil and selected:IsDescendantOf(self.List)
	dropCards(self)
	self.ListStep = step
	local current = slotItem(state, step)
	for k, info in itemsOf(self, state, step) do
		local root = (self.CardProto :: GuiObject):Clone() :: GuiButton
		root.Name = "Card_" .. info.Item
		root.Archivable = false
		mark(root)
		local card: Card = {
			Root = root, Info = info, K = k, Pick = info.Pick, Item = info.Item, Tier = rarityOf(info.Item),
			Current = current ~= "" and info.Item == current, Spent = false, Dead = false, Hot = false, Pressed = false, Scale = 1,
			SelOn = false, ShakeAt = -math.huge, PopAt = popAt + (k - 1) * M.PictureStagger, BaseSize = root.Size,
			BasePos = root.Position, RenderSize = UDim2.fromScale(1, 1), Normal = root:FindFirstChild("Normal") :: GuiObject,
			Selected = root:FindFirstChild("Highlight") :: GuiObject, Render = root:FindFirstChild("Render") :: ImageLabel,
			Title = root:FindFirstChild("Title") :: GuiObject, Lock = root:FindFirstChild("Lock") :: GuiObject, Connections = {},
			Shines = {}, ShineFrom = popAt + EquipViewV5.LegendaryShine.After,
			Drawn = {}, -- (2026-11-13, round 4 perf, audit client_ui_meta#14) nothing written yet
		}
		root.ZIndex = 1
		root.Visible = true
		setTier(card.Normal, card.Tier)
		setTier(card.Selected, card.Tier)
		card.Shines = legendaryShines(card)
		setText(card.Title, string.upper(shortName(info.Item)))
		-- a gun that isn't the slot's pick shows its saved skin (SkinByGun, 2026-10-30)
		setPicture(card.Render, info.Item, if card.Current then slotSkin(state, step) else EquipModel.dSavedSkin(state, info.Item), "Card")
		card.RenderSize = card.Render.Size
		card.Render.Visible = false
		card.Normal.Visible = true
		card.Selected.Visible = false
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
	placeCards(self)
	if hadSelection then
		-- a pad was on the old list: it stays on the list (the first card it can take)
		GuiService.SelectedObject = self:FirstSelectable()
	end
end

local function toast(self: any, text: string)
	self.ToastAt = self.Now
	self.ToastText = text
	setText(self.ToastLabel, text)
	local width = math.clamp(#text * 13 + 160, 460, if self.Phone then 1100 else 1400)
	local base = self.ToastBase :: UDim2
	self.Toast.Size = UDim2.new(width / W, 0, base.Y.Scale, base.Y.Offset)
end

------------------------------------------------------------------------------------------------
-- Input
------------------------------------------------------------------------------------------------

function EquipViewV5._live(self: any): boolean
	return self.IsOpen and self.Now >= self.AppearAt
end

function EquipViewV5._card(self: any, card: Card)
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

function EquipViewV5._slot(self: any, slot: Slot)
	if not self:_live() then
		return
	end
	if self.Options.OnSlot ~= nil then
		self.Options.OnSlot(slot.Step)
	end
end

-- RANDOM: a random card the player can take for this slot, picked the way a click picks it; another one than the slot
-- already holds when there is another
function EquipViewV5._random(self: any)
	if not self:_live() or self.ListStep == nil or self.Ready then
		return
	end
	local pool: { Card } = {}
	local any: { Card } = {}
	for _, card in self.Cards :: { Card } do
		if not card.Info.Locked and not card.Dead and not card.Spent then
			table.insert(any, card)
			if not card.Current then
				table.insert(pool, card)
			end
		end
	end
	if #pool == 0 then
		pool = any
	end
	if #pool > 0 then
		self:_card(pool[self.Rng:NextInteger(1, #pool)])
	end
end

------------------------------------------------------------------------------------------------
-- Flows (the controller's calls)
------------------------------------------------------------------------------------------------

function EquipViewV5._reset(self: any)
	dropCards(self)
	self.ListStep = nil
	self.StrokeStep = nil
	self.StrokePopAt = -math.huge
	self.Ready = false
	self.ToastAt = -math.huge
	self.GlowSnap = true
	self.CountMode, self.CountShown = nil, nil
	-- (2026-11-13, round 4 perf, audit client_ui_meta#14) a new open: Step writes every part once again
	table.clear(self.Drawn)
	self.CaptionLabels, self.CountDigits = nil, nil
	for _, slot in self.Slots :: { Slot } do
		slot.ShakeAt, slot.PunchAt = -math.huge, -math.huge
		table.clear(slot.Drawn)
	end
end

function EquipViewV5.Open(self: any, state: any, info: { Mode: string, Header: string }, now: number): ()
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
	self.Ready = state ~= nil and state.Phase == "Ready"
	setFocus(self, step or 1, now, true)
	drawWord(self)
	if step ~= nil then
		buildCards(self, state, step, pictureAt)
	end
	self:Step(now, 0)
end

function EquipViewV5.Refresh(self: any, state: any, now: number)
	self.State = state
	for _, slot in self.Slots :: { Slot } do
		drawSlot(self, slot, state)
	end
	local step = self.ListStep
	if step ~= nil and self.IsOpen then
		local want = itemsOf(self, state, step)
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
	drawWord(self)
end

-- A slot opened by hand (a click, Q / E, SPAWN finding an empty slot): it becomes the selected one, the list swaps.
function EquipViewV5.Went(self: any, state: any, _fromStep: number?, now: number)
	self.State = state
	if not self.IsOpen or state == nil or state.Phase ~= "Pick" or EquipModel.Keys[state.Step] == nil then
		return
	end
	self.Ready = false
	self.StrokeStep = state.Step
	self.StrokePopAt = math.max(now, self.AppearAt + M.StrokeAt)
	setFocus(self, state.Step, now)
	drawWord(self)
	buildCards(self, state, state.Step, math.max(now, self.AppearAt + M.PictureAt))
end

-- A pick: the slot takes the item at once (its picture pops x1.15 -> 1), one-item slots passed on the way fill too, the
-- next slot becomes the selected one and the list is that slot's. Returns the time the screen is gone (0.3 s on) when
-- the pick left the state Ready, else nil.
function EquipViewV5.Picked(self: any, state: any, step: number, _k: number, result: any, now: number): number?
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
		setFocus(self, state.Step, now)
		buildCards(self, state, state.Step, now)
	else
		-- all set: the picked card is the one in the slot now; the screen is gone 0.3 s later
		local current = slotItem(state, step)
		for _, card in self.Cards :: { Card } do
			card.Current = current ~= "" and card.Item == current
		end
	end
	drawWord(self)
	return if ready then now + M.GoneAfter else nil
end

-- SPAWN with a slot still empty: that slot shakes and the toast says what to pick
function EquipViewV5.Incomplete(self: any, _state: any, step: number, now: number)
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
function EquipViewV5.Refused(self: any, now: number)
	for _, slot in self.Slots :: { Slot } do
		slot.PunchAt = now
	end
end

-- gone at once; the wipes cover after it
function EquipViewV5.Close(self: any, now: number)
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
	self.CountMode, self.CountShown = nil, nil
	self.CountFrame.Visible = false
	for _, handle in self.Handles do
		pcall(function()
			handle:Reset()
		end)
	end
	self.RandomHot, self.RandomPressed, self.RandomScale, self.SplatT = false, false, 1, 0
	self.RandomPose.Scale = 1
	self.SplatLeft.Visible, self.SplatRight.Visible = false, false
	for _, slot in self.Slots :: { Slot } do
		slot.Hot = false
	end
end

-- the round's countdown (the controller, every frame while the opening pick is up): "Waiting" for everyone to load in,
-- "Running" with the seconds left, nil = none
function EquipViewV5.Countdown(self: any, mode: string?, left: number?)
	if not self.IsOpen then
		return -- the session outlives the screen by a moment
	end
	self.CountMode = mode
	self.CountLeft = left or 0
end

-- (V3 only) categories, quick loadouts and the Save button do not exist in this design
function EquipViewV5.Category(_self: any, _state: any, _cat: number, _now: number) end
function EquipViewV5.Quick(self: any, state: any, _index: number, now: number)
	self:Refresh(state, now)
end
function EquipViewV5.Save(_self: any, _state: any, _index: number?, _changed: boolean?, _now: number?) end
function EquipViewV5.Saved(_self: any, _index: number?, _now: number?) end

------------------------------------------------------------------------------------------------
-- Step (everything moves here, on the controller's clock)
------------------------------------------------------------------------------------------------

-- (audit 2026-11-14, round 7, client_ui_meta#36) a touch-first screen: UserInputService.PreferredInput when
-- the engine has it, else touch with no mouse
function EquipViewV5.touchScreen(): boolean
	local UserInputService = game:GetService("UserInputService")
	local ok, preferred = pcall(function(): any
		return (UserInputService :: any).PreferredInput
	end)
	if ok and typeof(preferred) == "EnumItem" then
		return (preferred :: EnumItem).Name == "Touch"
	end
	return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
end

function EquipViewV5._layout(self: any, force: boolean?)
	local size = self.Gui.AbsoluteSize
	local phone = size.Y > 1 and size.Y < EquipViewV5.PhoneHeight
	if phone and script:GetAttribute("PhoneTouchOnly") == true and not EquipViewV5.touchScreen() then
		phone = false -- (audit 2026-11-14, round 7, client_ui_meta#36) a short PC window keeps the PC layout
	end
	if self.ForcePhone ~= nil then
		phone = self.ForcePhone == true -- (specs) the phone layout on any screen
	end
	if phone == self.Phone and not force then
		return
	end
	self.Phone = phone
	local L = EquipViewV5.PhoneLayout
	local function section(part: GuiObject, base: UDim2, scale: number, x: number, y: number?)
		part.Position = if phone then UDim2.fromScale(x / W, if y ~= nil then y / H else base.Y.Scale) else base
		local ui = part:FindFirstChild("Phone")
		if ui ~= nil and ui:IsA("UIScale") then
			ui.Scale = if phone then scale else 1
		end
	end
	section(self.Title, self.TitleBase, L.TitleScale, L.TitleX)
	section(self.SlotsFrame, self.SlotsBase, L.SlotsScale, L.SlotsX)
	section(self.RandomFrame, self.RandomBase, L.RandomScale, L.RandomX)
	section(self.Toast, self.ToastPos, L.ToastScale, L.ToastX, L.ToastY)
	section(self.CountFrame, self.CountBase, L.CountdownScale, L.CountdownX, L.CountdownY)
	self.List.Position = if phone then UDim2.fromScale(L.ListX / W, (L.ListTop + self.ListDesign.Y / 2) / H) else self.ListBase
	self.CardScale = if phone then L.CardScale else 1
	placeCards(self)
	setFocus(self, self.FocusStep, self.Now, true)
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

-- the Glow's colour: the gun under the pointer (a card, else a slot), else the selected slot's own, else the design's
local function glowTarget(self: any): Color3
	local item: string? = nil
	local hot: Card? = self.HotCard
	if hot ~= nil and not hot.Dead and not hot.Spent then
		item = hot.Item
	else
		for _, slot in self.Slots :: { Slot } do
			if slot.Hot and slot.Item ~= "" then
				item = slot.Item
			end
		end
	end
	if item == nil then
		local focus = (self.Slots :: { Slot })[self.FocusStep]
		if focus ~= nil and focus.Item ~= "" then
			item = focus.Item
		end
	end
	if item == nil then
		return EquipViewV5.GlowDefault
	end
	return (EquipViewV5.GlowColors :: any)[rarityOf(item)] or EquipViewV5.GlowDefault
end

function EquipViewV5.Step(self: any, now: number, dt: number)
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
	local ease = if dt > 0 then 1 - math.exp(-dt / M.HoverTau) else 0
	-- the column: the selected slot wears the border (it pops), the others their plain base
	local design = self.SlotsDesign :: Vector2
	local reflow = easeOut((now - self.ReflowAt) / M.Reflow)
	local focus = self.FocusStep
	local strokeOn = now >= self.StrokePopAt
	local strokePop = pop(now, self.StrokePopAt, M.StrokePop, M.StrokeTime)
	for i, slot in self.Slots :: { Slot } do
		slot.W = slot.FromW + (slot.ToW - slot.FromW) * reflow
		slot.H = slot.FromH + (slot.ToH - slot.FromH) * reflow
		slot.Y = slot.FromY + (slot.ToY - slot.FromY) * reflow
		-- (2026-11-13, round 4 perf, audit client_ui_meta#14) each part of the slot is written only when a value it is made
		-- of changed since Step last wrote it (slot.Drawn; nothing else writes these properties): nothing while it rests
		local drawn = slot.Drawn
		local punched, shaken = punch(now, slot.PunchAt), shake(now, slot.ShakeAt)
		if slot.W ~= drawn.W or slot.H ~= drawn.H or punched ~= drawn.Punch then
			slot.Root.Size = scaled(UDim2.fromScale(slot.W / design.X, slot.H / design.Y), punched)
			drawn.W, drawn.H, drawn.Punch = slot.W, slot.H, punched
		end
		if shaken ~= drawn.Shake or slot.Y ~= drawn.Y then
			slot.Root.Position = UDim2.fromScale((COLUMN_X + shaken) / design.X, slot.Y / design.Y)
			drawn.Shake, drawn.Y = shaken, slot.Y
		end
		local selected = i == focus
		if slot.Selected ~= selected then
			slot.Selected = selected
			slot.Base.Visible = not selected
			slot.Panel.Visible = selected
			local key = if selected then KEY_SELECTED else KEY_NORMAL
			slot.Key.Position, slot.Key.Size = key.Position, key.Size
			slot.Root.ZIndex = if selected then 20 else slot.BaseZ
		end
		local borderOn = selected and strokeOn
		if slot.Border.Visible ~= borderOn then
			slot.Border.Visible = borderOn
		end
		if selected and strokePop ~= drawn.Stroke then -- (2026-11-13, round 4 perf, audit client_ui_meta#14) while it pops
			slot.Border.Size = scaled(slot.BorderSize, strokePop)
			slot.Panel.Size = scaled(slot.PanelSize, strokePop)
			drawn.Stroke = strokePop
		end
		if slot.Outline ~= nil then
			local outlined = slot.Hot and not selected
			if slot.Outline.Enabled ~= outlined then
				slot.Outline.Enabled = outlined
			end
		end
		local on = slot.Item ~= "" and now >= slot.PopAt
		if slot.Render.Visible ~= on then
			slot.Render.Visible = on
		end
		if on then
			local popped = pop(now, slot.PopAt, slot.PopFrom, slot.PopTime)
			if popped ~= drawn.Pop then -- (2026-11-13, round 4 perf, audit client_ui_meta#14) while it pops (drawSlot forgets it)
				slot.Render.Size = scaled(slot.RenderSize, popped)
				drawn.Pop = popped
			end
		end
	end
	-- the glow and the word follow the selected slot; the glow turns to the colour of the gun you are on
	local main = (self.Slots :: { Slot })[focus]
	local base = self.GlowPos :: UDim2
	-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the glow and the word are written only when they move, pop or
	-- turn (self.Drawn: the inputs of what Step last wrote; nothing else writes these properties)
	local viewDrawn = self.Drawn
	local glowShake = shake(now, main.ShakeAt)
	if glowShake ~= viewDrawn.GlowShake or main.Y ~= viewDrawn.GlowY then
		self.Glow.Position = UDim2.fromScale(base.X.Scale + glowShake / design.X, (main.Y + 0.2) / design.Y)
		viewDrawn.GlowShake, viewDrawn.GlowY = glowShake, main.Y
	end
	if strokePop ~= viewDrawn.GlowPop then
		self.Glow.Size = scaled(self.GlowSize, strokePop)
		viewDrawn.GlowPop = strokePop
	end
	if self.Glow.Visible ~= strokeOn then
		self.Glow.Visible = strokeOn
	end
	local target = glowTarget(self)
	self.GlowColor = if self.GlowSnap then target else (self.GlowColor :: Color3):Lerp(target, ease)
	self.GlowSnap = false
	if self.GlowColor ~= viewDrawn.GlowColor then -- (2026-11-13, round 4 perf, audit client_ui_meta#14) while it turns
		self.Glow.ImageColor3 = self.GlowColor
		viewDrawn.GlowColor = self.GlowColor
	end
	if main.Y ~= viewDrawn.LabelY then
		self.SlotLabel.Position = UDim2.fromScale(self.SlotLabelPos.X.Scale, (main.Y + LABEL_BELOW) / design.Y)
		viewDrawn.LabelY = main.Y
	end
	-- cards: hover / press ease, the hover look on the card you are on (else the one in the slot), pictures pop in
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
	for _, card in self.Cards :: { Card } do
		local want = if card.Pressed then M.Press elseif card.Hot then M.Hover else 1
		card.Scale += (want - card.Scale) * ease
		-- (2026-11-13, round 4 perf, audit client_ui_meta#14) written only while the card grows, presses, shakes or pops in
		-- (card.Drawn: the inputs of what Step last wrote; placeCards forgets them when it lays the card out again)
		local cardDrawn = card.Drawn
		if card.Scale ~= cardDrawn.Scale then
			card.Root.Size = scaled(card.BaseSize, card.Scale)
			cardDrawn.Scale = card.Scale
		end
		local shaken = shake(now, card.ShakeAt)
		if shaken ~= cardDrawn.Shake then
			card.Root.Position = card.BasePos + UDim2.fromScale(shaken / listW, 0)
			cardDrawn.Shake = shaken
		end
		local on = card == selected
		if card.SelOn ~= on then
			card.SelOn = on
			card.Normal.Visible = not on
			card.Selected.Visible = on
		end
		-- the card you are on and the selected one draw over their neighbours
		local z = if on then 3 elseif card.Hot then 2 else 1
		if card.Root.ZIndex ~= z then
			card.Root.ZIndex = z
		end
		local picture = now >= card.PopAt
		if card.Render.Visible ~= picture then
			card.Render.Visible = picture
		end
		if picture then
			local popped = pop(now, card.PopAt, M.PicturePop, M.PictureTime)
			if popped ~= cardDrawn.Pop then -- (2026-11-13, round 4 perf, audit client_ui_meta#14) while it pops in
				card.Render.Size = scaled(card.RenderSize, popped)
				cardDrawn.Pop = popped
			end
		end
		stepShine(card, now)
	end
	-- RANDOM: only while something can be picked; hover x1.1, press x0.9, the two splats while you are on it
	local randomOn = self.ListStep ~= nil and not self.Ready and #self.Cards > 0
	if self.RandomFrame.Visible ~= randomOn then
		self.RandomFrame.Visible = randomOn
	end
	local hot = randomOn and self.RandomHot
	local want = if self.RandomPressed then M.Press elseif hot then M.Hover else 1
	self.RandomScale += (want - self.RandomScale) * ease
	if self.RandomScale ~= viewDrawn.Pose then -- (2026-11-13, round 4 perf, audit client_ui_meta#14) while it eases
		self.RandomPose.Scale = self.RandomScale
		viewDrawn.Pose = self.RandomScale
	end
	self.SplatT = if hot then math.min(1, self.SplatT + dt / M.SplatIn) else math.max(0, self.SplatT - dt / M.SplatOut)
	local splats = self.SplatT > 0
	if self.SplatLeft.Visible ~= splats then
		self.SplatLeft.Visible = splats
		self.SplatRight.Visible = splats
	end
	if splats then
		local s = if hot then outBack(self.SplatT) else self.SplatT
		if s ~= viewDrawn.Splats then -- (2026-11-13, round 4 perf, audit client_ui_meta#14) while they grow or shrink
			self.SplatLeft.Size = scaled(self.SplatLeftSize, s)
			self.SplatRight.Size = scaled(self.SplatRightSize, s)
			viewDrawn.Splats = s
		end
	end
	-- the round's countdown: the ring and the number, a pop on every second, red for the last three
	local countMode = self.CountMode
	local counting = countMode ~= nil
	if self.CountFrame.Visible ~= counting then
		self.CountFrame.Visible = counting
	end
	if counting then
		local running = countMode == "Running"
		local number: number? = if running then math.max(1, math.ceil(self.CountLeft)) else nil
		if number ~= self.CountShown then
			self.CountShown = number
			self.CountPopAt = now
			if number ~= nil then
				setText(self.CountNumber, tostring(number))
			end
		end
		if self.CountNumber.Visible ~= running then
			self.CountNumber.Visible = running
		end
		-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the caption's labels as collected after its descendants last
		-- changed (labels() walked them with GetDescendants every frame); each takes the words only when they differ, as before
		local captions = self.CaptionLabels
		if captions == nil then
			captions = labels(self.CountCaption)
			self.CaptionLabels = captions
		end
		local words = (EquipViewV5.CountdownWords :: any)[countMode] or ""
		for _, label in captions do
			if label.Text ~= words then
				label.Text = words
			end
		end
		local last = number ~= nil and number <= EquipViewV5.CountdownLast
		-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the number and the ring are sized only while they pop and
		-- coloured only when the last seconds start or end; the digits label is kept (found again once it left the number)
		local numberPop = pop(now, self.CountPopAt, if last then M.CountPopLast else M.CountPop, M.CountPopTime)
		if numberPop ~= viewDrawn.CountNumber then
			self.CountNumber.Size = scaled(self.CountNumberSize, numberPop)
			viewDrawn.CountNumber = numberPop
		end
		local ringPop = pop(now, self.CountPopAt, M.CountRingPop, M.CountPopTime)
		if ringPop ~= viewDrawn.CountRing then
			self.CountRing.Size = scaled(self.CountRingSize, ringPop)
			viewDrawn.CountRing = ringPop
		end
		local digits = self.CountDigits
		if digits == nil or digits.Parent ~= self.CountNumber then
			digits = self.CountNumber:FindFirstChild("Text") :: TextLabel
			self.CountDigits = digits
			viewDrawn.CountLast = nil
		end
		if last ~= viewDrawn.CountLast then
			self.CountRing.ImageColor3 = if last then EquipViewV5.CountdownLastColor else EquipViewV5.CountdownRing
			digits.TextColor3 = if last then EquipViewV5.CountdownLastColor else Color3.new(1, 1, 1)
			viewDrawn.CountLast = last
		end
	end
	stepToast(self, now)
end

------------------------------------------------------------------------------------------------
-- Gamepad, Inspect, Destroy
------------------------------------------------------------------------------------------------

-- the gamepad / keyboard hover: card k as the one you are on (k = 0: none)
function EquipViewV5.HoverTile(self: any, k: number)
	self.HotCard = nil
	for _, card in self.Cards :: { Card } do
		card.Hot = card.K == k
		if card.Hot then
			self.HotCard = card
		end
	end
end

function EquipViewV5.FirstSelectable(self: any): GuiObject?
	for _, card in self.Cards :: { Card } do
		if not card.Info.Locked and not card.Spent and not card.Dead then
			return card.Root
		end
	end
	local slot = (self.Slots :: { Slot })[self.StrokeStep or 1]
	return if slot ~= nil then slot.Root else nil
end

function EquipViewV5.Inspect(self: any): { [string]: any }
	local cards, titles, locked, prices, tiers, shining = {}, {}, {}, {}, {}, {}
	local current: string?, selected: string? = nil, nil
	for _, card in self.Cards :: { Card } do
		table.insert(cards, card.Item)
		table.insert(titles, textOf(card.Title) or "")
		tiers[card.Item] = card.Tier
		if #card.Shines > 0 then
			table.insert(shining, card.Item)
		end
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
	local slots, pictures, heights = {}, {}, {}
	for i, slot in self.Slots :: { Slot } do
		slots[i] = slot.Item
		pictures[i] = slot.Render.Visible
		heights[i] = math.floor(slot.H * 10 + 0.5) / 10
	end
	return {
		Design = "V5",
		Open = self.IsOpen,
		Mode = self.Mode,
		Shown = self.Content.Visible,
		AppearDelay = if self.OpenedAt > -math.huge then math.floor((self.AppearAt - self.OpenedAt) * 1000 + 0.5) / 1000 else nil,
		Header = textOf(self.HeaderLabel),
		StrokeStep = self.StrokeStep,
		Focus = self.FocusStep,
		Stroke = (self.Slots[self.FocusStep] :: Slot).Border.Visible,
		SlotType = textOf(self.SlotType),
		Status = textOf(self.SlotStatus),
		ListStep = self.ListStep,
		Cards = cards,
		Titles = titles,
		Locked = locked,
		Prices = prices,
		Tiers = tiers,
		Shining = shining,
		Current = current,
		Selected = selected,
		Slots = slots,
		SlotPictures = pictures,
		SlotHeights = heights,
		Ready = self.Ready,
		Toast = if self.Toast.Visible then self.ToastText else nil,
		Phone = self.Phone,
		CardScale = self.CardFit,
		Glow = (self.GlowColor :: Color3):ToHex(),
		GlowShown = self.Glow.Visible,
		Random = self.RandomFrame.Visible,
		Splats = self.SplatLeft.Visible and self.SplatRight.Visible,
		Countdown = self.CountFrame.Visible,
		CountdownMode = self.CountMode,
		CountdownNumber = self.CountShown,
		CountdownCaption = textOf(self.CountCaption),
	}
end

function EquipViewV5.Destroy(self: any)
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
		if d:GetAttribute(EquipViewV5.RuntimeAttribute) == true then
			d:Destroy()
		end
	end
	self.IsOpen = false
end

return table.freeze(EquipViewV5)
