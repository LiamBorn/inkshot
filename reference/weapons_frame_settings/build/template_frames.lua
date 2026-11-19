-- Weapons Frame & Settings re-skin (2026-11-07; record reference/weapons_frame_settings/build/CHANGES.md): builds
-- StarterGui.UI.Drafts.GameplayHUDScreen_Frames from a copy of the LIVE UI.GameplayHUDScreen (Design Final, Version
-- FinalV2), so every switch tuned on the live HUD stays. Only three things change, to the Figma "Weapons Frame & Settings"
-- (Splatoon UI > InkShot, 1785:38; import Drafts.WeaponsFrameSettingsScreen_Import):
--   GunSlots.Slot1-3   new Square.Face / Held faces + Badge (CardLook = "Frames"); Render and Title kept as they were
--   GunSlots.WeaponName  each tier's glow Bar picture and its words' gradient (same parts, same box)
--   KeyBar             the four hints as pills (HintLook = "Pills"): Pill (+ Flash), Keycap.Key (+ G's LightClip.Light.KeyDark),
--                      Label.Text; laid out like Trythis.pillRow (the binder lays them out again at bind)
-- The cards keep the live sizes (115 idle / 144 held: the binder's), the name its box, the key row the old row's right
-- edge and 31 px height. Every anchor 0.5, 0.5 except G's LightClip / Light (0.5, 1: the refill grows from the bottom, as
-- on the live caps). Run once in Edit; it refuses to overwrite.
local StarterGui = game:GetService("StarterGui")
local TextService = game:GetService("TextService")
local CHS = game:GetService("ChangeHistoryService")
local UI = StarterGui:FindFirstChild("UI")
local Drafts = UI:FindFirstChild("Drafts")
local NAME = "GameplayHUDScreen_Frames"
assert(Drafts:FindFirstChild(NAME) == nil, "Drafts." .. NAME .. " already exists")
local live = UI:FindFirstChild("GameplayHUDScreen")
assert(live ~= nil and live:GetAttribute("Version") == "FinalV2", "the live template is not FinalV2")

local A = { -- uploads (reference/weapons_frame_settings_figma_export: uploads.json + kit_final/kit.json)
	BackSq = "rbxassetid://76981606484216", -- R6: the square card's Back (white)
	ShadowSq = "rbxassetid://100193245885431", -- K2: Main's drop shadow (0, 2, r6, 35 %)
	MainSq = "rbxassetid://105002821852344", -- K1: Main (white)
	ShadeSq = "rbxassetid://74209350474756", -- R8: dark to the bottom
	TexSq = "rbxassetid://134519060383324", -- R9: halftone
	Outline = "rbxassetid://133340883792980", -- K6: the held card's Back + its 3 px outline (white)
	BackHeld = "rbxassetid://122348714716017", -- K5
	ShadowHeld = "rbxassetid://98925433133026", -- K4
	MainHeld = "rbxassetid://124983412295367", -- K3
	ShadeHeld = "rbxassetid://138315669647030", -- R18
	TexHeld = "rbxassetid://123539868044341", -- R19
	Plate = "rbxassetid://135836072420329", -- R10: the badge (white, painted #050507)
	Bars = {
		Legendary = "rbxassetid://110508230785603", -- R1
		Epic = "rbxassetid://86609389660850", -- R2
		Rare = "rbxassetid://135186498306245", -- R3
		Uncommon = "rbxassetid://94111750921683", -- R4
		Common = "rbxassetid://120607641491207", -- R5
	},
}
local TIERS = { -- Figma RaritiesBackground / RaritiesMain, and the name's gradient (end, middle)
	Common = { Back = "#4d4d4d", Main = "#e9e9e9", Name = { { 233, 233, 233 }, { 77, 77, 77 } } },
	Uncommon = { Back = "#44be5a", Main = "#01f511", Name = { { 1, 245, 17 }, { 68, 190, 90 } } },
	Rare = { Back = "#4467be", Main = "#0192f5", Name = { { 1, 146, 245 }, { 68, 103, 190 } } },
	Epic = { Back = "#7844be", Main = "#bc01f5", Name = { { 188, 1, 245 }, { 120, 68, 190 } } },
	Legendary = { Back = "#c58c3c", Main = "#f58f01", Name = { { 245, 143, 1 }, { 197, 140, 60 } } },
}
local RED = Color3.fromRGB(255, 75, 75)
local WHITE = Color3.new(1, 1, 1)

local gui = live:Clone()
gui.Name = NAME
gui.Enabled = false
gui:SetAttribute("Version", "FinalV3")
gui:SetAttribute("FramesNote", "2026-11-07 Weapons Frame & Settings (Figma 1785:38, reference/weapons_frame_settings/build/CHANGES.md): GunSlots CardLook = Frames (new card faces + badge), WeaponName tier looks, KeyBar HintLook = Pills. Rollback: build/rollback.lua swaps Drafts.GameplayHUDScreen_FinalV2 back")
local screen = gui.Screen
local slots = screen.GunSlots
local bar = screen.KeyBar

local function part(class: string, name: string, parent: Instance, cx: number, cy: number, w: number, h: number, z: number): any
	local p = Instance.new(class)
	p.Name = name
	p.AnchorPoint = Vector2.new(0.5, 0.5)
	p.Position = UDim2.fromScale(cx, cy)
	p.Size = UDim2.fromScale(w, h)
	p.BackgroundTransparency = 1
	p.BorderSizePixel = 0
	p.ZIndex = z
	if p:IsA("ImageLabel") then
		p.ScaleType = Enum.ScaleType.Stretch
	end
	p.Parent = parent
	return p
end
-- a picture laid at a design box (centre x, centre y, w, h) of a face `size` px wide
local function pic(name: string, parent: Instance, image: string, box: { number }, size: number, z: number, color: Color3?): ImageLabel
	local p = part("ImageLabel", name, parent, box[1] / size, box[2] / size, box[3] / size, box[4] / size, z)
	p.Image = image
	p.ImageColor3 = color or WHITE
	return p
end
local function sheenGradient(parent: Instance)
	local g = Instance.new("UIGradient")
	g.Rotation = 20
	g.Offset = Vector2.new(-1, 0)
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.38, 1),
		NumberSequenceKeypoint.new(0.5, 0.25),
		NumberSequenceKeypoint.new(0.62, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = parent
end

------------------------------------------------------------------------------------------------ the cards
slots:SetAttribute("CardLook", "Frames")
slots:SetAttribute("FigmaNode", "WeaponSlots 1098:2766; faces / badge since 2026-11-07: Weapons Frame & Settings 1785:38")
local SQ = { Main = { 55, 55, 106, 106 } }
local HD = { Main = { 60, 60.2, 116, 116 } }
local drawn = { "Common", "Rare", "Legendary" } -- as Figma draws them (the binder paints each card in its gun's rarity)
local built = {}
for index = 1, 3 do
	local button = slots:FindFirstChild("Slot" .. index)
	for _, old in { "Square", "Held", "Badge" } do
		local o = button:FindFirstChild(old)
		if o then
			o:Destroy()
		end
	end
	local T = TIERS[drawn[index]]
	local back, main = Color3.fromHex(T.Back), Color3.fromHex(T.Main)
	-- the square (idle) face: Figma NonSelected, 110 px
	local square = part("Frame", "Square", button, 0.5, 0.5, 1, 1, 1)
	local face = part("Frame", "Face", square, 0.5, 0.5, 1, 1, 1)
	pic("Back", face, A.BackSq, { 55, 55, 112, 112 }, 110, 1, back)
	pic("MainShadow", face, A.ShadowSq, { 55, 57, 118, 118 }, 110, 2)
	pic("Main", face, A.MainSq, SQ.Main, 110, 3, main)
	pic("Shade", face, A.ShadeSq, { 55, 55, 106, 106 }, 110, 4)
	pic("Texture", face, A.TexSq, { 55, 55, 106, 106 }, 110, 5)
	local sqSheen = pic("Sheen", face, A.MainSq, SQ.Main, 110, 6)
	sqSheen.Visible = false
	sheenGradient(sqSheen)
	local sqFlash = pic("Flash", face, A.MainSq, SQ.Main, 110, 7, RED)
	sqFlash.ImageTransparency = 1
	-- the held face: Figma Selected, 120 px, the white outline round its Back
	local held = part("Frame", "Held", button, 0.5, 0.5, 1, 1, 2)
	pic("Outline", held, A.Outline, { 60.08, 60.15, 128.5, 128.5 }, 120, 1)
	pic("Back", held, A.BackHeld, { 60, 60, 122, 122 }, 120, 2, back)
	pic("MainShadow", held, A.ShadowHeld, { 60, 62.45, 128, 127.5 }, 120, 3)
	pic("Main", held, A.MainHeld, HD.Main, 120, 4, main)
	pic("Shade", held, A.ShadeHeld, { 60.1, 60.2, 116, 116 }, 120, 5)
	pic("Texture", held, A.TexHeld, { 60.1, 60.2, 116, 116 }, 120, 6)
	-- (W4) the reload fill: a strip of Main's shape near the card's bottom (rows 197-212 of the 232 px picture)
	local fill = pic("BandFill", held, A.MainHeld, { 60, 104.45, 116, 7.5 }, 120, 7)
	fill.ImageRectOffset = Vector2.new(0, 197)
	fill.ImageRectSize = Vector2.new(232, 15)
	fill.ImageTransparency = 1
	local fillG = Instance.new("UIGradient")
	fillG.Parent = fill
	local heldSheen = pic("Sheen", held, A.MainHeld, HD.Main, 120, 8)
	heldSheen.Visible = false
	sheenGradient(heldSheen)
	local heldFlash = pic("Flash", held, A.MainHeld, HD.Main, 120, 9, RED)
	heldFlash.ImageTransparency = 1
	-- Slot3 shows the held face in the Edit view, as before (the binder starts every card square)
	square.Visible = index ~= 3
	held.Visible = index == 3
	-- the badge: the black plate inside the face's top-right corner, the key's words in white
	local b = if index == 3 then { 106.4 / 120, 14.4 / 120, 21.4 / 120, 22.5 / 120 } else { 97.5 / 110, 12.7 / 110, 19 / 110, 19.4 / 110 }
	local badge = part("Frame", "Badge", button, b[1], b[2], b[3], b[4], 5)
	local plate = part("ImageLabel", "Plate", badge, 0.5, 10 / 19.4, 21 / 19, 22 / 19.4, 1)
	plate.Image = A.Plate
	plate.ImageColor3 = Color3.fromRGB(5, 5, 7)
	local key = part("TextLabel", "Key", badge, 0.5, 0.5, 24.1 / 19, 19.6 / 19.4, 2)
	key.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	key.TextColor3 = WHITE
	key.TextScaled = true
	key.Text = tostring(index)
	key:SetAttribute("FitLine", true)
	table.insert(built, button.Name)
end

------------------------------------------------------------------------------------------------ the weapon name
local names = slots:FindFirstChild("WeaponName")
names:SetAttribute("FigmaNode", "Rarities 1791:706 (Weapons Frame & Settings 1785:38), 2026-11-07")
names:SetAttribute("GradientFit", true) -- (GameplayHUDNew.showName) the tier gradient across the words, as Figma draws it
for tier, T in TIERS do
	local state = names:FindFirstChild(tier)
	local barImage = state:FindFirstChild("Bar")
	barImage.Image = A.Bars[tier]
	local g = state.Text.Text:FindFirstChildOfClass("UIGradient")
	local e, m = Color3.fromRGB(table.unpack(T.Name[1])), Color3.fromRGB(table.unpack(T.Name[2]))
	g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, e), ColorSequenceKeypoint.new(0.5, m), ColorSequenceKeypoint.new(1, e) })
