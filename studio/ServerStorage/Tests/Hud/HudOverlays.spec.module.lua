--!strict
-- Hud/HudOverlays (Chat 38, user requests 2026-10-04): the damage-direction arcs (DamageArcModel + the
-- DamageArcs layer: direction from the camera, intensity from accumulated damage, several sources, fades)
-- and the ink warning beside the crosshair's gauge (InkWarningModel + the InkWarning label on a detached,
-- script-free copy of the designer's GameplayHUDScreen). Edit mode; the place is only read.
-- (2026-10-28, old HUD cleanup stage 2) the ink crescent is gone: the layer's cases draw the live template's arrow
-- (Screen.IncomingShot.Indicator, on the same kind of detached copy); the crescent-only checks (its drips inside the
-- layer, its beads clear of the crosshair, its pieces inside each group) went with it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local DamageArcModel = require(MatchHudFolder.Models.DamageArcModel)
local DamageArcs = require(MatchHudFolder.Screens.DamageArcs)
local InkWarning = require(MatchHudFolder.Screens.InkWarning)
local InkWarningModel = require(MatchHudFolder.Models.InkWarningModel)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local RED = Color3.fromRGB(238, 42, 70)
local MAGENTA = Color3.fromHex("#e02cd8")

-- A camera at the origin looking along -Z (right = +X), pitched down `pitch` degrees.
local function cameraFrame(pitch: number?): CFrame
	return CFrame.lookAt(Vector3.zero, Vector3.new(0, 0, -1)) * CFrame.Angles(-math.rad(pitch or 0), 0, 0)
end

local function input(overrides: { [string]: any }): InkWarningModel.Input
	local base: { [string]: any } = { Alive = true, Ink = 80, MaxInk = 100, Ammo = 20, MagSize = 30, Reserve = 10, Reloading = false, Now = 1 }
	for key, value in overrides do
		base[key] = value
	end
	return base :: any
end

local function hudCopy(host: Instance): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local source = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
	if source == nil or not source:IsA("ScreenGui") then
		return nil
	end
	return ScreenCloner.CloneScreen(source, host)
end

-- (2026-10-28, old HUD cleanup stage 2) The damage arrow of a detached copy of the live template
-- (Screen.IncomingShot.Indicator: the arcs are copies of it), or nil when the place has none.
local function arrowOf(host: Instance): ImageLabel?
	local gui = hudCopy(host)
	local root = if gui ~= nil then gui:FindFirstChild("Screen") else nil
	local shot = if root ~= nil then root:FindFirstChild("IncomingShot") else nil
	local indicator = if shot ~= nil then shot:FindFirstChild("Indicator") else nil
	if indicator ~= nil and indicator:IsA("ImageLabel") then
		return indicator
	end
	return nil
end

