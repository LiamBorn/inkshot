# Gamemode Selector build: lead's changes

Build of `reference/gamemode_selector/PLAN.md` (the user, 2026-11-13 ~21:05Z: "look at the plan and add it to studio.
Open up multiple chats/worktrees to speed up the process"). Rules: `../CONTRACT.md`. Every checksum: `../CHECKSUMS.tsv`.
Studio id `d15df2d4-3fd3-4fd7-b01c-a0f98ab0474f`. Checksum = `(h * 31 + byte) mod 2^32` over every byte.

## Live in WIP

| When (UTC) | Script | Before | After | What |
|---|---|---|---|---|
| 21:38 | `Client.Controllers.GamemodesController.GamemodesMotion` | new | 18682 / 1228300478 | PLAN §5 / §5a / §5b as data + a Step-driven value clock (`code/GamemodesMotion.lua`) |
| 21:39 | `Client.Controllers.GamemodesController.GamemodesLayout` | new | 9379 / 4294273325 | PLAN §6 device layouts + board geometry (`code/GamemodesLayout.lua`); PC / Console scale about the screen centre (as the preview) |
| 21:41 | `Client.Controllers.LobbyController.LobbyFlow` (audit-lobby-ui's file; told it) | 18795 / 3072827172 | 19401 / 1317661359 | D22: `LobbyFlow.PartyOverGamemodes = true`; Party opened while Gamemodes is on top stacks over it, Back returns to Gamemodes. Lobby/LobbyFlow 20 / 0 after. Not in any audit rollback. |

Checks: both modules compile and require (FreshRequire); the clock's press trace 1 → 0.96 → 1.05 → 1, the Selected pop
peaks 1.015 (0.85 → 1 RobloxBack), timers fire; Layout.fit for PC 1920×1080 / 2560×1080 / 1024×768, Console (1.008,
centre 686.66), Tablet 1024×768 (1.4257), Phone 750×369 safe area (content 0.5429 px per design px, top at 70).

## Ready, not applied

- **Dispatcher** (`before/` → `after/GamemodesController.lua`, `dispatcher_hunk.txt`): 46469 / 2344598069 (audit-lobby-ui's
  round-4 perf window, live 21:3xZ) → 47061 / 393947207. In `binderModule(gui)`: gui `Version == "GamemodeSelector"`
  → the child `GamemodesSelector` (falls through on a load failure). Waits for audit-lobby-ui's Remove Ranked hunks (it
  may prefer to apply it itself).
- **Swap** `swap.lua` (2074 / 1316406541) / `rollback.lua` (2076 / 66159359), dry copies in `dry/`: UI.GamemodesScreen
  (Version InkShotGamemodes) → Drafts.GamemodesScreen_Minimal; Drafts.GamemodesScreen_Selector (Version
  GamemodeSelector) → UI.GamemodesScreen (Enabled / ResetOnSpawn / DisplayOrder copied). One ChangeHistory recording;
  every precondition checked first.

## Peer state at the start

audit-lobby-ui's round-4 perf window landed ~21:36Z (GamemodesController 46469 / 2344598069, GamemodesMinimal 48638 /
3297024529, MatchmakingController 46499 / 4242150175, MatchingBar 55458 / 3993987339, PartyScreen 42192 / 1427682608,
PartyToast 23233 / 2365296761). Still to come from the audit: Remove Ranked (GamemodesModel, GamemodesMinimal, the InkShot
binder, the two Gamemodes specs, LaunchCheck), ~22:30–23:15Z.

## 22:01–22:04Z: the binder's close hooks + the dispatcher (all additive; today's binders unaffected)

| Script (audit-lobby-ui's; its OK 21:5xZ) | Before | After | What |
|---|---|---|---|
| `LobbyController` | 145796 / 481068313 | 146966 / 1998940116 | runAction "Back" asks `LobbyController.GamemodesCall("HandleBack")` while GamemodesScreen is shown (the PassCall pattern) + the `GamemodesCall` field |
| `GamemodesController` | 46469 / 2344598069 | 47807 / 3192859517 | dispatcher (gui Version "GamemodeSelector" → child `GamemodesSelector`); FoundHold asks `:HandleBack()` first; public `:HandleBack()` |
| `MatchmakingController` | 46499 / 4242150175 | 46913 / 3272771336 | env Menus / Under skip a gui whose attribute `Leaving == true` (E7: the bar lands at the close's 0.04 s) |

Exact text: `../binder/HUNKS_FOR_LEAD.md` + `dispatcher_hunk.txt`. All compile. Specs after (22:04–22:07Z, Studio slow):
Lobby/Gamemodes 48 / 0, Lobby/Matchmaking 32 / 0, Lobby/LobbyFlow 20 / 0, Lobby/LobbyHudPolished 31 / 0,
Social/PartyClientR2 16 / 0.

**Rollback:** `rollback_hunks.lua` (8006 / 2606610583; `dry/` = check only) reverses these three + LobbyFlow by exact
reverse hunks, gated on the after-checksums, all or none (proved locally: the reverse gives the before files byte for
byte). It must run BEFORE audit-lobby-ui's `rollback.lua` (gated on the before-checksums; latest first).

| 22:48 | `GamemodesLayout` v3 | 9379 / 4294273325 | 10534 / 3147503008 | Figma geometry (cards top 454, squares 100 / 8 / 854, header lines 2 px, stars 814.1 / 1107) + the template text sizes and centres (gs-import) |

## 23:15Z THE SWAP (LIVE in WIP)

`swap.lua` run in one ChangeHistory recording ("Gamemode Selector live"): `StarterGui.UI.GamemodesScreen` (Version
InkShotGamemodes: the InkShot board + the Lobby Minimal frame) → `StarterGui.UI.Drafts.GamemodesScreen_Minimal`
(attribute ParkedSince); `Drafts.GamemodesScreen_Selector` (Version GamemodeSelector, 281 descendants, FoundChip 126)
→ `StarterGui.UI.GamemodesScreen` (attribute LiveSince; Enabled / ResetOnSpawn / DisplayOrder copied). The template was
MOVED (no Draft copy left): later template edits go to UI.GamemodesScreen.

Specs on the swapped place (23:15–23:17Z): Lobby/Gamemode 236 / 1 (the one: GamemodeSelector.spec's stale FoundChip 116
expectation, gs-specs' fix ready), UIKit/UiScreens 16 / 0, UIKit/OpenWipe 10 / 0, UIKit/Contracts 12 / 0,
Core/Contracts 10 / 0, Loading/TeleportScreen 9 / 0, Lobby/LobbyFlow 20 / 0, Lobby/Matchmaking 32 / 0,
Lobby/LobbyHudPolished 31 / 0, Lobby/LobbyHudNew 19 / 0, Social/PartyClientR2 16 / 0, Audit/Lobby 70 / 0.

23:17Z `GamemodesLayout` v4 (10534 / 3147503008 → 10633 / 2143697804): CHIP.Found 126.

**Rollback, in order:** 1. `rollback.lua` (UI.GamemodesScreen ← Drafts.GamemodesScreen_Minimal; the selector back to
Drafts.GamemodesScreen_Selector); 2. only if the scripts must go too: `rollback_hunks.lua` (LobbyController,
GamemodesController, MatchmakingController, LobbyFlow; before audit-lobby-ui's rollback). The new modules
(GamemodesSelector + children, GamemodesMotion, GamemodesLayout) are inert without the template.
