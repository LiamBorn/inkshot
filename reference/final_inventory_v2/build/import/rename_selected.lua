--!nocheck
-- Pages template fix (inv2-import, the lead's decision 2026-11-12 00:3xZ, CONTRACT §3 / §9): Templates.Card.Selected ->
-- SelectedArt ("Selected" is a GuiObject property: card.Selected returned the boolean, not the picture). Then a property-
-- shadow scan over both drafts: every child whose name indexes to something else on its parent (a property, method or
-- event of the parent, or a duplicate sibling name) is listed. Run in Edit mode under .studio_lock.
local D = game.StarterGui.UI.Drafts
local gui = D.InventoryScreen_Pages
local card = gui.Pages.Templates:FindFirstChild("Card")
assert(card, "Templates.Card missing")
local renamed = "already SelectedArt"
local sel = card:FindFirstChild("Selected")
if sel then
	assert(sel:IsA("ImageLabel"), "Card.Selected is a " .. sel.ClassName)
	assert(card:FindFirstChild("SelectedArt") == nil, "Card.SelectedArt already exists")
	local CHS = game:GetService("ChangeHistoryService")
	local rec = CHS:TryBeginRecording("Pages template: Card.Selected -> SelectedArt")
	sel.Name = "SelectedArt"
	if rec then
		CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
	end
	renamed = "renamed"
end
assert(card:FindFirstChild("SelectedArt") and card.SelectedArt:FindFirstChild("SelPose"), "SelectedArt / SelPose missing")
local function scan(root)
	local shadows, dupes = {}, {}
	for _, d in root:GetDescendants() do
		local p = d.Parent
		local ok, v = pcall(function()
			return p[d.Name]
		end)
		if ok and v ~= d then
			if typeof(v) == "Instance" then
				table.insert(dupes, d:GetFullName())
			else
				table.insert(shadows, d:GetFullName() .. " (" .. typeof(v) .. ")")
			end
		end
	end
	return shadows, dupes
end
local out = { "Card.Selected: " .. renamed }
for _, name in { "InventoryScreen_Pages", "InventoryScreen_PagesImport" } do
	local s, dup = scan(D[name])
	table.insert(out, string.format("%s: property-shadowing names %d%s | duplicate sibling names %d%s", name, #s,
		#s > 0 and (": " .. table.concat(s, ", ")) or "", #dup, #dup > 0 and (": " .. table.concat(dup, ", ", 1, math.min(#dup, 8))) or ""))
end
return table.concat(out, "\n")
