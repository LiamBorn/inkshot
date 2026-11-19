--[[
	Figma "Splatoon UI" › Gameplay HUD › "Group 307" (node 140:3903, 1920×1080), the in-match HUD
	→ WIP place: StarterGui.UI.GameplayHUDScreen

	Every piece is its own Roblox object, so it can be edited at any time:
	  Screen.ModeLabel              star + "TEAM DEATHMATCH" (top left)
	  Screen.Top.TopBar             LimeScore / Timer / MagentaScore: jelly blobs with drips, team glows
	                                and their numbers
	  Screen.Top.Roster             LimePlayer1-5 / MagentaPlayer1-5: blob, drip, dark Well, weapon
	                                (or the X of a splatted player), rank and score
	  Screen.KillFeed               Kill1 / Kill2 pills: killer, weapon, victim
	  Screen.Crosshair              reticle, ink tank (its Fill is the ink level) and the "+2p" pop
	  Screen.Controls / Actions     key hints: a label and a keycap each
	  Screen.Loadout                SpecialBtn (E), Item1Btn - Item3Btn (1-3) and the HealthBar
	                                (its Fill is the health)

	Only the painted art is images: the jelly blobs, drips, glows, weapon icons, the special icon,
	the reticle, the star and the buttons' Hover / Pressed overlays. They were exported one by one
	from Figma at 2× on a transparent background. The glows are white and tinted with ImageColor3,
	so team colours can change. Wells, keycaps, kill-feed pills, the ink tank and the health bar are
	native frames (UIGradient, UIStroke, UICorner, UIShadow), and every text is a TextLabel.

	Scaling (mobile, console, PC): sizes and positions are scale units of the 1920×1080 design. Each
	section keeps its shape with a UIAspectRatioConstraint (FitWithinMaxSize) and sits on its own
	screen edge; the ScreenGui uses DeviceSafeInsets. The Scaler LocalScript scales outlines
	(UIStroke "BaseThickness") and shadows (UIShadow "BaseBlur" / "BaseOffset") with the screen, and
	shows a button's Hover / Pressed layer. Shadows grow by their outline (UIShadow Spread), as Figma's do.
	Fonts: Figma Fredoka Bold → FredokaOne at 1.155 × the Figma size (same cap height, see
	group317_export/README.md); Montserrat Black Italic → Roblox Montserrat, Heavy, Italic, at 1.219 ×.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local StarterGui = game:GetService("StarterGui")

local DW, DH = 1920, 1080
local LAYERS = { -- name = { asset, x, y, w, h } on the 1920×1080 design (exported at 2×, transparent)
	LimeDrip1 = { "rbxassetid://117752216168831", 590, 91, 60, 60 },
	LimeDrip2 = { "rbxassetid://87917476508861", 660, 91, 60, 47 },
	LimeBlob = { "rbxassetid://124893596142084", 525, 2, 257, 150 },
	LimeGlow = { "rbxassetid://88251005850602", 529, 6, 249, 141.5 },
	TimerDrip = { "rbxassetid://131419598250158", 930, 101, 60, 81 },
	TimerBlob = { "rbxassetid://82922472279629", 839, 14, 241, 126 },
	MagentaDrip1 = { "rbxassetid://97379802697622", 1270, 91, 60, 60 },
	MagentaDrip2 = { "rbxassetid://89316611587735", 1200, 91, 60, 47 },
	MagentaBlob = { "rbxassetid://84610901597866", 1138, 2, 257, 150 },
	MagentaGlow = { "rbxassetid://140400909141012", 1142, 6, 249, 141.5 },
	Star = { "rbxassetid://109232792247460", 30.7, 31.33, 35, 35.5 },
	Kill1Weapon = { "rbxassetid://137829293261792", 1661.5, 28, 36, 36 },
	Kill2Weapon = { "rbxassetid://123732250779097", 1701, 86, 36, 36 },
	Reticle = { "rbxassetid://139561836166974", 910, 490, 100, 100 },
	LimePlayer1Drip = { "rbxassetid://131092058406312", 442, 244, 58, 42 },
	LimePlayer1Blob = { "rbxassetid://100001824532787", 394, 178, 119, 103 },
	LimePlayer1Weapon = { "rbxassetid://115600395896425", 434, 211, 40, 40 },
	LimePlayer2Drip = { "rbxassetid://98527885794623", 554, 244, 58, 42 },
	LimePlayer2Blob = { "rbxassetid://100222685549655", 506, 178, 119, 103 },
	LimePlayer2Weapon = { "rbxassetid://103119839338921", 546, 211, 40, 40 },
	LimePlayer3Drip = { "rbxassetid://137969777067329", 666, 244, 58, 42 },
	LimePlayer3Blob = { "rbxassetid://77793046534291", 618, 178, 119, 103 },
	LimePlayer3Weapon = { "rbxassetid://108841093041472", 658, 211, 40, 40 },
	LimePlayer4Blob = { "rbxassetid://137755371971082", 730, 178, 119, 102 },
	LimePlayer4Dead = { "rbxassetid://92913305221065", 773, 214, 34, 34 },
	LimePlayer5Drip = { "rbxassetid://120381657668045", 890, 244, 58, 42 },
	LimePlayer5Blob = { "rbxassetid://108200920804670", 842, 178, 119, 103 },
	LimePlayer5Weapon = { "rbxassetid://72721294143519", 882, 211, 40, 40 },
	MagentaPlayer1Drip = { "rbxassetid://72074117549362", 1005, 244, 58, 42 },
	MagentaPlayer1Blob = { "rbxassetid://106410218849951", 957, 179, 119, 102 },
	MagentaPlayer1Weapon = { "rbxassetid://91776927151614", 997, 211, 40, 40 },
	MagentaPlayer2Drip = { "rbxassetid://128712969449124", 1117, 244, 58, 42 },
	MagentaPlayer2Blob = { "rbxassetid://85819325702587", 1069, 179, 119, 102 },
	MagentaPlayer2Weapon = { "rbxassetid://124992639322355", 1109, 211, 40, 40 },
	MagentaPlayer3Blob = { "rbxassetid://87263850344166", 1181, 178, 119, 102 },
	MagentaPlayer3Dead = { "rbxassetid://92913305221065", 1224, 214, 34, 34 },
	MagentaPlayer4Drip = { "rbxassetid://72074117549362", 1341, 244, 58, 42 },
	MagentaPlayer4Blob = { "rbxassetid://85848680634744", 1293, 179, 119, 102 },
	MagentaPlayer4Weapon = { "rbxassetid://76352158135550", 1333, 211, 40, 40 },
	MagentaPlayer5Drip = { "rbxassetid://128768133294522", 1453, 244, 58, 42 },
	MagentaPlayer5Blob = { "rbxassetid://88877984013943", 1405, 179, 119, 102 },
	MagentaPlayer5Weapon = { "rbxassetid://124992639322355", 1445, 211, 40, 40 },
	SpecialDrip1 = { "rbxassetid://131297367189092", 76, 932.2, 60, 61 },
	SpecialDrip2 = { "rbxassetid://121657774978014", 112, 931.167, 60, 46 },
	SpecialBlob = { "rbxassetid://125894946122920", 7, 778, 232, 212 },
	SpecialGlow = { "rbxassetid://83848636350049", 11, 782.65, 224, 203.5 },
	SpecialIcon = { "rbxassetid://72834111046494", 80, 844, 84, 84 },
	SpecialHover = { "rbxassetid://138777538147023", 7, 778, 232, 212 },
	SpecialPressed = { "rbxassetid://126216744363720", 7, 778, 232, 212 },
	Item1Drip = { "rbxassetid://127289286247982", 253, 917, 58, 49 },
	Item1Blob = { "rbxassetid://103901202104471", 225, 839, 120, 112 },
	Item1Weapon = { "rbxassetid://72943323284348", 259, 873, 46, 46 },
	Item1Hover = { "rbxassetid://136034301351611", 225, 839, 120, 112 },
	Item1Pressed = { "rbxassetid://125962559406930", 225, 839, 120, 112 },
	Item2Drip = { "rbxassetid://109407428811434", 381, 917, 58, 41 },
	Item2Blob = { "rbxassetid://138485350752095", 352, 839, 122, 112 },
	Item2Weapon = { "rbxassetid://120211895349110", 387, 873, 46, 46 },
	Item2Hover = { "rbxassetid://74676445458387", 352, 839, 122, 112 },
	Item2Pressed = { "rbxassetid://102725655604052", 352, 839, 122, 112 },
	Item3Drip = { "rbxassetid://116113167035688", 509, 917, 58, 41 },
	Item3Blob = { "rbxassetid://113618101153715", 480, 839, 122, 112 },
	Item3Weapon = { "rbxassetid://132279000066860", 515, 873, 46, 46 },
	Item3Hover = { "rbxassetid://74676445458387", 480, 839, 122, 112 },
	Item3Pressed = { "rbxassetid://102725655604052", 480, 839, 122, 112 },
}
local SHINE = "rbxassetid://98182048205516" -- the gloss texture shared with LoadoutScreen / LoadoutEditScreen

local OUTLINE = Color3.fromRGB(10, 7, 18)
local WHITE = Color3.new(1, 1, 1)
local LIME = Color3.fromRGB(174, 238, 34)
local MAGENTA = Color3.fromRGB(227, 53, 221)
local KEY_TEXT = Color3.fromRGB(28, 23, 51)
local DARK_TOP, DARK_BOTTOM = Color3.fromRGB(13, 10, 24), Color3.fromRGB(27, 22, 49)
local FREDOKA = { face = Font.fromEnum(Enum.Font.FredokaOne), line = 1.155, nudge = 1.15 / 65 }
local MONTSERRAT = {
	face = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic),
	line = 1.219,
	nudge = 0,
}

local folder = StarterGui:FindFirstChild("UI")
assert(folder ~= nil, "StarterGui.UI is missing")
assert(folder:FindFirstChild("GameplayHUDScreen") == nil, "StarterGui.UI.GameplayHUDScreen already exists")
local loadoutScreen = folder:FindFirstChild("LoadoutScreen")
local scalerSource = loadoutScreen and loadoutScreen:FindFirstChild("Scaler")
assert(scalerSource ~= nil, "StarterGui.UI.LoadoutScreen.Scaler (copied as this screen's Scaler) is missing")

local recording = ChangeHistoryService:TryBeginRecording("Import Figma Group 307 (GameplayHUDScreen)")
local usedLayers = {}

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

-- Places `item` by its design rect `r` inside a parent whose design rect is `p` (both 1920×1080 px).
local function place(item: GuiObject, r: Rect, p: Rect)
	item.Position = UDim2.fromScale((r.x - p.x) / p.w, (r.y - p.y) / p.h)
	item.Size = UDim2.fromScale(r.w / p.w, r.h / p.h)
	designAttributes(item, r)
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
			(s :: any).BorderStrokePosition = Enum.BorderStrokePosition.Outer -- Figma strokes are "outside"
		end)
	end
	s:SetAttribute("BaseThickness", width)
	s.Parent = parent