end

------------------------------------------------------------------------------------------------ the key hints
local K = 31 / 26
local P = { Height = 41, PillY = 23, PillH = 26, KeyY = 20.7, KeyTs = 39.6, LabelY = 24, LabelTs = 17.3, KeyGap = 4, MinW = 120, PadR = 16, Gap = 16 }
local BAR_W, BAR_H = 720, 41 * K -- design px; right edge at the old row's x 1883, the pill on its centre line y 1044.5
local top = 1044.5 - P.PillY * K
bar.Position = UDim2.fromScale((1883 - BAR_W / 2) / 1920, (top + BAR_H / 2) / 1080)
bar.Size = UDim2.fromScale(BAR_W / 1920, BAR_H / 1080)
bar:FindFirstChildOfClass("UIAspectRatioConstraint").AspectRatio = BAR_W / BAR_H
bar:SetAttribute("HintLook", "Pills")
bar:SetAttribute("DesignW", BAR_W)
bar:SetAttribute("DesignH", BAR_H)
bar:SetAttribute("FigmaNode", "Key Hints 1785:452 (Weapons Frame & Settings 1785:38), 2026-11-07")
local function width(text: string, size: number): number
	return TextService:GetTextSize(text, math.ceil(size), Enum.Font.FredokaOne, Vector2.new(4096, 4096)).X
