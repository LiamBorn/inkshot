-- D5 text fit (read only): for each label, the room it has (AbsoluteSize.X) against the width of its authored text
-- (TextBounds.X), and the width the new D5 texts need at the same font and size (TextService). Scale-independent: a new
-- text fits when need / authoredWidth <= room / authoredWidth, i.e. need <= room (both at the label's own TextSize).
local TextService = game:GetService("TextService")
local StarterGui = game:GetService("StarterGui")

local function at(path: string): Instance?
	local cur: Instance? = StarterGui
	for part in string.gmatch(path, "[^%.]+") do
		cur = if cur ~= nil then cur:FindFirstChild(part) else nil
	end
	return cur
end

local function width(label: TextLabel, text: string): number
	local params = Instance.new("GetTextBoundsParams")
	params.Text = text
	params.Font = label.FontFace
	params.Size = label.TextSize
	params.Width = 100000
	local ok, b = pcall(function()
		return TextService:GetTextBoundsAsync(params)
	end)
	return if ok then b.X else -1
end

local out = {}
local function check(path: string, texts: { string })
	local label = at(path)
	if label == nil or not label:IsA("TextLabel") then
		table.insert(out, "MISSING " .. path)
		return
	end
	local room = label.AbsoluteSize.X
	table.insert(out, string.format("%s: room %d px, TextSize %d, Scaled %s, Wrapped %s, authored %q = %d px", path, room,
		label.TextSize, tostring(label.TextScaled), tostring(label.TextWrapped), label.Text, width(label, label.Text)))
	for _, text in texts do
		local need = width(label, text)
		table.insert(out, string.format("   %s %q needs %d px", if need <= room then "fits" else "OVER", text, need))
	end
end

check("UI.InventoryScreen.Pages.Board.Popup.List.Row1.Skins", {
	"4 skins · 8.75% each · 4 owned",
	"3 skins · 13.33% each · 3 owned",
	"1 skin · 1 owned",
})
check("UI.WeaponShopScreen.Screen.Templates.OddsRow.Rarity", {
	"Legendary · 2 × 3%",
	"Uncommon · 3 × 13.33%",
	"Common · 4 × 8.75%",
	"Epic · 1 skin",
})
check("UI.WeaponShopScreen.Screen.Board.Pop.GemConfirm.Odds.Title", {
	"ODDS · DUPLICATE +750 COINS",
	"ODDS · DUPLICATE +1,250 COINS",
})
check("UI.WeaponShopScreen.Screen.Templates.OddsRow.Percent", { "13.33%", "28%" })
return table.concat(out, "\n")
