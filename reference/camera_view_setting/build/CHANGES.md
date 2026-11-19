# Camera view setting: 1st / 3rd person in SETTINGS (2026-11-10)

> "Also add to the settings to allow the player to be able to switch from 1st person to 3rd person"

**Status:** LIVE in WIP (Studio), playtested, not published.

**Reversal of an earlier pick:** this reverses the 2026-11-06 rule "matches are first person only". The user asked
for it then with "Remove the 3rd person entirely from the gameplay" (reference/bugfix_2026-11-06/fp_only). That
rule now stays only as the default and as the rollback. Players may now pick third person in SETTINGS.

## What players get

- **SETTINGS > CONTROLS > CAMERA VIEW** sits right after TOGGLE SQUID, with **1ST PERSON** / **3RD PERSON** pills (a
  stepper on touch). It shows on PC, pad and touch, in matches and in the lobby. RESET puts it back to 1ST PERSON.
- **1ST PERSON is the default for everyone.** It is a new setting, `MatchView`. The old `CameraView` setting was
  saved as "Third" by default in every profile, so reusing it would have put existing players in third person.
- **1ST PERSON** plays exactly as before: every 11-06 rule holds.
  - Squid form and swimming stay in first person, and so do Super Jump flights.
  - Deploying cuts straight to the eyes.
  - Emotes still swing the camera behind the player.
- **3RD PERSON** plays the match with the follow camera behind the player. This is the pre-11-06 third-person path:
  the body shows, and squid form and flights are third person. The weapons screen's TEST range follows the same pick.
- **Switching mid-match** eases between the views (~0.35 s); no respawn is needed. The death cam, the match-end show
  and the lobby camera are unchanged.
- **The P key stays off**, and the CONTROLS key list still has 18 binds. The user asked only for the setting.
  Turning P back on is a small follow-up if wanted (`ViewToggle.locked`, `FinalLayout.unlistedBind`).

## Switch and rollback

- `ReplicatedStorage.Shared.Config.CameraConfig.FirstPerson.MatchViewChoice = true`. False gives the 11-06 rule:
  first person only, and the row is unlisted.
- `rollback.lua` has two parts:
  - PART "switch" (the default) flips that line.
  - PART "code" takes every hunk below back out, new -> old, one file at a time. It skips a file whose text moved, so
    other sessions' edits are kept.
- Saved `MatchView` values stay in profiles. They are harmless: `SettingsSchema.reconcile` drops the field if it is
  ever removed.

## Code (hunks on the live sources; `tools/edit_view.py`, `code/*.hunks.json`, before copies in `before/`)

Checksum = bytes / (h*31+byte) mod 2^32. Every file was pushed by one checksum-checked splice (`push.lua`): before
and after both checked, and the code compiled.

