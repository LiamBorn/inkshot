--!nocheck
-- Checks Drafts.InventoryScreen_Pages against CONTRACT §3 (inv2-import, 2026-11-11): every name the binder touches
-- exists with the right class, the Card's Body_ / Sel_ attributes are filled, AnchorPoint 0.5, 0.5 everywhere, every
-- ImageLabel has an image; returns the node count and the tree (one line per instance: path, class, box in parent
-- design px when it is a GuiObject, image id, visibility).
local gui = game.StarterGui.UI.Drafts.InventoryScreen_Pages
local P = gui.Pages
local REQUIRED = {
	{ "Pages", "Frame" }, { "Pages.Background", "Frame" }, { "Pages.Background.Pattern", "ImageLabel" },
	{ "Pages.Board", "Frame" }, { "Pages.Board.Wells", "Frame" }, { "Pages.Board.Band", "Frame" },
	{ "Pages.Board.Pager", "Frame" },
	{ "Pages.Board.Pager.PrevBtn", "ImageButton" }, { "Pages.Board.Pager.PrevBtn.Pose", "UIScale" },
	{ "Pages.Board.Pager.PrevBtn.Box", "Frame" }, { "Pages.Board.Pager.PrevBtn.Label", "TextLabel" },
	{ "Pages.Board.Pager.PrevBtn.Splat", "ImageLabel" }, { "Pages.Board.Pager.PrevBtn.Glyph", "TextLabel" },
	{ "Pages.Board.Pager.Count", "Frame" }, { "Pages.Board.Pager.Count.Pill", "ImageLabel" },
	{ "Pages.Board.Pager.Count.Clip", "Frame" }, { "Pages.Board.Pager.Count.Clip.LabelA", "TextLabel" },
	{ "Pages.Board.Pager.Count.Clip.LabelB", "TextLabel" },
	{ "Pages.Board.Pager.NextBtn", "ImageButton" }, { "Pages.Board.Pager.NextBtn.Pose", "UIScale" },
	{ "Pages.Board.Pager.NextBtn.Box", "Frame" }, { "Pages.Board.Pager.NextBtn.Label", "TextLabel" },
	{ "Pages.Board.Pager.NextBtn.Splat", "ImageLabel" }, { "Pages.Board.Pager.NextBtn.Glyph", "TextLabel" },
	{ "Pages.Board.Left", "Frame" }, { "Pages.Board.Left.BackBtn", "ImageButton" },
	{ "Pages.Board.Left.BackBtn.Art", "ImageLabel" }, { "Pages.Board.Left.BackBtn.Label", "TextLabel" },
	{ "Pages.Board.Left.BackBtn.Splat", "ImageLabel" }, { "Pages.Board.Left.BackBtn.Pose", "UIScale" },
	{ "Pages.Board.Right", "Frame" }, { "Pages.Board.Right.Coins", "Frame" }, { "Pages.Board.Right.Gems", "Frame" },
	{ "Pages.Board.Right.Coins.Holder", "ImageLabel" }, { "Pages.Board.Right.Coins.Icon", "ImageLabel" },
	{ "Pages.Board.Right.Coins.Amount", "TextLabel" }, { "Pages.Board.Right.Coins.PlusBtn", "ImageButton" },
	{ "Pages.Board.Right.Coins.Gain", "TextLabel" }, { "Pages.Board.Right.Gems.PlusBtn", "ImageButton" },
	{ "Pages.Board.Popup", "Frame" }, { "Pages.Board.Popup.Pose", "UIScale" }, { "Pages.Board.Popup.Flash", "Frame" },
	{ "Pages.Board.Popup.Flash.Ink1", "ImageLabel" }, { "Pages.Board.Popup.Flash.Ink2", "ImageLabel" },
	{ "Pages.Board.Popup.Box", "ImageLabel" }, { "Pages.Board.Popup.CloseBtn", "ImageButton" },
	{ "Pages.Board.Popup.CloseBtn.Splat", "ImageLabel" }, { "Pages.Board.Popup.CloseBtn.X", "TextLabel" },
	{ "Pages.Board.Popup.Title", "TextLabel" }, { "Pages.Board.Popup.Art", "ImageLabel" },
	{ "Pages.Board.Popup.Owned", "TextLabel" }, { "Pages.Board.Popup.Desc", "Frame" },
	{ "Pages.Board.Popup.Desc.Bg", "ImageLabel" }, { "Pages.Board.Popup.Desc.Line1", "TextLabel" },
	{ "Pages.Board.Popup.Desc.Line2", "TextLabel" }, { "Pages.Board.Popup.Notice", "TextLabel" },
	{ "Pages.Board.Popup.Open1", "ImageButton" }, { "Pages.Board.Popup.Open2", "ImageButton" },
	{ "Pages.Board.Popup.Open3", "ImageButton" }, { "Pages.Board.Popup.Open1.Spinner", "ImageLabel" },
	{ "Pages.Board.Popup.Open1.Texture", "ImageLabel" }, { "Pages.Board.Popup.Open1.Splat", "ImageLabel" },
	{ "Pages.Board.Popup.ArtView", "Frame" }, { "Pages.Board.Popup.Rarity", "TextLabel" },
	{ "Pages.Board.Popup.InspectBtn", "ImageButton" }, { "Pages.Board.Popup.InspectBtn.Pose", "UIScale" },
	{ "Pages.Board.Popup.InspectBtn.Art", "ImageLabel" }, { "Pages.Board.Popup.InspectBtn.Texture", "ImageLabel" },
	{ "Pages.Board.Popup.InspectBtn.Splat", "ImageLabel" }, { "Pages.Board.Popup.InspectBtn.Label", "TextLabel" },
	{ "Pages.Board.Popup.EquipBtn", "ImageButton" }, { "Pages.Board.Popup.EquipBtn.Pose", "UIScale" },
	{ "Pages.Board.Popup.EquipBtn.Art", "ImageLabel" }, { "Pages.Board.Popup.EquipBtn.Texture", "ImageLabel" },
	{ "Pages.Board.Popup.EquipBtn.Splat", "ImageLabel" }, { "Pages.Board.Popup.EquipBtn.Label", "TextLabel" },
	{ "Pages.Board.Popup.ContentsBtn", "ImageButton" }, { "Pages.Board.Popup.List", "Frame" },
	{ "Pages.Board.Empty", "Frame" }, { "Pages.Board.Empty.Sub", "TextLabel" },
	{ "Pages.Board.Empty.ShopBtn", "ImageButton" }, { "Pages.Board.Empty.ShopBtn.Art", "ImageLabel" },
	{ "Pages.Board.Empty.ShopBtn.Label", "TextLabel" }, { "Pages.Board.Empty.ShopBtn.Splat", "ImageLabel" },
	{ "Pages.Board.Empty.ShopBtn.Pose", "UIScale" },
	{ "Pages.Board.FlyLayer", "Frame" }, { "Pages.Board.FocusRing", "Frame" },
	{ "Pages.Templates", "Frame" }, { "Pages.Templates.Card", "ImageButton" }, { "Pages.Templates.Card.Pose", "UIScale" },
	{ "Pages.Templates.Card.Body", "ImageLabel" }, { "Pages.Templates.Card.SelectedArt", "ImageLabel" },
	{ "Pages.Templates.Card.SelectedArt.SelPose", "UIScale" }, { "Pages.Templates.Card.Shine", "Frame" },
	{ "Pages.Templates.Card.Item", "ImageLabel" }, { "Pages.Templates.Card.ItemWide", "Frame" },
	{ "Pages.Templates.Card.ItemName", "TextLabel" }, { "Pages.Templates.Card.Subtitle", "TextLabel" },
	{ "Pages.Templates.Card.Count", "Frame" }, { "Pages.Templates.Card.Count.Splat", "ImageLabel" },
	{ "Pages.Templates.Card.Count.Clip", "Frame" }, { "Pages.Templates.Card.Count.Clip.LabelA", "TextLabel" },
	{ "Pages.Templates.Card.Count.Clip.LabelB", "TextLabel" }, { "Pages.Templates.Well", "ImageLabel" },
}
local function at(path)
	local cur = gui
	for part in path:gmatch("[^%.]+") do
		cur = cur and cur:FindFirstChild(part)
	end
	return cur
