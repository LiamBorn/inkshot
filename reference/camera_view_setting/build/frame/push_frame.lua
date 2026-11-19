local results = {}
local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local SES = game:GetService("ScriptEditorService")
do
	local parent = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController
	local m = parent:FindFirstChild("ThirdFrame")
	if m == nil then
		m = Instance.new("ModuleScript")
		m.Name = "ThirdFrame"
		m.Parent = parent
	end
	local src = [==========[--!strict
--[[
	ThirdFrame — the 3RD PERSON match view's framing (2026-11-11, user: "Raise the camera a little more" and "When the
	player wants to fire make it so that they can see the weapon of the gun"; reference/camera_view_setting/build/
	CHANGES.md). Pure: CameraController steps it on every Follow frame and feeds FollowRig three numbers:
	  Shoulder  studs the lens sits right of the player (over the right shoulder, so the player stands left of the
	            crosshair and the gun in their right hand shows),
	  Lower     studs the look point sits lower (kid form only): the player stands higher on screen, above the HUD's
	            ability cards,
	  Boom      studs added to the boom.
	* active: the player picked 3RD PERSON for matches (FirstPerson.allowedView answered "Third" while forced, with
	  CameraConfig.FirstPerson.MatchViewChoice) and CameraConfig.MatchThird.Enabled. Anything else (first person,
	  emotes in first person, the lobby, Enabled = false) eases back to 0, the plain follow camera of 2026-11-10.
	* fire: 0 .. 1. While the player fires or aims (Fire or Zoom held, or zoomed in) and for FireHold seconds after,
	  it rises at InRate; then it falls at OutRate. At 1 the camera is FireBoom studs closer and FireShoulder studs
	  over the shoulder, so the gun is in full view.
	`cfg` (optional) replaces CameraConfig.MatchThird, so specs can drive Enabled = false and other numbers.
	Owner: camera view setting build (2026-11-11).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)

export type Frame = {
	Shoulder: number,
	Lower: number,
	Boom: number,
}

export type State = {
	On: number, -- 0 .. 1: the 3P match framing eased in
	Fire: number, -- 0 .. 1: the fire view eased in
	FireUntil: number, -- the fire view holds until this clock
	Frame: Frame, -- the last step's result (reused)
}

local ThirdFrame = {}

local SNAP = 0.002

-- The MatchThird numbers (nil when the section is missing, e.g. after an older CameraConfig was restored).
function ThirdFrame.config(): any
	return (CameraConfig :: any).MatchThird
end

function ThirdFrame.new(): State
	return { On = 0, Fire = 0, FireUntil = -math.huge, Frame = { Shoulder = 0, Lower = 0, Boom = 0 } }
end

local function ease(value: number, target: number, rate: number, dt: number): number
	local nextValue = MathUtil.damp(value, target, rate, dt)
	if math.abs(nextValue - target) < SNAP then
		return target
	end
	return nextValue
end

--[[
	One frame. `active` = the 3P match view is on; `firing` = Fire or Zoom held (or zoomed in) now; `now` = a clock in
	seconds (os.clock()); `profile` = the camera form profile ("Kid" | "Squid" | "Submerged").
]]
function ThirdFrame.step(state: State, dt: number, active: boolean, firing: boolean, now: number, profile: string, cfg: any?): Frame
	local c = if cfg ~= nil then cfg else ThirdFrame.config()
	local frame = state.Frame
	if c == nil then
		state.On, state.Fire, state.FireUntil = 0, 0, -math.huge
		frame.Shoulder, frame.Lower, frame.Boom = 0, 0, 0
		return frame
	end
	local step = if dt > 0 then dt else 0
	local on = active and c.Enabled == true
	if on and firing then
		state.FireUntil = now + c.FireHold
	end
	local wantFire = on and now <= state.FireUntil
	state.On = ease(state.On, if on then 1 else 0, c.InRate, step)
	state.Fire = ease(state.Fire, if wantFire then 1 else 0, if wantFire then c.InRate else c.OutRate, step)
	local onShare, fire = state.On, state.Fire
	frame.Shoulder = onShare * (c.Shoulder + (c.FireShoulder - c.Shoulder) * fire)
	frame.Lower = if profile == "Kid" then onShare * c.Lower else 0
	frame.Boom = onShare * (c.Boom + c.FireBoom * fire)
	return frame
end

return table.freeze(ThirdFrame)
]==========]
	if #src ~= 3837 or sum(src) ~= 1423377252 then
		table.insert(results, "ThirdFrame: text mismatch " .. #src .. " " .. sum(src))
	elseif not loadstring(src) then
		table.insert(results, "ThirdFrame: compile error")
	else
		SES:UpdateSourceAsync(m, function() return src end)
		table.insert(results, "ThirdFrame: " .. #m.Source .. " " .. sum(m.Source))
	end
end
do
	local parent = game.ServerStorage.Tests.InputCamera
	local m = parent:FindFirstChild("ThirdFrame.spec")
	if m == nil then
		m = Instance.new("ModuleScript")
		m.Name = "ThirdFrame.spec"
		m.Parent = parent
	end
	local src = [==========[--!strict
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
]==========]
	if #src ~= 5266 or sum(src) ~= 145860113 then
		table.insert(results, "ThirdFrame.spec: text mismatch " .. #src .. " " .. sum(src))
	elseif not loadstring(src) then
		table.insert(results, "ThirdFrame.spec: compile error")
	else
		SES:UpdateSourceAsync(m, function() return src end)
		table.insert(results, "ThirdFrame.spec: " .. #m.Source .. " " .. sum(m.Source))
	end
end
local function push0()
local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.ReplicatedStorage.Shared.Config.CameraConfig
local src = m.Source
if #src ~= 29404 or sum(src) ~= 70612663 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ [====[		WallClearance = 1,
		Smoothing = 8,
	},
]====], [====[		WallClearance = 1,
		Smoothing = 8,
	},

	-- (2026-11-11, user: "Raise the camera a little more" and "When the player wants to fire make it so that they can see the weapon of the gun";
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
]====] },
}
for i, pair in H do
	local a, b = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 30899 or sum(src) ~= 743094852 then return "after mismatch " .. #src .. " " .. sum(src) end
