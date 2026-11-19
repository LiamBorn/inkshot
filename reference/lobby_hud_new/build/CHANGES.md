# LobbyHUDNew — LIVE in WIP (2026-10-19)

The request: "Go with the recommendations and import and implement everything for the new LobbyHUD 1. Make sure
everything is imported correctly so its scaled for Mobile, Console, and PC 2. Set the anchor point to 0.5 & 0.5
3. Go with all recommendations 4. Remove the current HUD and replace it with the new one", then "open up multiple
chats to speed this up". Plan: `../PLAN.md` (D1–D13, every one on its ★ recommendation).

**Status:** LIVE in WIP since 2026-10-19 (swap, full suite 6191 / 1 known / 93, live playtest passed; see the end).

## What is built

`StarterGui.UI.Drafts.LobbyScreen_LobbyHUDNew` is the LobbyHUDNew design (Figma InkShot LobbyHUDNew `1049:606`),
built by `template_v2.lua` from the checked import `Drafts.LobbyScreen_LobbyHUDNewImport`
(`../../lobby_hud_new_figma_export/README.md`). Its gui attribute is `Version = "LobbyHUDNew"`; the swap makes it
`StarterGui.UI.LobbyScreen` and parks today's LobyHUD (`Figma = "708:146 LobyHUD"`) as `Drafts.LobbyScreen_LobyHUD`.
The ScreenGui keeps the name `LobbyScreen`. Two new screens join at the same swap: **GamemodesScreen** (D1,
Gamemodes session, `../../gamemodes/build/CHANGES.md`) and **PassScreen** (D2, Pass session,
`../../pass_quests/build/CHANGES.md`): 21 → 23 registered screens. The three sessions worked from `CONTRACT.md`.

| Decision | Built |
|---|---|
| D1 Gamemodes opens the InkShot Gamemodes screen | Hotbar Gamemodes → `actions.Open("Gamemodes")` (LobbyFlow id → `GamemodesScreen`, ScreenPolicy Menu 45, open wipe). During a map vote it still opens the vote (title "Vote", the seconds on its badge). A screen that isn't there answers "Soon!" (`actions.Has`). |
| D2 Pass opens this week's quests | Pass → `actions.Open("Pass")` (→ `PassScreen`, Menu 39, open wipe): the Tab board's quests panel, filled by QuestController's own QuestPanel. |
| D3 keep the settings gear | `Screen.LobbySettingsBtn` (the live gear, copied) at the top-right corner (1836, 110) with its K hint; the Admin badge and the bundle chest anchor to it as before. |
| D4 drop the Players list | No `Screen.Players`; HudNew has no roster code (`SetRoster` kept as a no-op for the interface). `Wins` keeps syncing. |
| D5 "Loadout" title | The frame's title; gui `LoadoutTitle` ("Weapons" = today's). |
| D6 stand-by buttons: shake + "Soon!" | `Client.UI.SoonBubble` (new): ±10° shake 0.45 s, a dark "Soon!" ink bubble lands above the button and dries 1.35 s after the press. Coins +, gems +, party +. gui `SoonStyle = "Notice"` gives today's notice line back. |
| D7 focus step-back | While the Equip frame is open over the lobby (`actions.Focus` = `UiScreens:IsShown(EquipScreen)`): the bar sinks 200 px, coins slide 70 px left and shrink away, party and version shrink away, the scrim halves, SPAWN stays and pulses ×1.035 every 0.9 s; back in 0.25 s. gui `FocusStepBack`. |
| D8 goo trail | A soft ink puddle (art: puddle 96327984085665, gloss 82386097417223) between the bar and the buttons, in the hovered button's ink; two springs (lead k 520 / c 34, tail k 150 / c 20) stretch it like taffy, 66 px tall thinning up to 26 px. gui `GooTrail`. |
| D9 version line white 55 % | Template look; HudNew writes `LoadoutModel.version(PlaceVersion, your country, ping)` (ping every 1 s). gui `VersionStyle = "Frame"` = the frame's black 38 %. |
| D10 no SPAWN key cap | `SpawnBtn.Keycap` (the live one, kept at 50 px) is hidden; F / pad X still work; `Inspect().Prompt` still reports "Press F". gui `SpawnKeycap = true` shows it. |
| D11 phones ×1.2 under 500 px tall | The bottom group (party, SPAWN, bar, version) grows from the screen's bottom centre, the coins from their bottom-left corner. gui `PhoneScale` / `PhoneHeight`. |
| D12 real badge counts only | The frame's placeholder "2"s are hidden at bind; badges show what LobbyController sends (Shop, Inventory, Loadout, the "!" alert). Pass has none. |
| D13 gems row | Shown; reads 0 (no gems in the game yet). |

