--!strict
-- Pure maths of the touch controls: the dynamic stick (radial dead zone, follow), look-drag scaling
-- (checked end to end through InputController's own processor) and hit tests.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local TouchConfig = require(ReplicatedStorage.Shared.Config.TouchConfig)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local InputProcessor = require(Controllers.InputController.InputProcessor)
local TouchMath = require(Controllers.MobileController.TouchMath)

local DEAD = 0.12
local OUTER = 0.9

local function newProcessor(): InputProcessor.InputProcessor
	return InputProcessor.new({
		OnAction = function() end,
		OnDevice = function() end,
		OnMove = function() end,
	}, "Touch")
end

return function(t: TestKit.Context)
	t.describe("stickVector", function()
		t.it("is zero inside the radial dead zone", function()
			t.expect(TouchMath.stickVector(Vector2.new(10, 0), 100, DEAD, OUTER)).toEqual(Vector2.zero)
			t.expect(TouchMath.stickVector(Vector2.new(0, 11.9), 100, DEAD, OUTER)).toEqual(Vector2.zero)
			t.expect(TouchMath.stickVector(Vector2.new(-8, 8), 100, DEAD, OUTER)).toEqual(Vector2.zero)
		end)

		t.it("maps screen up to forward and screen right to right", function()
			t.expect(TouchMath.stickVector(Vector2.new(0, -100), 100, DEAD, OUTER)).toBeCloseTo(Vector2.new(0, 1), 1e-5)
			t.expect(TouchMath.stickVector(Vector2.new(0, 100), 100, DEAD, OUTER)).toBeCloseTo(Vector2.new(0, -1), 1e-5)
			t.expect(TouchMath.stickVector(Vector2.new(100, 0), 100, DEAD, OUTER)).toBeCloseTo(Vector2.new(1, 0), 1e-5)
			t.expect(TouchMath.stickVector(Vector2.new(-100, 0), 100, DEAD, OUTER)).toBeCloseTo(Vector2.new(-1, 0), 1e-5)
		end)

		t.it("rescales linearly between the inner and outer dead zones", function()
			-- |offset| = 0.51 of the travel -> (0.51 - 0.12) / (0.9 - 0.12) = 0.5
			t.expect(TouchMath.stickVector(Vector2.new(51, 0), 100, DEAD, OUTER).X).toBeCloseTo(0.5, 1e-5)
			t.expect(TouchMath.stickVector(Vector2.new(0, -90), 100, DEAD, OUTER).Y).toBeCloseTo(1, 1e-5)
		end)

		t.it("keeps the direction on diagonals (no axis snapping)", function()
			local vector = TouchMath.stickVector(Vector2.new(30, -40), 100, DEAD, OUTER)
			t.expect(vector.Unit).toBeCloseTo(Vector2.new(0.6, 0.8), 1e-5)
			t.expect(vector.Magnitude).toBeCloseTo((0.5 - DEAD) / (OUTER - DEAD), 1e-5)
		end)

		t.it("never exceeds length 1", function()
			local rng = Random.new(2309)
			for _ = 1, 200 do
				local offset = Vector2.new(rng:NextNumber(-400, 400), rng:NextNumber(-400, 400))
				t.expect(TouchMath.stickVector(offset, 100, DEAD, OUTER).Magnitude).toBeLessThanOrEqual(1 + 1e-5)
			end
			t.expect(TouchMath.stickVector(Vector2.new(250, 0), 100, DEAD, OUTER)).toBeCloseTo(Vector2.new(1, 0), 1e-5)
		end)

		t.it("returns zero for a degenerate radius or non-finite offsets", function()
			t.expect(TouchMath.stickVector(Vector2.new(50, 0), 0, DEAD, OUTER)).toEqual(Vector2.zero)
			t.expect(TouchMath.stickVector(Vector2.new(0 / 0, 0), 100, DEAD, OUTER)).toEqual(Vector2.zero)
			t.expect(TouchMath.stickVector(Vector2.new(math.huge, 0), 100, DEAD, OUTER)).toEqual(Vector2.zero)
		end)
	end)

	t.describe("followBase / knobPosition", function()
		t.it("leaves the base alone while the thumb is inside the travel", function()
			local base = Vector2.new(100, 200)
			t.expect(TouchMath.followBase(base, Vector2.new(150, 200), 60)).toEqual(base)
			t.expect(TouchMath.followBase(base, base, 60)).toEqual(base)
		end)

		t.it("drags the base so the thumb stays exactly one travel away, same direction", function()
			local base = Vector2.new(100, 200)
			local finger = Vector2.new(100 + 90, 200 + 120) -- 150 px away
			local moved = TouchMath.followBase(base, finger, 60)
			t.expect((finger - moved).Magnitude).toBeCloseTo(60, 1e-5)
			t.expect((finger - moved).Unit).toBeCloseTo((finger - base).Unit, 1e-5)
			-- The stick keeps full deflection in the thumb's direction after the follow.
			local vector = TouchMath.stickVector(finger - moved, 60, DEAD, OUTER)
			t.expect(vector.Magnitude).toBeCloseTo(1, 1e-5)
		end)

		t.it("clamps the drawn knob to the travel ring", function()
			local base = Vector2.new(0, 0)
			t.expect(TouchMath.knobPosition(base, Vector2.new(30, 0), 50)).toEqual(Vector2.new(30, 0))
			t.expect(TouchMath.knobPosition(base, Vector2.new(0, -200), 50)).toBeCloseTo(Vector2.new(0, -50), 1e-5)
		end)
	end)

	t.describe("lookPixels", function()
		t.it("rescales pixels so InputController turns TouchConfig's rate", function()
			local gain = 0.3 / InputConfig.Touch.DegreesPerPixel
			local scaled = TouchMath.lookPixels(Vector2.new(100, -50), 0.3, 0.8, InputConfig.Touch.DegreesPerPixel)
			t.expect(scaled.X).toBeCloseTo(100 * gain, 1e-3)
			t.expect(scaled.Y).toBeCloseTo(-50 * gain * 0.8, 1e-3)
		end)

		t.it("passes pixels through when the input rate is unusable, drops non-finite deltas", function()
			t.expect(TouchMath.lookPixels(Vector2.new(4, 5), 0.3, 0.8, 0)).toEqual(Vector2.new(4, 5))
			t.expect(TouchMath.lookPixels(Vector2.new(0 / 0, 5), 0.3, 0.8, 0.12)).toEqual(Vector2.zero)
		end)

		t.it("turns TouchConfig.Look.DegreesPerPixel through InputController's processor (sensitivity 1)", function()
			local look = TouchConfig.Look
			local processor = newProcessor()
			-- A 100 px drag right and 50 px drag up.
			local pixels = TouchMath.lookPixels(Vector2.new(100, -50), look.DegreesPerPixel, look.PitchScale, InputConfig.Touch.DegreesPerPixel)
			processor:AddVirtualLook(pixels)
			local delta = processor:ConsumeLookDelta()
			-- Camera convention: positive yaw turns left, positive pitch looks up.
			t.expect(delta.X).toBeCloseTo(-math.rad(100 * look.DegreesPerPixel), 1e-5)
			t.expect(delta.Y).toBeCloseTo(math.rad(50 * look.DegreesPerPixel * look.PitchScale), 1e-5)
		end)

		t.it("lets the TouchSensitivity setting scale the touch rate", function()
			local look = TouchConfig.Look
			local processor = newProcessor()
			processor:SetSettings({
				MouseSensitivity = 1,
				GamepadSensitivity = 1,
				TouchSensitivity = 2,
				InvertY = false,
				ToggleSquid = false,
			}, 0)
			processor:AddVirtualLook(TouchMath.lookPixels(Vector2.new(10, 0), look.DegreesPerPixel, look.PitchScale, InputConfig.Touch.DegreesPerPixel))
			t.expect(processor:ConsumeLookDelta().X).toBeCloseTo(-math.rad(20 * look.DegreesPerPixel), 1e-5)
		end)
	end)

	t.describe("hit tests", function()
		t.it("inCircle / inRect include their edges", function()
			t.expect(TouchMath.inCircle(Vector2.new(3, 4), Vector2.zero, 5)).toBe(true)
			t.expect(TouchMath.inCircle(Vector2.new(3, 4.1), Vector2.zero, 5)).toBe(false)
			local rect = Rect.new(10, 10, 20, 30)
			t.expect(TouchMath.inRect(Vector2.new(10, 30), rect)).toBe(true)
			t.expect(TouchMath.inRect(Vector2.new(9.9, 20), rect)).toBe(false)
		end)

		t.it("measures circle / rect overlap with an optional gap", function()
			local rect = Rect.new(0, 0, 10, 10)
			t.expect(TouchMath.pointRectDistance(Vector2.new(13, 14), rect)).toBeCloseTo(5, 1e-5)
			t.expect(TouchMath.pointRectDistance(Vector2.new(5, 5), rect)).toBe(0)
			t.expect(TouchMath.circleOverlapsRect(Vector2.new(15, 5), 4, rect)).toBe(false)
			t.expect(TouchMath.circleOverlapsRect(Vector2.new(15, 5), 6, rect)).toBe(true)
			t.expect(TouchMath.circleOverlapsRect(Vector2.new(15, 5), 4, rect, 2)).toBe(true)
			t.expect(TouchMath.rectsOverlap(rect, Rect.new(10, 0, 20, 10))).toBe(false)
			t.expect(TouchMath.rectsOverlap(rect, Rect.new(9, 0, 20, 10))).toBe(true)
			t.expect(TouchMath.rectsOverlap(rect, Rect.new(11, 0, 20, 10), 2)).toBe(true)
		end)

		t.it("pastSlop starts a button drag only after the slop distance", function()
			t.expect(TouchMath.pastSlop(Vector2.zero, Vector2.new(3, 4), 6)).toBe(false)
			t.expect(TouchMath.pastSlop(Vector2.zero, Vector2.new(6, 0), 6)).toBe(true)
		end)
	end)

	-- Chat 28: the touch buttons follow the colour-blind toggle at once (no stale cached colour)
	t.describe("accent source", function()
		t.it("reads the owner's live colour every call and falls back without an owner or a value", function()
			local fallback = Color3.fromRGB(255, 198, 46)
			local folder = Instance.new("Folder")
			local alpha = Instance.new("Color3Value")
			alpha.Name = "1"
			alpha.Value = Color3.fromRGB(255, 138, 20)
			alpha.Parent = folder
			local bravo = Instance.new("Color3Value")
			bravo.Name = "2"
			bravo.Value = Color3.fromRGB(47, 91, 255)
			bravo.Parent = folder
			local source = TouchMath.newAccentSource(fallback)
			t.expect(source:Resolve(folder, 1)).toEqual(alpha.Value)
			-- the colour-blind remap rewrites the value on this client: shown at once, same owner
			alpha.Value = Color3.fromRGB(255, 210, 26)
			t.expect(source:Resolve(folder, 1)).toEqual(Color3.fromRGB(255, 210, 26))
			t.expect(source:Resolve(folder, 2)).toEqual(bravo.Value)
			t.expect(source:Resolve(folder, 0)).toEqual(fallback)
			t.expect(source:Resolve(folder, nil)).toEqual(fallback)
			t.expect(source:Resolve(nil, 1)).toEqual(fallback)
			t.expect(source:Resolve(folder, 3)).toEqual(fallback)
			-- a value replaced by a new instance is found again
			alpha:Destroy()
			t.expect(source:Resolve(folder, 1)).toEqual(fallback)
			local again = Instance.new("Color3Value")
			again.Name = "1"
			again.Value = Color3.fromRGB(1, 2, 3)
			again.Parent = folder
			t.expect(source:Resolve(folder, 1)).toEqual(Color3.fromRGB(1, 2, 3))
			folder:Destroy()
		end)
	end)
end
