--!nocheck
--[[
	Top-10 kill bar spread out (WIP place, 2026-10-08, user request: "Remove the clipping of the top players kill
	score. It should be spread out more").
	Template only (StarterGui.UI.GameplayHUDScreen.Screen.Top.Roster): GameplayScreen takes every card's home from
	its authored place (LimePlayer1..5, MagentaPlayer1..5 = ranks 1..10), so no scripts change.
	  * Before: cards 115.5 px wide every 95.5 px, so neighbouring splats overlapped by ~20 px.
	  * Now: the cards are SCALE x their size (each about its centre) and PITCH px apart, centred on the screen
	    (x 960) as before. The bar's right end stays clear of the kill feed (x 1508 and up, which now starts at y 96,
	    level with the bar).
	  * The Roster frame widens to the cards' new extent. Card sizes / positions are recomputed in its scale units, so
	    every card keeps its pixel size x SCALE. Strokes (BaseThickness) and text-size limits scale with the cards. DX /
	    DY / DW / DH attributes are recomputed for the frame and every part in it. Old values are kept in
	    PrevPosition / PrevSize.
	Design px are 1920 x 1080. Every GuiObject keeps AnchorPoint 0.5, 0.5. Refuses to run twice (RosterSpread).
]]

local CHS = game:GetService("ChangeHistoryService")
local PITCH = 107 -- px between card centres (was 95.5)
local SCALE = 0.92 -- card size (was 1)
local FEED_GAP = 10 -- least px between the bar's right end and the kill feed

local screen = game.StarterGui.UI.GameplayHUDScreen.Screen
local top = screen.Top
local roster = top.Roster
assert(roster:GetAttribute("RosterSpread") == nil, "the kill bar was already spread (RosterSpread attribute)")

local function rectOf(g)
	local chain = {}
	local node = g
	while node and node ~= screen do
		table.insert(chain, 1, node)
		node = node.Parent
	end
	local min, size = Vector2.zero, Vector2.new(1920, 1080)
	for _, n in chain do
		local s = Vector2.new(n.Size.X.Scale * size.X + n.Size.X.Offset, n.Size.Y.Scale * size.Y + n.Size.Y.Offset)
		local c = min + Vector2.new(n.Position.X.Scale * size.X + n.Position.X.Offset, n.Position.Y.Scale * size.Y + n.Position.Y.Offset)
		min, size = c - s * n.AnchorPoint, s
	end
	return Rect.new(min, min + size)
end

-- the cards in rank order, and their current rects
local cards = {}
for _, prefix in { "LimePlayer", "MagentaPlayer" } do
	for index = 1, 5 do
		local card = roster:FindFirstChild(prefix .. index)
		assert(card ~= nil and card:IsA("GuiObject"), "missing " .. prefix .. index)
		table.insert(cards, card)
	end
