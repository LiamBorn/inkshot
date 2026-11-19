# INKWAVE gun inspect: plan

Status: **build in progress (2026-10-10).** The user said "start on the plan" without picking options, so every recommended option of §11 applies. Four parallel streams are building it: see [WORKPLAN.md](WORKPLAN.md) and [CHANGES.md](CHANGES.md). The plan was written 2026-10-10 for the WIP place (116196356143708).

Sources:
- **Your screen recording** `Screen Recording 2026-10-10 at 6.21.46 PM.mov`: 4.27 s, 2922×1836, about 32 fps.
  - The file disappeared from the Desktop at about 6:31 PM while I was reading it.
  - The frames pulled before that are in `frames/`: one every 0.1 s for the whole clip (`sheet_*.jpg`), gun close-ups (`phases_1.2-2.9s.jpg`) and full-size frames at 0–4 s.
- **A read-only copy of all 1161 WIP scripts**, pulled 2026-10-10 into `code/mirror/`. Every `file:line` below points into that copy.
- **An Edit-mode render** of your match HUD with the Inspect row moved under Settings (`frames/mock_hud_inspect_row.jpg`, full screen in `frames/mock_hud_full.jpg`). It was made on a temporary copy of the HUD that wasn't saved with the place, and the copy was deleted right after.

---

## 1. In short

- **Press V in a match.** On a gamepad it's **D-pad down**; on a phone or tablet it's an **INSPECT** button under the SETTINGS gear.
  - Your character lifts the gun and shows one side, flips it over, slowly turns it to show the other side, then swings it back into the normal hold.
  - It takes **3.0 s**, timed from your video: show, fast flip, slow turn, quick return.
- **The camera moves in** about halfway over your shoulder while you inspect (decision I1), so the gun is big on screen as in the video. Then it drifts back.
- **You keep playing.** Walking, jumping, looking around and taking hits don't stop it.
  - Anything that needs the gun stops it at once: fire, zoom, reload, switching guns, grenade, special, squid form, dodge roll, Super Jump, the map, a menu, getting splatted.
  - The press that stops it still works on that same frame: the shot fires, and the gun is already back in your hands.
- **The button.** Your HUD shows **"Inspect [V]"** right under **"Settings [K]"**.
  - The row is already in your HUD template from the Figma import. The code hides it today.
  - On a gamepad its key cap shows the D-pad glyph.
- **Other players see it** (decision I2). The game's existing weapon-action request carries it, plus one value on your player record. There's no new remote and no security test changes.
- **No Roblox animation assets.** Your characters don't use Roblox AnimationTracks: every body part is posed by code each frame. So the "animation" is a short list of keyframes in code, like the lobby showroom's inspect. Nothing needs the Animation Editor or an upload.
- **Built in 4 steps.** Step 1 ends with pictures of the motion from the real match camera, for you to approve before any controls are wired.

---

## 2. The reference, measured

The clip starts in the middle of an inspect: the lift happened before the recording began. Times are from the start of the clip.

![gun close-ups, 1.2–2.9 s](frames/phases_1.2-2.9s.jpg)

| Time | What the gun does | Length |
|---|---|---|
| before 0.0 s | lifts into the first pose (not in the clip) | — |
| 0.0–1.5 s | **First side.** The gun is up high and to the left, barrel at about 10 o'clock, rolled so its right side faces the camera. The support forearm props it from below. Almost still: only a slow drift. | ≥ 1.5 s |
| 1.5–1.6 s | **Flip.** One fast move: the gun drops to the lower left and rolls over. | ≈ 0.1 s |
| 1.6–2.5 s | **Second side.** The barrel goes from about 9:30 up to 10:30, with both gloved hands on the gun. A slow turn shows the left side and the top. | ≈ 0.9 s |
| 2.5–2.8 s | **Return.** One swing right and up into the normal hold, settled by 2.8 s. | ≈ 0.3 s |
| from 2.8 s | normal play | |

Also seen:
- The player keeps moving and aiming the whole time: the enemy slides across the view and the crosshair stays.
- Nothing on the HUD changes while inspecting.
- The HUD's right column reads Emote B / Settings K / Slide C / Inspect V (`frames/ref_hud_controls.png`). Yours already has the same four rows in your own style, with white key caps.