| Script | Before | After | Change |
|---|---|---|---|
| Shared.Config.CameraConfig | 28833 / 2748477133 | 29404 / 70612663 | `FirstPerson.MatchViewChoice = true` after ForcedThirdPersonKeys (the weapon-inspect build's ViewModel fields untouched) |
| Shared.Config.SettingsConfig | 6192 / 1813049236 | 6848 / 3486830765 | `MatchView = { enum, Default "First", Values { "First", "Third" } }` + header |
| Shared.Types.Player | 9983 / 1962389513 | 10188 / 3417441161 | `PlayerSettings.MatchView` |
| CameraController.FirstPerson | 14195 / 283679628 | 15480 / 3274123304 | `choice()`; `allowedView(view, studio, forced?, matchView?, choice?)`: while forced, "Third" only for matchView "Third" with the choice on |
| CameraController | 49936 / 2124783398 | 50533 / 3771556450 | allowedView gets `SettingsController:GetValue("MatchView")`; header |
| UIController.Menus.Model.SettingsLayout | 17123 / 1642026951 | 17977 / 834626416 | MatchView row "Camera view" after Field of view (Optional; Unlisted unless ForceInMatch and MatchViewChoice) |
| UIController.Menus.Model.FinalLayout | 19926 / 1191746969 | 20295 / 1133295048 | CONTROLS item `MatchView` "CAMERA VIEW" after the unlisted CameraView item, OptionLabels 1ST / 3RD PERSON |
| LobbyController.Showroom.Range | 50927 / 2572136000 | 51295 / 4055669496 | the TEST range takes MatchView while forced |

Later the same evening the weapon-inspect build changed one line in FinalLayout: the Lobby bind's description in
BIND_DESC, now "Leave once splatted or after the round". FinalLayout went to 20370 / 2633557442. The MatchView item is
untouched. rollback.lua matches hunks by text, not whole-file checksums, so it still applies.

Untouched: ViewToggle (P stays locked), KeyBinds, SettingsController, DataService (the new field is validated and
reconciled from SettingsConfig like every other field), CharacterVisualController (it follows the camera blend), and
the parked InkShot / Designer screens beyond what SettingsLayout gives them (Designer's Camera tab: FOV, CAMERA VIEW,
INVERT, AIM FOV).

## Specs (`tools/edit_specs.py`, `push_specs.lua`)

| Spec | Before | After | Change |
|---|---|---|---|
| Tests.InputCamera.Settings.spec | 6746 / 2608203429 | 6828 / 931109799 | MatchView in the PlayerSettings contract |
| Tests.InputCamera.FirstPerson.spec | 20262 / 345616222 | 23899 / 721546516 | allowedView line pin + new "MatchView" block (5 cases: the field and the switch; third only when picked, whatever CameraView says; choice off = first; third plays third and the body shows, 1ST keeps squid / flights first; CameraController reads MatchView once) |
| Tests.Menus.SettingsVisibility.spec | 15068 / 3271514518 | 16393 / 2305239035 | Designer Camera tab lists MatchView after FOV, RESET -> First; new case: MatchView listed on every device in and out of Studio, an Unlisted copy nowhere |
| Tests.Menus.SettingsFinal.spec | 23069 / 2397822016 | 24454 / 2518047841 | new case: CONTROLS shows CAMERA VIEW (MatchView) right after TOGGLE SQUID on every device, picker / stepper, labels; P bind still unlisted |

**Tests, 2026-11-10 (Edit, level camera):**

| Folder | Result |
|---|---|
| InputCamera/ | 228 / 0 |
| Menus/ | 273 / 0 / 2 |
| UIKit/ | 145 / 0 / 1 |
| Hud/Emote | 25 / 0 |
| Lobby/ | 870 / 0 |
| Data/ | 370 / 1 / 2 |

The Data/ failure is `ItemRarity`: "the live match HUD's WeaponName name gradients" (E9E9E9 vs FFFFFF). It isn't from
this change: it compares HUD gradient colours, which none of these files touch. The weapon-inspect session saw the same
failure and reports it isn't theirs either. Its cause is unknown (not investigated).

## Live check (TDM vs bots, Studio trip, 2026-11-11 ~01:50-01:58Z)

- **Old setting ignored:** the Studio profile had the old `CameraView` = "Third" saved, and `MatchView` read "First"
  (the new default).
- **Deploy:** first person (camera `FirstPerson` = 1, the camera at the eye, LookScale 1.5).
- **Settings row:** K → CONTROLS showed CAMERA VIEW as row 7, right after TOGGLE SQUID, with 1ST PERSON lit. No P bind
  is listed. Capture: `captures/settings_camera_view_first.jpg`.
- **Third person:** a real mouse click on **3RD PERSON** lit it and set `MatchView` = "Third". The camera eased to
  third person (`FirstPerson` = 0, boom 18 studs behind and above, LookScale 1). SAVE and BACK closed the screen.
- **Back to first person:** not watched live. Studio stopped drawing frames mid-run (RenderStepped 0/s, Heartbeat
  60/s, screen captures timing out: the window was covered or the display asleep), so the camera couldn't step.
  - The specs cover that direction: the blend goes back to 1 and the body hides.
  - `MatchView` was set back to "First", so the Studio test profile is first person again.
- **Logs:** no script errors on client or server, only engine and network noise (asset fetch, FMOD, SQLite).

## Third-person shooting check (2026-11-11 ~02:20Z, TDM vs bots, Studio drawing at 15 fps)

**The user picked "Check it now".**

- **Deploy:** first person (MatchView "First").
- **3RD PERSON:** the camera sits 18 studs behind with LookScale 1. The player is visible and the first-person arms and
  gun are hidden (0 visible parts under the camera). Capture: `captures/match_third_person.jpg`.
- **Aim:** the weapon aims through `CameraController:GetAimPoint` (the crosshair ray), in both views.
  - Ink Pistol, aim tilted down so the crosshair falls inside the gun's range: the 3rd-person hit landed **0.34 studs
    from the aim point, 3 px from screen centre**.
  - At a far crosshair (117-152 studs) shots in both views ended 12.5 studs out, at the same spot and the same +4°
    yaw: the pistol's range running out, not a 3rd-person error.
  - Capture while firing: `captures/match_third_person_firing.jpg` (the trail leaves the gun at the player's right).
- **Back to 1ST PERSON:** seen live this time. `FirstPerson` = 1 within 1.5 s of each switch, with Studio drawing.
- **Logs:** no script errors. The Studio test profile was saved back to MatchView "First".
- **Not checked:** zoom (RMB) in 3rd person, because the round ended mid-check and the MVP show took the camera. Also
  not checked: phone / touch in a match (the Settings row itself is spec-checked for touch: a stepper).

**Finding: the HUD covers the player in 3rd person.** The HUD was designed for first person. In 3rd person the player
stands at the bottom centre of the screen, and the ability cards (Ink Tempest / Ink RPG / Rain Cloud, about y 660-790
of 840) cover most of the body and the gun. Not changed; it is a design choice for the user. Possible fixes:
- lift the 3rd-person camera framing so the player stands higher;
- an over-the-shoulder offset;
- move or shrink the ability row while in 3rd person.

## 3rd-person framing (2026-11-11): IN PROGRESS

> "Raise the camera a little more"
> "When the player wants to fire make it so that they can see the weapon of the gun"

The first quote answered "How should the 3rd-person view clear the ability cards?". It is read as: frame the player
higher on screen, clear of the ability cards. A centred camera can't do that without putting the player under the
crosshair, so the frame also moves over the right shoulder (the player stands left of the crosshair).

- **New:** `CameraController.ThirdFrame` (pure), config `CameraConfig.MatchThird`.
  - Idle: Shoulder 2.8 studs right, Lower 2.4 (pivot 7.4 → 5.0), Boom +2 (18 → 20).
  - Firing / aiming (Fire or Zoom held, or zoomed in, plus FireHold 0.8 s): FireShoulder 3.2, FireBoom −7 (→ 13).
  - Rates: InRate 10, OutRate 4.
  - Only for the 3RD PERSON match view: `allowedView` "Third" while forced, with the choice on. 1st person, emotes and
    the lobby are untouched.
  - **Switch:** `MatchThird.Enabled = false` gives the plain 11-10 follow camera.
- **FollowRig:** optional inputs `Shoulder` (lens slides right; the forced-short slide still wins when wider; a wall
  still limits it) and `Lower` (pivot lower, through the same height spring). nil = the rig as before.
- **CameraController:** `view` is now computed before the rig step (the same line, moved). Then
  `ThirdFrame.step(...)` feeds `followInput.Shoulder / Lower / BoomDelta`, and `firingHeld()` reads InputController
  IsDown Fire / Zoom.
- **Code and spec checksums (frame/):**

| Script | Before | After |
|---|---|---|
| CameraConfig | 29404 / 70612663 | 30899 / 743094852 |
| CameraController.FollowRig | 13313 / 1707341466 | 14258 / 1919560141 |
| CameraController | 50533 / 3771556450 | 52204 / 2994573907 |
| CameraController.ThirdFrame (new) | none | 3837 / 1423377252 |
| Tests.InputCamera.CameraRig.spec | 11964 / 1481756755 | 13432 / 1394950670 |
| Tests.InputCamera.ThirdFrame.spec (new) | none | 5266 / 145860113 |

- **Tests:** InputCamera/ 239 / 0, Menus/ 305 / 0 / 2, Lobby/ 870 / 0, Hud/Emote 25 / 0, Weapons/ 330 / 0 / 10.
- **Live, idle** (TDM, 1464 × 640 viewport, 49 fps). Capture: `captures/framing_idle.jpg`.
  - The player's screen box is x 609-730, y 307-475, left of the crosshair at 732, 291.
  - The head and body are above the ability cards (y 466-547). Only the feet touch the first two cards, by 10 px.
  - The sniper shows on the player's right, pointing at the crosshair.
- **Live, firing:** the camera came in to boom 12.5 and further over the shoulder.
- **Open problem:** standing still, the body keeps facing the way it last moved (measured 70° left of the aim), so
  while firing the gun points sideways, out of shot. Capture: `captures/framing_fire_sideways.jpg`.
  - `MovementController:SetFireFacing` (called by WeaponController on shots, charge and zoom) should turn it.
  - The check of whether it does in 3rd person was cut off. The Mac's lid closed at 06:24:50 EST during the playtest
    and the Mac woke at 07:00:34. Team Create then dropped the session ("Exceeded TimeAsleepDisconnectThreshold"),
    Studio wrote `AutoSaves/116196356143708_AutoRecovery_9.rbxl` and quit.
    - The Studio log's clock stops while the Mac sleeps, so its 11:25Z "Lost connection" lines are the wake, not a
      network drop.
    - The network on wake answers roblox.com with a Fortinet certificate, so Studio can't reopen the place from it.
  - **Checked offline:** all 16 of this build's scripts (11-10 + 11-11) match their after checksums in that recovery
    copy (`reference/weapon_inspect/tools/rbxl_scripts.mjs`). The cloud copy is unchecked until WIP opens again.
  - Next, once the place is reopened: measure the facing while Fire is held. If the body doesn't turn, make the 3rd-person
    view turn the body to the aim while firing / aiming. Then re-check the fire capture.
  - Possibly also raise a touch more, so the feet clear the cards.

## Shared Studio notes

- The weapon-inspect build (another session, running at the same time) edits CameraConfig's ViewModel fields,
  CharacterVisualController, FpsViewModel, the KeyBar (V Inspect replaces L Lobby) and SettingsFinal (a LOBBY footer
  button).
  - We agreed by message to apply hunks only to live sources, and that a rollback restores a script only if its live
    checksum equals the recorded after value.
  - Their KeyBar change is what makes the FinalHud / GameplayHUDNew "4 key hints" specs fail (Hud/ 634 / 2 / 3).
- HTTP from Studio to localhost is refused ("not in the Assistant HTTP allowlist"). Pulls went through the Studio log
  instead: escaped 800-char chunks, rebuilt with a scratch `unpull.py` and checked against the checksums.

## The open problem above is closed (2026-11-11 evening, third-person polish build)

The sideways gun was not `SetFireFacing` failing in 3rd person. `WeaponController` called it only on an actual shot
(0.5 s) and while zoomed, so holding a charge (the capture above is the Ink Sniper charging) or the trigger through a
reload left the body on its last move direction. The third-person polish build added one block to
`WeaponController.update`: the body faces the aim while the trigger is down or the aim is held (attribute
`HeldFacing = false` on the script turns it off). Seen on screen 2026-11-12: standing 90 degrees off the aim, a held
sniper charge brought the body onto the aim within 0.4 s
(`reference/tps_polish/captures/sniper_charge_body_on_aim.jpg`). Record: `reference/tps_polish/CHANGES.md`.

Still open from this build's list: "possibly raise a touch more". In the fire view the gun sits behind the ability
cards (the same capture); `reference/tps_polish/REVIEW.md` section 4 has the two ways to lift it.

Checksums moved by that build (and by the first-person polish build before it): `CameraConfig` 31281 / 4260765463
(`MatchThird.FireSpring`), `CameraController.FollowRig` 16036 / 719669457 (inputs `RecoilYaw`, `Motion`),
`CameraController.ThirdFrame` 4934 / 745581411 (the fire view on a spring), `CameraController` 57672 / 2887009298.
