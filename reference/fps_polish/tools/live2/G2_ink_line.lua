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
lp:SetAttribute("FppLive", "manual")
task.wait(0.15)
mb:Invoke("Override", { Move = false, Squid = false })
task.wait(0.5)
-- the freest flat direction from here
local origin = cam.CFrame.Position
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local ignore = { cam }
if lp.Character then table.insert(ignore, lp.Character) end
local vis = workspace:FindFirstChild("CharacterVisuals")
if vis then table.insert(ignore, vis) end
params.FilterDescendantsInstances = ignore
local best, bestDist = Vector3.new(1, 0, 0), 0
for i = 0, 23 do
	local a = i / 24 * math.pi * 2
	local d = Vector3.new(math.cos(a), 0, math.sin(a))
	local hit = workspace:Raycast(origin - Vector3.new(0, 1.5, 0), d * 90, params)
	local dist = hit and hit.Distance or 90
	if dist > bestDist then best, bestDist = d, dist end
end
-- straight down, tap while running along it: one splat every ~8 studs
local pitch0 = dbg().Pitch or 0
cb:Invoke("CameraController", "AddLook", 0, -1.5 - pitch0)
task.wait(0.2)
local pitchDown = dbg().Pitch or 0
local runT = math.clamp((bestDist - 8) / 26.4, 0.6, 1.5)
mb:Invoke("Override", { Move = best })
local t0 = os.clock()
local taps = 0
while os.clock() - t0 < runT do
	wb:Invoke("Trigger", true) task.wait(0.05) wb:Invoke("Trigger", false) task.wait(0.27)
	taps += 1
end
mb:Invoke("Override", { Move = false })
task.wait(0.4)
cb:Invoke("CameraController", "AddLook", 0, pitch0 - (dbg().Pitch or 0))
table.insert(out, string.format("%s: free run %.0f studs, ran %.2fs, %d taps, pitch %.2f", tostring(wb:Invoke("State").WeaponId), bestDist, runT, taps, pitchDown))
-- swim back and forth over the line
local timeline, series = {}, {}
local profFlips, stateFlips, lastProfile, lastPred = 0, 0, nil, nil
local minH, maxH, maxStep, lastH = math.huge, -math.huge, 0, nil
local frames, sub, squ = 0, 0, 0
local fovMin, fovMax = math.huge, -math.huge
local t1 = os.clock()
for leg = 1, 4 do
	mb:Invoke("Override", { Move = if leg % 2 == 1 then -best else best, Squid = true })
	local l0 = os.clock()
	while os.clock() - l0 < (if leg == 1 then 1.7 else 1.5) do
		RunService.RenderStepped:Wait()
		local now = os.clock() - t1
		local s = dbg()
		local m = mb:Invoke("State")
		local h = s.EyeHeight
		frames += 1
		if lastPred ~= nil and m.Predicted ~= lastPred then stateFlips += 1 end
		lastPred = m.Predicted
		if s.Profile ~= lastProfile then
			if lastProfile ~= nil then profFlips += 1 end
			if #timeline < 70 then table.insert(timeline, string.format("%.3f%s", now, string.sub(tostring(s.Profile), 1, 2))) end
		end
		lastProfile = s.Profile
		if s.Profile == "Submerged" then sub += 1 elseif s.Profile == "Squid" then squ += 1 end
		if type(h) == "number" and now > 0.7 then
			minH = math.min(minH, h) maxH = math.max(maxH, h)
			if lastH then maxStep = math.max(maxStep, math.abs(h - lastH)) end
			fovMin = math.min(fovMin, s.FieldOfView or 0) fovMax = math.max(fovMax, s.FieldOfView or 0)
		end
		lastH = h
		if frames % 12 == 0 and #series < 34 then table.insert(series, string.format("%.1f:%s/%.2f", now, string.sub(tostring(m.Predicted), 6, 9), h or -1)) end
	end
end
mb:Invoke("Override", { Move = false, Squid = false })
table.insert(out, string.format("%d frames in %.1fs: camera profile changes %d, movement state changes %d (Submerged %d, Squid %d frames) | eye after 0.7s %.3f .. %.3f, biggest frame step %.4f | fov %.1f .. %.1f", frames, os.clock() - t1, profFlips, stateFlips, sub, squ, minH, maxH, maxStep, fovMin, fovMax))
table.insert(out, "profile timeline: " .. table.concat(timeline, " "))
table.insert(out, table.concat(series, " "))
return table.concat(out, "\n")
