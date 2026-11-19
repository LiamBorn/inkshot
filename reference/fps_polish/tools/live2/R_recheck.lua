-- fps_polish live pass 2, re-check of the carry's grace (2026-11-12): Client datamodel, after A_join and B_skip_SERVER.
-- Straight runs on open floor with the AK and the pistol: the root's velocity dips are counted next to the carry's
-- drops (before the fix: one drop per dip). Restores MatchView at the end; then stop Play.
local lp = game.Players.LocalPlayer
local C = lp.PlayerScripts.Client.Controllers
local cam = workspace.CurrentCamera
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local function bridge(name) local m = C:FindFirstChild(name) return m and m:FindFirstChild("DevBridge") end
local cb, mb, wb, ab = bridge("CameraController"), bridge("MovementController"), bridge("WeaponController"), bridge("AdminController")
local function dbg() return cb:Invoke("CameraController", "GetDebugState") end
local function admin(text) ab:Invoke("Open") task.wait(0.15) ab:Invoke("Type", text) task.wait(0.15) ab:Invoke("Run") task.wait(0.45) pcall(function() ab:Invoke("Close") end) end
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
local function ryOf(rig) local p = cam.CFrame:ToObjectSpace(rig:GetPivot()) local _, ry = p:ToOrientation() return math.deg(ry) end
local out = {}
local t0 = os.clock()
while (RS:GetAttribute("MatchPhase") ~= "Playing" or lp:GetAttribute("Deployed") ~= true) and os.clock() - t0 < 25 do task.wait(0.3) end
admin("pausetimer on")
admin("god me on")
cb:Invoke("SettingsController", "Set", "MatchView", "First")
local t1 = os.clock()
repeat task.wait(0.2) until (dbg().FirstPerson or 0) > 0.95 or os.clock() - t1 > 6
task.wait(0.8)
table.insert(out, string.format("phase %s, first person %.2f, BotsFrozen=%s MatchClockPaused=%s AdminGod=%s", tostring(RS:GetAttribute("MatchPhase")), dbg().FirstPerson or -1, tostring(RS:GetAttribute("BotsFrozen")), tostring(RS:GetAttribute("MatchClockPaused")), tostring(lp:GetAttribute("AdminGod"))))
local char = lp.Character
local root = char.PrimaryPart
mb:Invoke("Clear")
local function freeDir()
	local origin = cam.CFrame.Position
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { cam, char }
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
	return best, bestDist
end
local function run(label, secs)
	local rig = rigNow()
	local dir, free = freeDir()
	secs = math.min(secs, math.max(0.9, (free - 6) / 26.4))
	mb:Invoke("Override", { Move = dir })
	local s0 = os.clock()
	local n, dips, drops, was = 0, 0, 0, false
	local dipT, series = {}, {}
	local tIn, low = nil, false
	while os.clock() - s0 < secs do
		RunService.RenderStepped:Wait()
		local now = os.clock() - s0
		local v = root.AssemblyLinearVelocity
		local h = Vector2.new(v.X, v.Z).Magnitude
		local ry = ryOf(rig)
		n += 1
		if now > 0.3 then
			local isLow = h < 11.9
			if isLow and not low then dips += 1 if #dipT < 10 then table.insert(dipT, string.format("%.2f:%.0f", now, h)) end end
			low = isLow
		end
		if tIn == nil and ry > 10 then tIn = now end
		local inCarry = ry > 15
		if was and not inCarry then drops += 1 end
		was = inCarry
		if n % 8 == 0 and #series < 22 then table.insert(series, string.format("%.0f/%.0f", h, ry)) end
	end
	-- the stop: how long until the gun is back at the hip
	mb:Invoke("Override", { Move = false })
	local s1 = os.clock()
	local tUp = nil
	while os.clock() - s1 < 0.9 do
		RunService.RenderStepped:Wait()
		if tUp == nil and ryOf(rig) < 3 then tUp = os.clock() - s1 end
	end
	table.insert(out, string.format("%s %s (%.1fs, free %.0f): into the carry at %s | velocity dips %d (%s) | carry drops %d | up %s after the stop | %s", label, tostring(wb:Invoke("State").WeaponId), secs, free, tIn and string.format("%.2fs", tIn) or "never", dips, table.concat(dipT, " "), drops, tUp and string.format("%.2fs", tUp) or "never", table.concat(series, " ")))
	-- the results so far on an attribute and in the log: the call may outlive the tool's wait
	lp:SetAttribute("FppR", table.concat(out, " || "))
	print("[FPP-R] " .. out[#out])
end
admin("weapon me InkAK changed")
task.wait(1.3)
run("out", 1.8)
run("back", 1.8)
wb:Invoke("Slot", 2)
task.wait(1.2)
run("out", 1.8)
run("back", 1.8)
run("out", 1.8)
-- put the saved view back
mb:Invoke("Clear")
local want = lp:GetAttribute("FppFoundMatchView")
if want ~= "First" and want ~= "Third" then want = "Third" end
cb:Invoke("SettingsController", "Set", "MatchView", want)
task.wait(1.5)
table.insert(out, "MatchView back to " .. tostring(cb:Invoke("SettingsController", "GetValue", "MatchView")))
lp:SetAttribute("FppR", table.concat(out, " || "))
print("[FPP-R] done: " .. out[#out])
return table.concat(out, "\n")
