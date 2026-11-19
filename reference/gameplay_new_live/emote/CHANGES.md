# Emote wheel (GameplayNew HUD, D9 ★A): CHANGES

Date: 2026-10-14, in the WIP place (placeId 116196356143708). Built by the GameplayNew emote session, one of the
coordinator's parallel builds (plan: `reference/gameplay_new/PLAN.md` D9 ★A). Everything below is LIVE in Studio in
Edit mode, behind `Enabled` switches. Not playtested yet: see "Live checks owed".

## What it does

- **The wheel.** It opens with **B**, through the input session's `InputController.EmotePressed`, which also covers
  holding d-pad down and touch EMOTE. The HUD's Emote row fires the same signal.
  - It only opens while you are deployed and alive, in Intro / Playing / FinalPhase, and in the Gameplay input
    context. So it never opens while splatted, in the Map overlay, or in a menu.
  - It pops in ×0.7 → 1 with a back-ease over 0.16 s, frees the cursor and pauses camera look.
  - Pick with keys 1-6, a click, a tap, or the right stick + pad A. The 1-6 keys are sunk at ContextActionService
    priority 3120 while it is open, so the gun slots and the Special never see them.
  - The picked option rings white, and the wheel closes 0.35 s later. B, pad B, Backspace or a shot also close it.
- **Server.** `EmoteService` takes `RequestEmote { Index }` (1-6 plays, 0 stops). It checks:
  - deployed (a missing attribute counts when the player has a record, as `TeamOutline.shown` does);
  - alive;
  - a live phase;
  - kid form on the ground;
  - at least 1 s since this player's last start.

  It writes the Player attributes `Emote` (name) and `EmoteAt` (server time), and clears them:
  - after the emote's Duration;
  - on a stop request;
  - when the player's record shows a death, a non-kid state or lower HP (a hit);
  - when `Deployed` turns false.
- **Playback on every screen.** Every client watches every player's `Emote` / `EmoteAt` and calls
  `CharacterVisualController:SetEmote(CombatantId, name)`.
  - It re-applies every frame (Heartbeat), so a re-bound puppet picks the emote up again.
  - A new `EmoteAt` restarts the emote.
  - The poses are a KidPoser layer (`EmotePoser`), so they run on any puppet, the local one included.
- **The local player's emote.**
  - It plays in third person: the camera boom key `"Emote"` (+1.5 studs) is in
    `CameraConfig.FirstPerson.ThirdPersonBoomKeys`.
  - It is cancelled on the spot, and a stop request is sent, on any of these:
    - move input ≥ 0.15;
    - fire, jump, squid, grenade, Special, zoom, reload, inspect, a slot change;
    - Melee / Slide (`InputController.MeleePressed` / `SlidePressed`, `WeaponController.MeleeChanged`,
      `MovementController.SlideChanged`);
    - a hit, a death, a non-kid state, leaving the round.

## Public API (client)

`StarterPlayer.StarterPlayerScripts.Client.Controllers.EmoteController` (a Loader unit; Dependencies InputController,
CameraController, CharacterVisualController):

- `EmoteController:Toggle()`, `:Open() -> boolean`, `:Close()`, `:Pick(index) -> boolean` (true = a request went
  out; works with the wheel shut too), `:IsOpen() -> boolean`.
