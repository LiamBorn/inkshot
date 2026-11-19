-- GameplayHUDNew (965:1066) layout probe (Studio Edit mode): lays a copy of the draft's Screen out at many sizes in an
-- off-viewport box and checks it. Overlaps already in the Figma design at 1920x1080 are listed once and
-- only NEW overlaps are reported at the other sizes.
local src = game.StarterGui.UI.Drafts.GameplayHUDNewScreen_Import
local SIZES = {
	{ "iPhone SE", 667, 375 }, { "iPhone 15 safe", 734, 372 }, { "Android 20:9", 844, 390 },
	{ "iPad 4:3", 1024, 768 }, { "iPad Air", 1180, 820 }, { "Console 720p", 1280, 720 },
	{ "Steam Deck", 1280, 800 }, { "PC 1080p", 1920, 1080 }, { "21:9", 2560, 1080 },
	{ "Ultrawide 1440", 3440, 1440 }, { "4K", 3840, 2160 },
}
local DESIGN = { -- top-level section boxes in the 1920x1080 design: left, top, width, height
	AllyPoints = { 624.05, 160, 214.7, 148 },
	EnemyPoints = { 1052.05, 160, 214.7, 148 },
	Top = { 194, 10, 1504, 150 },
	CoinFeed = { 816.95, 824.95, 257.3, 70.1 },
	GunSlots = { 1351, 911, 529, 110 },
	Version = { 781.1, 1043.5, 328, 24 },
	Player = { 14, 639, 400, 382 },
	Countdown = { 858, 136, 175, 175 },
	Leading = { 10, 29, 184, 97.8 },
	Callout = { 624, 311, 666, 91 },
	Abilities = { 764, 911, 364, 110 },
	KeyBar = { 1504.35, 1030.95, 374.9, 30.3 },
}
local probeGui = Instance.new("ScreenGui")
probeGui.Name = "ProbeGameplayHUDNewScreen_Import"
probeGui.Archivable = false
probeGui.IgnoreGuiInset = true
probeGui.Parent = game.StarterGui
local out = {}
local function layout(W: number, H: number)
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(W, H)
	box.Position = UDim2.fromOffset(6000, 0)
	box.BackgroundTransparency = 1
	box.Parent = probeGui
	local screen = src.Screen:Clone()
	screen.Parent = box
	task.wait()
	task.wait()
	return box, screen:FindFirstChild("Board") or screen -- sections sit on the Board in Board mode
end
local function sectionsOf(box, screen)
	local origin = box.AbsolutePosition
	local sections = {}
	for _, sec in screen:GetChildren() do
		if sec:IsA("GuiObject") then
			local leaves = {}
			for _, d in sec:GetDescendants() do
				if d:IsA("GuiObject") and d.Visible and (#d:GetChildren() == 0 or d:IsA("TextLabel") or (d:IsA("ImageLabel") and d.Image ~= "")) then
					table.insert(leaves, { d.AbsolutePosition - origin, d.AbsoluteSize, d })
				end
			end
			sections[sec.Name] = { sec.AbsolutePosition - origin, sec.AbsoluteSize, leaves }
		end
	end
	return sections
end
local function overlapsOf(sections)
	local found = {}
	local names = {}
	for n in sections do table.insert(names, n) end
	table.sort(names)
	for a = 1, #names do
		for b = a + 1, #names do
			for _, la in sections[names[a]][3] do
				for _, lb in sections[names[b]][3] do
					local ax0, ay0, ax1, ay1 = la[1].X, la[1].Y, la[1].X + la[2].X, la[1].Y + la[2].Y
					local bx0, by0, bx1, by1 = lb[1].X, lb[1].Y, lb[1].X + lb[2].X, lb[1].Y + lb[2].Y
					if ax0 < bx1 - 0.5 and bx0 < ax1 - 0.5 and ay0 < by1 - 0.5 and by0 < ay1 - 0.5 then
						found[names[a] .. "/" .. la[3]:GetFullName():match("[^%.]+$") .. " x " .. names[b] .. "/" .. lb[3]:GetFullName():match("[^%.]+$")] = true
					end
				end
			end
		end
	end
	return found
end
local ok, err = pcall(function()
	-- the design's own overlaps (1920x1080)
	local box, screen = layout(1920, 1080)
	local base = overlapsOf(sectionsOf(box, screen))
	local list = {}
	for k in base do table.insert(list, k) end
	table.sort(list)
	table.insert(out, "design overlaps at 1080p: " .. (#list > 0 and table.concat(list, "; ") or "none"))
	box:Destroy()
	for _, s in SIZES do
		local name, W, H = s[1], s[2], s[3]
		box, screen = layout(W, H)
		local sections = sectionsOf(box, screen)
		local offscreen, worst = {}, 0
		for n, sec in sections do
			local p, z = sec[1], sec[2]
			if p.X < -0.5 or p.Y < -0.5 or p.X + z.X > W + 0.5 or p.Y + z.Y > H + 0.5 then
				table.insert(offscreen, n)
			end
			if W == 1920 and H == 1080 and DESIGN[n] then
				local d = DESIGN[n]
				worst = math.max(worst, math.abs(p.X - d[1]), math.abs(p.Y - d[2]), math.abs(z.X - d[3]), math.abs(z.Y - d[4]))
			end
		end
		local fresh = {}
		for k in overlapsOf(sections) do
			if not base[k] then table.insert(fresh, k) end
		end
		table.insert(out, string.format("%-15s %4dx%-4d k=%.2f off=%s new overlaps=%s%s", name, W, H, math.min(W / 1920, H / 1080),
			#offscreen > 0 and table.concat(offscreen, ",") or "-", #fresh > 0 and table.concat(fresh, "; ") or "-",
			if W == 1920 and H == 1080 then string.format(" | max section error vs Figma %.2f px", worst) else ""))
		box:Destroy()
	end
	-- texts at 1080p: every label drawn at its box height (not squeezed by its width)
	box, screen = layout(1920, 1080)
	local squeezed, count = {}, 0
	for _, d in screen:GetDescendants() do
		if d:IsA("TextLabel") and d.Name ~= "Shadow" then
			count += 1
			if d.TextBounds.Y < d.AbsoluteSize.Y * 0.85 and d.AbsoluteSize.Y <= 100 then
				table.insert(squeezed, string.format("%s (%.0f of %.0f)", d:GetFullName():gsub("^.-Screen%.", ""), d.TextBounds.Y, d.AbsoluteSize.Y))
			end
		end
	end
	table.insert(out, string.format("texts: %d labels, squeezed: %s", count, #squeezed > 0 and table.concat(squeezed, "; ") or "none"))
	box:Destroy()
end)
probeGui:Destroy()
if not ok then
	return "probe failed: " .. tostring(err)
end
return table.concat(out, "\n")
