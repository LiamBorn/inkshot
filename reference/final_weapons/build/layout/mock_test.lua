-- wf-layout: WeaponsFinalLayout.apply on a MOCK Final (sections at the preview's BOARD boxes), Edit mode, non-Archivable.
-- Checks per size x mode: every section where the plan says (abs px), nothing off screen, no overlaps between sections,
-- FitLine BaseSize == Size, and that Desktop afterwards restores every moved part exactly. Paste into execute_luau.
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local L = F.new():Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponsFinalLayout)
local old = game.StarterGui:FindFirstChild("WFL_Mock")
if old then old:Destroy() end
local gui = Instance.new("ScreenGui")
gui.Name = "WFL_Mock"
gui.Archivable = false
gui.IgnoreGuiInset = true
gui.Parent = game.StarterGui
local box = Instance.new("Frame")
box.Name = "Box"
box.BackgroundTransparency = 1
box.Position = UDim2.fromOffset(6000, 0)
box.Parent = gui

local function mk(class, name, parent, b, pw, ph, props)
	local i = Instance.new(class)
	i.Name = name
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.BackgroundTransparency = 1
	if b then
		i.Position = UDim2.fromScale((b[1] + b[3] / 2) / pw, (b[2] + b[4] / 2) / ph)
		i.Size = UDim2.fromScale(b[3] / pw, b[4] / ph)
	end
	for k, v in props or {} do i[k] = v end
	if class == "TextLabel" then
		i.TextScaled = true
		i:SetAttribute("FitLine", true)
	end
	i.Parent = parent
	return i
end
-- local helper: a child box given in the parent's own px (lx, ly, w, h) with the parent's size (pw, ph)
local final = mk("Frame", "Final", box, nil)
final.Size = UDim2.fromScale(1, 1); final.Position = UDim2.fromScale(0.5, 0.5)
local bg = mk("ImageLabel", "Background", final, nil); bg.Size = UDim2.fromScale(1, 1); bg.Position = UDim2.fromScale(0.5, 0.5)
local board = mk("Frame", "Board", final, nil); board.Size = UDim2.fromScale(1, 1); board.Position = UDim2.fromScale(0.5, 0.5)
local ar = Instance.new("UIAspectRatioConstraint"); ar.AspectRatio = 16 / 9; ar.AspectType = Enum.AspectType.FitWithinMaxSize; ar.DominantAxis = Enum.DominantAxis.Width; ar.Parent = board
local W, H = 1920, 1080
mk("TextLabel", "Title", board, { 51, 144, 383, 62 }, W, H, { Text = "CUSTOMIZATION" })
local tabs = mk("Frame", "Tabs", board, { 72, 217, 627, 47 }, W, H)
for i, n in { "PrimaryTab", "SecondaryTab", "UtilityTab", "AbilityTab" } do
	local tx = ({ 72, 233, 394, 555 })[i] - 72
	local t = mk("ImageButton", n, tabs, { tx, ({ 1, 0, 1, 1 })[i], 144, 46 }, 627, 47)
	mk("ImageLabel", "Panel", t, { 0, 0, 144, 46 }, 144, 46)
	mk("TextLabel", "Label", t, { 22, 10, 100, 26 }, 144, 46, { Text = ({ "PRIMARY", "SECONDARY", "UTILITY", "ABILITY" })[i] })
	if i == 1 then
		mk("ImageLabel", "Texture", t, { 80.1, 0, 63.9, 64.3 }, 144, 46)
		mk("ImageLabel", "Splat", t, { 50.7 - 72 - 55, 241.6 - 218 - 55, 110, 110 }, 144, 46)
	end
end
local grid = mk("Frame", "Grid", board, { 61, 268, 630, 690 }, W, H)
mk("ImageLabel", "Fade", grid, { 0, 0, 630, 40 }, 630, 690)
local slots = { { 72, 287 }, { 272, 287 }, { 478, 290 }, { 72, 509 } }
for i = 1, 4 do
	local s = slots[i]
	local b = if i == 1 then { s[1] - 11 - 61, s[2] - 268, 200, 217 } else { s[1] - 61, s[2] - 268, 175, 198 }
	local c = mk("ImageButton", "Card" .. i, grid, b, 630, 690)
	mk("ImageLabel", "Plate", c, { 0, 0, b[3], b[4] }, b[3], b[4])
	mk("TextLabel", "Label", mk("ImageLabel", "Tag", c, { 12, 10, 92, 29 }, b[3], b[4]), { 0, 0, 92, 29 }, 92, 29, { Text = "Lvl: 40" })
