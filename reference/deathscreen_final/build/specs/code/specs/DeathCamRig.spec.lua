--!strict
-- InputCamera/DeathCamRig — the death cam (CameraController/ModeRigs Spectate, Chat 40) against fake geometry
-- (FakeWorld): a short hold on the splat spot, an eased swing behind the killer, then a smooth follow behind
-- and above them looking where they look; the gameplay camera's collision (the lens never inside or behind a
-- wall, the pivot under a ceiling); a slow orbit of the spot without a killer, and of the killer's last
-- position once they are lost.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local FakeWorld = require(script.Parent.FakeWorld)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CameraFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController
local ModeRigs = require(CameraFolder.ModeRigs)

type Focus = ModeRigs.SpectateFocus

local DT = 1 / 60
local SPECTATE = CameraConfig.Spectate
local SPOT = Vector3.new(30, 2.9, 30) -- where the viewer was splatted (a root position)
local START = CFrame.lookAt(Vector3.new(40, 10, 45), SPOT) -- the gameplay camera at the splat

local function floor(): FakeWorld.Box
	return FakeWorld.box(Vector3.new(0, -2, 0), Vector3.new(400, 4, 400))
end

-- The killer standing at `feet`, facing `look`.
local function killer(feet: Vector3, look: Vector3?): Focus
	return { Feet = feet, Center = feet + Vector3.new(0, 2.9, 0), Look = look or Vector3.new(0, 0, -1) }
end

-- Steps `seconds` of the death cam; `check` runs on every frame's pose.
local function run(
	state: ModeRigs.SpectateState,
	world: FakeWorld.FakeWorld,
	seconds: number,
	spot: Vector3,
	focus: Focus?,
	check: ((CFrame) -> ())?
): CFrame
	local cast = FakeWorld.caster(world)
	local pose = state.Last
	for _ = 1, math.max(1, math.floor(seconds / DT + 0.5)) do
		pose = ModeRigs.stepSpectate(state, DT, spot, focus, cast, START)
		if check ~= nil then
			check(pose)
		end
	end
	return pose
end

local function angleBetween(a: Vector3, b: Vector3): number
	return math.deg(math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1)))
end