if not loadstring(src) then return "compile error" end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)

end
table.insert(results, "CameraConfig.lua: " .. tostring(push0()))
local function push1()
local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController.FollowRig
local src = m.Source
if #src ~= 13313 or sum(src) ~= 1707341466 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ [====[	* orientation = exactly the aim (yaw, pitch) plus the visual recoil kick.
]====], [====[	* orientation = exactly the aim (yaw, pitch) plus the visual recoil kick.
	(2026-11-11, the 3RD PERSON match view's framing; reference/camera_view_setting/build/CHANGES.md) Optional inputs from
	CameraController/ThirdFrame: Shoulder = studs the lens sits right of the player (the forced-short slide still wins
	when wider; a wall on that side still limits it) and Lower = studs the pivot sits under the form height (through the
	same height spring). nil = 0 = the rig as before.
]====] },
{ [====[	BoomDelta: number, -- sum of boom modifiers (studs)
]====], [====[	BoomDelta: number, -- sum of boom modifiers (studs)
	-- (2026-11-11, CameraController/ThirdFrame: the 3RD PERSON match view) optional, nil = 0
	Shoulder: number?, -- studs the lens sits right of the player (over the right shoulder)
	Lower: number?, -- studs the pivot sits under the form height (the player stands higher on screen)
]====] },
{ [====[	local height = FollowRig.profileHeight(input.Profile)
	local boom = FollowRig.profileBoom(input.Profile)
]====], [====[	local height = FollowRig.profileHeight(input.Profile) - (input.Lower or 0) -- (2026-11-11) ThirdFrame's Lower
	local boom = FollowRig.profileBoom(input.Profile)
]====] },
{ [====[		FollowRig.profileHeight(input.Profile),
		PIVOT.HeightOmega,
]====], [====[		FollowRig.profileHeight(input.Profile) - (input.Lower or 0), -- (2026-11-11) ThirdFrame's Lower
		PIVOT.HeightOmega,
]====] },
{ [====[	local shoulderTarget = SHOULDER.MaxOffset * close
]====], [====[	-- (2026-11-11) or the 3RD PERSON match view's own shoulder offset (input.Shoulder, ThirdFrame), whichever is wider
	local shoulderTarget = math.max(SHOULDER.MaxOffset * close, input.Shoulder or 0)
]====] },
}
for i, pair in H do
	local a, b = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 14258 or sum(src) ~= 1919560141 then return "after mismatch " .. #src .. " " .. sum(src) end
