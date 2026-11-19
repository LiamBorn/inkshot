# Matchmaking build — banner session (mm-banner): CHANGES (2026-10-20)

Brief: the lobby-client part of the matchmaking build (`../CONTRACT.md`): import the user's Figma **Matchmaking Banner**
(1160:242 in LobbyHUDNew) into Studio, make it the registered `MatchmakingScreen`, the new `MatchmakingController` (+ pure
model + Banner binder, motion B1–B12 of `notes/mm-lobby.md`), the SPAWN test (`SpawnAction`), the old menus silenced,
specs. Studio: WIP (studio_id a46a9051-c218-4187-8343-e9b3055f4398). No playtest (the lead's), no memory (the lead's).
All pushes checksum-guarded (`push_*.json` → gen_push, or exact-string `multi_edit`); pre-change copies in `before/`,
post-change in `after/` and `code/`.

## What is live in WIP

| Part | What |
|---|---|
| `StarterGui.UI.Drafts.MatchmakingScreen_Import` | the Figma import (12 parts, 3 uploads; checks 11 sizes, 0 overlaps, 0.00 px; `figma_export/README.md`) |
| `StarterGui.UI.MatchmakingScreen` | the runtime template (`template.lua` 10317 / 654656369; 37 parts): Screen › Banner (aspect-locked, UIScale `Fit`) › Pose (the panel's box, UIScale `Pose`) › OffsetShadow, Panel {Halftone, Grain, TopEdge, Glow, Band}, ModeIcon, Mode, Status, Timer, CancelBtn {Jelly {Hi, Label {Shadow, Text}}}. Gui attributes: Version "MatchmakingBanner", **Enabled (false = rollback)**, Dock, PhoneHeight 500, PhoneScale 1.2, Note. No Active frame over the screen; every GuiObject anchored 0.5. |
| ScreenPolicy | `MatchmakingScreen = { Layer = "Toast", Order = -1, Transition = "None", OpenSound = false, CloseSound = false }` → DisplayOrder **54** (over menus 39–45 and the Equip frame 53; under the quest banner 55, settings 57, the ink 70; never the cursor) |
| `Client.Controllers.MatchmakingController` (NEW) | the search + banner controller; children `MatchmakingModel` (pure) and `Banner` (binder). API (CONTRACT): `:Join(queueId)`, `:Leave()`, `:GetState()`, `.StateChanged` |
| LobbyController | line 198 role gate (`ServerRole ~= "Match"`), actions `SpawnAction`, `:Spawn(options)` with `Direct`; (follow-ups for mm-tp) the loading gate re-arms on `LoadingScreen.Started`, so the Studio trip's Return screen also holds the lobby and its full opening plays at that reveal; (2026-10-21) when that screen starts over a lobby already presented (Quit / match over / failure: Deployed -> false lands first), the lobby plays its exit unseen under it (`PlayExit`) and owes its entrance (`IntroOwed`), so the full opening M1 plays at the reveal instead of the lobby sitting at rest |
| LobbyScreen.HudNew | SPAWN handler: `SpawnAction == "Matchmaking"` → SPAWN's press + open Gamemodes (before the between-rounds queue) |
| UIController.Menus | `onQueueStatus` / `onMatchFound` return at once in settings-only mode (BACKEND E2: no second toast, no Start cue) |
| `StarterGui.UI.LobbyScreen` (template attribute) | **`SpawnAction = "Matchmaking"`** (the SPAWN test ON) + `SpawnActionNote` |
| Picture | the ink ring `art/ring_ellipse.png` → rbxassetid://81398703053757 |

## How it behaves (plan ★ / notes numbers)

- **Search:** `:Join(queueId)` → `RequestJoinQueue { QueueId }` (0.6 s client spacing; unknown / non-queueable playlists
  refused locally; StudioOnly ones only in Studio). The banner lands on the server's `Searching` (B1: InkSplat land ×4
  ×0.2 → 1.12 → 1 by 0.92 s, −6° → 0, pale ring + 9 navy drops; icon +0.20, mode +0.28, status slides +0.36, timer +0.42,
  ✖ +0.48), **0.17 s after a menu's Back** (G5) when one just closed.
