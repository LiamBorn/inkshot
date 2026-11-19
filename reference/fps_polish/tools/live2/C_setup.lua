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
while (RS:GetAttribute("MatchPhase") ~= "Playing" or lp:GetAttribute("Deployed") ~= true) and os.clock() - t0 < 30 do task.wait(0.3) end
table.insert(out, string.format("phase %s deployed %s after %.1fs", tostring(RS:GetAttribute("MatchPhase")), tostring(lp:GetAttribute("Deployed")), os.clock() - t0))
if RS:GetAttribute("BotsFrozen") ~= true then admin("freezebots on") end
admin("pausetimer on")
admin("god me on")
admin("infink me on")
local attrs = {}
for k, v in lp:GetAttributes() do if string.find(k, "Admin") then table.insert(attrs, k .. "=" .. tostring(v)) end end
table.insert(out, "BotsFrozen=" .. tostring(RS:GetAttribute("BotsFrozen")) .. " MatchClockPaused=" .. tostring(RS:GetAttribute("MatchClockPaused")) .. " | " .. table.concat(attrs, ","))
cb:Invoke("SettingsController", "Set", "MatchView", "First")
local t1 = os.clock()
repeat task.wait(0.2) until (dbg().FirstPerson or 0) > 0.95 or os.clock() - t1 > 6
task.wait(0.8)
local s = dbg()
local rig = rigNow()
table.insert(out, string.format("FirstPerson=%.2f FOV=%.1f EyeHeight=%s rig=%s weapon=%s", s.FirstPerson or -1, s.FieldOfView or -1, tostring(s.EyeHeight), tostring(rig and rig.Name), tostring(wb:Invoke("State").WeaponId)))
-- the driver: FppLive = stand | circle | swim | manual | stop ; FppFire = hold the trigger
mb:Invoke("Clear")
local gen = (lp:GetAttribute("FppGen") or 0) + 1
lp:SetAttribute("FppGen", gen)
lp:SetAttribute("FppLive", "stand")
lp:SetAttribute("FppFire", false)
task.spawn(function()
	local d0 = os.clock()
	local firing = false
	while lp:GetAttribute("FppGen") == gen and lp:GetAttribute("FppLive") ~= "stop" do
		local mode = lp:GetAttribute("FppLive")
		local a = (os.clock() - d0) * 3.6
		if mode == "circle" then
			mb:Invoke("Override", { Move = Vector3.new(math.cos(a), 0, math.sin(a)), Squid = false })
		elseif mode == "swim" then
			mb:Invoke("Override", { Move = Vector3.new(math.cos(a), 0, math.sin(a)), Squid = true })
		elseif mode == "stand" then
			mb:Invoke("Override", { Move = false, Squid = false })
		end
		local want = lp:GetAttribute("FppFire") == true
		if want ~= firing then firing = want wb:Invoke("Trigger", want) end
		task.wait(0.05)
	end
	pcall(function() wb:Invoke("Trigger", false) end)
	pcall(function() mb:Invoke("Clear") end)
	lp:SetAttribute("FppLive", "stopped")
end)
local n, tf = 0, os.clock()
while os.clock() - tf < 1 do RunService.RenderStepped:Wait() n += 1 end
table.insert(out, "fps " .. n)
return table.concat(out, "\n")
