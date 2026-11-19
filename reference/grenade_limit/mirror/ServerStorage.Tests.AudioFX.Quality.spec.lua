--!strict
-- LOD selection: GraphicsQuality / Roblox saved graphics level -> tier, and what each tier allows.
-- (VFX audit, 2026-10-09) recipes' Ink lines name real ShotVfx sets, and no recipe draws the old ink particles.
-- (squid VFX, 2026-10-08) the squid splashes and wakes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Quality = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController.Quality)

return function(t: TestKit.Context)
	t.describe("resolve", function()
		t.it("an explicit GraphicsQuality setting wins", function()
			t.expect(Quality.resolve("Low", 10)).toBe("Low")
			t.expect(Quality.resolve("Medium", 1)).toBe("Medium")
			t.expect(Quality.resolve("High", nil)).toBe("High")
		end)

		t.it("Auto follows the Roblox graphics level 1..10", function()
			t.expect(Quality.resolve("Auto", 1)).toBe("Low")
			t.expect(Quality.resolve("Auto", 3)).toBe("Low")
			t.expect(Quality.resolve("Auto", 4)).toBe("Medium")
			t.expect(Quality.resolve("Auto", 7)).toBe("Medium")
			t.expect(Quality.resolve("Auto", 8)).toBe("High")
			t.expect(Quality.resolve("Auto", 10)).toBe("High")
		end)

		t.it("Auto with Roblox on Automatic (no level) uses the configured default", function()
			t.expect(Quality.resolve("Auto", nil)).toBe(FXConfig.AutoQuality.Default)
			t.expect(Quality.resolve("Auto", nil, { Default = "High", LowMax = 3, MediumMax = 7 })).toBe("High")
			t.expect(Quality.resolve(nil, nil, { Default = "bogus", LowMax = 3, MediumMax = 7 })).toBe("Medium")
		end)

		t.it("reads the saved level from the Roblox enum", function()
			t.expect(Quality.levelFromSaved(Enum.SavedQualitySetting.Automatic)).toBeNil()
			t.expect(Quality.levelFromSaved(Enum.SavedQualitySetting.QualityLevel1)).toBe(1)
			t.expect(Quality.levelFromSaved(Enum.SavedQualitySetting.QualityLevel10)).toBe(10)
			t.expect(Quality.levelFromSaved("QualityLevel5")).toBeNil()
		end)
	end)

	t.describe("tier parameters", function()
		t.it("every tier exists and more quality never means fewer effects", function()
			local low, medium, high = Quality.params("Low"), Quality.params("Medium"), Quality.params("High")
			for _, key in { "CountScale", "EffectsPerFrame", "ImpactDistance", "EffectDistance", "WakeDistance", "MaxWakes", "WakeRate", "MaxBanks", "MinQuality" } do
				t.expect((medium :: any)[key] >= (low :: any)[key]).toBe(true)
				t.expect((high :: any)[key] >= (medium :: any)[key]).toBe(true)
			end
			t.expect(low.ScreenGrade).toBe(false)
			t.expect(low.Blur).toBe(false)
			t.expect(high.Blur).toBe(true)
			t.expect(Quality.params("nonsense")).toBe(medium)
		end)

		t.it("scales particle counts but keeps at least one for a line that emits", function()
			t.expect(Quality.scaleCount(22, 1)).toBe(22)
			t.expect(Quality.scaleCount(22, 0.35)).toBe(8)
			t.expect(Quality.scaleCount(1, 0.35)).toBe(1)
			t.expect(Quality.scaleCount(0, 1)).toBe(0)
			t.expect(Quality.scaleCount(5, 0)).toBe(0)
			t.expect(Quality.scaleCount(0 / 0, 1)).toBe(0)
		end)

		t.it("skips recipe lines above the tier", function()
			t.expect(Quality.lineAllowed(nil, Quality.params("Low"))).toBe(true)
			t.expect(Quality.lineAllowed(2, Quality.params("Low"))).toBe(false)
			t.expect(Quality.lineAllowed(2, Quality.params("Medium"))).toBe(true)
			t.expect(Quality.lineAllowed(3, Quality.params("Medium"))).toBe(false)
			t.expect(Quality.lineAllowed(3, Quality.params("High"))).toBe(true)
		end)

		t.it("culls by distance except for local effects", function()
			t.expect(Quality.inRange(50, 90)).toBe(true)
			t.expect(Quality.inRange(120, 90)).toBe(false)
			t.expect(Quality.inRange(500, 90, true)).toBe(true)
			t.expect(Quality.inRange(0 / 0, 90)).toBe(false)
		end)
	end)

	t.describe("config integrity", function()
		t.it("(VFX audit) every Ink line is a known kind naming a real ShotVfx set, drip style or size", function()
			local kinds = { Set = true, Splat = true, Globs = true, Ring = true, Drip = true, Goo = true }
			local sets = ShotVfxConfig.Sets :: { [string]: any }
			local styles = ShotVfxConfig.DripStyles :: { [string]: any }
			local inked = 0
			for name, recipe in FXConfig.Recipes :: { [string]: any } do
				for _, line in recipe.Ink or {} do
					inked += 1
					if not kinds[line.Kind] then
						t.fail(string.format("recipe %s: unknown ink kind %s", name, tostring(line.Kind)))
					end
					if line.Kind == "Set" and sets[line.Set] == nil then
						t.fail(string.format("recipe %s: unknown ShotVfx set %s", name, tostring(line.Set)))
					end
					if line.Kind == "Goo" and (ShotVfxConfig.GooBursts :: any)[line.Preset] == nil then
						t.fail(string.format("recipe %s: unknown goo preset %s", name, tostring(line.Preset)))
					end
					if line.DripStyle ~= nil and styles[line.DripStyle] == nil then
						t.fail(string.format("recipe %s: unknown drip style %s", name, tostring(line.DripStyle)))
					end
					if line.Speed ~= nil then
						t.expect(line.Speed[1] <= line.Speed[2]).toBe(true)
					end
					t.expect((line.Scale or 1) > 0).toBe(true)
					if line.Chance ~= nil then
						t.expect(line.Chance > 0 and line.Chance <= 1).toBe(true)
					end
				end
			end
			t.expect(inked).toBeGreaterThan(10)
		end)

		t.it("(VFX audit) no recipe draws the old ink particles any more: soft mists only, the coins keep their gold", function()
			for name, recipe in FXConfig.Recipes :: { [string]: any } do
				if string.sub(name, 1, 4) ~= "Coin" then
					for _, line in recipe.Lines do
						if line.Style ~= "Mist" then
							t.fail(string.format("recipe %s still draws the old %s particles", name, tostring(line.Style)))
						end
					end
				end
			end
			for _, name in { "DeathBurst", "HitSplash", "HitSpark", "FormSplash", "DiveSplash", "RespawnPop", "SpecialReady", "SwimWake", "WallWake", "LandSplash", "JumpSplash", "PaintImpactBig" } do
				local recipe = (FXConfig.Recipes :: any)[name]
				t.expect(recipe.Ink ~= nil and #recipe.Ink > 0).toBe(true)
			end
		end)

		t.it("(squid VFX) the squid splashes burst landing globs, pale rings and bubbles; the floor wake draws a share", function()
			for _, name in { "FormSplash", "DiveSplash" } do
				local found: { [string]: boolean } = {}
				for _, line in (FXConfig.Recipes :: any)[name].Ink do
					if line.Kind == "Globs" then
						t.expect(line.Land).toBe(true)
						t.expect(line.Ground).toBe(true)
						t.expect(line.Count >= 12).toBe(true)
						found.Globs = true
					elseif line.Kind == "Set" then
						found[line.Set] = true
					end
				end
				t.expect(found.Globs and found.DiveRipple and found.Bubbles).toBe(true)
			end
			local wake = (FXConfig.Recipes :: any).SwimWake
			for _, line in wake.Ink do
				t.expect(line.Ground).toBe(true)
				t.expect(line.Chance ~= nil and line.Chance > 0 and line.Chance < 1).toBe(true)
			end
			t.expect((FXConfig.Recipes :: any).WallWake.Ink[1].Set).toBe("Wake")
		end)

		t.it("(death goo) DeathBurst: the burst Part, goo strings and a ripple; no loose globs or ground ring", function()
			local recipe = (FXConfig.Recipes :: any).DeathBurst
			local found: { [string]: boolean } = {}
			for _, line in recipe.Ink do
				found[line.Kind .. ":" .. tostring(line.Set or line.Preset)] = true
				t.expect(line.Kind ~= "Ring" and line.Kind ~= "Globs").toBe(true)
			end
			t.expect(found["Set:Body"]).toBe(true)
			t.expect(found["Goo:Death"]).toBe(true)
			t.expect(found["Set:JumpRipple"]).toBe(true)
			t.expect(recipe.Critical).toBe(true)
			t.expect(recipe.Sound).toBe("SplatBig")
		end)

		t.it("every recipe line names a style and every style has valid sequences", function()
			local styles = FXConfig.Styles :: { [string]: any }
			for name, recipe in FXConfig.Recipes :: { [string]: any } do
				t.expect(#recipe.Lines > 0 or recipe.Ink ~= nil).toBe(true)
				for _, line in recipe.Lines do
					if styles[line.Style] == nil then
						t.fail(string.format("recipe %s uses unknown style %s", name, tostring(line.Style)))
					end
					t.expect(line.Count >= 0).toBe(true)
					t.expect(line.Speed[1] <= line.Speed[2]).toBe(true)
				end
			end
			for name, style in styles do
				for _, key in { "Size", "Transparency" } do
					local points = style[key]
					t.expect(points[1][1]).toBe(0)
					t.expect(points[#points][1]).toBe(1)
				end
				t.expect(style.Lifetime[1] <= style.Lifetime[2]).toBe(true)
				t.expect(string.sub(style.Texture, 1, 10)).toBe("rbxasset:/")
				t.expect((Enum.ParticleOrientation :: any)[style.Orientation]).never.toBeNil()
				if name == "Ring" or name == "RingLarge" then
					t.expect(style.Acceleration).toBe(Vector3.zero) -- rings keep lying on the surface
				end
			end
		end)
	end)
end
