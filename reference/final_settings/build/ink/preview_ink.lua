--[[
	preview_ink.lua — Edit-mode preview of Menus.Model.SettingsInk (fs-ink session, 2026-11-02;
	reference/final_settings/build/ink/CHANGES.md). Paste it INLINE into execute_luau (Edit); a GetAsync + loadstring
	driver was refused by the auto-mode classifier before (memory: wip-place-codebase).

	It builds a code-made stand-in of the FinalSettings board (the import's template wasn't in yet; the names follow
	build/CONTRACT.md §3) in a NON-ARCHIVABLE folder StarterGui.InkPreview, binds a SettingsInk to a fake clock, and
	leaves helpers in _G.InkPreview. Nothing connects to anything: each call moves the clock and steps once.
	  _G.InkPreview.run(name)   fires a moment and steps to its sample time; then call screen_capture
	                            names: I1a I1b I2 I3 I4 I5to8 I8deny I9a I9b I10a I10b
	  _G.InkPreview.cleanup()   destroys the folder (and the ink) and clears _G.InkPreview
	Each still: one execute_luau `return _G.InkPreview.run("I3")`, then screen_capture.
]]

local StarterGui = game:GetService("StarterGui")
local devtools = game.ServerStorage.DevTools
local Menus = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus
local F = loadstring(devtools.FreshRequire.Source)()
local SettingsInk = F.new():Require(Menus.Model.SettingsInk)

if _G.InkPreview ~= nil then
	pcall(_G.InkPreview.cleanup)
end
local old = StarterGui:FindFirstChild("InkPreview")
if old ~= nil then
	old:Destroy()
end

local GREEN, RED = Color3.fromHex("49f365"), Color3.fromHex("ff3d5e")
local VOTER_SPLAT = "rbxassetid://104354803303416" -- MapVotingScreen.Screen.Templates.VoterSplat.Splat
local DW, DH = 1920, 1080

local folder = Instance.new("Folder")
folder.Name = "InkPreview"
folder.Archivable = false
local gui = Instance.new("ScreenGui")
gui.Name = "SettingsScreen_InkPreview"
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = folder

local function px(x: number, y: number): UDim2
	return UDim2.fromScale(x / DW, y / DH)
end