end
mk("TextLabel", "ItemName", board, { 817, 58, 448, 91 }, W, H, { Text = "INK BURST RIFLE" })
local kills = mk("Frame", "Kills", board, { 916, 150, 250, 50 }, W, H)
mk("ImageLabel", "Panel", kills, { 0, 0, 250, 50 }, 250, 50)
mk("TextLabel", "Caption", kills, { 31, 8, 125, 34 }, 250, 50, { Text = "Total Kills:" })
mk("TextLabel", "Count", kills, { 150, 8, 82, 34 }, 250, 50, { Text = "196" })
mk("ImageLabel", "Stage", board, { 791, 327, 500, 472 }, W, H)
local test = mk("ImageButton", "TestBtn", board, { 908, 843.8, 254, 81 }, W, H)
mk("ImageLabel", "Texture", test, { 141.6, 0, 112.4, 81 }, 254, 81)
mk("TextLabel", "Label", test, { 60, 13, 134, 55 }, 254, 81, { Text = "TEST" })
local side = mk("Frame", "Side", board, { 1158, 838, 212, 124 }, W, H)
for _, d in { { "SkinsBtn", { 20, 0, 172, 42 }, "SKINS" }, { "PassivesBtn", { 20, 50, 172, 42 }, "PASSIVES" } } do
	local b = mk("ImageButton", d[1], side, d[2], 212, 124)
	mk("TextLabel", "Label", b, { 20, 8, 132, 26 }, 172, 42, { Text = d[3] })
end
local buy = mk("ImageButton", "BuyBtn", side, { 20, 0, 172, 92 }, 212, 124, { Visible = false })
mk("ImageLabel", "Coin", buy, { 26, 27, 38, 38 }, 172, 92)
mk("TextLabel", "Label", buy, { 70, 23, 90, 46 }, 172, 92, { Text = "2,000" })
mk("TextLabel", "Message", side, { 0, 98, 212, 26 }, 212, 124, { Text = "Not enough coins", Visible = false })
local stats = mk("Frame", "Stats", board, { 1366, 667, 498.2, 386 }, W, H)
mk("ImageLabel", "PanelLeft", stats, { 0, 3, 278, 383 }, 498.2, 386)
mk("ImageLabel", "PanelRight", stats, { 268.2, 0, 230, 371 }, 498.2, 386)
mk("ImageLabel", "BorderSplat", stats, { 1846 - 52 - 1366, 668 - 52 - 667, 104, 104 }, 498.2, 386)
local rows = { { 1378.2, 743, 1474.2, 682 }, { 1378.2, 860, 1474.2, 799 }, { 1407.2, 977, 1503.2, 916 }, { 1662.2, 733, 1758.5, 673.7 }, { 1662.2, 850, 1758.2, 789 }, { 1662.2, 967, 1758.2, 906 } }
for i, r in rows do
	-- a Stat frame = the ribbon + its value, in Stats px
	local x0, y0 = math.min(r[1], r[3] - 130) - 1366, r[4] - 667
	local x1, y1 = math.max(r[1] + 197, r[3] + 130) - 1366, r[2] + 50 - 667
	local st = mk("Frame", "Stat" .. i, stats, { x0, y0, x1 - x0, y1 - y0 }, 498.2, 386)
	local sw, sh = x1 - x0, y1 - y0
	mk("ImageLabel", "Ribbon", st, { r[1] - 1366 - x0, r[2] - 667 - y0, 197, 50 }, sw, sh)
	mk("TextLabel", "Label", st, { r[1] - 1366 - x0 + 24, r[2] - 667 - y0 + 15, 150, 20 }, sw, sh, { Text = ({ "DAMAGE PER SECOND", "DAMAGE", "HEADSHOT DAMAGE", "FIRE RATE · RPM", "RANGE · STUDS", "FIRE MODE" })[i] })
	mk("TextLabel", "Value", st, { r[3] - 130 - 1366 - x0, r[4] - 667 - y0, 260, 61 }, sw, sh, { Text = "340" })
end
for _, d in { { "Coins", { 1414, 31, 218, 49.5 } }, { "Gems", { 1640, 24, 224, 61 } } } do
	local c = mk("Frame", d[1], board, d[2], W, H)
	local b = d[2]
	mk("ImageLabel", "Holder", c, { 25.6, 3.3, 192.4, 42.9 }, b[3], b[4])
	mk("ImageLabel", "Icon", c, { 0, 0, 49.5, 49.5 }, b[3], b[4])
	mk("TextLabel", "Amount", c, { 49.4, 3.3, 121.9, 42.8 }, b[3], b[4], { Text = "999,999" })
	mk("ImageButton", "PlusBtn", c, { 179.3, 7.2, 34.7, 34.7 }, b[3], b[4])
end
local back = mk("ImageButton", "BackBtn", board, { 17, 970, 265.29, 83.47 }, W, H)
mk("TextLabel", "Label", back, { 60, 14, 145, 55 }, 265.29, 83.47, { Text = "BACK" })

-- snapshot the authored values
local snap = {}
for _, d in final:GetDescendants() do
	if d:IsA("GuiObject") then snap[d] = { d.Position, d.Size, d.Visible } end
end

local function rectOf(d)
	return d.AbsolutePosition - box.AbsolutePosition, d.AbsoluteSize
end
local function leavesBySection()
	local secs = {}
	for _, s in board:GetChildren() do
		if s:IsA("GuiObject") and s.Visible then
			local list = {}
			for _, d in s:GetDescendants() do
				if d:IsA("GuiObject") and d.Visible and #d:GetChildren() == 0 or (d:IsA("TextLabel") and d.Visible) then
					local hidden = false
					local n = d
					while n and n ~= board do
						if n:IsA("GuiObject") and not n.Visible then hidden = true break end
						n = n.Parent
					end
					if not hidden then table.insert(list, d) end
				end
			end
			if s:IsA("TextLabel") or s:IsA("ImageLabel") or #s:GetChildren() == 0 then table.insert(list, s) end
			secs[s.Name] = list
		end
	end
	return secs
