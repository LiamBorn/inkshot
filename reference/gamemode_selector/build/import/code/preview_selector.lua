-- GamemodesScreen_Selector Edit-mode preview (gs-import): a non-Archivable copy "GS_ImportPreview" in StarterGui,
-- enabled for a screen_capture, Board fitted to the viewport. STATE: "rest" | "hover" (every card's and square's
-- Selected look shown, flat bodies faded, cards ×1.04, as M2 at its end) | "search" (TDM SEARCHING + ring, FFA MATCH
-- FOUND!, the ✕ shown). Run with STATE = "off" to remove the copy. Preloads every picture first (task.spawn: the
-- result goes to the copy's attribute "Ready").
local STATE = "__STATE__"
local old = game.StarterGui:FindFirstChild("GS_ImportPreview")
if old then old:Destroy() end
if STATE == "off" then return "preview removed" end
local src = game.StarterGui.UI.Drafts.GamemodesScreen_Selector
local gui = src:Clone()
gui.Name = "GS_ImportPreview"
gui.Archivable = false
gui.DisplayOrder = 1000
gui.Enabled = true
local vp = workspace.CurrentCamera.ViewportSize
local k = math.min(vp.X / 1920, vp.Y / 1080)
gui.Screen.Board.Fit.Scale = k
local cards = gui.Screen.Board.Content.Cards
if STATE == "hover" then
	for _, c in cards:GetChildren() do
		if c:IsA("GuiButton") then
			c.Selected.ImageTransparency = 0
			c.Selected.Scale.Scale = 1
			c.Body.GroupTransparency = 1
			c.Scale.Scale = 1.04
		end
	end
	for _, sq in gui.Screen.Board.Content.Party:GetChildren() do
		if sq:IsA("GuiObject") then
			sq.Selected.ImageTransparency = 0
			sq.Selected.Scale.Scale = 1
			sq.Scale.Scale = 1.04
		end
	end
elseif STATE == "search" then
	local t = cards.TeamDeathmatchCard
	t.Text.ArcadeChip.Visible = false
	t.Text.SearchChip.Visible = true
	t.Text.SearchChip.Clock.Text = "0:12"
	t.SearchGlow.Visible = true
	local f = cards.FreeForAllCard
	f.Text.ArcadeChip.Visible = false
	f.Text.FoundChip.Visible = true
	gui.Screen.CloseX.Visible = true
end
gui:SetAttribute("Ready", "loading")
gui.Parent = game.StarterGui
task.spawn(function()
	local list = {}
	for _, d in gui:GetDescendants() do
		if d:IsA("ImageLabel") or d:IsA("ImageButton") then table.insert(list, d) end
	end
	local bad = 0
	game:GetService("ContentProvider"):PreloadAsync(list, function(_, status)
		if status ~= Enum.AssetFetchStatus.Success then bad += 1 end
	end)
	if gui.Parent then gui:SetAttribute("Ready", "ready, failed " .. bad) end
end)
return string.format("preview %s at viewport %dx%d, board fit %.3f", STATE, vp.X, vp.Y, k)
