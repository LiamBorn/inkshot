--!strict
-- Net.Server.SetValidator schemas for Chat 20's client messages: RequestSaveSettings
-- (SettingsSchema.validateRequest) and RequestSetLoadout (Inventory.validateRequest).

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local Inventory = require(Services.InventoryService.Inventory)
local SettingsSchema = require(Services.DataService.SettingsSchema)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	t.describe("RequestSaveSettings schema", function()
		local validate = SettingsSchema.validateRequest

		t.it("accepts full and partial settings, including out-of-range numbers (clamped later)", function()
			t.expect((validate(SettingsSchema.defaults()))).toBe(true)
			t.expect((validate({}))).toBe(true)
			t.expect((validate({ FieldOfView = 400, InvertY = true }))).toBe(true)
			t.expect((validate({ GraphicsQuality = "High", Version = 1 }))).toBe(true)
			local sanitized = SettingsSchema.sanitize({ FieldOfView = 400 }, SettingsSchema.defaults()) :: any
			t.expect(sanitized.FieldOfView).toBe(100)
		end)

		t.it("rejects wrong types, non-finite numbers, unknown enums and unknown keys", function()
			local bad: { any } = {
				"text",
				{ FieldOfView = 0 / 0 },
				{ MouseSensitivity = math.huge },
				{ InvertY = "yes" },
				{ ShowFps = 1 },
				{ GraphicsQuality = "Ultra" },
				{ Hack = true },
				{ Version = 1.5 },
			}
			for index, payload in bad do
				local ok, reason = validate(payload)
				if ok then
					t.fail("payload " .. index .. " passed the schema")
				end
				t.expect(type(reason)).toBe("string")
			end
		end)
	end)

	t.describe("RequestSetLoadout schema", function()
		local validate = Inventory.validateRequest

		t.it("accepts three item ids", function()
			t.expect((validate({ WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" }))).toBe(true)
		end)

		t.it("rejects missing, extra, empty, overlong and non-string fields", function()
			local bad: { any } = {
				nil,
				"InkAK",
				{ WeaponId = "InkAK", SubWeaponId = "InkGrenade" },
				{ WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam", Extra = 1 },
				{ WeaponId = "", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" },
				{ WeaponId = string.rep("x", 65), SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" },
				{ WeaponId = 7, SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" },
			}
			for index = 1, 7 do
				local ok = validate(bad[index])
				if ok then
					t.fail("payload " .. index .. " passed the schema")
				end
			end
		end)
	end)
end
