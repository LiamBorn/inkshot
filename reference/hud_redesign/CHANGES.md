# Gameplay HUD redesign: what was built (2026-10-11)

**LIVE in WIP since 2026-10-11.** The user approved every recommendation in PLAN.md (D1–D12) and asked to leave the
"+p" points feed alone, since another task owns it. The redesign was built by five parallel helpers on local copies,
then merged and pushed with checksum guards. It went live once a bot-round playtest passed.

## Template
- **Live:** `StarterGui.UI.GameplayHUDScreen` is the redesign: 913 descendants, attribute `Redesign = true`.
- **Backup:** today's HUD is parked at `StarterGui.UI.Drafts.GameplayHUDScreen_PreRedesign` (799 descendants).
- **What's new in it:**
  - key-column `Pill`s, 30 px labels and 36 px caps;
  - Goal/Mode text at 30 px;
  - Abilities at ×0.85, bottom kept at y 1066;
  - `YouRing` / `YouRingEdge` on every roster card;
  - `Overlays`, a sibling of `Screen`, holding `TopScrim`, `BottomScrim` and `LowHealthEdge` (with Left/Right/Top/Bottom).
- **Scripts:** `code/template/` has `build_draft.lua`, `make_live.lua` (ran), `rollback.lua` (undoes the swap),
  `probe.lua`, the captures and `NOTES.md`.

## Scripts (Studio checksums)

| Script | Before | After |
|---|---|---|
| MatchHud.HudMotion (new) | — | 3916907438 |
| MatchHud.HudKeycaps (new) | — | 2172978915 |
| MatchHud.Screens.GameplayScreen | 1205184646 | 736989354 |
| MatchHud.Screens.HudCallouts | 1789713235 | 382289902 |
| MatchHud.Screens.AbilityBar | 3998900689 | 611992985 |
| MatchHud | 2390843645 | 3499228147 (the points-feed hooks are intact) |

- **Untouched:** CombatTextScreen and the PointsFeed.
- **Feature gate:** every change is behind the screen's `Redesign` attribute, so the parked screen still works.

## Specs

| Spec | Before | After | What |
|---|---|---|---|
| Hud/HudRedesignTop.spec (new) | — | 1695365668 | |
| Hud/HudRedesignAim.spec (new) | — | 1414332905 | |
| Hud/HudRedesignCallouts.spec (new) | — | 2643324545 | |
| Hud/HudMotion.spec (new) | — | 2768751351 | |
| Hud/HudCues.spec (new) | — | 2600178207 | |
| Hud/HudScreens.spec | 701690968 | 1274958630 | the feed's 4 rows; white spare guns; the gun name's stamp |
| Hud/HudPolish.spec | 4183999129 | 1475797655 | key column read from the row; call-out / pill timing |
| CrossPlatform/TouchLayout.spec | 233089544 | 2107730914 | `>=` on the mode label's bounds |
| Quests/QuestBurst.spec | 216768262 | 1997687098 | the quest call-out's kit timing on the redesign (steps until each state, bounded); classic timings unchanged |

- **Results with the redesign live:** Hud 273 / 0, UIKit 116 / 0, CrossPlatform 82 / 0, Quests 77 / 0.
- **Full suite with the redesign live:** 4480 passed, 3 failed. That was TestingMap (already failing) plus the two QuestBurst timing tests, which were fixed above.
- **Full suite before the swap:** 4476 passed, 7 failed. The 7 were the usual tween-timing flakes while Studio isn't
  drawing (LobbyDrips, LobbySpawnShine ×2, UiFx Button ×2, UiFxOoze) plus the TestingMap map check, which was
  already failing.

## Merge fixes
1. A2's HudMotion lookup now uses `_hudMotion`. `_motion` already meant MotionStyle.
2. The minimap holds still on touch, because MobileController measures it.
3. The M cap's Position is only written while the MAP pill moves; at rest it belongs to HudKeycaps.
4. The enemy-ink border's fade starts on the frame you step into enemy ink, with no one-frame lag.

## Playtest (bot round, TDM on Tidewater, 2026-10-11)
- **Errors:** none. MatchHud and the screens stayed clean.
- **Match start:** cue `Intro:Uncovered`, fired when the deploy cover cleared. The frame log shows the timer, health,
  weapons, map and cards landing and settling at 1.
- **Hits:** 3 × 50 damage. LowHealthEdge showed and pulsed, with transparency between 0.40 and 0.51.
- **Splat:** the death screen took over.
- **Respawn:** cue `Reland`.
- **Special ready:** the pill landed and droplets flew off the icon.
- **Other parts:** grey X cards, the ring on your card and white spare guns were all seen live.
- **Captures:** `code/template/captures/` plus the session's screenshots.
- **Studio test profile:** the playtest wrote to it, with autosaves; live profiles were not touched.

## Rollback
- **Template:** run `code/template/rollback.lua` in Edit mode. It moves the parked screen back and the redesign into
  Drafts.
- **Scripts:** without `Redesign` on the screen they behave as before. To restore them fully, push the
  `code/base/*.lua` sources at the checksums above.

## Known follow-ups
- **Not built:** the plan's 0.7 s "dry out" of your own parts when splatted. The HUD hides at once, as before,
  because the death screen takes over in the same frame.
- **Grenade punch lag:** the punch reacts to the server's BombEvent echo, about one round trip after the throw.
- **Weapon-plate shine:** the plate is rotated −90°, so its shine sweeps bottom to top. HudMotion.Shine would need an
  Axis option to sweep left to right.
- **D11:** pulling in the unused jelly frames from the Figma "Gameplay HUD" page is a separate pass.

## Follow-up the same day (user, with two reference images)
1. **Key column back to the original look.** `Screen.Controls` in the live template is an exact copy of the parked
   screen's: plain labels and 46 px caps, no pills. The pill version is kept at
   `StarterGui.UI.Drafts.HudRedesignBackups.Controls_Pills`. No code changed: the redesign code skips rows without a
   `Pill`, and HudKeycaps' press works on the 46 px caps. HudRedesignAim.spec's pill test now skips when there are
   no pills (spec 2375119091).
2. **Points feed up to mid-height and further right.**
   - `CombatTextScreen.Screen.PointsFeed` moved to top-left (1290, 472), same size, level with the crosshair.
   - It sits between the crosshair line (kept clear to x 1280) and the key column (x 1718); long names reach about
     x 1703.
   - The template only changed (`PrevPositionBelowLine` keeps (1100, 596)); TouchPosition is unchanged.
   - HudScreens.spec's feed placement band now ends at x 1280 (spec 1851053822).
   - The points-feed session was told.
- Tests after both changes: Hud 273/0, CrossPlatform 82/0, Quests 77/0. Edit preview: `media/edit_preview_keys_feed.jpg`.
