--!strict
--[[
	SettingsFinal.StandIn — thin stand-ins SettingsFinal falls back to while the FinalSettings pieces are still being built
	(2026-11-02 FinalSettings build, reference/final_settings/build/CONTRACT.md):
	  StandIn.template() -> ScreenGui     a code-built copy of the CONTRACT §3 template (the import's names, flat colours,
	                                      the Map Voting splat), for specs and Edit previews before Drafts.SettingsScreen_Final
	  StandIn.Rows.build(kind, prototype, item, binding, ctx) -> View    FinalRows' API (§4.3): plain rows, no micro-motion
	  StandIn.ink(layer, options) -> Ink  SettingsInk's API (§4.4): records each call in ink.Calls, draws nothing
	The real modules (Menus.Model.FinalRows / SettingsInk, the imported template) replace them as soon as they exist.
	Owner: FinalSettings build, screen session (2026-11-02; reference/final_settings/build/screen/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local FinalLayout = require(script.Parent.Parent.Parent.Model.FinalLayout)
local SettingsLayout = require(script.Parent.Parent.Parent.Model.SettingsLayout)

local StandIn = {}

local SPLAT = "rbxassetid://104354803303416" -- the Map Voting voter splat (white), PLAN §5d
local GREEN = Color3.fromHex("49f365")
local FONT = Enum.Font.FredokaOne
local BOARD_W, BOARD_H = 1920, 1080

local function centreBox(parent: Instance, name: string, class: string, x: number, y: number, w: number, h: number, pw: number, ph: number): any
	local object = Instance.new(class)
	object.Name = name
	local gui = object :: any
	gui.AnchorPoint = Vector2.new(0.5, 0.5)
	gui.Position = UDim2.fromScale((x + w / 2) / pw, (y + h / 2) / ph)
	gui.Size = UDim2.fromScale(w / pw, h / ph)
	gui.BackgroundTransparency = 1
	gui.BorderSizePixel = 0
	if object:IsA("GuiButton") then
		(object :: any).AutoButtonColor = false
	end
	if object:IsA("TextButton") then
		(object :: any).Text = ""
	end
	object.Parent = parent
	return object
end

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(radius, 0)
	c.Parent = parent
end

-- a text holder like the importer's: Frame > Text (TextScaled FredokaOne)
local function holder(parent: Instance, name: string, text: string, x: number, y: number, w: number, h: number, pw: number, ph: number, color: Color3?, align: Enum.TextXAlignment?): Frame
	local frame = centreBox(parent, name, "Frame", x, y, w, h, pw, ph) :: Frame
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextXAlignment = align or Enum.TextXAlignment.Left
	label.Parent = frame
	return frame
end

----------------------------------------------------------------------------------------------------------- template
-- Row prototypes in the row's own 1341.89 x 76.8 px (header 44, preview 150), named as CONTRACT §3.
local ROW_W, ROW_H = 1341.89, 76.8

local function protoBase(parent: Instance, name: string, h: number, withBg: boolean): Frame
	local row = centreBox(parent, name, "Frame", 0, 0, ROW_W, h, ROW_W, ROW_H) :: Frame
	row.Size = UDim2.fromScale(1, h / ROW_H)
	row.Visible = false
	if withBg then
		local bg = centreBox(row, "Bg", "Frame", 0, 0, ROW_W, h, ROW_W, h) :: Frame
		bg.BackgroundTransparency = 0
		bg.BackgroundColor3 = Color3.fromHex("262626")
		corner(bg, 0.12)
		holder(row, "Title", "TITLE", 22.8, 14.2, 700, 29, ROW_W, h)
		holder(row, "Desc", "Description", 24.68, 46, 700, 18, ROW_W, h, Color3.fromHex("bdbdbd"))
	end
	return row
end

local function buildPrototypes(list: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Prototypes"
	folder.Parent = list
	local slider = protoBase(folder, "SliderRow", ROW_H, true)
	local track = centreBox(slider, "Track", "Frame", 760, 33, 445, 10, ROW_W, ROW_H) :: Frame
	track.BackgroundTransparency = 0
	track.BackgroundColor3 = Color3.fromHex("151515")
	corner(track, 0.5)
	local fill = centreBox(slider, "Fill", "Frame", 760, 33, 200, 10, ROW_W, ROW_H) :: Frame
	fill.BackgroundTransparency = 0
	fill.BackgroundColor3 = GREEN
	corner(fill, 0.5)
	local knob = centreBox(slider, "Knob", "Frame", 950, 28.8, 19, 19, ROW_W, ROW_H) :: Frame
	knob.BackgroundTransparency = 0
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	corner(knob, 0.5)
	holder(slider, "Value", "60", 1255, 24, 70, 28, ROW_W, ROW_H, nil, Enum.TextXAlignment.Left)

	local toggle = protoBase(folder, "ToggleRow", ROW_H, true)
	local pill = centreBox(toggle, "Pill", "Frame", 1208.7, 17.2, 102.5, 41.3, ROW_W, ROW_H) :: Frame
	pill.BackgroundTransparency = 0
	pill.BackgroundColor3 = Color3.fromHex("1a1a1a")
	corner(pill, 0.5)
	local tk = centreBox(toggle, "Knob", "Frame", 1209.7, 17.8, 40, 40, ROW_W, ROW_H) :: Frame
	tk.BackgroundTransparency = 0
	tk.BackgroundColor3 = Color3.new(1, 1, 1)
	corner(tk, 0.5)
	holder(toggle, "OnLabel", "ON", 1228, 28, 30, 18, ROW_W, ROW_H)
	holder(toggle, "OffLabel", "OFF", 1260, 28, 36, 18, ROW_W, ROW_H, Color3.fromHex("bdbdbd"))

	local picker = protoBase(folder, "PickerRow", ROW_H, true)
	local option = centreBox(picker, "Option", "Frame", 1000, 15.8, 112.15, 45.12, ROW_W, ROW_H) :: Frame
	option.BackgroundTransparency = 0
	option.BackgroundColor3 = Color3.fromHex("1a1a1a")
	corner(option, 0.25)
	holder(option, "Label", "LOW", 10, 12, 92, 21, 112.15, 45.12, Color3.fromHex("bdbdbd"), Enum.TextXAlignment.Center)
	local selected = centreBox(picker, "OptionSelected", "Frame", 1170, 10.4, 140.99, 56, ROW_W, ROW_H) :: Frame
	selected.BackgroundTransparency = 0
	selected.BackgroundColor3 = GREEN
	corner(selected, 0.25)
	holder(selected, "Label", "AUTO", 10, 13, 121, 30, 140.99, 56, nil, Enum.TextXAlignment.Center)

	local key = protoBase(folder, "KeyRow", ROW_H, true)
	local keycap = centreBox(key, "Keycap", "Frame", 1187.2, 13.5, 124, 49.8, ROW_W, ROW_H) :: Frame
	local lip = centreBox(keycap, "Lip", "Frame", 0, 4, 124, 45.8, 124, 49.8) :: Frame
	lip.BackgroundTransparency = 0
	lip.BackgroundColor3 = Color3.fromHex("8c8c8c")
	corner(lip, 0.2)
	local face = centreBox(keycap, "Face", "Frame", 0, 0, 124, 45.8, 124, 49.8) :: Frame
	face.BackgroundTransparency = 0
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	corner(face, 0.2)
	holder(keycap, "Label", "SPACE", 8, 12, 108, 22, 124, 49.8, Color3.fromHex("151515"), Enum.TextXAlignment.Center)

	local head = protoBase(folder, "HeaderRow", 44, false)
	holder(head, "Label", "CROSSHAIR", 22.8, 10, 300, 24, ROW_W, 44, Color3.fromHex("c8c8c8"))
	local rule = centreBox(head, "Rule", "Frame", 200, 21, 900, 1.92, ROW_W, 44) :: Frame
	rule.BackgroundTransparency = 0
	rule.BackgroundColor3 = Color3.fromHex("333333")
	holder(head, "Hint", "", 1000, 13, 320, 18, ROW_W, 44, Color3.fromHex("8a8a8a"), Enum.TextXAlignment.Right)

	local preview = protoBase(folder, "PreviewRow", 150, true)
	local box = centreBox(preview, "PreviewBox", "Frame", 1001.7, 16, 320, 118, ROW_W, 150) :: Frame
	box.BackgroundTransparency = 0
	box.BackgroundColor3 = Color3.fromHex("5b8db8")
	box.ClipsDescendants = true
	corner(box, 0.08)
end

-- A tab as the import authors it: every tab frame at the open height (144.07), both art states inside it (the
-- Inactive art at the top, drawn for 117.73), the state it isn't in hidden; a separate green Glow.
local function tab(rail: Instance, name: string, label: string, y: number, open: boolean, railBox: { number })
	local x, w, h = 16.82, 401.41, 144.07
	local button = centreBox(rail, name, "ImageButton", x - railBox[1], y - railBox[2], w, h, railBox[3], railBox[4]) :: ImageButton
	local glow = centreBox(button, "Glow", "ImageLabel", -16, -16, 434, 177, w, h) :: ImageLabel
	glow.BackgroundTransparency = 0.6
	glow.BackgroundColor3 = GREEN
	glow.Visible = open
	corner(glow, 0.2)
	local inactive = centreBox(button, "Inactive", "ImageLabel", -6, -1, 414, 132, w, h) :: ImageLabel
	inactive.BackgroundTransparency = 0
	inactive.BackgroundColor3 = Color3.fromHex("1a1a1a")
	inactive.Visible = not open
	corner(inactive, 0.18)
	local active = centreBox(button, "Active", "ImageLabel", -1.3, -1, 404, 147, w, h) :: ImageLabel
	active.BackgroundTransparency = 0
	active.BackgroundColor3 = GREEN
	active.Visible = open
	corner(active, 0.18)
	if open then
		holder(button, "Label", label, 27.5, 52.2, 300, 46.2, w, h, Color3.new(1, 1, 1), Enum.TextXAlignment.Left)
	else
		holder(button, "Label", label, 21.1, 33.75, 360, 53.1, w, h, Color3.fromHex("c8c8c8"), Enum.TextXAlignment.Center)
	end
	local arrow = centreBox(button, "Arrow", "TextLabel", 340.5, 49.7, 41, 48, w, h) :: TextLabel
	arrow.Text = "▶"
	arrow.TextScaled = true
	arrow.Font = FONT
	arrow.TextColor3 = Color3.new(1, 1, 1)
	arrow.Visible = open
end

local function splat(parent: Instance, name: string, cx: number, cy: number, size: number, rotation: number, pw: number, ph: number, px: number, py: number): ImageLabel
	local image = centreBox(parent, name, "ImageLabel", cx - size / 2 - px, cy - size / 2 - py, size, size, pw, ph) :: ImageLabel
	image.Image = SPLAT
	image.ImageColor3 = GREEN
	image.Rotation = rotation
	return image
end

-- The CONTRACT §3 template, code-built: same names, the preview's board coordinates, flat colours instead of the
-- uploaded art (the Map Voting splat is the real picture).
function StandIn.template(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "SettingsScreen_Final"
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui:SetAttribute("Design", "Final")
	gui:SetAttribute("DesignWidth", BOARD_W)
	gui:SetAttribute("DesignHeight", BOARD_H)
	gui:SetAttribute("StandIn", true)
	gui:SetAttribute("Note", "Code-built stand-in of CONTRACT §3 (SettingsFinal.StandIn), until Drafts.SettingsScreen_Final exists")

	local screen = centreBox(gui, "Screen", "Frame", 0, 0, 1, 1, 1, 1) :: Frame
	local background = centreBox(screen, "Background", "ImageLabel", 0, 0, 1, 1, 1, 1) :: ImageLabel
	background.BackgroundTransparency = 0
	background.BackgroundColor3 = Color3.fromHex("2f8cdd")
	local board = centreBox(screen, "Board", "Frame", 0, 0, 1, 1, 1, 1) :: Frame
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = BOARD_W / BOARD_H
	aspect.AspectType = Enum.AspectType.FitWithinMaxSize
	aspect.DominantAxis = Enum.DominantAxis.Width
	aspect.Parent = board

	local W, H = BOARD_W, BOARD_H
	local fades = centreBox(board, "Fades", "ImageLabel", 0, 0, W, H, W, H) :: ImageLabel
	fades.BackgroundTransparency = 1
	local splats = centreBox(board, "PanelSplats", "Frame", 0, 0, W, H, W, H) :: Frame
	splat(splats, "TopLeft", 520, 140, 190, 18, W, H, 0, 0)
	splat(splats, "TopRight", 1640, 128, 130, -75, W, H, 0, 0)
	splat(splats, "BottomRight", 1770, 948, 190, -32, W, H, 0, 0)
	local panel = centreBox(board, "Panel", "ImageLabel", 505.54, 134, 1389.74, 806.68, W, H) :: ImageLabel
	panel.BackgroundTransparency = 0
	panel.BackgroundColor3 = Color3.fromHex("1c1c1c")
	corner(panel, 0.03)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 3
	stroke.Parent = panel
	splat(board, "BorderSplat", 507, 940, 120, 40, W, H, 0, 0)

	local header = centreBox(board, "Header", "Frame", 530, 150, 1340, 115, W, H) :: Frame
	holder(header, "Title", "GENERAL", 537.94 - 530, 158.68 - 150, 600, 59.3, 1340, 115)
	holder(header, "Subtitle", "Tune how InkShot looks, sounds and plays.", 541.25 - 530, 219.65 - 150, 800, 20.6, 1340, 115, Color3.fromHex("c8c8c8"))
	local divider = centreBox(header, "Divider", "Frame", 539.38 - 530, 260.43 - 150, 1322.55, 1.92, 1340, 115) :: Frame
	divider.BackgroundTransparency = 0
	divider.BackgroundColor3 = Color3.fromHex("333333")

	local list = centreBox(board, "List", "Frame", 530, 286, 1342, 532, W, H) :: Frame
	list.ClipsDescendants = true
	buildPrototypes(list)
	local bar = centreBox(board, "ScrollBar", "Frame", 1877.6, 286, 6, 40, W, H) :: Frame
	bar.BackgroundTransparency = 0.65
	bar.BackgroundColor3 = Color3.new(1, 1, 1)
	corner(bar, 0.5)

	local footer = centreBox(board, "Footer", "Frame", 530, 840, 1340, 70, W, H) :: Frame
	holder(footer, "Version", "V0 (BETA) • UNITED STATES", 553.88 - 530, 865.51 - 840, 400, 18, 1340, 70, Color3.fromHex("6a6a6a"))
	local reset = centreBox(footer, "Reset", "ImageButton", 1479.08 - 530, 846 - 840, 176.96, 55.68, 1340, 70) :: ImageButton
	local resetArt = centreBox(reset, "Art", "ImageLabel", -6, -2, 189, 68, 176.96, 55.68) :: ImageLabel
	resetArt.BackgroundTransparency = 0
	resetArt.BackgroundColor3 = Color3.fromHex("1a1a1a")
	corner(resetArt, 0.25)
	local sure = centreBox(reset, "SureArt", "ImageLabel", 0, 0, 176.96, 55.68, 176.96, 55.68) :: ImageLabel
	sure.BackgroundTransparency = 1
	sure.BackgroundColor3 = Color3.fromHex("ff3d5e")
	sure.ImageTransparency = 1
	corner(sure, 0.25)
	holder(reset, "Label", "RESET", 30, 13, 117, 30, 176.96, 55.68, Color3.fromHex("c8c8c8"), Enum.TextXAlignment.Center)
	local save = centreBox(footer, "Save", "ImageButton", 1663.37 - 530, 846 - 840, 176.96, 55.68, 1340, 70) :: ImageButton
	local glow = centreBox(save, "Glow", "ImageLabel", -15, -15, 207, 86, 176.96, 55.68) :: ImageLabel
	glow.BackgroundTransparency = 0.6
	glow.BackgroundColor3 = GREEN
	corner(glow, 0.3)
	local saveArt = centreBox(save, "Art", "ImageLabel", 0, 0, 176.96, 55.68, 176.96, 55.68) :: ImageLabel
	saveArt.BackgroundTransparency = 0
	saveArt.BackgroundColor3 = GREEN
	corner(saveArt, 0.25)
	holder(save, "Label", "SAVE", 40, 11, 97, 34, 176.96, 55.68, nil, Enum.TextXAlignment.Center)

	local back = centreBox(board, "Back", "ImageButton", 17, 970, 265.29, 83.47, W, H) :: ImageButton
	local backArt = centreBox(back, "Art", "ImageLabel", 0, 0, 265.29, 83.47, 265.29, 83.47) :: ImageLabel
	backArt.BackgroundTransparency = 0
	backArt.BackgroundColor3 = Color3.fromHex("ff3d5e")
	corner(backArt, 0.25)
	holder(back, "Label", "BACK", 60, 18, 145, 48, 265.29, 83.47, nil, Enum.TextXAlignment.Center)

	local railBox = { 16.82, 144.75, 401.41, 589.2 }
	local rail = centreBox(board, "Rail", "Frame", railBox[1], railBox[2], railBox[3], railBox[4], W, H) :: Frame
	splat(rail, "SelectedSplat", 16.82 + 8, 144.75 + 66, 147, -9, railBox[3], railBox[4], railBox[1], railBox[2])
	local gap = 21.6925
	local y = 144.75
	for index, entry in { { "TabGeneral", "GENERAL" }, { "TabAudio", "AUDIO" }, { "TabGraphics", "GRAPHICS" }, { "TabControls", "CONTROLS" } } do
		tab(rail, entry[1], entry[2], y, index == 1, railBox)
		y += (if index == 1 then 144.07 else 117.73) + gap
	end
	return gui
end

----------------------------------------------------------------------------------------------------------- rows
-- FinalRows' View API (§4.3) with plain visuals: enough to bind, edit, reset and lay out every row kind.
local ROWS_KEYTEXT: { [string]: string } = {
	MouseButton1 = "LMB", MouseButton2 = "RMB", MouseButton3 = "MMB", LeftShift = "LSHIFT", RightShift = "RSHIFT",
	LeftControl = "LCTRL", RightControl = "RCTRL", LeftAlt = "LALT", RightAlt = "RALT", Space = "SPACE", Tab = "TAB",
	One = "1", Two = "2", Three = "3", Four = "4",
}

local function setText(holderObject: Instance?, text: string)
	if holderObject == nil then
		return
	end
	if holderObject:IsA("TextLabel") or holderObject:IsA("TextButton") then
		(holderObject :: any).Text = text
		return
	end
	for _, name in { "Text", "Shadow" } do
		local label = holderObject:FindFirstChild(name)
		if label ~= nil and label:IsA("TextLabel") then
			label.Text = text
		end
	end
end

local function place(object: GuiObject?, x: number, y: number, w: number, h: number, rw: number, rh: number)
	if object == nil then
		return
	end
	object.AnchorPoint = Vector2.new(0.5, 0.5)
	object.Position = UDim2.fromScale((x + w / 2) / rw, (y + h / 2) / rh)
	object.Size = UDim2.fromScale(w / rw, h / rh)
end

local function keyText(name: string?): string
	if name == nil or name == "" then
		return ""
	end
	return ROWS_KEYTEXT[name :: string] or string.upper(name :: string)
end

local Rows = {}

function Rows.build(kind: string, prototype: Instance?, item: any, binding: any, ctx: any): any
	local w: number = ctx.Width or ROW_W
	local h: number = ctx.RowHeight or ROW_H
	local k: number = ctx.Scale or 1
	local device: string = ctx.Device or "Mouse"
	local appDevice = if device == "Mouse" then "KeyboardMouse" else device
	local gui: Frame
	if prototype ~= nil and prototype:IsA("Frame") then
		gui = prototype:Clone()
	else
		gui = Instance.new("Frame")
		gui.BackgroundTransparency = 1
	end
	gui.Name = "Row_" .. string.gsub(tostring(item.Key or item.Action or item.Label), "[^%w]", "")
	gui.Visible = true
	gui.AnchorPoint = Vector2.new(0.5, 0.5)
	local key = FinalLayout.keyOf(item, appDevice)
	local row = if key ~= nil then SettingsLayout.findRow(key) else nil
	local view: any = { Gui = gui, Height = h, Kind = kind, Item = item, Focusables = {} }
	local right = w - 18 * k
	local tx, ty, ts = 22.8 * k, 14.2 * k, 24 * k
	local dx, dy, ds = 24.68 * k, 46 * k, 15 * k
	if kind ~= "Header" then
		place(gui:FindFirstChild("Bg") :: GuiObject?, 0, 0, w, h, w, h)
		local shift = (h - (ctx.BaseRowHeight or h)) / 2
		place(gui:FindFirstChild("Title") :: GuiObject?, tx, ty + shift, 700 * k, ts * 1.2, w, h)
		place(gui:FindFirstChild("Desc") :: GuiObject?, dx, dy + shift, 760 * k, ds * 1.2, w, h)
		setText(gui:FindFirstChild("Title"), item.Label)
		setText(gui:FindFirstChild("Desc"), FinalLayout.descOf(item, appDevice))
		local desc = gui:FindFirstChild("Desc") :: GuiObject?
		if desc ~= nil then
			desc.Visible = ctx.HideDesc ~= true
		end
	end
	local hit = Instance.new("TextButton")
	hit.Name = "Hit"
	hit.Text = ""
	hit.BackgroundTransparency = 1
	hit.AutoButtonColor = false
	hit.AnchorPoint = Vector2.new(0.5, 0.5)
	hit.Position = UDim2.fromScale(0.5, 0.5)
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 0
	hit.Selectable = kind ~= "Header" and kind ~= "Preview"
	hit.Parent = gui
	if hit.Selectable then
		view.Focusables = { hit }
	end
	local connections: { RBXScriptConnection } = {}
	local parts: { [string]: any } = {}

	local function value(): any
		return if key ~= nil then binding:Value(key) else nil
	end
	local function draw()
		if kind == "Slider" and row ~= nil then
			local v = value()
			local f = FinalLayout.fraction(item, row, if type(v) == "number" then v else 0)
			local trackW, th = (if ctx.Layout == "Board" then 445.12 else 190) * k, 10 * k
			local valX = right - 30.46 * k
			local trackX = valX - 47.1 * k - trackW
			local cy = h / 2
			place(parts.Track, trackX, cy - th / 2, trackW, th, w, h)
			place(parts.Fill, trackX, cy - th / 2, math.max(th, f * trackW), th, w, h)
			local ks = 19.07 * k
			place(parts.Knob, trackX + f * trackW - ks / 2, cy - ks / 2, ks, ks, w, h)
			place(parts.Value, valX, cy - 14 * k, 70 * k, 28 * k, w, h)
			setText(parts.Value, FinalLayout.formatValue(item, v, row))
			if item.Tint ~= nil and parts.Fill ~= nil then
				parts.Fill.BackgroundColor3 = item.Tint
			end
		elseif kind == "Toggle" then
			local on = value() == (if item.OnValue ~= nil then item.OnValue else true)
			local pw, ph = 102.48 * k, 41.28 * k
			local px, py = right - pw, h / 2 - ph / 2
			place(parts.Pill, px, py, pw, ph, w, h)
			if parts.Pill ~= nil then
				parts.Pill.BackgroundColor3 = if on then GREEN else Color3.fromHex("1a1a1a")
			end
			local ks = 40 * k
			place(parts.Knob, if on then px + pw - ks - k else px + k, py + (ph - ks) / 2, ks, ks, w, h)
			place(parts.OnLabel, px + 19.56 * k, py + 11.45 * k, 30 * k, 18 * k, w, h)
			place(parts.OffLabel, px + 51.36 * k, py + 11.86 * k, 36 * k, 18 * k, w, h)
			if parts.OnLabel ~= nil then
				parts.OnLabel.Visible = on
			end
			if parts.OffLabel ~= nil then
				parts.OffLabel.Visible = not on
			end
		elseif kind == "Picker" or kind == "Stepper" then
			local values = FinalLayout.optionValues(item, row)
			local labels = FinalLayout.optionLabels(item, row)
			local current = value()
			if kind == "Stepper" then
				local sw, sh = 232 * k, 46 * k
				place(parts.Box, right - sw, h / 2 - sh / 2, sw, sh, w, h)
				for index, label in labels do
					if values[index] == current then
						setText(parts.Box and parts.Box:FindFirstChild("Label"), "◀  " .. label .. "  ▶")
					end
				end
				return
			end
			local x = right
			for index = #values, 1, -1 do
				local option = parts.Options[index]
				local chosen = values[index] == current
				local ow = if chosen then 140.99 * k else 112.15 * k
				local oh = if chosen then 56 * k else 45.12 * k
				place(option, x - ow, h / 2 - oh / 2, ow, oh, w, h)
				option.BackgroundColor3 = if chosen then GREEN else Color3.fromHex("1a1a1a")
				setText(option:FindFirstChild("Label"), labels[index])
				x -= ow + 9.7 * k
			end
		elseif kind == "Key" then
			local cw, ch = 124 * k, 49.8 * k
			place(parts.Keycap, right - cw, h / 2 - ch / 2, cw, ch, w, h)
			local text = item.PadGlyph or "—"
			if device ~= "Gamepad" then
				local keys = nil
				local controller = ctx.KeyBindsController
				if controller ~= nil and type(controller.Get) == "function" then
					local ok, got = pcall(controller.Get, controller, item.Action)
					keys = if ok then got else nil
				end
				keys = keys or item.Default or {}
				text = keyText(keys[1])
			end
			setText(parts.Keycap and parts.Keycap:FindFirstChild("Label"), text)
		elseif kind == "Header" then
			place(parts.Label, tx, h / 2 - 12 * k, 300 * k, 24 * k, w, h)
			setText(parts.Label, item.Label)
			local hint = if device == "Gamepad" then item.PadHint else item.Hint
			place(parts.Hint, w - 22 * k - 320 * k, h / 2 - 9 * k, 320 * k, 18 * k, w, h)
			setText(parts.Hint, hint or "")
			place(parts.Rule, tx + 200 * k, h / 2 - 1, math.max(10, w - 22 * k - 340 * k - (tx + 200 * k)), 1.92, w, h)
		elseif kind == "Preview" then
			local bw, bh = 320 * k, 118 * k
			place(parts.Box, right - bw, (h - bh) / 2, bw, bh, w, h)
		end
	end

	-- control parts
	if kind == "Slider" then
		parts.Track = gui:FindFirstChild("Track")
		parts.Fill = gui:FindFirstChild("Fill")
		parts.Knob = gui:FindFirstChild("Knob")
		parts.Value = gui:FindFirstChild("Value")
		local dragging: InputObject? = nil
		local function dragTo(x: number)
			local track = parts.Track :: GuiObject?
			if track == nil or row == nil or key == nil or track.AbsoluteSize.X <= 0 then
				return
			end
			local f = (x - track.AbsolutePosition.X) / track.AbsoluteSize.X
			binding:SetValue(key, FinalLayout.valueAt(item, row, f))
		end
		table.insert(connections, hit.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = input
				dragTo(input.Position.X)
			end
		end))
		table.insert(connections, UserInputService.InputChanged:Connect(function(input: InputObject)
			if dragging ~= nil and (input == dragging or input.UserInputType == Enum.UserInputType.MouseMovement) then
				dragTo(input.Position.X)
			end
		end))
		table.insert(connections, UserInputService.InputEnded:Connect(function(input: InputObject)
			if dragging ~= nil and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
				dragging = nil
			end
		end))
	elseif kind == "Toggle" then
		parts.Pill = gui:FindFirstChild("Pill")
		parts.Knob = gui:FindFirstChild("Knob")
		parts.OnLabel = gui:FindFirstChild("OnLabel")
		parts.OffLabel = gui:FindFirstChild("OffLabel")
		table.insert(connections, hit.Activated:Connect(function()
			view:Activate(hit)
		end))
	elseif kind == "Picker" or kind == "Stepper" then
		local option = gui:FindFirstChild("Option") :: GuiObject?
		local selected = gui:FindFirstChild("OptionSelected") :: GuiObject?
		parts.Options = {}
		if kind == "Stepper" then
			local box = if option ~= nil then option else Instance.new("Frame")
			if box:FindFirstChild("Label") == nil then
				holder(box, "Label", "", 0, 0, 10, 10, 10, 10, nil, Enum.TextXAlignment.Center)
			end
			box.Parent = gui
			parts.Box = box
			if selected ~= nil then
				selected:Destroy()
			end
			table.insert(connections, hit.Activated:Connect(function()
				view:Activate(hit)
			end))
		else
			local values = FinalLayout.optionValues(item, row)
			for index, optionValue in values do
				local copy = (if option ~= nil then option:Clone() else Instance.new("Frame")) :: GuiObject
				copy.Name = "Option" .. index
				copy.Parent = gui
				local button = Instance.new("TextButton")
				button.Name = "Pick"
				button.Text = ""
				button.BackgroundTransparency = 1
				button.AnchorPoint = Vector2.new(0.5, 0.5)
				button.Position = UDim2.fromScale(0.5, 0.5)
				button.Size = UDim2.fromScale(1, 1)
				button.Selectable = false
				button.Parent = copy
				table.insert(connections, button.Activated:Connect(function()
					if key ~= nil then
						binding:SetValue(key, optionValue)
					end
				end))
				parts.Options[index] = copy
			end
			if option ~= nil then
				option:Destroy()
			end
			if selected ~= nil then
				selected:Destroy()
			end
		end
	elseif kind == "Key" then
		parts.Keycap = gui:FindFirstChild("Keycap")
	elseif kind == "Header" then
		parts.Label = gui:FindFirstChild("Label")
		parts.Rule = gui:FindFirstChild("Rule")
		parts.Hint = gui:FindFirstChild("Hint")
	elseif kind == "Preview" then
		parts.Box = gui:FindFirstChild("PreviewBox")
	end

	function view.Step(_self: any, _now: number): boolean
		return false
	end
	function view.Refresh(_self: any)
		draw()
	end
	function view.Activate(_self: any, _object: GuiObject?): boolean
		if key == nil or row == nil then
			return false
		end
		if kind == "Toggle" then
			local on = binding:Value(key) == (if item.OnValue ~= nil then item.OnValue else true)
			binding:SetValue(key, if on then (if item.OffValue ~= nil then item.OffValue else false) else (if item.OnValue ~= nil then item.OnValue else true))
			return true
		elseif kind == "Picker" or kind == "Stepper" then
			return view:Adjust(1)
		end
		return false
	end
	function view.Adjust(_self: any, direction: number): boolean
		if key == nil or row == nil then
			return false
		end
		if kind == "Slider" then
			return binding:Nudge(key, direction)
		elseif kind == "Toggle" then
			local want = if direction > 0 then (if item.OnValue ~= nil then item.OnValue else true) else (if item.OffValue ~= nil then item.OffValue else false)
			return binding:SetValue(key, want)
		elseif kind == "Picker" or kind == "Stepper" then
			local values = FinalLayout.optionValues(item, row)
			local index = table.find(values, binding:Value(key)) or 1
			local nextIndex = math.clamp(index + (if direction < 0 then -1 else 1), 1, #values)
			return binding:SetValue(key, values[nextIndex])
		end
		return false
	end
	function view.Hover(_self: any, on: boolean)
		local bg = gui:FindFirstChild("Bg") :: GuiObject?
		if bg ~= nil then
			bg.BackgroundColor3 = if on then Color3.fromHex("303030") else Color3.fromHex("262626")
		end
	end
	function view.ResetToDefault(_self: any, delay: number)
		task.delay(delay, function()
			if kind == "Key" then
				local controller = ctx.KeyBindsController
				if controller ~= nil and type(controller.Reset) == "function" then
					pcall(controller.Reset, controller, item.Action)
				end
			elseif key ~= nil and row ~= nil then
				binding:SetValue(key, row.Default)
			end
		end)
	end
	function view.Destroy(_self: any)
		for _, connection in connections do
			connection:Disconnect()
		end
		gui:Destroy()
	end
	draw()
	return view
end

StandIn.Rows = Rows

----------------------------------------------------------------------------------------------------------- ink
-- SettingsInk's API (§4.4): every call is recorded in ink.Calls ({ Name, Target, Color, Count }); nothing is drawn.
function StandIn.ink(_layer: Frame, _options: any?): any
	local ink: any = { Calls = {}, StandIn = true }
	local function record(name: string, target: Instance?, color: Color3?, count: number?)
		table.insert(ink.Calls, { Name = name, Target = if target ~= nil then target.Name else nil, Color = color, Count = count })
	end
	function ink.Press(_self: any, target: GuiObject, color: Color3?, drops: number?, _size: number?)
		record("Press", target, color, drops)
	end
	function ink.Land(_self: any, target: GuiObject, color: Color3?, options: any?)
		record("Land", target, color, options and options.Drops)
	end
	function ink.Flick(_self: any, target: GuiObject, color: Color3?, n: number?)
		record("Flick", target, color, n)
	end
	function ink.Dot(_self: any, target: GuiObject, color: Color3?, n: number?)
		record("Dot", target, color, n)
	end
	function ink.Toast(_self: any, toast: GuiObject)
		record("Toast", toast, nil, nil)
	end
	function ink.OpenFlash(_self: any, panel: GuiObject)
		record("OpenFlash", panel, nil, nil)
	end
	function ink.Close(_self: any)
		record("Close", nil, nil, nil)
	end
	function ink.Step(_self: any, _now: number): boolean
		return false
	end
	function ink.Clear(_self: any) end
	function ink.Destroy(_self: any) end
	return ink
end

-- The KeyBinds actions the stand-in lists (Shared.Input.KeyBinds when it exists).
function StandIn.actions(): { any }
	local ok, kb = pcall(function(): any
		return require(ReplicatedStorage.Shared.Input.KeyBinds) :: any
	end)
	if ok and type(kb) == "table" and type(kb.Actions) == "table" then
		return kb.Actions
	end
	return FinalLayout.FALLBACK_BINDS :: any
end

return StandIn
