# Gun inspect: parallel build plan (2026-10-10)

The plan is [PLAN.md](PLAN.md). The user said "start on the plan and open up multiple worktrees/chats" without
answering §11, so **every recommended option is in force**:
- I1 A: camera push-in.
- I2 A: everyone sees it.
- I3: V / D-pad down / touch INSPECT after SETTINGS.
- I4 A: a press restarts.
- I5 A: one motion for all guns.
- I6 A: soft clicks, local only.
- I7 A: matches only.

There's no git here and the code lives in Studio, so instead of worktrees four parallel streams each own a fixed set
of scripts and never edit another stream's files. The lead (the session that wrote this) integrates, and owns the
full suite, every playtest and the shared contracts below.

## Studio

- `studio_id` **`5d805943-b6ab-4cad-b855-b4e6eded5fb9`**: place **WIP** (placeId 116196356143708). The id changes
  when Studio restarts: call `list_roblox_studios` if a call says "not connected".
- Load the Roblox Studio MCP tools with one ToolSearch `select:` call holding every tool you need.
- **Edit mode only. Never start or stop a playtest, and never send keyboard or mouse input.** The user and the lead
  playtest in this Studio. If `get_studio_state` says Play, do local work and check again a few minutes later.
- **Other sessions.** Two other sessions are open and idle: "Game loading screen" and "Spawn to gameplay UI
  transition". Never edit `LoadingController`, `LobbyController` (or its children) or `ReplicatedFirst`.

## Lead-made contracts (already in Studio, 2026-10-10)

| Script | What | Checksum |
|---|---|---|
| `ReplicatedStorage.Shared.Config.InspectConfig` (new) | Duration 3.0; Beats (FirstSide 0.30, Flip 1.50, SecondSide 1.65, Return 2.55, Settle 2.90); RestartSpacing 0.5; CancelBlend 0.12; Camera {Key "Inspect", BoomModifier −9, FovKick −3}; Server {MinSpacing 0.5}; Sounds {Enabled, Volume 0.35} | 3318559873 |
| `ReplicatedStorage.Shared.Types.Keys` | `CombatantAttributes.InspectEndsAt` (number, ServerTime, while an inspect plays) | 3798967418 |
| `ReplicatedStorage.Shared.Types.Combat` | `WeaponActionKind` gains `"BeginInspect"` and `"EndInspect"` | 4126151015 |

Sources are in `code/lead/after/`. Ask the lead for any change to these three scripts.

## Contracts between streams

| Contract | Provided by | Used by |
|---|---|---|
| `CharacterVisualController:PlayAction(id, "Inspect", { Elapsed = number? })` starts (or restarts) the inspect on that combatant's character `Elapsed` s in (default 0). `PlayAction(id, "InspectEnd", { Snap = boolean? })` ends it: `Snap` returns to the hold on the same frame, otherwise over `InspectConfig.CancelBlend`. The public `PlayAction` already exists (CharacterVisualController.lua ~1511) and forwards to `PuppetAnimator:PlayAction`. | A | B |
| `CharacterVisualController:GetInspect(id) -> { Active: boolean, Elapsed: number }?` for DevBridge and tests | A | B, lead |
| Other players: the record attribute `InspectEndsAt`. A plays it on **remote** characters from `elapsed = Duration - (InspectEndsAt - Workspace:GetServerTimeNow())` and ignores it on the local character (B drives that one). A nil or past value ends it. | D writes, A reads | |
| The input action **`Inspect`** (Kind "Press"; keyboard V; gamepad DPadDown; enabled only in the Gameplay context): `InputController.InspectPressed: Signal<>`, and `InputController:SetVirtualAction("Inspect", down)` works for touch | B | C |
| `WeaponController.InspectChanged: Signal<(active: boolean)>` and `WeaponController:IsInspecting(): boolean` | B | C (the HUD key-cap bump) |
| `RequestWeaponAction` with `Action = "BeginInspect"` / `"EndInspect"` and the usual `{Seq, WeaponId, ClientTime}`, queued through `WeaponClient` like BeginZoom / EndZoom | B sends, D validates | |

**Build against the contract, not the other stream's progress.**
- A missing piece must never error. For example, `pcall` a `SetVirtualAction("Inspect", …)` until B's action
  exists, and cast with `:: any` where the strict types don't know a new name yet.
- `CrossPlatform/Coverage.spec` will fail between B adding the action and C adding the touch button. That is
  expected; the lead checks the end state.

## Rules for every stream

1. **Read first:** PLAN.md (your sections), this file, and `frames/` (the reference is gone from the Desktop; the
   frames are what the timing comes from).
