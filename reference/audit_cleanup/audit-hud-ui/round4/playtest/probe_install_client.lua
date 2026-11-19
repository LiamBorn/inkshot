-- audit-hud-ui round 4 #63 (Client datamodel, in Play): a temporary non-Archivable LocalScript that times
-- StageMapScreen:Step and its _stepInkShot (the per-frame writes) while the map is open; stats in PlayerGui attribute
-- StageMapProbe; PlayerGui attribute StageMapProbeStop = true restores the module and removes the script.
local player = game:GetService("Players").LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local old = gui:FindFirstChild("AuditStageMapProbe")
if old then
	old:Destroy()
end
gui:SetAttribute("StageMapProbeStop", nil)
gui:SetAttribute("StageMapProbe", nil)
local ls = Instance.new("LocalScript")
ls.Name = "AuditStageMapProbe"
ls.Archivable = false
ls.Source = [==[
local Players = game:GetService("Players")
local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
local mod = require(Players.LocalPlayer.PlayerScripts.Client.Controllers.UIController.MatchHud.Screens.StageMapScreen)
local origStep, origInk = mod.Step, mod._stepInkShot
local s = { Calls = 0, Total = 0, Max = 0, InkCalls = 0, InkTotal = 0, InkMax = 0, Frames = 0 }
mod.Step = function(self, frame)
	local t0 = os.clock()
	origStep(self, frame)
	local dt = os.clock() - t0
	s.Calls += 1
	s.Total += dt
	if dt > s.Max then
		s.Max = dt
	end
end
mod._stepInkShot = function(self, ...)
	local t0 = os.clock()
	origInk(self, ...)
	local dt = os.clock() - t0
	s.InkCalls += 1
	s.InkTotal += dt
	if dt > s.InkMax then
		s.InkMax = dt
	end
end
local conn = game:GetService("RunService").RenderStepped:Connect(function()
	s.Frames += 1
end)
local function text(): string
	return string.format("frames %d | Step calls %d mean %.1f us max %.1f us | _stepInkShot calls %d mean %.1f us max %.1f us",
		s.Frames, s.Calls, if s.Calls > 0 then s.Total / s.Calls * 1e6 else 0, s.Max * 1e6,
		s.InkCalls, if s.InkCalls > 0 then s.InkTotal / s.InkCalls * 1e6 else 0, s.InkMax * 1e6)
end
gui:SetAttribute("StageMapProbe", "installed")
while gui:GetAttribute("StageMapProbeStop") ~= true do
	gui:SetAttribute("StageMapProbe", text())
	task.wait(0.5)
end
conn:Disconnect()
mod.Step, mod._stepInkShot = origStep, origInk
gui:SetAttribute("StageMapProbe", text() .. " (restored)")
script:Destroy()
]==]
ls.Parent = gui
return "probe installed under PlayerGui"
