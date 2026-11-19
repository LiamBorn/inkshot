--!strict
-- Wave H ink backpack on puppets (Chat 32, CharacterVisualConfig.Backpack): a kid puppet wears a clone of
-- the backpack template scaled to Backpack.Height on its back instead of the code-built ink tank, every
-- part as authored (both canister halves, glass, liquid), the liquid in the ink colour with its height
-- following the tank fill; nil brings the tank back. Runs on a code-built template shaped like
-- Workspace.InkBackpack (no place assets needed) plus, when the place has it, the real one.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local Mannequin = require(ReplicatedStorage.Shared.Characters.Mannequin)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Puppet = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet)

local BACKPACK = CharacterVisualConfig.Backpack
local ID = CharacterState.Id
local FEET = Vector3.new(0, 140, 0)
local DT = 1 / 60
local PACK_PARTS = { "Canister_Ivory", "Canister_Dark", "Canister_Glass", "Canister_Liquid" }

-- A template like Workspace.InkBackpack: ~29 studs tall, four parts (sizes / offsets as authored).
local function fakeTemplate(): Model
	local model = Instance.new("Model")
	model.Name = "InkBackpack"
	local origin = Vector3.new(200, 45, 850)
	local function part(name: string, size: Vector3, offset: Vector3)
		local item = Instance.new("Part")
		item.Name = name
		item.Size = size
		item.CFrame = CFrame.new(origin + offset)
		item.Anchored = true
		item.Parent = model
	end
	part("Canister_Ivory", Vector3.new(23.4, 28.47, 14.84), Vector3.new(0, 2.87, 0.91))
	part("Canister_Dark", Vector3.new(23.58, 29.23, 15.43), Vector3.new(0, 2.24, 1.51))
	part("Canister_Glass", Vector3.new(14.21, 13.99, 11.93), Vector3.new(0, 0, 0))
	part("Canister_Liquid", Vector3.new(13.47, 9.7, 11.31), Vector3.new(0, -2.25, 0))
	return model
end

type Rig = {
	Puppet: any,
	Character: Model,
	Avatar: Model,
	Ctx: Puppet.FrameContext,
	Step: (frames: number) -> (),
}

local function newRig(): Rig
	local avatar = Mannequin.build()
	local puppet = Puppet.new()
	local character = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Shape = Enum.PartType.Ball
	root.Size = CharacterRig.GetColliderSize()
	root.CFrame = CFrame.new(FEET + Vector3.new(0, CharacterRig.GetFeetOffset(), 0))
	root.Anchored = true
	root.Parent = character
	puppet:Assign(77, ID.KidGround)
	puppet:SetTemplate(avatar)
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
	return { Puppet = puppet, Character = character, Avatar = avatar, Ctx = ctx, Step = step }
end

local function destroy(rig: Rig)
	rig.Puppet:Destroy()
	rig.Character:Destroy()
	rig.Avatar:Destroy()
end

-- The worn pack is the template at Height / (template height): every part's size scaled by it and the
-- parts placed (this frame) at the template's relative positions scaled by it.
local function expectScaled(t: TestKit.Context, rig: Rig, template: Model, pack: Model)
	local _, templateSize = template:GetBoundingBox()
	local scale = BACKPACK.Height / templateSize.Y
	local placed: { [string]: Vector3 } = {}
	local authored: { [string]: Vector3 } = {}
	for _, name in PACK_PARTS do
		local source = template:FindFirstChild(name) :: BasePart
		local worn = pack:FindFirstChild(name) :: BasePart
		t.expect((worn :: BasePart?) ~= nil).toBe(true)
		t.expect((worn.Size - source.Size * scale).Magnitude).toBeLessThan(1e-3)
		local index = table.find(rig.Ctx.Parts, worn)
		t.expect(index).never.toBeNil()
		placed[name] = rig.Ctx.CFrames[index :: number].Position
		authored[name] = source.Position
	end
	local wornSpan = (placed.Canister_Ivory - placed.Canister_Liquid).Magnitude
	local authoredSpan = (authored.Canister_Ivory - authored.Canister_Liquid).Magnitude
	t.expect(wornSpan).toBeCloseTo(authoredSpan * scale, 1e-3)
	-- on the kid's back: next to the torso, not at the template's place in the world
	t.expect((placed.Canister_Glass - FEET).Magnitude).toBeLessThan(8)
