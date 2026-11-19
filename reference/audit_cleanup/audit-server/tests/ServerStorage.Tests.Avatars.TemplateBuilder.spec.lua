--!strict
-- Tests for AvatarService/TemplateBuilder (Chat 18B): description clamping, generated avatars,
-- the sanitiser, height normalisation, accessory limits and template finalisation. Synthetic
-- models (the code-built Mannequin plus hand-made accessories), Edit mode, no web calls.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig)
local AvatarRig = require(ReplicatedStorage.Shared.Characters.AvatarRig)
local Mannequin = require(ReplicatedStorage.Shared.Characters.Mannequin)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local TemplateBuilder = require(ServerScriptService.Server.Services.AvatarService.TemplateBuilder)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ATTR = RigContract.TemplateAttributes

local function addAccessory(model: Model, name: string, partName: string?, size: Vector3, offset: CFrame, kind: Enum.AccessoryType?): Accessory
	local accessory = Instance.new("Accessory")
	accessory.Name = name
	accessory.AccessoryType = kind or Enum.AccessoryType.Hat
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = size
	local part = if partName then model:FindFirstChild(partName) :: BasePart else nil
	handle.CFrame = if part then part.CFrame * offset else offset
	handle.Parent = accessory
	if part then
		local weld = Instance.new("Weld")
		weld.Name = "AccessoryWeld"
		weld.Part0 = handle
		weld.Part1 = part
		weld.C0 = CFrame.identity
		weld.C1 = offset
		weld.Parent = handle
	end
	accessory.Parent = model
	return accessory
end

local function info(id: number): TemplateBuilder.Info
	return { CombatantId = id, UserId = 0, Kind = "Bot", Source = "Generated" }
end

