-- (2026-11-10) puts the 11-08 FinalWeapons frame (parked by build_v3/lead/swap.lua) back. The code changes of this round are
-- inert on it (no SplatR -> one tab splat as before, no card Name parts, no TintByRarity textures, BuyBtn without a Splat ->
-- the old pill on touch); their reverse edits are in build_v3/lead/rollback_code_edits.json if you want the code back too.
local UI = game.StarterGui.UI
local Drafts = UI.Drafts
local live = UI.WeaponsScreen
local parked = Drafts:FindFirstChild("WeaponsScreen_FinalV2")
if parked == nil then
	return "nothing parked"
end
live.Final:Destroy()
parked.Final:Clone().Parent = live
live:SetAttribute("FinalV3", nil)
return "rolled back to the 11-08 frame"
