--!strict
--[[
	KidRig — the kid ANIMATION skeleton (data only).

	Owner: Chat 18 (skeleton), Chat 18B (avatars). The kid form is the combatant's own Roblox avatar
	(Shared/Characters/AvatarRig retargets this skeleton onto its R15 joints); the old chibi squidkid
	geometry is gone, so the spec has bones only. KidPoser writes the procedural animation layers into
	these bones; units are "kid studs" in form space (RigContract: origin at the feet, +Y up, -Z
	forward) and the lengths below are the reference proportions the layers were tuned on.
	Limbs hang along -Y at rest; the posers rotate bones (pitch about X, yaw about Y, roll about Z).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)
local RigContract = require(script.Parent.RigContract)

type RigSpec = RigContract.RigSpec

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

local SPEC: RigSpec = {
	Form = "Kid",
	-- stylua: ignore
	Bones = {
		{ Name = "Root", Offset = CFrame.identity },
		{ Name = "Pelvis", Parent = "Root", Offset = at(0, 1.95, 0) },
		{ Name = "Chest", Parent = "Pelvis", Offset = at(0, 0.62, 0) },
		{ Name = "Neck", Parent = "Chest", Offset = at(0, 0.9, 0) },
		{ Name = "Head", Parent = "Neck", Offset = at(0, 1.0, 0) },
		{ Name = "ShoulderL", Parent = "Chest", Offset = at(-0.76, 0.5, 0) },
		{ Name = "ShoulderR", Parent = "Chest", Offset = at(0.76, 0.5, 0) },
		{ Name = "ElbowL", Parent = "ShoulderL", Offset = at(0, -0.58, 0) },
		{ Name = "ElbowR", Parent = "ShoulderR", Offset = at(0, -0.58, 0) },
		{ Name = "HandL", Parent = "ElbowL", Offset = at(0, -0.5, 0) },
		{ Name = "HandR", Parent = "ElbowR", Offset = at(0, -0.5, 0) },
		{ Name = "HipL", Parent = "Pelvis", Offset = at(-0.34, -0.15, 0) },
		{ Name = "HipR", Parent = "Pelvis", Offset = at(0.34, -0.15, 0) },
		{ Name = "KneeL", Parent = "HipL", Offset = at(0, -0.76, 0) },
		{ Name = "KneeR", Parent = "HipR", Offset = at(0, -0.76, 0) },
		{ Name = "AnkleL", Parent = "KneeL", Offset = at(0, -0.74, 0) },
		{ Name = "AnkleR", Parent = "KneeR", Offset = at(0, -0.74, 0) },
	},
	Parts = {},
	Attachments = {},
}

-- Bone name -> index in SPEC.Bones (the posers address channels by index).
local boneIndex: { [string]: number } = {}
for index, bone in SPEC.Bones do
	boneIndex[bone.Name] = index
end

local KidRig = {
	Spec = SPEC,
	BoneIndex = boneIndex,
	BoneCount = #SPEC.Bones,
	-- Lengths the posers need for planted-foot crouches (kid studs).
	ThighLength = 0.76,
	ShinLength = 0.74,
	HipHeight = 1.8, -- hip joints above the feet at rest
	-- Default height of the body centre used as the pivot of the dodge-roll tumble (the puppet sets
	-- the avatar's own value).
	RollPivotHeight = 1.5,
	-- Reference height of the skeleton (kid studs), used to convert body-relative amounts.
	VisualHeight = 5.55,
}

return Immutable.deepFreeze(KidRig)
