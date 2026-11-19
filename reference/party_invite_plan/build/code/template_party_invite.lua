-- template_party_invite.lua (2026-11-17, Party Invite go-live; record reference/party_invite_plan/build/CHANGES.md)
-- Builds the runtime template StarterGui.UI.Drafts.PartyScreen_PartyInvite from the Figma import
-- Drafts.PartyInviteScreen_Import (Figma 2292:3354). Every Figma part is kept; they are regrouped into what the binder
-- (PartyController.PartyInviteScreen) reads:
--   Screen.Board.ServerStatus (241 x 26, right edge kept: the GameplayHUDNew ServerStatus module lays it out)
--   Screen.Board.YourParty { Header{Title, Divider}, Member1 (you) {Plate, Avatar, PlayerName, Username, DevicePC,
--       DeviceConsole, DevicePhone, Crown}, Member2..4 {Empty, Plate, Avatar, PlayerName, Username, Device*, Crown, Plus},
--       Options {MakeLeaderBtn, RemoveBtn}, LeaveBtn }        (ZIndex above the grid: the options sit beside the column)
--   Screen.Board.TopRow { SearchBox {Plate, Placeholder, Box (TextBox), ClearBtn, SearchFocus{FocusOutline}},
--       Tabs {AllTab, FriendsTab} (both labels Frame{Shadow, Text}), CloseBtn, PadGlyphs }
--   Screen.Board.Grid (ScrollingFrame, the list mask: x 677.5..1587.5, y 270.7..1080, no bar)
--   Screen.Board.Templates.Card (ImageButton: Hover, Plate, Avatar, PlayerName, Username, InviteBtn{Rim, Face, Label,
--       Timer}, WhereLines{InMatch, OnRoblox}, PadA)       Screen.Board.EmptyList      Screen.Board.Squares
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local Drafts = UI:WaitForChild("Drafts")
local NAME = "PartyScreen_PartyInvite"
assert(Drafts:FindFirstChild(NAME) == nil, "Drafts." .. NAME .. " already exists (rename it _old first)")
local src = Drafts:FindFirstChild("PartyInviteScreen_Import")
assert(src, "Drafts.PartyInviteScreen_Import is missing")
local live = UI:FindFirstChild("PartyScreen")

local gui = src:Clone()
gui.Name = NAME
gui.Enabled = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ClipToDeviceSafeArea = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
if live then
	gui.DisplayOrder = live.DisplayOrder
end
gui:SetAttribute("Version", "PartyInvite")
gui:SetAttribute("InkFx", false)
gui:SetAttribute("Blur", 12)
gui:SetAttribute("InviteTtl", 60)
gui:SetAttribute("LiveSince", "2026-11-17")
gui:SetAttribute("Draft", "StarterGui.UI.Drafts.PartyInviteScreen_Import (the Figma import)")
gui:SetAttribute("Figma", "Splatoon UI › NewInkShot › LobbyHUDNewPolished1 2292:3354")

local board = gui.Screen.Board
local function box(inst)
	if inst == board then
		return 960, 540, 1920, 1080
	end
	local pcx, pcy, pw, ph = box(inst.Parent)
	local w, h = inst.Size.X.Scale * pw, inst.Size.Y.Scale * ph
	return pcx - pw / 2 + inst.Position.X.Scale * pw, pcy - ph / 2 + inst.Position.Y.Scale * ph, w, h
end
local function put(inst, parent, cx, cy, w, h)
	local pcx, pcy, pw, ph = box(parent)
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromScale((cx - (pcx - pw / 2)) / pw, (cy - (pcy - ph / 2)) / ph)
	inst.Size = UDim2.fromScale(w / pw, h / ph)
	inst.Parent = parent
end
local function frame(name)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	return f
end

-- the status row: 241 x 26 (ServerStatus.W / H), its right edge kept
local ss = board.ServerStatus
do
	local cx, cy, w = box(ss)
	put(ss, board, cx + w / 2 - 120.5, cy, 241, 26)
end

-- YOUR PARTY
local yp = board.YourParty
yp.ZIndex = 10
local m1 = yp.Member1
local pcx, pcy = box(m1.DevicePC)
for _, n in { "DeviceConsole", "DevicePhone" } do
	local d = m1.OtherDevices[n]
	local _, _, w, h = box(d)
	put(d, m1, pcx, pcy, w, h)
	d.ZIndex = m1.DevicePC.ZIndex
	d.Visible = false
end
m1.OtherDevices:Destroy()
m1.Crown.Visible = false
local es = yp.EmptySlots
for i = 2, 4 do
	local slot = es["Slot" .. i]
	local scx, scy, sw, sh = box(slot)
	local btn = Instance.new("ImageButton")
	btn.Name = "Member" .. i
	btn.BackgroundTransparency = 1
	btn.BorderSizePixel = 0
	btn.Image = ""
	btn.AutoButtonColor = false
	put(btn, yp, scx, scy, sw, sh)
	btn.ZIndex = m1.ZIndex
	put(slot, btn, scx, scy, sw, sh)
	slot.Name = "Empty"
	slot.ZIndex = 0
	for _, part in m1:GetChildren() do
		if part:IsA("GuiObject") then
			local c = part:Clone()
			c.Visible = false
			c.Parent = btn
		end
	end
	local plus = es.SlotHover["Plus" .. i]
	local _, _, pw, ph = box(plus)
	put(plus, btn, scx, scy, pw, ph)
	plus.Name = "Plus"
	plus.ZIndex = 20
	plus.Visible = false
