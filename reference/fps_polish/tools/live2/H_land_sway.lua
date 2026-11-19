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
lp:SetAttribute("FppLive", "stand")
task.wait(0.6)
local rig = rigNow()
local base = relRig(rig)
-- a jump: the gun's dip on landing
mb:Invoke("Jump", 1)
local t0 = os.clock()
local minY, maxY = math.huge, -math.huge
local airFrames, n = 0, 0
local series = {}
while os.clock() - t0 < 1.6 do
	RunService.RenderStepped:Wait()
	local pos = relRig(rig)
	local m = mb:Invoke("State")
	if m.Grounded == false then airFrames += 1 end
	minY = math.min(minY, pos.Y - base.Y) maxY = math.max(maxY, pos.Y - base.Y)
	n += 1
	if n % 6 == 0 then table.insert(series, string.format("%.2f:%+.3f%s", os.clock() - t0, pos.Y - base.Y, m.Grounded == false and "a" or "")) end
end
table.insert(out, string.format("jump: %d frames in the air of %d | gun's height against the hip hold %.3f .. %+.3f studs", airFrames, n, minY, maxY))
table.insert(out, table.concat(series, " "))
-- a fast turn: how far the gun trails
local _, _, ry0 = relRig(rig)
local yaw0 = dbg().Yaw
for _ = 1, 6 do cb:Invoke("CameraController", "AddLook", 0.12, 0) RunService.RenderStepped:Wait() end
local trail, tHome = 0, nil
local t1 = os.clock()
local tr = {}
while os.clock() - t1 < 0.8 do
	RunService.RenderStepped:Wait()
	local _, _, ry = relRig(rig)
	if math.abs(ry - ry0) > math.abs(trail) then trail = ry - ry0 end
	if tHome == nil and os.clock() - t1 > 0.05 and math.abs(ry - ry0) < 0.2 then tHome = os.clock() - t1 end
	if #tr < 16 then table.insert(tr, string.format("%.1f", ry - ry0)) end
end
table.insert(out, string.format("turn of %.2f rad in 6 frames: the gun trails by at most %.1f deg, home %.2fs after | %s", (dbg().Yaw or 0) - (yaw0 or 0), trail, tHome or -1, table.concat(tr, " ")))
return table.concat(out, "\n")