-- a part in design px of the 1920 x 1080 board (scale units, like the importer's --board)
local function part(class: string, name: string, parent: Instance, x: number, y: number, w: number, h: number, z: number, color: Color3?): GuiObject
	local made = Instance.new(class) :: any
	made.Name = name
	made.Position = UDim2.fromScale(x / (parent:GetAttribute("W") or DW), y / (parent:GetAttribute("H") or DH))
	made.Size = UDim2.fromScale(w / (parent:GetAttribute("W") or DW), h / (parent:GetAttribute("H") or DH))
	made.ZIndex = z
	made.BorderSizePixel = 0
	if color ~= nil then
		made.BackgroundColor3 = color
		made.BackgroundTransparency = 0
	else
		made.BackgroundTransparency = 1
	end
	if made:IsA("GuiButton") then
		made.AutoButtonColor = false
	end
	made:SetAttribute("W", w)
	made:SetAttribute("H", h)
	made.Parent = parent
	return made
end

local function corner(g: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(r, 0)
	c.Parent = g
end

local function label(parent: Instance, text: string, x: number, y: number, w: number, h: number, size: number, color: Color3, z: number, align: Enum.TextXAlignment?): TextLabel
	local l = part("TextLabel", "Label", parent, x, y, w, h, z) :: TextLabel
	l.Text = text
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = false
	l.TextSize = size
	l.TextColor3 = color
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l:SetAttribute("DesignTextSize", size)
	return l
end

local function splatArt(parent: Instance, name: string, cx: number, cy: number, size: number, rotation: number, z: number): ImageLabel
	local s = part("ImageLabel", name, parent, cx, cy, size, size, z) :: ImageLabel
	s.AnchorPoint = Vector2.new(0.5, 0.5)
	s.Image = VOTER_SPLAT
	s.ImageColor3 = GREEN
	s.Rotation = rotation
	return s
end

-- the screen: background outside the board, the 1920 x 1080 board fitted in the viewport
local screen = part("Frame", "Screen", gui, 0, 0, DW, DH, 1)
screen.Size = UDim2.fromScale(1, 1)
screen.Position = UDim2.fromScale(0, 0)
local background = part("Frame", "Background", screen, 0, 0, DW, DH, 1, Color3.fromHex("3b8de0"))
background.Size = UDim2.fromScale(1, 1)
local board = part("Frame", "Board", screen, 0, 0, DW, DH, 2)
board.AnchorPoint = Vector2.new(0.5, 0.5)
board.Position = UDim2.fromScale(0.5, 0.5)
board.Size = UDim2.fromScale(1, 1)
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio = DW / DH
aspect.Parent = board
board:SetAttribute("W", DW)
board:SetAttribute("H", DH)

local fades = part("Frame", "Fades", board, 470, 110, 1450, 860, 1, Color3.fromHex("2f74bd"))
fades.BackgroundTransparency = 0.5
corner(fades, 0.05)
local splats = part("Frame", "PanelSplats", board, 0, 0, DW, DH, 2)
splatArt(splats, "TopLeft", 520, 140, 190, 18, 1)
splatArt(splats, "TopRight", 1640, 128, 130, -75, 2)
splatArt(splats, "BottomRight", 1770, 948, 190, -32, 3)
local panel = part("Frame", "Panel", board, 505.5, 134, 1389.7, 806.7, 3, Color3.fromHex("0c0c0c"))
corner(panel, 0.03)
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.new(1, 1, 1)
stroke.Thickness = 5
stroke.Parent = panel
splatArt(board, "BorderSplat", 507, 940, 120, 40, 4)

local header = part("Frame", "Header", board, 552, 150, 1300, 120, 5)
label(header, "GENERAL", 0, 0, 600, 70, 46, Color3.new(1, 1, 1), 1, Enum.TextXAlignment.Left)
label(header, "Tune how InkShot looks, sounds and plays.", 0, 62, 900, 34, 18, Color3.fromHex("c8c8c8"), 2, Enum.TextXAlignment.Left)

-- the list: five rows of the General page, with each control the ink lands on
local list = part("Frame", "List", board, 530, 286, 1342, 532, 6)
local rows: { [string]: GuiObject } = {}
local function row(i: number, title: string, desc: string): GuiObject
	local r = part("Frame", "Row" .. i, list, 0, (i - 1) * 96, 1342, 84, i)
	local bg = part("Frame", "Bg", r, 0, 0, 1342, 84, 1, Color3.fromHex("262626"))
	corner(bg, 0.12)
	label(r, title, 24, 10, 600, 36, 24, Color3.new(1, 1, 1), 2, Enum.TextXAlignment.Left)
	label(r, desc, 24, 44, 700, 26, 15, Color3.fromHex("bdbdbd"), 3, Enum.TextXAlignment.Left)
	return r
end
local r1 = row(1, "MUSIC", "Background music volume")
part("Frame", "Track", r1, 900, 37, 330, 10, 4, Color3.fromHex("151515"))
part("Frame", "Fill", r1, 900, 37, 198, 10, 5, GREEN)
local sliderKnob = part("Frame", "Knob", r1, 1088, 32, 20, 20, 6, Color3.new(1, 1, 1))
corner(sliderKnob, 0.5)
label(r1, "60", 1250, 22, 60, 40, 23, Color3.new(1, 1, 1), 7)
rows.SliderKnob = sliderKnob
local r2 = row(2, "CAMERA SHAKE", "Shake the camera on hits and landings")
local pill = part("Frame", "Pill", r2, 1220, 25, 84, 34, 4, GREEN)
corner(pill, 0.5)
local toggleKnob = part("Frame", "Knob", r2, 1272, 28, 28, 28, 5, Color3.new(1, 1, 1))
corner(toggleKnob, 0.5)
rows.ToggleKnob = toggleKnob
local r3 = row(3, "SHOW FPS", "Display your frame rate in the corner")
local pill3 = part("Frame", "Pill", r3, 1220, 25, 84, 34, 4, Color3.fromHex("1a1a1a"))
corner(pill3, 0.5)
local knob3 = part("Frame", "Knob", r3, 1224, 28, 28, 28, 5, Color3.new(1, 1, 1))
corner(knob3, 0.5)
local r4 = row(4, "GRAPHICS QUALITY", "Lower it for smoother runs on older devices")
local options = {}
for i, name in { "AUTO", "LOW", "MEDIUM", "HIGH" } do
	local selected = i == 3
	local w, h = if selected then 141 else 112, if selected then 56 else 45
	local x = 820 + (i - 1) * 124
	local o = part("ImageButton", "Option" .. name, r4, x, (84 - h) / 2, w, h, 3 + i, if selected then GREEN else Color3.fromHex("1a1a1a"))
	corner(o, 0.15)
	label(o, name, 0, 0, w, h, if selected then 22 else 16, if selected then Color3.new(1, 1, 1) else Color3.fromHex("bdbdbd"), 1)
	options[name] = o
end
rows.Option = options.MEDIUM
local r5 = row(5, "JUMP", "Press the cap, then a key")
local keycap = part("Frame", "Keycap", r5, 1150, 14, 150, 58, 4)
local lip = part("Frame", "Lip", keycap, 0, 6, 150, 52, 1, Color3.fromHex("9a9a9a"))
corner(lip, 0.18)
local face = part("Frame", "Face", keycap, 0, 0, 150, 50, 2, Color3.new(1, 1, 1))
corner(face, 0.18)
label(keycap, "SPACE", 0, 0, 150, 50, 22, Color3.fromHex("1a1a1a"), 3)
rows.Keycap = keycap

-- footer: version, RESET, SAVE, the toast in the empty middle
local footer = part("Frame", "Footer", board, 0, 0, DW, DH, 7)
label(footer, "V0 (BETA) • UNITED STATES", 554, 862, 300, 24, 15, Color3.fromHex("6a6a6a"), 1, Enum.TextXAlignment.Left)
local reset = part("ImageButton", "Reset", footer, 1479.08, 846, 176.96, 55.68, 2, Color3.fromHex("2a2a2a"))
corner(reset, 0.12)
label(reset, "RESET", 0, 0, 176.96, 55.68, 26, Color3.fromHex("c8c8c8"), 1)
local save = part("ImageButton", "Save", footer, 1663.37, 846, 176.96, 55.68, 3, GREEN)
corner(save, 0.12)
label(save, "SAVE", 0, 0, 176.96, 55.68, 26, Color3.new(1, 1, 1), 1)
local toast = part("Frame", "Toast", footer, 891.5, 842.8, 470, 62, 4, GREEN)
corner(toast, 0.15)
label(toast, "SETTINGS SAVED", 0, 0, 470, 62, 27, Color3.new(1, 1, 1), 1)
toast.Visible = false

local back = part("ImageButton", "Back", board, 17, 970, 265, 83, 8, RED)
corner(back, 0.12)
label(back, "BACK", 0, 0, 265, 83, 40, Color3.new(1, 1, 1), 1)

-- the rail: 4 tabs (GENERAL open), the selected-tab splat behind them
local rail = part("Frame", "Rail", board, 16.8, 0, 401.4, DH, 9)
local selected = splatArt(rail, "SelectedSplat", 8, 145 + 66, 147, -9, 1)
local tabs = {}
local tabTops = { 145, 311.1, 450.8, 590.5 }
for i, name in { "GENERAL", "AUDIO", "GRAPHICS", "CONTROLS" } do
	local active = i == 1
	local tab = part("ImageButton", "Tab" .. name, rail, 0, tabTops[i], 401.4, if active then 144.1 else 117.7, 1 + i, if active then GREEN else Color3.fromHex("111111"))
	corner(tab, 0.12)
	label(tab, name, 0, 0, 401.4, if active then 144.1 else 117.7, if active then 40 else 46, if active then Color3.new(1, 1, 1) else Color3.fromHex("c8c8c8"), 1)
	tabs[i] = tab
end

-- the moment clock and the ink (droplets in board px through Pixel)
local layer = SettingsInk.layer(gui, 100)
gui.DisplayOrder = 10000 -- over any other Edit-mode ScreenGui (a peer's probe drew over it once)
local state = { t = 0 }
local ink = SettingsInk.new(layer, {
	Clock = function(): number
		return state.t
	end,
	Tier = function(): string
		return "High"
	end,
	Pixel = function(): number
		return board.AbsoluteSize.Y / DH
	end,
	Seed = 11,
})

-- (a design-px text size per label, scaled to the board each run; Edit mode has no UiScale fit)
local function fitText()
	local k = board.AbsoluteSize.Y / DH
	for _, item in gui:GetDescendants() do
		if item:IsA("TextLabel") then
			item.TextSize = math.max(1, math.floor((item:GetAttribute("DesignTextSize") or 20) * k + 0.5))
		end
	end
end

local function stepTo(t: number)
	state.t = t
	ink:Step(t)
end

local function selectTab(i: number)
	for j, tab in tabs do
		local active = j == i
		tab.BackgroundColor3 = if active then GREEN else Color3.fromHex("111111")
		local text = tab:FindFirstChild("Label") :: TextLabel
		text.TextColor3 = if active then Color3.new(1, 1, 1) else Color3.fromHex("c8c8c8")
		text:SetAttribute("DesignTextSize", if active then 40 else 46)
	end
	-- restack: the open tab is taller, the others make room (M2's end state)
	local y = 145
	for j, tab in tabs do
		local h = if j == i then 144.1 else 117.7
		tab.Position = UDim2.fromScale(0, y / DH)
		tab.Size = UDim2.fromScale(1, h / DH)
		;(tab:FindFirstChild("Label") :: TextLabel).Size = UDim2.fromScale(1, 1)
		if j == i then
			selected.Position = UDim2.fromScale(8 / 401.4, (y + 66) / DH)
		end
		y += h + 22
	end
	fitText()
end

local moments: { [string]: () -> string } = {}
moments.I1a = function()
	ink:Clear()
	stepTo(0) -- every moment fires on its own clock time
	selectTab(1)
	ink:OpenFlash(panel) -- I1: the panel flash, 0.06 s in
	ink:Land(selected, nil, { Self = true, Preset = "Stamp", Drops = 8, Delay = 0.12 }) -- the selected-tab splat lands
	stepTo(0.5)
	return "I1 open at 0.5 s"
end
moments.I1b = function()
	stepTo(1.9)
	return "I1 open at 1.9 s (at rest, holding)"
end
moments.I2 = function()
	ink:Clear()
	stepTo(10)
	selectTab(2)
	ink:Land(selected, nil, { Self = true, Preset = "Stamp", Drops = 8, Delay = 0.04 })
	stepTo(10.3)
	return "I2 tab switch to AUDIO at 0.3 s"
end
moments.I3 = function()
	ink:Clear()
	selectTab(1)
	stepTo(20)
	ink:Press(save, GREEN, 8) -- SAVE
	ink:Press(back, RED, 7) -- BACK
	ink:Press(reset, RED, 6) -- RESET arms SURE?
	stepTo(20.35)
	return "I3 presses at 0.35 s"
end
moments.I4 = function()
	ink:Clear()
	stepTo(30)
	ink:Flick(tabs[3])
	ink:Flick(save)
	ink:Flick(back, RED)
	stepTo(30.3)
	return "I4 hover flicks at 0.3 s"
end
moments.I5to8 = function()
	ink:Clear()
	stepTo(40)
	ink:Press(rows.ToggleKnob, GREEN, 6, 2.0) -- I5 toggle on
	ink:Land(rows.Option, GREEN, { Size = 1.45, Hold = 0.12, Fade = 0.3, Drops = 6 }) -- I6 picker
	ink:Dot(rows.SliderKnob) -- I7 slider release
	ink:Land(rows.Keycap, GREEN, { Size = 1.5, Hold = 0.12, Fade = 0.3, Drops = 6 }) -- I8 new key
	stepTo(40.45)
	return "I5-I8 row ink at 0.45 s"
end
moments.I8deny = function()
	ink:Clear()
	stepTo(50)
	ink:Press(rows.Keycap, RED, 5, 1.3)
	stepTo(50.35)
	return "I8 deny at 0.35 s"
end
moments.I9a = function()
	ink:Clear()
	stepTo(60)
	ink:Toast(toast)
	stepTo(60.35)
	return "I9 toast at 0.35 s"
end
moments.I9b = function()
	stepTo(61.3)
	return "I9 toast at 1.3 s"
end
moments.I10a = function()
	ink:Clear()
	stepTo(70)
	ink:OpenFlash(panel, 0)
	ink:Press(save, GREEN, 8)
	ink:Land(rows.Option, GREEN, { Size = 1.45, Hold = 0.12, Fade = 0.3, Drops = 6 })
	ink:Dot(rows.SliderKnob)
	stepTo(70.6)
	return "I10 before the close, 0.6 s"
end
moments.I10b = function()
	ink:Close()
	stepTo(70.6 + 0.32)
	return "I10 close: drying, 0.32 s after Close"
end

folder.Parent = StarterGui
fitText()

_G.InkPreview = {
	run = function(name: string): string
		local moment = moments[name]
		if moment == nil then
			return "no moment " .. tostring(name)
		end
		fitText()
		local note = moment()
		local info = ink:Inspect()
		return string.format("%s | splats %d, holders %d, drops %d, landings %d, toasts %d", note, info.Splats, info.Holders, info.Drops, info.Landings, info.Toasts)
	end,
	cleanup = function()
		ink:Destroy()
		folder:Destroy()
		_G.InkPreview = nil
	end,
}
return "built " .. folder:GetFullName() .. " board " .. tostring(board.AbsoluteSize)
