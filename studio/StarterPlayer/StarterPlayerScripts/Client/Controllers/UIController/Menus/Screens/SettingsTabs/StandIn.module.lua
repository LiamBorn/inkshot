--!strict
--[[
	SettingsTabs.StandIn — a code-built copy of the NewInkShot Settings template (build/CONTRACT.md §3: the same names, the
	GENERAL board's boxes in design px), for specs and previews while the Figma import is missing. No pictures: plates draw
	nothing, texts use the design's fonts. StandIn.template() -> ScreenGui (attribute StandIn = true).
	Owner: the build's binder helper (2026-11-18).
]]

local StandIn = {}

local LUCKIEST = Font.fromEnum(Enum.Font.LuckiestGuy)
local CAPTION = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local VALUE = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)
local DESC = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

local function place(o: GuiObject, x: number, y: number, w: number, h: number)
	o.AnchorPoint = Vector2.new(0.5, 0.5)
	o.Position = UDim2.fromOffset(x + w / 2, y + h / 2)
	o.Size = UDim2.fromOffset(w, h)
end

local function frame(name: string, parent: Instance, x: number, y: number, w: number, h: number, color: Color3?, alpha: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color or Color3.new(1, 1, 1)
	f.BackgroundTransparency = if color ~= nil then 1 - (alpha or 1) else 1
	place(f, x, y, w, h)
	f.Parent = parent
	return f
end

local function image(name: string, parent: Instance, x: number, y: number, w: number, h: number, color: Color3?, alpha: number?, button: boolean?): GuiObject
	local i: any = Instance.new(if button then "ImageButton" else "ImageLabel")
	i.Name = name
	i.BorderSizePixel = 0
	i.BackgroundTransparency = 1
	i.Image = ""
	i.ImageColor3 = color or Color3.new(1, 1, 1)
	i.ImageTransparency = 1 - (alpha or 1)
	if button then
		i.AutoButtonColor = false
	end
	place(i, x, y, w, h)
	i.Parent = parent
	return i
end

local function text(name: string, parent: Instance, x: number, y: number, w: number, h: number, words: string, font: Font, size: number, color: Color3, align: Enum.TextXAlignment?, button: boolean?): GuiObject
	local t: any = Instance.new(if button then "TextButton" else "TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = font
	t.TextSize = size
	t.TextColor3 = color
	t.Text = words
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	if button then
		t.AutoButtonColor = false
	end
	place(t, x, y, w, h)
	t.Parent = parent
	return t
end

local function rowBase(name: string, parent: Instance, h: number, caption: boolean): Frame
	local row = frame(name, parent, 0, 0, 514, h)
	image("Face", row, 0, 0, 514, h, hex("353545"))
	image("Rim", row, 3.6, 3.4, 506.4, h - 6.8, hex("4a495e"))
	if caption then
		text("Title", row, 19.2, if h > 100 then 15.7 else 17.5, 330, 28, "TITLE", LUCKIEST, 28, hex("ffffff"))
		text("Caption", row, 18.5, if h > 100 then 41 else 43.2, 340, 18, "CAPTION", CAPTION, 15, hex("9c9ba6"))
	else
		text("Title", row, 22.4, (h - 26) / 2, 260, 26, "TITLE", LUCKIEST, 26, hex("ffffff"))
	end
	return row
end

function StandIn.template(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "SettingsScreen"
	gui.Enabled = false
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui:SetAttribute("Design", "Tabs")
	gui:SetAttribute("StandIn", true)
	gui:SetAttribute("DesignWidth", 1920)
	gui:SetAttribute("DesignHeight", 1080)
	gui:SetAttribute("Blur", 12)

	local screen = Instance.new("Frame")
	screen.Name = "Screen"
	screen.BackgroundTransparency = 1
	screen.AnchorPoint = Vector2.new(0.5, 0.5)
	screen.Position = UDim2.fromScale(0.5, 0.5)
	screen.Size = UDim2.fromScale(1, 1)
	screen.Parent = gui

	local squares = Instance.new("Frame")
	squares.Name = "Squares"
	squares.BackgroundTransparency = 1
	squares.AnchorPoint = Vector2.new(0.5, 0.5)
	squares.Position = UDim2.fromScale(0.5, 0.5)
	squares.Size = UDim2.fromScale(1, 1)
	squares.Parent = screen
	local tile = Instance.new("ImageLabel")
	tile.Name = "SquareTile"
	tile.BackgroundTransparency = 1
	tile.ImageTransparency = 0.7
	tile.AnchorPoint = Vector2.new(0.5, 0.5)
	tile.Position = UDim2.fromScale(0.5, 0.5)
	tile.Size = UDim2.fromScale(1, 1)
	tile.Parent = squares

	local status = Instance.new("Frame")
	status.Name = "ServerStatus"
	status.BackgroundTransparency = 1
	status.AnchorPoint = Vector2.new(1, 0)
	status.Position = UDim2.new(1, -79, 0, 36)
	status.Size = UDim2.fromOffset(241, 26)
	status.Parent = screen
	for _, name in { "Region", "Ping", "FPS", "Version" } do
		text(name, status, 0, 0, 60, 26, name, LUCKIEST, 18, hex("c9cbcf"))
	end
	image("Pin", status, 0, 0, 12, 19, hex("c9cbcf"))

	local window = Instance.new("Frame")
	window.Name = "Window"
	window.BackgroundTransparency = 1
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(1148.83, 819.84)
	window.Parent = screen
	local fit = Instance.new("UIScale")
	fit.Name = "Fit"
	fit.Parent = window

	-- tabs (GENERAL selected, as the board)
	local tabs = frame("Tabs", window, 0, 61.1, 1028.4, 48.3)
	local xs, ws = { 0, 206.4, 412.4, 619.4, 819.4 }, { 203.5, 203.5, 203.5, 203.5, 209.0 }
	local labels = { "GENERAL", "VISUALS", "KEYBINDS", "CROSSHAIR", "AUDIO" }
	for i = 1, 5 do
		local tab = image("Tab" .. i, tabs, xs[i], 0, ws[i], 48.3, nil, 0, true)
		image("Shadow", tab, 3.8, 4.8, ws[i], 48.3, hex("000000"), if i == 1 then 0.45 else 0)
		image("Plate", tab, 0, 0, ws[i], 48.3, if i == 1 then hex("ffffff") else hex("0a0514"), if i == 1 then 1 else 0.42)
		text("Label", tab, 0, 9, ws[i], 31, labels[i], LUCKIEST, 31, if i == 1 then hex("040a51") else hex("ffffff"), Enum.TextXAlignment.Center)
	end

	-- the X
	local close = image("Close", window, 1067.8, 0, 81.0, 73.8, nil, 0, true)
	image("Rim", close, 0, 0, 81.0, 73.8, hex("f21b52"))
	image("Face", close, 6.4, 6.4, 68.2, 61.8, hex("c21143"))
	text("X", close, 26.2, 19.7, 29.1, 46.7, "X", LUCKIEST, 46, hex("ffffff"), Enum.TextXAlignment.Center)

	-- the list
	local list = frame("List", window, 36.4, 127.7, 536, 692.2)
	frame("Panel", list, 0, 0, 536, 692.2, hex("00051b"), 0.45)
	local rows = Instance.new("ScrollingFrame")
	rows.Name = "Rows"
	rows.BackgroundTransparency = 1
	rows.BorderSizePixel = 0
	rows.ScrollBarThickness = 0
	rows.CanvasSize = UDim2.new()
	rows.ClipsDescendants = true
	place(rows, 0, 0, 528, 692.2)
	rows.Parent = list
	frame("Thumb", list, 528.4, 0, 7.7, 328.1, hex("adacb3"), 1)

	frame("Divider", window, 581.4, 127.7, 7.7, 692.2, hex("ffffff"), 0.55)

	-- the info panel
	local info = frame("Info", window, 589.1, 127.7, 403.2, 692.2)
	frame("Panel", info, 0, 0, 403.2, 692.2, hex("00051b"), 0.45)
	local preview = frame("Preview", info, 40.8, 28.3, 322.1, 166.6)
	frame("Box", preview, 0, 0, 322.1, 166.6, hex("ffffff"), 1)
	text("Title", info, 19.1, 28.1, 366.7, 33, "TITLE", LUCKIEST, 32, hex("ffffff"))
	frame("Underline", info, 19.2, 60.4, 366.7, 2.9, hex("ffffff"), 0.29)
	local desc = text("Description", info, 19.6, 72.6, 366.7, 300, "", DESC, 19, hex("b9b6bd")) :: TextLabel
	desc.TextWrapped = true
	desc.TextYAlignment = Enum.TextYAlignment.Top
	local foot = frame("Foot", info, 18.0, 618.1, 367.2, 50)
	for i, name in { "Lobby", "ResetTab" } do
		local plate = image(name, foot, if i == 1 then 0 else 189.6, 0, 177.6, 50, nil, 0, true)
		image("Face", plate, 0, 0, 177.6, 50, hex("353545"))
		image("Rim", plate, 3.0, 3.4, 171.1, 43.2, hex("4a495e"))
		text("Label", plate, 0, 13.5, 177.6, 23, if i == 1 then "LOBBY" else "RESET TAB", LUCKIEST, 23, hex("ffffff"), Enum.TextXAlignment.Center)
	end

	-- prototypes (row-relative boxes from the boards)
	local protos = Instance.new("Folder")
	protos.Name = "Prototypes"
	protos.Parent = screen

	local slider = rowBase("SliderRow", protos, 108.5, true)
	local minus = image("Minus", slider, 22.3, 66.3, 34.1, 29.8, hex("fefefd"), 1, true)
	image("Shape", minus, 0, 0, 34.1, 29.8, hex("fefefd"))
	frame("Glyph", minus, 11.5, 13.1, 11.5, 6.2, hex("020414"), 1)
	image("Track", slider, 65.0, 65.8, 376.8, 29.3, hex("22202c"))
	local fill = frame("Fill", slider, 65.0, 69.2, 183, 25.8)
	fill.ClipsDescendants = true
	image("Art", fill, 0, 0, 376.8, 25.8, hex("02c3fe"))
	local plus = image("Plus", slider, 450.2, 66.0, 33.8, 30.0, hex("fefefd"), 1, true)
	image("Shape", plus, 0, 0, 33.8, 30.0, hex("fefefd"))
	image("Glyph", plus, 10.2, 9.3, 14.8, 14.8, hex("020414"))
	local vbox = frame("ValueBox", slider, 374.1, 12.0, 109.9, 42.7)
	image("Shadow", vbox, 3.5, 3.5, 109.9, 42.7, hex("000000"), 0.45)
	image("Box", vbox, 0, 0, 109.9, 42.7, hex("ffffff"))
	text("Value", vbox, 0, 5.4, 109.9, 31, "82", VALUE, 30, hex("060707"), Enum.TextXAlignment.Center)

	local toggle = rowBase("ToggleRow", protos, 73, true)
	local t = image("Toggle", toggle, 389.2, 12.2, 109.7, 47.3, nil, 0, true)
	image("Pill", t, 0, 0, 109.7, 47.3, hex("00051a"))
	image("KnobOff", t, 6.0, 8.9, 47.8, 33.8, hex("f5017c"))
	image("KnobOn", t, 56.9, 5.6, 47.3, 37.0, hex("0aec5d"))

	local dropRow = rowBase("DropRow", protos, 73, true)
	local dd = image("Dropdown", dropRow, 338.1, 14.6, 146.4, 43.2, nil, 0, true)
	image("Shadow", dd, 3.5, 3.5, 146.4, 43.2, hex("000000"), 0.45)
	image("Box", dd, 0, 0, 146.4, 43.2, hex("ffffff"))
	text("Value", dd, 11.6, 11.1, 100, 21, "HOLD", LUCKIEST, 21, hex("040519"))
	image("Arrow", dd, 116.7, 13.2, 19.2, 15.8, hex("040519"))

	local keyRow = rowBase("KeyRow", protos, 72, false)
	text("Key1", keyRow, 284.6, 21.5, 60, 31, "C", LUCKIEST, 30, hex("ffffff"), Enum.TextXAlignment.Center, true)
	text("Key2", keyRow, 356.0, 21.5, 60, 31, "LCTRL", LUCKIEST, 25, hex("ffffff"), Enum.TextXAlignment.Center, true)
	local trash = image("Trash", keyRow, 443.5, 23.0, 25.4, 27.2, hex("fefefd"), 1, true)
	image("Art", trash, 0, 0, 25.4, 27.2, hex("fefefd"))

	local swatchRow = rowBase("SwatchRow", protos, 72, false)
	local sw = image("Swatch", swatchRow, 402.2, 17.1, 71.0, 40.1, nil, 0, true)
	image("Shadow", sw, 3.5, 3.5, 71.0, 40.1, hex("000000"), 0.45)
	image("Box", sw, 0, 0, 71.0, 40.1, hex("ffffff"))

	image("Outline108", protos, -4.6, -4.3, 521, 119.5, hex("ffffff"))
	image("Outline73", protos, -4.6, -4.3, 521, 84, hex("ffffff"))
	return gui
end

return StandIn
