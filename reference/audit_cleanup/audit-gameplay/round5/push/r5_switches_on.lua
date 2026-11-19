-- audit-gameplay Round 5 (the lead 22:5xZ, relaying the user's "keep going through the list" under the blanket
-- permission: take the recommended option): turn ON the two CameraController switches recommended ON in Round 4
-- (R4-27 cg#50 RawFrameVelocity, R4-28 cg#51 NoPadAssistOnMouse). Decision row R5-8. Undo: set them false (or remove
-- them; rollback_round5.lua puts them back to unset). Refuses unless both are unset / false now.
local camera = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController
local NAMES = { "RawFrameVelocity", "NoPadAssistOnMouse" }
for _, name in NAMES do
	local before = camera:GetAttribute(name)
	assert(before == nil or before == false, name .. " is already " .. tostring(before))
end
local out = {}
for _, name in NAMES do
	local before = camera:GetAttribute(name)
	camera:SetAttribute(name, true)
	table.insert(out, string.format("%s %s -> %s", name, tostring(before), tostring(camera:GetAttribute(name))))
end
return table.concat(out, "\n")
