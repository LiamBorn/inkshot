-- Edit-mode preview of Drafts.InventoryScreen_Final (inv-import 2026-11-04): an unsaved, non-Archivable copy in
-- StarterGui (DisplayOrder 1000) dressed exactly like the Figma frame FInalInventory 1606:1144: seven cards cloned from
-- Final.Templates.Card at the Figma slots (colours, names, subtitles, counts, the Figma pictures), the Koi Crate's
-- pop-up open (x1 x5 x7), the Koi card's halftone at 25 % (D27). Images are preloaded in a task (result in the
-- attribute PreviewState). Destroy it after the capture:
--   game.StarterGui:FindFirstChild("InventoryScreen_FinalPreview"):Destroy()
local src = game.StarterGui.UI.Drafts.InventoryScreen_Final
local old = game.StarterGui:FindFirstChild("InventoryScreen_FinalPreview")
if old then
	old:Destroy()
end
local gui = src:Clone()
gui.Name = "InventoryScreen_FinalPreview"
gui.Archivable = false
gui.DisplayOrder = 1000
gui.Enabled = true
local final = gui.Final
final.Visible = true
local board = final.Board
local grid = board.Grid
local tpl = final.Templates.Card
local COL = {
	Grey = { "E9E9E9", "4D4D4D" }, Green = { "01F511", "44BE5A" }, Blue = { "0192F5", "4467BE" },
	Purple = { "BC01F5", "7844BE" }, Orange = { "F58F01", "C58C3C" },
}
local CARDS = { -- the Figma frame's seven visible cards (their pictures = the import's uploads of the Figma image fills)
	{ "Cosmic Vault Crate", "Weapon Skin Crate", "Purple", 12, "rbxassetid://115322042204599" },
	{ "Koi Crate", "Weapon Skin Crate", "Orange", 7, "rbxassetid://122159265557802" },
	{ "Neon Arcade Crate", "Weapon Skin Crate", "Green", 3, "rbxassetid://79018485690502" },
	{ "Street Paint Crate", "Weapon Skin Crate", "Grey", 1, "rbxassetid://85112491309744" },
	{ "2× XP Boost", "Doubles XP for 30 min", "Blue", 2, "rbxassetid://135220210397084" },
	{ "2× Coin Boost", "Doubles coins for 30 min", "Blue", 5, "rbxassetid://86548851700660" },
	{ "Quest Reroll", "Swaps a weekly quest", "Blue", 1, "rbxassetid://123975603345765" },
}
local GW, GH = 1540, 820 -- the Grid's design box (its canvas = its box at rest)
for i, c in CARDS do
	local card = tpl:Clone()
	card.Name = "Card_" .. i
	local x = 70 + 294 * ((i - 1) % 5)
	local y = 70 + 381 * math.floor((i - 1) / 5)
	card.Position = UDim2.fromScale((x + 135) / GW, (y + 167.5) / GH)
	card.Size = UDim2.fromScale(270 / GW, 335 / GH)
	card.Face.ImageColor3 = Color3.fromHex(COL[c[3]][1])
	card.Plate.ImageColor3 = Color3.fromHex(COL[c[3]][2])
	card.ItemName.Text = c[1]
	card.Subtitle.Text = c[2]
	card.Count.Label.Text = "x" .. c[4]
	card.Art.Image = c[5]
	card.Texture.ImageTransparency = if i == 2 then 0.75 else 1 -- D27: the crate whose pop-up is open
	card.Parent = grid
end
local pop = board.Popup
pop.Visible = true
pop.Art.Image = "rbxassetid://122159265557802"
pop.Open3.Label.Text = "x7"
for _, n in { "Coins", "Gems" } do
	board.Right[n].Amount.Text = "999,999"
end
gui.Parent = game.StarterGui
task.spawn(function()
	local images = {}
	for _, d in gui:GetDescendants() do
		if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then
			table.insert(images, d)
		end
	end
	local failed = {}
	game:GetService("ContentProvider"):PreloadAsync(images, function(id, status)
		if status ~= Enum.AssetFetchStatus.Success then
			table.insert(failed, id .. "=" .. tostring(status))
		end
	end)
	gui:SetAttribute("PreviewState", string.format("preloaded %d images, failed: %s", #images, #failed > 0 and table.concat(failed, ", ") or "none"))
end)
local s = gui.AbsoluteSize
return string.format("preview %dx%d, board %dx%d", s.X, s.Y, board.AbsoluteSize.X, board.AbsoluteSize.Y)
