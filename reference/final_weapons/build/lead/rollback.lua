-- FinalWeapons rollback (lead, 2026-11-04). Run inline in execute_luau (Edit).
-- Turns the Final design off: gui attribute Design = "Minimal", so the dispatcher hides the `Final` frame and binds the
-- Minimal frame again (today's live look before this build). The `Final` frame stays in the ScreenGui for a quick swap back
-- (set Design = "Final"). Pass FULL = true to also remove it (the draft in StarterGui.UI.Drafts keeps a copy).
-- The Test Range has its own switch (wf-range's API.md); this script doesn't touch it.
local FULL = false
local gui = game:GetService("StarterGui").UI:FindFirstChild("WeaponsScreen")
if gui == nil then
	return "rollback refused: no UI.WeaponsScreen"
end
gui:SetAttribute("Design", "Minimal")
local final = gui:FindFirstChild("Final")
if final ~= nil and final:IsA("GuiObject") then
	final.Visible = false
	if FULL then
		final:Destroy()
	end
end
return "rolled back: Design = Minimal" .. (if FULL then ", Final frame removed" else ", Final frame kept (hidden)")
