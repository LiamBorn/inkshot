# Crosshair redesign: build record (WIP place, 2026-10-12)

The user approved the plan with "Now make this live in the gameplay. Replace the current crosshair, and replace it with
the plan that you just created." No decision answers were sent, so every recommendation (★ in PLAN.md §4) was built,
including the follow-up: the squid tilt goes toward the way the player moves.

The work was split across three parallel streams on the shared Studio:
- **Coordinator:** config, rig, template attribute.
- **Integration agent:** GameplayScreen, MatchHud, UIController (`integration/CHANGES.md`).
- **Specs agent:** `Tests/Hud` (`specs/CHANGES.md`).

## New

| Script | Checksum | What |
|---|---|---|
| `ReplicatedStorage.Shared.Config.CrosshairConfig` | 434408974 | Styles, weapon map, motion, gauge geometry, look |
| `StarterPlayer…UIController.MatchHud.Screens.CrosshairRig` | 1669709399 | Runtime rig + pure `Sim` |

The rig went live in steps: first a stub with the final API (2849078113), then the real module (599127529), then the
version with the outlined drop (1669709399). Sources are in `new/`; the stub is `new/CrosshairRig_stub.lua`.

**Images uploaded (2026-10-12):**
- `rbxassetid://109531835893317`: white ink drop, 100 × 128 (`assets/ink_drop_white.png`).
- `rbxassetid://92395542418214`: the drop's border ring, 116 × 144 (`assets/ink_drop_outline.png`).

## Template

`StarterGui.UI.GameplayHUDScreen.Screen.Crosshair` has new attributes `CrosshairStyle = "Rig"` and `CrosshairNote`.
- `CrosshairStyle = "Classic"` is the rollback: the old Reticle image and vertical InkTank come back.
- Nothing else in the template changed. The rig is built at runtime as `Crosshair.CrosshairRig`, which is not archived.

## How the rig draws

- **Parts:** every part is a navy Frame behind a white Frame, with UICorner but no UIStroke, so arcs drawn as several
  strokes have no dark seams.
