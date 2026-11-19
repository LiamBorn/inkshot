--[[
	Group 356 → the LIVE match HUD (WIP place, user request 2026-10-05: "Make Group 356 the live gameplay HUD").

	Builds a new StarterGui.UI.GameplayHUDScreen from Figma Group 356 (node 377:1386) in the part names
	MatchHud's GameplayScreen reads, then swaps it in:
	  * the live Group 353 screen moves to StarterGui.UI.Drafts.GameplayHUDScreen_Group353 (backup);
	  * the new screen takes the name GameplayHUDScreen (Keys.UiScreens / ScreenPolicy / specs stay valid);
	  * Drafts.GameplayHUDScreen_Group356 (the plain import) is removed: it became this screen.

	Team colours: the score splats, their droplets and the ten kill-bar splats are WHITE art (greyscale shading
	made in Figma from the lime art); GameplayScreen paints them in each team's ink at runtime (TeamColors). Their
	glosses are separate white layers ("Gloss"), never painted. The timer splat stays grey.
	Kill feed: the Group 353 feed (user: "use the one that is currently in it"), cloned unchanged, scaled to 80 %
	under the mode name on the right.
	Every GuiObject has AnchorPoint (0.5, 0.5) (user request for Group 356), except inside the cloned kill feed,
	whose rows GameplayScreen moves by their top-left corner.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local StarterGui = game:GetService("StarterGui")

local DW, DH = 1920, 1080
local A = {
	PlateBase = "rbxassetid://79465849305872", -- white score splat (Group 362's shape; Group 361 is the same)
	PlateGloss = "rbxassetid://102845049113686",
	Droplet = "rbxassetid://129144807247218", -- white droplet
	CardBase = "rbxassetid://121024666463693", -- white kill-bar splat (the lime cell's shape)
	CardGloss = "rbxassetid://95487296200904",
	TimerSplat = "rbxassetid://76834700374594", -- grey, as designed
	Reticle = "rbxassetid://139561836166974",
	Weapon = "rbxassetid://93883784854261", -- placeholder: the game shows the weapon's model
	Avatar = "rbxassetid://106606941741937", -- placeholder: the game shows the player's headshot
	Dead = "rbxassetid://92913305221065", -- the splatted cross (Group 307's)
}

local OUTLINE = Color3.fromRGB(10, 7, 18)
local WHITE = Color3.new(1, 1, 1)
local KEY_TEXT = Color3.fromRGB(28, 23, 51)
local DARK = { { 0, Color3.fromRGB(13, 10, 24) }, { 1, Color3.fromRGB(27, 22, 49) } }
-- the lime fill's shading in grey (255 / 235 / 180): the game sets the colour (ink, health)
local GREY_FILL = { { 0, WHITE }, { 0.45, Color3.fromRGB(235, 235, 235) }, { 1, Color3.fromRGB(180, 180, 180) } }
local ORANGE_FILL = { { 0, Color3.fromRGB(255, 174, 82) }, { 0.45, Color3.fromRGB(255, 138, 31) }, { 1, Color3.fromRGB(221, 86, 11) } }
local KEYCAP_FILL = { { 0, WHITE }, { 1, Color3.fromRGB(222, 218, 240) } }
local POINTS_FILL = { { 0, Color3.fromRGB(255, 232, 119) }, { 0.45, Color3.fromRGB(255, 210, 58) }, { 1, Color3.fromRGB(240, 165, 22) } }
local CENTER = Vector2.new(0.5, 0.5)
local FREDOKA = { face = Font.fromEnum(Enum.Font.FredokaOne), line = 1.155, nudge = 1.15 / 65 }

local ui = StarterGui:FindFirstChild("UI")
assert(ui ~= nil, "StarterGui.UI is missing")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "StarterGui.UI.Drafts is missing")
local old = ui:FindFirstChild("GameplayHUDScreen")
assert(old ~= nil and old:IsA("ScreenGui"), "StarterGui.UI.GameplayHUDScreen is missing")
assert(string.find(tostring(old:GetAttribute("FigmaNode")), "Group 353", 1, true) ~= nil, "the live HUD is not the Group 353 screen")
assert(drafts:FindFirstChild("GameplayHUDScreen_Group353") == nil, "Drafts.GameplayHUDScreen_Group353 already exists")
local oldFeed = old:FindFirstChild("Screen") and old.Screen:FindFirstChild("KillFeed")
assert(oldFeed ~= nil, "the live HUD has no Screen.KillFeed")
local scalerSource = ui:FindFirstChild("LoadoutScreen") and ui.LoadoutScreen:FindFirstChild("Scaler")
assert(scalerSource ~= nil, "StarterGui.UI.LoadoutScreen.Scaler is missing")

local recording = ChangeHistoryService:TryBeginRecording("Group 356 becomes the live GameplayHUDScreen")

type Rect = { x: number, y: number, w: number, h: number }
local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = x, y = y, w = w, h = h }
end

local function designAttributes(instance: Instance, r: Rect)
	instance:SetAttribute("DX", r.x)
	instance:SetAttribute("DY", r.y)
	instance:SetAttribute("DW", r.w)
	instance:SetAttribute("DH", r.h)
end

-- Centre-anchored placement of design rect `r` inside a parent whose design rect is `p`.
local function place(item: GuiObject, r: Rect, p: Rect)
	item.AnchorPoint = CENTER
	item.Position = UDim2.fromScale((r.x + r.w / 2 - p.x) / p.w, (r.y + r.h / 2 - p.y) / p.h)
	item.Size = UDim2.fromScale(r.w / p.w, r.h / p.h)
	designAttributes(item, r)
end

local function fill(item: GuiObject)
	item.AnchorPoint = CENTER
	item.Position = UDim2.fromScale(0.5, 0.5)
	item.Size = UDim2.fromScale(1, 1)
end

local function corner(parent: Instance, radius: number, w: number, h: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(math.min(radius / math.min(w, h), 0.5), 0)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, width: number, transparency: number?, contextual: boolean?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = width
	s.Transparency = transparency or 0
	s.LineJoinMode = Enum.LineJoinMode.Round
	if contextual then
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	else
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		pcall(function()
			(s :: any).BorderStrokePosition = Enum.BorderStrokePosition.Outer
		end)
	end
	s:SetAttribute("BaseThickness", width)
	s.Parent = parent
end

-- A Figma drop shadow; Spread = 2 × the outer outline (a UIShadow ignores the UIStroke, Figma's does not).
local function shadow(parent: Instance, color: Color3, transparency: number, offsetY: number, outline: number)
	local spread = 2 * outline
	local s = Instance.new("UIShadow")
	s.Name = "DropShadow"
	s.Color = color
	s.Transparency = transparency
	s.BlurRadius = UDim.new(0, 0)
	s.Offset = UDim2.fromOffset(0, math.round(offsetY))
	s.Spread = UDim2.fromOffset(math.round(spread), math.round(spread))
	s:SetAttribute("BaseBlur", 0)
	s:SetAttribute("BaseOffset", Vector2.new(0, offsetY))
	s:SetAttribute("BaseSpread", spread)
	s.Parent = parent
end

local function gradient(parent: Instance, keypoints: { { any } })
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	local points = {}
	for _, k in keypoints do
		table.insert(points, ColorSequenceKeypoint.new(k[1], k[2]))
	end
	g.Color = ColorSequence.new(points)
	g.Parent = parent
end

local function aspect(parent: Instance, ratio: number)
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = ratio
	a.AspectType = Enum.AspectType.FitWithinMaxSize
	a.DominantAxis = Enum.DominantAxis.Width
	a.Parent = parent
end

local function frame(name: string, parent: Instance, r: Rect, p: Rect, z: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.ZIndex = z or 1
	place(f, r, p)
	f.Parent = parent
	return f
end

local function panel(name: string, parent: Instance, r: Rect, p: Rect, z: number, keypoints, radius: number, outline: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = WHITE
	f.BorderSizePixel = 0
	f.ZIndex = z
	place(f, r, p)
	corner(f, radius, r.w, r.h)
	gradient(f, keypoints)
	if outline then
		stroke(f, OUTLINE, outline)
	end
	f.Parent = parent
	return f
end

local function gloss(parent: Instance, r: Rect, p: Rect, transparency: number, radius: number)
	local g = Instance.new("Frame")
	g.Name = "Gloss"
	g.BackgroundColor3 = WHITE
	g.BackgroundTransparency = transparency
	g.BorderSizePixel = 0
	g.ZIndex = 1
	place(g, r, p)
	corner(g, radius, r.w, r.h)
	g.Parent = parent
end

local function image(name: string, parent: Instance, asset: string, r: Rect, p: Rect, z: number, props: { [string]: any }?): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Name = name
	img.BackgroundTransparency = 1
	img.Image = asset
	img.ScaleType = Enum.ScaleType.Stretch
	img.ZIndex = z
	place(img, r, p)
	if props then
		for key, value in props do
			(img :: any)[key] = value
		end
	end
	img.Parent = parent
	return img
end

type TextOptions = {
	color: Color3?,
	gradient: { { any } }?,
	stroke: number?,
	shadowY: number?,
	align: Enum.TextXAlignment?,
	room: number?,
	z: number?,
	single: boolean?,
}

-- One line of Fredoka text over the Figma box `box`: a Frame `name` { Shadow, Text } (or one TextLabel).
-- FitLine (UiScale): drawn past Roblox's 100 px text cap on big screens, like every live HUD label.
local function text(parent: Instance, name: string, value: string, size: number, box: Rect, p: Rect, o: TextOptions): GuiObject
	local font = FREDOKA
	local line = size * font.line
	local align = o.align or Enum.TextXAlignment.Center
	local width = box.w + (o.room or 0)
	local x = box.x
	if align == Enum.TextXAlignment.Center then
		x = box.x + box.w / 2 - width / 2
	elseif align == Enum.TextXAlignment.Right then
		x = box.x + box.w - width
	end
	local r = rect(x, box.y + box.h / 2 + size * font.nudge - line / 2, width, line)
	local z = o.z or 1

	local function label(labelName: string, color: Color3, labelZ: number): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = labelName
		t.BackgroundTransparency = 1
		t.FontFace = font.face
		t.Text = value
		t.TextColor3 = color
		t.TextXAlignment = align
		t.TextYAlignment = Enum.TextYAlignment.Center
		t.TextScaled = true
		t.ZIndex = labelZ
		t:SetAttribute("FitLine", true)
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 100
		cap.Parent = t
		if o.stroke then
			stroke(t, OUTLINE, o.stroke, 0, true)
		end
		return t
	end

	if o.single then
		local t = label(name, o.color or WHITE, z)
		place(t, r, p)
		t.Parent = parent
		return t
	end
	local block = Instance.new("Frame")
	block.Name = name
	block.BackgroundTransparency = 1
	block.ZIndex = z
	place(block, r, p)
	block.Parent = parent
	if o.shadowY then
		local s = label("Shadow", OUTLINE, 1)
		fill(s)
		s.Position = UDim2.fromScale(0.5, 0.5 + o.shadowY / line)
		s.Parent = block
	end
	local t = label("Text", if o.gradient then WHITE else (o.color or WHITE), 2)
	fill(t)
	if o.gradient then
		gradient(t, o.gradient)
	end
	t.Parent = block
	return block
end

local function keycap(parent: Instance, key: string, r: Rect, p: Rect, z: number, radius: number, keySize: number)
	local f = panel("Keycap", parent, r, p, z, KEYCAP_FILL, radius, 3)
	shadow(f, Color3.fromRGB(93, 86, 126), 0, 3, 3)
	text(f, "Key", key, keySize, rect(r.x + 3, r.y, r.w - 6, r.h), r, { single = true, color = KEY_TEXT, z = 1 })
	return f
end

local function keyRow(parent: Instance, p: Rect, name: string, label: string, key: string, row: Rect, labelBox: Rect, cap: Rect, capRadius: number?)
	local f = frame(name, parent, row, p, 1)
	text(f, "Label", label, 30, labelBox, row, { stroke = 3.3, shadowY = 2, align = Enum.TextXAlignment.Right, room = 120, z = 1 })
	keycap(f, key, cap, row, 2, capRadius or 10, 26)
	return f
end

------------------------------------------------------------------------------------------------
-- Screen
------------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "GameplayHUDScreen_Building"
for _, property in { "DisplayOrder", "IgnoreGuiInset", "ScreenInsets", "ZIndexBehavior", "ResetOnSpawn", "Enabled", "ClipToDeviceSafeArea", "SafeAreaCompatibility" } do
	pcall(function()
		(gui :: any)[property] = (old :: any)[property]
	end)
end
for name, value in old:GetAttributes() do
	gui:SetAttribute(name, value)
end
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)
gui:SetAttribute("FigmaNode", "Splatoon UI › Gameplay HUD › Group 356 (377:1386)")
gui:SetAttribute("TeamColors", true)

local scaler = Instance.new("LocalScript")
scaler.Name = "Scaler"
scaler.Parent = gui
local sourceText = scalerSource.Source:gsub("LoadoutScreen", "GameplayHUDScreen", 1):gsub("%(CloseBtn%)", "(none in this HUD)", 1)
ScriptEditorService:UpdateSourceAsync(scaler, function()
	return sourceText
end)

local SCREEN = rect(0, 0, DW, DH)
local screen = Instance.new("Frame")
screen.Name = "Screen"
screen.BackgroundTransparency = 1
fill(screen)
designAttributes(screen, SCREEN)
screen.Parent = gui

local function section(name: string, r: Rect, z: number?): Frame
	local f = frame(name, screen, r, SCREEN, z)
	aspect(f, r.w / r.h)
	return f
end

-- ModeLabel (right of the scores): GameplayScreen writes the mode name; it grows to the right ----------
do
	local R = rect(1410, 71, 416, 39)
	local s = section("ModeLabel", R, 2)
	text(s, "Mode", "TEAM DEATHMATCH", 32, rect(1410, 71, 296, 39), R, { stroke = 3.6, shadowY = 2, align = Enum.TextXAlignment.Left, room = 120, z = 1 })
end

-- Top: goal, the score splats + timer, and the top-10 kill bar ------------------------------------------
do
	local R = rect(214, 0, 1492, 380)
	local s = section("Top", R, 2)

	-- the goal (Top.GoalLabel.Goal), left of the scores; in capitals as designed, it grows to the left
	local GOAL = rect(185, 72.58, 322, 36.96)
	local goalLabel = frame("GoalLabel", s, GOAL, R, 3)
	text(goalLabel, "Goal", "FIRST TO 200!", 32, rect(305, 71, 202, 39), GOAL, { stroke = 3.6, shadowY = 2, align = Enum.TextXAlignment.Right, room = 120, z = 1 })

	local BAR = rect(360, 23, 1200, 190)
	local bar = frame("TopBar", s, BAR, R, 2)
	-- the viewer's team left (LimeScore), the other right (MagentaScore): white splats painted in team ink
	for _, spec in {
		{ "LimeScore", 521, 11.001, rect(630.57, 69.69, 46, 61), { { 616, 159 }, { 696, 159 }, { 719, 32 }, { 531, 124 } }, 2 },
		{ "MagentaScore", 1130, 10.001, rect(1239.57, 68.69, 46, 61), { { 1142.001, 129 }, { 1232.001, 157 }, { 1296.001, 158 }, { 1331.001, 32 } }, 1 },
	} do
		local r = rect(spec[2], spec[3], 266.5, 179.5)
		local side = frame(spec[1], bar, r, BAR, spec[6])
		image("Blob", side, A.PlateBase, r, r, 1)
		image("Gloss", side, A.PlateGloss, rect(r.x + 3, r.y + 2.999, 260.5, 173.5), r, 2)
		for index, at in spec[5] do
			image("Drip" .. index, side, A.Droplet, rect(at[1], at[2], 16, 15.5), r, 3)
		end
		text(side, "Score", "19", 50, spec[4], r, { stroke = 5.6, shadowY = 4, room = 90, z = 4 })
	end
	do
		local r = rect(798, 11.001, 321, 179)
		local timer = frame("Timer", bar, r, BAR, 3)
		image("Splat", timer, A.TimerSplat, r, r, 1)
		text(timer, "Time", "3:05", 55, rect(907, 65, 102, 67), r, { stroke = 5.6, shadowY = 4, room = 90, z = 2 })
	end

	-- the kill bar: ten cards, evenly spaced and centred (GameplayScreen moves them to their rank's slot:
	-- LimePlayer1..5 then MagentaPlayer1..5 = slots 1..10, painted in each player's team ink)
	local STEP, LEFT, TOP = 124, 327, 187
	local ROSTER = rect(LEFT, TOP, 9 * STEP + 150, 184)
	local roster = frame("Roster", s, ROSTER, R, 1)
	for slot = 1, 10 do
		local x = LEFT + (slot - 1) * STEP
		local r = rect(x, TOP, 150, 150)
		local name = if slot <= 5 then "LimePlayer" .. slot else "MagentaPlayer" .. (slot - 5)
		local card = frame(name, roster, r, ROSTER, 1)
		card.LayoutOrder = slot
		image("Blob", card, A.CardBase, r, r, 1)
		image("Gloss", card, A.CardGloss, r, r, 2)
		-- the dark socket (the game clears its plate: faces sit straight on the splat, user request 2026-10-04)
		local WELL = rect(x + 50, TOP + 50, 50, 50)
		panel("Well", card, WELL, r, 3, { { 0, Color3.fromRGB(11, 8, 22) }, { 1, Color3.fromRGB(25, 20, 48) } }, 25, 3)
		-- the face: the game fills the well with the player's headshot (round)
		local face = image("Weapon", card, A.Avatar, WELL, r, 4, { ScaleType = Enum.ScaleType.Crop })
		corner(face, 25, 50, 50)
		image("Dead", card, A.Dead, rect(x + 54, TOP + 54, 42, 42), r, 5, { ScaleType = Enum.ScaleType.Fit, Visible = false })
		text(card, "Rank", if slot == 1 then "#1" else "#" .. slot, 24, rect(x + 18, TOP + 4, 31, 29), r, { stroke = 2.7, shadowY = 2, room = 30, z = 6 })
		text(card, "Score", "31", 32, rect(x + 63, TOP + 144, 31, 39), r, { stroke = 3.6, shadowY = 2, room = 30, z = 6 })
	end
end

-- KillFeed: the current live feed (Group 353), unchanged inside, at 80 % under the mode name --------------
do
	local R = rect(1602, 120, 290.4, 84.8)
	local feed = oldFeed:Clone()
	feed.AnchorPoint = CENTER
	feed.Position = UDim2.fromScale((R.x + R.w / 2) / DW, (R.y + R.h / 2) / DH)
	feed.Size = UDim2.fromScale(R.w / DW, R.h / DH)
	feed.ZIndex = 3
	designAttributes(feed, R)
	feed.Parent = screen
end

-- Crosshair (screen centre): reticle, ink tank (the game sets its fill's ink colour), "+Np" ---------------
do
	local R = rect(860, 440, 200, 200) -- square, centred on the screen centre (InkWarning lays out in it)
	local s = section("Crosshair", R, 2)
	image("Reticle", s, A.Reticle, rect(910, 490, 100, 100), R, 1, { ScaleType = Enum.ScaleType.Fit })
	local TANK = rect(1016, 457, 26, 124)
	local tank = panel("InkTank", s, TANK, R, 1, DARK, 13, 3)
	local FILL = rect(1016, 494, 26, 87)
	local f = panel("Fill", tank, FILL, TANK, 1, GREY_FILL, 13)
	f.BackgroundColor3 = Color3.fromRGB(174, 238, 34) -- the design's lime until the game sets the ink
	gloss(f, rect(1022, 502, 5, 71), FILL, 0.6, 2.5)
	local POINTS = rect(978, 579, 55, 41)
	local points = frame("Points", s, POINTS, R, 3)
	text(points, "Label", "+2p", 34, POINTS, POINTS, { gradient = POINTS_FILL, stroke = 3.8, shadowY = 2, room = 40 })
	-- where the game writes the ammo ("28 | 90") and its reload bar: under the "+Np"
	frame("AmmoSlot", s, rect(900, 624, 120, 32), R, 2)
end

-- Killstreak (left): the special's charge, "Ready (F)" when full -------------------------------------------
do
	local R = rect(35, 340, 150, 560)
	local s = section("Killstreak", R, 1)
	local BAR = rect(95, 370, 30, 450)
	local bar = panel("Bar", s, BAR, R, 1, DARK, 15, 4)
	shadow(bar, Color3.new(0, 0, 0), 0.5, 4, 4)
	local FILL = rect(95, 668, 30, 152)
	local f = panel("Fill", bar, FILL, BAR, 1, ORANGE_FILL, 15)
	gloss(f, rect(102, 680, 6, 128), FILL, 0.45, 3)
	text(s, "Label", "Ready (F)", 35, rect(34, 831, 153, 42), R, { color = Color3.fromRGB(255, 138, 31), stroke = 2.7, shadowY = 2, room = 40, z = 2 })
end

-- Controls (right): key hints (Emote / Slide / Inspect are not in the game yet: the game hides them) ------
do
	local R = rect(1718, 298, 168, 226)
	local s = section("Controls", R, 1)
	keyRow(s, R, "EmoteKey", "Emote", "B", rect(1740, 298, 146, 46), rect(1740, 303, 88, 36), rect(1840, 298, 46, 46))
	keyRow(s, R, "SettingsKey", "Settings", "K", rect(1718, 358, 168, 46), rect(1718, 363, 110, 36), rect(1840, 358, 46, 46))
	keyRow(s, R, "SlideKey", "Slide", "C", rect(1762, 418, 124, 46), rect(1762, 423, 66, 36), rect(1840, 418, 46, 46))
	keyRow(s, R, "InspectKey", "Inspect", "V", rect(1730, 478, 156, 46), rect(1730, 483, 98, 36), rect(1840, 478, 46, 46))
end

-- Loadout (right): the three weapon slots (Primary / Secondary / Utility), each the icon box + its key cap. The game
-- shows each weapon's model over the slot's Well (drawn at 1.45 x the well = the design's icon box), raises the
-- active one, and on touch moves the loadout to the bottom centre as a row (GameplayScreen._layoutLoadout)
do
	local R = rect(1724, 587, 162, 356)
	local s = section("Loadout", R, 1)
	for index, y in { 577, 703, 829 } do
		local icon = rect(1724, y + 10, 104, 104)
		local r = rect(1724, y + 10, 162, 104)
		local btn = Instance.new("ImageButton")
		btn.Name = "Item" .. index .. "Btn"
		btn.BackgroundTransparency = 1
		btn.Image = ""
		btn.AutoButtonColor = false
		btn.LayoutOrder = index
		btn.ZIndex = 1
		place(btn, r, R)
		btn.Parent = s
		image("Weapon", btn, A.Weapon, icon, r, 1, { ScaleType = Enum.ScaleType.Fit })
		local wellSize = icon.w / 1.45
		frame("Well", btn, rect(icon.x + icon.w / 2 - wellSize / 2, icon.y + icon.h / 2 - wellSize / 2, wellSize, wellSize), r, 2)
		keycap(btn, tostring(index), rect(1838, y + 38, 48, 48), r, 3, 11, 27)
	end
end

-- ToastSlot: where GameplayScreen shows its call-outs ("1 MINUTE LEFT!"), under the kill bar
frame("ToastSlot", screen, rect(557, 385, 806, 45), SCREEN, 1)

-- Actions (bottom right): Scoreboard and Quick Melee as designed (not in the game yet: hidden while playing),
-- plus Reload and Map in the same style at the edge (the game's keys; the low-ink warning copies Reload's cap)
do
	local R = rect(1070, 997, 824, 46)
	local s = section("Actions", R, 1)
	keyRow(s, R, "ScoreboardKey", "Scoreboard", "TAB", rect(1070, 997, 240, 46), rect(1070, 1002, 155, 36), rect(1237, 997, 73, 46))
	keyRow(s, R, "QuickMeleeKey", "Quick Melee", "F", rect(1340, 997, 225, 46), rect(1340, 1002, 167, 36), rect(1519, 997, 46, 46))
	keyRow(s, R, "ReloadKey", "Reload", "R", rect(1595, 997, 151, 46), rect(1595, 1002, 93, 36), rect(1700, 997, 46, 46))
	keyRow(s, R, "MapKey", "Map", "M", rect(1776, 997, 118, 46), rect(1776, 1002, 58, 36), rect(1846, 997, 48, 46))
end

-- HealthBar (bottom left): the section is the bar; the game sets the fill's width and colour (HP) ----------
do
	local R = rect(30, 1018, 551, 29)
	local bar = panel("HealthBar", screen, R, SCREEN, 1, DARK, 14.4, 2.88)
	aspect(bar, R.w / R.h)
	shadow(bar, Color3.new(0, 0, 0), 0.5, 3.6, 2.88)
	local FILL = rect(30, 1018, 165.3, 29)
	local f = panel("Fill", bar, FILL, R, 1, GREY_FILL, 14.4)
	f.BackgroundColor3 = Color3.fromRGB(174, 238, 34)
	gloss(f, rect(42.96, 1023.04, 139.08, 4.32), FILL, 0.4, 2.16)
end

------------------------------------------------------------------------------------------------
-- Swap
------------------------------------------------------------------------------------------------

old.Name = "GameplayHUDScreen_Group353"
old.Parent = drafts
gui.Name = "GameplayHUDScreen"
gui.Parent = ui
local draft = drafts:FindFirstChild("GameplayHUDScreen_Group356")
if draft ~= nil then
	draft:Destroy()
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

local count, offAnchor = 0, {}
for _, d in gui:GetDescendants() do
	count += 1
	if d:IsA("GuiObject") and d.AnchorPoint ~= CENTER and not d:IsDescendantOf(gui.Screen.KillFeed) then
		table.insert(offAnchor, d:GetFullName())
	end
end
return string.format("live: %s (%d objects); old -> %s; not centre-anchored outside the feed: %s",
	gui:GetFullName(), count, old:GetFullName(), #offAnchor == 0 and "none" or table.concat(offAnchor, ", "))
