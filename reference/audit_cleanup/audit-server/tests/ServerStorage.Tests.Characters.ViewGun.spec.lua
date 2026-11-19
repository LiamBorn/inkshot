--!strict
-- (2026-10-10, user request: "add the gun to first person view") CharacterVisualController/ViewGun: where the held gun's
-- Grip sits in front of the first-person camera (bottom right, centred while aiming down sights), the turn sway and its
-- limit, the reload pose, the wall pull-back and the walk bob. Pure, fixed steps.
-- (2026-10-11, walk anim polish) The walk / run feel: the stride bob on the camera's head-bob clock, the run carry, the
-- inertia spring (strafe drift and roll, the swing past on a stop, the landing dip), the breathing drift, and the
-- inspect turned about the gun's middle. The breathing drift never stops while standing, so the hold checks allow it.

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
-- (2026-10-11) the breathing drift's reach: what a hold may be off by while standing
local BREATH_REACH = GUN.Breath.Amount.Magnitude + 1e-3
local BREATH_TURN = GUN.Breath.Roll + 0.01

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

-- the grip relative to the hold (camera space)
local function fromHold(grip: CFrame): Vector3
	return CAMERA:PointToObjectSpace(grip.Position) - GUN.Offset
end

-- (2026-10-11) Steps `state` and a still twin (the same clock and ground state, no velocity) and returns how far apart
-- their grips are (camera space): the inertia alone, without the breathing drift both share.
local function twinStep(state: ViewGun.State, twin: ViewGun.State, overrides: { [string]: any }): Vector3
	local moving = ViewGun.step(state, DT, input(overrides))
	local still = ViewGun.step(twin, DT, input({ Grounded = overrides.Grounded, Aiming = overrides.Aiming }))
	return CAMERA:PointToObjectSpace(moving.Position) - CAMERA:PointToObjectSpace(still.Position)
end

