--!strict
-- (2026-10-11, walk anim polish; reference/walk_anim) The two-handed hold: AvatarRig.reachArm (a two-bone reach on a
-- solved avatar pose), KidPoser.carryWeight / supportWeight (when the gun sits in the carry on the move and when the
-- free hand holds it), and the Puppet putting both hands on the held gun while running (the carry across the chest)
-- whatever the avatar's proportions, letting go when standing, in the air and while the controller turns the gun.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local AvatarRig = require(ReplicatedStorage.Shared.Characters.AvatarRig)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig) -- (2026-11-10, weapon inspect build)
local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow)
local KidPoser = require(ReplicatedStorage.Shared.Characters.KidPoser)
local KidRig = require(ReplicatedStorage.Shared.Characters.KidRig)
local Mannequin = require(ReplicatedStorage.Shared.Characters.Mannequin)
local RigSolver = require(ReplicatedStorage.Shared.Characters.RigSolver)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controller = StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController
local AvatarKid = require(Controller.AvatarKid)
local Puppet = require(Controller.Puppet)

local ID = CharacterState.Id
local DT = 1 / 60
local KID = CharacterVisualConfig.Kid
local RUN = CharacterVisualConfig.Gait.RunSpeed

local function jointNamed(skeleton: AvatarRig.Skeleton, name: string): AvatarRig.Joint
	for _, joint in skeleton.Joints do
		if joint.Name == name then
			return joint
		end
	end
	error("no joint " .. name)
end

-- The Mannequin's skeleton posed at rest (root at the origin) and its left arm.
local function restPose(): (AvatarRig.Skeleton, { CFrame }, AvatarRig.ArmChain, Model)
	local model = Mannequin.build()
	local skeleton = assert(AvatarRig.describe(model))
	local pose = RigSolver.newPose(KidRig.BoneCount)
	local world: { CFrame } = {}
	AvatarRig.solve(skeleton, pose, CFrame.new(0, skeleton.FeetOffset, 0), world)
	return skeleton, world, assert(AvatarRig.armChain(skeleton, "Left")), model
end

local function moving(overrides: { [string]: any }): KidPoser.Params
	local k = KidPoser.newParams()
	k.Speed = RUN
	k.Grounded = 1
	for key, value in overrides do
		(k :: any)[key] = value
	end
	return k
end

