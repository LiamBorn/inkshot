--!strict
--[[
	WeaponsScreen binder (designer screen "WeaponsScreen", Weapons screen build 2026-10-13; reference/weapons_redesign/
	PLAN.md, the user's decisions: all recommendations). It replaces the Loadout cards page and the Loadout editor.
	The template is a TEMPORARY frame (built by reference/weapons_redesign/code/new/build_weapons.lua from the shop's
	and the loadout screens' own parts); this binder reads parts by name and clones the prototypes Row1 / Skin1.

	  Screen.Tabs.PrimaryBtn / SecondaryBtn / UtilityBtn / AbilitiesBtn   the categories (Icon = the equipped item,
	                       Count "2/4", Badge "!" = affordable or new); the look of the selected one is Tabs.SelectedFace
	  Screen.Arsenal.Content.Loadouts.Pip1-4   the 4 saved loadouts (click = select it for editing and for spawning)
	  Screen.Arsenal.Content.Heading / List.Row1   the category's items (3D render, name, class + kills, chip)
	  Screen.Stage         the spinnable gun (WeaponPreview, idle sway) on the ink puddle; Lock (bubble + padlock + price
	                       tag) over a locked gun's silhouette; Emblem for abilities; Ribbon = the previewed skin
	  Screen.Card.Panel    Title, ClassChip, KillsChip, Mastery, Stats.Stat1-5 (Damage Per Second, Damage, Head Damage,
	                       Fire Rate, Fire Mode), Extra, Passives.Passive1-3 (+ Name / Detail), Description + UsedIn
	                       (abilities), EquipBtn (EQUIP / EQUIPPED / BUY / CONFIRM / NEED ... / FROM ... CRATE ...)
	  Screen.Skins         the gun's skins (Default, owned, locked): click previews it on the gun; Prev / Next pages
	  Screen.Currency, Screen.BackBtn                    as on the other lobby screens
	Motion (InkSplat kit, TimeScale 4): the entrance lands every section (PlayIntro, from the open wipe's reveal); a
	new gun dives into the ink and surfaces with a spin; bursts and droplets on equips, buys and passives; the coin
	counter counts; a bought gun's padlock pops and its silhouette floods with colour under an UNLOCKED! stamp.
	The controller owns the data and the requests (actions); this binder keeps the category, the selection and the
	previewed skins.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Common = require(script.Parent.Parent.Common)
local InkSplat = require(script.Parent.Parent.Parent.Parent.UI.InkSplat)
local LoadoutRules = require(script.Parent.Parent.LoadoutRules)
local ShopModel = require(script.Parent.Parent.ShopModel)
local UiFx = require(script.Parent.Parent.Parent.Parent.UI.UiFx)
local WeaponModels = require(script.Parent.Parent.WeaponModels)
local WeaponPreview = require(script.Parent.Parent.WeaponPreview)
local WeaponsModel = require(script.Parent.Parent.WeaponsModel)

export type Actions = {
	Equip: (itemId: string, skinId: string?) -> (),
	Buy: (entry: ShopModel.Entry) -> (),
	SelectLoadout: (index: number) -> (),
	SetPassives: (itemId: string, passives: { string }) -> (),
	MarkSeen: (keys: { string }) -> (),
	Bundle: (itemId: string) -> (),
	Soon: (button: GuiObject, what: string) -> (),
	Back: () -> (),
}

export type View = {
	Data: any, -- ProfileAdapter.LobbyData (+ Passives, Seen)
	Loadout: any, -- the selected loadout
	Purchase: ShopModel.Purchase,
}

export type Binder = {
	Gui: ScreenGui,
	Preview: WeaponPreview.Preview?,
	Refresh: (self: Binder, view: View) -> (),
	PlayIntro: (self: Binder) -> (),
	SetCategory: (self: Binder, category: string) -> (),
	CycleTab: (self: Binder, direction: number) -> (),
	Select: (self: Binder, itemId: string, skinId: string?) -> (),
	GetSelection: (self: Binder) -> (string?, string?),
	SetCurrency: (self: Binder, coins: number, gems: number?) -> (),
	Step: (self: Binder, dt: number) -> (),
	Notice: (self: Binder, text: string?, kind: string?) -> (),
	SetInkColor: (self: Binder, color: Color3) -> (),
	GetDefault: (self: Binder) -> GuiObject?,
	Inspect: (self: Binder) -> { [string]: any },
	Destroy: (self: Binder) -> (),
}

local WeaponsScreen = {}

WeaponsScreen.Tabs = table.freeze({ Primary = "PrimaryBtn", Secondary = "SecondaryBtn", Utility = "UtilityBtn", Abilities = "AbilitiesBtn" } :: { [string]: string })
WeaponsScreen.SkinsPerPage = 6
WeaponsScreen.ConfirmWindow = ShopModel.ConfirmWindow

local INK = Color3.fromRGB(10, 7, 18)
local LIME = Color3.fromRGB(174, 238, 34)
local WHITE = Color3.new(1, 1, 1)
local SILHOUETTE = Color3.fromRGB(40, 32, 74)
local MOTION = "WeaponsMotion"
local ABILITY_ART = { InkTempest = "wind", TidalSlam = "tornado" }

local function seq(keys: { { number } }): ColorSequence
	local points = {}
	for _, k in keys do
		table.insert(points, ColorSequenceKeypoint.new(k[1], Color3.fromRGB(k[2], k[3], k[4])))
	end
	return ColorSequence.new(points)
end
-- the action button's faces (the design's EQUIPPED stays as authored)
local BUTTON_LOOKS: { [string]: ColorSequence } = {
	Equip = seq({ { 0, 200, 251, 74 }, { 0.45, 174, 238, 34 }, { 1, 111, 191, 10 } }),
	Buy = seq({ { 0, 255, 232, 119 }, { 0.45, 255, 210, 58 }, { 1, 240, 165, 22 } }),
	Pending = seq({ { 0, 255, 232, 119 }, { 0.45, 255, 210, 58 }, { 1, 240, 165, 22 } }),
	Confirm = seq({ { 0, 255, 217, 160 }, { 0.45, 255, 159, 46 }, { 1, 224, 103, 11 } }),
	Need = seq({ { 0, 93, 85, 118 }, { 1, 60, 53, 87 } }),
	Source = seq({ { 0, 74, 65, 112 }, { 1, 43, 36, 80 } }),
	Soon = seq({ { 0, 74, 65, 112 }, { 1, 43, 36, 80 } }),
	Bundle = seq({ { 0, 125, 243, 255 }, { 0.45, 47, 212, 245 }, { 1, 15, 155, 208 } }),
}
local CHIP_LOOKS: { [string]: ColorSequence } = {
	Kills = seq({ { 0, 125, 243, 255 }, { 0.45, 47, 212, 245 }, { 1, 15, 155, 208 } }),
	Price = seq({ { 0, 255, 232, 119 }, { 0.45, 255, 210, 58 }, { 1, 240, 165, 22 } }),
	Poor = seq({ { 0, 93, 85, 118 }, { 1, 60, 53, 87 } }),
	Soon = seq({ { 0, 93, 85, 118 }, { 1, 60, 53, 87 } }),
	Equipped = seq({ { 0, 54, 100, 0 }, { 1, 38, 72, 0 } }),
}
local TIER_INK = { Color3.fromRGB(47, 212, 245), Color3.fromRGB(184, 110, 255), Color3.fromRGB(255, 210, 58) }

local function find(root: Instance?, path: string): any
	return Common.find(root, path)
end

local function setText(target: Instance?, text: string)
	Common.setLabel(target, text)
	if target ~= nil and not target:IsA("TextLabel") then
		local shadow = target:FindFirstChild("Shadow")
		if shadow ~= nil and shadow:IsA("TextLabel") then
			shadow.Text = text
		end
	end
end

local function scaleOf(g: GuiObject): UIScale
	local found = g:FindFirstChild(MOTION)
	if found ~= nil and found:IsA("UIScale") then
		return found
	end
	local s = Instance.new("UIScale")
	s.Name = MOTION
	s.Parent = g
	return s
end

-- A button that UiFx scales (its own UIScale) goes into a holder frame that the motion scales.
local function wrap(button: GuiObject): Frame
	local holder = Instance.new("Frame")
	holder.Name = button.Name .. "Holder"
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.AnchorPoint = button.AnchorPoint
	holder.Position = button.Position
	holder.Size = button.Size
	holder.ZIndex = button.ZIndex
	holder:SetAttribute(Common.RuntimeAttribute, true)
	holder.Parent = button.Parent
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(0.5, 0.5)
	button.Size = UDim2.fromScale(1, 1)
	button.Parent = holder
	return holder
end

local function gradientOf(g: Instance): UIGradient?
	local found = g:FindFirstChildOfClass("UIGradient")
	return found
end

local function tween(instance: Instance, seconds: number, goals: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local t = TweenService:Create(instance, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goals)
	t:Play()
	return t
end

function WeaponsScreen.new(gui: ScreenGui, ctx: any, actions: Actions): Binder
	local connections: { any } = {}
	local screen = gui:FindFirstChild("Screen") :: Frame
	local art = gui:FindFirstChild("Art")
	local function artOf(key: string): string
		local value = if art ~= nil then art:GetAttribute(key) else nil
		return if type(value) == "string" then value else ""
	end

	local view: View? = nil
	local category = "Primary"
	local selected: { [string]: string } = {}
	local previewSkin: { [string]: string } = {}
	local focusTier: number? = nil
	local skinPage = 0
	local shownItem: string? = nil
	local ownedSeen: { [string]: boolean } = {}
	local now = 0
	local reduced = UiFx.IsReducedMotion()

	-- motion state: per GuiObject a landing, a punch, a dry
	type Motion = { Scale: UIScale, Land: { Start: number, Preset: any, Sign: number, From: number?, Speed: number }?, Punch: { Start: number, Peak: number, Speed: number }?, BaseRotation: number }
	local motions: { [GuiObject]: Motion } = {}
	local function motionOf(g: GuiObject): Motion
		local m = motions[g]
		if m == nil then
			m = { Scale = scaleOf(g), Land = nil, Punch = nil, BaseRotation = g.Rotation }
			motions[g] = m
		end
		return m
	end
	local function land(g: GuiObject?, presetName: string, delay: number?, sign: number?, from: number?, speed: number?)
		if g == nil then
			return
		end
		local m = motionOf(g)
		m.Land = { Start = now + (delay or 0), Preset = InkSplat.Presets[presetName], Sign = sign or 1, From = from, Speed = speed or 1 }
		local pose = InkSplat.land(0, m.Land.Preset, m.Land.Sign, from, reduced)
		m.Scale.Scale = math.max(pose.Scale, 0.001)
	end
	local function punch(g: GuiObject?, peak: number?, speed: number?)
		if g == nil then
			return
		end
		local m = motionOf(g)
		m.Punch = { Start = now, Peak = peak or 1.12, Speed = speed or 3 }
	end
	local function stepMotions()
		for g, m in motions do
			if g.Parent == nil then
				motions[g] = nil
				continue
			end
			local s, r = 1, 0
			local l = m.Land
			if l ~= nil then
				local t = (now - l.Start) * l.Speed
				if t <= 0 then
					s = 0.001
				else
					local pose = InkSplat.land(t, l.Preset, l.Sign, l.From, reduced)
					s, r = pose.Scale, pose.Rotation
					if t >= InkSplat.landEnd(l.Preset, reduced) then
						m.Land = nil
						s, r = 1, 0
					end
				end
			end
			local p = m.Punch
			if p ~= nil then
				local t = (now - p.Start) * p.Speed
				s *= InkSplat.punch(t, p.Peak, reduced)
				if t >= InkSplat.punchEnd() then
					m.Punch = nil
				end
			end
			m.Scale.Scale = math.max(s, 0.001)
			g.Rotation = m.BaseRotation + r
		end
	end

	-- FX layer: droplets and ink bursts over everything
	local fxLayer = InkSplat.layer(screen, "WeaponsFx", 60)
	local spray = InkSplat.Spray.new(fxLayer)
	type Burst = { Image: ImageLabel, Start: number, Size: number }
	local bursts: { Burst } = {}
	local burstPool: { ImageLabel } = {}
	for i = 1, 6 do
		local img = Instance.new("ImageLabel")
		img.Name = "Burst"
		img.Archivable = false
		img.BackgroundTransparency = 1
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.Image = InkSplat.Art.Splats[(i - 1) % #InkSplat.Art.Splats + 1]
		img.ImageTransparency = 1
		img.Visible = false
		img.ZIndex = 1
		img.Parent = fxLayer
		table.insert(burstPool, img)
	end
	local function pointOf(g: GuiObject): Vector2
		return g.AbsolutePosition + g.AbsoluteSize / 2 - fxLayer.AbsolutePosition
	end
	local function burst(at: Vector2, size: number, color: Color3)
		local img = table.remove(burstPool)
		if img == nil then
			return
		end
		img.ImageColor3 = color
		img.Position = UDim2.fromOffset(at.X, at.Y)
		img.Rotation = math.random(0, 359)
		img.Visible = true
		table.insert(bursts, { Image = img, Start = now, Size = size })
	end
	local function splash(g: GuiObject?, color: Color3, count: number?, radius: number?)
		if g == nil or reduced then
			return
		end
		local centre = pointOf(g)
		spray:Launch(now, centre, radius or g.AbsoluteSize.X * 0.45, color, { Count = count or 8 })
	end
	local function stepBursts()
		for i = #bursts, 1, -1 do
			local b = bursts[i]
			local pose = InkSplat.burst(now - b.Start, reduced)
			local px = b.Size * pose.Scale * (fxLayer.AbsoluteSize.Y / 1080)
			b.Image.Size = UDim2.fromOffset(px, px)
			b.Image.ImageTransparency = 1 - pose.Alpha
			if now - b.Start >= InkSplat.burstEnd() then
				b.Image.Visible = false
				table.insert(burstPool, b.Image)
				table.remove(bursts, i)
			end
		end
		spray:Step(now)
	end

	-- stamped words (UNLOCKED!, EQUIPPED)
	local stamp = Common.label(fxLayer, { Name = "Stamp", Text = "", Position = UDim2.fromScale(0.5, 0.26), Size = UDim2.fromScale(0.36, 0.11), ZIndex = 5, Stroke = 9 })
	stamp.Visible = false
	stamp.TextColor3 = LIME
	stamp.Rotation = -6
	local stampUntil = 0
	local function stampWord(text: string, color: Color3?)
		stamp.Text = text
		stamp.TextColor3 = color or LIME
		stamp.Visible = true
		land(stamp, "Stamp", 0, 1, 1.8, 1.6)
		stampUntil = now + 1.6
	end

	-- coins that fly from the coin bar to the stage on a purchase (made up front)
	local coinImage = artOf("coin")
	type Flight = { Image: ImageLabel, Start: number, From: Vector2, To: Vector2, Lift: number, Side: number, Duration: number }
	local flights: { Flight } = {}
	local coinPool: { ImageLabel } = {}
	for _ = 1, 9 do
		local img = Instance.new("ImageLabel")
		img.Name = "FlyingCoin"
		img.Archivable = false
		img.BackgroundTransparency = 1
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.Image = coinImage
		img.Visible = false
		img.ZIndex = 6
		img.Parent = fxLayer
		table.insert(coinPool, img)
	end
	local function flyCoins(from: Vector2, to: Vector2)
		for i = 1, #coinPool do
			local img = coinPool[i]
			table.insert(flights, { Image = img, Start = now + (i - 1) * 0.045, From = from, To = to, Lift = 120 + math.random() * 160, Side = (math.random() - 0.5) * 220, Duration = 0.55 + math.random() * 0.2 })
		end
	end
	local function stepFlights()
		local k = fxLayer.AbsoluteSize.Y / 1080
		for i = #flights, 1, -1 do
			local f = flights[i]
			local u = (now - f.Start) / f.Duration
			if u < 0 then
				continue
			end
			if u >= 1 then
				f.Image.Visible = false
				table.remove(flights, i)
				continue
			end
			local e = -(math.cos(math.pi * u) - 1) / 2
			local x = f.From.X + (f.To.X - f.From.X) * e + f.Side * k * math.sin(math.pi * u)
			local y = f.From.Y + (f.To.Y - f.From.Y) * e - f.Lift * k * math.sin(math.pi * u)
			f.Image.Visible = true
			f.Image.Position = UDim2.fromOffset(x, y)
			f.Image.Size = UDim2.fromOffset(44 * k * (1 - 0.35 * u), 44 * k * (1 - 0.35 * u))
			f.Image.Rotation = u * 540
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Parts
	---------------------------------------------------------------------------------------------------------------
	local tabs: { [string]: GuiButton } = {}
	local tabHolders: { [string]: Frame } = {}
	local selectedFace = find(gui, "Screen.Tabs.SelectedFace")
	local normalLook: { [string]: any } = {}
	for name, path in WeaponsScreen.Tabs do
		local b = find(gui, "Screen.Tabs." .. path)
		if b ~= nil and b:IsA("GuiButton") then
			tabs[name] = b
			local face = b:FindFirstChild("Face")
			if face ~= nil then
				local grad = gradientOf(face)
				local shadows = {}
				for _, c in face:GetChildren() do
					if c.ClassName == "UIShadow" then
						table.insert(shadows, c)
					end
				end
				normalLook[name] = { Gradient = if grad ~= nil then grad.Color else nil, Shadows = shadows }
				if selectedFace ~= nil then
					local splat = selectedFace:FindFirstChild("Splatter")
					if splat ~= nil and face:FindFirstChild("SelSplatter") == nil then
						local copy = splat:Clone()
						copy.Name = "SelSplatter"
						copy.Visible = false
						copy.Parent = face
					end
					local selShadows = {}
					for _, c in selectedFace:GetChildren() do
						if c.ClassName == "UIShadow" then
							local copy = c:Clone()
							copy.Name = "SelShadow"
							copy.Enabled = false
							copy.Parent = face
							table.insert(selShadows, copy)
						end
					end
					normalLook[name].SelShadows = selShadows
				end
			end
			tabHolders[name] = wrap(b)
		end
	end
	local selectedGradient = if selectedFace ~= nil and gradientOf(selectedFace) ~= nil then (gradientOf(selectedFace) :: UIGradient).Color else nil

	local content = find(gui, "Screen.Arsenal.Content")
	local pips: { GuiButton } = {}
	local pipHolders: { Frame } = {}
	for i = 1, 4 do
		local pip = find(content, "Loadouts.Pip" .. i)
		if pip ~= nil and pip:IsA("GuiButton") then
			pips[i] = pip
		end
	end
	local pipNormal = if pips[1] ~= nil and gradientOf(pips[1]) ~= nil then (gradientOf(pips[1]) :: UIGradient).Color else nil
	for i, pip in pips do
		pipHolders[i] = wrap(pip)
	end
	local listHeading = find(content, "Heading.Label")
	local list = find(content, "List") :: Frame?
	local rowProto = if list ~= nil then list:FindFirstChild("Row1") else nil
	local rowBox: { Position: UDim2, Size: UDim2 }? = nil
	if rowProto ~= nil and rowProto:IsA("GuiObject") then
		rowBox = { Position = rowProto.Position, Size = rowProto.Size }
		rowProto.Parent = nil -- the prototype stays out of the screen; rows are its copies
	end
	type RowParts = { Holder: Frame, Button: GuiButton, Id: string, Connection: any? }
	local rows: { RowParts } = {}

	local stage = find(gui, "Screen.Stage")
	local previewArea = find(stage, "Preview")
	local preview: WeaponPreview.Preview? = nil
	if previewArea ~= nil then
		preview = WeaponPreview.new(previewArea, {
			Name = "LobbyPreview",
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
			Splat = nil,
			Sway = math.rad(14), -- around the preview's -28 deg rest: a calm three-quarter view, never end-on
		} :: any)
	end
	local previewBase = if previewArea ~= nil then previewArea.Position else UDim2.new()
	local lock = find(stage, "Lock")
	local emblem = find(stage, "Emblem")
	local ribbon = find(stage, "Ribbon")
	local hint = find(stage, "Hint")
	local puddle = find(stage, "Puddle")
	local ripple = find(puddle, "Ripple")
	local notice = if stage ~= nil then Common.notice(stage, UDim2.fromScale(0.5, 0.905), UDim2.fromScale(0.9, 0.045)) else nil
	type Dive = { Phase: string, Start: number, Item: string?, Skin: string?, Locked: boolean, Splashed: boolean? }
	local dive: Dive? = nil
	local flood: { Start: number, Item: string? }? = nil
	local hintGone = false

	local panel = find(gui, "Screen.Card.Panel")
	local titleLabel = find(panel, "Title")
	local classChip = find(panel, "ClassChip")
	local killsChip = find(panel, "KillsChip")
	local mastery = find(panel, "Mastery")
	local statsFrame = find(panel, "Stats")
	local extra = find(panel, "Extra")
	local passivesFrame = find(panel, "Passives")
	local description = find(panel, "Description")
	local usedIn = find(panel, "UsedIn")
	local equipButton = find(panel, "EquipBtn") :: GuiButton?
	local equipFace = if equipButton ~= nil then equipButton:FindFirstChild("Face") else nil
	local equipGradient: UIGradient? = nil
	local equipDesignColor = if equipFace ~= nil and equipFace:IsA("GuiObject") then equipFace.BackgroundColor3 else INK
	if equipFace ~= nil then
		local g = Instance.new("UIGradient")
		g.Name = "StateGradient"
		g.Rotation = 90
		g.Enabled = false
		g.Parent = equipFace
		equipGradient = g
	end
	local equipKind = "Equipped"
	local equipHolder = if equipButton ~= nil then wrap(equipButton) else nil
	local passiveTiles: { GuiButton } = {}
	local passiveHolders: { Frame } = {}
	for k = 1, 3 do
		local tile = find(passivesFrame, "Passive" .. k)
		if tile ~= nil and tile:IsA("GuiButton") then
			passiveTiles[k] = tile
		end
	end
	for k, tile in passiveTiles do
		passiveHolders[k] = wrap(tile)
	end

	local skinsFrame = find(gui, "Screen.Skins")
	local strip = find(skinsFrame, "Strip")
	local skinProto = if strip ~= nil then strip:FindFirstChild("Skin1") else nil
	local skinBox: { Position: UDim2, Size: UDim2 }? = nil
	if skinProto ~= nil and skinProto:IsA("GuiObject") then
		skinBox = { Position = skinProto.Position, Size = skinProto.Size }
		skinProto.Parent = nil
	end
	type SkinParts = { Holder: Frame, Button: GuiButton, SkinId: string, Connection: any? }
	local skinTiles: { SkinParts } = {}
	local prevButton = find(skinsFrame, "PrevBtn")
	local nextButton = find(skinsFrame, "NextBtn")

	local counters: { [string]: Instance } = {}
	for _, name in { "Gems", "Coins" } do
		local counter = find(gui, "Screen.Currency." .. name .. ".Counter")
		if counter ~= nil then
			counters[name] = counter
		end
	end
	local back = find(gui, "Screen.BackBtn")

	local self = {} :: Binder
	self.Gui = gui
	self.Preview = preview

	---------------------------------------------------------------------------------------------------------------
	-- Helpers on the view
	---------------------------------------------------------------------------------------------------------------
	local function data(): any
		local v = view
		return if v ~= nil then v.Data else { Owned = {}, Coins = 0, Loadouts = {}, Selected = 1 }
	end
	local function loadout(): any
		local v = view
		return if v ~= nil then v.Loadout else LoadoutRules.Default
	end
	local function currentItem(): string?
		return selected[category]
	end
	local function skinOf(id: string): string
		local chosen = previewSkin[id]
		if chosen ~= nil then
			return chosen
		end
		local slot = WeaponsModel.slotOf(id, ctx)
		local l = loadout()
		if slot ~= nil and slot ~= "Special" and l[slot] == id and type(l.Skins) == "table" then
			return l.Skins[slot] or WeaponsModel.DefaultSkin
		end
		return WeaponsModel.DefaultSkin
	end
	local function lookColor(skinId: string): Color3
		local looks = ReplicatedStorage:FindFirstChild("WeaponSkins")
		local look = if looks ~= nil then looks:FindFirstChild(skinId) else nil
		local part = if look ~= nil then (look:FindFirstChild("Ivory") or look:FindFirstChild("Dark")) else nil
		local color = if part ~= nil then part:GetAttribute("Color") else nil
		return if typeof(color) == "Color3" then color else WHITE
	end
	local function rarityColor(rarity: string?): Color3
		local module = ctx.Rarity
		if rarity ~= nil and type(module) == "table" and type(module.get) == "function" then
			local tier = module.get(rarity)
			if type(tier) == "table" and typeof(tier.Color) == "Color3" then
				return tier.Color
			end
		end
		return Color3.fromRGB(70, 60, 120)
	end
	local function stars(rarity: string?): number
		local module = ctx.Rarity
		if rarity ~= nil and type(module) == "table" and type(module.get) == "function" then
			local tier = module.get(rarity)
			if type(tier) == "table" and type(tier.Stars) == "number" then
				return tier.Stars
			end
		end
		return 0
	end
	local function setChip(chip: Instance?, kind: string, text: string)
		if chip == nil then
			return
		end
		local g = gradientOf(chip)
		if g ~= nil and CHIP_LOOKS[kind] ~= nil then
			g.Color = CHIP_LOOKS[kind]
		end
		local value = chip:FindFirstChild("Value")
		setText(value, text)
		Common.setLabelColor(value, if kind == "Equipped" then LIME else WHITE)
		local coin = chip:FindFirstChild("Coin")
		if coin ~= nil and coin:IsA("GuiObject") then
			coin.Visible = kind == "Price" or kind == "Poor"
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Tabs, pips
	---------------------------------------------------------------------------------------------------------------
	local function paintTabs()
		local d, l = data(), loadout()
		for name, b in tabs do
			local face = b:FindFirstChild("Face")
			local isSel = name == category
			local look = normalLook[name]
			if face ~= nil and look ~= nil then
				local g = gradientOf(face)
				if g ~= nil then
					g.Color = if isSel and selectedGradient ~= nil then selectedGradient else look.Gradient
				end
				for _, s in look.Shadows do
					s.Enabled = not isSel
				end
				for _, s in look.SelShadows or {} do
					s.Enabled = isSel
				end
				local splat = face:FindFirstChild("SelSplatter")
				if splat ~= nil and splat:IsA("GuiObject") then
					splat.Visible = isSel
				end
			end
			local have, total = WeaponsModel.count(name, d, ctx)
			setText(find(b, "Count.Value"), string.format("%d/%d", have, total))
			local badge = b:FindFirstChild("Badge")
			if badge ~= nil and badge:IsA("GuiObject") then
				badge.Visible = WeaponsModel.alert(name, d, ctx)
			end
			local icon = b:FindFirstChild("Icon")
			if icon ~= nil and icon:IsA("GuiObject") then
				local field = if name == "Abilities" then "Special" else name
				local id = l[field]
				if name == "Abilities" then
					local existing = icon:FindFirstChild(WeaponModels.IconName)
					if existing ~= nil then
						existing:Destroy()
					end
					local img = icon:FindFirstChild("AbilityArt") :: ImageLabel?
					if img == nil then
						local made = Instance.new("ImageLabel")
						made.Name = "AbilityArt"
						made.BackgroundTransparency = 1
						made.Size = UDim2.fromScale(1, 1)
						made.ScaleType = Enum.ScaleType.Fit
						made.ZIndex = icon.ZIndex + 1
						made.Parent = icon
						img = made
					end
					(img :: ImageLabel).Image = artOf(ABILITY_ART[id or ""] or "potion")
				elseif type(id) == "string" then
					local skins = l.Skins
					WeaponModels.icon(icon, id, if type(skins) == "table" then skins[name] else nil, -6)
				end
			end
		end
	end
	local function paintPips()
		local d = data()
		for i, pip in pips do
			local g = gradientOf(pip)
			if g ~= nil then
				g.Color = if i == d.Selected then CHIP_LOOKS.Kills elseif pipNormal ~= nil then pipNormal else g.Color
			end
		end
		if usedIn ~= nil then
			local id = currentItem()
			for i = 1, 4 do
				local pip = usedIn:FindFirstChild("Pip" .. i)
				local g = if pip ~= nil then gradientOf(pip) else nil
				if g ~= nil then
					local l = d.Loadouts[i]
					local on = l ~= nil and id ~= nil and l.Special == id
					g.Color = if on then CHIP_LOOKS.Kills elseif pipNormal ~= nil then pipNormal else g.Color
				end
			end
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- The list
	---------------------------------------------------------------------------------------------------------------
	local select: (id: string, mode: string?) -> ()
	local function paintRow(parts: RowParts)
		local id = parts.Id
		local d, l = data(), loadout()
		local row = WeaponsModel.row(id, d, l, ctx)
		local b = parts.Button
		setText(b:FindFirstChild("WeaponName"), row.Name)
		setText(b:FindFirstChild("Sub"), row.Sub)
		local chip = b:FindFirstChild("Chip")
		setChip(chip, row.Chip.Kind, if row.Chip.Kind == "Kills" then row.Chip.Text .. " KILLS" else row.Chip.Text)
		local lockImage = b:FindFirstChild("Lock")
		if lockImage ~= nil and lockImage:IsA("GuiObject") then
			lockImage.Visible = row.Locked and row.Kind == "Weapon"
		end
		local check = b:FindFirstChild("Check")
		if check ~= nil and check:IsA("GuiObject") then
			check.Visible = row.Equipped
		end
		local badge = b:FindFirstChild("Badge")
		if badge ~= nil and badge:IsA("GuiObject") then
			badge.Visible = row.Badge
		end
		local isSel = id == currentItem()
		local glow = b:FindFirstChild("Glow")
		if glow ~= nil then
			(glow :: any).Enabled = isSel
		end
		local stroke = b:FindFirstChildOfClass("UIStroke")
		if stroke ~= nil then
			stroke.Color = if isSel then LIME else INK
		end
		local render = b:FindFirstChild("Render")
		if render ~= nil and render:IsA("GuiObject") then
			if row.Kind == "Weapon" then
				local skin = if row.Owned then skinOf(id) else nil
				local viewport = WeaponModels.icon(render, id, skin, -6)
				if viewport ~= nil then
					viewport.ImageColor3 = if row.Owned then WHITE else SILHOUETTE
				end
				local abilityArt = render:FindFirstChild("AbilityArt")
				if abilityArt ~= nil then
					abilityArt:Destroy()
				end
			else
				local img = render:FindFirstChild("AbilityArt") :: ImageLabel?
				if img == nil then
					local made = Instance.new("ImageLabel")
					made.Name = "AbilityArt"
					made.BackgroundTransparency = 1
					made.AnchorPoint = Vector2.new(0.5, 0.5)
					made.Position = UDim2.fromScale(0.5, 0.5)
					made.Size = UDim2.fromScale(0.62, 1)
					made.ScaleType = Enum.ScaleType.Fit
					made.ZIndex = render.ZIndex + 1
					made.Parent = render
					img = made
				end
				(img :: ImageLabel).Image = artOf(ABILITY_ART[id] or "potion");
				(img :: ImageLabel).ImageColor3 = if row.Kind == "Soon" then Color3.fromRGB(90, 84, 120) else WHITE
			end
		end
	end
	local rowsOrder = ""
	local function buildRows(animate: boolean)
		-- (review) the pad's selection survives the rebuild; the old rows' connections go with them
		local selectedObject = GuiService.SelectedObject
		local wasSelected: string? = nil
		for _, parts in rows do
			if parts.Button == selectedObject then
				wasSelected = parts.Id
			end
			if parts.Connection ~= nil then
				parts.Connection:Disconnect()
			end
			parts.Holder:Destroy()
		end
		table.clear(rows)
		if rowProto == nil or list == nil or rowBox == nil then
			return
		end
		local ids = WeaponsModel.items(category, data(), ctx)
		rowsOrder = table.concat(ids, ",")
		for index, id in ids do
			local b = (rowProto :: Instance):Clone() :: GuiButton
			b.Name = "Row" .. index
			b:SetAttribute(Common.RuntimeAttribute, true)
			b:SetAttribute("ItemId", id)
			b.Position = UDim2.new(rowBox.Position.X, UDim.new(rowBox.Position.Y.Scale + (index - 1) * 0.2194, 0))
			b.Size = rowBox.Size
			b.Parent = list
			local holder = wrap(b)
			local parts: RowParts = { Holder = holder, Button = b, Id = id }
			table.insert(rows, parts)
			local handle = UiFx.Button(b)
			parts.Connection = handle.Activated:Connect(function()
				if WeaponsModel.isSoon(id) then
					actions.Soon(b, "New abilities")
				end
				if currentItem() ~= id then
					select(id)
				end
			end)
			paintRow(parts)
			if animate then
				land(holder, "Dot", 0.04 * (index - 1), 1, nil, 2)
			end
		end
		local have, total = WeaponsModel.count(category, data(), ctx)
		setText(listHeading, string.format("%s %d/%d", string.upper(category), have, total))
		UiFx.LinkSelection((function()
			local buttons = {}
			for _, parts in rows do
				table.insert(buttons, parts.Button)
			end
			return buttons
		end)() :: any, "Vertical", false)
		if selectedObject ~= nil and selectedObject.Parent == nil and #rows > 0 then
			local again = rows[1].Button
			for _, parts in rows do
				if parts.Id == wasSelected then
					again = parts.Button
				end
			end
			GuiService.SelectedObject = again
		end
	end
	local function paintRows()
		for _, parts in rows do
			paintRow(parts)
		end
		local have, total = WeaponsModel.count(category, data(), ctx)
		setText(listHeading, string.format("%s %d/%d", string.upper(category), have, total))
	end

	---------------------------------------------------------------------------------------------------------------
	-- The stage
	---------------------------------------------------------------------------------------------------------------
	local function paintLock(id: string?)
		local locked = id ~= nil and not WeaponsModel.isSoon(id) and not WeaponsModel.owns(id, data(), ctx)
		if lock ~= nil then
			local wasVisible = lock.Visible
			lock.Visible = locked
			if locked then
				setText(find(lock, "Tag.Price"), WeaponsModel.formatCoins(WeaponsModel.price(id :: string, ctx)))
				if not wasVisible then
					land(lock, "Splat", 0.3, -1, nil, 1.5)
				end
			end
		end
		if preview ~= nil then
			preview.Viewport.ImageColor3 = if locked then SILHOUETTE else WHITE
		end
	end
	local function paintRibbon(id: string?)
		if ribbon == nil then
			return
		end
		local skinId = if id ~= nil then skinOf(id) else WeaponsModel.DefaultSkin
		local skins = ctx.Skins
		local skin = if skinId ~= WeaponsModel.DefaultSkin and type(skins) == "table" then skins[skinId] else nil
		if skin == nil then
			ribbon.Visible = false
			return
		end
		local d = data()
		local owned = d.Owned[id :: string] ~= nil and d.Owned[id :: string][skinId] == true
		ribbon.BackgroundColor3 = rarityColor(skin.Rarity)
		setText(ribbon:FindFirstChild("Title"), (if owned then "" else "PREVIEW · ") .. string.upper(skin.DisplayName or skinId) .. "  " .. string.rep("★", stars(skin.Rarity)))
		local was = ribbon.Visible
		ribbon.Visible = true
		if not was then
			land(ribbon, "Stamp", 0, 1, 1.4, 2)
		end
	end
	local function showModel(id: string?, mode: string)
		local isAbility = id ~= nil and (WeaponsModel.isSoon(id) or WeaponsModel.slotOf(id, ctx) == "Special")
		if hint ~= nil and hint:IsA("GuiObject") then
			hint.Visible = id ~= nil and not isAbility -- nothing to spin under an ability's emblem
		end
		if emblem ~= nil then
			emblem.Visible = isAbility
			if isAbility then
				setText(emblem:FindFirstChild("Question"), "?")
				local q = emblem:FindFirstChild("Question")
				if q ~= nil and q:IsA("GuiObject") then
					q.Visible = WeaponsModel.isSoon(id :: string)
				end
				local a = emblem:FindFirstChild("Art")
				if a ~= nil and a:IsA("ImageLabel") then
					a.Image = artOf(ABILITY_ART[id :: string] or "potion")
					a.ImageColor3 = if WeaponsModel.isSoon(id :: string) then Color3.fromRGB(70, 64, 100) else WHITE
				end
				land(emblem, "Splat", 0, 1, nil, 1.5)
				splash(emblem, LIME, 10)
			end
		end
		local target = preview
		if target == nil then
			return
		end
		if isAbility or id == nil then
			target:SetItem(nil, nil)
			dive = nil
			return
		end
		local skin = skinOf(id)
		local locked = not WeaponsModel.owns(id, data(), ctx)
		if mode == "none" or reduced or shownItem == nil then
			target:SetItem(id, if skin == WeaponsModel.DefaultSkin then nil else skin)
			dive = { Phase = "Surface", Start = now, Item = nil, Skin = nil, Locked = locked }
			if mode == "none" then
				dive = nil
			end
		else
			dive = { Phase = "Dive", Start = now, Item = id, Skin = skin, Locked = locked }
			if puddle ~= nil then
				splash(puddle, LIME, 8, puddle.AbsoluteSize.X * 0.3)
			end
		end
		shownItem = id
	end
	local function stepStage()
		local area = previewArea
		local target = preview
		if area == nil or target == nil then
			return
		end
		local d = dive
		local k = area.AbsoluteSize.Y
		if d ~= nil then
			local t = now - d.Start
			if d.Phase == "Dive" then
				local u = math.clamp(t / 0.22, 0, 1)
				area.Position = previewBase + UDim2.fromOffset(0, k * 0.28 * u * u)
				target.Viewport.ImageTransparency = u * u
				if u >= 1 then
					target:SetItem(d.Item, if d.Skin == WeaponsModel.DefaultSkin then nil else d.Skin)
					target.Viewport.ImageColor3 = if d.Locked then SILHOUETTE else WHITE
					dive = { Phase = "Surface", Start = now, Item = nil, Skin = nil, Locked = d.Locked }
					target:Grab()
					target:Drag(-70, 0, 0.05)
					target:Release()
				end
			else
				local u = math.clamp(t / 0.62, 0, 1)
				local back = 1 + 2.4 * (u - 1) ^ 3 + 1.4 * (u - 1) ^ 2
				area.Position = previewBase + UDim2.fromOffset(0, k * 0.34 * (1 - back))
				target.Viewport.ImageTransparency = math.max(0, 1 - u * 3)
				if not d.Splashed and puddle ~= nil then
					d.Splashed = true
					splash(puddle, LIME, 12, puddle.AbsoluteSize.X * 0.35)
					if ripple ~= nil then
						ripple.Size = UDim2.fromScale(0.37, 0.35)
					end
				end
				if u >= 1 then
					area.Position = previewBase
					target.Viewport.ImageTransparency = 0
					dive = nil
				end
			end
		end
		local f = flood
		if f ~= nil and f.Item ~= nil and f.Item ~= currentItem() then
			flood = nil -- (review) another gun is shown now: its own colour stays
			f = nil
		end
		if f ~= nil then
			local u = math.clamp((now - f.Start) / 0.7, 0, 1)
			target.Viewport.ImageColor3 = SILHOUETTE:Lerp(WHITE, u)
			if u >= 1 then
				flood = nil
			end
		end
		-- the puddle's ripple: every 2.6 s a white ring spreads and fades
		if ripple ~= nil then
			local u = ((now % 2.6) / 1.6)
			local stroke = ripple:FindFirstChildOfClass("UIStroke")
			if u <= 1 then
				ripple.Size = UDim2.fromScale(0.37 * (1 + u * 1.6), 0.35 * (1 + u * 1.6))
				if stroke ~= nil then
					stroke.Transparency = 0.45 + 0.55 * u
				end
			elseif stroke ~= nil then
				stroke.Transparency = 1
			end
		end
		if hint ~= nil and not hintGone and target:GetState().Dragging then
			hintGone = true
			UiFx.Tween(hint, 0.4, { TextTransparency = 1 })
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- The card
	---------------------------------------------------------------------------------------------------------------
	local shownKills = 0
	local killsFrom, killsTo, killsStart = 0, 0, -1
	local function focusPassive(id: string, tier: number)
		focusTier = tier
		local tiles = WeaponsModel.passives(id, data(), ctx)
		local tile = tiles[tier]
		if tile == nil or passivesFrame == nil then
			return
		end
		local passive = tile.Passive
		setText(passivesFrame:FindFirstChild("Name"), string.upper(passive.Name) .. " - " .. passive.Text)
		local detail: string
		if not WeaponsModel.owns(id, data(), ctx) then
			detail = string.format("Buy the gun, then get %d kills with it", tile.Need)
		elseif not tile.Unlocked then
			detail = string.format("Unlocks at %d kills - %d to go", tile.Need, tile.Need - WeaponsModel.kills(data(), id))
		else
			detail = passive.Detail .. (if ctx.Passives.EffectsEnabled then "" else "  (switches on soon)")
		end
		setText(passivesFrame:FindFirstChild("Detail"), detail)
		for k, t in passiveTiles do
			local orb = t:FindFirstChild("Orb")
			local stroke = if orb ~= nil then orb:FindFirstChildOfClass("UIStroke") else nil
			if stroke ~= nil then
				stroke.Color = if k == tier then WHITE else INK
			end
		end
		if tile.New and gui.Enabled then -- (review) a hidden refresh never marks it seen
			actions.MarkSeen({ "Passive:" .. id .. "." .. passive.Id })
		end
	end
	local function paintPassives(id: string, animate: boolean)
		if passivesFrame == nil then
			return
		end
		local d = data()
		local tiles = WeaponsModel.passives(id, d, ctx)
		local on = WeaponsModel.equippedPassives(id, d)
		setText(passivesFrame:FindFirstChild("Slots"), string.format("%d/%d equipped", #on, ctx.Passives.Slots))
		for k, t in passiveTiles do
			local tile = tiles[k]
			if tile == nil then
				t.Visible = false
				continue
			end
			t.Visible = true
			local icon = t:FindFirstChild("Icon")
			if icon ~= nil and icon:IsA("ImageLabel") then
				icon.Image = artOf(tile.Passive.Icon)
			end
			local shade = t:FindFirstChild("Shade")
			if shade ~= nil and shade:IsA("GuiObject") then
				shade.Visible = not tile.Unlocked
			end
			local progress = t:FindFirstChild("Progress")
			if progress ~= nil and progress:IsA("GuiObject") then
				progress.Visible = not tile.Unlocked
				setText(progress, string.format("%d/%d", tile.Have, tile.Need))
			end
			local lockImage = t:FindFirstChild("Lock")
			if lockImage ~= nil and lockImage:IsA("GuiObject") then
				lockImage.Visible = not tile.Unlocked
			end
			local ring = t:FindFirstChild("Ring")
			if ring ~= nil and ring:IsA("GuiObject") then
				ring.Visible = tile.Equipped
			end
			local check = t:FindFirstChild("Check")
			if check ~= nil and check:IsA("GuiObject") then
				check.Visible = tile.Equipped
			end
			local newBadge = t:FindFirstChild("New")
			if newBadge ~= nil and newBadge:IsA("GuiObject") then
				newBadge.Visible = tile.New
			end
			if animate then
				land(passiveHolders[k], "Dot", 0.1 + 0.06 * (k - 1), 1, nil, 2)
			end
		end
		local first = focusTier
		if first == nil then
			first = 1
			for k, tile in tiles do
				if tile.Equipped then
					first = k
					break
				end
			end
		end
		focusPassive(id, first)
	end
	local barTweens: { Tween } = {}
	local masteryTween: Tween? = nil -- its own: paintStats (called after it) cancels barTweens
	local function paintStats(id: string, animate: boolean)
		if statsFrame == nil then
			return
		end
		for _, t in barTweens do
			t:Cancel()
		end
		table.clear(barTweens)
		local isAbility = WeaponsModel.isSoon(id) or WeaponsModel.slotOf(id, ctx) == "Special"
		local rows: { { [string]: any } }
		local extraText = ""
		if isAbility then
			local abilityRows, text = WeaponsModel.abilityRows(id, ctx)
			rows = abilityRows
			setText(description, text)
		else
			local stats = WeaponsModel.stats(id, ctx, WeaponsModel.equippedPassives(id, data()))
			rows = stats.Rows
			extraText = stats.Extra
		end
		for i = 1, 5 do
			local s = statsFrame:FindFirstChild("Stat" .. i)
			if s == nil then
				continue
			end
			local row = rows[i]
			s.Visible = row ~= nil
			if row == nil then
				continue
			end
			setText(s:FindFirstChild("Label"), row.Label)
			local value = s:FindFirstChild("Value")
			local mode = s:FindFirstChild("Mode")
			local isMode = row.Mode == true
			if mode ~= nil then
				mode.Visible = isMode
			end
			if value ~= nil then
				value.Visible = not isMode or mode == nil
				if isMode and mode ~= nil then
					setText(mode:FindFirstChild("Text"), row.Value)
				else
					setText(value, row.Value)
				end
				if animate then
					land(value, "Stamp", 0.15 + 0.05 * (i - 1), 1, 1.3, 2.5)
				end
			end
			local track = s:FindFirstChild("Track")
			local note = s:FindFirstChild("Note")
			local hasBar = not isAbility and row.Fraction ~= nil and (row.Note == nil or row.Note == "")
			if track ~= nil then
				track.Visible = hasBar
				local fill = track:FindFirstChild("Fill")
				if fill ~= nil and hasBar then
					local goal = UDim2.fromScale(math.max(0.02, row.Fraction or 0), 1)
					if animate and not reduced then
						fill.Size = UDim2.fromScale(0.02, 1)
						local tw = TweenService:Create(fill, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.12 + 0.04 * (i - 1)), { Size = goal })
						tw:Play()
						table.insert(barTweens, tw)
					else
						fill.Size = goal
					end
				end
			end
			if note ~= nil then
				note.Visible = not isAbility and type(row.Note) == "string" and row.Note ~= ""
				setText(note, row.Note or "")
			end
			local delta = s:FindFirstChild("Delta")
			if delta ~= nil then
				delta.Visible = row.Delta ~= nil
				if row.Delta ~= nil then
					setText(delta:FindFirstChild("Value"), row.Delta)
				end
			end
		end
		setText(extra, extraText)
	end
	local function paintButton(id: string)
		if equipButton == nil then
			return
		end
		local v = view
		local state = WeaponsModel.button(id, {
			Data = data(),
			Loadout = loadout(),
			Purchase = if v ~= nil then v.Purchase else ShopModel.idle(),
			Skin = skinOf(id),
		}, ctx)
		equipKind = state.Kind
		local face = equipFace
		local title = if face ~= nil then face:FindFirstChild("Title") else nil
		setText(title, state.Text)
		Common.setLabelColor(title, if state.Kind == "Equipped" then LIME elseif state.Kind == "Need" then Color3.fromRGB(255, 179, 179) else WHITE)
		if face ~= nil and face:IsA("GuiObject") then
			local look = BUTTON_LOOKS[state.Kind]
			if equipGradient ~= nil then
				equipGradient.Enabled = look ~= nil
				if look ~= nil then
					equipGradient.Color = look
				end
			end
			face.BackgroundColor3 = if look ~= nil then WHITE else equipDesignColor
			local coin = face:FindFirstChild("Coin")
			if coin ~= nil and coin:IsA("GuiObject") then
				coin.Visible = state.Coin
			end
			local timer = face:FindFirstChild("Timer")
			if timer ~= nil and timer:IsA("GuiObject") then
				timer.Visible = state.Kind == "Confirm"
			end
		end
		UiFx.Button(equipButton, { Sound = if state.Kind == "Equipped" then false else UiFx.Sounds.Confirm })
	end
	local function paintCard(id: string, animate: boolean)
		local d = data()
		local isAbility = WeaponsModel.isSoon(id) or WeaponsModel.slotOf(id, ctx) == "Special"
		local name = if WeaponsModel.isSoon(id) then "COMING SOON" else string.upper(WeaponsModel.name(id, ctx))
		setText(titleLabel, name)
		if animate then
			land(titleLabel, "Stamp", 0, 1, 1.3, 2.2)
		end
		setChip(classChip, "Soon", string.upper(WeaponsModel.Classes[id] or (if isAbility then "Ability" else "Weapon")))
		if classChip ~= nil then
			local g = gradientOf(classChip)
			if g ~= nil then
				g.Color = seq({ { 0, 60, 52, 102 }, { 1, 35, 28, 68 } })
			end
		end
		if killsChip ~= nil then
			killsChip.Visible = not WeaponsModel.isSoon(id)
			local count = WeaponsModel.kills(d, id)
			if animate and count > 0 and not reduced then
				killsFrom, killsTo, killsStart = 0, count, now
				shownKills = 0
			else
				killsFrom, killsTo, killsStart = count, count, -1
				setText(killsChip:FindFirstChild("Value"), WeaponsModel.formatCoins(count) .. " KILLS")
			end
			if animate then
				land(killsChip, "Dot", 0.08, 1, nil, 2)
			end
		end
		if mastery ~= nil then
			mastery.Visible = not isAbility
			if not isAbility then
				local owned = WeaponsModel.owns(id, d, ctx)
				local m = WeaponsModel.mastery(WeaponsModel.kills(d, id), owned, ctx.Passives.Unlocks)
				setText(mastery:FindFirstChild("Value"), m.Text)
				local fill = find(mastery, "Track.Fill")
				if fill ~= nil then
					local goal = UDim2.fromScale(math.max(0.001, m.Fraction), 1)
					if masteryTween ~= nil then
						masteryTween:Cancel()
						masteryTween = nil
					end
					if animate and not reduced then
						fill.Size = UDim2.fromScale(0.001, 1)
						masteryTween = tween(fill, 0.7, { Size = goal }, Enum.EasingStyle.Cubic)
					else
						fill.Size = goal
					end
				end
				for k = 1, 3 do
					local node = mastery:FindFirstChild("Node" .. k)
					if node ~= nil and node:IsA("GuiObject") then
						node.BackgroundColor3 = if m.Nodes[k] then LIME else Color3.fromRGB(46, 39, 82)
					end
				end
			end
		end
		if passivesFrame ~= nil then
			passivesFrame.Visible = not isAbility
		end
		if extra ~= nil then
			extra.Visible = not isAbility
		end
		if description ~= nil then
			description.Visible = isAbility
		end
		if usedIn ~= nil then
			usedIn.Visible = isAbility and not WeaponsModel.isSoon(id)
		end
		paintStats(id, animate)
		if not isAbility then
			paintPassives(id, animate)
		end
		paintButton(id)
		if animate then
			land(equipHolder, "Stamp", 0.3, 1, 1.25, 2)
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Skins tray
	---------------------------------------------------------------------------------------------------------------
	local paintSkins: (animate: boolean) -> ()
	local traySignature = ""
	local trayDirty = false -- (review) a hidden Refresh leaves the tray for the next frame on screen
	local function previewSkinChange(id: string, skinId: string)
		previewSkin[id] = skinId
		local area = previewArea
		if area ~= nil then
			burst(pointOf(area), 460, if skinId == WeaponsModel.DefaultSkin then Color3.fromRGB(233, 229, 255) else lookColor(skinId))
			splash(area, lookColor(skinId), 10, area.AbsoluteSize.X * 0.22)
		end
		task.delay(0.12, function()
			if currentItem() == id and preview ~= nil then
				preview:SetItem(id, if skinId == WeaponsModel.DefaultSkin then nil else skinId)
			end
		end)
		paintRibbon(id)
		paintButton(id)
		paintSkins(false)
	end
	paintSkins = function(animate: boolean)
		trayDirty = false
		local id = currentItem()
		local empty = find(skinsFrame, "Empty")
		local isAbility = id == nil or WeaponsModel.isSoon(id) or WeaponsModel.slotOf(id, ctx) == "Special"
		local list = if isAbility then {} else WeaponsModel.skins(id :: string, data(), ctx)
		-- (review) nothing the tray shows changed: keep the tiles (no model clones, no blink, the pad keeps its tile)
		local signature = { "i=" .. (id or ""), "p=" .. tostring(skinPage), "s=" .. (if isAbility then "" else skinOf(id :: string)) }
		local l0 = loadout()
		if type(l0.Skins) == "table" then
			for slotName, skinId in l0.Skins do
				table.insert(signature, tostring(slotName) .. "=" .. tostring(skinId))
			end
			table.sort(signature)
		end
		for _, s in list do
			table.insert(signature, s.SkinId .. (if s.Owned then "+" else "-") .. (if s.New then "N" else ""))
		end
		local key = table.concat(signature, "|")
		if not animate and key == traySignature then
			return
		end
		traySignature = key
		local selectedObject = GuiService.SelectedObject
		local wasSelected: string? = nil
		for _, parts in skinTiles do
			if parts.Button == selectedObject then
				wasSelected = parts.SkinId
			end
			if parts.Connection ~= nil then
				parts.Connection:Disconnect()
			end
			parts.Holder:Destroy()
		end
		table.clear(skinTiles)
		local ownedCount = 0
		for _, s in list do
			if s.Owned then
				ownedCount += 1
			end
		end
		setText(find(skinsFrame, "Count"), if isAbility then "" else string.format("%d/%d", ownedCount, #list))
		if empty ~= nil then
			if isAbility then
				setText(empty, "Abilities don't have skins. Kill effects and icons come later.")
			elseif #list <= 1 then
				setText(empty, string.format("No skins for the %s yet: they'll show up here.", WeaponsModel.name(id :: string, ctx)))
			else
				setText(empty, "")
			end
		end
		local pages = math.max(1, math.ceil(#list / WeaponsScreen.SkinsPerPage))
		skinPage = math.clamp(skinPage, 0, pages - 1)
		if prevButton ~= nil then
			prevButton.Visible = skinPage > 0
		end
		if nextButton ~= nil then
			nextButton.Visible = skinPage < pages - 1
		end
		if isAbility or #list <= 1 or skinProto == nil or strip == nil or skinBox == nil then
			return
		end
		local d = data()
		local first = skinPage * WeaponsScreen.SkinsPerPage
		local shownSkin = skinOf(id :: string)
		local slot = WeaponsModel.slotOf(id :: string, ctx)
		local l = loadout()
		local equippedSkin = if slot ~= nil and l[slot] == id and type(l.Skins) == "table" then (l.Skins[slot] or WeaponsModel.DefaultSkin) else nil
		for index = first + 1, math.min(#list, first + WeaponsScreen.SkinsPerPage) do
			local s = list[index]
			local b = (skinProto :: Instance):Clone() :: GuiButton
			b.Name = "Skin" .. index
			b:SetAttribute(Common.RuntimeAttribute, true)
			b:SetAttribute("SkinId", s.SkinId)
			local column = index - first - 1
			b.Position = UDim2.new(UDim.new(skinBox.Position.X.Scale + column * (98 / 588), 0), skinBox.Position.Y)
			b.Size = skinBox.Size
			b.Parent = strip
			local holder = wrap(b)
			local tileParts: SkinParts = { Holder = holder, Button = b, SkinId = s.SkinId }
			table.insert(skinTiles, tileParts)
			local tile = b:FindFirstChild("Tile")
			if tile ~= nil then
				local g = gradientOf(tile)
				local c = if s.Rarity ~= nil then rarityColor(s.Rarity) else Color3.fromRGB(70, 60, 120)
				if g ~= nil then
					g.Color = ColorSequence.new(c, c:Lerp(INK, 0.45))
				end
				local render = tile:FindFirstChild("Render")
				if render ~= nil and render:IsA("GuiObject") then
					local viewport = WeaponModels.icon(render, id, if s.SkinId == WeaponsModel.DefaultSkin then nil else s.SkinId, -6)
					if viewport ~= nil then
						viewport.ImageColor3 = if s.Owned then WHITE else Color3.fromRGB(140, 140, 150)
					end
				end
			end
			setText(b:FindFirstChild("SkinName"), s.Name)
			setText(b:FindFirstChild("Stars"), string.rep("★", stars(s.Rarity)))
			local lockImage = b:FindFirstChild("Lock")
			if lockImage ~= nil and lockImage:IsA("GuiObject") then
				lockImage.Visible = not s.Owned
			end
			local check = b:FindFirstChild("Check")
			if check ~= nil and check:IsA("GuiObject") then
				check.Visible = s.Owned and equippedSkin == s.SkinId
			end
			local newBadge = b:FindFirstChild("New")
			if newBadge ~= nil and newBadge:IsA("GuiObject") then
				newBadge.Visible = s.New == true
			end
			local sel = b:FindFirstChild("Selected")
			if sel ~= nil and sel:IsA("GuiObject") then
				sel.Visible = s.SkinId == shownSkin
			end
			local handle = UiFx.Button(b, { HoverScale = 1.06 })
			tileParts.Connection = handle.Activated:Connect(function()
				if s.New then
					actions.MarkSeen({ "Skin:" .. s.SkinId })
				end
				if skinOf(id :: string) ~= s.SkinId then
					previewSkinChange(id :: string, s.SkinId)
				end
			end)
			if animate then
				land(holder, "Dot", 0.2 + 0.03 * column, 1, nil, 2)
			end
		end
		if wasSelected ~= nil and #skinTiles > 0 then
			local again = skinTiles[1].Button
			for _, parts in skinTiles do
				if parts.SkinId == wasSelected then
					again = parts.Button
				end
			end
			GuiService.SelectedObject = again
		end
		local _ = d
	end

	---------------------------------------------------------------------------------------------------------------
	-- Selection
	---------------------------------------------------------------------------------------------------------------
	select = function(id: string, mode: string?)
		selected[category] = id
		focusTier = nil
		skinPage = 0
		local animate = mode ~= "none"
		for _, parts in rows do
			paintRow(parts)
			if parts.Id == id and animate then
				punch(parts.Holder, 1.06, 4)
			end
		end
		showModel(id, mode or "swap")
		paintLock(id)
		paintRibbon(id)
		paintCard(id, animate)
		paintSkins(animate)
		paintPips()
	end

	function self.Select(_self: Binder, itemId: string, skinId: string?)
		for name in WeaponsScreen.Tabs do
			if table.find(WeaponsModel.items(name, data(), ctx), itemId) ~= nil then
				category = name
			end
		end
		if skinId ~= nil then
			previewSkin[itemId] = skinId
		end
		paintTabs()
		buildRows(false)
		select(itemId)
	end

	function self.SetCategory(_self: Binder, name: string)
		if tabs[name] == nil or name == category then
			return
		end
		category = name
		local tab = tabHolders[name]
		if tab ~= nil then
			burst(pointOf(tab), 160, LIME)
			splash(tab, LIME, 6)
		end
		paintTabs()
		buildRows(true)
		local id = selected[name]
		if id == nil then
			local l = loadout()
			local field = if name == "Abilities" then "Special" else name
			id = l[field] or WeaponsModel.items(name, data(), ctx)[1]
		end
		if id ~= nil then
			select(id)
		end
	end

	function self.CycleTab(_self: Binder, direction: number)
		local order = WeaponsModel.Categories
		local at = table.find(order, category) or 1
		local nextAt = ((at - 1 + direction) % #order) + 1
		UiFx.PlaySound(UiFx.Sounds.Click)
		self:SetCategory(order[nextAt])
	end

	function self.GetSelection(_self: Binder): (string?, string?)
		local id = currentItem()
		return id, if id ~= nil then skinOf(id) else nil
	end

	---------------------------------------------------------------------------------------------------------------
	-- Buttons
	---------------------------------------------------------------------------------------------------------------
	for name, b in tabs do
		local handle = UiFx.Button(b)
		table.insert(connections, handle.Activated:Connect(function()
			self:SetCategory(name)
		end))
	end
	-- (review) the controller refuses edits until the profile is loaded (and says so): no celebration then
	local function ready(): boolean
		local source = data().Source
		return source ~= nil and source ~= "None"
	end
	for i, pip in pips do
		local handle = UiFx.Button(pip, { HoverScale = 1.08 })
		table.insert(connections, handle.Activated:Connect(function()
			if data().Selected ~= i then
				actions.SelectLoadout(i)
				if not ready() then
					return
				end
				splash(pip, Color3.fromRGB(47, 212, 245), 6, pip.AbsoluteSize.X)
				for _, holder in tabHolders do
					punch(holder, 1.08, 3)
				end
				self:Notice("Loadout " .. i .. " selected", "Good")
			end
		end))
	end
	for k, tile in passiveTiles do
		local handle = UiFx.Button(tile, { HoverScale = 1.06 })
		table.insert(connections, handle.StateChanged:Connect(function(visual: string)
			local id = currentItem()
			if visual == "Hot" and id ~= nil then
				focusPassive(id, k)
			end
		end))
		table.insert(connections, handle.Activated:Connect(function()
			local id = currentItem()
			if id == nil then
				return
			end
			focusPassive(id, k)
			local tiles = WeaponsModel.passives(id, data(), ctx)
			local passive = tiles[k] and tiles[k].Passive
			if passive == nil then
				return
			end
			local list, reason = WeaponsModel.toggle(id, passive.Id, data(), ctx)
			if list == nil then
				Common.wobble(tile)
				UiFx.PlaySound(UiFx.Sounds.Error)
				if reason == "NotOwned" then
					self:Notice("Buy the gun to start unlocking its passives", nil)
				elseif reason == "Locked" then
					self:Notice(string.format("%d more kills with the %s unlock %s", tiles[k].Need - WeaponsModel.kills(data(), id), WeaponsModel.name(id, ctx), passive.Name), nil)
				else
					self:Notice(string.format("Only %d passives per gun: take one off first", ctx.Passives.Slots), nil)
				end
				return
			end
			local turnedOn = table.find(list, passive.Id) ~= nil
			actions.SetPassives(id, list)
			if not ready() then
				return
			end
			if turnedOn then
				burst(pointOf(tile), 150, TIER_INK[k])
				splash(tile, TIER_INK[k], 7)
				self:Notice(passive.Name .. " on: " .. passive.Detail, "Good")
			end
			punch(passiveHolders[k], 1.18, 3)
		end))
	end
	if equipButton ~= nil then
		local handle = UiFx.Button(equipButton, { Sound = UiFx.Sounds.Confirm })
		table.insert(connections, handle.Activated:Connect(function()
			local id = currentItem()
			if id == nil then
				return
			end
			local kind = equipKind
			if kind == "Equip" then
				local skin = skinOf(id)
				actions.Equip(id, if WeaponsModel.slotOf(id, ctx) == "Special" then nil else skin)
				if not ready() then
					return
				end
				burst(pointOf(equipButton :: GuiObject), 300, LIME)
				splash(equipButton, LIME, 8)
				stampWord("EQUIPPED!", LIME)
				if previewArea ~= nil then
					splash(puddle, LIME, 10)
				end
			elseif kind == "Buy" or kind == "Confirm" then
				actions.Buy({ ItemId = id, SkinId = WeaponsModel.DefaultSkin, Group = "ForSale", Owned = false, Price = WeaponsModel.price(id, ctx) })
				punch(equipHolder, 1.08, 3)
			elseif kind == "Need" then
				Common.wobble(equipButton :: GuiObject)
				UiFx.PlaySound(UiFx.Sounds.Error)
				local coins = find(gui, "Screen.Currency.Coins")
				if coins ~= nil then
					punch(coins, 1.12, 3) -- (review) not the + button: UiFx owns its scale
				end
				self:Notice(string.format("Need %s more coins: win matches and finish quests", WeaponsModel.formatCoins(WeaponsModel.price(id, ctx) - data().Coins)), "Error")
			elseif kind == "Source" then
				Common.wobble(equipButton :: GuiObject)
				local skinId = skinOf(id)
				local source = WeaponsModel.skinSource(skinId, ctx)
				local skins = ctx.Skins
				local skin = if type(skins) == "table" then skins[skinId] else nil
				self:Notice(string.format("%s (%s) drops from the %s", if skin ~= nil then skin.DisplayName else skinId, if skin ~= nil then skin.Rarity or "" else "", source.Name), nil)
			elseif kind == "Bundle" then
				actions.Bundle(id)
			elseif kind == "Soon" then
				actions.Soon(equipButton :: GuiObject, "New abilities")
			elseif kind == "Equipped" then
				punch(equipHolder, 1.05, 3)
			end
		end))
	end
	for _, b in { prevButton, nextButton } do
		if b ~= nil and b:IsA("GuiButton") then
			local handle = UiFx.Button(b)
			table.insert(connections, handle.Activated:Connect(function()
				skinPage += if b == prevButton then -1 else 1
				paintSkins(true)
			end))
		end
	end
	for name, what in { Gems = "Gems", Coins = "Buying coins" } do
		local add = find(gui, "Screen.Currency." .. name .. ".AddBtn")
		if add ~= nil and add:IsA("GuiButton") then
			local handle = UiFx.Button(add)
			table.insert(connections, handle.Activated:Connect(function()
				actions.Soon(add, what)
			end))
		end
	end
	if back ~= nil and back:IsA("GuiButton") then
		local handle = UiFx.Button(back, { Sound = UiFx.Sounds.Back })
		table.insert(connections, handle.Activated:Connect(actions.Back))
	end
	local fit = Common.fitScreenTopbar(gui, {})
	if fit ~= nil then
		table.insert(connections, fit)
	end
	-- gamepad: tabs in a row, pips in a row, the list a column; the card's button and BACK under them
	do
		local tabRow = {}
		for _, name in WeaponsModel.Categories do
			if tabs[name] ~= nil then
				table.insert(tabRow, tabs[name])
			end
		end
		UiFx.LinkSelection(tabRow :: any, "Horizontal", false)
		UiFx.LinkSelection(pips :: any, "Horizontal", false)
		UiFx.LinkSelection(passiveTiles :: any, "Horizontal", false)
	end

	---------------------------------------------------------------------------------------------------------------
	-- Refresh, intro, currency
	---------------------------------------------------------------------------------------------------------------
	function self.Refresh(_self: Binder, newView: View)
		local first = view == nil
		local previousView = view
		view = newView
		local d = newView.Data
		-- a purchase landed while shown: the unlock celebration
		local id = currentItem()
		local justBought = false
		if id ~= nil and not first and gui.Enabled and ownedSeen[id] == false and WeaponsModel.owns(id, d, ctx) and not WeaponsModel.isSoon(id) then
			justBought = true
		end
		for _, name in WeaponsModel.Categories do
			for _, item in WeaponsModel.items(name, d, ctx) do
				ownedSeen[item] = WeaponsModel.owns(item, d, ctx)
			end
		end
		-- (review) the profile arrived after the first Refresh: select from the real loadout, order the rows again
		local loadedBefore = previousView ~= nil and previousView.Data ~= nil and previousView.Data.Source ~= "None"
		local justLoaded = not first and not loadedBefore and d.Source ~= nil and d.Source ~= "None"
		if justLoaded then
			table.clear(selected)
		end
		if first or #rows == 0 or justLoaded then
			local l = newView.Loadout
			for _, name in WeaponsModel.Categories do
				local field = if name == "Abilities" then "Special" else name
				selected[name] = selected[name] or l[field] or WeaponsModel.items(name, d, ctx)[1]
			end
			paintTabs()
			buildRows(false)
			local current = currentItem()
			if current ~= nil then
				select(current, "none")
			end
			return
		end
		paintTabs()
		if table.concat(WeaponsModel.items(category, d, ctx), ",") ~= rowsOrder then
			buildRows(false) -- (review) a purchase moves the gun up among the owned ones
		else
			paintRows()
		end
		paintPips()
		if id ~= nil then
			paintLock(id)
			paintRibbon(id)
			paintCard(id, false)
			if gui.Enabled then
				paintSkins(false)
			else
				trayDirty = true
			end
		end
		if justBought and id ~= nil then
			local area = previewArea
			local coinIcon = find(gui, "Screen.Currency.Coins.Icon")
			if area ~= nil and coinIcon ~= nil then
				flyCoins(pointOf(coinIcon), pointOf(area))
				task.delay(0.6, function()
					burst(pointOf(area), 560, LIME)
					splash(area, LIME, 14, area.AbsoluteSize.X * 0.3)
					splash(area, Color3.fromRGB(125, 243, 255), 8, area.AbsoluteSize.X * 0.25)
					flood = { Start = now, Item = id }
					stampWord("UNLOCKED!", LIME)
					if preview ~= nil then
						preview:Grab()
						preview:Drag(-90, 0, 0.05)
						preview:Release()
					end
					for _, parts in rows do
						if parts.Id == id then
							punch(parts.Holder, 1.1, 2)
						end
					end
					punch(equipHolder, 1.12, 2)
				end)
			end
			if lock ~= nil then
				lock.Visible = false
			end
			if preview ~= nil then
				preview.Viewport.ImageColor3 = SILHOUETTE
			end
		end
		local _ = previousView
	end

	function self.PlayIntro(_self: Binder)
		if trayDirty then
			paintSkins(false)
		end
		if reduced then
			return
		end
		local id = currentItem()
		if id ~= nil then
			paintCard(id, true) -- (review) first: the landings below set the title / passives / button timing
		end
		land(find(gui, "Screen.Heading"), "Splat", 0, -1)
		local i = 0
		for _, name in WeaponsModel.Categories do
			local holder = tabHolders[name]
			if holder ~= nil then
				land(holder, "Dot", 0.15 + math.abs(i - 1.5) * 0.05)
			end
			i += 1
		end
		land(find(gui, "Screen.Arsenal"), "Panel", 0.2, -1, 0.15)
		land(find(gui, "Screen.Card"), "Panel", 0.28, 1, 0.15)
		land(find(gui, "Screen.Currency"), "Panel", 0.5, 1, 0.15)
		land(find(gui, "Screen.Skins"), "Panel", 0.6, 1, 0.15)
		for index, parts in rows do
			land(parts.Holder, "Dot", 0.4 + 0.05 * (index - 1))
		end
		for index, parts in skinTiles do
			land(parts.Holder, "Dot", 0.62 + 0.03 * (index - 1))
		end
		for k, holder in passiveHolders do
			land(holder, "Dot", 0.55 + 0.06 * (k - 1))
		end
		land(titleLabel, "Stamp", 0.45, 1, 1.4)
		land(equipHolder, "Stamp", 0.8, 1, 1.25)
		if id ~= nil then
			shownItem = nil
			task.delay(0.36, function()
				if currentItem() == id then
					showModel(id, "surface")
					if puddle ~= nil then
						burst(pointOf(puddle), 520, LIME)
					end
				end
			end)
		end
	end

	local shownValues: { [string]: number } = {}
	local counting: { [string]: { Value: NumberValue, Tween: Tween?, Connection: RBXScriptConnection } } = {}
	function self.SetCurrency(_self: Binder, coins: number, gems: number?)
		local values: { [string]: number } = { Coins = coins, Gems = gems or 0 }
		for name, counter in counters do
			local value = math.floor(math.max(0, values[name] or 0) + 0.5)
			local from = shownValues[name]
			if from == value then
				continue
			end
			shownValues[name] = value
			local count = counting[name]
			if count ~= nil and count.Tween ~= nil then
				(count.Tween :: Tween):Cancel()
				count.Tween = nil
			end
			if from == nil or not gui.Enabled or reduced then
				Common.setLabel(counter, ShopModel.formatCoins(value))
				continue
			end
			if count == nil then
				local number = Instance.new("NumberValue")
				local connection = number.Changed:Connect(function(currentValue: number)
					Common.setLabel(counter, ShopModel.formatCoins(currentValue))
				end)
				count = { Value = number, Tween = nil, Connection = connection }
				counting[name] = count
			end
			local live = count :: { Value: NumberValue, Tween: Tween?, Connection: RBXScriptConnection }
			live.Value.Value = from
			live.Tween = tween(live.Value, 0.6, { Value = value })
			if name == "Coins" then
				punch(find(gui, "Screen.Currency"), 1.04, 3)
			end
		end
	end

	table.insert(connections, gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if gui.Enabled or next(previewSkin) == nil then
			return
		end
		table.clear(previewSkin) -- (review) a previewed skin never outlives the visit
		local id = currentItem()
		if id ~= nil then
			showModel(id, "none")
			paintRibbon(id)
			paintButton(id)
			paintRows()
		end
		trayDirty = true
	end))

	function self.Step(_self: Binder, dt: number)
		now += dt
		reduced = UiFx.IsReducedMotion()
		if trayDirty and gui.Enabled then
			paintSkins(false)
		end
		if preview ~= nil then
			preview:Step(dt)
		end
		stepMotions()
		stepBursts()
		stepFlights()
		stepStage()
		if stamp.Visible and now >= stampUntil then
			stamp.Visible = false
		end
		if killsStart >= 0 and killsChip ~= nil then
			local u = math.clamp((now - killsStart) / 0.6, 0, 1)
			local e = 1 - (1 - u) * (1 - u)
			local value = math.floor(killsFrom + (killsTo - killsFrom) * e + 0.5)
			if value ~= shownKills then
				shownKills = value
				setText(killsChip:FindFirstChild("Value"), WeaponsModel.formatCoins(value) .. " KILLS")
			end
			if u >= 1 then
				killsStart = -1
				punch(killsChip, 1.12, 3)
			end
		end
		-- the confirm window drains on the button
		local v = view
		if v ~= nil and equipFace ~= nil and v.Purchase.Phase == "Confirm" then
			local fill = find(equipFace, "Timer.Fill")
			if fill ~= nil then
				local left = math.clamp((v.Purchase.Until - os.clock()) / WeaponsScreen.ConfirmWindow, 0, 1)
				fill.Size = UDim2.fromScale(left, 1)
			end
		end
	end

	function self.Notice(_self: Binder, text: string?, kind: string?)
		if notice ~= nil then
			notice:Show(text, kind)
		end
	end

	function self.SetInkColor(_self: Binder, color: Color3)
		local ink = find(puddle, "Ink")
		if ink ~= nil and ink:IsA("ImageLabel") then
			ink.ImageColor3 = color
		end
	end

	function self.GetDefault(_self: Binder): GuiObject?
		local id = currentItem()
		for _, parts in rows do
			if parts.Id == id then
				return parts.Button
			end
		end
		return if rows[1] ~= nil then rows[1].Button else nil
	end

	function self.Inspect(_self: Binder): { [string]: any }
		local id = currentItem()
		local rowsInfo = {}
		for _, parts in rows do
			table.insert(rowsInfo, { Id = parts.Id, Name = Common.labelText(parts.Button:FindFirstChild("WeaponName")), Chip = Common.labelText(find(parts.Button, "Chip.Value")) })
		end
		local statRows = {}
		if statsFrame ~= nil then
			for i = 1, 5 do
				local s = statsFrame:FindFirstChild("Stat" .. i)
				if s ~= nil and s.Visible then
					local mode = s:FindFirstChild("Mode")
					table.insert(statRows, {
						Label = Common.labelText(s:FindFirstChild("Label")),
						Value = if mode ~= nil and mode.Visible then Common.labelText(mode:FindFirstChild("Text")) else Common.labelText(s:FindFirstChild("Value")),
					})
				end
			end
		end
		local skins = {}
		for _, parts in skinTiles do
			table.insert(skins, parts.SkinId)
		end
		return {
			Category = category,
			Item = id,
			Skin = if id ~= nil then skinOf(id) else nil,
			Rows = rowsInfo,
			Title = Common.labelText(titleLabel),
			Kills = if killsChip ~= nil then Common.labelText(killsChip:FindFirstChild("Value")) else nil,
			Mastery = if mastery ~= nil then Common.labelText(mastery:FindFirstChild("Value")) else nil,
			Stats = statRows,
			Extra = Common.labelText(extra),
			Button = { Kind = equipKind, Text = if equipFace ~= nil then Common.labelText(equipFace:FindFirstChild("Title")) else nil },
			Locked = lock ~= nil and lock.Visible,
			Ribbon = if ribbon ~= nil and ribbon.Visible then Common.labelText(ribbon:FindFirstChild("Title")) else nil,
			Skins = skins,
			SkinPage = skinPage,
			Passives = if passivesFrame ~= nil and passivesFrame.Visible then { Name = Common.labelText(passivesFrame:FindFirstChild("Name")), Detail = Common.labelText(passivesFrame:FindFirstChild("Detail")), Slots = Common.labelText(passivesFrame:FindFirstChild("Slots")) } else nil,
			Preview = if preview ~= nil then preview:GetState() else nil,
			Selected = if view ~= nil then (view :: View).Data.Selected else nil,
		}
	end

	function self.Destroy(_self: Binder)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		-- the rows' and skin tiles' own click connections (rebuilt with them)
		for _, list in { rows :: { any }, skinTiles :: { any } } do
			for _, parts in list do
				if parts.Connection ~= nil then
					parts.Connection:Disconnect()
					parts.Connection = nil
				end
			end
		end
		for _, count in counting do
			if count.Tween ~= nil then
				(count.Tween :: Tween):Cancel()
			end
			count.Connection:Disconnect()
			count.Value:Destroy()
		end
		spray:Destroy()
		if preview ~= nil then
			preview:Destroy()
		end
		if notice ~= nil then
			notice:Destroy()
		end
	end

	return self
end

return WeaponsScreen
