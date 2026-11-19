"""2026-11-11 3RD PERSON match view framing: the user's "Raise the camera a little more" and "When the player wants to
fire make it so that they can see the weapon of the gun". frame/pull/<name> -> frame/code/<name> (+ .hunks.json).
New module: frame/code/ThirdFrame.lua (written by hand); new spec: frame/code/ThirdFrame.spec.lua.
"""
import json, pathlib

HERE = pathlib.Path(__file__).resolve().parent
Q1 = "Raise the camera a little more"
Q2 = "When the player wants to fire make it so that they can see the weapon of the gun"


def apply(name, hunks):
    src = (HERE / "pull" / name).read_text()
    for old, new in hunks:
        n = src.count(old)
        assert n == 1, f"{name}: {n} matches for {old[:80]!r}"
        src = src.replace(old, new)
    out = HERE / "code" / name
    out.write_text(src)
    b = out.read_bytes()
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    (HERE / "code" / (name + ".hunks.json")).write_text(json.dumps([{"old_string": o, "new_string": n} for o, n in hunks], ensure_ascii=False))
    print(name, len(b), h)


apply("CameraConfig.lua", [(
"""		WallClearance = 1,
		Smoothing = 8,
	},
""",
"""		WallClearance = 1,
		Smoothing = 8,
	},

	-- (2026-11-11, user: "%s" and "%s";
	-- reference/camera_view_setting/build/CHANGES.md) The 3RD PERSON match view (SETTINGS > CONTROLS > CAMERA VIEW,
	-- MatchView "Third"): CameraController/ThirdFrame frames the follow camera over the right shoulder with the player
	-- higher on screen, left of the crosshair and above the HUD's ability cards; while the player fires or aims (Fire /
	-- Zoom held, or zoomed in) and FireHold seconds after, the camera comes in closer and further over the shoulder so
	-- the gun in their right hand shows. First person, the lobby and the 1ST PERSON players never use it.
	-- Enabled = false = the plain follow camera of 2026-11-10 (boom 18, pivot 7.4, centred).
	MatchThird = {
		Enabled = true,
		Shoulder = 2.8, -- studs the lens sits right of the player (over the right shoulder)
		Lower = 2.4, -- studs the look point sits lower in kid form (pivot 7.4 -> 5): the player stands higher on screen
		Boom = 2, -- studs added to the boom (18 -> 20): room for the whole player above the ability cards
		FireShoulder = 3.2, -- while firing / aiming: further over the shoulder ...
		FireBoom = -7, -- ... and this much closer (20 -> 13), so the gun is in full view
		FireHold = 0.8, -- s the fire view stays after the trigger / zoom is let go
		InRate = 10, -- 1/s easing in (the view, the fire view)
		OutRate = 4, -- 1/s easing out of the fire view
	},
""" % (Q1, Q2))])

apply("FollowRig.lua", [(
"""	* orientation = exactly the aim (yaw, pitch) plus the visual recoil kick.
""",
"""	* orientation = exactly the aim (yaw, pitch) plus the visual recoil kick.
	(2026-11-11, the 3RD PERSON match view's framing; reference/camera_view_setting/build/CHANGES.md) Optional inputs from
	CameraController/ThirdFrame: Shoulder = studs the lens sits right of the player (the forced-short slide still wins
	when wider; a wall on that side still limits it) and Lower = studs the pivot sits under the form height (through the
	same height spring). nil = 0 = the rig as before.
"""), (
"""	BoomDelta: number, -- sum of boom modifiers (studs)
""",
"""	BoomDelta: number, -- sum of boom modifiers (studs)
	-- (2026-11-11, CameraController/ThirdFrame: the 3RD PERSON match view) optional, nil = 0
	Shoulder: number?, -- studs the lens sits right of the player (over the right shoulder)
	Lower: number?, -- studs the pivot sits under the form height (the player stands higher on screen)
"""), (
"""	local height = FollowRig.profileHeight(input.Profile)
	local boom = FollowRig.profileBoom(input.Profile)
""",
"""	local height = FollowRig.profileHeight(input.Profile) - (input.Lower or 0) -- (2026-11-11) ThirdFrame's Lower
	local boom = FollowRig.profileBoom(input.Profile)
"""), (
"""		FollowRig.profileHeight(input.Profile),
		PIVOT.HeightOmega,
""",
"""		FollowRig.profileHeight(input.Profile) - (input.Lower or 0), -- (2026-11-11) ThirdFrame's Lower
		PIVOT.HeightOmega,
"""), (
"""	local shoulderTarget = SHOULDER.MaxOffset * close
""",
"""	-- (2026-11-11) or the 3RD PERSON match view's own shoulder offset (input.Shoulder, ThirdFrame), whichever is wider
	local shoulderTarget = math.max(SHOULDER.MaxOffset * close, input.Shoulder or 0)
""")])