end
local topRect = rectOf(top)
local rosterRect = rectOf(roster)
local first = rectOf(cards[1])
local cardSize = first.Max - first.Min
local centreY = (first.Min.Y + first.Max.Y) / 2
local centreX = (rosterRect.Min.X + rosterRect.Max.X) / 2
local newCard = cardSize * SCALE
local half = (PITCH * (#cards - 1) + newCard.X) / 2
local left, right = centreX - half, centreX + half
local feed = rectOf(screen.KillFeed)
assert(right <= feed.Min.X - FEED_GAP, string.format("the bar would end at x %.1f, too close to the kill feed (x %.1f)", right, feed.Min.X))

-- the new Roster frame: the cards' extent (its height as before)
local newRoster = Rect.new(Vector2.new(left, rosterRect.Min.Y), Vector2.new(right, rosterRect.Max.Y))
local rw, rh = newRoster.Max.X - newRoster.Min.X, newRoster.Max.Y - newRoster.Min.Y
local tw, th = topRect.Max.X - topRect.Min.X, topRect.Max.Y - topRect.Min.Y

local recording = CHS:TryBeginRecording("Spread the kill bar cards")
local ok, problem = pcall(function()
	roster:SetAttribute("PrevPosition", tostring(roster.Position))
	roster:SetAttribute("PrevSize", tostring(roster.Size))
	roster.Position = UDim2.fromScale(((left + right) / 2 - topRect.Min.X) / tw, ((newRoster.Min.Y + newRoster.Max.Y) / 2 - topRect.Min.Y) / th)
	roster.Size = UDim2.fromScale(rw / tw, rh / th)
	for index, card in cards do
		local x = left + newCard.X / 2 + (index - 1) * PITCH
		card:SetAttribute("PrevPosition", tostring(card.Position))
		card:SetAttribute("PrevSize", tostring(card.Size))
		card.Position = UDim2.fromScale((x - newRoster.Min.X) / rw, (centreY - newRoster.Min.Y) / rh)
		card.Size = UDim2.fromScale(newCard.X / rw, newCard.Y / rh)
		for _, d in card:GetDescendants() do
			if d:IsA("UIStroke") then
				local base = d:GetAttribute("BaseThickness")
				if type(base) == "number" then
					d:SetAttribute("BaseThickness", base * SCALE)
					d.Thickness = base * SCALE
				else
					d.Thickness *= SCALE
				end
			elseif d:IsA("UITextSizeConstraint") then
				d.MaxTextSize = math.max(1, math.floor(d.MaxTextSize * SCALE + 0.5))
			elseif d:IsA("UIShadow") then
				local offset = d:GetAttribute("BaseOffset")
				if typeof(offset) == "Vector2" then
					d:SetAttribute("BaseOffset", offset * SCALE)
					d.Offset = UDim2.fromOffset(math.round(offset.X * SCALE), math.round(offset.Y * SCALE))
				end
				local spread = d:GetAttribute("BaseSpread")
				if type(spread) == "number" then
					d:SetAttribute("BaseSpread", spread * SCALE)
					local px = math.round(spread * SCALE)
					d.Spread = UDim2.fromOffset(px, px)
				end
			end
		end
	end
	-- design rects
	for _, g in { roster, table.unpack(roster:GetDescendants()) } do
		if g:IsA("GuiObject") and g:GetAttribute("DX") ~= nil then
			local r = rectOf(g)
			g:SetAttribute("DX", r.Min.X)
			g:SetAttribute("DY", r.Min.Y)
			g:SetAttribute("DW", r.Max.X - r.Min.X)
			g:SetAttribute("DH", r.Max.Y - r.Min.Y)
		end
	end
	roster:SetAttribute("RosterSpread", string.format("pitch %.1f -> %.1f px, cards x%.2f (2026-10-08)", 95.5, PITCH, SCALE))
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, problem)

-- report
local lines = { string.format("recorded %s", tostring(recording ~= nil)) }
local r = rectOf(roster)
table.insert(lines, string.format("Roster x %.1f .. %.1f  y %.1f .. %.1f (kill feed from x %.1f)", r.Min.X, r.Max.X, r.Min.Y, r.Max.Y, feed.Min.X))
local previous = nil
for _, card in cards do
	local c = rectOf(card)
	local gap = if previous ~= nil then c.Min.X - previous.Max.X else 0
	table.insert(lines, string.format("%-14s x %.1f .. %.1f  y %.1f .. %.1f  box gap %.1f", card.Name, c.Min.X, c.Max.X, c.Min.Y, c.Max.Y, gap))
	previous = c
end
local function overlaps(a, b)
	return a.Min.X < b.Max.X and b.Min.X < a.Max.X and a.Min.Y < b.Max.Y and b.Min.Y < a.Max.Y
end
local clashes = {}
for _, card in cards do
	for _, part in { card, table.unpack(card:GetDescendants()) } do
		if part:IsA("GuiObject") then
			local a = rectOf(part)
			for _, other in { "KillFeed", "ModeLabel", "Top.GoalLabel", "Top.TopBar", "KillBanner", "Callout", "Minimap", "Controls" } do
				local node = screen
				for name in string.gmatch(other, "[^%.]+") do
					node = node and node:FindFirstChild(name)
				end
				if node ~= nil and node:IsA("GuiObject") and overlaps(a, rectOf(node)) and not (other == "KillBanner" or other == "Callout") then
					clashes[card.Name .. "." .. part.Name .. " x " .. other] = true
				end
			end
		end
	end
end
local list = {}
for name in clashes do
	table.insert(list, name)
end
table.sort(list)
table.insert(lines, "overlaps: " .. (if #list == 0 then "none" else table.concat(list, ", ")))
local off = 0
for _, g in { roster, table.unpack(roster:GetDescendants()) } do
	if g:IsA("GuiObject") and g.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		off += 1
	end
end
table.insert(lines, "GuiObjects not anchored 0.5, 0.5: " .. off)
return table.concat(lines, "\n")
