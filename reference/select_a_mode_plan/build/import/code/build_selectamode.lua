-- build_selectamode.lua: the runtime template of the user's Figma SELECT A MODE frame (Splatoon UI > NewInkShot 2214:918 >
-- GROUP "Teleporting" 2242:3129, 1920 x 1080 with its Board Clip) as StarterGui.UI.Drafts.GamemodesScreen_SelectAMode.
-- Select A Mode build, 2026-11-17. Board px = the Figma frame's; every GuiObject AnchorPoint 0.5, 0.5; the art is the
-- frame's own (black / white sheet exports, matted: build/import/code/prep_pictures.py); text, shade, shine and pills are
-- native. Names follow the live GamemodeSelector's (CONTRACT S4) where the parts are the same, so the binder fork reads
-- them as before. Run once in Edit (execute_luau); it refuses to overwrite.
local A = {
	sel = { "rbxassetid://101702826413238", "rbxassetid://75481446119181", "rbxassetid://74987662975614" },
	art = { "rbxassetid://116412410011409", "rbxassetid://107701910147447", "rbxassetid://93444128526261" },
	plate = "rbxassetid://138757819512409", glow = "rbxassetid://79062494610945",
	checkL = "rbxassetid://137210093640507", checkR = "rbxassetid://122967114395197",
	close = "rbxassetid://89085145978844", panelBig = "rbxassetid://137272228519685",
	panelSmall = "rbxassetid://99924585924221", plus = "rbxassetid://114985585015447",
	underline = "rbxassetid://85076635187791", grid = "rbxassetid://108858907498105",
	selSquare = "rbxassetid://71641876929381", -- the 11-13 selector's square Selected look (reused)
}
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local NAME = "GamemodesScreen_SelectAMode"
if drafts:FindFirstChild(NAME) then
	return "refused: Drafts." .. NAME .. " exists (rename it _old first)"
end
local live = UI:FindFirstChild("GamemodesScreen")
local LG = Font.fromEnum(Enum.Font.LuckiestGuy)
local count = {}

local function mk(class: string, name: string, parent: Instance?, props: { [string]: any }): any
	local i = Instance.new(class)
	i.Name = name
	if i:IsA("GuiObject") then
		i.AnchorPoint = Vector2.new(0.5, 0.5)
		i.BackgroundTransparency = 1
		i.BorderSizePixel = 0
	end
	for k, v in props do
		i[k] = v
	end
	count[class] = (count[class] or 0) + 1
	i.Parent = parent
	return i
end
local function at(x: number, y: number): UDim2
	return UDim2.fromOffset(x, y)
end
local function scale(parent: Instance, value: number?)
	mk("UIScale", "Scale", parent, { Scale = value or 1 })
end
local function text(name: string, parent: Instance, words: string, size: number, color: Color3, props: { [string]: any }?): TextLabel
	local p = { FontFace = LG, Text = words, TextSize = size, TextColor3 = color, TextWrapped = false, TextScaled = false,
		Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 0.5) }
	for k, v in props or {} do
		p[k] = v
	end
	return mk("TextLabel", name, parent, p)
end
local function shadowed(name: string, parent: Instance, x: number, y: number, w: number, h: number, words: string, size: number, shadowAlpha: number, lineHeight: number?): Frame
	local f = mk("Frame", name, parent, { Position = at(x, y), Size = at(w, h), ZIndex = 1 })
	text("Shadow", f, words, size, Color3.new(0, 0, 0), { TextTransparency = 1 - shadowAlpha, Position = UDim2.new(0.5, 3, 0.5, 4), ZIndex = 1, LineHeight = lineHeight or 1 })
	text("Text", f, words, size, Color3.new(1, 1, 1), { ZIndex = 2, LineHeight = lineHeight or 1 })
	return f
end