end
local ROWS = { -- the live order, left to right; the keyboard words (the binder reads the keys in force)
	{ "SettingsBtn", "K", "Settings" },
	{ "BoardBtn", "TAB", "Leaderboard" },
	{ "GrenadeBtn", "G", "Grenade" },
	{ "LobbyBtn", "L", "Lobby" },
}
local right = BAR_W
local layout = {}
for index = #ROWS, 1, -1 do
	local row = ROWS[index]
	local keyW, labelW = width(row[2], P.KeyTs), width(row[3], P.LabelTs)
	local labelX = keyW + P.KeyGap
	local w = math.max(P.MinW, labelX + labelW + 2 + P.PadR) * K
	layout[index] = { Centre = right - w / 2, W = w, KeyW = (keyW + 6) * K, LabelX = labelX * K, LabelW = (labelW + 2) * K }
	right -= w + P.Gap * K
end
local function stroke(parent: Instance, color: Color3, thickness: number, text: boolean)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.LineJoinMode = Enum.LineJoinMode.Round
	s:SetAttribute("BaseThickness", thickness)
	if text then
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	else
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		pcall(function()
			(s :: any).BorderStrokePosition = Enum.BorderStrokePosition.Inner
		end)
	end
	s.Parent = parent
end
local function keyLabel(name: string, parent: Instance, text: string, color: Color3, z: number): TextLabel
	local l = part("TextLabel", name, parent, 0.5, 0.5, 1, 1, z)
	l.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	l.Text = text
	l.TextColor3 = color
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l:SetAttribute("FitLine", true)
	stroke(l, Color3.fromRGB(5, 5, 7), 2.5 * K, true)
	return l
