# GameplayNew HUD: LIVE in WIP (2026-10-14)

> "Lets make this live, Make sure to use the skill to import this UI from figma to Roblox Studio under the WIP place
> owned by Night X Liam. Then look at the plan and make sure to implement this, be sure to replace the current one with
> this one."

**Status:** the Figma **GameplayNew** frame (Splatoon UI › Gameplay HUD, `753:492`) is the live match HUD,
`StarterGui.UI.GameplayHUDScreen` (attribute `Layout = "GameplayNew"`, `Version = "GameplayNewV1"`). The V1 HUD is parked as
`StarterGui.UI.Drafts.GameplayHUDScreen_PreGameplayNew`. All plan decisions D1–D17 take their ★ recommendation
(`reference/gameplay_new/PLAN.md`). Built in Edit mode with specs and a full suite, then **playtested live**
(19:51–20:04, two rotation rounds; see "Live playtest" below).

Import record: `reference/gameplay_new_figma_export/README.md`.

## How it is put together

- **One template, two binders.** MatchHud keeps binding `Screens/GameplayScreen` (unchanged contract) to the live HUD. When
  the template says `Layout = "GameplayNew"`, it also binds the new `Screens/GameplayNew` and steps it right after
  GameplayScreen every frame.
  - With the parked V1 template, nothing new binds: `screens.GameplayNew = nil`.
- **GameplayScreen keeps:** the kill feed, crosshair, minimap card, toast / call-outs, the goal line, the Lobby [L] row,
  the KeyBar / Controls visibility (touch, map) and the keycap poses.
- **GameplayNew draws:**
  - the score pill and clock;
  - the 5 + 5 roster cards (D1 top 5 by kills, you always shown; D2 #1 next to the pill; D3 kills; D4 enemy HP only
    within 4 s of a hit; D5 grey + X when splatted);
  - "TDM 5v5" with the "First to 100!" line under it (D17);
  - your plate: avatar, health bar with a trail, lime above 80 % then the live yellow → red (D10), critical flash under
    30 %;
  - the gun slots: held slot grows; the reload rise; the Special in slot 4 with its charge, READY and the 5 s lock (D6);
  - the weapon name (D11, e.g. "Ink AK");
  - the key bar and the controls column with their cooldown sweeps.
- **The buttons, all working:**

  | Button | Key / pad | Does |
  |---|---|---|
  | BOARD | TAB / touch BOARD | the leaderboard (MatchHud `boardHeld`, `BoardToggled` toggles) |
  | RELOAD | R / X | reload |
  | MELEE | F / R3 | Quick Melee (melee session) |
  | EMOTE | B / hold d-pad ↓ | the emote wheel (emote session) |
  | SETTINGS | K / Start | `UIController:OpenMenu("Settings")` |
  | SLIDE | C / LB | the slide (slide session) |
  | INSPECT | V / tap d-pad ↓ | gun inspect |
  | Slot 1-3 | 1 2 3 / d-pad | switch guns |
  | Slot 4 (Special) | 4 or Q / Y | the Special |

  Clicks work while Left Alt is held (D13). Touch has MELEE + SLIDE in the right cluster and EMOTE + BOARD under the map
  card (D15), and the gun slots move to the bottom centre (`GameplayNew.TouchSlots`).
- **Keycaps:** HudKeycaps has 7 new caps (14 in all): the press springs and the cooldown sweeps for the new rows.
- **Quest banner:** QuestCompletedScreen `CoverParts` now covers the new top too. The V1 value is saved in `CoverPartsV1`.

## Parallel sessions (one per feature, same Studio, Edit only)

| Session | Record | Switch |
|---|---|---|
| Input wiring (D6, D13–D15) | `input/CHANGES.md` | `InputConfig` attribute `GameplayNewInput` |
| Emote wheel (D9) | `emote/CHANGES.md` | its `Enabled` switches |
| Slide (D8) | `slide/CHANGES.md` | `SlideConfig` attribute `Enabled` |
| Quick Melee (D7) | `melee/CHANGES.md` | `MeleeConfig` attribute `Enabled` |

## Code (Studio, checksum (h·31+byte) mod 2³²)