-- the ScreenGui: the live GamemodesScreen's properties (Keys, ScreenPolicy, LobbyFlow find it by name at the swap)
local gui = Instance.new("ScreenGui")
gui.Name = NAME
gui.Enabled = false
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
if live ~= nil and live:IsA("ScreenGui") then
	gui.DisplayOrder = live.DisplayOrder
	gui.ClipToDeviceSafeArea = live.ClipToDeviceSafeArea
	gui.SafeAreaCompatibility = live.SafeAreaCompatibility
	gui.AutoLocalize = live.AutoLocalize
end
local attrs = {
	Version = "SelectAMode", Design = "SelectAMode", Figma = "2242:3129 SELECT A MODE (Teleporting, NewInkShot)",
	DesignWidth = 1920, DesignHeight = 1080, Matchmaking = true, ShowsSearch = true, UiScaleSelf = true,
	Backdrop = "Squares", HoverStyle = "Outline", OpenShine = true, ClickSplat = false, FlyIn = true, SearchChip = true,
	CloseX = "All", Copy = "Fixed",
	Built = "Select A Mode build 2026-11-17 (Figma 2242:3129; reference/select_a_mode_plan/build)",
}
for k, v in attrs do
	gui:SetAttribute(k, v)
end

-- Backdrop: the whole screen (2 x 2 covers the insets); the lobby blur (Lighting GamemodesBlur) is the binder's
local backdrop = mk("Frame", "Backdrop", gui, { Size = UDim2.fromScale(2, 2), Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = Color3.new(0, 0, 0), Active = false, Selectable = false, ZIndex = 1 })
-- your square overlay (ui-resources Checkerboard Alt, white, fading to the top-right): the Figma rect's tile, its 11 degree
-- lattice and its colour fade as a UIGradient; Squares (1920 x 1080 board px) takes the board fit on its UIScale
local squares = mk("Frame", "Squares", backdrop, { Size = at(1920, 1080), Position = UDim2.fromScale(0.5, 0.5) })
scale(squares)
local grid = mk("ImageLabel", "Grid", squares, { Image = A.grid, ScaleType = Enum.ScaleType.Tile,
	TileSize = at(399.648, 399.648), Size = at(4400, 4400), Position = at(966.502, 526.097), Rotation = 11,
	ImageColor3 = Color3.new(1, 1, 1) })
mk("UIGradient", "Fade", grid, { Rotation = 96.8077, Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.49183, 1),
	NumberSequenceKeypoint.new(0.67306, 0.68), NumberSequenceKeypoint.new(1, 0.68) }) })

-- Screen (the safe area) > Board (1920 x 1080, UIScale Fit) > Content (the title, the cards and the X: board x
-- 346.08..1580.16, y 138..808.32, UIScale Scale); children sit at the Figma spots (Content px = board - (346.08, 138))
local screen = mk("Frame", "Screen", gui, { Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 2 })
local board = mk("Frame", "Board", screen, { Size = at(1920, 1080), Position = UDim2.fromScale(0.5, 0.5) })
mk("UIScale", "Fit", board, { Scale = 1 })
local content = mk("Frame", "Content", board, { Size = at(1234.08, 670.32), Position = at(963.12, 473.16) })
scale(content)

local header = mk("Frame", "Header", content, { Size = at(593.28, 78.85), Position = at(609.56, 39.425), ZIndex = 1 })
mk("ImageLabel", "Underline", header, { Image = A.underline, Size = at(593.28, 21.12), Position = at(296.64, 68.29), ZIndex = 1 })
shadowed("Title", header, 301.5, 34, 560, 80, "SELECT A MODE", 68, 0.85).ZIndex = 2

