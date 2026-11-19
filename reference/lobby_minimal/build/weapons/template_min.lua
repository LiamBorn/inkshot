-- template_min.lua (Lobby Minimal build, lm-weapons, 2026-10-30): builds StarterGui.UI.Drafts.LobbyMinimal.WeaponsScreen
-- (a Folder holding the `Minimal` Frame for StarterGui.UI.WeaponsScreen) with MinimalKit, then lays it out with
-- WeaponsScreenMin.Layout(refs, "Desktop") (the same function the binder runs on every Fit mode change). Every
-- GuiObject is anchored 0.5, 0.5 (asserted). Refuses to overwrite: rename an old build first.
-- Run in Edit (FreshRequire, so the pushed modules load fresh).
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local LC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local Kit = F:Require(game.StarterPlayer.StarterPlayerScripts.Client.UI.MinimalKit)
local Min = F:Require(LC.Screens.WeaponsScreenMin)
local Style = Kit.Style
local C = Style.Color

-- _G.WeaponsMinTarget = <Instance> builds a throw-away copy there instead (smoke tests / previews; not Archivable)
local TARGET = _G.WeaponsMinTarget
_G.WeaponsMinTarget = nil
local drafts = game.StarterGui.UI.Drafts
local lm = drafts:FindFirstChild("LobbyMinimal")
if TARGET == nil and lm ~= nil and lm:FindFirstChild("WeaponsScreen") ~= nil then
	return "refused: Drafts.LobbyMinimal.WeaponsScreen exists (rename it _old first)"
end

local CH = game:GetService("ChangeHistoryService")
local rec = nil
if TARGET == nil then
	pcall(function()
		rec = CH:TryBeginRecording("Lobby Minimal: Weapons template")
	end)
end

