local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local key = "ViewFeelConfig"
if 0 == 0 then _G.FPP[key] = {} end
local parts = _G.FPP[key]
if parts == nil or #parts ~= 0 then return "ViewFeelConfig: piece 0 out of order (have " .. tostring(parts and #parts) .. ")" end
local piece = [==[--!strict
--[[
	ViewFeelConfig — how the first-person view MOVES (2026-11-11, first-person polish; the user: "Review the entire 1st
	person FPS system w/ camera movement and polish it ... taking inspiration of Roblox Rivals": the running animation,
	the shooting animation, squid form across patches of ink, recoil; reference/fps_polish/REVIEW.md, CHANGES.md).

	Read by CharacterVisualController/ViewFeel (the arms-and-gun rig of FpsViewModel) and by CameraController /
	FirstPerson (the eye). Recoil's per-gun numbers are in RecoilConfig. Units: studs, degrees, seconds, rad/s.

	SWITCHES. `Enabled = false` puts the whole first-person view back exactly as it was before this build. Each part
	has its own switch in `Parts`. Live, without a restart: boolean attributes of the same names on this module
	(`Enabled`, `Run`, `Carry`, `Fire`, `Sway`, `Inertia`, `Breath`, `Draw`, `SquidEye`, `HeadBob`) win over the table.

	What each part does, next to the RIVALS clip it was measured against (REVIEW.md §2):
	  Run      the gun steps with the eye: a U-shaped swing on the camera's own stride clock (the template's bob ran on
	           a second clock, out of step with the head bob).
	  Carry    after Run.Delay s at a run the gun drops into a low carry across the body, muzzle to the left, and pumps
	           with the stride; a shot, the trigger, aiming, a reload or stopping brings it straight back
	           (RIVALS: in 0.10-0.27 s, out 0.03-0.15 s, a wide swing at 1.6 Hz with no camera bob at all).
	  Fire     each round punches the gun back and tips the muzzle up on a spring (per gun: RecoilConfig), on top of the
	           template's Shoot animation, which is the same small kick for every long gun.
	  Sway     the gun trails a turn of the view and slides a little toward the side it lags on.
	  Inertia  the gun trails the body's velocity: eases back setting off, swings past on a stop, rolls into a strafe,
	           sinks on the way up and floats on the way down, dips on a landing.
	  Breath   standing still it drifts on a slow figure eight (the template's Idle is two identical keyframes).
	  Draw     coming out of squid form with the same gun (within Draw.Within s) the gun comes up from below in about
	           0.2 s instead of replaying the template's 0.5 s Equip (the handle rack and its sound) every time.
	  SquidEye squid form crossing patches of ink: the eye no longer pops up 0.7 studs in every gap (CameraController
	           FirstPerson.stepHeight) and the swim's wider field of view holds across a gap.
	  HeadBob  the eye's own head bob x HeadBob.Scale (RIVALS has none; the gun carries the steps now).
	Owner: first-person polish build (2026-11-11).
]]

local ViewFeelConfig = {
	Enabled = true,
	Parts = {
		Run = true,
		Carry = true,
		Fire = true,
		Sway = true,
		Inertia = true,
		Breath = true,
		Draw = true,
		SquidEye = true,
		HeadBob = true,
	},

	-- the stride swing at the hip (walking, firing on the move). Amount: studs side to side / depth of the U;
	-- Angles: degrees of muzzle dip, yaw and roll with the swing.
	Run = {
		Amount = Vector2.new(0.055, 0.04),
		Angles = Vector3.new(1.2, 1.2, 2.0),
		Lag = 30, -- degrees of the stride the gun trails the eye's head bob (weight)
		Zoom = 0.15, -- share kept while aiming down sights
	},

	-- the low carry at a run
	Carry = {
		From = 0.62, -- share of the run's top speed where it may start ...
		Leave = 0.45, -- ... and under which it ends
		Delay = 0.28, -- s at that speed before it starts (a short strafe never drops the gun)
		InOmega = 16, -- rad/s: down into the carry (90 % in about 0.24 s)
		OutOmega = 42, -- rad/s: back to the hip (90 % in about 0.09 s)
		FireSnap = 0.35, -- the share of the carry left on the very frame the trigger goes down (the first round leaves a raised gun)
		FireHold = 0.45, -- s after a round before it may drop again
		-- where the Grip goes (camera space at 80 degrees vertical; scaled with the field of view like the hip) and how
		-- the gun is turned there: pitch (muzzle up +), yaw (muzzle left +), roll (top toward the eye +)
		Grip = Vector3.new(0.5, -1.02, -1.3),
		Angles = Vector3.new(-6, 64, 10),
		ReferenceFov = 80,
		-- the pump on the stride: studs side to side / the U / fore and aft; degrees of dip, yaw, roll
		Amount = Vector3.new(0.16, 0.07, 0.05),
		SwingAngles = Vector3.new(2.0, 3.0, 3.0),
		Arms = true, -- the arm blocks follow their hand points (FpsViewModel's arm solver); false: the rig turns as one piece
		-- without the arm solver (its switch off, or a rig without both arms) the carry is a small tuck instead
		TuckOffset = Vector3.new(-0.1, -0.1, 0.05),
		TuckAngles = Vector3.new(-5, 9, 6),
	},

	-- the shot's kick on the gun (the size comes with each kick: RecoilConfig)
	Fire = {
		MaxBack = 0.7, -- studs
		MaxRise = 16, -- degrees
	},

	Sway = {
		Rate = 15, -- 1/s: the gun catches the view up this fast ...
		Max = 4.5, -- ... and is never more than this many degrees behind
		Shift = 0.4, -- studs per radian of lag the gun slides toward the side it trails on
		Roll = 0.25, -- degrees of roll per degree of sideways lag
		Zoom = 0.3, -- share kept while aiming down sights
	},

	Inertia = {
		Omega = 11, -- rad/s
		Zeta = 0.5, -- a small swing past on a stop
		Scale = Vector3.new(0.0035, 0.0028, 0.0025), -- studs of lag per stud/s (strafe, rise, forward)
		Max = Vector3.new(0.1, 0.13, 0.08), -- studs
		StrafeRoll = 4, -- degrees rolled into a full-speed strafe
		RisePitch = 0.1, -- degrees of muzzle dip per stud/s of rise (up while falling) ...
		MaxPitch = 5, -- ... at most
		LandFrom = 20, -- landings faster than this (studs/s) kick the gun down ...
		Land = 0.025, -- ... by this many studs/s per stud/s over it ...
		LandMax = 1.2, -- ... at most
		LandPitch = 0.35, -- rad/s of muzzle dip per stud/s of that kick
		Zoom = 0.35, -- share kept while aiming down sights
	},

	Breath = {
		Hz = 0.22,
		Amount = Vector2.new(0.008, 0.006), -- studs wide / tall
		Roll = 0.4, -- degrees
	},

	Draw = {
		Within = 6, -- s: the same gun shown again this soon after it was hidden (squid form) comes up quickly
		Offset = Vector3.new(0.1, -0.95, 0.25), -- where it starts, from the hip (camera space, studs)
		Angles = Vector3.new(-32, -6, 8), -- degrees: muzzle down, turned out, canted
		Omega = 20, -- rad/s: home in about 0.2 s
	},

	-- the eye in squid form (CameraController/FirstPerson.stepHeight)
	SquidEye = {
		SurfaceHold = 0.1, -- s out of the ink before the eye starts to rise (a gap between two patches: no move at all)
		RiseOmega = 7, -- rad/s: surfacing onto dry ground, slowly (90 % in about 0.55 s)
		DiveOmega = 18, -- rad/s: diving into ink ...
		DiveZeta = 0.65, -- ... with a small dip under and back (a plunge)
		FovHold = 0.3, -- s the swim's wider field of view holds after leaving ink while still a squid
	},

	HeadBob = {
		Scale = 0.5, -- x CameraConfig.FirstPerson BobHeight / BobSide / BobRoll (1 = the 2026-10-10 head bob)
	},
}

return table.freeze(ViewFeelConfig)
]==]
if #piece ~= 7002 or sum(piece) ~= 1534660933 then return "ViewFeelConfig: piece 0 MISMATCH " .. #piece .. " " .. sum(piece) end
table.insert(parts, piece)
local src = table.concat(parts)
if #src ~= 7002 or sum(src) ~= 1534660933 then return "ViewFeelConfig: WHOLE mismatch " .. #src .. " " .. sum(src) end
local fn, problem = loadstring(src)
if not fn then return "ViewFeelConfig: compile error: " .. tostring(problem) end
local parent = game.ReplicatedStorage.Shared.Config
local existing = parent:FindFirstChild("ViewFeelConfig")
if existing ~= nil then
	if not existing:IsA("ModuleScript") then return "ViewFeelConfig: a " .. existing.ClassName .. " is in the way" end
	game:GetService("ScriptEditorService"):UpdateSourceAsync(existing, function() return src end)
else
	existing = Instance.new("ModuleScript")
	existing.Name = "ViewFeelConfig"
	existing.Source = src
	existing.Parent = parent
end
_G.FPP[key] = nil
return "ViewFeelConfig: written " .. #existing.Source .. " " .. sum(existing.Source)