2. **Code snapshot:** `code/mirror/<Full.Name>.lua` holds all 1161 scripts as of 2026-10-10 15:30-ish. Grep
   there. **Re-read a script from Studio right before editing it.** Another stream or session may have changed
   it, and GameplayScreen and the HUD specs change often.
3. **Edit only your own scripts and instances** (lists below). Create new scripts only under your own paths. If you
   need a change in someone else's file, don't make it: put the exact request under **REQUESTS** in your notes.
4. **Pushing code** (Edit mode):
   - Small edits: `multi_edit` with an exact `old_string`.
   - Big edits or new files: write the full source to `code/new/<STREAM>_<Full.Name>.lua`. The lead's bridge
     (`code/server.py`, already running on **127.0.0.1:8841**) serves `code/new/<file>` on GET, and saves a POSTed
     body to `code/received/<name>`. In `execute_luau`:
     1. `HttpService:GetAsync("http://127.0.0.1:8841/<file>", true)`;
     2. `loadstring` it to prove it compiles;
     3. check that the live script still has the checksum you based the edit on (else stop, re-read, merge).
        Checksum = `(h*31 + byte) mod 2^32` over the bytes;
     4. `ScriptEditorService:UpdateSourceAsync`, or `.Source` for a brand-new script;
     5. read it back and check the new checksum.
   - Keep `before/` and `after/` copies under `code/<STREAM>/`. To pull an exact live source to disk, POST it to
     `http://127.0.0.1:8841/<STREAM>_<name>.lua`; it lands in `code/received/`.
5. **ChangeHistory:** wrap every write in `TryBeginRecording` → `pcall` → `FinishRecording` (Commit on success,
   Cancel on error). If `TryBeginRecording` returns nil, carry on without one. **Never leave a recording open**: one
   stuck recording blocks every session.
6. **Specs: run only yours** (filters below).

   ```lua
   local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
   local r = F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "<yours>" })
   return r.Report:match("[^\n]*") .. "\n" .. game:GetService("HttpService"):JSONEncode(r.Failures)
   ```

   - A long run can time the MCP call out: run it in `task.spawn`, write the summary to an attribute on
     `ServerStorage.DevTools` (named `<STREAM>InspectSpecs`), then read the attribute.
   - **Never run the full suite.** The lead does.
   - `execute_luau` can't parent into `ServerStorage.Tests`. Create a spec with `multi_edit` under a plain name
     (ModuleScript), then rename it to `X.spec`.
   - Instances named `X.spec` can't be opened by path: use `script_grep`, or `execute_luau` returning `.Source`.
   - In Edit mode, require game modules through FreshRequire.
   - Tween-timing checks must skip when Studio isn't drawing (probe: tween a NumberValue for 0.05 s).
7. **Style:**
   - `--!strict`, and match the neighbouring code.
   - Start each new module with a header comment: what it is, and "gun inspect build, stream X, 2026-10-10".
   - Mark changes in existing scripts with `(2026-10-10, gun inspect)` comments, like the code's other dated notes.
   - Keep pure helpers pure, so specs can test them.
   - Logs: Info only in normal use.
8. **Never edit:**
   - `UIKit.Contracts.spec`, `UIKit.UiScreens.spec`, `Core.Contracts.spec`;
   - `DamageService`, `RespawnService`, `SpawnService` (NoClientDamage);
   - anything under `LobbyController.Showroom` (the lobby showroom keeps its own inspect).
9. **Edit-mode previews / captures:**
   - Only for your own checks.
   - Every preview instance is non-Archivable and removed in the same or the next call.
   - Restore any camera or Lighting change exactly.
   - Never leave a screen enabled in `StarterGui.UI`.
10. **Notes:** write `reference/gun_inspect/<STREAM>_NOTES.md`: what changed (with before → after checksums), specs
    and results, how to verify, rollback, open points, **REQUESTS**. Then reply with a short report (under 400
    words) covering the same points.

## The streams

### A: the motion and the characters (PLAN §3, §7 receiving side)

**Owns:**
- new `ReplicatedStorage.Shared.Characters.InspectMotion` (pure);
- `ReplicatedStorage.Shared.Characters.PuppetAnimator`;
- `ReplicatedStorage.Shared.Characters.KidPoser` (only if the aim layer needs it);
- `StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController` (main module);
- `CharacterVisualController.Puppet` (only if needed);
- specs: new `Characters/InspectMotion.spec`, `Characters/PuppetAnimator.spec` (additions), `Characters/Puppet.spec`
  (only if needed).

**Builds:**
- `InspectMotion`: the showroom's key format, sampler and blend (`LobbyController.Showroom.Motion`; copy it, don't
  edit it), with the match keys of PLAN §3.3 laid on `InspectConfig.Beats`, and a per-gun lift table (long guns a
  little more).