end
local missing = {}
for _, r in REQUIRED do
	local inst = at(r[1])
	if not inst then
		table.insert(missing, r[1])
	elseif inst.ClassName ~= r[2] then
		table.insert(missing, r[1] .. " is " .. inst.ClassName .. " not " .. r[2])
	end
end
local card = at("Pages.Templates.Card")
local attrs = {}
for _, r in { "Common", "Uncommon", "Rare", "Epic", "Legendary" } do
	for _, k in { "Body_", "Sel_" } do
		local v = card and card:GetAttribute(k .. r)
		if type(v) ~= "string" or not v:match("^rbxassetid://%d+$") then
			table.insert(attrs, k .. r)
		end
	end
end
local nodes, gui_objects, off, noImage, lines = 0, 0, {}, {}, {}
for _, d in gui:GetDescendants() do
	nodes += 1
	if d:IsA("GuiObject") then
		gui_objects += 1
		if d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
			table.insert(off, d:GetFullName())
		end
	end
	if d:IsA("ImageLabel") and d.Image == "" then
		table.insert(noImage, d:GetFullName())
	end
end
-- the tree with boxes in each parent's design px (Board children in board px, the rest from their parents' boxes)
local function walk(inst, depth, pw, ph)
	for _, c in inst:GetChildren() do
		local s = string.rep("  ", depth) .. c.Name .. "  " .. c.ClassName
		local cw, ch = pw, ph
		if c:IsA("GuiObject") then
			cw, ch = c.Size.X.Scale * pw, c.Size.Y.Scale * ph
			local x = c.Position.X.Scale * pw - cw / 2
			local y = c.Position.Y.Scale * ph - ch / 2
			s ..= string.format(" [%.2f, %.2f, %.2f x %.2f]", x, y, cw, ch)
			if c.Rotation ~= 0 then
				s ..= string.format(" rot %.2f", c.Rotation)
			end
			if not c.Visible then
				s ..= " HIDDEN"
			end
			if (c:IsA("ImageLabel") or c:IsA("ImageButton")) and c.Image ~= "" then
				s ..= " id " .. c.Image:gsub("rbxassetid://", "")
			end
			if c:IsA("TextLabel") and c.Text ~= "" then
				s ..= ' "' .. c.Text .. '"'
			end
		end
		table.insert(lines, s)
		walk(c, depth + 1, cw, ch)
	end
end
table.insert(lines, "Pages  Frame (full screen)")
walk(P, 1, 1920, 1080)
return string.format("required %d, missing %d%s | card attrs missing %d%s | nodes %d (GuiObjects %d) | anchors off %d | ImageLabels without image %d%s\n%s",
	#REQUIRED, #missing, #missing > 0 and (": " .. table.concat(missing, ", ")) or "", #attrs, #attrs > 0 and (": " .. table.concat(attrs, ", ")) or "",
	nodes, gui_objects, #off, #noImage, #noImage > 0 and (": " .. table.concat(noImage, ", ")) or "", table.concat(lines, "\n"))
