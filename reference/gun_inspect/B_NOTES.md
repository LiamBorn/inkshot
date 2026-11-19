# Gun inspect, stream B: notes (2026-10-10)

Stream B = input, the rules (PLAN §6), the camera push-in, the facing, the clicks, the client request, the HUD signal
and the DevBridge. Everything is live in Studio (WIP, Edit mode). Nothing was playtested: the playtests are the lead's.

## What changed

Checksum = `(h*31 + byte) mod 2^32`. Before copies are in `code/B/before/`, after copies in `code/B/after/`.

| Script | Before | After | Change |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.InputConfig` | 492530767 | 3601041432 | The **Inspect** action: Press, Keys {V}, Buttons {DPadDown}, no ToggleOn, appended after Zoom. `ContextRules.Inspect`: true in Gameplay, false in Map / Menu / Disabled. |
| `ReplicatedStorage.Shared.Input.Glyphs` | 1690326591 | 3920274681 | The touch glyph `Inspect = { Text = "INSPECT" }`. V and d-pad down already had glyphs. |
| `…Controllers.InputController` | 496393505 | 924010753 | `InspectPressed: Signal<()>` and its `onAction` branch, plus header docs. `SetVirtualAction("Inspect", …)` works for touch. |
| `ReplicatedStorage.Shared.Weapons.WeaponClient` | 136201235 | 3528615629 | `QueueInspectAction("BeginInspect" \| "EndInspect", time?)`: `{Seq, WeaponId, Action, ClientTime}`. It works for any archetype while the gun is in hand, beside `_queueZoomAction`. |
| `…Controllers.WeaponController` | 1803918850 | 3388879550 | The rules, edges, look, camera, facing, clicks, request, `InspectChanged`, `IsInspecting` and the DevBridge "Inspect" command. |
| `…Controllers.WeaponController.InspectGate` (new, pure) | — | 1922600000 | The rules and the clock. Modelled on TriggerGate. |
| `ServerStorage.Tests.InputCamera.InputProcessor.spec` | 2896344006 | 869414252 | `"Inspect"` added to the exact action list. |
| `ServerStorage.Tests.Weapons.InspectGate.spec` (new) | — | 4213519488 | 22 tests. |

`InputBindings` and `InputProcessor` were not changed. D-pad down now resolves to `{ SuperJump4, Inspect }`, and no
context enables both, so the load-time check passes. Each `TryBeginRecording` returned nil because the MCP plugin wraps
every call in its own recording. I checked this from a thread outside the call: nothing is open, nothing is stuck.

## How it behaves (WeaponController + InspectGate)

### Starting

- **Press:** `InspectPressed` → `InspectGate.Press`.
- **Start rules**, in the order the blocker is named:

  | Order | Blocker | Rule |
  |---|---|---|
  | 1 | Dead | alive |
  | 2 | Locked | controls not locked |
  | 3 | Map | the map not held, or in the Map context |
  | 4 | Menu | the Gameplay context |
  | 5 | Movement | `MovementController:CanFire()`: rules out squid form, emerging, Super Jump, dodge roll, the special lock and control locks |
  | 6 | NoGun | an equipped gun with a `ReplicatedStorage.WeaponModels` model; the grenade slot equips none |
  | 7 | Fire | `IsPrimaryDown` or a buffered press |
  | 8 | Charge | `IsBusy` or the archetype's aim hold (the sniper's charge) |
  | 9 | Zoom | not zoomed |
  | 10 | Switch | `now < ReadyAt` |
  | 11 | Reload | no reload running |
  | 12 | Grenade | `IsDown("SubWeapon")` |

- **Restart:** a press while it plays restarts it from 0. Any (re)start needs `RestartSpacing` (0.5 s) since the last
  one, measured on the server clock the request's `ClientTime` uses. That matches D's `Server.MinSpacing`.
- **On start:**
  - `PlayAction(id, "Inspect", { Elapsed = 0 })`, pcall'd and cast `:: any`;
  - the camera `SetBoomModifier` / `SetFovKick` under `"Inspect"` (−9 / −3);
  - `SetFireFacing(Zoom.FacingTime)`;
  - BeginInspect is queued;
  - `InspectChanged:Fire(true)` on every start **and restart**. C bumps the key cap on it.

### Every frame

`stepInspect` runs right after `TriggerGate.Step`, before syncZoom, the actions and the shots. Each frame it:
- re-checks the same blockers;
- ends the inspect at Duration ("Done": no InspectEnd and no EndInspect, because the motion ends in the hold and
  InspectEndsAt expires by itself);
- keeps the camera pushed in until `Beats.Return`, and clears it on any end;
- plays the click beats;
- keeps the facing (every frame, 0.15 s like zoom).

### Edges that end it at once

| Edge | Snap or blend |
|---|---|
| FirePressed (after the existing BeginPrimary) | Snap |
| ZoomPressed (syncZoom zooms that same frame) | Snap |
| `startReload` when a reload really starts (R, an empty click, the automatic reloads) | blend |
| `announce` when SlotChanged fires (1/2/3, wheel, LB/RB, HUD tap, reconcile, respawn) | blend |
| SubWeaponPressed | blend |
| SpecialPressed while the record's `SpecialReady` is true | blend |
| `MovementController.FormChanged` | blend |
| MapPressed | blend |
| CharacterRemoving / CharacterAdded ("Respawn") | Snap |

Blocker endings snap for Dead, Locked, Fire, Charge and Zoom; the rest blend.

### Other details

- **A cut-short inspect** plays `PlayAction(id, "InspectEnd", { Snap })` and queues EndInspect.
- **The idle top-up waits:** `and not InspectGate.IsActive(inspectGate)`.
- **Clicks** (2D, local only, × `Sounds.Volume` 0.35):

  | Beat | Cue | Sample |
  |---|---|---|
  | Flip (1.50 s) | `WeaponSwitch` | Pump, a light knock |
  | Settle (2.90 s) | `ReloadEnd` | DryClick, a soft click |

- **Facing is kept** (`INSPECT_FACES_AIM = true`). It doesn't fight the movement facing: `Facing.selectKidTarget`
  already takes the aim yaw while fire-facing and the move input otherwise, which is exactly how firing and zoom work
  (strafing). Whether it looks right while running sideways is for the playtest. Setting the flag to false drops it.
- **API:** `WeaponController.InspectChanged: Signal<(active)>` and `WeaponController:IsInspecting()`. DevBridge "State"
  also reports `Inspecting`.

## Specs (Edit mode, my filters only)

| Filter | Result |
|---|---|
| `Weapons/InspectGate` | 22 / 22 |
| `Weapons/TriggerGate` | 4 / 4 |
| `Weapons/Zoom` | 13 / 13 |
| `InputCamera` | 100 / 100 (InputProcessor.spec's new list included) |
| `CrossPlatform/Glyphs` | 11 / 11 |
| `CrossPlatform/Coverage` | 8 / 8 (it failed "Inspect has no touch control" until C's button landed; green at the last run) |

`InspectGate.spec` covers:
- every start rule, and the order of the blockers;
- the restart, its spacing, and the spacing after a cut-short inspect;
- every edge cause with its snap or blend;
- every blocker ending, with its snap;
- the end at Duration;
- the camera window and the click beats;
- the DevBridge hold;
- the input: V and d-pad down in Gameplay, d-pad down staying SuperJump4 on the held map, closing the map never pressing
  it, no press in menus or locked phases, the touch press, the glyphs (V / DOWN ↓ / INSPECT);
- the WeaponClient queue: shape, one Seq with the zoom, nothing queued out of hand, other actions refused.

The last run's summary is in `ServerStorage.DevTools` attribute `BInspectSpecs`.

## How to verify in a playtest (lead)

Run these in the Client datamodel, in a DEV TURF WAR match with a gun in hand:

```lua
local bridge = game:GetService("Players").LocalPlayer.PlayerScripts.Client.Controllers.WeaponController.DevBridge
bridge:Invoke("Inspect", "State")        -- Active, Elapsed, HoldAt, CameraHeld, Blocker, Snapshot, LastEnding, Counts, Puppet
bridge:Invoke("Inspect", "Start")        -- { Result = "Start" | "Restart" | "Spacing" | "Blocked", Cause, State }
bridge:Invoke("Inspect", "Cancel")       -- blend; ("Cancel", true) snaps
bridge:Invoke("Inspect", { HoldAt = 1.55 }) -- starts one if needed, freezes the local pose 1.55 s in (captures)
bridge:Invoke("Inspect", {})             -- releases the hold: it plays on from there
```

1. **Full play.** Press V (or "Start").
   - State.Active is true and CameraHeld is true.
   - The record attribute `InspectEndsAt` ≈ now + 3 (stream D).
   - You hear a click at about 1.5 s and about 2.9 s.
   - After 3 s, LastEnding.Cause = "Done" and CameraHeld is false. The camera is released at 2.55 s.
2. **Restart.** "Start" twice within 0.5 s gives "Spacing"; after 0.5 s it gives "Restart".
3. **Cancels with the real keys.** Check `LastEnding.Cause` and `.Snap`:

   | Key | Cause | Snap |
   |---|---|---|
   | LMB | Fire | true; the shot fires |
   | RMB | Zoom | true; it zooms |
   | R with a part-used magazine | Reload | false |
   | 1 / 2 / 3 or the wheel | Switch | false |
   | G | Grenade | false |
   | F with the special charged | Special | false |
   | Shift | Form | false |
   | M | Map | false |
   | K (settings) | Menu | false |
   | getting splatted | Dead | true |

   The bridge's "Trigger" / "Zoom" overrides cancel one frame later, through the per-frame check: they don't fire
   FirePressed / ZoomPressed.
4. **Starts that must be refused.**

   | Situation | Result |
   |---|---|
   | grenade slot | Blocked / NoGun |
   | squid form | Blocked / Movement |
   | right after R | Blocked / Reload |
   | holding RMB | Blocked / Zoom |
   | map held | V does nothing (Inspect is off in the Map context) |

5. **Top-up.** Shoot part of a magazine and press V within 0.6 s. The idle top-up waits until the inspect ends.
6. **Gamepad.** D-pad down inspects. With the map held (VIEW), d-pad down is still Super Jump target 4.

## Rollback

- **Kill switch (one line).** In InputConfig `CONTEXTS.Gameplay`, set `Inspect = false`. No press reaches
  WeaponController and nothing else changes. Touch taps then do nothing too: C pcalls `SetVirtualAction`.
- **Drop the facing only:** `INSPECT_FACES_AIM = false` in WeaponController.
- **Full revert.** Push the `code/B/before/` sources. The live checksums must be the "After" column. Revert in this
  order:
  1. WeaponController;
  2. WeaponClient;
  3. InputController, InputConfig and Glyphs, together with InputProcessor.spec (the list must match the config);
  4. then delete `WeaponController.InspectGate` and `Tests.Weapons.InspectGate.spec`.

  Coverage.spec and C's touch button assume the Inspect action: revert C's side with it, or keep the action.

## Open points

- **Death snaps.** The task text grouped death with the blend; PLAN §6's table says "Splatted, match ends, respawn:
  instant". I followed PLAN §6: Dead, Locked and Respawn snap. A splatted body is replaced by the goo burst, so it doesn't
  show either way. To change it, edit one entry in `InspectGate`'s SNAP table and the spec's RULES / EDGES.
- **Edge choices:**
  - ReloadPressed only ends it when a reload really starts. R with a full magazine keeps the inspect.
  - SpecialPressed only ends it with `SpecialReady`. A press that does nothing keeps it; a special that does fire ends
    it anyway through the special lock (`CanFire`).
- **Slot switches.** The queued EndInspect is dropped when the old weapon is destroyed in the same frame
  (`WeaponClient:Destroy` clears its queue, as for EndZoom). D clears InspectEndsAt on the switch itself.
- **Top-up vs. a late press.** A V press after the idle top-up already began is refused ("Reload"). A shot, a wait of
  0.6 s or more, then V can feel unresponsive until the reload ends. That's PLAN §6 as written.
- **Sounds** (WeaponSwitch / ReloadEnd at × 0.35) are a first pick, to tune by ear.
- **Stream A hasn't landed yet.** PuppetAnimator ignores unknown actions, so no pose plays yet. DevBridge `Puppet` is
  nil until `GetInspect` exists.

## REQUESTS

- **A (PuppetAnimator / CharacterVisualController):**
  1. `"Inspect" { Elapsed = t }` must set the motion clock directly when it is called again while one plays, with no
     fresh blend-in. The DevBridge HoldAt re-sends it **every frame** with the same t to freeze the pose.
  2. `"InspectEnd"` must be a no-op when nothing plays. B sends it after edges that A's own can't-fire reset may already
     have handled (squid, dodge, Super Jump).
  3. `GetInspect(id)` feeds DevBridge "State".Puppet. It's optional; it's already read with a guard.
- **C:** none. `InspectChanged` (true on start and restart, false once at the end) and `SetVirtualAction("Inspect", …)`
  match what MatchHud and MobileController already do.
- **D:** none. The client never sends a (re)start less than 0.5 s after the last one by ClientTime, so "Spacing"
  refusals only come from races or modified clients.
- **Lead:** none for the contract scripts (InspectConfig, Keys and Combat are unchanged). Please confirm the death snap
  (open point 1) and the facing in the step 2 playtest.
