--!strict
--[[
	Mannequin — a plain R15 body built from code (Chat 18B).

	Same part names, joint names and joint conventions as a Roblox R15 avatar (standard blocky
	proportions, feet at the origin, facing -Z, axis-aligned joint frames), so it goes through exactly
	the same AvatarRig / puppet path. Used as the last-resort avatar when Roblox cannot build one
	(AvatarService, CharacterVisualController) and as the deterministic fixture of the avatar specs.
	No assets: parts, a Humanoid and the built-in face texture.
]]

export type Colors = {
	Skin: Color3?,
	Shirt: Color3?,
	Pants: Color3?,
	Shoes: Color3?,
}

type PartDef = { Name: string, Size: Vector3, Center: Vector3, Role: string }
type JointDef = { Name: string, Part0: string, Part1: string, At: Vector3 }

local Mannequin = {}

local FACE_TEXTURE = "rbxasset://textures/face.png"

-- stylua: ignore
local PARTS: { PartDef } = {
	{ Name = "HumanoidRootPart", Size = Vector3.new(2, 2, 1), Center = Vector3.new(0, 3, 0), Role = "Root" },
	{ Name = "LowerTorso", Size = Vector3.new(2, 0.4, 1), Center = Vector3.new(0, 2.2, 0), Role = "Pants" },
	{ Name = "UpperTorso", Size = Vector3.new(2, 1.6, 1), Center = Vector3.new(0, 3.2, 0), Role = "Shirt" },
	{ Name = "Head", Size = Vector3.new(1.2, 1.2, 1.2), Center = Vector3.new(0, 4.6, 0), Role = "Skin" },
	{ Name = "LeftUpperArm", Size = Vector3.new(1, 1.2, 1), Center = Vector3.new(-1.5, 3.4, 0), Role = "Shirt" },
	{ Name = "LeftLowerArm", Size = Vector3.new(1, 1, 1), Center = Vector3.new(-1.5, 2.3, 0), Role = "Skin" },
	{ Name = "LeftHand", Size = Vector3.new(1, 0.4, 1), Center = Vector3.new(-1.5, 1.6, 0), Role = "Skin" },
	{ Name = "RightUpperArm", Size = Vector3.new(1, 1.2, 1), Center = Vector3.new(1.5, 3.4, 0), Role = "Shirt" },
	{ Name = "RightLowerArm", Size = Vector3.new(1, 1, 1), Center = Vector3.new(1.5, 2.3, 0), Role = "Skin" },
	{ Name = "RightHand", Size = Vector3.new(1, 0.4, 1), Center = Vector3.new(1.5, 1.6, 0), Role = "Skin" },
	{ Name = "LeftUpperLeg", Size = Vector3.new(1, 0.95, 1), Center = Vector3.new(-0.5, 1.525, 0), Role = "Pants" },
	{ Name = "LeftLowerLeg", Size = Vector3.new(1, 0.75, 1), Center = Vector3.new(-0.5, 0.675, 0), Role = "Pants" },
	{ Name = "LeftFoot", Size = Vector3.new(1, 0.3, 1.2), Center = Vector3.new(-0.5, 0.15, -0.1), Role = "Shoes" },
	{ Name = "RightUpperLeg", Size = Vector3.new(1, 0.95, 1), Center = Vector3.new(0.5, 1.525, 0), Role = "Pants" },
	{ Name = "RightLowerLeg", Size = Vector3.new(1, 0.75, 1), Center = Vector3.new(0.5, 0.675, 0), Role = "Pants" },
	{ Name = "RightFoot", Size = Vector3.new(1, 0.3, 1.2), Center = Vector3.new(0.5, 0.15, -0.1), Role = "Shoes" },
}