Motion (PLAN §4): the full opening on arrival / after a match (the bar rises 170 px, jellies splat in from the middle
out with ink rings and drops, SPAWN, the coin rows slide in and count up, the gear, the party slots, the version
line; ends < 2.6 s), the quick pop back from a menu, hover = the gamepad-select look (lift 8, ×1.1, yellow title,
wobble, bubbles out, one shine), presses with ink rings, SPAWN's breath / shine / drips (the cycle finishes after the
hover), SPAWN's press squash 1.1 × 0.86 + lime ring, "SPAWNING" with cycling dots, the faster queued breath / shine,
badges (drop in, punch ×1.32, "9+", dry away), coins (count-up on the binder's own clock, the coin flips twice, gold
ring, "+N" floats up), the exit (buttons drop edges first, the bar follows, coins slide out, SPAWN dries last).
Reduced motion (off game-wide): HudNew's reduced paths (no goo, no shines, instant step-back).

## Code (checksum = (h*31+byte) % 2^32)

| Module | Bytes | Checksum | What |
|---|---|---|---|
| `Client.UI.SoonBubble` | 11780 | 2466117761 | NEW: the "Soon!" bubble (D6), shared with the Gamemodes / Pass screens |
| `LobbyController.Screens.LobbyScreen.HudNew` | 69208 | 1843912681 | NEW binder (same interface as Hud + party, version line, goo trail, focus, phone) |
| `…HudNew.Motion` | 18189 | 2770181957 | NEW motion maths (Hud.Motion re-fitted + goo / focus / squash / drop / count) |
| `LobbyController.Screens.LobbyScreen` | 27613 | 4005114055 | was 27002 / 3782993642: gui `Version = "LobbyHUDNew"` → HudNew (else Hud as before) |
| `LobbyController.LobbyFlow` | 14966 | 1511953082 | was 14575 / 9499963: ids `Gamemodes` / `Pass`, one level above the lobby |
| `LobbyController.InputRouting` | 4197 | 1094005340 | was 4062 / 846563448: Back on Gamemodes / Pass |
| `Client.Controllers.LobbyController` | 112913 | 1231596728 | was 111146 / 3538448186: actions `Has` / `Focus`, `LobbyController:Spawn()`, `LobbyController.Defaults` (gamepad defaults of the new screens); no new top-level locals (194/200) |
| `Shared.Types.Keys` | 17568 | 2248711081 | was 17189 / 3837839135: `UiScreens.GamemodesScreen` / `PassScreen` (pushed at the swap) |
| `UiScreens.ScreenPolicy` | 10711 | 3425564763 | was 9997 / 2828751578: GamemodesScreen Menu 5 (45), PassScreen Menu −1 (39; 41-44 / 46+ are taken and orders must be unique), Pop, open wipe (pushed at the swap) |

Unchanged: `LobbyScreen.Hud` 58343 / 2193237845 and `Hud.Motion` 14068 / 3997008438 (they bind the parked LobyHUD:
the rollback). Local copies: `code/` (new / edited), `pull/` + `before/` (as pulled, 2026-10-19).

## Template (`template_v2.lua`, 11201 / 1159898826)

191 descendants (Frame 31, ImageButton 10, ImageLabel 68, TextLabel 24, UIStroke 29, …), **0 anchors off 0.5, 0.5**,
nothing marked LobbyRuntime, the standard `Scaler` kept. Gui: Enabled false, IgnoreGuiInset, DeviceSafeInsets,
Sibling, ResetOnSpawn false; attributes Version, Figma, FigmaNode, the switches (GooTrail, VersionStyle, SpawnKeycap,
LoadoutTitle, PhoneScale, PhoneHeight, FocusStepBack, SoonStyle) and the goo art ids. Added to the import:
ShineMasks (white silhouettes: SPAWN 137170343863179, jellies 79485265579580, `art/`), Categories above the runtime
goo trail, the hidden key cap, `Screen.Party` (native: Me + Headshot, InviteBtn + grey +), the Scrim and the gear
copied from the live screen (their NCD ids stripped).

## Specs