end

--[[
	A Figma drop shadow. A UIShadow is cast by the frame alone, but Figma's includes the outline, so
	`outline` (the outer UIStroke width) grows it: Spread is the total growth, half on each side.
	Several shadows on one frame: the first one created draws on top, so pass `z` (Figma's last
	effect is the top one: -1, the one below it -2, ...). UDim offsets are whole pixels: rounded.
]]
local function shadow(parent: Instance, name: string, color: Color3, transparency: number, blur: number, offset: Vector2, outline: number?, z: number?)
	local spread = 2 * (outline or 0)
	local s = Instance.new("UIShadow")
	s.Name = name
	s.Color = color
	s.Transparency = transparency
	s.BlurRadius = UDim.new(0, math.round(blur))
	s.Offset = UDim2.fromOffset(math.round(offset.X), math.round(offset.Y))
	s.Spread = UDim2.fromOffset(math.round(spread), math.round(spread))
	if z then
		s.ZIndex = z
	end
	s:SetAttribute("BaseBlur", blur)
	s:SetAttribute("BaseOffset", offset)
	s:SetAttribute("BaseSpread", spread)
	s.Parent = parent
end

-- A top-to-bottom gradient (Figma's linear fills here all run downwards).
local function gradient(parent: Instance, keypoints: { { number | Color3 } })
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	local points = {}
	for _, k in keypoints do
		table.insert(points, ColorSequenceKeypoint.new(k[1] :: number, k[2] :: Color3))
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

local function button(name: string, parent: Instance, r: Rect, p: Rect, z: number?): ImageButton
	local b = Instance.new("ImageButton")
	b.Name = name
	b.BackgroundTransparency = 1
	b.Image = ""
	b.AutoButtonColor = false
	b.ZIndex = z or 1
	place(b, r, p)
	b.Parent = parent
	return b
end

-- An exported Figma layer as an ImageLabel, at its exact design rect.
local function image(name: string, parent: Instance, layer: string, p: Rect, z: number, props: { [string]: any }?): ImageLabel
	local l = LAYERS[layer]
	assert(l ~= nil, "unknown layer " .. layer)
	usedLayers[layer] = true
	local img = Instance.new("ImageLabel")
	img.Name = name
	img.BackgroundTransparency = 1
	img.Image = l[1]
	img.ScaleType = Enum.ScaleType.Stretch
	img.ZIndex = z
	place(img, rect(l[2], l[3], l[4], l[5]), p)
	img:SetAttribute("FigmaLayer", layer)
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
	stroke: number?,
	shadowY: number?,
	align: Enum.TextXAlignment?,
	room: number?, -- extra width (design px) on the side(s) the text grows to, so longer text keeps its size
	z: number?,
	single: boolean?, -- one TextLabel named `name` (no outline / shadow pair)
}