local cardsFrame = mk("Frame", "Cards", content, { Size = at(1234.08, 670.32), Position = at(617.04, 335.16), ZIndex = 2 })
local CARDS = {
	{ "CaptureTheFlagCard", "CaptureTheFlag", "QuickCaptureTheFlag", "CAPTURE\nTHE FLAG", 196.8 },
	{ "TeamDeathmatchCard", "TeamDeathmatch", "QuickTeamDeathmatch", "TEAM\nDEATHMATCH", 616.32 },
	{ "FreeForAllCard", "FreeForAll", "QuickFreeForAll", "FREE\nFOR ALL", 1036.8 },
}
local function chip(name: string, parent: Instance, w: number, words: { { any } }): Frame
	-- a pill: a container (the Figma group's 268 / 256 x 50), its hard 4 px shadow, the lime face inside a 2.5 px black
	-- stroke (UIStroke draws outside, so the face is 5 px smaller), the label(s)
	local c = mk("Frame", name, parent, { Size = at(w, 50), Position = at(196.82, 457.24), Visible = false, ZIndex = 2 })
	scale(c)
	local sh = mk("Frame", "Shadow", c, { Size = at(w, 50), Position = at(w / 2, 29), BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.55, ZIndex = 1 })
	mk("UICorner", "Corner", sh, { CornerRadius = UDim.new(0, 12) })
	local face = mk("Frame", "Pill", c, { Size = at(w - 5, 45), Position = at(w / 2, 25),
		BackgroundColor3 = Color3.fromRGB(178, 240, 44), BackgroundTransparency = 0, ZIndex = 2 })
	mk("UICorner", "Corner", face, { CornerRadius = UDim.new(0, 9.5) })
	mk("UIStroke", "Stroke", face, { Thickness = 2.5, Color = Color3.new(0, 0, 0), ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	for _, spec in words do
		text(spec[1], c, spec[2], 27, Color3.fromRGB(20, 20, 24), { Size = at(spec[5], 27), Position = at(spec[3], spec[4]),
			TextXAlignment = spec[6], ZIndex = 3 })
	end
	return c
end
for j, spec in CARDS do
	local card = mk("ImageButton", spec[1], cardsFrame, { Size = at(393.6, 536.16), Position = at(spec[5], 402.24),
		Image = "", AutoButtonColor = false, Selectable = true, ZIndex = j })
	card:SetAttribute("ModeId", spec[2])
	card:SetAttribute("QueueId", spec[3])
	card:SetAttribute("Order", j)
	scale(card)
	-- Body: the regular card (CanvasGroup, the card's size: it fades as one under Selected) = Art (the inner plate, clips
	-- the picture's settle) under Plate (your navy plate with its two cut corners, which also covers the shine's ends)
	local body = mk("CanvasGroup", "Body", card, { Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 1 })
	local art = mk("Frame", "Art", body, { Size = at(378.36, 520.92), Position = at(196.8, 268.08), ClipsDescendants = true,
		BackgroundColor3 = Color3.fromRGB(12, 24, 50), BackgroundTransparency = 0, ZIndex = 1 })
	local pic = mk("ImageLabel", "Picture", art, { Image = A.art[j], ScaleType = Enum.ScaleType.Crop,
		Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 1 })
	scale(pic)
	local shade = mk("Frame", "Shade", art, { Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(21, 21, 21), BackgroundTransparency = 0, ZIndex = 2 })
	mk("UIGradient", "Fade", shade, { Rotation = 90, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.02, 1), NumberSequenceKeypoint.new(0.17, 0.85),
		NumberSequenceKeypoint.new(0.42, 0.57), NumberSequenceKeypoint.new(0.62, 0.33), NumberSequenceKeypoint.new(0.84, 0.01),
		NumberSequenceKeypoint.new(0.87, 0), NumberSequenceKeypoint.new(1, 0) }) })
	mk("ImageLabel", "Checker", art, { Image = A.checkL, Size = at(264.16, 264.16), Position = at(132.08, 132.08), ZIndex = 3 })
	mk("ImageLabel", "CheckerFlip", art, { Image = A.checkR, Size = at(264.16, 264.16), Position = at(246.28, 132.08), ZIndex = 3 })
	local shine = mk("Frame", "Shine", art, { Size = at(120, 680), Position = UDim2.new(0, -110, 0.5, 0), Rotation = 18,
		BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, Visible = false, ZIndex = 4 })
	mk("UIGradient", "Band", shine, { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.66), NumberSequenceKeypoint.new(1, 1) }) })
	mk("ImageLabel", "Plate", body, { Image = A.plate, Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 2 })
	-- SearchGlow: the lime ring (E9), hidden until this card's search runs
	mk("ImageLabel", "SearchGlow", card, { Image = A.glow, Size = at(429.6, 572.2), Position = at(196.82, 268.14), Visible = false, ZIndex = 3 })
	-- Selected: your tilted plate with the white outline, the card's art inside (hover / pad focus; M2, D5)
	local sel = mk("ImageLabel", "Selected", card, { Image = A.sel[j], Size = at(408.66, 555.74), Position = at(196.65, 270.35),
		ImageTransparency = 1, ZIndex = 4 })
	scale(sel, 0.85)
	-- Text: upright on top of either plate
	local words = mk("Frame", "Text", card, { Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 5 })
	local title = shadowed("Title", words, 196.8, 253.93, 380, 130, spec[4], 56, 0.7, 61 / 56)
	scale(title)
	chip("SearchChip", words, 268, { { "Label", "SEARCHING", 96.25, 29.07, 152.5, Enum.TextXAlignment.Right },
		{ "Clock", "0:00", 216.25, 29.07, 67.5, Enum.TextXAlignment.Left } })
	chip("FoundChip", words, 256, { { "Label", "MATCH FOUND!", 128, 28.74, 220, Enum.TextXAlignment.Center } })
