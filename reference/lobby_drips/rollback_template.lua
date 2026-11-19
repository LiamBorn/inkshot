--!nocheck
-- Undoes apply_template.lua: the plates get their original art (droplets painted in) back, lose Drip1 /
-- Drip2 and the DripStyle attribute. (The UiFx Ooze style can stay: nothing else uses it.)
local CHS = game:GetService("ChangeHistoryService")
local plates = game.StarterGui.UI.LobbyScreen.Screen.BottomPlates
local OLD = {
	OrangePlate = "rbxassetid://132291729845612",
	LimePlate = "rbxassetid://120166179812716",
	PurplePlate = "rbxassetid://85691217590469",
}
local recording = CHS:TryBeginRecording("Undo lobby plate drips")
for name, image in OLD do
	local plate = plates:FindFirstChild(name)
	if plate ~= nil then
		plate.Plate.Image = image
		for _, dripName in { "Drip1", "Drip2" } do
			local drip = plate:FindFirstChild(dripName)
			if drip ~= nil then
				drip:Destroy()
			end
		end
		plate:SetAttribute("DripStyle", nil)
	end
end
if recording then
	CHS:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return "lobby plate drips removed"
