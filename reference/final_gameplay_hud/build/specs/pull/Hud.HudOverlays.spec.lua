--!strict
-- Hud/HudOverlays (Chat 38, user requests 2026-10-04): the damage-direction arcs (DamageArcModel + the
-- DamageArcs layer: direction from the camera, intensity from accumulated damage, several sources, fades)
-- and the ink warning beside the crosshair's gauge (InkWarningModel + the InkWarning label on a detached,
-- script-free copy of the designer's GameplayHUDScreen). Edit mode; the place is only read.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local V1 = require(script.Parent.Parent.Parent.DevTools.HudV1Template) -- (2026-10-14, GameplayNew) the V1 HUD these checks were written for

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
	local source = if folder ~= nil then V1(folder:FindFirstChild("GameplayHUDScreen")) else nil
	if source == nil or not source:IsA("ScreenGui") then
		return nil
	end
	return ScreenCloner.CloneScreen(source, host)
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
		t.it("shows one ink crescent per source on the ring, turned toward it, and fades it away", function()
			local root = Instance.new("Frame")
			root.Size = UDim2.fromOffset(1920, 1080)
			local overlay = DamageArcs.new(root)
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
			local angles: { [string]: number } = {}
			for _, row in seen.Arcs do
				angles[row.Key] = row.Angle
			end
			t.expect(angles.c4).toBe(90)
			t.expect(math.abs(angles[DamageArcModel.keyOf(nil, Vector3.new(-6, 0, 6))] + 135) <= 1).toBe(true)
			-- the arc's group: rotated toward the source, centred on the ring's right side
			local layer = root:FindFirstChild("DamageArcs") :: Frame
			local group: CanvasGroup? = nil
			for _, child in layer:GetChildren() do
				if child:IsA("CanvasGroup") and child.Visible and math.abs(child.Rotation - 90) < 1 then
					group = child
				end
			end
			t.expect(group ~= nil).toBe(true)
			local placed = group :: CanvasGroup
			t.expect(placed.Position.X.Scale > 0.8).toBe(true)
			t.expect(math.abs(placed.Position.Y.Scale - 0.5) < 0.02).toBe(true)
			-- the camera turns right: the same attacker is now ahead
			camera.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(1, 0, 0))
			for frame = 1, 30 do
				step(0.2 + frame / 60)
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
			root:Destroy()
		end)

		t.it("fits every piece inside its layer (the same look at every resolution)", function()
			local root = Instance.new("Frame")
			local overlay = DamageArcs.new(root)
			local layer = root:FindFirstChild("DamageArcs") :: Frame
			t.expect(layer.Size).toBe(UDim2.fromScale(DamageArcs.Geometry.LayerScale, DamageArcs.Geometry.LayerScale))
			t.expect(layer:FindFirstChildOfClass("UIAspectRatioConstraint") ~= nil).toBe(true)
			-- the outermost ink (the middle drip's drop) stays inside the layer's circle: within the screen
			local g = DamageArcs.Geometry
			t.expect(g.Radius + g.BeadMax * 0.25 + g.DripLength + g.DropSize / 2 + g.Outline < 0.5).toBe(true)
			-- and the innermost ink stays clear of the crosshair and its gauge (the crosshair frame is 0.185 of
			-- the screen height: its gauge ends ~0.09 from the centre; the layer is half the shorter side)
			t.expect((g.Radius - g.BeadMax / 2 - g.Outline) * g.LayerScale > 0.12).toBe(true)
			local groups = 0
			for _, child in layer:GetChildren() do
				if child:IsA("CanvasGroup") then
					groups += 1
					for _, piece in child:GetChildren() do
						if piece:IsA("GuiObject") then
							t.expect(piece.Position.X.Scale >= 0 and piece.Position.X.Scale <= 1).toBe(true)
							t.expect(piece.Position.Y.Scale >= 0 and piece.Position.Y.Scale <= 1).toBe(true)
						end
					end
				end
			end
			t.expect(groups).toBe(DamageArcModel.Max)
			overlay:Destroy()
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
			t.expect(string.find(text.FontFace.Family, "Fredoka") ~= nil).toBe(true)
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