return function(t: TestKit.Context)
	t.describe("description", function()
		t.it("clamps body scales into the configured narrow ranges and leaves the rest alone", function()
			local description = Instance.new("HumanoidDescription")
			description.HeightScale = 1.3
			description.WidthScale = 0.5
			description.BodyTypeScale = 1
			description.HeadScale = 1
			description.DepthScale = 0.9
			description.ProportionScale = 0.2
			local changed = TemplateBuilder.clampDescription(description)
			table.sort(changed)
			t.expect(changed).toEqual({ "BodyTypeScale", "HeightScale", "WidthScale" })
			t.expect(description.HeightScale).toBeCloseTo(AvatarConfig.Scales.HeightScale.Max, 1e-4)
			t.expect(description.WidthScale).toBeCloseTo(AvatarConfig.Scales.WidthScale.Min, 1e-4)
			t.expect(description.BodyTypeScale).toBeCloseTo(AvatarConfig.Scales.BodyTypeScale.Max, 1e-4)
			t.expect(description.HeadScale).toBeCloseTo(1, 1e-4)
			t.expect(#TemplateBuilder.clampDescription(description)).toBe(0) -- idempotent
			description:Destroy()
		end)

		t.it("strips animation packages (the puppets never use Roblox animations)", function()
			local description = Instance.new("HumanoidDescription")
			description.IdleAnimation = 12946311200
			description.RunAnimation = 10921261968
			local changed = TemplateBuilder.stripAnimations(description)
			table.sort(changed)
			t.expect(changed).toEqual({ "IdleAnimation", "RunAnimation" })
			t.expect(description.IdleAnimation).toBe(0)
			t.expect(description.RunAnimation).toBe(0)
			t.expect(description.WalkAnimation).toBe(0)
			t.expect(#TemplateBuilder.stripAnimations(description)).toBe(0) -- idempotent
			description:Destroy()
		end)

		t.it("generates deterministic avatars per seed with varied colours", function()
			local a = TemplateBuilder.generatedDescription(4242)
			local b = TemplateBuilder.generatedDescription(4242)
			t.expect(a.TorsoColor).toBe(b.TorsoColor)
			t.expect(a.HeadColor).toBe(b.HeadColor)
			t.expect(a.LeftLegColor).toBe(b.LeftLegColor)
			t.expect(a.HeadColor).toBe(a.LeftArmColor) -- skin head and arms
			local shirts: { [string]: boolean } = {}
			local distinct = 0
			for seed = 1, 20 do
				local description = TemplateBuilder.generatedDescription(seed)
				local key = tostring(description.TorsoColor)
				if not shirts[key] then
					shirts[key] = true
					distinct += 1
				end
				description:Destroy()
			end
			t.expect(distinct).toBeGreaterThanOrEqual(4)
			a:Destroy()
			b:Destroy()
		end)
	end)

	t.describe("sanitize", function()
		t.it("removes scripts, sounds and effects and makes every part inert", function()
			local model = Mannequin.build()
			local head = model:FindFirstChild("Head") :: BasePart
			local animate = Instance.new("LocalScript")
			animate.Name = "Animate"
			animate.Parent = model
			local health = Instance.new("Script")
			health.Name = "Health"
			health.Parent = model
			Instance.new("ModuleScript").Parent = animate
			Instance.new("Sound").Parent = head
			Instance.new("ForceField").Parent = model
			Instance.new("PointLight").Parent = head
			local hat = addAccessory(model, "Hat", "Head", Vector3.new(1.2, 0.6, 1.2), CFrame.new(0, 0.8, 0))
			Instance.new("ParticleEmitter").Parent = hat:FindFirstChild("Handle")
			local handle = hat:FindFirstChild("Handle") :: BasePart
			handle.CanCollide = true
			handle.CanTouch = true
			local removed = TemplateBuilder.sanitize(model)
			t.expect(removed).toBeGreaterThanOrEqual(6)
			for _, descendant in model:GetDescendants() do
				t.expect(descendant:IsA("LuaSourceContainer")).toBe(false)
				t.expect(descendant:IsA("Sound") or descendant:IsA("ForceField") or descendant:IsA("Light") or descendant:IsA("ParticleEmitter")).toBe(false)
				if descendant:IsA("BasePart") then
					t.expect(descendant.CanCollide).toBe(false)
					t.expect(descendant.CanQuery).toBe(false)
					t.expect(descendant.CanTouch).toBe(false)
					t.expect(descendant.Massless).toBe(true)
				end
			end
			local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
			t.expect(humanoid.DisplayDistanceType).toBe(Enum.HumanoidDisplayDistanceType.None)
			t.expect(humanoid.HealthDisplayType).toBe(Enum.HumanoidHealthDisplayType.AlwaysOff)
			t.expect(humanoid.EvaluateStateMachine).toBe(false)
			t.expect(humanoid.RequiresNeck).toBe(false)
			t.expect(humanoid.BreakJointsOnDeath).toBe(false)
			t.expect(humanoid.AutomaticScalingEnabled).toBe(false)
			model:Destroy()
		end)
	end)

	t.describe("normalize", function()
		t.it("scales any body to the one kid height (feet offset and legs follow)", function()
			for _, start in { 1, 2, 0.7 } do
				local model = Mannequin.build()
				if start ~= 1 then
					model:ScaleTo(start)
				end
				local skeleton, factor, why = TemplateBuilder.normalize(model, AvatarConfig.BodyHeight)
				t.expect(why).toBeNil()
				local s = skeleton :: AvatarRig.Skeleton
				t.expect(s.BodyHeight).toBeCloseTo(AvatarConfig.BodyHeight, 1e-3)
				t.expect(factor).toBeCloseTo(AvatarConfig.BodyHeight / (Mannequin.BodyHeight * start), 1e-3)
				t.expect(s.FeetOffset).toBeCloseTo(Mannequin.FeetOffset * AvatarConfig.BodyHeight / Mannequin.BodyHeight, 1e-3)
				t.expect(s.LegScale).toBeCloseTo(1.7 / 1.5 * AvatarConfig.BodyHeight / Mannequin.BodyHeight, 1e-3)
				model:Destroy()
			end
		end)

		t.it("rejects implausible bodies", function()
			local model = Mannequin.build()
			model:ScaleTo(0.1)
			local skeleton, _, why = TemplateBuilder.normalize(model, AvatarConfig.BodyHeight)
			t.expect(skeleton).toBeNil()
			t.expect(why).toContain("implausible")
			model:Destroy()
		end)
	end)

	t.describe("accessories", function()
		t.it("keeps normal accessories and drops back items, giants, far-reaching and unwelded ones", function()
			local model = Mannequin.build()
			local skeleton = TemplateBuilder.normalize(model, AvatarConfig.BodyHeight) :: AvatarRig.Skeleton
			addAccessory(model, "Beanie", "Head", Vector3.new(1.3, 0.7, 1.3), CFrame.new(0, 0.75, 0))
			addAccessory(model, "Glasses", "Head", Vector3.new(1.2, 0.3, 0.3), CFrame.new(0, 0.1, -0.6), Enum.AccessoryType.Face)
			addAccessory(model, "Backpack", "UpperTorso", Vector3.new(1.2, 1.4, 0.8), CFrame.new(0, 0, 0.9), Enum.AccessoryType.Back)
			addAccessory(model, "GiantHat", "Head", Vector3.new(9, 6, 9), CFrame.new(0, 3, 0))
			addAccessory(model, "Antenna", "Head", Vector3.new(0.2, 0.4, 0.2), CFrame.new(0, 4.5, 0))
			addAccessory(model, "Wings", "UpperTorso", Vector3.new(1, 1, 1), CFrame.new(3.5, 0, 0.5), Enum.AccessoryType.Shoulder)
			addAccessory(model, "Loose", nil, Vector3.new(1, 1, 1), CFrame.new(0, 3, 0))
			local dropped, top = TemplateBuilder.dropAccessories(model, skeleton)
			t.expect(dropped).toBe(5)
			local kept: { string } = {}
			for _, child in model:GetChildren() do
				if child:IsA("Accessory") then
					table.insert(kept, child.Name)
				end
			end
			table.sort(kept)
			t.expect(kept).toEqual({ "Beanie", "Glasses" })
			-- the beanie rises above the head: the highest point includes it
			t.expect(top).toBeGreaterThan(skeleton.BodyHeight + 0.2)
			model:Destroy()
		end)

		t.it("removes parts that are not attached to the body", function()
			local model = Mannequin.build()
			local skeleton = TemplateBuilder.normalize(model, AvatarConfig.BodyHeight) :: AvatarRig.Skeleton
			local loose = Instance.new("Part")
			loose.Name = "Loose"
			loose.Parent = model
			local attached = Instance.new("Part")
			attached.Name = "Attached"
			attached.Parent = model
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = attached
			weld.Part1 = model:FindFirstChild("UpperTorso") :: BasePart
			weld.Parent = attached
			t.expect(TemplateBuilder.removeLooseParts(model, skeleton)).toBe(1)
			t.expect(model:FindFirstChild("Loose")).toBeNil()
			t.expect(model:FindFirstChild("Attached")).never.toBeNil()
			model:Destroy()
		end)
	end)

	t.describe("prepare / finalize", function()
		t.it("produces a ready template: anchored body, disabled joints, welded accessories, attributes", function()
			local model = Mannequin.build()
			addAccessory(model, "Beanie", "Head", Vector3.new(1.3, 0.7, 1.3), CFrame.new(0, 0.75, 0))
			local template, why = TemplateBuilder.prepare(model, info(12), { 111, 222 })
			t.expect(why).toBeNil()
			local built = template :: Model
			t.expect(built.Name).toBe("12")
			t.expect(built:GetAttribute(ATTR.Ready)).toBe(true)
			t.expect(built:GetAttribute(ATTR.CombatantId)).toBe(12)
			t.expect(built:GetAttribute(ATTR.Kind)).toBe("Bot")
			t.expect(built:GetAttribute(ATTR.AccessoryIds)).toBe("111,222")
			t.expect(built:GetAttribute(ATTR.AccessoryCount)).toBe(1)
			t.expect(built:GetAttribute(ATTR.DroppedAccessories)).toBe(0)
			t.expect(built:GetAttribute(ATTR.BodyHeight)).toBeCloseTo(AvatarConfig.BodyHeight, 1e-3)
			local parts = 0
			for _, descendant in built:GetDescendants() do
				if descendant:IsA("BasePart") then
					parts += 1
					if descendant.Name == "Handle" then
						t.expect(descendant.Anchored).toBe(false)
					else
						t.expect(descendant.Anchored).toBe(true)
					end
				elseif descendant:IsA("Motor6D") then
					t.expect(descendant.Enabled).toBe(false)
				end
			end
			t.expect(built:GetAttribute(ATTR.PartCount)).toBe(parts)
			t.expect((built:GetAttribute(ATTR.TopHeight) :: number) > AvatarConfig.BodyHeight).toBe(true)
			t.expect(built.PrimaryPart).toBe(built:FindFirstChild("HumanoidRootPart"))
			built:Destroy()
		end)

		t.it("builds the last-resort mannequin template without yielding", function()
			local template = TemplateBuilder.buildMannequin({ CombatantId = 0, UserId = 0, Kind = "Default", Source = "Mannequin" }, 3)
			t.expect(template.Name).toBe(RigContract.DefaultTemplateName)
			t.expect(template:GetAttribute(ATTR.Source)).toBe("Mannequin")
			t.expect(template:GetAttribute(ATTR.Ready)).toBe(true)
			local colors = TemplateBuilder.generatedColors(3)
			t.expect((template:FindFirstChild("UpperTorso") :: BasePart).Color).toBe(colors.Shirt)
			template:Destroy()
		end)
	end)
end
