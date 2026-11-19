# LobbyHUD — the Missions Panel, LIVE in WIP (2026-11-12)

The user: "Build it" (after "Add all the recommended picks to the plan": PLAN.md §14, ★ D28–D42 chosen). Figma:
"Missions Panel" `2062:140` + the user's `[Arrow]` `2079:337` in the LobbyHUDNewPolished1 copy `2062:38`.

## What is live now

| Instance | What |
|---|---|
| `StarterGui.UI.LobbyScreen` | the PLAY lobby + `Screen.Missions` (gui `MissionsSize = 1.25`, `MissionsPhoneSize = 1.75`; every other switch kept) |
| `UI.Drafts.LobbyScreen_PolishedNoMissions` | the lobby without the panel (rollback) |
| `LobbyScreen.HudMissions` (new) | the panel's binder (hosted by HudPolished like HudCorner) |

`Screen.Missions` (ZIndex 8, `LayoutDecor`; built by `tools/build_missions.lua`, 59 GuiObjects, every anchor 0.5, 0.5):
- `Dim` (phones: the 45 % dim behind the open drawer; a tap tucks it away)
- `Clip` (phones: clips the drawer at the safe edge)
  - `Panel` (345 × 464 design px = Figma (28, 312)–(373, 776); `Scale` UIScale = unit × MissionsSize × device). Parts in design px (Offset), so texts keep Figma's sizes and line breaks on every screen.
    - `Body` (slides away when tucked): `Backing`, `Daily` / `Weekly` { `Header` { Box, Title }, `Rows` }, `ViewAll` { `Splat`, `ViewAllBtn` (the bar picture), `Shine.Band`, `Label` }, `Fx`
    - `ArrowBtn` { `Shadow` (stays below), `Shape` (◀ open / ▶ tucked) }
