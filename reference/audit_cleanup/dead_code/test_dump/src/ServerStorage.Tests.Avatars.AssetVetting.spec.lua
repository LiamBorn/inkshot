--!strict
-- Tests for AvatarService/AssetVetting (2026-11-06 live audit, reference/live_audit_2026-11-06/fixes/bot_avatars):
-- bots never wear items whose assets fail to load for everyone. Deny-listed (or, with CheckItems, unfindable) catalog
-- items leave pooled looks (AvatarPool's Vet, background loop). Accessories whose mesh / texture is deny-listed, missing or of the
-- wrong type leave built templates; the case seen live is Roblox's "Brown Hair", whose texture 81504106 is a MESH.
-- Lookups are cached, budgeted and fail open. Deterministic: injected lookup and clock (no web calls).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AssetVetting = require(ServerScriptService.Server.Services.AvatarService.AssetVetting)
local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig)
local AvatarPool = require(ServerScriptService.Server.Services.AvatarService.AvatarPool)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

-- A fake GetProductInfo: AssetTypeIds by id, ids that are "Missing", anything else "Unknown". Records each call.
type Fake = { Calls: { number }, Lookup: AssetVetting.Lookup }

local function fakeLookup(types: { [number]: number }, missing: { [number]: boolean }?): Fake
	local fake = { Calls = {} } :: any
	fake.Lookup = function(id: number): (number?, AssetVetting.Failure?)
		table.insert(fake.Calls, id)
		if missing ~= nil and missing[id] then
			return nil, "Missing"
		end
		local typeId = types[id]
		if typeId ~= nil then
			return typeId, nil
		end
		return nil, "Unknown"
	end
	return fake :: Fake
end

local function vetter(fake: Fake, overrides: { [string]: any }?): AssetVetting.Vetter
	local options: any = {
		DenyIds = {},
		MaxPerMinute = 60,
		MaxPerLook = 16,
		Timeout = 1,
		LegacyOnly = true,
		Lookup = fake.Lookup,
		Clock = function(): number
			return 0
		end,
	}
	for key, value in overrides or {} do
		options[key] = value
	end
	return AssetVetting.new(options)
end

local function legacy(id: number): string
	return "http://www.roblox.com/asset/?id=" .. tostring(id)
end

