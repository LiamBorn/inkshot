--!strict
--!native
--[[
	AvatarRig — retargets the kid animation skeleton (KidRig bones posed by KidPoser) onto a Roblox
	R15 avatar (Chat 18B). Everything is read once from the avatar's Motor6Ds (describe) and every
	frame is pure CFrame maths (solve); the puppet then moves the avatar's parts with BulkMoveTo.
	Avatar templates have anchored body parts and DISABLED joints, so each body part is placed
	exactly, in the same frame as the gameplay root; accessories are welded to their body part and
	follow it.

	Joint semantics. KidRig channels (P/Y/R = pitch/yaw/roll applied YXZ, TX/TY/TZ translation) turn a
	bone relative to its parent in axes that are aligned with the character at rest (+X right, +Y up,
	-Z forward). R15 joints are either Motor6Ds (part1 = part0 * C0 * T * C1^-1) or, on rigs built
	with Roblox's joint upgrade, AnimationConstraints between two rig attachments (the same relation
	with C0 = Attachment0.CFrame, C1 = Attachment1.CFrame); both are read the same way. With M the rest
	orientation of the joint frame (part0 rest * C0) in character axes, the transform that applies the
	kid rotation Q in character-aligned axes is T = M^-1 * Q * M, and a translation t becomes M^-1 * t.
	Standard avatars have axis-aligned joint frames (M = I, so T = CFrame(t) * Q); rotated attachments
	of some bundles are handled by the conjugation.

	Proportions. KidPoser works in kid-skeleton studs (KidRig lengths); only the pelvis translates
	(bob, crouch drop, hop, flinch), so translations are scaled by LegScale = avatar leg length / kid
	leg length, which keeps planted-feet crouches planted on legs of any length.

	(2026-10-11, walk anim polish; reference/walk_anim) armChain / reachArm: a two-bone reach on the solved
	pose, so a hand can hold a point whatever the avatar's proportions (the free hand on the held gun:
	Puppet). Angles alone put the left hand two studs off the gun on a wide avatar.

	(2026-11-08, user request; reference/avatar_r6) Also retargets onto R6 bodies (Skeleton.Rig). R6 has one torso and
	one-piece limbs, so each R6 joint folds in the kid bone it has no part for: the torso turns with Pelvis and Chest, an
	arm or leg takes half its elbow or knee (equal segments: the limb then points where the hand or foot is). Rigid legs
	cannot bend, so the pelvis drop of a planted crouch is cancelled (solveR6) and the feet stay on the floor. armChain
	returns a Rigid chain and reachArm just aims it.
]]

local KidRig = require(script.Parent.KidRig)
local RigSolver = require(script.Parent.RigSolver)

type Pose = RigSolver.Pose

export type Joint = {
	Name: string,
	Part0: number, -- index into Skeleton.Parts
	Part1: number,
	C0: CFrame,
	C1Inv: CFrame,
	Bone: number, -- KidRig bone index driving this joint (0 = keeps its rest pose)
	Frame: CFrame, -- M: rest orientation of the joint frame in root axes
	FrameInv: CFrame,
	Aligned: boolean, -- M is the identity
	-- (2026-11-08, R6) a second KidRig bone folded into this joint (0 = none) and its share
	Follow: number,
	FollowWeight: number,
	LiftsPelvis: boolean, -- (R6) the root joint: cancels the drop rigid legs cannot follow
}

export type Skeleton = {
	Parts: { BasePart }, -- [1] = HumanoidRootPart, then parent-first
	PartIndex: { [string]: number },
	Joints: { Joint }, -- parent-first
	Rest: { CFrame }, -- rest CFrame of every part relative to the root
	FeetOffset: number, -- root centre above the lowest point of the body (the soles)
	BodyHeight: number, -- soles to the top of the head (body parts only)
	HipHeight: number, -- hip joints above the soles
	LegLength: number, -- hip -> knee -> ankle
	LegScale: number, -- LegLength / kid leg length (translation scale)
	MissingJoints: { string }, -- mapped joints the avatar does not have
	Rig: "R6" | "R15", -- (2026-11-08)
}

-- (2026-10-11) One arm for reachArm: part indices and the joints in their parts' spaces.
export type ArmChain = {
	Upper: number,
	Lower: number,
	Hand: number,
	Shoulder: Vector3, -- the shoulder joint in the upper arm's space
	Elbow: Vector3, -- the elbow joint in the lower arm's space
	UpperLength: number, -- shoulder -> elbow (studs)
	Rigid: boolean?, -- (2026-11-08, R6) a one-piece arm: Upper = Lower = Hand, Elbow = the hand end in the arm's space
}

