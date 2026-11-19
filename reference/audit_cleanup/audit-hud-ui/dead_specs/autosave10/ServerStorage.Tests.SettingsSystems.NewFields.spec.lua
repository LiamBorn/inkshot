--!strict
-- SettingsSystems/NewFields (2026-11-02, FinalSettings systems; reference/final_settings/build/systems/CHANGES.md):
-- the five additive SettingsConfig fields (HitSounds, MuteInBackground, Shadows, Particles, UiScale) with the
-- contract's defaults and ranges, accepted by the client schema and by DataService with no server change (request
-- validator, sanitize, a profile saved before them, isValid), and their SettingsLayout rows.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig) :: any

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local ClientSchema = require(Controllers.SettingsController.SettingsSchema)
local SettingsLayout = require(Controllers.UIController.Menus.Model.SettingsLayout)
local ServerSchema = require(ServerScriptService.Server.Services.DataService.SettingsSchema)

local NEW = { "HitSounds", "MuteInBackground", "Shadows", "Particles", "UiScale" }

local function groupKeys(groupId: string): { string }
	local keys: { string } = {}
	for _, group in SettingsLayout.Groups do
		if group.Id == groupId then
			for _, row in group.Rows do
				table.insert(keys, row.Key)
			end
		end
	end
	return keys
end

