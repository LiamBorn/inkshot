# The LobyHUD lobby is live (WIP place, 2026-10-12)

User request: "Now look at the plan and make this live in the Lobby & replace the old one".

The plan is `../lobby_hud_motion/PLAN.md` (preview https://claude.ai/artifact/C46Tw9JKGD8eoq8vnBBhtZ). No decision
row was answered, so **every recommendation (D1–D13) was built**, plus the user's two later calls:
- SPAWN's two drops drip while SPAWN is hovered or gamepad-selected.
- SPAWN is never "unavailable".

What "a player can always join" became in code:
- Between rotation rounds (results, the map vote, the next map loading) the server has no round to join, so today's
  lobby greyed SPAWN out.
- Now a press there is **queued**. The title says SPAWNING... and the player deploys the moment the next round lets
  them. F and gamepad X queue too (InputRouting `SpawnQueue`).

## What changed in Studio

| Where | Change | Checksum |
|---|---|---|
| `StarterGui.UI.LobbyScreen` | Now Figma **LobyHUD** (708:146), the import from earlier today plus the L1 template additions (below). Moved there by `make_live.lua`. | — |
| `StarterGui.UI.Drafts.LobbyScreen_Group367` | Today's previous lobby, parked (the rollback). | — |
| `StarterGui.UI.Drafts.LobbyHUDScreen` | Gone: it became the live screen (`../lobyhud_export/build.lua` + `build_l1.lua` rebuild it). | — |
| `…LobbyController.Screens.LobbyScreen` | Hands a screen with `Screen.Hotbar` to the new child binder `Hud`; Group 367 / 315 keep the old path. | 3782993642 (was 2811202850) |
| `…LobbyController.Screens.LobbyScreen.Hud` | **New**: the LobyHUD binder (same Binder interface + SetBadge / SetOwned / SetRoster / Step / CanQueue). | 1896576286 |
| `…LobbyController.Screens.LobbyScreen.Hud.Motion` | **New**: the pure motion maths (opening, quick, exit, hover, press, drip, idle, springs) on InkSplat. | 3997008438 |
| `…Controllers.LobbyController` | 3 in-function edits, no new top-level locals (it is at 199/200): `refreshScreens` and the lobby bind call `SetOwned(data.Owned)` (the Loadout badge); `refreshLobbyEntry` counts new, unowned bundles on sale and calls `SetBadge("Shop", n)`; `routingContext` adds `SpawnQueue`. | 1737492212 (was 795667034) |
| `…LobbyController.InputRouting` | `Context.SpawnQueue?`; Deploy is allowed on the lobby when `SpawnEnabled or SpawnQueue`. | 3177849923 (was 3563054584) |
| `ServerScriptService…DataService` | `flushSyncs` mirrors each synced view's `Stats.Wins` into the Player attribute `Wins` (the lobby's Players list). | 1354557420 (was 3072254915) |
| `ReplicatedStorage.Shared.Types.Keys` | `PlayerAttributes.Wins = "Wins"` (after the titles build's TitleId, kept). | 2304455971 (was 3540500733) |
| `ServerStorage.Tests.Lobby["LobbyHud.spec"]` | **New**: 14 tests (template, routing, SPAWN states + queue, badges, list, vote, gamepad, opening / exit, calm rest, drip, reduced motion). | 1275624390 |
| `ServerStorage.Tests.Lobby["LobbyScreens.spec"]` | Group 367 tests run on the live lobby while it is Group 367, else on the parked copy. | 835633452 (was 267507484) |
| `ServerStorage.Tests.Lobby["LobbyLayout.spec"]` | Players is a top element; the left-edge check uses Currency on LobyHUD; "come home" = PlayExit + EnsureRest replays the opening. | 3116334561 (was 1678073607) |
| `ServerStorage.Tests.Lobby["LobbySpawnShine.spec"]`, `["LobbyDrips.spec"]` | Run on the Group 367 plates (live or parked). | 1288924480 / 2152739382 (were 3020205923 / 1716747175) |
| `ServerStorage.Tests.UIKit["UiScreens.spec"]` | The authored-lobby contract accepts either layout: LobyHUD = hotbar buttons with Title + Badge.Count, SpawnBtn with Title + Keycap.Key, coin rows, Players.Row1. | 3332339467 (was 1993283063) |

Pre-change sources: `code/base/`. New sources: `code/new/`. Pushes: `tools/push.lua` with checksum guards
(`code/push_*.json`).

### Template additions (`build_l1.lua`, before the swap)
- `SpawnBtn.Keycap`: a copy of the match HUD's key cap (GameplayHUDScreen GrenadeKey.Keycap) with "F", on the jelly's
  top-right, centre (1079, 778), tilted −8°.
- `Screen.Scrim`: a dark UIGradient frame, transparency 1 → 0.68 from y 760 to the bottom; ZIndex 0.
- `Screen.LobbySettingsBtn`: a copy of the previous lobby's gear, at (1428, 110), ×0.8 size. The runtime chest
  button (LobbyBundleBtn) follows it to (1428, 270).
- `ShineMask` attributes on SPAWN's Body (`rbxassetid://132390267703731`) and on all five hotbar Bodies
  (`rbxassetid://79485265579580`, one shape). These are white silhouettes made from the import's pictures.
- Every GuiObject is still anchored 0.5, 0.5. The spec checks it.

## The binder (`LobbyScreen.Hud`)
- **Buttons:**
  - Loadout → Loadouts (it also marks the Loadout badge seen).
  - Shop → Shop.
  - Inventory / Pass → "coming soon".
  - Gamemodes → "coming soon", or reopens the vote while one runs.
  - + buttons → "coming soon".
  - Gear → Settings, with its K hint.
  - UiFx buttons with HoverScale / PressScale 1 and no selection ring: the binder draws the hover / selected look.
- **SPAWN:**
  - **Title:** SPAWN → SPAWNING... once pressed (stamped). It is never disabled or greyed out; a second press while
    deploying is ignored.
  - **Key cap:** the prompt's key (F / X / SQUARE…), hidden on touch.
  - **Queue:** between rounds, described above.
  - **Shine:** today's 0.8 s pass every 2 s (UiFx.Shine with the mask) while it can be pressed.
- **Badges:** they show real counts and hide at 0; "9+" above 9.
  - Shop = bundles on sale that are new and not owned.
  - Loadout = item/skin pairs gained since the Loadout screen was last opened. The baseline is the first profile
    this session, so it resets on rejoin.
  - Gamemodes = the vote's seconds while a vote runs.
  - Inventory / Pass have none (coming soon).
- **Players list:**
  - Everyone in the server, ranked by the `Wins` attribute, then by join order. Your row is yellow with a white
    ring (UIStroke `YouRing`).
  - Rows 1–6 are the authored rows, each kept by one player so it can slide. You always get the last row if you're
    further down.
  - Phones (screen under 500 px tall): ×1.45, 4 rows, top edge kept.
  - Kept under the top bar by `Common.fitScreenTopbar(gui, { "Screen.LobbySettingsBtn", "Screen.Players" })`.
- **Coins:** count up / down over 0.6 s as before. A gain also spins the coin, punches the bar ×1.06, flashes its
  rim and drops 5 gold droplets.
- **Gamepad:**
  - Selection starts on SPAWN, or on Gamemodes during a vote.
  - The hotbar is a row; up from any button goes to SPAWN; down from SPAWN goes to Shop (Gamemodes in a vote).
  - SPAWN: up → gear, left → the + column. Loadout: left → Coins +.

## Motion (`Hud.Motion`, stepped by one RenderStepped loop while the screen is enabled)
- **Kit timing:** InkSplat curves at TimeScale 4 for decoration (opening, events); feedback (hover, press, key
  sink, soon wobble) at full speed.
- **Writes:**
  - Sizes, offsets, rotations and a `LobbyMotion` UIScale per inner part, written only when they change.
  - UiFx buttons scale through Size, because they already have UiFx's UIScale.
  - No transparency writes on authored parts. Bursts, shines and falling drops are made on first use or at bind,
    so screen fades never record them.
- **Opening** (`PlayIntro`; the full one on first arrival and after a match, a quick 0.26 s pop when back from a
  menu), about 2.4 s:
  - hotbar plate;
  - jellies from the middle out, with bubbles, icon hop, title stamp and badge;
  - SPAWN with a lime burst and 8 droplets;
  - the coin bars from the left;
  - the heading from the right, rows springing in;
  - the gear.
- **Exit** (`PlayExit`, SPAWN pressed): hotbar buttons dry edges first, the sides slide off, SPAWN last; then today's
  deploy splatter. `EnsureRest` replays the opening after an exit that was taken back.
- **At rest only SPAWN moves:** a 1.6 % breathing squish, bubbles floating, swirls drifting, the shine. One badge
  nudge every 6 s; + button shines every 8 s.
- **Hover / selected:** the button lifts 8 px and grows ×1.1, the jelly wobbles, the bubbles drift out, the icon
  tilts, the title turns yellow, and one masked shine crosses the body. SPAWN gets ×1.06 and the same look.
- **SPAWN's drip:** while hovered / selected, Bubble6 then Bubble5 (half a cycle apart) stretch to ×1.6 from their
  tops, let a droplet fall behind the hotbar, snap back to ×0.78 and wobble. 1.4 s cycles; 0.3 s back to rest after.
- **Reduced motion:** no motion; the yellow selected title and the key cap stay.

## Verified
- Edit-mode try (`tools/try_hud.lua`) on a copy: 20/20 checks.
- Specs: Lobby 202/0, UIKit 117/0/1 skipped after the swap. The layout spec checks the new lobby at 7 screen sizes
  (16:9, 720p, 21:9, 4:3, a notched phone, narrow and small windows): inside the safe frame and clear of the top bar.
- Full suite after the swap: 4861 passed, 1 failed, 92 skipped. The one failure is
  Maps/TidewaterPlaza "TestingMap validates", which already failed before this build (unrelated).
- Live playtest (Studio, Studio profile, `live_lobby.jpg`, `live_spawn_hover.jpg`):
  - The lobby showed as LobyHUD after the loading screen: real coins 24,890, gems 0, the Players list (Liam, 10 wins:
    the Wins attribute arrived from DataService), a Shop badge of 1 (TestBundle is new), "Press F" on the key cap.
  - The gear sat left of the list with the chest button (NEW!) under it.
  - Hovering SPAWN, logged every frame for 9 s: the title turned yellow, SPAWN grew, the bubbles drifted out, and the
    left drop dripped in full cycles (x1.00 → 1.60 → 0.78 → wobble → again, about 1.4 s each). Falling droplets were
    on screen in 275 of 447 frames.
  - A SPAWN press deployed the player ("LiamBorn deployed on team 1") with no script errors in the log. The press
    wasn't mine: the user or a stuck mouse button.
  - The playtest was then stopped by someone else (likely the user testing), so the checks below are still owed.

- Peer playtests the same evening with the new lobby live, no errors from LobbyScreen.Hud / Hud.Motion:
  - the skin crate session ran 2 lobby-only runs (the lobby UI didn't overlap the crate VFX; the bundle card that
    pops on join is the showroom's existing behaviour);
  - the crosshair session ran a bot round: the deploy from the lobby worked and the match HUD showed normally.

## Live checks still owed
- Back from the Shop / Loadout: the quick pop. Returning after a match: the full opening again.
- The between-rounds queue live: a press during Loading / Voting deploys when the next round starts.
- Gamepad: selection starts on SPAWN, X on the key cap, a hover look on selection. Touch: no key cap, tap SPAWN.
- A real phone screen: the list x1.45 with 4 rows under the top bar.
- A second player in the list; a rank change; the Loadout badge after a purchase or crate.

## Rollback
`rollback.lua`: the LobyHUD screen goes back to `Drafts.LobbyHUDScreen`, and `Drafts.LobbyScreen_Group367` becomes
`LobbyScreen` again. No code change is needed: the binder feature-detects, and the other additions are harmless.
