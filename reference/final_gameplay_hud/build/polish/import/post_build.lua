-- NewPolishedGameplay XP Feed + NewCrossHair (1244:2, 1308:2) post-build (Studio Edit mode). The figma_import BigText bug: a FitLine label keeps its
-- UITextSizeConstraint (MaxTextSize 100), which caps the text again under the Scaler's BigText UIScale on
-- screens where the line is taller than 100 px (e.g. SPAWN on 4K). Remove the constraint from every FitLine label.
local gui = game.StarterGui.UI.Drafts.NewPolishedHUDScreen_Import
local removed = 0
for _, d in gui:GetDescendants() do
	if d:IsA("UITextSizeConstraint") and d.Parent:IsA("TextLabel") and d.Parent:GetAttribute("FitLine") then
		d:Destroy()
		removed += 1
	end
end
return "UITextSizeConstraints removed: " .. removed
