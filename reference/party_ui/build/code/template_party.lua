--[[
	PartyUI template builder (2026-11-08, reference/party_ui/PLAN.md §3; Figma Splatoon UI › InkShot › PartyUI 1761:1812).
	Builds StarterGui.UI.Drafts.PartyScreen_Import: one ScreenGui, every Figma layer its own part, Scale units inside a
	centred 16:9 Board, AnchorPoint 0.5 / 0.5 on every GuiObject, the rough panels as white pictures tinted with
	ImageColor3 (uploaded 2026-11-08, build/art/ASSETS.json). The binder (Controllers.PartyController.PartyScreen) clones
	the Grid card template and lays the cards out itself. Run in Edit mode (execute_luau); refuses to overwrite.
]]
local StarterGui = game:GetService("StarterGui")
local UI = StarterGui:WaitForChild("UI")
local Drafts = UI:FindFirstChild("Drafts")
if Drafts == nil then
	Drafts = Instance.new("Folder")
	Drafts.Name = "Drafts"
	Drafts.Parent = UI
end
local NAME = "PartyScreen_Import"
if Drafts:FindFirstChild(NAME) then
	return "refusing: Drafts." .. NAME .. " exists (rename it _old first)"
end

local A = {
	header = "rbxassetid://77837793220939",
	count = "rbxassetid://106031189753590",
	label = "rbxassetid://98137769210457",
	tab = "rbxassetid://99611470569504",
	search = "rbxassetid://106124048256197",
	back = "rbxassetid://79115521440368", -- (2026-11-13, overnight row 9) re-upload; 106704634675254 failed on the client
	tag = "rbxassetid://137480945720131",
	crown = "rbxassetid://132326869194996",
	people = "rbxassetid://123217356514405",
	glass = "rbxassetid://130995627653459",
}
local DW, DH = 1920, 1080
local FONT = Enum.Font.FredokaOne
local FS = 1.155 -- Figma Fredoka -> FredokaOne
local function rgb(h: string): Color3
	return Color3.fromHex(h)
end

local count = { Frame = 0, ImageLabel = 0, ImageButton = 0, TextLabel = 0, TextBox = 0, TextButton = 0, ScrollingFrame = 0 }
-- rect = { x, y, w, h } in board px; parentRect the same for the parent (nil = the board)
local function place(inst: GuiObject, rect: { number }, prect: { number }?)
	local p = prect or { 0, 0, DW, DH }
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromScale((rect[1] - p[1] + rect[3] / 2) / p[3], (rect[2] - p[2] + rect[4] / 2) / p[4])
	inst.Size = UDim2.fromScale(rect[3] / p[3], rect[4] / p[4])
end
local function new(class: string, name: string, parent: Instance, rect: { number }?, prect: { number }?): any
	local inst = Instance.new(class)
	inst.Name = name
	if inst:IsA("GuiObject") then
		inst.BackgroundTransparency = 1
		inst.BorderSizePixel = 0
		if rect then
			place(inst, rect, prect)
		else
			inst.AnchorPoint = Vector2.new(0.5, 0.5)
			inst.Position = UDim2.fromScale(0.5, 0.5)
			inst.Size = UDim2.fromScale(1, 1)
		end
		count[class] = (count[class] or 0) + 1
	end
	inst.Parent = parent
	return inst
end
local function pic(name: string, parent: Instance, art: string, color: string, transp: number?, rect: { number }?, prect: { number }?, button: boolean?): any
	local i = new(if button then "ImageButton" else "ImageLabel", name, parent, rect, prect)
	i.Image = art
	i.ImageColor3 = rgb(color)
	i.ImageTransparency = transp or 0
	i.ScaleType = Enum.ScaleType.Stretch
	return i
