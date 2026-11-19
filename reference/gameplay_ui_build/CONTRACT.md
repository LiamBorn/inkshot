# FinalV5 build contract (2026-11-18): GameplayShowcase 2214:2339 as the live match HUD

The user (2026-11-18): "Now implement this plan within studio · 1. Make sure to re look at the video and match the gameplay
UI · 2. Implement the UI located within the plan within studio".

- **Plan:** `reference/gameplay_ui_plan/PLAN.md`. EVERY decision is chosen (D1–D29; D6 and D13 are moot). Read §1 (the video
  measured), the "Round 3" section (ammo bar, damage numbers, fonts), §5 (every tween M1–M20, effects E1–E4), §6 (devices),
  §8 (decisions).
- **Exact numbers:** the preview engine `reference/gameplay_ui_plan/preview/gameplayui.js` draws every motion with the plan's
  numbers (search `ui.damage`, `ui._reload`, `ui._empty`, `buildTicks`, `setArc`, `dmgVideo`, `ui.roundEnd`, `ui.killRow`,
  `ui.quick`, `ui.switchTo`).
- **Videos of the plan:** `reference/gameplay_ui_plan/videos/*.mp4` (tour, weapon, health, damage, roundwon, feeds, scaling,
  compare).
- **The user's reference video:** `reference/gameplay_ui_plan/source/motion_reference.mp4` (gameplay 1:48–4:18). Frame sheets
  are in `reference/gameplay_ui_plan/source/frames/`, named after the moment and the time window. **Re-check your piece against
  the video**, as the user asked ("re look at the video and match the gameplay UI"). Swift tools there: `tools/sheet`,
  `tools/framegrab` in `reference/gameplay_ui_plan/tools/`.
- **Live code facts:** `reference/gameplay_ui_plan/code_map/CODE_MAP.md` (11-14 snapshot; re-check in Studio).
- **Checksums of every script before this build:** `before/checksums_2026-11-18.txt`. The checksum is
  `(h*31+byte) mod 2^32` over `.Source`.

## Studio rules (shared Studio; other sessions may be editing too)

- `studio_id` **48705b83-f369-4827-b93d-5955055fe814** (WIP, placeId 116196356143708), Edit mode. Load the tools with
  ToolSearch: `select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__search_game_tree,mcp__Roblox_Studio__screen_capture,mcp__Roblox_Studio__get_console_output`.
- **HttpService to this Mac is BLOCKED** (the Assistant allowlist), so no GetAsync pushes.
  - Edit existing scripts ONLY with `multi_edit` exact strings, in small hunks.
  - Create NEW scripts with `multi_edit` (`className`, first edit `old_string` = "").
  - Before each push, confirm the script still has your pull's bytes and checksum; another session may have edited it.
  - After the push, re-checksum and record before → after in your CHANGES.md.
- **Never start or stop a playtest**; the lead does every live check. **Never run the full test suite** (lead only).
  - Filtered specs only: `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); local r = F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "<X>" })`.
  - Return only the first line of `r.Report` plus `r.Failures`.
- In Edit, require modules through FreshRequire; a plain `require` returns stale copies.
- ChangeHistory: `TryBeginRecording` returns nil here right now. Call `FinishRecording` only `if rec then`.
- `script_read` output over the cap goes to a tool-results file as `N→line`. Strip the prefixes to get an exact local copy,
  and verify its checksum.
- The Mac's memory is tight (swap is nearly full). Keep Studio calls lean: no long blocking loops, and split heavy builds into
  chunks with `task.wait()`.
- Shared hot files: `MatchHud`, `GameplayScreen`, `WeaponController`, `CameraController`. Only the owner named below may edit
  them, with the smallest exact hunks, and must list every hunk in its report.

## Templates

