--!strict
-- (2026-10-10, user request: "add the gun to first person view") CharacterVisualController/ViewGun: where the held gun's
-- Grip sits in front of the first-person camera (bottom right, centred while aiming down sights), the turn sway and its
-- limit, the reload pose, the wall pull-back and the walk bob. Pure, fixed steps.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ViewGun = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.ViewGun)

local DT = 1 / 60
local GUN = CameraConfig.FirstPerson.Gun
local CAMERA = CFrame.new(10, 5.4, -3) * CFrame.Angles(-0.1, 0.6, 0)
-- (2026-10-10) the hip-fire angles (turned in, canted) on top of the view
local HIP = CFrame.Angles(math.rad(GUN.HipAngles.X), math.rad(GUN.HipAngles.Y), math.rad(GUN.HipAngles.Z))

local function input(overrides: { [string]: any }?): any
	local value: { [string]: any } = {
		Camera = CAMERA,
		Speed = 0,
		Grounded = true,
		Zoomed = false,
		Reloading = false,
		Length = 2,
		Clearance = nil,
	}
	for key, v in overrides or {} do
		value[key] = v
	end
	return value
end

local function settle(state: ViewGun.State, overrides: { [string]: any }?, frames: number?): CFrame
	local grip = CFrame.identity
	for _ = 1, frames or 240 do
		grip = ViewGun.step(state, DT, input(overrides))
	end
	return grip
end

local function angleBetween(a: CFrame, b: CFrame): number
	local _, angle = a.Rotation:ToObjectSpace(b.Rotation):ToAxisAngle()
	return math.deg(angle)
end

return function(t: TestKit.Context)
	t.describe("ViewGun", function()
		t.it("holds the gun bottom right, barrel along the view", function()
			local state = ViewGun.new()
			local grip = settle(state)
			local local_ = CAMERA:PointToObjectSpace(grip.Position)
			t.expect((local_ - GUN.Offset).Magnitude).toBeLessThan(1e-3)
			t.expect(local_.X).toBeGreaterThan(0) -- right
			t.expect(local_.Y).toBeLessThan(0) -- low
			t.expect(angleBetween(grip, CAMERA * HIP)).toBeLessThan(0.01)
		end)

		t.it("centres it under the crosshair while aiming down sights", function()
			local state = ViewGun.new()
			local grip = settle(state, { Zoomed = true })
			t.expect((CAMERA:PointToObjectSpace(grip.Position) - GUN.ZoomOffset).Magnitude).toBeLessThan(1e-3)
			local back = settle(state, { Zoomed = false })
			t.expect((CAMERA:PointToObjectSpace(back.Position) - GUN.Offset).Magnitude).toBeLessThan(1e-3)
		end)

		t.it("trails a fast turn by at most SwayMax and catches up", function()
			local state = ViewGun.new()
			settle(state)
			local turned = CAMERA * CFrame.Angles(0, math.rad(90), 0)
			local grip = ViewGun.step(state, DT, input({ Camera = turned }))
			local behind = angleBetween(grip, turned * HIP)
			t.expect(behind).toBeGreaterThan(1)
			t.expect(behind).toBeLessThan(GUN.SwayMax + 0.01)
			local later = settle(state, { Camera = turned }, 120)
			t.expect(angleBetween(later, turned * HIP)).toBeLessThan(0.05)
		end)

		t.it("drops and tilts it muzzle-up while reloading", function()
			local state = ViewGun.new()
			local grip = settle(state, { Reloading = true })
			local local_ = CAMERA:PointToObjectSpace(grip.Position)
			t.expect(local_.Y).toBeCloseTo(GUN.Offset.Y - GUN.ReloadDrop, 1e-3)
			local barrel = CAMERA:VectorToObjectSpace(grip.LookVector)
			t.expect(barrel.Y).toBeGreaterThan(0.3) -- pointing up
		end)

		t.it("pulls it back from a wall in front of the eye, up to PullMax", function()
			local state = ViewGun.new()
			local need = -GUN.Offset.Z + 2 + GUN.WallGap
			local grip = settle(state, { Clearance = need - 0.5 })
			t.expect(CAMERA:PointToObjectSpace(grip.Position).Z).toBeCloseTo(GUN.Offset.Z + 0.5, 1e-3)
			local hugging = settle(state, { Clearance = 0.2 })
			t.expect(CAMERA:PointToObjectSpace(hugging.Position).Z).toBeCloseTo(GUN.Offset.Z + GUN.PullMax, 1e-3)
			t.expect(ViewGun.reach(2)).toBeGreaterThan(need - 1e-6)
		end)

		t.it("bobs only while walking on the ground, within BobAmount", function()
			local state = ViewGun.new()
			local maxSide, maxDown = 0, 0
			for _ = 1, 240 do
				local grip = ViewGun.step(state, DT, input({ Speed = GUN.BobSpeed }))
				local d = CAMERA:PointToObjectSpace(grip.Position) - GUN.Offset
				maxSide = math.max(maxSide, math.abs(d.X))
				maxDown = math.max(maxDown, -d.Y)
			end
			t.expect(maxSide).toBeGreaterThan(GUN.BobAmount.X * 0.5)
			t.expect(maxSide).toBeLessThan(GUN.BobAmount.X + 1e-3)
			t.expect(maxDown).toBeLessThan(GUN.BobAmount.Y + 1e-3)
			local still = ViewGun.new()
			local grip = settle(still, { Speed = GUN.BobSpeed, Grounded = false })
			t.expect((CAMERA:PointToObjectSpace(grip.Position) - GUN.Offset).Magnitude).toBeLessThan(1e-3)
		end)

		-- (2026-10-10, gun inspect: first person) the inspect's offset (InspectMotion Pose.View) in the Grip frame
		t.it("applies the gun inspect's offset last, in the Grip frame", function()
			local plain = settle(ViewGun.new())
			local offset = CFrame.new(-1, 0.6, 0.3) * CFrame.fromOrientation(math.rad(25), math.rad(55), math.rad(-40))
			local inspected = settle(ViewGun.new(), { Inspect = offset })
			local want = plain * offset
			t.expect((inspected.Position - want.Position).Magnitude).toBeLessThan(1e-4)
			t.expect(inspected.LookVector:Dot(want.LookVector)).toBeGreaterThan(1 - 1e-6)
			t.expect(inspected.UpVector:Dot(want.UpVector)).toBeGreaterThan(1 - 1e-6)
			-- nil and identity leave the gun where it was
			local none = settle(ViewGun.new(), { Inspect = CFrame.identity })
			t.expect((none.Position - plain.Position).Magnitude).toBeLessThan(1e-6)
		end)
	end)
end