export type AccessoryPlacement = {
	Accessory: Accessory,
	Handle: BasePart,
	Part: number, -- body part index the handle is welded to
	Offset: CFrame, -- handle relative to that part
}

local AvatarRig = {}

AvatarRig.RootName = "HumanoidRootPart"

-- R15 Motor6D name -> KidRig bone. The kid skeleton's hair has no counterpart (dropped).
local JOINT_BONES: { [string]: string } = {
	Root = "Pelvis",
	Waist = "Chest",
	Neck = "Head",
	LeftShoulder = "ShoulderL",
	LeftElbow = "ElbowL",
	LeftWrist = "HandL",
	RightShoulder = "ShoulderR",
	RightElbow = "ElbowR",
	RightWrist = "HandR",
	LeftHip = "HipL",
	LeftKnee = "KneeL",
	LeftAnkle = "AnkleL",
	RightHip = "HipR",
	RightKnee = "KneeR",
	RightAnkle = "AnkleR",
}
AvatarRig.JointBones = table.freeze(table.clone(JOINT_BONES))

-- (2026-11-08) R6 Motor6D name -> KidRig bone, and the second bone each one folds in with its share.
local R6_JOINT_BONES: { [string]: string } = {
	RootJoint = "Pelvis",
	Neck = "Head",
	["Left Shoulder"] = "ShoulderL",
	["Right Shoulder"] = "ShoulderR",
	["Left Hip"] = "HipL",
	["Right Hip"] = "HipR",
}
local R6_FOLLOW: { [string]: { Bone: string, Weight: number } } = {
	RootJoint = { Bone = "Chest", Weight = 1 },
	["Left Shoulder"] = { Bone = "ElbowL", Weight = 0.5 },
	["Right Shoulder"] = { Bone = "ElbowR", Weight = 0.5 },
	["Left Hip"] = { Bone = "KneeL", Weight = 0.5 },
	["Right Hip"] = { Bone = "KneeR", Weight = 0.5 },
}
AvatarRig.R6JointBones = table.freeze(table.clone(R6_JOINT_BONES))

-- Body parts every usable R15 avatar has (the puppet refuses anything else and uses a fallback).
AvatarRig.RequiredParts = table.freeze({
	"HumanoidRootPart",
	"LowerTorso",
	"UpperTorso",
	"Head",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
})
-- (2026-11-08) The same for an R6 avatar.
AvatarRig.RequiredPartsR6 = table.freeze({
	"HumanoidRootPart",
	"Torso",
	"Head",
	"Left Arm",
	"Right Arm",
	"Left Leg",
	"Right Leg",
})

local KID_LEG = KidRig.ThighLength + KidRig.ShinLength
local EPSILON = 1e-4

local function isIdentityRotation(cf: CFrame): boolean
	local x, y = cf.XVector, cf.YVector
	return math.abs(x.X - 1) < EPSILON
		and math.abs(x.Y) < EPSILON
		and math.abs(x.Z) < EPSILON
		and math.abs(y.X) < EPSILON
		and math.abs(y.Y - 1) < EPSILON
		and math.abs(y.Z) < EPSILON
end

-- Vertical half-extent and horizontal reach (from the root axis) of a box `size` at `cf` (root space).
function AvatarRig.boxExtents(cf: CFrame, size: Vector3): (number, number, number)
	local hx, hy, hz = size.X * 0.5, size.Y * 0.5, size.Z * 0.5
	local right, up, back = cf.XVector, cf.YVector, cf.ZVector
	local halfY = math.abs(right.Y) * hx + math.abs(up.Y) * hy + math.abs(back.Y) * hz
	local halfX = math.abs(right.X) * hx + math.abs(up.X) * hy + math.abs(back.X) * hz
	local halfZ = math.abs(right.Z) * hx + math.abs(up.Z) * hy + math.abs(back.Z) * hz
	local p = cf.Position
	local reach = math.sqrt((math.abs(p.X) + halfX) ^ 2 + (math.abs(p.Z) + halfZ) ^ 2)
	return p.Y - halfY, p.Y + halfY, reach
end

type RawJoint = { Name: string, Part0: BasePart, Part1: BasePart, C0: CFrame, C1: CFrame }

