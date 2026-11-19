--!strict
--[[
	SquidRig — the small squid form: bones and parts (data only).

	Owner: Chat 18. Form space as in RigContract (origin at the ground contact point, +Y up, -Z
	forward). At rest the squid stands upright: arrow-head fins on top, a tall mantle with the eye
	mask on its front, six short tentacles underneath. ~2.35 studs tall (gameplay squid 2.2,
	INKWAVE visual squid about 2.4). Swimming, air arcs and wall climbing re-orient the whole form
	around the mantle centre (`CenterHeight`), so "up" in squid space is the mantle axis.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)
local RigContract = require(script.Parent.RigContract)

type RigSpec = RigContract.RigSpec
type BoneSpec = RigContract.BoneSpec
type PartSpec = RigContract.PartSpec

local HALF_PI = math.pi / 2
local TENTACLES = 6
local RING_RADIUS = 0.3
local RING_DROP = -0.5 -- below the mantle centre
local OUTWARD_TILT = 0.38 -- radians

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

-- stylua: ignore
local bones: { BoneSpec } = {
	{ Name = "Root", Offset = CFrame.identity },
	{ Name = "Body", Parent = "Root", Offset = at(0, 1.12, 0) },
	{ Name = "Fin", Parent = "Body", Offset = at(0, 0.62, 0) },
}

-- stylua: ignore
local parts: { PartSpec } = {
	{ Name = "Mantle", Bone = "Body", Shape = "Ellipsoid", Size = v(1.04, 1.5, 0.96), Offset = at(0, 0.1, 0), Color = "Ink", Reflectance = 0.06 },
	-- Arrow-head: two wedges back to back; each wedge's right angle sits on the centre line.
	{ Name = "FinL", Bone = "Fin", Shape = "Wedge", Size = v(0.3, 0.74, 0.64), Offset = at(-0.32, 0.37, 0.02) * CFrame.Angles(0, HALF_PI, 0), Color = "Ink", Reflectance = 0.06 },
	{ Name = "FinR", Bone = "Fin", Shape = "Wedge", Size = v(0.3, 0.74, 0.64), Offset = at(0.32, 0.37, 0.02) * CFrame.Angles(0, -HALF_PI, 0), Color = "Ink", Reflectance = 0.06 },
	{ Name = "Mask", Bone = "Body", Shape = "Ellipsoid", Size = v(0.9, 0.36, 0.8), Offset = at(0, -0.06, -0.2), Color = "Dark", Eyes = true },
	{ Name = "EyeL", Bone = "Body", Shape = "Ellipsoid", Size = v(0.32, 0.4, 0.14), Offset = at(-0.21, -0.04, -0.55), Color = "EyeWhite", Eyes = true, Shadow = false },
	{ Name = "EyeR", Bone = "Body", Shape = "Ellipsoid", Size = v(0.32, 0.4, 0.14), Offset = at(0.21, -0.04, -0.55), Color = "EyeWhite", Eyes = true, Shadow = false },
	{ Name = "PupilL", Bone = "Body", Shape = "Ellipsoid", Size = v(0.16, 0.24, 0.06), Offset = at(-0.2, -0.06, -0.62), Color = "Pupil", Eyes = true, Detail = true, Shadow = false },
	{ Name = "PupilR", Bone = "Body", Shape = "Ellipsoid", Size = v(0.16, 0.24, 0.06), Offset = at(0.2, -0.06, -0.62), Color = "Pupil", Eyes = true, Detail = true, Shadow = false },
}

-- Six tentacles around the bottom of the mantle, tilted outward, front ones slightly shorter.
local tentacleNames: { string } = {}
for index = 1, TENTACLES do
	local angle = (index - 0.5) / TENTACLES * 2 * math.pi
	local outward = Vector3.new(math.sin(angle), 0, math.cos(angle))
	local tiltAxis = Vector3.new(outward.Z, 0, -outward.X)
	local name = "Tentacle" .. index
	table.insert(tentacleNames, name)
	table.insert(bones, {
		Name = name,
		Parent = "Body",
		Offset = CFrame.new(outward * RING_RADIUS + Vector3.new(0, RING_DROP, 0)) * CFrame.fromAxisAngle(tiltAxis, -OUTWARD_TILT),
	})
	table.insert(parts, {
		Name = name,
		Bone = name,
		Shape = "Ellipsoid",
		Size = v(0.22, 0.7, 0.22),
		Offset = at(0, -0.3, 0),
		Color = "InkDark",
		Reflectance = 0.06,
	})
end

local SPEC: RigSpec = {
	Form = "Squid",
	Bones = bones,
	Parts = parts,
	-- stylua: ignore
	Attachments = {
		{ Name = RigContract.Attachments.SquidBody, Bone = "Body", Part = "Mantle", Offset = CFrame.identity },
		{ Name = RigContract.Attachments.SquidTop, Bone = "Fin", Part = "FinR", Offset = at(0, 0.74, 0) },
	},
}

local boneIndex: { [string]: number } = {}
for index, bone in SPEC.Bones do
	boneIndex[bone.Name] = index
end

local SquidRig = {
	Spec = SPEC,
	BoneIndex = boneIndex,
	BoneCount = #SPEC.Bones,
	TentacleNames = tentacleNames,
	TentacleCount = TENTACLES,
	CenterHeight = 1.12, -- mantle centre above the origin; re-orientation pivot
	BodyDepth = 0.96, -- mantle thickness front-to-back (wall inset)
	VisualHeight = 2.48,
}

return Immutable.deepFreeze(SquidRig)