- `Templates` { `DailyRow`, `WeeklyRow` }: Bg (UIGradient #34373A → #262829), Strip, Tag (rotated), Text (FredokaOne 13.7, 2 lines, `…`), Ring { Disc, Arc (101-frame sprite), Glow, Count }, Flood (the done colour + a dark copy of strip / tag / text), StripeClip.Stripe, Check (+ `Draw` UIGradient sweep)

Art (2×, `art/`, uploaded 2026-11-12; ids in `art/uploads.json`): backing 110500988880929, daily_header 136042129477331,
weekly_header 139523274057442, stripe_daily 72582813513851, check_daily 139147130021983, stripe_weekly 85023789911122,
check_weekly 104512437110061, viewall_bar 137755682925707, arrow_shape 133825773990719, arrow_blur 139155353186422,
ring_sprite 71158778018130 (704 × 640, 101 frames of 64 px), disc 80520407901525; the click splat is InkSplat.Art.Splats[1].
Made by `tools/prep_art.py` (the ring sprite, the disc, the arrow and its blur from the Figma path).

## The user's picks, as built

| Pick | Built |
|---|---|
| D28 / D29 the 3 most complete | `HudMissions.top`: finished first (unclaimed before claimed), then %, fewest left, the page's order. DAILY = MissionsController view's 6 dailies + Special[1] (Daily3); WEEKLY = QuestController's 3 weekly quests (paid on completion = claimed) + Special[2] (Weekly3) |
| D30 the % in the ring | sprite frame `floor(p × 100)`; the number counts with it |
| D31 the real text | the view's Title / quest Text in capitals, 2 lines then `…` |
| D32 MissionsSize 1.25 | gui attribute; TV × 1.12 (LayoutInfo.Factor, with the UI Scale setting) |
| D33 rows not buttons | only VIEW ALL and the arrow take input |
| D34 VIEW ALL | `actions.Open("Pass")` → PassScreen (Version Missions), which opens on CHALLENGES |
| D35 hover | ×1.04, up 2 px, one white shine pass; the pink stays |
| D36 since your last look | rings fill from the % last seen; a mission finished meanwhile plays M22 once its row lands |
| D37 phone | starts tucked away; the arrow (≥ 44 pt) opens a ×1.75 drawer over the dim; ◀, the dim or VIEW ALL closes it (not saved) |
| D38 pad | PLAY ◀ → VIEW ALL (the arrow when tucked); VIEW ALL ▶ PLAY, ▼ coins +, ▲ arrow; coins + ▲ → VIEW ALL / arrow |
| D39 reset | a new MissionsView.Day plays M24 |
| D40 chat | left as is |
| D41 no CLAIM marker | none |
| D42 remembered | Hidden setting `MissionsPanel` = "Open" / "Tucked" (SettingsController; saved on desktop presses only) |
| E17 click splat | the left end, #F25A7A, on click only |
| Motion | M18 open, M19 quick pop, M20 exit (also the Equip frame's focus step-back), M21 progress, M22 finish (fill → pop → flood → stripe → check → punch + 8 drops), M23 reorder, M24 reset, M25 VIEW ALL, M26 the arrow (0.42 s) — numbers in `HudMissions.Motion` = PLAN §14.6 |

Transparencies: only the module's own effects (dim, glow, splat, drops) and only between the screen's fades (Step's
alphaOk); everything else moves by position / UIScale / Visible. The panel is hidden while parked off-screen.

## Code (checksum = bytes / (h*31+byte) mod 2^32)

| Script | Now | Was | Change |
|---|---|---|---|
| `LobbyScreen.HudMissions` (new) | 43337 / 4131720238 | — | the binder + pure top / candidates / ringOffset / place |
| `LobbyScreen.HudPolished` | 117133 / 2898045874 | 114486 / 1675719551 | hosts HudMissions (Layout gets CoinsTop / Play / CoinsAdd after `relink`; Step gets AlphaOk; PlayIntro / QuickPop / PlayExit / SetFocus / Inspect / Destroy forwarded, pcall-guarded); `GetMissions()` |
| `Shared.Config.SettingsConfig` | 8062 / 3665448808 | 7480 / 2109582001 | Hidden field `MissionsPanel` (enum Open / Tucked, default Open) |
| `Shared.Types.Player` | 10676 / 3792432726 | 10422 / 2426852021 | `PlayerSettings.MissionsPanel` |
| spec `Lobby/LobbyHudMissions` (new) | see `code/specs/` | — | 13 cases: top rule + property loop, candidates, ring frames, template, M18 / M21 / M22 / M23 / M24 / M26 / D42 / D34, every screen (PC, 21:9, tablet, TV, two phones), rollback, Destroy |
| spec `InputCamera/Settings` | 9634 / 207318846 | 9532 / 2460578314 | `"MissionsPanel"` in CONTRACT_KEYS |

Local copies: `code/` (now), `before/HudPolished.lua` (was). Pushes: multi_edit (exact strings) + checksum both ways;
the spec renamed to `.spec` after creation (execute_luau can't parent into Tests). The live template got
`LayoutDecor = true` on `Screen.Missions` after the swap (the generic layout audit can't read a UIScale'd panel; this
spec checks every screen).

## Checks

- Smoke test (Edit, FreshRequire, a clone of the draft at 1920 × 1080): opening → the 3 + 3 rows with 80 / 40 / 35 / 33 %,
  progress 40 → 90 and a finish (Complete → Full), the arrow (Tucked saved, PLAY's ◀ → ArrowBtn), VIEW ALL → Open "Pass"
  + splat, phone 844 × 390 tucked (arrow 44 px), TV ×1.4 at y 226–854 clear of the coins.
- Specs: `Lobby/LobbyHudMissions` 17 / 0; `Settings` 328 / 0; after the swap `Lobby/LobbyLayout` 5 / 0,
  `Lobby/LobbyHudPolished` 31 / 0; `Lobby` 1102 / 4 / 1 and `UIKit` 142 / 3 / 1 before the LayoutDecor fix — the
  layout failure was this build (fixed), the other six (LobbyDrips, LobbySpawnShine ×2, UiFx Button ×2, UiFxOoze) time
  real frames and fail while Studio draws none (they also fail alone; `UiFx.Shine` fails with no lobby at all).
- **Not seen yet:** the Edit preview and the live playtest. Studio drew no frames (Edit: screen_capture timed out;
  Play: client viewport 1 × 1, 0 RenderStepped frames — the Mac's display was off), so the panel was never looked at in
  Studio. Owed: an on-screen look (PC, then the phone emulator and a pad), the live data (your Studio profile's
  missions), VIEW ALL → the Missions page and back, and the six real-time specs re-run.
- Shared Studio: the audit build ("Bug fix and cleanup", reference/audit_cleanup) holds `.studio_lock` windows; queue
  behind it for further pushes / playtests.

## Rollback

`rollback_missions.lua` (DRY by default): puts `Drafts.LobbyScreen_PolishedNoMissions` back as `UI.LobbyScreen`, parks
this one as `Drafts.LobbyScreen_PolishedMissions`. No code change needed: HudPolished binds no panel when the template
has no `Screen.Missions`. The swap: `swap_missions.lua`. The settings field is harmless when unused.

## On-screen check (2026-11-13, 03:32–03:40Z, after the lead's Studio restart; studio id 92e99a15-…)

The user: "Screen is on". Window taken under both locks (`reference/audit_cleanup/.studio_lock` + `.playtest_lock`).

- **Real-time specs with Studio drawing:** Lobby/LobbyDrips 2 / 0, Lobby/LobbySpawnShine 4 / 0, UIKit/UiFx (incl. Ooze)
  36 / 0, Lobby/LobbyHudMissions 17 / 0: the six earlier failures were the display being off.
- **Live playtest (PC, 1464 × 640):** your Studio profile's real missions — DAILY: WIN A CAPTURE THE FLAG ROUND 0, PLAY 2
  ROUNDS 0, COMPLETE 3 DAILY CHALLENGES 0 (all 0 %: fewest left first); WEEKLY: DEAL 2,500 DAMAGE 69, WIN 6 ROUNDS 33,
  GET 20 ASSISTS 15 — the same missions the Missions page lists. Real mouse: hover (lift + one shine, pink kept;
  `captures/live_hover.jpg`), the arrow tucks it away (▶ at the edge, `live_tucked.jpg`) and brings it back, the server
  profile then held `Settings.MissionsPanel = "Tucked"` (D42 saves), VIEW ALL splatted its left end and opened the
  Missions page on CHALLENGES (`live_missions_page.jpg`), BACK returned to the lobby with the quick pop (0.25 → 0.80 →
  0.74 = rest; `live_back.jpg`).
- **Found by looking, fixed in the template** (`captures/live_rest_before_fix.jpg` → `edit_fixed.jpg`):
  1. the row templates drew in the top-left corner (a Folder doesn't hide its GUI children): `Templates.DailyRow` /
     `WeeklyRow` `Visible = false` (clones are shown by the binder as before);
  2. VIEW ALL grew ×1.08 on hover: `ViewAllBtn` was an ImageButton, so `UiFx.BindAll` gave it its own ×1.04 hover on top
     of the panel's: it is now an ImageLabel `Bar` (ZIndex Splat 1, Bar 2, Shine 3, Label 4); the input stays the
     binder's invisible `Hit` button.
- Code: `HudMissions` 43414 / 2585944890 (finds `ViewAll.Bar`, falls back to `ViewAllBtn`); spec `Lobby/LobbyHudMissions`
  19375 / 2519278586 (the template case now checks the hidden row templates and that the only buttons are ArrowBtn and
  Dim). After the fix: LobbyHudMissions 17 / 0, LobbyLayout 5 / 0, LobbyHudPolished 31 / 0.
- **Still not seen on screen:** the phone drawer (emulator) and a gamepad's D-pad path (both spec-checked only).