--[[
	One line of text over the Figma text box `box` (font `font`, Figma size `size`). By default a
	Frame `name` (the line box) holds a "Shadow" and a "Text" TextLabel; TextScaled keeps the size.
]]
local function text(parent: Instance, name: string, value: string, font, size: number, box: Rect, p: Rect, o: TextOptions): GuiObject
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

	local function label(labelName: string, color: Color3, dy: number, labelZ: number): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = labelName
		t.BackgroundTransparency = 1
		t.FontFace = font.face
		t.Text = value
		t.TextColor3 = color
		t.TextXAlignment = align
		t.TextYAlignment = Enum.TextYAlignment.Center
		t.TextScaled = true -- (turns TextWrapped on; never set TextWrapped = false after it)
		t.ZIndex = labelZ
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 100
		cap.Parent = t
		if o.stroke then
			stroke(t, OUTLINE, o.stroke, 0, true)
		end
		return t
	end

	if o.single then
		local t = label(name, o.color or WHITE, 0, z)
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
		local s = label("Shadow", OUTLINE, o.shadowY, 1)
		s.Position = UDim2.fromScale(0, o.shadowY / line)
		s.Size = UDim2.fromScale(1, 1)
		s.Parent = block
	end
	local t = label("Text", o.color or WHITE, 0, 2)
	t.Size = UDim2.fromScale(1, 1)
	t.Parent = block
	return block
