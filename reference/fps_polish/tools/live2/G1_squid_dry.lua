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
task.wait(0.6)
local runs = {}
for round = 1, 2 do
	mb:Invoke("Override", { Move = false, Squid = true })
	local t0 = os.clock()
	local low, high, n = math.huge, -math.huge, 0
	local seq, lastP = {}, nil
	local series = {}
	while os.clock() - t0 < 1.6 do
		RunService.RenderStepped:Wait()
		local s = dbg()
		local m = mb:Invoke("State")
		n += 1
		if s.Profile ~= lastP then table.insert(seq, string.format("%.2f %s/%s", os.clock() - t0, tostring(s.Profile), tostring(m.Predicted))) lastP = s.Profile end
		if type(s.EyeHeight) == "number" and (s.Profile == "Squid" or s.Profile == "Submerged") then
			low = math.min(low, s.EyeHeight) high = math.max(high, s.EyeHeight)
		end
		if n % 10 == 0 then table.insert(series, string.format("%.2f:%s", os.clock() - t0, type(s.EyeHeight) == "number" and string.format("%.2f", s.EyeHeight) or "-")) end
	end
	table.insert(runs, string.format("round %d: squid eye %.3f .. %.3f | %s | %s", round, low, high, table.concat(seq, " > "), table.concat(series, " ")))
	mb:Invoke("Override", { Move = false, Squid = false })
	task.wait(0.9)
end
return table.concat(runs, "\n")
