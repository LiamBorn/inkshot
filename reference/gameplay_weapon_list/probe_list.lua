-- probe_live.lua (Studio Edit): the live GameplayHUDScreen as PC / console shows it (runtime parts, Actions and the
-- Loadout column hidden; 5 kill-feed rows stacked like GameplayScreen does) laid out at 11 sizes. Lists overlaps
-- between top-level parts' visible leaves, the ones the PrePolishing2 HUD did not have marked NEW, and the key
-- rects at 1080p.
local UI = game.StarterGui.UI
local SIZES = {
	{ "iPhone SE", 667, 375 }, { "iPhone 15 safe", 734, 372 }, { "Android 20:9", 844, 390 },
	{ "iPad 4:3", 1024, 768 }, { "iPad Air", 1180, 820 }, { "Console 720p", 1280, 720 },
	{ "Steam Deck", 1280, 800 }, { "PC 1080p", 1920, 1080 }, { "21:9", 2560, 1080 },
	{ "Ultrawide 1440", 3440, 1440 }, { "4K", 3840, 2160 },
}
local HIDDEN = { KillBanner = true, Countdown = true, Callout = true, SpecialPrompt = true, EnemyHealthbar = true,
	IncomingShot = true, EnemyInkBorder = true, ToastSlot = true, Actions = true, Loadout = true }
local probeGui = Instance.new("ScreenGui")
probeGui.Name = "ProbeGP2Live"
probeGui.Archivable = false
probeGui.IgnoreGuiInset = true
probeGui.Parent = game.StarterGui

local function prepare(source: Instance, polished: boolean): Instance
	local screen = source:FindFirstChild("Screen"):Clone()
	for _, part in screen:GetChildren() do
		if part:IsA("GuiObject") and (HIDDEN[part.Name] or (not polished and part.Name == "Loadout" and false)) then
			part.Visible = false
		end
	end
	if not polished then
		local loadout = screen:FindFirstChild("Loadout")
		local actions = screen:FindFirstChild("Actions")
		if loadout then loadout.Visible = true end
		if actions then actions.Visible = true end
		for _, name in { "ScoreboardKey", "QuickMeleeKey" } do
			local hint = actions and actions:FindFirstChild(name)
			if hint then hint.Visible = false end
		end
	end
	for _, path in { "Controls.EmoteKey", "Controls.SlideKey", "Controls.InspectKey" } do
		local node: Instance? = screen
		for name in string.gmatch(path, "[^%.]+") do
			node = node and node:FindFirstChild(name)
		end
		if node then (node :: GuiObject).Visible = false end
	end
	-- the feed: 5 rows stacked from Kill1 by the Kill1 -> Kill2 step
	local feed = screen:FindFirstChild("KillFeed")
	local one, two = feed:FindFirstChild("Kill1"), feed:FindFirstChild("Kill2")
	local step = two.Position.Y.Scale - one.Position.Y.Scale
	for index = 2, 5 do
		local row = one:Clone()
		row.Name = "Row" .. index
		row.Position = one.Position + UDim2.fromScale(0, (index - 1) * step)
		row.Parent = feed
	end
	two.Visible = false
	return screen
end

local function layout(source: Instance, polished: boolean, W: number, H: number)
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(W, H)
	box.Position = UDim2.fromOffset(6000, 0)
	box.BackgroundTransparency = 1
	box.Parent = probeGui
	local screen = prepare(source, polished)
	screen.Parent = box
	task.wait()
	task.wait()
	return box, screen
end

local function leavesOf(box: GuiObject, screen: Instance)
	local origin = box.AbsolutePosition
	local sections = {}
	for _, sec in screen:GetChildren() do
		if sec:IsA("GuiObject") and sec.Visible then
			local leaves = {}
			for _, d in sec:GetDescendants() do
				local shown = d:IsA("GuiObject") and d.Visible
				local node = d.Parent
				while shown and node ~= sec and node ~= nil do
					if node:IsA("GuiObject") and not node.Visible then shown = false end
					node = node.Parent
				end
				if shown and (d:IsA("TextLabel") or (d:IsA("ImageLabel") and d.Image ~= "" and d.ImageTransparency < 1) or (d:IsA("Frame") and d.BackgroundTransparency < 1)) then
					table.insert(leaves, { d.AbsolutePosition - origin, d.AbsoluteSize, d })
				end
			end
			sections[sec.Name] = leaves
		end
	end
	return sections
