--!nocheck
--[[
	Team score splats spread out from the clock (WIP place, 2026-10-08, user request: "Spread out the score board a
	little bit more. What I mean by the scoreboard is the team points from the clock").
	Template only (StarterGui.UI.GameplayHUDScreen.Screen): GameplayScreen reads these parts at runtime and never
	positions them (its wiggle only turns them), so no script changes.
	  * Top.TopBar.LimeScore (the viewer's team, left) moves SHIFT design px left, MagentaScore SHIFT px right:
	    the gap to the clock (Timer) grows from ~7 px to ~7 + SHIFT px on each side.
	  * The labels beside the bar keep their 14 px gap: Top.GoalLabel ("FIRST TO 10!") moves left with the left
	    splat, ModeLabel ("CAPTURE THE FLAG") right with the right one.
	Design px are 1920 x 1080; positions are scale; each moved part keeps its old Position in PrevPosition and
	every DX attribute in it moves with it. Every GuiObject keeps AnchorPoint 0.5, 0.5.
	Refuses to run twice (checks the DX of all four parts first). One ChangeHistory step.
]]

local CHS = game:GetService("ChangeHistoryService")
local SHIFT = 24 -- design px each side
local screen = game.StarterGui.UI.GameplayHUDScreen.Screen
local top = screen.Top
local bar = top.TopBar

local function near(a, b)
	return type(a) == "number" and math.abs(a - b) < 0.05
end

-- part, expected DX now, direction (-1 left / +1 right), the parent's design width (scale -> px)
local JOBS = {
	{ bar.LimeScore, 661.5, -1, bar:GetAttribute("DW") },
	{ bar.MagentaScore, 1075.6, 1, bar:GetAttribute("DW") },
	{ top.GoalLabel, 325.5, -1, top:GetAttribute("DW") },
	{ screen.ModeLabel, 1270.82, 1, 1920 },
}
for _, job in JOBS do
	local part, dx = job[1], job[2]
	assert(near(part:GetAttribute("DX"), dx), part:GetFullName() .. " DX is " .. tostring(part:GetAttribute("DX")) .. ", not " .. dx .. " (already spread?)")
	assert(type(job[4]) == "number" and job[4] > 0, part.Name .. ": no parent design width")
end

local recording = CHS:TryBeginRecording("Spread the team scores from the clock")
local ok, problem = pcall(function()
	for _, job in JOBS do
		local part, _, direction, parentWidth = table.unpack(job)
		local px = SHIFT * direction
		part:SetAttribute("PrevPosition", tostring(part.Position))
		part.Position = part.Position + UDim2.fromScale(px / parentWidth, 0)
		for _, node in { part, table.unpack(part:GetDescendants()) } do
			local x = node:GetAttribute("DX")
			if type(x) == "number" then
				node:SetAttribute("DX", x + px)
			end
		end
	end
	screen:SetAttribute("ScoreSpread", SHIFT)
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, problem)

-- report: the new rects (design px) and overlaps with the HUD parts around them
local function rectOf(path)
	local node, min, size = screen, Vector2.zero, Vector2.new(1920, 1080)
	for name in string.gmatch(path, "[^%.]+") do
		node = node:FindFirstChild(name)
		if node == nil or not node:IsA("GuiObject") then
			return nil
		end
		local s = Vector2.new(node.Size.X.Scale * size.X + node.Size.X.Offset, node.Size.Y.Scale * size.Y + node.Size.Y.Offset)
		local c = min + Vector2.new(node.Position.X.Scale * size.X + node.Position.X.Offset, node.Position.Y.Scale * size.Y + node.Position.Y.Offset)
		min, size = c - s * node.AnchorPoint, s
	end
	return Rect.new(min, min + size)
end
local function overlaps(a, b)
	return a.Min.X < b.Max.X and b.Min.X < a.Max.X and a.Min.Y < b.Max.Y and b.Min.Y < a.Max.Y
end
local lines = {}
for _, path in { "Top.GoalLabel", "Top.TopBar.LimeScore", "Top.TopBar.Timer", "Top.TopBar.MagentaScore", "ModeLabel" } do
	local r = rectOf(path)
	table.insert(lines, string.format("%-24s x %.1f .. %.1f   y %.1f .. %.1f", path, r.Min.X, r.Max.X, r.Min.Y, r.Max.Y))
end
local lime, timer, magenta = rectOf("Top.TopBar.LimeScore"), rectOf("Top.TopBar.Timer"), rectOf("Top.TopBar.MagentaScore")
table.insert(lines, string.format("gaps: score-clock %.1f / %.1f px", timer.Min.X - lime.Max.X, magenta.Min.X - timer.Max.X))
local clashes = {}
for _, name in { "Top.GoalLabel", "ModeLabel", "Top.TopBar.LimeScore", "Top.TopBar.MagentaScore" } do
	for _, other in { "KillFeed", "Controls", "Minimap", "KillBanner", "Callout", "Top.Roster" } do
		local a, b = rectOf(name), rectOf(other)
		if a and b and overlaps(a, b) then
			table.insert(clashes, name .. " x " .. other)
		end
	end
end
table.insert(lines, "overlaps: " .. (if #clashes == 0 then "none" else table.concat(clashes, ", ")))
local off = 0
for _, job in JOBS do
	for _, d in { job[1], table.unpack(job[1]:GetDescendants()) } do
		if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
			off += 1
		end
	end
end
table.insert(lines, "GuiObjects not anchored 0.5, 0.5: " .. off)
return table.concat(lines, "\n")
