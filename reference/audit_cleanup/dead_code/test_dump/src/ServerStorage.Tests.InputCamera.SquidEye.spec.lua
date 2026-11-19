--!strict
--[[
	InputCamera/SquidEye (2026-11-11, first-person polish; reference/fps_polish/CHANGES.md; the user: "Polishing Squid
	animation when moving around the different slats of ink"), Edit mode: the first-person eye of a squid that swims
	across separate patches of ink (CameraController/FirstPerson.stepHeight and swimKick; numbers ViewFeelConfig.SquidEye).
	* the kid, and every change to or from the kid, is as before: the profile's height at once;
	* crossing gaps: fed eyeHeight(profile) straight (the way it was) the eye flutters by tenths of a stud several
	  times a second; through stepHeight it stays put;
	* surfacing onto dry ground: nothing for SurfaceHold, then a slow rise with no overshoot;
	* diving in: a quick plunge with a small dip under and back;
	* (2026-11-12) turning into a squid on bare floor: the dry squid's height at once, no plunge;
	* the swim's wider field of view holds across a gap, and is dropped for the kid;
	* the wiring in CameraController.
	Cases pass without checking while the part is switched off live (ViewFeelConfig's SquidEye attribute).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local FakeWorld = require(script.Parent.FakeWorld)
local ViewFeelConfig = require(ReplicatedStorage.Shared.Config.ViewFeelConfig) :: any
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CameraFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController
local FirstPerson = require(CameraFolder.FirstPerson)

local DT = 1 / 60
local FIRST = CameraConfig.FirstPerson
local SQUID = ViewFeelConfig.SquidEye
local WET, DRY, KID = FIRST.SubmergedEyeHeight, FIRST.SquidEyeHeight, FIRST.EyeHeight

local function partOn(): boolean
	local script_ = ReplicatedStorage.Shared.Config.ViewFeelConfig
	local master, live = script_:GetAttribute("Enabled"), script_:GetAttribute("SquidEye")
	if master == false or live == false then
		return false
	end
	return ViewFeelConfig.Enabled == true and ViewFeelConfig.Parts.SquidEye == true
end

local function readSource(instance: Instance): string?
	local ok, source = pcall(function(): any
		return (instance :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil
end

-- A squid at swim speed over patches `wet` s long with `gap` s of dry ground between them, for `seconds`: the eye's
-- lowest and highest height above the feet once it has settled in. `through` = stepHeight (now) or eyeHeight (before).
local function crossing(wet: number, gap: number, seconds: number, through: boolean): (number, number)
	local cast = FakeWorld.caster(FakeWorld.new({ FakeWorld.box(Vector3.new(0, -2, 0), Vector3.new(4000, 4, 4000)) }))
	local state = FirstPerson.new()
	local velocity = Vector3.new(0, 0, -40)
	local feet = Vector3.zero
	local low, high = math.huge, -math.huge
	local clock = 0
	for index = 1, math.floor(seconds / DT) do
		clock += DT
		local profile = if clock % (wet + gap) < wet then "Submerged" else "Squid"
		feet += velocity * DT
		local height = if through then FirstPerson.stepHeight(state, DT, profile) else FirstPerson.eyeHeight(profile)
		local eye = FirstPerson.stepEye(state, DT, feet + Vector3.new(0, 0.5, 0), feet, velocity, 0, cast, height)
		if index > 30 then
			low = math.min(low, eye.Y - feet.Y)
			high = math.max(high, eye.Y - feet.Y)
		end
	end
	return low, high
end

return function(t: TestKit.Context)
	t.describe("the kid", function()
		t.it("the kid, the first frame and every change to or from the kid give the profile's height at once", function()
			local state = FirstPerson.new()
			t.expect(FirstPerson.stepHeight(state, DT, "Kid")).toBe(KID)
			t.expect(FirstPerson.stepHeight(state, DT, "Submerged")).toBe(WET) -- a dive from the kid: stepEye's own spring eases it
			t.expect(FirstPerson.stepHeight(state, DT, "Kid")).toBe(KID)
			t.expect(FirstPerson.stepHeight(state, DT, "Squid")).toBe(DRY)
			t.expect(FirstPerson.stepHeight(state, DT, "Kid")).toBe(KID)
			local fresh = FirstPerson.new()
			t.expect(FirstPerson.stepHeight(fresh, DT, "Squid")).toBe(DRY) -- the first frame
			FirstPerson.reset(fresh)
			t.expect(FirstPerson.stepHeight(fresh, DT, "Submerged")).toBe(WET) -- after a reset (third person and back)
			t.expect(FirstPerson.stepHeight(fresh, 0, "Squid")).toBe(DRY) -- a frame without time: no spring
		end)
	end)

	t.describe("a squid across patches of ink", function()
		t.it("the eye stays put over gaps (it used to flutter by tenths of a stud)", function()
			if not partOn() then
				return
			end
			for _, case in { { 0.15, 0.075 }, { 0.3, 0.1 }, { 0.1, 0.05 } } do
				local beforeLow, beforeHigh = crossing(case[1], case[2], 4, false)
				local low, high = crossing(case[1], case[2], 4, true)
				print(string.format(
					"[SquidEye] patches %.2f s, gaps %.3f s: the eye moved %.2f studs before, %.3f now",
					case[1], case[2], beforeHigh - beforeLow, high - low
				))
				t.expect(beforeHigh - beforeLow).toBeGreaterThan(0.15) -- the pop this build removes
				t.expect(high - low).toBeLessThan(0.03)
				t.expect(high).toBeLessThan(WET + 0.03) -- and it stays down at the swim's height
			end
		end)

		t.it("surfacing onto dry ground: nothing for SurfaceHold, then a slow smooth rise without overshoot", function()
			if not partOn() then
				return
			end
			local state = FirstPerson.new()
			for _ = 1, 30 do
				FirstPerson.stepHeight(state, DT, "Submerged")
			end
			local height = WET
			local clock, last, fastest = 0, WET, 0
			local reached: number? = nil
			for _ = 1, 120 do
				clock += DT
				height = FirstPerson.stepHeight(state, DT, "Squid")
				if clock < SQUID.SurfaceHold - DT then
					t.expect(height).toBeCloseTo(WET, 1e-4)
				end
				t.expect(height).toBeGreaterThanOrEqual(last - 1e-6) -- it only rises
				t.expect(height).toBeLessThanOrEqual(DRY + 1e-4) -- never past the dry squid's eyes
				fastest = math.max(fastest, (height - last) / DT)
				last = height
				if reached == nil and height >= WET + 0.9 * (DRY - WET) then
					reached = clock
				end
			end
			t.expect(reached).never.toBeNil()
			t.expect(reached :: number).toBeGreaterThan(0.4) -- slow ...
			t.expect(reached :: number).toBeLessThan(0.9) -- ... but there within a second
			t.expect(fastest).toBeLessThan(2.2) -- studs/s (the old spring peaked at 6.7)
			t.expect(height).toBeCloseTo(DRY, 0.01)
		end)

		-- (2026-11-12, on-screen pass) seen live: after every form change on bare floor the eye sank 0.66 studs under the
		-- dry squid's height and took a second to come back (the surface hold ran as if the squid had just left the ink)
		t.it("turning into a squid on bare floor: the eye stays at the dry squid's height (no plunge)", function()
			if not partOn() then
				return
			end
			for _, first in { "Kid", "" } do
				local state = FirstPerson.new()
				if first ~= "" then
					FirstPerson.stepHeight(state, DT, first)
				end
				local low, high = math.huge, -math.huge
				for _ = 1, 120 do
					local height = FirstPerson.stepHeight(state, DT, "Squid")
					low, high = math.min(low, height), math.max(high, height)
				end
				print(string.format("[SquidEye] a %s turning into a squid on bare floor: the eye %.3f .. %.3f (dry squid %.3f)", if first == "" then "fresh view" else "kid", low, high, DRY))
				t.expect(low).toBeCloseTo(DRY, 1e-4)
				t.expect(high).toBeCloseTo(DRY, 1e-4)
			end
		end)

		t.it("diving in: a quick plunge with a small dip under and back", function()
			if not partOn() then
				return
			end
			local state = FirstPerson.new()
			for _ = 1, 120 do
				FirstPerson.stepHeight(state, DT, "Squid")
			end
			local lowest, clock = DRY, 0
			local most: number? = nil
			local height = DRY
			for _ = 1, 60 do
				clock += DT
				height = FirstPerson.stepHeight(state, DT, "Submerged")
				lowest = math.min(lowest, height)
				if most == nil and height <= WET + 0.1 * (DRY - WET) then
					most = clock
				end
			end
			t.expect(most).never.toBeNil()
			t.expect(most :: number).toBeLessThan(0.2)
			t.expect(lowest).toBeLessThan(WET - 0.01) -- under ...
			t.expect(lowest).toBeGreaterThan(WET - 0.1) -- ... a little
			t.expect(height).toBeCloseTo(WET, 0.01) -- and back
		end)
	end)

	t.describe("the swim's field of view", function()
		t.it("holds across a gap for FovHold and is dropped for the kid", function()
			if not partOn() then
				return
			end
			local state = FirstPerson.new()
			t.expect(FirstPerson.swimKick(state, DT, "Submerged", 5)).toBe(5)
			local clock = 0
			while clock < SQUID.FovHold - 2 * DT do
				clock += DT
				t.expect(FirstPerson.swimKick(state, DT, "Squid", 0)).toBe(5) -- the gap: still the swim's view
			end
			for _ = 1, 4 do
				FirstPerson.swimKick(state, DT, "Squid", 0)
			end
			t.expect(FirstPerson.swimKick(state, DT, "Squid", 0)).toBe(0) -- really out of the ink
			t.expect(FirstPerson.swimKick(state, DT, "Submerged", 3)).toBe(3)
			t.expect(FirstPerson.swimKick(state, DT, "Kid", 0)).toBe(0) -- standing up ends it at once
			t.expect(FirstPerson.swimKick(state, DT, "Squid", 0)).toBe(0)
			t.expect(FirstPerson.swimKick(state, DT, "Squid", 2)).toBe(2) -- the rig's own kick always passes
		end)
	end)

	t.describe("wiring", function()
		t.it("CameraController steps the eye's height and holds the swim's view in first person", function()
			local source = readSource(CameraFolder)
			if source == nil then
				return -- Source is readable in Edit-mode runs only
			end
			t.expect(string.find(source, "cast, FirstPerson.stepHeight(firstPerson, dt, profile))", 1, true)).never.toBeNil()
			t.expect(string.find(source, "local autoKick = if firstPerson.Blend > 0 then FirstPerson.swimKick(firstPerson, dt, profile, output.AutoKick) else output.AutoKick", 1, true)).never.toBeNil()
			t.expect(string.find(source, "fovKick = MathUtil.damp(fovKick, autoKick + widen, FOV.KickSmoothing, dt)", 1, true)).never.toBeNil()
			t.expect(SQUID.RiseOmega).toBeLessThan(SQUID.DiveOmega) -- up slower than down
		end)
	end)
end
