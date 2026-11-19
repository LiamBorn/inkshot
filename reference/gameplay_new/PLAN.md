# GameplayNew: the in-match HUD from your Figma frame (plan, 2026-10-14)

**Request (user, 2026-10-14, with a screenshot of the frame):** a detailed plan, with videos, for the GameplayHUD look
in Figma (Splatoon UI → page Gameplay HUD → frame "GameplayNew"). It is what a player sees during a match.
1. Animate, tween and add effects to the frame. Your message said "this Equipping Frame"; that reads as a copy from
   the equip request, so this plan treats it as this frame.
2. Make every button in the frame work.
3. Leave everything in the game that is not part of the frame as it is.

**Status:** BUILT + LIVE in WIP (2026-10-14): the live match HUD is this frame (`StarterGui.UI.GameplayHUDScreen`, Layout = "GameplayNew"), all ★ decisions; playtested live 2026-10-14 (3 bugs fixed). Record: `reference/gameplay_new_live/CHANGES.md`.
- (At planning time) the WIP place was only read; no edits, no playtest.
- The Figma file is unchanged. A temporary page ("TEMP preview sheet (delete me)") was made to export the splats
  with transparency, then deleted in the next call.

**Where things are** (`reference/gameplay_new/`)
- Private artifact (page + the 4 MP4s): https://claude.ai/artifact/N4m2Hk3c8ssvs2gf8Y81xg
- `PLAN.md`: this file.
- `figma/`:
  - `gameplaynew.png`: Figma's render of the frame;
  - `raw/`: source images, named by the first 8 hex of their hash;
  - `svg/`: vector parts;
  - `splat_sheet_4x.png`: the black/white sheet the splats were matted from;
  - `user_screenshot.webp`.
