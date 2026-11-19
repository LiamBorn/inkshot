--!strict
-- Tests for the R6 body (2026-11-08, user request; reference/avatar_r6): AvatarRig reading and posing an R6 avatar,
-- AvatarKid on it, TemplateBuilder's R6 steps and the RigChoice rules.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig)
local AvatarRig = require(ReplicatedStorage.Shared.Characters.AvatarRig)
local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow) -- (2026-11-10, weapon inspect build)
local KidRig = require(ReplicatedStorage.Shared.Characters.KidRig)
local Mannequin = require(ReplicatedStorage.Shared.Characters.Mannequin)
local RigChoice = require(ReplicatedStorage.Shared.Characters.RigChoice)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local RigSolver = require(ReplicatedStorage.Shared.Characters.RigSolver)
local Controller = (StarterPlayer :: any).StarterPlayerScripts.Client.Controllers.CharacterVisualController
local AvatarKid = require(Controller.AvatarKid)
local Puppet = require(Controller.Puppet)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local TemplateBuilder = require((ServerScriptService :: any).Server.Services.AvatarService.TemplateBuilder)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Skeleton = AvatarRig.Skeleton

local B = KidRig.BoneIndex
local ATTR = RigContract.TemplateAttributes

local RX = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, -1), Vector3.yAxis, Vector3.new(1, 0, 0)) -- right limbs (0,0,1 / 0,1,0 / -1,0,0)
local LX = RX:Inverse() -- left limbs
local TX = CFrame.fromMatrix(Vector3.zero, Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.yAxis) -- torso, neck