-- An accessory whose handle is a Part with a SpecialMesh (a script can't set MeshPart.MeshId).
local function accessory(name: string, meshId: string, textureId: string): Accessory
	local item = Instance.new("Accessory")
	item.Name = name
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshId = meshId
	mesh.TextureId = textureId
	mesh.Parent = handle
	handle.Parent = item
	return item
end

local function model(accessories: { Accessory }): Model
	local result = Instance.new("Model")
	for _, item in accessories do
		item.Parent = result
	end
	return result
end

local function worn(target: Model): string
	local names: { string } = {}
	for _, child in target:GetChildren() do
		if child:IsA("Accessory") then
			table.insert(names, child.Name)
		end
	end
	table.sort(names)
	return table.concat(names, ",")
end

local function count(list: { number }, id: number): number
	local n = 0
	for _, value in list do
		if value == id then
			n += 1
		end
	end
	return n
end

return function(t: TestKit.Context)
	t.describe("AssetVetting content", function()
		t.it("reads a content id and whether it is legacy-format", function()
			local id, isLegacy = AssetVetting.contentId(legacy(81504106))
			t.expect(id).toBe(81504106)
			t.expect(isLegacy).toBe(true)
			local modern, modernLegacy = AssetVetting.contentId("rbxassetid://13927118792")
			t.expect(modern).toBe(13927118792)
			t.expect(modernLegacy).toBe(false)
			t.expect((AssetVetting.contentId(""))).toBeNil()
			t.expect((AssetVetting.contentId("rbxasset://textures/face.png"))).toBeNil()
		end)

		t.it("drops a hat whose texture is a mesh (Brown Hair: 81504106) and keeps the good accessories", function()
			local fake = fakeLookup({ [81504106] = 4, [304115907] = 4, [304115997] = 1 })
			local checker = vetter(fake)
			local look = model({
				accessory("Hat1", "rbxassetid://117529535472346", legacy(81504106)),
				accessory("NerdGlasses", legacy(304115907), legacy(304115997)),
			})
			t.expect(checker:VetTemplate(look)).toBe(1)
			t.expect(worn(look)).toBe("NerdGlasses")
			t.expect(checker:GetStats().AccessoriesDropped).toBe(1)
			look:Destroy()
		end)

		t.it("drops a deny-listed id in any format without a lookup", function()
			local fake = fakeLookup({})
			local checker = vetter(fake, { DenyIds = { 555 } })
			local look = model({ accessory("Denied", "rbxassetid://12", "rbxassetid://555"), accessory("Fine", "rbxassetid://13", "rbxassetid://14") })
			t.expect(checker:VetTemplate(look)).toBe(1)
			t.expect(worn(look)).toBe("Fine")
			t.expect(#fake.Calls).toBe(0)
			look:Destroy()
		end)

		t.it("drops moderated content, keeps an unanswered one (fail open) and asks for it again later", function()
			local fake = fakeLookup({}, { [700] = true })
			local checker = vetter(fake)
			local first = model({ accessory("Moderated", "rbxassetid://12", legacy(700)), accessory("Unknown", "rbxassetid://13", legacy(800)) })
			t.expect(checker:VetTemplate(first)).toBe(1)
			t.expect(worn(first)).toBe("Unknown")
			local second = model({ accessory("Moderated", "rbxassetid://12", legacy(700)), accessory("Unknown", "rbxassetid://13", legacy(800)) })
			t.expect(checker:VetTemplate(second)).toBe(1)
			t.expect(count(fake.Calls, 700)).toBe(1) -- cached: moderated
			t.expect(count(fake.Calls, 800)).toBe(2) -- not cached: asked again
			local stats = checker:GetStats()
			t.expect(stats.Missing).toBe(1)
			t.expect(stats.Unknown).toBe(2)
			first:Destroy()
			second:Destroy()
		end)

		t.it("looks legacy content up once per server and never modern content while LegacyOnly", function()
			local fake = fakeLookup({ [304115907] = 4, [304115997] = 1 })
			local checker = vetter(fake)
			for _ = 1, 3 do
				local look = model({
					accessory("NerdGlasses", legacy(304115907), legacy(304115997)),
					accessory("Modern", "rbxassetid://13927118622", "rbxassetid://13927118792"),
				})
				t.expect(checker:VetTemplate(look)).toBe(0)
				look:Destroy()
			end
			t.expect(#fake.Calls).toBe(2)
			t.expect(count(fake.Calls, 13927118792)).toBe(0)
		end)

		t.it("spends at most MaxPerMinute lookups, refilled by the clock, and MaxPerLook per look", function()
			local now = 0
			local fake = fakeLookup({ [101] = 1, [102] = 1, [103] = 1, [104] = 1 })
			local checker = vetter(fake, {
				MaxPerMinute = 2,
				Clock = function(): number
					return now
				end,
			})
			local look = model({
				accessory("A", "rbxassetid://1", legacy(101)),
				accessory("B", "rbxassetid://1", legacy(102)),
				accessory("C", "rbxassetid://1", legacy(103)),
			})
			t.expect(checker:VetTemplate(look)).toBe(0)
			t.expect(#fake.Calls).toBe(2)
			t.expect(checker:GetStats().Throttled).toBe(1)
			now = 30 -- half a minute: one more lookup
			t.expect(checker:VetTemplate(look)).toBe(0)
			t.expect(count(fake.Calls, 103)).toBe(1)
			look:Destroy()
			local perLook = vetter(fakeLookup({ [101] = 1, [102] = 1, [103] = 1, [104] = 1 }), { MaxPerLook = 3 })
			local big = model({
				accessory("A", "rbxassetid://1", legacy(101)),
				accessory("B", "rbxassetid://1", legacy(102)),
				accessory("C", "rbxassetid://1", legacy(103)),
				accessory("D", "rbxassetid://1", legacy(104)),
			})
			perLook:VetTemplate(big)
			t.expect(perLook:GetStats().Lookups).toBe(3)
			big:Destroy()
		end)
	end)

	t.describe("AssetVetting descriptions", function()
		t.it("removes moderated catalog items from the accessory list, legacy properties and clothing", function()
			local description = Instance.new("HumanoidDescription")
			description:SetAccessories({
				{ AssetId = 66, AccessoryType = Enum.AccessoryType.Jacket, IsLayered = true, Order = 1, Puffiness = 1 },
				{ AssetId = 77, AccessoryType = Enum.AccessoryType.Shirt, IsLayered = true, Order = 2, Puffiness = 1 },
			}, false)
			description.HatAccessory = "11,22"
			description.Shirt = 33
			description.Pants = 44
			description.Face = 55
			t.expect(AssetVetting.itemIds(description)).toEqual({ 11, 22, 33, 44, 55, 66, 77 })
			local fake = fakeLookup({ [11] = 8, [44] = 12, [55] = 18, [77] = 65 }, { [22] = true, [33] = true, [66] = true })
			local checker = vetter(fake)
			t.expect(checker:VetDescription(description)).toBe(3)
			t.expect(AssetVetting.itemIds(description)).toEqual({ 11, 44, 55, 77 })
			t.expect(description.HatAccessory).toBe("11")
			t.expect(description.Shirt).toBe(0)
			t.expect(checker:GetStats().ItemsRemoved).toBe(3)
			description:Destroy()
		end)

		t.it("AvatarPool runs Vet in its own loop and skips a look that vetting leaves blank", function()
			local vetted = 0
			local function options(vet: (HumanoidDescription) -> ()): AvatarPool.Options
				return {
					Fetch = function(userId: number): HumanoidDescription?
						local description = Instance.new("HumanoidDescription")
						description.HatAccessory = tostring(userId)
						return description
					end,
					Random = Random.new(7),
					Wait = function() end,
					MinUserId = 1000000,
					MaxUserId = 4000000000,
					Target = 2,
					Interval = 0.75,
					OfflineAfter = 5,
					OfflineInterval = 10,
					Vet = vet,
				}
			end
			local stripping = AvatarPool.new(options(function(description: HumanoidDescription)
				vetted += 1
				description.HatAccessory = ""
			end))
			t.expect(stripping:Step()).toBe(false)
			t.expect(stripping:Size()).toBe(0)
			t.expect(stripping:GetStats().Blank).toBe(1)
			local keeping = AvatarPool.new(options(function(_description: HumanoidDescription)
				vetted += 1
			end))
			t.expect(keeping:Step()).toBe(true)
			t.expect(keeping:Size()).toBe(1)
			t.expect(vetted).toBe(2)
		end)

		t.it("is switched on in AvatarConfig, with the ids the live audit saw failing on its deny list", function()
			local config = AvatarConfig.AssetVetting
			t.expect(config.Enabled).toBe(true)
			t.expect(config.CheckItems).toBe(false) -- GetProductInfo answers HTTP 400 for valid off-sale items too
			for _, id in { 81504106, 413143035, 1668310, 113749057944064 } do
				t.expect(table.find(config.DenyIds, id)).never.toBeNil()
			end
		end)
	end)
end
