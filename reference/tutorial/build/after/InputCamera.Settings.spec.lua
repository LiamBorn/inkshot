--!strict
-- SettingsController + SettingsSchema: PlayerSettings defaults (INKWAVE config.js:241-259),
-- clamping/validation and the Changed signal.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local SettingsFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.SettingsController
local SettingsController = require(SettingsFolder)
local SettingsSchema = require(SettingsFolder.SettingsSchema)

local CONTRACT_KEYS = {
	"AimAssist",
	"AimFovScale", -- 2026-10-15 (additive): InkShot Settings
	"AimSensitivity", -- 2026-10-15
	"AvatarRig", -- 2026-11-08 (additive): R6 / R15 body
	"CameraShake",
	"CameraView", -- 2026-10-10 (additive): third / first person
	"ColorblindInks", -- Chat 27B (additive)
	"ControllerDeadzone", -- 2026-11-18 (additive): NewInkShot Settings
	"CrosshairB", -- 2026-10-15
	"CrosshairDot", -- 2026-10-15
	"CrosshairG", -- 2026-10-15
	"CrosshairLength", -- 2026-10-15
	"CrosshairOutline", -- 2026-10-15
	"CrosshairOutlineT", -- 2026-10-15
	"CrosshairR", -- 2026-10-15
	"CrosshairWidth", -- 2026-10-15
	"DamageMarkerType", -- 2026-11-18 (additive): NewInkShot Settings
	"FieldOfView",
	"GamepadSensitivity",
	"GraphicsQuality",
	"HitSounds", -- 2026-11-02 (additive): FinalSettings systems
	"InvertY",
	"LastSeenUpdate", -- 2026-11-11 (additive, Hidden): the Update List's seen mark
	"MasterVolume",
	"MatchView", -- 2026-11-10 (additive): the view in matches, first / third person
	"MissionsPanel", -- 2026-11-12 (additive, Hidden): the lobby Missions Panel open / tucked away (D42)
	"MouseSensitivity",
	"MovementVolume", -- 2026-10-15
	"MusicVolume",
	"MuteInBackground", -- 2026-11-02
	"OnboardingDone", -- Chat 27B (additive)
	"OverrideSpecial", -- 2026-11-18 (additive): NewInkShot Settings
	"Particles", -- 2026-11-02
	"PartyInvites", -- 2026-11-08 (additive): PartyUI round 2
	"ReducedVignettes", -- 2026-11-18 (additive): NewInkShot Settings
	"ScrollWheelEquip", -- 2026-11-18 (additive): NewInkShot Settings
	"SfxVolume",
	"Shadows", -- 2026-11-02
	"ShowDeathEffects", -- 2026-11-18 (additive): NewInkShot Settings
	"ShowFps",
	"ShowNametags", -- 2026-11-18 (additive): NewInkShot Settings
	"ToggleAim", -- 2026-10-15
	"ToggleMatchInfo", -- 2026-11-18 (additive): NewInkShot Settings
	"ToggleSquid",
	"TouchSensitivity",
	"TutorialStep", -- 2026-11-23 (additive, Hidden): the first-time tutorial's finished steps
	"UiScale", -- 2026-11-02
	"UiVolume", -- Chat 27B (additive)
	"Version",
	"WeaponsVolume", -- 2026-10-15
}

