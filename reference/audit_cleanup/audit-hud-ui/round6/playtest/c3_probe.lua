-- Client: the L probe (InputBegan: processed flag, the GUI selection) + a snapshot of every gate PressDeathLobby reads
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local gui = Players.LocalPlayer.PlayerGui
if gui:GetAttribute("LeaveProbeOn") ~= true then
	gui:SetAttribute("LeaveProbeOn", true)
	gui:SetAttribute("LeaveProbeKeys", "")
	UIS.InputBegan:Connect(function(io, processed)
		if io.KeyCode == Enum.KeyCode.L or io.KeyCode == Enum.KeyCode.ButtonY then
			local sel = GuiService.SelectedObject
			gui:SetAttribute("LeaveProbeKeys", (gui:GetAttribute("LeaveProbeKeys") or "") .. string.format("[%s t=%.2f processed=%s sel=%s box=%s] ", io.KeyCode.Name, workspace:GetServerTimeNow(), tostring(processed), if sel then sel.Name else "nil", tostring(UIS:GetFocusedTextBox() ~= nil)))
		end
	end)
end
return "probe on"