apply("CameraController.lua", [(
"""	plays the match in the third person (FirstPerson.allowedView). The P key stays off.
""",
"""	plays the match in the third person (FirstPerson.allowedView). The P key stays off.
	(2026-11-11, user: "%s" and "%s")
	In that 3RD PERSON match view ThirdFrame frames the follow camera over the right shoulder with the player higher on
	screen (above the HUD's ability cards), and closer while Fire / Zoom is held so the gun shows (CameraConfig.MatchThird;
	Enabled = false = the plain follow camera). FollowRig takes its Shoulder / Lower / Boom.
""" % (Q1, Q2)), (
"""local FollowRig = require(script.FollowRig)
""",
"""local FollowRig = require(script.FollowRig)
local ThirdFrame = require(script.ThirdFrame) -- (2026-11-11) the 3RD PERSON match view's framing
"""), (
"""local firstPerson = FirstPerson.new() -- (2026-10-10) the CameraView setting's eye blend
""",
"""local firstPerson = FirstPerson.new() -- (2026-10-10) the CameraView setting's eye blend
local thirdFrame = ThirdFrame.new() -- (2026-11-11) the 3RD PERSON match view's framing
"""), (
"""	RecoilKick = 0,
	BoomDelta = 0,
}
""",
"""	RecoilKick = 0,
	BoomDelta = 0,
	Shoulder = 0, -- (2026-11-11) ThirdFrame
	Lower = 0,
}
"""), (
"""	followInput.BoomDelta = sumBoomModifiers()
	local output = followRig:Step(dt, followInput, cast)
""",
"""	followInput.BoomDelta = sumBoomModifiers()
	-- (2026-10-11, user request) first person is Studio-only: allowedView keeps live games in the third person
	-- (2026-11-10) while ForceInMatch, the MatchView setting picks first (default) or third person (MatchViewChoice)
	local view = FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO, nil, SettingsController:GetValue("MatchView"))
	-- (2026-11-11, user: "Raise the camera a little more" + see the gun when firing) the 3RD PERSON match view: over the
	-- right shoulder with the player higher on screen; closer while Fire / Zoom is held or zoomed in (ThirdFrame)
	local firing = zoom > 0.5 or firingHeld()
	local frame = ThirdFrame.step(thirdFrame, dt, view == FirstPerson.View.Third and FirstPerson.choice(), firing, os.clock(), profile)
	followInput.Shoulder = frame.Shoulder
	followInput.Lower = frame.Lower
	followInput.BoomDelta += frame.Boom
	local output = followRig:Step(dt, followInput, cast)
"""), (
"""	-- (2026-10-10) First person: the rig keeps running (its springs stay warm for the way back) and the
	-- rendered pose eases from it to the eye.
	-- (2026-10-11, user request) first person is Studio-only: allowedView keeps live games in the third person
	-- (2026-11-10) while ForceInMatch, the MatchView setting picks first (default) or third person (MatchViewChoice)
	local view = FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO, nil, SettingsController:GetValue("MatchView"))
	local wanted""",
"""	-- (2026-10-10) First person: the rig keeps running (its springs stay warm for the way back) and the
	-- rendered pose eases from it to the eye. (`view`: allowedView above, before the rig step since 2026-11-11)
	local wanted"""), (
"""local function sumBoomModifiers(): number
""",
"""-- (2026-11-11) Fire or Zoom held (any device): the 3RD PERSON match view's fire framing (ThirdFrame)
local function firingHeld(): boolean
	local okFire, fire = pcall(InputController.IsDown, InputController, "Fire")
	if okFire and fire == true then
		return true
	end
	local okZoom, aim = pcall(InputController.IsDown, InputController, "Zoom")
	return okZoom and aim == true
end

local function sumBoomModifiers(): number
""")])

apply("CameraRig.spec.lua", [(
"""		t.it("derives the INKWAVE FOV kicks and boom extras from the subject's motion", function()
""",
"""		-- (2026-11-11, the 3RD PERSON match view's framing: CameraController/ThirdFrame; reference/camera_view_setting)
		t.it("Shoulder slides the lens right of the player, Lower drops the pivot; a wall on that side limits the slide", function()
			local world = FakeWorld.new({ floorBox() })
			local plain = run(FollowRig.new(), world, makeInput(), 240)
			local framed = run(FollowRig.new(), world, makeInput({ Shoulder = 2.8, Lower = 2.4 }), 240)
			local right = CameraMath.right(0)
			t.expect(plain.Pivot.Y).toBeCloseTo(KID_PIVOT, 0.01)
			t.expect(framed.Pivot.Y).toBeCloseTo(KID_PIVOT - 2.4, 0.01)
			t.expect((framed.Lens - plain.Lens):Dot(right)).toBeCloseTo(2.8, 0.05)
			t.expect(framed.CFrame.LookVector:Dot(plain.CFrame.LookVector)).toBeGreaterThan(0.99999) -- the aim is untouched
			-- a wall 3 studs right of the lens line: the lens stops WallClearance short of it
			local size = if math.abs(right.X) > 0.5 then Vector3.new(1, 80, 80) else Vector3.new(80, 80, 1)
			local walled = FakeWorld.new({ floorBox(), FakeWorld.box(plain.Lens + right * 3.5, size) })
			local blocked = run(FollowRig.new(), walled, makeInput({ Shoulder = 2.8 }), 240)
			t.expect((blocked.Lens - plain.Lens):Dot(right)).toBeCloseTo(3 - CameraConfig.Shoulder.WallClearance, 0.1)
			-- nil = 0: the rig as before
			local none = run(FollowRig.new(), world, makeInput({ Shoulder = nil, Lower = nil }), 240)
			t.expect((none.Lens - plain.Lens).Magnitude).toBeLessThan(1e-6)
		end)

		t.it("derives the INKWAVE FOV kicks and boom extras from the subject's motion", function()
""")])
