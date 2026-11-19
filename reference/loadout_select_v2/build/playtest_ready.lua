-- Client datamodel, right after start_stop_play(true): waits for the loading screen to finish (PlayerGui attribute
-- LoadingDoneAt; Studio playtests open with it) and reports the viewport and the controller's DevBridge.
-- A 1 x 1 viewport or ~0 RenderStepped frames = Studio is in the background: UI won't step and captures are
-- useless; ask the user to bring Studio to the front.
local CONTROLLER = "EquipController"      -- e.g. InventoryController
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local t0 = os.clock()
while pg:GetAttribute("LoadingDoneAt") == nil and os.clock() - t0 < 45 do
	task.wait(0.5)
end
local frames = 0
local c = game:GetService("RunService").RenderStepped:Connect(function()
	frames += 1
end)
task.wait(1)
c:Disconnect()
local controller = player.PlayerScripts:FindFirstChild(CONTROLLER, true)
local bridge = if controller ~= nil then controller:FindFirstChild("DevBridge") else nil
return string.format("loaded=%s after %.1f s | viewport %s | %d frames/s | DevBridge %s",
	tostring(pg:GetAttribute("LoadingDoneAt") ~= nil), os.clock() - t0, tostring(workspace.CurrentCamera.ViewportSize),
	frames, if bridge ~= nil then bridge:GetFullName() else "MISSING")