return function(t: TestKit.Context)
	t.describe("ViewGun", function()
		t.it("holds the gun bottom right, barrel along the view", function()
			local state = ViewGun.new()
			local grip = settle(state)
			local local_ = CAMERA:PointToObjectSpace(grip.Position)
			t.expect((local_ - GUN.Offset).Magnitude).toBeLessThan(BREATH_REACH)
			t.expect(local_.X).toBeGreaterThan(0) -- right
			t.expect(local_.Y).toBeLessThan(0) -- low
			t.expect(angleBetween(grip, CAMERA * HIP)).toBeLessThan(BREATH_TURN)
		end)

		t.it("centres it under the crosshair while aiming down sights", function()
			local state = ViewGun.new()
			local grip = settle(state, { Zoomed = true })
			t.expect((CAMERA:PointToObjectSpace(grip.Position) - GUN.ZoomOffset).Magnitude).toBeLessThan(BREATH_REACH * 0.25)
			local back = settle(state, { Zoomed = false })
			t.expect((CAMERA:PointToObjectSpace(back.Position) - GUN.Offset).Magnitude).toBeLessThan(BREATH_REACH)
		end)

		t.it("trails a fast turn by at most SwayMax and catches up", function()
			local state = ViewGun.new()
			settle(state)
			local turned = CAMERA * CFrame.Angles(0, math.rad(90), 0)
			local grip = ViewGun.step(state, DT, input({ Camera = turned }))
			local behind = angleBetween(grip, turned * HIP)
			t.expect(behind).toBeGreaterThan(1)
			t.expect(behind).toBeLessThan(GUN.SwayMax + BREATH_TURN)
			local later = settle(state, { Camera = turned }, 120)
			t.expect(angleBetween(later, turned * HIP)).toBeLessThan(BREATH_TURN + 0.05)
		end)

		t.it("drops and tilts it muzzle-up while reloading", function()
			local state = ViewGun.new()
			local grip = settle(state, { Reloading = true })
			local local_ = CAMERA:PointToObjectSpace(grip.Position)
			t.expect(local_.Y).toBeCloseTo(GUN.Offset.Y - GUN.ReloadDrop, BREATH_REACH)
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

		-- (2026-10-11) shooting (Aiming = 1) keeps the run carry out of these, so only the stride bob moves the gun
		t.it("bobs only while walking on the ground, within BobAmount", function()
			local state = ViewGun.new()
			settle(state, { Speed = GUN.BobSpeed, Aiming = 1 })
			local maxSide, maxDown, maxUp = 0, 0, 0
			for _ = 1, 240 do
				local d = fromHold(ViewGun.step(state, DT, input({ Speed = GUN.BobSpeed, Aiming = 1 })))
				maxSide = math.max(maxSide, math.abs(d.X))
				maxDown = math.max(maxDown, -d.Y)
				maxUp = math.max(maxUp, d.Y)
			end
			t.expect(maxSide).toBeGreaterThan(GUN.BobAmount.X * 0.8)
			t.expect(maxSide).toBeLessThan(GUN.BobAmount.X + 1e-3)
			t.expect(maxDown).toBeGreaterThan(GUN.BobAmount.Y * 0.4)
			t.expect(maxDown).toBeLessThan(GUN.BobAmount.Y * 0.5 + 1e-3)
			t.expect(maxUp).toBeLessThan(GUN.BobAmount.Y * 0.5 + 1e-3) -- centred on the hold: no drift as it fades
			local still = ViewGun.new()
			local grip = settle(still, { Speed = GUN.BobSpeed, Grounded = false, Aiming = 1 })
			t.expect(fromHold(grip).Magnitude).toBeLessThan(BREATH_REACH)
		end)

		t.it("steps on the camera's head-bob clock, trailing it by BobLag, along a smooth U", function()
			local lag = math.rad(GUN.BobLag)
			local function at(stride: number): Vector3
				local state = ViewGun.new()
				return fromHold(settle(state, { Speed = GUN.BobSpeed, Aiming = 1, Stride = stride }))
			end
			-- crossing the middle (stride = BobLag): lowest, centred
			local middle = at(lag)
			t.expect(math.abs(middle.X)).toBeLessThan(1e-3)
			t.expect(middle.Y).toBeCloseTo(-GUN.BobAmount.Y * 0.5, 1e-3)
			-- a quarter cycle on: at the side, highest
			local side = at(lag + math.pi / 2)
			t.expect(math.abs(side.X)).toBeCloseTo(GUN.BobAmount.X, 1e-3)
			t.expect(side.Y).toBeCloseTo(GUN.BobAmount.Y * 0.5, 1e-3)
			-- smooth: no corner anywhere along the stride (the old -|cos| bob had one at the top of every dip)
			local state = ViewGun.new()
			settle(state, { Speed = GUN.BobSpeed, Aiming = 1, Stride = 0 })
			local function sampleY(stride: number): number
				return fromHold(ViewGun.step(state, DT, input({ Speed = GUN.BobSpeed, Aiming = 1, Stride = stride }))).Y
			end
			local worst = 0
			local previousSlope: number? = nil
			local steps = 720
			local last = sampleY(0)
			for index = 1, steps do
				local y = sampleY(index / steps * 2 * math.pi)
				local slope = (y - last) * steps
				if previousSlope ~= nil then
					worst = math.max(worst, math.abs(slope - previousSlope))
				end
				previousSlope = slope
				last = y
			end
			t.expect(worst).toBeLessThan(0.02)
		end)

		t.it("tucks into the run carry at a run, and comes straight back up when shooting", function()
			local function grip(aiming: number): CFrame
				return settle(ViewGun.new(), { Speed = GUN.BobSpeed, Aiming = aiming, Stride = 0 })
			end
			local running, shooting = grip(0), grip(1)
			local d = CAMERA:PointToObjectSpace(running.Position) - CAMERA:PointToObjectSpace(shooting.Position)
			t.expect((d - GUN.Run.Offset).Magnitude).toBeLessThan(1e-3)
			local barrelRun = CAMERA:VectorToObjectSpace(running.LookVector)
			local barrelShoot = CAMERA:VectorToObjectSpace(shooting.LookVector)
			t.expect(barrelRun.Y).toBeLessThan(barrelShoot.Y) -- muzzle down
			-- a walk (below Run.From) has no carry
			local walking = settle(ViewGun.new(), { Speed = GUN.BobSpeed * GUN.Run.From * 0.9, Aiming = 0, Stride = 0 })
			local walkingShoot = settle(ViewGun.new(), { Speed = GUN.BobSpeed * GUN.Run.From * 0.9, Aiming = 1, Stride = 0 })
			t.expect((walking.Position - walkingShoot.Position).Magnitude).toBeLessThan(1e-4)
			-- shooting brings it back up quickly (RateOut)
			local state = ViewGun.new()
			settle(state, { Speed = GUN.BobSpeed, Aiming = 0, Stride = 0 })
			local after = settle(state, { Speed = GUN.BobSpeed, Aiming = 1, Stride = 0 }, 15)
			local left = CAMERA:PointToObjectSpace(after.Position) - CAMERA:PointToObjectSpace(shooting.Position)
			t.expect(left.Magnitude).toBeLessThan(GUN.Run.Offset.Magnitude * 0.25)
		end)

		t.it("drifts against a strafe and rolls into it, then swings past when the strafe stops", function()
			local strafe = CAMERA:VectorToWorldSpace(Vector3.new(GUN.BobSpeed, 0, 0)) -- right, in the air (no bob)
			local state, twin = ViewGun.new(), ViewGun.new()
			local d = Vector3.zero
			for _ = 1, 240 do
				d = twinStep(state, twin, { Grounded = false, Velocity = strafe, Aiming = 1 })
			end
			t.expect(d.X).toBeCloseTo(-GUN.BobSpeed * GUN.Inertia.Scale.X, 1e-3) -- drifted left
			local grip = ViewGun.step(state, DT, input({ Grounded = false, Velocity = strafe, Aiming = 1 }))
			local plain = ViewGun.step(twin, DT, input({ Grounded = false, Aiming = 1 }))
			local up = CAMERA:VectorToObjectSpace(grip.UpVector)
			local plainUp = CAMERA:VectorToObjectSpace(plain.UpVector)
			t.expect(up.X).toBeGreaterThan(plainUp.X + 0.03) -- top rolled to the right
			local most = -math.huge
			for _ = 1, 90 do
				most = math.max(most, twinStep(state, twin, { Grounded = false, Velocity = Vector3.zero, Aiming = 1 }).X)
			end
			t.expect(most).toBeGreaterThan(0.005) -- swung past the hold
			for _ = 1, 240 do
				d = twinStep(state, twin, { Grounded = false, Velocity = Vector3.zero, Aiming = 1 })
			end
			t.expect(math.abs(d.X)).toBeLessThan(1e-3)
		end)

		t.it("floats while falling and dips on a hard landing", function()
			local function landing(fall: number): (number, number)
				local state, twin = ViewGun.new(), ViewGun.new()
				local d = Vector3.zero
				for _ = 1, 60 do
					d = twinStep(state, twin, { Grounded = false, Velocity = Vector3.new(0, -fall, 0), Aiming = 1 })
				end
				local lowest = math.huge
				for _ = 1, 45 do
					lowest = math.min(lowest, twinStep(state, twin, { Grounded = true, Velocity = Vector3.zero, Aiming = 1 }).Y)
				end
				for _ = 1, 240 do
					twinStep(state, twin, { Grounded = true, Velocity = Vector3.zero, Aiming = 1 })
				end
				local rest = twinStep(state, twin, { Grounded = true, Velocity = Vector3.zero, Aiming = 1 })
				t.expect(rest.Magnitude).toBeLessThan(1e-3)
				return d.Y, lowest
			end
			local floated, lowest = landing(60)
			t.expect(floated).toBeGreaterThan(0.05) -- floats up while falling
			t.expect(lowest).toBeLessThan(-0.02) -- dips on the landing
			-- a small hop does not kick
			local _, hopLowest = landing(GUN.Inertia.LandFrom * 0.5)
			t.expect(hopLowest).toBeGreaterThan(lowest + 0.01)
		end)

		-- (2026-10-10, gun inspect: first person; 2026-10-11 about the gun's middle) the inspect's offset (InspectMotion
		-- Pose.View): its Position is where the gun's centre goes, its Rotation the turn about that centre
		t.it("applies the gun inspect's offset last, turned about the gun's centre", function()
			local center = Vector3.new(0, 0.23, -0.73)
			local plain = settle(ViewGun.new(), { Center = center })
			local offset = CFrame.new(-1, 0.6, 0.3) * CFrame.fromOrientation(math.rad(25), math.rad(55), math.rad(-40))
			local inspected = settle(ViewGun.new(), { Inspect = offset, Center = center })
			local want = plain * CFrame.new(offset.Position + center) * offset.Rotation * CFrame.new(-center)
			t.expect((inspected.Position - want.Position).Magnitude).toBeLessThan(1e-4)
			t.expect(inspected.LookVector:Dot(want.LookVector)).toBeGreaterThan(1 - 1e-6)
			t.expect(inspected.UpVector:Dot(want.UpVector)).toBeGreaterThan(1 - 1e-6)
			-- the gun's centre lands exactly Position away from where it was
			local before = plain:PointToWorldSpace(center)
			local after = inspected:PointToWorldSpace(center)
			t.expect((plain:PointToObjectSpace(after) - plain:PointToObjectSpace(before) - offset.Position).Magnitude).toBeLessThan(1e-4)
			-- nil and identity leave the gun where it was; no Center turns about the grip
			local none = settle(ViewGun.new(), { Inspect = CFrame.identity, Center = center })
			t.expect((none.Position - plain.Position).Magnitude).toBeLessThan(1e-6)
			local gripTurn = settle(ViewGun.new(), { Inspect = offset })
			t.expect((gripTurn.Position - (plain * offset).Position).Magnitude).toBeLessThan(1e-4)
		end)
	end)
end
