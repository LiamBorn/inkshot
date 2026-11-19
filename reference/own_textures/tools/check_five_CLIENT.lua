--!strict
-- own-textures, 11-14 lead check: do the five own images load and draw in a Play CLIENT?
-- Puts five still emitters (one per image) in a row in front of the camera, tinted magenta so they show on any
-- background, preloads them, and returns each id's preload status. Run in the Client DM during Play; P9 removes them.
local CP = game:GetService("ContentProvider")
local ids = {
	{ "swirl", "rbxassetid://95788227612519" },
	{ "speck", "rbxassetid://137879478941844" },
	{ "drop", "rbxassetid://105343743930105" },
	{ "splat", "rbxassetid://96352458267527" },
	{ "spark", "rbxassetid://108642319283615" },
}
local cam = workspace.CurrentCamera
local old = workspace:FindFirstChild("LeadTexCheck")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "LeadTexCheck"
folder.Archivable = false
folder.Parent = workspace
local emitters = {}
for i, pair in ids do
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = cam.CFrame * CFrame.new((i - 3) * 4.2, 0, -16)
	p.Name = pair[1]
	p.Parent = folder
	local e = Instance.new("ParticleEmitter")
	e.Name = pair[1]
	e.Texture = pair[2]
	e.Rate = 0
	e.Lifetime = NumberRange.new(600)
	e.Speed = NumberRange.new(0)
	e.Size = NumberSequence.new(3.4)
	e.Color = ColorSequence.new(Color3.fromRGB(255, 40, 200))
	e.LightEmission = 0
	e.Rotation = NumberRange.new(0)
	e.Orientation = Enum.ParticleOrientation.FacingCamera
	e.Parent = p
	e:Emit(1)
	table.insert(emitters, e)
end
local status = {}
CP:PreloadAsync(emitters, function(id, s)
	status[id] = s.Name
end)
local out = {}
for _, pair in ids do
	table.insert(out, pair[1] .. "=" .. tostring(status[pair[2]]))
end
local cfg = game:GetService("ReplicatedStorage").Shared.Config.ShotVfxConfig
return table.concat(out, ", ") .. " | OwnTextures attr in client = " .. tostring(cfg:GetAttribute("OwnTextures"))
