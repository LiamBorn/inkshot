--!strict
-- SettingsSystems/ParticleCap (2026-11-02, FinalSettings systems; reference/final_settings/build/systems/CHANGES.md):
-- the Particles setting. Low / Medium cap the particle fields of the graphics tier (FXConfig.ParticleCaps) at that
-- tier's own values, the lower value winning, so the graphics tier still caps; High is today's behaviour (the very
-- same params table). The ink VFX (ProjectileRenderer's ShotVfx) take the lower tier; FXController applies it live.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig) :: any

local Client = StarterPlayer.StarterPlayerScripts.Client
local Quality = require(Client.Controllers.FXController.Quality)

local CAPPED = { "CountScale", "MaxBanks", "MinQuality", "GlowRate", "MaxWakes", "WakeRate" }
local TIERS = { "Low", "Medium", "High" }

return function(t: TestKit.Context)
	t.describe("FXConfig.ParticleCaps", function()
		t.it("names only particle fields every tier has, as numbers", function()
			t.expect(FXConfig.ParticleCaps).toEqual(CAPPED)
			for _, tier in TIERS do
				for _, field in CAPPED do
					t.expect(type(FXConfig.Quality[tier][field])).toBe("number")
				end
			end
		end)
	end)

	t.describe("Quality.capParams", function()
		t.it("High (and anything unknown) is today's behaviour: the same params table", function()
			for _, tier in TIERS do
				local params = Quality.params(tier)
				t.expect(Quality.capParams(params, "High")).toBe(params)
				t.expect(Quality.capParams(params, nil)).toBe(params)
				t.expect(Quality.capParams(params, "Ultra")).toBe(params)
			end
		end)

		t.it("Low on a High tier takes the Low tier's particle fields and keeps the rest of High", function()
			local high = Quality.params("High")
			local low = Quality.params("Low")
			local capped = Quality.capParams(high, "Low") :: any
			for _, field in CAPPED do
				t.expect(capped[field]).toBe((low :: any)[field])
			end
			for _, field in { "EffectsPerFrame", "ImpactDistance", "EffectDistance", "WakeDistance", "FootstepDistance", "MaxFootstepSources", "ScreenGrade", "Blur" } do
				t.expect(capped[field]).toBe((high :: any)[field])
			end
			t.expect((high :: any).CountScale).toBe(1) -- the frozen tier table itself is untouched
		end)

		t.it("the graphics tier still caps: a cap above the tier changes nothing", function()
			local low = Quality.params("Low")
			t.expect(Quality.capParams(low, "Medium")).toBe(low)
			t.expect(Quality.capParams(low, "Low")).toBe(low)
			local medium = Quality.capParams(Quality.params("High"), "Medium") :: any
			t.expect(medium.CountScale).toBe((Quality.params("Medium") :: any).CountScale)
			t.expect(medium.MaxBanks).toBe((Quality.params("Medium") :: any).MaxBanks)
		end)

		t.it("every capped field is at most the tier's and at most the cap's", function()
			for _, tier in TIERS do
				for _, cap in TIERS do
					local params = Quality.params(tier) :: any
					local capped = Quality.capParams(params, cap) :: any
					local limit = Quality.params(cap) :: any
					for _, field in CAPPED do
						t.expect(capped[field] <= params[field]).toBe(true)
						if cap ~= "High" then
							t.expect(capped[field] <= limit[field]).toBe(true)
						end
					end
				end
			end
		end)
	end)

	t.describe("Quality.capTier", function()
		t.it("is the lower of the tier and the setting; High leaves the tier alone", function()
			t.expect(Quality.capTier("High", "Low")).toBe("Low")
			t.expect(Quality.capTier("High", "Medium")).toBe("Medium")
			t.expect(Quality.capTier("Medium", "Low")).toBe("Low")
			t.expect(Quality.capTier("Low", "Medium")).toBe("Low")
			t.expect(Quality.capTier("Medium", "High")).toBe("Medium")
			t.expect(Quality.capTier("High", nil)).toBe("High")
			t.expect(Quality.capTier("Low", "Ultra")).toBe("Low")
		end)
	end)

	t.describe("wiring", function()
		t.it("FXController caps its params live; the ink VFX take the lower tier", function()
			local fx = (Client.Controllers.FXController :: ModuleScript).Source
			for _, needle in {
				"local okParticles, particlesSetting = pcall(setting.GetValue, setting, \"Particles\")",
				"params = Quality.capParams(Quality.params(tier), if okParticles then particlesSetting else \"High\")",
				"if key == \"GraphicsQuality\" or key == \"Particles\" then",
			} do
				if string.find(fx, needle, 1, true) == nil then
					t.fail("FXController lost: " .. needle)
				end
			end
			local renderer = (Client.Rendering.ProjectileRenderer :: ModuleScript).Source
			for _, needle in {
				"local okParticles, particles = pcall(settings.GetValue, settings, \"Particles\")",
				"resolved = Quality.capTier(resolved, particles)",
				"effects:SetTier(graphicsTier())",
			} do
				if string.find(renderer, needle, 1, true) == nil then
					t.fail("ProjectileRenderer lost: " .. needle)
				end
			end
		end)
	end)
end