end
es:Destroy()
local mo = yp.MemberOptions
do
	local leave = mo.LeaveBtn
	local lx, ly, lw, lh = box(leave)
	put(leave, yp, lx, ly, lw, lh)
	leave.ZIndex = 30
	leave.Visible = false
	local mk, rm = mo.MakeLeaderBtn, mo.RemoveBtn
	local mx, my, mw, mh = box(mk)
	local rx, ry, rw, rh = box(rm)
	local top, bottom = my - mh / 2, ry + rh / 2
	local opts = frame("Options")
	put(opts, yp, mx, (top + bottom) / 2, mw, bottom - top)
	opts.ZIndex = 30
	put(mk, opts, mx, my, mw, mh)
	put(rm, opts, rx, ry, rw, rh)
	opts.Visible = false
end
mo:Destroy()

-- the top row
local tr = board.TopRow
local sb = tr.SearchBox
do
	local sf = sb.SearchFocus
	local clear = sf.ClearBtn
	local cx, cy, cw, ch = box(clear)
	put(clear, sb, cx, cy, cw, ch)
	clear.ZIndex = 10
	clear.Visible = false
	sf.Caret.Visible = false -- the TextBox draws its own cursor
	local ph = sb.Placeholder
	local phx, phy, phw, phh = box(ph)
	local left, right = phx - phw / 2, cx - cw / 2 - 8
	local tb = Instance.new("TextBox")
	tb.Name = "Box"
	tb.BackgroundTransparency = 1
	tb.BorderSizePixel = 0
	tb.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
	tb.TextColor3 = Color3.new(1, 1, 1)
	tb.TextScaled = true
	tb.TextXAlignment = Enum.TextXAlignment.Left
	tb.TextYAlignment = Enum.TextYAlignment.Center
	tb.PlaceholderText = ""
	tb.Text = ""
	tb.ClearTextOnFocus = false
	put(tb, sb, (left + right) / 2, phy, right - left, phh)
	tb.ZIndex = 8
end
do
	local all, fr = tr.Tabs.AllTab, tr.Tabs.FriendsTab
	local al = all.Label
	local ax, ay, aw, ah = box(al)
	local z = al.ZIndex
	al:Destroy()
	local copy = fr.Label:Clone()
	copy.Shadow.Text = "ALL"
	copy.Text.Text = "ALL"
	put(copy, all, ax, ay, aw, ah)
	copy.ZIndex = z
end

-- the list: a ScrollingFrame over the list mask + the card template
local pl = board.PlayerList
local grid = Instance.new("ScrollingFrame")
grid.Name = "Grid"
grid.BackgroundTransparency = 1
grid.BorderSizePixel = 0
grid.ScrollBarThickness = 0
grid.ScrollingDirection = Enum.ScrollingDirection.Y
grid.CanvasSize = UDim2.new()
grid.AutomaticCanvasSize = Enum.AutomaticSize.None
grid.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
grid.ClipsDescendants = true
grid.Selectable = false
grid:SetAttribute("DesignWidth", 910)
grid:SetAttribute("DesignHeight", 809.3)
put(grid, board, 677.5 + 455, 270.7 + 809.3 / 2, 910, 809.3)
grid.ZIndex = 4
local templates = frame("Templates")
put(templates, board, 960, 540, 1920, 1080)
templates.Visible = false
local card1 = pl.Card1
local c1x, c1y, c1w, c1h = box(card1)
local card = Instance.new("ImageButton")
card.Name = "Card"
card.BackgroundTransparency = 1
card.BorderSizePixel = 0
card.Image = ""
card.AutoButtonColor = false
put(card, templates, c1x, c1y, c1w, c1h)
for _, ch in card1:GetChildren() do
	ch.Parent = card
end
do
	local ib = card.InviteBtn
	local il = Instance.new("ImageLabel")
	il.Name = "InviteBtn"
	il.BackgroundTransparency = 1
	il.BorderSizePixel = 0
	il.Image = ""
	il.AnchorPoint = ib.AnchorPoint
	il.Position = ib.Position
	il.Size = ib.Size
	il.ZIndex = ib.ZIndex
	for _, ch in ib:GetChildren() do
		ch.Parent = il
	end
	ib:Destroy()
	il.Parent = card
	local timer = card.InviteStates.Sent.Timer
	timer.Parent = il -- the Sent box is the button's box: the same place
	timer.ZIndex = 10
	timer.Visible = false
	card.InviteStates:Destroy()
	card.HoverOutline.Name = "Hover" -- UiFx shows it on hover and pad focus
end
card1:Destroy()
pl:Destroy()
board.EmptyList.ZIndex = 5

-- the squares: their design box, for the touch layouts
do
	local sq = board.Squares
	sq:SetAttribute("DesignCX", sq.Position.X.Scale * 1920)
	sq:SetAttribute("DesignCY", sq.Position.Y.Scale * 1080)
	sq:SetAttribute("DesignL", sq.Size.X.Scale * 1920)
end

-- every GuiObject anchored at its centre
local off = {}
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		table.insert(off, d:GetFullName())
	end
end
assert(#off == 0, "anchors not 0.5: " .. table.concat(off, ", "))

local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("PartyInvite template")
local ok, err = pcall(function()
	gui.Parent = Drafts
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
local n = 0
for _ in gui:GetDescendants() do
	n += 1
end
return gui:GetFullName() .. " built: " .. n .. " descendants"