-- A body joint as (part0, part1, C0, C1): a Motor6D, or an AnimationConstraint between two attachments.
function AvatarRig.readJoint(instance: Instance): RawJoint?
	if instance:IsA("Motor6D") then
		local part0, part1 = instance.Part0, instance.Part1
		if part0 ~= nil and part1 ~= nil and part0 ~= part1 then
			return { Name = instance.Name, Part0 = part0, Part1 = part1, C0 = instance.C0, C1 = instance.C1 }
		end
	elseif instance:IsA("AnimationConstraint") then
		local a0, a1 = instance.Attachment0, instance.Attachment1
		if a0 ~= nil and a1 ~= nil then
			local part0, part1 = a0.Parent, a1.Parent
			if part0 ~= nil and part1 ~= nil and part0 ~= part1 and part0:IsA("BasePart") and part1:IsA("BasePart") then
				return { Name = instance.Name, Part0 = part0, Part1 = part1, C0 = a0.CFrame, C1 = a1.CFrame }
			end
		end
	end
	return nil
end

--[[
	Reads an R15 avatar: body parts reachable from the HumanoidRootPart through its joints (Motor6Ds
	or AnimationConstraints), the joint data and the rest pose (from C0/C1, not from the parts'
	current CFrames), and the measurements the puppet needs. Returns nil and a reason for models that
	are not usable avatars.
]]
function AvatarRig.describe(model: Model): (Skeleton?, string?)
	local root = model:FindFirstChild(AvatarRig.RootName)
	if root == nil or not root:IsA("BasePart") then
		return nil, "no HumanoidRootPart"
	end
	local byPart0: { [BasePart]: { RawJoint } } = {}
	for _, descendant in model:GetDescendants() do
		local raw = AvatarRig.readJoint(descendant)
		if raw ~= nil then
			local list = byPart0[raw.Part0]
			if list == nil then
				list = {}
				byPart0[raw.Part0] = list
			end
			table.insert(list, raw)
		end
	end

	local isR6 = model:FindFirstChild("Torso") ~= nil and model:FindFirstChild("UpperTorso") == nil -- (2026-11-08)
	local jointBones = if isR6 then R6_JOINT_BONES else JOINT_BONES
	local parts: { BasePart } = { root }
	local indexOf: { [BasePart]: number } = { [root] = 1 }
	local partIndex: { [string]: number } = { [root.Name] = 1 }
	local rest: { CFrame } = { CFrame.identity }
	local joints: { Joint } = {}
	local jointAt: { [string]: CFrame? } = {}
	local cursor = 1
	while cursor <= #parts do
		local list = byPart0[parts[cursor]]
		if list then
			table.sort(list, function(a: RawJoint, b: RawJoint): boolean
				return a.Name < b.Name
			end)
			for _, raw in list do
				local part1 = raw.Part1
				if indexOf[part1] == nil and part1:IsDescendantOf(model) then
					table.insert(parts, part1)
					local index = #parts
					indexOf[part1] = index
					if partIndex[part1.Name] == nil then
						partIndex[part1.Name] = index
					end
					local c0, c1 = raw.C0, raw.C1
					local jointFrame = rest[cursor] * c0
					rest[index] = jointFrame * c1:Inverse()
					jointAt[raw.Name] = jointFrame
					local frame = jointFrame.Rotation
					local boneName = jointBones[raw.Name]
					local bone = if boneName then KidRig.BoneIndex[boneName] or 0 else 0
					local followSpec = if isR6 then R6_FOLLOW[raw.Name] else nil
					table.insert(joints, {
						Name = raw.Name,
						Part0 = cursor,
						Part1 = index,
						C0 = c0,
						C1Inv = c1:Inverse(),
						Bone = bone,
						Frame = frame,
						FrameInv = frame:Inverse(),
						Aligned = isIdentityRotation(frame),
						Follow = if followSpec then KidRig.BoneIndex[followSpec.Bone] or 0 else 0,
						FollowWeight = if followSpec then followSpec.Weight else 0,
						LiftsPelvis = isR6 and raw.Name == "RootJoint",
					})
				end
			end
		end
		cursor += 1
	end
	if #parts < 2 then
		return nil, "no Motor6D / AnimationConstraint joints under the HumanoidRootPart"
	end

	local minY, maxY = math.huge, -math.huge
	for index = 2, #parts do
		local low, high = AvatarRig.boxExtents(rest[index], parts[index].Size)
		minY = math.min(minY, low)
		maxY = math.max(maxY, high)
	end
	local feetOffset = -minY
	local bodyHeight = maxY - minY

	local missing: { string } = {}
	for name in jointBones do
		if jointAt[name] == nil then
			table.insert(missing, name)
		end
	end
	table.sort(missing)

	local hipHeight, legLength = 0, 0
	if isR6 then
		local hip = jointAt["Left Hip"] or jointAt["Right Hip"]
		if hip ~= nil then
			hipHeight = hip.Y + feetOffset
			legLength = hipHeight -- one straight part from the hip to the sole
		end
	end
	for _, side in { "Left", "Right" } do
		local hip, knee, ankle = jointAt[side .. "Hip"], jointAt[side .. "Knee"], jointAt[side .. "Ankle"]
		if hip and knee and ankle then
			hipHeight = hip.Y + feetOffset
			legLength = (hip.Position - knee.Position).Magnitude + (knee.Position - ankle.Position).Magnitude
			break
		end
	end
	local legScale = if legLength > 0.05 then legLength / KID_LEG else math.max(bodyHeight, 0.1) / KidRig.VisualHeight

	return {
		Parts = parts,
		PartIndex = partIndex,
		Joints = joints,
		Rest = rest,
		FeetOffset = feetOffset,
		BodyHeight = bodyHeight,
		HipHeight = hipHeight,
		LegLength = legLength,
		LegScale = legScale,
		MissingJoints = missing,
		Rig = if isR6 then "R6" else "R15",
	},
		nil