return function(t: TestKit.Context)
	t.describe("DamageArcModel", function()
		t.it("points at the source from the camera's flat heading: ahead 0, right +90, left -90, behind 180", function()
			local origin = Vector3.zero
			for _, pitch in { 0, 35, -20 } do
				local camera = cameraFrame(pitch)
				t.expect(DamageArcModel.screenAngle(camera, origin, Vector3.new(0, 3, -20)) :: number).toBeCloseTo(0, 1e-6)
				t.expect(DamageArcModel.screenAngle(camera, origin, Vector3.new(20, -2, 0)) :: number).toBeCloseTo(math.pi / 2, 1e-6)
				t.expect(DamageArcModel.screenAngle(camera, origin, Vector3.new(-20, 0, 0)) :: number).toBeCloseTo(-math.pi / 2, 1e-6)
				t.expect(math.abs(DamageArcModel.screenAngle(camera, origin, Vector3.new(0, 0, 20)) :: number)).toBeCloseTo(math.pi, 1e-6)
			end
			-- the camera turning right by 90 degrees: a source that was on the right is now ahead
			local turned = CFrame.lookAt(Vector3.zero, Vector3.new(1, 0, 0))
			t.expect(DamageArcModel.screenAngle(turned, origin, Vector3.new(20, 0, 0)) :: number).toBeCloseTo(0, 1e-6)
			-- straight down: the camera's up vector is "ahead"; a source on top of the player has no direction
			local down = CFrame.lookAt(Vector3.new(0, 30, 0), Vector3.zero, Vector3.new(0, 0, -1))
			t.expect(DamageArcModel.screenAngle(down, origin, Vector3.new(0, 0, -10)) :: number).toBeCloseTo(0, 1e-3)
			t.expect(DamageArcModel.screenAngle(cameraFrame(), origin, Vector3.new(0, 15, 0))).toBeNil()
		end)

		t.it("one arc per attacker (or splash spot); intensity grows with steady fire and decays", function()
			local model = DamageArcModel.new()
			local arc = model:Add(4, Vector3.new(0, 0, -20), MAGENTA, 34, 0)
			t.expect(arc.Intensity).toBeCloseTo(0.34, 1e-9)
			for step = 1, 3 do
				model:Add(4, Vector3.new(1, 0, -20), MAGENTA, 34, step * 0.1)
			end
			t.expect(#model:GetArcs()).toBe(1)
			t.expect(arc.Hits).toBe(4)
			t.expect(arc.Intensity).toBe(1) -- ~136 HP in 0.3 s
			t.expect(arc.Source).toBe(Vector3.new(1, 0, -20))
			-- a chip hit long after: the old damage has decayed
			model:Add(4, Vector3.new(0, 0, -20), MAGENTA, 10, 30)
			t.expect(arc.Intensity).toBe(DamageArcModel.MinIntensity)
			-- splash without an attacker: one arc per spot
			t.expect(DamageArcModel.keyOf(nil, Vector3.new(1, 0, 1))).toBe(DamageArcModel.keyOf(nil, Vector3.new(2, 4, -1)))
			t.expect(DamageArcModel.keyOf(nil, Vector3.new(1, 0, 1))).never.toBe(DamageArcModel.keyOf(nil, Vector3.new(30, 0, 1)))
			t.expect(DamageArcModel.keyOf(7, Vector3.zero)).toBe("c7")
		end)

		t.it("fades in, holds longer for stronger hits, stays on screen dimmed, fades out; a new hit refreshes it", function()
			local model = DamageArcModel.new()
			local weak = model:Add(1, Vector3.new(0, 0, -5), RED, 20, 0)
			local strong = model:Add(2, Vector3.new(5, 0, 0), RED, 150, 0)
			t.expect(DamageArcModel.alpha(weak, 0)).toBe(0)
			t.expect(DamageArcModel.alpha(weak, DamageArcModel.FadeIn)).toBe(1)
			-- full strength for the hold (longer for stronger hits), then it settles to the linger strength
			t.expect(DamageArcModel.holdOf(strong) > DamageArcModel.holdOf(weak)).toBe(true)
			t.expect(DamageArcModel.alpha(weak, DamageArcModel.holdOf(weak))).toBe(1)
			t.expect(DamageArcModel.alpha(strong, DamageArcModel.holdOf(weak) + 0.01)).toBe(1)
			local settled = DamageArcModel.holdOf(weak) + DamageArcModel.Settle
			t.expect(DamageArcModel.alpha(weak, settled)).toBeCloseTo(DamageArcModel.LingerAlpha, 1e-6)
			t.expect(DamageArcModel.LingerAlpha >= 0.7).toBe(true) -- clearly on screen
			-- (user request 2026-10-08) it stays on screen until Linger s after the latest hit, then fades out
			t.expect(DamageArcModel.Linger >= 5).toBe(true)
			t.expect(DamageArcModel.alpha(weak, DamageArcModel.Linger)).toBeCloseTo(DamageArcModel.LingerAlpha, 1e-6)
			t.expect(DamageArcModel.alpha(weak, DamageArcModel.Linger + DamageArcModel.Fade / 2)).toBeCloseTo(DamageArcModel.LingerAlpha / 2, 1e-6)
			model:Step(DamageArcModel.Linger - 0.01)
			t.expect(#model:GetArcs()).toBe(2) -- both still on screen
			model:Add(2, Vector3.new(5, 0, 0), RED, 10, 3) -- the strong one's attacker hits again
			local weakEnd = DamageArcModel.Linger + DamageArcModel.Fade
			model:Step(weakEnd + 0.01)
			t.expect(#model:GetArcs()).toBe(1) -- the weak one is gone, the refreshed one stays
			t.expect(DamageArcModel.alpha(strong, 3.2)).toBe(1) -- back to full strength after the new hit
			model:Step(1000)
			t.expect(#model:GetArcs()).toBe(0)
		end)

		t.it("follows its attacker for Track s after the latest hit; their splat (End) fades it out", function()
			local model = DamageArcModel.new()
			local arc = model:Add(3, Vector3.new(0, 0, -10), RED, 40, 0)
			t.expect(DamageArcModel.tracking(arc, 1)).toBe(true)
			t.expect(DamageArcModel.tracking(arc, DamageArcModel.Track + 0.01)).toBe(false)
			local splash = model:Add(nil, Vector3.new(4, 0, 4), RED, 40, 0)
			t.expect(DamageArcModel.tracking(splash, 0.5)).toBe(false) -- no attacker to follow
			-- the attacker splatted at 2 s: their arc fades out over GoneFade (the splash's stays)
			model:End(3, 2)
			t.expect(DamageArcModel.tracking(arc, 2)).toBe(false)
			t.expect(DamageArcModel.alpha(arc, 2)).toBeCloseTo(DamageArcModel.LingerAlpha, 1e-6)
			t.expect(DamageArcModel.alpha(arc, 2 + DamageArcModel.GoneFade / 2)).toBeCloseTo(DamageArcModel.LingerAlpha / 2, 1e-6)
			model:Step(2 + DamageArcModel.GoneFade + 0.01)
			t.expect(#model:GetArcs()).toBe(1)
			t.expect(model:GetArcs()[1]).toBe(splash)
			-- a hit after End (a shot already on its way, or back from a respawn): it shows again
			local back = model:Add(5, Vector3.new(0, 0, -10), RED, 40, 10)
			model:End(5, 11)
			model:Add(5, Vector3.new(0, 0, -10), RED, 40, 11.1)
			t.expect(back.EndedAt).toBeNil()
			t.expect(DamageArcModel.alpha(back, 11.2)).toBe(1)
		end)

		t.it("keeps at most Max arcs: the one closest to fading out makes room", function()
			local model = DamageArcModel.new()
			for id = 1, DamageArcModel.Max do
				model:Add(id, Vector3.new(id, 0, -10), RED, 40, id * 0.01)
			end
			model:Add(99, Vector3.new(0, 0, 10), RED, 40, 1)
			local arcs = model:GetArcs()
			t.expect(#arcs).toBe(DamageArcModel.Max)
			local keys: { string } = {}
			for _, arc in arcs do
				table.insert(keys, arc.Key)
			end
			t.expect(table.find(keys, "c1")).toBeNil() -- the oldest went
			t.expect(table.find(keys, "c99")).never.toBeNil()
		end)
	end)

	t.describe("DamageArcs layer", function()
		-- (2026-10-28, old HUD cleanup stage 2) the arcs are copies of the live template's arrow, with the template's own
		-- RingRadius, DW / DH, JellyPop and NoTint; a template without the arrow fails here (the HUD would show no arcs)
		t.it("shows one arrow per source on the ring, turned toward it, and fades it away", function()
			local host = Instance.new("Folder")
			local indicator = arrowOf(host)
			if indicator == nil then
				host:Destroy()
				t.fail("no Screen.IncomingShot.Indicator on the GameplayHUDScreen template")
				return
			end
			local root = Instance.new("Frame")
			root.Size = UDim2.fromOffset(1920, 1080)
			root.Parent = host
			local overlay = DamageArcs.new(root, { Indicator = indicator })
			local camera = Instance.new("Camera")
			camera.CFrame = cameraFrame(20)
			local function step(now: number)
				overlay:Step({ Now = now, Dt = 1 / 60, Camera = camera, Origin = Vector3.zero, Locate = nil })
			end
			overlay:OnDamage(4, Vector3.new(20, 0, 0), MAGENTA, 60, 0) -- right
			overlay:OnDamage(nil, Vector3.new(-6, 0, 6), RED, 30, 0) -- behind-left splash
			step(0.2)
			local seen = overlay:Inspect()
			t.expect(seen.Count).toBe(2)
			local rows: { [string]: { [string]: any } } = {}
			for _, row in seen.Arcs do
				rows[row.Key] = row
			end
			local splash = DamageArcModel.keyOf(nil, Vector3.new(-6, 0, 6))
			t.expect(rows.c4.Angle).toBe(90)
			t.expect(math.abs(rows[splash].Angle + 135) <= 1).toBe(true)
			-- (2026-10-28) intensity: the harder hit (60 damage) shows bolder than the splash (30)
			t.expect(rows.c4.Intensity > rows[splash].Intensity).toBe(true)
			t.expect(rows.c4.Transparency < rows[splash].Transparency).toBe(true)
			-- the arrow: rotated toward the source and, once its pop has settled, its middle on the ring's right side
			for frame = 1, 84 do
				step(0.2 + frame / 60)
			end
			local layer = root:FindFirstChild("DamageArcs") :: Frame
			local arrow: ImageLabel? = nil
			for _, child in layer:GetChildren() do
				if child:IsA("ImageLabel") and child.Visible and math.abs(child.Rotation - 90) < 1 then
					arrow = child
				end
			end
			t.expect(arrow ~= nil).toBe(true)
			local placed = arrow :: ImageLabel
			t.expect(placed.Image).toBe(indicator.Image)
			local radius = DamageArcs.indicatorStyle(indicator).Radius -- the template's RingRadius (else Geometry.Radius)
			t.expect(math.abs(placed.Position.X.Scale - (0.5 + radius)) < 0.01).toBe(true)
			t.expect(math.abs(placed.Position.Y.Scale - 0.5) < 0.01).toBe(true)
			-- the camera turns right: the same attacker is now ahead
			camera.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(1, 0, 0))
			for frame = 1, 30 do
				step(1.6 + frame / 60)
			end
			for _, row in overlay:Inspect().Arcs do
				if row.Key == "c4" then
					t.expect(math.abs(row.Angle) <= 1).toBe(true)
				end
			end
			-- hidden with the stage map, gone after the fade
			overlay:SetVisible(false)
			t.expect(layer.Visible).toBe(false)
			overlay:SetVisible(true)
			step(30)
			t.expect(overlay:Inspect().Count).toBe(0)
			overlay:Destroy()
			host:Destroy()
		end)

		t.it("keeps its layer square and scale-based (the same look at every resolution): Max copies of the arrow at its design size", function()
			local host = Instance.new("Folder")
			local indicator = arrowOf(host)
			if indicator == nil then
				host:Destroy()
				t.fail("no Screen.IncomingShot.Indicator on the GameplayHUDScreen template")
				return
			end
			local root = Instance.new("Frame")
			root.Parent = host
			local overlay = DamageArcs.new(root, { Indicator = indicator })
			local layer = root:FindFirstChild("DamageArcs") :: Frame
			t.expect(layer.Size).toBe(UDim2.fromScale(DamageArcs.Geometry.LayerScale, DamageArcs.Geometry.LayerScale))
			t.expect(layer:FindFirstChildOfClass("UIAspectRatioConstraint") ~= nil).toBe(true)
			-- one pooled copy per source it can show, sized in layer units (DW x DH of the 1080 p screen), hidden until a hit
			local size = DamageArcs.indicatorSize(indicator)
			local arrows = 0
			for _, child in layer:GetChildren() do
				if child:IsA("ImageLabel") then
					arrows += 1
					t.expect(child.Size).toBe(UDim2.fromScale(size.X, size.Y))
					t.expect(child.Visible).toBe(false)
				end
			end
			t.expect(arrows).toBe(DamageArcModel.Max)
			overlay:Destroy()
			host:Destroy()
		end)

		t.it("(2026-10-28) draws nothing without an Indicator, and stays safe to step, inspect and destroy", function()
			local root = Instance.new("Frame")
			local overlay = DamageArcs.new(root)
			local layer = root:FindFirstChild("DamageArcs") :: Frame
			local camera = Instance.new("Camera")
			camera.CFrame = cameraFrame()
			overlay:OnDamage(4, Vector3.new(20, 0, 0), MAGENTA, 60, 0)
			overlay:Step({ Now = 0.2, Dt = 1 / 60, Camera = camera, Origin = Vector3.zero })
			t.expect(#layer:GetChildren()).toBe(1) -- only its UIAspectRatioConstraint: no slots
			local seen = overlay:Inspect()
			t.expect(seen.Count).toBe(0)
			t.expect(seen.Indicator).toBeNil()
			overlay:SetVisible(false)
			overlay:Clear()
			overlay:Destroy()
			t.expect(layer.Parent).toBeNil()
			root:Destroy()
		end)
	end)

	t.describe("InkWarningModel", function()
		t.it("warns LOW INK at 25 % with hysteresis (off again above 32 %), nothing while splatted", function()
			local model = InkWarningModel.new()
			t.expect(model:Update(input({ Ink = 40 }))).toBe("None")
			t.expect(model:Update(input({ Ink = 25 }))).toBe("Low")
			t.expect(model:Update(input({ Ink = 30 }))).toBe("Low") -- no flicker at the edge
			t.expect(model:Update(input({ Ink = 33 }))).toBe("None")
			t.expect(model:Update(input({ Ink = 10, Alive = false }))).toBe("None")
		end)

		t.it("NO INK when nothing can be fired or reloaded, RELOAD when the magazine is empty but ink remains", function()
			local model = InkWarningModel.new()
			t.expect(model:Update(input({ Ammo = 0, Reserve = 0, Ink = 2 }))).toBe("NoInk")
			t.expect(model:Update(input({ Ammo = 0, Reserve = 4, Ink = 60 }))).toBe("Reload")
			t.expect(model:Update(input({ Ammo = 0, Reserve = 4, Ink = 20 }))).toBe("Reload") -- reload outranks low
			t.expect(model:Update(input({ Ammo = 0, Reserve = 4, Reloading = true, Ink = 60 }))).toBe("None")
			t.expect(model:Update(input({ Ammo = 5, Reserve = 0, Ink = 2 }))).toBe("Low") -- rounds left to fire
			-- a weapon without a magazine (fires from the tank): empty tank = NO INK
			t.expect(model:Update(input({ MagSize = 0, Ammo = nil, Ink = 1 }))).toBe("NoInk")
			t.expect(model:Update(input({ MagSize = 0, Ammo = nil, Ink = 50 }))).toBe("None")
		end)

		t.it("a reload refused for ink shows NO INK for a moment, then the normal message again", function()
			local model = InkWarningModel.new()
			model:Refused(10)
			t.expect(model:Update(input({ Ink = 3, Ammo = 7, Reserve = 0, Now = 10.2 }))).toBe("NoInk")
			t.expect(model:Update(input({ Ink = 3, Ammo = 7, Reserve = 0, Now = 10 + InkWarningModel.RefusedHold + 0.1 }))).toBe("Low")
			t.expect(InkWarningModel.text("Low")).toBeNil() -- (2026-10-12, user request) no LOW INK text
			t.expect(InkWarningModel.text("NoInk")).toBe("NO INK")
			t.expect(InkWarningModel.text("Reload")).toBe("RELOAD")
			t.expect(InkWarningModel.text("None")).toBeNil()
		end)
	end)

	t.describe("InkWarning label", function()
		t.it("uses the HUD's text style beside the gauge; RELOAD shows the device's key (none on touch)", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.skip("no GameplayHUDScreen template in this place", function() end)
				host:Destroy()
				return
			end
			local root = gui:FindFirstChild("Screen") :: Instance
			local warning = InkWarning.new(root)
			t.expect(warning ~= nil).toBe(true)
			local shown = warning :: InkWarning.Warning
			local label = root:FindFirstChild("InkWarning", true) :: GuiObject
			t.expect(label.Parent and label.Parent.Name).toBe("Crosshair")
			t.expect(label.Position.X.Scale >= 1).toBe(true) -- right of the gauge (x 0.84-0.97 of the crosshair)
			local found = label:FindFirstChild("Text")
			t.expect(found ~= nil and found:IsA("TextLabel")).toBe(true)
			local text = found :: TextLabel
			-- (2026-11-18, FinalV5 D29) FinalV5's HUD texts are Luckiest Guy; FinalV4 keeps FredokaOne
			local family = if gui:GetAttribute("Version") == "FinalV5" then "LuckiestGuy" else "Fredoka"
			t.expect(string.find(text.FontFace.Family, family) ~= nil).toBe(true)
			shown:Show("Low", { Now = 1, Device = "KeyboardMouse" })
			t.expect(shown:Inspect().Text).toBeNil() -- (2026-10-12, user request) low ink shows no text
			t.expect(shown:Inspect().Key).toBeNil()
			shown:Show("Reload", { Now = 2, Device = "KeyboardMouse" })
			t.expect(shown:Inspect().Text).toBe("RELOAD")
			t.expect(shown:Inspect().Key).toBe("R")
			shown:Show("Reload", { Now = 2.1, Device = "Touch" })
			t.expect(shown:Inspect().Key).toBeNil()
			shown:Show("NoInk", { Now = 3, Device = "Gamepad" })
			t.expect(shown:Inspect().Text).toBe("NO INK")
			t.expect(text.TextColor3).toBe(RED)
			shown:Show("None", { Now = 4, Device = "KeyboardMouse" })
			t.expect(shown:Inspect().Text).toBeNil()
			shown:SetVisible(false)
			shown:Show("Low", { Now = 5, Device = "KeyboardMouse" })
			t.expect(label.Visible).toBe(false) -- the stage map is open
			shown:Destroy()
			host:Destroy()
		end)
	end)
end
