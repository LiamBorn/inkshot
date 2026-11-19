-- FInalInventory pages import: lay a copy of the draft's Screen out at 1920 x 1080 (off-viewport) and return every
-- GuiObject's box relative to the Screen as "path|x|y|w|h|rot" lines (path from the Screen, e.g. Board.Grid.Row1.Card1),
-- for check/inner_compare.py (the importer's inner.lua run locally: Studio's HttpService can't reach the plan today).
local src = game.StarterGui.UI.Drafts.InventoryScreen_PagesImport
local g = Instance.new("ScreenGui")
g.Name = "DumpInventoryScreen_PagesImport"
g.Archivable = false
g.IgnoreGuiInset = true
g.Parent = game.StarterGui
local box = Instance.new("Frame")
box.Size = UDim2.fromOffset(1920, 1080)
box.Position = UDim2.fromOffset(6000, 0)
box.BackgroundTransparency = 1
box.Parent = g
local screen = src.Screen:Clone()
screen.Parent = box
task.wait()
task.wait()
local o = box.AbsolutePosition
local out, noImage = {}, {}
for _, d in screen:GetDescendants() do
	if d:IsA("GuiObject") then
		local path = d:GetFullName():match("Screen%.(.+)$")
		table.insert(out, string.format("%s|%.2f|%.2f|%.2f|%.2f|%.2f", path, d.AbsolutePosition.X - o.X, d.AbsolutePosition.Y - o.Y, d.AbsoluteSize.X, d.AbsoluteSize.Y, d.AbsoluteRotation))
		if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image == "" and not d:IsA("ImageButton") then
			table.insert(noImage, path)
		end
	end
end
g:Destroy()
return table.concat(out, "\n") .. "\n#NOIMAGE " .. #noImage .. " " .. table.concat(noImage, ",")
