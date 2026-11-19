--!strict
-- Lobby/AvatarTurn (Chat 38, user requests 2026-10-04): turning the lobby avatar left / right (TurnMath:
-- drag, inertia, soft stop, gamepad stick / LB RB, gentle return to the rest pose) and the three-quarter
-- rest pose of LobbyView (gun side toward the camera, backpack visible). Pure, Edit mode.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Lobby = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local LobbyView = require(Lobby.LobbyView)
local TurnMath = require(Lobby.TurnMath)

local T = TurnMath.Tuning

local function run(turn: TurnMath.Turn, seconds: number, fps: number)
	local dt = 1 / fps
	for _ = 1, math.floor(seconds * fps + 0.5) do
		TurnMath.step(turn, dt)
	end
end

-- Screen-space x (camera right positive) of a world point seen from `camera`.
local function screenX(camera: CFrame, point: Vector3): number
	return camera:PointToObjectSpace(point).X
end

return function(t: TestKit.Context)
	t.describe("TurnMath", function()
		t.it("a drag to the right turns the side facing the camera to the right", function()
			local stage = LobbyView.stageFrame(nil, nil)
			local camera = LobbyView.shot(stage, 0)
			local turn = TurnMath.new(0)
			-- the point of the avatar nearest the camera, 1 stud in front of it
			local function nearPoint(): Vector3
				local toCamera = (camera.Position - stage.Position) * Vector3.new(1, 0, 1)
				local frame = LobbyView.facing(stage, turn.Yaw)
				local rest = LobbyView.facing(stage, 0)
				-- the same body point, turned with the avatar
				local localPoint = rest:PointToObjectSpace(stage.Position + toCamera.Unit)
				return frame:PointToWorldSpace(localPoint)
			end
			local before = screenX(camera, nearPoint())
			TurnMath.grab(turn)
			TurnMath.drag(turn, 40, 1 / 60)
			local after = screenX(camera, nearPoint())
			t.expect(turn.Yaw > 0).toBe(true)
			t.expect(after > before).toBe(true)
			TurnMath.drag(turn, -80, 1 / 60)
			t.expect(screenX(camera, nearPoint()) < before).toBe(true)
		end)

		t.it("keeps turning with the release speed, then slows down to a soft stop (same at 30 and 144 fps)", function()
			local function flick(fps: number): (number, number)
				local turn = TurnMath.new(0)
				TurnMath.grab(turn)
				for _ = 1, 6 do
					TurnMath.drag(turn, 6, 1 / 60) -- 360 px/s (stays within half a turn: no wrap in the sums)
				end
				TurnMath.release(turn)
				local released = turn.Yaw
				t.expect(turn.Velocity > 2).toBe(true)
				run(turn, 0.5, fps)
				local midway = turn.Yaw - released
				run(turn, 3, fps)
				t.expect(turn.Velocity).toBe(0) -- stopped
				return midway, turn.Yaw
			end
			local slowMid, slowEnd = flick(30)
			local fastMid, fastEnd = flick(144)
			t.expect(slowMid > 0).toBe(true)
			t.expect(math.abs(slowMid - fastMid) < 1e-3).toBe(true)
			-- the stop below StopSpeed drops the last imperceptible tail (< StopSpeed / Friction) at slightly
			-- different moments
			t.expect(math.abs(TurnMath.wrap(slowEnd - fastEnd)) < 5e-3).toBe(true)
		end)

		t.it("a drag held still before release does not fling the avatar", function()
			local turn = TurnMath.new(0)
			TurnMath.grab(turn)
			TurnMath.drag(turn, 30, 1 / 60)
			run(turn, 0.5, 60) -- held still
			TurnMath.release(turn)
			t.expect(math.abs(turn.Velocity) < T.StopSpeed * 4).toBe(true)
		end)

		t.it("the gamepad stick and LB / RB turn it continuously and leave their rate as inertia", function()
			local turn = TurnMath.new(0)
			t.expect(TurnMath.stick(turn, 0.1, 0.1)).toBe(false) -- dead zone
			t.expect(TurnMath.stick(turn, 1, 0.5)).toBe(true)
			t.expect(turn.Yaw).toBeCloseTo(T.StickSpeed * 0.5, 1e-6)
			t.expect(turn.Velocity).toBe(T.StickSpeed)
			local pad = TurnMath.new(0)
			t.expect(TurnMath.buttons(pad, true, true, 0.1)).toBe(false) -- both: nothing
			t.expect(TurnMath.buttons(pad, true, false, 0.25)).toBe(true)
			t.expect(pad.Yaw).toBeCloseTo(-T.ButtonSpeed * 0.25, 1e-6)
			run(pad, 2, 60)
			t.expect(pad.Velocity).toBe(0)
		end)

		t.it("left alone, it eases back to the rest pose the short way round, without a snap", function()
			local rest = math.rad(55)
			local turn = TurnMath.new(rest)
			turn.Yaw = TurnMath.wrap(rest + math.rad(170)) -- nearly opposite
			run(turn, T.ReturnDelay - 0.1, 60)
			t.expect(turn.Yaw).toBeCloseTo(TurnMath.wrap(rest + math.rad(170)), 1e-9) -- waits first
			local previous = turn.Yaw
			local biggestStep = 0
			for _ = 1, 60 * 8 do
				TurnMath.step(turn, 1 / 60)
				biggestStep = math.max(biggestStep, math.abs(TurnMath.wrap(turn.Yaw - previous)))
				previous = turn.Yaw
			end
			t.expect(TurnMath.settled(turn)).toBe(true)
			t.expect(biggestStep < math.rad(6)).toBe(true) -- gentle
			-- the short way: from rest - 30 deg it comes back by increasing the yaw
			local other = TurnMath.new(rest)
			other.Yaw = rest - math.rad(30)
			run(other, T.ReturnDelay + 0.5, 60)
			t.expect(other.Yaw > rest - math.rad(30)).toBe(true)
		end)

		t.it("wraps angles into (-pi, pi] and survives bad input", function()
			t.expect(TurnMath.wrap(math.pi * 3)).toBeCloseTo(math.pi, 1e-9)
			t.expect(TurnMath.wrap(-math.pi)).toBeCloseTo(math.pi, 1e-9)
			t.expect(TurnMath.wrap(0 / 0)).toBe(0)
			local turn = TurnMath.new(0)
			TurnMath.drag(turn, 0 / 0, 1 / 60)
			TurnMath.step(turn, -1)
			TurnMath.step(turn, 0 / 0)
			t.expect(turn.Yaw).toBe(0)
		end)
	end)

	t.describe("LobbyView rest pose", function()
		t.it("rests at three-quarters: face toward the camera, the gun (right) side nearer, the back showing", function()
			local stage = LobbyView.stageFrame(nil, nil)
			local camera = LobbyView.shot(stage, 0)
			local avatar = LobbyView.facing(stage, LobbyView.Tuning.RestYaw)
			local toCamera = ((camera.Position - avatar.Position) * Vector3.new(1, 0, 1)).Unit
			local look = (avatar.LookVector * Vector3.new(1, 0, 1)).Unit
			local right = (avatar.RightVector * Vector3.new(1, 0, 1)).Unit
			local angle = math.deg(math.acos(math.clamp(look:Dot(toCamera), -1, 1)))
			t.expect(angle > 35 and angle < 75).toBe(true) -- three-quarter, not front-on nor side-on
			-- (Chat 41) exactly the front three-quarter asked for: 50 deg from the camera (the camera's LookAside
			-- offset is taken off the yaw; 55 deg of yaw faced ~65 deg away, close to a profile)
			t.expect(angle).toBeCloseTo(math.deg(LobbyView.Tuning.RestFacing), 0.01)
			t.expect(math.deg(LobbyView.Tuning.RestFacing)).toBeCloseTo(50, 1e-9)
			t.expect(right:Dot(toCamera) > 0.5).toBe(true) -- the gun hand toward the camera
			-- the drift (DriftYaw) keeps it a front three-quarter all the time
			for _, time in { 2, 4, 8, 12 } do
				local drifted = ((LobbyView.shot(stage, time).Position - avatar.Position) * Vector3.new(1, 0, 1)).Unit
				local drift = math.deg(math.acos(math.clamp(look:Dot(drifted), -1, 1)))
				t.expect(drift > 40 and drift < 60).toBe(true)
			end
			-- the facing at yaw 0 is the stage's (toward the camera)
			t.expect(LobbyView.facing(stage, 0).LookVector:Dot(toCamera) > 0.95).toBe(true)
		end)
	end)
end