return function(t: TestKit.Context)
	t.describe("AvatarRig.reachArm", function()
		t.it("puts the hand on a reachable target and keeps the elbow joined", function()
			local skeleton, world, arm, model = restPose()
			local shoulder = world[arm.Upper]:PointToWorldSpace(arm.Shoulder)
			local target = shoulder + Vector3.new(0.4, -0.6, -0.9) -- in front, low: well within the reach
			local gap = AvatarRig.reachArm(arm, world, target, Vector3.new(-0.6, -0.8, 0), 1)
			t.expect(gap).toBeLessThan(1e-3)
			t.expect((world[arm.Hand].Position - target).Magnitude).toBeLessThan(1e-3)
			-- the shoulder did not move, and the elbow is where both arm parts say it is
			t.expect((world[arm.Upper]:PointToWorldSpace(arm.Shoulder) - shoulder).Magnitude).toBeLessThan(1e-4)
			local elbow = jointNamed(skeleton, "LeftElbow")
			local fromUpper = (world[elbow.Part0] * elbow.C0).Position
			t.expect((world[arm.Lower]:PointToWorldSpace(arm.Elbow) - fromUpper).Magnitude).toBeLessThan(1e-3)
			-- the elbow bends toward the pole (out and down)
			local bent = world[arm.Lower]:PointToWorldSpace(arm.Elbow) - (shoulder + target) / 2
			t.expect(bent.Y).toBeLessThan(0)
			model:Destroy()
		end)

		t.it("leaves the pose alone at weight 0 and moves it a little at a small weight (no pop)", function()
			local _, world, arm, model = restPose()
			local before = { world[arm.Upper], world[arm.Lower], world[arm.Hand] }
			local shoulder = before[1]:PointToWorldSpace(arm.Shoulder)
			local target = shoulder + Vector3.new(0.4, -0.6, -0.9)
			AvatarRig.reachArm(arm, world, target, Vector3.new(-0.6, -0.8, 0), 0)
			t.expect(world[arm.Hand] == before[3]).toBe(true)
			local palm = before[3].Position
			AvatarRig.reachArm(arm, world, target, Vector3.new(-0.6, -0.8, 0), 0.01)
			t.expect((world[arm.Hand].Position - palm).Magnitude).toBeLessThan((target - palm).Magnitude * 0.03)
			model:Destroy()
		end)

		t.it("lets go of a target far out of reach", function()
			local _, world, arm, model = restPose()
			local palm = world[arm.Hand].Position
			local shoulder = world[arm.Upper]:PointToWorldSpace(arm.Shoulder)
			AvatarRig.reachArm(arm, world, shoulder + Vector3.new(0, 0, -10), Vector3.new(-0.6, -0.8, 0), 1)
			t.expect((world[arm.Hand].Position - palm).Magnitude).toBeLessThan(1e-4)
			model:Destroy()
		end)
	end)

	t.describe("KidPoser hold weights", function()
		t.it("carries two-handed on the move, not standing, aiming or in the air", function()
			t.expect(KidPoser.carryWeight(moving({}))).toBeCloseTo(1, 1e-3)
			t.expect(KidPoser.supportWeight(moving({}))).toBeCloseTo(1, 1e-3)
			t.expect(KidPoser.carryWeight(moving({ Speed = 0 }))).toBe(0)
			t.expect(KidPoser.supportWeight(moving({ Speed = 0 }))).toBe(0)
			t.expect(KidPoser.carryWeight(moving({ AimBlend = 1 }))).toBe(0)
			t.expect(KidPoser.supportWeight(moving({ AimBlend = 1 }))).toBeCloseTo(1, 1e-3) -- the aim keeps the hand on
			t.expect(KidPoser.supportWeight(moving({ Speed = 0, AimBlend = 1 }))).toBeCloseTo(1, 1e-3)
			t.expect(KidPoser.carryWeight(moving({ Grounded = 0 }))).toBe(0)
		end)

		t.it("lets go for the layers that take the arms and for the gun inspect", function()
			for _, overrides in {
				{ ThrowHold = 1 },
				{ ThrowTime = KID.ThrowFollow },
				{ Special = 1 },
				{ Roll = 0.5 },
				{ Emote = "Victory" },
				{ InspectWeight = 1 },
			} do
				t.expect(KidPoser.carryWeight(moving(overrides))).toBeLessThan(1e-3)
				t.expect(KidPoser.supportWeight(moving(overrides))).toBeLessThan(1e-3)
			end
			t.expect(KidPoser.supportWeight(moving({ InspectWeight = 0.5 }))).toBeCloseTo(0.5, 1e-3) -- fades with it
		end)
	end)

	t.describe("Puppet two-handed hold", function()
		local function run(weaponId: string, speed: number, setup: ((any) -> ())?): (any, AvatarKid.AvatarKid, () -> ())
			local template = Mannequin.build()
			local character = Instance.new("Model")
			local root = Instance.new("Part")
			root.Name = "HumanoidRootPart"
			root.Shape = Enum.PartType.Ball
			root.Size = CharacterRig.GetColliderSize()
			local start = Vector3.new(0, 100 + CharacterRig.GetFeetOffset(), 0)
			root.CFrame = CFrame.new(start)
			root.Anchored = true
			root.Parent = character
			local puppet = Puppet.new()
			puppet:Assign(42, ID.KidGround)
			puppet:SetTemplate(template)
			puppet:SetCharacter(character, root)
			puppet:SetWeaponModel(weaponId, nil)
			puppet.StateId = ID.KidGround
			if setup ~= nil then
				setup(puppet)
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
			return puppet, puppet.Avatar :: AvatarKid.AvatarKid, function()
				puppet:Destroy()
				character:Destroy()
				template:Destroy()
			end
		end

		local function handguard(puppet: any, avatar: AvatarKid.AvatarKid): (Vector3, CFrame)
			local grip = avatar.World[avatar.RightHand] * avatar.GripOffset
			return grip:PointToWorldSpace(puppet._gunSupport), grip
		end

		t.it("runs with the gun across the chest, both hands on it", function()
			for _, weaponId in { "InkAK", "InkSniper", "InkPistol" } do
				local puppet, avatar, cleanup = run(weaponId, RUN)
				local target, grip = handguard(puppet, avatar)
				local anchor = avatar.World[avatar.UpperTorso] * avatar.CarryAnchor
				t.expect((grip.Position - anchor.Position).Magnitude).toBeLessThan(0.05)
				local arm = avatar.LeftArm :: AvatarRig.ArmChain
				t.expect((avatar.World[arm.Hand].Position - target).Magnitude).toBeLessThan(0.05)
				-- the barrel across the body (pointing left of ahead), never at the ground
				local barrel = avatar.World[avatar.UpperTorso]:VectorToObjectSpace(grip.LookVector)
				t.expect(barrel.X).toBeLessThan(-0.3)
				t.expect(barrel.Y).toBeGreaterThan(-0.35)
				cleanup()
			end
		end)

		t.it("keeps the old hip carry standing, and lets go while the controller turns the gun", function()
			local puppet, avatar, cleanup = run("InkAK", 0)
			local target = handguard(puppet, avatar)
			local arm = avatar.LeftArm :: AvatarRig.ArmChain
			t.expect((avatar.World[arm.Hand].Position - target).Magnitude).toBeGreaterThan(0.5)
			cleanup()
			local turned, turnedAvatar, cleanupTurned = run("InkAK", RUN, function(p)
				p.GunOffsetHeld = true
			end)
			local turnedTarget = handguard(turned, turnedAvatar)
			local turnedArm = turnedAvatar.LeftArm :: AvatarRig.ArmChain
			t.expect((turnedAvatar.World[turnedArm.Hand].Position - turnedTarget).Magnitude).toBeGreaterThan(0.3)
			cleanupTurned()
		end)

		-- (2026-11-10, weapon inspect build; reference/weapon_inspect) the Showcase inspect as everyone else sees it:
		-- pinned on its first long look (the left side), where the chest hold is fully up and the free hand is on the gun
		t.it("(2026-11-10) holds the gun level in front of the chest for the Showcase inspect, the free hand on it", function()
			for _, weaponId in { "InkAK", "InkSniper" } do
				for _, speed in { 0, RUN } do
					local preset = InspectShow.presetFor(weaponId) or "Rifle"
					local look = InspectShow.Presets[preset].Beats.LeftLook
					local puppet, avatar, cleanup = run(weaponId, speed, function(p)
						p.Animator:PlayAction("Inspect", { Elapsed = look, Preset = preset, Weapon = weaponId, Hold = true })
					end)
					local kid = puppet.Animator.Kid
					t.expect(kid.InspectShow).toBeCloseTo(1, 1e-6)
					local torso = avatar.World[avatar.UpperTorso]
					local chest = InspectConfig.Showcase.Chest
					local half = avatar.Skeleton.Parts[avatar.UpperTorso].Size.Z / 2
					local anchor = torso * CFrame.new(chest.Side, chest.Height, -(half + chest.Front))
					local grip = avatar.World[avatar.RightHand] * avatar.GripOffset
					t.expect((grip.Position - anchor.Position).Magnitude).toBeLessThan(0.08)
					-- level, the barrel straight ahead: the turn itself rides on top in the hand (applyInspectGun)
					local barrel = torso:VectorToObjectSpace((grip * InspectShow.barrel(weaponId)).LookVector)
					t.expect(barrel.Z).toBeLessThan(-0.98)
					-- the free hand is on its place on the TURNED gun
					t.expect(kid.InspectLeft).toBeCloseTo(1, 1e-3)
					local arm = avatar.LeftArm :: AvatarRig.ArmChain
					local target = (grip * kid.InspectGun):PointToWorldSpace(puppet._gunSupport)
					t.expect((avatar.World[arm.Hand].Position - target).Magnitude).toBeLessThan(0.08)
					cleanup()
				end
			end
		end)

		t.it("(2026-11-10) leaves the hip hold alone without an inspect, and a pistol's inspect is one-handed", function()
			local puppet, avatar, cleanup = run("InkAK", 0)
			t.expect(puppet.Animator.Kid.InspectShow).toBe(0)
			local torso = avatar.World[avatar.UpperTorso]
			local grip = avatar.World[avatar.RightHand] * avatar.GripOffset
			t.expect(torso:PointToObjectSpace(grip.Position).X).toBeGreaterThan(1) -- out at the side: the standing hold
			cleanup()
			local preset = InspectShow.presetFor("InkPistol") or "Pistol"
			local pistol, _, cleanupPistol = run("InkPistol", 0, function(p)
				p.Animator:PlayAction("Inspect", { Elapsed = 1.2, Preset = preset, Weapon = "InkPistol", Hold = true })
			end)
			t.expect(pistol.Animator.Kid.InspectShow).toBeCloseTo(1, 1e-6)
			t.expect(pistol.Animator.Kid.InspectLeft).toBe(0)
			cleanupPistol()
		end)

		t.it("gives no support point to a gun without a barrel (the grenade)", function()
			local puppet, _, cleanup = run("InkGrenade", 0)
			t.expect(puppet._gunSupport).toBeNil()
			cleanup()
		end)
	end)
end
