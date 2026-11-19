local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local stage = _G.FPP and _G.FPP["FirstPerson"]
if stage == nil or stage.Step ~= 0 then return "FirstPerson: group 1 out of order (step " .. tostring(stage and stage.Step) .. ")" end
local src = stage.Source
local H = {
{ [==[	Owner: settings live build (2026-10-10; reference/settings_live/CHANGES.md).
]]]==], [==[	Owner: settings live build (2026-10-10; reference/settings_live/CHANGES.md).
	(2026-11-11, first-person polish; the user: "Polishing Squid animation when moving around the different slats of
	ink"; reference/fps_polish/CHANGES.md; numbers and switches: Shared/Config/ViewFeelConfig)
	* stepHeight: the eye's height above the feet, instead of eyeHeight(profile) straight. A squid crossing patches of
	  ink flips between "Submerged" (1.0) and "Squid" (1.7) at every gap, and the eye popped up and down 0.7 studs each
	  time (0.4 studs of flutter at 4 Hz over 3-stud gaps). Now, squid form staying squid form: out of the ink nothing
	  moves for SquidEye.SurfaceHold, then the eye rises slowly (RiseOmega); into the ink it plunges quickly with a
	  small dip under and back (DiveOmega / DiveZeta). The kid, and every change to or from the kid, is as before.
	* swimKick: the swim's wider field of view (FollowRig's AutoKick) holds for SquidEye.FovHold across such a gap.
	* stepFeel: the head bob x HeadBob.Scale (RIVALS has none; the first-person gun carries the steps now). The stride
	  clock (Phase / Bob) is unchanged.
	Switches: ViewFeelConfig Parts SquidEye / HeadBob (or the attributes of those names on that module).
]]]==] },
{ [==[local FIRST = CameraConfig.FirstPerson
]==], [==[local FIRST = CameraConfig.FirstPerson
-- (2026-11-11, first-person polish) the squid eye and the head bob's scale
local FEEL_SCRIPT = ReplicatedStorage.Shared.Config.ViewFeelConfig
local FEEL = require(FEEL_SCRIPT) :: any
local SQUID_EYE = FEEL.SquidEye

-- (2026-11-11) A ViewFeelConfig part's switch: the module's attribute of that name (and Enabled), else its table.
local function feelPart(name: string): boolean
	local ok, master, live = pcall(function(): (any, any)
		return FEEL_SCRIPT:GetAttribute("Enabled"), FEEL_SCRIPT:GetAttribute(name)
	end)
	if not ok then
		master, live = nil, nil
	end
	local enabled = if type(master) == "boolean" then master else FEEL.Enabled == true
	if not enabled then
		return false
	end
	return if type(live) == "boolean" then live else FEEL.Parts[name] == true
end
]==] },
{ [==[	Bob: number, -- 0..1 head bob strength
}]==], [==[	Bob: number, -- 0..1 head bob strength
	-- (2026-11-11, first-person polish) the eye's height above the feet on its own spring (stepHeight), the profile it
	-- was last stepped for, seconds out of the ink, and the swim's field-of-view kick held across a gap (swimKick)
	Height: number?,
	HeightV: number,
	HeightProfile: string?,
	Surface: number,
	SwimKick: number,
	SwimKickT: number,
}]==] },
{ [==[		Bob = 0,
	}]==], [==[		Bob = 0,
		Height = nil,
		HeightV = 0,
		HeightProfile = nil,
		Surface = 0,
		SwimKick = 0,
		SwimKickT = 0,
	}]==] },
{ [==[	state.Bob = 0
end]==], [==[	state.Bob = 0
	state.Height, state.HeightV, state.HeightProfile = nil, 0, nil -- (2026-11-11) the next stepHeight starts on its profile
	state.Surface = 0
	state.SwimKickT = 0
end]==] },
{ [==[	-- every step (a jolt three times a second at a run); s^2 is round at both ends
	local offset = Vector3.new(s * FIRST.BobSide, -s * s * FIRST.BobHeight, 0) * state.Bob
	return { Roll = state.Roll + math.rad(s * FIRST.BobRoll) * state.Bob, Offset = offset }
end]==], [==[	-- every step (a jolt three times a second at a run); s^2 is round at both ends
	-- (2026-11-11, first-person polish) x HeadBob.Scale: the gun carries the steps now (the stride clock is untouched)
	local bob = state.Bob * (if feelPart("HeadBob") then FEEL.HeadBob.Scale else 1)
	local offset = Vector3.new(s * FIRST.BobSide, -s * s * FIRST.BobHeight, 0) * bob
	return { Roll = state.Roll + math.rad(s * FIRST.BobRoll) * bob, Offset = offset }
end

--[[
	(2026-11-11, first-person polish) The eye's height above the feet this frame for camera form `profile`: stepEye's
	`height`. The kid, the first frame and every change to or from the kid give the profile's height at once (stepEye's
	own vertical spring eases it, as before). Squid form staying squid form moves on its own spring: into the ink a
	quick plunge with a small dip under (DiveOmega / DiveZeta); out of it nothing for SurfaceHold (a gap between two
	patches of ink), then a slow rise (RiseOmega). Off (ViewFeelConfig SquidEye): eyeHeight(profile).
]]
function FirstPerson.stepHeight(state: State, dt: number, profile: string): number
	local target = FirstPerson.eyeHeight(profile)
	local last = state.HeightProfile
	local height = state.Height
	state.HeightProfile = profile
	if
		height == nil
		or last == nil
		or not (dt > 0)
		or SQUID_PROFILES[profile] ~= true
		or SQUID_PROFILES[last] ~= true
		or not feelPart("SquidEye")
	then
		state.Height, state.HeightV, state.Surface = target, 0, 0
		return target
	end
	if profile == "Submerged" then
		state.Surface = 0
		state.Height, state.HeightV = Spring.stepDamped(height, state.HeightV, target, SQUID_EYE.DiveOmega, SQUID_EYE.DiveZeta, dt)
	else
		state.Surface += dt
		if state.Surface < SQUID_EYE.SurfaceHold then
			-- still as good as in the ink: a plunge under way finishes, nothing rises
			local low = FirstPerson.eyeHeight("Submerged")
			state.Height, state.HeightV = Spring.stepDamped(height, state.HeightV, low, SQUID_EYE.DiveOmega, SQUID_EYE.DiveZeta, dt)
		else
			state.Height, state.HeightV = Spring.step(height, state.HeightV, target, SQUID_EYE.RiseOmega, dt)
		end
	end
	return state.Height :: number
end

-- (2026-11-11, first-person polish) The follow rig's automatic field-of-view kick for this frame, with the swim's
-- kick held for SquidEye.FovHold after the squid leaves the ink (so the view does not pump in and out over gaps).
function FirstPerson.swimKick(state: State, dt: number, profile: string, autoKick: number): number
	if profile == "Submerged" then
		state.SwimKick, state.SwimKickT = autoKick, SQUID_EYE.FovHold
		return autoKick
	end
	if profile == "Squid" and state.SwimKickT > 0 and feelPart("SquidEye") then
		state.SwimKickT -= if dt > 0 then dt else 0
		return math.max(autoKick, state.SwimKick)
	end
	state.SwimKickT = 0
	return autoKick
end]==] },
}
for i, pair in H do
	local a, z = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], z + 1, true) then return "FirstPerson: group 1 hunk " .. i .. " not found once" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, z + 1)
end
if #src ~= 20551 or sum(src) ~= 220274304 then return "FirstPerson: group 1 MISMATCH " .. #src .. " " .. sum(src) end
stage.Source, stage.Step = src, 1
return "FirstPerson: group 1 of 1 ok " .. #src