end
local CASES = {
	{ "iPhone SE", 667, 375, "Phone" }, { "iPhone 15 safe", 734, 372, "Phone" }, { "Android 20:9", 844, 390, "Phone" },
	{ "iPad 4:3", 1024, 768, "Tablet" }, { "iPad Air", 1180, 820, "Tablet" }, { "Console 720p", 1280, 720, "Console" },
	{ "Steam Deck", 1280, 800, "Console" }, { "PC 1080p", 1920, 1080, "Desktop" }, { "21:9", 2560, 1080, "Wide" },
	{ "Ultrawide 1440", 3440, 1440, "Wide" }, { "4K", 3840, 2160, "Desktop" }, { "plan 21:9", 2520, 1080, "Wide" },
}
local out = {}
local ok, err = pcall(function()
	for _, c in CASES do
		box.Size = UDim2.fromOffset(c[2], c[3])
		task.wait()
		local plan = L.apply(final, c[4], { Viewport = Vector2.new(c[2], c[3]) })
		task.wait()
		local secs = leavesBySection()
		local off, over = {}, {}
		local names = {}
		for n in secs do table.insert(names, n) end
		table.sort(names)
		for _, n in names do
			for _, d in secs[n] do
				local p, z = rectOf(d)
				if p.X < -0.5 or p.Y < -0.5 or p.X + z.X > c[2] + 0.5 or p.Y + z.Y > c[3] + 0.5 then
					table.insert(off, n .. "." .. d.Name)
				end
			end
		end
		for a = 1, #names do
			for b = a + 1, #names do
				for _, la in secs[names[a]] do
					for _, lb in secs[names[b]] do
						local pa, za = rectOf(la)
						local pb, zb = rectOf(lb)
						if pa.X < pb.X + zb.X - 0.5 and pb.X < pa.X + za.X - 0.5 and pa.Y < pb.Y + zb.Y - 0.5 and pb.Y < pa.Y + za.Y - 0.5 then
							over[names[a] .. "/" .. la.Name .. " x " .. names[b] .. "/" .. lb.Name] = true
						end
					end
				end
			end
		end
		local ol = {}
		for k in over do table.insert(ol, k) end
		table.sort(ol)
		-- FitLine labels: BaseSize == Size
		local bad = 0
		for _, d in final:GetDescendants() do
			if d:IsA("TextLabel") and d:GetAttribute("FitLine") and d:GetAttribute("BaseSize") and d:GetAttribute("BaseSize") ~= d.Size and not d:FindFirstChild("BigText") then bad += 1 end
		end
		-- stat label text (pt): TextBounds of Stat3's label ("HEADSHOT" on touch)
		local lab = stats.Stat3.Label
		if plan.ShortLabels then lab.Text = "HEADSHOT" else lab.Text = "HEADSHOT DAMAGE" end
		task.wait()
		table.insert(out, string.format("%-15s %4dx%-4d %-7s off=%s overlaps=%s fitlineBad=%d headshot=%.1f title=%s",
			c[1], c[2], c[3], c[4], #off > 0 and table.concat(off, ",") or "-", #ol > 0 and table.concat(ol, "; ") or "-", bad,
			lab.TextBounds.Y, tostring(board.Title.Visible)))
	end
	-- restore check: Desktop at 1920 x 1080 must give back every authored Position / Size / Visible
	box.Size = UDim2.fromOffset(1920, 1080)
	task.wait()
	L.apply(final, "Phone", { Viewport = Vector2.new(844, 390) })
	L.apply(final, "Desktop", { Viewport = Vector2.new(1920, 1080) })
	local diffs = {}
	for d, v in snap do
		if d.Parent and d.Name ~= "Grid" and not d:IsDescendantOf(grid) then
			if d.Position ~= v[1] or d.Size ~= v[2] or d.Visible ~= v[3] then table.insert(diffs, d:GetFullName():match("Board%.(.*)") or d.Name) end
		end
	end
	local extra = 0
	for _, d in final:GetDescendants() do if d.Name == "WFL_Max" then extra += 1 end end
	table.insert(out, "restore after Phone->Desktop: diffs=" .. (#diffs > 0 and table.concat(diffs, ",") or "none") .. " leftover WFL_Max=" .. extra)
	-- the template guard
	local holder = Instance.new("Folder")
	holder.Name = "WFL_GuardTest"
	holder.Parent = game.ServerStorage
	local copy = final:Clone()
	copy.Parent = holder
	local p = L.apply(copy, "Phone")
	table.insert(out, "guard on an Archivable copy: Skipped=" .. tostring(p.Skipped))
	holder:Destroy()
end)
gui:Destroy()
if not ok then return "FAILED: " .. tostring(err) .. "\n" .. table.concat(out, "\n") end
return table.concat(out, "\n")