---

## 3. The animation

### 3.1 From first person to INKWAVE's third person

The reference moves a first-person gun model in front of the camera. INKWAVE shows your whole character from behind:
- The match camera sits **18 studs behind** a point 7.4 studs above your feet, looking where you aim (CameraConfig.lua:18-44, FollowRig.lua:340).
- From there, your head and right shoulder hide a gun held at chest height. The in-match capture `reference/spawn_in/captures/in_match.jpg` shows only a sliver of the gun.

So the match inspect does two things at once:
1. **The character lifts the gun higher** than the showroom does: to about head height and a little out to the right. It turns the gun so the sides face back toward the camera.
2. **The camera moves in** (§4), so the gun fills more of the screen, the way the reference's first-person gun does.

### 3.2 What's reused and what's new

- **How characters move today.** Everything is posed in code, with no Roblox animations:
  - AvatarKid anchors every body part and removes the Animator (AvatarKid.lua:119, 152-153).
  - PuppetAnimator → KidPoser → AvatarRig work out the pose. One `BulkMoveTo` moves every part each frame (CharacterVisualController.lua:841-1008).
  - The gun follows the right hand (Puppet.lua:1046-1070).
- **Reused from the lobby showroom** (built 2026-10-08):
  - its 3 s procedural inspect with the same beats: lift, show the right side, flip, show the left side, roll back, settle (Showroom.Motion.lua:85-93);
  - its keyframe sampler (smoothstep between keys, a blend to fade a cancelled motion out);
  - its gun-turning code: CharacterVisualController `refreshGunPose` / `applyGunPose` (:777-839) turns every part of the held gun about the gun's own centre.
- **New.** That code only runs on the showroom's display character today. In a match, your character and everyone else's are "live" characters. They need three hooks (§8):
  - a timed inspect pose in PuppetAnimator;
  - the gun turn in the live part of the frame loop;
  - a way to start it: your key press, or another player's record value.

### 3.3 Timeline and starting keys

