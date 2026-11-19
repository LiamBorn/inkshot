--!nocheck
-- GameplayHUDNew fix 5 (2026-10-16, user: "The leading should show across the last player on the topbar … same with the
-- opposite team"): Leading's resting spot at the outer end of the ally roster (past Ally5, the last card in a 5v5), at
-- the cards' height; the binder places it each frame at the end of the leading team's roster.
local DW, DH = 1920, 1080
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local live = UI:FindFirstChild("GameplayHUDScreen")
assert(live and live:GetAttribute("Layout") == "GameplayHUDNew", "the live HUD is not GameplayHUDNew")
local screen = live.Screen
local function rectOf(g)
	if g == screen then
		return { x = 0, y = 0, w = DW, h = DH }
	end
	local p = rectOf(g.Parent)
	local w = g.Size.X.Scale * p.w
	local h = g.Size.Y.Scale * p.h
	return { x = p.x + g.Position.X.Scale * p.w - g.AnchorPoint.X * w, y = p.y + g.Position.Y.Scale * p.h - g.AnchorPoint.Y * h, w = w, h = h }
end
local card = rectOf(screen.Top.Ally.Ally5)
local lead = screen.Leading
local lw = rectOf(lead).w
lead.Position = UDim2.fromScale((card.x - lw / 2 + 12) / DW, (card.y + card.h / 2) / DH)
return string.format("Leading home -> %.0f, %.0f (Ally5 left edge %.0f)", card.x - lw / 2 + 12, card.y + card.h / 2, card.x)
