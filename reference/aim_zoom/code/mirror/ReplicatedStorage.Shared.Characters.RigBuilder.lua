--!strict
--[[
	RigBuilder — turns a RigSpec (KidRig / SquidRig) into Instances, and keeps the index tables
	RigSolver needs for cheap per-frame posing.

	Owner: Chat 18. Used by CharacterVisualController (client puppets, built once and pooled) and by
	DevTools builders (ServerStorage.Characters reference models). Every part is anchored,
	massless, non-colliding, non-queryable and non-touchable: puppets can never affect gameplay,
	raycasts or Touched events. Every part carries a SpecialMesh so squash/stretch only writes
	SpecialMesh.Scale (render-only) instead of resizing parts.
]]

local RigContract = require(script.Parent.RigContract)

type RigSpec = RigContract.RigSpec
type PartSpec = RigContract.PartSpec
type ColorRole = RigContract.ColorRole

export type Palette = { [ColorRole]: Color3 }

export type BuiltRig = {
	Spec: RigSpec,
	Model: Model,
	Parts: { BasePart }, -- index-aligned with Spec.Parts
	Meshes: { SpecialMesh },
	PartRoles: { ColorRole },
	PartBone: { number }, -- bone index of each part
	PartOffset: { CFrame }, -- part transform relative to its bone (includes cylinder axis fixes)
	PartIndex: { [string]: number },
	BoneIndex: { [string]: number },
	BoneParent: { number }, -- 0 = form origin
	BoneRest: { CFrame },
	BaseTransparency: { number },
	DetailParts: { number }, -- indices of Detail parts
	EyeParts: { number }, -- indices of Eyes parts
	Attachments: { [string]: Attachment },
}

local RigBuilder = {}

local HALF_PI = math.pi / 2
local CYLINDER_Y = CFrame.Angles(0, 0, HALF_PI) -- SpecialMesh cylinders run along the part's X axis
local CYLINDER_Z = CFrame.Angles(0, HALF_PI, 0)

local MESH_TYPE: { [string]: Enum.MeshType } = {
	Ellipsoid = Enum.MeshType.Sphere,
	Box = Enum.MeshType.Brick,
	Wedge = Enum.MeshType.Wedge,
	CylinderY = Enum.MeshType.Cylinder,
	CylinderZ = Enum.MeshType.Cylinder,
}

-- Physical part size and the extra rotation that points a cylinder mesh along the spec's axis.
local function partGeometry(spec: PartSpec): (Vector3, CFrame)
	local size = spec.Size
	if spec.Shape == "CylinderY" then
		return Vector3.new(size.Y, size.X, size.Z), spec.Offset * CYLINDER_Y
	elseif spec.Shape == "CylinderZ" then
		return Vector3.new(size.Z, size.X, size.Y), spec.Offset * CYLINDER_Z
	end
	return size, spec.Offset
end

-- Validates a spec (names unique, parents before children, parts/attachments on known bones).
function RigBuilder.validate(spec: RigSpec): (boolean, string?)
	local bones: { [string]: boolean } = {}
	for index, bone in spec.Bones do
		if bones[bone.Name] then
			return false, string.format("duplicate bone %q", bone.Name)
		end
		if bone.Parent ~= nil and not bones[bone.Parent] then
			return false, string.format("bone %d %q: parent %q must be listed before it", index, bone.Name, bone.Parent)
		end
		bones[bone.Name] = true
	end
	local parts: { [string]: boolean } = {}
	for _, part in spec.Parts do
		if parts[part.Name] then
			return false, string.format("duplicate part %q", part.Name)
		end
		if not bones[part.Bone] then
			return false, string.format("part %q uses unknown bone %q", part.Name, part.Bone)
		end
		if MESH_TYPE[part.Shape] == nil then
			return false, string.format("part %q has unknown shape %q", part.Name, part.Shape)
		end
		if part.Size.X <= 0 or part.Size.Y <= 0 or part.Size.Z <= 0 then
			return false, string.format("part %q has a non-positive size", part.Name)
		end
		parts[part.Name] = true
	end
	for _, attachment in spec.Attachments do
		if not bones[attachment.Bone] then
			return false, string.format("attachment %q uses unknown bone %q", attachment.Name, attachment.Bone)
		end
		if not parts[attachment.Part] then
			return false, string.format("attachment %q uses unknown part %q", attachment.Name, attachment.Part)
		end
	end
	return true, nil