end

-- Figma text with the usual HUD look: white Fredoka, dark outline, dark drop shadow.
local function hudText(parent: Instance, name: string, value: string, size: number, box: Rect, p: Rect, strokeWidth: number, shadowY: number, align: Enum.TextXAlignment?, room: number, z: number?)
	return text(parent, name, value, FREDOKA, size, box, p, {
		stroke = strokeWidth,
		shadowY = shadowY,
		align = align,
		room = room,
		z = z,
	})
end

-- The dark round socket behind a weapon icon.
local function well(parent: Instance, r: Rect, p: Rect, z: number)
	local f = Instance.new("Frame")
	f.Name = "Well"
	f.BackgroundColor3 = WHITE
	f.BorderSizePixel = 0
	f.ZIndex = z
	place(f, r, p)
	corner(f, r.w / 2, r.w, r.h)
	gradient(f, { { 0, Color3.fromRGB(11, 8, 22) }, { 1, Color3.fromRGB(25, 20, 48) } })
	stroke(f, OUTLINE, 3)
	f.Parent = parent
end

-- A key hint cap: white → lilac, dark outline, the key letter centred.
local function keycap(parent: Instance, key: string, r: Rect, p: Rect, z: number, withShadow: boolean?)
	local f = Instance.new("Frame")
	f.Name = "Keycap"
	f.BackgroundColor3 = WHITE
	f.BorderSizePixel = 0
	f.ZIndex = z
	place(f, r, p)
	corner(f, 10, r.w, r.h)
	gradient(f, { { 0, WHITE }, { 1, Color3.fromRGB(222, 218, 240) } })
	stroke(f, OUTLINE, 3)
	if withShadow then
		shadow(f, "DropShadow", Color3.fromRGB(93, 86, 126), 0, 0, Vector2.new(0, 3), 3)
	end
	f.Parent = parent
	text(f, "Key", key, FREDOKA, 26, rect(r.x + 3, r.y, r.w - 6, r.h), r, { single = true, color = KEY_TEXT, z = 1 })
	return f
end

------------------------------------------------------------------------------------------------
-- Screen
------------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "GameplayHUDScreen"
gui.Enabled = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)
gui:SetAttribute("FigmaNode", "Splatoon UI › Gameplay HUD › Group 307 (140:3903)")

