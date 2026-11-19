-- Edit-mode visual check (execute_luau): three same-colour Glob bursts emitted in ONE frame at three
-- spots 8 studs apart (white balls mark the spots), frozen 0.25 s later. With the old Particles all
-- three draw at the last spot; with slots each spot gets its own fountain. Then screen_capture with
-- camera (8, 503.5, 22) looking at (8, 499.5, 0). Delete Workspace.ParticleSlotsPreview afterwards
-- (it is not Archivable, so it never saves either way).
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local Particles = F.new():Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController.Particles)

local old = workspace:FindFirstChild("ParticleSlotsPreview")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "ParticleSlotsPreview"
folder.Archivable = false
local floor = Instance.new("Part")
floor.Anchored = true
floor.Size = Vector3.new(60, 1, 30)
floor.CFrame = CFrame.new(8, 497.5, 0)
floor.Color = Color3.fromRGB(40, 44, 52)
floor.Material = Enum.Material.SmoothPlastic
floor.Parent = folder
for i = 0, 2 do
	local ball = Instance.new("Part")
	ball.Anchored = true
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(0.5, 0.5, 0.5)
	ball.Color = Color3.new(1, 1, 1)
	ball.Material = Enum.Material.Neon
	ball.CFrame = CFrame.new(i * 8, 498.25, 0)
	ball.Parent = folder
end
local anchor = Instance.new("Part")
anchor.Name = "Anchor"
anchor.Anchored = true
anchor.CanCollide = false
anchor.Transparency = 1
anchor.Size = Vector3.new(0.2, 0.2, 0.2)
anchor.Parent = folder
folder.Parent = workspace

local particles = Particles.new(anchor, 4)
local ink = Color3.fromRGB(255, 120, 30)
for i = 0, 2 do
	particles:Emit("Glob", Vector3.new(i * 8, 498.5, 0), Vector3.yAxis, ink, 24, { 8, 14 }, 40)
end
local started = os.clock()
while os.clock() - started < 0.25 do
	task.wait()
end
particles:SetTimeScale(0)
local stats = particles:GetStats()
local slots = 0
for _, child in anchor:GetChildren() do
	if child:IsA("Attachment") then
		slots += 1
	end
end
return string.format("attachments %d, stats Slots %s, Emitters %d, Emitted %d", slots, tostring((stats :: any).Slots), stats.Emitters, stats.Emitted)
