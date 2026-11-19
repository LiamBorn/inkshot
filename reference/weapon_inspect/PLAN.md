# Weapon inspect in matches: animation, HUD pill and rules plan

2026-11-10 · plan, and **BUILT the same day** in the WIP Studio place (you: "Build with recommended picks"). Not
published. All 20 ★ picks are in. Every test passes and the server part passed on a running server. **Watched on
screen on 2026-11-11** in two playtests you played in yourself ("Everything works"); the results are in
`build/lead/CHANGES.md` under "On-screen check". Records: `build/lead/CHANGES.md`
(the inspect), `build/hud/CHANGES.md` (the `V Inspect` pill, the L key), `build/settings/CHANGES.md` (the LOBBY button
in Settings, which asks first as D2 says). Switches: `InspectConfig` attribute `Style = "Classic"`, `FpsViewModel`
attribute `ArmLook = "Grey"`, `KeyBar` attribute `LastPill = "Lobby"`, `SettingsScreen` attribute
`LobbyButton = false`. **Third person (2026-11-11, you: "build the Weapon Inspect for players that are in 3rd person
also"):** built in WIP, tests pass, seen live in two playtests on 2026-11-12 (three faults found by looking and fixed: the
camera, the gun's height, walls behind the player); record `build/third/CHANGES.md`, switch `InspectConfig`
attribute `ThirdShow = false`. The text below is the plan as you approved it; "today" in it means before the build.

**Plan page (private):** https://claude.ai/artifact/MP9exwZ5ErW7mYKpQrpmcE

**You asked for:** (1) the players' characters animated so they turn the gun through all its angles, like your reference
picture; (2) the "Lobby" button in the match HUD replaced by Inspect on **V**; (3) smooth, clean motion that impresses
players; plus anything you missed and my recommendations.

**Your reference:** `source/reference_1.webp` (2000 × 1125, a first-person inspect frame from another game).

**Videos** (`videos/`, 1920 × 1080 at 30 fps, no sound; rendered from `preview/` on the real Tidewater map with the
game's own gun meshes, the live arm rig's sizes, your GameplayShowcase HUD from Figma and your new Blender models):

| Video | What it shows |
|---|---|
| `inspect_tour.mp4` (26 s) | Press V with the Ink AK at real speed, the same inspect at half speed with each beat named and a "what others see" inset, then the same inspect on your new cyan SMG |
| `inspect_guns.mp4` (39 s) | All six guns in the game today: Ink AK, Burst Rifle, Shotgun (pump rack), Sniper, RPG, Pistol (finger spin) |
| `inspect_new_models.mp4` (41 s) | Your six new Blender models (SMG, Shotgun, Sniper, Launcher, Minigun, Grenade Launcher) on the same presets |
| `today_vs_new.mp4` (19.5 s) | Today's inspect rebuilt from the live code, the plan with the same grey arms, the plan with gloves, and a turn-speed graph |
| `inspect_rules.mp4` (22 s) | What ends it: fire, reload, zoom; and that moving and jumping don't |
| `inspect_hold.mp4` (25 s) | Hold V to stay on a side, tap V again to start over, and the optional "turn it yourself" |
| `inspect_others.mp4` (17 s) | Third person: what other players, the death cam and spectators see |
| `hud_pill.mp4` (28.5 s) | The key row: Lobby pill out, Inspect pill in, hover, click, lit while it plays, the refusal shake, gamepad and touch |

Every number in this plan is the value the videos use.

---

## 0. What is in the game today (read from the WIP place on 2026-11-10)

You already have an inspect. It was built on 10-10 / 10-11, before the first-person arms existed, and three things have
changed around it since:

| | Today |
|---|---|
| The key | **V** already starts an inspect in a match (also a D-pad down tap and a touch INSPECT button). It is in the Controls page as "Inspect: Show off the gun in your hand." |
| The HUD | No hint for it anywhere. The row that showed it went away in the HUD redesigns, so players don't know the key exists. |
| The motion | 3.0 s: left side, a quick flip, right side, back. |
| The arms | Since 11-03 first person has the template's two arm blocks. The inspect turns **the whole rig as one rigid piece**: the gun and both arms are one block, the arms never move on the gun. A 4-stud arm swings across the screen (see `today_vs_new.mp4`, and your own capture `reference/fps_template/captures/live_09_fp_pistol_inspect.jpg`). |
| The rig | `ReplicatedStorage.FPSViewModels`: `AutoBlaster` (every rifle, sniper, RPG) and `Blaster` (pistol). Each arm is one plain grey block, 0.6 × 0.6 × 4.0 studs, jointed at its front end. No elbow, no hand, no fingers. |
| Others | Other players see a third-person version (right arm raised, gun turned in the hand; the hands don't hold the gun during it). |
| Lobby pill | `L Lobby` is the fourth pill of the key row. **One press of L leaves the match** (no "Leave?" step any more); in rotation rounds it is refused for 5 s after you were hit. On a gamepad the pill folds away and on touch the row is hidden, so pad and touch players cannot leave a match while alive at all. |

So the plan is not a new feature from zero. It is: a much better animation on the rig you have, the missing HUD
hint, and the rules that make it feel finished.

## 1. What your reference picture shows

| In the picture | Measured | In the plan |
|---|---|---|
| The gun's **left side** faces the eye, top slightly toward you | barrel runs up-left at about 20° | Beat B1 / B2: yaw 74 → 82°, tip −22 → −30°, tilt 10 → 20° |
| The gun fills the frame | about 69 % of the screen width | 55–62 % (the Ink AK is 2.7 studs; held 1.5–1.7 studs from the eye) |
| It sits left of and below the centre | centre near (37 %, 60 %) of the frame | centre at (−0.10, −0.18) studs: just left of and below the crosshair |
| Both hands are on it and they have moved from the firing grip | the right hand is turned over the receiver | the hands leave the rig's hold and go to their own points (M5) |
| The HUD stays up | map, score, ammo all visible | the HUD stays exactly as it is; only the key row changes |

A still picture has no timing. The pace comes from your own 10-10 request ("make the animation look smoother") and
the limits your motion specs already check: no dead stop, no speed jump.

## 2. Your earlier picks this plan keeps

- **10-10:** V starts it (D-pad down, touch INSPECT). A start is checked by the server, at most every 0.5 s. A shot is
  never delayed by an inspect.
- **10-10 "make the animation look smoother":** one smooth curve per channel through the keys (it never overshoots a
  key), no dead stops, eased cancels. Kept: the same curve and the same spec limits, with better numbers (§5).
- **10-11 "inspect in 1st person as well" and "fix the inspect so it looks more natural":** left side → turned round →
  right side, no full spin of a rifle. Kept as the spine of the new sequence.
- **11-03:** InkShot's own guns in the template arms. Kept: the same rig and arms; they only gain a solver.
- **11-05:** at the hip the barrel points into the crosshair. Untouched: the inspect starts and ends in exactly that hold.
- **11-06:** matches are first person only. The plan is designed for first person; third person is for the others.
- **11-07 / 11-09:** the key row is pills at today's sizes, with your hover (H7) and press splat (H8).
- **11-04 splat rules:** a button's splat sits at the left end, only on a press, in the button's own colour. The Inspect
  pill uses exactly that.
- **11-08:** everyone is R6 by default. Third person aims one-piece arms.
- **10-12:** Reduce Motion is ignored game-wide. The inspect plays in full.
- **10-30:** sounds come with the SFX plan. The inspect uses today's two clicks until its own cues exist (E1).
- **11-03 "Not now" on a touch LOBBY button:** this plan adds no Lobby button to the touch HUD.

**One reversal, at your request (2026-11-10):** the 10-11 "Lobby [L]" HUD button leaves the match HUD. Switch:
`KeyBar` attribute `LastPill` ("Inspect" / "Lobby").

## 3. How it will look

### First person: the Showcase inspect

Press V. The gun comes up from the hip and the character shows it from every side, then brings it back:

| Beat | Time (Rifle) | What you see |
|---|---|---|
| B1 Lift to the left side | 0.00 – 0.55 s | The gun rises to the middle. Its left side turns to you, barrel up-left (your picture). The hands slide from the rig's hold onto the grip and under the handguard. |
| B2 A slow look | 0.55 – 1.45 s | It drifts 8° and comes 0.16 studs closer. It never stands still. |
| B3 The top | 1.45 – 1.95 s | The wrist rolls the top toward you: sights and tank from above. The left hand lets go. |
| B4 Turn round to the right side | 1.95 – 2.60 s | Pushed out to arm's length, turned with the barrel pointing away, and brought back with the right side to you, barrel up-right. Nothing swings past your face. |
| B5 A slow look | 2.60 – 3.40 s | The left hand comes back, cradling under the receiver. |
| B6 The underside | 3.40 – 3.90 s | Rolled over: grip, magazine, the underside. The left hand lets go again so it never covers the view. |
| B7 Back to the hip | 3.90 – 4.80 s | A 0.9 s return, a 1.2° settle, the left hand lands on the handguard. |

Four presets cover every gun:

| Preset | Guns today | New models | Length | What is different |
|---|---|---|---|---|
| **Rifle** | Ink AK, Ink Burst Rifle, Ink Shotgun | SMG, Shotgun | 4.8 s | The Shotgun's left hand racks the pump once on the right side |
| **Long** | Ink Sniper | Sniper | 5.0 s | Held 0.45 studs further out so the whole barrel stays in the frame |
| **Heavy** | Ink RPG | Launcher, Minigun, Grenade Launcher | 5.4 s | Slower and lower, smaller angles: it reads as weight |
| **Pistol** | Ink Pistol | (your pistol) | 4.2 s | One hand. Left side, right side, then **a finger spin** round the trigger guard (one turn, 0.62 s) and a catch |

### The arms: the one thing that makes it look like a person

Today the arms are welded to the gun. The plan adds an **arm solver**: the front end of each arm stays on its hand
point on the gun, and the arm then points back at a fixed shoulder below the screen (right arm to the lower right,
left arm to the lower left). When the gun turns, the arms swing like forearms instead of sweeping across the view.
At the hip nothing changes: the arms sit exactly where the rig puts them today.

The left hand has its own little story: on the handguard → off → under the receiver → off → back on the handguard.
A hand that lets go and comes back is what reads as "someone is holding this".

### Third person: what everyone else sees

The same clock drives the character. The gun comes up in front of the chest and turns through the same sides on the
same beats; each one-piece R6 arm is aimed at its hand point; the head tips down 16° to look. This is what other
players, the death cam and spectators see.

### The HUD

The fourth pill of the key row changes from `L Lobby` to `V Inspect`. Same pill, same width (143 px), so the other
three don't move. It uses your hover and your press splat, and it stays lit (white rim, white word) while the inspect
plays. Nothing else in the HUD changes.

## 4. What it touches in the game

✅ already live · 🆕 small client work · 🔧 a new piece

| Part | Where it lives today | Status |
|---|---|---|
| V / D-pad down tap / touch INSPECT | `InputConfig` action `Inspect` (Gameplay context only); `KeyBinds` row "Inspect" (rebindable) | ✅ |
| Start and refuse rules, cancels | `WeaponController.InspectGate` (client), `WeaponService.InspectRules` (server), actions `BeginInspect` / `EndInspect` through the existing `RequestWeaponAction` | ✅ + 🆕 length per preset, hold, restart on a tap, a hit ends it |
| The motion | `Shared.Characters.InspectMotion` (third-person `Keys`, first-person `ViewKeys`, monotone cubic) | 🆕 the four presets of §5 replace the two key tables; same curve, same public functions |
| Turning the first-person rig | `CharacterVisualController.FpsViewModel.Step` (`Inspect`, `Center`): one rigid turn of the rig | 🔧 **arm solver**: writes `RightArmJoint.Transform` and `LeftArmJoint.Transform` after the turn. No script writes those joints today. |
| Hand points per gun | Grip exists on every `WeaponModels` gun; the box centre comes from `Puppet:GetGunCenter` | 🆕 `InspectConfig.Guns[id] = { Preset, Support, Under }` (your new models already export `SupportGrip`) |
| Third person | `KidPoser`, `PuppetAnimator`, `AvatarRig.reachArm` (R6: aims the one-piece arm), `applyInspectGun` | 🆕 an inspect anchor in front of the chest, both arms reached by the left-hand channel, head tip |
| Other players | record attribute `InspectEndsAt`, read by remote puppets | ✅ + 🆕 `InspectHoldAt` for hold V |
| Camera | `SetFovKick("Inspect", −3)`, eased 0.45 s in / 0.4 s out | 🆕 −4 and a 16 % edge darkening |
| The pill row | `MatchHud.Screens.GameplayHUDNew.Trythis`: the hints table (`SettingsBtn`, `BoardBtn`, `GrenadeBtn`, `LobbyBtn`), `pillRow` widths, hover H7, press splat H8; template `GameplayHUDScreen.Screen.KeyBar` | 🆕 fourth hint becomes `InspectBtn` / `Inspect`; the click action `Inspect` already exists in `MatchHud`; `HudKeycaps` has a stale `Controls.InspectKey` path to point at the new pill |
| Lit while inspecting | `WeaponController.InspectChanged`, `MatchHud._hookInspect`, `GameplayScreen.SetInspecting` | ✅ signal exists · 🆕 the pill reads it |
| Lobby | `MatchHud._hookLobbyKey`, `PressLobby`, `Models.LobbyLeave`, server `LeaveRules` (5 s combat lock); the death screen LOBBY (L / pad Y) and the results LOBBY | ✅ kept · 🆕 per decision D2 |
| Touch | `TouchView.InspectButton` ("INSPECT", 112 px, under SETTINGS) | ✅ |
| Sounds | two clicks today (`WeaponSwitch`, `ReloadEnd` at 35 %) | ✅ now · 🆕 five cues with the SFX plan |

## 5. Motion: every number

**The pace rule.** A rifle never turns faster than **275° per second** (today's flip peaks at 766°/s). It never stands
still: the slowest moment of any preset is 4.5 on the game's own stillness measure (the spec's limit is 3). Hands
move in 0.3 s or less. A cancel takes 0.10 s or 0.16 s.

Measured at 240 samples a second (`tools/measure.mjs`):

| Preset | Length | Peak turn speed | Slowest moment (limit > 3) | Biggest speed change per 60 fps frame (limit < 200) | Total turn |
|---|---|---|---|---|---|
| Rifle | 4.8 s | 275°/s | 7.4 | 37°/s | 470° |
| Long | 5.0 s | 247°/s | 5.9 | 30°/s | 455° |
| Heavy | 5.4 s | 228°/s | 4.5 | 27°/s | 427° |
| Pistol | 4.2 s | 767°/s (the spin) | 7.6 | 162°/s | 727° |
| *today* | 3.0 s | 766°/s (the flip) | | | |

### M1. The keys (Rifle preset)

The gun's box **centre** is placed in camera space (studs; x right, y up, −z away from the eye) and turned by four
angles: **yaw** (0 = barrel ahead, +90 = barrel left with the left side to you, −90 = barrel right), **pitch**
(barrel up), **tip** (a turn in the screen plane, applied last) and **tilt** (a roll about the barrel). Each channel
follows the same monotone cubic as today's `InspectMotion`.

| t (s) | Beat | Centre x, y, z | Yaw | Pitch | Tip | Tilt | Left hand |
|---|---|---|---|---|---|---|---|
| 0.00 | hip | the hip hold | 0 | 0 | 0 | 0 | on the handguard |
| 0.55 | Left side | −0.16, −0.24, −1.68 | 74 | 0 | −22 | 10 | on |
| 1.45 | Left look | −0.10, −0.18, −1.52 | 82 | 0 | −30 | 20 | on |
| 1.95 | Top | 0.04, −0.32, −1.50 | 60 | 0 | −14 | 58 | off, at (−0.95, −1.05, −1.75) |
| 2.28 | Turn round | 0.10, −0.36, −2.15 | −8 | 6 | 4 | 22 | off |
| 2.60 | Right side | 0.24, −0.24, −1.66 | −76 | 0 | 24 | −10 | coming back (under the receiver) |
| 3.40 | Right look | 0.18, −0.18, −1.50 | −84 | 0 | 31 | −20 | on, under the receiver |
| 3.90 | Underside | 0.14, −0.16, −1.56 | −74 | 0 | 22 | 52 | off, at (−0.75, −1.0, −1.7) |
| 4.25 | Return | 0.40, −0.52, −1.95 | −28 | 4 | 8 | 16 | coming back (handguard) |
| 4.80 | hip | the hip hold | 0 | 0 | 0 | 0 | on the handguard |

Positions are for the live 80° vertical first-person view. The build scales the depth with the field of view the way
`FpsViewModel.fovScale` already does for the hip.

### M2 – M4. Long, Heavy, Pistol

Same story and channels; the full key tables are data in `preview/weapons/inspect.js` (`LONG`, `HEAVY`, `PISTOL`).

| | Long | Heavy | Pistol |
|---|---|---|---|
| Length | 5.0 s | 5.4 s | 4.2 s |
| Beats | 0.60 / 1.55 / 2.05 / 2.40 / 2.75 / 3.55 / 4.05 / 4.40 | 0.70 / 1.70 / 2.30 / 2.68 / 3.05 / 3.90 / 4.40 / 4.75 | left 0.50 / 1.25, right 1.80 / 2.45, spin 2.60 → 3.22, return 3.60 |
| Held at | 1.94 – 2.13 studs out; 2.75 at the turn | 1.90 – 2.09 studs out; 2.70 at the turn | 1.52 – 1.66 studs out |
| Yaw / tip / tilt at the looks | ±80–82° / 25–26° / 20° | ±78–80° / 21° / 16° | ±80–82° / 32–33° / 22° |
| Top and underside roll | 56° and 50° | 50° and 44° | none |
| Its own beat | | | Finger spin: one full turn in the screen plane about the trigger guard, 0 → 60 → 180 → 300 → 360° at 2.60 / 2.74 / 2.91 / 3.08 / 3.22 s. The hand slips 0.3 studs under the grip while it turns, and the grip lands back in it. |

### M5. The arm solver

| | Value |
|---|---|
| Shoulders (camera space, studs) | right (1.35, −2.75, 2.1) · left (−1.05, −2.7, 1.7) |
| Rest (the rig's own hold, in the gun's Grip frame) | rifle rig: right (0.5, 0.15, 0.05), left (−0.5, 0.15, −1.65) · pistol rig: right (0.5, 0.11, −0.2), left (−0.5, 0.11, −0.2) |
| Inspect hand points (Grip frame) | right: the grip, (0, −0.36, 0.14) · left "support": 0.34 under the gun's SupportGrip · left "under": under the receiver, 0.3 below the body |
| Engage | the hands move from rest to their inspect points over the first 0.3 s and back over the last 0.3 s (smoothstep) |
| Arm direction | from the hand point toward the shoulder; at weight 0 it is the rig's own direction (straight back) |
| Arm roll | 35 % follows the gun's up, the rest stays level |
| Left hand off the gun | glides between its gun point and the free spot of the key (camera space) by the key's 0..1 value |

### M6 – M13. The rest

| # | Moment | What moves | Numbers |
|---|---|---|---|
| M6 | Life | A drift that is always on, so the gun never stops dead on a key | ±1.6° tip, ±2.2° tilt, ±1.2° yaw at three paces (2.6 / 1.9 / 2.2 rad/s); in and out over 0.5 s |
| M7 | Settle | The gun lands in the hip hold | a 0.03 stud dip and a 1.2° nod over the last 0.34 s |
| M8 | Camera | A small push-in | field of view −4 (about 3.2° vertical); eases in over 0.45 s, out over 0.4 s from the Return beat; released at once on a cancel. Edge darkening 16 % rides the same ease (E2) |
| M9 | Third person | Gun in front of the chest, arms aimed, head down | gun centre at (0.12, 1.42, −1.62) in the torso frame + 45 % of the first-person travel; head −16°; in over 0.35 s, out over 0.4 s |
| M10 | Cancels | The gun goes back to the hip | **0.10 s**: fire, charge, zoom (the shot is not delayed) · **0.16 s**: reload, a gun swap, the grenade, a special, ink form, a slide, the map, **a hit** · at once: splatted, respawn, controls locked (as today) |
| M11 | Hold V | The clock eases to a stop | stops in 0.15 s after V has been down 0.22 s; a sway of ±3.2° yaw, ±4.5° tilt, ±1.6° tip carries on; resumes in 0.15 s; 8 s at most |
| M12 | Tap V again | It starts over | glides from the pose on screen in 0.28 s; at most every 0.5 s (today's rule) |
| M13 | Shotgun pump | The left hand racks once | 0.5 s on the right side, 0.24 studs back and forward |

### The pill (H1 – H5)

| # | Moment | What moves | Numbers |
|---|---|---|---|
| H1 | The row | `V Inspect` is the fourth pill | 143 × 31 px, right edge at x 1883, y 1029 – 1060: the Lobby pill's exact box. Key letter 47 px, word 20.6 px (the row's own sizes) |
| H2 | Hover and press | Your H7 and H8, unchanged | rim 55 % toward white on hover; press: 0.94 in 0.05 s, 1.08, back by 0.33 s; the splat pops in 0.16 s at the left end in the pill's colour, dries from 0.51 s, gone at 0.76 s. The splat also plays when the **V key** starts it |
| H3 | Lit while it plays | Rim and word go white | in over 0.12 s, out over the last 0.2 s |
| H4 | Can't right now | The pill shakes | 0.3 s, 3 px, 26 Hz with the white flash (the row's own refusal), **no sound** |
| H5 | Key cap | The letter sinks while V is down | 2 px, as the other caps do |

### Effects

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | Sounds | lift, two turns, the roll, the hand landing; the pistol's spin | Five cues to add with the SFX plan: `InspectLift`, `InspectFlip`, `InspectRoll`, `InspectGrab`, `InspectSpin`. Until then: today's `WeaponSwitch` at the turn and `ReloadEnd` at the settle, at 35 % |
| E2 | Edge darkening | the screen edges, 16 %, while the gun is up | one full-screen picture in the HUD gui, on the camera ease |

**Left out on purpose:** background blur (enemies must stay readable), camera shake, slow motion, ink effects on the
gun, a full spin of a rifle (your 10-11 pick), any new HUD part besides the pill.

## 6. Rules and devices

**When V works.** As today: not while splatted, with controls locked, with the map or a menu open, in ink form, while
firing, charging, zoomed, swapping, reloading or throwing, and not for the grenade or a special (they have no gun in
the hand). At most one start every 0.5 s.

**What ends it** is M10. Moving, strafing and jumping do **not** end it: the gun keeps 40 % of its walk bob.

**Devices**

| Device | Start | Hold to keep looking | The hint |
|---|---|---|---|
| Keyboard + mouse | **V**, or a click on the pill | hold V | `V Inspect` pill; follows a rebind |
| Gamepad | **tap D-pad down** (a 0.3 s hold is still the emote wheel) | not on pad: a hold is the emote | The row gains a third pill, `▼ Inspect`, after `MENU Settings` and `B Grenade` (the Lobby pill used to fold away on a pad) |
| Touch (phone, tablet) | the **INSPECT** button under SETTINGS (already in the layout) | hold the button | the key row stays hidden on touch, as today |

**Leaving a match after the Lobby pill is gone** (decision D2, ★ shown):

| Way out | Today | With the plan ★ |
|---|---|---|
| L while alive | leaves in one press (PC only) | does nothing while you are alive |
| The key row | `L Lobby` pill (PC only) | gone |
| Settings (K / MENU / the touch gear) | no leave control | **a LOBBY button** in the Settings footer: asks "Leave the match?", same 5 s combat lock. Works on PC, pad and touch |
| Death screen LOBBY (L, pad Y, tap) | yes | unchanged |
| Results LOBBY | yes | unchanged |

## 7. Building it (when you say go)

Switches first, so every step can be turned back: `InspectConfig.Style` ("Showcase" / "Classic" = today's 3.0 s),
`ViewModel.ArmSolver`, `ViewModel.ArmLook` ("Glove" / "Grey"), `KeyBar` `LastPill` ("Inspect" / "Lobby").

1. **Checks first (read-only).** The rig tracks' priorities; that a joint `Transform` written in the camera's render
   step is what gets drawn (the Animator writes later in the frame); each gun's Support and Under points measured on
   the real `WeaponModels` (the preview's come from the 10-13 mesh export).
2. **The data.** `InspectConfig` gains `Presets`, `Guns`, `Hold`, `Returns`; `InspectMotion` samples the §5 tables with
   the same curve and adds the left-hand channel. The smoothness specs keep their limits.
3. **The arm solver** in `FpsViewModel` (after the rig is placed). The first-person spec gains an inspect case.
4. **Rules.** `InspectGate`: length per preset, hold, restart on a tap, a hit ends it, the 0.10 s return.
   Server `InspectRules`: length per preset, `HoldInspect` / `ResumeInspect` as two more kinds of the existing weapon
   action (no new remote), an 8 s hold cap, `InspectHoldAt` published beside `InspectEndsAt`.
5. **Third person.** `KidPoser` inspect anchor, both arms reached, head tip; remote puppets read the hold.
6. **The HUD.** Template: `LobbyBtn` becomes `InspectBtn` (the FinalV4 template is parked as the rollback). `Trythis`
   hint table, the lit state, the silent refusal shake, the pad pill. Lobby as decided in D2.
7. **Sounds** (E1): today's two clicks now; the five cues when the SFX plan's sounds are made.
8. **Specs.** New: presets, solver, hold, pill. Updated: the 16 specs that name the Lobby pill, the four-hint row
   or the inspect's timing
   (`Hud/WeaponsFrameSettings`, `FinalHud`, `GameplayHUDNew`, `GameplayShowcase`, `HudCues`, `StripFeed`, `HudText`,
   `LobbyLeave`, `DeathLeave`, `MatchEnd/MatchServerLobbyKey`, `InputCamera/KeyBinds*`, `Menus/FinalRows`,
   `Hud/HudScreens`, `Weapons/InspectGate`, `Characters/InspectMotion`).
9. **Playtests.** PC, pad, phone layout; a published two-player test for what others see (Studio's two-player test is
   not the live game); your Player with Reduce Motion on; then `CHANGES.md` and `rollback.lua`.

About 18 scripts, one template change and 16 specs. No profile data, no new remote, no purchases.

## 8. Decisions (★ = recommended; the videos show the ★ choices)

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| D1 | What does V do? | **A set sequence that shows every side** (the Showcase). It always looks good and it is the same for everyone watching | Only free turning (D7) |
| D2 | Where does leaving go once the Lobby pill is gone? | **A LOBBY button in Settings** (asks first, same combat lock, works on pad and touch too), and **L no longer leaves while you are alive**. Without the pill, a one-press leave key nobody can see is a trap | B: keep L working with no hint · C: nothing new: leave from the death screen or results only |
| D3 | Length | **4.8 s rifles, 5.0 s sniper, 5.4 s heavy, 4.2 s pistol** | A 3.6 s cut without the top and underside · today's 3.0 s |
| D4 | Sides shown | **Left, top, right, underside** ("all different angles") | Left and right only |
| D5 | Hold V to keep looking | **Yes, up to 8 s.** It is how a player really looks at a skin | No |
| D6 | V again while it plays | **A tap starts it over** (today's rule, 0.5 s apart) | Ends it · nothing |
| D7 | Turn it yourself: mouse turns the gun while V is held | **Not now.** Your aim is frozen while you turn, and pad and touch need their own answer. Shown in `inspect_hold.mp4` so you can judge | Add it (±60°) |
| D8 | Taking a hit ends it | **Yes**, in 0.16 s | No (today) |
| D9 | Moving and jumping | **Don't end it** (today) | End it |
| D10 | Pistol finger spin | **Yes** | Two sides only |
| D11 | Shotgun pump rack | **Yes.** On today's model only the hand moves; your new shotgun can slide a real pump if it comes in as its own part | No |
| D12 | The arms' look | **Gloves:** the avatar's skin tone, a dark glove block, a team-ink cuff. This changes the arms in all of first person, not only the inspect | Today's grey blocks (the solver works the same) · full avatar arms with the shirt, later |
| D13 | What others see | **The matching third-person motion** | Today's 3.0 s third-person motion · nothing |
| D14 | Camera | **Field of view −4 and 16 % edge darkening** | Today's −3 only · add background blur |
| D15 | The pill while it plays | **Lit** (white rim and word) | No change |
| D16 | A refused press | **A 0.3 s shake, no sound** | Nothing · shake with the error sound |
| D17 | Gamepad | **Show `▼ Inspect`** | Keep it folded |
| D18 | Sounds | **Today's two clicks now, five own cues with the SFX plan** | Wait for the cues |
| D19 | While controls are locked (round intro) | **Keep refusing** (today) | Let players inspect while they wait |
| D20 | New models | **Each new gun ships with `Grip` and `SupportGrip` and names its preset.** SMG and Shotgun = Rifle, Sniper = Long, Launcher / Minigun / Grenade Launcher = Heavy | Tune a preset per gun |

### What you didn't ask for that I put in

1. **A way to leave** once the pill is gone (D2). Without it, PC players lose their only way out while alive.
2. **Hold V** (D5): the difference between a flourish and actually being able to look at a skin.
3. **The arm solver** (§3): without it, a longer inspect would just be a longer rigid swing.
4. **What others see** (D13), so the two views match and the death cam shows it.
5. **A hit ends it** (D8) and the 0.10 s return, so inspecting never costs a fight.
6. **Gamepad and touch** (§6): the hint on a pad; the touch button is already there.
7. **Your new models** (D20): they are where an inspect pays off most, and they only need two points each.

### Ideas I left out (say the word)

- A glint that sweeps the gun on Legendary skins (your card shine, on the gun).
- A small tag while inspecting: weapon name, skin, rarity.
- Splats counted per weapon, shown on that tag.
- A loading-screen tip: "Press V to inspect your weapon".

## 9. Files

| Path | What |
|---|---|
| `PLAN.md` | this plan |
| `source/reference_1.webp` | your reference picture |
| `preview/weapons/inspect.js` | **the motion data**: the four presets, the curve, the life drift |
| `preview/weapons/index.js` | hip hold from the live rig numbers, the arm solver, today's inspect rebuilt from `ViewKeys`, the rules, the third-person pose, the new-model loader |
| `preview/weapons/arms.js` | the arm blocks (grey / glove) |
| `preview/weapons/assets/new/` | copies of your Blender exports (FBX + 4 maps) |
| `preview/hud/index.js` | the HUD plate and the pill row |
| `preview/art/` | your GameplayShowcase frame from Figma (`hud_plate.png`, `hud_crosshair.png`, pills, `hud_layout.json`) |
| `preview/scenes/scenes.js` | the eight videos |
| `preview/engine/` | the first-person preview engine (from the 10-20 first-person plan), with the real Tidewater |
| `tools/record3d.mjs`, `tools/render3d.sh`, `tools/measure.mjs`, `tools/grid.py` | recorder, renderer, the smoothness numbers, contact sheets |
| `videos/` | the videos and posters |
| `page/` | the plan page (published in two batches: a publish holds at most 64 MB) |

**Recorder ports:** 9369 (videos) and 9370 (stills).

**Where the facts came from:** the WIP place on 2026-11-10, read only (`FpsViewModel`, `InspectMotion`,
`InspectConfig`, `InspectGate`, `InspectRules`, `Trythis`, `MatchHud`, `KeyBinds`, `TouchView`, the `KeyBar` template,
`FPSViewModels`). The Figma file was read only too; the temporary export frames were deleted.
