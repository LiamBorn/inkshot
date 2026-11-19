--!nocheck
-- GameplayHUDNew fix 4 (2026-10-16, the user's screenshots: "Move the Leading bar closer to the players score",
-- "Make the Weapon & Abilities Button look bigger" (RIVALS reference)):
--  * GunSlots x1.25, its bottom-right corner kept (x 1880, y 1021); Abilities x1.25, its bottom centre kept
--  * the gun pictures more oversized: 130 % x 134 % of the slot (was 120 % x 124 %), centred at (50 %, 30 %), tilt -12
--  * CoinFeed 70 px up (the taller ability row's icons reach y ~841)
--  * Leading's home beside the ally Points splat (the binder moves it beside the leading team's card)
local SCALE = 1.25
local DW, DH = 1920, 1080
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local live = UI:FindFirstChild("GameplayHUDScreen")
assert(live and live:GetAttribute("Layout") == "GameplayHUDNew", "the live HUD is not GameplayHUDNew")
assert(live:GetAttribute("BigRows") == nil, "fix4 already applied")
local screen = live.Screen
local function rectOf(g)
	if g == screen then
		return { x = 0, y = 0, w = DW, h = DH }
	end
	local p = rectOf(g.Parent)
	local w = g.Size.X.Scale * p.w + g.Size.X.Offset
	local h = g.Size.Y.Scale * p.h + g.Size.Y.Offset
	return { x = p.x + g.Position.X.Scale * p.w + g.Position.X.Offset - g.AnchorPoint.X * w, y = p.y + g.Position.Y.Scale * p.h + g.Position.Y.Offset - g.AnchorPoint.Y * h, w = w, h = h }
end
local function setRect(g, parent, r)
	local p = rectOf(parent)
	g.Position = UDim2.fromScale((r.x + r.w / 2 - p.x) / p.w, (r.y + r.h / 2 - p.y) / p.h)
	g.Size = UDim2.fromScale(r.w / p.w, r.h / p.h)
end
local function grow(g, ax, ay)
	local r = rectOf(g)
	local w, h = r.w * SCALE, r.h * SCALE
	local px, py = r.x + r.w * ax, r.y + r.h * ay
	setRect(g, screen, { x = px - w * ax, y = py - h * ay, w = w, h = h })
	local n = rectOf(g)
	return string.format("%s %d,%d %dx%d -> %d,%d %dx%d", g.Name, r.x, r.y, r.w, r.h, n.x, n.y, n.w, n.h)
end
local log = {}
local rec = CHS:TryBeginRecording("GameplayHUDNew fix 4")
local ok, err = pcall(function()
	table.insert(log, grow(screen.GunSlots, 1, 1))
	table.insert(log, grow(screen.Abilities, 0.5, 1))
	for index = 1, 3 do
		local render = screen.GunSlots["Slot" .. index]:FindFirstChild("Render")
		if render then
			render.Position = UDim2.fromScale(0.5, 0.3)
			render.Size = UDim2.fromScale(1.3, 1.34)
		end
	end
	local feed = screen.CoinFeed
	feed.Position = feed.Position - UDim2.fromScale(0, 70 / DH)
	table.insert(log, "CoinFeed -70 px")
	local points = screen.AllyPoints
	local lead = screen.Leading
	lead.Position = UDim2.fromScale(points.Position.X.Scale - points.Size.X.Scale / 2 - 84 / DW, 222 / DH)
	table.insert(log, string.format("Leading home -> %d, 222", (points.Position.X.Scale - points.Size.X.Scale / 2) * DW - 84))
	live:SetAttribute("BigRows", SCALE)
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
return if ok then table.concat(log, "\n") else "FAILED: " .. tostring(err)
