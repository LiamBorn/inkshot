# ul-lobby: the top bar's Update List button, the route and the join pop (2026-11-11)

Session **ul-lobby** of the Update List build (lead: "Updatelist frame UI plan"; contract `../CONTRACT.md` §3–§4; plan
`../../PLAN.md` §2, §4, §8 D1, D2, D14, D22, D23). Edit-mode pushes only; no playtest, no full suite.

## Files here

| Path | What |
|---|---|
| `before/` | exact copies of the live sources before this session (checksums = `ServerStorage.UpdateList_Rollback.<Name>_before`; BundleCard.spec had no snapshot: its copy is here) |
| `after/` | the sources after this session's hunks (what Studio must hold; checked by checksum after each push) |
| `patch.py` | every hunk (exact string, single match) — `python3 -I patch.py` rebuilds `after/` + `hunks.json` from `before/` |
| `hunks.json` | the same hunks as multi_edit edits + before / after lengths and checksums |
| `push/*.splice.lua` | the spec pushes (dotted names can't go through multi_edit): checksum-checked splices + loadstring + UpdateSourceAsync |
| `check/check_live.lua` | READ-ONLY Studio check (Edit): each script's length / checksum, EXACT vs `after/`, and how often each of my hunks is there (each must be 1); `python3 -I check/gen_check.py` rebuilds it from `hunks.json` |

Checksum = `(h * 31 + byte) % 2^32` over the UTF-8 source.

## Scripts touched (before → after: length / checksum)

| Script | Before (= rollback snapshot) | After (live, verified) | How |
|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyFlow` | 18461 / 1092999667 | **18795 / 3072827172** | multi_edit, 3 hunks |
| `…LobbyController.Screens.MonetizationPackScreen` | 28323 / 2062626853 | **31486 / 3225446610** | multi_edit, 6 hunks |
| `…Controllers.LobbyController` | 131762 / 302032660 | **139617 / 1148292374** (mine alone: 139424 / 3518075524) | multi_edit, 6 hunks |
| `…LobbyController.Screens.LobbyScreen.HudCorner` | 94079 / 54016359 | **95626 / 2084974259** | multi_edit, 4 hunks |
| `ServerStorage.Tests.Lobby.LobbyFlow.spec` | 23284 / 2223953146 | **25298 / 3536972346** | splice (`push/LobbyFlow.spec.splice.lua`) |
| `ServerStorage.Tests.Lobby.LobbyHudCorner.spec` | 52287 / 1491930980 | **56504 / 3461501293** | splice |
| `ServerStorage.Tests.Lobby.BundleCard.spec` | 16259 / 3336372450 (no snapshot: `before/BundleCard.spec.lua`) | **20743 / 2165426281** | splice |

**LobbyController note:** the Shop v2 lead ("Splatoon Page InkShot frame") pushed one hunk into `shopFinal()` (accept the
gui Version "ShopPage") in the same minute as mine. Live = my after + exactly their hunk (rebuilt locally in
`after/LobbyController.with_shopv2.lua`: 139617 / 1148292374 = live). Both intact; they were told the combined checksum.
A rollback of LobbyController from `UpdateList_Rollback.LobbyController_before` would also remove their `shopFinal()`
hunk: undo mine with the reverse hunks instead (swap old / new in `hunks.json`).
**Later (17:50):** the Shop v2 lead added 3 more hunks (the GiftReceived branch, `showGiftToast`, a new field
`LobbyController.shopGiftName` above `soonRoute`): live LobbyController = **142065 / 678543562**. Pulled again
(`live/LobbyController.live.lua`, checksum-exact): each of my 6 hunks is still there exactly once, it compiles, and
`rollback/undo_LobbyController.lua` would leave 134403 / 2991278138 (the before + the Shop v2 hunks only).
**After the Studio restart (2026-11-12 00:06Z):** the Shop v2 lead added one more hunk (an early return in
`onStoreNotify` for Offer / Shop-page gifts): live LobbyController = **142348 / 3139991**, still with each of my 6 hunks
exactly once (see "Re-check after the Studio restart" at the end).

Every push was compile-checked in Studio (`loadstring` of the live source) and checksum-checked against `after/`.

## What changed

**HudCorner** (`…LobbyController.Screens.LobbyScreen.HudCorner`), 4 hunks:
- `Labels.News = "Update List"` (D1); the key, `NewsBtn` and its icon stay `News`.
- `HudCorner.NewsRoute = "UpdateList"` and `HudCorner.openRoute(actions, route)`: the lobby's `actions.Has(route)` must answer
  `true` and `actions.Open(route)` must not answer `false`; no `Has`, `Has` false / erroring, `Open` false / erroring = false.
- `pressTop`: `News` → `openRoute` → result `"route"` (the screen opens with its SPAWN wipe; the bar stays open); otherwise
  today's shake + "Soon!" (D23 and the rollback). Touch and pad paths are unchanged (the same `pressTop`).
- Header comment updated.

**LobbyFlow**, 3 hunks: `ScreenNames.UpdateList = "UpdateListScreen"`; `open()` puts "UpdateList" one level above the lobby
like Party / Inventory / Gamemodes / Pass (never twice; another menu replaces it; Back returns to the lobby); the ScreenId
comment.

**LobbyController**, 6 hunks (no new top-level locals: module fields only):
- The lobby binder's `Open`: `"UpdateList"` → `LobbyController.openUpdateList("TopBar")` (returns its boolean); other
  screens unchanged (`return nil` added).
- The lobby binder's `Has`: `"UpdateList"` → `LobbyController.updateListReady()` = the route + its bound screen
  (`UiScreens:Get("UpdateListScreen")`) + `Controllers.UpdateListController` there with its `Enabled` attribute not false
  + `ReplicatedStorage.Shared.UpdateLogModel.latest() > 0` (D23).
- `LobbyController:OpenScreen(screen, opts?)`: `opts.Wipe = false` → this open plays no SPAWN wipe (module field
  `NoWipeOpen` read by `showScreen`, cleared after the dispatch even on an error). Used by the controller's Source "Join".
- `showScreen`: `Wipe = if back or LobbyController.NoWipeOpen == screen then false else nil`.
- New module fields after OpenScreen: `UpdateListPop` (state), `updateListController()` (lazy require, pcall),
  `updateListOn()`, `updateListLatest()`, `updateListReady()`, `openUpdateList(source)` (`controller:Open({ Source })`,
  false = not opened), `updateListStep(now, popupContext, cardPending)` (D14) and `updateListPoll` (its pcall, warned once).
- `stepShowroom`'s popup poll: `updateListPoll` runs first; its answer goes into the bundle card's context
  (`ctx.UpdateList`), so the card waits while the Update List is open or still owed.
- `showroomState` (DevBridge "State"): `UpdateListPop` = { Pending, Tries, MaxTries, Reason, Result, Warned }.

**MonetizationPackScreen** (`…Screens.MonetizationPackScreen`), 6 hunks: `PopContext.UpdateList: boolean?`; reason
`"UpdateList"` (= Wait) right after the card's "Away" check; `export type UpdateListContext`; pure
`updateListReason(ctx)` / `updateListDecision(ctx)` — "Done" | "TripBack" | "Off" (no controller / Enabled false) |
"Empty" (D23) → Skip at once; "Away" (the card's own gate: in a round, another menu, busy incl. the loading screen, intro
not played) | "Unknown" (profile or screen not there, up to KnownWait 8 s) → Wait; "Unbound" | "Seen"
(`ShouldAutoOpen()` false) → Skip; else "Show". Header comment.

## The join pop (D14), how it runs

Every 0.25 s (`POPUP_POLL`) while this join's Update List pop or bundle card is owed: build the gate from the bundle card's
own `popupContext` (+ the controller, the screen, `latest()`), with `Known` = this client's profile (`synced.Source ~=
"None"`, LobbyController's PlayerDataSync copy) in for `Settle` 0.5 s — not the card's "profile or store catalog", because
`ShouldAutoOpen()` answers false until the profile (LastSeenUpdate) is in (ul-data / ul-screen, relayed by the lead);
up to KnownWait 8 s without it, then it asks anyway. Ask `controller:ShouldAutoOpen()` only when everything else says
Show; Show → `openUpdateList("Join")` (the controller → `OpenScreen("UpdateList", { Wipe = false })`), retried up to
12 polls if `:Open` answers false; Skip → logged `join Update List skipped (<reason>)`. The bundle card's decision runs
after it in the same poll with `UpdateList = <still owed or controller:IsOpen()>`, so it waits; once the Update List
closes, the lobby's intro replays (its `lobbyIntroAt`) and the card pops after it (never stacked).

## Rollback

- **No code change:** the controller's `Enabled = false` attribute → `Has("UpdateList")` is false → News shakes and says
  "Soon!" again, and the join pop is skipped ("Off"); the bundle card pops as before.
- **Code:** `rollback/undo_<Script>.lua` (one per script, generated by `rollback/gen_undo.py`): each puts this session's
  hunks back in reverse order (every new string must be found exactly once), keeps any other session's edits, compiles,
  then writes with UpdateSourceAsync. Dry-run locally: undo(after) == before byte for byte for all 7, and on
  LobbyController with the Shop v2 hunk it keeps theirs (131955 bytes). Prefer these to the `_before` snapshots for
  LobbyController (the snapshot predates the Shop v2 `shopFinal()` hunk).

## Not changed (and why)

- `InputRouting`: Back / TabPrev / TabNext stay off for "UpdateList", so the keys pass to the controller's own CAS 3102
  bindings (Party's pattern). No change needed.
- `HudPolished`: not touched.

## Still needs the live screen + UpdateListController (lead's playtest)

At push time `Controllers.UpdateListController` did not exist yet (ul-screen), so live News still says "Soon!" ("Off").
Once it is pushed with `Enabled` on:
1. Top bar: gear → Update List → the screen opens with the SPAWN wipe (D2); the pill reads "Update List"; pad A and a
   touch tap do the same; `Enabled = false` brings back the shake + "Soon!".
2. Join pop (D14): on a join with `latest() > LastSeenUpdate`, after the loading screen and the lobby's intro, it opens
   with NO wipe (`OpenScreen("UpdateList", { Wipe = false })`) before the bundle card; the card pops after it closes
   (lobby intro replays, then INTRO_TIME). A second join after closing: no pop (`Reason = "Seen"`). Studio stand-in for a
   trip back: LocalPlayer attribute `BundlePopArrival = "Return"` → `Reason = "TripBack"`, no pop.
3. Read it on the client: `LobbyController.DevBridge:Invoke("State")` → the showroom part's `UpdateListPop`
   ({ Pending, Reason, Result, Tries, ProfileAt }); log lines `join Update List opened (Update N)` /
   `join Update List skipped (<Reason>)`.
4. Back / Q / E / LB / RB while it is shown are the controller's (CAS 3102); the lobby's InputRouting is unchanged.

## Not mine, seen on the way

- The Shop v2 lead edited `HudPolished` after the Update List snapshot (3 hunks around `openShopAtPacks(which)`):
  114245 / 2086540522 → 114486 / 1675719551. `UpdateList_Rollback.HudPolished_before` would now wipe theirs too.

## Pushed

All 7 scripts at the "After" checksums above (17:35–17:44 local); verified again by the spec runs below.

## Tests (Edit mode, `.studio_lock` held, `RunDetailed` in `task.spawn`, results from the Studio log)

- **`Roots = { Tests.Lobby }` (all 43 Lobby specs, 22:46Z): 872 passed, 3 failed, 0 skipped (57.6 s).** Every case of
  `LobbyHudCorner` (incl. the 2 new), `LobbyFlow` (incl. the new UpdateList route case), `BundleCard` (incl. the 2 new
  D14 cases), `LobbyHudPolished`, `LateScreens`, `LobbyCamera`, `MissionsRouting` passed. The 3 failures are frame-driven
  specs while Studio was not drawing (RenderStepped 0/s, Heartbeat 60/s, measured right after):
  - `LobbyDrips > the bound lobby shows the droplets at rest and drips only the hovered plate` (spec:124, the drip's
    ease back to rest: 1.329 vs 1);
  - `LobbySpawnShine > the bound lobby sweeps a band across SPAWN …` (spec:103) and `… UiFx.Shine: Mask shapes the band …`
    (spec:139): the sweep never moved (-1).
  Neither touches the code changed here (UiFx drips / shine on the SPAWN plate); re-run `LobbyDrips` and
  `LobbySpawnShine` with Studio drawing.
- **`Roots = { Tests.Loading, Tests.UIKit }` (22:47Z): 254 passed, 3 failed, 1 skipped** — `Loading/LoadingGate`
  (requires LobbyController), `UIKit/Contracts`, `UIKit/OpenWipe`, `UIKit/UiScreens` all passed. Failures, the same
  class: `UiFx > Button (detached, reduced motion) > hides a button's drips at rest …` (spec:313), `… animates hover,
  leave, click …` (spec:366, 1.1 vs 1), `UiFxOoze > … comes back when left` (spec:139, 1.327 vs 1).
- **`Roots = { Tests.Hud }, Filter = "HudData"`: 20 passed, 0 failed.**
- **Why the 6 fail:** Studio was not drawing (RenderStepped 0/s, Heartbeat 60/s); a plain 0.3 s TweenService tween on a
  NumberValue was still at 0.000 (Playing) after 0.6 s. UiFx animates with TweenService. The memory's "not-drawing tween
  flakes"; none of them load code changed here except through the bound lobby, whose other 800+ cases pass.
- Lock released 17:48 local. No playtest, no full suite.

## Re-check after the Studio restart (2026-11-12, 00:06Z)

The WIP place closed at 23:45Z (Team Create disconnect under memory pressure); the user reopened it (new studio_id
`8d7e5f7d-daa4-4bd0-af28-cbbbd5dfb9f4`). Studio's MCP link then dropped once more at 00:01:18Z (Studio log: the
websocket to `localhost:13469/studio` failed, 7 s after a second StudioMCP bridge started at 00:01:11Z) and came back
by itself at 00:05:49Z; no session could reach Studio in between.

`check/check_live.lua` (read-only, Edit mode, one call) then gave:

| Script | Live (length / checksum) | vs `after/` | My hunks present |
|---|---|---|---|
| HudCorner | 95626 / 2084974259 | EXACT | 1, 1, 1, 1 |
| LobbyFlow | 18795 / 3072827172 | EXACT | 1, 1, 1 |
| LobbyController | 142348 / 3139991 (= the Shop v2 lead's figure) | shared file | 1, 1, 1, 1, 1, 1 |
| MonetizationPackScreen | 31486 / 3225446610 | EXACT | 1, 1, 1, 1, 1, 1 |
| LobbyHudCorner.spec | 56504 / 3461501293 | EXACT | 1, 1, 1, 1, 1 |
| LobbyFlow.spec | 25298 / 3536972346 | EXACT | 1 |
| BundleCard.spec | 20743 / 2165426281 | EXACT | 1 |

Everything survived. Each LobbyController hunk is there exactly once, so `rollback/undo_LobbyController.lua` still
applies and keeps the Shop v2 lead's hunks. Nothing was pushed, no specs were run.
