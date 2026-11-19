--!strict
-- The Ivory arsenal's held models (2026-10-03): ReplicatedStorage.WeaponModels has a grip-centred model
-- (PrimaryPart "Grip", Grip.Muzzle on the -Z barrel) for each Ivory weapon and the grenade, and a
-- puppet holds its combatant's at the placeholder's grip instead of the placeholder
-- (Puppet:SetWeaponModel), hidden with the kid form.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Mannequin = require(ReplicatedStorage.Shared.Characters.Mannequin)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Puppet = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet)

local MODELLED = { "InkAK", "InkPistol", "InkBurstRifle", "InkShotgun", "InkSniper", "InkRPG" }
local ID = CharacterState.Id
local FEET = Vector3.new(0, 100, 0)
local DT = 1 / 60

local function meshesOf(model: Instance): { MeshPart }
	local list = {}
	for _, item in model:GetDescendants() do
		if item:IsA("MeshPart") then
			table.insert(list, item)
		end
	end
	return list
end

return function(t: TestKit.Context)
	t.it("has a grip-centred model with a muzzle for every Ivory weapon and the grenade", function()
		local folder = ReplicatedStorage:FindFirstChild("WeaponModels") :: Instance
		t.expect(folder).never.toBeNil()
		for _, id in MODELLED do
			local model = folder:FindFirstChild(id)
			t.expect(model ~= nil and model:IsA("Model")).toBe(true)
			local grip = (model :: Model).PrimaryPart :: BasePart
			t.expect((grip :: BasePart?) ~= nil and grip.Name == "Grip").toBe(true)
			local muzzle = grip:FindFirstChild("Muzzle")
			t.expect(muzzle ~= nil and muzzle:IsA("Attachment")).toBe(true)
			t.expect((muzzle :: Attachment).Position.Z < -1).toBe(true) -- the barrel points along -Z
			local meshes = meshesOf(model :: Model)
			t.expect(#meshes).toBe(2) -- the Ivory and Dark halves
			for _, mesh in meshes do
				t.expect(mesh.CanCollide or mesh.CanQuery or mesh.CanTouch).toBe(false)
			end
		end
		local grenade = (SubWeaponConfig.Subs :: any).InkGrenade.Visual.Model
		t.expect(folder:FindFirstChild(grenade)).never.toBeNil()
	end)

	t.it("holds the model at the grip instead of the placeholder and swaps it with the weapon", function()
		local template = Mannequin.build()
		local puppet = Puppet.new()
		local character = Instance.new("Model")
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Shape = Enum.PartType.Ball
		root.Size = CharacterRig.GetColliderSize()
		root.CFrame = CFrame.new(FEET + Vector3.new(0, CharacterRig.GetFeetOffset(), 0))
		root.Anchored = true
		root.Parent = character
		puppet:Assign(42, ID.KidGround)
		puppet:SetTemplate(template)
		puppet:SetCharacter(character, root)
		puppet.StateId = ID.KidGround
		local ctx: Puppet.FrameContext = { CameraPosition = FEET + Vector3.new(0, 3, 10), QualityScale = 1, Parts = {}, CFrames = {}, Count = 0 }
		local function step(frames: number)
			for _ = 1, frames do
				ctx.Count = 0
				table.clear(ctx.Parts)
				table.clear(ctx.CFrames)
				puppet:Step(DT, ctx)
			end
		end
		step(30) -- past the spawn pop
		local placeholderMuzzle = puppet:GetAttachment(RigContract.Attachments.Muzzle)

		puppet:SetWeaponModel("InkAK")
		step(2)
		t.expect(puppet.WeaponHidden).toBe(true)
		local held = puppet.Model:FindFirstChild("InkAK") :: Model
		t.expect(held).never.toBeNil()
		local grip = held.PrimaryPart :: BasePart
		local gripIndex = table.find(ctx.Parts, grip)
		t.expect(gripIndex).never.toBeNil()
		for _, mesh in meshesOf(held) do
			local index = table.find(ctx.Parts, mesh)
			t.expect(index).never.toBeNil()
			t.expect(mesh.LocalTransparencyModifier).toBe(0)
			-- placed at the grip's CFrame times the model's own offset
			local expected = ctx.CFrames[gripIndex :: number] * grip.CFrame:ToObjectSpace(mesh.CFrame)
			t.expect((ctx.CFrames[index :: number].Position - expected.Position).Magnitude).toBeLessThan(1e-3)
		end
		for _, part in puppet.Weapon.Parts do
			t.expect(part.LocalTransparencyModifier).toBe(1) -- the placeholder is hidden
		end
		t.expect(puppet:GetAttachment(RigContract.Attachments.Muzzle)).toBe(grip:FindFirstChild("Muzzle"))
		-- (wave H, Chat 32) the Ivory and Dark MeshParts are the two halves of ONE gun: both are held and
		-- shown, whatever skin id the slot carries (skins are plumbing for future variants)
		local function assertWhole(model: Model)
			local names: { [string]: boolean } = {}
			for _, mesh in meshesOf(model) do
				names[mesh.Name] = true
				t.expect(table.find(ctx.Parts, mesh)).never.toBeNil()
				t.expect(mesh.LocalTransparencyModifier).toBe(0)
			end
			t.expect(names.Ivory).toBe(true)
			t.expect(names.Dark).toBe(true)
			t.expect(#meshesOf(model)).toBe(2)
		end
		assertWhole(held)
		for _, skin in { "Default", "Dark", "Ivory", "SomeFutureSkin" } do
			puppet:SetWeaponModel("InkAK", skin)
			step(2)
			local skinned = puppet.Model:FindFirstChild("InkAK") :: Model
			t.expect(skinned).never.toBeNil()
			t.expect(puppet.WeaponSkin).toBe(skin)
			assertWhole(skinned)
		end

		-- a weapon change swaps the model; a weapon without a model brings the placeholder back
		puppet:SetWeaponModel("InkRPG")
		t.expect(puppet.Model:FindFirstChild("InkAK")).toBeNil()
		t.expect(puppet.Model:FindFirstChild("InkRPG")).never.toBeNil()
		puppet:SetWeaponModel("SwellRoller")
		step(1)
		t.expect(puppet.Model:FindFirstChild("InkRPG")).toBeNil()
		t.expect(puppet.WeaponHidden).toBe(false)
		t.expect(puppet:GetAttachment(RigContract.Attachments.Muzzle)).toBe(placeholderMuzzle)

		-- the squid form hides the held model with the kid
		puppet:SetWeaponModel("InkSniper")
		puppet.StateId = ID.SquidDry
		step(40)
		for _, mesh in meshesOf(puppet.Model:FindFirstChild("InkSniper") :: Model) do
			t.expect(mesh.LocalTransparencyModifier).toBe(1)
		end
		puppet:Destroy()
		character:Destroy()
		template:Destroy()
	end)
end
