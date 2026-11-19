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

local function measure(hold, watch, pulse)
	local rig = rigNow()
	local basePos, baseRx = relRig(rig)
	local seq0 = wb:Invoke("State").FireSeq or 0
	local t0 = os.clock()
	local up, down = false, true
	local maxP, maxY, maxF, maxT, maxBack, maxRise = 0, 0, 0, 0, -9, -99
	local sumP, nP, n = 0, 0, 0
	local tRelease, tHome = nil, nil
	local series = {}
	wb:Invoke("Trigger", true)
	while os.clock() - t0 < hold + watch do
		RunService.RenderStepped:Wait()
		local now = os.clock() - t0
		if pulse and not up then
			local want = (now % 0.25) < 0.08
			if want ~= down then down = want wb:Invoke("Trigger", want) end
		end
		if not up and now >= hold then up = true wb:Invoke("Trigger", false) tRelease = now end
		local s = dbg()
		local pos, rx = relRig(rig)
		local rp = math.deg(s.RecoilPitch or 0)
		maxP = math.max(maxP, rp)
		if not up and now > 0.35 then sumP += rp nP += 1 end
		maxY = math.max(maxY, math.abs(math.deg(s.RecoilYaw or 0)))
		maxF = math.max(maxF, s.RecoilFov or 0)
		maxT = math.max(maxT, s.Trauma or 0)
		maxBack = math.max(maxBack, pos.Z - basePos.Z)
		maxRise = math.max(maxRise, rx - baseRx)
		if up and tHome == nil and rp < 0.03 then tHome = now - tRelease end
		n += 1
		if n % 4 == 0 and #series < 36 then table.insert(series, string.format("%.2f:%.2f/%+.2f", now, rp, pos.Z - basePos.Z)) end
	end
	local shots = (wb:Invoke("State").FireSeq or 0) - seq0
	return string.format("shots %d | cam pitch max %.2f (held mean %.2f) yaw %.2f fov +%.2f shake %.2f | gun back %.2f rise %.1f | home %.2fs after release, end %.3f | %d frames", shots, maxP, if nP > 0 then sumP / nP else 0, maxY, maxF, maxT, maxBack, maxRise, tHome or -1, math.deg(dbg().RecoilPitch or 0), n), table.concat(series, " ")
end
local function equip(id)
	local st = wb:Invoke("State")
	if st.WeaponId ~= id then
		admin("weapon me " .. id .. " changed")
		local t0 = os.clock()
		repeat task.wait(0.1) st = wb:Invoke("State") until st.WeaponId == id or os.clock() - t0 > 3
	end
	task.wait(1.0)
	return st.WeaponId == id, st.WeaponId
end

lp:SetAttribute("FppFire", false)
lp:SetAttribute("FppLive", "stand")
task.wait(0.4)
local ok, has = equip("InkAK")
local rig = rigNow()
local hipPos = relRig(rig)
local fov0 = dbg().FieldOfView
wb:Invoke("Zoom", true)
task.wait(0.6)
local zPos, zrx, zry, zrz = relRig(rig)
local st = wb:Invoke("State")
table.insert(out, string.format("%s: zoomed=%s zoom=%.2f | fov %.1f -> %.1f | rig hip (%.2f,%.2f,%.2f) -> sights (%.2f,%.2f,%.2f | %.0f,%.0f,%.0f)", tostring(has), tostring(st.Zoomed), st.Zoom or -1, fov0 or -1, dbg().FieldOfView or -1, hipPos.X, hipPos.Y, hipPos.Z, zPos.X, zPos.Y, zPos.Z, zrx, zry, zrz))
local sum, series = measure(1.0, 0.7, false)
table.insert(out, "in the sights: " .. sum)
table.insert(out, series)
lp:SetAttribute("FppFire", true)
return table.concat(out, "\n")
