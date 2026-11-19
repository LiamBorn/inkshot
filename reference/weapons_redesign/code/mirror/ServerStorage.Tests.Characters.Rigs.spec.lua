--!strict
-- Tests for the rig contract (Chat 18 / 18B): the squid and gear specs, the kid animation skeleton
-- (bones only: the kid is the player's avatar), RigBuilder instances, RigSolver.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GearRig = require(ReplicatedStorage.Shared.Characters.GearRig)
local KidRig = require(ReplicatedStorage.Shared.Characters.KidRig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local RigBuilder = require(ReplicatedStorage.Shared.Characters.RigBuilder)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local RigSolver = require(ReplicatedStorage.Shared.Characters.RigSolver)
local SquidRig = require(ReplicatedStorage.Shared.Characters.SquidRig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local BUDGET = { Squid = 16, Tank = 8, Weapon = 4 }

local function palette(): RigBuilder.Palette
	local grey = Color3.fromRGB(128, 128, 128)
	return {
		Ink = Color3.fromRGB(170, 230, 24),
		InkDark = grey,
		InkLight = grey,
		Dark = grey,
		EyeWhite = grey,
		Pupil = grey,
		Glass = grey,
		Metal = grey,
		MetalDark = grey,
	}
end

-- World-space vertical extent of the built rig at rest (min, max Y) from part bounds.
local function verticalExtent(built: RigBuilder.BuiltRig): (number, number)
	local low, high = math.huge, -math.huge
	for _, part in built.Parts do
		local cf, size = part.CFrame, part.Size
		for _, corner in { Vector3.new(1, 1, 1), Vector3.new(-1, -1, -1), Vector3.new(1, -1, 1), Vector3.new(-1, 1, -1) } do
			local y = (cf * CFrame.new(size * corner * 0.5)).Y
			low = math.min(low, y)
			high = math.max(high, y)
		end
	end
	return low, high
end

return function(t: TestKit.Context)
	for _, rig in { { Name = "Squid", Spec = SquidRig.Spec }, { Name = "Tank", Spec = GearRig.Tank }, { Name = "Weapon", Spec = GearRig.Weapon } } do
		t.describe(rig.Name .. " spec", function()
			t.it("is valid (unique names, parents first, known bones and parts)", function()
				local ok, problem = RigBuilder.validate(rig.Spec)
				if not ok then
					t.fail(tostring(problem))
				end
			end)

			t.it("stays within the part budget", function()
				t.expect(#rig.Spec.Parts).toBeLessThanOrEqual((BUDGET :: any)[rig.Name])
			end)

			t.it("builds anchored parts that can never touch gameplay", function()
				local built = RigBuilder.build(rig.Spec, palette())
				t.expect(#built.Parts).toBe(#rig.Spec.Parts)
				for index, part in built.Parts do
					t.expect(part.Anchored).toBe(true)
					t.expect(part.CanCollide).toBe(false)
					t.expect(part.CanQuery).toBe(false)
					t.expect(part.CanTouch).toBe(false)
					t.expect(part.Massless).toBe(true)
					t.expect(built.Meshes[index].Parent).toBe(part)
				end
				for _, attachment in rig.Spec.Attachments do
					t.expect(built.Attachments[attachment.Name]).never.toBeNil()
				end
				built.Model:Destroy()
			end)
		end)
	end

	t.describe("kid skeleton", function()
		t.it("is a valid bone hierarchy with no geometry of its own (the kid is the player's avatar)", function()
			local ok, problem = RigBuilder.validate(KidRig.Spec)
			if not ok then
				t.fail(tostring(problem))
			end
			t.expect(#KidRig.Spec.Parts).toBe(0)
			t.expect(KidRig.BoneCount).toBe(17)
			for _, name in { "Pelvis", "Chest", "Head", "ShoulderR", "ElbowR", "HandR", "HipL", "KneeL", "AnkleL" } do
				t.expect(KidRig.BoneIndex[name]).never.toBeNil()
			end
		end)
	end)

	t.describe("proportions", function()
		t.it("the squid stands on the origin and is about as tall as the gameplay squid (2.2 studs)", function()
			local built = RigBuilder.build(SquidRig.Spec, palette())
			local low, high = verticalExtent(built)
			t.expect(low).toBeCloseTo(0, 0.15)
			t.expect(high).toBeGreaterThan(PlayerConfig.Body.SquidHeight * 0.95)
			t.expect(high).toBeLessThan(PlayerConfig.Body.SquidHeight * 1.2)
			built.Model:Destroy()
		end)

		t.it("the weapon grip points the barrel forward (-Z) with its top up (+Y)", function()
			local built = RigBuilder.build(GearRig.Weapon, palette())
			local grip = built.Attachments[RigContract.Attachments.WeaponGrip]
			local muzzle = built.Attachments[RigContract.Attachments.Muzzle]
			t.expect(grip.Parent).toBe(built.Parts[built.PartIndex.WeaponBody])
			t.expect(grip.WorldCFrame.LookVector:Dot(Vector3.new(0, 0, -1))).toBeGreaterThan(0.99)
			t.expect(grip.WorldCFrame.UpVector:Dot(Vector3.yAxis)).toBeGreaterThan(0.99)
			-- the muzzle sits in front of the grip, at the barrel tip
			t.expect(muzzle.WorldPosition.Z).toBeLessThan(grip.WorldPosition.Z - 1.5)
			built.Model:Destroy()
		end)

		t.it("the tank's ink column is the fill part and the Back attachment is on the glass", function()
			local built = RigBuilder.build(GearRig.Tank, palette())
			local ink = built.Parts[built.PartIndex.TankInk]
			t.expect(ink.Size.X).toBeCloseTo(GearRig.TankInkHeight, 1e-4) -- cylinder axis along X
			t.expect(built.Attachments[RigContract.Attachments.Back].Parent).toBe(built.Parts[built.PartIndex.TankGlass])
			built.Model:Destroy()
		end)
	end)

	t.describe("RigSolver", function()
		t.it("reproduces the rest pose with a zero pose", function()
			local built = RigBuilder.build(SquidRig.Spec, palette())
			local pose = RigSolver.newPose(SquidRig.BoneCount)
			local bones, parts = {}, {}
			RigSolver.solve(built, pose, bones, parts)
			for index, part in built.Parts do
				t.expect((parts[index].Position - part.Position).Magnitude).toBeLessThan(1e-4)
			end
			built.Model:Destroy()
		end)

		t.it("places parts under a base CFrame and scales positions about the origin", function()
			local built = RigBuilder.build(SquidRig.Spec, palette())
			local pose = RigSolver.newPose(SquidRig.BoneCount)
			local bones, formParts = {}, {}
			RigSolver.solve(built, pose, bones, formParts)
			local base = CFrame.new(10, 5, -3) * CFrame.Angles(0, 0.7, 0)
			local outParts, outCFrames, scales = {}, {}, {}
			local count = RigSolver.place(built, formParts, base, 1, 1, 1, {}, scales, {}, outParts, outCFrames, 0)
			t.expect(count).toBe(#built.Parts)
			local mantle = built.PartIndex.Mantle
			for index, part in outParts do
				if part == built.Parts[mantle] then
					t.expect((outCFrames[index].Position - (base * formParts[mantle]).Position).Magnitude).toBeLessThan(1e-5)
				end
			end
			-- squash to half height: the mantle comes down to half its height, meshes shrink in Y
			count = RigSolver.place(built, formParts, CFrame.identity, 1, 0.5, 1, {}, scales, {}, outParts, outCFrames, 0)
			for index, part in outParts do
				if part == built.Parts[mantle] then
					t.expect(outCFrames[index].Y).toBeCloseTo(formParts[mantle].Y * 0.5, 1e-5)
				end
			end
			local stretched = built.Meshes[mantle].Scale
			t.expect(math.min(stretched.X, stretched.Y, stretched.Z)).toBeLessThan(0.75)
			-- hidden parts are skipped
			local visible = {}
			for index = 1, #built.Parts do
				visible[index] = index ~= mantle
			end
			count = RigSolver.place(built, formParts, CFrame.identity, 1, 1, 1, visible, scales, {}, outParts, outCFrames, 0)
			t.expect(count).toBe(#built.Parts - 1)
			built.Model:Destroy()
		end)
	end)
end
