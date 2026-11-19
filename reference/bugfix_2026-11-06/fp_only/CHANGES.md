# Bug 2 (2026-11-06): matches are first person only — `bf-fp-only`

User: "Remove the 3rd person entirely from the gameplay, it'll now only be 1st person."

## The switch

`ReplicatedStorage.Shared.Config.CameraConfig.FirstPerson.ForceInMatch = true`
(false = the 2026-11-03 behaviour exactly: P key, CAMERA VIEW row, flights / emotes in third person).

`CameraConfig.FirstPerson.ForcedThirdPersonKeys = { "Emote", "Lobby" }` — while forced, the only CameraController boom
keys that still ease to third person: an emote while it plays (user pick 2026-11-06, round 2 below) and the lobby's
"Match"-style rollback camera. Add `"Flight"` to fly Super Jumps in third person again. (`ThirdPersonBoomKeys = { "Emote", "Lobby" }` is untouched: it is the rollback's list.)

Nothing is deleted: every third-person code path is still there and runs with `ForceInMatch = false`.
Rollback: `rollback.lua` part A flips the switch (instant); part B = the `before/` copies.
Specs pin `ForceInMatch = true`: after a rollback, InputCamera/FirstPerson, FpsViewModel, Hud/Emote and the four
Menus Settings specs need their forced expectations flipped back (the old rules are still covered with `forced = false`).
Saved profiles are untouched (`CameraView` stays in SettingsConfig, the profile and KeyBinds, so stored values and
stored key binds stay valid; they are just ignored / unlisted while forced).

## What changed

| Where | Change |
|---|---|
| `CameraController.FirstPerson` | `forced()`; `allowedView(view, studio, forced?)` answers `"First"` while forced (before the StudioOnly rule); `formAllows(profile, forced?)` lets squid form / swim / wall swim in whatever `SquidFirstPerson` says; `wanted(view, profile, flight, boomModifiers, forced?)` keeps third person only for `ForcedThirdPersonKeys` (and flights only if that list has `"Flight"`). `forced` nil = the config, so specs drive both rules. |
| `CameraController` | `followEntered` flag: `SetMode("Follow")` (deploy, respawn after the death cam, leaving the lobby) and the session start (a reserved match server's first spawn) cut straight to the eyes: the first-person blend snaps to 1 and the eye starts on the body (`FirstPerson.reset`), so no 0.4 s third-person ease at match start. The mode blend still eases from the previous camera to the eye. Only while forced. Header doc paragraph. The `FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO)` line is unchanged (spec-pinned). |
| `CameraController.ViewToggle` | `ViewToggle.locked()` (= ForceInMatch); the InputBegan handler returns before flipping while locked, so P never writes the setting. `wants` / `nextView` unchanged. |
| `Shared.Config.CameraConfig` | `ForceInMatch = true`, `ForcedThirdPersonKeys = { "Lobby" }` (after `ThirdPersonBoomKeys`); round 2: `{ "Emote", "Lobby" }`. |
| `Menus.Model.SettingsLayout` (shared; announced to bf-settings) | new row field `Unlisted` (Row + RowSpec types, buildRow copies it); the CameraView row gets `Unlisted = CameraConfig.FirstPerson.ForceInMatch == true`; `isRowShown` returns false for Unlisted rows first. Every settings screen (Final, Designer, Classic, InkShot) filters with isRowShown, so CAMERA VIEW is gone everywhere; RESET leaves it alone. |
| `Menus.Model.FinalLayout` (shared; announced) | requires CameraConfig; `FinalLayout.unlistedBind(id)` (true for `"CameraView"` while forced); `controlItems` skips it, so the CONTROLS key list has 18 binds (no "CAMERA VIEW  P"). The CameraView setting item stays in the layout (the screen skips it via isRowShown). |
| `LobbyController.Showroom.Range` (announced) | the Weapons screen's TEST range plays first person like a match: `FORCE_FIRST_PERSON` (top-level local from CameraConfig) or the saved setting. One line + one local. |

bf-settings confirmed (after the push) no overlap: it did not edit SettingsLayout, FinalLayout, Showroom.Range or the
four Menus Settings specs; its own pushes are UIController.Menus, MobileController(+TouchView) and the new
Menus/SettingsInMatch.spec (no CameraView). Its match-server Settings sets the input context Gameplay -> Menu while open;
ViewToggle only acts in Gameplay and is locked anyway, so nothing here depends on it.

Not touched: KeyBinds (the CameraView row stays so stored binds validate; it is only unlisted), InputConfig, MatchHud,
UIController.Menus, the settings screens, SettingsConfig, EmoteController, MapController, DeathCam, MatchEndShow, CVC.

## Third-person moments inside a match — decisions

| Moment | Before | Now (forced) | Why |
|---|---|---|---|
| Kid form, aiming, zoom (RMB), charge laser, muzzle shots | FP if CameraView First | **FP always** | the bug |
| Squid / swim / wall swim | FP (SquidFirstPerson) | **FP always** (even if SquidFirstPerson is rolled back) | brief |
| Gun inspect (V, "Inspect" boom key) | already FP since 10-10 (not in ThirdPersonBoomKeys) | **FP** | unchanged |
| Super Jump flight | forced 3P (`flight.Active`) | **FP** | not needed by the match; the flight already steers yaw toward the landing and pitches down on the descent, which reads fine from the eyes. `"Flight"` in ForcedThirdPersonKeys = rollback |
| Emote (B) | forced 3P ("Emote" boom key) | **3P while the emote plays**, eases back to FP after it | **user pick 2026-11-06: "3rd person while emoting"** (round 2). Round 1 had made it FP. |
| Respawn | FP (blend kept) | **FP**, cut straight to the eyes | |
| Match start / deploy | 0.4 s ease 3P → FP | **cut to FP** (the mode blend from the lobby camera still eases) | |
| Death cam (splatted: CameraController Spectate — hold on the splat spot, then follow the killer from behind and above) | 3P killcam | **KEPT 3P** | **user pick 2026-11-06: "Keep 3rd-person killcam"**. A cinematic with its own camera mode (Spectate), not the Follow camera; no change. |
| Match-end show (MVP shot, judging, top 3: Scripted shots) | 3P cinematic | **KEPT** | post-match cinematic, not gameplay |
| Lobby (Roblox camera; "Match" style rollback uses the "Lobby" key) | 3P | **KEPT** | the brief: the lobby keeps its own camera |
| Stage map / Super Jump target pick | map overlay | unchanged | not a player camera |

## Checksums ((h*31+byte) mod 2^32)

| Script | Before | After |
|---|---|---|
| Shared.Config.CameraConfig | 3633125829 (26236 B) | 343133112 (27623 B) |
| CameraController | 2464363955 (48381 B) | 3895567505 (49902 B) |
| CameraController.FirstPerson | 2033502062 (12543 B) | 2427467013 (14133 B) |
| CameraController.ViewToggle | 3645362077 (3903 B) | 460593554 (4541 B) |
| Menus.Model.SettingsLayout | 771460709 (15598 B) | 492698064 (16439 B) |
| Menus.Model.FinalLayout | 3138698184 (18141 B) | 1830331051 (18842 B) |
| LobbyController.Showroom.Range | 1823800931 (46972 B) | 3797778119 (47346 B) |
| Tests.InputCamera.FirstPerson.spec | 2669611823 (15568 B) | 333645184 (19351 B) |
| Tests.InputCamera.FpsViewModel.spec | 3604597542 (20032 B) | 988308454 (20623 B) |
| Tests.Hud.Emote.spec | 3143607548 (27303 B) | 334772821 (28044 B) |
| Tests.Menus.SettingsDesigner.spec | 943095929 (11414 B) | 2777696215 (11647 B) |
| Tests.Menus.SettingsVisibility.spec | 4016774256 (14076 B) | 3271514518 (15068 B) |
| Tests.Menus.SettingsInkShot.spec | 121700572 (13885 B) | 3306615261 (14269 B) |
| Tests.Menus.SettingsFinal.spec | 4075961591 (20900 B) | 4038638462 (21864 B) |

Copies: `before/` (pulled at the start, every checksum matched Studio and the fps_template CHANGES), `after/`.
Edits: scripts with `multi_edit` exact strings; specs (names with dots) with `ScriptEditorService:UpdateSourceAsync`
after a before-checksum check and exactly-once plain finds.

## Specs

Filtered runs only (Edit mode, TestRunner.RunDetailed, task.spawn):

| Filter | Result |
|---|---|
| InputCamera | 221 passed / 1 failed — the failure is the known pre-existing `KeyBindsRuntime › HudKeycaps … refresh on Changed` (fails without these changes too; see reference/fps_template/CHANGES.md) |
| InputCamera/FirstPerson (after the Emote fix) | 23 / 0 |
| InputCamera/FpsViewModel | 15 / 0 |
| Menus/Settings (Designer, Visibility, InkShot, Final, Binding…) | 102 / 0 (was 93 / 9 before the spec updates) |
| Hud/Emote | 25 / 0 (was 24 / 1) |
| Characters/ViewGun | 11 / 0 |
| Lobby/LobbyCamera | 15 / 0 |
| Lobby/Showroom | 63 / 0 |
| Lobby/TestRange | 22 / 0 |
| Menus/SettingsBinding, FinalRows, ColorblindInks, OnboardingFlag, UiVolume | 15, 41, 6, 4, 3 / 0 |
| SettingsSystems | 52 / 0 |

Spec updates (no test deleted; the old rules are still checked with `forced = false`):
- `InputCamera/FirstPerson.spec`: the flight / boom-key and allowedView tests now pass `forced = false` (the rollback
  rule, plus the Emote key); new block **ForceInMatch** (5 tests: config, saved view ignored, squid / flight / emote /
  inspect FP, the Lobby key keeps 3P, CameraController's cut-to-eyes code).
- `InputCamera/FpsViewModel.spec`: ViewToggle.locked() is true; the handler checks it (source pin).
- `Hud/Emote.spec`: the emote test covers both rules (3P with forced = false, FP while forced).
- `Menus/SettingsVisibility.spec`: the CameraView row is Unlisted (hidden on every device, in and out of Studio); a copy
  without Unlisted is listed everywhere; StudioOnly still needs Studio; Designer + Classic: FIELD OF VIEW takes the first
  slot / focus, RESET leaves the hidden value alone; the "tab with no rows" test clears Unlisted on its StudioOnly copy.
- `Menus/SettingsDesigner.spec`: Camera tab focus starts on FIELD OF VIEW (the pills test is kept: the row is still built).
- `Menus/SettingsInkShot.spec`: no CameraView in the GAMEPLAY list; not listed in or out of Studio; a pick on it does nothing.
- `Menus/SettingsFinal.spec`: 18 binds (unlistedBind), no CameraView glyph; the CONTROLS layout keeps the item but
  isRowShown hides it; `exists()` follows isRowShown like the screen.

Not run (lead): the full suite.

## Live checks owed (lead's playtest)

Set the Studio profile's saved view to third person first, so the check proves it is ignored:
Client `CameraController.DevBridge:Invoke("SettingsController", "Set", "CameraView", "Third")` (in the lobby).
Then `MatchmakingController.DevBridge:Invoke("Join", "Duels1v1")`, and in the match:

1. Deploy: the view lands at the eyes with no third-person frames (no body seen sliding away);
   `CameraController.DevBridge:Invoke("CameraController", "GetDebugState").FirstPerson == 1` within the first frames,
   own kid hidden, FPS arms + held gun shown.
2. Press **P** a few times: nothing changes (FirstPerson stays 1; `SettingsController:GetValue("CameraView")` stays "Third").
3. K → SETTINGS → CONTROLS: no CAMERA VIEW row after TOGGLE SQUID, no "CAMERA VIEW  P" in KEY BINDS (18 binds).
   Same on a pad (`UIController.DevBridge:Invoke("Device", "Gamepad")`) and touch (no binds, no row).
4. LeftShift squid, swim in own ink, wall swim: stays first person (low eye), no own squid / mound visible.
5. Super Jump (M, pick a teammate / base): the flight stays first person, turning toward the landing and looking down
   on the descent; land normally.
6. B → pick an emote while standing: the camera eases behind you for the emote (your kid visible, FirstPerson
   eases to 0), then back to first person when it ends or you move / fire (FirstPerson back to 1, kid hidden).
7. V inspect: first person (unchanged). RMB zoom, sniper charge laser from the barrel, muzzle shots: unchanged in FP.
8. Get splatted (sea trick): the death cam (third person, follows the killer) plays as before; on respawn the view cuts
   straight back to the eyes (no ease), FirstPerson == 1 right after the SPAWN wipe.
9. Match end: the MVP / top 3 show plays as before; back in the lobby the Roblox camera works as before (RMB orbit,
   wheel zoom), the kid is visible.
10. Weapons screen → TEST (the try-out range): first person with the FPS arms even though the saved view is "Third".
11. Other players / bots still see your third-person puppet (2 clients if possible), and you see theirs.
12. Rollback smoke (optional): `ForceInMatch = false` in CameraConfig (Edit) → P and the CAMERA VIEW row come back.

## Round 2 (2026-11-06, the user's answers relayed by the lead)

- Emote: **"3rd person while emoting"** → `ForcedThirdPersonKeys = { "Emote", "Lobby" }`. While the local emote plays,
  EmoteController's "Emote" boom key makes `FirstPerson.wanted` false, the blend eases to third person (the kid shows),
  and it eases back to first person when the emote ends. No code change beyond the config list; doc comments updated in
  CameraConfig, CameraController and CameraController.FirstPerson.
- Death cam: **"Keep 3rd-person killcam"** → no change.
- Studio was restarted by the lead (new studio_id `2e70ede5-ac95-4bce-b83c-56ca77fb587c`); every round-1 checksum was
  re-checked live before editing.

| Script | Before (= round 1 after) | After |
|---|---|---|
| Shared.Config.CameraConfig | 343133112 (27623 B) | 1536726632 (27793 B) |
| CameraController | 3895567505 (49902 B) | 2124783398 (49936 B) |
| CameraController.FirstPerson | 2427467013 (14133 B) | 283679628 (14195 B) |
| Tests.InputCamera.FirstPerson.spec | 333645184 (19351 B) | 345616222 (20262 B) |
| Tests.Hud.Emote.spec | 334772821 (28044 B) | 2567500076 (28277 B) |

Unchanged since round 1: ViewToggle 460593554, SettingsLayout 492698064, FinalLayout 1830331051, Range 3797778119,
FpsViewModel.spec 988308454 and the four Menus Settings specs.
Copies: `emote_3p/before/`, `emote_3p/after/`.

Spec updates: FirstPerson.spec's ForceInMatch block expects `{ "Emote", "Lobby" }`, drops the emote from the "stays first
person" test and adds "eases to third person only while an emote plays, and back to first person after it" (blend 1 → 0
with the key, body shown, → 1 without it); Hud/Emote.spec expects third person while emoting with and without the force.
The forced = false checks are kept.

Specs (filtered): InputCamera/FirstPerson 24 / 0, Hud/Emote 25 / 0, InputCamera/FpsViewModel 15 / 0.