| | Showroom inspect (today) | Match inspect (planned) |
|---|---|---|
| Length | 3.0 s | 3.0 s |
| Lift | 0–0.36 s | 0–0.30 s |
| First side | 0.36–1.14 s, gentle sway | 0.30–1.50 s, slow drift (the reference holds it ≥ 1.5 s) |
| Flip | 1.14–1.56 s (0.42 s) | 1.50–1.65 s (0.15 s, the reference's snap) |
| Second side | 1.56–2.34 s | 1.65–2.55 s, slow turn |
| Return | 2.34–3.0 s, rolls round and settles | 2.55–2.90 s quick swing, 2.90–3.0 s settle |
| Body | the whole character turns 66° left, because it faces a camera in front | no whole-body turn: your legs must keep matching your movement. The chest twists about 15° through the aim pose (KidPoser.lua:243-264 gives the chest 55 % of the aim yaw). |
| Gun lift | 0.10–0.15 studs | about 0.35–0.45 studs and pitched up, so it clears your shoulder in the match camera |

**Starting keys.** They use the showroom's format and get tuned by eye in step 1 (§9):
- **Weight** is how much the inspect takes over your arm and head pose.
- **AimPitch / AimYaw** are in radians: + is up / left of your body.
- **Gun P / Y / R** are the gun's pitch / yaw / roll in degrees, about the gun's centre.
- **Lift** is in studs.
- Values in between are eased with smoothstep, exactly as in Showroom.Motion.

| Time | Beat | Weight | AimPitch | AimYaw | Gun P / Y / R | Lift (x, y, z) |
|---|---|---|---|---|---|---|
| 0.00 s | rest | 0 | 0 | 0 | 0 / 0 / 0 | 0 |
| 0.30 s | up, first side | 1 | 0.55 | 0.45 | 10 / 25 / −80 | (0, 0.35, 0.1) |
| 1.50 s | end of the drift | 1 | 0.60 | 0.40 | 15 / 30 / −70 | (0, 0.40, 0.1) |
| 1.65 s | flipped, second side | 1 | 0.50 | 0.50 | 5 / 20 / −260 | (0, 0.30, 0.1) |
| 2.55 s | end of the slow turn | 1 | 0.65 | 0.40 | 20 / 35 / −275 | (0, 0.45, 0.1) |
| 2.90 s | back in the hold | 0.15 | 0.05 | 0.05 | 0 / 0 / −355 | 0 |
| 3.00 s | rest | 0 | 0 | 0 | 0 / 0 / −360 (= 0) | 0 |

- The roll from −80° to −260° between 1.50 and 1.65 s is the reference's flip: half a turn in 0.15 s. The roll from −275° to −360° is the return rolling back round.
- The guns sit yawed 16° inside their models (Showroom.Character.lua:16-18), so "roll" turns about the grip, not exactly about the barrel. The preview in step 1 is where that gets corrected by eye.

### 3.4 Every gun

- **One motion for all six guns** (decision I5).
  - Each gun turns about its own centre: the showroom's `refreshGunPose` measures each model's box.
  - So the AK (2.7 studs long), burst rifle (2.5), shotgun (2.5), sniper (3.4), RPG (3.3) and pistol (1.9) all turn about their middle.
  - The long sniper and RPG may need a little more lift. That's a per-gun number in the config, not a new motion.
- **The grenade can't be inspected.** The grenade slot holds no gun, because WeaponController equips nothing for it (WeaponController.lua:843-849).
- **Squid form hides the gun completely** (Puppet.lua:575-584, 934-946), so there's nothing to inspect there either.

---

## 4. Camera (decision I1)

**Recommended: A, shoulder push-in.** It uses the camera's existing keyed modifiers, the same ones zoom uses, so the camera code doesn't change:
- When the inspect starts:
  - `CameraController:SetBoomModifier("Inspect", -9)` takes the camera from 18 to about 9 studs;
  - `SetFovKick("Inspect", -3)` narrows the view slightly (CameraController.lua:811-829).
- At the start of the return (2.55 s), or on a cancel, both are cleared with `nil`.
- The camera's own smoothing does the easing:
  - in: quick, about 0.3–0.5 s;
  - out: about 1 s, the same feel as letting go of zoom today (CameraConfig.lua:18-34: `WantSmoothing` 6, `OutOmega` 3.6).
- Below 11.2 studs the camera already slides over your right shoulder on its own (FollowRig.lua:348-361). At 9 studs that's about 0.5 studs to the right.
- Your aim doesn't move. If you fire to cancel, the shot goes where the crosshair is.
- The −9 and −3 are starting values. They get tuned in the step 2 playtest: closer makes the gun bigger but shows less of the fight.

**Other options:**
- **B, front swing.** The camera orbits round to your character's front-right for the whole inspect, like a Fortnite emote.
  - It shows your face and the gun best.
  - But you can't see the fight for 3 s, and it needs a scripted camera rig: `SetMode("Scripted")`, then back to Follow with its 0.6 s blend, like the showroom (Showroom.lua:328).
- **C, no camera change.** The cheapest. The gun shows only while it's lifted above your shoulder.

---

## 5. The button and the controls

### 5.1 The HUD row under Settings (keyboard and gamepad)

![mock: Inspect under Settings](frames/mock_hud_inspect_row.jpg)

**What's there today** (checked in Studio, Edit mode):
- `StarterGui.UI.GameplayHUDScreen.Screen.Controls` holds four rows from the Figma import: `EmoteKey` (B), `SettingsKey` (K), `SlideKey` (C) and `InspectKey` (V).
  - The rows are 60 design px apart.
  - There is no UIListLayout: every row has its own authored position.
- `GameplayScreen.new` hides Emote, Slide and Inspect (GameplayScreen.lua:1253-1259, "Hints the game does not have yet"). So only "Settings K" shows, at about y 525 of 1080.

**Changes:**
- **Template.** `InspectKey` moves up into the Slide slot: Position Y 0.898 → 0.633 of Controls.
  - A `PrevPosition` attribute keeps the old value, as earlier template-only moves did.
  - At 1080p: Settings covers y 502–547 and Inspect y 561–606. The gun plate starts at y 657, so there's about a 50 px gap.
  - The template's old Y (0.898) would have put the key cap on the plate's top edge.
- **GameplayScreen.lua:**
  - drop `"Controls.InspectKey"` from the hidden list (1254);
  - add `{ "Controls.InspectKey", "Inspect" }` to the key-cap pairs in `_stepDevice` (2622-2628), so the cap reads V, or the D-pad glyph on a gamepad;
  - add the row to the `Inspect()` debug hints (2882-2890).
- **Feedback.** The key cap bumps when an inspect starts: ×1.1 and back in 0.19 s, the same `Ui.bump` the top bar uses. Nothing else on the HUD changes, as in the video.
- **Already handled.** The Controls column hides on touch and while the map is open (`_showParts`, GameplayScreen.lua:2712-2713). Emote and Slide stay hidden.
- **Not clickable.** In a match the mouse is locked to the centre (InputController.lua:334). Like Settings, the row is a key hint, as in the reference.

### 5.2 The touch button under the SETTINGS gear

On touch, the HUD hides the key rows, so phones and tablets get a real **INSPECT** button next to the existing SETTINGS gear. That gear is the touch way into settings (TouchConfig.lua:150-162; placed in TouchLayout.lua:176-184):
- **Landscape:** INSPECT sits right under SETTINGS, same column, same 14 px gap, same 112 design px size.
- **Portrait:** INSPECT sits beside SETTINGS, mirroring SETTINGS' own rule. Below it would run into the centre banners of a small portrait phone (375×667 with the top inset).
- **With the map card showing** (beside the card): INSPECT follows SETTINGS in the same way.
- **What it is.** A GuiButton built like SETTINGS (TouchView.lua:241-256) with a magnifier icon or "INSPECT" text.
  - A tap calls `InputController:SetVirtualAction("Inspect", true)` and then `false`, so touch goes through the same rules as V.
  - It's hidden while the map is open and while you're splatted, like SETTINGS.
- **Why not a round button by FIRE:** that cluster is full. The kill-feed zone starts about 5 px above RELOAD and ZOOM (TouchConfig.lua:88-90). An 8th round button also breaks count checks in three touch specs.

### 5.3 Keys

- A new InputConfig action, **`Inspect`** (a "Press" action):
  - keyboard **V**: it's unbound in matches. The showroom's V ("View") only runs in the lobby's Menu context.
  - gamepad **D-pad down**: it belongs to SuperJump4, which only exists while the map is held.
- Inspect is switched off in the Map context, so the two never clash. InputBindings checks exactly this when it loads (InputBindings.lua:75-103).
- **F stays the special.** The showroom's F inspect is lobby-only.
- Glyphs already know V and D-pad down. Only the touch label is new.

---

## 6. Rules: when it starts and what stops it

**It starts only if all of these hold** (checked on the press, in WeaponController):
- a match is live and controls aren't locked: you're in the Gameplay input context and `IsControlsLocked()` is false, which rules out Loading, Intro, Ended and Results;
- the map isn't held;
- you're alive, in kid form and able to fire. `MovementController:CanFire()` rules out squid form, emerging, the special lock, a Super Jump and a dodge roll;
- a gun is in your hand: not the grenade slot, and the gun has a model;
- you're not firing, charging the sniper, zoomed, switching guns, reloading, or holding a grenade.

**Pressing V again** restarts it from the beginning (decision I4), at most once every 0.5 s.

**It stops early when:**

| Cause | Gun back in the hold | Notes |
|---|---|---|
| Fire, zoom (RMB / L3 / ZOOM) | same frame (snap) | the shot or zoom happens as normal, and the muzzle is already in place |
| Reload (R, or a click on an empty magazine) | 0.12 s blend | the reload starts as normal |
| Switch gun (1/2/3, wheel, LB/RB, a HUD tap) | 0.12 s | the new gun draws as normal |
| Grenade (G / B), special (F / Q / Y) | 0.12 s | |
| Squid (Shift / L2), dodge roll, Super Jump | handled by the existing "can't fire" reset (PuppetAnimator.lua:484-488) | |
| Map (M), settings or any menu | 0.12 s | |
| Splatted, match ends, respawn | instant | |

**It does not stop for:** moving, jumping, landing, looking around, taking damage (the flinch plays on top), or walking in enemy ink.

Two details:
- **The idle magazine top-up waits.** It starts by itself 0.6 s after you stop shooting with a part-used magazine (WeaponController.lua:1001-1016). Without a change it would cancel an inspect you started right after shooting. It now waits until the inspect is over.
- **You face where you look while inspecting,** the same way you do while firing (`MovementController:SetFireFacing`, :951-956). That way the gun is always shown toward your camera, even while you run sideways. To be confirmed in step 2 that it doesn't fight the movement's own facing.

---

## 7. What other players see (decision I2)

**Recommended: A, everyone sees it, with no new remote.**
- **Your client** sends the weapon-action request the game already has (`RequestWeaponAction`, the one zoom uses) with Action **`BeginInspect`** or **`EndInspect`**.
  - Those are two new allowed values (WeaponService.lua:221), handled in a branch next to zoom's (:1262-1274).
  - The request is queued the way zoom's is (`_queueZoomAction`, drained in WeaponController.lua:1107-1109).
- **The server** checks it:
  - the request: the gun is equipped, plus the request's sequence number and time;
  - your state: you're alive and able to fire, and controls aren't locked;
  - the gun: you're not reloading or zoomed;
  - the rate: at most one start every 0.5 s.
- **If the checks pass, the server writes `InspectEndsAt`** (server time) on your combatant record.
  - It's a new key in `Keys.CombatantAttributes`, next to `ReloadEndsAt` (Keys.lua:47), written the way `publishArsenal` writes the reload values (WeaponService.lua:593-608).
  - It's cleared on EndInspect, a shot, a reload, a gun switch, BeginZoom, or death.
- **Every other player's game** sees `InspectEndsAt` in `CharacterVisualController.onAttribute` (:502-531). It plays the same motion on your character from the right point in time, so someone who joins mid-inspect sees the rest of it.
  - Your shot, a state change (squid, death) or a throw or special pose ends it on their screen straight away, even before the server's clear arrives.
- **Cost:** two attribute writes per inspect. The per-client network budget is 10 KB/s (BudgetLive.spec:23), and this doesn't register.
- **Security:** it stays inside the existing pipeline, which already checks, rate-limits and sequences every request. NoClientDamage, RemoteFuzz and the UIKit Contracts counts are unaffected.
- **Far-away characters** are posed less often to save performance (LOD, Puppet.lua:1142-1168). Their inspect looks a little choppier, like their other moves.

**B, only you see it.** No server change at all. Everything else in the plan stays the same.

**Bots** could inspect while idle later, through the same server path: a port like their `SubmitReload` (BotService.lua:476-515). That's not in this plan.

---

## 8. How it's built

| Where | Change |
|---|---|
| `ReplicatedStorage.Shared.Characters.InspectMotion` (new, pure) | The keys of §3.3 with the showroom's sampler and blend (`sample(u)`, `blend`, durations), plus the per-gun lift numbers. The showroom keeps its own `Showroom.Motion`, which is already verified; moving it onto this module later is optional. |
| `ReplicatedStorage.Shared.Config.InspectConfig` (new) | Duration 3.0 s; camera −9 boom, −3 FOV; restart spacing 0.5 s; cancel blend 0.12 s; per-gun lift; sound ids (I6). |
| `ReplicatedStorage.Shared.Characters.PuppetAnimator` | New actions **"Inspect"** `{ StartedAt }` and **"InspectEnd"** `{ Snap }`:<br>• a timed `_inspectT`, like `_leapT` / `_slamT` (:805-818);<br>• its own hold flag, so it never touches the zoom/charge aim hold `_aimHeld`, which WeaponController owns (:500-504);<br>• while it runs, it blends the arm and head pose toward the motion's and outputs the gun turn (`Kid.InspectGun`);<br>• "Fire", "ThrowWindup", "Dodge", "SpecialLeap" and the can't-fire reset (:484-488) end it. |
| `CharacterVisualController` | Live characters get the showroom's gun turn:<br>• in the live loop (:878-896), note the bulk-move count before `puppet:Step` and run `applyGunPose` over that range after it, while `Kid.InspectGun` isn't identity;<br>• skip it in the hidden context, and clean up on unbind (:581-600);<br>• `onAttribute` handles `InspectEndsAt` for other players (I2);<br>• new `SetInspect(id, startedAt?)` for your own character. |
| `WeaponController` + new pure `WeaponController.InspectGate` (modelled on `TriggerGate`) | The rules of §6:<br>• `InputController.InspectPressed` → can it start? → `CharacterVisualController:SetInspect` + the camera modifiers (in `applyPresentation`, :679-743) + queue BeginInspect;<br>• re-check every frame in `update()` after `TriggerGate.Step` (:1120);<br>• cancel on FirePressed, ZoomPressed, ReloadPressed / `startReload`, `selectSlot` / SlotChanged, SubWeaponPressed, SpecialPressed, `MovementController.FormChanged`, MapPressed and death;<br>• the idle top-up waits;<br>• a new `InspectChanged` signal for the HUD;<br>• DevBridge "Inspect": start, cancel, state, and "hold at time t" for captures. |
| `InputConfig`, `InputController`, `Shared.Input.Glyphs` | • The Inspect action (V, D-pad down) and `ContextRules.Inspect`: true in Gameplay; false in Map, Menu and Disabled.<br>• The `InspectPressed` signal and its branch in `onAction`. Today an unknown Press action is dropped without a word (InputController.lua:158-165).<br>• The touch label. |
| `TouchConfig`, `MobileController` (`TouchView`, `TouchLayout`), `StageMapScreen` | The INSPECT button after SETTINGS (§5.2), its overlap audit, and the map column's right edge (`touchColumnRight`, StageMapScreen.lua:141-148). |
| `StarterGui.UI.GameplayHUDScreen` (template), `MatchHud.Screens.GameplayScreen`, `MatchHud` | The row under Settings, its key cap, and the bump on `InspectChanged`. |
| `CameraController` | No change: the keyed `SetBoomModifier` / `SetFovKick` already exist. |
| `WeaponService`, `Shared.Types.Keys`, `Shared.Types.Combat` (server, only for I2 = A) | BeginInspect / EndInspect in the action list (:221) and a branch beside zoom; `InspectEndsAt` written and cleared; the new key; two new `WeaponActionKind` values (Combat.lua:53-61). |

**Code safety.** The code lives in Studio, with no git, and InkSync/Rojo may overwrite Studio-only edits. So every changed script gets:
- a before copy and checksums under `code/`;
- a push with the usual checksum check;
- an entry in `CHANGES.md`, written as the build goes.

---

## 9. Build order

1. **The motion, previewed** (no gameplay change).
   - Build InspectMotion and the PuppetAnimator / CharacterVisualController hooks, started only by a DevBridge call.
   - Make an Edit-mode preview: your avatar holding each gun, seen from the exact match camera (18 studs, and pushed in to 9).
   - Capture it at 0.3 / 1.0 / 1.55 / 2.0 / 2.7 s, plus a contact sheet laid out like the reference's.
   - *Done when* the gun reads clearly from the match camera for all six guns and **you approve the look**.
2. **Your inspect in a match** (only you see it).
   - Add the V / D-pad / touch input, the rules and cancels of §6, the camera push-in, the HUD row and the touch button.
   - *Done when* these all work:
     - In a DEV TURF WAR vs bots, V plays the full 3 s.
     - Every cancel in §6 works.
     - The row sits under Settings at 1080p, 16:9 and ultrawide.
     - The touch button fits on phone (landscape and portrait) and tablet layouts.
3. **Other players see it** (I2 = A).
   - Add the server action, `InspectEndsAt` and playback on other players' screens.
   - *Done when* a 2-player Studio test (Test → Clients and Servers) shows player 1's inspect on player 2's screen, cancels included, and the InspectLive spec passes.
4. **Polish and wrap-up.**
   - Per-gun lift numbers (I5) and sounds (I6).
   - The full test suite, `CHANGES.md` and the memory note.

---

## 10. Tests and checks

**New specs:**
- `Characters/InspectMotion.spec`:
  - the keys land at their times;
  - the flip turns at least 170° within 0.15 s;
  - the end pose is exactly the hold;
  - the blend and the durations are right.
- `Weapons/InspectGate.spec`: every start rule and every cancel cause of §6. It's pure, like `TriggerGate.spec`.
- `Characters/PuppetAnimator.spec` (additions):
  - the inspect raises the arm without touching the zoom/charge aim hold;
  - Fire, the can't-fire states and InspectEnd end it.
- `Weapons/Integration/InspectLive.spec` (Play mode, modelled on `ZoomLive`, :201-229):
  - BeginInspect writes `InspectEndsAt`;
  - it's refused while reloading, zoomed or dead, and within 0.5 s of the last start;
  - a shot, a reload, a switch or EndInspect clears it.

**Specs to update:**
- `InputCamera/InputProcessor.spec`: the exact action list at :248-269 gets "Inspect".
- `CrossPlatform/Coverage.spec`: touch reachability through a new list of HUD-button actions. The round-button count stays 7 (:96-104).
- `CrossPlatform/TouchLayout.spec`:
  - INSPECT after SETTINGS on all 21 test screens, with no zone overlaps;
  - SETTINGS keeps its exact place (:253-277).
- `SuperJump/Map/MapHint.spec`: the column's right edge includes INSPECT.
- `Hud/HudScreens.spec`:
  - the InspectKey hint reads "V" on keyboard and is hidden on touch;
  - the points-feed overlap list gets the new row (:1136-1212).
- `Hud/HudText.spec`: Inspect shows V on keyboard, the D-pad glyph on gamepad, and "" on touch.

**Must keep passing untouched:**
- `CrossPlatform/Glyphs`;
- `InputCamera/ZoomInput` (no ToggleOn on Inspect);
- `Hud/HudPolish` (the Controls frame, the key-cap column, the kill feed ending above Settings);
- `Damage/NoClientDamage`, `QA/RemoteFuzz`, `UIKit/Contracts`.

**Live checks:**
- A DEV TURF WAR vs bots with V sent as a key press.
- Play-mode screen captures lag 5–8 s, so the DevBridge "hold at time t" is what makes the pictures reliable.
- The full suite runs in `task.spawn` with its result stored in an attribute.
- Match playtests write XP to the Studio test profile only.

---

## 11. Decisions for you

| # | Question | Options | Recommended |
|---|---|---|---|
| I1 | The camera while inspecting | **A** push in over the shoulder · **B** swing round to the front (you can't see the fight) · **C** no change | **A** |
| I2 | Who sees your inspect | **A** everyone (no new remote) · **B** only you | **A** |
| I3 | Controls | V · D-pad down · INSPECT under the SETTINGS gear on touch. Want different ones? | as listed |
| I4 | Pressing V during an inspect | **A** restarts it (as in CS2 / Valorant) · **B** stops it | **A** |
| I5 | Different guns | **A** one motion for all; long guns lift a little more · **B** a flourish per gun (pistol spin, RPG on the shoulder; more work) | **A** |
| I6 | Sound | **A** soft handling clicks at the flip and at the end, using existing weapon sounds, heard only by you · **B** silent | **A** |
| I7 | Where | **A** matches only · **B** also in the lobby. The showroom keeps its own F inspect either way. | **A** |

---

## 12. Risks and notes

- **Live characters are untested ground.** The showroom proved the gun turn on a display character that stands still, not on a live one that moves. Step 1 checks it on a live character, including LOD, the hidden context and the shared bulk-move list.
- **The view from behind.** Your body hides much of the gun from behind. The camera push-in and the higher lift are what make it read. If that isn't enough, I1-B (front swing) is the fallback.
- **The roll axis.** Guns sit yawed 16° in their models, so "roll" turns about the grip. The step 1 preview is where it gets corrected.
- **Never delays a shot.** The inspect doesn't eat any input. Fire and zoom snap the gun back on the same frame.
- **The missing start.** The video starts after the lift. If you want the lift matched too, send a recording that starts before you press V.
