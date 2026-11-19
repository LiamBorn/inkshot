-- reference/final_gameplay_hud/build/coins/rollback_bake.lua (2026-10-21, coins piece): removes what bake.lua added to
-- StarterGui.UI.Drafts.GameplayHUDScreen_Final.Screen (CoinFeed, Currency, FlyingCoins, each carrying the bake's Note).
-- Final.Coins then builds them at runtime again. Paste into execute_luau (Edit).
local draft = game:GetService("StarterGui").UI.Drafts:FindFirstChild("GameplayHUDScreen_Final")
local screen = if draft ~= nil then draft:FindFirstChild("Screen") else nil
if screen == nil then
	return "no draft"
end
local removed = {}
for _, name in { "CoinFeed", "Currency", "FlyingCoins" } do
	local part = screen:FindFirstChild(name)
	local note = if part ~= nil then part:GetAttribute("Note") else nil
	if type(note) == "string" and string.find(note, "Final.Coins", 1, true) ~= nil then
		part:Destroy()
		table.insert(removed, name)
	end
end
return "removed: " .. table.concat(removed, ", ")