- **LIVE:** `StarterGui.UI.GameplayHUDScreen`, Version "FinalV4". **Do not edit it.** It stays as it is until the lead swaps.
- **DRAFT:** `StarterGui.UI.Drafts.GameplayHUDScreen_FinalV5` (the lead built the base): a clone of FinalV4 with
  - `Version = "FinalV5"`;
  - every TextLabel FontFace = LuckiestGuy (174 labels);
  - `Screen.KeyBar` attribute `Hidden = true` (D18).

  At the swap it becomes `UI.GameplayHUDScreen`, and FinalV4 is parked as `Drafts.GameplayHUDScreen_FinalV4` (the rollback).
- **Feature-detect V5 in every binder change** (a part or attribute only V5 has). On FinalV4 your code must behave exactly as
  before: that is the rollback. Where cheap, add a spec case "FinalV4 unchanged".
- **Your sections in the draft** come from an idempotent builder (`build/<piece>/template_<piece>.lua`, pasted inline via
  execute_luau) that deletes and rebuilds only the parts it owns. Rules:
  - AnchorPoint 0.5, 0.5 on every GuiObject; Size and Position in Scale.
  - A new section is a transparent Frame:
    - Position = (centreX / 1920, centreY / 1080);
    - Size = (w / 1920, h / 1080);
    - a UIAspectRatioConstraint with AspectRatio = w / h;
    - attributes `DesignW`, `DesignH`, `FigmaNode`.

    Its children are in Scale of the section.
  - UIStroke gets the attribute `BaseThickness` (the template's Scaler scales it).
  - Text: `Font.new("rbxasset://fonts/families/LuckiestGuy.json")`, `TextScaled = true`.
  - Never name a child "Name". Hidden stand-by parts get a `Note` attribute.
- **Coordinates** are Figma board px (1920 × 1080 = design px). The board as it is now:
  `reference/gameplay_ui_plan/figma/board_2214-2339_round3.png`.

## Art (`build/art.json`: asset id, pixel size, board box incl. padding)

| Name | rbxassetid | What | Board box (x, y, w, h) | px |
|---|---|---|---|---|
| HealthOutline | 128290429315962 | white trapezoid (tint #050505) | 25, 961.2, 349.44, 82.56 | 1013×239 |
| HealthFill | 117094666792008 | white trapezoid (tint); crop with ImageRectOffset/Size to show 0..f (keeps the slant) | 30.8, 967.5, 337.92, 70.56 | 980×205 |
| HealthDots | 104282723211688 | green halftone over the fill; crop like the fill | 28.8, 965.5, 342, 75 | 684×150 |
| SlotFrame | 113208646591112 | selected card's white frame + glow | 1488, 855.4, 183, 180 | 366×360 |
| SlotCardLoaded | 136432150610227 | selected card face (loaded) | 1519.9, 887.8, 120, 97 | 240×194 |
| SlotCardEmpty | 75843796966333 | dark card (empty / reloading) | 1517, 884.4, 125, 100 | 250×200 |
| Bracket | 140082200408743 | selection bracket + glow | 1477, 885.2, 48, 132 | 96×264 |
| QuickPanel | 139250095300659 | the F pill: slanted panel + keycap (texts are live labels) | 1719, 822, 154, 55 | 308×110 |
| RoundGlow | 134295142178160 | white radial alpha 0 → 0.6 at the corners (tint #1ED769) | full screen | 1024×576 |
| RoundSpeedLines | 93583207684728 | white speed lines (show at 10 %) | full screen | 1024×576 |
| RoundStreaks | 97189296848927 | 10 white light streaks | full screen | 1024×576 |
| HitFlash | 86572279402622 | white radial edge alpha (tint #FF283C) | full screen | 1024×576 |
| AmmoRing | 89660530223561 | white quarter ring r 56.4–64.8, centred on its box's top-left = crosshair centre + (3, 1) | 963, 541, 64.8, 64.8 | 260×260 |

## Pieces and ownership (one owner per script; everyone else reads only)

### A · "hud" helper
Owns:
- `MatchHud.Screens.GameplayHUDNew`
- `GameplayHUDNew.Final`
- `GameplayHUDNew.Trythis`
- `GameplayHUDNew.ServerStatus`
- `Final.Announce`, `Final.Coins`, `Final.XPFeed`: font lines only
- `MatchHud.HudMotion`: D1 only

Template: `Screen.HealthBar` (new), `Screen.QuickPill` (new), `Screen.Abilities` (key badges), `Screen.Player` (hidden on V5).

1. **Health bar (D3, M4, M5).**
   - **Section:** new `Screen.HealthBar` at the board's Health Bar group (25, 935, 349.4 × 108.8). Parts:
     - `Outline`: HealthOutline tinted #050505.
     - `Missing`: HealthFill tinted #F83F54, full width (the red behind).
     - `LastHit`: HealthFill tinted #FFF2F2, cropped to [f1, f0].
     - `Fill`: HealthFill tinted #21F997, cropped to [0, f].
     - `Dots`: HealthDots, cropped to [0, f].
     - `Value`: TextLabel, LG at 42.6 board px, white, UIStroke 4.5 #050505 (BaseThickness 4.5), right-aligned with its
       right edge at x 371.6, top y 935, "200".
   - **Binder** (stepPlayer gains a Slant look when `Screen.HealthBar` exists; hide the old `Screen.Player` on V5):
     - A hit: the number and the fill edge change at once. LastHit shows white from the new fraction to the old, holds
       0.3 s, then fades in 0.11 s Quad In. The red is the rest.
     - Regen (live rate, RegenDelay 1.3 s, 44 HP/s): the green follows HP and the red shrinks with it.
     - No overheal (D5).
     - Keep the live extras that still fit: the entrance, hidden under the open big map, and the ≤ 30 % number pulse.
   - **Phone (§6):** the bar goes top-left beside the map (a `TouchPosition` like the other sections; follow how the live
     code applies TouchPosition).
2. **Quick Melee pill (D9, M11).**
   - **Section:** new `Screen.QuickPill` at (1720, 823, 152 × 52). Parts:
     - `Panel`: the QuickPanel picture at its box.
     - `Key`: "F", LG white, over the keycap (centre ≈ 1745.8, 845.4; 31 × 31).
     - `Label`: "Quick Melee", LG white, left edge x 1779, y 843, 12 px tall.
     - `Cooldown`: a Frame #000 @ 55 % over the keycap, hidden.
     - A `Pose` UIScale.
   - **Binder:**
     - Shown with the live Melee binding: F on PC, R3 glyph on pad. Hidden on touch, where the live MELEE button exists.
     - On a melee use: UIScale 1.1 → 1 (0.22 s Back Out), a brightness flash (0.3 s Quad Out), and the Cooldown shade drains
       top-down over MeleeConfig's cooldown (0.9 s).
     - Find the client-side melee event.
3. **Ability cards (D10).** Keep the live slots: X / G / Z, the liquid cooldown, M13 unchanged. On V5, each slot's `Key`
   TextLabel becomes a badge below its card:
   - BackgroundColor3 #2B3348, BackgroundTransparency 0.1, no stroke;
   - 28.8 × 28.8 board px, centred under the card, top ≈ 7 px below the card's bottom;
   - LG 22 white.

   The binder keeps setting `Key.Text` per device.
4. **KeyBar hidden on V5 (D18):** Trythis honours `KeyBar:GetAttribute("Hidden")`.
5. **Clock (D2):** on V5, set the Timer attribute `ClockRoll = false` in the draft. Final's C2 roll is off there, so the text
   changes at once. The colours, the last-10-seconds kick and overtime stay live.
6. **D1:** in Duels the HUD stays on between rounds. The entrance plays only at match start, not at each round's respawn.
7. **Fonts set or measured in code:**
   - Trythis line ~250;
   - Final.Announce FONT ~187 and its measurement ~488;
   - Final.Coins FONT ~57;
   - Final.XPFeed measurement ~201;
   - ServerStatus measurement ~207 (MontserratBold).

   On V5 use LuckiestGuy. Derive it from the label's own font, so FinalV4 keeps FredokaOne.
8. **WeaponName:** on V5 (GunSlots `CardLook = "Showcase"`), GameplayHUDNew leaves WeaponName's text and tier looks to Cards
   (piece B).

Spec: `Tests.Hud.FinalV5Hud.spec`.

### B · "cards" helper
Owns: `MatchHud.Screens.GameplayHUDNew.Cards`.

Template: `Screen.GunSlots` on V5 gets `CardLook = "Showcase"`. Rebuild GunSlots' children for V5 per the board, keeping the
names GunSlots, Slot1–3, Render and WeaponName so the binder, touch and pad code keep working. Re-place the section to cover
the panel (board 1360–1866 × 873–1038).

Board (Weapon Panel 2352:101):
- **Name:** "ASSAULT RIFLE", LG 20.8, white @ 80 %, right-aligned ending at x 1492.5, y 966.6–987.6.
- **Bracket:** picture at (1477, 885.2, 48 × 132).
- **Slot centres:** x 1579.5 / 1697.9 / 1816.4, y 944.5.
- **Selected card:** a 121 × 121 box (SlotFrame + SlotCardLoaded pictures at their boxes).
- **Idle cards:** the same box at UIScale 0.82. The face is a Frame with a gradient #F5F6F5 → #C6C5C6 (top → bottom), 99.4 ×
  99.8 board px, with a white bottom strip 7.7 px.
- **Dark empty card:** SlotCardEmpty.
- **Key badges:** #2B3348 at 0.1 transparency, 28.8 px, LG 22 white "1 / 2 / 3", under each card at centre y 1023.3. They do
  NOT scale with the card.
- **Removed:** no ammo count, divider, ∞ or badge numbers (round 3). The ammo is the crosshair bar.

Motion:
- **M6 a shot:** nothing on the card.
- **M7 empty:**
  - SlotCardEmpty appears at once over the face;
  - the gun render greys (≈ 45 % see-through / desaturated);
  - the live auto-reload starts 0.2 s later.
- **M8 reload:** the dark card's clip shrinks from the bottom up, linear over the gun's reload time, from `ReloadEndsAt`.
- **M9 done:** the render flashes light and fades back (hold 0.12 s, then 0.5 s Quad Out).
- **M10 switch:**
  - the new card's UIScale goes 0.82 → 1 and the old one's 1 → 0.82 (0.12 s Quad Out);
  - the selected look cross-fades in 0.08 s;
  - the name changes at once.
- **D11:** class names in capitals: ASSAULT RIFLE, BURST RIFLE, SHOTGUN, SNIPER, PISTOL, LAUNCHER, GRENADE (the lobby's
  WeaponsModel.Classes, or a table).
- **D8:** a switch cancels the reload (the live rule). The holstered gun's card stays dark until it is back in hand, then
  auto-reloads.
- **D12:** the live 3-D renders with skins.
- **Kept:** W6 refused shake; touch (the live TouchSlots row, badges hidden, tap = switch); pad (d-pad glyphs on the badges).

Spec: `Tests.Hud.FinalV5Cards.spec`.

### C · "crosshair" helper
Owns: `MatchHud.Screens.CrosshairRig`, `Config.CrosshairConfig`, `MatchHud.Screens.InkWarning`.

Template: `Screen.Crosshair` on V5, for any parts that are not built at runtime.

On V5 the NewCrossHair's ink arc becomes the **ammo bar** (round 3 point 2, D24, D25, M14):
- **Ticks:** one per round of the held gun (Ammo / MagSize; AK 30, Burst 24, Shotgun 6, Sniper 5, Pistol 12, RPG 1; passives
  can change MagSize).
  - They sit on the board's quarter ring: centre = crosshair centre + (3, 1) board px, r 56.4–64.8, running from the
    bottom-left end (90°) to the top-right (0°).
  - Each tick is 70 % of its step (80 % when there are 12 or fewer).
  - Lit = white @ 95 %, spent = white @ 22 %, lit from the bottom end. **White, not team ink.**
- **A shot:** the top lit tick dims at once.
- **Top-up:** ticks relight one by one.
- **Low (≤ 25 %):** the lit ticks pulse toward red (the live rule).
- **Empty:** every tick dims, with one pink #F43476 flash (0.45 s Quad Out).
- **Reload:** the ticks hide (0.08 s) and the solid ring (the AmmoRing picture, or the live arc fill) grows from the bottom
  end to full over the reload (Linear, from `ReloadEndsAt`).
- **Reload done:** all ticks lit, the bar's UIScale 1.06 → 1 (0.22 s Quad Out).
- **Switch:** rebuild for the new magazine at once.
- **Utility slot (grenade / RPG):** one solid ring = the ink tank (live).
- **Idle:** the bar stays on while a gun is held (D24), with no 2 s fade. It tilts with the rig in Ink Form (live).
- **RELOAD / NO INK:** LuckiestGuy on V5.

Spec: `Tests.Hud.FinalV5Crosshair.spec`.

### D · "damage" helper
Owns: `MatchHud.Screens.CombatTextScreen` (and its template, `StarterGui.UI.CombatTextScreen`, if needed).

Build a **Look "Video"** for the damage numbers (round 3 point 3, D26–D28, M20):
- **Switch:** CombatTextScreen is its own ScreenGui. Put the switch where `DamageNumbers.Look` lives today and tell the lead the
  exact attribute and value to set at the swap. "Pop" stays the rollback.
- **What it shows:** one running total per enemy, above-right of the head (the live Pop placement, world-sized 1.5 studs,
  30–74 px at 1080p). No stack, no tilt.
- **Font and colour:** Luckiest Guy. The colour follows the latest hit:
  - body: fill #FFDCEB → aged #F25A8A, edge #D8336A, outline #3A1519;
  - headshot: fill #FFF8E0 → aged #F7E07A, edge #E8B83A, outline #3A2A14.

  Use a UIGradient (light top-right, deeper edge lower-left; Rotation ≈ 225) and a UIStroke of about 3 px.
- **A hit:** the text is the new total at once. It pops ×1 → ×1.25 in 0.03 s and back to ×1 in 0.12 s Quad Out; the fill
  flashes white (held 0.05 s, back in 0.08 s Quad Out).
- **No new hit:** from +0.15 s it shrinks to ×0.65 (0.25 s Quad Out); from +0.12 s the colour moves to its aged tone (0.35 s
  Linear).
- **Life:** it holds 1.5 s after the last hit, then fades in 0.2 s Quad Out.
- **A splat:** pinned where the enemy fell (live), keeps its hit colour, no red (D27).
- **Merge window:** the live 0.06 s (shotgun pellets add into one hit).

Re-check against the video: `source/frames/dmg11_A*.jpg`, `dmg11_B*.jpg`, `dmg11_C*.jpg`, `dmgcol/_all.png`, `dmg_*.jpg`.

Spec: `Tests.Hud.FinalV5Damage.spec`.

### E · "round" helper
Owns:
- `MatchHud.Screens.GameplayScreen.HitInk`
- `GameplayScreen.StripFeed`
- `MatchHud.Screens.HudCallouts`
- `GameplayHUDNew.Final.Roster`
- a NEW module `MatchHud.Screens.GameplayHUDNew.RoundEnd`
- hooks in `MatchHud` / `GameplayScreen` (hot shared files: smallest exact hunks, all listed in your report)

Template, in the draft:
- `Screen.RoundEnd` (new);
- `Screen.HitFlash` (new, on top: ZIndex above every Screen child; the highest today is 30);
- `Overlays.RoundFlash` (new, under the HUD: Overlays is at z 0, below Screen at z 1);
- `EnemyInkBorder` attribute `HitGoo = false` on V5 (D4).

1. **Round end in Duels (D14–D17, M16–M19, E3, E4).**
   - **Trigger:** the Duel RoundOver banner (MatchMachine `Notify` Kind "Banner", `Data.Id` "RoundOver", `WinnerTeamId`,
     0 = drawn). Show ROUND WON (your team) / ROUND LOST / ROUND DRAW instead of the band's "ROUND OVER!" / "ROUND DRAW!" row.
   - **Small "ROUND":** LG 41.6, #3D3141 @ 72 %, fades in 0.1 s at +0.12 s.
   - **Big word:** LG 89.1, with a shadow copy offset 1.5 / 4.5. It slams UIScale 2.4 → 1 in 0.14 s Quad In.

     | Word | UIGradient | UIStroke | Shadow |
     |---|---|---|---|
     | WON | #5EFBC2 → #45D2F6 | 6.5 #0E4C4E | #0E4C4E |
     | LOST | #FF9AA8 → #F83F54 | #5C1322 | #5C1322 |
     | DRAW | #F2F3F5 → #A3A8B5 | #2B2F38 | #2B2F38 |

   - **WON only:**
     - **E3:** RoundGlow (tint #1ED769) shows at once, holds 0.25 s, fades 1.4 s Linear.
     - **E4:** RoundStreaks show at once, UIScale 1 → 1.06 in 0.6 s Quad Out, fading 0.6 s Quad In from +0.08 s.
       RoundSpeedLines start at 10 % and fade in 0.8 s Quad Out from +0.1 s.
   - **Hold:** the words stay until the SPAWN wipe covers the screen (M18), then go.
   - **MATCH POINT (D15):** when a side needs one more round win (TeamScores vs ScoreLimit − 1), at the next round's start.
     Small "MATCH" + big "POINT" in WON's colours, UIScale 1.3 → 1 in 0.15 s Back Out, hold 2.6 s, fade 0.3 s Quad Out.
   - **Top 10 (D17):** fades out in 0.15 s while the round-end words show, and comes back after (Roster).
   - **Board:** Small at (895, 204, 131 × 42), centred on x 960.5. Big at (861, 255, 199 × 89), centred on x 960.5; widen its
     box for POINT / LOST / DRAW.
2. **Hit flash E1 (D4).**
   - On DamageTaken (the local player hit), `Screen.HitFlash` (the HitFlash picture tinted #FF283C) goes transparency 1 → 0 in
     0.05 s Quad Out, holds 0.12 s, then → 1 in 0.26 s Quad Out. A new hit restarts it.
   - HitInk's goo is off on V5. The damage arrows, low-HP edges and contrast pulse stay.
3. **Kill feed (D7, D19, M15).** StripFeed on V5:
   - 4 rows; row life 8 s (live).
   - **Enter:** the whole row slides 40 px in from the left and fades in (0.3 s Cubic Out). No strip wipe, » pop, stamp or
     shine.
   - **Older rows** step up one row (0.2 s Cubic Out; the live spring is fine if close).
   - **Leave:** 40.5 px left + fade 0.3 s Quad In (live).
   - **Your splats:** the dark strip with your name in yellow #FFDE36 (no gold / red strips).
   - **Font:** Luckiest Guy (StripFeed ~line 942, `Font.fromName`).
4. **Fonts:** HudCallouts (lines ~145 / ~153) and Roster's FONT (~69) use LuckiestGuy on V5.

Spec: `Tests.Hud.FinalV5Round.spec`.

### Lead
- Done: art and uploads, the draft base.
- Next:
  - the FinalHud spec's Version pin;
  - the swap and rollback;
  - the full suite;
  - the live playtests (Duel and TDM), and the comparison with the video;
  - records and memory.

## Reporting (every helper)

- Write `reference/gameplay_ui_build/<piece>/CHANGES.md`:
  - what changed;
  - each script's bytes / checksum before → after;
  - your template builder;
  - spec results;
  - Edit previews / captures in `<piece>/captures/`;
  - anything owed.
- Keep before/after copies of every script you change in `<piece>/before/` and `<piece>/after/`.
- End with a short report:
  - what's done (the checksums);
  - specs;
  - what the lead must set at the swap (attributes);
  - live checks owed.
- Do not write memory files. Do not edit files you don't own: if you need a change in another piece's script, say so in your
  report and the lead relays it.
