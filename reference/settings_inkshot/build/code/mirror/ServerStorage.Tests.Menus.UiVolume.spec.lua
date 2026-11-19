--!strict
-- (Chat 27B) UiVolume: its own setting (0..1, default 0.85), a SETTINGS > AUDIO slider, and the
-- volume of AudioController's UI bus (AudioMath.busVolumes); SFX and Music are unaffected.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local AudioMath = require(Controllers.AudioController.AudioMath)
local SettingsLayout = require(Controllers.UIController.Menus.Model.SettingsLayout)

local EXPONENT = AudioConfig.TaperExponent
local GAINS = AudioConfig.BusGains

return function(t: TestKit.Context)
	t.describe("UiVolume", function()
		t.it("is a 0..1 setting with a slider in AUDIO", function()
			local field = SettingsConfig.Fields.UiVolume
			t.expect(field.Kind).toBe("number")
			t.expect(field.Default).toBe(0.85)
			t.expect(field.Min).toBe(0)
			t.expect(field.Max).toBe(1)
			local row = SettingsLayout.findRow("UiVolume") :: SettingsLayout.Row
			t.expect(row).never.toBeNil()
			t.expect(row.Kind).toBe("Slider")
			t.expect(row.Format).toBe("Percent")
			t.expect(SettingsLayout.format(row, 0.4)).toBe("40%")
		end)

		t.it("drives the UI bus only (tapered, times its gain)", function()
			local settings = { MasterVolume = 1, SfxVolume = 0.85, MusicVolume = 0.6, UiVolume = 0.25 }
			local volumes = AudioMath.busVolumes(settings, GAINS, 1, EXPONENT, true)
			t.expect(volumes.UI).toBeCloseTo(AudioMath.taper(0.25, EXPONENT) * GAINS.UI, 1e-9)
			t.expect(volumes.SFX).toBeCloseTo(AudioMath.taper(0.85, EXPONENT) * GAINS.SFX, 1e-9)
			local muted = AudioMath.busVolumes(
				{ MasterVolume = 1, SfxVolume = 0.85, MusicVolume = 0.6, UiVolume = 0 },
				GAINS,
				1,
				EXPONENT,
				true
			)
			t.expect(muted.UI).toBe(0)
			t.expect(muted.SFX).toBeCloseTo(volumes.SFX, 1e-9)
			t.expect(muted.Music).toBeCloseTo(volumes.Music, 1e-9)
		end)

		t.it("folds MasterVolume in on flat buses and follows SfxVolume when absent", function()
			local flat = AudioMath.busVolumes({ MasterVolume = 0.5, SfxVolume = 1, MusicVolume = 1, UiVolume = 1 }, GAINS, 1, EXPONENT, false)
			t.expect(flat.UI).toBeCloseTo(AudioMath.taper(0.5, EXPONENT) * GAINS.UI, 1e-9)
			local legacy = AudioMath.busVolumes({ MasterVolume = 1, SfxVolume = 0.3, MusicVolume = 1 }, GAINS, 1, EXPONENT, true)
			t.expect(legacy.UI).toBeCloseTo(AudioMath.taper(0.3, EXPONENT) * GAINS.UI, 1e-9)
		end)
	end)
end
