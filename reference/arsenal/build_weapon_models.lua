-- Rebuilds ReplicatedStorage.WeaponModels from Workspace.Ivory_Arsenal_Library (Edit mode, execute_luau).
-- Each model: PrimaryPart "Grip" (invisible, at the palm, CFrame identity), -Z = barrel forward, +Y = top,
-- Grip.Muzzle attachment at the barrel tip, the library's two MeshParts renamed "Ivory" / "Dark".
-- Grip / muzzle points were measured from side-on screenshots of the library (fractions of the bounding
-- box: GripX from the muzzle end, GripY / MuzzleY from the top). The library has barrels along +X.
-- Refuses to run when the folder exists (delete it first to rebuild).

local RS = game:GetService("ReplicatedStorage")
local lib = workspace.Ivory_Arsenal_Library
if RS:FindFirstChild("WeaponModels") then
	return "exists already"
end
local folder = Instance.new("Folder")
folder.Name = "WeaponModels"
local SPECS = {
	{ Id = "InkAK", From = "InkAK", Length = 2.7, GripX = 0.771, GripY = 0.674, MuzzleY = 0.286 },
	{ Id = "InkPistol", From = "InkPistol", Length = 1.9, GripX = 0.848, GripY = 0.693, MuzzleY = 0.348 },
	{ Id = "InkBurstRifle", From = "InkBurstRifle", Length = 2.5, GripX = 0.740, GripY = 0.646, MuzzleY = 0.397 },
	{ Id = "InkShotgun", From = "InkShotgun", Length = 2.5, GripX = 0.769, GripY = 0.769, MuzzleY = 0.423 },
	{ Id = "InkSniper", From = "InkSniper", Length = 3.4, GripX = 0.775, GripY = 0.754, MuzzleY = 0.357 },
	{ Id = "InkRPG", From = "InkRPG", Length = 3.3, GripX = 0.733, GripY = 0.714, MuzzleY = 0.35 },
	{ Id = "InkGrenade", From = "InkGrenade", Height = 1.7 },
}
local TURN = CFrame.Angles(0, math.pi / 2, 0) -- library +X (barrel) -> weapon -Z
for _, spec in ipairs(SPECS) do
	local source = lib[spec.From]
	local center, size = source:GetBoundingBox()
	local scale, grip, muzzle, turn
	if spec.Height then
		scale = spec.Height / size.Y
		grip, muzzle, turn = Vector3.zero, Vector3.zero, CFrame.identity
	else
		scale = spec.Length / size.X
		grip = Vector3.new(size.X / 2 - spec.GripX * size.X, size.Y / 2 - spec.GripY * size.Y, 0)
		muzzle = Vector3.new(size.X / 2, size.Y / 2 - spec.MuzzleY * size.Y, 0)
		turn = TURN
	end
	local model = Instance.new("Model")
	model.Name = spec.Id
	local gripPart = Instance.new("Part")
	gripPart.Name = "Grip"
	gripPart.Size = Vector3.one * 0.2
	gripPart.Transparency = 1
	gripPart.Anchored = true
	gripPart.CanCollide = false
	gripPart.CanQuery = false
	gripPart.CanTouch = false
	gripPart.CastShadow = false
	gripPart.Massless = true
	gripPart.CFrame = CFrame.identity
	gripPart.Parent = model
	model.PrimaryPart = gripPart
	local muzzleAttachment = Instance.new("Attachment")
	muzzleAttachment.Name = "Muzzle"
	muzzleAttachment.CFrame = CFrame.new(turn:VectorToWorldSpace((muzzle - grip) * scale))
	muzzleAttachment.Parent = gripPart
	for _, part in ipairs(source:GetChildren()) do
		if part:IsA("MeshPart") then
			local copy = part:Clone()
			for _, child in ipairs(copy:GetChildren()) do
				if not child:IsA("SurfaceAppearance") then
					child:Destroy()
				end
			end
			local localPos = center:PointToObjectSpace(part.Position)
			copy.Size = part.Size * scale
			copy.CFrame = CFrame.new(turn:VectorToWorldSpace((localPos - grip) * scale)) * turn * (center.Rotation:Inverse() * part.CFrame.Rotation)
			copy.Anchored = true
			copy.CanCollide = false
			copy.CanQuery = false
			copy.CanTouch = false
			copy.Massless = true
			copy.CastShadow = true
			copy.Name = if part.Name:find("Dark") then "Dark" else "Ivory"
			copy.Parent = model
		end
	end
	model:SetAttribute("Scale", scale)
	model:SetAttribute("Source", "Workspace.Ivory_Arsenal_Library." .. spec.From)
	model.Parent = folder
end
folder.Parent = RS
return "built"
