-- own-textures playtest: Client, once deployed. Pauses the clock, god mode, and finds the two team inks of this
-- match (any Color3 attribute on ReplicatedStorage / the combatant records), else the default palette.
local lp = game.Players.LocalPlayer
local C = lp.PlayerScripts.Client.Controllers
local RS = game:GetService("ReplicatedStorage")
local function bridge(name) local m = C:FindFirstChild(name) return m and m:FindFirstChild("DevBridge") end
local ab = bridge("AdminController")
local function admin(text) ab:Invoke("Open") task.wait(0.15) ab:Invoke("Type", text) task.wait(0.15) ab:Invoke("Run") task.wait(0.45) pcall(function() ab:Invoke("Close") end) end
local t0 = os.clock()
while (RS:GetAttribute("MatchPhase") ~= "Playing" or lp:GetAttribute("Deployed") ~= true) and os.clock() - t0 < 20 do task.wait(0.3) end
task.wait(1.5)
if RS:GetAttribute("BotsFrozen") ~= true then admin("freezebots on") end
admin("pausetimer on")
admin("god me on")
local out = { string.format("phase %s deployed %s after %.1fs | BotsFrozen=%s MatchClockPaused=%s", tostring(RS:GetAttribute("MatchPhase")), tostring(lp:GetAttribute("Deployed")), os.clock() - t0, tostring(RS:GetAttribute("BotsFrozen")), tostring(RS:GetAttribute("MatchClockPaused"))) }
local colors = {}
for k, v in RS:GetAttributes() do
	if typeof(v) == "Color3" or (type(v) == "string" and string.find(string.lower(k), "palette")) then
		table.insert(colors, k .. "=" .. (if typeof(v) == "Color3" then v:ToHex() else v))
	end
end
local comb = RS:FindFirstChild("Combatants")
local teams = {}
if comb then
	for _, rec in comb:GetChildren() do
		local tid = rec:GetAttribute("TeamId")
		for k, v in rec:GetAttributes() do
			if typeof(v) == "Color3" then
				teams[tostring(tid)] = k .. "=" .. v:ToHex()
			end
		end
	end
end
for tid, c in teams do table.insert(colors, "team" .. tid .. " " .. c) end
table.insert(out, "colours: " .. table.concat(colors, ", "))
local cam = workspace.CurrentCamera
table.insert(out, string.format("camera %s look %s fov %.0f viewport %s", tostring(cam.CFrame.Position), tostring(cam.CFrame.LookVector), cam.FieldOfView, tostring(cam.ViewportSize)))
local n = 0
local c0 = os.clock()
local conn = game:GetService("RunService").RenderStepped:Connect(function() n += 1 end)
task.wait(1)
conn:Disconnect()
table.insert(out, string.format("RenderStepped %d/s", n))
return table.concat(out, "\n")
