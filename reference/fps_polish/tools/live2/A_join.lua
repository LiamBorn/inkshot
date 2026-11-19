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

local t0 = os.clock()
local function lobbyUp() local g = lp.PlayerGui:FindFirstChild("LobbyScreen") return g ~= nil and g.Enabled end
while not lobbyUp() and os.clock() - t0 < 60 do task.wait(0.5) end
task.wait(1.0)
local lb = bridge("LobbyController")
local okC, rC = pcall(function() return lb:Invoke("Press", { Screen = "MonetizationPackScreen", Path = "Screen.Bundle.CloseBtn" }) end)
task.wait(0.5)
local found = { CameraView = cb:Invoke("SettingsController", "GetValue", "CameraView"), MatchView = cb:Invoke("SettingsController", "GetValue", "MatchView") }
lp:SetAttribute("FppFoundMatchView", tostring(found.MatchView))
-- freeze the bots BEFORE the duel forms: a bot frozen mid-run slides into the sea and the duel closes (seen 2026-11-12)
admin("freezebots on")
local okJ, rJ = pcall(function() return bridge("MatchmakingController"):Invoke("Join", "Duels1v1") end)
return string.format("lobby after %.1fs | close %s %s | found CameraView=%s MatchView=%s | BotsFrozen=%s | join %s", os.clock() - t0, tostring(okC), tostring(rC), tostring(found.CameraView), tostring(found.MatchView), tostring(RS:GetAttribute("BotsFrozen")), tostring(okJ))
