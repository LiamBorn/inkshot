--!nocheck
-- GameplayHUDNew fix 1 (2026-10-16, after the swap's neighbour suites):
--  * Player (the section) shrinks to what it holds since its MAP card went (the HP bar + numbers: x 13-415, y 969-1021);
--    the touch BOARD / EMOTE buttons were measured against its old 400 x 382 box (CrossPlatform/TouchLayout)
--  * QuestCompletedScreen.CoverParts keeps the older layouts' names too (the V1-era specs resolve it on the parked V1
--    HUD: Quests/QuestToast): GameplayNew's list + the new AllyPoints, EnemyPoints, Leading
local DW, DH = 1920, 1080
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local live = UI:FindFirstChild("GameplayHUDScreen")
assert(live and live:GetAttribute("Layout") == "GameplayHUDNew", "the live HUD is not GameplayHUDNew")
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
local log = {}
local rec = CHS:TryBeginRecording("GameplayHUDNew fix 1")
local ok, err = pcall(function()
	local player = screen.Player
	local kids, x0, y0, x1, y1 = {}, math.huge, math.huge, -math.huge, -math.huge
	for _, c in player:GetChildren() do
		if c:IsA("GuiObject") then
			local r = rectOf(c)
			kids[c] = r
			x0, y0 = math.min(x0, r.x), math.min(y0, r.y)
			x1, y1 = math.max(x1, r.x + r.w), math.max(y1, r.y + r.h)
		end
	end
	local before = rectOf(player)
	setRect(player, screen, { x = x0, y = y0, w = x1 - x0, h = y1 - y0 })
	local ar = player:FindFirstChildOfClass("UIAspectRatioConstraint")
	if ar then
		ar.AspectRatio = (x1 - x0) / (y1 - y0)
	end
	for c, r in kids do
		setRect(c, player, r)
	end
	table.insert(log, string.format("Player %d,%d %dx%d -> %d,%d %dx%d", before.x, before.y, before.w, before.h, x0, y0, x1 - x0, y1 - y0))
	local quest = UI:FindFirstChild("QuestCompletedScreen")
	if quest then
		quest:SetAttribute("CoverParts", "Top.TopBar, Top.Roster, Top.Score, Top.Clock, Top.GameInfo, Top.Ally, Top.Enemy, AllyPoints, EnemyPoints, Leading")
		table.insert(log, "CoverParts = " .. quest:GetAttribute("CoverParts"))
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
return if ok then table.concat(log, "\n") else "FAILED: " .. tostring(err)
