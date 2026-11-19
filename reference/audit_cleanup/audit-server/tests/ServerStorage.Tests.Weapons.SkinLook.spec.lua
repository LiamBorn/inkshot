--!strict
--[[
	SkinLook (weapon showroom, stream A, 2026-10-08): skins render. The pure writes helper; apply / replace /
	Default on a clone of a real gun (every property restored exactly, added instances removed, an authored
	SurfaceAppearance kept aside and given back, decor placed at the Grip); every catalog skin has a valid look in
	ReplicatedStorage.WeaponSkins; LobbyController.WeaponModels.clone and CharacterVisualController.Puppet:
	SetWeaponModel draw it (the decor rides the grip and hides with the gun). (skin crates build, helper A, 2026-10-12) The
	catalog skins are the 2 Koi skins and the 36 crate skins (placeholder looks): each one must visibly change both halves.
	(Koi Crate, helper KA, 2026-10-12) now 2 + 48: the Koi Crate's 12 Koi Garden skins have placeholder looks too.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Mannequin = require(ReplicatedStorage.Shared.Characters.Mannequin)
local SkinLook = require(ReplicatedStorage.Shared.Weapons.SkinLook)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Puppet = require(Controllers.CharacterVisualController.Puppet)
local WeaponModels = require(Controllers.LobbyController.WeaponModels)

local ID = CharacterState.Id
local FEET = Vector3.new(0, 100, 0)
local DT = 1 / 60
local RED = Color3.fromRGB(255, 0, 0)
local GREEN = Color3.fromRGB(0, 255, 0)
local BLUE = Color3.fromRGB(0, 0, 255)
local DECOR_AT = CFrame.new(0, 0.5, -1) * CFrame.Angles(0, 0, math.rad(30))

local function gun(itemId: string): Model
	local model = (ReplicatedStorage:FindFirstChild("WeaponModels") :: Instance):FindFirstChild(itemId) :: Model
	return model:Clone()
end

-- Everything a look may touch, per descendant, to compare a model before and after.
local function snapshot(model: Model): { [string]: any }
	local rows: { [string]: any } = {}
	for _, item in model:GetDescendants() do
		local row: { [string]: any } = { Class = item.ClassName, Attributes = item:GetAttributes(), Parent = item.Parent and item.Parent.Name }
		if item:IsA("BasePart") then
			row.Color = item.Color:ToHex()
			row.Material = item.Material.Name
			row.MaterialVariant = item.MaterialVariant
			row.Reflectance = item.Reflectance
			row.CFrame = { item.CFrame:GetComponents() }
			if item:IsA("MeshPart") then
				row.TextureID = item.TextureID
			end
		end
		rows[item:GetFullName()] = row
	end
	rows["<model>"] = { Attributes = model:GetAttributes(), Count = #model:GetDescendants() }
	return rows
end

local function added(model: Model): { Instance }
	local list: { Instance } = {}
	for _, item in model:GetDescendants() do
		if item:GetAttribute(SkinLook.AddedAttribute) == true then
			table.insert(list, item)
		end
	end
	return list
end

local function partLook(parent: Instance, name: string, attributes: { [string]: any }): Configuration
	local look = Instance.new("Configuration")
	look.Name = name
	for key, value in attributes do
		look:SetAttribute(key, value)
	end
	look.Parent = parent
	return look
end

-- Two test looks for the Ink AK, outside ReplicatedStorage: TestA (both halves, a SurfaceAppearance, a decor
-- part) and TestB (the Dark half only).
local function testLooks(): Folder
	local looks = Instance.new("Folder")
	looks.Name = "TestWeaponSkins"
	local a = Instance.new("Folder")
	a.Name = "TestA"
	a:SetAttribute("ItemId", "InkAK")
	partLook(a, "Dark", { Color = RED, Material = "Neon", TextureID = "" })
	local ivory = partLook(a, "Ivory", { Color = GREEN, Reflectance = 0.5 })
	local appearance = Instance.new("SurfaceAppearance")
	appearance:SetAttribute("Probe", "TestA")
	appearance.Parent = ivory
	local decor = Instance.new("Folder")
	decor.Name = SkinLook.DecorName
	local part = Instance.new("Part")
	part.Name = "TestDecor"
	part.Size = Vector3.new(0.1, 0.1, 0.1)
	part.CFrame = DECOR_AT
	part.CanCollide = true -- apply makes decor non-colliding
	part.Parent = decor
	decor.Parent = a
	a.Parent = looks
	local b = Instance.new("Folder")
	b.Name = "TestB"
	b:SetAttribute("ItemId", "InkAK")
	partLook(b, "Dark", { Color = BLUE, Material = "SmoothPlastic" })
	b.Parent = looks
	return looks
end

return function(t: TestKit.Context)
	t.describe("SkinLook.writesOf (pure)", function()
		t.it("keeps known attributes of the right type, maps material names and clamps reflectance", function()
			local writes = SkinLook.writesOf({
				Color = RED,
				Material = "Foil",
				TextureID = "",
				Reflectance = 3,
				MaterialVariant = 5, -- wrong type
				Bogus = true, -- not a look attribute
			})
			t.expect(writes).toEqual({ Color = RED, Material = Enum.Material.Foil, TextureID = "", Reflectance = 1 })
			t.expect(SkinLook.writesOf({ Material = "NotAMaterial", Color = "red" })).toEqual({})
			t.expect(SkinLook.writesOf({})).toEqual({})
			t.expect(SkinLook.writesOf({ Reflectance = -1, MaterialVariant = "Gold" })).toEqual({ Reflectance = 0, MaterialVariant = "Gold" })
			t.expect(SkinLook.Properties).toEqual({ "Color", "Material", "MaterialVariant", "Reflectance", "TextureID" })
		end)

		t.it("finds no look for Default, nil or an empty id; finds a look in the given folder", function()
			local looks = testLooks()
			t.expect(SkinLook.find(nil)).toBeNil()
			t.expect(SkinLook.find("Default")).toBeNil()
			t.expect(SkinLook.find("")).toBeNil()
			t.expect(SkinLook.find("TestA", looks)).toBe(looks:FindFirstChild("TestA"))
			t.expect(SkinLook.find("TestA")).toBeNil() -- not in ReplicatedStorage.WeaponSkins
			looks:Destroy()
		end)
	end)

	t.describe("SkinLook.apply", function()
		t.it("draws a look, replaces it, and Default brings back the authored model exactly", function()
			local looks = testLooks()
			local model = gun("InkAK")
			model:PivotTo(CFrame.new(10, 20, 30) * CFrame.Angles(0, 1, 0.2))
			local grip = model.PrimaryPart :: BasePart
			local authored = snapshot(model)
			local dark = model:FindFirstChild("Dark") :: MeshPart
			local ivory = model:FindFirstChild("Ivory") :: MeshPart
			local palette = dark.TextureID
			t.expect(#palette > 0).toBe(true)

			for _ = 1, 2 do -- the same look twice: idempotent
				t.expect(SkinLook.apply(model, "TestA", looks)).toBe(true)
				t.expect(SkinLook.current(model)).toBe("TestA")
				t.expect(dark.Color).toBe(RED)
				t.expect(dark.Material).toBe(Enum.Material.Neon)
				t.expect(dark.TextureID).toBe("")
				t.expect(ivory.Color).toBe(GREEN)
				t.expect(ivory.Reflectance).toBe(0.5)
				t.expect(ivory.TextureID).toBe(palette) -- not part of TestA's Ivory look
				t.expect(#added(model)).toBe(2) -- the SurfaceAppearance and the decor part, once each
				local appearance = ivory:FindFirstChildOfClass("SurfaceAppearance") :: SurfaceAppearance
				t.expect(appearance:GetAttribute("Probe")).toBe("TestA")
				local decor = model:FindFirstChild("TestDecor") :: BasePart
				t.expect(decor).never.toBeNil()
				t.expect((decor.CFrame.Position - (grip.CFrame * DECOR_AT).Position).Magnitude).toBeLessThan(1e-4)
				t.expect(decor.CFrame.LookVector:Dot((grip.CFrame * DECOR_AT).LookVector)).toBeGreaterThan(0.9999)
				t.expect(decor.Anchored).toBe(grip.Anchored)
				t.expect(decor.CanCollide or decor.CanQuery or decor.CanTouch).toBe(false)
			end

			-- another look: the first one is fully removed first (Dark's palette comes back under TestB's colour)
			t.expect(SkinLook.apply(model, "TestB", looks)).toBe(true)
			t.expect(SkinLook.current(model)).toBe("TestB")
			t.expect(dark.Color).toBe(BLUE)
			t.expect(dark.Material).toBe(Enum.Material.SmoothPlastic)
			t.expect(dark.TextureID).toBe(palette)
			t.expect(ivory.Color:ToHex()).toBe(authored[ivory:GetFullName()].Color)
			t.expect(ivory.Reflectance).toBe(authored[ivory:GetFullName()].Reflectance)
			t.expect(#added(model)).toBe(0)

			t.expect(SkinLook.apply(model, "Default", looks)).toBe(true)
			t.expect(SkinLook.current(model)).toBe("Default")
			t.expect(snapshot(model)).toEqual(authored)

			-- a skin without a look leaves the authored model (false), even after another look
			SkinLook.apply(model, "TestA", looks)
			t.expect(SkinLook.apply(model, "NoSuchLook", looks)).toBe(false)
			t.expect(snapshot(model)).toEqual(authored)
			SkinLook.apply(model, "TestA", looks)
			t.expect(SkinLook.apply(model, nil)).toBe(true)
			t.expect(snapshot(model)).toEqual(authored)
			model:Destroy()
			looks:Destroy()
		end)

		t.it("keeps an authored SurfaceAppearance aside while a look brings its own, then gives it back", function()
			local looks = testLooks()
			local look = looks:FindFirstChild("TestB") :: Instance
			local own = Instance.new("SurfaceAppearance")
			own:SetAttribute("Probe", "TestB")
			own.Parent = look:FindFirstChild("Dark")
			local model = gun("InkAK")
			local dark = model:FindFirstChild("Dark") :: MeshPart
			local authoredAppearance = Instance.new("SurfaceAppearance")
			authoredAppearance.Name = "Authored"
			authoredAppearance.Parent = dark
			local authored = snapshot(model)

			SkinLook.apply(model, "TestB", looks)
			local showing: { SurfaceAppearance } = {}
			for _, child in dark:GetChildren() do
				if child:IsA("SurfaceAppearance") then
					table.insert(showing, child)
				end
			end
			t.expect(#showing).toBe(1) -- only one may render: the look's
			t.expect(showing[1]:GetAttribute("Probe")).toBe("TestB")
			t.expect(authoredAppearance.Parent).toBe(dark:FindFirstChild(SkinLook.StashName))

			SkinLook.apply(model, "Default")
			t.expect(authoredAppearance.Parent).toBe(dark)
			t.expect(dark:FindFirstChild(SkinLook.StashName)).toBeNil()
			t.expect(snapshot(model)).toEqual(authored)
			model:Destroy()
			looks:Destroy()
		end)

		t.it("reports authoring problems", function()
			local looks = testLooks()
			local model = gun("InkAK")
			t.expect(SkinLook.problems(looks:FindFirstChild("TestA") :: Instance, model)).toEqual({})
			local bad = Instance.new("Folder")
			bad:SetAttribute("ItemId", "InkPistol")
			partLook(bad, "Barrel", { Color = RED })
			partLook(bad, "Dark", { Colour = RED, Material = "Plasma", Reflectance = "shiny" })
			Instance.new("Part").Parent = bad
			local problems = SkinLook.problems(bad, model)
			t.expect(#problems).toBe(6) -- ItemId, Barrel, Colour, Plasma, Reflectance type, the stray Part
			bad:Destroy()
			model:Destroy()
			looks:Destroy()
		end)
	end)

	t.describe("catalog skins", function()
		t.it("every catalog skin has a look in WeaponSkins that fits its weapon and changes how it looks", function()
			local count = 0
			for skinId, skin in ItemCatalog.Skins do
				count += 1
				local look = SkinLook.find(skinId)
				t.expect(look).never.toBeNil()
				local model = gun(skin.ItemId)
				t.expect(SkinLook.problems(look :: Instance, model)).toEqual({})
				local authored = snapshot(model)
				t.expect(SkinLook.apply(model, skinId)).toBe(true)
				t.expect(SkinLook.current(model)).toBe(skinId)
				local changed = 0
				for _, item in model:GetChildren() do
					if item:IsA("MeshPart") then
						local before = authored[item:GetFullName()]
						if before.Color ~= item.Color:ToHex() or before.Material ~= item.Material.Name or before.TextureID ~= item.TextureID then
							changed += 1
						end
					end
				end
				t.expect(changed).toBe(2) -- both halves of the gun
				SkinLook.apply(model, "Default")
				t.expect(snapshot(model)).toEqual(authored)
				model:Destroy()
			end
			t.expect(count).toBe(2 + #CrateConfig.Skins) -- the TEST BUNDLE's Koi skins + (skin crates) every crate skin
			t.expect(#CrateConfig.Skins).toBe(48) -- (Koi Crate, 2026-10-12) 4 crates x 12 skins: 2 + 48 catalog skins
		end)

		t.it("the Koi look: palette dropped, gold Metal trim, a koi badge (rim, disc, spot) on both sides", function()
			for _, entry in { { "InkAK_Koi", "InkAK" }, { "InkPistol_Koi", "InkPistol" } } do
				local model = gun(entry[2])
				SkinLook.apply(model, entry[1])
				local dark = model:FindFirstChild("Dark") :: MeshPart
				local ivory = model:FindFirstChild("Ivory") :: MeshPart
				t.expect(dark.TextureID).toBe("")
				t.expect(ivory.TextureID).toBe("")
				t.expect(ivory.Material).toBe(Enum.Material.Metal)
				local names: { string } = {}
				for _, part in added(model) do
					table.insert(names, part.Name)
					t.expect(part:IsA("BasePart")).toBe(true)
					-- on the gun: within its visible box around the grip
					t.expect(((model.PrimaryPart :: BasePart).CFrame:PointToObjectSpace((part :: BasePart).Position)).Magnitude).toBeLessThan(1.5)
				end
				table.sort(names)
				t.expect(names).toEqual({ "KoiBadgeLeft", "KoiBadgeRight", "KoiRimLeft", "KoiRimRight", "KoiSpotLeft", "KoiSpotRight" })
				model:Destroy()
			end
		end)
	end)

	t.describe("wiring", function()
		t.it("WeaponModels.clone draws the skin; Default and unknown skins stay as authored; same box", function()
			local plain = WeaponModels.clone("InkAK", nil) :: WeaponModels.Render
			local default = WeaponModels.clone("InkAK", "Default") :: WeaponModels.Render
			local unknown = WeaponModels.clone("InkAK", "NoSuchSkin") :: WeaponModels.Render
			local koi = WeaponModels.clone("InkAK", "InkAK_Koi") :: WeaponModels.Render
			t.expect(plain.Model:GetAttribute(SkinLook.Attribute)).toBeNil()
			t.expect(default.Model:GetAttribute(SkinLook.Attribute)).toBeNil()
			t.expect(unknown.Model:GetAttribute(SkinLook.Attribute)).toBeNil()
			t.expect(koi.Model:GetAttribute(SkinLook.Attribute)).toBe("InkAK_Koi")
			t.expect(#added(plain.Model)).toBe(0)
			local decor = added(koi.Model)
			t.expect(#decor).toBe(6)
			for _, part in decor do
				local basePart = part :: BasePart
				t.expect(basePart.Anchored).toBe(true)
				t.expect(basePart.CanCollide or basePart.CanQuery or basePart.CanTouch).toBe(false)
			end
			t.expect((koi.Size - plain.Size).Magnitude).toBeLessThan(1e-3) -- the badges sit inside the silhouette
			for _, render in { plain, default, unknown, koi } do
				render:Destroy()
			end
		end)

		t.it("Puppet:SetWeaponModel holds the skinned gun: decor rides the grip, hides with the gun, goes on Default", function()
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
			puppet:Assign(43, ID.KidGround)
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

			puppet:SetWeaponModel("InkAK", "InkAK_Koi")
			step(2)
			t.expect(puppet.WeaponSkin).toBe("InkAK_Koi")
			local held = puppet.Model:FindFirstChild("InkAK") :: Model
			t.expect(held).never.toBeNil()
			t.expect(held:GetAttribute(SkinLook.Attribute)).toBe("InkAK_Koi")
			t.expect((held:FindFirstChild("Dark") :: MeshPart).TextureID).toBe("")
			local grip = held.PrimaryPart :: BasePart
			local gripIndex = table.find(ctx.Parts, grip) :: number
			t.expect(gripIndex).never.toBeNil()
			local decor = added(held)
			t.expect(#decor).toBe(6)
			for _, part in decor do
				local basePart = part :: BasePart
				local index = table.find(ctx.Parts, basePart)
				t.expect(index).never.toBeNil()
				t.expect(basePart.LocalTransparencyModifier).toBe(0)
				local expected = ctx.CFrames[gripIndex] * grip.CFrame:ToObjectSpace(basePart.CFrame)
				t.expect((ctx.CFrames[index :: number].Position - expected.Position).Magnitude).toBeLessThan(1e-3)
			end

			-- the squid form hides the decor with the gun
			puppet.StateId = ID.SquidDry
			step(40)
			for _, part in decor do
				t.expect((part :: BasePart).LocalTransparencyModifier).toBe(1)
			end
			puppet.StateId = ID.KidGround
			step(40)

			-- back to Default: a fresh, authored model
			puppet:SetWeaponModel("InkAK", "Default")
			step(2)
			local plain = puppet.Model:FindFirstChild("InkAK") :: Model
			t.expect(plain).never.toBeNil()
			t.expect(plain:GetAttribute(SkinLook.Attribute)).toBeNil()
			t.expect(#added(plain)).toBe(0)
			t.expect((plain:FindFirstChild("Dark") :: MeshPart).TextureID).never.toBe("")
			puppet:Destroy()
			character:Destroy()
			template:Destroy()
		end)
	end)
end
