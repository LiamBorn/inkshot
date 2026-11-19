-- Map Voting template patch (2026-10-22, lead; after the swap, so it edits the LIVE StarterGui.UI.MapVotingScreen).
-- Two parts the binder needs for plan §8 that template_v2.lua did not make:
--   * I1 with map pictures: each card's Clip.Picture gets 3 % overscan on every side (Size 1.06 x 1.06, centred) so the
--     binder can drift it slowly inside the card's clip without showing an edge. Attribute Overscan = 0.06.
--   * I3 sparkle: StarL / StarR each get a `Sparkle` (a white four-point twinkle: two crossing pill bars + a dot, all
--     Scale inside the star, AnchorPoint 0.5, 0.5) at the star's upper-right tip, hidden until the binder plays it.
-- Idempotent: a second run changes nothing. Recorded as one ChangeHistory step.
local CHS = game:GetService("ChangeHistoryService")
local gui = game:GetService("StarterGui").UI:FindFirstChild("MapVotingScreen")
assert(gui and gui:GetAttribute("Version") == "InkShotVote", "UI.MapVotingScreen is not the InkShot vote screen")
local board = gui.Screen.Board
local done = {}
local rec = CHS:TryBeginRecording("Map Voting template patch (overscan + sparkles)")
local ok, err = pcall(function()
	for i = 1, 3 do
		local pic = board.Cards["Card" .. i].Clip.Picture
		if pic:GetAttribute("Overscan") == nil then
			pic.AnchorPoint = Vector2.new(0.5, 0.5)
			pic.Position = UDim2.fromScale(0.5, 0.5)
			pic.Size = UDim2.fromScale(1.06, 1.06)
			pic:SetAttribute("Overscan", 0.06)
			table.insert(done, "Card" .. i .. " overscan")
		end
	end
	for _, starName in { "StarL", "StarR" } do
		local star = board.Title[starName]
		if not star:FindFirstChild("Sparkle") then
			local sparkle = Instance.new("Frame")
			sparkle.Name = "Sparkle"
			sparkle.AnchorPoint = Vector2.new(0.5, 0.5)
			sparkle.Position = UDim2.fromScale(0.86, 0.16)
			sparkle.Size = UDim2.fromScale(0.5, 0.5)
			sparkle.BackgroundTransparency = 1
			sparkle.ZIndex = star.ZIndex + 1
			sparkle.Visible = false
			sparkle:SetAttribute("Note", "plan I3 twinkle; the binder pops it (Pose UIScale 0 -> 1 -> 0, a quarter turn)")
			local pose = Instance.new("UIScale")
			pose.Name = "Pose"
			pose.Scale = 0
			pose.Parent = sparkle
			for _, bar in { { "BarH", UDim2.fromScale(1, 0.16) }, { "BarV", UDim2.fromScale(0.16, 1) }, { "Dot", UDim2.fromScale(0.34, 0.34) } } do
				local f = Instance.new("Frame")
				f.Name = bar[1]
				f.AnchorPoint = Vector2.new(0.5, 0.5)
				f.Position = UDim2.fromScale(0.5, 0.5)
				f.Size = bar[2]
				f.BackgroundColor3 = Color3.new(1, 1, 1)
				f.BorderSizePixel = 0
				f.ZIndex = sparkle.ZIndex
				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0.5, 0)
				corner.Parent = f
				f.Parent = sparkle
			end
			sparkle.Parent = star
			table.insert(done, starName .. " sparkle")
		end
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return #done > 0 and ("patched: " .. table.concat(done, ", ")) or "already patched"
