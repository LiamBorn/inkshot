# FPS System template → InkShot (WIP) — 2026-11-03

User request: *"Go within my studio and access the 'Template' game that I just recently created and pull the FPS
system from it and put it within 'InkShot'. 1. Users will be able to switch from 3rd person to 1st person shooting.
2. Make sure all the same animations will work as how it shows for the 1st person. 3. Make sure all the same scripts &
animations will work. 4. When you put the FPS system in the game make sure a user can still go in ink mode."*

## Source

- "Template" = Roblox's official **FPS System** template (place 17823017290, universe 6106388692, creator "Templates",
  copying allowed). Opened in Studio with `roblox-studio:1+launchmode:edit+task:EditPlace+placeId:17823017290+…`.
  Studio can't publish it (not the user's universe), so nothing was saved there. `HttpService.HttpEnabled` was switched
  on in that unsaved copy only to export, then back off.
- All 44 template scripts saved under `source/` (MANIFEST.txt). The view models + sounds + haptics were serialised with
  `SerializationService` → `transfer/FPSTemplate.rbxm` (21 497 B, cks 2558383) → deserialised into WIP.

## What came over

| Template piece | In InkShot |
|---|---|
| `ReplicatedStorage.Blaster.ViewModels` (Blaster = pistol rig, AutoBlaster = rifle rig: Root, blaster parts on Motor6Ds, LeftArm / RightArm, AnimationController, Idle / Equip / Shoot / Reload) | `ReplicatedStorage.FPSViewModels.Blaster` / `.AutoBlaster` (unchanged; the tool tuning copied on as `Template_*` attributes) + `.Sounds` (the AudioPlayers) + `.Haptics` (reference) |
| `ViewModelController` (clone per tool, Idle + Equip on equip, Shoot per shot, Reload stretched to reloadTime, bob, pinned to the camera at Camera+2, hides the tool) | `Client.Controllers.CharacterVisualController.FpsViewModel` (new) — same animations and timings, same bob; driven by InkShot's own weapon events (see below) |
| `bindSoundsToAnimationEvents` ("Sound" / "RandomSound" markers) | same markers → `AudioController:Play("Fps<Rig><Name>")`; 13 new cues in `AudioConfig` on the **Weapons** bus (volume settings apply). Laser "Shoot" sounds off by default (`ShotSounds`) because InkShot's ink shot sounds already play |
| `CameraRecoiler` (aim climb + 1° FOV punch) | ported as an **opt-in** (`CameraRecoil`, off): it would make first person climb while third person doesn't |
| `CameraMode = LockFirstPerson` | the existing CameraView setting: **first person opened to live games** (`CameraConfig.FirstPerson.StudioOnly` true → **false**) + **P key** (`CameraController.ViewToggle`, KeyBinds row "Camera View", rebindable) + **CAMERA VIEW** row in FinalSettings › CONTROLS (3RD PERSON / 1ST PERSON; pads and touch use this row) |