end

return function(t: TestKit.Context)
	t.it("wears the whole backpack scaled to the kid, instead of the tank", function()
		local rig = newRig()
		local puppet = rig.Puppet
		local template = fakeTemplate()
		rig.Step(30) -- past the spawn pop
		local color = Color3.fromRGB(40, 200, 90)
		puppet:SetInkColor(color)
		puppet:SetBackpack(template, "Default")
		rig.Step(3)
		local pack = puppet.Model:FindFirstChild("Backpack") :: Model
		t.expect(pack).never.toBeNil()
		t.expect(puppet.BackpackSkin).toBe("Default")
		local names: { [string]: boolean } = {}
		for _, item in pack:GetDescendants() do
			if item:IsA("BasePart") then
				names[item.Name] = true
				t.expect(table.find(rig.Ctx.Parts, item)).never.toBeNil()
				t.expect(item.LocalTransparencyModifier).toBe(0)
				t.expect(item.CanCollide or item.CanQuery or item.CanTouch).toBe(false)
			end
		end
		for _, name in PACK_PARTS do
			t.expect(names[name]).toBe(true) -- both canister halves, the glass and the liquid: one backpack
		end
		expectScaled(t, rig, template, pack)
		for _, part in puppet.Tank.Parts do
			t.expect(part.LocalTransparencyModifier).toBe(1) -- the code-built tank is hidden
		end
		local liquid = pack:FindFirstChild(BACKPACK.Liquid) :: BasePart
		t.expect(liquid.Color:ToHex()).toBe(color:ToHex())
		-- the liquid shows the tank level
		local fullHeight = liquid.Size.Y
		puppet.Animator:SetInkFill(0.25)
		rig.Step(60)
		t.expect(liquid.Size.Y).toBeLessThan(fullHeight * 0.6)
		t.expect(liquid.Size.Y).toBeGreaterThan(fullHeight * BACKPACK.LiquidMinFill * 0.99)
		-- squid form hides it with the kid
		puppet.StateId = ID.SquidDry
		rig.Step(40)
		t.expect(liquid.LocalTransparencyModifier).toBe(1)
		puppet.StateId = ID.KidGround
		rig.Step(40)
		t.expect(liquid.LocalTransparencyModifier).toBe(0)
		-- nil brings the tank back
		puppet:SetBackpack(nil)
		rig.Step(2)
		t.expect(puppet.Model:FindFirstChild("Backpack")).toBeNil()
		t.expect(puppet.BackpackSkin).toBeNil()
		local shown = 0
		for _, part in puppet.Tank.Parts do
			if part.LocalTransparencyModifier == 0 then
				shown += 1
			end
		end
		t.expect(shown).toBeGreaterThan(0)
		destroy(rig)
		template:Destroy()
	end)

	t.it("wears the place's own backpack model when the place has one", function()
		local source = ReplicatedStorage:FindFirstChild(BACKPACK.Template) or Workspace:FindFirstChild(BACKPACK.Source)
		if source == nil or not source:IsA("Model") then
			return -- a place built from git has no InkBackpack (place-only asset)
		end
		local rig = newRig()
		rig.Step(30)
		rig.Puppet:SetBackpack(source :: Model, nil)
		rig.Step(3)
		local pack = rig.Puppet.Model:FindFirstChild("Backpack") :: Model
		t.expect(pack).never.toBeNil()
		expectScaled(t, rig, source :: Model, pack)
		destroy(rig)
	end)
end
