-- reference/final_gameplay_hud/build/coins/rollback_bake_into_draft.lua (2026-10-21, coins piece): removes the parts
-- bake_into_draft.lua added to StarterGui.UI.Drafts.GameplayHUDScreen_Final (each carries its Note) and shows the CoinFeed's
-- rows and the pill again as the lead's template_sections.lua left them. Final.Coins then builds the removed parts at
-- runtime again. Paste into execute_luau (Edit).
local draft = game:GetService("StarterGui").UI.Drafts:FindFirstChild("GameplayHUDScreen_Final")
if draft == nil then
	return "no draft"
end
local screen = draft.Screen
local removed = {}
for _, path in { { "CoinFeed", "Bonus4" }, { "CoinFeed", "Unit", "Smear" }, { "Currency", "Shine" }, { "FlyingCoins" } } do
	local node: Instance? = screen
	for _, name in path do
		node = if node ~= nil then node:FindFirstChild(name) else nil
	end
	local note = if node ~= nil then node:GetAttribute("Note") else nil
	if node ~= nil and type(note) == "string" and string.find(note, "bake_into_draft", 1, true) ~= nil then
		node:Destroy()
		table.insert(removed, table.concat(path, "."))
	end
end
local feed = screen:FindFirstChild("CoinFeed")
if feed ~= nil then
	for _, child in feed:GetChildren() do
		if child:IsA("GuiObject") then
			child.Visible = true
		end
	end
end
local cur = screen:FindFirstChild("Currency")
if cur ~= nil then
	cur.Visible = true
end
return "removed: " .. table.concat(removed, ", ")
