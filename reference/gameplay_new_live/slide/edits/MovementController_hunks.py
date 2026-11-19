# Exact-string hunks for StarterPlayer.StarterPlayerScripts.Client.Controllers.MovementController (slide, 2026-10-14).
# Each old string must match exactly once. Applied in Studio with multi_edit right after a fresh script_read;
# re-apply locally with: python3 apply_hunks.py MovementController_hunks.py before/MovementController.lua out.lua
HUNKS = [
    # 1. header
    (
        "admin from the movement checks meanwhile. DevBridge \"State\" carries AdminSpeed / AdminJump.\n",
        "admin from the movement checks meanwhile. DevBridge \"State\" carries AdminSpeed / AdminJump.\n"
        "Slide (GameplayNew 2026-10-14, reference/gameplay_new_live/slide): TrySlide() starts one (Shared/Movement/Slide rules,\n"
        "SlideConfig numbers): kid form, grounded, moving, controls free, cooldown over. The velocity jumps to PeakScale x the\n"
        "run speed along the move input (an impulse), then for Duration every step runs DriverInput.SpeedScale = Slide.SpeedScale\n"
        "(x the admin speed) on the run speed (MoveSpeed nil: firing does not slow it) along the input (it steers); squid input,\n"
        "a jump, the air, enemy ink, a roll, locks, server-owned states, admin fly or pulling back end it early. RequestSlide asks\n"
        "the server for the burst's speed envelope (MovementValidator.GrantSlide). The camera dips SlideConfig.CameraDip studs\n"
        "(CameraController:SetSubjectFeetOffset, nil again after). GetSlideCooldown(), IsSliding(), SlideChanged(sliding).\n"
        "Input: InputController.SlidePressed when it exists, else SlideConfig.FallbackKey (C) read here. DevBridge \"State\"\n"
        "carries Slide; \"Slide\" calls TrySlide. Rollback: attribute Enabled = false on Shared/Config/SlideConfig.\n",
    ),
    # 2. require
    (
        "local JumpPads = require(ReplicatedStorage.Shared.Movement.JumpPads)\n",
        "local JumpPads = require(ReplicatedStorage.Shared.Movement.JumpPads)\n"
        "local Slide = require(ReplicatedStorage.Shared.Movement.Slide) -- (GameplayNew slide 2026-10-14)\n",
    ),
    # 3. signal field
    (
        "\tSwimWake = (nil :: any) :: Signal<Vector3, Vector3>, -- additive (Chat 06): feet position, velocity\n}",
        "\tSwimWake = (nil :: any) :: Signal<Vector3, Vector3>, -- additive (Chat 06): feet position, velocity\n"
        "\tSlideChanged = (nil :: any) :: Signal<boolean>, -- (GameplayNew slide 2026-10-14) true at a slide's start, false at its end\n}",
    ),
    # 4. state
    (
        "local pad = { ReadyAt = -math.huge, Launches = 0 }\n",
        "local pad = { ReadyAt = -math.huge, Launches = 0 }\n"
        "-- (GameplayNew slide 2026-10-14) the slide: running, its start and the next allowed start (os.clock), its direction\n"
        "-- (flat unit), the slides this session, why the last one ended / the last refusal (DevBridge), the camera dip (studs)\n"
        "-- and whether the camera's feet offset is ours; Subject = the camera's feet rule (CameraController.Subject, lazy)\n"
        "local slide = {\n"
        "\tActive = false,\n"
        "\tStartedAt = -math.huge,\n"
        "\tReadyAt = -math.huge,\n"
        "\tDirection = Vector3.zero,\n"
        "\tCount = 0,\n"
        "\tLastEnd = \"\",\n"
        "\tLastRefusal = \"\",\n"
        "\tDip = 0,\n"
        "\tDipOwned = false,\n"
        "\tSubject = nil :: any,\n"
        "}\n",
    ),
    # 5. endSlide + releaseDriver ends it
    (
        "local function releaseDriver()\n\tlocal current = driver\n\tdriver = nil\n",
        "-- (GameplayNew slide 2026-10-14) Ends the running slide (`reason` for the DevBridge).\n"
        "local function endSlide(reason: string)\n"
        "\tif not slide.Active then\n"
        "\t\treturn\n"
        "\tend\n"
        "\tslide.Active = false\n"
        "\tslide.LastEnd = reason\n"
        "\tMovementController.SlideChanged:Fire(false)\n"
        "end\n"
        "\n"
        "local function releaseDriver()\n"
        "\tendSlide(\"NoCharacter\") -- (GameplayNew slide) a new life never inherits a slide\n"
        "\tlocal current = driver\n\tdriver = nil\n",
    ),
    # 6. slide step helpers (before the trace helpers)
    (
        "local lastTraced = \"\"\n",
        "-- (GameplayNew slide 2026-10-14) The camera's feet offset under its own rule (CameraController.Subject; else half the root).\n"
        "local function cameraFeetOffset(root: BasePart): number\n"
        "\tif slide.Subject == nil then\n"
        "\t\tlocal holder = script.Parent:FindFirstChild(\"CameraController\")\n"
        "\t\tlocal module = if holder ~= nil then holder:FindFirstChild(\"Subject\") else nil\n"
        "\t\tlocal ok, value = false, nil\n"
        "\t\tif module ~= nil and module:IsA(\"ModuleScript\") then\n"
        "\t\t\tok, value = pcall(require :: any, module)\n"
        "\t\tend\n"
        "\t\tslide.Subject = if ok and type(value) == \"table\" and type(value.feetOffset) == \"function\" then value else false\n"
        "\tend\n"
        "\tif slide.Subject then\n"
        "\t\tlocal ok, offset = pcall(slide.Subject.feetOffset, root)\n"
        "\t\tif ok and type(offset) == \"number\" and offset == offset then\n"
        "\t\t\treturn offset\n"
        "\t\tend\n"
        "\tend\n"
        "\treturn root.Size.Y / 2\n"
        "end\n"
        "\n"
        "-- (GameplayNew slide) Eases the camera dip (Slide.StepDip) and hands it to the camera: its feet read Dip studs lower;\n"
        "-- the offset goes back to nil (the camera's own rule) once the dip is over or the character is gone.\n"
        "local function updateSlideDip(current: CharacterDriver.Driver?, dt: number)\n"
        "\tslide.Dip = if current ~= nil then Slide.StepDip(slide.Dip, slide.Active, dt) else 0\n"
        "\tif type(CameraApi.SetSubjectFeetOffset) ~= \"function\" then\n"
        "\t\treturn\n"
        "\tend\n"
        "\tif slide.Dip > 1e-3 and current ~= nil then\n"
        "\t\tslide.DipOwned = pcall(CameraApi.SetSubjectFeetOffset, CameraApi, cameraFeetOffset(current.Root) + slide.Dip)\n"
        "\telseif slide.DipOwned then\n"
        "\t\tslide.DipOwned = false\n"
        "\t\tpcall(CameraApi.SetSubjectFeetOffset, CameraApi, nil)\n"
        "\tend\n"
        "end\n"
        "\n"
        "--[[\n"
        "\t(GameplayNew slide) Before a driven step: ends the running slide when a rule says so (Slide.WhyEnd), else drives\n"
        "\tthis step's input: along the slide (steered by the move input; it keeps going without one), on the run speed\n"
        "\t(MoveSpeed nil), x Slide.SpeedScale (and the admin speed). `jumped` = a jump press this step.\n"
        "]]\n"
        "local function stepSlide(current: CharacterDriver.Driver, now: number, locked: boolean, serverOwned: boolean, jumped: boolean)\n"
        "\tlocal motor = current.Motor\n"
        "\tlocal elapsed = now - slide.StartedAt\n"
        "\tlocal move = driverInput.Move\n"
        "\tlocal why = Slide.WhyEnd({\n"
        "\t\tElapsed = elapsed,\n"
        "\t\tPassive = current.Passive,\n"
        "\t\tServerOwned = serverOwned,\n"
        "\t\tLocked = locked,\n"
        "\t\tFlying = false,\n"
        "\t\tWantSquid = wantSquid,\n"
        "\t\tJumped = jumped,\n"
        "\t\tGrounded = motor.Grounded,\n"
        "\t\tState = motor.State,\n"
        "\t\tRolling = motor.Roll ~= nil,\n"
        "\t\tReversed = Slide.IsReversed(slide.Direction, move),\n"
        "\t})\n"
        "\tif why ~= nil then\n"
        "\t\tendSlide(why)\n"
        "\t\treturn\n"
        "\tend\n"
        "\tlocal flat = Vector3.new(move.X, 0, move.Z)\n"
        "\tif Slide.Config.Steer and flat.Magnitude >= Slide.Config.MinMoveInput then\n"
        "\t\tslide.Direction = flat.Unit\n"
        "\tend\n"
        "\tdriverInput.Move = slide.Direction\n"
        "\tdriverInput.MoveSpeed = nil\n"
        "\tdriverInput.SpeedScale = (adminScale.Speed or 1) * Slide.SpeedScale(elapsed)\n"
        "end\n"
        "\n"
        "local lastTraced = \"\"\n",
    ),
    # 7. step: no driver ends the slide and clears the dip
    (
        "\tlocal current = driver\n\tif current == nil or current:IsDestroyed() then\n\t\trefreshOverlay()\n\t\treturn\n\tend\n\tlocal now = os.clock()\n",
        "\tlocal current = driver\n\tif current == nil or current:IsDestroyed() then\n"
        "\t\tendSlide(\"NoCharacter\") -- (GameplayNew slide)\n"
        "\t\tupdateSlideDip(nil, dt)\n"
        "\t\trefreshOverlay()\n\t\treturn\n\tend\n\tlocal now = os.clock()\n",
    ),
    # 8. step: admin fly ends it
    (
        "\twantSquid = computeWantSquid(now, locked or serverOwned or flying)\n",
        "\twantSquid = computeWantSquid(now, locked or serverOwned or flying)\n"
        "\tif flying then\n"
        "\t\tendSlide(\"Flying\") -- (GameplayNew slide)\n"
        "\tend\n",
    ),
    # 9. step: the running slide drives the step
    (
        "\t\tdriverInput.JumpScale = adminScale.Jump\n\n\t\tif not locked then\n\t\t\ttryPadLaunch(current, now)\n\t\tend\n",
        "\t\tdriverInput.JumpScale = adminScale.Jump\n"
        "\t\t-- (GameplayNew slide 2026-10-14) a running slide ends on its rules, else drives this step's speed and steering\n"
        "\t\tif slide.Active then\n"
        "\t\t\tstepSlide(current, now, locked, serverOwned, driverInput.JumpPressed)\n"
        "\t\tend\n"
        "\n\t\tif not locked then\n\t\t\ttryPadLaunch(current, now)\n\t\tend\n",
    ),
    # 10. step: camera dip each step
    (
        "\tupdateCameraProfile()\n\tupdateWake(current.Motor, now)\n",
        "\tupdateCameraProfile()\n\tupdateSlideDip(current, dt) -- (GameplayNew slide)\n\tupdateWake(current.Motor, now)\n",
    ),
    # 11. snapshot
    (
        "\t\tAdminJump = adminScale.Jump,\n\t}\n\tif current ~= nil then\n",
        "\t\tAdminJump = adminScale.Jump,\n"
        "\t\t-- (GameplayNew slide 2026-10-14)\n"
        "\t\tSlide = {\n"
        "\t\t\tEnabled = Slide.IsEnabled(),\n"
        "\t\t\tActive = slide.Active,\n"
        "\t\t\tElapsed = if slide.Active then os.clock() - slide.StartedAt else nil,\n"
        "\t\t\tScale = if slide.Active then Slide.SpeedScale(os.clock() - slide.StartedAt) else 1,\n"
        "\t\t\tReadyIn = math.max(0, slide.ReadyAt - os.clock()),\n"
        "\t\t\tCount = slide.Count,\n"
        "\t\t\tLastEnd = slide.LastEnd,\n"
        "\t\t\tLastRefusal = slide.LastRefusal,\n"
        "\t\t\tDip = slide.Dip,\n"
        "\t\t\tInput = if type(InputApi.SlidePressed) == \"table\" then \"SlidePressed\" else \"FallbackKey\",\n"
        "\t\t},\n"
        "\t}\n\tif current ~= nil then\n",
    ),
    # 12. Init: signal
    (
        "\tself.SwimWake = Signal.new()\n\toverlay = DebugOverlay.new()\n",
        "\tself.SwimWake = Signal.new()\n\tself.SlideChanged = Signal.new() -- (GameplayNew slide 2026-10-14)\n\toverlay = DebugOverlay.new()\n",
    ),
    # 13. Start: test hooks get the Slide command; input hookup
    (
        "\thooks = TestHooks.new(script, snapshot) -- Studio only (nil elsewhere)\n",
        "\thooks = TestHooks.new(script, snapshot, {\n"
        "\t\tSlide = function(): boolean -- (GameplayNew slide) DevBridge \"Slide\": TrySlide\n"
        "\t\t\treturn MovementController:TrySlide()\n"
        "\t\tend,\n"
        "\t}) -- Studio only (nil elsewhere)\n"
        "\t-- (GameplayNew slide 2026-10-14) C / LB / SLIDE: InputController.SlidePressed (the input session's) when it exists,\n"
        "\t-- else the interim SlideConfig.FallbackKey read here\n"
        "\tlocal slidePressed = InputApi.SlidePressed\n"
        "\tif type(slidePressed) == \"table\" and type(slidePressed.Connect) == \"function\" then\n"
        "\t\tslidePressed:Connect(function()\n"
        "\t\t\tMovementController:TrySlide()\n"
        "\t\tend)\n"
        "\telse\n"
        "\t\tUserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)\n"
        "\t\t\tif not processed and input.KeyCode == Slide.Config.FallbackKey and UserInputService:GetFocusedTextBox() == nil then\n"
        "\t\t\t\tMovementController:TrySlide()\n"
        "\t\t\tend\n"
        "\t\tend)\n"
        "\tend\n",
    ),
    # 14. public API (after StartDodgeRoll)
    (
        "\treturn MovementCore.StartRoll(motor, direction, distance, duration)\nend\n",
        "\treturn MovementCore.StartRoll(motor, direction, distance, duration)\nend\n"
        "\n"
        "--[[\n"
        "\t(GameplayNew slide 2026-10-14) Starts a slide (Shared/Movement/Slide, SlideConfig): kid form, on the ground, moving\n"
        "\t(move input >= MinMoveInput), controls free, cooldown over. The velocity jumps to PeakScale x the run speed along the\n"
        "\tmove input at once (a flat impulse in the next step), the server is asked for the burst's envelope (RequestSlide)\n"
        "\tand SlideChanged(true) fires. Returns whether it started (DevBridge \"State\".Slide.LastRefusal says why not).\n"
        "]]\n"
        "function MovementController:TrySlide(): boolean\n"
        "\tlocal now = os.clock()\n"
        "\tlocal current = driver\n"
        "\tlocal motor = if current ~= nil and not current:IsDestroyed() then current.Motor else nil\n"
        "\tlocal move = worldMove()\n"
        "\tlocal flat = Vector3.new(move.X, 0, move.Z)\n"
        "\tlocal why = Slide.WhyNotStart({\n"
        "\t\tHasCharacter = motor ~= nil,\n"
        "\t\tPassive = current ~= nil and current.Passive,\n"
        "\t\tServerOwned = not CharacterState.GetInfo(serverState).ClientRequestable,\n"
        "\t\tLocked = next(locks) ~= nil,\n"
        "\t\tFlying = flyOn,\n"
        "\t\tForm = if motor ~= nil then motor.Form else \"None\",\n"
        "\t\tGrounded = motor ~= nil and motor.Grounded,\n"
        "\t\tState = if motor ~= nil then motor.State else Id.None,\n"
        "\t\tRolling = motor ~= nil and motor.Roll ~= nil,\n"
        "\t\tWantSquid = wantSquid,\n"
        "\t\tMoveMagnitude = flat.Magnitude,\n"
        "\t\tActive = slide.Active,\n"
        "\t\tNow = now,\n"
        "\t\tReadyAt = slide.ReadyAt,\n"
        "\t})\n"
        "\tif why ~= nil or motor == nil then\n"
        "\t\tslide.LastRefusal = why or \"NoCharacter\"\n"
        "\t\treturn false\n"
        "\tend\n"
        "\tlocal direction = flat.Unit\n"
        "\tlocal velocity = Vector3.new(motor.Velocity.X, 0, motor.Velocity.Z)\n"
        "\tMovementCore.ApplyImpulse(motor, Slide.StartVelocity(direction, adminScale.Speed) - velocity) -- flat: stays grounded\n"
        "\tslide.Active = true\n"
        "\tslide.StartedAt = now\n"
        "\tslide.ReadyAt = now + Slide.Config.Cooldown\n"
        "\tslide.Direction = direction\n"
        "\tslide.Count += 1\n"
        "\tslide.LastRefusal = \"\"\n"
        "\tpcall(Net.Client.Fire, \"RequestSlide\", {}) -- the server grants the burst's envelope (no remote: nothing)\n"
        "\tMovementController.SlideChanged:Fire(true)\n"
        "\treturn true\n"
        "end\n"
        "\n"
        "-- (GameplayNew slide) Seconds until the next slide may start, and the whole cooldown (SlideConfig.Cooldown).\n"
        "function MovementController:GetSlideCooldown(): (number, number)\n"
        "\treturn math.max(0, slide.ReadyAt - os.clock()), Slide.Config.Cooldown\n"
        "end\n"
        "\n"
        "-- (GameplayNew slide) A slide is running.\n"
        "function MovementController:IsSliding(): boolean\n"
        "\treturn slide.Active\n"
        "end\n",
    ),
]
