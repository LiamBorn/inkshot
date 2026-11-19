"""Quick Melee hunks for StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController (exact strings, tabs)."""

HUNKS = [
    # 1. requires
    (
        "local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig) -- (2026-10-10, gun inspect)\n",
        "local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig) -- (2026-10-10, gun inspect)\n"
        "local MeleeConfig = require(ReplicatedStorage.Shared.Config.MeleeConfig) -- (2026-10-14, GameplayNew quick melee)\n",
    ),
    (
        "local Hurtbox = require(ReplicatedStorage.Shared.Weapons.Hurtbox)\n",
        "local Hurtbox = require(ReplicatedStorage.Shared.Weapons.Hurtbox)\n"
        "local MeleeMath = require(ReplicatedStorage.Shared.Weapons.MeleeMath) -- (2026-10-14, GameplayNew quick melee)\n",
    ),
    # 2. the message
    (
        'local MESSAGE_RELOAD = "RequestReload"\n',
        'local MESSAGE_RELOAD = "RequestReload"\n'
        'local MESSAGE_MELEE = "RequestMelee" -- (2026-10-14, GameplayNew quick melee)\n',
    ),
    # 3. the signal
    (
        "\tInspectChanged = Signal.new() :: Signal.Signal<boolean>,\n}\n",
        "\tInspectChanged = Signal.new() :: Signal.Signal<boolean>,\n"
        "\t-- (2026-10-14, GameplayNew quick melee) fires (true) on every swing start: the HUD's F cap (:GetMeleeCooldown)\n"
        "\tMeleeChanged = Signal.new() :: Signal.Signal<boolean>,\n}\n",
    ),
    # 4. the state
    (
        "local inspectPoseWarned = false\n",
        "local inspectPoseWarned = false\n"
        "-- (2026-10-14, GameplayNew quick melee) the swing: its sequence, the last start (server time), when its strike is due\n"
        "-- (nil = none pending), until when the trigger stays up, counters for the DevBridge and the last refusal\n"
        "local melee = {\n"
        "\tSeq = 0,\n"
        "\tLastStart = -math.huge,\n"
        "\tStrikeAt = nil :: number?,\n"
        "\tHoldUntil = -math.huge,\n"
        "\tSwings = 0,\n"
        "\tStrikes = 0,\n"
        "\tHits = 0,\n"
        "\tLastRefusal = nil :: string?,\n"
        "\tLastHitId = nil :: number?,\n"
        "}\n",
    ),
    # 5. the melee section, before the wave H slots section
    (
        "------------------------------------------------------------------------------------------------\n"
        "-- Wave H (Chat 32): weapon slots and magazines\n"
        "------------------------------------------------------------------------------------------------\n",
        "------------------------------------------------------------------------------------------------\n"
        "-- (2026-10-14, GameplayNew quick melee; reference/gameplay_new_live/melee) F / R3 / MELEE: the gun-butt swing\n"
        "------------------------------------------------------------------------------------------------\n"
        "\n"
        "-- What the press rules read (MeleeMath.gate), like the inspect's snapshot.\n"
        "local function meleeSnapshot(current: Weapon?): MeleeMath.Snapshot\n"
        "\tlocal zoomed = current ~= nil and current:IsZoomed()\n"
        "\treturn {\n"
        "\t\tEnabled = MeleeConfig.Enabled(),\n"
        "\t\tContext = InputController:GetContext(),\n"
        "\t\tControlsLocked = InputController:IsControlsLocked(),\n"
        "\t\tMapHeld = InputController:IsDown(\"Map\"),\n"
        "\t\tAlive = CharacterController:IsAlive(),\n"
        "\t\tCanFire = MovementController:CanFire(),\n"
        "\t\tThrowing = InputController:IsDown(\"SubWeapon\"),\n"
        "\t\tCharging = current ~= nil and (current:IsBusy() or (current:IsAimHeld() and not zoomed)),\n"
        "\t\tNow = now(),\n"
        "\t\tLastStart = melee.LastStart,\n"
        "\t\tCooldown = MeleeConfig.Cooldown,\n"
        "\t}\n"
        "end\n"
        "\n"
        "-- The local chest and the shots' aim ray (the crosshair) the swing uses.\n"
        "local function meleeAim(): (Vector3?, Vector3?)\n"
        "\tlocal root = CharacterController:GetRootPart()\n"
        "\tif root == nil then\n"
        "\t\treturn nil, nil\n"
        "\tend\n"
        "\treturn ShotMath.GetChest(ShotMath.GetFeet(root.Position)), CameraController:GetAimRay().Direction.Unit\n"
        "end\n"
        "\n"
        "local function meleeCue(cue: string, position: Vector3?)\n"
        "\tpcall(AudioController.Play, AudioController, cue, position, { Volume = MeleeConfig.Sounds.Volume })\n"
        "end\n"
        "\n"
        "--[[\n"
        "\tThe strike, the frame the wind-up ends. A prediction: the server decides the hit and its CombatFeedback is the hit\n"
        "\tmarker. The ink smack in team ink (ProjectileRenderer's pack ink): on the nearest enemy in the cone (body splat +\n"
        "\tglobs, its outline flashes), else on a wall within reach, else a small spray in the air.\n"
        "]]\n"
        "local function strikeMelee()\n"
        "\tlocal chest, aim = meleeAim()\n"
        "\tif chest == nil or aim == nil then\n"
        "\t\treturn\n"
        "\tend\n"
        "\tmelee.Strikes += 1\n"
        "\tlocal color = ownerColor(localOwnerId())\n"
        "\tlocal vfx = MeleeConfig.Vfx\n"
        "\tlocal hits = MeleeMath.pick({ chest :: Vector3 }, { aim :: Vector3 }, collectTargets(), {\n"
        "\t\tRange = MeleeConfig.Range,\n"
        "\t\tHalfAngle = MeleeConfig.HalfAngle,\n"
        "\t\tMaxTargets = MeleeConfig.MaxTargets,\n"
        "\t}, function(from: Vector3, to: Vector3): boolean\n"
        "\t\treturn getQuery():IsBlocked(from, to)\n"
        "\tend)\n"
        "\tlocal hit = hits[1]\n"
        "\tif hit ~= nil then\n"
        "\t\tmelee.Hits += 1\n"
        "\t\tmelee.LastHitId = hit.CombatantId\n"
        "\t\tlocal back = chest - hit.Point\n"
        "\t\tlocal normal = if back.Magnitude > 1e-3 then back.Unit else -aim\n"
        "\t\tpcall(ProjectileRenderer.PlayInkSplat, ProjectileRenderer, hit.Point, normal, color, vfx.SplatSize, true)\n"
        "\t\tpcall(ProjectileRenderer.PlayInkGlobs, ProjectileRenderer, hit.Point, aim, color, vfx.Globs, vfx.GlobScale)\n"
        "\t\tmeleeCue(MeleeConfig.Sounds.HitBody, hit.Point)\n"
        "\t\tpcall(CharacterVisualController.FlashHit, CharacterVisualController, hit.CombatantId)\n"
        "\t\treturn\n"
        "\tend\n"
        "\tmelee.LastHitId = nil\n"
        "\tlocal wall = getQuery():Cast(chest, aim * (MeleeConfig.Range + vfx.WallReach))\n"
        "\tif wall ~= nil then\n"
        "\t\tpcall(ProjectileRenderer.PlayInkSplat, ProjectileRenderer, wall.Position, wall.Normal, color, vfx.SplatSize * 0.8, false)\n"
        "\t\tmeleeCue(MeleeConfig.Sounds.HitWall, wall.Position)\n"
        "\t\treturn\n"
        "\tend\n"
        "\tpcall(ProjectileRenderer.PlayInkGlobs, ProjectileRenderer, chest + aim * MeleeConfig.Range, aim, color, vfx.MissGlobs, vfx.GlobScale)\n"
        "end\n"
        "\n"
        "--[[\n"
        "\tA Melee press (InputController.MeleePressed, WeaponController:TryMelee, the DevBridge): when MeleeMath.gate allows it,\n"
        "\tRequestMelee { Seq, ClientTime, Direction } goes out, an inspect snaps back into the hold, the local puppet plays\n"
        "\t\"Melee\" (both views: MeleeMotion through PuppetAnimator), the body faces the aim, the trigger stays up for\n"
        "\tMotion.HoldsTrigger and the strike lands WindUp later (stepMelee). Returns (started, refusal reason).\n"
        "]]\n"
        "local function tryMelee(): (boolean, string?)\n"
        "\tlocal ok, reason = MeleeMath.gate(meleeSnapshot(weapon))\n"
        "\tif not ok then\n"
        "\t\tmelee.LastRefusal = reason\n"
        "\t\treturn false, reason\n"
        "\tend\n"
        "\tlocal _, aim = meleeAim()\n"
        "\tif aim == nil then\n"
        "\t\tmelee.LastRefusal = \"NoCharacter\"\n"
        "\t\treturn false, \"NoCharacter\"\n"
        "\tend\n"
        "\tlocal time = now()\n"
        "\tmelee.Seq += 1\n"
        "\tmelee.Swings += 1\n"
        "\tmelee.LastStart = time\n"
        "\tmelee.StrikeAt = time + MeleeConfig.WindUp\n"
        "\tmelee.HoldUntil = time + MeleeConfig.Motion.HoldsTrigger\n"
        "\tmelee.LastRefusal = nil\n"
        "\tsend(MESSAGE_MELEE, { Seq = melee.Seq, ClientTime = time, Direction = aim })\n"
        "\tcancelInspect(\"Fire\", true) -- the swing takes the gun out of an inspect at once, like a shot\n"
        "\tlocal id = CharacterController:GetCombatantId()\n"
        "\tif id ~= nil then\n"
        "\t\tpcall(CharacterVisualController.PlayAction, CharacterVisualController, id, \"Melee\" :: any, { Elapsed = 0 })\n"
        "\tend\n"
        "\tMovementController:SetFireFacing(MeleeConfig.Motion.HoldsTrigger)\n"
        "\tmeleeCue(MeleeConfig.Sounds.Swing, nil)\n"
        "\tWeaponController.MeleeChanged:Fire(true)\n"
        "\treturn true, nil\n"
        "end\n"
        "\n"
        "-- Every frame (after the inspect): the strike once the wind-up is over; a splat, squid form or a controls lock on the\n"
        "-- way cancels it (the server checks the same at its strike).\n"
        "local function stepMelee()\n"
        "\tlocal strikeAt = melee.StrikeAt\n"
        "\tif strikeAt == nil then\n"
        "\t\treturn\n"
        "\tend\n"
        "\tif not CharacterController:IsAlive() or not MovementController:CanFire() or InputController:IsControlsLocked() then\n"
        "\t\tmelee.StrikeAt = nil\n"
        "\t\treturn\n"
        "\tend\n"
        "\tif now() >= strikeAt then\n"
        "\t\tmelee.StrikeAt = nil\n"
        "\t\tlocal ok, problem = pcall(strikeMelee)\n"
        "\t\tif not ok then\n"
        "\t\t\tlog:Warn(\"melee strike failed: %s\", tostring(problem))\n"
        "\t\tend\n"
        "\tend\n"
        "end\n"
        "\n"
        "-- DevBridge \"Melee\": the swing state for playtest checks (\"Swing\" presses it first).\n"
        "local function meleeState(): { [string]: any }\n"
        "\tlocal remaining, total = MeleeMath.cooldownLeft(melee.LastStart, now(), MeleeConfig.Cooldown), MeleeConfig.Cooldown\n"
        "\treturn {\n"
        "\t\tEnabled = MeleeConfig.Enabled(),\n"
        "\t\tSeq = melee.Seq,\n"
        "\t\tSwings = melee.Swings,\n"
        "\t\tStrikes = melee.Strikes,\n"
        "\t\tHits = melee.Hits,\n"
        "\t\tLastHitId = melee.LastHitId,\n"
        "\t\tPending = melee.StrikeAt ~= nil,\n"
        "\t\tCooldown = remaining,\n"
        "\t\tCooldownTotal = total,\n"
        "\t\tLastRefusal = melee.LastRefusal,\n"
        "\t\tHasMeleePressed = (InputController :: any).MeleePressed ~= nil,\n"
        "\t}\n"
        "end\n"
        "\n"
        "------------------------------------------------------------------------------------------------\n"
        "-- Wave H (Chat 32): weapon slots and magazines\n"
        "------------------------------------------------------------------------------------------------\n",
    ),
    # 6. the trigger stays up while the gun swings
    (
        "\tlocal down = InputController:IsDown(\"Fire\") and InputController:GetContext() == \"Gameplay\" and TriggerGate.IsOpen(triggerGate)\n",
        "\tlocal down = InputController:IsDown(\"Fire\") and InputController:GetContext() == \"Gameplay\" and TriggerGate.IsOpen(triggerGate)\n"
        "\t\tand now() >= melee.HoldUntil -- (2026-10-14, quick melee) no shot while the gun swings\n",
    ),
    # 7. the per-frame step
    (
        "\tstepInspect(current) -- (2026-10-10, gun inspect) the rules again, the camera push-in, the clicks\n",
        "\tstepInspect(current) -- (2026-10-10, gun inspect) the rules again, the camera push-in, the clicks\n"
        "\tstepMelee() -- (2026-10-14, GameplayNew quick melee) the strike after the wind-up\n",
    ),
    # 8. the DevBridge command
    (
        "\t\tif command == \"Ping\" then\n\t\t\treturn \"pong\"\n",
        "\t\tif command == \"Ping\" then\n\t\t\treturn \"pong\"\n"
        "\t\telseif command == \"Melee\" then\n"
        "\t\t\t-- (2026-10-14, GameplayNew quick melee) \"Swing\" presses Melee (returns Started / Reason too); else the state\n"
        "\t\t\tif a == \"Swing\" then\n"
        "\t\t\t\tlocal started, reason = tryMelee()\n"
        "\t\t\t\tlocal state = meleeState()\n"
        "\t\t\t\tstate.Started = started\n"
        "\t\t\t\tstate.Reason = reason\n"
        "\t\t\t\treturn state\n"
        "\t\t\tend\n"
        "\t\t\treturn meleeState()\n",
    ),
    # 9. the input
    (
        "\tmaid:Add(InputController.ZoomPressed:Connect(function()\n\t\tcancelInspect(\"Zoom\") -- syncZoom zooms this frame as normal\n\tend))\n",
        "\tmaid:Add(InputController.ZoomPressed:Connect(function()\n\t\tcancelInspect(\"Zoom\") -- syncZoom zooms this frame as normal\n\tend))\n"
        "\t-- (2026-10-14, GameplayNew quick melee) F / R3 / MELEE once the input session adds InputController.MeleePressed (the\n"
        "\t-- DevBridge \"Melee\" \"Swing\" presses it until then; F stays the Special's until InputConfig moves it)\n"
        "\tlocal meleePressed = (InputController :: any).MeleePressed\n"
        "\tif meleePressed ~= nil then\n"
        "\t\tmaid:Add(meleePressed:Connect(function()\n"
        "\t\t\ttryMelee()\n"
        "\t\tend))\n"
        "\tend\n",
    ),
    # 10. the public API
    (
        "-- After a grenade thrown from the utility slot: back to the slot it was picked from\n",
        "-- (2026-10-14, GameplayNew quick melee) Swings the gun butt now when the rules allow it (MeleeMath.gate: kid form, alive,\n"
        "-- Gameplay context, no Map / lock / grenade aim / charge, the cooldown over). True = a swing started.\n"
        "function WeaponController:TryMelee(): boolean\n"
        "\tlocal started = tryMelee()\n"
        "\treturn started\n"
        "end\n"
        "\n"
        "-- (2026-10-14, GameplayNew quick melee) Seconds until the next swing may start (0 = ready) and the full cooldown.\n"
        "function WeaponController:GetMeleeCooldown(): (number, number)\n"
        "\treturn MeleeMath.cooldownLeft(melee.LastStart, now(), MeleeConfig.Cooldown), MeleeConfig.Cooldown\n"
        "end\n"
        "\n"
        "-- After a grenade thrown from the utility slot: back to the slot it was picked from\n",
    ),
    # 11. the header
    (
        "\tOwner: Chat 07 (wave H slots / magazines: Chat 32).\n]]\n",
        "\t(2026-10-14, GameplayNew quick melee; reference/gameplay_new_live/melee/CHANGES.md; rules Shared/Weapons/MeleeMath,\n"
        "\tnumbers Shared/Config/MeleeConfig) InputController.MeleePressed (when it exists: F / R3 / touch MELEE) and\n"
        "\t:TryMelee() swing the gun butt: MeleeMath.gate (kid form, alive, Gameplay context, no Map / lock / grenade aim /\n"
        "\tcharge, 0.9 s cooldown) -> RequestMelee { Seq, ClientTime, Direction }, the local puppet's \"Melee\" (first and third\n"
        "\tperson), the body faces the aim, no shot for Motion.HoldsTrigger; WindUp (0.25 s) later the predicted strike plays\n"
        "\tthe team-ink smack (ProjectileRenderer PlayInkSplat / PlayInkGlobs) on the nearest enemy in the cone, a wall or the\n"
        "\tair. The server (WeaponService/Melee) decides the hit; CombatFeedback is the hit marker. Additive API:\n"
        "\tMeleeChanged: Signal<(true)> (every swing start), :TryMelee(): boolean, :GetMeleeCooldown(): (remaining, total).\n"
        "\tDevBridge \"Melee\" (\"Swing\" presses it). Rollback: MeleeConfig's attribute Enabled = false.\n"
        "\tOwner: Chat 07 (wave H slots / magazines: Chat 32).\n]]\n",
    ),
]
