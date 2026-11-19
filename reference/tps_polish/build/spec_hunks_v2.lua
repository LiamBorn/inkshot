local SPEC = {
{ [==[local RigSolver = require(ReplicatedStorage.Shared.Characters.RigSolver)]==],
[==[local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local Mannequin = require(ReplicatedStorage.Shared.Characters.Mannequin)]==] },
{ [==[local TestKit = require(ServerStorage.DevTools.TestKit)]==],
[==[
local Controllers = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers
local Puppet = require(Controllers.CharacterVisualController.Puppet)]==] },
{ [==[    return kid]==],
[==[end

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
    return puppet, character, lean(if r6 then "Left Leg" else "LeftUpperLeg"), lean(if r6 then "Right Leg" else "RightUpperLeg")]==] },
{ [==[            t.expect(none.TZ[B.ShoulderR]).toBeCloseTo(rest.TZ[B.ShoulderR], 1e-9)]==],
[==[        end)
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
            mannequin:Destroy()]==] },
}