return function(t: TestKit.Context)
	-- The controller is shared by every spec in one run: always put the defaults back.
	t.afterEach(function()
		SettingsController:ApplyProfileSettings(SettingsSchema.defaults())
	end)

	t.describe("SettingsSchema", function()
		t.it("covers exactly the PlayerSettings contract", function()
			t.expect(SettingsSchema.Keys).toEqual(CONTRACT_KEYS)
		end)

		t.it("takes every default and range from the shared SettingsConfig", function()
			local defaults = SettingsSchema.defaults() :: any
			for key, spec in SettingsConfig.Fields do
				t.expect(defaults[key]).toBe(spec.Default)
				if spec.Kind == "number" then
					local _, low = SettingsSchema.sanitizeValue(key, -1e9)
					local _, high = SettingsSchema.sanitizeValue(key, 1e9)
					t.expect(low).toBe(spec.Min)
					t.expect(high).toBe(spec.Max)
				end
			end
			t.expect(defaults.Version).toBe(SettingsConfig.Version)
		end)

		t.it("defaults to the INKWAVE settings", function()
			local defaults = SettingsSchema.defaults()
			t.expect(defaults.FieldOfView).toBe(82)
			t.expect(defaults.MouseSensitivity).toBe(1)
			t.expect(defaults.GamepadSensitivity).toBe(1)
			t.expect(defaults.TouchSensitivity).toBe(1)
			t.expect(defaults.InvertY).toBe(false)
			t.expect(defaults.ToggleSquid).toBe(false)
			t.expect(defaults.AimAssist).toBe(true)
			t.expect(defaults.CameraShake).toBe(1)
			t.expect(defaults.MasterVolume).toBe(0.8)
			t.expect(defaults.MusicVolume).toBe(0.6)
			t.expect(defaults.SfxVolume).toBe(0.85)
			t.expect(defaults.GraphicsQuality).toBe("Auto")
			t.expect(defaults.ShowFps).toBe(false)
			t.expect(defaults.Version).toBe(1)
		end)

		t.it("clamps numbers into their ranges", function()
			local _, fovHigh = SettingsSchema.sanitizeValue("FieldOfView", 150)
			local _, fovLow = SettingsSchema.sanitizeValue("FieldOfView", 10)
			local _, sensLow = SettingsSchema.sanitizeValue("MouseSensitivity", 0)
			local _, sensHigh = SettingsSchema.sanitizeValue("GamepadSensitivity", 9)
			local _, shake = SettingsSchema.sanitizeValue("CameraShake", -1)
			t.expect(fovHigh).toBe(100)
			t.expect(fovLow).toBe(65)
			t.expect(sensLow).toBe(0.2)
			t.expect(sensHigh).toBe(3)
			t.expect(shake).toBe(0)
		end)

		t.it("rejects unknown keys, read-only keys, wrong types, NaN, infinity and unknown options", function()
			local cases: { { any } } = {
				{ "Nope", 1 },
				{ "Version", 2 },
				{ "FieldOfView", "90" },
				{ "FieldOfView", 0 / 0 },
				{ "MouseSensitivity", math.huge },
				{ "InvertY", 1 },
				{ "GraphicsQuality", "Ultra" },
			}
			for _, case in cases do
				local ok, value, reason = SettingsSchema.sanitizeValue(case[1], case[2])
				t.expect(ok).toBe(false)
				t.expect(value).toBeNil()
				t.expect(type(reason)).toBe("string")
			end
		end)
	end)

	t.describe("SettingsController", function()
		t.it("Set clamps and fires Changed once with the stored value", function()
			local changes: { string } = {}
			local connection = SettingsController.Changed:Connect(function(key: string, value: any)
				table.insert(changes, key .. "=" .. tostring(value))
			end)
			SettingsController:Set("FieldOfView", 120)
			SettingsController:Set("FieldOfView", 100) -- same stored value: no event
			SettingsController:Set("InvertY", true)
			connection:Disconnect()
			t.expect(changes).toEqual({ "FieldOfView=100", "InvertY=true" })
			t.expect(SettingsController:GetValue("FieldOfView")).toBe(100)
		end)

		t.it("Set and GetValue validate their inputs", function()
			t.expect(function()
				SettingsController:Set("Nope", 1)
			end).toThrow("unknown setting")
			t.expect(function()
				SettingsController:Set("FieldOfView", 0 / 0)
			end).toThrow("finite number")
			t.expect(function()
				SettingsController:Set("Version", 3)
			end).toThrow("read-only")
			t.expect(function()
				SettingsController:GetValue("Nope")
			end).toThrow("unknown setting")
		end)

		t.it("Get returns a copy", function()
			local copy = SettingsController:Get()
			copy.FieldOfView = 12
			t.expect(SettingsController:GetValue("FieldOfView")).toBe(82)
		end)

		t.it("ApplyProfileSettings applies valid fields, keeps the rest and fires per change", function()
			local changes: { string } = {}
			local connection = SettingsController.Changed:Connect(function(key: string, value: any)
				table.insert(changes, key .. "=" .. tostring(value))
			end)
			local incoming: any = {
				FieldOfView = 90,
				MouseSensitivity = 7, -- clamped
				InvertY = "yes", -- invalid: kept
				GraphicsQuality = "Low",
				Unknown = true, -- ignored
			}
			SettingsController:ApplyProfileSettings(incoming)
			connection:Disconnect()
			table.sort(changes)
			t.expect(changes).toEqual({ "FieldOfView=90", "GraphicsQuality=Low", "MouseSensitivity=3" })
			t.expect(SettingsController:GetValue("InvertY")).toBe(false)
			t.expect(function()
				SettingsController:ApplyProfileSettings(nil :: any)
			end).toThrow("must be a table")
		end)
	end)

	-- (2026-11-11, Update List build, ul-data; reference/update_list/build/CONTRACT.md section 3) LastSeenUpdate: the
	-- newest UpdateLog Update this player has seen. A Hidden number like OnboardingDone, read with
	-- SettingsController:GetValue("LastSeenUpdate") and written with SettingsController:Set("LastSeenUpdate", n).
	t.describe("LastSeenUpdate (the Update List's seen mark)", function()
		t.it("is a hidden number from 0 to 1000000 that starts at 0", function()
			local field = (SettingsConfig.Fields :: any).LastSeenUpdate
			t.expect(field).never.toBeNil()
			t.expect(field.Kind).toBe("number")
			t.expect(field.Default).toBe(0)
			t.expect(field.Min).toBe(0)
			t.expect(field.Max).toBe(1000000)
			t.expect(field.Hidden).toBe(true)
			t.expect((SettingsSchema.defaults() :: any).LastSeenUpdate).toBe(0)
			t.expect(SettingsSchema.isKey("LastSeenUpdate")).toBe(true)
		end)

		t.it("GetValue reads 0 at first; Set stores the number, clamps it and fires Changed once per change", function()
			t.expect(SettingsController:GetValue("LastSeenUpdate")).toBe(0)
			local changes: { string } = {}
			local connection = SettingsController.Changed:Connect(function(key: string, value: any)
				table.insert(changes, key .. "=" .. tostring(value))
			end)
			SettingsController:Set("LastSeenUpdate", 5)
			SettingsController:Set("LastSeenUpdate", 5) -- the same value: no event
			SettingsController:Set("LastSeenUpdate", -3)
			SettingsController:Set("LastSeenUpdate", 5000000)
			connection:Disconnect()
			t.expect(changes).toEqual({ "LastSeenUpdate=5", "LastSeenUpdate=0", "LastSeenUpdate=1000000" })
			t.expect(SettingsController:GetValue("LastSeenUpdate")).toBe(1000000)
			t.expect((SettingsController:Get() :: any).LastSeenUpdate).toBe(1000000)
		end)

		t.it("Set refuses text and non-finite numbers", function()
			t.expect(function()
				SettingsController:Set("LastSeenUpdate", "5")
			end).toThrow("finite number")
			t.expect(function()
				SettingsController:Set("LastSeenUpdate", 0 / 0)
			end).toThrow("finite number")
			t.expect(function()
				SettingsController:Set("LastSeenUpdate", math.huge)
			end).toThrow("finite number")
			t.expect(SettingsController:GetValue("LastSeenUpdate")).toBe(0)
		end)

		t.it("takes the saved mark from the profile and keeps it when a bad one arrives", function()
			SettingsController:ApplyProfileSettings({ LastSeenUpdate = 4 } :: any)
			t.expect(SettingsController:GetValue("LastSeenUpdate")).toBe(4)
			SettingsController:ApplyProfileSettings({ LastSeenUpdate = "7" } :: any)
			t.expect(SettingsController:GetValue("LastSeenUpdate")).toBe(4)
		end)
	end)
end
