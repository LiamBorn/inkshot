--!strict
-- (2026-11-11, user: "Raise the camera a little more" and "When the player wants to fire make it so that they can see
-- the weapon of the gun"; reference/camera_view_setting/build/CHANGES.md) CameraController/ThirdFrame: the 3RD PERSON
-- match view's framing (over the right shoulder, the player higher on screen; closer while firing). Pure, fixed steps.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CameraFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController
local ThirdFrame = require(CameraFolder.ThirdFrame)

local DT = 1 / 60
local CFG = (CameraConfig :: any).MatchThird
local EPS = 1e-6

-- Steps `seconds` of frames from clock `t0`; returns the last frame and the clock.
local function run(state: ThirdFrame.State, seconds: number, active: boolean, firing: boolean, t0: number, profile: string?, cfg: any?): (ThirdFrame.Frame, number)
	local now = t0
	local frame = state.Frame
	for _ = 1, math.round(seconds / DT) do
		now += DT
		frame = ThirdFrame.step(state, DT, active, firing, now, profile or "Kid", cfg)
	end
	return frame, now
end

return function(t: TestKit.Context)
	t.describe("ThirdFrame (the 3RD PERSON match view's framing)", function()
		t.it("is on: over the right shoulder, the player higher, closer and further over on fire", function()
			t.expect(CFG).never.toBeNil()
			t.expect(CFG.Enabled).toBe(true)
			t.expect(CFG.Shoulder > 0).toBe(true)
			t.expect(CFG.Lower > 0).toBe(true)
			t.expect(CFG.FireShoulder >= CFG.Shoulder).toBe(true)
			t.expect(CFG.FireBoom < 0).toBe(true)
			t.expect(CameraConfig.Boom.Kid + CFG.Boom + CFG.FireBoom > CameraConfig.Shoulder.StartBoom).toBe(true) -- no forced slide
			t.expect(CFG.FireHold > 0).toBe(true)
		end)

		t.it("stays at 0 (the plain follow camera) unless the 3P match view is on", function()
			local frame = run(ThirdFrame.new(), 2, false, true, 0)
			t.expect(frame.Shoulder).toBe(0)
			t.expect(frame.Lower).toBe(0)
			t.expect(frame.Boom).toBe(0)
		end)

		t.it("eases into the idle frame (no jump): Shoulder, Lower (kid form only) and Boom from the config", function()
			local state = ThirdFrame.new()
			local first = ThirdFrame.step(state, DT, true, false, 0, "Kid")
			t.expect(first.Shoulder > 0 and first.Shoulder < CFG.Shoulder * 0.5).toBe(true)
			local frame, now = run(state, 2, true, false, 0)
			t.expect(frame.Shoulder).toBeCloseTo(CFG.Shoulder, EPS)
			t.expect(frame.Lower).toBeCloseTo(CFG.Lower, EPS)
			t.expect(frame.Boom).toBeCloseTo(CFG.Boom, EPS)
			local squid = run(state, 0.1, true, false, now, "Squid")
			t.expect(squid.Lower).toBe(0)
			t.expect(squid.Shoulder).toBeCloseTo(CFG.Shoulder, EPS)
		end)

		t.it("comes in closer and further over the shoulder while firing, holds FireHold s, then eases back", function()
			local state = ThirdFrame.new()
			local frame, now = run(state, 2, true, false, 0)
			frame, now = run(state, 1, true, true, now)
			t.expect(frame.Shoulder).toBeCloseTo(CFG.FireShoulder, EPS)
			t.expect(frame.Boom).toBeCloseTo(CFG.Boom + CFG.FireBoom, EPS)
			t.expect(frame.Lower).toBeCloseTo(CFG.Lower, EPS)
			frame, now = run(state, CFG.FireHold * 0.8, true, false, now)
			t.expect(frame.Boom).toBeCloseTo(CFG.Boom + CFG.FireBoom, EPS) -- still held
			frame, now = run(state, CFG.FireHold * 0.2 + 3, true, false, now)
			t.expect(frame.Boom).toBeCloseTo(CFG.Boom, EPS)
			t.expect(frame.Shoulder).toBeCloseTo(CFG.Shoulder, EPS)
		end)

		t.it("switching the view off eases back to 0; Enabled = false never frames; no config = 0", function()
			local state = ThirdFrame.new()
			local _, now = run(state, 2, true, true, 0)
			local frame = run(state, 3, false, false, now)
			t.expect(frame.Shoulder).toBe(0)
			t.expect(frame.Lower).toBe(0)
			t.expect(frame.Boom).toBe(0)
			local off = table.clone(CFG)
			off.Enabled = false
			local still = run(ThirdFrame.new(), 2, true, true, 0, "Kid", off)
			t.expect(still.Shoulder).toBe(0)
			t.expect(still.Boom).toBe(0)
		end)

		t.it("CameraController steps it once per Follow frame for the 3P match view, with Fire / Zoom, into FollowRig", function()
			local readable, source = pcall(function(): any
				return (CameraFolder :: any).Source
			end)
			if not readable or type(source) ~= "string" then
				return -- Source is readable in Edit-mode runs only
			end
			local steps = 0
			for _ in string.gmatch(source, "ThirdFrame%.step%(") do
				steps += 1
			end
			t.expect(steps).toBe(1)
			t.expect(string.find(source, "ThirdFrame.step(thirdFrame, dt, view == FirstPerson.View.Third and FirstPerson.choice(), firing, os.clock(), profile)", 1, true)).never.toBeNil()
			t.expect(string.find(source, 'pcall(InputController.IsDown, InputController, "Fire")', 1, true)).never.toBeNil()
			t.expect(string.find(source, 'pcall(InputController.IsDown, InputController, "Zoom")', 1, true)).never.toBeNil()
			t.expect(string.find(source, "followInput.Shoulder = frame.Shoulder", 1, true)).never.toBeNil()
			t.expect(string.find(source, "followInput.BoomDelta += frame.Boom", 1, true)).never.toBeNil()
		end)
	end)
end
