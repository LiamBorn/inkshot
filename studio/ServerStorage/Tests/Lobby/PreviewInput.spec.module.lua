--!strict
-- Lobby/PreviewInput (Chat 33): the spinnable preview's free trackball rotation (SpinMath: drag about the
-- view axes, flips over, inertia, frame-rate independence, no NaN, stick, idle ease back, zoom) and the
-- lobby's input routing per device (InputRouting: keys, which actions
-- run on which screen, prompts and key caps for keyboard / Xbox / PlayStation / touch).

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Lobby = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local InputRouting = require(Lobby.InputRouting)
local SpinMath = require(Lobby.SpinMath)

local T = SpinMath.Tuning

local function run(spin: SpinMath.Spin, seconds: number, dt: number?)
	local step = dt or 1 / 60
	local elapsed = 0
	while elapsed < seconds - 1e-9 do
		SpinMath.step(spin, step)
		elapsed += step
	end
end

local function context(screen: string?, spawn: boolean?, settings: boolean?, busy: boolean?): InputRouting.Context
	return { Screen = screen, SpawnEnabled = spawn == true, SettingsOpen = settings == true, Busy = busy == true }
end

return function(t: TestKit.Context)
	t.describe("SpinMath (free trackball rotation)", function()
		local function finiteFrame(frame: CFrame): boolean
			for _, value in { frame:GetComponents() } do
				if value ~= value or math.abs(value) == math.huge then
					return false
				end
			end
			return true
		end

		local function angleOf(frame: CFrame): number
			local _, angle = frame:ToAxisAngle()
			return angle
		end

		t.it("a horizontal drag yaws about the view's up axis: the side facing the viewer moves right", function()
			local spin = SpinMath.new(0)
			local before = spin.Rotation
			SpinMath.grab(spin)
			SpinMath.drag(spin, 100, 0, 1 / 60)
			local delta = spin.Rotation * before:Inverse()
			local axis, angle = delta:ToAxisAngle()
			t.expect(angle).toBeCloseTo(100 * T.RadiansPerPixel, 1e-4)
			t.expect(math.abs(axis.Y)).toBeCloseTo(1, 1e-4)
			t.expect((delta * Vector3.new(1, 0, 0)).Z < 0).toBe(true) -- -Z is the screen right of a viewer on +X
			t.expect(spin.Dragging).toBe(true)
		end)

		t.it("a vertical drag pitches about the view's right axis with no limit: the gun flips fully over", function()
			local spin = SpinMath.new(0)
			spin.Rotation = CFrame.identity
			SpinMath.grab(spin)
			local quarter = (math.pi / 2) / T.RadiansPerPixel
			SpinMath.drag(spin, 0, quarter, 1 / 60)
			t.expect(spin.Rotation.UpVector.X).toBeCloseTo(1, 1e-3) -- 90 degrees: the top faces the viewer
			SpinMath.drag(spin, 0, quarter, 1 / 60)
			t.expect(spin.Rotation.UpVector.Y).toBeCloseTo(-1, 1e-3) -- 180 degrees: upside down
			SpinMath.drag(spin, 0, quarter * 2, 1 / 60)
			t.expect(spin.Rotation.UpVector.Y).toBeCloseTo(1, 1e-3) -- 360 degrees: upright again
		end)

		t.it("a diagonal drag turns about both view axes and stays orthonormal and finite", function()
			local spin = SpinMath.new(0)
			spin.Rotation = CFrame.identity
			SpinMath.grab(spin)
			for _ = 1, 200 do
				SpinMath.drag(spin, 37, -23, 1 / 60)
			end
			t.expect(finiteFrame(spin.Rotation)).toBe(true)
			local r = spin.Rotation
			t.expect(r.XVector:Dot(r.YVector)).toBeCloseTo(0, 1e-6)
			t.expect(r.XVector.Magnitude).toBeCloseTo(1, 1e-6)
			t.expect(r.ZVector.Magnitude).toBeCloseTo(1, 1e-6)
			local one = SpinMath.turn(CFrame.identity, 0.3, 0.2)
			local yawThenPitch = CFrame.fromAxisAngle(SpinMath.RightAxis, 0.2) * CFrame.fromAxisAngle(SpinMath.UpAxis, 0.3)
			t.expect(angleOf(one * yawThenPitch:Inverse())).toBeCloseTo(0, 1e-5)
		end)

		t.it("keeps the release velocity as inertia, decays it smoothly and stops", function()
			local spin = SpinMath.new(0)
			SpinMath.grab(spin)
			for _ = 1, 5 do
				SpinMath.drag(spin, 30, 10, 1 / 60)
			end
			SpinMath.release(spin)
			local speed = spin.Velocity.Magnitude
			t.expect(speed > 1).toBe(true)
			t.expect(math.abs(spin.Velocity.X) <= T.MaxVelocity and math.abs(spin.Velocity.Y) <= T.MaxVelocity).toBe(true)
			local before = spin.Rotation
			run(spin, 0.25)
			t.expect(angleOf(spin.Rotation * before:Inverse()) > 0.1).toBe(true) -- still turning
			t.expect(spin.Velocity.Magnitude < speed).toBe(true)
			t.expect(spin.Velocity.Magnitude).toBeCloseTo(speed * math.exp(-T.Friction * 0.25), 1e-3)
			run(spin, 4)
			t.expect(spin.Velocity).toBe(Vector2.zero)
			-- held still before the release: no fling
			local held = SpinMath.new(0)
			SpinMath.grab(held)
			SpinMath.drag(held, 40, 0, 1 / 60)
			run(held, 0.5)
			SpinMath.release(held)
			t.expect(held.Velocity.Magnitude < 0.1).toBe(true)
		end)

		t.it("is frame-rate independent: 30 fps and 144 fps give the same velocity and turn", function()
			local function flick(dy: number): SpinMath.Spin
				local spin = SpinMath.new(0)
				SpinMath.grab(spin)
				for _ = 1, 4 do
					SpinMath.drag(spin, 30, dy, 1 / 60)
				end
				SpinMath.release(spin)
				return spin
			end
			local slow, fast = flick(12), flick(12)
			run(slow, 0.5, 1 / 30)
			run(fast, 0.5, 1 / 144)
			-- (Vector2 / CFrame hold 32-bit floats: tolerances are relative to that precision)
			t.expect(slow.Velocity.X).toBeCloseTo(fast.Velocity.X, 1e-4)
			t.expect(slow.Velocity.Y).toBeCloseTo(fast.Velocity.Y, 1e-4)
			-- one axis: the rotations commute, the orientation is the same
			local yawSlow, yawFast = flick(0), flick(0)
			run(yawSlow, 0.5, 1 / 30)
			run(yawFast, 0.5, 1 / 144)
			t.expect(angleOf(yawSlow.Rotation * yawFast.Rotation:Inverse())).toBeCloseTo(0, 2e-3)
		end)

		t.it("never produces NaN: zero velocity, zero / negative / NaN steps and inputs", function()
			local spin = SpinMath.new(0)
			SpinMath.step(spin, 1 / 60)
			SpinMath.step(spin, 0)
			SpinMath.step(spin, -1)
			SpinMath.step(spin, 0 / 0)
			SpinMath.grab(spin)
			SpinMath.drag(spin, 0 / 0, math.huge, 0)
			SpinMath.drag(spin, 0, 0, 1 / 60)
			SpinMath.release(spin)
			SpinMath.stick(spin, 0 / 0, 0, 1 / 60)
			SpinMath.zoom(spin, 0 / 0)
			run(spin, 3)
			t.expect(finiteFrame(spin.Rotation)).toBe(true)
			t.expect(spin.Velocity.X == spin.Velocity.X and spin.Velocity.Y == spin.Velocity.Y).toBe(true)
			t.expect(spin.Zoom).toBe(1)
		end)

		t.it("eases back upright into the idle spin after IdleDelay, without a jump", function()
			local spin = SpinMath.new(0)
			spin.Rotation = CFrame.fromAxisAngle(SpinMath.RightAxis, math.rad(170)) -- nearly upside down
			SpinMath.release(spin)
			run(spin, T.IdleDelay * 0.5)
			t.expect(spin.Rotation.UpVector.Y < -0.9).toBe(true) -- still waiting
			local largest = 0
			for _ = 1, 600 do
				local before = spin.Rotation
				SpinMath.step(spin, 1 / 60)
				largest = math.max(largest, angleOf(spin.Rotation * before:Inverse()))
			end
			t.expect(largest < 0.06).toBe(true) -- smooth: never more than ~3.4 degrees in one frame
			t.expect(spin.IdleBlend).toBe(1)
			local upright = SpinMath.upright(spin.Heading)
			t.expect(spin.Rotation.UpVector:Dot(upright.UpVector) > 0.99).toBe(true)
			local heading = spin.Heading
			run(spin, 1)
			t.expect(spin.Heading - heading).toBeCloseTo(T.IdleSpeed, 1e-3) -- the idle spin
		end)

		t.it("the right stick turns continuously while held (dead zone) and leaves its rate as inertia", function()
			local spin = SpinMath.new(0)
			spin.Rotation = CFrame.identity
			t.expect(SpinMath.stick(spin, T.Deadzone * 0.9, 0, 1)).toBe(false)
			t.expect(angleOf(spin.Rotation)).toBeCloseTo(0, 1e-9)
			t.expect(SpinMath.stick(spin, 1, 0, 0.5)).toBe(true)
			t.expect(angleOf(spin.Rotation)).toBeCloseTo(T.StickSpeed * 0.5, 1e-4)
			t.expect(spin.Velocity.X).toBeCloseTo(T.StickSpeed, 1e-9)
			local before = spin.Rotation
			SpinMath.step(spin, 1 / 60) -- let go: it keeps turning
			t.expect(angleOf(spin.Rotation * before:Inverse()) > 0).toBe(true)
			SpinMath.stick(spin, 0, 1, 0.5) -- stick up: the top tips away from the viewer
			t.expect(spin.Velocity.Y < 0).toBe(true)
		end)

		t.it("zooms a little within its limits", function()
			local spin = SpinMath.new(0)
			SpinMath.zoom(spin, 2)
			t.expect(spin.Zoom).toBeCloseTo(1 - 2 * T.ZoomStep, 1e-9)
			SpinMath.zoom(spin, 100)
			t.expect(spin.Zoom).toBe(T.MinZoom)
			SpinMath.zoom(spin, -100)
			t.expect(spin.Zoom).toBe(T.MaxZoom)
		end)
	end)

	t.describe("InputRouting", function()
		t.it("maps F / X to deploy, Backspace / B back, Q E / LB RB tabs, R / Y skin, K / Start settings; never Escape", function()
			t.expect(InputRouting.actionOf(Enum.KeyCode.F)).toBe("Deploy")
			t.expect(InputRouting.actionOf(Enum.KeyCode.ButtonX)).toBe("Deploy")
			t.expect(InputRouting.actionOf(Enum.KeyCode.Backspace)).toBe("Back")
			t.expect(InputRouting.actionOf(Enum.KeyCode.ButtonB)).toBe("Back")
			t.expect(InputRouting.actionOf(Enum.KeyCode.ButtonL1)).toBe("TabPrev")
			t.expect(InputRouting.actionOf(Enum.KeyCode.E)).toBe("TabNext")
			t.expect(InputRouting.actionOf(Enum.KeyCode.ButtonY)).toBe("Skin")
			t.expect(InputRouting.actionOf(Enum.KeyCode.K)).toBe("Settings")
			t.expect(InputRouting.actionOf(Enum.KeyCode.ButtonStart)).toBe("Settings")
			t.expect(InputRouting.actionOf(Enum.KeyCode.Escape)).toBeNil()
			t.expect(InputRouting.actionOf(Enum.KeyCode.P)).toBeNil()
		end)

		t.it("runs each action only where it means something (else the key passes to the game)", function()
			t.expect(InputRouting.allowed("Deploy", context("Lobby", true))).toBe(true)
			t.expect(InputRouting.allowed("Deploy", context("Lobby", false))).toBe(false)
			t.expect(InputRouting.allowed("Deploy", context("Shop", true))).toBe(false)
			t.expect(InputRouting.allowed("Deploy", context(nil, true))).toBe(false) -- in the round: F is the special
			t.expect(InputRouting.allowed("Back", context("Lobby"))).toBe(false)
			for _, screen in { "Loadouts", "LoadoutEdit", "Shop" } do
				t.expect(InputRouting.allowed("Back", context(screen))).toBe(true)
			end
			t.expect(InputRouting.allowed("TabNext", context("Shop"))).toBe(true)
			t.expect(InputRouting.allowed("TabNext", context("Loadouts"))).toBe(true) -- (2026-10-13) the Weapons screen's categories
			t.expect(InputRouting.allowed("TabNext", context("Lobby"))).toBe(false)
			t.expect(InputRouting.allowed("Skin", context("LoadoutEdit"))).toBe(true)
			t.expect(InputRouting.allowed("Skin", context(nil))).toBe(false) -- in the round: R reloads
			-- settings open: only the settings key (the panel owns Back)
			t.expect(InputRouting.allowed("Back", context("Shop", false, true))).toBe(false)
			t.expect(InputRouting.allowed("Deploy", context("Lobby", true, true))).toBe(false)
			t.expect(InputRouting.allowed("Settings", context(nil, false, true))).toBe(true)
			t.expect(InputRouting.allowed("Settings", context(nil))).toBe(true) -- in the round too
			-- deploying: nothing (the splatter is on its way)
			t.expect(InputRouting.allowed("Settings", context("Lobby", true, false, true))).toBe(false)
			t.expect(InputRouting.allowed("Back", context("Shop", false, false, true))).toBe(false)
		end)

		t.it("prompts per device: Press F / Press X / Press SQUARE / Tap to Spawn", function()
			t.expect(InputRouting.spawnPrompt("KeyboardMouse", nil)).toBe("Press F")
			t.expect(InputRouting.spawnPrompt("Gamepad", "Xbox")).toBe("Press X")
			t.expect(InputRouting.spawnPrompt("Gamepad", "PlayStation")).toBe("Press SQUARE")
			t.expect(InputRouting.spawnPrompt("Touch", nil)).toBe("Tap to Spawn")
			t.expect(InputRouting.keyText("Settings", "KeyboardMouse", nil)).toBe("K")
			t.expect(InputRouting.keyText("Settings", "Gamepad", "Xbox")).toBe("MENU")
			t.expect(InputRouting.keyText("Settings", "Gamepad", "PlayStation")).toBe("OPTIONS")
			t.expect(InputRouting.keyText("Back", "Touch", nil)).toBe("")
		end)
	end)
end
