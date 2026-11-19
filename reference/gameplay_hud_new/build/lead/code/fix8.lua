--!nocheck
-- GameplayHUDNew fix 8 (2026-10-18, user: "Increase the size of the healthbar, and move it down more. Make it the same size
-- and position as the previous health bar"): the Figma bar (fix 7) takes the old picture bar's box, 400 x 50 at (14, 971)
-- of the 1920 x 1080 HUD (the Figma GameplayHUDNew 965:1066 HP rectangle), outline included: a 2.5 px black outline around
-- a 395 x 45 pill. The outlines grow with the bar (1.5 -> 2.5 px, Figma's 1.5 on a 25 px bar); the numbers go back to the
-- old bar's size and spots (25 px; read from Drafts.GameplayHUDScreen_PictureHpBar), their Glow 2 -> 2.5 px.
local DW, DH = 1920, 1080
local OUTER = { x = 14, y = 971, w = 400, h = 50 }
local RIM = 2.5
local BODY = { x = OUTER.x + RIM, y = OUTER.y + RIM, w = OUTER.w - 2 * RIM, h = OUTER.h - 2 * RIM }
local OLD_TEXT = { -- the old bar's text frames, in case the parked copy is gone
	Cur = { x = 27, y = 981.6, w = 49.6, h = 28.9 },
	Slash = { x = 70, y = 981.6, w = 17.8, h = 28.9 },
	Max = { x = 83, y = 981.6, w = 49.6, h = 28.9 },
}
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local live = UI:FindFirstChild("GameplayHUDScreen")
assert(live and live:GetAttribute("Layout") == "GameplayHUDNew", "the live HUD is not GameplayHUDNew")
local screen = live.Screen

local function rectOf(g, root)
	if g == root then
		return { x = 0, y = 0, w = DW, h = DH }
	end
	local p = rectOf(g.Parent, root)
	local w = g.Size.X.Scale * p.w + g.Size.X.Offset
	local h = g.Size.Y.Scale * p.h + g.Size.Y.Offset
	return { x = p.x + g.Position.X.Scale * p.w + g.Position.X.Offset - g.AnchorPoint.X * w, y = p.y + g.Position.Y.Scale * p.h + g.Position.Y.Offset - g.AnchorPoint.Y * h, w = w, h = h }
end
local function setRect(g, parent, r)
	local p = rectOf(parent, screen)
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Position = UDim2.fromScale((r.x + r.w / 2 - p.x) / p.w, (r.y + r.h / 2 - p.y) / p.h)
	g.Size = UDim2.fromScale(r.w / p.w, r.h / p.h)
end
local function thickness(stroke, px)
	if stroke then
		stroke.Thickness = px
		stroke:SetAttribute("BaseThickness", px)
	end
end

local log = {}
local rec = CHS:TryBeginRecording("GameplayHUDNew fix 8 (HP bar in the old bar's box)")
local ok, err = pcall(function()
	local player = screen.Player
	assert(player:FindFirstChild("Fill") and player.Fill:IsA("Frame"), "fix 7 is not in (Player.Fill is not a Frame)")
	local park = UI:FindFirstChild("Drafts") and UI.Drafts:FindFirstChild("GameplayHUDScreen_PictureHpBar")
	local parkScreen = park and park:FindFirstChild("Screen")
	local texts = {}
	for name, fallback in OLD_TEXT do
		local old = parkScreen and parkScreen:FindFirstChild("Player") and parkScreen.Player:FindFirstChild(name)
		texts[name] = if old then rectOf(old, parkScreen) else fallback
	end
	setRect(player, screen, BODY)
	local ar = player:FindFirstChildOfClass("UIAspectRatioConstraint")
	if ar then
		ar.AspectRatio = BODY.w / BODY.h
	end
	for _, name in { "Track", "Trail", "Fill" } do
		local bar = player[name]
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5, 0.5)
		bar.Size = UDim2.fromScale(1, 1)
	end
	thickness(player.Track:FindFirstChildOfClass("UIStroke"), RIM)
	thickness(player.Fill:FindFirstChildOfClass("UIStroke"), RIM)
	for name, r in texts do
		local part = player[name]
		setRect(part, player, r)
		local shadow = part:FindFirstChild("Shadow")
		thickness(shadow and shadow:FindFirstChild("Glow"), 2.5)
		table.insert(log, string.format("%s %.1f,%.1f %.1fx%.1f", name, r.x, r.y, r.w, r.h))
	end
	live:SetAttribute("HpBar", "Figma 1042:600 in the old bar's box (2026-10-18)")
	table.insert(log, string.format("Player (the pill) %.1f,%.1f %.1fx%.1f, outline %.1f px -> outer %d,%d %dx%d", BODY.x, BODY.y, BODY.w, BODY.h, RIM, OUTER.x, OUTER.y, OUTER.w, OUTER.h))
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
return if ok then table.concat(log, "\n") else "FAILED: " .. tostring(err)
