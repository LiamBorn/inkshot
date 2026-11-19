--!strict
-- SettingsSystems/HitSounds (2026-11-02, FinalSettings systems; reference/final_settings/build/systems/CHANGES.md):
-- while the HitSounds setting is off, AudioController keeps the hit-marker family silent (HitMarker, Headshot,
-- HitImmune: the cues CombatFeedback plays, and their INKWAVE aliases); every other cue plays as before, and the
-- default (on) changes nothing.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local AudioCues = require(Controllers.AudioController.AudioCues)
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema)

return function(t: TestKit.Context)
	local AudioController = require(Controllers.AudioController) :: any
	local SettingsController = require(Controllers.SettingsController) :: any

	-- The controller is shared by every spec in one run: always put the defaults back.
	t.afterEach(function()
		SettingsController:ApplyProfileSettings(SettingsSchema.defaults())
	end)

	t.describe("AudioController hit sounds", function()
		t.it("mutes nothing while HitSounds is on (the default)", function()
			t.expect(SettingsController:GetValue("HitSounds")).toBe(true)
			for _, cue in { "HitMarker", "Headshot", "HitImmune", "hit_marker" } do
				t.expect(AudioController:IsCueMuted(cue)).toBe(false)
			end
		end)

		t.it("mutes the hit marker, the headshot ding and the blocked tick (aliases too) while it is off", function()
			SettingsController:Set("HitSounds", false)
			for _, cue in { "HitMarker", "Headshot", "HitImmune", "hit_marker" } do
				t.expect(AudioController:IsCueMuted(cue)).toBe(true)
			end
			SettingsController:Set("HitSounds", true)
			t.expect(AudioController:IsCueMuted("HitMarker")).toBe(false)
		end)

		t.it("mutes exactly what CombatFeedback plays", function()
			SettingsController:Set("HitSounds", false)
			local payloads: { any } = {
				{ VictimId = 2, Amount = 30 },
				{ VictimId = 2, Amount = 60, Zone = "Head" },
				{ VictimId = 2, Amount = 0, Blocked = true },
			}
			for _, payload in payloads do
				local feedback = AudioCues.combatFeedback(payload)
				t.expect(feedback).never.toBeNil()
				t.expect(AudioController:IsCueMuted((feedback :: any).Cue)).toBe(true)
			end
		end)

		t.it("never mutes another cue (kill confirm, splatted, shots, hurt, ticks, menus)", function()
			SettingsController:Set("HitSounds", false)
			for _, cue in { "SplatEnemy", "ShootShooter", "Hurt", "CountdownTick", "WeaponSwitch", "NoSuchCue" } do
				t.expect(AudioController:IsCueMuted(cue)).toBe(false)
			end
		end)

		t.it("Play checks it on the resolved cue before playing (trace HitSoundsOff)", function()
			local source = (Controllers.AudioController :: ModuleScript).Source
			for _, needle in {
				"local canonical = resolved.Cue",
				"if AudioController:IsCueMuted(canonical) then",
				"recordTrace(canonical, \"HitSoundsOff\", position)",
			} do
				if string.find(source, needle, 1, true) == nil then
					t.fail("AudioController:Play lost: " .. needle)
				end
			end
			local resolvedAt = string.find(source, "local canonical = resolved.Cue", 1, true) :: number
			local gateAt = string.find(source, "if AudioController:IsCueMuted(canonical) then", 1, true) :: number
			local playAt = string.find(source, "return playNow(canonical, resolved, position, volume, pitch)", 1, true) :: number
			t.expect(gateAt).toBeGreaterThan(resolvedAt)
			t.expect(playAt).toBeGreaterThan(gateAt)
			SettingsController:Set("HitSounds", false)
			t.expect(AudioController:Play("HitMarker")).toBe(false)
		end)
	end)
end