end
local closeX = mk("ImageButton", "CloseX", content, { Image = A.close, Size = at(99.84, 91), Position = at(1184.16, 71.28),
	AutoButtonColor = false, Selectable = true, ZIndex = 3 })
scale(closeX)

-- Party: your column (D12), bottom-left of the safe area (the binder places it and its UIScale); "+" above you, members
-- (PartyRow's PartyMember2..4, clones of Me) stack between them; children in Scale so a clone can be resized
local party = mk("Frame", "Party", screen, { Size = at(125, 219), Position = UDim2.new(0, 94.69, 1, -126.05), ZIndex = 3 })
scale(party)
local invite = mk("ImageButton", "InviteBtn", party, { Size = at(85, 85), Position = at(62.5, 42.5), Image = "",
	AutoButtonColor = false, Selectable = true, ZIndex = 2 })
scale(invite)
local isel = mk("ImageLabel", "Selected", invite, { Image = A.selSquare, Size = UDim2.fromScale(105 / 85, 105 / 85),
	Position = UDim2.fromScale(0.5, 0.5), ImageTransparency = 1, ZIndex = 1 })
scale(isel, 0.85)
mk("ImageLabel", "Panel", invite, { Image = A.panelSmall, Size = UDim2.fromScale(95 / 85, 96.63 / 85),
	Position = UDim2.fromScale(0.5, 48.635 / 85), ZIndex = 2 })
mk("ImageLabel", "Plus", invite, { Image = A.plus, Size = UDim2.fromScale(22.33 / 85, 22.33 / 85),
	Position = UDim2.fromScale(41.765 / 85, 41.765 / 85), ZIndex = 3 })
local me = mk("Frame", "Me", party, { Size = at(125, 125), Position = at(62.5, 156.5), ZIndex = 1 })
scale(me)
local msel = mk("ImageLabel", "Selected", me, { Image = A.selSquare, Size = UDim2.fromScale(145 / 125, 145 / 125),
	Position = UDim2.fromScale(0.5, 0.5), ImageTransparency = 1, ZIndex = 1 })
scale(msel, 0.85)
mk("ImageLabel", "Panel", me, { Image = A.panelBig, Size = UDim2.fromScale(135 / 125, 136.49 / 125),
	Position = UDim2.fromScale(0.5, 68.705 / 125), ZIndex = 2 })
mk("ImageLabel", "Headshot", me, { Image = "", Size = UDim2.fromScale(0.92, 0.92), Position = UDim2.fromScale(0.5, 0.48), ZIndex = 3 })

gui.Parent = drafts
local off = 0
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
		off += 1
	end
end
local parts = {}
for k, v in count do
	table.insert(parts, k .. "=" .. v)
end
table.sort(parts)
return NAME .. " built: " .. table.concat(parts, ", ") .. " | anchors not 0.5,0.5: " .. off
