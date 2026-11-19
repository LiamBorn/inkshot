--!nocheck
-- Edit-mode preview of Drafts.InventoryScreen_Pages dressed like the Figma frame (inv2-import, 2026-11-11): an unsaved,
-- non-archivable copy (DisplayOrder 1000) with page 1's 15 wells and the 15 Figma cards cloned from Templates.Card /
-- Well into Band / Wells, the pager "1/3" with both arrows, the pop-up and empty state hidden. For screen_capture only:
-- destroy it right after with  game.StarterGui:FindFirstChild("InventoryScreen_PagesPreview"):Destroy()
local SG = game:GetService("StarterGui")
local src = SG.UI.Drafts.InventoryScreen_Pages
local old = SG:FindFirstChild("InventoryScreen_PagesPreview")
if old then
	old:Destroy()
end
local gui = src:Clone()
gui.Name = "InventoryScreen_PagesPreview"
gui.Archivable = false
gui.DisplayOrder = 1000
gui.Enabled = true
local pages = gui.Pages
pages.Visible = true
local board = pages.Board
local band, wells = board.Band, board.Wells
local T = pages.Templates
-- the Figma's page 1 (left to right, top to bottom): rarity, kind, picture, name, subtitle, count, equipped
local CARDS = {
	{ "Epic", "crate", "rbxassetid://115322042204599", "Cosmic Vault Crate", "Weapon Skin Crate", 12 },
	{ "Legendary", "crate", "rbxassetid://122159265557802", "Koi Crate", "Weapon Skin Crate", 7 },
	{ "Uncommon", "crate", "rbxassetid://79018485690502", "Neon Arcade Crate", "Weapon Skin Crate", 3 },
	{ "Common", "crate", "rbxassetid://85112491309744", "Street Paint Crate", "Weapon Skin Crate", 1 },
	{ "Rare", "use", "rbxassetid://135220210397084", "2× XP Boost", "Doubles XP for 30 min", 2 },
	{ "Rare", "use", "rbxassetid://86548851700660", "2× Coin Boost", "Doubles coins for 30 min", 5 },
	{ "Rare", "use", "rbxassetid://123975603345765", "Quest Reroll", "Swaps a weekly quest", 1 },
	{ "Legendary", "skin", "rbxassetid://100063184557460", "Dragon Gate", "Ink Burst Rifle skin", 1 },
	{ "Legendary", "skin", "rbxassetid://81086324031346", "Wildstyle", "Equipped", 1, true },
	{ "Epic", "skin", "rbxassetid://114209599720339", "Throw-Up", "Equipped", 1, true },
	{ "Rare", "skin", "rbxassetid://94893455284936", "Tide Pool", "Ink AK skin", 1 },
	{ "Rare", "skin", "rbxassetid://90369566119123", "Bubble Letters", "Ink Shotgun skin", 1 },
	{ "Rare", "skin", "rbxassetid://80233352026723", "Hazard Tape", "Ink RPG skin", 1 },
	{ "Uncommon", "skin", "rbxassetid://106231282476586", "Cherry Blossom", "Ink Burst Rifle skin", 1 },
	{ "Uncommon", "skin", "rbxassetid://140256033276485", "Tide", "Ink Sniper skin", 1 },
}
local BW, BH = 1200, 860 -- the Band / Wells box (board 360, 100)
local function put(inst, parent, x, y, w, h)
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromScale((x - 360 + w / 2) / BW, (y - 100 + h / 2) / BH)
	inst.Size = UDim2.fromScale(w / BW, h / BH)
	inst.Parent = parent
end
for j = 0, 14 do
	local x, y = 439.4 + 211.68 * (j % 5), 148 + 274.32 * math.floor(j / 5)
	local w = T.Well:Clone()
	w.Name = "Well_" .. (j + 1)
	put(w, wells, x, y, 194.4, 241.2)
	local c = CARDS[j + 1]
	local card = T.Card:Clone()
	card.Name = "Card_" .. (j + 1)
	card.Body.Image = card:GetAttribute("Body_" .. c[1])
	card.Selected.Image = card:GetAttribute("Sel_" .. c[1])
	if c[2] == "skin" then
		card.Item.Visible = false
		local im = Instance.new("ImageLabel")
		im.Name = "Picture"
		im.BackgroundTransparency = 1
		im.Image = c[3]
		im.ScaleType = Enum.ScaleType.Fit
		im.AnchorPoint = Vector2.new(0.5, 0.5)
		im.Position = UDim2.fromScale(0.5, 0.5)
		im.Size = UDim2.fromScale(1, 1)
		im.Parent = card.ItemWide
	else
		card.Item.Image = c[3]
	end
	card.ItemName.Text = c[4]
	card.Subtitle.Text = c[5]
	if c[7] then
		card.Subtitle.TextColor3 = Color3.fromHex("49F365")
	end
	card.Count.Clip.LabelA.Text = "x" .. c[6]
	put(card, band, x, y, 194.4, 241.2)
end
gui.Parent = SG
task.wait()
local s = gui.AbsoluteSize
local f = math.min(s.X / 1920, s.Y / 1080)
for _, d in gui:GetDescendants() do
	if d:IsA("UIStroke") and d:GetAttribute("BaseThickness") then
		d.Thickness = math.max(d:GetAttribute("BaseThickness") * f, 0.75)
	end
end
-- preload in the background (a fresh upload's PreloadAsync can block the MCP call); the result lands in an attribute
local images = {}
for _, d in gui:GetDescendants() do
	if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then
		table.insert(images, d)
	end
end
gui:SetAttribute("Preload", "pending")
task.spawn(function()
	local fails = {}
	game:GetService("ContentProvider"):PreloadAsync(images, function(id, status)
		if status ~= Enum.AssetFetchStatus.Success then
			table.insert(fails, id .. "=" .. status.Name)
		end
	end)
	if gui.Parent then
		gui:SetAttribute("Preload", #images .. " preloaded, failed " .. #fails .. (#fails > 0 and (": " .. table.concat(fails, ", ")) or ""))
	end
end)
return string.format("preview %dx%d, factor %.3f, board %dx%d at %d,%d, %d images preloading", s.X, s.Y, f,
	board.AbsoluteSize.X, board.AbsoluteSize.Y, board.AbsolutePosition.X, board.AbsolutePosition.Y, #images)
