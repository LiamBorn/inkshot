--!nocheck
--[[
	CLIENT datamodel — after the equip-frame playtest scripts: clears their PlayerGui marks (EqQa*), closes a frame left
	open (EquipController.DevBridge "Close": no deploy, no respawn) and reports stuck mouse buttons (release them with
	user_mouse_input mouseButtonUp). The sea-death stepper disconnects itself (death or 5 s). Stopping the playtest is
	the coordinator's call (the user may be testing in this Studio too).
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local gui = player:FindFirstChildOfClass("PlayerGui")
local cleared = {}
for name in gui:GetAttributes() do
	if string.sub(name, 1, 4) == "EqQa" then
		gui:SetAttribute(name, nil)
		table.insert(cleared, name)
	end
end
local bridge = player.PlayerScripts.Client.Controllers.EquipController:FindFirstChild("DevBridge")
local closed = "no bridge"
if bridge ~= nil then
	local ok, state = pcall(bridge.Invoke, bridge, "State")
	if ok and type(state) == "table" and state.Session ~= nil then
		pcall(bridge.Invoke, bridge, "Close")
		closed = "closed a " .. tostring(state.Session.Mode) .. " session"
	else
		closed = "nothing open"
	end
end
return string.format("cleared %s; frame: %s; mouse down L %s R %s", table.concat(cleared, ","), closed,
	tostring(UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)),
	tostring(UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)))
