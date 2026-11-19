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

local GUN_SLOT = 2 -- 2 = the pistol; 0 = keep the gun in hand
lp:SetAttribute("FppFire", false)
pcall(function() wb:Invoke("Zoom", false) end)
lp:SetAttribute("FppLive", "stand")
task.wait(0.4)
if GUN_SLOT > 0 then wb:Invoke("Slot", GUN_SLOT) task.wait(1.1) end
local rig = rigNow()
local hip = relRig(rig)
lp:SetAttribute("FppLive", "circle")
local t0 = os.clock()
local rows = {}
local last, lastT = cam.CFrame.Position, t0
local n = 0
local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
while os.clock() - t0 < 2.2 do
	RunService.RenderStepped:Wait()
	local now = os.clock()
	local p = cam.CFrame.Position
	local sp = (Vector3.new(p.X, 0, p.Z) - Vector3.new(last.X, 0, last.Z)).Magnitude / math.max(now - lastT, 1e-3)
	last, lastT = p, now
	local pos, rx, ry, rz = relRig(rig)
	n += 1
	if now - t0 > 1.0 then minX = math.min(minX, pos.X) maxX = math.max(maxX, pos.X) minY = math.min(minY, pos.Y) maxY = math.max(maxY, pos.Y) end
	if n % 8 == 0 then table.insert(rows, string.format("%.2f s%.0f (%.2f,%.2f,%.2f|%.0f,%.0f,%.0f)", now - t0, sp, pos.X, pos.Y, pos.Z, rx, ry, rz)) end
end
table.insert(out, string.format("%s %s: hip (%.2f,%.2f,%.2f) | carry swing x %.2f..%.2f y %.2f..%.2f", tostring(wb:Invoke("State").WeaponId), rig.Name, hip.X, hip.Y, hip.Z, minX, maxX, minY, maxY))
table.insert(out, table.concat(rows, "\n"))
-- the trigger out of the carry: the turn left frame by frame
local _, _, ry0 = relRig(rig)
wb:Invoke("Trigger", true)
local fr = {}
local tt = os.clock()
for i = 1, 14 do
	RunService.RenderStepped:Wait()
	local _, _, ry = relRig(rig)
	table.insert(fr, string.format("%.0f", ry))
end
local tookTime = os.clock() - tt
wb:Invoke("Trigger", false)
table.insert(out, string.format("trigger out of the carry: turn %.0f -> %s (14 frames, %.2fs)", ry0, table.concat(fr, " "), tookTime))
task.wait(1.4) -- back in the carry for the capture
return table.concat(out, "\n")
