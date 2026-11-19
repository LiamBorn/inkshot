-- wf-layout dump (Edit, paste into execute_luau with CASE filled in; for when Studio isn't drawing): a NON-ARCHIVABLE
-- copy of the template's Final at the case's real size, laid out by WeaponsFinalLayout.apply (touch: the short stat labels
-- the binder shows; Console: glyph stand-ins at Layout.glyphs), then every drawn node in Roblox's render order
-- (ZIndexBehavior Sibling: parent first, siblings by ZIndex) as compact JSON: real AbsolutePosition / AbsoluteSize,
-- Rotation, tint, transparency, TextBounds. render_dump.py draws it with the importer's own pictures (build/import/final).
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local L = F.new():Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponsFinalLayout)
local CASES = {
	{ Name = "01_pc_1080p", W = 1920, H = 1080, Mode = "Desktop" },
	{ Name = "02_tv_1080p_console", W = 1920, H = 1080, Mode = "Console" },
	{ Name = "03_plan_ultrawide_2520", W = 2520, H = 1080, Mode = "Wide" },
	{ Name = "04_21x9_2560", W = 2560, H = 1080, Mode = "Wide" },
	{ Name = "05_ultrawide_3440x1440", W = 3440, H = 1440, Mode = "Wide" },
	{ Name = "06_4k_desktop", W = 3840, H = 2160, Mode = "Desktop" },
	{ Name = "07_console_720p", W = 1280, H = 720, Mode = "Console" },
	{ Name = "08_steam_deck_console", W = 1280, H = 800, Mode = "Console" },
	{ Name = "09_ipad_air_tablet", W = 1180, H = 820, Mode = "Tablet" },
	{ Name = "10_ipad_4x3_tablet", W = 1024, H = 768, Mode = "Tablet" },
	{ Name = "11_android_844x390_phone", W = 844, H = 390, Mode = "Phone" },
	{ Name = "12_iphone15_safe_phone", W = 734, H = 372, Mode = "Phone" },
	{ Name = "13_iphone_se_phone", W = 667, H = 375, Mode = "Phone" },
	{ Name = "14_phone_844_topbar58", W = 844, H = 390, Mode = "Phone", Topbar = Vector2.new(140, 58) },
}
local summary = {}
local function run(CASE)
	local src = game.StarterGui.UI.Drafts.WeaponsScreen_Import.Final
	local old = game.StarterGui:FindFirstChild("WFL_Dump")
	if old then old:Destroy() end
	local gui = Instance.new("ScreenGui")
	gui.Name = "WFL_Dump"
	gui.Archivable = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = game.StarterGui
	local box = Instance.new("Frame")
	box.BackgroundTransparency = 1
	box.Position = UDim2.fromOffset(6000, 0)
	box.Size = UDim2.fromOffset(CASE.W, CASE.H)
	box.Parent = gui
	local final = src:Clone()
	final.Parent = box
	task.wait()
	local plan = L.apply(final, CASE.Mode, { Viewport = Vector2.new(CASE.W, CASE.H), Topbar = CASE.Topbar })
	local board = final.Board
	if plan.ShortLabels then
		for i, t in { "DPS", "DAMAGE", "HEADSHOT", "RPM", "RANGE", "MODE" } do
			local st = board.Stats:FindFirstChild("Stat" .. i)
			if st and st:FindFirstChild("Label") then st.Label.Text = t end
		end
	end
	if plan.Mode == "Console" then
		for name, pos in L.glyphs("Console") do
			local g = Instance.new("TextLabel")
			g.AnchorPoint = Vector2.new(0.5, 0.5)
			g.Position = pos
			g.Size = L.glyphSize("Console", name)
			g.BackgroundColor3 = ({ LB = Color3.fromRGB(58, 63, 75), RB = Color3.fromRGB(58, 63, 75), B = Color3.fromRGB(216, 52, 78), Y = Color3.fromRGB(224, 179, 32), X = Color3.fromRGB(47, 125, 225) })[name]
			g.Text = name
			g.TextColor3 = Color3.new(1, 1, 1)
			g.TextScaled = true
			g.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
			g.ZIndex = 50
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = g
			g.Parent = board
		end
	end
	task.wait()
	task.wait()
	local o = box.AbsolutePosition
	local function hex(c) return string.format("%02x%02x%02x", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)) end
	local function r1(v) return math.floor(v * 10 + 0.5) / 10 end
	local nodes = {}
	local function walk(inst, rot)
		local kids = {}
		for i, c in inst:GetChildren() do
			if c:IsA("GuiObject") and c.Visible then table.insert(kids, { c, i }) end
		end
		table.sort(kids, function(a, b) if a[1].ZIndex ~= b[1].ZIndex then return a[1].ZIndex < b[1].ZIndex end return a[2] < b[2] end)
		for _, pair in kids do
			local c = pair[1]
			local p, s = c.AbsolutePosition - o, c.AbsoluteSize
			local r = rot + c.Rotation
			if c.BackgroundTransparency < 1 then
				local corner = c:FindFirstChildOfClass("UICorner")
				local cr = corner and (corner.CornerRadius.Scale * math.min(s.X, s.Y) + corner.CornerRadius.Offset) or 0
				table.insert(nodes, { "F", r1(p.X), r1(p.Y), r1(s.X), r1(s.Y), r1(r), hex(c.BackgroundColor3), r1(1 - c.BackgroundTransparency), r1(cr) })
			end
			if (c:IsA("ImageLabel") or c:IsA("ImageButton")) and c.Image ~= "" and c.ImageTransparency < 1 then
				local st = c.ScaleType == Enum.ScaleType.Crop and "C" or (c.ScaleType == Enum.ScaleType.Fit and "F" or "S")
				table.insert(nodes, { "I", string.match(c.Image, "%d+") or c.Image, r1(p.X), r1(p.Y), r1(s.X), r1(s.Y), r1(r), hex(c.ImageColor3), r1(1 - c.ImageTransparency), st })
			end
			if c:IsA("TextLabel") and c.Text ~= "" and c.TextTransparency < 1 then
				local stroke = c:FindFirstChildOfClass("UIStroke")
				local tb = c.TextBounds
				table.insert(nodes, { "T", c.Text, r1(p.X), r1(p.Y), r1(s.X), r1(s.Y), r1(r), r1(tb.X), r1(tb.Y), hex(c.TextColor3), r1(1 - c.TextTransparency),
					string.sub(c.TextXAlignment.Name, 1, 1), string.sub(c.TextYAlignment.Name, 1, 1),
					stroke and stroke.Enabled and r1(stroke.Thickness) or 0, stroke and hex(stroke.Color) or "000000" })
			end
			walk(c, r)
		end
	end
	walk(final, 0)
	gui:Destroy()
	-- out through the Studio log (a print line is cut at ~1,000 chars): numbered 800-char chunks, reassembled by render_dump.py
	local json = game:GetService("HttpService"):JSONEncode({ name = CASE.Name, w = CASE.W, h = CASE.H, mode = plan.Mode, unit = plan.Unit,
		version = L.Version, topbar = CASE.Topbar and { CASE.Topbar.X, CASE.Topbar.Y } or nil, shift = plan.TopbarShift, nodes = nodes })
	local n = math.ceil(#json / 800)
	for i = 1, n do
		print(string.format("WFLD|%s|%d|%d|%s", CASE.Name, i, n, string.sub(json, (i - 1) * 800 + 1, i * 800)))
	end
	table.insert(summary, string.format("%s: %d nodes, %d bytes in %d chunks, mode %s, unit %.3f", CASE.Name, #nodes, #json, n, plan.Mode, plan.Unit))
end
for _, c in CASES do
	local ok, err = pcall(run, c)
	if not ok then table.insert(summary, c.Name .. " FAILED: " .. tostring(err)) end
end
local left = game.StarterGui:FindFirstChild("WFL_Dump")
if left then left:Destroy() end
return table.concat(summary, "\n")
