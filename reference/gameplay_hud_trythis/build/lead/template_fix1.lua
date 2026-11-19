-- template_fix1.lua (lead, 2026-10-19): the round map's intro sweep. Past half way the second cover must cover only the
-- left half's unrevealed part, so SweepB moves into Reveal.LeftHalf (ClipsDescendants, the circle's left half); SweepB
-- keeps the circle's size (2 x the clip's width, centred on its right edge = the circle's centre).
local CHS = game:GetService("ChangeHistoryService")
local gui = game.StarterGui.UI.Drafts:FindFirstChild("GameplayHUDScreen_Trythis")
assert(gui ~= nil, "no Drafts.GameplayHUDScreen_Trythis")
local reveal = gui.Screen.Minimap.MapScreen.Reveal
if reveal:FindFirstChild("LeftHalf") then
	return "already fixed"
end
local rec = CHS:TryBeginRecording("Trythis map sweep clip")
local ok, err = pcall(function()
	local half = Instance.new("Frame")
	half.Name = "LeftHalf"
	half.AnchorPoint = Vector2.new(0.5, 0.5)
	half.Position = UDim2.fromScale(0.25, 0.5)
	half.Size = UDim2.fromScale(0.5, 1)
	half.BackgroundTransparency = 1
	half.BorderSizePixel = 0
	half.ClipsDescendants = true
	half.ZIndex = 2
	half.Parent = reveal
	local b = reveal.SweepB
	b.Position = UDim2.fromScale(1, 0.5)
	b.Size = UDim2.fromScale(2, 1)
	b.Parent = half
	reveal.SweepA.ZIndex = 1
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error(err, 0)
end
return "Reveal.LeftHalf.SweepB in place"