end
local hints = {}
for index, row in ROWS do
	local button = bar:FindFirstChild(row[1])
	for _, old in { "Label", "Keycap" } do
		local o = button:FindFirstChild(old)
		if o then
			o:Destroy()
		end
	end
	local L = layout[index]
	local w = L.W
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(L.Centre / BAR_W, 0.5)
	button.Size = UDim2.fromScale(w / BAR_W, 1)
	button:SetAttribute("DW", w)
	button:SetAttribute("DH", BAR_H)
	button:SetAttribute("DX", 1883 - BAR_W + L.Centre - w / 2)
	button:SetAttribute("DY", top)
	button:SetAttribute("PadShift", 0) -- the binder works it out from the words (Trythis._layoutPills)
	-- the pill and its flash (refused red / G ready white)
	local pill = part("Frame", "Pill", button, 0.5, P.PillY / P.Height, 1, P.PillH / P.Height, 1)
	pill.BackgroundColor3 = Color3.fromRGB(5, 5, 7)
	pill.BackgroundTransparency = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = pill
	stroke(pill, Color3.fromRGB(43, 46, 53), 1 * K, false)
	local flash = part("Frame", "Flash", pill, 0.5, 0.5, 1, 1, 2)
	flash.BackgroundColor3 = WHITE
	flash.BackgroundTransparency = 1
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(0.5, 0)
	fc.Parent = flash
	-- the key letter over the pill's left end
	local cap = part("Frame", "Keycap", button, L.KeyW / 2 / w, P.KeyY / P.Height, L.KeyW / w, P.KeyTs / P.Height, 3)
	if row[1] == "GrenadeBtn" then
		-- (H4) the grey letter fills with a white copy from the bottom while the grenade recharges
		keyLabel("Key", cap, row[2], Color3.fromRGB(128, 128, 138), 1)
		local clip = part("Frame", "LightClip", cap, 0.5, 1, 1, 1, 2)
		clip.AnchorPoint = Vector2.new(0.5, 1)
		clip.ClipsDescendants = true
		local light = part("Frame", "Light", clip, 0.5, 1, 1, 1, 1)
		light.AnchorPoint = Vector2.new(0.5, 1)
		keyLabel("KeyDark", light, row[2], WHITE, 1)
	else
		keyLabel("Key", cap, row[2], WHITE, 1)
	end
	-- the label after the key's words
	local label = part("Frame", "Label", button, (L.LabelX + L.LabelW / 2) / w, P.LabelY / P.Height, L.LabelW / w, P.LabelTs / P.Height, 4)
	local text = part("TextLabel", "Text", label, 0.5, 0.5, 1, 1, 1)
	text.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	text.Text = row[3]
	text.TextColor3 = Color3.fromRGB(238, 238, 238)
	text.TextScaled = true
	text.TextXAlignment = Enum.TextXAlignment.Left
	text:SetAttribute("FitLine", true)
	table.insert(hints, string.format("%s W %.1f key %.1f label %.1f", row[1], w, L.KeyW, L.LabelW))
end

------------------------------------------------------------------------------------------------ checks + place
local off = {}
for _, d in slots:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		table.insert(off, d:GetFullName())
	end
end
for _, d in bar:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) and d.Name ~= "LightClip" and d.Name ~= "Light" then
		table.insert(off, d:GetFullName())
	end
end
local rec = CHS:TryBeginRecording("Weapons Frame & Settings template")
gui.Parent = Drafts
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return string.format("Drafts.%s built (Version %s): cards %s | hints: %s | row left x %.1f | anchors off (besides G's LightClip / Light): %d %s",
	NAME, tostring(gui:GetAttribute("Version")), table.concat(built, ","), table.concat(hints, "; "), 1883 - BAR_W + right + P.Gap * K, #off, table.concat(off, ", "))