local scaler = Instance.new("LocalScript")
scaler.Name = "Scaler"
scaler.Parent = gui
local sourceText = scalerSource.Source
	:gsub("LoadoutScreen", "GameplayHUDScreen", 1)
	:gsub("%(CloseBtn%)", "(SpecialBtn, Item1Btn - Item3Btn)", 1)
ScriptEditorService:UpdateSourceAsync(scaler, function()
	return sourceText
end)

local SCREEN = rect(0, 0, DW, DH)
local screen = Instance.new("Frame")
screen.Name = "Screen"
screen.BackgroundTransparency = 1
screen.Size = UDim2.fromScale(1, 1)
designAttributes(screen, SCREEN)
screen.Parent = gui

-- A section: aspect-locked, pinned to its screen edge by `anchor`.
local function section(name: string, r: Rect, anchor: Vector2, z: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.AnchorPoint = anchor
	f.Position = UDim2.fromScale((r.x + anchor.X * r.w) / DW, (r.y + anchor.Y * r.h) / DH)
	f.Size = UDim2.fromScale(r.w / DW, r.h / DH)
	f.ZIndex = z or 1
	designAttributes(f, r)
	aspect(f, r.w / r.h)
	f.Parent = screen
	return f
end

-- ModeLabel (top left) ---------------------------------------------------------------------------
do
	local R = rect(34, 30, 326, 36)
	local s = section("ModeLabel", R, Vector2.new(0, 0))
	image("Star", s, "Star", R, 1, { ScaleType = Enum.ScaleType.Fit })
	-- left-aligned after the star, so another mode name starts in the same place
	hudText(s, "Mode", "TEAM DEATHMATCH", 30, rect(82, 30, 278, 36), R, 3.3, 2, Enum.TextXAlignment.Left, 140, 2)
end

-- Top (centre): TopBar (scores + timer) and Roster, kept together because the timer's drip hangs
-- between the two teams --------------------------------------------------------------------------
do
	local R = rect(372, 0, 1176, 330)
	local s = section("Top", R, Vector2.new(0.5, 0))

	local BAR = rect(550, 15, 820, 170)
	local bar = frame("TopBar", s, BAR, R, 1)
	for _, spec in {
		{ "LimeScore", rect(550, 25, 210, 150), "Lime", "15", rect(635, 49, 41, 56), LIME, { "Drip1", "Drip2" } },
		{ "MagentaScore", rect(1160, 25, 210, 150), "Magenta", "12", rect(1243, 49, 44, 56), MAGENTA, { "Drip1", "Drip2" } },
	} do
		local r = spec[2]
		local score = frame(spec[1], bar, r, BAR, 1)
		for _, drip in spec[7] do
			image(drip, score, spec[3] .. drip, r, 1)
		end
		image("Glow", score, spec[3] .. "Glow", r, 2, { ImageColor3 = spec[6], ImageTransparency = 0.55 })
		image("Blob", score, spec[3] .. "Blob", r, 3)
		hudText(score, "Score", spec[4], 46, spec[5], r, 5.1, 3, Enum.TextXAlignment.Center, 60, 4)
	end
	do
		local r = rect(840, 15, 240, 170)
		local timer = frame("Timer", bar, r, BAR, 2)
		image("Drip", timer, "TimerDrip", r, 1)
		image("Blob", timer, "TimerBlob", r, 2)
		hudText(timer, "Time", "1:05", 58, rect(912, 42, 97, 70), r, 6.4, 4, Enum.TextXAlignment.Center, 90, 3)
	end

	local ROSTER = rect(372, 141, 1176, 183)
	local roster = frame("Roster", s, ROSTER, R, 2)
	for _, spec in {
		-- name, cell x, rank box x/w, score text, score box x/w, splatted
		{ "LimePlayer1", 399, 402, 24, "10", 440, 29, false },
		{ "LimePlayer2", 511, 512, 28, "8", 558, 17, false },
		{ "LimePlayer3", 623, 624, 28, "7", 670, 16, false },
		{ "LimePlayer4", 735, 736, 28, "5", 783, 15, true },
		{ "LimePlayer5", 847, 849, 27, "3", 894, 17, false },
		{ "MagentaPlayer1", 962, 965, 24, "9", 1009, 16, false },
		{ "MagentaPlayer2", 1074, 1075, 28, "7", 1121, 16, false },
		{ "MagentaPlayer3", 1186, 1187, 28, "6", 1233, 16, true },
		{ "MagentaPlayer4", 1298, 1299, 28, "4", 1345, 17, false },
		{ "MagentaPlayer5", 1410, 1412, 27, "2", 1457, 17, false },
	} do
		local name, x, splatted = spec[1], spec[2], spec[8]
		local r = rect(x, 164, 110, 160)
		local cell = frame(name, roster, r, ROSTER, 1)
		local rank = string.match(name, "%d$")
		cell:SetAttribute("Splatted", splatted)
		if not splatted then
			image("Drip", cell, name .. "Drip", r, 1)
		end
		image("Blob", cell, name .. "Blob", r, 2)
		well(cell, rect(x + 29, 205, 52, 52), r, 3)
		if splatted then
			image("Dead", cell, name .. "Dead", r, 4, { ScaleType = Enum.ScaleType.Fit })
			-- an empty weapon slot, shown when the player is back in
			local weapon = Instance.new("ImageLabel")
			weapon.Name = "Weapon"
			weapon.BackgroundTransparency = 1
			weapon.Image = ""
			weapon.ScaleType = Enum.ScaleType.Fit
			weapon.ZIndex = 4
			weapon.Visible = false
			place(weapon, rect(x + 35, 211, 40, 40), r)
			weapon.Parent = cell
		else
			image("Weapon", cell, name .. "Weapon", r, 4, { ScaleType = Enum.ScaleType.Fit })
			-- the splatted "X", hidden while the player is alive
			local dead = image("Dead", cell, "LimePlayer4Dead", r, 4, { ScaleType = Enum.ScaleType.Fit, Visible = false })
			place(dead, rect(x + 38, 214, 34, 34), r)
		end
		hudText(cell, "Rank", "#" .. rank, 22, rect(spec[3], 170, spec[4], 27), r, 2.4, 2, Enum.TextXAlignment.Center, 20, 5)
		hudText(cell, "Score", spec[5], 30, rect(spec[6], 278, spec[7], 36), r, 3.3, 2, Enum.TextXAlignment.Center, 40, 5)
	end
end

-- KillFeed (top right) ---------------------------------------------------------------------------
do
	local R = rect(1508, 22, 380, 106)
	local s = section("KillFeed", R, Vector2.new(1, 0))
	local PAD = 16 -- names may grow up to this close to the pill's ends
	for index, spec in {
		{ "Kill1", 22, FREDOKA, "LiamBorn", rect(1555.5, 32.5, 96, 27), "NightKillerYT", rect(1707.5, 32.5, 134, 27), Color3.fromRGB(113, 113, 113), "Kill1Weapon", WHITE },
		{ "Kill2", 80, MONTSERRAT, "NightKillerYT", rect(1533, 90.5, 158, 27), "LiamBorn", rect(1747, 90.5, 117, 27), Color3.fromRGB(134, 134, 134), "Kill2Weapon", Color3.fromRGB(231, 231, 231) },
	} do
		local r = rect(1508, spec[2], 380, 48)
		local pill = Instance.new("Frame")
		pill.Name = spec[1]
		pill.LayoutOrder = index
		pill.BackgroundColor3 = WHITE
		pill.BackgroundTransparency = 0.05
		pill.BorderSizePixel = 0
		pill.ZIndex = index
		place(pill, r, R)
		corner(pill, 24, r.w, r.h)
		gradient(pill, { { 0, Color3.fromRGB(42, 34, 70) }, { 1, Color3.fromRGB(21, 16, 41) } })
		stroke(pill, OUTLINE, 3)
		shadow(pill, "DropShadow", Color3.new(0, 0, 0), 0.5, 0, Vector2.new(0, 4), 3)
		pill.Parent = s

		local shine = Instance.new("ImageLabel")
		shine.Name = "Shine"
		shine.BackgroundTransparency = 1
		shine.Image = SHINE
		shine.ImageTransparency = 0.95
		shine.ScaleType = Enum.ScaleType.Crop
		shine.Size = UDim2.fromScale(1, 1)
		shine.ZIndex = 1
		corner(shine, 24, r.w, r.h)
		shine.Parent = pill

		local outline = frame("Outline", pill, rect(r.x + 2, r.y + 2, 376, 44), r, 2)
		corner(outline, 22, 376, 44)
		stroke(outline, spec[10], 2, 0.3)

		local killerBox, victimBox = spec[5], spec[7]
		text(pill, "Killer", spec[4], spec[3], 22, killerBox, r, {
			stroke = 2.4,
			shadowY = 2,
			align = Enum.TextXAlignment.Right, -- longer names grow to the left
			room = killerBox.x - (r.x + PAD),
			z = 3,
		})
		image("Weapon", pill, spec[9], r, 3, { ScaleType = Enum.ScaleType.Fit })
		text(pill, "Victim", spec[6], spec[3], 22, victimBox, r, {
			color = spec[8],
			stroke = 2.4,
			shadowY = 2,
			align = Enum.TextXAlignment.Left, -- longer names grow to the right
			room = (r.x + r.w - PAD) - (victimBox.x + victimBox.w),
			z = 3,
		})
	end
end

-- Crosshair (centre) -----------------------------------------------------------------------------
do
	local R = rect(860, 440, 200, 200)
	local s = section("Crosshair", R, Vector2.new(0.5, 0.5))
	image("Reticle", s, "Reticle", R, 1, { ScaleType = Enum.ScaleType.Fit })

	local TANK = rect(1028, 478, 26, 124)
	local tank = Instance.new("Frame")
	tank.Name = "InkTank"
	tank.BackgroundColor3 = WHITE
	tank.BorderSizePixel = 0
	tank.ZIndex = 1
	place(tank, TANK, R)
	corner(tank, 13, TANK.w, TANK.h)
	gradient(tank, { { 0, DARK_TOP }, { 1, DARK_BOTTOM } })
	stroke(tank, OUTLINE, 3)
	tank.Parent = s
	-- the ink level: grows up from the bottom (Size.Y = 70/124 as in Figma)
	local FILL = rect(1028, 532, 26, 70)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = WHITE
	fill.BorderSizePixel = 0
	fill.ZIndex = 1
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.Size = UDim2.fromScale(1, FILL.h / TANK.h)
	designAttributes(fill, FILL)
	corner(fill, 13, FILL.w, FILL.h)
	gradient(fill, { { 0, WHITE }, { 0.45, Color3.fromRGB(206, 206, 206) }, { 1, Color3.fromRGB(180, 180, 180) } })
	fill.Parent = tank
	local gloss = Instance.new("Frame")
	gloss.Name = "Gloss"
	gloss.BackgroundColor3 = WHITE
	gloss.BackgroundTransparency = 0.6
	gloss.BorderSizePixel = 0
	gloss.ZIndex = 1
	place(gloss, rect(1034, 540, 5, 56), FILL)
	corner(gloss, 2.5, 5, 56)
	gloss.Parent = fill

	-- "+2p": tilted 5° (Figma's rotation is counter-clockwise, Roblox's clockwise)
	local POINTS = rect(860, 440, 55, 41)
	local points = frame("Points", s, POINTS, R, 2)
	points.Rotation = -5
	text(points, "Label", "+2p", FREDOKA, 34, POINTS, POINTS, {
		color = Color3.fromRGB(213, 205, 205),
		stroke = 3.8,
		shadowY = 2,
		room = 40,
	})
end

-- Controls and Actions (right edge): key hints -----------------------------------------------------
local function keyRow(parent: Instance, p: Rect, name: string, label: string, key: string, row: Rect, labelBox: Rect, cap: Rect, capShadow: boolean?)
	local f = frame(name, parent, row, p, 1)
	-- right-aligned against the keycap, so a longer label grows to the left
	hudText(f, "Label", label, 30, labelBox, row, 3.3, 2, Enum.TextXAlignment.Right, 120, 1)
	keycap(f, key, cap, row, 2, capShadow)
end
do
	local R = rect(1694, 330, 168, 226)
	local s = section("Controls", R, Vector2.new(1, 0.5))
	keyRow(s, R, "EmoteKey", "Emote", "B", rect(1716, 330, 146, 46), rect(1716, 335, 88, 36), rect(1816, 330, 46, 46))
	keyRow(s, R, "SettingsKey", "Settings", "K", rect(1694, 390, 168, 46), rect(1694, 395, 110, 36), rect(1816, 390, 46, 46))
	keyRow(s, R, "SlideKey", "Slide", "C", rect(1738, 450, 124, 46), rect(1738, 455, 66, 36), rect(1816, 450, 46, 46))
	keyRow(s, R, "InspectKey", "Inspect", "V", rect(1706, 510, 156, 46), rect(1706, 515, 98, 36), rect(1816, 510, 46, 46))
end
do
	local R = rect(1603, 700, 240, 166)
	local s = section("Actions", R, Vector2.new(1, 0.5))
	keyRow(s, R, "ReloadKey", "Reload", "R", rect(1692, 700, 151, 46), rect(1692, 705, 93, 36), rect(1797, 700, 46, 46))
	keyRow(s, R, "MapKey", "Map", "M", rect(1725, 760, 118, 46), rect(1725, 765, 58, 36), rect(1795, 760, 48, 46))
	keyRow(s, R, "ScoreboardKey", "Scoreboard", "TAB", rect(1603, 820, 240, 46), rect(1603, 825, 155, 36), rect(1770, 820, 73, 46), true)
end

-- Loadout (bottom left): special, items 1-3 and the health bar --------------------------------------
do
	local R = rect(30, 790, 640, 270)
	local s = section("Loadout", R, Vector2.new(0, 1))

	local SPECIAL = rect(30, 790, 190, 210)
	local special = button("SpecialBtn", s, SPECIAL, R, 2)
	image("Drip1", special, "SpecialDrip1", SPECIAL, 1)
	image("Drip2", special, "SpecialDrip2", SPECIAL, 1)
	image("Glow", special, "SpecialGlow", SPECIAL, 2, { ImageColor3 = LIME, ImageTransparency = 0.5 })
	image("Blob", special, "SpecialBlob", SPECIAL, 3)
	image("Icon", special, "SpecialIcon", SPECIAL, 4, { ScaleType = Enum.ScaleType.Fit })
	image("Hover", special, "SpecialHover", SPECIAL, 5, { Visible = false })
	image("Pressed", special, "SpecialPressed", SPECIAL, 6, { Visible = false })
	keycap(special, "E", rect(170, 804, 46, 46), SPECIAL, 7)

	for index, spec in {
		{ 220, rect(227, 834, 11, 34) },
		{ 348, rect(352, 834, 16, 34) },
		{ 476, rect(480, 834, 16, 34) },
	} do
		local x = spec[1]
		local r = rect(x, 832, 124, 150)
		local key = "Item" .. index
		local item = button(key .. "Btn", s, r, R, 1)
		item.LayoutOrder = index
		image("Drip", item, key .. "Drip", r, 1)
		image("Blob", item, key .. "Blob", r, 2)
		well(item, rect(x + 33, 867, 58, 58), r, 3)
		image("Weapon", item, key .. "Weapon", r, 4, { ScaleType = Enum.ScaleType.Fit })
		image("Hover", item, key .. "Hover", r, 5, { Visible = false })
		image("Pressed", item, key .. "Pressed", r, 6, { Visible = false })
		hudText(item, "Slot", tostring(index), 28, spec[2], r, 3.1, 2, Enum.TextXAlignment.Center, 20, 7)
	end

	local BAR = rect(36, 1012, 620, 40)
	local bar = Instance.new("Frame")
	bar.Name = "HealthBar"
	bar.BackgroundColor3 = WHITE
	bar.BorderSizePixel = 0
	bar.ZIndex = 1
	place(bar, BAR, R)
	corner(bar, 20, BAR.w, BAR.h)
	gradient(bar, { { 0, DARK_TOP }, { 1, DARK_BOTTOM } })
	stroke(bar, OUTLINE, 4)
	shadow(bar, "DropShadow", Color3.new(0, 0, 0), 0.5, 0, Vector2.new(0, 5), 4)
	bar.Parent = s
	-- the health: Size.X is the fraction (186/620 as in Figma)
	local FILL = rect(36, 1012, 186, 40)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = Color3.fromRGB(171, 171, 171)
	fill.BorderSizePixel = 0
	fill.ZIndex = 1
	place(fill, FILL, BAR)
	corner(fill, 20, FILL.w, FILL.h)
	fill.Parent = bar
	local gloss = Instance.new("Frame")
	gloss.Name = "Gloss"
	gloss.BackgroundColor3 = WHITE
	gloss.BackgroundTransparency = 0.4
	gloss.BorderSizePixel = 0
	gloss.ZIndex = 1
	place(gloss, rect(54, 1019, 150, 6), FILL)
	corner(gloss, 3, 150, 6)
	gloss.Parent = fill
end

gui.Parent = folder

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

local unused = {}
for key in LAYERS do
	if not usedLayers[key] then
		table.insert(unused, key)
	end
end
table.sort(unused)
local count = 0
for _ in gui:GetDescendants() do
	count += 1
end
return "built " .. gui:GetFullName() .. " (" .. count .. " objects); unused layers: " .. (#unused == 0 and "none" or table.concat(unused, ", "))