- **Rings:** a Frame with a UIStroke, in two layers.
- **The drop:** ImageLabels. The filled share is the white drop cropped with ImageRectSize, so no ClipsDescendants is
  needed (that doesn't clip rotated parts).
- **Tilt:** applied per part (position and Rotation). The root never rotates.
- **Scale:** the root's UIScale = box AbsoluteSize / 200 × HUD-redesign pose × feedback kick × ready pop.
- **Transparencies:** written only while no UiScreens fade runs (`still`).

## Verified so far (Edit mode)

- **Load and style map:** the module loads, and the styles map InkAK / InkBurstRifle → Rifle, InkPistol → Pistol,
  InkSniper → Sniper, InkRPG → Explosive, InkShotgun → Shotgun.
- **Tilt:** stepping at 240 Hz, diving while moving right gives +20.00° after 0.06 s, switching left gives −20.00°
  after 0.06 s, and popping out leaves −0.71° after 0.25 s.
- **Gauge:** SetGauge(0.5) + alpha 1 → Gauge 0.5 / shown.
- **Preview capture:** all six styles, plus squid right / left with the gauge, on white and orange
  (`../media/rig_preview.jpg`).

## Integration (agent stream C; details in `integration/CHANGES.md`)

| Script | Before | After |
|---|---|---|
| GameplayScreen | 1148586155 | 1851347928 |
| MatchHud | 137596384 | 2783965394 |
| UIController | 3107967487 | 3128215087 |

- **GameplayScreen:**
  - It builds the rig unless the template says `CrosshairStyle = "Classic"`, and hides the Reticle. The InkTank stays
    hidden, but its numbers still run.
  - It steps the rig once a frame: the gun in hand, the raw spread, charge, zoom, target and `options.Move`.
  - Squid is gated off with the map open, during an inspect, while splatted and during a Super Jump.
  - It feeds the gauge share and low state (`SetGauge`) and the fade (`SetGaugeAlpha`), and passes on the pose, kick
    and red, plus OnShot / OnHit / OnSplat.
  - It renders after `_stepAim`; Reset and Destroy go to the rig too.
  - `Inspect().Crosshair` is new. On a rig screen, `InkTankShown` means the rig gauge is up.
  - Every rig call goes through `rigCall`: a rig error drops the rig and the classic crosshair comes back.
- **MatchHud:**
  - `Options.Movement` is new.
  - `options.Move` gives Squid, Swim, Lateral (`GetMoveVector().X`) and YawRate (from `GetYawPitch`, sign flipped so
    right is positive, wrapped at ±π, smoothed).
  - `MatchHud.turnRate` is a pure helper.
- **UIController:** requires MovementController and passes it in as `Movement`. Dependencies are unchanged.

## Specs (agent stream; details in `specs/CHANGES.md`)

| Spec | Before | After |
|---|---|---|
| `CrosshairRig.spec` | new | 508173500 (21 tests) |
| `HudPolish.spec` | 3794700834 | 2809192686 |
| `HudScreens.spec` | 182718669 | 1965534892 |

- **HudPolish:** the gauge test was split. The rig screen is checked through `Inspect()`. A Classic copy keeps the old
  tank and bubble checks.
- **Layout:** a check that the new gauge's rect is clear of the rest of the HUD.
- **Filtered runs:** CrosshairRig 21/0/0, HudPolish 20/0/0, HudScreens 39/0/0.

## Follow-ups

- **Rig 1669709399 → 1095437058:** a side switch while swimming now adds SidePop on top of the hold, capped at
  SquidPop. Before, at full swim speed it added nothing. CrosshairRig spec 21/0 after.

## Full suite (Edit mode, 2026-10-12)

**TESTS FAILED: 4896 passed, 1 failed, 92 skipped (241 s).**
- The one failure is `Maps/TidewaterPlaza` "TestingMap validates without errors" (z-fighting parts and a Cylinder
  PaintSurface in TestingMap).
- That failure was already there and is unrelated to the crosshair (memory: "suite …/1 (TestingMap)/…").

## Live playtest (2026-10-12, team deathmatch vs bots on TestingMap)

- **After the deploy:** `GameplayHUDScreen.Screen.Crosshair.CrosshairRig` was built and drawing, with 10 visible
  parts: the rifle cross, 5 strokes × 2.
- **Old parts:** the Reticle and InkTank were hidden. RigScale was 0.9995 at 1919 × 1080.
- **The gauge** showed under-right of the crosshair (`media/live_playtest_rifle_gauge.jpg`).
- **Squid tilt,** sampled every 0.25 s from the rig's parts:
  - Shift + D gave Rotation +20.0 on the arms.
  - A gave −20.0.
  - D again gave +20.0.
- **Upright kid-form crosshair** on the orange floor: `media/live_playtest_rifle.jpg`.
- **Console:** no CrosshairRig / GameplayScreen errors or warnings.
- **The user was playing in the same playtest:** A/D presses arrived that weren't sent by the session, and
  "Admin.catalog from LiamBorn" was logged. So the playtest was left running for them, and this session's held keys
  were released.

**Not yet seen live (owed):**
- each class in hand: Sniper charge, RPG reload re-arm, Shotgun, Pistol;
- hit / kill ticks;
- the gauge's low pulse and reload refill;
- the map-open gate;
- the touch layout.

**A small layout note from the integration agent:** the LOW INK warning text is still placed for the old vertical
tank. It doesn't overlap the new gauge.

## Bug fixes (user, 2026-10-12, with a playtest screenshot)

> 1. Remove the reloading text chat
> 2. Make it so that if a user stops shooting the ink bar will automatically fill up

Notes and copies: `refill/before`, `refill/after`. Pushed with `push_refill.json` (checksum-guarded).

### 1. No "RELOADING" under the crosshair

- **`GameplayScreen` 1851347928 → 4023297171:**
  - the ammo text is no longer replaced by "RELOADING";
  - the old reload bar under it stays hidden;
  - the reload bookkeeping (`_reloadSeenAt`) still runs, because it feeds the ink gauge's reload rise.
- **`Tests.Hud.HudRedesignAim.spec` 2375119091 → 1048948848:** the "stamps RELOADING in" test is now "shows no
  RELOADING text or reload bar while reloading; the ink gauge shows it".

### 2. The gun fills back up when you stop shooting

On 2026-10-11 the user had the old client "idle top-up" removed. That was a real reload that started 0.6 s after a
pause, said RELOADING, locked firing, and also refilled guns on a switch. The user said "reloading is per each gun
and keeps their ammo as it is". This fix brings the refill back without any of those problems.

- **`ReplicatedStorage.Shared.Weapons.Arsenal` 3994312839 → 2461731230:** new `Arsenal.TopUp(a, time, ink, spend?)`,
  `Arsenal.TopUpDelay` 0.5 and the slot field `TopUpNext`; `Refill` clears it.
  - **When:** once the gun in hand has fired since it came into hand and then not fired for 0.5 s.
  - **How fast:** it gains a round every ReloadTime / Size seconds, so a whole magazine in one reload time
    (Ink AK: 18.75 rounds/s).
  - **Cost:** each round is paid InkPerRound from the ink tank, and it stops when the tank can't pay.
  - **No reload state:** nothing waits, there's no text, and a shot at any moment just stops it.
  - **Not covered:**
    - an empty magazine (the existing automatic reload handles it);
    - a running reload;
    - while switching;
    - slots without a magazine.
  - **Switching:** a gun switched into hand keeps its rounds until it fires again, so the 2026-10-11 "keeps their
    ammo" rule holds.
- **`ServerScriptService.Server.Services.WeaponService` 3536508058 → 2103202741:**
  - `stepReloads` (every Heartbeat) runs `Arsenal.TopUp` for live combatants with no reload running, paid through
    `CharacterService:TryConsumeInk`, and publishes `Ammo` when rounds land;
  - new stat `TopUpRounds`;
  - header docs updated.
- **Client:** no change. ArsenalPredictor adopts the server's `Ammo` once the player's own actions settle (rtt +
  0.35 s, which is before the top-up starts). The HUD gauge reads the record's `Ammo`, so it fills round by round
  (eased).
- **NEW `ServerStorage.Tests.Weapons.TopUp.spec`** (952310958, 6 tests):
  - the delay and rate, and full in one reload time;
  - the ink paid;
  - no reload state;
  - a shot stops it and re-arms it;
  - a gun switched into hand keeps its rounds;
  - round-by-round payment stops at a dry tank;
  - an empty magazine, a running reload and the grenade slot are left alone;
  - a respawn clears it.
- **`Weapons.AutoReload.spec`** (the client's own reload trigger) is unchanged and still passes. It models only the
  client, which still never starts a reload for a part-used magazine.

### Results

- **Filtered:** Weapons/TopUp 6/0, Weapons/AutoReload 6/0, Hud/HudRedesignAim 11/0.
- **Full suite:** 4902 passed, 1 failed, 92 skipped. The 1 is the pre-existing TestingMap map validation.

### Live check

- **Not completed:** a playtest was started and deployed. The scripted burst failed: VirtualInput reported
  "duplicate button state". The playtest was then ended outside this session.
- **Still owed:**
  - fire part of a magazine, stop, and watch the gauge fill with no RELOADING text;
  - fire again mid-fill;
  - switch guns and check they keep their rounds.

## Follow-up (user, 2026-10-12): "Also remove the low ink text", and reloading and firing back to before

> make it so that the reloading and how fast the ink runs out was the same before the redesign.
> Also remove the low ink text

Asked whether to keep an auto-reload or go back exactly; the answer was: "Keep the current design of how it is now.
But change the reloading and firing like how it was before".

- **LOW INK text removed.**
  - `MatchHud.Models.InkWarningModel` 1646240030 → **3441667337**: the `Low` entry is gone from `TEXT`.
    `InkWarningModel.text("Low")` is nil, so `InkWarning:Show("Low")` shows nothing. The Low state still exists, so
    NO INK and RELOAD keep their priority.
  - **`Tests.Hud.HudOverlays.spec` 1675565267 → 188149929:** the two LOW INK text expectations now expect nil.
    HudOverlays 11/0.
- **Refill reverted.** Reloading and firing are back exactly as before today.
  - **Arsenal** 2461731230 → **3994312839** and **WeaponService** 2103202741 → **3536508058**, the byte-identical
    pre-refill sources.
  - What that means:
    - R reloads, and an emptied magazine reloads by itself (0.2 s after the last shot);
    - the reload time and the ink paid once at completion are as before;
    - the ink tank regenerates as before.
  - Why: the refill paid ink per round, and each payment restarted the tank's kid refill delay
    (`CombatantStore.LastInkUse`), so the tank emptied faster.
  - **`Tests.Weapons.TopUp.spec` was deleted.** A copy stays in `refill/after/TopUp.spec.lua`.
- **Kept, as part of the design:**
  - no "RELOADING" text and no reload bar (GameplayScreen 4023297171, HudRedesignAim.spec 1048948848);
  - the new crosshair and ink gauge. A reload still shows as the gauge rising.

**Results:** Weapons 240/0/11, Hud 336/0/3.

Studio's MCP connection dropped once mid-call: the studio id changed to `5cb0305b-…`. Nothing was lost, and the
checksums were re-checked before the revert was pushed.

## Recharge, take 2 (user, 2026-10-12, with a playtest screenshot): "Make it so that if a user stops firing it'll recharge"

The earlier refill came back with one change: its rounds no longer restart the tank's refill delay. Sources are in
`recharge/`, pushed with `push_recharge.json`. The push waited for the user's own playtest to end, using a log
watcher on StopPlaySoloEnd.

- **`Arsenal` 3994312839 → 2461731230:** the same `Arsenal.TopUp` as in `refill/`.
- **`WeaponService` 3536508058 → 2888397805:**
  - `stepReloads` runs `Arsenal.TopUp` and pays each round with `CharacterService:AddInk(id, -cost)`, after checking
    `GetInk`.
  - Before, it used `TryConsumeInk`, which also sets `LastInkUse` and restarts the kid refill delay. Per-round
    payments then kept the tank from regenerating: the "ink runs out faster" the user saw.
  - Now:
    - each round costs InkPerRound, the same ink as reloading it with R;
    - the tank regenerates as before (shots still pause it, as they always did);
    - R, the empty-magazine reload and firing are unchanged.
- **`Tests.Weapons.TopUp.spec`** recreated (952310958).
- **Results:**
  - Weapons 246/0/11.
  - Hud 335/1/3 in a throttled 72 s run. The one failure was RespawnGrace's countdown ("2" vs "3"); it passes alone
    (6/0), so it's a timing flake.

## Team-ink gauge (user, 2026-10-12): "Change the color of the ink bar to the color of the team the user is on"

- **`CrosshairRig` 1095437058 → 2531455929:**
  - `SetGauge(fraction, low, color?)` takes the ink colour. White is used when there is none.
  - The bar's fill and the drop's filled share are drawn in it. The low pulse mixes it toward red.
  - `Inspect().Gauge.Color` is new.
  - The empty track and the drop's ghost stay translucent white, with the navy outline.
  - This was decision D3's other option.
- **`GameplayScreen` 4023297171 → 3026194363:** the `SetGauge` call passes `inkColor` (`store:InkColor(entry.Id)`,
  the colour the old vertical tank used).
- **Preview capture:** `../media/gauge_team_ink.jpg` (orange and blue teams, on white, on enemy ink and on their own
  ink). On their own ink the fill blends in more; the navy outline keeps the bar and drop readable.
- **Results:**
  - Hud/CrosshairRig 21/0 and Hud/HudPolish 20/0.
  - Hud/HudScreens 39/0 on a re-run. The first run failed the gun-inspect key-cap bump, a tween-timing flake; the
    tween probe was OK afterwards.
