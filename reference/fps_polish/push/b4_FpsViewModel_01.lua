local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local stage = _G.FPP and _G.FPP["FpsViewModel"]
if stage == nil or stage.Step ~= 0 then return "FpsViewModel: group 1 out of order (step " .. tostring(stage and stage.Step) .. ")" end
local src = stage.Source
local H = {
{ [==[	CameraConfig.FirstPerson.ViewModel.
]]]==], [==[	CameraConfig.FirstPerson.ViewModel.
	(2026-11-11, first-person polish; reference/fps_polish/REVIEW.md, CHANGES.md; the user: "Review the entire 1st person
	FPS system w/ camera movement and polish it ... inspiration of Roblox Rivals": the running animation, the shooting
	animation, recoil on every gun) The rig was placed rigidly: the hip spot, the sights, the template's 0.05-stud bob on
	its own clock, a wall pull. ViewFeel (the sibling module; numbers Shared/Config/ViewFeelConfig) now moves it every
	frame: the stride on the eye's own clock, the low carry at a run with the arm blocks following their hand points
	(_carryArms: the Showcase inspect's hand points and shoulders), the turn lag, the body's inertia and the landing dip,
	breathing, and each round's kick (OnShot(kick): Shared/Weapons/Recoil per gun) on top of the template's Shoot. Coming
	out of squid form with the same gun (MarkQuickDraw) it comes up from below in about 0.2 s instead of replaying the
	0.5 s Equip. New StepInput fields are optional (Grounded, Aiming, Stride, StrideK, TopSpeed, Motion) and Options
	IsTriggerDown. Switch: ViewFeelConfig.Enabled / its attribute Enabled = false: every line here does what it did
	before (the template's bob, the Equip on every draw).
]]]==] },
{ [==[local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow)
]==], [==[local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow)
local ViewFeel = require(script.Parent.ViewFeel) -- (2026-11-11, first-person polish) how the rig moves
]==] },
{ [==[	Now: number, -- Workspace:GetServerTimeNow()
}]==], [==[	Now: number, -- Workspace:GetServerTimeNow()
	-- (2026-11-11, first-person polish) what ViewFeel needs, all optional: on the ground (nil = yes), recent shots / a
	-- held aim 0..1 (the animator's AimBlend), the eye's stride clock (CameraController:GetFirstPersonStride), the run's
	-- top speed (nil = the head bob's BobSpeed) and the VIEW MOTION factor (nil = 1)
	Grounded: boolean?,
	Aiming: number?,
	Stride: number?,
	StrideK: number?,
	TopSpeed: number?,
	Motion: number?,
}]==] },
{ [==[	Random: Random?,
}]==], [==[	Random: Random?,
	IsTriggerDown: (() -> boolean)?, -- (2026-11-11, first-person polish) the fire button is down: the carry comes up at once
}]==] },
{ [==[		_random: Random,
		_stats: { Draws: number, Shots: number, Reloads: number, Cues: number, Steps: number },
		_shield: { Rig: Rig, Parts: { BasePart } }?, -- (2026-11-07) the spawn-protection coat on the shown rig (SetShield)]==], [==[		_random: Random,
		_stats: { Draws: number, Shots: number, Reloads: number, Cues: number, Steps: number, QuickDraws: number, Kicks: number },
		_shield: { Rig: Rig, Parts: { BasePart } }?, -- (2026-11-07) the spawn-protection coat on the shown rig (SetShield)]==] },
{ [==[		_showSolve: boolean, -- this frame's Showcase pose moves the arms (the arm solver is on and the rig has both)
	},]==], [==[		_showSolve: boolean, -- this frame's Showcase pose moves the arms (the arm solver is on and the rig has both)
		-- (2026-11-11, first-person polish) ViewFeel's state and its input table (re-used), and the squid mark: the gun
		-- and the clock (os.clock) until which the next draw of it is a quick one
		_feel: ViewFeel.State,
		_feelInput: ViewFeel.Input,
		_quickId: string?,
		_quickUntil: number,
	},]==] },
{ [==[		_random = (options and options.Random) or Random.new(),
		_stats = { Draws = 0, Shots = 0, Reloads = 0, Cues = 0, Steps = 0 },
		_shield = nil,]==], [==[		_random = (options and options.Random) or Random.new(),
		_stats = { Draws = 0, Shots = 0, Reloads = 0, Cues = 0, Steps = 0, QuickDraws = 0, Kicks = 0 },
		_shield = nil,]==] },
{ [==[		_showSolve = false,
	}, FpsViewModel)]==], [==[		_showSolve = false,
		_feel = ViewFeel.new(),
		_feelInput = {
			Dt = 0,
			Camera = CFrame.identity,
			Velocity = Vector3.zero,
			Grounded = true,
			Zoom = 0,
			Aiming = 0,
			TriggerDown = false,
			Reloading = false,
			Calm = false,
			Stride = nil,
			StrideK = nil,
			TopSpeed = FIRST.BobSpeed,
			Grip = Vector3.zero,
			FovScale = 1,
			Motion = 1,
			Solver = false,
		},
		_quickId = nil,
		_quickUntil = 0,
	}, FpsViewModel)]==] },
{ [==[-- The template's enable(): in the world, Idle + Equip from the start (a draw).
function FpsViewModel._draw(self: ViewModel, rig: Rig)
	local parentOf = self._options.Parent or defaultParent]==], [==[-- The template's enable(): in the world, Idle + Equip from the start (a draw).
-- (2026-11-11, first-person polish) `quick`: the same gun, back from squid form: Idle only, and ViewFeel brings it up
-- from below (the 0.5 s Equip, its handle rack and its sound are for a real draw: a respawn, a gun swap).
function FpsViewModel._draw(self: ViewModel, rig: Rig, quick: boolean?)
	local parentOf = self._options.Parent or defaultParent]==] },
{ [==[	local equip = rig.Tracks.Equip
	if equip ~= nil then
		equip:Play(0)
	end
	self._reloading = false
	self._stats.Draws += 1
end]==], [==[	local equip = rig.Tracks.Equip
	if equip ~= nil and quick ~= true then
		equip:Play(0)
	end
	ViewFeel.draw(self._feel, quick == true)
	self._reloading = false
	self._stats.Draws += 1
	if quick == true then
		self._stats.QuickDraws += 1
	end
end

-- (2026-11-11, first-person polish) The local player is a squid in first person and held `weaponId` going in
-- (CharacterVisualController, every such frame): drawing that gun again within the next moments is a quick draw.
function FpsViewModel.MarkQuickDraw(self: ViewModel, weaponId: string?)
	if weaponId == nil or weaponId == "" then
		return
	end
	self._quickId = weaponId
	self._quickUntil = os.clock() + 0.6
end]==] },
{ [==[	self._showGlide = nil
	self._shown = false]==], [==[	self._showGlide = nil
	if self._shown then
		ViewFeel.reset(self._feel) -- (2026-11-11, first-person polish) the next draw starts at rest
	end
	self._shown = false]==] },
{ [==[-- A local round (CharacterVisualController PlayAction "Fire"): the template's playShootAnimation + recoil.
function FpsViewModel.OnShot(self: ViewModel)
	local rig = self._rig]==], [==[-- A local round (CharacterVisualController PlayAction "Fire"): the template's playShootAnimation + recoil.
-- (2026-11-11, first-person polish) `kick`: the round's recoil (Shared/Weapons/Recoil.shot; nil = none): the gun
-- punches back and its muzzle rises on ViewFeel's spring, by the gun's own numbers, on top of the Shoot animation.
function FpsViewModel.OnShot(self: ViewModel, kick: ViewFeel.Kick?)
	local rig = self._rig]==] },
}
for i, pair in H do
	local a, z = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], z + 1, true) then return "FpsViewModel: group 1 hunk " .. i .. " not found once" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, z + 1)
end
if #src ~= 50844 or sum(src) ~= 2631375345 then return "FpsViewModel: group 1 MISMATCH " .. #src .. " " .. sum(src) end
stage.Source, stage.Step = src, 1
return "FpsViewModel: group 1 of 3 ok " .. #src