end

-- Names of RequiredParts the skeleton lacks (empty = a complete R15 avatar).
function AvatarRig.missingParts(skeleton: Skeleton): { string }
	local missing: { string } = {}
	for _, name in if skeleton.Rig == "R6" then AvatarRig.RequiredPartsR6 else AvatarRig.RequiredParts do
		if skeleton.PartIndex[name] == nil then
			table.insert(missing, name)
		end
	end
	return missing
end

--[[
	The joint transform T for one joint from the kid pose (see the header). Exposed for tests; solve()
	inlines the same maths.
]]
function AvatarRig.jointTransform(joint: Joint, pose: Pose, translationScale: number): CFrame
	local bone = joint.Bone
	if bone <= 0 then
		return CFrame.identity
	end
	local transform = CFrame.fromEulerAnglesYXZ(pose.P[bone], pose.Y[bone], pose.R[bone])
	local tx, ty, tz = pose.TX[bone], pose.TY[bone], pose.TZ[bone]
	if tx ~= 0 or ty ~= 0 or tz ~= 0 then
		transform = CFrame.new(tx * translationScale, ty * translationScale, tz * translationScale) * transform
	end
	if not joint.Aligned then
		transform = joint.FrameInv * transform * joint.Frame
	end
	return transform
end

-- (2026-11-08) How much shorter a leg is with its knee bent `knee` radians (kid studs): what a planted crouch drops.
local function legShortening(knee: number): number
	local a, b = KidRig.ThighLength, KidRig.ShinLength
	return (a + b) - math.sqrt(a * a + b * b + 2 * a * b * math.cos(knee))
end

local KNEE_L, KNEE_R = KidRig.BoneIndex.KneeL, KidRig.BoneIndex.KneeR
local ELBOW_R, HAND_R = KidRig.BoneIndex.ElbowR, KidRig.BoneIndex.HandR

-- (2026-11-08) solve() for R6: every joint folds in its second bone; the less bent leg cancels the pelvis drop.
local function solveR6(skeleton: Skeleton, pose: Pose, rootCFrame: CFrame, out: { CFrame })
	out[1] = rootCFrame
	local P, Y, R, TX, TY, TZ = pose.P, pose.Y, pose.R, pose.TX, pose.TY, pose.TZ
	local scale = skeleton.LegScale
	local joints = skeleton.Joints
	for index = 1, #joints do
		local joint = joints[index]
		local bone = joint.Bone
		local parent = out[joint.Part0]
		if bone <= 0 then
			out[joint.Part1] = parent * joint.C0 * joint.C1Inv
			continue
		end
		local transform = CFrame.fromEulerAnglesYXZ(P[bone], Y[bone], R[bone])
		local follow = joint.Follow
		if follow > 0 then
			local w = joint.FollowWeight
			transform = transform * CFrame.fromEulerAnglesYXZ(P[follow] * w, Y[follow] * w, R[follow] * w)
		end
		local tx, ty, tz = TX[bone], TY[bone], TZ[bone]
		if joint.LiftsPelvis then
			ty += math.min(legShortening(P[KNEE_L]), legShortening(P[KNEE_R]))
		end
		if tx ~= 0 or ty ~= 0 or tz ~= 0 then
			transform = CFrame.new(tx * scale, ty * scale, tz * scale) * transform
		end
		out[joint.Part1] = parent * joint.C0 * joint.FrameInv * transform * joint.Frame * joint.C1Inv
	end
