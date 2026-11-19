--!nocheck
--[[
	Kill banner under the player leaderboard (WIP place, 2026-10-06, user request: "scale up the Double Kill
	notification, revenge, and etc Frame. Then make sure its right underneath the player leaderboard").
	Template only (StarterGui.UI.GameplayHUDScreen.Screen); HudCallouts reads these places at runtime.
	  * KillBanner: 0.68 -> 0.85 of its Figma size (591 x 197): the biggest that fits between the leaderboard
	    (Top.Roster) and the crosshair's ink tank. Centred under the leaderboard, 4 px below it. Outlines and
	    shadows grow with it (BaseThickness / BaseOffset / BaseSpread x 1.25).
	  * Countdown (last 10 s): it sat in that spot, so it moves below the crosshair, centred (960, 745).
	  * Callout ("1 Minute Left!" / "30 Seconds Left!"): (second user request: "more important, it should be at
	    the top") it takes the banner's slot, centred on it, at its Figma size, in front (ZIndex 5); HudCallouts
	    gives it the slot at the 60 s / 30 s marks. It still slides in from the right.
	Every GuiObject keeps AnchorPoint 0.5, 0.5. Design px are 1920 x 1080; positions and sizes are scale.
	Refuses to run twice (checks the current DX/DY/DW/DH of all three parts first).
]]

local CHS = game:GetService("ChangeHistoryService")
local screen = game.StarterGui.UI.GameplayHUDScreen.Screen
local DW, DH = 1920, 1080
local FIGMA_W, FIGMA_H = 591, 197
local OLD_SCALE, NEW_SCALE = 0.68, 0.85
local GAP = 4 -- px between the leaderboard and the banner

local function rectOf(path: string): Rect?
	local node: Instance = screen
	local min, size = Vector2.zero, Vector2.new(DW, DH)
	for part in string.gmatch(path, "[^%.]+") do
		node = node:FindFirstChild(part)
		if node == nil or not node:IsA("GuiObject") then
			return nil
		end
		local s = Vector2.new(node.Size.X.Scale * size.X + node.Size.X.Offset, node.Size.Y.Scale * size.Y + node.Size.Y.Offset)
		local c = min + Vector2.new(node.Position.X.Scale * size.X + node.Position.X.Offset, node.Position.Y.Scale * size.Y + node.Position.Y.Offset)
		min = c - s * node.AnchorPoint
		size = s
	end
	return Rect.new(min, min + size)
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 0.05
end

-- current places (the Gameplay Polishing make_live values): refuse if anything moved since
local banner = screen:FindFirstChild("KillBanner")
local countdown = screen:FindFirstChild("Countdown")
local callout = screen:FindFirstChild("Callout")
assert(banner and countdown and callout, "KillBanner / Countdown / Callout missing")
local EXPECT = {
	{ banner, 759.06, 699.02, 401.88, 133.96 },
	{ countdown, 875, 292, 170, 170 },
	{ callout, 1092, 325, 586, 119 },
}
for _, row in EXPECT do
	local part, x, y, w, h = table.unpack(row)
	assert(near(part:GetAttribute("DX"), x) and near(part:GetAttribute("DY"), y) and near(part:GetAttribute("DW"), w) and near(part:GetAttribute("DH"), h),
		part.Name .. " is not where Gameplay Polishing put it (already moved?)")
end
local roster = rectOf("Top.Roster")
assert(roster ~= nil, "Top.Roster missing")

-- the new rects
local bw, bh = FIGMA_W * NEW_SCALE, FIGMA_H * NEW_SCALE
local bannerRect = { x = (roster.Min.X + roster.Max.X) / 2 - bw / 2, y = roster.Max.Y + GAP, w = bw, h = bh }
local countdownRect = { x = 960 - 85, y = 745 - 85, w = 170, h = 170 }
-- (second user request) the time call-out takes the banner's slot: centred on it, its Figma size, in front of it
-- (HudCallouts never shows both: the call-out comes first)
local cw, ch = 586, 119
local calloutRect = { x = bannerRect.x + bannerRect.w / 2 - cw / 2, y = bannerRect.y + bannerRect.h / 2 - ch / 2, w = cw, h = ch }

local function place(part: GuiObject, r, note: string)
	part:SetAttribute("PrevRect", string.format("%.2f, %.2f, %.2f, %.2f", part:GetAttribute("DX"), part:GetAttribute("DY"), part:GetAttribute("DW"), part:GetAttribute("DH")))
	part.AnchorPoint = Vector2.new(0.5, 0.5)
	part.Position = UDim2.fromScale((r.x + r.w / 2) / DW, (r.y + r.h / 2) / DH)
	part.Size = UDim2.fromScale(r.w / DW, r.h / DH)
	part:SetAttribute("DX", r.x)
	part:SetAttribute("DY", r.y)
	part:SetAttribute("DW", r.w)
	part:SetAttribute("DH", r.h)
	part:SetAttribute("Note", note)
end

local function scaleLooks(root: Instance, factor: number)
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("UIStroke") then
			local base = d:GetAttribute("BaseThickness")
			if type(base) == "number" then
				d:SetAttribute("BaseThickness", base * factor)
				d.Thickness = base * factor
				n += 1
			end
		elseif d:IsA("UIShadow") then
			local offset = d:GetAttribute("BaseOffset")
			if typeof(offset) == "Vector2" then
				d:SetAttribute("BaseOffset", offset * factor)
				d.Offset = UDim2.fromOffset(math.round(offset.X * factor), math.round(offset.Y * factor))
				n += 1
			end
			local spread = d:GetAttribute("BaseSpread")
			if type(spread) == "number" then
				d:SetAttribute("BaseSpread", spread * factor)
				local px = math.round(spread * factor)
				d.Spread = UDim2.fromOffset(px, px)
			end
		end
	end
	return n
end

local recording = CHS:TryBeginRecording("Kill banner under the leaderboard")
local ok, result = pcall(function()
	place(banner, bannerRect, "Kill feats (Double Splat, Revenge, ...): shown by HudCallouts. 0.85 of the Figma size, centred right under the player leaderboard (Top.Roster)")
	local looks = scaleLooks(banner, NEW_SCALE / OLD_SCALE)
	place(countdown, countdownRect, "The match's last 10 s (red from 3): shown by HudCallouts. Below the crosshair (the kill banner has the spot under the leaderboard)")
	place(callout, calloutRect, "1 Minute Left! / 30 Seconds Left!: shown by HudCallouts. In the kill banner's slot under the leaderboard, in front of it: it takes the slot at 60 s / 30 s left")
	callout.ZIndex = banner.ZIndex + 1
	return looks
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, result)

-- report: the new rects and any overlap with the HUD (the HudPolish layout test's lists)
local lines = { "outlines / shadows scaled: " .. tostring(result) }
for _, name in { "Top.Roster", "KillBanner", "Countdown", "Callout" } do
	local r = rectOf(name)
	table.insert(lines, string.format("%-11s x %.1f .. %.1f   y %.1f .. %.1f", name, r.Min.X, r.Max.X, r.Min.Y, r.Max.Y))
end
local function overlaps(a: Rect, b: Rect): boolean
	return a.Min.X < b.Max.X and b.Min.X < a.Max.X and a.Min.Y < b.Max.Y and b.Min.Y < a.Max.Y
end
local hud = { "Crosshair.Reticle", "Crosshair.InkTank", "Loadout", "HealthBar", "KillFeed", "ModeLabel", "Killstreak", "Top.TopBar", "Top.Roster", "Top.GoalLabel", "Controls", "Actions.ReloadKey", "SpecialPrompt", "Minimap" }
local clashes = {}
for _, name in { "KillBanner", "Callout", "Countdown" } do -- (KillBanner and Callout share one slot)
	local a = rectOf(name)
	for _, other in hud do
		local b = rectOf(other)
		if b ~= nil and overlaps(a, b) then
			table.insert(clashes, name .. " x " .. other)
		end
	end
end
table.insert(lines, "overlaps: " .. (if #clashes == 0 then "none" else table.concat(clashes, ", ")))
local off = 0
for _, part in { banner, countdown, callout } do
	for _, d in part:GetDescendants() do
		if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
			off += 1
		end
	end
end
table.insert(lines, "GuiObjects not anchored 0.5, 0.5: " .. off)
return table.concat(lines, "\n")
