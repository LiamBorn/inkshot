--!strict
-- (2026-11-11, third-person polish; reference/tps_polish/REVIEW.md + CHANGES.md) The user: "Review the entire 3rd person
-- shooter system w/ camera movement and polish it ... 1. polishing the Running Animation 2. Polishing the shooting
-- animation 3. Polishing Squid animation when moving around the different slats of ink 4. Adding recoil to all the
-- weapons". The body's half: Gait.travel (legs that step where the body travels), KidPoser's firing stance and per-gun
-- recoil pose, PuppetAnimator's travel direction, lean springs, kickShot and the squid between patches of ink.
-- Pure modules, fixed 60 Hz steps. Each group passes untouched when its switch (CharacterVisualConfig.Polish.<Part>.
-- Enabled) is off.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local Gait = require(ReplicatedStorage.Shared.Characters.Gait)
local KidPoser = require(ReplicatedStorage.Shared.Characters.KidPoser)
local KidRig = require(ReplicatedStorage.Shared.Characters.KidRig)
local PuppetAnimator = require(ReplicatedStorage.Shared.Characters.PuppetAnimator)
local RigSolver = require(ReplicatedStorage.Shared.Characters.RigSolver)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local Mannequin = require(ReplicatedStorage.Shared.Characters.Mannequin)
local TestKit = require(ServerStorage.DevTools.TestKit)

local Controllers = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers
local Puppet = require(Controllers.CharacterVisualController.Puppet)

local ID = CharacterState.Id
local DT = 1 / 60
local HALF = 2.9
local TAU = 2 * math.pi
local B = KidRig.BoneIndex
local POLISH = (CharacterVisualConfig :: any).Polish
local RUN = if POLISH ~= nil and POLISH.Run.Enabled == true then POLISH.Run else nil
local SHOOT = if POLISH ~= nil and POLISH.Shoot.Enabled == true then POLISH.Shoot else nil
local RECOIL = if POLISH ~= nil and POLISH.Recoil.Enabled == true then POLISH.Recoil else nil
local SQUID = if POLISH ~= nil and POLISH.Squid.Enabled == true then POLISH.Squid else nil
local GAIT = CharacterVisualConfig.Gait
local RUN_SPEED = GAIT.RunSpeed
local SWIM_SPEED = CharacterVisualConfig.Squid.SwimSpeed
local DRY_SPEED = CharacterVisualConfig.Squid.DrySpeed

type Animator = PuppetAnimator.PuppetAnimator

local function input(state: number, feet: Vector3, yaw: number?): PuppetAnimator.Input
	return {
		Dt = DT,
		HasRoot = true,
		RootCFrame = CFrame.new(feet + Vector3.new(0, HALF, 0)) * CFrame.Angles(0, yaw or 0, 0),
		FeetOffset = HALF,
		StateId = state,
		IsLocal = true,
		AimYaw = yaw or 0,
		AimPitch = 0,
	}
end

-- A kid that has moved at `velocity` for `frames` frames, facing -Z (the fire-facing case: the body does not turn).
local function mover(velocity: Vector3, frames: number, aiming: boolean?): (Animator, Vector3)
	local anim = PuppetAnimator.new()
	anim:Reset(ID.KidGround)
	local feet = Vector3.zero
	for _ = 1, frames do
		feet += velocity * DT
		if aiming then
			anim:PlayAction("AimStart")
		end
		anim:Step(input(ID.KidGround, feet))
	end
	return anim, feet
end

local function solved(kid: KidPoser.Params): RigSolver.Pose
	local pose = RigSolver.newPose(KidRig.BoneCount)
	KidPoser.solve(kid, pose)
	return pose
end

-- Standing kid params at rest (aim up when `aim` is 1).
local function standing(aim: number): KidPoser.Params
	local kid = KidPoser.newParams()
	kid.AimBlend = aim
	return kid
end