- `PuppetAnimator`: actions "Inspect" `{ Elapsed? }` and "InspectEnd" `{ Snap? }`, a timed `_inspectT` like
  `_leapT` / `_slamT`.
  - Give it its own hold flag. Never touch `_aimHeld`, which WeaponController owns for zoom and charge.
  - While it runs, it blends the arm / head aim pose toward the motion's.
  - It outputs the gun turn (`Kid.InspectGun`, identity when idle).
  - It ends on "Fire", "ThrowWindup", "Dodge", "SpecialLeap", "SpecialSlam", the can't-fire reset (~484-488) and
    death.
- `CharacterVisualController`:
  - in the live loop (~878-896), note the bulk-move count before `puppet:Step` and run `applyGunPose` over that range
    after it while `Kid.InspectGun` isn't identity. Skip the hidden context, and clean up on unbind;
  - `GetInspect`;
  - `onAttribute` for `InspectEndsAt` (remote characters only).
  - The showroom's display characters must keep working: run its filter too.
- **The look, for the user's approval.** Make an Edit-mode preview of a live-style character holding each gun, seen
  from the real match camera: boom 18 and pushed in to 9, pivot 7.4 above the feet, along the aim; see
  CameraConfig and FollowRig. `ServerStorage.DevTools.CharacterPreview` may help.
  - Capture it at 0.3 / 1.0 / 1.55 / 2.0 / 2.7 s.
  - Tune the keys until the gun reads clearly for all six guns.
  - Save the captures and a contact sheet in `reference/gun_inspect/A_preview/`.

**Specs:**
- Filters: `Characters/InspectMotion`, `Characters/PuppetAnimator`, `Characters/Puppet`, `Characters/WeaponModels`,
  `ShowroomRoom`.
- `InspectMotion` must check: the keys land on the beats, the flip turns at least 170° within 0.15 s, and the end
  pose is exactly the hold.

### B: input, rules, camera, the client request (PLAN §4, §5.3, §6, §7 sending side)

**Owns:**
- `ReplicatedStorage.Shared.Config.InputConfig`;
- `ReplicatedStorage.Shared.Input.Glyphs`;
- `StarterPlayer…Controllers.InputController` and its children `InputBindings` and `InputProcessor`;
- `StarterPlayer…Controllers.WeaponController` plus a new pure child `WeaponController.InspectGate` (modelled on
  `TriggerGate`);
- `ReplicatedStorage.Shared.Weapons.WeaponClient` (the inspect action queue, beside `_queueZoomAction`);
- specs: new `Weapons/InspectGate.spec`, `InputCamera/InputProcessor.spec` (its exact action list).

**Builds:**
- **The action.** "Inspect": Press, V, DPadDown. `ContextRules.Inspect`: true in Gameplay; false in Map, Menu and
  Disabled. The `InspectPressed` signal plus its branch in `onAction`. The Glyphs touch label "INSPECT".
- **The rules of PLAN §6** in WeaponController + InspectGate:
  - can it start;
  - a press during an inspect restarts it (at most every `RestartSpacing`);
  - a per-frame re-check in `update()` after `TriggerGate.Step`;
  - cancel edges: FirePressed / ZoomPressed (Snap); ReloadPressed / `startReload`, `selectSlot` / SlotChanged,
    SubWeaponPressed, SpecialPressed, `MovementController.FormChanged`, MapPressed, death (blend);
  - the idle top-up waits while inspecting.
- **The look.** On start, `CharacterVisualController:PlayAction(localId, "Inspect", { Elapsed = 0 })`. On cancel,
  "InspectEnd".
- **The camera.** `CameraController:SetBoomModifier` / `SetFovKick` under `InspectConfig.Camera.Key`, released at
  `Beats.Return` or on cancel (`applyPresentation` style).
- **Facing.** `MovementController:SetFireFacing(seconds)` while inspecting, so the gun faces the camera. Drop it if
  it fights the movement facing, and say so in your notes.
- **The server request.** Queue BeginInspect / EndInspect through WeaponClient.
- **Sounds (I6).** Two soft local handling clicks at `Beats.Flip` and `Beats.Settle`, using existing weapon sounds.
- **The HUD signal.** `InspectChanged` / `IsInspecting`.
- **DevBridge.** WeaponController DevBridge `"Inspect"`: start, cancel, state, and `{ HoldAt = t }` to freeze the
  pose at time t for captures (nil releases).

