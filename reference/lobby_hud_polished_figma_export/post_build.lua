-- LobbyHUDNewPolished (1256:83) post-build (Studio Edit mode). The figma_import BigText bug: a FitLine label keeps its
-- UITextSizeConstraint (MaxTextSize 100), which caps the text again under the Scaler's BigText UIScale on
-- screens where the line is taller than 100 px (e.g. SPAWN on 4K). Remove the constraint from every FitLine label.
local gui = game.StarterGui.UI.Drafts.LobbyScreen_PolishedImport
local removed = 0
for _, d in gui:GetDescendants() do
	if d:IsA("UITextSizeConstraint") and d.Parent:IsA("TextLabel") and d.Parent:GetAttribute("FitLine") then
		d:Destroy()
		removed += 1
	end
end
-- The party squares (Figma AudioCategory panels): their 2 px #666666 inside stroke fades in from the top (Figma's
-- gradient stroke: alpha 0 at the top, 1 at the bottom). Roblox: a UIGradient under the UIStroke.
local faded = 0
for _, name in { "Me", "InviteBtn" } do
	local square = gui.Screen.Party:FindFirstChild(name)
	local stroke = square and square:FindFirstChildOfClass("UIStroke")
	if stroke and stroke:FindFirstChildOfClass("UIGradient") == nil then
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
		g.Parent = stroke
		faded += 1
	end
end
return "UITextSizeConstraints removed: " .. removed .. "; party strokes faded: " .. faded