if not loadstring(src) then return "compile error" end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)

end
table.insert(results, "FollowRig.lua: " .. tostring(push1()))
local function push2()
local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.ServerStorage.Tests.InputCamera["CameraRig.spec"]
local src = m.Source
if #src ~= 11964 or sum(src) ~= 1481756755 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ [====[		t.it("derives the INKWAVE FOV kicks and boom extras from the subject's motion", function()
]====], [====[		-- (2026-11-11, the 3RD PERSON match view's framing: CameraController/ThirdFrame; reference/camera_view_setting)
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
]====] },
}
for i, pair in H do
	local a, b = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 13432 or sum(src) ~= 1394950670 then return "after mismatch " .. #src .. " " .. sum(src) end
if not loadstring(src) then return "compile error" end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)

end
table.insert(results, "CameraRig.spec.lua: " .. tostring(push2()))
local function push3()
local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController
local src = m.Source
if #src ~= 50533 or sum(src) ~= 3771556450 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ [====[	plays the match in the third person (FirstPerson.allowedView). The P key stays off.
]====], [====[	plays the match in the third person (FirstPerson.allowedView). The P key stays off.
	(2026-11-11, user: "Raise the camera a little more" and "When the player wants to fire make it so that they can see the weapon of the gun")
	In that 3RD PERSON match view ThirdFrame frames the follow camera over the right shoulder with the player higher on
	screen (above the HUD's ability cards), and closer while Fire / Zoom is held so the gun shows (CameraConfig.MatchThird;
	Enabled = false = the plain follow camera). FollowRig takes its Shoulder / Lower / Boom.
]====] },
{ [====[local FollowRig = require(script.FollowRig)
]====], [====[local FollowRig = require(script.FollowRig)
local ThirdFrame = require(script.ThirdFrame) -- (2026-11-11) the 3RD PERSON match view's framing
]====] },
{ [====[local firstPerson = FirstPerson.new() -- (2026-10-10) the CameraView setting's eye blend
]====], [====[local firstPerson = FirstPerson.new() -- (2026-10-10) the CameraView setting's eye blend
local thirdFrame = ThirdFrame.new() -- (2026-11-11) the 3RD PERSON match view's framing
]====] },
{ [====[	RecoilKick = 0,
	BoomDelta = 0,
}
]====], [====[	RecoilKick = 0,
	BoomDelta = 0,
	Shoulder = 0, -- (2026-11-11) ThirdFrame
	Lower = 0,
}
]====] },
{ [====[	followInput.BoomDelta = sumBoomModifiers()
	local output = followRig:Step(dt, followInput, cast)
]====], [====[	followInput.BoomDelta = sumBoomModifiers()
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
]====] },
{ [====[	-- (2026-10-10) First person: the rig keeps running (its springs stay warm for the way back) and the
	-- rendered pose eases from it to the eye.
	-- (2026-10-11, user request) first person is Studio-only: allowedView keeps live games in the third person
	-- (2026-11-10) while ForceInMatch, the MatchView setting picks first (default) or third person (MatchViewChoice)
	local view = FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO, nil, SettingsController:GetValue("MatchView"))
	local wanted]====], [====[	-- (2026-10-10) First person: the rig keeps running (its springs stay warm for the way back) and the
	-- rendered pose eases from it to the eye. (`view`: allowedView above, before the rig step since 2026-11-11)
	local wanted]====] },
{ [====[local function sumBoomModifiers(): number
]====], [====[-- (2026-11-11) Fire or Zoom held (any device): the 3RD PERSON match view's fire framing (ThirdFrame)
local function firingHeld(): boolean
	local okFire, fire = pcall(InputController.IsDown, InputController, "Fire")
	if okFire and fire == true then
		return true
	end
	local okZoom, aim = pcall(InputController.IsDown, InputController, "Zoom")
	return okZoom and aim == true
end

local function sumBoomModifiers(): number
]====] },
}
for i, pair in H do
	local a, b = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 52204 or sum(src) ~= 2994573907 then return "after mismatch " .. #src .. " " .. sum(src) end
if not loadstring(src) then return "compile error" end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)

end
table.insert(results, "CameraController.lua: " .. tostring(push3()))
return table.concat(results, "\n")