| Spec | Bytes | Checksum | Change |
|---|---|---|---|
| `Lobby/LobbyHudNew.spec` | 24105 | 2556438346 | NEW: 18 cases (template contract, dispatcher, routing + Soon fallback, stand-by, SPAWN + queue, badges, goo trail, focus, version, count-up, opening / quick / exit, reduced motion, a drawn clone for phone ×1.2 + the + reflow, motion maths) |
| `Lobby/LobbyHud.spec` | 18700 | 3163715663 | was 18376 / 3600430194: binds the LobyHUD design without a Version (live before the swap, `Drafts.LobbyScreen_LobyHUD` after) |
| `Lobby/LobbyFlow.spec` | 17841 | 2445354844 | was 16438 / 1905295956: + the Gamemodes / Pass flow and their Back key |
| `UIKit/UiScreens.spec` | 16219 | 3723211850 | was 15614 / 596138557: 23 screens; the LobbyHUDNew lobby has Party + Version instead of Players (pushed at the swap) |
| `UIKit/Contracts.spec` | 16362 | 661775801 | was 16288 / 206787921: 23 screens (pushed at the swap) |
| `UIKit/OpenWipe.spec` | 10815 | 2162886825 | was 10697 / 3497927495: the two new screens open with the wipe (pushed at the swap) |

