-- Template step (lead, 2026-11-18): StarterGui.UI.Drafts.SettingsScreen_TabsImport (the raw Figma import of the TEMP kit
-- 2427:3) -> StarterGui.UI.Drafts.SettingsScreen_Tabs, the runtime template of build/CONTRACT.md §3:
--   Screen > Board (16:9, as the import) > Squares + ServerStatus (PartyScreen's, the same art; status words in Luckiest Guy)
--   Screen > Window (Offset 1148.8 x 819.9 design px, centred, UIScale "Fit"), every part under it in Offset design px
--   Screen > Prototypes (Folder) > SliderRow, ToggleRow, DropRow, KeyRow, SwatchRow, Outline73, Outline108
--   List.Rows becomes a ScrollingFrame (the list viewport); Key1 / Key2 become ImageButtons; the slider Fill clips its Art
--   (+ a UIGradient the binder repaints); the default look = GENERAL selected, the foot and the preview hidden.
-- Run once in Edit (execute_luau). Refuses to overwrite an existing SettingsScreen_Tabs.
local UI = game:GetService("StarterGui").UI
local D = UI.Drafts
local src = D:FindFirstChild("SettingsScreen_TabsImport")
assert(src, "the raw import is missing")
local old = D:FindFirstChild("SettingsScreen_Tabs")
if old and old:GetAttribute("Design") == "Tabs" and old:GetAttribute("Bound") == nil then old:Destroy() end -- (re-run: replace an unbound earlier build)
assert(D:FindFirstChild("SettingsScreen_Tabs") == nil, "Drafts.SettingsScreen_Tabs already exists")
local party = UI:FindFirstChild("PartyScreen")
assert(party and party:FindFirstChild("Screen") and party.Screen:FindFirstChild("Board"), "PartyScreen.Screen.Board missing")

local gui = src:Clone()
gui.Name = "SettingsScreen_Tabs"
gui.Enabled = false
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local scaler = gui:FindFirstChild("Scaler")
if scaler then scaler:Destroy() end -- Offset + UIScale layout: nothing to re-fit (UiTemplateService strips scripts anyway)
gui:SetAttribute("Design", "Tabs")
gui:SetAttribute("Figma", "Splatoon UI › NewInkShot 2400:367 / 728 / 1131 / 1386 / 1602 (via the TEMP kit 2427:3)")
gui:SetAttribute("Draft", "StarterGui.UI.Drafts.SettingsScreen_TabsImport (the Figma import)")
gui:SetAttribute("Note", "NewInkShot Settings (5 tabs), runtime template for Menus.Screens.SettingsTabs (Design = \"Tabs\"). Tree: reference/settings_newinkshot/build/CONTRACT.md §3; import: reference/settings_tabs_figma_export/README.md")
gui:SetAttribute("Blur", 12)
gui:SetAttribute("LobbyButton", true)
gui:SetAttribute("LobbyConfirm", true)

local screen = gui.Screen
local board = screen.Board
local win = board.Window

-- 1. design px: every GuiObject under the Window was placed in Scale of its parent's plan box; Offset = Scale x that box
local WIN_W, WIN_H = 1148.8, 819.9
local function toOffset(inst, pw, ph)
	for _, c in ipairs(inst:GetChildren()) do
		if c:IsA("UIAspectRatioConstraint") or c:IsA("UITextSizeConstraint") then
			c:Destroy()
		elseif c:IsA("UIStroke") or c:IsA("UIShadow") then
			for _, a in ipairs({ "BaseThickness", "BaseOffset", "BaseBlur", "BaseSpread" }) do c:SetAttribute(a, nil) end
		elseif c:IsA("GuiObject") then
			local w, h = c.Size.X.Scale * pw + c.Size.X.Offset, c.Size.Y.Scale * ph + c.Size.Y.Offset
			local x, y = c.Position.X.Scale * pw + c.Position.X.Offset, c.Position.Y.Scale * ph + c.Position.Y.Offset
			c.Size = UDim2.fromOffset(math.round(w), math.round(h)) -- UDim offsets are whole px: round (the children use the exact box)
			c.Position = UDim2.fromOffset(math.round(x), math.round(y))
			c:SetAttribute("FitLine", nil)
			c:SetAttribute("BaseSize", nil)
			toOffset(c, w, h)
		end
	end
end
toOffset(win, WIN_W, WIN_H)
for _, c in ipairs(win:GetChildren()) do
	if c:IsA("UIAspectRatioConstraint") then c:Destroy() end
end
win.Parent = screen
win.AnchorPoint = Vector2.new(0.5, 0.5)
win.Position = UDim2.fromScale(0.5, 0.5)
win.Size = UDim2.fromOffset(1149, 820)
win.ZIndex = 2
local fit = Instance.new("UIScale")
fit.Name = "Fit"
fit.Scale = 0.59 -- the binder sets min(W / 1920, H / 1080) (x 0.92 TV, x 0.95 phone)
fit.Parent = win

-- 2. texts: one-line labels stay TextScaled (a long title shrinks to its box); the description wraps from the top
for _, d in ipairs(win:GetDescendants()) do
	if d:IsA("TextLabel") then
		d:SetAttribute("FitLine", nil)
		d:SetAttribute("BaseSize", nil)
	end
end
local desc = win.Info.Description
desc.TextScaled = false
desc.TextWrapped = true
desc.TextSize = 23
desc.TextYAlignment = Enum.TextYAlignment.Top
desc.Size = UDim2.fromOffset(367, 360)
desc.Position = UDim2.fromOffset(desc.Position.X.Offset, 253) -- top at 72.6 (the frame's description top)

-- 3. prototypes out of the list; the list's Rows become the scrolling viewport
local protos = Instance.new("Folder")
protos.Name = "Prototypes"
protos.Parent = screen
local rows = win.List.Rows
for _, name in ipairs({ "SliderRow", "ToggleRow", "DropRow", "KeyRow", "SwatchRow", "Outline73", "Outline108" }) do
	local p = rows:FindFirstChild(name)
	assert(p, "prototype missing: " .. name)
	p.Position = UDim2.fromOffset(p.Size.X.Offset / 2, p.Size.Y.Offset / 2) -- top-left at the folder's 0, 0 (the binder places clones)
	p.Parent = protos
end
rows:Destroy()
local view = Instance.new("ScrollingFrame")
view.Name = "Rows"
view.AnchorPoint = Vector2.new(0.5, 0.5)
view.Size = UDim2.fromOffset(528, 692.2)
view.Position = UDim2.fromOffset(264, 346.1)
view.BackgroundTransparency = 1
view.BorderSizePixel = 0
view.ClipsDescendants = true
view.ScrollBarThickness = 0
view.ScrollingDirection = Enum.ScrollingDirection.Y
view.CanvasSize = UDim2.fromOffset(0, 0)
view.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
view.ZIndex = 2
view:SetAttribute("Note", "the list viewport (Figma's List Viewport mask, 528 x 692.2): rows start 10.8 px in, 17.7 px down, 11.52 px apart")
view.Parent = win.List
win.List.Thumb.ZIndex = 3

-- 4. Key1 / Key2: tappable slots (ImageButtons holding the Shadow + Text pair)
local keyRow = protos.KeyRow
for _, name in ipairs({ "Key1", "Key2" }) do
	local old = keyRow[name]
	local b = Instance.new("ImageButton")
	b.Name = name
	b.AnchorPoint = old.AnchorPoint
	b.Position = old.Position
	b.Size = UDim2.fromOffset(66, 40)
	b.BackgroundTransparency = 1
	b.ImageTransparency = 1
	b.AutoButtonColor = false
	b.ZIndex = old.ZIndex
	for _, c in ipairs(old:GetChildren()) do
		if c:IsA("GuiObject") then
			c.Position = UDim2.fromOffset(c.Position.X.Offset, c.Position.Y.Offset + (40 - old.Size.Y.Offset) / 2)
		end
		c.Parent = b
	end
	old:Destroy()
	b.Parent = keyRow
end

-- 5. the slider fill clips its full-length Art; the Art's colours come from a UIGradient (the binder moves the light end)
local fill = protos.SliderRow.Fill
fill.ClipsDescendants = true
local grad = Instance.new("UIGradient")
grad.Name = "Gradient"
grad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("02c3fe")),
	ColorSequenceKeypoint.new(0.43, Color3.fromHex("02c3fe")),
	ColorSequenceKeypoint.new(0.486, Color3.fromHex("a6f2ff")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("a6f2ff")),
})
grad.Parent = fill.Art
fill:SetAttribute("Note", "the binder sets Size.X = track width x share (left edge kept) and the gradient's light end at the share")