return function(t: TestKit.Context)
	t.describe("SettingsConfig", function()
		t.it("has the five fields with the contract's kinds, defaults and ranges", function()
			local fields = SettingsConfig.Fields
			t.expect(fields.HitSounds.Kind).toBe("boolean")
			t.expect(fields.HitSounds.Default).toBe(true)
			t.expect(fields.MuteInBackground.Kind).toBe("boolean")
			t.expect(fields.MuteInBackground.Default).toBe(false)
			t.expect(fields.Shadows.Kind).toBe("boolean")
			t.expect(fields.Shadows.Default).toBe(true)
			t.expect(fields.Particles.Kind).toBe("enum")
			t.expect(fields.Particles.Default).toBe("High")
			t.expect(fields.Particles.Values).toEqual({ "Low", "Medium", "High" })
			t.expect(fields.UiScale.Kind).toBe("number")
			t.expect(fields.UiScale.Default).toBe(1)
			t.expect(fields.UiScale.Min).toBe(0.8)
			t.expect(fields.UiScale.Max).toBe(1.2)
			for _, key in NEW do
				t.expect(fields[key].Hidden).toBeNil() -- player-facing options, not persisted state
			end
		end)
	end)

	t.describe("client schema", function()
		t.it("takes the defaults and validates the new fields like every other one", function()
			local defaults = ClientSchema.defaults() :: any
			for _, key in NEW do
				t.expect(defaults[key]).toBe(SettingsConfig.Fields[key].Default)
				t.expect(ClientSchema.isKey(key)).toBe(true)
			end
			local _, high = ClientSchema.sanitizeValue("UiScale", 2)
			local _, low = ClientSchema.sanitizeValue("UiScale", 0.1)
			t.expect(high).toBe(1.2)
			t.expect(low).toBe(0.8)
			t.expect((ClientSchema.sanitizeValue("Particles", "Medium"))).toBe(true)
			t.expect((ClientSchema.sanitizeValue("Particles", "Ultra"))).toBe(false)
			t.expect((ClientSchema.sanitizeValue("HitSounds", 0))).toBe(false)
			t.expect((ClientSchema.sanitizeValue("UiScale", 0 / 0))).toBe(false)
		end)
	end)

	t.describe("DataService (no server change)", function()
		t.it("the RequestSaveSettings validator accepts a full save with the new fields set", function()
			local payload = ServerSchema.defaults() :: any
			payload.HitSounds = false
			payload.MuteInBackground = true
			payload.Shadows = false
			payload.Particles = "Low"
			payload.UiScale = 0.85
			t.expect((ServerSchema.validateRequest(payload))).toBe(true)
			local bad = table.clone(payload)
			bad.Particles = "Ultra"
			t.expect((ServerSchema.validateRequest(bad))).toBe(false)
			local wrong = table.clone(payload)
			wrong.Shadows = "off"
			t.expect((ServerSchema.validateRequest(wrong))).toBe(false)
		end)

		t.it("sanitize stores them, clamps UI Scale and refuses bad values", function()
			local current = ServerSchema.defaults()
			local settings = ServerSchema.sanitize({
				HitSounds = false,
				MuteInBackground = true,
				Shadows = false,
				Particles = "Medium",
				UiScale = 9,
			}, current) :: any
			t.expect(settings.HitSounds).toBe(false)
			t.expect(settings.MuteInBackground).toBe(true)
			t.expect(settings.Shadows).toBe(false)
			t.expect(settings.Particles).toBe("Medium")
			t.expect(settings.UiScale).toBe(1.2)
			t.expect((ServerSchema.isValid(settings))).toBe(true)
			for _, payload in { { Particles = "Ultra" }, { UiScale = 0 / 0 }, { HitSounds = 1 }, { MuteInBackground = "yes" } } do
				local refused, reason = ServerSchema.sanitize(payload, current)
				t.expect(refused).toBeNil()
				t.expect(type(reason)).toBe("string")
			end
		end)

		t.it("a profile saved before them loads with their defaults and no repairs", function()
			local old = ServerSchema.defaults() :: any
			for _, key in NEW do
				old[key] = nil
			end
			t.expect((ServerSchema.isValid(old))).toBe(false) -- the load path reconciles before it validates
			local settings, repaired = ServerSchema.reconcile(old)
			t.expect(repaired).toEqual({})
			for _, key in NEW do
				t.expect((settings :: any)[key]).toBe(SettingsConfig.Fields[key].Default)
			end
			t.expect((ServerSchema.isValid(settings))).toBe(true)
		end)
	end)

	t.describe("SettingsLayout", function()
		t.it("lists Hit sounds / Mute in background on AUDIO and Shadows / Particles / UI scale on GRAPHICS", function()
			local audio = groupKeys("Audio")
			local graphics = groupKeys("Graphics")
			t.expect(table.find(audio, "HitSounds")).never.toBeNil()
			t.expect(table.find(audio, "MuteInBackground")).never.toBeNil()
			for _, key in { "Shadows", "Particles", "UiScale" } do
				t.expect(table.find(graphics, key)).never.toBeNil()
			end
			t.expect(table.find(graphics, "Shadows")).toBe((table.find(graphics, "ShowFps") :: number) + 1)
		end)

		t.it("UI scale reads 80-120 % in 5 % steps; Particles reads LOW / MEDIUM / HIGH; the toggles ON / OFF", function()
			local scale = SettingsLayout.findRow("UiScale") :: SettingsLayout.Row
			t.expect(scale.Kind).toBe("Slider")
			t.expect(scale.Step).toBe(0.05)
			t.expect(SettingsLayout.format(scale, 0.8)).toBe("80%")
			t.expect(SettingsLayout.format(scale, 1.2)).toBe("120%")
			t.expect(SettingsLayout.snap(scale, 1.03)).toBe(1.05)
			local particles = SettingsLayout.findRow("Particles") :: SettingsLayout.Row
			t.expect(particles.Kind).toBe("Choice")
			t.expect(SettingsLayout.format(particles, "Low")).toBe("LOW")
			t.expect(SettingsLayout.format(particles, "Medium")).toBe("MEDIUM")
			t.expect(SettingsLayout.cycle(particles, "High", 1)).toBe("Low")
			for _, key in { "HitSounds", "MuteInBackground", "Shadows" } do
				local row = SettingsLayout.findRow(key) :: SettingsLayout.Row
				t.expect(row.Kind).toBe("Toggle")
				t.expect(SettingsLayout.format(row, true)).toBe("ON")
			end
		end)
	end)
end