- `code_map/MAP.md`: the read-only map of the live HUD (paths, line numbers), with `src/` (68 scripts), `specs/` (21) and `raw/` trees.
- `preview/`: the interactive preview. `python3 preview/build.py` writes:
  - `index.html`: the published page;
  - `index.local.html`: serve `preview/` over http;
  - `record.html`: the bare stage.
  - The source is in `src/gameplay.js` + `kit.js` (the game's InkSplat curves).
- `videos/gameplay_new_{intro,fight,buttons,clock}.mp4`: 1920×1080, 30 fps. `tools/render_videos.sh` re-renders them.
- `tools/record.mjs`: headless Chrome on port **9386**. It refuses a port that already answers.
- `tools/mp4`: frames → H.264 (AVFoundation; there is no ffmpeg).

---

## 1. Summary

**What changes:**
- **Your frame becomes the match HUD.**
- **The parts it replaces:**
  - the top bar and kill bar;
  - the mode label;
  - the health bar;
  - the gun list (WeaponPanel);
  - the key bar;
  - the key column;
  - the hidden Actions row;
  - the touch slot row;
  - the ability bar (D6).

**What stays as it is:**
- **The same binder drives it.** `GameplayScreen` gets a `Layout = "GameplayNew"` path for the replaced parts only.
- **These keep working unchanged:**
  - the kill feed;
  - the crosshair rig and ink gauge;
  - the ink warnings;
  - the damage arrows;
  - the over-head health bars;
  - the kill banner;
  - the countdown ring;
  - the call-outs;
  - the special prompt;
  - the minimap card;
  - the "+points" feed;
  - the splatted screen;
  - the Equip frame;
  - the map;
  - the leaderboard;
  - Settings;
  - the results.

**Moved only so nothing overlaps:**
- the kill feed, 82 px down;
- the minimap card, 74 px up;
- the "First to 100!" goal, which goes under "TDM 5v5";
- Lobby [L], which goes under Inspect.

**Motion:**
- Every part enters with the game's ¼-speed ink look (InkSplat presets, `TimeScale 4`), in the same Intro / Reland
  cues the live HUD uses.
- Feedback plays at full speed: hits, splats, switches, key presses, cooldowns, the special, low health and the clock.

**Every button works by key, by tap, and by click:**

| Button | Key | Status |
|---|---|---|
| Emote | B | **new** |
| Settings | K | live |
| Slide | C | **new** |
| Inspect | V | live |
| Score-Board | TAB | live |
| Reload | R | live |
| Quick Melee | F | **new** |
| Slots | 1-4 | 1-3 live, 4 = the Special |
| Lobby (kept) | L | live |

- **Clicking on PC:** the mouse is locked during play, so holding **Left Alt** frees the cursor (D13). Touch gets
  buttons for the new actions (D15).

**Changes to how things work today, all to fit your frame:**
- **F becomes Quick Melee.** The Special moves to **4 / Q** (pad Y), and slot 4 shows its charge (D6).
- **The roster becomes 5 per team, as you drew it.** Today it is a top-10 kill bar across both teams (D1).

## 2. Your frame, part by part (node 753:492, at 5038, 9584, 1920×1080)

| Part (Figma) | What it is | Becomes |
|---|---|---|
| `Background` (rect, image fill, 10 px grey stroke, r50) | the mock baseplate | skipped on import |
| `Top › GreenTeam` (Group 457-461) | 5 lime "Pink Jelly Splat" cards: splat 108×108, `Rank` "#1" (Fredoka Bold 24, stroke 2.7), `HP bar` 81×7 (fill 53 px), `Score` "31" (32, stroke 3.6), Well + Avatar + Glyph, 4 droplets | your team, ranked; kills under each card |
| `Top › PinkTeam` (5 × "Group 461") | the same in magenta (droplets 4/9/10/11) | the other team |
| `Top › Score` | black pill 176×46 r31, "0" lime gradient, "-", "0" magenta gradient (55, stroke 3, 10 px glow), "Score" 16 | team scores (TDM to 100) |
| `Top › Time Left` | clock icon 41×41, "1:27" (35, stroke 2.5), white "Time Left" tag 105×25 | round timer |
| `Top › Game Information` | "TDM" (orange gradient 25) + "5v5" | mode short name + live team sizes |
| `Player Information` | `Pfp` 100×100; `HP` plate 460×55; `HealthBar` 322×15 with **two** `Fill`s (pale #e0ff92 96.6 px, green 84 px); `HP` pill "25 / 200"; `LiamBorn`; "CRITICAL HEALTH!" (red gradient 16) | your plate: headshot, name, health with the hit trail |
| `Gun Slots` 1-4 | tapered black slots (1 = 128×128 selected, 2-4 = 128×115), `Render` 115×109, number badge | Primary / Secondary / Utility / **Special** |
| `Assault Rifle` (35, no stroke) | name of the gun in hand | the gun's name (D11) |
| `Buttons` | 494×50 plate: Score-Board TAB, Reload R, Quick Melee F | live / live / new |
| `Controls` (frame) | Emote B, Settings K, Slide C, Inspect V (labels 30, caps 46 px white → #dedaf0) | new / live / new / live |

**Checked against Figma:** the preview's "Figma background" view matches your render closely (top bar, plate, slots,
keys). The pixel offsets that remain come from FredokaOne vs Fredoka Bold widths.

## 3. Changes to draw in a copy of the frame first (C1-C12)

These go on a copy of the frame, **"GameplayNew · Build"**, so the original stays untouched.

**C1. Layer names for the template contract.**
- Six groups are all named "Group 461", and two `HealthBar` children are both named "Fill"; every repeated layer
  gets a unique name.
- Names:
  - `Top`: `Score`, `Clock`, `GameInfo`, `Goal`, `Ally1-5`, `Enemy1-5`;
  - each card: `Splat`, `Drop1-4`, `Well`, `Rank`, `HP` (`Trail`, `Fill`), `Kills`;
  - `Player`: `Pfp`, `Plate`, `PlayerName`, `Critical`, `HealthBar` (`Trail`, `Fill`), `HP` (`Cur`, `Max`);
  - `GunSlots`: `Slot1-4`, each with `Shape`, `Render`, `Badge`, `Fill`, `Ready`, `Lock`;
  - `WeaponName`;
  - `KeyBar`: `Board`, `Reload`, `Melee`;
  - `Controls`: `EmoteKey`, `SettingsKey`, `SlideKey`, `InspectKey`, `LobbyKey`.
  - Never `Name`.

**C2. Line up the cards.**
- Green card 1 sits at y 10; the others are at 13.
- The pink cards drift down 0 / 0 / 3 / 6 / 9 px.
- All ten go to y 13.

**C3. Room for 3-digit scores.**
- TDM runs to 100. Digits step down 55 → 44 → 36 px so the pill keeps 176 px.

**C4. Same key caps.**
- Slide and Inspect caps are r6; Emote and Settings are r10. All become r10.

**C5. Two live parts drawn into your layout.**
- The "First to 100!" goal: a line under "TDM 5v5", 18 px.
- The Lobby [L] row: under Inspect at y 667.

**C6. White splat art.**
- The splats are lime and magenta, but the game paints each side in its match ink (`TeamColors`).
- Export one white splat + shine + droplet so any ink can tint them, as Group 356 did.

**C7. Outline the weapon name.**
- "Assault Rifle" has no stroke and vanishes over light ink.
- Give it the 3 px #0a0712 outline the other labels use.

**C8. States board.**
- Slot 4: charge fill, READY, lock seconds.
- Utility greyed out.
- Card splatted (grey + X), and your own card ring.
- Health under 30 %.
- Key caps: held, and cooling down.
- Touch and gamepad looks.

**C9. Room for FredokaOne.**
- Roblox draws FredokaOne, which is a bit wider than Fredoka Bold.
- Give "CRITICAL HEALTH!", "Score-Board" and "Quick Melee" room, keeping their right edges.

**C10. Placeholders.**
- `Render` is the same pistol in every slot, `Pfp` is empty, and the names, numbers and ranks are samples.
- All of them are filled at run time.

**C11. Skip the mock on import.**
- Skip `Background` and its grey frame stroke.

**C12. Hit-trail colour.**
- The pale fill (#e0ff92) is the hit trail that holds 0.35 s.

## 4. What the live game has today (from `code_map/MAP.md`)

**Top bar and roster**
- The roster is a top-10 kill bar across both teams. The cards move to their rank, and you get a white ring.
- When a player is splatted, their card goes grey and an X stamps in.
- There are no HP bars on the cards. Other players' health shows only as bars over their heads.
- Your team is always on the left. The mode reads "TEAM DEATHMATCH" and the goal reads "FIRST TO 100!".
- There is no "5v5" text anywhere.

**Health**
- Max 200 HP. The number sits inside the bar, and a hit leaves a ghost for 0.35 s.
- Colours run green → lime → yellow → orange → red.
- At 30 % or less, the fill glows, the number pulses and the red edges pulse. There is no "CRITICAL HEALTH" text.

**Guns and the Special**
- There are 3 slots: 1/2/3, d-pad ←↑→, LB/RB or the mouse wheel. The gun list sits on a dark plate on the right,
  and touch gets a tappable row.
- G (pad B) throws the grenade. **F/Q (pad Y/R3) is the Special**, on ability slot 1 with a 5 s lock. Ability slots 2-3
  are placeholders.

**Keys**

| Key | Today |
|---|---|
| K (pad Start) | Settings |
| V (pad d-pad ↓) | Inspect |
| R (pad X) | Reload |
| Hold Tab | Leaderboard (keyboard only) |
| L | Lobby (keyboard only) |
| Hold M | Map |
| B | unbound: **no emote system** |
| C | unbound: **no slide** |
| F | the Special: **no melee** |

- The template still holds hidden rows for Emote, Slide, Scoreboard, Quick Melee and Reload.
- Only the Lobby row is clickable, and the mouse is locked during play.

**Where things sit (1080p)**

| Part | Where |
|---|---|
| Kill feed | 1508-1888 × 96-200 |
| Minimap card | 22-278 × 665-1004 |
| Crosshair | 860-1060 × 440-640 |
| Ability bar | 729-1191 × 918-1066 |
| Kill banner, countdown, call-outs | 709-1211 × 285-452 |
| "+points" feed | 1290-1634 × 472-608 |
| Special prompt | 745-1176 × 828-884 |

**Reload**
- R refills the magazine from the tank, and an empty magazine reloads itself.
- Since 2026-10-12 the gun in hand also tops up one round at a time after 0.5 s without firing.
- So R matters most for a gun you just switched to.

## 5. Every button, and what makes it work

| Button | Key / pad / touch | Today | Plan |
|---|---|---|---|
| **Emote** | B / **hold d-pad ↓** (tap stays Inspect) / **EMOTE** | missing | **New** 6-emote wheel (D9). Pick by 1-6, click or stick; it plays in third person and cancels on move, fire, squid or a hit. |
| **Settings** | K / Start / SETTINGS | live | Now clickable: the row opens `UIController:OpenMenu("Settings")`. |
| **Slide** | C / **LB** / **SLIDE** | missing | **New** low dash (D8). The cap shows the 1.6 s cooldown. |
| **Inspect** | V / d-pad ↓ / INSPECT | live | Now clickable. The held slot shines when an inspect starts. |
| **Score-Board** | hold TAB / – / **BOARD** | live (keyboard) | A click on the label or cap toggles it. Touch gets BOARD. Pad stays without it, as today. |
| **Reload** | R / X / RELOAD | live | Now shown and clickable. Team ink rises in the held slot while it reloads. |
| **Quick Melee** | **F** / **R3** / **MELEE** | missing | **New** short ink smack (D7). F cools down 0.9 s. |
| **Slot 1-3** | 1-3, wheel / d-pad ←↑→, RB / the bottom-centre row | live | The slots are clickable on PC too. |
| **Slot 4** | **4**, Q / Y / SPECIAL | the Special was F/Q | Uses the Special (D6). The slot shows its charge, READY, and the 5 s lock. |
| **Lobby** (kept) | L / – / – | live | Unchanged, moved under Inspect. |
| **Grenade** (not in the frame) | G / B / BOMB | live | Unchanged. Slot 3 now shows its grey-out when the tank can't pay 50 ink. |

**How the clicks reach the game**
- Each row, cap, label and slot is an ImageButton / TextButton with an `Activated` handler.
- The handler calls the same function its key calls: `MatchHud` → `WeaponController`, `UIController`, `PressLobby`,
  and the new `EmoteController` / slide / melee calls.
- **On PC the cursor is locked**, so holding **Left Alt** unlocks it:
  - `MouseBehavior.Default`;
  - firing paused;
  - rows highlight on hover.
- Alt is read outside InputConfig, as L, Tab and K already are, so the cross-platform Coverage spec is untouched.
- Touch taps work directly. Gamepad uses the bindings.

## 6. Motion and effects (all of them shown in the preview and videos)

**Match start (Intro cue, after the deploy wipe opens)**

| Time | What happens |
|---|---|
| 0.00 | The score pill stamps. |
| 0.12-0.20 | The digits, dash and "Score" pop. |
| 0.22 | The clock splats in. |
| 0.26-0.30 | The time and the tag drop in. |
| 0.36-0.46 | TDM, 5v5 and the goal stamp. |
| 0.18 + 0.06 × rank | Each roster card splats on from the pill outward. Its droplets fly home, then the rank, the HP bar (it fills) and the kills pop. |
| 0.50-0.80 | Your headshot splats, the plate wipes in from the left, and the health bar pours 0 → 200 with the number counting. |
| 0.52-0.73 | The slots deal in from the right (4 → 1). The gun in hand rises 115 → 128 px and its name stamps. |
| 0.62-0.92 | The key bar wipes in, then its caps stamp. |
| 0.60-0.88 | The key column slides in from the edge, top to bottom. |

- Times are seconds of the ¼-speed timeline.
- About 2.2 s in all, like today's ~3 s intro.

**In a match**

**Hit**
- The fill drops at once, and the pale trail holds 0.35 s, then catches up.
- The plate shakes (5 px, 0.22 s) and your headshot flashes red.
- The HP number pops ×1.12 (live).

**Under 30 %**
- The live colours, glow, number pulse and red edges stay.
- New: **CRITICAL HEALTH!** stamps in, pulses with them, and dries away when you heal above 30 %.

**Splats (yours or anyone's)**
- The killer's kills pop ×1.18 with droplets.
- The team digit punches ×1.12 with an ink ring.
- The victim's card greys in 0.25 s and an X stamps from ×1.8 (live R3a).
- On respawn the colour returns with a ×1.14 punch.
- When ranks change, the cards slide to their new rank.

**Gun switch**
- The new slot grows to 128 px, and its gun swings in (−12° settle) with a shine across the slot.
- The name stamps from ×1.3.
- Idle guns sit at 62 % (live).
- Firing kicks the held gun.

**Reload**
- Team ink rises inside the held slot (0.9 s), clipped to its tapered shape.
- The R cap refills.

**Grenade**
- Slot 3 greys out while the tank is under 50 ink, and punches back when it can pay (live rule, new place).

**Special (slot 4)**
- The charge rises in team ink.
- READY: the icon turns white, a shine every 2 s, droplets and a punch.
- On use: an ink ring and burst, then the live 5 s lock with its seconds.

**Quick Melee**
- An ink smack and spray at the crosshair.
- The F cap fills back over 0.9 s.

**Slide**
- A speed-line burst, and the C cap cools down 1.6 s (its label dims).

**Emote**
- The wheel pops in ×0.7 → 1 (back-ease), and the picked emote rings white.

**Key caps**
- They sink while held (live HudKeycaps), and grow ×1.05 on hover while Alt is held.

**Clock**
- Yellow under 1:00 and red in the last 10 s (live).
- 1:00 and 0:30 punch the time, tag and clock.
- In the last 10 s every second punches.

**Your splat**
- Your plate, slots, keys and name dry away while the live death screen shows. The roster stays.
- On respawn they splat back on (Reland cue, ~1 s).

## 7. Collisions and the parts that move (layout check)

| Live part | Today | Collides with | Plan |
|---|---|---|---|
| Kill feed | 1508-1888 × 96-200 | pink cards 1485-1593 × 13-160 | **move down 82 px** → 178-394 (4 rows), clear of the key column at 427 |
| Minimap card | 22-278 × 665-1004 | Pfp 35-135 × 943-1043 | **move up 74 px** → 591-930 |
| Goal label | 301-623 × 49-79 | green cards | into the new top, under "TDM 5v5" (C5) |
| Mode label | 1295-1711 × 44-83 | pink cards | replaced by `GameInfo` |
| Ability bar | 729-1191 × 918-1066 | – | retired; the Special lives in slot 4 (D6) |
| Kill banner / countdown / call-outs | 709-1211 × 285-452 | – (new top ends at y 225) | **unchanged**; spec anchor moves to the new `Top` |
| Quest banner (QuestCompletedScreen) | 630-1291 × 135-229 | covers `Top.TopBar` / `Top.Roster` | its `CoverParts` point at the new `Top` |
| Touch: map card (top-left) | 24-203 × 110-347 | – (cards start at x 316) | unchanged; SETTINGS / INSPECT / EMOTE / BOARD in a column under it |
| Touch: slots | bottom-centre row | – (your slots would sit on FIRE) | slots 1-3 move to the bottom-centre row; the Special keeps its SPECIAL button |

## 8. Decisions (★ = recommended; the preview and videos show the ★ choices)

| # | Question | Options |
|---|---|---|
| D1 | Roster | **★ A** 5 per team as drawn: top 5 by kills; you always shown (in slot 5 with your real rank if lower); fewer players → fewer cards, filled from the pill out · B the live top-10 across both teams |
| D2 | Card order | **★ A** #1 next to the score pill (mirrored) · B #1 at the far left and right |
| D3 | Number under each card | **★ A** kills (as today) · B points |
| D4 | HP bars on enemy cards | **★ A** only what you could already see (the over-head bar's rules: aimed at or hurt in the last 4 s), else full · B always live (gives away hidden enemies) · C hide them |
| D5 | Splatted card | **★ A** grey + X (live look) · B grey + respawn seconds |
| D6 | Slot 4 and F | **★ A** the Special moves to slot 4 (4 / Q / pad Y; R3 freed); F = Quick Melee as drawn; the ability bar retires (its slots 2-3 do nothing) · B keep F = Special, put Quick Melee on another key · C keep the ability bar and leave slot 4 empty |
| D7 | Quick Melee | **★ A** 70 damage (3 hits from full), 2.6-stud cone, 0.25 s wind-up, 0.9 s cooldown, no ink · B 100 damage (2 hits) · C 50 |
| D8 | Slide | **★ A** kid form, grounded and moving: 0.45 s burst at ×1.6 run speed, 1.6 s cooldown; the anti-cheat grants the burst (like jump pads) · B a squid-dash instead |
| D9 | Emote | **★ A** 6-emote wheel (Wave, Cheer, Dance, Point, Laugh, Salute) · B one emote on B · C hide the row until emotes exist |
| D10 | Health colours | **★ A** your lime above 80 %, then the live yellow → orange → red · B the live 6 stops all the way · C lime always |
| D11 | Weapon name | **★ A** the gun's own name ("Ink AK", like the kill feed and Weapons screen) · B its class ("Assault Rifle") |
| D12 | Slot pictures | **★ A** the gun renders the Weapons / Equip screens use · B the live white sketches |
| D13 | Clicking on PC | **★ A** hold Left Alt frees the cursor (firing paused) · B keys only on PC |
| D14 | Gamepad | **★ A** Emote = hold d-pad ↓ (tap = Inspect), Slide = LB (RB cycles guns), Melee = R3 · B leave Emote / Slide / Melee off pad (breaks the Coverage rule) |
| D15 | Touch | **★ A** add MELEE + SLIDE (right cluster) and EMOTE + BOARD (under SETTINGS / INSPECT) · B MELEE and SLIDE only |
| D16 | Lobby [L] | **★ A** kept, under Inspect · B above Emote (hits the moved kill feed) · C removed |
| D17 | "First to 100!" | **★ A** small line under "TDM 5v5" · B dropped |

## 9. How it gets built (only when you say so)

**M0 Figma.**
- Copy GameplayNew to "GameplayNew · Build" and draw C1-C12 with the chosen decisions.
- Add a States board.

**M1 Import.**
- Run the `figma-roblox-ui-import` skill on the Build copy → `StarterGui.UI.Drafts.GameplayNewHUD`. The mock
  background is skipped.
- Splats come in as white art plus a shine for team tint.
- Check at 11 sizes.

**M2 Template.**
- The new `GameplayHUDScreen` = the live template minus Top, ModeLabel, HealthBar, WeaponPanel, KeyBar, Controls,
  Actions, Loadout and Abilities, plus the imported parts.
- Move KillFeed (+82) and Minimap (−74). Add the attribute `Layout = "GameplayNew"`.
- The old template becomes `Drafts.GameplayHUDScreen_PreNew`.
- Write `swap.lua` / `rollback.lua`.
- The screen count stays 21.

**M3 Binders.**
- GameplayScreen keeps everything it draws today. When `Layout == "GameplayNew"` it hands the replaced parts to new
  sub-binders in `MatchHud.Screens.GameplayNew`:
  - `TopBar`: scores, clock, mode, goal, roster with `TeamRosterModel`;
  - `PlayerPlate`;
  - `GunSlots`: the Special state moves here from AbilityBar;
  - `KeyBar`;
  - `Controls`.
- HudMotion gets the new Intro / Reland pose keys. HudKeycaps gets the new caps. KeyHints gets the new actions.
- Each button gets an `Activated` handler.

**M4 New actions**, each behind its own `Enabled` attribute for rollback.
- **InputConfig:**
  - Emote, Slide, Melee;
  - Special adds 4 and drops F / R3;
  - SlotPrevious moves off LB.
- **Alt** frees the cursor: InputController, outside InputConfig.
- **TouchConfig:** MELEE, SLIDE, EMOTE and BOARD, plus the HudGeometry anchors.
- **Server:**
  - `EmoteService` (`RequestEmote`, rate limit, a replicated Player attribute);
  - the slide grant in `MovementValidator`, with a server cooldown;
  - melee in `WeaponService` (`RequestMelee`: a server-side cone check on server positions, damage through the
    existing pipeline, a kill-feed icon).
- New client→server remotes avoid result words (NoClientDamage) and get RemoteFuzz `TEMPLATES` entries.
- `SpecialPrompt` text: "Press F" → "Press Q" / "4".

**M5 Specs.**
- Update the specs that pin the old layout:
  - HudScreens, HudPolish;
  - HudRedesignTop, HudRedesignAim, HudRedesignCallouts;
  - HudMotion, HudCues, HudText;
  - TouchLayout, Coverage;
  - QuestToast.
- Add new specs: GameplayNew, Emote, Slide and Melee.
- Run the suites through the async runner.

**M6 Playtest.**
- **Matches:** a DEV Turf War and a rotation TDM.
- **Things to check:**
  - the intro;
  - a hit, then under 30 %;
  - your splat and the respawn;
  - each button by key, by Alt-click, through the `Device` override for touch and pad, and with the real touch emulator.
- **Two players:** Team Test, for emotes and melee hits.
- Then write CHANGES.md.

**Risks**
- **GameplayScreen is 5281 lines, and other sessions edit near it.** Re-pull with checksums before every push.
- **Many layout specs pin the old HUD.** They change in the same pass.
- **Melee and slide change gameplay balance.** Their numbers live in config.
- **Splat colours:** the jelly look must survive the white-art tint. Compare in Studio before swapping.
- **Mixed ownership:** the "+points" feed (CombatTextScreen) belongs to the points-feed work and stays untouched.

## 10. Videos (`videos/`)

| File | Length | What it shows |
|---|---|---|
| `gameplay_new_intro.mp4` | 6.5 s | match start: the HUD assembles part by part |
| `gameplay_new_fight.mp4` | 15.5 s | hit and trail, a splat, under 30 % with CRITICAL HEALTH!, switch to 2, a teammate splatted, reload, grenade grey-out, quick melee, the Special |
| `gameplay_new_buttons.mp4` | 20.5 s | Alt frees the cursor, then a click on every button: Emote wheel, Settings, Slide, Inspect, Score-Board, Reload, Quick Melee, slots 2 / 3 / 4 / 1, Lobby |
| `gameplay_new_clock.mp4` | 25 s | ranks swap, 0:30 punch, your splat (the bottom HUD dries, the roster stays), the respawn re-landing, the last 10 s |

**Not in the preview, on purpose:** the live parts that stay (kill feed, crosshair, minimap, banners) are drawn only
as labelled outlines under "Show the parts that stay". The Settings and Leaderboard screens are placeholders,
because their real look doesn't change.