| Script | Was | Now |
|---|---|---|
| `Client…UIController.MatchHud.Screens.GameplayNew` (new; playtest fixes below) | — | 50347 / 1130232151 |
| `Client…UIController.MatchHud` | 113201 / 2783965394 | 118498 / 4047446267 |
| `Client…UIController.MatchHud.HudKeycaps` | 17129 / 2172978915 | 18145 / 2729336202 |
| `Client…UIController.MatchHud.Screens.GameplayScreen` (kill bar skips with no `Top.Roster`) | 211963 / 3026194363 | 212107 / 1259179625 |
| `ServerStorage.DevTools.HudV1Template` (new) | — | 1093 / 4092646751 |

Specs:

| Spec | Was | Now |
|---|---|---|
| `Tests.Hud.GameplayNew.spec` (new) | — | 13641 / 1230486176 |
| `Tests.Hud.HudScreens.spec` | 104802 / 1965534892 | 104951 / 3450830363 |
| `Tests.Hud.HudPolish.spec` | 57604 / 2809192686 | 57753 / 968160455 |
| `Tests.Hud.HudRedesignTop.spec` | 23703 / 1695365668 | 23848 / 2920723687 |
| `Tests.Hud.HudRedesignAim.spec` | 29104 / 1048948848 | 29249 / 2656890835 |
| `Tests.Hud.HudRedesignCallouts.spec` | 26875 / 2643324545 | 27020 / 597126514 |
| `Tests.Hud.HudOverlays.spec` | 16031 / 188149929 | 16176 / 3682043426 |
| `Tests.Hud.CrosshairRig.spec` | 29794 / 448268238 | 29943 / 1812914437 |
| `Tests.Hud.HudCues.spec` (Caps 14; Special 4 / Q, Melee F under the flag) | 31324 / 2600178207 | 32391 / 2185857917 |
| `Tests.Quests.QuestToast.spec` | 18437 / 2781373215 | 18582 / 482613744 |
| `Tests.Quests.QuestBurst.spec` | 26847 / 1997687098 | 26992 / 807392281 |
| `Tests.SuperJump.Map.MapHint.spec` (the new HUD's loadout = GunSlots) | 11396 / 2914720890 | 11818 / 3717104462 |
| `Tests.UI.Layout.spec` (Special hint "4" under the flag) | 4132 / 3545299325 | 4409 / 1146200365 |

The V1-era HUD specs read the parked V1 template through `DevTools.HudV1Template`, so the rollback stays tested.

Local copies: `before/` (the pulls), `code/` (what was pushed). `code/specs/_not_pushed_TouchLayout.spec.lua` is an
unused draft: the input session owns that spec.

## Templates

- `code/template_v2.lua` built `Drafts.GameplayHUDScreen_GameplayNew` from a clone of the live HUD.
  - **Removed (replaced):** Top, HealthBar, WeaponPanel, KeyBar, Controls, Loadout, Abilities.
  - **Added from the import:** Top, Player, GunSlots, WeaponName, KeyBar, Controls.
  - **Kept and moved:** GoalLabel under GameInfo; LobbyKey under Inspect; KillFeed 82 px down; Minimap 74 px up.
- `code/swap.lua` (19:28) made it live. Every ScreenGui property and switch attribute matched the V1 HUD first.
- Live tree: Frame 200, ImageLabel 159, TextLabel 132, ImageButton 11, UIStroke 149.

## Fixed on the way

1. **GameplayNew didn't compile after the first push** ("Ambiguous syntax", lines starting with `(`). Then a leading `;`
   right after `then` failed too. Fixed by keeping `;` only after an expression statement. Compiled in Studio before
   the re-push.
2. **GameplayScreen crashed on the new template** (`_stepBar`: `homes[index]` nil, because there's no `Top.Roster`).
   It now skips its kill bar when it has no cards.
3. **Specs after the swap:**
   - MapHint looked for V1's `Loadout`;
   - UI/Layout and HudCues expected the Special on F;
   - TouchLayout (input session) didn't step GameplayNew.

   All fixed.

## Tests (Edit mode)

- Filtered after the swap: Hud 370 / 0 / 3; Input 162 / 0; Quests 92 / 0; Weapons 380 / 0 / 11; CrossPlatform 91 / 0;
  SuperJump/Map 51 / 0; UI/Layout 9 / 0.
- Full suite after the swap (19:30): 5601 passed, 10 failed, 92 skipped.
  - 3 of those were fixed afterwards: MapHint, UI/Layout, TouchLayout.
  - 1 is the known TestingMap validation.
  - 6 are tween timings that fail while Studio isn't drawing: UiFx ×2, UiFxOoze, LobbyDrips, LobbySpawnShine ×2. None
    of them touch the HUD.
- Final full run: see the line below.

## Rollback

- **HUD:** run `code/rollback.lua` (Edit). It puts the V1 HUD back as `GameplayHUDScreen`, parks GameplayNew in Drafts
  and restores the quest banner's CoverParts. No code change: MatchHud binds GameplayNew only on a
  `Layout = "GameplayNew"` template.
- **Keys:** set `GameplayNewInput = false` on `ReplicatedStorage.Shared.Config.InputConfig` (see `input/CHANGES.md`).
- **Features:** set `Enabled = false` on SlideConfig / MeleeConfig, and the emote switches.

## Live playtest (2026-10-14, 19:51–20:04, Studio in front)

Rotation rounds: Capture the Flag 10v10 on the first, Team Deathmatch 10v10 on the second. The deploy went through
`RotationService.DevBridge "Deploy"` (the join frame's `Lock` didn't deploy from a DevBridge call). The client ran at
~15 fps. Keys went through VirtualInput, and a probe logged state changes ~10×/s. Captures: `captures/live_*.jpg`.

| Check | Result |
|---|---|
| The HUD binds | `Design = "GameplayNew"`; 10 cards, you in slot 5 with your real rank (#6, then #9: D1); clock, CTF / TDM, "First to 10!" / "First to 100!" |
| F (Quick Melee) | swing 1 + the MELEE row's cooldown sweep (0.7 s) |
| R (Reload) | no change with a full tank (expected) |
| B (Emote) | the 6-emote wheel opened and freed the cursor; a pick played Wave (`Emote` attribute, server Playing) |
| C (Slide) while walking | slide 1 ended "Air" (a ledge); slide 2: 24 → 38.1 studs/s, ended "Done"; SLIDE sweep 1.6 s |
| V (Inspect) | inspect Start 1 / Done 1 |
| TAB held | board + leaderboard open, cursor free; closed on release |
| K, K | Settings opened, then closed |
| Q (Special) | Special used: READY off, charge 0 |
| Left Alt + click the Emote row | the cursor freed while held; the click opened the wheel |
| HP 50 (server record) | CRITICAL HEALTH!, red 50, red bar, red screen edges |
| Splatted / hurt cards | a splatted teammate's card grey + X (D5); hurt enemies' cards show their HP (D4) |
| Device Touch | gun slots bottom centre (3, Special hidden), key rows + weapon name hidden, map card top left |
| Device Gamepad | caps DOWN / MENU / LB / DOWN, X / RS, slots LEFT / UP / … / Y; Board and Lobby hidden (no pad button) |
| Logs | client 0 errors; server 0 errors (only bots' Movement.Flight Security warnings, not the player) |

**Found and fixed in the playtest (GameplayNew 47584 → 50347 / 1130232151):**
1. **The health bar read ⅔ full at 200/200.** The Figma fill and trail are partial, centre-anchored rects, and scaling
   the size alone slid them left under the avatar. They now grow from the bar's left edge (`fillTo`). Verified: full
   152..474 px = the bar; at 100 / 200, 152..313.
2. **"CTF" ran into "10v10".** The mode and team size are now laid out from their real text widths, centred, 0.22 ×
   text height apart (`layoutInfo`, `GameplayNew.InfoGap`). Verified: "TDM" 893..947, "10v10" 953..1016.
3. **The goal line was right-aligned** (the old label's setting). It is centred now (955 px).

The Hud filter passed again after the fix: 370 / 0 / 3.

**Side effects:** Studio test profile only (two rotation rounds' XP). The player's HP was set by hand twice and put back.

**Not seen live:** the melee hitting a bot (the swing had no target in reach); a second player seeing the emote; the
quest banner over the new top; a real touch device and a real pad.

**Cosmetic notes (left as is):** on gamepad, the word glyphs ("DOWN", "MENU", "LEFT") are small inside the key caps
and slot badges, and the key bar keeps an empty gap where Board was (Board has no pad button).