end

--[[
	Builds the rig's Model (parts at their rest pose relative to `origin`, default identity) and
	returns the index tables. Colours come from `palette` (roles missing from it default to grey).
]]
function RigBuilder.build(spec: RigSpec, palette: Palette, origin: CFrame?): BuiltRig
	local ok, problem = RigBuilder.validate(spec)
	if not ok then
		error("RigBuilder.build: invalid rig spec: " .. tostring(problem), 2)
	end
	local base = origin or CFrame.identity

	local model = Instance.new("Model")
	model.Name = spec.Form

	local boneIndex: { [string]: number } = {}
	local boneParent: { number } = {}
	local boneRest: { CFrame } = {}
	local boneWorld: { CFrame } = {}
	for index, bone in spec.Bones do
		boneIndex[bone.Name] = index
		local parentIndex = if bone.Parent then boneIndex[bone.Parent] else 0
		boneParent[index] = parentIndex
		boneRest[index] = bone.Offset
		local parentWorld = if parentIndex > 0 then boneWorld[parentIndex] else CFrame.identity
		boneWorld[index] = parentWorld * bone.Offset
	end

	local built: BuiltRig = {
		Spec = spec,
		Model = model,
		Parts = {},
		Meshes = {},
		PartRoles = {},
		PartBone = {},
		PartOffset = {},
		PartIndex = {},
		BoneIndex = boneIndex,
		BoneParent = boneParent,
		BoneRest = boneRest,
		BaseTransparency = {},
		DetailParts = {},
		EyeParts = {},
		Attachments = {},
	}

	for index, partSpec in spec.Parts do
		local size, offset = partGeometry(partSpec)
		local bone = boneIndex[partSpec.Bone]
		local part = Instance.new("Part")
		part.Name = partSpec.Name
		part.Size = size
		part.CFrame = base * boneWorld[bone] * offset
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = partSpec.Shadow ~= false
		part.Material = partSpec.Material or Enum.Material.SmoothPlastic
		part.Color = palette[partSpec.Color] or Color3.fromRGB(128, 128, 128)
		part.Transparency = partSpec.Transparency or 0
		part.Reflectance = partSpec.Reflectance or 0
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth

		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = MESH_TYPE[partSpec.Shape]
		mesh.Scale = Vector3.one
		mesh.Parent = part
		part.Parent = model

		built.Parts[index] = part
		built.Meshes[index] = mesh
		built.PartRoles[index] = partSpec.Color
		built.PartBone[index] = bone
		built.PartOffset[index] = offset
		built.PartIndex[partSpec.Name] = index
		built.BaseTransparency[index] = partSpec.Transparency or 0
		if partSpec.Detail then
			table.insert(built.DetailParts, index)
		end
		if partSpec.Eyes then
			table.insert(built.EyeParts, index)
		end
	end

	for _, attachmentSpec in spec.Attachments do
		local partIndex = built.PartIndex[attachmentSpec.Part]
		local bone = boneIndex[attachmentSpec.Bone]
		-- Attachment offset relative to its part: (bone -> part)^-1 * (bone -> attachment), both in
		-- form space, so the spec can express it in the (more readable) bone frame.
		local partForm = boneWorld[built.PartBone[partIndex]] * built.PartOffset[partIndex]
		local attachmentForm = boneWorld[bone] * attachmentSpec.Offset
		local attachment = Instance.new("Attachment")
		attachment.Name = attachmentSpec.Name
		attachment.CFrame = partForm:Inverse() * attachmentForm
		attachment.Parent = built.Parts[partIndex]
		built.Attachments[attachmentSpec.Name] = attachment
	end

	model.PrimaryPart = built.Parts[1]
	return built
end

-- Sets every part of one colour role (used for ink tints and per-combatant clothes/skin).
function RigBuilder.setRoleColor(built: BuiltRig, role: ColorRole, color: Color3)
	for index, partRole in built.PartRoles do
		if partRole == role then
			built.Parts[index].Color = color
		end
	end
end

return table.freeze(RigBuilder)