end

--[[
	(2026-11-08, R6) The turn an R6 right arm has no parts for: the rest of the elbow and the wrist. Applied to the grip, so
	the held gun points where it would on R15.
]]
function AvatarRig.rigidGripTurn(pose: Pose): CFrame
	local P, Y, R = pose.P, pose.Y, pose.R
	return CFrame.fromEulerAnglesYXZ(P[ELBOW_R] * 0.5, Y[ELBOW_R] * 0.5, R[ELBOW_R] * 0.5)
		* CFrame.fromEulerAnglesYXZ(P[HAND_R], Y[HAND_R], R[HAND_R])
end

--[[
	Forward kinematics: out[i] = world CFrame of skeleton.Parts[i] for the kid `pose`, with the avatar
	root at `rootCFrame`.
]]
function AvatarRig.solve(skeleton: Skeleton, pose: Pose, rootCFrame: CFrame, out: { CFrame })
	if skeleton.Rig == "R6" then
		solveR6(skeleton, pose, rootCFrame, out)
		return
	end
	out[1] = rootCFrame
	local P, Y, R, TX, TY, TZ = pose.P, pose.Y, pose.R, pose.TX, pose.TY, pose.TZ
	local scale = skeleton.LegScale
	local joints = skeleton.Joints
	for index = 1, #joints do
		local joint = joints[index]
		local bone = joint.Bone
		local parent = out[joint.Part0]
		if bone > 0 then
			local p, y, r = P[bone], Y[bone], R[bone]
			local tx, ty, tz = TX[bone], TY[bone], TZ[bone]
			local rotated = p ~= 0 or y ~= 0 or r ~= 0
			local moved = tx ~= 0 or ty ~= 0 or tz ~= 0
			if rotated or moved then
				local transform = if rotated then CFrame.fromEulerAnglesYXZ(p, y, r) else CFrame.identity
				if moved then
					transform = CFrame.new(tx * scale, ty * scale, tz * scale) * transform
				end
				if not joint.Aligned then
					transform = joint.FrameInv * transform * joint.Frame
				end
				out[joint.Part1] = parent * joint.C0 * transform * joint.C1Inv
				continue
			end
		end
		out[joint.Part1] = parent * joint.C0 * joint.C1Inv
	end
end

-- (2026-10-11) The arm chain of one `side` ("Left" / "Right"); nil when its shoulder, elbow or hand is missing.
function AvatarRig.armChain(skeleton: Skeleton, side: string): ArmChain?
	if skeleton.Rig == "R6" then
		local arm = skeleton.PartIndex[side .. " Arm"]
		local joint: Joint? = nil
		for _, candidate in skeleton.Joints do
			if candidate.Name == side .. " Shoulder" then
				joint = candidate
				break
			end
		end
		if arm == nil or joint == nil then
			return nil
		end
		local pivot = (joint :: Joint).C1Inv:Inverse().Position
		local palm = Vector3.new(0, -skeleton.Parts[arm].Size.Y * 0.5, 0)
		return { Upper = arm, Lower = arm, Hand = arm, Shoulder = pivot, Elbow = palm, UpperLength = (palm - pivot).Magnitude, Rigid = true }
	end
	local shoulder: Joint?, elbow: Joint? = nil, nil
	for _, joint in skeleton.Joints do
		if joint.Name == side .. "Shoulder" then
			shoulder = joint
		elseif joint.Name == side .. "Elbow" then
			elbow = joint
		end
	end
	local hand = skeleton.PartIndex[side .. "Hand"]
	if shoulder == nil or elbow == nil or hand == nil or elbow.Part0 ~= shoulder.Part1 then
		return nil
	end
	-- part1 * C1 = the joint frame, so a joint sits at C1's position in its part1's space
	local shoulderLocal = shoulder.C1Inv:Inverse().Position
	local elbowLocal = elbow.C1Inv:Inverse().Position
	local rest = skeleton.Rest
	local s = rest[shoulder.Part1]:PointToWorldSpace(shoulderLocal)
	local e = rest[elbow.Part1]:PointToWorldSpace(elbowLocal)
	return {
		Upper = shoulder.Part1,
		Lower = elbow.Part1,
		Hand = hand,
		Shoulder = shoulderLocal,
		Elbow = elbowLocal,
		UpperLength = (e - s).Magnitude,
	}
