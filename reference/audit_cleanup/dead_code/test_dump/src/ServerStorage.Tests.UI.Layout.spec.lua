--!strict
-- Viewport scaling (phone -> 4K), reticle spread maths, display catalog and easing curves.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local UIController = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local Catalog = require(UIController.Catalog)
local Easing = require(UIController.ViewModels.Easing)
local Layout = require(UIController.Layout)

return function(t: TestKit.Context)
	t.describe("Layout.computeScale", function()
		t.it("is 1 on the 1920x1080 reference and 2 at 4K", function()
			t.expect(Layout.computeScale(Vector2.new(1920, 1080), false)).toBeCloseTo(1, 1e-9)
			t.expect(Layout.computeScale(Vector2.new(3840, 2160), false)).toBeCloseTo(2, 1e-9)
		end)

		t.it("fits the short side on other aspect ratios", function()
			t.expect(Layout.computeScale(Vector2.new(3440, 1440), false)).toBeCloseTo(1440 / 1080, 1e-9)
			t.expect(Layout.computeScale(Vector2.new(1366, 768), false)).toBeCloseTo(768 / 1080, 1e-9)
			t.expect(Layout.computeScale(Vector2.new(1280, 1024), false)).toBeCloseTo(1280 / 1920, 1e-9)
		end)

		t.it("keeps phone HUDs readable with the touch canvas", function()
			local phone = Vector2.new(844, 390)
			local desktopScale = Layout.computeScale(phone, false)
			local touchScale = Layout.computeScale(phone, true)
			t.expect(touchScale).toBeGreaterThan(desktopScale)
			t.expect(touchScale).toBeGreaterThanOrEqual(0.5)
			local canvas = Layout.canvasSize(phone, touchScale)
			-- The phone canvas is never shorter than the touch design height.
			t.expect(canvas.Y).toBeLessThanOrEqual(Layout.TouchDesignSize.Y + 1e-6)
			t.expect(canvas.X).toBeGreaterThan(canvas.Y)
		end)

		t.it("clamps tiny, huge and invalid viewports", function()
			t.expect(Layout.computeScale(Vector2.new(200, 100), false)).toBe(Layout.MinScale)
			t.expect(Layout.computeScale(Vector2.new(20000, 12000), false)).toBe(Layout.MaxScale)
			t.expect(Layout.computeScale(Vector2.new(0, 0), false)).toBe(1)
		end)
	end)

	t.describe("Layout.spreadRadius", function()
		t.it("projects the spread cone and caps it at 90 px", function()
			t.expect(Layout.spreadRadius(0, 70, 1080)).toBe(0)
			local radius = Layout.spreadRadius(3, 70, 1080)
			t.expect(radius).toBeCloseTo(math.tan(math.rad(3)) / math.tan(math.rad(35)) * 540, 1e-6)
			t.expect(Layout.spreadRadius(40, 70, 1080)).toBe(90)
		end)
	end)

	t.describe("Catalog", function()
		t.it("prettifies unknown ids", function()
			t.expect(Catalog.prettify("GyreSplatling")).toBe("Gyre Splatling")
			t.expect(Catalog.prettify("turf_war")).toBe("Turf War")
			t.expect(Catalog.prettify("MVP")).toBe("MVP")
			t.expect(Catalog.prettify("SpecArena2")).toBe("Spec Arena 2")
		end)

		t.it("knows the launch roster and falls back for new weapons", function()
			t.expect(Catalog.weapon("InkSniper").Name).toBe("Ink Sniper")
			t.expect(Catalog.weapon("InkSniper").Archetype).toBe("Charger")
			t.expect(Catalog.weapon("MysteryBrush").Name).toBe("Mystery Brush")
			t.expect(Catalog.weapon("MysteryBrush").Archetype).toBe("Shooter")
			t.expect(Catalog.specialName("InkTempest")).toBe("Ink Tempest")
			t.expect(Catalog.subInkCost("InkGrenade")).toBeGreaterThan(0)
		end)

		t.it("gives device-aware key hints", function()
			-- (2026-10-14, GameplayNew D6) the Special moved to 4 / Q; F is Quick Melee
			-- (2026-10-16, GameplayHUDNew D8) X alone (4 / Q with InputConfig's HudNewInput = false)
			local inputConfig = require(ReplicatedStorage.Shared.Config.InputConfig) :: any
			local gameplayNew = inputConfig.GameplayNew == true
			local hudNew = inputConfig.HudNew == true
			t.expect(Catalog.key("KeyboardMouse", "Special")).toBe(if hudNew then "X" elseif gameplayNew then "4" else "F")
			t.expect(Catalog.key("Gamepad", "Special")).toBe("Y")
			t.expect(Catalog.key("Touch", "Special")).toBe("")
			t.expect(Catalog.key("KeyboardMouse", "Map")).toBe("M") -- wave H: M first (Tab: the scoreboard, WAVE_H §4.8)
		end)
	end)

	t.describe("Easing", function()
		t.it("maps the ends of every curve", function()
			for _, curve in { Easing.outCubic, Easing.inCubic, Easing.inOutSine, Easing.outQuad, Easing.outElastic } do
				t.expect(curve(0)).toBeCloseTo(0, 1e-9)
				t.expect(curve(1)).toBeCloseTo(1, 1e-9)
			end
			t.expect(Easing.outBack(1, 2.2)).toBeCloseTo(1, 1e-9)
			t.expect(Easing.progress(5, 4, 2)).toBeCloseTo(0.5, 1e-9)
			t.expect(Easing.progress(9, 4, 0)).toBe(1)
			t.expect(Easing.smoothstep(0, 1, 0.5)).toBeCloseTo(0.5, 1e-9)
		end)
	end)
end
