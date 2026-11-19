--[[
	build_weapons.lua (Weapons screen build, 2026-10-13; reference/weapons_redesign/PLAN.md §3, D1 = Studio-native)
	Builds StarterGui.UI.Drafts.WeaponsScreen from the live templates' own parts (so it keeps InkShot's look and
	reuses uploaded art): WeaponShopScreen (Currency, BackBtn, tab faces, WeaponList jelly panel, StatsCard), the
	LoadoutScreen Heading (splash), the editor's ability icons, the emote wheel's jelly bubble. New art: the passive
	glyphs, the skull and the spotlight (build/art/uploads.json). The frame is a temporary design (the user will
	replace it), so the binder (LobbyController.Screens.WeaponsScreen) reads parts by name and clones the prototypes
	Row1 / Skin1 for its lists.
	Run in Edit mode:  return loadstring(HttpService:GetAsync(".../build_weapons.lua"))()({ Replace = true })
	All coordinates below are 1920x1080 design pixels (absolute); every GuiObject is anchored at 0.5, 0.5.
]]
return function(options: { Replace: boolean? }?): string
	local opts = options or {}
	local UI = game:GetService("StarterGui"):WaitForChild("UI")
	local drafts = UI:FindFirstChild("Drafts")
	local existing = drafts:FindFirstChild("WeaponsScreen")
	if existing ~= nil then
		if not opts.Replace then
			return "refused: Drafts.WeaponsScreen exists (pass Replace = true)"
		end
		existing:Destroy()
	end
	local SHOP = UI.WeaponShopScreen.Screen
	local LOAD = UI.LoadoutScreen.Screen
	local EDIT = UI.LoadoutEditScreen.Screen
	local DW, DH = 1920, 1080
	local ART = {
		ammo = "rbxassetid://83299096520146", blast = "rbxassetid://116905990643802", bolt = "rbxassetid://101798565809568",
		cone = "rbxassetid://81490834103656", grip = "rbxassetid://71942511105199", reach = "rbxassetid://80131593553805",
		reload = "rbxassetid://82017684639985", scope = "rbxassetid://74856308711026", skull = "rbxassetid://83039831497359",
		timer = "rbxassetid://137277173597526", spot = "rbxassetid://98201083399372",
		splat = "rbxassetid://100490368720940", -- InkSplat.Art.Splats[1] (white, tinted)
		bubble = EDIT.Parent.Parent.LoadoutScreen.Screen.EmoteWheel.Body.Image, -- the jelly bubble
		padlock = "rbxassetid://136957181147772", check = "rbxassetid://94297137960352",
		coin = SHOP.Currency.Coins.Icon.Image,
		wind = EDIT.Abilities.Ability1Btn.Icon.Image, tornado = EDIT.Abilities.Ability2Btn.Icon.Image,
		potion = EDIT.Abilities.Ability3Btn.Icon.Image,
	}
	local INK = Color3.fromRGB(10, 7, 18)
	local LAV = Color3.fromRGB(182, 174, 214)
	local LIME = Color3.fromRGB(174, 238, 34)

	-- absolute design boxes of the frames we place children into
	local ABS: { [Instance]: { number } } = {}
	local function absOf(inst: Instance): { number }
		local box = ABS[inst]
		if box ~= nil then
			return box
		end
		local parent = inst.Parent :: Instance
		local p = absOf(parent)
		local g = inst :: GuiObject
		local w, h = p[3] * g.Size.X.Scale, p[4] * g.Size.Y.Scale
		local cx = p[1] + p[3] * g.Position.X.Scale - w * (g.AnchorPoint.X - 0.5)
		local cy = p[2] + p[4] * g.Position.Y.Scale - h * (g.AnchorPoint.Y - 0.5)
		box = { cx - w / 2, cy - h / 2, w, h }
		ABS[inst] = box
		return box
	end
	local function put(g: GuiObject, parent: Instance, x: number, y: number, w: number, h: number, z: number?)
		local p = absOf(parent)
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.Position = UDim2.fromScale((x + w / 2 - p[1]) / p[3], (y + h / 2 - p[2]) / p[4])
		g.Size = UDim2.fromScale(w / p[3], h / p[4])
		if z ~= nil then
			g.ZIndex = z
		end
		g.Parent = parent
		ABS[g] = { x, y, w, h }
		return g
	end
	local function new(class: string, name: string, props: { [string]: any }?): any
		local i = Instance.new(class)
		i.Name = name
		if i:IsA("GuiObject") then
			(i :: any).BackgroundTransparency = 1
			;(i :: any).BorderSizePixel = 0
		end
		for k, v in props or {} do
			(i :: any)[k] = v
		end
		return i
	end
	local function aspect(g: GuiObject, w: number, h: number)
		local a = g:FindFirstChildOfClass("UIAspectRatioConstraint") or Instance.new("UIAspectRatioConstraint")
		a.AspectRatio = w / h
		a.DominantAxis = Enum.DominantAxis.Width
		a.AspectType = Enum.AspectType.FitWithinMaxSize
		a.Parent = g
	end
	local function copyStyle(from: Instance, to: Instance, classes: { string })
		for _, c in from:GetChildren() do
			if table.find(classes, c.ClassName) then
				c:Clone().Parent = to
			end
		end
	end
	local function corner(g: Instance, scale: number)
		local c = g:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
		c.CornerRadius = UDim.new(scale, 0)
		c.Parent = g
	end
	local function stroke(g: Instance, thickness: number, color: Color3?, transparency: number?)
		local s = Instance.new("UIStroke")
		s.Thickness = thickness
		s:SetAttribute("BaseThickness", thickness)
		s.Color = color or INK
		s.Transparency = transparency or 0
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = g
		return s
	end
	local function gradient(g: Instance, keys: { { number } })
		local cs, ts = {}, {}
		for _, k in keys do
			table.insert(cs, ColorSequenceKeypoint.new(k[1], Color3.fromRGB(k[2], k[3], k[4])))
			table.insert(ts, NumberSequenceKeypoint.new(k[1], 0))
		end
		local gr = Instance.new("UIGradient")
		gr.Rotation = 90
		gr.Color = ColorSequence.new(cs)
		gr.Parent = g
		return gr
	end
	-- text: a clone of a designer text frame (Frame { Shadow, Text } or a TextLabel), retexted and re-aligned
	local function text(proto: Instance, parent: Instance, name: string, x: number, y: number, w: number, h: number, value: string, align: Enum.TextXAlignment?, color: Color3?, z: number?)
		local t = proto:Clone() :: GuiObject
		t.Name = name
		for _, d in (t :: Instance):GetDescendants() do
			if d:IsA("UITextSizeConstraint") then
				d:Destroy()
			end
		end
		local labels = {}
		if t:IsA("TextLabel") then
			table.insert(labels, t)
		end
		for _, d in t:GetChildren() do
			if d:IsA("TextLabel") then
				table.insert(labels, d)
			end
		end
		for _, l in labels do
			l.Text = value
			l.TextScaled = true
			l:SetAttribute("FitLine", nil)
			l:SetAttribute("BaseSize", nil)
			if align ~= nil then
				l.TextXAlignment = align
			end
			if color ~= nil and l.Name ~= "Shadow" then
				l.TextColor3 = color
			end
		end
		return put(t, parent, x, y, w, h, z)
	end
	local P_LABEL = SHOP.StatsCard.Panel.Stat1.Label
	local P_VALUE = SHOP.StatsCard.Panel.Stat1.Value
	local P_TITLE = SHOP.StatsCard.Panel.Title
	local P_CENTER = SHOP.BackBtn.Title
	local P_CAPTION = SHOP.StatsCard.Panel.Chart.Caption
	local SLOT = SHOP.WeaponList.Content.Owned.Owned1Btn -- the slot look (gradient, stroke, corner, shadow, shine)
	local SLOT_SEL = SHOP.WeaponList.Content.Owned.Owned2Btn -- the selected slot (lime glow)
	local CHIP = SHOP.StatsCard.Panel.KillsChip

	-- the screen ------------------------------------------------------------------------------------------------
	local gui = new("ScreenGui", "WeaponsScreen", {
		Enabled = false, ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	})
	gui:SetAttribute("DesignWidth", DW)
	gui:SetAttribute("DesignHeight", DH)
	gui:SetAttribute("Built", "reference/weapons_redesign/code/new/build_weapons.lua (2026-10-13, temporary frame)")
	UI.WeaponShopScreen.Scaler:Clone().Parent = gui
	local screen = new("Frame", "Screen", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) })
	screen.Parent = gui
	ABS[screen] = { 0, 0, DW, DH }
	ABS[gui] = { 0, 0, DW, DH }

	local function section(name: string, x: number, y: number, w: number, h: number, z: number)
		local f = new("Frame", name)
		put(f, screen, x, y, w, h, z)
		aspect(f, w, h)
		return f
	end
	local function reseat(clone: GuiObject, x: number, y: number, w: number, h: number, z: number)
		clone.Parent = nil
		put(clone, screen, x, y, w, h, z)
		aspect(clone, w, h)
		return clone
	end

	-- 1. Stage (under everything): spotlight, puddle, the preview area, overlays -----------------------------------
	local stage = section("Stage", 520, 150, 880, 790, 1)
	put(new("ImageLabel", "Spot", { Image = ART.spot, ImageColor3 = Color3.fromRGB(16, 11, 38), ImageTransparency = 0.12, ScaleType = Enum.ScaleType.Stretch }), stage, 380, 60, 1160, 1000, 1)
	local puddle = put(new("Frame", "Puddle"), stage, 690, 700, 540, 170, 2)
	put(new("ImageLabel", "Rim", { Image = ART.splat, ImageColor3 = INK, ScaleType = Enum.ScaleType.Stretch }), puddle, 690, 700, 540, 170, 1)
	put(new("ImageLabel", "Ink", { Image = ART.splat, ImageColor3 = LIME, ScaleType = Enum.ScaleType.Stretch }), puddle, 700, 704, 520, 160, 2)
	put(new("ImageLabel", "Gloss", { Image = ART.spot, ImageColor3 = Color3.new(1, 1, 1), ImageTransparency = 0.55, ScaleType = Enum.ScaleType.Stretch }), puddle, 830, 716, 180, 40, 3)
	put(new("ImageLabel", "Shadow", { Image = ART.spot, ImageColor3 = INK, ImageTransparency = 0.25, ScaleType = Enum.ScaleType.Stretch }), puddle, 780, 752, 360, 64, 4)
	put(new("Frame", "Ripple", { BackgroundTransparency = 1 }), puddle, 860, 760, 200, 60, 5)
	do
		local r = puddle.Ripple
		corner(r, 0.5)
		stroke(r, 3, Color3.new(1, 1, 1), 1)
	end
	put(new("Frame", "Preview"), stage, 560, 180, 800, 600, 3)
	-- locked guns: a jelly bubble with a padlock and a hanging price tag, ink drips
	local lock = put(new("Frame", "Lock", { Visible = false }), stage, 860, 330, 200, 260, 6)
	for i, d in { { 880, 452, 18, 44 }, { 990, 466, 16, 30 }, { 928, 480, 16, 36 } } do
		local drip = put(new("Frame", "Drip" .. i, { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(33, 26, 64) }), lock, d[1], d[2], d[3], d[4], 1)
		corner(drip, 0.5)
		stroke(drip, 3)
	end
	put(new("ImageLabel", "Bubble", { Image = ART.bubble, ImageTransparency = 0.08, ScaleType = Enum.ScaleType.Fit }), lock, 866, 340, 188, 182, 2)
	put(new("ImageLabel", "Padlock", { Image = ART.padlock, ScaleType = Enum.ScaleType.Fit }), lock, 908, 376, 104, 104, 3)
	put(new("Frame", "String", { BackgroundTransparency = 0, BackgroundColor3 = INK }), lock, 958, 518, 4, 22, 2)
	local tag = put(new("Frame", "Tag", { BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1) }), lock, 876, 538, 168, 50, 4)
	gradient(tag, { { 0, 255, 232, 119 }, { 0.45, 255, 210, 58 }, { 1, 240, 165, 22 } })
	corner(tag, 0.5)
	stroke(tag, 3)
	put(new("ImageLabel", "Coin", { Image = ART.coin, ScaleType = Enum.ScaleType.Fit }), tag, 884, 545, 36, 36, 2)
	text(P_CENTER, tag, "Price", 922, 548, 112, 30, "2,000", Enum.TextXAlignment.Center, nil, 3)
	-- abilities: the ability art in a jelly bubble
	local emblem = put(new("Frame", "Emblem", { Visible = false }), stage, 810, 300, 300, 300, 5)
	put(new("ImageLabel", "Bubble", { Image = ART.bubble, ScaleType = Enum.ScaleType.Fit }), emblem, 810, 300, 300, 300, 1)
	put(new("ImageLabel", "Art", { Image = ART.wind, ScaleType = Enum.ScaleType.Fit }), emblem, 865, 355, 190, 190, 2)
	text(P_CENTER, emblem, "Question", 900, 380, 120, 140, "?", Enum.TextXAlignment.Center, nil, 3)
	-- the previewed skin's name and rarity
	local ribbon = put(new("Frame", "Ribbon", { Visible = false, BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1) }), stage, 800, 168, 320, 44, 7)
	corner(ribbon, 0.5)
	stroke(ribbon, 3)
	text(P_CENTER, ribbon, "Title", 816, 176, 288, 28, "PIXEL CAMO", Enum.TextXAlignment.Center, nil, 2)
	text(P_CAPTION, stage, "Hint", 860, 900, 200, 24, "Drag to spin", Enum.TextXAlignment.Center, Color3.fromRGB(220, 214, 240), 8)

	-- 2. Heading (the LOADOUTS splash, retitled) -----------------------------------------------------------------
	local heading = LOAD.Heading:Clone()
	heading.ZIndex = 4
	heading.Parent = screen
	for _, d in heading.Title:GetChildren() do
		if d:IsA("TextLabel") then
			d.Text = "WEAPONS"
		end
	end

	-- 3. Tabs: PRIMARY / SECONDARY / UTILITY / ABILITIES (the shop's tab faces) --------------------------------------
	local tabs = section("Tabs", 588, 30, 932, 110, 5)
	local selected = SHOP.Tabs.SmgsBtn.Face:Clone()
	selected.Name = "SelectedFace"
	selected.Visible = false
	put(selected, tabs, 588, 30, 214, 60, 1)
	for i, info in { { "PrimaryBtn", "PRIMARY" }, { "SecondaryBtn", "SECONDARY" }, { "UtilityBtn", "UTILITY" }, { "AbilitiesBtn", "ABILITIES" } } do
		local x = 597 + (i - 1) * 232
		local btn = SHOP.Tabs.RiflesBtn:Clone()
		btn.Name = info[1]
		put(btn, tabs, x, 44, 214, 96, 1 + i)
		local face = btn.Face
		ABS[face] = nil
		local fb = absOf(face)
		local title = face.Title
		ABS[title] = nil
		for _, d in title:GetChildren() do
			if d:IsA("TextLabel") then
				d.Text = info[2]
				d:SetAttribute("FitLine", nil)
			end
		end
		put(title, face, fb[1] + 70, fb[2] + 16, 132, 26, 7)
		local icon = put(new("Frame", "Icon"), btn, fb[1] + 6, fb[2] + 6, 66, 48, 9)
		icon.ClipsDescendants = false
		local count = CHIP:Clone()
		count.Name = "Count"
		put(count, btn, fb[1] + 160, fb[2] - 12, 58, 26, 10)
		local v = count:FindFirstChild("Value")
		if v ~= nil then
			ABS[v] = nil
			put(v, count, fb[1] + 166, fb[2] - 8, 46, 18, 1)
			for _, d in v:GetChildren() do
				if d:IsA("TextLabel") then
					d.Text = "2/4"
				end
			end
		end
		local badge = put(new("Frame", "Badge", { Visible = false, BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(233, 58, 58) }), btn, fb[1] - 10, fb[2] - 12, 28, 28, 11)
		corner(badge, 0.5)
		stroke(badge, 3)
		text(P_CENTER, badge, "Mark", fb[1] - 4, fb[2] - 8, 16, 20, "!", Enum.TextXAlignment.Center, nil, 2)
	end

	-- 4. Currency + BACK (as in the shop) ------------------------------------------------------------------------
	local currency = SHOP.Currency:Clone()
	currency.ZIndex = 9
	currency.Parent = screen
	local back = SHOP.BackBtn:Clone()
	back.ZIndex = 8
	back.Parent = screen

	-- 5. Arsenal (the shop's left jelly panel) -----------------------------------------------------------------------
	local arsenal = reseat(SHOP.WeaponList:Clone(), 36, 182, 480, 770, 3)
	arsenal.Name = "Arsenal"
	arsenal.Content:Destroy()
	local content = put(new("Frame", "Content"), arsenal, 80, 240, 388, 680, 3)
	text(P_LABEL, content, "LoadoutLabel", 98, 262, 140, 26, "LOADOUT", Enum.TextXAlignment.Left, nil, 1)
	local pips = put(new("Frame", "Loadouts"), content, 246, 250, 208, 48, 2)
	for i = 1, 4 do
		local pip = new("ImageButton", "Pip" .. i, { AutoButtonColor = false, BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), Image = "" })
		put(pip, pips, 246 + (i - 1) * 54, 252, 46, 44, i)
		copyStyle(SLOT, pip, { "UIGradient", "UIStroke", "UIShadow" })
		corner(pip, 0.3)
		text(P_CENTER, pip, "Number", 246 + (i - 1) * 54 + 10, 260, 26, 28, tostring(i), Enum.TextXAlignment.Center, nil, 2)
	end
	local header = SHOP.WeaponList.Content.OwnedHeader:Clone()
	header.Name = "Heading"
	put(header, content, 98, 310, 352, 32, 3)
	for _, d in header.Label:GetDescendants() do
		if d:IsA("TextLabel") then
			d.Text = "PRIMARY 2/4"
		end
	end
	local list = put(new("Frame", "List"), content, 92, 354, 364, 556, 4)
	-- the row prototype (the binder clones it per item and hides it)
	local row = new("ImageButton", "Row1", { AutoButtonColor = false, BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), Image = "" })
	put(row, list, 92, 354, 364, 108, 1)
	copyStyle(SLOT, row, { "UIGradient", "UIStroke", "UIShadow" })
	corner(row, 0.17)
	for _, s in SLOT_SEL:GetChildren() do
		if s:IsA("UIShadow") and s.BlurRadius.Offset > 0 then
			local glow = s:Clone()
			glow.Name = "Glow"
			glow.Enabled = false
			glow.Parent = row
		end
	end
	local shine = SLOT:FindFirstChild("Shine")
	if shine ~= nil then
		local sh = shine:Clone()
		put(sh, row, 92, 354, 364, 108, 1)
	end
	put(new("Frame", "Render"), row, 100, 364, 140, 88, 2)
	text(P_LABEL, row, "WeaponName", 246, 366, 196, 28, "Ink AK", Enum.TextXAlignment.Left, nil, 3)
	text(P_CAPTION, row, "Sub", 246, 396, 196, 20, "Assault Rifle · 128 kills", Enum.TextXAlignment.Left, LAV, 3)
	local chip = CHIP:Clone()
	chip.Name = "Chip"
	put(chip, row, 246, 422, 128, 28, 4)
	local cv = chip:FindFirstChild("Value")
	if cv ~= nil then
		ABS[cv] = nil
		put(cv, chip, 256, 427, 108, 18, 2)
	end
	put(new("ImageLabel", "Coin", { Image = ART.coin, Visible = false, ScaleType = Enum.ScaleType.Fit }), chip, 250, 424, 24, 24, 3)
	put(new("ImageLabel", "Lock", { Image = ART.padlock, Visible = false, ScaleType = Enum.ScaleType.Fit }), row, 414, 360, 34, 34, 5)
	put(new("ImageLabel", "Check", { Image = ART.check, Visible = false, ScaleType = Enum.ScaleType.Fit }), row, 414, 360, 34, 34, 5)
	local rb = put(new("Frame", "Badge", { Visible = false, BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(233, 58, 58) }), row, 376, 344, 28, 28, 6)
	corner(rb, 0.5)
	stroke(rb, 3)
	text(P_CENTER, rb, "Mark", 382, 348, 16, 20, "!", Enum.TextXAlignment.Center, nil, 2)

	-- 6. Card (the shop's StatsCard, rebuilt inside) ----------------------------------------------------------------
	local card = reseat(SHOP.StatsCard:Clone(), 1380, 172, 524, 790, 6)
	card.Name = "Card"
	local panel = card.Panel
	ABS[panel] = nil
	local pb = absOf(panel)
	local px, py, pw = pb[1], pb[2], pb[3]
	for _, name in { "Stat1", "Stat2", "Stat3", "Stat4", "Stat5", "Stat6", "Chart" } do
		local s = panel:FindFirstChild(name)
		if s ~= nil then
			s:Destroy()
		end
	end
	local title = panel.Title
	ABS[title] = nil
	put(title, panel, px + 12, py + 12, pw - 24, 52, 4)
	local kills = panel.KillsChip
	ABS[kills] = nil
	put(kills, panel, px + pw / 2 + 6, py + 72, 168, 32, 5)
	local kv = kills:FindFirstChild("Value")
	if kv ~= nil then
		ABS[kv] = nil
		put(kv, kills, px + pw / 2 + 40, py + 78, 126, 20, 2)
	end
	put(new("ImageLabel", "Skull", { Image = ART.skull, ScaleType = Enum.ScaleType.Fit }), kills, px + pw / 2 + 12, py + 75, 26, 26, 3)
	local class = CHIP:Clone()
	class.Name = "ClassChip"
	class:FindFirstChildOfClass("UIGradient"):Destroy()
	gradient(class, { { 0, 60, 52, 102 }, { 1, 35, 28, 68 } })
	for _, s in class:GetChildren() do
		if s:IsA("UIShadow") then
			s:Destroy()
		end
	end
	put(class, panel, px + pw / 2 - 174, py + 72, 168, 32, 5)
	local clv = class:FindFirstChild("Value")
	if clv ~= nil then
		ABS[clv] = nil
		put(clv, class, px + pw / 2 - 166, py + 78, 152, 20, 2)
	end
	-- mastery
	local mastery = put(new("Frame", "Mastery"), panel, px + 22, py + 116, pw - 44, 52, 6)
	text(P_CAPTION, mastery, "Label", px + 22, py + 116, 120, 18, "MASTERY", Enum.TextXAlignment.Left, LAV, 1)
	text(P_LABEL, mastery, "Value", px + pw - 222, py + 116, 200, 18, "128 / 150 kills", Enum.TextXAlignment.Right, nil, 1)
	local track = put(new("Frame", "Track", { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(13, 10, 28), ClipsDescendants = true }), mastery, px + 22, py + 142, pw - 44, 16, 2)
	corner(track, 0.5)
	stroke(track, 2.5)
	local fill = new("Frame", "Fill", { BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromScale(0.5, 1) })
	fill.Parent = track
	gradient(fill, { { 0, 200, 251, 74 }, { 0.5, 174, 238, 34 }, { 1, 111, 191, 10 } })
	for k = 1, 3 do
		local cx = px + 22 + (pw - 44) * k / 3
		local node = put(new("Frame", "Node" .. k, { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(46, 39, 82) }), mastery, cx - 15, py + 135, 30, 30, 3 + k)
		corner(node, 0.5)
		stroke(node, 3)
		text(P_CENTER, node, "Tier", cx - 10, py + 142, 20, 16, ({ "I", "II", "III" })[k], Enum.TextXAlignment.Center, nil, 2)
	end
	-- the five stats
	local stats = put(new("Frame", "Stats"), panel, px + 16, py + 178, pw - 32, 216, 7)
	for i, label in { "Damage Per Second", "Damage", "Head Damage", "Fire Rate", "Fire Mode" } do
		local y = py + 178 + (i - 1) * 43
		local s = put(new("Frame", "Stat" .. i), stats, px + 16, y, pw - 32, 41, i)
		if i % 2 == 1 then
			local band = put(new("Frame", "Band", { BackgroundTransparency = 0.95, BackgroundColor3 = Color3.new(1, 1, 1) }), s, px + 14, y + 1, pw - 28, 39, 1)
			corner(band, 0.25)
		end
		text(P_LABEL, s, "Label", px + 22, y + 4, 230, 20, label, Enum.TextXAlignment.Left, nil, 2)
		text(P_VALUE, s, "Value", px + pw - 192, y + 2, 170, 23, "340", Enum.TextXAlignment.Right, nil, 3)
		local delta = CHIP:Clone()
		delta.Name = "Delta"
		delta.Visible = false
		put(delta, s, px + pw - 252, y + 4, 58, 20, 4)
		local dv = delta:FindFirstChild("Value")
		if dv ~= nil then
			ABS[dv] = nil
			put(dv, delta, px + pw - 248, y + 7, 50, 14, 1)
		end
		if label == "Fire Mode" then
			local mode = put(new("Frame", "Mode", { BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1) }), s, px + pw - 172, y + 4, 150, 30, 5)
			gradient(mode, { { 0, 60, 52, 102 }, { 1, 35, 28, 68 } })
			corner(mode, 0.5)
			stroke(mode, 2.5)
			s.Value.Visible = false
			text(P_VALUE, mode, "Text", px + pw - 162, y + 9, 130, 20, "AUTO", Enum.TextXAlignment.Center, nil, 2)
		else
			local bar = put(new("Frame", "Track", { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(13, 10, 28), ClipsDescendants = true }), s, px + 22, y + 28, pw - 44, 9, 6)
			corner(bar, 0.5)
			stroke(bar, 2)
			local bf = new("Frame", "Fill", { BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromScale(0.6, 1) })
			bf.Parent = bar
			gradient(bf, { { 0, 255, 232, 119 }, { 0.45, 255, 210, 58 }, { 1, 240, 165, 22 } })
			text(P_CAPTION, s, "Note", px + 22, y + 26, 240, 14, "", Enum.TextXAlignment.Left, LAV, 7)
		end
	end
	text(P_CAPTION, panel, "Extra", px + 16, py + 398, pw - 32, 18, "Mag 30 | 100 · Reload 1.6 s · Range 64 studs", Enum.TextXAlignment.Center, LAV, 8)
	-- passives
	local passives = put(new("Frame", "Passives"), panel, px + 14, py + 422, pw - 28, 168, 9)
	text(P_LABEL, passives, "Heading", px + 18, py + 424, 240, 20, "PASSIVE ABILITIES", Enum.TextXAlignment.Left, nil, 1)
	text(P_CAPTION, passives, "Slots", px + pw - 158, py + 426, 140, 16, "2/2 equipped", Enum.TextXAlignment.Right, LAV, 1)
	for k = 1, 3 do
		local cx = px + pw / 2 + (k - 2) * 108
		local tile = new("ImageButton", "Passive" .. k, { AutoButtonColor = false, Image = "", BackgroundTransparency = 1 })
		put(tile, passives, cx - 40, py + 452, 80, 80, 1 + k)
		local ring = put(new("Frame", "Ring", { Visible = false }), tile, cx - 46, py + 446, 92, 92, 1)
		corner(ring, 0.5)
		stroke(ring, 4, LIME)
		local orb = put(new("Frame", "Orb", { BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1) }), tile, cx - 38, py + 454, 76, 76, 2)
		corner(orb, 0.5)
		stroke(orb, 3)
		gradient(orb, ({ { { 0, 125, 243, 255 }, { 0.5, 47, 212, 245 }, { 1, 15, 155, 208 } }, { { 0, 226, 182, 255 }, { 0.5, 184, 110, 255 }, { 1, 122, 47, 208 } }, { { 0, 255, 232, 119 }, { 0.5, 255, 210, 58 }, { 1, 240, 165, 22 } } })[k])
		put(new("ImageLabel", "Icon", { Image = ART.reload, ScaleType = Enum.ScaleType.Fit }), tile, cx - 24, py + 468, 48, 48, 3)
		local shade = put(new("Frame", "Shade", { Visible = false, BackgroundTransparency = 0.35, BackgroundColor3 = INK }), tile, cx - 38, py + 454, 76, 76, 4)
		corner(shade, 0.5)
		text(P_CENTER, tile, "Progress", cx - 34, py + 504, 68, 18, "37/50", Enum.TextXAlignment.Center, nil, 5)
		local tier = put(new("Frame", "Tier", { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(46, 39, 82) }), tile, cx - 46, py + 446, 28, 28, 6)
		corner(tier, 0.5)
		stroke(tier, 2.5)
		text(P_CENTER, tier, "Text", cx - 41, py + 452, 18, 16, ({ "I", "II", "III" })[k], Enum.TextXAlignment.Center, nil, 2)
		put(new("ImageLabel", "Lock", { Image = ART.padlock, Visible = false, ScaleType = Enum.ScaleType.Fit }), tile, cx + 14, py + 504, 30, 30, 7)
		put(new("ImageLabel", "Check", { Image = ART.check, Visible = false, ScaleType = Enum.ScaleType.Fit }), tile, cx + 16, py + 446, 30, 30, 8)
		local nb = put(new("Frame", "New", { Visible = false, BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(233, 58, 58) }), tile, cx - 26, py + 528, 52, 20, 9)
		corner(nb, 0.5)
		stroke(nb, 2)
		text(P_CENTER, nb, "Text", cx - 20, py + 531, 40, 14, "NEW", Enum.TextXAlignment.Center, nil, 2)
	end
	text(P_LABEL, passives, "Name", px + 18, py + 546, pw - 36, 20, "QUICK MAG - Reloads 15% faster", Enum.TextXAlignment.Center, LIME, 10)
	text(P_CAPTION, passives, "Detail", px + 18, py + 568, pw - 36, 18, "Reload 1.6 s -> 1.36 s", Enum.TextXAlignment.Center, LAV, 10)
	-- abilities: a description and the loadouts using it
	local desc = text(P_CAPTION, panel, "Description", px + 24, py + 118, pw - 48, 64, "", Enum.TextXAlignment.Left, Color3.fromRGB(233, 229, 255), 10)
	desc.Visible = false
	for _, l in { desc } do
		(l :: any).TextWrapped = true
		;(l :: any).TextYAlignment = Enum.TextYAlignment.Top
	end
	local used = put(new("Frame", "UsedIn", { Visible = false }), panel, px + 22, py + 430, pw - 44, 86, 11)
	text(P_CAPTION, used, "Label", px + 22, py + 430, 220, 18, "IN YOUR LOADOUTS", Enum.TextXAlignment.Left, LAV, 1)
	for i = 1, 4 do
		local pip = new("Frame", "Pip" .. i, { BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1) })
		put(pip, used, px + 22 + (i - 1) * 56, py + 456, 46, 44, 1 + i)
		copyStyle(SLOT, pip, { "UIGradient", "UIStroke" })
		corner(pip, 0.3)
		text(P_CENTER, pip, "Number", px + 22 + (i - 1) * 56 + 10, py + 464, 26, 28, tostring(i), Enum.TextXAlignment.Center, nil, 2)
	end
	-- the action button (the shop's EquipBtn) with a coin and the confirm timer
	local equip = panel.EquipBtn
	ABS[equip] = nil
	put(equip, panel, px + 30, py + pb[4] - 90, pw - 60, 86, 12)
	local face = equip.Face
	ABS[face] = nil
	local fb = absOf(face)
	put(new("ImageLabel", "Coin", { Image = ART.coin, Visible = false, ScaleType = Enum.ScaleType.Fit }), face, fb[1] + 20, fb[2] + 12, 36, 36, 9)
	local timer = put(new("Frame", "Timer", { Visible = false, BackgroundTransparency = 0.4, BackgroundColor3 = INK, ClipsDescendants = true }), face, fb[1] + 14, fb[2] + fb[4] - 10, fb[3] - 28, 5, 10)
	corner(timer, 0.5)
	local tf = new("Frame", "Fill", { BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1) })
	tf.Parent = timer

	-- 7. Skins tray -------------------------------------------------------------------------------------------------
	local skins = section("Skins", 540, 950, 828, 116, 7)
	local tray = SHOP.WeaponList.Panel:Clone()
	tray.Name = "Panel"
	put(tray, skins, 540, 950, 828, 116, 1)
	corner(tray, 0.2)
	for _, d in tray:GetDescendants() do
		if d:IsA("UICorner") then
			d.CornerRadius = UDim.new(0.2, 0)
		end
	end
	text(P_LABEL, skins, "Label", 556, 966, 92, 28, "SKINS", Enum.TextXAlignment.Center, nil, 2)
	text(P_CAPTION, skins, "Count", 556, 998, 92, 22, "4/14", Enum.TextXAlignment.Center, LAV, 2)
	local strip = put(new("Frame", "Strip"), skins, 700, 950, 588, 116, 3)
	local skin = new("ImageButton", "Skin1", { AutoButtonColor = false, Image = "", BackgroundTransparency = 1 })
	put(skin, strip, 702, 956, 88, 104, 1)
	local tile = put(new("Frame", "Tile", { BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), ClipsDescendants = true }), skin, 702, 960, 88, 74, 1)
	corner(tile, 0.18)
	stroke(tile, 3)
	gradient(tile, { { 0, 90, 160, 255 }, { 1, 50, 88, 140 } })
	put(new("Frame", "Render"), tile, 704, 966, 84, 62, 2)
	text(P_CAPTION, skin, "Stars", 706, 1016, 60, 14, "★★", Enum.TextXAlignment.Left, Color3.new(1, 1, 1), 3)
	text(P_CAPTION, skin, "SkinName", 698, 1037, 96, 18, "Pixel Camo", Enum.TextXAlignment.Center, Color3.new(1, 1, 1), 3)
	local sel = put(new("Frame", "Selected", { Visible = false }), skin, 699, 957, 94, 80, 4)
	corner(sel, 0.2)
	stroke(sel, 3, Color3.new(1, 1, 1))
	put(new("ImageLabel", "Lock", { Image = ART.padlock, Visible = false, ScaleType = Enum.ScaleType.Fit }), skin, 768, 952, 26, 26, 5)
	put(new("ImageLabel", "Check", { Image = ART.check, Visible = false, ScaleType = Enum.ScaleType.Fit }), skin, 768, 952, 26, 26, 5)
	local snb = put(new("Frame", "New", { Visible = false, BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(233, 58, 58) }), skin, 696, 950, 44, 18, 6)
	corner(snb, 0.5)
	stroke(snb, 2)
	text(P_CENTER, snb, "Text", 701, 952, 34, 14, "NEW", Enum.TextXAlignment.Center, nil, 2)
	for _, info in { { "PrevBtn", 652, "<" }, { "NextBtn", 1300, ">" } } do
		local b = new("ImageButton", info[1], { AutoButtonColor = false, BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), Image = "" })
		put(b, skins, info[2], 984, 40, 46, 4)
		copyStyle(SLOT, b, { "UIGradient", "UIStroke" })
		corner(b, 0.3)
		text(P_CENTER, b, "Arrow", info[2] + 10, 994, 20, 26, info[3], Enum.TextXAlignment.Center, nil, 2)
	end
	text(P_CAPTION, skins, "Empty", 668, 994, 680, 26, "", Enum.TextXAlignment.Left, LAV, 5)

	-- 8. art references the binder reads ----------------------------------------------------------------------------
	local artFolder = new("Configuration", "Art")
	for key, id in ART do
		artFolder:SetAttribute(key, id)
	end
	artFolder.Parent = gui

	gui.Parent = drafts
	local count = 0
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") then
			count += 1
		end
	end
	return string.format("built Drafts.WeaponsScreen: %d GuiObjects", count)
end