return function(t: TestKit.Context)
	t.describe("Death cam (ModeRigs Spectate)", function()
		t.it("holds on the splat spot first (the cut-in), turning toward it from where the camera was", function()
			local world = FakeWorld.new({ floor() })
			local state = ModeRigs.newSpectate(START, SPOT)
			local pose = run(state, world, SPECTATE.HoldTime - 0.1, SPOT, killer(Vector3.zero))
			t.expect(state.Kind).toBe("Hold")
			t.expect((pose.Position - START.Position).Magnitude).toBeLessThan(1e-3)
			local toSpot = SPOT + Vector3.yAxis * SPECTATE.LookHeight - pose.Position
			t.expect(angleBetween(pose.LookVector, toSpot)).toBeLessThan(3)
			t.expect(ModeRigs.spectateKind(SPECTATE.HoldTime - 0.01, true)).toBe("Hold")
			t.expect(ModeRigs.spectateKind(SPECTATE.HoldTime, true)).toBe("Follow")
			t.expect(ModeRigs.spectateKind(SPECTATE.HoldTime, false)).toBe("Orbit")
		end)

		t.it("swings behind the killer, then follows from behind and above looking where they look", function()
			local world = FakeWorld.new({ floor() })
			local state = ModeRigs.newSpectate(START, SPOT)
			local feet = Vector3.new(0, 0, 0)
			local focus = killer(feet, Vector3.new(0, 0, -1)) -- facing -Z
			run(state, world, SPECTATE.HoldTime + 0.05, SPOT, focus)
			t.expect(state.Kind).toBe("Follow")
			t.expect(state.BlendFrom).never.toBeNil() -- the eased swing
			local pose = run(state, world, SPECTATE.SwingTime + 1.5, SPOT, focus)
			t.expect(state.BlendFrom).toBeNil()
			local pivot = feet + Vector3.yAxis * SPECTATE.FollowPivotHeight
			local pitch = math.rad(SPECTATE.FollowPitch)
			-- looking where the killer looks (their facing), from above
			local expected = CFrame.fromOrientation(pitch, 0, 0).LookVector
			t.expect(angleBetween(pose.LookVector, expected)).toBeLessThan(0.5)
			-- behind (+Z when facing -Z) and above them, a full boom back
			t.expect(pose.Position.Z).toBeGreaterThan(feet.Z + 10)
			t.expect(pose.Position.Y).toBeGreaterThan(pivot.Y)
			t.expect((pose.Position - pivot).Magnitude).toBeCloseTo(SPECTATE.FollowBoom, 0.05)
		end)

		t.it("frames the killer mid-screen (above the death card) and swings longer to a far killer", function()
			-- the killer's chest is the pivot: on the view axis, so mid-screen
			t.expect(SPECTATE.FollowPivotHeight).toBeGreaterThan(1.5)
			t.expect(SPECTATE.FollowPivotHeight).toBeLessThan(4)
			local world = FakeWorld.new({ floor() })
			local near = ModeRigs.newSpectate(START, SPOT)
			run(near, world, SPECTATE.HoldTime + 0.02, SPOT, killer(Vector3.new(30, 0, 22)))
			local far = ModeRigs.newSpectate(START, SPOT)
			run(far, world, SPECTATE.HoldTime + 0.02, SPOT, killer(Vector3.new(-160, 0, -150)))
			t.expect(near.BlendDuration).toBeGreaterThanOrEqual(SPECTATE.SwingTime)
			t.expect(near.BlendDuration).toBeLessThan(SPECTATE.SwingTime + 0.2)
			t.expect(far.BlendDuration).toBe(SPECTATE.SwingMax)
		end)

		t.it("turns smoothly with the killer's facing and keeps up with a running killer", function()
			local world = FakeWorld.new({ floor() })
			local state = ModeRigs.newSpectate(START, SPOT)
			local feet = Vector3.zero
			run(state, world, SPECTATE.HoldTime + SPECTATE.SwingTime + 1, SPOT, killer(feet))
			local before = state.Yaw
			-- the killer turns to face +X (yaw -90 degrees): one frame turns the camera only a little
			local turned = killer(feet, Vector3.new(1, 0, 0))
			run(state, world, DT, SPOT, turned)
			t.expect(math.abs(math.deg(state.Yaw - before))).toBeLessThan(6)
			run(state, world, 3, SPOT, turned)
			t.expect(math.deg(state.Yaw)).toBeCloseTo(-90, 1)
			-- the killer runs at 24 studs/s along +X: the pivot keeps within a few studs of them
			local cast = FakeWorld.caster(world)
			for _ = 1, 120 do
				feet += Vector3.new(24 * DT, 0, 0)
				ModeRigs.stepSpectate(state, DT, SPOT, killer(feet, Vector3.new(1, 0, 0)), cast, START)
			end
			local pivot = state.Pivot :: Vector3
			t.expect((pivot - (feet + Vector3.yAxis * SPECTATE.FollowPivotHeight)).Magnitude).toBeLessThan(2)
			-- a teleport (super jump) snaps instead of sliding across the map
			local far = feet + Vector3.new(0, 0, 120)
			ModeRigs.stepSpectate(state, DT, SPOT, killer(far, Vector3.new(1, 0, 0)), cast, START)
			t.expect(((state.Pivot :: Vector3) - (far + Vector3.yAxis * SPECTATE.FollowPivotHeight)).Magnitude).toBeLessThan(1e-3)
		end)

		t.it("never puts the lens inside or behind a wall: a wall behind the killer shortens the boom", function()
			-- the killer faces -Z with a wall 6 studs behind them (+Z), the camera starts across the map
			local wall = FakeWorld.box(Vector3.new(0, 10, 7), Vector3.new(60, 20, 2))
			local world = FakeWorld.new({ floor(), wall })
			local state = ModeRigs.newSpectate(START, SPOT)
			local focus = killer(Vector3.zero)
			local function safe(pose: CFrame)
				if FakeWorld.contains(world, pose.Position) then
					t.fail("the lens is inside geometry at " .. tostring(pose.Position))
				end
				if FakeWorld.segmentBlocked(world, state.Focus, pose.Position) then
					t.fail("a wall is between the lens and what it looks at: " .. tostring(pose.Position))
				end
			end
			local pose = run(state, world, SPECTATE.HoldTime + SPECTATE.SwingTime + 1.5, SPOT, focus, safe)
			t.expect(state.Kind).toBe("Follow")
			t.expect(pose.Position.Z).toBeLessThan(6) -- in front of the wall's face (z = 6)
			t.expect(state.Boom).toBeLessThan(SPECTATE.FollowBoom - 5)
			t.expect(state.Boom).toBeGreaterThanOrEqual(CameraConfig.Boom.Min)
		end)

		t.it("keeps the pivot under a ceiling right over the killer", function()
			local ceiling = FakeWorld.box(Vector3.new(0, 6, 0), Vector3.new(60, 2, 60)) -- underside at y = 5
			local world = FakeWorld.new({ floor(), ceiling })
			local state = ModeRigs.newSpectate(CFrame.lookAt(Vector3.new(10, 3, 10), Vector3.zero), Vector3.new(0, 2.9, 0))
			local pose = run(state, world, SPECTATE.HoldTime + SPECTATE.SwingTime + 1.5, Vector3.new(0, 2.9, 0), killer(Vector3.zero), function(pose: CFrame)
				if FakeWorld.contains(world, pose.Position) then
					t.fail("the lens is inside geometry at " .. tostring(pose.Position))
				end
			end)
			t.expect(state.Focus.Y).toBeLessThan(5 - 0.25)
			t.expect(pose.Position.Y).toBeLessThan(5 - 0.05)
		end)

		t.it("orbits the splat spot slowly when there is no killer", function()
			local world = FakeWorld.new({ floor() })
			local state = ModeRigs.newSpectate(START, SPOT)
			run(state, world, SPECTATE.HoldTime + 4, SPOT, nil)
			t.expect(state.Kind).toBe("Orbit")
			local look = SPOT + Vector3.yAxis * SPECTATE.LookHeight
			local expectedDistance = math.sqrt(SPECTATE.OrbitRadius ^ 2 + SPECTATE.Height ^ 2)
			t.expect(math.abs((state.Position - look).Magnitude - expectedDistance)).toBeLessThan(2)
			local before = state.Orbit
			run(state, world, 1, SPOT, nil)
			t.expect(math.deg(state.Orbit - before)).toBeCloseTo(SPECTATE.OrbitRate, 0.01)
			t.expect(SPECTATE.OrbitRate).toBeLessThanOrEqual(15) -- slow
		end)

		t.it("a lost killer: swings from the follow pose to an orbit of their last position", function()
			local world = FakeWorld.new({ floor() })
			local state = ModeRigs.newSpectate(START, SPOT)
			local feet = Vector3.new(-20, 0, 5)
			run(state, world, SPECTATE.HoldTime + SPECTATE.SwingTime + 1, SPOT, killer(feet))
			t.expect(state.Kind).toBe("Follow")
			local lastSeen = feet + Vector3.new(0, 2.9, 0)
			local followPose = state.Last
			local pose = run(state, world, DT, lastSeen, nil)
			t.expect(state.Kind).toBe("Orbit")
			t.expect((pose.Position - followPose.Position).Magnitude).toBeLessThan(1) -- no jump
			run(state, world, SPECTATE.LostSwingTime + 3, lastSeen, nil)
			t.expect(state.BlendFrom).toBeNil()
			t.expect(((state.Center :: Vector3) - lastSeen).Magnitude).toBeLessThan(1e-3)
			local look = lastSeen + Vector3.yAxis * SPECTATE.LookHeight
			t.expect(angleBetween(state.Last.LookVector, look - state.Last.Position)).toBeLessThan(5)
		end)
	end)
end