-- A plain R6 avatar: the standard part sizes and Motor6Ds, parts at their rest places.
local function buildR6(): Model
	local model = Instance.new("Model")
	local function part(name: string, size: Vector3, center: Vector3): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = CFrame.new(center)
		p.Parent = model
		return p
	end
	local root = part("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0))
	local torso = part("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0))
	local head = part("Head", Vector3.new(2, 1, 1), Vector3.new(0, 4.5, 0))
	local armL = part("Left Arm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 3, 0))
	local armR = part("Right Arm", Vector3.new(1, 2, 1), Vector3.new(1.5, 3, 0))
	local legL = part("Left Leg", Vector3.new(1, 2, 1), Vector3.new(-0.5, 1, 0))
	local legR = part("Right Leg", Vector3.new(1, 2, 1), Vector3.new(0.5, 1, 0))
	local function joint(name: string, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame)
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0, m.Part1, m.C0, m.C1 = p0, p1, c0, c1
		m.Parent = p0
	end
	joint("RootJoint", root, torso, TX, TX)
	joint("Neck", torso, head, CFrame.new(0, 1, 0) * TX, CFrame.new(0, -0.5, 0) * TX)
	joint("Right Shoulder", torso, armR, CFrame.new(1, 0.5, 0) * RX, CFrame.new(-0.5, 0.5, 0) * RX)
	joint("Left Shoulder", torso, armL, CFrame.new(-1, 0.5, 0) * LX, CFrame.new(0.5, 0.5, 0) * LX)
	joint("Right Hip", torso, legR, CFrame.new(1, -1, 0) * RX, CFrame.new(0.5, 1, 0) * RX)
	joint("Left Hip", torso, legL, CFrame.new(-1, -1, 0) * LX, CFrame.new(-0.5, 1, 0) * LX)
	model.PrimaryPart = root
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.Parent = model
	return model
end

local function describe(model: Model): Skeleton
	local skeleton, why = AvatarRig.describe(model)
	assert(skeleton, why)
	return skeleton :: Skeleton
end

local function newOut(skeleton: Skeleton): { CFrame }
	return table.clone(skeleton.Rest)
end

local function solved(skeleton: Skeleton, pose: any): { CFrame }
	local out = newOut(skeleton)
	AvatarRig.solve(skeleton, pose, CFrame.identity, out)
	return out
end

local function newPose(): any
	return RigSolver.newPose(KidRig.BoneCount)
end

local function legBottom(skeleton: Skeleton, out: { CFrame }, name: string): number
	local index = skeleton.PartIndex[name]
	return (out[index] * CFrame.new(0, -skeleton.Parts[index].Size.Y * 0.5, 0)).Y
end

return function(t: TestKit.Context)
	t.describe("AvatarRig on R6", function()
		t.it("reads the seven R6 parts with every mapped joint", function()
			local model = buildR6()
			local skeleton = describe(model)
			t.expect(skeleton.Rig).toBe("R6")
			t.expect(#skeleton.Parts).toBe(7)
			t.expect(#skeleton.Joints).toBe(6)
			t.expect(#skeleton.MissingJoints).toBe(0)
			t.expect(#AvatarRig.missingParts(skeleton)).toBe(0)
			t.expect(skeleton.BodyHeight).toBeCloseTo(5, 0.001)
			t.expect(skeleton.FeetOffset).toBeCloseTo(3, 0.001)
			t.expect(skeleton.LegLength).toBeCloseTo(2, 0.001)
			model:Destroy()
		end)

		t.it("still reads an R15 body as R15", function()
			local model = Mannequin.build()
			local skeleton = describe(model)
			t.expect(skeleton.Rig).toBe("R15")
			t.expect(#skeleton.Parts).toBe(16)
			model:Destroy()
		end)

		t.it("a body with an arm missing is reported", function()
			local model = buildR6()
			;(model:FindFirstChild("Left Arm") :: BasePart):Destroy()
			local missing = AvatarRig.missingParts(describe(model))
			t.expect(table.find(missing, "Left Arm")).never.toBeNil()
			model:Destroy()
		end)

		t.it("leaves the rest pose alone when the pose is empty", function()
			local model = buildR6()
			local skeleton = describe(model)
			local out = solved(skeleton, newPose())
			for index = 1, #skeleton.Parts do
				t.expect((out[index].Position - skeleton.Rest[index].Position).Magnitude).toBeLessThan(1e-3)
			end
			model:Destroy()
		end)

		t.it("a positive shoulder pitch swings the arm forward", function()
			local model = buildR6()
			local skeleton = describe(model)
			local pose = newPose()
			pose.P[B.ShoulderR] = math.pi / 2
			local out = solved(skeleton, pose)
			local arm = out[skeleton.PartIndex["Right Arm"]]
			local tip = arm:PointToWorldSpace(Vector3.new(0, -1, 0))
			t.expect(tip.Z).toBeCloseTo(-1.5, 1e-3) -- -Z is forward
			model:Destroy()
		end)

		t.it("a limb takes half its elbow or knee", function()
			local model = buildR6()
			local skeleton = describe(model)
			local halfWay = newPose()
			halfWay.P[B.ShoulderR] = 0.4
			local withElbow = newPose()
			withElbow.P[B.ElbowR] = 0.8
			local a = solved(skeleton, halfWay)[skeleton.PartIndex["Right Arm"]]
			local b = solved(skeleton, withElbow)[skeleton.PartIndex["Right Arm"]]
			t.expect((a.Position - b.Position).Magnitude).toBeLessThan(1e-3)
			model:Destroy()
		end)

		t.it("the torso turns with the pelvis and the chest", function()
			local model = buildR6()
			local skeleton = describe(model)
			local pose = newPose()
			pose.Y[B.Pelvis] = 0.3
			pose.Y[B.Chest] = 0.2
			local torso = solved(skeleton, pose)[skeleton.PartIndex.Torso]
			local yaw = math.atan2(-torso.LookVector.X, -torso.LookVector.Z)
			t.expect(yaw).toBeCloseTo(0.5, 1e-3)
			model:Destroy()
		end)

		t.it("a planted crouch keeps the feet on the floor and the legs straight down", function()
			local model = buildR6()
			local skeleton = describe(model)
			local hipFromRoot = skeleton.FeetOffset
			local a, b = KidRig.ThighLength, KidRig.ShinLength
			local knee = 1.1
			local drop = (a + b) - math.sqrt(a * a + b * b + 2 * a * b * math.cos(knee))
			local pose = newPose()
			pose.P[B.KneeL] = -knee
			pose.P[B.KneeR] = -knee
			pose.P[B.HipL] = knee * 0.5
			pose.P[B.HipR] = knee * 0.5
			pose.TY[B.Pelvis] = -drop
			local out = solved(skeleton, pose)
			t.expect(legBottom(skeleton, out, "Left Leg") + hipFromRoot).toBeCloseTo(0, 1e-3)
			t.expect(legBottom(skeleton, out, "Right Leg") + hipFromRoot).toBeCloseTo(0, 1e-3)
			model:Destroy()
		end)

		t.it("a stride lifts the pelvis only for the less bent leg", function()
			local model = buildR6()
			local skeleton = describe(model)
			local pose = newPose()
			pose.P[B.KneeL] = -1.4 -- the swing leg
			local out = solved(skeleton, pose)
			t.expect(out[skeleton.PartIndex.Torso].Y).toBeCloseTo(skeleton.Rest[skeleton.PartIndex.Torso].Y, 1e-3)
			model:Destroy()
		end)

		t.it("armChain is a rigid chain and reachArm aims the arm at the target", function()
			local model = buildR6()
			local skeleton = describe(model)
			local chain = AvatarRig.armChain(skeleton, "Left") :: AvatarRig.ArmChain
			t.expect(chain.Rigid).toBe(true)
			t.expect(chain.Upper).toBe(chain.Hand)
			local out = solved(skeleton, newPose())
			local arm = out[chain.Upper]
			local pivot = arm:PointToWorldSpace(chain.Shoulder)
			local target = pivot + Vector3.new(0, 0, -6)
			AvatarRig.reachArm(chain, out, target, Vector3.xAxis, 1)
			local tip = out[chain.Upper]:PointToWorldSpace(chain.Elbow)
			local aimed = (tip - pivot).Unit:Dot((target - pivot).Unit)
			t.expect(aimed).toBeGreaterThan(0.999)
			-- the shoulder stays where it was
			t.expect((out[chain.Upper]:PointToWorldSpace(chain.Shoulder) - pivot).Magnitude).toBeLessThan(1e-3)
			model:Destroy()
		end)

		t.it("weight 0 leaves a rigid arm alone", function()
			local model = buildR6()
			local skeleton = describe(model)
			local chain = AvatarRig.armChain(skeleton, "Right") :: AvatarRig.ArmChain
			local out = solved(skeleton, newPose())
			local before = out[chain.Upper]
			AvatarRig.reachArm(chain, out, Vector3.new(0, 9, -9), Vector3.xAxis, 0)
			t.expect(out[chain.Upper]).toBe(before)
			model:Destroy()
		end)
	end)

	t.describe("AvatarKid on R6", function()
		t.it("maps the torso and the right arm and holds the gun the way R15 does", function()
			local r6Model = buildR6()
			local r6 = AvatarKid.new(r6Model) :: any
			t.expect(r6).never.toBeNil()
			t.expect(r6.UpperTorso).toBe(r6.Skeleton.PartIndex.Torso)
			t.expect(r6.RightHand).toBe(r6.Skeleton.PartIndex["Right Arm"])
			t.expect(r6.LeftArm.Rigid).toBe(true)
			local r15Model = Mannequin.build()
			local r15 = AvatarKid.new(r15Model) :: any
			local pose = newPose()
			pose.P[B.ShoulderR] = 1.2
			pose.P[B.ElbowR] = 0.6
			pose.P[B.HandR] = 0.1
			r6:Solve(pose, CFrame.identity)
			r15:Solve(pose, CFrame.identity)
			local r6Grip = r6.World[r6.RightHand] * r6.GripOffset
			local r15Grip = r15.World[r15.RightHand] * r15.GripOffset
			t.expect(r6Grip.LookVector:Dot(r15Grip.LookVector)).toBeGreaterThan(0.9999)
			r6:Destroy()
			r15:Destroy()
			r6Model:Destroy()
			r15Model:Destroy()
		end)
	end)

	t.describe("Puppet on R6", function()
		local ID = CharacterState.Id
		local DT = 1 / 60
		local RUN = CharacterVisualConfig.Gait.RunSpeed

		local function run(weaponId: string, speed: number, state: number, setup: ((any) -> ())?): (any, any, () -> ())
			local template = buildR6()
			local character = Instance.new("Model")
			local root = Instance.new("Part")
			root.Name = "HumanoidRootPart"
			root.Shape = Enum.PartType.Ball
			root.Size = CharacterRig.GetColliderSize()
			local start = Vector3.new(0, 100 + CharacterRig.GetFeetOffset(), 0)
			root.CFrame = CFrame.new(start)
			root.Anchored = true
			root.Parent = character
			local puppet = Puppet.new() :: any
			puppet:Assign(42, state)
			puppet:SetTemplate(template)
			puppet:SetCharacter(character, root)
			puppet:SetWeaponModel(weaponId, nil)
			puppet.StateId = state
			if setup ~= nil then
				setup(puppet) -- (2026-11-10, weapon inspect build)
			end
			local ctx = { CameraPosition = start + Vector3.new(0, 3, 10), QualityScale = 1, Parts = {}, CFrames = {}, Count = 0 }
			for _ = 1, 90 do
				root.CFrame = CFrame.new(root.Position + Vector3.new(0, 0, -speed * DT))
				ctx.CameraPosition = root.Position + Vector3.new(0, 3, 10)
				ctx.Count = 0
				table.clear(ctx.Parts)
				table.clear(ctx.CFrames)
				puppet:Step(DT, ctx)
			end
			return puppet, puppet.Avatar, function()
				puppet:Destroy()
				character:Destroy()
				template:Destroy()
			end
		end

		t.it("runs with the gun in the carry and both arms on it", function()
			for _, weaponId in { "InkAK", "InkSniper", "InkPistol" } do
				local puppet, avatar, cleanup = run(weaponId, RUN, ID.KidGround)
				t.expect(avatar.Skeleton.Rig).toBe("R6")
				t.expect(avatar.GripOverride).never.toBeNil()
				local anchor = avatar.World[avatar.UpperTorso] * avatar.CarryAnchor
				t.expect(avatar.GripOverride.LookVector:Dot(anchor.LookVector)).toBeGreaterThan(0.99)
				t.expect((avatar.GripOverride.Position - anchor.Position).Magnitude).toBeLessThan(2)
				local arm = avatar.LeftArm
				local target = avatar.GripOverride:PointToWorldSpace(puppet._gunSupport)
				local pivot = avatar.World[arm.Upper]:PointToWorldSpace(arm.Shoulder)
				local tip = avatar.World[arm.Upper]:PointToWorldSpace(arm.Elbow)
				t.expect((tip - pivot).Unit:Dot((target - pivot).Unit)).toBeGreaterThan(0.98)
				cleanup()
			end
		end)

		t.it("standing, the gun rides the arm and the feet are on the floor", function()
			local _, avatar, cleanup = run("InkAK", 0, ID.KidGround)
			t.expect(avatar.GripOverride).toBeNil()
			for _, name in { "Left Leg", "Right Leg" } do
				local index = avatar.Skeleton.PartIndex[name]
				local low = AvatarRig.boxExtents(avatar.World[index], avatar.Skeleton.Parts[index].Size)
				t.expect(math.abs(low - 100)).toBeLessThan(0.4)
			end
			cleanup()
		end)

		-- (2026-11-10, weapon inspect build; reference/weapon_inspect) the Showcase inspect as everyone else sees it on
		-- the default avatar: pinned on its first long look (the left side)
		t.it("(2026-11-10) holds the gun out in front of the chest for the Showcase inspect, both arms toward it", function()
			for _, weaponId in { "InkAK", "InkSniper" } do
				for _, speed in { 0, RUN } do
					local preset = InspectShow.presetFor(weaponId) or "Rifle"
					local look = InspectShow.Presets[preset].Beats.LeftLook
					local puppet, avatar, cleanup = run(weaponId, speed, ID.KidGround, function(p)
						p.Animator:PlayAction("Inspect", { Elapsed = look, Preset = preset, Weapon = weaponId, Hold = true })
					end)
					local kid = puppet.Animator.Kid
					t.expect(kid.InspectShow).toBeCloseTo(1, 1e-6)
					t.expect(avatar.GripOverride).never.toBeNil()
					local torso = avatar.World[avatar.UpperTorso]
					local grip = avatar.GripOverride
					local place = torso:PointToObjectSpace(grip.Position)
					t.expect(place.Z).toBeLessThan(-1) -- out in front of the chest (its front is 0.5 out)
					t.expect(math.abs(place.X)).toBeLessThan(0.9) -- not at the side, where the standing hold is (1.7)
					t.expect(place.Y).toBeGreaterThan(-0.3) -- at chest height
					t.expect(place.Y).toBeLessThan(0.7)
					-- level, the barrel straight ahead: the turn itself rides on top in the hand (applyInspectGun)
					local barrel = torso:VectorToObjectSpace((grip * InspectShow.barrel(weaponId)).LookVector)
					t.expect(barrel.Z).toBeLessThan(-0.98)
					-- the one-piece free arm points at its place on the TURNED gun
					local arm = avatar.LeftArm
					local target = (grip * kid.InspectGun):PointToWorldSpace(puppet._gunSupport)
					local pivot = avatar.World[arm.Upper]:PointToWorldSpace(arm.Shoulder)
					local tip = avatar.World[arm.Upper]:PointToWorldSpace(arm.Elbow)
					t.expect((tip - pivot).Unit:Dot((target - pivot).Unit)).toBeGreaterThan(0.98)
					cleanup()
				end
			end
		end)

		t.it("steps as a squid without the hidden kid failing", function()
			local puppet, _, cleanup = run("InkAK", RUN, ID.SquidDry)
			t.expect(puppet.Avatar).never.toBeNil()
			cleanup()
		end)
	end)

	t.describe("TemplateBuilder on R6", function()
		local info = { CombatantId = 5, UserId = 1, Kind = "Player", Source = "Description", Rig = "R6" }

		t.it("normalises an R6 body and records its rig", function()
			local template = TemplateBuilder.prepare(buildR6(), info :: any, {}) :: Model
			t.expect(template).never.toBeNil()
			t.expect(template:GetAttribute(ATTR.RigType)).toBe("R6")
			t.expect(template:GetAttribute(ATTR.BodyHeight)).toBeCloseTo(AvatarConfig.BodyHeight, 0.01)
			template:Destroy()
		end)

		t.it("records R15 for an R15 body", function()
			local template = TemplateBuilder.prepare(Mannequin.build(), info :: any, {}) :: Model
			t.expect(template:GetAttribute(ATTR.RigType)).toBe("R15")
			template:Destroy()
		end)

		t.it("dropLayered removes layered clothing and nothing else", function()
			local description = Instance.new("HumanoidDescription")
			description.HatAccessory = "1028606"
			description:SetAccessories({
				{ AccessoryType = Enum.AccessoryType.Jacket, AssetId = 123456, IsLayered = true, Order = 3 },
			}, false)
			t.expect(TemplateBuilder.dropLayered(description)).toBe(1)
			t.expect(#description:GetAccessories(false)).toBe(0)
			t.expect(description.HatAccessory).toBe("1028606")
			t.expect(TemplateBuilder.dropLayered(description)).toBe(0)
			description:Destroy()
		end)
	end)

	t.describe("RigChoice", function()
		local everyone = { Enabled = true, R15Access = "Everyone", SpecialUserIds = {} }
		local special = { Enabled = true, R15Access = "Special", SpecialUserIds = { 77 } }
		local off = { Enabled = false, R15Access = "Everyone", SpecialUserIds = {} }

		t.it("defaults to R6, also before the profile is loaded", function()
			t.expect(RigChoice.forPlayer("R6", 1, false, everyone)).toBe("R6")
			t.expect(RigChoice.forPlayer(nil, 1, false, everyone)).toBe("R6")
		end)

		t.it("gives R15 to whoever picks it when it is open to everyone", function()
			t.expect(RigChoice.forPlayer("R15", 1, false, everyone)).toBe("R15")
		end)

		t.it("only gives R15 to admins and listed players in Special mode", function()
			t.expect(RigChoice.forPlayer("R15", 1, false, special)).toBe("R6")
			t.expect(RigChoice.forPlayer("R15", 1, true, special)).toBe("R15")
			t.expect(RigChoice.forPlayer("R15", 77, false, special)).toBe("R15")
			t.expect(RigChoice.canPickR15(1, false, special)).toBe(false)
		end)

		t.it("the rollback puts everyone on R15 and nobody may pick", function()
			t.expect(RigChoice.forPlayer("R6", 1, false, off)).toBe("R15")
			t.expect(RigChoice.canPickR15(1, true, off)).toBe(false)
		end)
	end)
end