-- (2026-11-12) A plain R6 avatar (as Tests/Avatars/AvatarRigR6 builds it): the standard part sizes and Motor6Ds.
local RX = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, -1), Vector3.yAxis, Vector3.new(1, 0, 0))
local LX = RX:Inverse()
local TX = CFrame.fromMatrix(Vector3.zero, Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.yAxis)
local function buildR6(): Model
	local model = Instance.new("Model")
	local function part(name: string, size: Vector3, center: Vector3): BasePart
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame = name, size, CFrame.new(center)
		p.Parent = model
		return p
	end
	local root = part("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0))
	local torso = part("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0))
	local head = part("Head", Vector3.new(2, 1, 1), Vector3.new(0, 4.5, 0))
	local armL = part("Left Arm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 3, 0))
	local armR = part("Right Arm", Vector3.new(1, 2, 1), Vector3.new(1.5, 3, 0))
	local legL = part("Left Leg", Vector3.new(1, 2, 1), Vector3.new(-0.5, 1, 0))
	local legR = part("Right Leg", Vector3.new(1, 2, 1), Vector3.new(0.5, 1, 0))
	local function joint(name: string, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame)
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0, m.Part1, m.C0, m.C1 = p0, p1, c0, c1
		m.Parent = p0
	end
	joint("RootJoint", root, torso, TX, TX)
	joint("Neck", torso, head, CFrame.new(0, 1, 0) * TX, CFrame.new(0, -0.5, 0) * TX)
	joint("Right Shoulder", torso, armR, CFrame.new(1, 0.5, 0) * RX, CFrame.new(-0.5, 0.5, 0) * RX)
	joint("Left Shoulder", torso, armL, CFrame.new(-1, 0.5, 0) * LX, CFrame.new(0.5, 0.5, 0) * LX)
	joint("Right Hip", torso, legR, CFrame.new(1, -1, 0) * RX, CFrame.new(0.5, 1, 0) * RX)
	joint("Left Hip", torso, legL, CFrame.new(-1, -1, 0) * LX, CFrame.new(-0.5, 1, 0) * LX)
	model.PrimaryPart = root
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.Parent = model
	return model
end

-- A puppet on `template`, standing with the aim held for `frames` frames; returns it, its fake character and how far
-- each leg leans (radians from upright; + = the foot is forward).
local function aimingPuppet(template: Model, frames: number): (any, Model, number, number)
	local character = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Shape = Enum.PartType.Ball
	root.Size = CharacterRig.GetColliderSize()
	local feet = Vector3.new(0, 100, 0)
	root.CFrame = CFrame.new(feet + Vector3.new(0, CharacterRig.GetFeetOffset(), 0))
	root.Anchored = true
	root.Parent = character
	local puppet = Puppet.new() :: any
	puppet:Assign(42, ID.KidGround)
	puppet:SetTemplate(template)
	puppet:SetCharacter(character, root)
	puppet.StateId = ID.KidGround
	puppet.AimYaw, puppet.AimPitch = 0, 0
	local ctx = { CameraPosition = feet + Vector3.new(0, 3, 10), QualityScale = 1, Parts = {}, CFrames = {}, Count = 0 }
	for _ = 1, frames do
		puppet.Animator:PlayAction("AimStart")
		ctx.Count = 0
		table.clear(ctx.Parts)
		table.clear(ctx.CFrames)
		puppet:Step(DT, ctx)
	end
	local avatar = puppet.Avatar
	local function lean(name: string): number
		local index = avatar.Skeleton.PartIndex[name]
		local down = -avatar.World[index].UpVector
		return math.atan2(-down.Z, -down.Y)
	end
	local r6 = avatar.Skeleton.Rig == "R6"
	return puppet, character, lean(if r6 then "Left Leg" else "LeftUpperLeg"), lean(if r6 then "Right Leg" else "RightUpperLeg")
end

return function(t: TestKit.Context)
	t.describe("the switches (CharacterVisualConfig.Polish)", function()
		t.it("has the four parts, each with its own Enabled switch", function()
			t.expect(POLISH).never.toBeNil()
			for _, part in { "Run", "Shoot", "Recoil", "Squid" } do
				t.expect(type(POLISH[part])).toBe("table")
				t.expect(type(POLISH[part].Enabled)).toBe("boolean")
			end
		end)

		t.it("gives every gun in play a kick strength, heavier guns more", function()
			local s = POLISH.Recoil.Strengths
			for _, id in { "InkAK", "InkPistol", "InkBurstRifle", "InkShotgun", "InkSniper", "InkRPG" } do
				t.expect(type(s[id])).toBe("number")
				t.expect(s[id] > 0 and s[id] <= 1).toBe(true)
			end
			t.expect(s.InkRPG > s.InkShotgun).toBe(true)
			t.expect(s.InkShotgun > s.InkAK).toBe(true)
			t.expect(s.InkSniper > s.InkPistol).toBe(true)
			t.expect(math.abs(POLISH.Recoil.ElbowShare + POLISH.Recoil.WristShare - 1) < 1e-6).toBe(true)
		end)
	end)

	t.describe("Gait.travel (the legs step where the body travels)", function()
		t.it("straight ahead is the old run; no direction is no step", function()
			if RUN == nil then
				return
			end
			local stride, side, yaw = Gait.travel(1, 0, RUN)
			t.expect(stride).toBeCloseTo(1, 1e-9)
			t.expect(side).toBeCloseTo(0, 1e-9)
			t.expect(yaw).toBeCloseTo(0, 1e-9)
			local s0, d0, y0 = Gait.travel(0, 0, RUN)
			t.expect(s0 == 0 and d0 == 0 and y0 == 0).toBe(true)
		end)

		t.it("a strafe turns the legs toward the travel (at most HipTwistMax) and steps sideways for the rest", function()
			if RUN == nil then
				return
			end
			local stride, side, yaw = Gait.travel(0, 1, RUN) -- to the right
			t.expect(yaw).toBeCloseTo(-RUN.HipTwistMax, 1e-9) -- turned right
			t.expect(stride > 0.5).toBe(true)
			t.expect(side > 0.2).toBe(true)
			-- the two swings together point along the travel: fore-aft along the turned legs, sideways across them
			for _, degrees in { 20, 45, 70, 90, 100 } do
				local a = math.rad(degrees)
				local st, sd, hy = Gait.travel(math.cos(a), math.sin(a), RUN)
				local turn = -hy
				local across = sd / RUN.SideSwing
				local x = st * math.sin(turn) + across * math.cos(turn)
				local z = st * math.cos(turn) - across * math.sin(turn)
				t.expect(math.atan2(x, z)).toBeCloseTo(a, 1e-6)
			end
		end)

		t.it("a backpedal runs the cycle backward, shorter; backward to one side turns the legs the other way", function()
			if RUN == nil then
				return
			end
			local stride, side, yaw = Gait.travel(-1, 0, RUN)
			t.expect(stride).toBeCloseTo(-RUN.BackStride, 1e-9)
			t.expect(math.abs(side) < 1e-9 and math.abs(yaw) < 1e-9).toBe(true)
			local st, _, hy = Gait.travel(-math.sqrt(0.5), math.sqrt(0.5), RUN) -- back and to the right
			t.expect(st < -0.5).toBe(true)
			t.expect(hy > 0.5).toBe(true) -- turned left: the line of travel
		end)

		t.it("is mirrored left / right, scales with how settled the direction is, and never jumps", function()
			if RUN == nil then
				return
			end
			local a1, b1, c1 = Gait.travel(0.3, 0.8, RUN)
			local a2, b2, c2 = Gait.travel(0.3, -0.8, RUN)
			t.expect(a2).toBeCloseTo(a1, 1e-9)
			t.expect(b2).toBeCloseTo(-b1, 1e-9)
			t.expect(c2).toBeCloseTo(-c1, 1e-9)
			local h1, h2, h3 = Gait.travel(0.15, 0.4, RUN)
			t.expect(h1).toBeCloseTo(a1 * 0.5, 1e-9)
			t.expect(h2).toBeCloseTo(b1 * 0.5, 1e-9)
			t.expect(h3).toBeCloseTo(c1 * 0.5, 1e-9)
			-- all the way round in half-degree steps: no value moves more than a small step
			local ls, ld, ly = Gait.travel(1, 0, RUN)
			local worst = 0
			for step = 1, 720 do
				local a = math.rad(step * 0.5)
				local s, d, y = Gait.travel(math.cos(a), math.sin(a), RUN)
				worst = math.max(worst, math.abs(s - ls), math.abs(d - ld), math.abs(y - ly))
				ls, ld, ly = s, d, y
			end
			t.expect(worst).toBeLessThan(0.08)
		end)
	end)

	t.describe("Gait.pose with a travel direction", function()
		t.it("without one is the run as before (no roll, no leg yaw, a full stride)", function()
			local pose = Gait.pose(0.13, RUN_SPEED, 1, GAIT)
			t.expect(pose.RollL).toBe(0)
			t.expect(pose.RollR).toBe(0)
			t.expect(pose.HipYaw).toBe(0)
			t.expect(pose.HipRoll).toBe(0)
			t.expect(pose.Stride).toBe(1)
			if RUN ~= nil then
				local ahead = Gait.pose(0.13, RUN_SPEED, 1, GAIT, 1, 0, RUN)
				t.expect(ahead.ThighL).toBeCloseTo(pose.ThighL, 1e-9)
				t.expect(ahead.KneeL).toBeCloseTo(pose.KneeL, 1e-9)
				t.expect(ahead.ArmR).toBeCloseTo(pose.ArmR, 1e-9)
			end
		end)

		t.it("a strafe rolls the legs against each other and still lifts the knees; a backpedal reverses the thighs", function()
			if RUN == nil then
				return
			end
			local kneeLow, rollHigh = 0, 0
			for step = 0, 39 do
				local pose = Gait.pose(step / 40, RUN_SPEED, 1, GAIT, 0, 1, RUN)
				t.expect(pose.RollR).toBeCloseTo(-pose.RollL, 1e-9)
				kneeLow = math.min(kneeLow, pose.KneeL)
				rollHigh = math.max(rollHigh, pose.RollL)
			end
			t.expect(kneeLow).toBeLessThan(-0.6)
			t.expect(rollHigh).toBeGreaterThan(0.15)
			local forward = Gait.pose(0.2, RUN_SPEED, 1, GAIT, 1, 0, RUN)
			local back = Gait.pose(0.2, RUN_SPEED, 1, GAIT, -1, 0, RUN)
			t.expect(back.ThighL).toBeCloseTo(-RUN.BackStride * forward.ThighL, 1e-9)
			t.expect(back.KneeL < -0.3).toBe(forward.KneeL < -0.3) -- the same leg is in the air
		end)
	end)

	t.describe("KidPoser: the legs, the firing stance, the gun's kick", function()
		t.it("turns and rolls the legs on a strafe, and not on a straight run", function()
			if RUN == nil then
				return
			end
			local kid = KidPoser.newParams()
			kid.Speed, kid.GaitPhase = RUN_SPEED, 0.125
			kid.MoveForward, kid.MoveSide = 1, 0
			local ahead = solved(kid)
			t.expect(ahead.Y[B.HipL]).toBeCloseTo(0, 1e-9)
			t.expect(ahead.R[B.HipL]).toBeCloseTo(0, 1e-9)
			kid.MoveForward, kid.MoveSide = 0, 1
			local strafe = solved(kid)
			t.expect(strafe.Y[B.HipL]).toBeCloseTo(-RUN.HipTwistMax, 1e-6)
			t.expect(strafe.Y[B.HipR]).toBeCloseTo(-RUN.HipTwistMax, 1e-6)
			t.expect(math.abs(strafe.R[B.HipL]) > 0.1).toBe(true)
			t.expect(strafe.R[B.AnkleL]).toBeCloseTo(-strafe.R[B.HipL], 1e-9) -- the foot stays flat
			kid.MoveForward, kid.MoveSide = nil, nil
			local plain = solved(kid)
			t.expect(plain.Y[B.HipL]).toBe(0)
			t.expect(plain.P[B.HipL]).toBeCloseTo(ahead.P[B.HipL], 1e-9)
		end)

		t.it("the firing stance sinks the hips and leans the chest in, and the gun stays on the aim", function()
			if SHOOT == nil then
				return
			end
			local kid = standing(1)
			local up = solved(kid)
			kid.Brace = 1
			local braced = solved(kid)
			t.expect(braced.TY[B.Pelvis]).toBeCloseTo(up.TY[B.Pelvis] - SHOOT.Brace, 1e-6)
			t.expect(braced.P[B.Chest]).toBeCloseTo(up.P[B.Chest] - SHOOT.BraceChest, 1e-6)
			t.expect(braced.R[B.HipL] < up.R[B.HipL]).toBe(true) -- feet apart
			t.expect(braced.R[B.HipR] > up.R[B.HipR]).toBe(true)
			-- the weapon arm makes up for the body's pitch: chest + shoulder is the same angle
			t.expect(braced.P[B.Chest] + braced.P[B.ShoulderR]).toBeCloseTo(up.P[B.Chest] + up.P[B.ShoulderR], 1e-6)
			kid.FireHold = 1
			local held = solved(kid)
			t.expect(held.P[B.Chest] < braced.P[B.Chest]).toBe(true) -- sustained fire leans in further
			kid.Brace, kid.FireHold = nil, nil
			local plain = solved(kid)
			t.expect(plain.TY[B.Pelvis]).toBeCloseTo(up.TY[B.Pelvis], 1e-9)
		end)

		t.it("the gun's kick raises the forearm, gives at the shoulder, rocks the chest and pushes the body back", function()
			if RECOIL == nil then
				return
			end
			local kid = standing(1)
			local rest = solved(kid)
			kid.RecoilRise, kid.RecoilBack, kid.RecoilSide = 0.1, 0.2, 0.01
			kid.RecoilTorso, kid.RecoilHead = 0.4, 0.2
			local kicked = solved(kid)
			t.expect(kicked.P[B.ElbowR]).toBeCloseTo(rest.P[B.ElbowR] + RECOIL.ElbowShare * 0.1, 1e-9)
			t.expect(kicked.P[B.ShoulderR]).toBeCloseTo(rest.P[B.ShoulderR] - RECOIL.ShoulderShare * 0.1, 1e-9)
			t.expect(kicked.P[B.Chest]).toBeCloseTo(rest.P[B.Chest] + 0.04, 1e-9)
			t.expect(kicked.TZ[B.ShoulderR]).toBeCloseTo(rest.TZ[B.ShoulderR] + 0.2, 1e-9)
			t.expect(kicked.TZ[B.Pelvis] > rest.TZ[B.Pelvis]).toBe(true)
			t.expect(kicked.TY[B.Pelvis] < rest.TY[B.Pelvis]).toBe(true)
			kid.RecoilRise = nil
			local none = solved(kid)
			t.expect(none.P[B.ElbowR]).toBeCloseTo(rest.P[B.ElbowR], 1e-9)
			t.expect(none.TZ[B.ShoulderR]).toBeCloseTo(rest.TZ[B.ShoulderR], 1e-9)
		end)
	end)

	-- (2026-11-12, after the on-screen check) An R6 torso is one piece and its legs hang from it: KidPoser.Params.Rigid
	-- (set by Puppet) keeps them from tipping with the chest. The stance also sets one foot forward.
	t.describe("KidPoser: the shooter's stance and a one-piece torso (R6)", function()
		t.it("standing in the stance the left foot is forward and the right one back, on flat feet; not on the move", function()
			if SHOOT == nil or SHOOT.Stagger == nil then
				return
			end
			local kid = standing(1)
			local up = solved(kid)
			kid.Brace = 1
			local braced = solved(kid)
			local stagger, behind = SHOOT.Stagger, SHOOT.Stagger * SHOOT.StaggerBack
			t.expect(up.P[B.HipL] - up.P[B.HipR]).toBeCloseTo(0, 1e-9)
			t.expect(braced.P[B.HipL] - braced.P[B.HipR]).toBeCloseTo(stagger + behind, 1e-6)
			-- hip + knee + ankle is the angle of the sole to the floor: unchanged, so the feet stay flat
			for _, leg in { { B.HipL, B.KneeL, B.AnkleL }, { B.HipR, B.KneeR, B.AnkleR } } do
				local before = up.P[leg[1]] + up.P[leg[2]] + up.P[leg[3]]
				local after = braced.P[leg[1]] + braced.P[leg[2]] + braced.P[leg[3]]
				t.expect(after).toBeCloseTo(before, 1e-6)
			end
			-- at a full run the feet belong to the run cycle
			kid.Speed, kid.GaitPhase = RUN_SPEED, 0.125
			local running = solved(kid)
			kid.Brace = 0
			local free = solved(kid)
			local spread = running.P[B.HipL] - running.P[B.HipR]
			t.expect(spread).toBeCloseTo(free.P[B.HipL] - free.P[B.HipR], 1e-6)
		end)

		t.it("a one-piece torso: the legs turn back by the chest's lean, so the body does not tip like a plank", function()
			if SHOOT == nil or SHOOT.Stagger == nil then
				return
			end
			local up = solved(standing(1))
			local kid = standing(1)
			kid.Brace, kid.FireHold = 1, 1
			local jointed = solved(kid)
			kid.Rigid = true
			local rigid = solved(kid)
			local lean = SHOOT.BraceChest + SHOOT.FireLean
			local share = 1 - (SHOOT.LegCounter or 0)
			t.expect(rigid.P[B.Chest]).toBeCloseTo(jointed.P[B.Chest], 1e-9) -- the chest leans the same
			t.expect(rigid.P[B.Chest]).toBeCloseTo(up.P[B.Chest] - lean, 1e-6)
			t.expect(rigid.P[B.HipL] - jointed.P[B.HipL]).toBeCloseTo(lean * share, 1e-6)
			t.expect(rigid.P[B.HipR] - jointed.P[B.HipR]).toBeCloseTo(lean * share, 1e-6)
			-- as AvatarRig poses an R6 leg: the torso (pelvis + chest) + the hip + half the knee. The left leg stands
			-- forward by the stagger and the right one back, about upright; neither leans with the chest
			local function legLean(pose: RigSolver.Pose, hip: number, knee: number): number
				return pose.P[B.Pelvis] + pose.P[B.Chest] + pose.P[hip] + 0.5 * pose.P[knee]
			end
			local left = legLean(rigid, B.HipL, B.KneeL) - legLean(up, B.HipL, B.KneeL)
			local right = legLean(rigid, B.HipR, B.KneeR) - legLean(up, B.HipR, B.KneeR)
			t.expect(left).toBeCloseTo(SHOOT.Stagger, 0.02)
			t.expect(right).toBeCloseTo(-SHOOT.Stagger * SHOOT.StaggerBack, 0.02)
		end)

		t.it("a one-piece torso: the legs stay planted while a shot rocks the chest back", function()
			if RECOIL == nil then
				return
			end
			local kid = standing(1)
			kid.RecoilRise, kid.RecoilBack, kid.RecoilSide = 0.2, 0.1, 0
			kid.RecoilTorso, kid.RecoilHead = 0.4, 0.2
			local jointed = solved(kid)
			kid.Rigid = true
			local rigid = solved(kid)
			t.expect(rigid.P[B.Chest]).toBeCloseTo(jointed.P[B.Chest], 1e-9)
			t.expect(rigid.P[B.HipL]).toBeCloseTo(jointed.P[B.HipL] - 0.08, 1e-9)
			t.expect(rigid.P[B.HipR]).toBeCloseTo(jointed.P[B.HipR] - 0.08, 1e-9)
		end)

		t.it("the stance comes up with a shot or a held aim, not with a weapon inspect's arm hold", function()
			if SHOOT == nil then
				return
			end
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			for _ = 1, 90 do
				anim:PlayAction("Inspect", { Elapsed = 1.45, Preset = "Rifle", Weapon = "InkAK", Hold = true })
				anim:Step(input(ID.KidGround, Vector3.zero))
			end
			t.expect(anim.Kid.AimBlend > 0.9).toBe(true) -- the inspect holds the arm up
			t.expect(anim.Kid.Brace).toBeCloseTo(0, 1e-6) -- and the body stands as it stood
			anim:PlayAction("InspectEnd", { Snap = true })
			for _ = 1, 60 do
				anim:PlayAction("AimStart")
				anim:Step(input(ID.KidGround, Vector3.zero))
			end
			t.expect(anim.Kid.Brace).toBeCloseTo(1, 0.02)
		end)

		t.it("Puppet marks an R6 body as one piece, and its legs then stand about upright in the stance", function()
			if SHOOT == nil or SHOOT.Stagger == nil then
				return
			end
			local template = buildR6()
			local puppet, character, left, right = aimingPuppet(template, 90)
			t.expect(puppet.Animator.Kid.Rigid).toBe(true)
			t.expect(puppet.Animator.Kid.Brace).toBeCloseTo(1, 0.02)
			-- the left foot forward, the right one back, the two about upright between them (they leaned 5 degrees forward
			-- with the chest: a plank)
			t.expect(left).toBeCloseTo(SHOOT.Stagger, 0.03)
			t.expect(right).toBeCloseTo(-SHOOT.Stagger * SHOOT.StaggerBack, 0.03)
			puppet:Destroy()
			character:Destroy()
			template:Destroy()
			local mannequin = Mannequin.build()
			local jointed, other = aimingPuppet(mannequin, 3)
			t.expect(jointed.Animator.Kid.Rigid).toBe(false)
			jointed:Destroy()
			other:Destroy()
			mannequin:Destroy()
		end)
	end)

	t.describe("PuppetAnimator: the travel direction and the lean", function()
		t.it("measures the travel in the body's frame and eases to a new direction", function()
			if RUN == nil then
				return
			end
			local right = mover(Vector3.new(RUN_SPEED * 0.7, 0, 0), 60, true)
			t.expect(right.Kid.MoveSide :: number).toBeCloseTo(1, 0.02)
			t.expect(right.Kid.MoveForward :: number).toBeCloseTo(0, 0.02)
			local back = mover(Vector3.new(0, 0, RUN_SPEED * 0.7), 60, true)
			t.expect(back.Kid.MoveForward :: number).toBeCloseTo(-1, 0.02)
			-- right, then at once left: the direction crosses over a few frames, never in one
			local anim, feet = mover(Vector3.new(RUN_SPEED * 0.7, 0, 0), 60, true)
			local last = anim.Kid.MoveSide :: number
			local worst = 0
			for _ = 1, 40 do
				feet += Vector3.new(-RUN_SPEED * 0.7, 0, 0) * DT
				anim:Step(input(ID.KidGround, feet))
				worst = math.max(worst, math.abs((anim.Kid.MoveSide :: number) - last))
				last = anim.Kid.MoveSide :: number
			end
			t.expect(last).toBeCloseTo(-1, 0.05)
			t.expect(worst).toBeLessThan(0.45) -- 2 x (1 - e^(-DirectionRate / 60)) per frame at most
		end)

		t.it("leans into a run, less while aiming, back on a backpedal, and banks into a strafe", function()
			if RUN == nil then
				return
			end
			local run = mover(Vector3.new(0, 0, -RUN_SPEED), 120)
			local aimed = mover(Vector3.new(0, 0, -RUN_SPEED), 120, true)
			local back = mover(Vector3.new(0, 0, RUN_SPEED * 0.7), 120, true)
			local strafe = mover(Vector3.new(RUN_SPEED * 0.7, 0, 0), 120, true)
			t.expect(run.Kid.LeanForward).toBeGreaterThan(0.1)
			t.expect(aimed.Kid.LeanForward < run.Kid.LeanForward * 0.6).toBe(true)
			t.expect(back.Kid.LeanForward).toBeLessThan(0.005)
			t.expect(strafe.KidBase.RightVector.Y).toBeLessThan(-0.02) -- its right side dips: into the strafe
			t.expect(math.abs(run.KidBase.RightVector.Y)).toBeLessThan(1e-3)
		end)

		t.it("rocks into a start and back on a stop on a spring: bounded, smooth, and it settles", function()
			if RUN == nil then
				return
			end
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			local feet, speed = Vector3.zero, 0
			local peak, low, worstStep, last = 0, 0, 0, 0
			for frame = 1, 300 do
				local want = if frame > 20 and frame <= 140 then RUN_SPEED else 0
				speed += math.clamp(want - speed, -300 * DT, 300 * DT)
				feet += Vector3.new(0, 0, -speed) * DT
				anim:Step(input(ID.KidGround, feet))
				local lean = anim.Kid.LeanForward
				worstStep = math.max(worstStep, math.abs(lean - last))
				last = lean
				if frame <= 140 then
					peak = math.max(peak, lean)
				else
					low = math.min(low, lean)
				end
			end
			local steady = CharacterVisualConfig.Kid.LeanPerSpeed
			t.expect(peak).toBeGreaterThan(steady + 0.03) -- the burst leans in past the run's lean
			t.expect(peak <= CharacterVisualConfig.Kid.MaxLean + 1e-9).toBe(true)
			t.expect(low).toBeLessThan(-0.05) -- the brake rocks back
			t.expect(low >= -CharacterVisualConfig.Kid.MaxLean - 1e-9).toBe(true)
			t.expect(worstStep).toBeLessThan(0.05) -- radians per frame
			t.expect(math.abs(last)).toBeLessThan(0.004) -- at rest again 2.6 s after the stop
		end)
	end)

	t.describe("PuppetAnimator: the gun's kick (recoil for every weapon)", function()
		local function fireOnce(strength: number?, data: { [string]: any }?): (number, number, number, Animator)
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:SetRecoilStrength(strength)
			for _ = 1, 30 do
				anim:Step(input(ID.KidGround, Vector3.zero))
			end
			anim:PlayAction("Fire", data)
			local rise, back, settled = 0, 0, 0
			for frame = 1, 120 do
				anim:Step(input(ID.KidGround, Vector3.zero))
				rise = math.max(rise, anim.Kid.RecoilRise or 0)
				back = math.max(back, anim.Kid.RecoilBack or 0)
				if math.abs(anim.Kid.RecoilRise or 0) > 0.002 then
					settled = frame * DT
				end
			end
			return rise, back, settled, anim
		end

		t.it("kicks by the gun's strength: a heavy gun rises further, is pushed back further and takes longer", function()
			if RECOIL == nil then
				return
			end
			local s = RECOIL.Strengths
			local akRise, akBack, akTime = fireOnce(s.InkAK)
			local rpgRise, rpgBack, rpgTime = fireOnce(s.InkRPG)
			local shotgunRise = fireOnce(s.InkShotgun)
			t.expect(akRise > 0.03 and akRise < 0.12).toBe(true)
			t.expect(rpgRise > akRise * 2.5).toBe(true)
			t.expect(shotgunRise > akRise * 1.8 and shotgunRise < rpgRise).toBe(true)
			t.expect(rpgBack > akBack * 1.5).toBe(true)
			t.expect(rpgTime > akTime).toBe(true)
			t.expect(rpgTime).toBeLessThan(1) -- every kick is over within a second
			t.expect(rpgRise <= RECOIL.MaxRise).toBe(true)
		end)

		t.it("takes the shot's own strength first, the held gun's next, and without either plays the old kick", function()
			if RECOIL == nil then
				return
			end
			local gunOnly = fireOnce(0.3)
			local shotWins = fireOnce(0.3, { Recoil = { Strength = 1, Pitch = 0, Yaw = 0 } })
			t.expect(shotWins > gunOnly * 2.5).toBe(true)
			local plainNumber = fireOnce(nil, { Recoil = 1 })
			t.expect(plainNumber).toBeCloseTo(shotWins, 1e-9)
			-- no strength known: the 2026-11-10 kick (Kid.Recoil), none of the new channels
			local rise, _, _, anim = fireOnce(nil)
			t.expect(rise).toBe(0)
			local legacy = PuppetAnimator.new()
			legacy:Reset(ID.KidGround)
			legacy:Step(input(ID.KidGround, Vector3.zero))
			legacy:PlayAction("Fire")
			local old = 0
			for _ = 1, 20 do
				legacy:Step(input(ID.KidGround, Vector3.zero))
				old = math.max(old, legacy.Kid.Recoil)
			end
			t.expect(old).toBeGreaterThan(0.05)
			t.expect(anim.Kid.AimBlend >= 0).toBe(true)
			-- with a strength the old kick stays out of it
			local known = PuppetAnimator.new()
			known:Reset(ID.KidGround)
			known:SetRecoilStrength(0.3)
			known:Step(input(ID.KidGround, Vector3.zero))
			known:PlayAction("Fire")
			known:Step(input(ID.KidGround, Vector3.zero))
			t.expect(known.Kid.Recoil).toBe(0)
			t.expect((known.Kid.RecoilRise :: number) > 0).toBe(true)
		end)

		t.it("keeps the held gun's strength over a Reset (a pooled puppet with the same gun)", function()
			if RECOIL == nil then
				return
			end
			local anim = PuppetAnimator.new()
			anim:SetRecoilStrength(0.8)
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			anim:PlayAction("Fire")
			anim:Step(input(ID.KidGround, Vector3.zero))
			t.expect((anim.Kid.RecoilRise :: number) > 0).toBe(true)
			anim:SetRecoilStrength(nil)
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			anim:PlayAction("Fire")
			anim:Step(input(ID.KidGround, Vector3.zero))
			t.expect(anim.Kid.RecoilRise).toBe(0)
		end)

		t.it("automatic fire chatters without climbing: bounded, steady, jumping left and right in turn", function()
			if RECOIL == nil then
				return
			end
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:SetRecoilStrength(RECOIL.Strengths.InkAK)
			local sums = { 0, 0, 0 }
			local top, worstStep, last = 0, 0, 0
			local sides = {}
			for frame = 1, 180 do
				if frame % 6 == 1 then
					anim:PlayAction("Fire") -- 10 shots a second
				end
				anim:Step(input(ID.KidGround, Vector3.zero))
				local rise = anim.Kid.RecoilRise :: number
				top = math.max(top, rise)
				worstStep = math.max(worstStep, math.abs(rise - last))
				last = rise
				sums[math.ceil(frame / 60)] += rise
				if frame % 6 == 2 then
					table.insert(sides, anim.Kid.RecoilSide :: number)
				end
			end
			t.expect(top <= RECOIL.MaxRise).toBe(true)
			t.expect(top).toBeLessThan(0.2)
			t.expect(math.abs(sums[3] - sums[2]) / sums[2]).toBeLessThan(0.05) -- no climb from second 2 to second 3
			t.expect(worstStep).toBeLessThan(0.08)
			local flips = 0
			for index = 2, #sides do
				if (sides[index] > 0) ~= (sides[index - 1] > 0) then
					flips += 1
				end
			end
			t.expect(flips >= #sides - 3).toBe(true)
			t.expect(anim.Kid.FireHold == nil or (anim.Kid.FireHold :: number) > 0.9).toBe(true) -- sustained fire leans in
		end)
	end)

	t.describe("PuppetAnimator: the squid between patches of ink", function()
		local function swim(turn: number, speed: number, frames: number): (number, number, Animator)
			local anim = PuppetAnimator.new()
			anim:Reset(ID.SquidSwimming)
			local feet, yaw = Vector3.zero, 0
			local bank, count = 0, 0
			for frame = 1, frames do
				yaw += turn * DT
				feet += Vector3.new(-math.sin(yaw), 0, -math.cos(yaw)) * speed * DT
				anim:Step(input(ID.SquidSwimming, feet, yaw))
				if frame > frames - 60 then
					bank += anim.SquidBase.RightVector.Y
					count += 1
				end
			end
			return bank / count, anim.SquidScale.Y, anim
		end

		t.it("a swimmer rolls into its turns and stretches with speed", function()
			if SQUID == nil then
				return
			end
			local left, stretch = swim(2.5, SWIM_SPEED, 240)
			local right = swim(-2.5, SWIM_SPEED, 240)
			local straight = swim(0, SWIM_SPEED, 240)
			t.expect(left).toBeGreaterThan(0.1) -- its right side up: banked into the left turn
			t.expect(right).toBeLessThan(-0.1)
			t.expect(math.abs(straight)).toBeLessThan(0.03)
			t.expect(stretch).toBeCloseTo(1 + SQUID.SwimStretch, 0.02)
			local _, still = swim(0, 0, 120)
			t.expect(still).toBeCloseTo(1, 0.02)
		end)

		t.it("on bare ground each hop tips the nose forward, then back; standing still it breathes", function()
			if SQUID == nil then
				return
			end
			local anim = PuppetAnimator.new()
			anim:Reset(ID.SquidDry)
			local feet = Vector3.zero
			local forward, backward = 0, 0
			for frame = 1, 240 do
				feet += Vector3.new(0, 0, -DRY_SPEED) * DT
				anim:Step(input(ID.SquidDry, feet))
				if frame > 60 then
					local up = anim.SquidBase.UpVector
					local tilt = math.atan2(-up.Z, up.Y) -- + = the nose forward
					forward, backward = math.max(forward, tilt), math.min(backward, tilt)
				end
			end
			t.expect(forward).toBeGreaterThan(0.05)
			t.expect(backward).toBeLessThan(-0.15)
			local idle = PuppetAnimator.new()
			idle:Reset(ID.SquidDry)
			local low, high = 1, 1
			for frame = 1, 300 do
				idle:Step(input(ID.SquidDry, Vector3.zero))
				if frame > 60 then
					low, high = math.min(low, idle.SquidScale.Y), math.max(high, idle.SquidScale.Y)
				end
			end
			t.expect(high - low).toBeGreaterThan(SQUID.IdleBreath)
			t.expect(high).toBeLessThan(1 + SQUID.IdleBreath * 1.5)
			t.expect(low).toBeGreaterThan(1 - SQUID.IdleBreath * 1.5)
		end)

		t.it("stays under over a hairline gap between two patches of ink (no pop, no mound flicker)", function()
			if SQUID == nil or SQUID.ExitHold <= 0 then
				return
			end
			local anim = PuppetAnimator.new()
			anim:Reset(ID.SquidSwimming)
			local feet = Vector3.zero
			local lastUp: Vector3? = nil
			local worstTurn = 0
			for frame = 1, 120 do
				local state = if frame == 61 or frame == 62 then ID.SquidDry else ID.SquidSwimming
				feet += Vector3.new(0, 0, -SWIM_SPEED) * DT
				anim:Step(input(state, feet))
				if frame > 30 then
					t.expect(anim.MoundVisible).toBe(true)
					t.expect(anim.SquidGhost).toBe(true)
					if lastUp ~= nil then
						worstTurn = math.max(worstTurn, math.acos(math.clamp(anim.SquidBase.UpVector:Dot(lastUp), -1, 1)))
					end
				end
				lastUp = anim.SquidBase.UpVector
			end
			t.expect(math.deg(worstTurn)).toBeLessThan(2)
		end)

		t.it("comes up onto bare ground after the hold with a stretch, dives back in with a squash, and settles", function()
			if SQUID == nil then
				return
			end
			local anim = PuppetAnimator.new()
			anim:Reset(ID.SquidSwimming)
			local feet = Vector3.zero
			local function run(state: number, speed: number, frames: number): (number, number)
				local low, high = math.huge, -math.huge
				for _ = 1, frames do
					feet += Vector3.new(0, 0, -speed) * DT
					anim:Step(input(state, feet))
					low, high = math.min(low, anim.SquidScale.Y), math.max(high, anim.SquidScale.Y)
				end
				return low, high
			end
			run(ID.SquidSwimming, SWIM_SPEED, 60)
			-- the first frames on bare ground are still drawn as a swimmer (ExitHold), then it is out
			run(ID.SquidDry, DRY_SPEED, math.ceil(SQUID.ExitHold / DT) + 2)
			t.expect(anim.MoundVisible).toBe(false)
			t.expect(anim.Squid.Mode).toBe("Ground")
			local _, popHigh = run(ID.SquidDry, DRY_SPEED, 20)
			t.expect(popHigh).toBeGreaterThan(CharacterVisualConfig.Squid.HopStretch + 0.02) -- taller than a plain hop
			run(ID.SquidDry, DRY_SPEED, 120)
			-- back into the ink: after EnterHold s of swimming (2026-11-12: a speckle of ink does not dive it), with a squash
			local diveLow = run(ID.SquidSwimming, SWIM_SPEED, math.ceil((SQUID.EnterHold or 0) / DT) + 1)
			t.expect(anim.MoundVisible).toBe(true)
			local low2 = run(ID.SquidSwimming, SWIM_SPEED, 20)
			t.expect(math.min(diveLow, low2)).toBeLessThan(1 + SQUID.SwimStretch - 0.03)
			run(ID.SquidSwimming, SWIM_SPEED, 180)
			t.expect(anim.SquidScale.Y).toBeCloseTo(1 + SQUID.SwimStretch, 0.01) -- settled
			t.expect((anim :: any)._edge).toBe(0)
		end)

		-- (2026-11-12, round 3) Measured in a bot duel: along the edge of enemy ink the state changed every 2 to 4 frames
		-- and the swim mound and the ghost switched 22 times in 6 seconds.
		t.it("rides out speckles of enemy ink and of its own ink (no mound flicker), and still follows a real change", function()
			if SQUID == nil or SQUID.ExitHold <= 0 or (SQUID.EnemyHold or 0) <= 0 or (SQUID.EnterHold or 0) <= 0 then
				return
			end
			local anim = PuppetAnimator.new()
			anim:Reset(ID.SquidSwimming)
			local feet = Vector3.zero
			local function run(state: number, frames: number): number
				local flips = 0
				for _ = 1, frames do
					feet += Vector3.new(0, 0, -SWIM_SPEED) * DT
					local before = anim.MoundVisible
					anim:Step(input(state, feet))
					if anim.MoundVisible ~= before then
						flips += 1
					end
				end
				return flips
			end
			run(ID.SquidSwimming, 40)
			t.expect(anim.MoundVisible).toBe(true)
			-- its own ink with speckles of enemy ink, as the states came in the duel
			local flips = 0
			for _, piece in { { 3, 12 }, { 3, 4 }, { 2, 17 }, { 3, 4 }, { 4, 3 }, { 5, 9 } } do
				flips += run(ID.SquidEnemyInk, piece[1])
				flips += run(ID.SquidSwimming, piece[2])
			end
			t.expect(flips).toBe(0)
			t.expect(anim.MoundVisible).toBe(true)
			t.expect(anim.SquidGhost).toBe(true)
			-- enemy ink for real brings it up, once
			t.expect(run(ID.SquidEnemyInk, 40)).toBe(1)
			t.expect(anim.MoundVisible).toBe(false)
			-- enemy ink with speckles of its own ink: it stays up
			flips = 0
			for _, piece in { { 2, 10 }, { 3, 12 }, { 4, 9 } } do
				flips += run(ID.SquidSwimming, piece[1])
				flips += run(ID.SquidEnemyInk, piece[2])
			end
			t.expect(flips).toBe(0)
			t.expect(anim.MoundVisible).toBe(false)
			-- its own ink for real takes it down, once
			t.expect(run(ID.SquidSwimming, 40)).toBe(1)
			t.expect(anim.MoundVisible).toBe(true)
		end)

		t.it("a kid that turns squid gets the form change, not the ink-edge bounce", function()
			if SQUID == nil then
				return
			end
			local anim = PuppetAnimator.new()
			anim:Reset(ID.SquidDry)
			for _ = 1, 30 do
				anim:Step(input(ID.SquidDry, Vector3.zero))
			end
			for _ = 1, 60 do
				anim:Step(input(ID.KidGround, Vector3.zero))
			end
			anim:Step(input(ID.SquidSwimming, Vector3.zero))
			anim:Step(input(ID.SquidSwimming, Vector3.zero))
			t.expect((anim :: any)._edgeV).toBe(0)
			t.expect((anim :: any)._nodV).toBe(0)
		end)
	end)
end
