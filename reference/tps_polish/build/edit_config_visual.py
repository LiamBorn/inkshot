"""Shared.Config.CharacterVisualConfig: the Polish section (every switch and number of the third-person body polish)."""
NAME = "ReplicatedStorage.Shared.Config.CharacterVisualConfig"


def edit(s):
    s.insert_before("Visibility = {", '''
-- (2026-11-11, third-person polish; reference/tps_polish/REVIEW.md + CHANGES.md) The user: "Review the entire 3rd
-- person shooter system w/ camera movement and polish it ... 1. polishing the Running Animation 2. Polishing the
-- shooting animation 3. Polishing Squid animation when moving around the different slats of ink 4. Adding recoil to
-- all the weapons". The reference video is the original INKWAVE, so the shapes below follow its character.js (at 4
-- studs per metre). Everyone who sees a body sees these (other players, the death cam, the 3RD PERSON match view);
-- first person is not touched. Each part has its own switch: Enabled = false = that part exactly as on 2026-11-10;
-- without this section all four are off. The camera's half is CameraConfig.MatchThird.
Polish = {
    -- 1. THE RUN. The legs step along the line the body TRAVELS on, not only the way it faces: while firing the body
    -- faces the aim, and a strafe or a backpedal used to play the forward run on the spot (measured: the feet swung
    -- 2.1 studs ACROSS the travel on a strafe, and a backpedal leaned 6 degrees forward). Gait.travel turns the legs
    -- toward the travel line (HipTwistMax), steps sideways for the rest (SideSwing) and runs the cycle backward past
    -- BackStart .. BackFull degrees. The lean follows the travel (BackLean, AimLean), a strafe banks (StrafeBank), and
    -- a burst or a brake rocks the body on a spring (Accel*) instead of a plain ease.
    Run = {
        Enabled = true,
        DirectionRate = 14, -- 1/s the travel direction (in the body's frame) eases to a new one
        MinSpeed = 2.5, -- studs/s under which the direction keeps its last value
        HipTwistMax = 0.8, -- radians the legs turn toward the line of travel (INKWAVE hip twist)
        SideSwing = 0.6, -- share of the thigh swing a sideways step keeps
        BackStride = 0.8, -- a backpedal's stride against a forward one
        BackStart = 105, -- degrees between the facing and the travel where the legs start to run backward ...
        BackFull = 125, -- ... and where they fully do
        HipRoll = 0.05, -- radians the hips roll over the planted leg at run speed
        StepNod = 0.03, -- radians the head nods per footfall at run speed
        BackLean = -0.3, -- the run lean's share on a full backpedal: leaning back (INKWAVE 1 - 1.3)
        AimLean = 0.45, -- ... and its share while aiming (INKWAVE: 55 % less)
        StrafeBank = 0.07, -- radians the body banks into a strafe at run speed
        AccelLean = 0.0019, -- radians of lean per stud/s^2 of forward acceleration (INKWAVE 0.0075 per m/s^2) ...
        AccelLeanMin = -0.15, -- ... a brake rocks back at most this far ...
        AccelLeanMax = 0.12, -- ... a burst leans in at most this far ...
        AccelHz = 2.2, -- ... on a spring of this frequency ...
        AccelZeta = 0.55, -- ... and damping (under 1: one small overshoot, then it settles)
    },
    -- 2. SHOOTING. A firing stance comes up with the aim (a shot, a zoom, a charge): the hips sink, the chest goes
    -- into the gun, the feet stand apart; sustained fire leans in further and the muzzle wanders a little (INKWAVE
    -- fireHold). The body's turn to the aim while the trigger or a charge is held is WeaponController's (the 3RD
    -- PERSON view's sideways gun); the camera's fire view is CameraConfig.MatchThird.
    Shoot = {
        Enabled = true,
        Brace = 0.1, -- studs the hips sink in the stance (standing; 40 % of it on the move)
        BraceChest = 0.09, -- radians the chest goes forward into the gun
        BraceStance = 0.05, -- radians each leg stands out (feet apart), standing still
        FireWindow = 0.22, -- s between shots that still count as one burst (INKWAVE)
        FireHoldIn = 9, -- 1/s sustained fire eases in ...
        FireHoldOut = 4, -- ... and out
        FireLean = 0.055, -- radians more chest into the gun on sustained fire (INKWAVE)
        Wander = 0.012, -- radians of slow muzzle wander on sustained fire (INKWAVE)
    },
    -- 4. RECOIL ON THE BODY. Every gun used to get the same small arm kick (2 degrees, 0.05 s). Now a shot kicks by
    -- its gun's STRENGTH, 0..1: the muzzle rises (the forearm takes ElbowShare, the gun turns WristShare in the hand),
    -- the arm is punched back toward the shoulder, the chest and head rock back and the hips take the push. A light
    -- gun kicks small and fast, a heavy one big and slow (pairs below: { the lightest gun, strength 1 }; INKWAVE:
    -- shooter 0.09 rad at 6.5 Hz, blaster 0.42 rad at 3.4 Hz). ONE recoil model for both views: the strength comes
    -- from Shared.Weapons.Recoil (the first-person polish build: RecoilConfig) when that module exists, with the
    -- shot ("Fire" { Recoil = { Strength } }) or by the held gun; Strengths below is the fallback until it does.
    Recoil = {
        Enabled = true,
        Strengths = {
            InkAK = 0.3,
            InkPistol = 0.35,
            InkBurstRifle = 0.3,
            InkShotgun = 0.8,
            InkSniper = 0.75,
            InkRPG = 1,
            GyreSplatling = 0.2,
            TidebucketSlosher = 0.4,
        },
        Default = 0.3, -- a gun in neither list
        LightAt = 0.25, -- strengths up to this get the lightest kick (fading to nothing at 0) ...
        Curve = 1.2, -- ... above it the kick grows along ((strength - LightAt) / (1 - LightAt)) ^ Curve
        Kick = { 0.11, 0.42 }, -- radians: the muzzle rise's spring impulse (the peak is about 0.6 of it)
        Back = { 0.2, 0.4 }, -- studs: the punch back toward the shoulder (same)
        Hz = { 6.5, 3.4 }, -- the springs' frequency ...
        Zeta = { 0.78, 0.68 }, -- ... and damping
        Jitter = { 0.02, 0.03 }, -- radians of sideways jump, alternating shot by shot
        Torso = { 0.34, 0.45 }, -- share of the rise the chest rocks back ...
        Head = { 0.12, 0.3 }, -- ... and the head nods back
        ImpulseGain = 1.35, -- INKWAVE: impulse = kick x 2 pi Hz x 1.35
        ElbowShare = 0.45, -- of the rise: the forearm ...
        WristShare = 0.55, -- ... the gun in the hand (Puppet) ...
        ShoulderShare = 0.2, -- ... and how far the upper arm gives way (against the rise)
        PelvisBack = 0.35, -- studs the hips move back per stud of punch ...
        Dip = 0.5, -- ... and sink
        MaxRise = 0.5, -- radians: clamps (a long burst of a heavy gun)
        MaxBack = 0.5, -- studs
    },
    -- 3. THE SQUID between patches of ink. Swimming it rolls into its turns, rocks with its stroke, bobs and
    -- stretches with speed (it used to be a rigid plank: 0 degrees of bank, scale 1.000); on bare ground each hop
    -- tips the nose forward at take-off and back for the landing, and standing still it breathes and sways; crossing
    -- the ink's edge the body bounces (a dive squashes it and dips the nose, coming up stretches it); and a swimmer
    -- stays under for ExitHold over a hairline gap between two patches instead of popping out for a frame or two
    -- (measured: a 33 degree snap per frame and the swim mound switching twice).
    Squid = {
        Enabled = true,
        SwimBank = 0.08, -- radians of roll per rad/s of turning (INKWAVE sqRoll) ...
        SwimBankMax = 0.5, -- ... at most ...
        SwimBankRate = 6, -- ... eased at this rate (1/s)
        SwimRock = 0.12, -- radians of roll with each stroke at speed (INKWAVE) ...
        SwimRockSpeed = 16, -- ... fully from this speed (studs/s; INKWAVE 4 m/s)
        SwimStretch = 0.2, -- stretch along the travel at full swim speed (INKWAVE 1 + 0.2 v / 11 m/s)
        SwimBob = 0.05, -- studs of bob under the surface (INKWAVE 0.012 m)
        HopTilt = 0.3, -- radians: the hop's nose tilt is HopTilt x cos(pi x air) + HopTiltBias (INKWAVE)
        HopTiltBias = -0.1,
        IdleBreath = 0.03, -- standing still: the body's height breathes by this share (INKWAVE 0.035)
        IdleSway = 0.05, -- ... and it sways this many radians side to side (INKWAVE)
        AirStretchPerSpeed = 0.0055, -- a slow hop off a ledge: stretch per stud/s of fall (INKWAVE 0.022 per m/s) ...
        AirStretchMax = 0.24, -- ... at most
        EdgePop = 1.6, -- coming up onto bare ground: the stretch spring's kick (1/s) ...
        EdgeDive = -1.8, -- ... diving into ink: its squash ...
        EdgeHz = 5, -- ... the spring ...
        EdgeZeta = 0.35,
        EdgeMax = 0.25, -- ... and the most it changes the height (share)
        EdgeNod = 2.2, -- the nose's dip into a dive (rad/s kick; 0.6 of it back up on coming out) ...
        NodHz = 4,
        NodZeta = 0.4,
        ExitHold = 0.06, -- s a swimmer stays under after leaving the ink for bare ground (0 = at once)
    },
},

''', nth=2)
