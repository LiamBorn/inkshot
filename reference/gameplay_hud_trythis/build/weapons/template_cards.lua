--[[
	(2026-10-19) WeaponSlots cards template (reference/gameplay_hud_trythis/build/weapons/CHANGES.md; plan PLAN.md §7b).
	Copies the live UI.GameplayHUDScreen (Version = TrythisV1) to Drafts.GameplayHUDScreen_TrythisCards and turns its
	GunSlots into the Figma WeaponSlots row (Splatoon UI › InkShot › Trythis › WeaponSlots 1098:2766):
	  GunSlots            the Figma group's box (1338, 882, 553 x 134 at 1920 x 1080), SlotStyle = "Cards"
	  Slot1-3             gun cards (ImageButtons; the binder sizes them 100 / 125 with the row's right edge fixed):
	    Square.Face       the 100 px face: white Frame + UIGradient (tier light) + UIShadow, clipping
	                      Bottom / Pattern / Band (white pictures coloured by UIGradient / ImageColor3), Shine,
	                      Sheen (W2 / W8 sweep) and Flash (W6 red)
	    Held              the 125 px held face: Frame (the white frame, its shadows baked), Fill / Bottom / Pattern /
	                      Band / Shine on the tilted panel, BandFill (W4 reload), Sheen, Flash
	    Render            the gun (the binder mounts the live 3D model with its skin)
	    Title             Shadow + Text (FredokaOne: Roblox has no Titan One), white with the tier's dark outline
	    Badge             Gloss (the light key-cap picture) + Key (1 / 2 / 3, or the d-pad arrows on a gamepad)
	  WeaponName          the LIVE name states unchanged (look, size, blur), moved so the text ends 8 px left of
	                      Slot1 and sits on the cards' bottom line (user, 2026-10-19: keep the name as it looks now)
	  Numbers             removed (the badges show the keys)
	The parts are copied from Drafts.GameplayHUDWeaponSlotsScreen_Import where they are plain (UIShadow, Title, the
	badge's gloss and key); the face layers use the white silhouettes in build/weapons/art (assets.json).
	Tier colours here only paint the template as drawn (Slot1 Common, Slot2 Uncommon, Slot3 Rare held); the binder
	(GameplayHUDNew.Cards) repaints each card in its gun's rarity at runtime.
]]
local DRY = false
local CHS = game:GetService("ChangeHistoryService")
local ui = game:GetService("StarterGui"):FindFirstChild("UI")
assert(ui ~= nil, "no StarterGui.UI")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "no StarterGui.UI.Drafts")
local live = ui:FindFirstChild("GameplayHUDScreen")
assert(live ~= nil and live:GetAttribute("Version") == "TrythisV1", "UI.GameplayHUDScreen is not the Trythis template (Version = TrythisV1)")
local import = drafts:FindFirstChild("GameplayHUDWeaponSlotsScreen_Import")
assert(import ~= nil, "no Drafts.GameplayHUDWeaponSlotsScreen_Import (run the import first)")
assert(drafts:FindFirstChild("GameplayHUDScreen_TrythisCards") == nil, "Drafts.GameplayHUDScreen_TrythisCards already exists")

local NEW = "GameplayHUDScreen_TrythisCards"
local W, H = 553, 134 -- GunSlots in design px (the Figma group)
local BOX = { X = 1338, Y = 882 } -- its top-left in the 1920 x 1080 frame
local ART = {
	sq_bottom = "rbxassetid://122773973957814",
	sq_band = "rbxassetid://79953151170793",
	sq_pattern = "rbxassetid://136179410983510",
	held_panel = "rbxassetid://101900384160569",
	held_bottom = "rbxassetid://112303061976660",
	held_band = "rbxassetid://113243161629437",
	held_pattern = "rbxassetid://84703916956204",
	held_shine = "rbxassetid://129960505029175",
	held_frame = "rbxassetid://106148033825123", -- the import's Frame (white frame + drop / inner shadow)
	badge_gloss = "rbxassetid://80390862785093", -- the import's Gloss
}
local function rgb(hex: string): Color3
	return Color3.fromHex(hex)
end
-- (D23) each tier's face colours: Common / Uncommon / Rare as drawn, Epic / Legendary new (PLAN.md §7b)
local TIERS = {
	Common = { Light = { "#ffffff", "#d2d2d2" }, Bottom = { "#dddddd", "#a6a6a6", "#505050" }, Mid = 0.45, Band = "#737373", Pattern = { "#cacaca", "#b9b9b9" }, PatternAlpha = 0.32, Stroke = "#565656" },
	Uncommon = { Light = { "#bdf6c2", "#a8eea6" }, Bottom = { "#55eca0", "#2ee16d", "#02c914" }, Mid = 0.45, Band = "#02c70e", Pattern = { "#5dc872", "#5dc872" }, PatternAlpha = 0.32, Stroke = "#0b7a22" },
	Rare = { Light = { "#34d4ff", "#1fb2f8" }, Bottom = { "#2c9bf2", "#30aefa", "#2ecafc" }, Mid = 0.5, Band = "#38d2ff", Pattern = { "#0a6fd8", "#0a6fd8" }, PatternAlpha = 0.5, Stroke = "#0b5bb4" },
}

-- square face layers, in the 100 px card's scale: { cx, cy, w, h } (design px)
local SQ = {
	Bottom = { 50, 83.42, 100, 33.16 },
	Pattern = { 50, 50, 100, 100 },
	Band = { 50, 67.91, 100, 13.918 },
	Shine = { 50, 9, 100, 18 },
	Title = { 50.5, 91.3, 92, 12.86 },
	Badge = { 99.5, -0.1, 25, 25 },
	Render = { 51.2, 29.3, 81.2, 73.9 },
}
-- held face layers, in the 125 px frame's scale
local HELD = {
	Frame = { 63, 65, 137, 137 },
	Panel = { 62.6735, 62.5119, 116.745, 117.5843 },
	Bottom = { 63.645, 103.2735, 109.056, 36.059 },
	Band = { 63.574, 85.0557, 109.6, 13.3986 },
	Shine = { 62.6735, 18.6167, 116.745, 29.7939 },
	Title = { 63.8, 108.1, 100, 10.91 },
	Badge = { 120.5, 3.5, 25, 25 },
	Render = { 64.6, 46.4, 68.6, 72.6 },
}

local function place(gui: GuiObject, r: { number }, unit: number)
	gui.AnchorPoint = Vector2.new(0.5, 0.5)
	gui.Position = UDim2.fromScale(r[1] / unit, r[2] / unit)
	gui.Size = UDim2.fromScale(r[3] / unit, r[4] / unit)
end
local function frame(name: string, parent: Instance, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = z
	f.Parent = parent
	return f
end
local function image(name: string, parent: Instance, art: string, z: number): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.BackgroundTransparency = 1
	i.BorderSizePixel = 0
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.Image = art
	i.ScaleType = Enum.ScaleType.Stretch
	i.ZIndex = z
	i.Parent = parent
	return i
end
local function colours(list: { { number | Color3 } }): ColorSequence
	local keys = {}
	for _, k in list do
		table.insert(keys, ColorSequenceKeypoint.new(k[1] :: number, k[2] :: Color3))
	end
	return ColorSequence.new(keys)
end
local function alphas(list: { { number } }): NumberSequence
	local keys = {}
	for _, k in list do
		table.insert(keys, NumberSequenceKeypoint.new(k[1], k[2]))
	end
	return NumberSequence.new(keys)
end
local function gradient(parent: Instance, name: string, rot: number): UIGradient
	local g = Instance.new("UIGradient")
	g.Name = name
	g.Rotation = rot
	g.Parent = parent
	return g
end
-- a tier's paint on one face's parts (the binder's paint() does the same at runtime)
local function paintFace(parts: { [string]: Instance }, tier: string)
	local T = TIERS[tier]
	local l0, l1 = rgb(T.Light[1]), rgb(T.Light[2])
	local b0, b1, b2 = rgb(T.Bottom[1]), rgb(T.Bottom[2]), rgb(T.Bottom[3])
	local p0, p1, white = rgb(T.Pattern[1]), rgb(T.Pattern[2]), Color3.new(1, 1, 1)
	local pa = 1 - T.PatternAlpha
	;(parts.Light :: UIGradient).Color = colours({ { 0, l0 }, { 0.6, l1 }, { 1, l1 } })
	;(parts.Bottom :: UIGradient).Color = colours({ { 0, b0 }, { T.Mid, b1 }, { 1, b2 } })
	;(parts.Pattern :: UIGradient).Color = colours({ { 0, p0 }, { 0.6, p1 }, { 0.66, white }, { 1, white } })
	;(parts.Pattern :: UIGradient).Transparency = alphas({ { 0, pa }, { 0.6, pa }, { 0.66, 0.86 }, { 1, 0.9 } })
	;(parts.Band :: ImageLabel).ImageColor3 = rgb(T.Band)
end
local function paintTitle(title: Instance, tier: string)
	local dark = rgb(TIERS[tier].Stroke)
	for _, label in title:GetChildren() do
		if label:IsA("TextLabel") then
			if label.Name == "Shadow" then
				label.TextColor3 = dark
			end
			local stroke = label:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				stroke.Color = dark
			end
		end
	end
end
-- the sweep band (W2 shine / W8 sheen): a soft white diagonal stripe the binder moves with Offset
local SWEEP = { { 0, 1 }, { 0.38, 1 }, { 0.5, 0.25 }, { 0.62, 1 }, { 1, 1 } }

local isource = import:FindFirstChild("Screen")
assert(isource ~= nil, "import has no Screen")
local iSlot1 = isource:FindFirstChild("Slot1")
local iShadow = iSlot1.Face:FindFirstChildOfClass("UIShadow")
local iShine = iSlot1.Face:FindFirstChild("Shine")
local iTitle = iSlot1:FindFirstChild("Title")
local iKey = iSlot1.Badge:FindFirstChild("Key")
assert(iShadow and iShine and iTitle and iKey, "import parts missing")

local function buildCard(gs: Instance, index: number, tier: string, held: boolean): ImageButton
	local slot = Instance.new("ImageButton")
	slot.Name = "Slot" .. index
	slot.BackgroundTransparency = 1
	slot.BorderSizePixel = 0
	slot.Image = ""
	slot.AutoButtonColor = false
	slot.AnchorPoint = Vector2.new(0.5, 0.5)
	slot.ZIndex = index
	slot.Parent = gs
	-- the square face
	local square = frame("Square", slot, 1)
	local face = frame("Face", square, 1)
	face.BackgroundTransparency = 0
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	face.ClipsDescendants = true
	local light = gradient(face, "UIGradient", 90)
	iShadow:Clone().Parent = face
	local bottom = image("Bottom", face, ART.sq_bottom, 1)
	place(bottom, SQ.Bottom, 100)
	local bottomG = gradient(bottom, "UIGradient", 90)
	local pattern = image("Pattern", face, ART.sq_pattern, 2)
	place(pattern, SQ.Pattern, 100)
	local patternG = gradient(pattern, "UIGradient", 90)
	local band = image("Band", face, ART.sq_band, 3)
	place(band, SQ.Band, 100)
	local shine = iShine:Clone()
	shine.ZIndex = 4
	shine.Parent = face
	local sheen = frame("Sheen", face, 5)
	sheen.BackgroundTransparency = 0
	sheen.BackgroundColor3 = Color3.new(1, 1, 1)
	sheen.Visible = false
	local sg = gradient(sheen, "UIGradient", 20)
	sg.Transparency = alphas(SWEEP)
	sg.Offset = Vector2.new(-1, 0)
	local flash = frame("Flash", face, 6)
	flash.BackgroundColor3 = Color3.fromRGB(255, 75, 75)
	flash.BackgroundTransparency = 1
	paintFace({ Light = light, Bottom = bottomG, Pattern = patternG, Band = band }, tier)
	-- the held face
	local heldFace = frame("Held", slot, 2)
	local fr = image("Frame", heldFace, ART.held_frame, 1)
	place(fr, HELD.Frame, 125)
	local fill = image("Fill", heldFace, ART.held_panel, 2)
	place(fill, HELD.Panel, 125)
	local fillG = gradient(fill, "UIGradient", 90)
	local hb = image("Bottom", heldFace, ART.held_bottom, 3)
	place(hb, HELD.Bottom, 125)
	local hbG = gradient(hb, "UIGradient", 90)
	local hp = image("Pattern", heldFace, ART.held_pattern, 4)
	place(hp, HELD.Panel, 125)
	local hpG = gradient(hp, "UIGradient", 90)
	local hband = image("Band", heldFace, ART.held_band, 5)
	place(hband, HELD.Band, 125)
	local hs = image("Shine", heldFace, ART.held_shine, 6)
	place(hs, HELD.Shine, 125)
	local bandFill = image("BandFill", heldFace, ART.held_band, 7)
	place(bandFill, HELD.Band, 125)
	bandFill.ImageTransparency = 1
	gradient(bandFill, "UIGradient", 0)
	local hsheen = image("Sheen", heldFace, ART.held_panel, 8)
	place(hsheen, HELD.Panel, 125)
	hsheen.Visible = false
	local hsg = gradient(hsheen, "UIGradient", 20)
	hsg.Transparency = alphas(SWEEP)
	hsg.Offset = Vector2.new(-1, 0)
	local hflash = image("Flash", heldFace, ART.held_panel, 9)
	place(hflash, HELD.Panel, 125)
	hflash.ImageColor3 = Color3.fromRGB(255, 75, 75)
	hflash.ImageTransparency = 1
	paintFace({ Light = fillG, Bottom = hbG, Pattern = hpG, Band = hband }, tier)
	-- the gun, the title, the badge
	local render = image("Render", slot, "", 3)
	render.ScaleType = Enum.ScaleType.Fit
	local title = iTitle:Clone()
	title.ZIndex = 4
	title.Parent = slot
	paintTitle(title, tier)
	local badge = frame("Badge", slot, 5)
	local gloss = image("Gloss", badge, ART.badge_gloss, 1)
	gloss.Position = UDim2.fromScale(0.516, 0.5)
	gloss.Size = UDim2.fromScale(1.08, 1.08)
	local key = iKey:Clone()
	key.ZIndex = 2
	key.Parent = badge
	key.Text = tostring(index)
	-- the template shows the drawn row: Slot1 / Slot2 square, Slot3 held
	local unit = if held then 125 else 100
	local shape = if held then HELD else SQ
	place(render, shape.Render, unit)
	place(title, shape.Title, unit)
	place(badge, shape.Badge, unit)
	square.Visible = not held
	heldFace.Visible = held
	return slot
end

local rec = if DRY then nil else CHS:TryBeginRecording("WeaponSlots cards template")
local result
local ok, err = pcall(function()
	local copy = live:Clone()
	copy.Name = NEW
	copy.Enabled = false
	copy:SetAttribute("Version", "TrythisCardsV1")
	copy:SetAttribute("CardsNote", "2026-10-19 WeaponSlots cards (Figma 1098:2766, reference/gameplay_hud_trythis/build/weapons): GunSlots.SlotStyle = Cards. Rollback: swap Drafts.GameplayHUDScreen_TrythisPlates back (build/weapons/rollback.lua)")
	local gs = copy.Screen.GunSlots
	-- the old box (design px) before it changes, for the name's move
	local P, S = gs.Position, gs.Size
	local ar = gs:FindFirstChildOfClass("UIAspectRatioConstraint")
	local w0, h0 = S.X.Scale * 1920, S.Y.Scale * 1080
	if ar ~= nil then
		if w0 / h0 > ar.AspectRatio then
			w0 = h0 * ar.AspectRatio
		else
			h0 = w0 / ar.AspectRatio
		end
	end
	local left0, top0 = P.X.Scale * 1920 - w0 / 2, P.Y.Scale * 1080 - h0 / 2
	-- GunSlots = the Figma group's box
	gs.Position = UDim2.fromScale((BOX.X + W / 2) / 1920, (BOX.Y + H / 2) / 1080)
	gs.Size = UDim2.fromScale(W / 1920, H / 1080)
	if ar ~= nil then
		ar.AspectRatio = W / H
	end
	gs:SetAttribute("SlotStyle", "Cards")
	gs:SetAttribute("FigmaNode", "WeaponSlots 1098:2766")
	-- the old plates and the number row go; the name stays
	for _, name in { "Slot1", "Slot2", "Slot3", "Numbers" } do
		local old = gs:FindFirstChild(name)
		if old ~= nil then
			old:Destroy()
		end
	end
	-- the name: its own px size; the text's right edge 8 px left of Slot1 (x 1510), its bottom on the cards' (1016)
	local name = gs:FindFirstChild("WeaponName") :: GuiObject
	assert(name ~= nil, "no GunSlots.WeaponName")
	local nw, nh = name.Size.X.Scale * w0, name.Size.Y.Scale * h0
	local textFrame = name:FindFirstChild("Legendary") and name.Legendary:FindFirstChild("Text") :: GuiObject?
	local rightK = if textFrame ~= nil then textFrame.Position.X.Scale + textFrame.Size.X.Scale / 2 else 1
	local nLeft = 1510 - rightK * nw
	local nTop = 1016 - nh
	name.Size = UDim2.fromScale(nw / W, nh / H)
	name.Position = UDim2.fromScale((nLeft + nw / 2 - BOX.X) / W, (nTop + nh / 2 - BOX.Y) / H)
	-- the cards as drawn: Slot1 Common at 1518, Slot2 Uncommon at 1638, Slot3 Rare held at 1758 (bottom 1016)
	for index, spec in { { "Common", false, 180, 100 }, { "Uncommon", false, 300, 100 }, { "Rare", true, 420, 125 } } do
		local slot = buildCard(gs, index, spec[1], spec[2])
		local x, w = spec[3], spec[4]
		slot.Size = UDim2.fromScale(w / W, w / H)
		slot.Position = UDim2.fromScale((x + w / 2) / W, (H - w / 2) / H)
	end
	name.ZIndex = 4
	result = string.format("built Drafts.%s: GunSlots %dx%d at (%d, %d); name %.1fx%.1f px (old box %.1fx%.1f at %.1f,%.1f), text right 1510",
		NEW, W, H, BOX.X, BOX.Y, nw, nh, w0, h0, left0, top0)
	if DRY then
		copy:Destroy()
		result = "DRY RUN ok: " .. result
	else
		copy.Parent = drafts
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return result
