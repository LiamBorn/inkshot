-- Match end build, helper D (2026-10-09): layout probe of the Top5PlayersScreen additions (Award, YouTag, LobbyBtn,
-- XpStrip + LevelUp) at 11 screen sizes (Studio Edit mode). Adapted from reference/top5players_export/probe.lua:
-- a copy of the draft's Screen in an off-viewport box (non-Archivable gui, removed at the end). Checks every visible
-- leaf of the additions: on screen, no overlap with another card's parts or another addition, no overlap with its
-- own card's parts; the label texts not squeezed at 1080p; the feet points (FeetGap 6 design px above the award)
-- on screen and above every card part.
local src = game.StarterGui.UI.Drafts.Top5PlayersScreen
local SIZES = {
	{ "iPhone SE", 667, 375 }, { "iPhone 15 safe", 734, 372 }, { "Android 20:9", 844, 390 },
	{ "iPad 4:3", 1024, 768 }, { "iPad Air", 1180, 820 }, { "Console 720p", 1280, 720 },
	{ "Steam Deck", 1280, 800 }, { "PC 1080p", 1920, 1080 }, { "21:9", 2560, 1080 },
	{ "Ultrawide 1440", 3440, 1440 }, { "4K", 3840, 2160 },
}
local ADDED = { Award = true, YouTag = true, LobbyBtn = true, XpStrip = true }
local probeGui = Instance.new("ScreenGui")
probeGui.Name = "ProbeD_Top5"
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
	for i = 1, 5 do
		screen["Place" .. i].YouTag.Visible = true -- checked as if every card were the viewer's
	end
	screen.Parent = box
	task.wait()
	return box, screen
end

-- leaves: { rect, instance, section ("Place3", "LobbyBtn", "XpStrip"), part (the Place child: "Award", "PlayerName"…) }
local function leavesOf(box, screen)
	local origin = box.AbsolutePosition
	local list = {}
	for _, sec in screen:GetChildren() do
		if sec:IsA("GuiObject") and sec.Visible then
			for _, d in sec:GetDescendants() do
				if d:IsA("GuiObject") and d.Visible then
					local leaf = (#d:GetChildren() == 0) or d:IsA("TextLabel") or (d:IsA("ImageLabel") and d.Image ~= "")
						or d.BackgroundTransparency < 1
					if leaf then
						local part = d
						if ADDED[sec.Name] then
							part = sec -- LobbyBtn / XpStrip: one unit
						else
							while part.Parent ~= sec do
								part = part.Parent
							end
						end
						local p = d.AbsolutePosition - origin
						table.insert(list, { x0 = p.X, y0 = p.Y, x1 = p.X + d.AbsoluteSize.X, y1 = p.Y + d.AbsoluteSize.Y, inst = d, section = sec.Name, part = part.Name })
					end
				end
			end
			if ADDED[sec.Name] then
				local p = sec.AbsolutePosition - origin
				table.insert(list, { x0 = p.X, y0 = p.Y, x1 = p.X + sec.AbsoluteSize.X, y1 = p.Y + sec.AbsoluteSize.Y, inst = sec, section = sec.Name, part = sec.Name })
			end
		end
	end
	return list
end

local function isAdded(leaf): boolean
	return ADDED[leaf.section] == true or ADDED[leaf.part] == true
end

local function short(leaf): string
	return leaf.inst:GetFullName():gsub("^.-Screen%.", "")
end

local function overlap(a, b, tol): boolean
	return a.x0 < b.x1 - tol and b.x0 < a.x1 - tol and a.y0 < b.y1 - tol and b.y0 < a.y1 - tol
end

local ok, err = pcall(function()
	for _, s in SIZES do
		local name, W, H = s[1], s[2], s[3]
		local box, screen = layout(W, H)
		local leaves = leavesOf(box, screen)
		local off, hits = {}, {}
		for _, a in leaves do
			if isAdded(a) then
				if a.x0 < -0.5 or a.y0 < -0.5 or a.x1 > W + 0.5 or a.y1 > H + 0.5 then
					table.insert(off, short(a))
				end
				for _, b in leaves do
					if b ~= a and not (b.section == a.section and b.part == a.part) then
						-- the same card: an addition must not cover the card's other parts (1 px: text shadows)
						local tol = if b.section == a.section then 1 else 0.5
						if overlap(a, b, tol) and not (isAdded(b) and short(b) < short(a)) then
							table.insert(hits, short(a) .. " x " .. short(b))
						end
					end
				end
			end
		end
		-- feet points: FeetGap 6 design px above each card's top-most part
		local f = math.min(W / 1920, H / 1080)
		local origin = box.AbsolutePosition
		local feet = {}
		local badFeet = {}
		for i = 1, 5 do
			local place = screen["Place" .. i]
			local top = math.huge
			for _, child in place:GetChildren() do
				if child:IsA("GuiObject") and child.Visible then
					top = math.min(top, child.AbsolutePosition.Y)
				end
			end
			local y = top - origin.Y - 6 * f
			table.insert(feet, string.format("%.0f", y))
			if y < 0 then
				table.insert(badFeet, "Place" .. i)
			end
		end
		local strip = screen.XpStrip
		local lobby = screen.LobbyBtn
		table.insert(out, string.format("%-15s %4dx%-4d k=%.2f off=%s overlaps=%s feetY=%s%s | strip top %.0f px, h %.0f | lobby %.0fx%.0f, margins r %.0f b %.0f",
			name, W, H, f, #off > 0 and table.concat(off, ",") or "-", #hits > 0 and table.concat(hits, "; ") or "-",
			table.concat(feet, "/"), #badFeet > 0 and (" OFF:" .. table.concat(badFeet, ",")) or "",
			strip.AbsolutePosition.Y - origin.Y, strip.AbsoluteSize.Y,
			lobby.AbsoluteSize.X, lobby.AbsoluteSize.Y,
			W - (lobby.AbsolutePosition.X - origin.X + lobby.AbsoluteSize.X), H - (lobby.AbsolutePosition.Y - origin.Y + lobby.AbsoluteSize.Y)))
		box:Destroy()
	end
	-- texts of the additions at 1080p: drawn at their box height (not squeezed by their width)
	local box, screen = layout(1920, 1080)
	local squeezed, count = {}, 0
	for _, d in screen:GetDescendants() do
		if d:IsA("TextLabel") and d.Name ~= "Shadow" then
			local frame = d
			local addition = false
			while frame and frame ~= screen do
				if frame:GetAttribute("MatchEndD") then
					addition = true
				end
				frame = frame.Parent
			end
			if addition then
				count += 1
				if d.TextBounds.Y < d.AbsoluteSize.Y * 0.85 and d.AbsoluteSize.Y <= 100 then
					table.insert(squeezed, string.format("%s (%.0f of %.0f)", short({ inst = d }), d.TextBounds.Y, d.AbsoluteSize.Y))
				end
			end
		end
	end
	table.insert(out, string.format("added labels at 1080p: %d, squeezed: %s", count, #squeezed > 0 and table.concat(squeezed, "; ") or "none"))
	box:Destroy()
end)
probeGui:Destroy()
if not ok then
	return "probe failed: " .. tostring(err)
end
return table.concat(out, "\n")