end

local function overlaps(sections): { [string]: boolean }
	local found = {}
	local names = {}
	for n in sections do table.insert(names, n) end
	table.sort(names)
	for a = 1, #names do
		for b = a + 1, #names do
			for _, la in sections[names[a]] do
				for _, lb in sections[names[b]] do
					local ax0, ay0, ax1, ay1 = la[1].X, la[1].Y, la[1].X + la[2].X, la[1].Y + la[2].Y
					local bx0, by0, bx1, by1 = lb[1].X, lb[1].Y, lb[1].X + lb[2].X, lb[1].Y + lb[2].Y
					if ax0 < bx1 - 0.5 and bx0 < ax1 - 0.5 and ay0 < by1 - 0.5 and by0 < ay1 - 0.5 then
						found[names[a] .. " x " .. names[b]] = true
					end
				end
			end
		end
	end
	return found
end

local out = {}
local live = UI.GameplayHUDScreen
local old = UI.Drafts.GameplayHUDScreen_PrePolishing2
for _, size in SIZES do
	local box, screen = layout(live, true, size[2], size[3])
	local now = overlaps(leavesOf(box, screen))
	local obox, oscreen = layout(old, false, size[2], size[3])
	local before = overlaps(leavesOf(obox, oscreen))
	local list = {}
	for key in now do
		table.insert(list, (if before[key] then "" else "NEW ") .. key)
	end
	table.sort(list)
	-- on screen?
	local off = {}
	for _, name in { "KillFeed", "WeaponPanel", "KeyBar", "Controls" } do
		local part = screen:FindFirstChild(name) :: GuiObject
		local p = part.AbsolutePosition - box.AbsolutePosition
		local s = part.AbsoluteSize
		if p.X < -0.5 or p.Y < -0.5 or p.X + s.X > size[2] + 0.5 or p.Y + s.Y > size[3] + 0.5 then
			table.insert(off, name)
		end
	end
	table.insert(out, string.format("%-15s %dx%d  overlaps: %s  off-screen: %s", size[1], size[2], size[3],
		if #list > 0 then table.concat(list, "; ") else "none", if #off > 0 then table.concat(off, ",") else "none"))
	if size[2] == 1920 then
		local function r(path: string)
			local node: Instance? = screen
			for name in string.gmatch(path, "[^%.]+") do node = node and node:FindFirstChild(name) end
			local g = node :: GuiObject
			local p = g.AbsolutePosition - box.AbsolutePosition
			return string.format("%s (%.1f, %.1f)..(%.1f, %.1f)", path, p.X, p.Y, p.X + g.AbsoluteSize.X, p.Y + g.AbsoluteSize.Y)
		end
		for _, path in { "KillFeed.Kill1", "KillFeed.Row5", "KillFeed.Kill1.Killer", "KillFeed.Kill1.Weapon", "KillFeed.Kill1.Victim",
			"WeaponPanel", "WeaponPanel.Highlight", "WeaponPanel.Slot1.Gun", "WeaponPanel.Slot1.Key", "WeaponPanel.Slot3", "WeaponPanel.Slot3.Gun", "WeaponPanel.Slot3.Key", "KeyBar", "KeyBar.GrenadeShortcut.GrenadeKey.Label",
			"KeyBar.GrenadeShortcut.GrenadeKey.Keycap", "KeyBar.LeaderboardShortcut.LeaderboardKey.Label",
			"KeyBar.LeaderboardShortcut.LeaderboardKey.Keycap", "Controls.SettingsKey" } do
			table.insert(out, "   " .. r(path))
		end
		local label = screen.KeyBar.GrenadeShortcut.GrenadeKey.Label.Text :: TextLabel
		local other = screen.KeyBar.LeaderboardShortcut.LeaderboardKey.Label.Text :: TextLabel
		table.insert(out, string.format("   text: Grenade %s in %s, Leaderboard %s in %s, GunName %s", tostring(label.TextBounds), tostring(label.AbsoluteSize),
			tostring(other.TextBounds), tostring(other.AbsoluteSize), tostring((screen.WeaponPanel.Highlight.GunName.Text :: TextLabel).TextBounds) .. " key " .. tostring((screen.WeaponPanel.Slot1.Key.Text :: TextLabel).TextBounds)))
	end
	box:Destroy()
	obox:Destroy()
end
probeGui:Destroy()
return table.concat(out, "\n")
