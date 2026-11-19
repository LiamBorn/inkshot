--!strict
--[[
	InspectThird (weapon inspect in third person, 2026-11-11; the user: "build the Weapon Inspect for players that are in
	3rd person also"; reference/weapon_inspect/build/third/CHANGES.md), Edit mode. The inspecting player's own 3RD PERSON
	view of the Showcase inspect:
	  * the rules (WeaponController.InspectThird, pure): standing still engages it (the yaw to face, the close-up's
	    ease), moving / the Return beat / the end / first person let go, the switch;
	  * the body's turn (Shared/Characters/PuppetAnimator, "Inspect" { Face }): to that yaw over Third.TurnIn, kept
	    while the real facing moves, back over Third.TurnOut, a blended cancel, a snap; nothing without a Face;
	  * the camera (CameraController/FollowRig Center, CameraController:SetCloseUp) and WeaponController's wiring;
	  * (2026-11-12, seen live) room behind the player: the rules' Room / Tight, FollowRig.closeUpRoom and
	    CameraController:GetCloseUpRoom; the frame is measured at the game's real field of view.
	The look on screen is checked in playtests (the build's CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)
local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow)
local PuppetAnimator = require(ReplicatedStorage.Shared.Characters.PuppetAnimator)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local InspectThird = require(Controllers.WeaponController.InspectThird)
local FollowRig = require(Controllers.CameraController.FollowRig)
local Puppet = require(Controllers.CharacterVisualController.Puppet)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)

local ID = CharacterState.Id
local DT = 1 / 60
local EPS = 1e-6
local HALF = 2.9
local TAU = 2 * math.pi
local THIRD = (InspectConfig.Showcase :: any).Third

type Animator = PuppetAnimator.PuppetAnimator

local function wrap(angle: number): number
	return (angle + math.pi) % TAU - math.pi
end

-- The rules' input: a Showcase inspect playing before its Return beat, in the third person, standing, the camera at 0.
local function playing(overrides: { [string]: any }?): InspectThird.Input
	local input: InspectThird.Input = { Dt = DT, Active = true, Held = true, Third = 1, Speed = 0, AimYaw = 0, Out = nil }
	if overrides ~= nil then
		for name, value in overrides do
			(input :: any)[name] = value
		end
	end
	return input
end

local function run(state: InspectThird.State, seconds: number, input: InspectThird.Input, enabled: boolean?): InspectThird.State
	for _ = 1, math.round(seconds / DT) do
		InspectThird.step(state, input, nil, if enabled == nil then true else enabled)
	end
	return state
end

-- A kid standing at the origin whose root faces `yaw` (radians, + = left).
local function kidInput(yaw: number): PuppetAnimator.Input
	return {
		Dt = DT,
		HasRoot = true,
		RootCFrame = CFrame.new(0, HALF, 0) * CFrame.Angles(0, yaw, 0),
		FeetOffset = HALF,
		StateId = ID.KidGround,
		IsLocal = true,
	}
end

local function newKid(yaw: number): Animator
	local anim = PuppetAnimator.new()
	anim:Reset(ID.KidGround)
	for _ = 1, 10 do
		anim:Step(kidInput(yaw))
	end
	return anim
end

-- The yaw the kid's body faces on screen.
local function bodyYaw(anim: Animator): number
	local look = anim.KidBase.LookVector
	return math.atan2(-look.X, -look.Z)
end

-- One frame of a pinned Showcase inspect (as WeaponController sends it), then the animator's step.
local function showFrame(anim: Animator, yaw: number, face: number?, elapsed: number?)
	anim:PlayAction("Inspect", { Elapsed = elapsed or 1.0, Preset = "Rifle", Weapon = "InkAK", Hold = true, Face = face })
	anim:Step(kidInput(yaw))
end

local function openSky(_origin: Vector3, _direction: Vector3): (number?, Vector3?)
	return nil, nil
end

local function followInput(overrides: { [string]: any }?): FollowRig.FollowInput
	local input: FollowRig.FollowInput = {
		Feet = Vector3.zero,
		Anchor = Vector3.new(0, 3, 0),
		Velocity = Vector3.zero,
		Grounded = true,
		Profile = "Kid",
		Flight = false,
		Yaw = 0,
		Pitch = 0,
		RecoilKick = 0,
		BoomDelta = 0,
	}
	if overrides ~= nil then
		for name, value in overrides do
			(input :: any)[name] = value
		end
	end
	return input
end

-- Studs the settled lens sits right of the pivot (yaw 0: right = +X).
local function settledShoulder(input: FollowRig.FollowInput): number
	local rig = FollowRig.new()
	local output = rig:Step(DT, input, openSky)
	for _ = 1, 360 do
		output = rig:Step(DT, input, openSky)
	end
	return output.Lens.X - output.Pivot.X
end

local RX = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, -1), Vector3.yAxis, Vector3.new(1, 0, 0))
local LX = RX:Inverse()
local TX = CFrame.fromMatrix(Vector3.zero, Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.yAxis)

