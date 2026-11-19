--!strict
-- UIKit/UiFx "Ooze" drips (the lobby plates' droplets, 2026-10-05): DripMath's ooze curve (runs down past
-- the authored length, hangs, is pulled back up shorter, rests, runs again; starts where the drip is; each
-- drip of a button has its own lengths and delay) and a bound button whose DripStyle is "Ooze" (attribute
-- or option): its drips rest on the authored shape, hover / gamepad selection ooze them, leave / Reset /
-- disable / destroy stop it, a click splashes and then the ooze resumes, reduced motion keeps the shape.
-- Every other button keeps the kit's rest-hidden drips.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local DripMath = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx.DripMath)

local OOZE = DripMath.Ooze

-- A plate-like button: its art, and two drips behind it (the second shorter), authored centre-anchored.
local function fakePlate(style: string?): (ImageButton, ImageLabel, ImageLabel)
	local button = Instance.new("ImageButton")
	button.Name = "FakePlate"
	button.Size = UDim2.fromOffset(300, 150)
	if style ~= nil then
		button:SetAttribute("DripStyle", style)
	end
	local art = Instance.new("ImageLabel")
	art.Name = "Plate"
	art.Size = UDim2.fromScale(1, 1)
	art.ZIndex = 1
	art.Parent = button
	local function drip(name: string, x: number, h: number): ImageLabel
		local image = Instance.new("ImageLabel")
		image.Name = name
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(x, 0.88)
		image.Size = UDim2.fromScale(0.1, h)
		image.ZIndex = 0
		image.Parent = button
		return image
	end
	return button, drip("Drip1", 0.2, 0.24), drip("Drip2", 0.75, 0.2)
end

-- Waits (up to `timeout` s) until `done()` holds: tweens run slower when Studio draws slowly.
local function waitFor(done: () -> boolean, timeout: number)
	local deadline = os.clock() + timeout
	while not done() and os.clock() < deadline do
		task.wait()
	end
end

-- A drip's live height over its authored one.
local function stretchOf(image: ImageLabel, restScale: number): number
	return image.Size.Y.Scale / restScale
end

return function(t: TestKit.Context)
	t.beforeEach(function()
		UiFx.ResetConfiguration()
		UiFx.Configure({
			PlaySound = function(_cue: string) end,
			ReducedMotion = false,
		})
	end)

	t.afterEach(function()
		UiFx.ResetConfiguration()
	end)

	t.describe("DripMath ooze curve", function()
		t.it("runs down past the authored length, hangs, is pulled back up shorter, rests and runs again", function()
			local period = DripMath.oozePeriod()
			t.expect(period).toBeCloseTo(OOZE.Run + OOZE.Hang + OOZE.Pull + OOZE.Rest, 1e-9)
			t.expect(DripMath.oozeStretch(0, 1)).toBe(DripMath.Shown) -- starts on the authored shape
			t.expect(DripMath.oozeStretch(OOZE.Run, 1)).toBeCloseTo(OOZE.Long[1], 1e-6)
			t.expect(OOZE.Long[1]).toBeGreaterThan(1.3) -- clearly past the authored length
			t.expect(DripMath.oozeStretch(OOZE.Run + OOZE.Hang * 0.5, 1)).toBe(OOZE.Long[1])
			local pulled = OOZE.Run + OOZE.Hang + OOZE.Pull
			t.expect(DripMath.oozeStretch(pulled, 1)).toBeCloseTo(OOZE.Short[1], 1e-6)
			t.expect(OOZE.Short[1]).toBeLessThan(1) -- shorter than authored
			t.expect(DripMath.oozeStretch(pulled + OOZE.Rest * 0.5, 1)).toBe(OOZE.Short[1])
			-- the next run starts from the short drip, not from the authored shape
			t.expect(DripMath.oozeStretch(period, 1)).toBeCloseTo(OOZE.Short[1], 1e-6)
			t.expect(DripMath.oozeStretch(period + OOZE.Run, 1)).toBeCloseTo(OOZE.Long[1], 1e-6)
		end)

		t.it("eases like a hanging drop: a quick start down, a slow start back up", function()
			local down = DripMath.oozeStretch(OOZE.Run * 0.25, 1)
			t.expect((down - 1) / (OOZE.Long[1] - 1)).toBeGreaterThan(0.3) -- Sine Out: well past a quarter
			local up = DripMath.oozeStretch(OOZE.Run + OOZE.Hang + OOZE.Pull * 0.25, 1)
			t.expect((OOZE.Long[1] - up) / (OOZE.Long[1] - OOZE.Short[1])).toBeLessThan(0.15) -- Sine In: barely moved
		end)

		t.it("starts where the drip is, and keeps the drips of one button out of step", function()
			t.expect(DripMath.oozeStretch(0, 1, 1.3)).toBe(1.3)
			t.expect(DripMath.oozeStretch(OOZE.Run, 1, 1.3)).toBeCloseTo(OOZE.Long[1], 1e-6)
			t.expect(DripMath.oozeStretch(1, 1, 0 / 0)).toBeCloseTo(DripMath.oozeStretch(1, 1), 1e-9) -- NaN ignored
			t.expect(DripMath.oozeStretch(OOZE.Delay[2] * 0.5, 2)).toBe(DripMath.Shown) -- still waiting its turn
			t.expect(OOZE.Long[1]).never.toBe(OOZE.Long[2])
			for index = 1, 6 do
				for step = 0, 160 do
					local stretch = DripMath.oozeStretch(step * 0.05, index)
					t.expect(stretch >= 0.6 and stretch <= 1.7).toBe(true) -- never hidden, never absurdly long
				end
			end
		end)

		t.it("reads the style from untrusted values", function()
			t.expect(DripMath.styleOf("Ooze")).toBe("Ooze")
			t.expect(DripMath.styleOf("ooze")).toBe("Run")
			t.expect(DripMath.styleOf(nil)).toBe("Run")
			t.expect(DripMath.styleOf(5)).toBe("Run")
		end)
	end)

	t.describe("a button with DripStyle Ooze", function()
		t.it("rests on the authored shape, oozes while hovered and comes back when left", function()
			local button, drip1, drip2 = fakePlate("Ooze")
			local rest1, rest2 = drip1.Size.Y.Scale, drip2.Size.Y.Scale
			local handle = UiFx.Button(button)
			local drips = UiFx.Drips(button) :: UiFx.DripSet
			local state = drips:GetState()
			t.expect(state.Style).toBe("Ooze")
			t.expect(state.RestHidden).toBe(false)
			t.expect(state.Oozing).toBe(false)
			t.expect(state.Visible).toEqual({ true, true })
			t.expect(stretchOf(drip1, rest1)).toBeCloseTo(1, 1e-6)
			t.expect(drip1.AnchorPoint.Y).toBe(0) -- re-expressed top-anchored: it runs down from a fixed top
			handle:Feed("PointerEnter")
			t.expect(drips:IsOozing()).toBe(true)
			task.wait(0.6)
			t.expect(stretchOf(drip1, rest1)).toBeGreaterThan(1.15) -- running down
			t.expect(stretchOf(drip2, rest2)).toBeGreaterThan(1) -- after its delay
			t.expect(stretchOf(drip1, rest1)).toBeGreaterThan(stretchOf(drip2, rest2)) -- out of step
			handle:Feed("PointerLeave")
			t.expect(drips:IsOozing()).toBe(false)
			waitFor(function(): boolean
				return math.abs(stretchOf(drip1, rest1) - 1) < 1e-4 and math.abs(stretchOf(drip2, rest2) - 1) < 1e-4
			end, 2)
			t.expect(stretchOf(drip1, rest1)).toBeCloseTo(1, 1e-4)
			t.expect(stretchOf(drip2, rest2)).toBeCloseTo(1, 1e-4)
			t.expect(drips:GetState().Visible).toEqual({ true, true })
			handle:Destroy()
			button:Destroy()
		end)

		t.it("oozes for gamepad selection; Reset, disabling and Destroy stop it", function()
			local button, drip1 = fakePlate("Ooze")
			local rest = drip1.Size.Y.Scale
			local handle = UiFx.Button(button)
			local drips = UiFx.Drips(button) :: UiFx.DripSet
			handle:Feed("SelectionGained")
			t.expect(drips:IsOozing()).toBe(true)
			task.wait(0.3)
			handle:Reset() -- the screen was hidden: the authored shape at once
			t.expect(drips:IsOozing()).toBe(false)
			t.expect(stretchOf(drip1, rest)).toBeCloseTo(1, 1e-6)
			handle:Feed("PointerEnter")
			t.expect(drips:IsOozing()).toBe(true)
			handle:SetDisabled(true)
			t.expect(drips:IsOozing()).toBe(false)
			handle:Destroy()
			t.expect(drips:IsOozing()).toBe(false)
			t.expect(drip1.AnchorPoint).toBe(Vector2.new(0.5, 0.5)) -- the authored pose is back
			button:Destroy()
		end)

		t.it("splashes on a click, then oozes again while still hovered", function()
			local button = fakePlate("Ooze")
			local handle = UiFx.Button(button)
			local drips = UiFx.Drips(button) :: UiFx.DripSet
			handle:Feed("PointerEnter")
			task.wait(0.2)
			handle:Splash()
			t.expect(drips:IsOozing()).toBe(false)
			t.expect(drips:GetState().Targets[1]).toBe(DripMath.stretchFor("Pull", 1))
			waitFor(function(): boolean
				return drips:IsOozing()
			end, UiFx.Timing.OozeResume + 2)
			t.expect(drips:IsOozing()).toBe(true)
			handle:Feed("PointerLeave")
			t.expect(drips:IsOozing()).toBe(false)
			handle:Destroy()
			button:Destroy()
		end)

		t.it("keeps the authored shape with reduced motion", function()
			UiFx.Configure({ ReducedMotion = true })
			local button, drip1 = fakePlate("Ooze")
			local rest = drip1.Size.Y.Scale
			local handle = UiFx.Button(button)
			local drips = UiFx.Drips(button) :: UiFx.DripSet
			handle:Feed("PointerEnter")
			t.expect(drips:IsOozing()).toBe(false)
			task.wait(0.3)
			t.expect(stretchOf(drip1, rest)).toBeCloseTo(1, 1e-6)
			t.expect(drip1.Visible).toBe(true)
			handle:Feed("PointerLeave")
			t.expect(drip1.Visible).toBe(true)
			handle:Destroy()
			button:Destroy()
		end)

		t.it("also takes the style as an option; other buttons keep the kit's rest-hidden drips", function()
			local optioned = fakePlate()
			local first = UiFx.Button(optioned, { DripStyle = "Ooze" })
			t.expect((UiFx.Drips(optioned) :: UiFx.DripSet).Style).toBe("Ooze")
			local plain = fakePlate()
			local second = UiFx.Button(plain)
			local set = UiFx.Drips(plain) :: UiFx.DripSet
			t.expect(set.Style).toBe("Run")
			t.expect(set.RestHidden).toBe(true)
			t.expect(set:IsHidden()).toBe(true)
			second:Feed("PointerEnter")
			t.expect(set:IsOozing()).toBe(false)
			local junk = fakePlate("Wobble") -- an unknown value: the kit default
			local third = UiFx.Button(junk)
			t.expect((UiFx.Drips(junk) :: UiFx.DripSet).Style).toBe("Run")
			for _, handle in { first, second, third } do
				handle:Destroy()
			end
			optioned:Destroy()
			plain:Destroy()
			junk:Destroy()
		end)

		t.it("stops oozing when its button is destroyed mid-hover", function()
			local button = fakePlate("Ooze")
			local handle = UiFx.Button(button)
			local drips = UiFx.Drips(button) :: UiFx.DripSet
			handle:Feed("PointerEnter")
			t.expect(drips:IsOozing()).toBe(true)
			button:Destroy()
			task.wait() -- (Destroying handlers run deferred)
			t.expect(drips:IsOozing()).toBe(false)
		end)
	end)
end