- **B2:** MATCHMAKING + 1–3 dots at 3×/s; the clock m:ss from `SearchStartedAt` (server time), a ×1.12 punch per second.
- **Mode labels** from the playlist: Duels → `1V1`…`4V4`, Solo → `SOLO`, arcade → `TDM` / `CTF` / `FFA` (fit the widened
  Mode box).
- **B3 ✖ hover / gamepad select:** ×1.1, white 16 %, jelly (k 320, c 9, +2.4 / −1.2 kicks, squash ±0.16 at 85 %).
  **B4 ✖ press:** `RequestLeaveQueue {}`, press dip, red ring + 7 red drops, shake ±9 px 13 Hz, CANCELLED (#FF5040),
  dries at +0.85 (×2).
- **B6 ADDING BOTS...** only with `QueueConfig.Matchmaking.CompetitiveFill = "BotsAfter"` (today "Bots": never).
- **B7 MATCH FOUND!** (lime #B2F02C): clock frozen, punch ×1.05, icon ×1.18, lime band along the Top Edge (0.5 s) +
  edge glow (1 s), lime ring + 14 drops, ✖ dries at +0.12, UiConfirm. **B8 TELEPORTING...** 1.2 s later.
- **B9 Solo:** SOLO · STARTING... (no clock), straight to TELEPORTING... at least 1.1 s after the land.
- **B10 switch:** a new card while searching = one `RequestJoinQueue`; on the server's Requeued + Searching the mode
  flips and the clock restarts with a punch.
- **B11 dock:** while a Menu / Popup / Results / Settings screen (not the lobby) is shown and drawn, ×0.8 with the panel's
  top at y 10 (spring k 260, c 22); back on Back. Gui `Dock = false` = never.
- **B12 layout:** top centre at Figma (658, 60); never under Roblox's top bar (6 px below it); under 500 px tall ×1.2
  from its top. Phone ✖: UiFx's 44 px touch hit area (the CancelBtn never clips).
- **Gamepad (D18):** while the search can be cancelled, Up from the lobby's `Party.InviteBtn` is the ✖ (Down goes
  back); restored afterwards. No keycap.
- **Teleport hand-off** (mm-tp's `Client.UI.TeleportScreen`, lazy + pcall): `Prepare(hint)` at the search start and at
  MATCH FOUND! (with MatchFound's fields); TELEPORTING... + 0.9 s: the lime SPAWN `SplatWipe`; on its cover the banner
  leaves, then `Show(hint)` (its 69 is under the ink 70) and the hole opens 0.2 s later. `Joining` → `SetPhase("Joining")`,
  `Joining + TeleportRetry` → `SetPhase("Retry")`, `Searching + TeleportFailed` → `SetPhase("Failed", { OnCovered })` (its
  own wipe back; OnCovered lands the banner under that cover, 1.5 s at the latest) searching again with the original time
  ("SEARCHING AGAIN..." 2.5 s). No
  TeleportScreen → no wipe (the banner stays at TELEPORTING...). In-server matches (`Teleporting = false`) stay on
  MATCH FOUND! until the server's Idle, then dry.
- **Refusals / ended searches:** the banner lands (or stays) with a short red line (e.g. `LEAVE THE ROUND` for InRound,
  `WAIT A MOMENT` for Cooldown, `COULDN'T START` for a failed Solo launch) and dries after 2.2 s; silent reasons (Left,
  Deployed, Requeued…) read CANCELLED. A join the client refuses itself (a playlist that can't be queued) lands
  `NOT AVAILABLE` the same way when nothing else is on the banner (mm-gm keeps its screen up when `:Join` is false and
  relies on the banner saying why). Reason API for specs / peers: `MatchmakingModel.reasonText / knownReasons / noteText`.
- **Studio trip:** `Notify { Kind = "MatchTrip", Data = { Phase = "Arrive" } }` → the banner clears (mm-tp owns arrival).
- **Match servers** (`ServerRole = "Match"`): the controller is inert (Join false, statuses ignored); the lobby is off
  there (LobbyController 198).
- **SPAWN test (D1):** with the lobby gui's `SpawnAction = "Matchmaking"`, SPAWN / F / pad X play SPAWN's press and open
  the Gamemodes screen (also between rounds); `"Deploy"` / no Gamemodes screen → today's Equip frame + deploy;
  `LobbyController:Spawn({ Direct = true })` deploys anyway (read and cleared within 1 s by `SpawnAction`).

## Code (bytes / checksum `(h*31+byte) mod 2^32`)

| Script | Before | After | How |
|---|---|---|---|
| `Controllers.UiScreens.ScreenPolicy` | 10711 / 3425564763 | 11388 / 1243448429 | multi_edit (2 hunks) |
| `Controllers.MatchmakingController` (NEW) | placeholder 352 / 719565392 | **34415 / 68737407** | push_controller → push_align_tp → push_followups → push_oncovered |
| `…MatchmakingController.MatchmakingModel` (NEW) | — | **27661 / 3233170495** | push_controller → push_followups |
| `…MatchmakingController.Banner` (NEW) | — | **35015 / 3977997372** | push_controller → fix1 (LandPreset) → fix2 (scaleOf) |
| `Controllers.LobbyController` | 112913 / 1231596728 | 114367 / 1655958806 → 115033 / 424486102 → **115583 / 3811192118** | push_lobby (4 hunks, `edits/LobbyController.json`) → push_followups (`edits/LobbyController_loading.json`) → push_lobby_return (`edits/LobbyController_return.json`); still ≤ 194 / 200 top-level locals (compiles with +6) |
| `…LobbyScreen.HudNew` | 69208 / 1843912681 | **70468 / 2225503965** | push_hudnew (`edits/HudNew.json`) |
| `Controllers.UIController.Menus` | 65370 / 61899855 | **65767 / 2688741807** | push_menus (`edits/Menus.json`) |

## Specs

| Spec | Before | After | Result |
|---|---|---|---|
| `Lobby/Matchmaking.spec` (NEW) | placeholder 138 / 841527141 | **40367 / 864514248** | **32 passed / 0 failed** |
| `Lobby/LobbyHudNew.spec` | 24105 / 2556438346 | 26562 / 4096794575 | 19 / 0 (+1: the SPAWN test) |
| `UIKit/UiScreens.spec` | 16219 / 3723211850 | 17679 / 1558009653 | (24 screens + a z-order case) |
| `UIKit/Contracts.spec` | 16362 / 661775801 | 16450 / 722256149 | (24 screen names) |
| `UIKit/OpenWipe.spec` | 10815 / 2162886825 | 10920 / 1846610508 | (MatchmakingScreen never wiped) |

Filtered runs (Edit, task.spawn): **UIKit 130 / 0 / 1** (baseline 124 / 5: the 5 were the 24th key without its
template), **Lobby 565 / 0 / 1** (baseline 527 / 0; + this build's cases and mm-gm's), **Menus 169 / 0 / 2**,
**Loading 120 / 0** (after the gate change), Lobby/Matchmaking 32 / 0. After the follow-ups a Lobby run showed 566 / 1:
`Lobby/WeaponsScreen` "Select(itemId) fills the card" (a real-time `task.wait(0.8)` tween check, 0.674 vs 0.70) —
it passes 26 / 0 twice on its own: a load flake, not this build. After the 2026-10-21 Return hook: Loading 125 / 0; Lobby
565 passed / 3 failed with Studio NOT drawing (a 0.05 s tween probe stayed 0): LobbyDrips + LobbySpawnShine ×2, the known
real-time tween specs (not this build; Lobby was 565 / 0 while Studio drew). The full suite is the lead's.

## Verification

- Import checks: 11 sizes / 0 off / 0 overlaps / 0.00 px; inner 0.00 px; `figma_export/compare.jpg`.
- `smoke.lua`: the real controller (FreshRequire) on a clone with fakes, the whole flow (join → land → dock → switch →
  found → prepare → teleporting → wipe → show → phases → failed → cancel → refused) with 0 warnings. It found two binder
  bugs, fixed: the land preset `Banner.Land` was overwritten by the `:Land` method of the same name; the `Pose` UIScale
  lookup found the `Pose` frame (the dock never scaled).
- Edit-mode previews (non-Archivable clones in StarterGui, removed afterwards): `captures/banner_states.jpg` (B2 + B3
  hover, B6, B7 at +0.18 s with the lime band / ring / drops, B8, B4 at +0.12 s, B9 Solo, a refusal) and
  `captures/banner_land.jpg` (B1 at +0.04 / 0.12 / 0.20 / 0.36 / 0.60 / 0.92 s).

## Playtest recipe for the banner (the lead's; mm-srv's server DevBridge + this controller's client DevBridge)

1. Studio in front (RenderStepped drives the banner). Play; wait for the lobby (LoadingDoneAt).
2. SPAWN (or F): the Gamemodes screen opens with the lime wipe (`SpawnAction = "Matchmaking"`); pick 1v1 → the banner
   lands 0.17 s after the screen closes: 1V1 · MATCHMAKING... · 0:00, ticking. Open Loadout / Shop: the banner docks
   ×0.8 at the top; Back: it springs back. Hover the ✖ (×1.1 + white + jelly).
3. Server (Server datamodel): `game.ServerScriptService.Server.Services.MatchmakingService.DevBridge:Invoke("Queue",
   { QueueId = "Duels2v2" })` / `"Form"` (MATCH FOUND! → +1.2 TELEPORTING... → +0.9 the lime wipe → TeleportScreen →
   Joining at +3.0 → Notify MatchTrip Arrive: the banner is gone, ServerRole "Match", the Duel runs here → Return).
   `"Skip" { Seconds = 20 }` jumps a search's clock; `"FailTeleport" { Reason = "x" }` → Retry ×3 then TeleportFailed (the
   teleport screen's Failed wipe, the banner lands SEARCHING AGAIN... with the original time); `"FailReserve"`; `"State"`.
4. Client (Client datamodel): `game.Players.LocalPlayer.PlayerScripts.Client.Controllers.MatchmakingController.DevBridge`
   `:Invoke("State")` (model, view, banner, wipe, teleport flags, history) / `"Join" "Duels1v1"` / `"Leave"` /
   `"Press" "CancelBtn"` / `"Status" <QueueStatus>` / `"Found" <MatchFound>` / `"Notify" <payload>`.
5. Also: DevSolo (Studio): SOLO · STARTING... → TELEPORTING... (no MATCH FOUND!); a deployed player's join →
   LEAVE THE ROUND (red); TDM / CTF / FFA cards → TDM / CTF / FFA on the banner (arcade drop-in, `JoinInProgress`).

## Rollback (one switch each)

- Banner off: `StarterGui.UI.MatchmakingScreen` gui attribute **`Enabled = false`** (searches still run; no banner).
- SPAWN test off: `StarterGui.UI.LobbyScreen` attribute **`SpawnAction = "Deploy"`** (or remove it).
- Dock off: MatchmakingScreen `Dock = false`.
- Code: `before/` holds every touched script; the push manifests show the exact files.

## Unverified / for the lead

- **Not seen live**: no playtest from this session (the lead's). Unverified live: the land / dock while real menus open
  (UiScreens.Shown / Hidden timing), the gamepad Up link on a real pad, the 44 px touch area on a phone, the real
  `SplatWipe` + `TeleportScreen.Show` hand-off timing (hole onto 69), the `SetPhase("Failed")` + 0.65 s land, audio cues.
- **QueueStatus sequence assumptions** (asked mm-srv, no reply yet): Solo may send Searching or straight Found (both
  handled); arcade drop-ins go Searching → Found → Joining like Duels; `TeleportFailed` carries the original
  `SearchStartedAt`; the Studio trip sends `MatchFound.Teleporting = true` then Notify MatchTrip Arrive.
- **mm-gm:** the old TDM `Join` (`LobbyController:Spawn()` without options) would just reopen Gamemodes while
  `SpawnAction = "Matchmaking"`; their contract change makes that card queue instead (told them).
- `CompetitiveFill` is "Bots" today, so ADDING BOTS... never shows (by contract).
- No new client→server remote (RequestJoinQueue / RequestLeaveQueue already exist).
