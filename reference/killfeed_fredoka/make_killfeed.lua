--!nocheck
--[[
	Kill feed: Fredoka font, and the feed starts higher (WIP place, 2026-10-08, user request: "On the kill feed change
	the font to Fredoka. Also move the start of the kill feed up more").
	Template only (StarterGui.UI.GameplayHUDScreen.Screen.KillFeed): GameplayScreen clones KillFeed.Kill1 for every
	row and steps them down from Kill1's place by the Kill1 -> Kill2 step inside the KillFeed frame, and sets no
	fonts, so no script changes.
	  * Every TextLabel in the feed (Kill1 / Kill2: Killer and Victim, Text and Shadow): Montserrat Heavy Italic ->
	    Fredoka One (rbxasset://fonts/families/FredokaOne.json, Regular, Normal). The old face is kept in "PrevFont".
	  * KillFeed: its top moves from y 206 to y NEW_TOP (design px of 1920 x 1080), GAP px under ModeLabel ("CAPTURE THE
	    FLAG", which spans the same x). Its old Position is kept in "PrevPosition"; DY is updated.
	Refuses to run twice (checks KillFeed's DY and the font first). Every GuiObject keeps AnchorPoint 0.5, 0.5.
]]

local CHS = game:GetService("ChangeHistoryService")
local screen = game.StarterGui.UI.GameplayHUDScreen.Screen
local feed = screen.KillFeed
local mode = screen.ModeLabel
local DH_SCREEN = 1080
local GAP = 13
local OLD_TOP = 206
local FREDOKA = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Regular, Enum.FontStyle.Normal)

assert(math.abs((feed:GetAttribute("DY") or -1) - OLD_TOP) < 0.05, "KillFeed DY is " .. tostring(feed:GetAttribute("DY")) .. ", not " .. OLD_TOP .. " (already moved?)")
local modeBottom = mode:GetAttribute("DY") + mode:GetAttribute("DH")
local NEW_TOP = math.floor(modeBottom + GAP + 0.5)
local labels = {}
for _, d in feed:GetDescendants() do
	if d:IsA("TextLabel") then
		assert(string.find(d.FontFace.Family, "Montserrat", 1, true), d:GetFullName() .. " is not Montserrat (already changed?)")
		table.insert(labels, d)
	end
end
assert(#labels > 0, "no TextLabels in the kill feed")

local recording = CHS:TryBeginRecording("Kill feed: Fredoka, starts higher")
local ok, problem = pcall(function()
	for _, label in labels do
		local face = label.FontFace
		label:SetAttribute("PrevFont", string.format("%s|%s|%s", face.Family, face.Weight.Name, face.Style.Name))
		label.FontFace = FREDOKA
	end
	feed:SetAttribute("PrevPosition", tostring(feed.Position))
	local height = feed:GetAttribute("DH")
	feed.Position = UDim2.new(feed.Position.X.Scale, feed.Position.X.Offset, (NEW_TOP + height / 2) / DH_SCREEN, 0)
	feed:SetAttribute("DY", NEW_TOP)
	feed:SetAttribute("Note", (feed:GetAttribute("Note") or "") .. " | 2026-10-08: Fredoka One names; top moved " .. OLD_TOP .. " -> " .. NEW_TOP .. " (just under ModeLabel)")
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, problem)

-- report: the feed's rect, a full 5-row feed, and overlaps with the HUD around it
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
local k1, k2 = rectOf("KillFeed.Kill1"), rectOf("KillFeed.Kill2")
local step = k2.Min.Y - k1.Min.Y
local full = Rect.new(k1.Min, Vector2.new(k1.Max.X, k1.Max.Y + 4 * step))
local lines = {
	string.format("labels: %d now %s", #labels, FREDOKA.Family),
	string.format("ModeLabel bottom %.1f; Kill1 x %.1f..%.1f y %.1f..%.1f; step %.1f; 5 rows to y %.1f", modeBottom, k1.Min.X, k1.Max.X, k1.Min.Y, k1.Max.Y, step, full.Max.Y),
}
local clashes = {}
for _, other in { "ModeLabel", "Top.TopBar", "Top.Roster", "Controls", "WeaponPanel", "KeyBar", "Minimap", "KillBanner", "Callout", "SpecialPrompt", "Crosshair" } do
	local b = rectOf(other)
	if b ~= nil and overlaps(full, b) then
		table.insert(clashes, "KillFeed(5 rows) x " .. other)
	end
end
table.insert(lines, "overlaps: " .. (if #clashes == 0 then "none" else table.concat(clashes, ", ")))
return table.concat(lines, "\n")
