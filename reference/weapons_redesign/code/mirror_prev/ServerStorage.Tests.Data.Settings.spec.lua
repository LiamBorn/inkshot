--!strict
-- DataService/SettingsSchema: RequestSaveSettings validation and clamping (Chat 20).

local ServerScriptService = game:GetService("ServerScriptService")

local SettingsSchema = require(ServerScriptService.Server.Services.DataService.SettingsSchema)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	local current = SettingsSchema.defaults()

	t.describe("defaults", function()
		t.it("match the INKWAVE defaults and hold-to-swim", function()
			t.expect(current.Version).toBe(SettingsSchema.Version)
			t.expect(current.MouseSensitivity).toBe(1)
			t.expect(current.GamepadSensitivity).toBe(1)
			t.expect(current.TouchSensitivity).toBe(1)
			t.expect(current.FieldOfView).toBe(82)
			t.expect(current.InvertY).toBe(false)
			t.expect(current.ToggleSquid).toBe(false)
			t.expect(current.AimAssist).toBe(true)
			t.expect(current.CameraShake).toBe(1)
			t.expect(current.MasterVolume).toBe(0.8)
			t.expect(current.MusicVolume).toBe(0.6)
			t.expect(current.SfxVolume).toBe(0.85)
			t.expect(current.GraphicsQuality).toBe("Auto")
			t.expect(current.ShowFps).toBe(false)
			t.expect((SettingsSchema.isValid(current))).toBe(true)
		end)
	end)

	t.describe("sanitize", function()
		t.it("clamps numbers into their ranges", function()
			local settings = SettingsSchema.sanitize({
				FieldOfView = 200,
				MouseSensitivity = 0,
				GamepadSensitivity = 50,
				CameraShake = -1,
				MasterVolume = 3,
			}, current) :: any
			t.expect(settings.FieldOfView).toBe(100)
			t.expect(settings.MouseSensitivity).toBe(0.2)
			t.expect(settings.GamepadSensitivity).toBe(3)
			t.expect(settings.CameraShake).toBe(0)
			t.expect(settings.MasterVolume).toBe(1)
			t.expect((SettingsSchema.isValid(settings))).toBe(true)
			local low = SettingsSchema.sanitize({ FieldOfView = 10 }, current) :: any
			t.expect(low.FieldOfView).toBe(65)
		end)

		t.it("keeps current values for missing fields and ignores unknown keys", function()
			local mine = table.clone(current)
			mine.InvertY = true
			mine.FieldOfView = 90
			local settings = SettingsSchema.sanitize({ ShowFps = true, Bogus = 5, Version = 999 }, mine) :: any
			t.expect(settings.ShowFps).toBe(true)
			t.expect(settings.InvertY).toBe(true)
			t.expect(settings.FieldOfView).toBe(90)
			t.expect(settings.Bogus).toBeNil()
			t.expect(settings.Version).toBe(SettingsSchema.Version)
		end)

		t.it("accepts a full valid payload unchanged", function()
			local payload = table.clone(current) :: any
			payload.GraphicsQuality = "Low"
			payload.ToggleSquid = true
			payload.TouchSensitivity = 1.75
			local settings = SettingsSchema.sanitize(payload, current)
			t.expect(settings).toEqual(payload)
		end)

		t.it("rejects wrong types, non-finite numbers and unknown enum values", function()
			local bad: { any } = {
				"not a table",
				5,
				{ FieldOfView = 0 / 0 },
				{ FieldOfView = math.huge },
				{ MouseSensitivity = -math.huge },
				{ MouseSensitivity = "fast" },
				{ InvertY = 1 },
				{ AimAssist = "yes" },
				{ GraphicsQuality = "Ultra" },
				{ GraphicsQuality = 3 },
				{ ShowFps = {} },
			}
			for index, payload in bad do
				local settings, reason = SettingsSchema.sanitize(payload, current)
				if settings ~= nil then
					t.fail("payload " .. index .. " was accepted")
				end
				t.expect(type(reason)).toBe("string")
			end
		end)

		t.it("never modifies the current settings table", function()
			local before = table.clone(current)
			SettingsSchema.sanitize({ FieldOfView = 70, InvertY = true }, current)
			t.expect(current).toEqual(before)
		end)
	end)

	t.describe("reconcile", function()
		t.it("repairs stored settings field by field", function()
			local settings, repaired = SettingsSchema.reconcile({
				MouseSensitivity = 9,
				InvertY = "no",
				GraphicsQuality = "Potato",
				FieldOfView = 70,
				Extra = true,
			})
			t.expect(settings.MouseSensitivity).toBe(3)
			t.expect(settings.InvertY).toBe(false)
			t.expect(settings.GraphicsQuality).toBe("Auto")
			t.expect(settings.FieldOfView).toBe(70)
			t.expect((settings :: any).Extra).toBeNil()
			t.expect(repaired).toEqual({ "GraphicsQuality", "InvertY", "MouseSensitivity" })
			t.expect((SettingsSchema.isValid(settings))).toBe(true)
		end)
	end)
end