Not ported, because InkShot already has its own and two copies would fight: the Tool blasters, the server `Blaster`
script (validation, `Humanoid:TakeDamage`), laser beams / impacts, `ShotReplication`, the template GUI (ammo, reticle,
hit marker), its touch buttons, its aim assist, its third-person Tool animations (InkShot's 3rd person is procedural),
its haptics, and the template's forced 70° FOV.

## How it plugs in

- The **visible gun is InkShot's own held gun** (its skin): each frame `FpsViewModel:Step` pivots the rig to the camera
  and returns where the held gun's Grip goes = the rig's animated gun `Body` × `CameraConfig.FirstPerson.ViewModel.Grip`;
  CharacterVisualController moves the held gun's parts there with the same `Puppet:PlaceViewGun` + `BulkMoveTo` ViewGun
  used, so muzzle FX and shot trails still leave the visible barrel. The template's blaster meshes are hidden
  (`GunLook = "Weapon"`); `GunLook = "Template"` shows them instead and moves the hidden gun's muzzle onto the template's.
- Rigs: InkPistol → Blaster; InkAK / InkBurstRifle / InkShotgun / InkSniper / InkRPG → AutoBlaster; anything else
  (the grenade, specials) keeps the old ViewGun.
- Events: Shoot ← `CharacterVisualController:PlayAction(localId, "Fire")` (every local round); Reload ← the predicted
  `WeaponController:GetReloadEndsAt()` (required at run time: WeaponController requires CVC at load), speed =
  Reload.Length / remaining reload; Equip ← every draw (entering first person, respawn, leaving squid form, a swap).
- FOV match: the template framed its rigs for 70° vertical; the rig is moved rigidly toward the eye by
  tan(35°)/tan(fov/2) (0.72 at InkShot's 88.5° first-person FOV) so it fills the screen as in the template, zoom FOV kicks
  included.
- InkShot extras kept: aim down sights eases the gun's Grip to `ZoomGrip`; the inspect (V) and melee swing
  (`Kid.InspectView`) turn the whole rig about the gun's centre; the rig backs off walls (ViewGun's WallGap / PullMax).
- Both rigs are built 3 s after boot (`Warm`) so their animations are loaded before the first draw.
- **Ink mode:** squid form / swimming / Super Jumps still force third person (unchanged rule); the rig hides with first
  person and the Equip plays when you pop back out.

## Bug fixed on the way (pre-existing, reachable now that first person is live)

First person → squid form (or a splat) left the held gun **floating** where the first-person view last put it
(`captures/live_05_squid_BUG_floating_gun.jpg`): first person forces the gun shown and `kidMode` stays "Hidden" both
ways, so `setKidVisible` never re-hid it. `Puppet.Step` now hides the gun whenever the kid is hidden and not in first
person (`captures/live_07_squid_fixed_no_gun.jpg`).

## Owner pick reversed (stated, with a switch)

2026-10-11 the user asked for first person to be **Studio-only**. Their 2026-11-03 request ("users will be able to
switch from 3rd person to 1st person shooting") reverses it: `StudioOnly = false`. Rollback: set it back to `true`.

## Owner pick (2026-11-03, after the build)

Asked "keep InkShot's guns in the template arms, or show the template's blasters?" — the user answered **"Keep InkShot
guns"**. `GunLook = "Weapon"` stays the default; the "Template" look remains only as a switch. Don't change it without
asking.

## Switches (attributes on `CharacterVisualController.FpsViewModel`, live; else `CameraConfig.FirstPerson.ViewModel`)

`Enabled` (false = old ViewGun at once) · `GunLook` ("Weapon" | "Template") · `Sounds` · `ShotSounds` · `CameraRecoil`.
Full rollback: `rollback.lua` (part A instant, part B restores every before source by checksum).

## Files (cks = (h*31+byte) mod 2^32)

| Script | before | after |
|---|---|---|
| Client.Controllers.CharacterVisualController | 2108529781 | 3995003463 |
| Client.Controllers.CharacterVisualController.Puppet | 1509519390 | 863189631 |
| Client.Controllers.CharacterVisualController.FpsViewModel | new | 3609236833 |
| Client.Controllers.CameraController | 1114629606 | 2263249657 |
| Client.Controllers.CameraController.ViewToggle | new | 2609149339 |
| Shared.Config.CameraConfig | 4012931970 | 3970313307 |
| Shared.Config.AudioConfig | 3426547459 | 1979823296 |
| Shared.Input.KeyBinds | 1045084884 | 1061161584 |
| Menus.Model.FinalLayout | 1453924470 | 3138698184 |
| Menus.Model.SettingsLayout | 3459608322 | 771460709 |
| Tests.InputCamera.FpsViewModel.spec | new | 2934315812 |
| Tests InputCamera.FirstPerson / KeyBinds, Menus.SettingsFinal / SettingsInkShot / SettingsVisibility, AudioFX.AudioBuses | `before/` | `specs/after/` |
| ReplicatedStorage.FPSViewModels | new (88 instances) | |

Copies: `before/`, `after/`, `specs/before|after|new/`, `build/new/`, `inkshot_live/` (the pull at the start).

## Tests (Edit mode, 2026-11-03)

- InputCamera/FpsViewModel (new) 12 / 0 · Menus 262 / 0 · AudioFX 193 / 0 · Characters 204 / 0 · Visual 93 / 0 ·
  Puppet 65 / 0 · Lobby/LobbyCamera 11 / 0 · Hud/Emote 25 / 0 · CrossPlatform 92 / 0 · Lobby/PreviewInput 12 / 0.
- InputCamera 206 / 1: the one failure is `KeyBindsRuntime › HudKeycaps … _byKey`, already failing on its own on
  2026-11-02 (HudKeycaps internals, not the new row). Full suite not run.

## Live playtests (Studio, bot duels on Starter1v1, bots frozen) — PASSED

P → first person (setting saved) · AK idle / firing / reload (Reload stretched to 1.58 s for the 1.6 s reload) ·
pistol swap → pistol rig + Equip · inspect in first person · aim down sights · Shift → squid (third person, rig gone, no
floating gun) → release → back to first person with the Equip · grenade slot → old ViewGun · P → third person.
Sounds traced in AudioController: FpsBlasterEquip on the swap; ReloadStart → FpsAutoBlasterMagOut (+0.13 s) → MagIn
(+0.81 s) → Charger (+1.18 s) → ReloadEnd. The template animations and sounds loaded in the group game's playtest (no
permission errors). Captures in `captures/`. The Studio test profile was put back on third person.

## Follow-up 2026-11-03: squid mode stays first person

User: *"Make it so that when a player is in Squid mode, it stays in 1st person."* This reverses the 2026-10-10 rule
"squid form, swimming and Super Jumps keep the third person" for squid form only (switch below).

- `CameraConfig.FirstPerson.SquidFirstPerson = true` (false = squid form eases back to third person, the old rule),
  `SquidEyeHeight = 1.7` (dry squid), `SubmergedEyeHeight = 1.0` (swimming / wall swimming), studs above the feet.
- `CameraController.FirstPerson`: `formAllows(profile)` (Kid, and Squid / Submerged with the switch) inside `wanted`;
  `eyeHeight(profile)`; `steps(profile)` (only the kid head-bobs); `stepEye(..., height?)`. The eye drops / rises on the
  existing vertical spring (no snap). Super Jump flights, emotes and the lobby still force third person.
- `CameraController.stepFollow`: passes `FirstPerson.eyeHeight(profile)` and `lastGrounded and FirstPerson.steps(profile)`
  (2 lines, exact-string edit: the lobby-camera session had added `SetRobloxCamera` to this file the same evening).
- `Puppet.Step`: the local squid is hidden from its own first-person camera (`squidMode` Hidden while
  `FirstPersonHidden`, which also removes the swim ghost) and so is the swim mound.
- `CharacterVisualController.onCameraRendered`: no rig / view gun unless the kid form shows (`Animator.KidVisible`): a
  squid holds nothing. Popping out draws the gun (Equip) as before.
- Texts: ViewToggle header; the parked InkShot settings hint ("…from your character's eyes, squid form included. Super
  Jumps always use third person.").
- Specs: FirstPerson.spec (squid allowed, eye heights, no squid head bob, the eye eases down / up, nil height = kid) and a
  FpsViewModel.spec glue test. InputCamera 209 / 1 (the known HudKeycaps failure), Squid 77 / 0, Characters 204 / 0,
  Puppet 65 / 0, Visual 93 / 0, Menus/SettingsInkShot 21 / 0, Lobby/LobbyCamera 15 / 0, Hud/Emote 25 / 0.
- Live playtest (bot duel): dry squid → FP, eye 1.70, no gun / arms, own squid not drawn
  (`captures/squid_fp_01_dry_squid.jpg`); swimming in own ink (state 5) → FP, eye easing to 1.0
  (`squid_fp_02_swimming_in_ink.jpg`); wall swimming (state 6) up a painted wall → FP (`squid_fp_03_after_wall_swim.jpg`,
  taken after popping over the top); back to the kid → FP, Equip, eye 3.45 (`squid_fp_04_back_to_kid.jpg`). No errors.

| Script | before (squid) | after |
|---|---|---|
| CameraController | 1290726921 (incl. the lobby-camera session's edits) | 4253655712 |
| CameraController.FirstPerson | 53843231 | 2092957540 |
| CameraController.ViewToggle | 2609149339 | 3645362077 |
| CharacterVisualController | 3995003463 | 229162843 |
| CharacterVisualController.Puppet | 863189631 | 108973978 |
| Shared.Config.CameraConfig | 3970313307 | 3877472130 |
| Menus.Model.InkShotLayout | 2830638159 | 2702791779 |
| Tests InputCamera.FirstPerson.spec / FpsViewModel.spec | 2740673538 / 2934315812 | 3636718414 / 685871086 |

Copies: `squid_fp/live/` (before, where new), `squid_fp/after/`, `squid_fp/specs/`.

## Follow-up 2026-11-05: faster first person (RIVALS feel)

User: *"Fix the FPS Camera Movement. First Person is nice but its a bit slow like the camera and all that by default
like the movement feels slow, speed it up a little to match 'Rivals' on roblox."*

No official RIVALS numbers exist online (third-party guides disagree); the evidence used is the RIVALS reference clip
the user gave on 2026-10-20 (`reference/fp_rework/analysis/REF.md`: ~80° vertical FOV, no camera bob / roll) and
InkShot's own numbers: look 0.12° per mouse pixel at SENSITIVITY 1.00 (Roblox's stock camera is ~3x that), first person
at 120° horizontal (half the on-screen turn speed of third person), kid run 24 studs/s.

| Change | Was | Now | Where |
|---|---|---|---|
| First-person look speed (every device, SENSITIVITY still multiplies, eased with the FP blend, Follow mode only) | x1 | **x1.5** | `CameraConfig.FirstPerson.LookScale`, `FirstPerson.lookScale(blend)`, CameraController sets `lookScales.FirstPerson` |
| First-person FOV (at the default 82 setting) | +38 → 120° h / 88.5° v | **+30 → 112° h / 80° v** (the RIVALS clip) | `CameraConfig.FirstPerson.FovExtra` |
| Roll into turns / into strafes | 5° / 3° | **0° / 1.5°** | `FirstPerson.LeanTurn` / `LeanStrafe` |
| Kid run speed (both views: the same for everyone) | 24 studs/s, accel 280 | **26.4 (+10%), accel 308** (same time to top speed) | `PlayerConfig.Movement.Run` |
| Run cadence | stride 7.6 studs at run speed | stride scales with run speed (8.36), same ~3.2 steps/s | `CharacterVisualConfig.Gait.MaxCycleLength` |

Net effect in first person: the view turns 1.5x as far per mouse move and, with the narrower view, the screen moves
~1.75x as fast as before (about 0.9x third person's on-screen speed, was 0.5x); the world streams past ~28% faster
when running. Derived from the run speed automatically: anti-cheat caps (KidGround / air / sustained), the slide burst
(42.24 studs/s at peak), the air target, bots, gait. Not changed: firing / zoom move speeds (their own numbers, e.g. AK
18.4), squid swim 47.2, jumps, the head bob, the template rig. Owner picks reversed (stated): FovExtra 38 and the 5° /
3° leans were the user's 2026-10-10 tuning from their own reference video. Rollback = the old numbers in each comment.

Specs: Contracts.spec pins 26.4; MovementCore.spec's "0 → 24", "22.7 studs in a second" and "huge dt = 4.8" now read
the run speed; MovementValidator.spec's glide test uses (run x SpeedTolerance + SpeedSlack + 3) instead of a flat 40
(the kid window is 40.32 now, was 37.2); FirstPerson.spec + a LookScale / ~80° / no-turn-roll test. Results:
Movement 182 / 0, Core 249 / 0, InputCamera/FirstPerson 18 / 0, Squid 77 / 0, Characters 204 / 0, Weapons 563 / 0,
Bots 118 / 0, Lobby 958 / 0; known failures only (KeyBindsRuntime HudKeycaps; Maps TestingMap's 23 geometry errors).
Live (bot duel, 2026-11-06 00:31 UTC): first person 79.7° vertical, look scale 1.5, kid run measured 26.40 studs/s
(`captures/fp_speed_01_running.jpg`), no errors. Seen in that session but not from this change: 8 sniper shots I did not
fire (someone clicking in the front Studio window) and one "Medium Weapon.Muzzle" note (origin 11 studs from the chest,
scored Clean) at the round-2 respawn.

| Script | before | after |
|---|---|---|
| CameraController | 4253655712 | 2464363955 |
| CameraController.FirstPerson | 2092957540 | 2033502062 |
| Shared.Config.CameraConfig | 3877472130 | 507134064 |
| Shared.Config.PlayerConfig | 3524989753 | 966581699 |
| Shared.Config.CharacterVisualConfig | 2845741382 | 4217832474 |
| Shared.Config.SlideConfig (comment only) | — | 2580649021 |
| Tests Core.Contracts / Movement.MovementCore / Movement.MovementValidator / InputCamera.FirstPerson | 257739989 / 830940178 / 2244835304 / 3636718414 | 2405543746 / 2627852965 / 1403967436 / 2669611823 |

## Owed

- Not published: live players get it after the place is published.
- Squid first person: a tall painted wall mid-climb (only the start and the top were seen), on a phone, and how the
  low swim view feels to play (eye heights are one config line each).
- Seen only in the Edit preview, not live: Burst Rifle, Shotgun, Sniper, RPG in the arms (`captures/edit_06_*`); melee
  (F) in first person; a phone / tablet screen; a gamepad.
- A second player's view (first person is local only: others see the normal third-person puppet).

## Follow-up 2026-11-05: the gun points at the crosshair (hip and scoped)

User, with a first-person screenshot of the charging Ink Sniper whose barrel pointed off to the left: *"Now turn the
gun to face the same position as the middle of the curser. Make sure its totally aligned with the curser when its
scoped & when not scoped."*

**Cause (measured live, bot duel):** the arms rigs face exactly ahead: the Body is at its rest pose relative to the
Root during Idle, 0° yaw and 0° pitch. But every arsenal gun's mesh sits yawed `ShotVfxConfig.MuzzleShot.GunYaw` (16°)
inside its model, the same yaw the 10-11 muzzle-shot work measured. So the held gun's barrel pointed exactly 16° left
of the view:
- at the hip, the tip was at camera (0.279, -0.811, -3.859);
- scoped (RMB), the grip was centred at ZoomGrip, but the barrel still pointed 16° left and its tip sat 0.48 studs
  left of centre.

**Change (FpsViewModel + CameraConfig; switch `CameraConfig.FirstPerson.ViewModel.AimAtCrosshair = true`, or the
module attribute `AimAtCrosshair`; false = the 11-03 hold):**
- `FpsViewModel.aimTurn(weaponId, gripRest)` turns the held gun on its own Grip, so it stays in the hand, by the
  shortest rotation that lays its barrel along the rig's line. That line runs square to the view. A line parallel to
  the view projects through the screen centre, so on screen the barrel points at the crosshair at any distance, and
  the charge laser (tip → hit point) runs exactly along it.
  - It applies to the guns with measured tips (`MuzzleShot.Tips`): AK, Burst Rifle, Shotgun, Sniper, RPG, Pistol.
  - Skins keep `WeaponModelId`, so they are covered too.
  - GunLook "Template" is not affected.
- `FpsViewModel.barrelSide` and `adsPosition(gripRest, side)`: when scoped, the barrel line (0.19–0.29 studs right of
  the grip once turned) is centred under the crosshair instead of the grip. ZoomGrip's height and depth are unchanged.
- At the hip, the grip and arms stay where they were. The gun's front swings ~0.74 studs right, so it sits at the
  bottom right pointing into the crosshair.

**Measured (Edit simulation with the real rigs, then live):**

| Check | Result |
|---|---|
| Edit simulation, all six guns | barrel 0.0000° off the view at the hip and scoped; scoped tip x = 0.000 |
| Live: Sniper, hip | 0.000° over 46 frames; its line misses the crosshair by 0.00 px |
| Live: Sniper, scoped | the same, from the zoom press on |
| Live: Pistol (Blaster rig), hip and scoped | 0.000° / 0.00 px; scoped tip x = 0.000 |
| Live: Sniper charging at the hip | the laser leaves the tip (0.000 studs), runs 0.00° off the barrel's line on screen, and ends on the screen centre (732, 320) |

Frames during the duel's round-end and loading camera were left out: the camera isn't first person there.

Captures:
- before: `captures/aim_01_before_hip.jpg`, `aim_02_before_scoped.jpg`;
- after: `aim_03_after_hip.jpg`, `aim_04_after_scoped.jpg`, `aim_05_after_hip_charging.jpg`.

**Specs:**
- InputCamera/FpsViewModel 15 / 0, with 2 new tests:
  - pure: aimTurn / barrelSide / adsPosition on both rigs, with the 11-03 hold measured at 16°;
  - a real rig: hip and sights for all six guns, plus the attribute switch.
- InputCamera 216 / 1 (the known HudKeycaps failure), Characters 204 / 0, Puppet 65 / 0, Visual 93 / 0, AudioFX 198 / 0.

| Script | before | after |
|---|---|---|
| CharacterVisualController.FpsViewModel | 3609236833 (25002 B) | 3597034409 (28139 B) |
| Shared.Config.CameraConfig | 507134064 (25764 B) | 3633125829 (26236 B) |
| Tests InputCamera["FpsViewModel.spec"] | 685871086 (15703 B) | 3604597542 (20032 B) |

All edits were exact-string edits. The spec was edited with `UpdateSourceAsync` plus plain-find anchors.

**Not checked:**
- the AK, Burst Rifle, Shotgun and RPG live: covered by the real-rig spec and the Edit simulation;
- a phone or gamepad: same code;
- how the scoped height feels: ZoomGrip.Y is the 11-03 value; the scope sits just under the crosshair.