Before the swap (TestRunner, Edit): `LobbyHudNew` 18 / 0; `LobbyFlow` 17 / 0; `UIKit` 129 / 0 (1 skipped);
`Lobby` 509 / 0 (1 skipped; it includes LobbyHud.spec on the still-live LobyHUD and LobbyHudNew.spec on the draft).
(Baseline at the start: Lobby 467 / 1 LobbyDrips, UIKit 127 / 2: timing flakes while Studio wasn't drawing.)

## Verified so far

- Smoke test (Edit, FreshRequire, a clone in StarterGui): dispatcher → HudNew; Loadout / Inventory / Shop open;
  Gamemodes / Pass "Soon!" without their screens, open with them; + and party "Soon!"; goo trail follows Shop → Pass;
  focus sinks the bar (117 px at that viewport's 0.585 px/design px) and comes back; deploy → exit drop.
- Edit-mode preview, `captures/`: `preview_rest.jpg` (the frame's layout, real badges 2 / 1, coins 2,229,879,
  gems 0, the gear + K top right), `preview_goo_trail.jpg` (Shop → Gamemodes), `preview_focus_stepback.jpg` (only
  SPAWN and the gear stay), `preview_phone_x1.2.jpg`. Found and fixed: the coin count-up ran on a TweenService tween
  that never moves in Edit (it read "0" after the opening there); it now runs on the binder's own clock.

## Rollback

`rollback.lua` (2233 / 3022324304; `DRY = true` until edited): `UI.LobbyScreen` (LobbyHUDNew) → `Drafts.LobbyScreen_LobbyHUDNew`,
`Drafts.LobbyScreen_LobyHUD` → `UI.LobbyScreen`. No code change: LobbyScreen.new binds Hud for a screen without the
Version, and Hud's Gamemodes / Pass say "coming soon" again; the Gamemodes / Pass screens stay registered, unused.
Don't use the 2026-10-12 `../../lobby_hud_live/rollback.lua` (it swaps in Group 367). `swap.lua` (3690 / 4187724838)
redoes the swap.

## Swap / tests / playtest

**Swap (2026-10-19, Edit, one recording each):** `push_swap.lua` (Keys, ScreenPolicy, UiScreens.spec,
Contracts.spec, OpenWipe.spec: every file matched its pull, `match, compiles`), then `swap_run.lua` (the `DRY = false`
copy of `swap.lua`, 3691 / 4239011015) after its dry run passed:
- `UI.LobbyScreen` (LobyHUD) → `Drafts.LobbyScreen_LobyHUD`;
- `Drafts.LobbyScreen_LobbyHUDNew` → `UI.LobbyScreen` (`LiveSince = "2026-10-19"`);
- `Drafts.GamemodesScreen_V2` → `UI.GamemodesScreen` (Gamemodes session: controller `GamemodesController`
  27065 / 2201809237, spec 18 / 0);
- `Drafts.PassScreen_V2` → `UI.PassScreen` (Pass session: controller `PassController` 30793 / 3412949528, spec
  22 / 0).
StarterGui.UI now holds 23 ScreenGuis = `#Keys.UiScreens`.

**Specs after the swap:** `UIKit` 129 / 0 (1 skipped); `Lobby` 527 / 0 (1 skipped: LobbyHudNew 18, GamemodesScreen
18, PassScreen 22, LobbyHud on the parked LobyHUD, LobbyLayout / LateScreens on the new live screen).
**Full suite** (Edit, after the swap): **6191 passed, 1 failed, 93 skipped** (146.7 s). The one failure is the known
`Maps/TidewaterPlaza > TestingMap validates without errors` (TestingMap's z-fighting / cylinder paint parts; it fails
the same way before this build).

**Live playtest (2026-10-19, Studio in front, ~13 fps, viewport 1132 × 640; TeamDeathmatch on TestingMap running):**

| Step | Result |
|---|---|
| Boot | `[UiTemplateService] … 23 screens`, `[UiScreens] bound 23 designer screen(s)`, preload 481 assets / 0 failed; Loader booted GamemodesController + PassController; the join bundle card popped (closed via DevBridge) |
| Lobby | DevBridge State: `Layout = "LobbyHUDNew"`, Cue Open, SPAWN Ready, `Prompt = "Press F"`, key cap hidden, shine Rest, coins 133,711, gems 0, your headshot, Loadout "!" alert, version "v0 (BETA) • United States • 7ms" (PlaceVersion is 0 in a local playtest). Capture `captures/live_lobby_rest.jpg`: the gear sits under Roblox's top bar at the corner, the Admin badge and the bundle chest beside / under it |
| Gamemodes | hotbar press → the lobby fades at 0.13 s → `GamemodesScreen` up at 1.27 s (open wipe); GamemodesController Bound / Shown / 1 entrance / 0 warnings; strip "Team Deathmatch on Testing Map • 9:06" + JOIN (`live_gamemodes.jpg`) |
| Back | BACK → the lobby at once with the quick pop (Cue Quick); Gamemodes gone at 0.19 s |
| Pass | hotbar press → `PassScreen` up at 1.30 s; PassController Bound / Registered / Shown, 3 quest rows (this week's real quests, reset countdown), 0 warnings (`live_pass.jpg`); **Backspace** closed it (InputRouting) |
| Soon! | coins + → the bubble exists ("Soon!", the + shaking); party + and gems + captured with the bubble held longer for the shot (`live_soon_bubbles.jpg`; timing put back after) |
| Join | Gamemodes → Team Deathmatch card → the lobby at 0.06 s → the Equip frame at 0.31 s → focus step-back 1.0 at 0.65 s (`live_equip_focus.jpg`: only SPAWN + the gear stay; the frame's hint line sits where the bar was) |
| Deploy | F → Equip confirm → `Deployed = true`, "SPAWNING" with cycling dots, Cue Exit (the drop), the match HUD at 0.74 s; server `[RotationService] LiamBorn deployed on team 2` |
| Home | L (QUIT MATCH) → `Deployed = false`, the lobby back with the full opening (Cue Open) (`live_back_from_match.jpg`) |
| Hover | a real mouse hover: lift, ×1.1, yellow title, bubbles out; goo trail visible under the hovered button (Goo On 1, at 612 = Gamemodes) (`live_hover_goo.jpg`; the input tool's mouse landed one button right of its target) |
| Logs | client + server: no errors from this build (only Roblox UIBlox warnings, a missing core asset 81504106 that nothing in the place references, and the pre-existing 203785492). The playtest was then stopped from outside (not by this session) after every step above |

Nothing was spent on the Studio test profile (no purchases, crates or items); the short TDM deploy may have added a
little XP there.

## Not done / open

- **Gamepad and touch on a device:** links and touch sizes are in code + specs (phone ×1.2 checked on a drawn clone and
  in the Edit preview); no device or controller session yet. A second player, a full between-rounds queue live (the
  spec covers it) and the vote-time Gamemodes title live were not seen.
- **Gems** don't exist yet (the row reads 0); coins / gems / party **+** stay "Soon!" until those features exist; the
  party slot shows only you.
- **Gamemodes (user's call, from its session):** the design's second header also reads "COMPETITIVE" (its cards say
  ARCADE); there is no CTF card (CTF rounds show on the Team Deathmatch card's strip); SoonBubble's ±10° shake also
  shakes the big cards (`{ Shake = false }` exists).
- **Pass:** a real Season Pass needs its own design; "Done!" is hard to read on the full lime bar (quest panel code,
  same on the Tab board).
- The "Soon!" bubble over the gems + briefly covers the coin counter (1.7 s).
- The version line reads `v0` in local Studio playtests (PlaceVersion 0); published servers show the real version.
