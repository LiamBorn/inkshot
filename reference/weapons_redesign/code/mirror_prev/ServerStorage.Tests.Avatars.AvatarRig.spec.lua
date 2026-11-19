--!strict
-- Tests for Shared/Characters/AvatarRig (Chat 18B): reading an R15 avatar (rest pose, measurements)
-- and the retarget maths that drive its joints with the kid animation skeleton.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AvatarRig = require(ReplicatedStorage.Shared.Characters.AvatarRig)
local KidPoser = require(ReplicatedStorage.Shared.Characters.KidPoser)
local KidRig = require(ReplicatedStorage.Shared.Characters.KidRig)
local Mannequin = require(ReplicatedStorage.Shared.Characters.Mannequin)
local RigSolver = require(ReplicatedStorage.Shared.Characters.RigSolver)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Skeleton = AvatarRig.Skeleton

local B = KidRig.BoneIndex

local function describe(model: Model): Skeleton
	local skeleton, why = AvatarRig.describe(model)
	assert(skeleton, why)
	return skeleton :: Skeleton
end

local function cframesClose(a: CFrame, b: CFrame, epsilon: number): boolean
	return (a.Position - b.Position).Magnitude < epsilon
		and (a.XVector - b.XVector).Magnitude < epsilon
		and (a.YVector - b.YVector).Magnitude < epsilon
		and (a.ZVector - b.ZVector).Magnitude < epsilon
end

local function sole(skeleton: Skeleton, out: { CFrame }): number
	local lowest = math.huge
	for _, name in { "LeftFoot", "RightFoot" } do
		local index = skeleton.PartIndex[name]
		local low = AvatarRig.boxExtents(out[index], skeleton.Parts[index].Size)
		lowest = math.min(lowest, low)
	end
	return lowest
end