end
-- text: the Figma text box (x, y, w, h) and size; TextScaled inside a box one line tall (the kit's FitLine shrinks long text)
local function text(name: string, parent: Instance, s: string, size: number, color: string, rect: { number }, prect: { number }?, align: string?): TextLabel
	local t = new("TextLabel", name, parent, rect, prect)
	t.Text = s
	t.Font = FONT
	t.TextScaled = true
	t.TextColor3 = rgb(color)
	t.TextXAlignment = if align == "Right" then Enum.TextXAlignment.Right elseif align == "Center" then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = math.floor(size * FS + 0.5)
	c.Parent = t
	t:SetAttribute("FigmaSize", size)
	return t
end
local function shadowText(t: TextLabel, dy: number)
	local s = t:Clone()
	s.Name = t.Name .. "Shadow"
	s.TextColor3 = Color3.new(0, 0, 0)
	s.TextTransparency = 0.15
	s.Position = t.Position + UDim2.fromScale(0, dy)
	s.ZIndex = t.ZIndex - 1
	s.Parent = t.Parent
	t.ZIndex += 1
	return s
end
local function corner(inst: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(r, 0)
	c.Parent = inst
end
local function stroke(inst: Instance, px: number, color: string, transp: number)
	local s = Instance.new("UIStroke")
	s.Thickness = px
	s.Color = rgb(color)
	s.Transparency = transp
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	s:SetAttribute("DesignThickness", px)
	return s
end

local gui = Instance.new("ScreenGui")
gui.Name = NAME
gui.Enabled = false
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ClipToDeviceSafeArea = false -- (2026-11-08 review) the scrim spills under the notch / home bar (set at the swap too)
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui:SetAttribute("Version", "PartyUI")
gui:SetAttribute("Figma", "Splatoon UI › InkShot › PartyUI 1761:1812")
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)
gui:SetAttribute("Blur", 12) -- (E1) Lighting BlurEffect size while open; 0 = off
gui:SetAttribute("InkFx", true) -- (§5a) left-end click splats
gui:SetAttribute("InviteTtl", 60)

-- the scrim covers the whole screen (D1: the live lobby behind an 80 % scrim)
local scrim = new("Frame", "Scrim", gui)
scrim.BackgroundTransparency = 0.2
scrim.BackgroundColor3 = Color3.new(0, 0, 0)
scrim.Size = UDim2.new(1, 400, 1, 400) -- 200 px past every safe-area edge (ClipToDeviceSafeArea = false)
scrim.ZIndex = 0

local board = new("Frame", "Board", gui)
local ar = Instance.new("UIAspectRatioConstraint")
ar.AspectRatio = DW / DH
ar.AspectType = Enum.AspectType.FitWithinMaxSize
ar.DominantAxis = Enum.DominantAxis.Width
ar.Parent = board
board.ZIndex = 1
local B = { 0, 0, DW, DH }

-- ===== PARTY column =====
local partyCol = new("Frame", "PartyColumn", board)
local hdr = new("Frame", "Header", partyCol, { 40, 122, 462, 50 })
local H = { 40, 122, 462, 50 }
pic("Panel", hdr, A.header, "#0a0a0a", 0.05)
text("Title", hdr, "PARTY", 21.5, "#ffffff", { 53.1, 128.2, 120, 34 }, H)
local cnt = new("Frame", "Count", hdr, { 355, 132, 128, 30 }, H)
local CR = { 355, 132, 128, 30 }
pic("Pill", cnt, A.count, "#ffffff")
text("Label", cnt, "1/4", 20, "#000000", { 355, 133, 128, 28 }, CR, "Center")

local members = new("Frame", "Members", partyCol)
for i = 1, 4 do
	local y = 179.3 + (i - 1) * 107.9
	local R = { 40, y, 461.7, 100.6 }
	local m = new("ImageButton", "Member" .. i, members, R)
	m.Image = ""
	m.AutoButtonColor = false
	m.Visible = i == 1
	local card = new("Frame", "Card", m)
	card.BackgroundTransparency = 0.28
	card.BackgroundColor3 = rgb("#3a3f40")
	card.ZIndex = 1
	local av = new("ImageLabel", "Avatar", m, { 51.8, y + 11.1, 73.8, 73.8 }, R)
	av.Image = ""
	av.BackgroundTransparency = 0
	av.BackgroundColor3 = rgb("#1d1f25")
	corner(av, 0.5)
	stroke(av, 2.6, "#000000", 0.3)
	av.ZIndex = 2
	local cr = pic("Crown", m, A.crown, "#ffd21f", 0, { 143.2, y + 35.6, 19.6, 13.1 }, R)
	cr.ZIndex = 3
	local nm = text("PlayerName", m, "Mamba", 18.3, "#ffffff", { 169.6, y + 26.5, 280, 28 }, R)
	nm.ZIndex = 3
	shadowText(nm, 1.96 / 100.6)
	local un = text("Username", m, "@MB_Mamba", 11.8, "#8c8c8c", { 140.8, y + 53.3, 280, 18 }, R)
	un.ZIndex = 3
	-- (M9) leader-only options, slid out of the card's right end
	local opts = new("Frame", "Options", m)
	opts.Visible = false
	opts.ZIndex = 4
	local mk = pic("MakeLeaderBtn", opts, A.label, "#ffffff", 0, { 40 + 461.7 - 12 - 92 - 8 - 128, y + 34.3, 128, 32 }, R, true)
	text("Label", mk, "MAKE LEADER", 13.5, "#000000", { 0, 0, 128, 32 }, { 0, 0, 128, 32 }, "Center")
	local rm = pic("RemoveBtn", opts, A.back, "#ff3d5e", 0, { 40 + 461.7 - 12 - 92, y + 34.3, 92, 32 }, R, true)
	text("Label", rm, "REMOVE", 13.5, "#ffffff", { 0, 0, 92, 32 }, { 0, 0, 92, 32 }, "Center")
end
local leave = pic("LeaveBtn", partyCol, A.back, "#ff3d5e", 0, { 40, 179.3 + 107.9 + 14, 236, 58 }, B, true)
leave.Visible = false
text("Label", leave, "LEAVE PARTY", 24, "#ffffff", { 0, 6, 236, 46 }, { 0, 0, 236, 58 }, "Center")
local back = pic("BackBtn", partyCol, A.back, "#ff3d5e", 0, { 40, 883, 265.3, 83.5 }, B, true)
text("Label", back, "BACK", 40, "#ffffff", { 0, 16, 265.3, 52 }, { 0, 0, 265.3, 83.5 }, "Center")

-- ===== INVITE column =====
local inv = new("Frame", "InviteColumn", board)
local lab = new("Frame", "Label", inv, { 629, 129, 220, 35 })
pic("Panel", lab, A.label, "#ffffff")
text("Text", lab, "INVITE PLAYERS", 25, "#000000", { 637, 131, 204, 31 }, { 629, 129, 220, 35 }, "Center")
local tabs = new("Frame", "Tabs", inv)
for _, spec in { { "AllTab", "ALL", 1197 }, { "FriendsTab", "FRIENDS", 1328 } } do
	local t = pic(spec[1], tabs, A.tab, "#000000", 0.65, { spec[3], 114, 115, 50 }, B, true)
	t.AutoButtonColor = false
	text("Label", t, spec[2], 25, "#5b5b5b", { 7, 9, 101, 32 }, { 0, 0, 115, 50 }, "Center")
end
local sr = new("Frame", "Search", inv, { 1458, 114, 400, 50 })
local SR = { 1458, 114, 400, 50 }
pic("Panel", sr, A.search, "#0a0a0a", 0.05)
pic("Icon", sr, A.glass, "#8a8a8a", 0, { 1475, 129.5, 21, 21 }, SR)
local box = new("TextBox", "Box", sr, { 1514.2, 125.4, 330, 28 }, SR)
box.Font = FONT
box.Text = ""
box.PlaceholderText = "Search for a player"
box.PlaceholderColor3 = rgb("#8a8a8a")
box.TextColor3 = rgb("#ffffff")
box.TextScaled = true
box.ClearTextOnFocus = false
box.TextXAlignment = Enum.TextXAlignment.Left
do
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = math.floor(18.2 * FS + 0.5)
	c.Parent = box
end
local clr = new("ImageButton", "ClearBtn", sr, { 1458 + 400 - 42, 127, 24, 24 }, SR)
clr.Image = ""
clr.BackgroundTransparency = 0
clr.BackgroundColor3 = rgb("#2b2d33")
clr.Visible = false
corner(clr, 0.5)
text("X", clr, "×", 20, "#cfd2d8", { 0, -1, 24, 24 }, { 0, 0, 24, 24 }, "Center")

local GR = { 629.1, 172.8, 1230, 793.5 }
local grid = new("ScrollingFrame", "Grid", inv, GR)
grid.ScrollBarThickness = 0
grid.ScrollingDirection = Enum.ScrollingDirection.Y
grid.CanvasSize = UDim2.new(0, 0, 0, 0)
grid.ClipsDescendants = true
grid.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
grid:SetAttribute("Cols", 3)
grid:SetAttribute("CardW", 400.3)
grid:SetAttribute("CardH", 111)
grid:SetAttribute("PitchX", 414.65)
grid:SetAttribute("PitchY", 136.5)
-- the card template (the binder clones it; the 18 Figma cards are live data)
local CW, CH = 400.3, 111
local C = { 0, 0, CW, CH }
local card = new("ImageButton", "CardTemplate", grid, { 0, 0, CW, CH }, { 0, 0, CW, CH })
card.Image = ""
card.AutoButtonColor = false
card.Visible = false
card.Size = UDim2.fromOffset(CW, CH)
card.Position = UDim2.fromOffset(CW / 2, CH / 2)
local bg = new("Frame", "Bg", card)
bg.BackgroundTransparency = 0.28
bg.BackgroundColor3 = rgb("#3a3f40")
local cav = new("ImageLabel", "Avatar", card, { 10.4, 2.6, 74, 74 }, C)
cav.Image = ""
cav.BackgroundTransparency = 0
cav.BackgroundColor3 = rgb("#1d1f25")
corner(cav, 0.5)
stroke(cav, 2.6, "#000000", 0.3)
local cn = text("PlayerName", card, "Mrcrusher0298", 20.9, "#ffffff", { 98, 9.5, 292, 30 }, C)
cn.ZIndex = 3
shadowText(cn, 1.96 / CH)
text("Username", card, "@Mrcrusher0298", 15.2, "#7e8485", { 98.7, 38, 292, 22 }, C).ZIndex = 3
local tag = pic("Tag", card, A.tag, "#050505", 0.05, { 0, 84.9, 197.23, 26.12 }, C)
tag.ZIndex = 4
local TG = { 0, 84.9, 197.23, 26.12 }
local tl = text("Label", tag, "Click to invite to your party", 9.2, "#ffffff", { 10.1, 84.9 + 4.6, 172, 16 }, TG)
tl.ZIndex = 5
local timer = new("Frame", "Timer", tag, { 0, 84.9 + 23.12, 184, 3 }, TG)
timer.AnchorPoint = Vector2.new(0, 0.5)
timer.Position = UDim2.fromScale(0, (23.12 + 1.5) / 26.12)
timer.BackgroundTransparency = 0.45
timer.BackgroundColor3 = rgb("#141418")
timer.Visible = false
timer.ZIndex = 5

local thumb = new("Frame", "Scrollbar", inv, { 1869.9, 238.1, 10.4, 61.4 })
thumb.BackgroundTransparency = 0.2
thumb.BackgroundColor3 = rgb("#0a0a0a")
corner(thumb, 0.5)
local empty = text("Empty", inv, "Nobody else is in this lobby yet", 20, "#bfc3c9", { 629.1, 180, 1230, 34 }, B, "Center")
empty.Visible = false

-- check: every GuiObject AnchorPoint 0.5 except the timer bar (grows from its left end) and the runtime-laid card
local off = 0
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) and d.Name ~= "Timer" then
		off += 1
	end
end
gui.Parent = Drafts
local parts = {}
for k, v in count do
	if v > 0 then
		table.insert(parts, k .. "=" .. v)
	end
end
table.sort(parts)
return NAME .. " built: " .. table.concat(parts, ", ") .. " | anchors not 0.5,0.5: " .. off .. " | descendants " .. #gui:GetDescendants()