-- 6. default look: GENERAL selected (white plate, navy label, the plate shadow), the others dark; foot + preview hidden
for i = 1, 5 do
	local tab = win.Tabs["Tab" .. i]
	local on = i == 1
	tab.Shadow.Visible = on
	tab.Plate.ImageColor3 = if on then Color3.new(1, 1, 1) else Color3.fromHex("0a0514")
	tab.Plate.ImageTransparency = if on then 0 else 0.58
	tab.Label.Text.TextColor3 = if on then Color3.fromHex("040a51") else Color3.new(1, 1, 1)
	tab.Label.Shadow.Visible = not on
	local pop = Instance.new("UIScale")
	pop.Name = "Pop"
	pop.Parent = tab
end
win.Info.Preview.Visible = false
win.Info.Foot.Lobby.Visible = false
win.Info.Foot.ResetTab.Visible = false
for _, b in ipairs({ win.Close, win.Info.Foot.Lobby, win.Info.Foot.ResetTab }) do
	local pop = Instance.new("UIScale")
	pop.Name = "Pop"
	pop.Parent = b
end

-- 7. the squares and the status line (PartyScreen's: the same ui-resources grid; the board's status line in Luckiest Guy)
local sq = party.Screen.Board.Squares:Clone()
sq.ZIndex = 0
sq.Parent = board
local st = party.Screen.Board.ServerStatus:Clone()
st.Position = UDim2.fromScale(1645.0 / 1920, 49.0 / 1080) -- the Settings boards' status line: 1449, 38, 392 x 22
st.Size = UDim2.fromScale(392 / 1920, 22 / 1080)
for _, t in ipairs(st:GetChildren()) do
	if t:IsA("TextLabel") then t.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy) end
end
st.Parent = board

gui.Parent = D
local counts = {}
for _, d in ipairs(gui:GetDescendants()) do counts[d.ClassName] = (counts[d.ClassName] or 0) + 1 end
local s = {}
for k, v in pairs(counts) do table.insert(s, k .. "=" .. v) end
table.sort(s)
local off = 0
for _, d in ipairs(gui:GetDescendants()) do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then off += 1 end
end
return gui:GetFullName() .. " ready: " .. table.concat(s, ", ") .. " | anchors off 0.5: " .. off