-- A plain R6 avatar (as Tests/Avatars/AvatarRigR6 builds it): the standard part sizes and Motor6Ds.
local function buildR6(): Model
	local model = Instance.new("Model")
	local function part(name: string, size: Vector3, center: Vector3): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = CFrame.new(center)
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

-- The close-up as the camera sees it: an R6 puppet holding `weaponId`, its Showcase inspect pinned on the first long
-- look and told to face the lens (the camera at yaw 0 and the default pitch), the follow rig settled with the 3RD
-- PERSON view's frame plus the close-up. Screen positions run -1 .. 1 (16:9 at the FieldOfView setting's default: 82
-- degrees across = 52.1 high; until 2026-11-12 this said 67 high, which hid how low the gun sat).
local function frameShot(weaponId: string): { [string]: number }
	local preset = InspectShow.presetFor(weaponId) or "Rifle"
	local at = InspectShow.Presets[preset].Beats.LeftLook
	local template = buildR6()
	local character = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Shape = Enum.PartType.Ball
	root.Size = CharacterRig.GetColliderSize()
	local feet = Vector3.new(0, 100, 0)
	local start = feet + Vector3.new(0, CharacterRig.GetFeetOffset(), 0)
	root.CFrame = CFrame.new(start)
	root.Anchored = true
	root.Parent = character
	local puppet = Puppet.new() :: any
	puppet:Assign(42, ID.KidGround)
	puppet:SetTemplate(template)
	puppet:SetCharacter(character, root)
	puppet:SetWeaponModel(weaponId, nil)
	puppet.StateId = ID.KidGround
	local face = wrap(math.pi + THIRD.FaceOffset)
	local ctx = { CameraPosition = start + Vector3.new(0, 3, 10), QualityScale = 1, Parts = {}, CFrames = {}, Count = 0 }
	for _ = 1, 60 do
		puppet.Animator:PlayAction("Inspect", { Elapsed = at, Preset = preset, Weapon = weaponId, Hold = true, Face = face })
		ctx.Count = 0
		table.clear(ctx.Parts)
		table.clear(ctx.CFrames)
		puppet:Step(DT, ctx)
	end
	local matchThird = (CameraConfig :: any).MatchThird or { Boom = 0, Shoulder = 0, Lower = 0 }
	local rig = FollowRig.new()
	local input = followInput({
		-- the camera measures from the root's bottom (CameraController/Subject), not from the ground under the avatar's
		-- feet: until 2026-11-12 this said `feet`, which put the lens that much too low and the gun too high on screen
		Feet = start - Vector3.yAxis * (root.Size.Y / 2),
		Anchor = start,
		Pitch = math.rad(CameraConfig.Pitch.Initial),
		BoomDelta = matchThird.Boom + THIRD.Boom,
		Shoulder = matchThird.Shoulder,
		Lower = matchThird.Lower + THIRD.Lower,
		Center = THIRD.Center,
	})
	local output = rig:Step(DT, input, openSky)
	for _ = 1, 360 do
		output = rig:Step(DT, input, openSky)
	end
	local lens = output.CFrame
	local tanHalf = math.tan(math.rad(82) / 2) / CameraConfig.Fov.ReferenceAspect
	local function screen(point: Vector3): (number, number, number)
		local l = lens:PointToObjectSpace(point)
		return (l.X / -l.Z) / (tanHalf * 16 / 9), (l.Y / -l.Z) / tanHalf, -l.Z
	end
	local avatar = puppet.Avatar
	local anim = puppet.Animator
	local grip = avatar.GripOverride or (avatar.World[avatar.RightHand] * avatar.GripOffset)
	local gunX, gunY, gunDepth = screen(grip:PointToWorldSpace(puppet:GetGunCenter()))
	local _, torsoY, torsoDepth = screen(avatar.World[avatar.UpperTorso].Position)
	local _, headY = screen(avatar.World[avatar.Skeleton.PartIndex["Head"]].Position + Vector3.new(0, 0.6, 0))
	local _, feetY = screen(feet)
	local toLens = (lens.Position - anim.KidBase.Position) * Vector3.new(1, 0, 1)
	local shot = {
		YawError = wrap(bodyYaw(anim) - face),
		FacingLens = anim.KidBase.LookVector:Dot(toLens.Unit),
		GunX = gunX,
		GunY = gunY,
		GunDepth = gunDepth,
		TorsoDepth = torsoDepth,
		TorsoY = torsoY,
		GunWidth = ((puppet:GetGunLength() or 0) / gunDepth) / (tanHalf * 16 / 9) / 2,
		HeadY = headY,
		FeetY = feetY,
	}
	puppet:Destroy()
	character:Destroy()
	template:Destroy()
	return shot
