local GREY = Color3.fromRGB(201, 203, 207)
local GREEN = Color3.fromRGB(31, 178, 74)
local function fakeTree(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "LobbyScreen"
	gui.Enabled = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui:SetAttribute("Version", "LobbyHUDNewPolished")
	gui:SetAttribute("StatusStyle", "Figma")
	local screen = Instance.new("Frame")
	screen.Name = "Screen"
	screen.BackgroundTransparency = 1
	screen.AnchorPoint = Vector2.new(0.5, 0.5)
	screen.Position = UDim2.fromScale(0.5, 0.5)
	screen.Size = UDim2.fromScale(1, 1)
	screen.Parent = gui
	local SCREEN = { 960, 540, 1920, 1080 }
	local fred = Font.fromEnum(Enum.Font.FredokaOne)
	local mont = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)
	local function add(parent: Instance, pr: { number }, class: string, name: string, cx: number, cy: number, w: number, h: number): (any, { number })
		local inst: any = Instance.new(class)
		inst.Name = name
		inst.AnchorPoint = Vector2.new(0.5, 0.5)
		inst.Position = UDim2.fromScale((cx - (pr[1] - pr[3] / 2)) / pr[3], (cy - (pr[2] - pr[4] / 2)) / pr[4])
		inst.Size = UDim2.fromScale(w / pr[3], h / pr[4])
		inst.BackgroundTransparency = 1
		inst.Parent = parent
		return inst, { cx, cy, w, h }
	end
	local function text(parent: Instance, pr: { number }, name: string, s: string, left: number, cy: number, w: number, h: number, color: Color3, transparency: number, font: Font): any
		local label = add(parent, pr, "TextLabel", name, left + w / 2, cy, w, h)
		label.Text = s
		label.TextScaled = true
		label.FontFace = font
		label.TextColor3 = color
		label.TextTransparency = transparency
		return label
	end
	local function corner(inst: Instance, radius: number)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, radius)
		c.Parent = inst
	end
	local white = Color3.new(1, 1, 1)
	-- Status (Server Status 1456:210)
	local status, sr = add(screen, SCREEN, "Frame", "Status", 1676.5, 39, 419, 26)
	text(status, sr, "Region", "Los Angeles", 1468.14, 39.6, 106, 19.9, GREY, 0.45, mont)
	local pin = add(status, sr, "ImageLabel", "Pin", 1590.36, 40.52, 15, 21)
	pin.ImageTransparency = 0.45
	text(status, sr, "Ping", "62ms", 1621.74, 39.6, 60, 25.7, GREY, 0.45, mont)
	text(status, sr, "Fps", "60 FPS", 1687.02, 39.6, 77, 25.7, GREEN, 0.25, mont)
	text(status, sr, "Version", "Version 0.41", 1765.48, 39.6, 118.28, 22.9, GREY, 0.45, mont)
	-- Players (Leaderboard 1443:69)
	local players, pr = add(screen, SCREEN, "Frame", "Players", 1713, 198.5, 348, 249)
	add(players, pr, "ImageButton", "Arrow", 1556.8, 97.7, 35, 42)
	local header, hr = add(players, pr, "Frame", "Header", 1713.16, 96.08, 264, 42)
	add(header, hr, "ImageLabel", "Bar", 1713.16, 96.08, 264, 42)
	text(header, hr, "Title", "PLAYERS [25 / 25]", 1596.52, 94.5, 124, 17.3, white, 0, fred)
	add(header, hr, "ImageLabel", "Trophy", 1801.14, 94, 34, 34)
	local slots = {
		{ 1581.16, 117.08, 264, 42, 136 },
		{ 1576.16, 160.08, 269, 42, 179 },
		{ 1576.16, 203.08, 269, 42, 222 },
		{ 1576.16, 246.08, 269, 42, 265 },
		{ 1578.16, 287.08, 267, 42, 306 },
	}
	for i, s in slots do
		local slot, slr = add(players, pr, "Frame", "Slot" .. i, s[1] + s[3] / 2, s[2] + s[4] / 2, s[3], s[4])
		slot.ZIndex = 2
		add(slot, slr, "ImageLabel", "Bar", s[1] + s[3] / 2, s[2] + s[4] / 2, s[3], s[4])
		text(slot, slr, "PlayerName", "LiamBorn", 1596.75, s[5], 64, 17.3, white, 0, fred)
		text(slot, slr, "Wins", "10", 1794.15, s[5], 14, 17.3, white, 0, fred)
	end
	local you = add(players, pr, "ImageLabel", "YouBar", 1719.16, 224.08, 342, 44)
	you.ZIndex = 3
	-- TopBar (1522:1791)
	local top, tr = add(screen, SCREEN, "Frame", "TopBar", 1744, 61, 194, 64)
	local pill = add(top, tr, "Frame", "Pill", 1744, 46, 194, 34)
	pill.BackgroundColor3 = Color3.fromRGB(18, 20, 24)
	pill.BackgroundTransparency = 0.05
	corner(pill, 17)
	local close = add(top, tr, "TextButton", "CloseBtn", 1824, 46, 30, 30)
	close.Text = "X"
	close.FontFace = fred
	close.TextColor3 = white
	close.TextScaled = true
	for i, key in { "Settings", "News", "DailyRewards", "Codes", "PlaytimeRewards" } do
		local x = 1824 - 32 * i
		local button, br = add(top, tr, "ImageButton", key .. "Btn", x, 46, 30, 30)
		local hover = add(button, br, "Frame", "Hover", x, 46, 30, 30)
		hover.BackgroundColor3 = Color3.fromRGB(201, 201, 201)
		hover.BackgroundTransparency = 0.25
		corner(hover, 15)
		local size = if key == "Codes" then 24 elseif key == "PlaytimeRewards" then 28 else 30
		add(button, br, "ImageLabel", "Icon", x, 46, size, size)
	end
	local tip, tipR = add(top, tr, "Frame", "Tip", 1792, 77, 100, 32)
	add(tip, tipR, "ImageLabel", "Pointer", 1792, 65, 15, 8)
	local tipPill = add(tip, tipR, "Frame", "Pill", 1792, 80.9, 100, 24.2)
	tipPill.BackgroundColor3 = white
	tipPill.BackgroundTransparency = 0
	corner(tipPill, 15)
	text(tip, tipR, "Label", "Settings", 1752, 80.9, 80, 17.3, Color3.new(0, 0, 0), 0, fred)
	return gui