return function(t: TestKit.Context)
	t.describe("AvatarRig.describe", function()
		t.it("reads the 16 R15 parts parent-first, with every mapped joint", function()
			local model = Mannequin.build()
			local skeleton = describe(model)
			t.expect(#skeleton.Parts).toBe(16)
			t.expect(skeleton.Parts[1].Name).toBe("HumanoidRootPart")
			t.expect(#skeleton.Joints).toBe(15)
			t.expect(#skeleton.MissingJoints).toBe(0)
			t.expect(#AvatarRig.missingParts(skeleton)).toBe(0)
			for _, joint in skeleton.Joints do
				t.expect(joint.Part0).toBeLessThan(joint.Part1)
				t.expect(joint.Bone).toBeGreaterThan(0)
				t.expect(joint.Aligned).toBe(true)
			end
			local neck = skeleton.Joints[1]
			for _, joint in skeleton.Joints do
				if joint.Name == "Neck" then
					neck = joint
				end
			end
			t.expect(neck.Bone).toBe(B.Head)
			model:Destroy()
		end)

		t.it("measures from the joints, not from where the parts happen to be", function()
			local model = Mannequin.build()
			local rng = Random.new(7)
			for _, part in model:GetChildren() do
				if part:IsA("BasePart") then
					part.CFrame = CFrame.new(rng:NextNumber(-50, 50), rng:NextNumber(-50, 50), 0)
				end
			end
			local skeleton = describe(model)
			t.expect(skeleton.FeetOffset).toBeCloseTo(Mannequin.FeetOffset, 1e-4)
			t.expect(skeleton.BodyHeight).toBeCloseTo(Mannequin.BodyHeight, 1e-4)
			t.expect(skeleton.HipHeight).toBeCloseTo(2, 1e-4)
			t.expect(skeleton.LegLength).toBeCloseTo(0.95 + 0.75, 1e-4)
			t.expect(skeleton.LegScale).toBeCloseTo((0.95 + 0.75) / (KidRig.ThighLength + KidRig.ShinLength), 1e-4)
			model:Destroy()
		end)

		t.it("reads AnimationConstraint joints (Roblox's joint upgrade) exactly like Motor6Ds", function()
			local motors = Mannequin.build()
			local constraints = Mannequin.build()
			for _, descendant in constraints:GetDescendants() do
				if descendant:IsA("Motor6D") then
					local a0 = Instance.new("Attachment")
					a0.Name = descendant.Name .. "RigAttachment"
					a0.CFrame = descendant.C0
					a0.Parent = descendant.Part0
					local a1 = Instance.new("Attachment")
					a1.Name = descendant.Name .. "RigAttachment"
					a1.CFrame = descendant.C1
					a1.Parent = descendant.Part1
					local joint = Instance.new("AnimationConstraint")
					joint.Name = descendant.Name
					joint.Attachment0 = a0
					joint.Attachment1 = a1
					joint.Parent = descendant.Part1
					descendant:Destroy()
				end
			end
			local a, b = describe(motors), describe(constraints)
			t.expect(#b.Joints).toBe(#a.Joints)
			t.expect(b.FeetOffset).toBeCloseTo(a.FeetOffset, 1e-4)
			t.expect(b.BodyHeight).toBeCloseTo(a.BodyHeight, 1e-4)
			for index, rest in a.Rest do
				t.expect(b.Parts[index].Name).toBe(a.Parts[index].Name)
				t.expect(cframesClose(b.Rest[index], rest, 1e-4)).toBe(true)
			end
			motors:Destroy()
			constraints:Destroy()
		end)

		t.it("rejects models without a HumanoidRootPart or joints", function()
			local empty = Instance.new("Model")
			local skeleton, why = AvatarRig.describe(empty)
			t.expect(skeleton).toBeNil()
			t.expect(why).toContain("HumanoidRootPart")
			local root = Instance.new("Part")
			root.Name = "HumanoidRootPart"
			root.Parent = empty
			local again, reason = AvatarRig.describe(empty)
			t.expect(again).toBeNil()
			t.expect(reason).toContain("Motor6D")
			empty:Destroy()
		end)
	end)

	t.describe("AvatarRig.solve (retarget)", function()
		t.it("reproduces the rest pose with a zero kid pose", function()
			local model = Mannequin.build()
			local skeleton = describe(model)
			local pose = RigSolver.newPose(KidRig.BoneCount)
			local base = CFrame.new(10, 20, 30) * CFrame.Angles(0, 0.7, 0)
			local out: { CFrame } = {}
			AvatarRig.solve(skeleton, pose, base, out)
			for index, rest in skeleton.Rest do
				t.expect(cframesClose(out[index], base * rest, 1e-4)).toBe(true)
			end
			model:Destroy()
		end)

		t.it("applies a kid bone rotation as the same local rotation (+pitch swings a limb forward)", function()
			local model = Mannequin.build()
			local skeleton = describe(model)
			local pose = RigSolver.newPose(KidRig.BoneCount)
			pose.P[B.ShoulderR] = math.pi / 2
			local out: { CFrame } = {}
			AvatarRig.solve(skeleton, pose, CFrame.identity, out)
			local hand = out[skeleton.PartIndex.RightHand].Position
			local shoulder = (out[skeleton.PartIndex.UpperTorso] * CFrame.new(1.5, 0.6, 0)).Position
			-- the arm now points forward (-Z), level with the shoulder
			t.expect(hand.Z).toBeLessThan(shoulder.Z - 1.5)
			t.expect(math.abs(hand.Y - shoulder.Y)).toBeLessThan(0.1)
			local joint = skeleton.Joints[1]
			for _, candidate in skeleton.Joints do
				if candidate.Name == "RightShoulder" then
					joint = candidate
				end
			end
			local transform = AvatarRig.jointTransform(joint, pose, 1)
			t.expect(cframesClose(transform, CFrame.fromEulerAnglesYXZ(math.pi / 2, 0, 0), 1e-5)).toBe(true)
			model:Destroy()
		end)

		t.it("gives the same world pose when the joint frames are rotated (conjugated transform)", function()
			local plain = Mannequin.build()
			local rotated = Mannequin.build()
			local rng = Random.new(18)
			for _, descendant in rotated:GetDescendants() do
				if descendant:IsA("Motor6D") then
					local spin = CFrame.Angles(rng:NextNumber(-3, 3), rng:NextNumber(-3, 3), rng:NextNumber(-3, 3))
					descendant.C0 = descendant.C0 * spin
					descendant.C1 = descendant.C1 * spin
				end
			end
			local a, b = describe(plain), describe(rotated)
			local aligned = 0
			for _, joint in b.Joints do
				if joint.Aligned then
					aligned += 1
				end
			end
			t.expect(aligned).toBe(0)
			local pose = RigSolver.newPose(KidRig.BoneCount)
			for bone = 1, KidRig.BoneCount do
				pose.P[bone] = rng:NextNumber(-1, 1)
				pose.Y[bone] = rng:NextNumber(-1, 1)
				pose.R[bone] = rng:NextNumber(-1, 1)
			end
			pose.TY[B.Pelvis] = -0.3
			pose.TZ[B.Pelvis] = 0.1
			local base = CFrame.new(3, 4, 5) * CFrame.Angles(0, -1.1, 0)
			local outA, outB = {}, {}
			AvatarRig.solve(a, pose, base, outA)
			AvatarRig.solve(b, pose, base, outB)
			for index = 1, #a.Parts do
				t.expect(a.Parts[index].Name).toBe(b.Parts[index].Name)
				t.expect(cframesClose(outA[index], outB[index], 1e-3)).toBe(true)
			end
			plain:Destroy()
			rotated:Destroy()
		end)

		t.it("scales pelvis translations by the leg ratio so a crouch keeps the soles planted", function()
			local model = Mannequin.build()
			local skeleton = describe(model)
			local pose = RigSolver.newPose(KidRig.BoneCount)
			KidPoser.crouch(pose, 0.5)
			local out: { CFrame } = {}
			AvatarRig.solve(skeleton, pose, CFrame.new(0, skeleton.FeetOffset, 0), out)
			t.expect(sole(skeleton, out)).toBeCloseTo(0, 0.08)
			local pelvisDrop = skeleton.Rest[skeleton.PartIndex.LowerTorso].Y
				+ skeleton.FeetOffset
				- out[skeleton.PartIndex.LowerTorso].Y
			t.expect(pelvisDrop).toBeCloseTo(0.5 * skeleton.LegScale, 0.02)
		end)

		t.it("points the right forearm (the weapon) along the aim", function()
			local model = Mannequin.build()
			local skeleton = describe(model)
			local params = KidPoser.newParams()
			params.AimBlend = 1
			params.AimPitch = 0.4
			local pose = RigSolver.newPose(KidRig.BoneCount)
			KidPoser.solve(params, pose)
			local out: { CFrame } = {}
			AvatarRig.solve(skeleton, pose, CFrame.new(0, skeleton.FeetOffset, 0), out)
			local forearm = out[skeleton.PartIndex.RightLowerArm]
			local along = -forearm.UpVector -- the forearm hangs along its -Y at rest
			local aim = Vector3.new(0, math.sin(0.4), -math.cos(0.4))
			t.expect(along:Dot(aim)).toBeGreaterThan(0.95)
			model:Destroy()
		end)

		t.it("keeps the soles near the ground through a run cycle", function()
			local model = Mannequin.build()
			local skeleton = describe(model)
			local params = KidPoser.newParams()
			params.Speed = 24
			local pose = RigSolver.newPose(KidRig.BoneCount)
			local out: { CFrame } = {}
			local lowestEver, highestLowest = math.huge, -math.huge
			for step = 0, 23 do
				params.GaitPhase = step / 24
				KidPoser.solve(params, pose)
				AvatarRig.solve(skeleton, pose, CFrame.new(0, skeleton.FeetOffset, 0), out)
				local low = sole(skeleton, out)
				lowestEver = math.min(lowestEver, low)
				highestLowest = math.max(highestLowest, low)
			end
			-- the planted foot is never buried deep, and some foot is always close to the ground
			t.expect(lowestEver).toBeGreaterThan(-0.45)
			t.expect(highestLowest).toBeLessThan(0.6)
			model:Destroy()
		end)
	end)
end