-- Joint positions in model space (the Motor6D lives in Part1, like Roblox's R15 rigs).
-- stylua: ignore
local JOINTS: { JointDef } = {
	{ Name = "Root", Part0 = "HumanoidRootPart", Part1 = "LowerTorso", At = Vector3.new(0, 2.2, 0) },
	{ Name = "Waist", Part0 = "LowerTorso", Part1 = "UpperTorso", At = Vector3.new(0, 2.4, 0) },
	{ Name = "Neck", Part0 = "UpperTorso", Part1 = "Head", At = Vector3.new(0, 4, 0) },
	{ Name = "LeftShoulder", Part0 = "UpperTorso", Part1 = "LeftUpperArm", At = Vector3.new(-1.5, 3.8, 0) },
	{ Name = "LeftElbow", Part0 = "LeftUpperArm", Part1 = "LeftLowerArm", At = Vector3.new(-1.5, 2.8, 0) },
	{ Name = "LeftWrist", Part0 = "LeftLowerArm", Part1 = "LeftHand", At = Vector3.new(-1.5, 1.8, 0) },
	{ Name = "RightShoulder", Part0 = "UpperTorso", Part1 = "RightUpperArm", At = Vector3.new(1.5, 3.8, 0) },
	{ Name = "RightElbow", Part0 = "RightUpperArm", Part1 = "RightLowerArm", At = Vector3.new(1.5, 2.8, 0) },
	{ Name = "RightWrist", Part0 = "RightLowerArm", Part1 = "RightHand", At = Vector3.new(1.5, 1.8, 0) },
	{ Name = "LeftHip", Part0 = "LowerTorso", Part1 = "LeftUpperLeg", At = Vector3.new(-0.5, 2, 0) },
	{ Name = "LeftKnee", Part0 = "LeftUpperLeg", Part1 = "LeftLowerLeg", At = Vector3.new(-0.5, 1.05, 0) },
	{ Name = "LeftAnkle", Part0 = "LeftLowerLeg", Part1 = "LeftFoot", At = Vector3.new(-0.5, 0.3, 0) },
	{ Name = "RightHip", Part0 = "LowerTorso", Part1 = "RightUpperLeg", At = Vector3.new(0.5, 2, 0) },
	{ Name = "RightKnee", Part0 = "RightUpperLeg", Part1 = "RightLowerLeg", At = Vector3.new(0.5, 1.05, 0) },
	{ Name = "RightAnkle", Part0 = "RightLowerLeg", Part1 = "RightFoot", At = Vector3.new(0.5, 0.3, 0) },
}

-- Height of the mannequin's body (feet to the top of the head) before any normalisation.
Mannequin.BodyHeight = 5.2
Mannequin.FeetOffset = 3 -- root centre above the feet

--[[
	Builds the model at `origin` (feet CFrame, default identity) with joints enabled, like a model
	fresh from Players:CreateHumanoidModelFromDescription.
]]
function Mannequin.build(colors: Colors?, origin: CFrame?): Model
	local palette: Colors = colors or {}
	local roleColor: { [string]: Color3 } = {
		Skin = palette.Skin or Color3.fromRGB(234, 184, 146),
		Shirt = palette.Shirt or Color3.fromRGB(245, 245, 245),
		Pants = palette.Pants or Color3.fromRGB(56, 88, 124),
		Shoes = palette.Shoes or Color3.fromRGB(40, 40, 44),
		Root = Color3.fromRGB(163, 162, 165),
	}
	local base = origin or CFrame.identity
	local model = Instance.new("Model")
	model.Name = "Mannequin"
	local byName: { [string]: BasePart } = {}
	for _, def in PARTS do
		local part = Instance.new("Part")
		part.Name = def.Name
		part.Size = def.Size
		part.CFrame = base * CFrame.new(def.Center)
		part.Color = roleColor[def.Role]
		part.Material = Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		if def.Role == "Root" then
			part.Transparency = 1
		end
		part.Parent = model
		byName[def.Name] = part
	end
	for _, def in JOINTS do
		local part0, part1 = byName[def.Part0], byName[def.Part1]
		local motor = Instance.new("Motor6D")
		motor.Name = def.Name
		motor.Part0 = part0
		motor.Part1 = part1
		local joint = base * CFrame.new(def.At)
		motor.C0 = part0.CFrame:ToObjectSpace(joint)
		motor.C1 = part1.CFrame:ToObjectSpace(joint)
		motor.Parent = part1
	end
	local face = Instance.new("Decal")
	face.Name = "face"
	face.Face = Enum.NormalId.Front
	face.Texture = FACE_TEXTURE
	face.Parent = byName.Head
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.Parent = model
	model.PrimaryPart = byName.HumanoidRootPart
	return model
end

return table.freeze(Mannequin)