end


-- lhp-corner preview: a non-Archivable fake-tree copy in StarterGui (rendered layout), the corner bound to it, real
-- AbsolutePosition / TextBounds compared with the corner's own geometry. Destroys everything before returning.
local StarterGui = game:GetService("StarterGui")
local DevTools = game:GetService("ServerStorage").DevTools
local F = loadstring(DevTools.FreshRequire.Source)().new()
local HudCorner = F:Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.LobbyScreen.HudCorner)
local old = StarterGui:FindFirstChild("_lhp_corner_preview")
if old then old:Destroy() end
local gui = fakeTree()
gui.Name = "_lhp_corner_preview"
gui.Archivable = false
gui.Enabled = true
gui.DisplayOrder = 90
gui.Parent = StarterGui
task.wait()
local screen = gui.Screen
local out = {}
local corner
local ok, err = pcall(function()
	local view = screen.AbsoluteSize
	table.insert(out, "view " .. tostring(view))
	corner = HudCorner.new(screen, { Players = false, Actions = { Settings = function() end } })
	corner:Layout({ Device = "PC", ViewSize = view, Unit = view.Y / 1080, Safe = 0, Factor = 1 })
	corner:SetRoster({ { Key = "1", Name = "InkDasher", Wins = 14 }, { Key = "2", Name = "SquidKid_7", Wins = 12 }, { Key = "3", Name = "LiamBorn", Wins = 10, You = true }, { Key = "4", Name = "TurfLord", Wins = 9 } })
	corner:SetStats({ PingMs = 162, Fps = 60, Region = "Los Angeles", Version = 41 })
	local t = 0
	local function run(seconds)
		for _ = 1, math.ceil(seconds * 60) do
			t += 1 / 60
			corner:Step(t, 1 / 60)
		end
		task.wait()
	end
	local function measure(label)
		local i = corner:Inspect()
		local st = screen.Status
		local pill = screen.TopBar.Pill
		local u, kSt = i.Unit, i.K.Status
		local function textEdges(name)
			local l = st[name]
			local right = l.AbsolutePosition.X + l.AbsoluteSize.X
			return right - l.TextBounds.X, right, l.TextBounds
		end
		local vl, vr = textEdges("Version")
		local fl, fr = textEdges("Fps")
		local pl, pr, pb = textEdges("Ping")
		local rl, rr = textEdges("Region")
		local pin = st.Pin
		local pillLeft = pill.AbsolutePosition.X
		table.insert(out, string.format("%s: pill left %.1f (inspect %.1f) | status right %.1f (inspect %.1f, want pill-14u %.1f)", label, pillLeft, i.TopBar.PillLeftPx, vr, i.Status.RightPx, pillLeft - 14 * u * kSt))
		table.insert(out, string.format("  gaps px: ver-fps %.1f (want %.1f) fps-ping %.1f (%.1f) ping-pin %.1f (%.1f) pin-region %.1f (%.1f); ping bounds %s size %s", vl - fr, 14 * u * kSt, fl - pr, 10 * u * kSt, pl - (pin.AbsolutePosition.X + pin.AbsoluteSize.X), 22 * u * kSt, pin.AbsolutePosition.X - rr, 11 * u * kSt, tostring(pb), tostring(st.Ping.AbsoluteSize)))
		local pc = pill.AbsolutePosition.Y + pill.AbsoluteSize.Y / 2
		local fc = st.Fps.AbsolutePosition.Y + st.Fps.AbsoluteSize.Y / 2
		table.insert(out, string.format("  centre y: pill %.1f, fps box %.1f (inspect bar %.1f)", pc, fc, i.TopBar.CentreYPx))
		local gear = screen.TopBar.SettingsBtn
		table.insert(out, string.format("  gear box %s at %s (inspect hit %s centre %s)", tostring(gear.AbsoluteSize), tostring(gear.AbsolutePosition + gear.AbsoluteSize / 2), tostring(i.TopBar.Buttons.Settings.HitPx), tostring(i.TopBar.Buttons.Settings.CentrePx)))
		local header = screen.Players.Header
		table.insert(out, string.format("  players header top %.1f (inspect list top %.1f), tip bottom %.1f, tip shown %.2f '%s'", header.AbsolutePosition.Y, i.Players.TopPx, i.TopBar.Tip.BottomPx, i.TopBar.Tip.Alpha, tostring(i.TopBar.Tip.Text)))
		local rows = {}
		for _, r in screen.Players:GetChildren() do
			if string.sub(r.Name, 1, 4) == "Row_" then
				table.insert(rows, string.format("%s y%.0f tb%s", r.PlayerName.Text, r.AbsolutePosition.Y + r.AbsoluteSize.Y / 2, tostring(r.PlayerName.TextBounds)))
			end
		end
		table.sort(rows)
		table.insert(out, "  rows " .. table.concat(rows, " | "))
		local you = screen.Players.YouBar
		table.insert(out, string.format("  you bar centre y %.1f", you.AbsolutePosition.Y + you.AbsoluteSize.Y / 2))
	end
	run(0.2)
	measure("rest")
	corner:_hover("Settings")
	run(0.3)
	measure("hover gear")
	corner:_press("Settings")
	run(0.4)
	corner:_hover("PlaytimeRewards")
	run(0.3)
	measure("open + Playtime name")
	local tip = screen.TopBar.Tip
	table.insert(out, string.format("  tip box %s at %s; label bounds %s box %s", tostring(tip.AbsoluteSize), tostring(tip.AbsolutePosition), tostring(tip.Label.TextBounds), tostring(tip.Label.AbsoluteSize)))
end)
if corner then corner:Destroy() end
gui:Destroy()
return (if ok then "" else "ERROR " .. tostring(err) .. "\n") .. table.concat(out, "\n")