end

-- reachArm lets go of targets this many arm lengths away (fully held up to 1)
local OUT_OF_REACH = 1.3

local function smooth01(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

-- The shortest turn taking direction `a` onto direction `b`.
local function turnOnto(a: Vector3, b: Vector3): CFrame
	local ua, ub = a.Unit, b.Unit
	local axis = ua:Cross(ub)
	local sine = axis.Magnitude
	local cosine = ua:Dot(ub)
	if sine < 1e-6 then
		if cosine > 0 then
			return CFrame.identity
		end
		local perpendicular = ua:Cross(Vector3.xAxis)
		if perpendicular.Magnitude < 1e-3 then
			perpendicular = ua:Cross(Vector3.yAxis)
		end
		return CFrame.fromAxisAngle(perpendicular.Unit, math.pi)
	end
	return CFrame.fromAxisAngle(axis / sine, math.atan2(sine, cosine))
end

-- The part of `v` across the unit direction `dir`, normalised (nil when `v` lies along it).
local function across(v: Vector3, dir: Vector3): Vector3?
	local side = v - dir * v:Dot(dir)
	return if side.Magnitude > 1e-4 then side.Unit else nil
end

--[[
	(2026-10-11) Two-bone reach on a solved pose: turns the chain's upper arm about the shoulder and its lower arm and
	hand (rigidly) about the elbow so the hand's centre goes to `target` (world), the elbow bending toward `pole` (a
	world direction). `weight` 0..1 blends from the pose as solved (0: untouched; in between the goal and the bend
	plane move together, so nothing pops) to the full reach; just out of reach, the arm stretches toward the target,
	and further out it lets go (the weight fades out between 1 and OUT_OF_REACH arm lengths), so an arm never points
	stiffly at what it can't hold. Writes `world` (AvatarRig.solve's out) and returns how far the hand ends from
	`target`.
]]
function AvatarRig.reachArm(chain: ArmChain, world: { CFrame }, target: Vector3, pole: Vector3, weight: number): number
	if chain.Rigid then
		-- (2026-11-08, R6) a one-piece arm just turns about the shoulder toward the target
		local arm = world[chain.Upper]
		local end0 = arm:PointToWorldSpace(chain.Elbow)
		if not (weight > 0) then
			return (end0 - target).Magnitude
		end
		local pivot = arm:PointToWorldSpace(chain.Shoulder)
		local have, want = end0 - pivot, target - pivot
		if have.Magnitude < 1e-4 or want.Magnitude < 1e-4 then
			return (end0 - target).Magnitude
		end
		local aim = have.Unit:Lerp(want.Unit, math.min(weight, 1))
		if aim.Magnitude < 1e-4 then
			return (end0 - target).Magnitude
		end
		local turned = CFrame.new(pivot) * turnOnto(have, aim) * CFrame.new(-pivot) * arm
		world[chain.Upper] = turned
		return (turned:PointToWorldSpace(chain.Elbow) - target).Magnitude
	end
	local upper, lower, hand = world[chain.Upper], world[chain.Lower], world[chain.Hand]
	local palm = hand.Position
	if not (weight > 0) then
		return (palm - target).Magnitude
	end
	local s = upper:PointToWorldSpace(chain.Shoulder)
	local e = lower:PointToWorldSpace(chain.Elbow)
	local l1, l2 = (e - s).Magnitude, (palm - e).Magnitude
	local beyond = ((target - s).Magnitude / math.max(l1 + l2, 1e-3) - 1) / (OUT_OF_REACH - 1)
	local w = math.min(weight, 1) * (1 - smooth01(beyond))
	if not (w > 0) then
		return (palm - target).Magnitude
	end
	local goal = palm:Lerp(target, w)
	local toGoal = goal - s
	local distance = toGoal.Magnitude
	if distance < 1e-4 or l1 < 1e-4 or l2 < 1e-4 then
		return (palm - target).Magnitude
	end
	local dir = toGoal / distance
	distance = math.clamp(distance, math.abs(l1 - l2) + 1e-3, l1 + l2 - 1e-3)
	-- the bend plane: the elbow's side as posed, turned toward the pole by the weight
	local current = across(e - s, dir)
	local wanted = across(pole, dir)
	local bend: Vector3? = nil
	if current ~= nil and wanted ~= nil then
		bend = across(current:Lerp(wanted, w), dir) or wanted
	else
		bend = wanted or current
	end
	if bend == nil then
		return (palm - target).Magnitude
	end
	local cosine = math.clamp((l1 * l1 + distance * distance - l2 * l2) / (2 * l1 * distance), -1, 1)
	local sine = math.sqrt(1 - cosine * cosine)
	local newElbow = s + dir * (l1 * cosine) + (bend :: Vector3) * (l1 * sine)
	local newPalm = s + dir * distance
	local aboutShoulder = CFrame.new(s) * turnOnto(e - s, newElbow - s) * CFrame.new(-s)
	local movedPalm = aboutShoulder:PointToWorldSpace(palm)
	local aboutElbow = CFrame.new(newElbow) * turnOnto(movedPalm - newElbow, newPalm - newElbow) * CFrame.new(-newElbow)
	local forearm = aboutElbow * aboutShoulder
	world[chain.Upper] = aboutShoulder * upper
	world[chain.Lower] = forearm * lower
	world[chain.Hand] = forearm * hand
	return (newPalm - target).Magnitude
