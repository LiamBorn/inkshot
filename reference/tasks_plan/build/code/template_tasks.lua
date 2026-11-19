-- template_tasks.lua — TASKS build (2026-11-19; reference/tasks_plan/build/CHANGES.md, PLAN.md §3 / §7).
-- Builds StarterGui.UI.Drafts.PassScreen_Tasks: the runtime template of the TASKS screen (Figma Splatoon UI › NewInkShot
-- 2214:918 › "Teleporting" 2226:2698, rebuilt by the user 2026-11-18) that the PassController.Tasks binder binds.
-- Edit mode, run once (refuses to overwrite). Every box below is the frame's own Figma box (board px, 1920 x 1080;
-- read-only dump of 2026-11-19), the pictures are the frame's 2x renders + white masks (build/art/assets.json).
-- Layout: Missions (full screen) > Scrim + Board (Offset 1920 x 1080 + the binder's Fit UIScale) > Overlay, List, Detail,
-- Close, FlyLayer, Templates. Inside the Board every GuiObject is Scale-sized and anchored at 0.5, 0.5 (asserted).
-- The root frame keeps the name "Missions": PassController, LobbyController.soonRoute and MissionsController look it up.
local Drafts = game.StarterGui.UI.Drafts
assert(Drafts:FindFirstChild("PassScreen_Tasks") == nil, "Drafts.PassScreen_Tasks already exists")
local live = game.StarterGui.UI:FindFirstChild("PassScreen")
assert(live ~= nil, "StarterGui.UI.PassScreen is missing")
local minimal = live:FindFirstChild("Minimal")

local A = {
	card_frame = "rbxassetid://135870692585265", card_hover = "rbxassetid://91031130997663",
	card_selected = "rbxassetid://136868776205032", card_body = "rbxassetid://74661318363033",
	card_mask = "rbxassetid://99518167715441", stopwatch_card = "rbxassetid://107735869124141",
	stopwatch_timer = "rbxassetid://92840523217626", xp_book = "rbxassetid://104655338190166",
	tasks_banner = "rbxassetid://78878483742191", tasks_stripes = "rbxassetid://127738332931108",
	weekly_banner = "rbxassetid://133114352360461", weekly_stripes = "rbxassetid://126565658190477",
	refresh_rim = "rbxassetid://94100330322137", refresh_face = "rbxassetid://109834232571207",
	refresh_mask = "rbxassetid://104822599140981", skip_rim = "rbxassetid://112101885244433",
	skip_face = "rbxassetid://103300176951812", skip_mask = "rbxassetid://134664988595283",
	close_rim = "rbxassetid://72206187825722", close_face = "rbxassetid://82430633644589",
	track_card = "rbxassetid://115572078219231", fill_card = "rbxassetid://71695739305262",
	track_detail = "rbxassetid://83570573153295", fill_detail = "rbxassetid://133325727026506",
	cap = "rbxassetid://122277986859414", claim_rim = "rbxassetid://104916252129067",
	claim_face = "rbxassetid://104972187648079", check = "rbxassetid://112387155856908",
	squares = "rbxassetid://114488488079267",
}
local LUCKY = Font.fromEnum(Enum.Font.LuckiestGuy)
local ASC = 1440 / 2048 -- Luckiest Guy: the baseline sits 0.703 em below the top of its 1 em line box
local INK = 0.3555 -- half the ink of its capitals / digits (0.711 em), above the baseline
local hex = Color3.fromHex
local C = {
	navy = hex("134B7C"), navyShadow = hex("0B2E4D"), task = hex("5C5C5C"), count = hex("8A8A8A"), amountStroke = hex("262626"),
	green = hex("27C142"), green0 = hex("52F066"), green1 = hex("36D84F"), greenStroke = hex("16692A"),
	refreshStroke = hex("8E8E8E"), sure0 = hex("FFC04A"), sure1 = hex("F2901E"), done = hex("3BBF4F"),
	detailCount = hex("9C9C9C"), panel = hex("303034"), track = hex("5A5A5A"), track2 = hex("383838"),
	fill0 = hex("7FE3F7"), fill1 = hex("C4F6FC"), gem0 = hex("F646FF"), gem1 = hex("E23AF2"), redShadow = hex("5A0620"),
}

-- ---------- boxes: { x, y, w, h } in the parent's board px ----------
type Box = { x: number, y: number, w: number, h: number }
local boxes: { [Instance]: Box } = {}
local function B(x: number, y: number, w: number, h: number): Box
	return { x = x, y = y, w = w, h = h }
end
local function place(inst: GuiObject, b: Box, parent: Instance)
	local p = boxes[parent]
	assert(p ~= nil, "no box for " .. parent:GetFullName())
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromScale((b.x + b.w / 2 - p.x) / p.w, (b.y + b.h / 2 - p.y) / p.h)
	inst.Size = UDim2.fromScale(b.w / p.w, b.h / p.h)
	boxes[inst] = b
	inst.Parent = parent
end
local function frame(name: string, parent: Instance, b: Box, props: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	for k, v in props or {} do
		(f :: any)[k] = v
	end
	place(f, b, parent)
	return f
end
local function image(name: string, parent: Instance, b: Box, asset: string, props: { [string]: any }?): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.BackgroundTransparency = 1
	i.BorderSizePixel = 0
	i.Image = asset
	i.ScaleType = Enum.ScaleType.Stretch
	for k, v in props or {} do
		(i :: any)[k] = v
	end
	place(i, b, parent)
	return i
end
-- a button = the hit area (UiFx's, its UiFxScale stays 1) + a Look frame holding its pictures and words (the binder's
-- Pose UIScale: hover / press / pop); returns both
local function button(name: string, parent: Instance, b: Box): (ImageButton, Frame)
	local i = Instance.new("ImageButton")
	i.Name = name
	i.BackgroundTransparency = 1
	i.BorderSizePixel = 0
	i.Image = ""
	i.AutoButtonColor = false
	place(i, b, parent)
	local look = Instance.new("Frame")
	look.Name = "Look"
	look.BackgroundTransparency = 1
	look.BorderSizePixel = 0
	place(look, b, i)
	return i, look
end
local function stroke(parent: Instance, thickness: number, color: Color3, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Thickness = thickness
	s.Color = color
	s.Transparency = transparency or 0
	s:SetAttribute("TasksStroke", thickness) -- the binder writes Thickness = this x the drawn scale (UIScale leaves strokes alone;
	-- not "BaseThickness": UiScale.Attach would scale it by the whole screen instead of its group)
	s.Parent = parent
	return s
end
-- a Luckiest Guy text: TextSize = the Figma size rounded, a 1 em box whose baseline is `base`; al = "l" | "c" | "r" at x
local function text(name: string, parent: Instance, s: string, x: number, base: number, fs: number, al: string, w: number, color: Color3, props: { [string]: any }?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = LUCKY
	t.TextSize = fs
	t.Text = s
	t.TextColor3 = color
	t.TextWrapped = false
	t.TextScaled = false
	t.TextXAlignment = if al == "l" then Enum.TextXAlignment.Left elseif al == "r" then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center
	t.TextYAlignment = Enum.TextYAlignment.Center
	t:SetAttribute("BaseTextSize", fs)
	for k, v in props or {} do
		(t :: any)[k] = v
	end
	local left = if al == "l" then x elseif al == "r" then x - w else x - w / 2
	place(t, B(left, base - ASC * fs, w, fs), parent)
	return t
end
-- a text whose capitals' ink is centred on (cx, cy)
local function inkText(name: string, parent: Instance, s: string, cx: number, cy: number, fs: number, al: string, w: number, color: Color3, props: { [string]: any }?): TextLabel
	return text(name, parent, s, cx, cy + INK * fs, fs, al, w, color, props)
end
local function gradient(parent: Instance, top: Color3, bottom: Color3): UIGradient
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(top, bottom)
	g.Parent = parent
	return g
end
local function shadowOf(label: TextLabel, dx: number, dy: number, color: Color3, transparency: number, withStroke: number?): TextLabel
	local s = label:Clone()
	s.Name = label.Name .. "Shadow"
	for _, c in s:GetChildren() do
		c:Destroy()
	end
	s.TextColor3 = color
	s.TextTransparency = transparency
	s.ZIndex = label.ZIndex - 1
	local b = boxes[label]
	place(s, B(b.x + dx, b.y + dy, b.w, b.h), label.Parent :: Instance)
	if withStroke ~= nil then
		stroke(s, withStroke, color, transparency)
	end
	s:SetAttribute("ShadowOf", label.Name)
	return s
end

local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("TASKS template (PassScreen_Tasks)")
local ok, err = pcall(function()
	-- ================= the ScreenGui =================
	local gui = Instance.new("ScreenGui")
	gui.Name = "PassScreen_Tasks"
	gui.Enabled = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = live.DisplayOrder
	gui:SetAttribute("Version", "Tasks")
	gui:SetAttribute("Figma", "2226:2698 TASKS (NewInkShot, rebuilt by the user 2026-11-18)")
	gui:SetAttribute("DesignWidth", 1920)
	gui:SetAttribute("DesignHeight", 1080)
	gui:SetAttribute("BuiltBy", "tasks_plan build 2026-11-19 (build/code/template_tasks.lua)")
	if minimal ~= nil then
		local m = minimal:Clone()
		m.Parent = gui -- the coming-soon frame (the SHOP topic), unchanged
	end

	local root = Instance.new("Frame")
	root.Name = "Missions"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = gui

	-- E2: the lobby behind, blurred (the binder's Lighting.TasksBlur) under a 22 % scrim (the frame's World 2291:196)
	local scrim = Instance.new("Frame")
	scrim.Name = "Scrim"
	scrim.AnchorPoint = Vector2.new(0.5, 0.5)
	scrim.Position = UDim2.fromScale(0.5, 0.5)
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.BackgroundColor3 = hex("06061A")
	scrim.BackgroundTransparency = 0.78
	scrim.BorderSizePixel = 0
	scrim.ZIndex = 0
	scrim.Parent = root

	local board = Instance.new("Frame")
	board.Name = "Board"
	board.AnchorPoint = Vector2.new(0.5, 0.5)
	board.Position = UDim2.fromScale(0.5, 0.5)
	board.Size = UDim2.fromOffset(1920, 1080)
	board.BackgroundTransparency = 1
	board.BorderSizePixel = 0
	board.ZIndex = 1
	board.Parent = root
	boxes[board] = B(0, 0, 1920, 1080)
	local fit = Instance.new("UIScale")
	fit.Name = "Fit"
	fit.Parent = board

	-- ================= the square overlay (Board Clip 2291:198 > Square Overlay 2226:2792) =================
	-- Party Invite's recipe (reference/party_invite_figma_export/README.md): the ui-resources checkerboard tiled on a
	-- 4407.7 px square turned 11.01 degrees, 1/110 tiles, fading 0 % (top-right) to 33 % (bottom-left); centred where
	-- this frame's overlay sits (it is 0.5 px from Party Invite's). The binder's "Cover" scale fills any screen with it.
	local overlay = frame("Overlay", board, B(0, 0, 1920, 1080), { ZIndex = 0 })
	local cover = Instance.new("UIScale")
	cover.Name = "Cover"
	cover.Parent = overlay
	local L = 4407.744140625
	local cx, cy = 964.71, 523.35
	local squares = image("Squares", overlay, B(cx - L / 2, cy - L / 2, L, L), A.squares, {
		ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromScale(1 / 110, 1 / 110), Rotation = 11.01, ZIndex = 0,
	})
	squares:SetAttribute("Note", "ui-resources Checkerboard Texture Alt (Party Invite's recipe), Figma 2226:2792; fade 0 % top-right -> 33 % bottom-left")
	local sg = Instance.new("UIGradient")
	sg.Rotation = 91.39634704589844
	sg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.447, 1), NumberSequenceKeypoint.new(0.469, 0.98),
		NumberSequenceKeypoint.new(0.502, 0.955), NumberSequenceKeypoint.new(0.536, 0.925), NumberSequenceKeypoint.new(0.57, 0.885),
		NumberSequenceKeypoint.new(0.587, 0.85), NumberSequenceKeypoint.new(0.604, 0.8), NumberSequenceKeypoint.new(0.621, 0.76),
		NumberSequenceKeypoint.new(0.638, 0.71), NumberSequenceKeypoint.new(0.649, 0.69), NumberSequenceKeypoint.new(0.671, 0.67),
		NumberSequenceKeypoint.new(1, 0.67),
	})
	sg.Parent = squares

	-- ================= the TASKS panel (Tasks Panel 2408:1805) =================
	local list = frame("List", board, B(0, 0, 1920, 1080), { ZIndex = 2 })
	list:SetAttribute("Note", "the TASKS panel: the binder places it per device (phone: x0.6 on the left)")
	frame("Panel", list, B(149.02, 226.54, 772.8, 750.53), { BackgroundColor3 = C.panel, BackgroundTransparency = 0.4, ZIndex = 1 })
	local clip = frame("Clip", list, B(149.02, 290.92, 772.8, 686.15), { ClipsDescendants = true, ZIndex = 2, Active = true })
	clip:SetAttribute("Note", "the List Mask 2408:1811: the binder scrolls Clip.Content (rows cloned from Templates)")
	local content = frame("Content", clip, B(0, 290.92, 1920, 686.15), { ZIndex = 2 })
	content:SetAttribute("Note", "board px inside (Offset), moved by the scroll; the binder sizes it to the list")
	for _, edge in { { "EdgeTop", 290.92, 90 }, { "EdgeBottom", 977.07 - 28, -90 } } do
		local e = frame(edge[1] :: string, list, B(149.02, edge[2] :: number, 772.8, 28), {
			BackgroundColor3 = C.panel, BackgroundTransparency = 0, ZIndex = 3, Visible = false,
		})
		local g = Instance.new("UIGradient")
		g.Rotation = edge[3] :: number
		g.Transparency = NumberSequence.new(0.4, 1) -- E8: the panel's own 60 % at the edge, nothing 28 px in
		g.Parent = e
	end
	local bar = frame("ScrollBar", list, B(149.02 + 772.8 - 12, 296.92, 6, 60), {
		BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 4,
	})
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(0.5, 0)
	barCorner.Parent = bar
	-- the banner (TASKS Banner 2408:2021): shape (with its shadow), stripes (clipped to the stripes' box), title
	local banner = frame("Banner", list, B(125.66, 166.8, 828.16, 116.9), { ZIndex = 5 })
	image("Shape", banner, B(125.66, 166.8, 828.16, 116.9), A.tasks_banner, { ZIndex = 5 })
	local sc = frame("StripesClip", banner, B(133.66, 170.8, 812.16, 100.9), { ClipsDescendants = true, ZIndex = 6 })
	image("Stripes", sc, B(133.66, 170.8, 812.16, 100.9), A.tasks_stripes, { ZIndex = 6 })
	local title = text("Title", banner, "TASKS", 149.22, 249.29, 74, "l", 420, Color3.new(1, 1, 1), { ZIndex = 8 })
	stroke(title, 3.5, C.navy)
	shadowOf(title, 0, 3, C.navyShadow, 0.4, 3.5)

	-- ================= the task card (Weekly Card 2408:2027: the selected task) =================
	local detail = frame("Detail", board, B(0, 0, 1920, 1080), { ZIndex = 3 })
	detail:SetAttribute("Note", "the selected task's card: the binder places it per device (phone: x0.8 on the right)")
	frame("Panel", detail, B(1227.1, 639.76, 547.2, 339.23), { BackgroundColor3 = C.panel, BackgroundTransparency = 0.4, ZIndex = 1 })
	-- the dashed divider (2408:2033): 13 dashes, white 25 %
	local dv = frame("Divider", detail, B(1240.54, 793.52, 518.4, 4.8), { ZIndex = 2 })
	local segs = { { 1292, 1309 } }
	for k = 0, 11 do
		local a, b = 1319 + 45 * k, math.min(1355 + 45 * k, 1832)
		if a < 1832 then
			table.insert(segs, { a, b })
		end
	end
	for i, s in segs do
		frame("Dash" .. i, dv, B(s[1] * 0.96, 793.52, (s[2] - s[1]) * 0.96, 4.8), {
			BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.75, ZIndex = 2,
		})
	end
	local body = frame("Body", detail, B(1227.1, 639.76, 547.2, 339.23), { ZIndex = 3 })
	body:SetAttribute("Note", "the swapping words + bar (M3): the binder fades and lifts it")
	local dTitle = text("Title", body, "Win 15 rounds", 1480.7, 738.43, 58, "c", 513, Color3.new(1, 1, 1), { ZIndex = 4 })
	shadowOf(dTitle, 0, 2, Color3.new(0, 0, 0), 0.65)
	text("Pays", body, "+250 coins · +2× XP Boost", 1490.65, 837.55, 29, "c", 513, Color3.new(1, 1, 1), { ZIndex = 4 })
	text("Count", body, "6/15", 1350.58, 876.7, 24, "l", 300, C.detailCount, { ZIndex = 4 })
	local dBar = frame("Bar", body, B(1334.58, 881.89, 330.36, 19.3), { ZIndex = 4 })
	image("Track", dBar, B(1334.58, 882.85, 329.36, 19.3), A.track_detail, { ImageColor3 = C.track2, ZIndex = 4 })
	local dClip = frame("FillClip", dBar, B(1337.46, 881.89, 130, 19.3), { ClipsDescendants = true, ZIndex = 5 })
	local dFill = Instance.new("ImageLabel")
	dFill.Name = "Fill"
	dFill.BackgroundTransparency = 1
	dFill.BorderSizePixel = 0
	dFill.Image = A.fill_detail
	dFill.AnchorPoint = Vector2.new(0.5, 0.5)
	dFill.Size = UDim2.fromOffset(326.48, 19.3) -- fixed: the clip's width shows the progress
	dFill.Position = UDim2.new(0, 326.48 / 2, 0.5, 0)
	dFill.ZIndex = 5
	dFill.Parent = dClip
	gradient(dFill, C.fill0, C.fill1).Rotation = 0
	image("Cap", dBar, B(1338.46 + 128, 882.89, 2.88, 17.3), A.cap, { ImageColor3 = C.fill1, ZIndex = 5 })
	-- the action button: SKIP TASK (a weekly) / CLAIM (a finished daily, special or tier); hidden when it can't act
	local act, actLook = button("ActionBtn", detail, B(1398.94, 911.72, 206.4, 51.89))
	act.ZIndex = 6
	actLook.ZIndex = 6
	image("Rim", actLook, B(1398.94, 911.72, 206.4, 51.89), A.skip_rim, { ZIndex = 6 })
	image("Face", actLook, B(1404.7, 916.53, 193.92, 41.32), A.skip_face, { ZIndex = 7 })
	local sure = image("Sure", actLook, B(1404.7, 916.53, 193.92, 41.32), A.skip_mask, { ZIndex = 8, ImageTransparency = 1 })
	gradient(sure, C.sure0, C.sure1)
	local actLabel = text("Label", actLook, "SKIP TASK", 1502.22, 949.46, 30, "c", 200, Color3.new(1, 1, 1), { ZIndex = 9 })
	stroke(actLabel, 2.5, C.greenStroke)
	-- the banner (WEEKLY Banner 2408:2043)
	local dBan = frame("Banner", detail, B(1210.46, 579.06, 580.48, 110.18), { ZIndex = 10 })
	image("Shape", dBan, B(1210.46, 579.06, 580.48, 110.18), A.weekly_banner, { ZIndex = 10 })
	local dsc = frame("StripesClip", dBan, B(1218.46, 583.06, 564.48, 94.18), { ClipsDescendants = true, ZIndex = 11 })
	image("Stripes", dsc, B(1218.46, 583.06, 564.48, 94.18), A.weekly_stripes, { ZIndex = 11 })
	local kind = text("Kind", dBan, "WEEKLY", 1242.22, 641.61, 53, "l", 330, Color3.new(1, 1, 1), { ZIndex = 13 })
	stroke(kind, 3.5, C.navy)
	shadowOf(kind, 0, 3, C.navyShadow, 0.4, 3.5)
	local time = text("Time", dBan, "128:22:46", 1751.22, 643.64, 46, "r", 300, Color3.new(1, 1, 1), { ZIndex = 13 })
	stroke(time, 3.5, C.navy)
	shadowOf(time, 0, 3, C.navyShadow, 0.4, 3.5)

	-- ================= the X (Close Button 2408:2050; the X in Luckiest Guy, D25) =================
	local close = frame("Close", board, B(0, 0, 1920, 1080), { ZIndex = 4 })
	local x, xLook = button("CloseBtn", close, B(1633.86, 143.6, 121.25, 110.51))
	x.ZIndex = 4
	xLook.ZIndex = 4
	image("Rim", xLook, B(1633.86, 143.6, 121.25, 110.51), A.close_rim, { ZIndex = 4 })
	image("Face", xLook, B(1643.46, 153.21, 102.05, 92.54), A.close_face, { ZIndex = 5 })
	local xl = inkText("X", xLook, "X", 1696.73, 200.15, 70, "c", 100, Color3.new(1, 1, 1), { ZIndex = 7 })
	shadowOf(xl, 0, 2, C.redShadow, 0.6)

	-- ================= fx layer + templates =================
	frame("FlyLayer", board, B(0, 0, 1920, 1080), { ZIndex = 20 })
	local templates = frame("Templates", board, B(0, 0, 1920, 1080), { Visible = false, ZIndex = 1 })
	templates:SetAttribute("Note", "the binder clones these: Card, Timer, Header, Divider, Fly")

	-- Card (a list row; built at the weekly card's spot: frame top T = 369.24)
	local T = 369.24
	local card = frame("Card", templates, B(155.92, T - 11.92, 757.56, 128.59), { ZIndex = 1 })
	card:SetAttribute("FrameTop", T)
	image("Base", card, B(168.22, T, 732.86, 104.75), A.card_frame, { ZIndex = 1 })
	image("HoverLook", card, B(155.92, T - 11.92, 757.56, 128.59), A.card_hover, { ZIndex = 2, ImageTransparency = 1 })
	image("PickedLook", card, B(155.92, T - 11.92, 757.56, 128.59), A.card_selected, { ZIndex = 3, ImageTransparency = 1 })
	image("Body", card, B(270.66, T + 10.09, 618.53, 84.57), A.card_body, { ZIndex = 4 })
	image("Icon", card, B(189.61, T + 22.59, 78.18, 84.24), A.stopwatch_card, { ZIndex = 5 })
	local ring = frame("Ring", card, B(228.7 - 33, T + 60.3 - 33, 66, 66), { ZIndex = 5, Visible = false })
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0.5, 0)
	rc.Parent = ring
	local rs = Instance.new("UIStroke")
	rs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rs.Thickness = 7
	rs.Color = Color3.new(1, 1, 1)
	rs:SetAttribute("TasksStroke", 7)
	rs.Parent = ring
	inkText("RingNum", card, "4", 228.7, T + 60.3, 30, "c", 66, Color3.new(1, 1, 1), { ZIndex = 6, Visible = false })
	text("Task", card, "Win 15 rounds", 304.56, T + 38.92, 31, "l", 360, C.task, { ZIndex = 6 })
	text("Count", card, "6/15", 311.55, T + 59.42, 22, "l", 300, C.count, { ZIndex = 6 })
	image("Track", card, B(301.62, T + 64.83, 312.08, 20.26), A.track_card, { ImageColor3 = C.track, ZIndex = 6 })
	local clipC = frame("FillClip", card, B(299.7, T + 63.87, 130, 22.18), { ClipsDescendants = true, ZIndex = 7 })
	local fill = Instance.new("ImageLabel")
	fill.Name = "Fill"
	fill.BackgroundTransparency = 1
	fill.BorderSizePixel = 0
	fill.Image = A.fill_card
	fill.AnchorPoint = Vector2.new(0.5, 0.5)
	fill.Size = UDim2.fromOffset(314, 22.18)
	fill.Position = UDim2.new(0, 157, 0.5, 0)
	fill.ZIndex = 7
	fill.Parent = clipC
	gradient(fill, C.fill0, C.fill1).Rotation = 0
	image("Cap", card, B(300.7 + 128, T + 64.87, 3.84, 20.18), A.cap, { ImageColor3 = C.fill1, ZIndex = 7 })
	for j, t in { { 674.14, 80.64, 764.5 }, { 781.66, 82.56, 872.6 } } do
		local tile = frame("Tile" .. j, card, B(t[1], T + 12.98, t[2], 80.72), {
			BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = 6,
		})
		gradient(tile, C.gem0, C.gem1)
		image("Icon", tile, B(t[1] + 0.18 * t[2], T + 12.98 + 0.126 * t[2], t[2] * 0.64, 80.72 - 0.36 * t[2]), "", {
			ZIndex = 7, ScaleType = Enum.ScaleType.Fit,
		})
		local word = inkText("Word", tile, "TITLE", t[1] + t[2] / 2, T + 12.98 + 40.36 - 6, 19, "c", t[2], Color3.new(1, 1, 1), { ZIndex = 8, Visible = false })
		stroke(word, 2, hex("2A2F3A"))
		local am = text("Amount" .. j, card, "x250", t[3], T + 88.0, 25, "r", 160, Color3.new(1, 1, 1), { ZIndex = 9, RichText = true })
		stroke(am, 2.2, C.amountStroke)
	end
	-- CLAIM (hidden until the task is done, then it pops up over the bar: the 11-04 Missions rule, D7)
	local claim, claimLook = button("ClaimBtn", card, B(292.76, T + 56.84, 199.76, 36.6))
	claim.ZIndex = 10
	claim.Visible = false
	claimLook.ZIndex = 10
	image("Shadow", claimLook, B(292.76, T + 59.84, 199.76, 36.6), A.claim_rim, { ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.75, ZIndex = 10 })
	image("Rim", claimLook, B(292.76, T + 56.84, 199.76, 36.6), A.claim_rim, { ImageColor3 = C.green, ZIndex = 11 })
	local face = image("Face", claimLook, B(297.56, T + 60.68, 189.2, 28.91), A.claim_face, { ZIndex = 12 })
	gradient(face, C.green0, C.green1)
	local cl = inkText("Label", claimLook, "CLAIM", 393.6, T + 75.14, 30, "c", 190, Color3.new(1, 1, 1), { ZIndex = 13 })
	stroke(cl, 2.5, C.greenStroke)
	-- CLAIMED (a claimed daily / special / tier) or COMPLETE (a finished weekly: paid at once)
	local done = frame("Done", card, B(305.28, T + 57.84, 330, 34.6), { ZIndex = 10, Visible = false })
	image("Check", done, B(305.28, T + 58.82, 32.64, 32.64), A.check, { ImageColor3 = C.done, ZIndex = 10 })
	inkText("Word", done, "CLAIMED", 343.68, T + 75.14, 28, "l", 280, C.done, { ZIndex = 10 })
	-- the shine (E5): a white silhouette of the frame with CardShine's moving band
	image("Shine", card, B(168.22, T, 732.86, 104.75), A.card_mask, { ZIndex = 14, Visible = false, ImageTransparency = 0.25 })

	-- Timer (a stopwatch + countdown row; built at the weekly timer: row top R = 301.49)
	local R = 301.49
	local timer = frame("Timer", templates, B(184.22, R - 2.0, 330, 73.91), { ZIndex = 1 })
	timer:SetAttribute("RowTop", R)
	image("Icon", timer, B(184.66, R - 2.0, 67.92, 72.95), A.stopwatch_timer, { ZIndex = 1 })
	local tm = text("Time", timer, "8:22:47", 272.48, R + 47.77, 45, "l", 240, Color3.new(1, 1, 1), { ZIndex = 3 })
	shadowOf(tm, 0, 2, Color3.new(0, 0, 0), 0.65)

	-- Header (DAILY / SPECIAL / PASS; built at the DAILY header: row top H = 545.6)
	local H = 545.6
	local header = frame("Header", templates, B(174.92, H - 10, 740, 63.3), { ZIndex = 1 })
	header:SetAttribute("RowTop", H)
	local hl = text("Label", header, "DAILY", 177.96, H + 25.05, 45, "l", 300, Color3.new(1, 1, 1), { ZIndex = 3 })
	stroke(hl, 4, hex("111111"))
	shadowOf(hl, 3, 3, hex("111111"), 0, 4)
	local info = text("Info", header, "TIER 4/19", 330, H + 25.05, 38, "l", 300, Color3.new(1, 1, 1), { ZIndex = 3, Visible = false })
	shadowOf(info, 0, 2, Color3.new(0, 0, 0), 0.65).Visible = false
	local refresh, refreshLook = button("RefreshBtn", header, B(323.74, H - 0.01, 164.16, 43.24))
	refresh.ZIndex = 4
	refreshLook.ZIndex = 4
	image("Rim", refreshLook, B(323.74, H - 0.01, 164.16, 43.24), A.refresh_rim, { ZIndex = 4 })
	image("Face", refreshLook, B(331.42, H + 6.71, 145.92, 28.83), A.refresh_face, { ZIndex = 5 })
	local rsure = image("Sure", refreshLook, B(331.42, H + 6.71, 145.92, 28.83), A.refresh_mask, { ZIndex = 6, ImageTransparency = 1 })
	gradient(rsure, C.sure0, C.sure1)
	local rl = text("Label", refreshLook, "Refresh", 400.72, H + 30.89, 26, "c", 150, Color3.new(1, 1, 1), { ZIndex = 7 })
	stroke(rl, 2.5, C.refreshStroke)

	-- Divider (the dashed line between sections, Divider 2408:1875: 16 dashes, white 50 %; built at D = 499.94)
	local D = 499.94
	local divider = frame("Divider", templates, B(171.1, D - 2.9, 738.24, 5.8), { ZIndex = 1 })
	divider:SetAttribute("LineY", D)
	local dsegs = { { 178, 199 } }
	for k = 0, 14 do
		local a, b = 210 + 52 * k, math.min(250 + 52 * k, 947)
		if a < 947 then
			table.insert(dsegs, { a, b })
		end
	end
	for i, s in dsegs do
		frame("Dash" .. i, divider, B(s[1] * 0.96, D - 2.9, (s[2] - s[1]) * 0.96, 5.8), {
			BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.5, ZIndex = 1,
		})
	end

	-- Fly (E6: a word rising from a tile, with its picture in front)
	local fly = frame("Fly", templates, B(700, 500, 420, 40), { ZIndex = 21 })
	image("Icon", fly, B(700, 502, 36, 36), "", { ZIndex = 21, ScaleType = Enum.ScaleType.Fit })
	local fw = text("Word", fly, "+250", 742, 500 + 20 + 0.3555 * 32, 32, "l", 378, hex("FFE08A"), { ZIndex = 22 })
	stroke(fw, 2.5, hex("1B1B1B"))

	-- every GuiObject of the TASKS frame anchored at its centre (the user's rule; Minimal is today's copy, unchanged)
	local off = 0
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
			off += 1
		end
	end
	assert(off == 0, off .. " GuiObjects are not anchored at 0.5, 0.5")
	gui.Parent = Drafts
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error(err, 0)
end
local g = Drafts.PassScreen_Tasks
local counts: { [string]: number } = {}
for _, d in g:GetDescendants() do
	counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
end
local parts = {}
for k, v in counts do
	table.insert(parts, k .. "=" .. v)
end
table.sort(parts)
return "PassScreen_Tasks built: " .. table.concat(parts, ", ")