local ok, result = pcall(function()
	local folder = Instance.new("Folder")
	folder.Name = "WeaponsScreen"
	folder:SetAttribute("Built", "reference/lobby_minimal/build/weapons/template_min.lua (2026-10-30, lm-weapons)")
	local s = Kit.screen(folder, { Name = "Minimal" })
	s.Root:SetAttribute("Version", "WeaponsMinimal")
	local canvas = s.Canvas
	local shell = Kit.shell(canvas, {
		Title = "Weapons",
		Tabs = { "Primary", "Secondary", "Utility", "Abilities" },
		Hints = {
			{ Keys = { "Q", "E" }, Pad = { "LB", "RB" }, Label = "Slot" },
			{ Keys = { "↑", "↓" }, Pad = { "A" }, Label = "Browse" },
			{ Keys = { "Enter" }, Pad = { "Y" }, Label = "Select" },
			{ Keys = { "/" }, Pad = { "X" }, Label = "Search" },
			{ Keys = { "Backspace" }, Pad = { "B" }, Label = "Back" },
		},
	})
	local content = shell.Content

	-- ===== the list =====
	local list = Kit.panel(content, { Name = "List", X = 0, Y = 0, W = 560, H = 832 })
	local search = Kit.make("Frame", { Name = "Search", BackgroundColor3 = C.S2 }, list)
	Kit.place(search, 24, 24, 512, 48)
	Kit.corner(search, 10)
	Kit.icon(search, { Name = "Icon", Icon = "search", Size = 20, Color = "T3", X = 14, Y = 14 })
	local input = Kit.make("TextBox", {
		Name = "Input", Text = "", PlaceholderText = "", ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = Style.font("Medium"), TextSize = 18, TextColor3 = C.T1, Selectable = true,
	}, search)
	Kit.place(input, 44, 0, 416, 48)
	Kit.text(search, { Name = "Placeholder", Text = "Search all weapons", Role = "Body", Color = "T3", X = 44, Y = 0, W = 416, H = 48 })
	Kit.keycap(search, { Name = "Key", Key = "/", X = 468, Y = 10 })
	Kit.text(list, { Name = "Count", Text = "4 WEAPONS · 2 OWNED", Role = "Label", Color = "T3", X = 24, Y = 88, W = 512, H = 18 })
	local rows = Kit.make("ScrollingFrame", {
		Name = "Rows", ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(),
		ScrollBarImageColor3 = C.T3, ElasticBehavior = Enum.ElasticBehavior.Never, Selectable = false, BorderSizePixel = 0,
	}, list)
	Kit.place(rows, 16, 120, 528, 640)
	local empty = Kit.make("Frame", { Name = "Empty", Visible = false }, list)
	Kit.place(empty, 24, 160, 512, 120)
	Kit.text(empty, { Name = "Text", Text = "Nothing matches", Role = "Body", Color = "T2", AlignX = "Center", X = 0, Y = 20, W = 512, H = 30 })
	Kit.button(empty, { Name = "Clear", Kind = "Ghost", Text = "Clear search", X = 176, Y = 64, W = 160, H = 48 })
	local note = Kit.make("Frame", { Name = "Note" }, list)
	Kit.place(note, 24, 776, 512, 40)
	Kit.icon(note, { Name = "Icon", Icon = "info", Size = 20, Color = "T2", X = 0, Y = 10 })
	Kit.text(note, { Name = "Text", Text = "You pick your loadout when you join a match.", Role = "Small", Color = "T2", X = 30, Y = 0, W = 482, H = 40 })

	-- ===== the details =====
	local det = Kit.panel(content, { Name = "Details", X = 584, Y = 0, W = 1208, H = 832 })
	Kit.text(det, { Name = "Name", Text = "Ink AK", Role = "H2", X = 40, Y = 26, W = 800, H = 40 })
	local meta = Kit.make("Frame", { Name = "Meta" }, det)
	Kit.place(meta, 40, 68, 800, 22)
	local mdot = Kit.make("Frame", { Name = "Dot", BackgroundColor3 = Style.rarity("Common") }, meta)
	Kit.place(mdot, 0, 7, 8, 8)
	Kit.corner(mdot, 999)
	Kit.text(meta, { Name = "Text", Text = "Common · Assault rifle · 0 kills", Role = "Small", Color = "T2", X = 16, Y = 0, W = 784, H = 22 })
	Kit.chip(det, { Name = "Chip", Text = "In your loadout", Dot = "Accent", Color = "T1", X = 988, Y = 34, W = 180 })
	local stage = Kit.make("Frame", { Name = "Stage" }, det)
	Kit.place(stage, 40, 108, 1128, 324)
	local lock = Kit.panel(stage, { Name = "Lock", X = 528, Y = 126, W = 72, H = 72, Radius = 999, Fill = "S2", LineTransparency = Style.Line2Transparency })
	lock.ZIndex = 8
	local li = Kit.icon(lock, { Name = "Icon", Icon = "lock", Size = 32, Color = "T1", X = 20, Y = 20 })
	li.ZIndex = 9
	lock.Visible = false
	local spin = Kit.make("Frame", { Name = "Spin" }, det)
	Kit.place(spin, 1008, 410, 160, 22)
	Kit.icon(spin, { Name = "Icon", Icon = "refresh", Size = 16, Color = "T3", X = 0, Y = 3 })
	Kit.text(spin, { Name = "Text", Text = "Drag to spin", Role = "Small", Color = "T3", X = 22, Y = 0, W = 138, H = 22 })
	-- the view switch (built like the shell's tabs so MinimalKit.fxTabs drives it)
	local vt = Kit.make("Frame", { Name = "ViewTabs" }, det)
	Kit.place(vt, 40, 444, 520, 48)
	for i, label in { "Stats", "Skins", "Passives" } do
		local tb = Kit.make("TextButton", { Name = "Tab_" .. i, Text = "", Selectable = true }, vt)
		Kit.place(tb, (i - 1) * 176, 0, 168, 48)
		tb:SetAttribute("TabIndex", i)
		Kit.text(tb, { Name = "Label", Text = label, Role = "Body", Weight = "Bold", Color = if i == 1 then "T1" else "T2", AlignX = "Center", X = 0, Y = 0, W = 168, H = 44 })
		Kit.ring(tb, 8)
	end
	local bar = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.Accent }, vt)
	Kit.place(bar, 16, 45, 136, 3)
	Kit.corner(bar, 2)
	local vline = Kit.make("Frame", { Name = "ViewLine", BackgroundColor3 = C.Line, BackgroundTransparency = Style.LineTransparency }, det)
	Kit.place(vline, 40, 492, 1128, 1)
	local views = Kit.make("Frame", { Name = "Views" }, det)
	Kit.place(views, 40, 512, 1128, 216)
	-- stats
	local stats = Kit.make("Frame", { Name = "Stats" }, views)
	Kit.place(stats, 0, 0, 1128, 216)
	local cap = Kit.make("Frame", { Name = "Caption" }, stats)
	Kit.place(cap, 0, 0, 1128, 20)
	local cdot = Kit.make("Frame", { Name = "Dot", BackgroundColor3 = C.Accent }, cap)
	Kit.place(cdot, 0, 6, 8, 8)
	Kit.corner(cdot, 999)
	Kit.text(cap, { Name = "Text", Text = "This is the one in your loadout", Role = "Small", Color = "T2", X = 16, Y = 0, W = 1112, H = 20 })
	for i = 1, 6 do
		local st = Kit.make("Frame", { Name = "Stat_" .. i }, stats)
		Kit.place(st, if i <= 3 then 0 else 584, 36 + ((i - 1) % 3) * 60, 544, 52)
		Kit.text(st, { Name = "Label", Text = "DPS", Role = "Label", Color = "T2", X = 0, Y = 0, W = 326, H = 22 })
		Kit.text(st, { Name = "Value", Text = "0", Role = "Number", Size = 22, AlignX = "Right", X = 218, Y = -4, W = 250, H = 28 })
		Kit.text(st, { Name = "Delta", Text = "", Role = "Small", Weight = "Bold", Color = "T2", AlignX = "Right", X = 474, Y = 0, W = 70, H = 22 })
		local b = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.S3 }, st)
		Kit.place(b, 0, 30, 544, 6)
		Kit.corner(b, 3)
		local fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.T1 }, b)
		Kit.place(fill, 0, 0, 272, 6)
		Kit.corner(fill, 3)
		local tick = Kit.make("Frame", { Name = "Tick", BackgroundColor3 = C.Accent, ZIndex = 4 }, b)
		Kit.place(tick, 0, -5, 3, 16)
		Kit.corner(tick, 2)
	end
	-- skins
	local skins = Kit.make("Frame", { Name = "Skins" }, views)
	Kit.place(skins, 0, 0, 1128, 216)
	local grid = Kit.make("ScrollingFrame", {
		Name = "Grid", ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(),
		ScrollBarImageColor3 = C.T3, ElasticBehavior = Enum.ElasticBehavior.Never, Selectable = false, BorderSizePixel = 0,
	}, skins)
	Kit.place(grid, 0, 0, 1128, 216)
	Kit.text(skins, { Name = "Empty", Text = "No skins for this one yet.", Role = "Body", Color = "T2", X = 0, Y = 8, W = 1128, H = 30 })
	-- passives
	local passives = Kit.make("Frame", { Name = "Passives" }, views)
	Kit.place(passives, 0, 0, 1128, 216)
	for i = 1, 3 do
		local p = Kit.make("Frame", { Name = "Passive_" .. i, BackgroundColor3 = C.S2 }, passives)
		Kit.place(p, 0, (i - 1) * 76, 1128, 64)
		Kit.corner(p, 12)
		local tier = Kit.make("Frame", { Name = "Tier", BackgroundColor3 = C.S3 }, p)
		Kit.place(tier, 12, 12, 40, 40)
		Kit.corner(tier, 999)
		Kit.text(tier, { Name = "Roman", Text = ({ "I", "II", "III" })[i], Role = "Label", Color = "T1", AlignX = "Center", X = 0, Y = 0, W = 40, H = 40 })
		Kit.text(p, { Name = "Name", Text = "Passive", Role = "H3", X = 78, Y = 9, W = 500, H = 26 })
		Kit.text(p, { Name = "Text", Text = "", Role = "Small", Color = "T2", X = 78, Y = 37, W = 620, H = 20 })
		local sw = Kit.make("Frame", { Name = "Switch", BackgroundColor3 = C.S3 }, p)
		Kit.place(sw, 1060, 17, 52, 30)
		Kit.corner(sw, 999)
		local knob = Kit.make("Frame", { Name = "Knob", BackgroundColor3 = C.T2 }, sw)
		Kit.place(knob, 3, 3, 24, 24)
		Kit.corner(knob, 999)
		local lk = Kit.make("Frame", { Name = "Lock" }, p)
		Kit.place(lk, 772, 0, 340, 64)
		Kit.icon(lk, { Name = "Icon", Icon = "lock", Size = 16, Color = "T3", X = 0, Y = 24 })
		Kit.text(lk, { Name = "Text", Text = "Unlocks at 50 kills", Role = "Small", Color = "T2", X = 24, Y = 0, W = 208, H = 64 })
		local lb = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.S3 }, lk)
		Kit.place(lb, 244, 30, 96, 4)
		Kit.corner(lb, 2)
		local lf = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.T2 }, lb)
		Kit.place(lf, 0, 0, 48, 4)
		Kit.corner(lf, 2)
		local hit = Kit.make("TextButton", { Name = "Hit", Text = "", Selectable = true, ZIndex = 6 }, p)
		Kit.place(hit, 0, 0, 1128, 64)
	end
	Kit.text(views, { Name = "Soon", Text = "", Role = "Body", Color = "T2", Wrap = true, X = 0, Y = 8, W = 1128, H = 60 }).Visible = false
	-- the action row
	local act = Kit.make("Frame", { Name = "Action" }, det)
	Kit.place(act, 40, 744, 1128, 56)
	Kit.text(act, { Name = "State", Text = "In your loadout · change it when you join a match", Role = "Body", Color = "T2", X = 0, Y = 0, W = 560, H = 56 })
	Kit.button(act, { Name = "Preview", Kind = "Secondary", Text = "Preview", Icon = "eye", X = 978, Y = 4, W = 150, H = 48 })
	local gem = Kit.button(act, { Name = "Gem", Kind = "Disabled", Text = "Soon", X = 846, Y = 4, W = 120, H = 48 })
	local gp = Kit.image(gem.Row, { Name = "GemPic", Image = Kit.Gem, W = 22, H = 22 })
	gp.LayoutOrder = 2
	Kit.button(act, { Name = "Buy", Kind = "Primary", Text = "Buy 1,500", Icon = "spinner", Coin = true, X = 900, Y = 0, W = 220, H = 56 })

	-- ===== canvas level: toast, focus ring, templates =====
	Kit.toast(canvas, { Bottom = 40 })
	local focus = Kit.make("Frame", { Name = "Focus", ZIndex = 60, Visible = false }, canvas)
	Kit.place(focus, 0, 0, 100, 100)
	Kit.corner(focus, 16)
	local fs = Kit.stroke(focus, "Accent", 0, 2)
	fs.Name = "FocusStroke"
	local templates = Kit.make("Frame", { Name = "Templates", Visible = false }, canvas)
	Kit.place(templates, 0, 0, 1920, 1080)
	-- a list row
	local row = Kit.card(templates, { Name = "Row", X = 0, Y = 0, W = 528, H = 104, Rarity = "Common" })
	Kit.make("Frame", { Name = "Pic", ZIndex = 3 }, row)
	Kit.text(row, { Name = "RowName", Text = "Ink AK", Role = "H3", X = 176, Y = 18, W = 250, H = 30 })
	local new = Kit.make("Frame", { Name = "New", BackgroundColor3 = C.Accent, Visible = false }, row)
	Kit.place(new, 508, 12, 8, 8)
	Kit.corner(new, 999)
	local rmeta = Kit.make("Frame", { Name = "Meta" }, row)
	Kit.place(rmeta, 176, 54, 250, 22)
	local rdot = Kit.make("Frame", { Name = "Dot", BackgroundColor3 = Style.rarity("Common") }, rmeta)
	Kit.place(rdot, 0, 7, 8, 8)
	Kit.corner(rdot, 999)
	Kit.text(rmeta, { Name = "Text", Text = "Common · Assault rifle", Role = "Small", Color = "T2", X = 16, Y = 0, W = 234, H = 22 })
	local status = Kit.make("Frame", { Name = "Status" }, row)
	Kit.place(status, 300, 0, 212, 104)
	Kit.chip(status, { Name = "Chip", Text = "In loadout", Dot = "Accent", Color = "T1", X = 82, Y = 39, W = 130 })
	Kit.text(status, { Name = "Text", Text = "Owned", Role = "Small", Color = "T3", AlignX = "Right", X = 0, Y = 41, W = 212, H = 22 })
	Kit.icon(status, { Name = "Lock", Icon = "lock", Size = 18, Color = "T3", X = 78, Y = 43 })
	Kit.image(status, { Name = "Coin", Image = Kit.Coin, X = 104, Y = 41, W = 22, H = 22 })
	local price = Kit.text(status, { Name = "Price", Text = "1,500", Role = "Number", Color = "Coin", AlignX = "Right", X = 132, Y = 40, W = 80, H = 24 })
	price.FontFace = Style.font("Bold")
	local rhit = Kit.make("TextButton", { Name = "Hit", Text = "", Selectable = true, ZIndex = 6 }, row)
	Kit.place(rhit, 0, 0, 528, 104)
	-- a skin card
	local card = Kit.card(templates, { Name = "SkinCard", X = 0, Y = 120, W = 152, H = 100, Rarity = "Common" })
	Kit.make("Frame", { Name = "Pic", ZIndex = 3 }, card)
	Kit.text(card, { Name = "SkinName", Text = "Default", Role = "Small", Color = "T1", X = 12, Y = 72, W = 128, H = 20 })
	Kit.icon(card, { Name = "Lock", Icon = "lock", Size = 16, Color = "T3", X = 126, Y = 8 })
	local check = Kit.make("Frame", { Name = "Check", BackgroundColor3 = C.Accent, ZIndex = 5, Visible = false }, card)
	Kit.place(check, 122, 8, 22, 22)
	Kit.corner(check, 999)
	local ci = Kit.icon(check, { Name = "Icon", Icon = "check", Size = 14, Color = "OnAccent", X = 4, Y = 4 })
	ci.ZIndex = 6
	local khit = Kit.make("TextButton", { Name = "Hit", Text = "", Selectable = true, ZIndex = 6 }, card)
	Kit.place(khit, 0, 0, 152, 100)

	-- the one layout (the binder re-runs it per mode), then the templates' own
	local refs = Min.refs(s.Root)
	Min.Layout(refs, "Desktop")
	Min.layoutRow(row, "Desktop")
	Min.layoutSkin(card, "Desktop")

	-- every anchor 0.5, 0.5
	local bad = {}
	local count = 0
	for _, d in s.Root:GetDescendants() do
		if d:IsA("GuiObject") then
			count += 1
			if d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
				table.insert(bad, d:GetFullName())
			end
		end
	end
	if #bad > 0 then
		error("anchors not 0.5: " .. table.concat(bad, ", "))
	end
	if TARGET ~= nil then
		folder.Archivable = false
		folder.Parent = TARGET
		return folder
	end
	if lm == nil then
		lm = Instance.new("Folder")
		lm.Name = "LobbyMinimal"
		lm.Parent = drafts
	end
	folder.Parent = lm
	return string.format("built %s: %d GuiObjects, every anchor 0.5", folder:GetFullName(), count)
end)

pcall(function()
	if rec then
		CH:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
	end
end)
return if ok then result else ("failed: " .. tostring(result))