end

local function sourceOf(instance: Instance): string?
	local ok, source = pcall(function(): any
		return (instance :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil -- readable in Edit-mode runs only
end

return function(t: TestKit.Context)
	t.describe("InspectThird: the rules", function()
		t.it("the numbers: on, a close-up well inside the 3RD PERSON view's boom, eases and speeds that make sense", function()
			t.expect(THIRD).never.toBeNil()
			t.expect(THIRD.Enabled).toBe(true)
			local matchThird = (CameraConfig :: any).MatchThird
			local boom = CameraConfig.Boom.Kid + (if matchThird ~= nil then matchThird.Boom else 0) + THIRD.Boom
			t.expect(boom >= 5 and boom <= 12).toBe(true)
			t.expect(THIRD.Center >= 0 and THIRD.Center <= 1).toBe(true)
			t.expect(THIRD.Lower >= 0).toBe(true)
			t.expect(THIRD.CameraIn > 0 and THIRD.CameraOut > 0 and THIRD.TurnIn > 0 and THIRD.TurnOut > 0).toBe(true)
			t.expect(THIRD.StopSpeed < THIRD.MoveSpeed).toBe(true)
			t.expect(math.abs(THIRD.FaceOffset) < 1).toBe(true)
			-- the body is back and the camera on its way out before the shortest inspect ends
			for name, preset in InspectShow.Presets do
				local tail = preset.Duration - InspectShow.cameraUntil(name)
				t.expect(tail >= THIRD.TurnOut - 0.05).toBe(true)
			end
		end)

		t.it("nothing plays: no face, no close-up", function()
			local state = run(InspectThird.new(), 2, playing({ Active = false, Held = false }))
			t.expect(state.Engaged).toBe(false)
			t.expect(state.Face).toBeNil()
			t.expect(state.Camera).toBe(0)
		end)

		t.it("standing still engages at once: the body faces the camera (pi + FaceOffset), the close-up eases in with no jump", function()
			local state = InspectThird.new()
			local input = playing({ AimYaw = 0.7 })
			InspectThird.step(state, input, nil, true)
			t.expect(state.Engaged).toBe(true)
			t.expect(wrap((state.Face :: number) - (0.7 + math.pi + THIRD.FaceOffset))).toBeCloseTo(0, EPS)
			t.expect(state.Camera > 0 and state.Camera < 0.02).toBe(true)
			local last = state.Camera
			for _ = 1, math.round(THIRD.CameraIn / DT) + 2 do
				InspectThird.step(state, input, nil, true)
				t.expect(state.Camera >= last).toBe(true)
				t.expect(state.Camera - last < 1.6 * DT / THIRD.CameraIn).toBe(true) -- smoothstep's steepest slope is 1.5
				last = state.Camera
			end
			t.expect(state.Camera).toBeCloseTo(1, EPS)
		end)

		t.it("the face stays where it was taken while the player looks round", function()
			local state = run(InspectThird.new(), 0.5, playing({ AimYaw = 0 }))
			local face = state.Face
			run(state, 0.5, playing({ AimYaw = 1.2 }))
			t.expect(state.Face).toBe(face)
		end)

		t.it("moving lets go; standing again engages again, facing the camera where it is by then", function()
			local state = run(InspectThird.new(), 1, playing())
			t.expect(state.Camera).toBeCloseTo(1, EPS)
			InspectThird.step(state, playing({ Speed = THIRD.MoveSpeed + 1 }), nil, true)
			t.expect(state.Moving).toBe(true)
			t.expect(state.Engaged).toBe(false)
			t.expect(state.Face).toBeNil()
			run(state, THIRD.CameraOut + 0.1, playing({ Speed = THIRD.MoveSpeed + 1 }))
			t.expect(state.Camera).toBe(0)
			-- between the two speeds nothing flips
			run(state, 1, playing({ Speed = (THIRD.MoveSpeed + THIRD.StopSpeed) * 0.5 }))
			t.expect(state.Moving).toBe(true)
			-- slow, but not yet for StopTime
			run(state, THIRD.StopTime * 0.5, playing({ Speed = 0, AimYaw = 2 }))
			t.expect(state.Engaged).toBe(false)
			run(state, THIRD.StopTime, playing({ Speed = 0, AimYaw = 2 }))
			t.expect(state.Engaged).toBe(true)
			t.expect(wrap((state.Face :: number) - (2 + math.pi + THIRD.FaceOffset))).toBeCloseTo(0, EPS)
			-- standing, a nudge under MoveSpeed keeps it
			run(state, 0.3, playing({ Speed = THIRD.MoveSpeed - 0.5, AimYaw = 2 }))
			t.expect(state.Engaged).toBe(true)
		end)

		t.it("the Return beat lets go over CameraOut; a cut-short inspect over its own time", function()
			local state = run(InspectThird.new(), 1, playing())
			InspectThird.step(state, playing({ Held = false }), nil, true)
			t.expect(state.Face).toBeNil()
			run(state, THIRD.CameraOut * 0.5, playing({ Held = false }))
			t.expect(state.Camera > 0.2 and state.Camera < 0.8).toBe(true)
			run(state, THIRD.CameraOut * 0.5 + 0.05, playing({ Held = false }))
			t.expect(state.Camera).toBe(0)
			local cut = run(InspectThird.new(), 1, playing())
			run(cut, 0.12, playing({ Active = false, Held = false, Out = 0.1 }))
			t.expect(cut.Camera).toBe(0)
		end)

		t.it("first person never engages; the close-up follows the third-person share", function()
			local first = run(InspectThird.new(), 1, playing({ Third = 0 }))
			t.expect(first.Engaged).toBe(false)
			t.expect(first.Camera).toBe(0)
			local most = run(InspectThird.new(), 1, playing({ Third = 0.8 }))
			t.expect(most.Engaged).toBe(true)
			t.expect(most.Camera).toBeCloseTo(0.8, EPS)
		end)

		t.it("the switch: off never engages; the attribute ThirdShow wins over the config", function()
			local off = run(InspectThird.new(), 1, playing(), false)
			t.expect(off.Engaged).toBe(false)
			t.expect(off.Face).toBeNil()
			t.expect(off.Camera).toBe(0)
			local module = ReplicatedStorage.Shared.Config.InspectConfig
			local before = module:GetAttribute("ThirdShow")
			local ok, problem = pcall(function()
				module:SetAttribute("ThirdShow", false)
				t.expect(InspectThird.enabled()).toBe(false)
				module:SetAttribute("ThirdShow", true)
				t.expect(InspectThird.enabled()).toBe(true)
				module:SetAttribute("ThirdShow", nil)
				t.expect(InspectThird.enabled()).toBe(THIRD.Enabled == true)
			end)
			module:SetAttribute("ThirdShow", before)
			if not ok then
				error(problem, 0)
			end
		end)

		-- (2026-11-12; seen live) a wall or a crate behind the player: the camera had no room and sat 1.8 studs from the
		-- head with the body turned to it, the screen full of gun
		t.it("room behind the player: none = it never engages; lost while it plays = it lets go; back from MinRoom", function()
			local matchThird = (CameraConfig :: any).MatchThird
			local closeBoom = CameraConfig.Boom.Kid + (if matchThird ~= nil then matchThird.Boom else 0) + THIRD.Boom
			t.expect(THIRD.MinRoom >= CameraConfig.Boom.Min + 2).toBe(true)
			t.expect(THIRD.LetGoRoom <= THIRD.MinRoom).toBe(true)
			t.expect(THIRD.MinRoom <= closeBoom).toBe(true) -- the open close-up counts as roomy
			local mid = (THIRD.LetGoRoom + THIRD.MinRoom) / 2
			-- no room from the start: the body keeps its facing, the camera stays where it is
			local state = run(InspectThird.new(), 1.0, playing({ Room = THIRD.LetGoRoom - 0.5 }))
			t.expect(state.Tight).toBe(true)
			t.expect(state.Engaged).toBe(false)
			t.expect(state.Face).toBeNil()
			t.expect(state.Camera).toBe(0)
			-- between the two numbers it keeps what it was: still tight
			run(state, 0.5, playing({ Room = mid }))
			t.expect(state.Engaged).toBe(false)
			-- room again: it engages, facing the camera where it is by then, and eases in from 0
			InspectThird.step(state, playing({ Room = THIRD.MinRoom, AimYaw = 1 }), nil, true)
			t.expect(state.Engaged).toBe(true)
			t.expect(state.Face :: number).toBeCloseTo(wrap(1 + math.pi + THIRD.FaceOffset), EPS)
			t.expect(state.Camera < 0.05).toBe(true)
			run(state, 1.0, playing({ Room = closeBoom, AimYaw = 1 }))
			t.expect(state.Camera).toBeCloseTo(1, EPS)
			-- between the two numbers again: it stays
			run(state, 0.5, playing({ Room = mid, AimYaw = 1 }))
			t.expect(state.Engaged).toBe(true)
			-- the player looks round into a wall: it lets go and eases out with no jump
			InspectThird.step(state, playing({ Room = THIRD.LetGoRoom - 0.1, AimYaw = 2 }), nil, true)
			t.expect(state.Tight).toBe(true)
			t.expect(state.Engaged).toBe(false)
			t.expect(state.Face).toBeNil()
			t.expect(state.Camera > 0.9 and state.Camera < 1).toBe(true)
			run(state, THIRD.CameraOut + 0.1, playing({ Room = THIRD.LetGoRoom - 0.1, AimYaw = 2 }))
			t.expect(state.Camera).toBe(0)
			-- nothing is remembered between inspects, and a room that is not known counts as roomy
			InspectThird.step(state, playing({ Active = false, Held = false }), nil, true)
			t.expect(state.Tight).toBe(false)
			t.expect(run(InspectThird.new(), 0.2, playing()).Engaged).toBe(true)
			t.expect(run(InspectThird.new(), 0.2, playing({ Room = 0 / 0 })).Engaged).toBe(true)
		end)
	end)

	t.describe("PuppetAnimator: the body turns to the camera", function()
		t.it("turns to the named yaw over TurnIn, smoothly and to the right, and stays on it", function()
			local yaw = 0.4
			local face = wrap(yaw + math.pi + THIRD.FaceOffset)
			local anim = newKid(yaw)
			t.expect(anim.ShowTurn).toBe(0)
			local last = 0
			for _ = 1, math.round(THIRD.TurnIn / DT) + 2 do
				showFrame(anim, yaw, face)
				t.expect(anim.ShowTurn <= last + EPS).toBe(true) -- to the right: the turn only grows that way
				t.expect(last - anim.ShowTurn < 0.2).toBe(true) -- no jump (radians per frame)
				last = anim.ShowTurn
			end
			t.expect(anim.ShowTurn).toBeCloseTo(-(math.pi - THIRD.FaceOffset), 1e-4)
			t.expect(wrap(bodyYaw(anim) - face)).toBeCloseTo(0, 1e-4)
			for _ = 1, 30 do
				showFrame(anim, yaw, face)
			end
			t.expect(wrap(bodyYaw(anim) - face)).toBeCloseTo(0, 1e-4)
		end)

		t.it("a turn of nearly half a circle the other way still goes round to the right", function()
			local yaw = 0
			local face = wrap(yaw + math.pi - 0.1)
			local anim = newKid(yaw)
			for _ = 1, math.round(THIRD.TurnIn / DT) + 2 do
				showFrame(anim, yaw, face)
				t.expect(anim.ShowTurn <= EPS).toBe(true)
			end
			t.expect(wrap(bodyYaw(anim) - face)).toBeCloseTo(0, 1e-4)
		end)

		t.it("keeps facing that yaw while the real facing moves (the player looks round), with no jump", function()
			local face = wrap(math.pi + THIRD.FaceOffset)
			local anim = newKid(0)
			for _ = 1, 60 do
				showFrame(anim, 0, face)
			end
			-- the real body turns a whole circle (the aim swings round): the shown body never leaves the face
			for frame = 1, 240 do
				local yaw = wrap(frame * TAU / 240)
				showFrame(anim, yaw, face)
				t.expect(math.abs(wrap(bodyYaw(anim) - face)) < 1e-4).toBe(true)
			end
		end)

		t.it("turns back over TurnOut when the sender lets go, and again when it names a yaw again", function()
			local face = wrap(math.pi + THIRD.FaceOffset)
			local anim = newKid(0)
			for _ = 1, 60 do
				showFrame(anim, 0, face)
			end
			local last = anim.ShowTurn
			for _ = 1, math.round(THIRD.TurnOut * 0.5 / DT) do
				showFrame(anim, 0, nil)
				t.expect(anim.ShowTurn >= last - EPS).toBe(true)
				last = anim.ShowTurn
			end
			t.expect(anim.ShowTurn < -0.5 and anim.ShowTurn > -(math.pi - THIRD.FaceOffset) + 0.5).toBe(true) -- half way
			-- named again before it is back: it goes on from where it is
			showFrame(anim, 0, face)
			t.expect(math.abs(anim.ShowTurn - last) < 0.2).toBe(true)
			for _ = 1, 60 do
				showFrame(anim, 0, nil)
			end
			t.expect(anim.ShowTurn).toBe(0)
			t.expect(wrap(bodyYaw(anim))).toBeCloseTo(0, 1e-4)
		end)

		t.it("a snap puts the body back at once; a blended cancel within the cancel's blend", function()
			local face = wrap(math.pi + THIRD.FaceOffset)
			local snapped = newKid(0)
			for _ = 1, 60 do
				showFrame(snapped, 0, face)
			end
			snapped:PlayAction("InspectEnd", { Snap = true })
			snapped:Step(kidInput(0))
			t.expect(snapped.ShowTurn).toBe(0)
			local blended = newKid(0)
			for _ = 1, 60 do
				showFrame(blended, 0, face)
			end
			blended:PlayAction("InspectEnd", { Snap = false })
			blended:Step(kidInput(0))
			t.expect(blended.ShowTurn < 0).toBe(true) -- still on its way
			for _ = 1, math.round(InspectConfig.Showcase.CancelBlend / DT) + 1 do
				blended:Step(kidInput(0))
			end
			t.expect(blended.ShowTurn).toBe(0)
			-- a shot ends it like a snap
			local fired = newKid(0)
			for _ = 1, 60 do
				showFrame(fired, 0, face)
			end
			fired:PlayAction("Fire")
			fired:Step(kidInput(0))
			t.expect(fired.ShowTurn).toBe(0)
		end)

		t.it("nothing turns without a yaw (other players' puppets, first person) or in the Classic inspect", function()
			local anim = newKid(0.3)
			for _ = 1, 90 do
				showFrame(anim, 0.3, nil)
				t.expect(anim.ShowTurn).toBe(0)
			end
			t.expect(wrap(bodyYaw(anim) - 0.3)).toBeCloseTo(0, 1e-4)
			local classic = newKid(0)
			for _ = 1, 60 do
				classic:PlayAction("Inspect", { Elapsed = 1.0, Face = 2 })
				classic:Step(kidInput(0))
				t.expect(classic.ShowTurn).toBe(0)
			end
		end)
	end)

	t.describe("the camera's close-up", function()
		t.it("FollowRig Center brings the lens back from over the shoulder; nil leaves the rig as it was", function()
			local over = settledShoulder(followInput({ Shoulder = 2.8 }))
			t.expect(over).toBeCloseTo(2.8, 0.01)
			t.expect(settledShoulder(followInput({ Shoulder = 2.8, Center = 1 }))).toBeCloseTo(0, 0.01)
			t.expect(settledShoulder(followInput({ Shoulder = 2.8, Center = 0.5 }))).toBeCloseTo(1.4, 0.01)
			t.expect(settledShoulder(followInput({ Shoulder = 2.8, Center = 0 }))).toBeCloseTo(over, EPS)
			-- a boom pulled this short slides over the shoulder by itself; the close-up takes that back too
			local short = followInput({ BoomDelta = THIRD.Boom })
			t.expect(settledShoulder(short) > 0.05).toBe(true)
			short.Center = 1
			t.expect(settledShoulder(short)).toBeCloseTo(0, 0.01)
		end)

		-- (2026-11-12; seen live) the boom the close-up would get, measured from its own lowered pivot before it engages
		t.it("FollowRig.closeUpRoom: the whole boom in the open, a wall's distance less the padding, a low wall the plain view sees over", function()
			local matchThird = (CameraConfig :: any).MatchThird or { Boom = 0, Lower = 0 }
			local plainBoom = CameraConfig.Boom.Kid + matchThird.Boom
			local closeBoom = plainBoom + THIRD.Boom
			local closeLower = matchThird.Lower + THIRD.Lower
			local input = followInput({ Pitch = 0 })
			t.expect(FollowRig.closeUpRoom(input, closeLower, closeBoom, openSky)).toBeCloseTo(closeBoom, EPS)
			-- yaw 0 looks along -Z, so the lens goes toward +Z: a wall across the boom, `distance` studs behind the player,
			-- from the ground up to `top` (nil = endless)
			local function wallBehind(distance: number, top: number?): (Vector3, Vector3) -> (number?, Vector3?)
				return function(origin: Vector3, direction: Vector3): (number?, Vector3?)
					if direction.Z <= 0 or origin.Z >= distance then
						return nil, nil
					end
					local along = (distance - origin.Z) / direction.Z
					if along > 1 or (top ~= nil and origin.Y + direction.Y * along > top) then
						return nil, nil
					end
					return along * direction.Magnitude, Vector3.new(0, 0, -1)
				end
			end
			local padding = CameraConfig.Collision.Padding
			local behind = FollowRig.closeUpRoom(input, closeLower, closeBoom, wallBehind(4))
			t.expect(behind).toBeCloseTo(4 - padding, 0.01)
			t.expect(behind < THIRD.LetGoRoom).toBe(true) -- like the wall of the playtest (3 studs behind): tight
			t.expect(FollowRig.closeUpRoom(input, closeLower, closeBoom, wallBehind(closeBoom + padding + 0.5))).toBeCloseTo(closeBoom, EPS)
			-- asked for less than the boom's own minimum (a fire view still on): the minimum, which is tight
			t.expect(FollowRig.closeUpRoom(input, closeLower, 0, openSky)).toBeCloseTo(CameraConfig.Boom.Min, EPS)
			t.expect(CameraConfig.Boom.Min < THIRD.LetGoRoom).toBe(true)
			-- a low wall: just over the close-up's pivot, well under the plain view's, which sees over it
			local low = wallBehind(4, CameraConfig.Pivot.KidHeight - closeLower + 0.2)
			t.expect(FollowRig.closeUpRoom(input, closeLower, closeBoom, low) < THIRD.LetGoRoom).toBe(true)
			t.expect(FollowRig.closeUpRoom(input, matchThird.Lower, plainBoom, low)).toBeCloseTo(plainBoom, EPS)
			-- nothing of a rig is kept: the same answer again
			t.expect(FollowRig.closeUpRoom(input, closeLower, closeBoom, wallBehind(4))).toBeCloseTo(behind, EPS)
		end)

		t.it("frames the gun: the body turned to the lens, the gun in front of it near mid-screen and big enough to read", function()
			-- every gun with a Showcase preset (2026-11-12: it was the AK and the sniper)
			local guns = {}
			for weaponId in (InspectConfig.Showcase :: any).Guns do
				table.insert(guns, weaponId)
			end
			table.sort(guns)
			local shots = {}
			for _, weaponId in guns do
				local shot = frameShot(weaponId)
				shots[weaponId] = shot
				print(string.format("[InspectThird] %s framed: gun (%.2f, %.2f) at %.1f studs, %.0f %% of the width; head top %.2f, chest %.2f at %.1f studs, feet %.2f", weaponId, shot.GunX, shot.GunY, shot.GunDepth, shot.GunWidth * 100, shot.HeadY, shot.TorsoY, shot.TorsoDepth, shot.FeetY)
					.. string.format(" (root %.2f above the ground, the camera's feet %.2f under the root)", CharacterRig.GetFeetOffset(), CharacterRig.GetColliderSize().Y / 2))
			end
			for _, weaponId in guns do
				local shot = shots[weaponId]
				t.expect(math.abs(shot.YawError) < 1e-3).toBe(true) -- the body is on the yaw it was told to face ...
				t.expect(shot.FacingLens > 0.9).toBe(true) -- ... which is toward the lens (within about 25 degrees)
				t.expect(shot.GunDepth < shot.TorsoDepth - 1).toBe(true) -- the gun is nearer than the body: not hidden
				t.expect(math.abs(shot.GunX) < 0.2).toBe(true) -- near the middle (-1 .. 1 across the screen)
				-- (2026-11-12, seen live) at mid-height. The point measured is the centre the gun turns about, by the grip:
				-- on the live captures the gun's visual middle sits about 0.25 higher, so -0.45 .. -0.15 here is the middle
				-- band on screen. With Lower 2.0 this read -0.75: every gun low, the pistol's grip behind the ability cards.
				t.expect(shot.GunY > -0.45 and shot.GunY < -0.15).toBe(true)
				t.expect(shot.GunWidth > 0.17).toBe(true) -- grip to muzzle: at least 17 % of the screen's width
				t.expect(shot.HeadY < 0.95 and shot.TorsoY > -0.6).toBe(true) -- a head-and-chest shot: both in the picture
			end
		end)

		-- (2026-11-12; seen live by the third-person polish session) the Showcase inspect's field-of-view kick read as
		-- "zoomed" to the 3RD PERSON view (CameraController: zoom > 0.5), so ThirdFrame's fire view stacked its boom on the
		-- close-up's: 20 - 7 - 13 = 0, the lens 1.8 studs from the head. In third person the inspect sets no kick.
		t.it("third person: the inspect does not narrow the view, so the fire view never stacks on the close-up", function()
			local matchThird = (CameraConfig :: any).MatchThird
			if matchThird ~= nil then
				-- the close-up alone leaves a real boom (the fire view's on top of it would leave none)
				t.expect(CameraConfig.Boom.Kid + matchThird.Boom + THIRD.Boom >= CameraConfig.Boom.Min + 3).toBe(true)
			end
			local weapon = sourceOf(Controllers.WeaponController)
			if weapon == nil then
				return -- Source is readable in Edit-mode runs only
			end
			t.expect(string.find(weapon, "kick *= CameraController:GetFirstPersonBlend()", 1, true)).never.toBeNil()
			t.expect(string.find(weapon, "CameraController:SetFovKick(INSPECT_CAMERA.Key, if value > 0 and kick ~= 0 then kick * eased else nil)", 1, true)).never.toBeNil()
		end)

		t.it("CameraController: SetCloseUp feeds the rig after ThirdFrame; WeaponController drives it and the turn", function()
			local camera = sourceOf(Controllers.CameraController)
			local weapon = sourceOf(Controllers.WeaponController)
			if camera == nil or weapon == nil then
				return -- Source is readable in Edit-mode runs only
			end
			for _, needle in {
				"function CameraController:SetCloseUp(key: string, center: number?, lower: number?)",
				"local closeCenter, closeLower = closeUpFraming()",
				"followInput.Center = closeCenter",
				"followInput.Lower = frame.Lower + closeLower",
				"function CameraController:GetCloseUpRoom(key: string, boom: number, lower: number): number?",
			} do
				t.expect(string.find(camera, needle, 1, true)).never.toBeNil()
			end
			-- the close-up is read after the 3RD PERSON view's frame and before the rig steps
			local frameAt = string.find(camera, "followInput.BoomDelta += frame.Boom", 1, true) :: number
			local closeAt = string.find(camera, "followInput.Center = closeCenter", 1, true) :: number
			local stepAt = string.find(camera, "local output = followRig:Step(dt, followInput, cast)", 1, true) :: number
			t.expect(frameAt < closeAt and closeAt < stepAt).toBe(true)
			for _, needle in {
				"require(script.InspectThird)",
				"data.Face = inspectThird.Face",
				"InspectThird.step(inspectThird, input, inspectThirdNumbers)",
				"stepInspectThird(show.Preset ~= nil, InspectGate.CameraHeld(inspectGate, time), dt)",
				"CameraController:SetBoomModifier(INSPECT_THIRD_KEY, if on then numbers.Boom * amount else nil)",
				"input.Third = 1 - CameraController:GetFirstPersonBlend()",
				"input.Room = getRoom(CameraController, INSPECT_THIRD_KEY, numbers.Boom, numbers.Lower)",
			} do
				t.expect(string.find(weapon, needle, 1, true)).never.toBeNil()
			end
		end)
	end)
end