end

--[[
	Accessories (direct Accessory children with a Handle) and where their handles sit relative to the
	body part they are welded to (from the weld's C0/C1, or current positions for WeldConstraints).
	Accessories not welded to a body part of the skeleton are skipped.
]]
function AvatarRig.accessoryPlacements(model: Model, skeleton: Skeleton): { AccessoryPlacement }
	local indexOf: { [BasePart]: number } = {}
	for index, part in skeleton.Parts do
		indexOf[part] = index
	end
	local placements: { AccessoryPlacement } = {}
	for _, child in model:GetChildren() do
		if not child:IsA("Accessory") then
			continue
		end
		local handle = child:FindFirstChild("Handle")
		if handle == nil or not handle:IsA("BasePart") then
			continue
		end
		local found: AccessoryPlacement? = nil
		for _, descendant in handle:GetDescendants() do
			if descendant:IsA("JointInstance") then
				local part0, part1 = descendant.Part0, descendant.Part1
				if part0 == handle and part1 and indexOf[part1] then
					found = { Accessory = child, Handle = handle, Part = indexOf[part1], Offset = descendant.C1 * descendant.C0:Inverse() }
				elseif part1 == handle and part0 and indexOf[part0] then
					found = { Accessory = child, Handle = handle, Part = indexOf[part0], Offset = descendant.C0 * descendant.C1:Inverse() }
				end
			elseif descendant:IsA("WeldConstraint") then
				local part0, part1 = descendant.Part0, descendant.Part1
				local other = if part0 == handle then part1 elseif part1 == handle then part0 else nil
				if other and indexOf[other] then
					found = { Accessory = child, Handle = handle, Part = indexOf[other], Offset = other.CFrame:ToObjectSpace(handle.CFrame) }
				end
			elseif descendant:IsA("RigidConstraint") then
				-- the two attachments coincide: handle = part * partAttachment * handleAttachment^-1
				local a0, a1 = descendant.Attachment0, descendant.Attachment1
				if a0 ~= nil and a1 ~= nil then
					local mine = if a0.Parent == handle then a0 elseif a1.Parent == handle then a1 else nil
					local theirs = if mine == a0 then a1 else a0
					local other = theirs.Parent
					if mine ~= nil and other ~= nil and other:IsA("BasePart") and indexOf[other] then
						found = { Accessory = child, Handle = handle, Part = indexOf[other], Offset = theirs.CFrame * mine.CFrame:Inverse() }
					end
				end
			end
			if found then
				break
			end
		end
		if found then
			table.insert(placements, found)
		end
	end
	return placements
end

-- Rest CFrame (root space) of an accessory handle.
function AvatarRig.accessoryRest(skeleton: Skeleton, placement: AccessoryPlacement): CFrame
	return skeleton.Rest[placement.Part] * placement.Offset
end

return table.freeze(AvatarRig)