- `EmoteController.Changed: Signal<(event: "Open" | "Close" | "Pick", index: number?)>`.
- Extras: `PlayingChanged: Signal<(name?)>` (the local emote started / ended), `:GetPlaying(player?)`, `:Inspect()`.
- Studio DevBridge (`EmoteController.DevBridge`): "State", "Open", "Close", "Toggle", "Pick" i, "Stick" {X, Y},
  "Press" "A". Use these in playtests (VirtualInput can't send the number keys).

Server: `EmoteService:Play(player, index)`, `:StopEmote(player, reason?)` (not `Stop`, which is the Loader's shutdown
hook), `:Playing(player)`, `:State()`, `.Validator`. Studio DevBridge (`EmoteService.DevBridge`): "State",
"Play" {UserId?, Index}, "Stop" {UserId?}.

## Files

New, with whole-script writes. The checksum is `(h*31+byte) mod 2^32` (`tools/cs.py`).

| Instance | Checksum | Bytes |
|---|---|---|
| `ReplicatedStorage.Shared.Config.EmoteConfig` | 2628413683 | 10396 |
| `ReplicatedStorage.Shared.Characters.EmotePoser` | 1967981108 | 6527 |
| `ServerScriptService.Server.Services.EmoteService` (attr Enabled = true) | 2612329188 | 10566 |
| `…EmoteService.EmoteCore` | 3564053753 | 6301 |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.EmoteController` (attr Enabled = true) | 3791946847 | 25847 |
| `…EmoteController.EmoteWheel` | 2205479351 | 11971 |
| `ServerStorage.Tests.Hud["Emote.spec"]` | 3143607548 | 27303 |

Shared files, each changed with small exact-string hunks right after a fresh pull. The "after" checksums include the
melee and slide sessions' own hunks, which landed meanwhile in Remotes, Types.Net and RemoteFuzz.

| Instance | Before | After | My hunk |
|---|---|---|---|
| `Shared.Networking.Remotes` | 3314370831 | 2677116753 | `RequestEmote = c2s("EmoteRequest", "EmoteService", 4, 2, …)` after RequestStorePurchase |
| `Shared.Types.Net` | 2180977728 | 3193323015 | `export type EmoteRequest = { Index: number }` after UseItemRequest |
| `Shared.Characters.KidPoser` | 3442813478 | 1353804323 | EmotePoser require; `EmoteKind` += the 6 names; emote layer `elseif EmotePoser.has(k.Emote) then EmotePoser.apply(...)` |
| `Shared.Config.CameraConfig` | 3525799914 | 1907323707 | `ThirdPersonBoomKeys = { "Emote" }` |
| `Tests.QA.Integration["RemoteFuzz.spec"]` | 4058066956 | 25913599 | `TEMPLATES.RequestEmote = { Fields = { field("Index", "int", 99) } }` (applied by a checked Luau replace: multi_edit can't address a name with a dot) |

- No RequestSchemas entry: the validator lives in EmoteService (`Schema.table { Index = integer 0..6 }`), so the
  UIKit/Contracts validator count is untouched.
- The wheel is a runtime ScreenGui `EmoteWheel` in PlayerGui at DisplayOrder 12. It is not in StarterGui.UI, so the
  21-screen pin is untouched.

Copies: `before/` and `after/` hold the exact sources, `src/` holds my files, and `checksums.tsv` lists them.

## Specs (filtered runs only)

| Filter | Result |
|---|---|
| Hud/Emote (new) | 25 passed, 0 failed, 0 skipped |
| Damage/NoClientDamage | 3 / 0 / 0 |
| UIKit/Contracts | 9 / 0 / 0 |
| InputCamera/FirstPerson | 15 / 0 / 0 |
| Characters/ | 204 / 0 / 1 |
| Avatars/AvatarRig | 10 / 0 / 0 |
| QA/Integration/RemoteFuzz | 0 / 0 / 1 (skipped: it needs a playtest) |
| Core/Contracts | First run 9 / 1: FXController didn't compile (`Out of local registers ... exceeded limit 200` at line 2380, from the slide session's hunk, not mine). After their fix: **10 / 0 / 0**. Hud/Emote re-run then: 25 / 0 / 0. |

Both new units also loaded through FreshRequire with Name / Init / Start and known Dependencies.

## Live checks owed (the coordinator runs playtests)

1. **Opening and closing.** B in a match opens the wheel. Check:
   - the pop and the free cursor;
   - keys 1-6 pick without switching guns or firing the Special;
   - click, tap, and pad right stick + A;
   - pad B closes it without throwing a grenade;
   - it closes 0.35 s after a pick.
2. **Playback.** The emote plays on your puppet in third person. In Studio with CameraView First, the camera should
   ease out to third person and back. It must cancel on WASD, fire, jump, squid, a hit and a death.
3. **Two players (Team Test).** The other client sees the emote, and it stops there when the emoter moves (one ping
   later).
4. **The look of the six poses.** Edit-mode captures timed out because Studio wasn't drawing. Preview them with
   `tools/pose_preview.lua` (PoseSheet; `PoseSheet.Clear()` after). The values are first guesses, tuned only by the
   spec's checks.
5. **The wheel at phone, tablet and console sizes.** Use UIController DevBridge `Device` plus the real touch emulator.
6. **QA/Integration/RemoteFuzz in a playtest.**
7. **DEV Turf War.** Confirm the `Deployed` attribute there lets emotes start.

## Known limits

- A cancel snaps the pose back (no blend-out). Only the natural end eases out.
- A late joiner sees an emote that is already playing from its start.
- The camera stays behind the character, so you see your emote from the back. There is no free-look orbit yet.
- The mouse wheel still cycles guns while the wheel is open (InputController reads it outside ContextActionService).
- Bots never emote. The playback path would show it if BotService ever set it.

## Rollback

- **Soft** (no code change): `tools/rollback.lua` sets `Enabled = false` on EmoteController (no wheel, no B, no
  requests, no playback on clients) and on EmoteService (requests ignored, playing emotes cleared).
- **Hard:**
  1. Restore the five shared files' hunks from `before/`. Remove only my lines: the melee and slide lines in the same
     files are theirs.
  2. Then delete EmoteController, EmoteService and Hud/Emote.spec.
  3. EmoteConfig and EmotePoser can go once KidPoser no longer requires EmotePoser.