**Specs:**
- Filters: `Weapons/InspectGate`, `Weapons/TriggerGate`, `Weapons/Zoom`, `InputCamera`, `CrossPlatform/Glyphs`.
- `Weapons/InspectGate` must cover every start rule and every cancel cause in PLAN §6.

### C: the HUD row and the touch button (PLAN §5.1, §5.2)

**Owns:**
- `StarterGui.UI.GameplayHUDScreen`, only `Screen.Controls.InspectKey`: Position Y 0.898 → 0.633 (the SlideKey
  slot), with a `PrevPosition` attribute;
- `StarterPlayer…UIController.MatchHud.Screens.GameplayScreen`;
- `UIController.MatchHud` (main; only to connect `WeaponController.InspectChanged` → the screen; MatchHud already
  gets `Weapon = WeaponController`);
- `MatchHud.KeyHints` (only if needed);
- `ReplicatedStorage.Shared.Config.TouchConfig`;
- `StarterPlayer…Controllers.MobileController` and its children `TouchView`, `TouchLayout`, `TouchRouter`,
  `HudGeometry`;
- `MatchHud.Screens.StageMapScreen` (only `touchColumnRight`);
- specs: `Hud/HudScreens.spec`, `Hud/HudText.spec`, `CrossPlatform/TouchLayout.spec`, `CrossPlatform/Coverage.spec`,
  `SuperJump/Map/MapHint.spec`, `CrossPlatform/TouchRouter.spec` (if touched).

**Builds:**
- **The row under Settings:**
  - unhide it (GameplayScreen ~1254);
  - its key cap in `_stepDevice` (~2622) and in the `Inspect()` debug hints (~2882);
  - the key-cap bump on `InspectChanged(true)`: ×1.1 and back in 0.19 s, `Ui.bump`.
- **The touch INSPECT button,** a GuiButton like SETTINGS:
  - placed after SETTINGS: below it on landscape, beside it in portrait, following it beside a live minimap card;
  - 112 design px, gap 14;
  - a tap = `SetVirtualAction("Inspect", true)` then `false`;
  - hidden while the map is open or while splatted;
  - covered by the DevBridge Inspect / Audit;
  - included in the map column's right edge;
  - Coverage learns about HUD-button actions (a new TouchConfig list); the round-button count stays 7.
- **Captures:** an Edit-mode capture of the PC row and a touch-layout check on phone landscape / portrait and
  tablet. Save them in `reference/gun_inspect/C_preview/`.

**Specs:**
- Filters: `Hud/`, `CrossPlatform/TouchLayout`, `CrossPlatform/Coverage`, `CrossPlatform/TouchRouter`,
  `SuperJump/Map/MapHint`.
- `Hud/HudPolish` must stay green.

### D: the server (PLAN §7)

**Owns:**
- `ServerScriptService.Server.Services.WeaponService` and any new child module under it;
- specs: new `Weapons/Integration/InspectLive.spec` (Play mode: write it, the lead runs it in a playtest); a new
  Edit-mode spec for any pure rule module you factor out (e.g. `Weapons/InspectServer.spec`).

**Builds:**
- **The request.** "BeginInspect" / "EndInspect" in `validateAction`'s `oneOf` (~221), with a branch beside zoom's
  (~1262). Begin checks:
  - the gun is equipped, the sequence number and the clock;
  - alive and in a can-fire state;
  - controls not locked;
  - not reloading (`Arsenal.Reload`) or zoomed (`ZoomSince`);
  - at most one start per `InspectConfig.Server.MinSpacing`.
- **On success,** write `InspectEndsAt` = now + `InspectConfig.Duration` on the combatant record. Use the
  `setAttribute` helper and the `publishArsenal` style (~587-608).
- **Clear it** on EndInspect, a shot (`submitFire` accepted), a reload start, a slot switch, BeginZoom, death or a
  respawn. Find where WeaponService learns those; don't touch DamageService, RespawnService or SpawnService.
- **Refusals** report as `"Weapon.Inspect"` (Noise level).
- **Must stay green:** `Damage/NoClientDamage`, `UIKit/Contracts`, `Weapons/Zoom`, and RemoteFuzz's template rules
  (no new remote, so no new template).

**Specs:**
- Filters: `Weapons/` (Edit-mode ones), `Damage/NoClientDamage`, `UIKit/Contracts`.

## Integration (lead)

- The look approval: A's captures go to the user.
- Cross-stream fixes and the REQUESTS.
- The full suite.
- Playtests, after asking the user, since they test in this Studio too:
  - DEV TURF WAR vs bots: V, every cancel, the HUD row, the touch layout;
  - `InspectLive`;
  - a 2-player local server, to see another player's inspect.
- `CHANGES.md`, PLAN status and memory.
