-- fps_polish live pass 2 (2026-11-12): paste into execute_luau, Client datamodel, during a first-person duel.
local lp = game.Players.LocalPlayer
local C = lp.PlayerScripts.Client.Controllers
local cam = workspace.CurrentCamera
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local function bridge(name) local m = C:FindFirstChild(name) return m and m:FindFirstChild("DevBridge") end
local cb, mb, wb, ab = bridge("CameraController"), bridge("MovementController"), bridge("WeaponController"), bridge("AdminController")
local function dbg() return cb:Invoke("CameraController", "GetDebugState") end
local function rigNow()
	local best, bestD = nil, math.huge
	for _, ch in cam:GetChildren() do
		if string.sub(ch.Name, 1, 13) == "FpsViewModel_" then
			local d = (ch:GetPivot().Position - cam.CFrame.Position).Magnitude
			if d < bestD then best, bestD = ch, d end
		end
	end
	return best
end
local function admin(text) ab:Invoke("Open") task.wait(0.15) ab:Invoke("Type", text) task.wait(0.15) ab:Invoke("Run") task.wait(0.45) pcall(function() ab:Invoke("Close") end) end
local function relRig(rig) local p = cam.CFrame:ToObjectSpace(rig:GetPivot()) local rx, ry, rz = p:ToOrientation() return p.Position, math.deg(rx), math.deg(ry), math.deg(rz) end
local out = {}

lp:SetAttribute("FppFire", false)
lp:SetAttribute("FppLive", "stop")
pcall(function() wb:Invoke("Trigger", false) end)
pcall(function() wb:Invoke("Zoom", false) end)
pcall(function() mb:Invoke("Clear") end)
local want = lp:GetAttribute("FppFoundMatchView")
if want ~= "First" and want ~= "Third" then want = "Third" end
local before = cb:Invoke("SettingsController", "GetValue", "MatchView")
cb:Invoke("SettingsController", "Set", "MatchView", want)
task.wait(2.0)
return string.format("MatchView %s -> %s (found at the start: %s) | CameraView %s", tostring(before), tostring(cb:Invoke("SettingsController", "GetValue", "MatchView")), tostring(lp:GetAttribute("FppFoundMatchView")), tostring(cb:Invoke("SettingsController", "GetValue", "CameraView")))
