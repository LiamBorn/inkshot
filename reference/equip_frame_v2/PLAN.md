# Equip frame v2: plan for your Figma design (2026-10-14)

**Request (user, 2026-10-14, with a screenshot of the Figma design and the RIVALS clip):** a detailed plan, with
videos, for the Equip frame design in Figma (Splatoon UI → Gameplay HUD): Primary, Secondary, Utility and Ability.
The frame shows when a player loads into a match and every time they respawn.
1. Animate, tween and add effects to the frame, like the clip.
2. Pick a Primary, Secondary, Utility and Ability at every join and every respawn, with saves for quick spawning.
3. Every weapon has its name next to it.
4. Players can save loadouts.

**Status: BUILT + LIVE in WIP (2026-10-14).** The user said "Lets make this live", and this design replaced the temp
frame: `StarterGui.UI.EquipScreen` (`Version = "EquipV2"`), with the old one parked in Drafts. The record, rollback and
playtest are in `build/CHANGES.md`. C11 (no card background) was reverted at the user's request.

**Earlier status (2026-10-14):** the user chose **every recommendation (D1-D12 ★)** and said to hold off on making it
live. §15 step 1 is done: the v2 changes are drawn in Figma (below). Nothing in the WIP place changed. The live temp
Equip frame from 2026-10-13 (`reference/equip_frame/`) keeps running until this design replaces it.

**Drawn in Figma** (Gameplay HUD page, below Group 469; Group 469 itself is untouched):
- Section `834:146` "Equip v2 · all recommendations (2026-10-14)" at 5066, 15930.
- `835:146` **EquipScreen v2 · Respawn**: C1-C3, C5, C8, C10, C11 (card fills removed, 2026-10-14). Layers use the §10.3 names: Header, Slot1-4
  (Base / Render / Badge / ItemName), Outline, Tab, QuickLoadouts (Loadout1-4 › Item1-4, CardRing), Choices
  (Tile1-5), SaveBtn (Face / Label / Target), Looks (hidden tier faces). The `MockBackground (skip on import)` rect
  is the Figma mock.
- `836:149` **EquipScreen v2 · Join**: the same, plus SaveBtn at 0.92 scale, the gold SpawnBtn with an F Keycap
  (C4), and BackBtn (C9).
- `836:148` annotation: the death card area (not part of the screen).
- `837:146` **Equip v2 · States**: tile normal / hover / current / locked / dimmed / Random, the 5 tier faces, card
  selected / EDITED / SAVED!, ring + tabs + skip tag, buttons, motion notes.
- `834:147` the art holder: 12 uploaded pictures; image hashes are in the frames' fills.
- Screenshots: `figma/v2/`.

**Where things are**
- This plan: `reference/equip_frame_v2/PLAN.md`.
- The design: Figma file "Splatoon UI" (`6bTQxv11dp3IMSu63qjgwm`), page Gameplay HUD, **Group 469** (node
  `814:1069`, at 5066, 11930, 1920×1080). Read-only copies: `figma/group469.png` (screenshot), `figma/group469.xml`
  (layer tree), `figma/parts/` (exports), `figma/svg/` (vector paths), `figma/raw/` (source images).
- Interactive preview + videos: private Artifact https://claude.ai/artifact/SGPtdCXALhsKS8xioYCCW9. Source `preview/`:
  - `python3 preview/build.py` rebuilds `index.html` (the published page), `index.local.html` (serve `preview/`
    with `python3 -m http.server`) and `record.html` (bare stage).
- Videos: `videos/equip_v2_{join,respawn,save,motion}.mp4`, 1920×1080, 30 fps (§9).
  `tools/render_videos.sh` re-renders them from the preview.
- Tools:
  - `tools/prep_art.py` cuts the tiles and the button out of the Figma exports and makes the gold Spawn button.
  - `tools/record.mjs` is headless Chrome on port 9379. It refuses a port that already answers.
  - `tools/mp4` turns frames into H.264 (AVFoundation, since there's no ffmpeg).
- v1 (the live temp frame): plan `reference/equip_frame/PLAN.md`, build record
  `reference/equip_frame/build/CHANGES.md` (checksums, template contract, rollback).

---

## 1. Summary

- **Your design becomes the Equip frame.** The live controller, model and remotes stay. Only the screen (template
  + view binder) is new, plus one small server addition for unsaved picks (§10.2).
- **The layout is your Figma frame:**
  - the black "Map: …" pill;
  - 4 tapered slots with number badges;
  - 5 rarity tiles;
  - 4 loadout cards on the left (the selected one has the white ring);
  - the green Save Loadout button.
- **What v2 adds to it:**
  1. **Names everywhere.** Under every slot picture, every tile picture and every card picture.
  2. **A category tab** (PRIMARY / SECONDARY / UTILITY / ABILITY) that hangs off the white slot ring.
  3. **Save Loadout moves up** from y 756 to y 629. At 717-795 it would sit under the death screen's SPLATTED BY card.
  4. **A gold Spawn button** next to Save at join (your button, recoloured).
  5. **EDITED and SAVED! states** on the cards.
  6. **Locked tiles** (padlock + price) for guns you don't own.
  7. Two fixes: slot 4's badge says "3", and the tile row sits 7 px left of centre.
- **How saving works (★ D2 A):**
  - picks change *this life's* loadout only, and the highlighted card shows EDITED;
  - **Save Loadout** writes the 4 slots into the highlighted card;
  - clicking a card (or pressing 1-4) loads it into the slots: that's the quick spawn;
  - you always spawn with what is in the 4 slots, saved or not.
- **Motion (★ D8):**
  - entrances use the game's ¼-speed InkSplat look;
  - hover, pick, save and load run at full speed, paced like the clip (4 picks in about 3 s);
  - every tile gets a shine sweep in your halftone style.
- **Same timing as the live frame:**
  - respawn: lands 0.55 s after the splat and locks when the respawn wipe starts (8.6 s) or at RESPAWN NOW;
  - join: the lobby SPAWN opens it, and Spawn / F deploys.

## 2. Your design, part by part (Group 469)

Positions are relative to the 1920×1080 frame. "Use" says what the game does with each part.

| Figma part (node) | Where, size | What it is | Use in the game |
|---|---|---|---|
| `Background` (814:1070) | 0,0 1920×1080, r50, 10 px grey stroke | baseplate screenshot + rounded border | **mock backdrop, not imported** (the world / death cam is behind the frame) |
| `Group 481` (814:1478): `Rectangle 9764` + text | 610,178 696×75, r40, black 0.85 | "Map: Test Map", Fredoka Bold 65 | `Header`: "Map: <map name>" |
| `1`…`4` (816:1756, 1763, 1788, 1794): `Rectangle 9754` | x 683/825/967/1109, y 280, 128×128 | tapered slot, black 0 → 0.98 down, grey edge | `Slot1-4` |
| — `Render` | (6,16) 115×109 | placeholder water gun | the slot's 3D gun render or ability art |
| — `Slot` badge: `Rectangle 3` + text | (4,5) 24×24, black, r2, blur 2, Fredoka Bold 15 | 1, 2, 3, **3** | 1-4 (slot 4's "3" is a typo, §3) |
| `Rectangle 9755` in slot 2 (816:1769) | 128 box, 10 px white outside | the "picking now" ring | `Outline`, slides between slots |
| `Loadout1-4` (825:2580, 2599, 2625, 2639) | x 181, y 223/371/519/667, 374×128, black 0.8, grey edge | saved loadout card | `QuickLoadouts.Loadout1-4` (v2: no fill, C11) |
| — `Slot` badge | (13,13) 30×30, Fredoka Bold 20 | 1-4 | also the key (1-4) |
| — `Group 505-508` › `Render` | (43 + 80i, 28) 80×76 | 4 placeholder guns | the card's 4 items |
| `Rectangle 9754` (stroke) in Loadout2 (825:2613) | 394×148, 10 px white | selected card ring | `CardRing` |
| `Epic` / `Rare` / `Uncommon` / `Common` / `Legendary` (817:1897, 817:1884, 816:1870, 816:1828, 817:1910) | x 605-1301, y 435, 128×128, step 142 | rarity tiles: dark-to-colour gradient, halftone (overlay 0.25), stripes (overlay 0.3), shine | `Choices.Tile` faces, one per tier (§7) |
| `Close` (826:2652): `Base` + text | 780,717 359×78 | green button (gradients, inner line, stripes, halftone, black outline); "Save Loadout" Fredoka Bold 35 with a 3 px black stroke | `SaveBtn` (and its gold copy `SpawnBtn`) |

**What the screenshot shows:** a mid-pick moment. Slot 1 holds a gun, the ring is on slot 2 (empty), card 2 is
selected. The preview opens on the same state: card 2 selected, ring on slot 1.

**Things found while reading the file**
- No weapon names anywhere yet (requirement 3).
- Slot 4's badge text is "3" (text node 816:1798).
- The tile row is centred on x 953; the slots and the pill are on 960 / 958.
- At y 717-795, Save Loadout sits right where the death screen draws SPLATTED BY (from about y 696) and the killer
  avatar (617-773, 762-918).
- There's no way to deploy at join: no Spawn / Play button.
- Text is Fredoka **Bold** (variable Fredoka). Roblox has FredokaOne. Every earlier import mapped Fredoka to
  FredokaOne, and the preview uses FredokaOne so it looks like the game will.
- The tiles' Legendary is gold (112, 73, 0). The game's `Rarity.Legendary` (crate skins) is coral red
  (232, 96, 104). This only matters if tile colour follows skin rarity (D4 B).
- The button group is named `Close` (copied from another screen). Rename it to `SaveBtn` before the import, so the
  importer names the button for what it does.
- Exports through the MCP come back on Figma's canvas grey (30, 30, 30). The preview rebuilt the shapes from the
  SVG paths, and cut the tiles and the button out with the design's own radii. The Studio import uses the skill's
  transparent sprite sheet (a temp page, §15).

## 3. What v2 changes in the design (to draw in Figma, ★ D1 A)

| # | Change | Why |
|---|---|---|
| C1 | **Names:** slots 18 px at the bottom inside the slot; tiles 19 px at the bottom over a dark fade; cards 14 px under each of the 4 pictures. All FredokaOne, white, black stroke. Short names (★ D5 A): AK, Burst Rifle, Shotgun, Sniper, Pistol, Grenade, RPG, Tidal Slam, Tempest, Random. | requirement 3; fits 128 px tiles and 80 px card cells |
| C2 | **Category tab** under the ring: black pill 128×24, 2 px white edge, 15 px caps text (PRIMARY / SECONDARY / UTILITY / ABILITY) at y 421 | the design has no category label; the tab moves with the ring |
| C3 | **Save Loadout** at y 629 (centre); at join it moves left to x 781 at 0.92 scale | stays clear of the death card in every mode |
| C4 | **Spawn** button (join only): the same button turned gold, "Spawn" + an F key cap, x 1139 | the design has no deploy action |
| C5 | **Save target badge**: the card number (e.g. "2") on the left of Save Loadout | tells you which card Save writes to |
| C6 | **EDITED** tag on the highlighted card (yellow on black, top right) and the **SAVED!** stamp (green, −7°) | shows unsaved and saved states (requirement 4) |
| C7 | **Locked tile:** greyed face, padlock, coin + price instead of the name | new players own 1 primary; the row isn't empty and points at the shop |
| C8 | **Current pick on a tile:** white 5 px ring + white check (your ring language). Hover: the ring at 55 %. | which tile is in the slot right now |
| C9 | **Back** pill (join only), bottom left: black 0.85, Backspace cap + "Back" | leave without deploying |
| C10 | Fix slot 4's badge to "4"; centre the tiles on 960 | file fixes |
| ~~C11~~ | ~~No background on the saved-loadout cards~~. **Reverted the same day (user: "include this background in the saved loadouts")**: the cards keep the Figma's black 0.8 fill + grey edge. | the user's call |

## 4. When the frame shows

Same rules as the live frame (v1 plan §3, verified live on 2026-10-13):

| Moment | Respawn (TDM / CTF) | Join (lobby SPAWN) |
|---|---|---|
| Open | 0.55 s after the splat, above the unchanged death card; world blur 0 → 6 | SPAWN / F in the lobby; lobby blur 0 → 14 |
| Clickable | from about 0.7 s | at once |
| Spawn | RESPAWN NOW after 5 s (Space / pad A / tap), or the auto respawn at 10 s | the Spawn button / F / pad X; between rounds it queues ("SPAWNING…") as today |
| Lock | at RESPAWN NOW, or when the respawn wipe starts (RespawnAt − 1.4 = 8.6 s) | at Spawn |
| Close without spawning | — | Back / Backspace / pad B |
| Hidden while | M (map) or Tab (leaderboard) is held | — |
| Not shown | Gun Game and other modes without own loadouts; bots; spectators; match end | the same |

The frame only uses the space above the death card: lowest part y 672 (Save, hovered), death card from y ~696.
The card column (x 181-555) stays left of the killer avatar (x 617+).

## 5. How picking works

The state is the 4 saved cards, the **highlighted card** (`Selected`), and the **slots**: this life's picks.

1. **Open:** the slots hold the highlighted card's items. If you edited and didn't save last life, they hold your
   last edit instead (★ D3 A). The ring sits on slot 1 (PRIMARY), and that category's tiles are shown with the
   current one ringed and checked.
2. **Pick a tile:**
   - the picture flies into the active slot and the slot takes it;
   - the card shows EDITED if the slots now differ from it;
   - the ring moves to the next category with 2+ owned items. A single-choice category (today: Secondary, Ink
     Pistol only) gets a pulse and an "ONLY ONE OWNED" tag.
3. **After the last category: READY.** The ring and tab leave, the tiles dim, and Save (if edited) and Spawn
   (join) pulse. Click any slot, or Q / E, to pick again.
4. **Load a card** (click, or 1-4):
   - it becomes the highlighted card and its 4 pictures fly into the slots;
   - any unsaved edit is dropped. The EDITED tag warns first, and the edit isn't lost by surprise because Save is
     one click away (D3).
5. **Random** (the dice tile, first in any category with 2+ owned): the slot shows the dice. One owned item is rolled
   at the spawn. ★ D7 A: the server rolls, and Random can be saved into a card.
6. **Locked tiles** can't be picked. Hovering one says "Ink Sniper: buy it in the Shop for 3,000 coins"; a click
   gives a small "no" press.
7. **Spawn / lock:** the 4 slots are what you spawn with: the server equips them at the spawn (§10.2).

**Keys and devices**

| Action | Keyboard / mouse | Gamepad | Touch |
|---|---|---|---|
| Pick | click a tile; ← / → then Enter | d-pad / stick, A | tap |
| Category | Q / E, or click a slot | LB / RB | tap a slot |
| Load card | 1-4, or click a card | d-pad to the card column, A | tap a card |
| Save Loadout | S, or click | Y | tap |
| Respawn now | Space (unchanged) | X while the frame is open (A picks) | tap the countdown |
| Spawn (join) | F, or click Spawn | X | tap Spawn |
| Back (join) | Backspace | B | Back |

The v1 bindings are kept:
- ContextActionService priority 3100, bound only while the frame shows and the map is closed;
- the lobby's InputRouting handles F / Backspace / Q / E at join;
- `S` and pad Y are new. Pad Y is the in-game Special button, which doesn't matter while dead or in the lobby.

## 6. Saving loadouts (requirement 4) and quick spawning (requirement 2)

- **Save Loadout** (button, S, pad Y) writes the 4 slots into the highlighted card:
  - one `RequestSaveLoadout(LoadoutRules.payload(index, loadout))`, the remote the lobby already uses (burst 4, 1 per
    second, validated against ownership);
  - skins: a slot keeps the card's saved skin if it's the same item, otherwise Default (`LoadoutRules.withItem`);
  - the save is sent at once (no debounce: it's one deliberate click). EquipSender's token bucket still guards
    spam.
- **What you see:**
  - the 4 slot pictures fly down into the card's 4 cells;
  - the card punches, its ring flashes green and SAVED! stamps over it;
  - EDITED goes away.
  - Pressing Save on an unchanged card says "Loadout 2 is already saved" and sends nothing.
- **Refused save** (`LoadoutResult Ok = false`): the card shakes, keeps EDITED and shows a one-line reason
  ("You don't own that yet").
- **To save into a different card:** load that card first, change it, then Save. One highlighted card means Save
  always writes where the ring is. ★ D2 A. "Save to…" (pick any card as the target) is D2 C.
- **Quick spawning:**
  - press **1-4** (or click a card) and then Space / F: two presses and you're in with a saved loadout;
  - doing nothing respawns you with the same slots as last life.
  - ★ D9 A: a card click never spawns by itself, so you can load a card and then tweak it. D9 B (a card click
    after GO also respawns) was the v1 option.
- **The highlighted card is remembered:**
  - `RequestSelectLoadout{Index}` goes out when you load a card (rate 5 / 2 per s);
  - the lobby, the Weapons screen and the next match start on it;
  - at join, `RequestDeploy{LoadoutIndex}` carries it as today.
- **Unsaved edits** live for the rest of the server session: the next death opens with them, and the EDITED tag is
  still on (★ D3 A). They're never written to the profile unless you press Save.

## 7. Names (requirement 3) and tile colours

**Names** come from `ItemCatalog.DisplayName` through `Common.itemName`. ★ D5 A: drop the leading "Ink " on the
frame. Every gun has it, and dropping it makes the names fit 128 px tiles at 19 px.

| Item id | Name on the frame | Full name (HUD, Shop, hover) | Tile tier (★ D4 A) |
|---|---|---|---|
| InkAK | AK | Ink AK | Common (starter) |
| InkBurstRifle | Burst Rifle | Ink Burst Rifle | Uncommon (1,500) |
| InkShotgun | Shotgun | Ink Shotgun | Rare (2,000) |
| InkSniper | Sniper | Ink Sniper | Epic (3,000) |
| InkPistol | Pistol | Ink Pistol | Common (starter) |
| InkGrenade | Grenade | Ink Grenade | Common (starter) |
| InkRPG | RPG | Ink RPG | Legendary (3,500) |
| TidalSlam | Tidal Slam | Tidal Slam | Rare (pick for looks; abilities are free) |
| InkTempest | Tempest | Ink Tempest | Epic (pick for looks) |
| Random | Random | Random | Common (the dice) |

- The names are `FitLine` labels with no UITextSizeConstraint (the import lesson), so a longer name shrinks instead
  of being cut off. A future gun only needs a `DisplayName`.
- **Tile colour (D4):**
  - ★ A uses a price tier from a small client table `EquipTiers` (one line per item, easy to change). It gives
    the colourful row of your design even for a new player.
  - B uses the equipped skin's crate rarity: real data, but most tiles would be grey until players own skins.
  - C uses one colour per category.
- **Pictures:**
  - guns use `WeaponModels.icon` (the 3D renders the live frame, LOADOUT editor and shop use), with the card's
    skin for that slot;
  - abilities use the HUD pictograms (Tidal Slam splash, Ink Tempest cloud);
  - Random uses the shop dice;
  - everything is preloaded when the screen binds, so no tile is ever blank. That was the clip's one flaw.
- Your cartoon water gun (`Render`) is a placeholder. Real per-weapon cartoon icons would be D10 B (art to make).

## 8. Motion and effects (requirement 1)

**Rule** (same as the HUD, lobby and v1 work):
- decoration uses the InkSplat kit at the game's ¼-speed look (`InkSplat.TimeScale = 4`);
- feedback (hover, press, pick, save, load) runs at full speed;
- the frame is clickable before the entrance finishes.

| Moment | What moves | Curve / numbers | Clip (RIVALS) |
|---|---|---|---|
| Open | world blur 0 → 6 (respawn) / 14 (join) + scrim | outCubic 0.30 s | blurred from frame 1 |
| Open | pill | `Panel`, TS 4 | static |
| Open | 4 slots | `Splat`, TS 4, 0.05 s stagger, alternating turn | appear at once |
| Open | loadout cards | `Panel` + slide in from 60 px left, 0.06 s stagger | — |
| Open | card ring | `Dot` TS 2 + slide in with the cards | — |
| Open | tiles | `Splat` TS 4, 0.035 s stagger, 3 team-ink droplets each, then one **shine sweep** across each tile | appear at once |
| Open | Save / Spawn | `Splat` TS 4 (+0.25 / +0.30 s) | — |
| Open | slot ring + tab | `Dot` TS 2 at +0.42 s; tab `Stamp` | the ring pops |
| Hover | tile | ×1.10 + lift 6 px (in 0.10 s, out 0.12 s); ring 55 %; gun tilts −5°; one shine sweep (0.35 s) | ×1.1 in ~0.12 s |
| Hover | card / slot / button | ×1.03 / ×1.05 / ×1.05 | — |
| Press | anything | 0.93 → 1.06 → 1 in 0.26 s (`HudMotion.press`) | shrink on press |
| Pick | picture tile → slot | quadratic arc 150 px high, 0.30 s outCubic, −10° → 0°, 3 trail droplets | instant |
| Land | slot | punch 1.18; team-ink ring (`burst`, 0.4 s); 6 droplets | — |
| Next category | ring + tab | slide 0.16 s, ring pops from 0.82 (`Dot`) | pop on arrival |
| Next category | tiles | old `dry` 0.16 s; new `Splat` TS 1.5, 0.035 s stagger, + sweep | instant swap |
| Single choice | that slot | punch 1.08 + "ONLY ONE OWNED" tab for 0.9 s | — |
| First edit | card | EDITED tag pops (1.6 → 1, −8° → 0°, 0.28 s); card punch 1.04 | — |
| Edited | Save | gentle breathe (×1 → 1.035, 1.1 s period) + brighter face | — |
| READY | ring, tiles, buttons | ring + tab `dry`; tiles dim to 62 %; slots punch 1.07 one by one (0.07 s); Spawn punch 1.10 + breathe | — |
| Load card | card ring | slide 0.18 s to the new card, `Dot` from 0.9 | — |
| Load card | 4 pictures card → slots | arc 90 px, 0.30 s, 0.05 s stagger; each slot flips (picture swaps mid-flip) + punch 1.12 + 3 droplets | — |
| Save | button | press + white stripe sweep across the face (0.4 s, overlay) | — |
| Save | 4 pictures slots → card | arc 70 px down, 0.32 s, 0.05 s stagger; 2 green droplets per cell | — |
| Saved | card | punch 1.07; ring green 0.35 s; SAVED! stamp (1.7 → 0.94 → 1, holds ~0.7 s, fades); 8 green droplets around the card | — |
| Close | everything | `dry` TS 1.5, 0.012 s stagger; blur → 0 in 0.30 s | blur out 0.32 s |
| Spawn | — | the existing SplatWipe and HUD Intro / Reland, unchanged | HUD slides in |

- **Team ink:** droplets and rings use the player's team ink (`OpenWipe.inkColor()`). Save uses the button's green
  (60, 241, 5), and the death screen keeps the killer's ink.
- **Sounds** (UiFx cues): hover `UiHover`, pick `UiClick`, land `UiSplatIn` (low), save `UiConfirm`, locked
  `UiError`, back `UiBack`.
- **Reduced motion:** the game ignores the Roblox setting on purpose (`HonorReducedMotion`); `UiFx.IsReducedMotion()`
  still covers it if that ever changes.
- **The shine sweep** is new. Each tile gets a `Sweep` frame (white gradient, overlay-style, ±150 % X) inside its
  clipped face. The Studio version is a UIGradient Offset tween on a white ImageLabel inside `Face` (`ClipsDescendants`).

## 9. Videos

All four are recorded from the preview, frame by frame (exact timing), at 1920×1080, 30 fps.

| File | Length | What it shows |
|---|---|---|
| `equip_v2_join.mp4` | 12.6 s | Lobby SPAWN → the frame opens → Primary Shotgun → Secondary passed → Utility RPG → Ability Tidal Slam → card 2 EDITED → **Save Loadout** → SAVED! → **Spawn** → deploy wipe → HUD |
| `equip_v2_respawn.mp4` | 10.6 s | Splat → death screen → frame lands → **3** loads card 3 → Ability changed (unsaved, EDITED) → GO → RESPAWN NOW → you spawn with the edit; card 3 stays as saved |
| `equip_v2_save.mp4` | 13.2 s | Respawn: **4** loads card 4 → hover the locked Sniper (Shop price) → Primary **Random** → Save into card 4 (dice in the card) → auto respawn at 8.6 s → Random rolls |
| `equip_v2_motion.mp4` | 20.4 s | The join flow at **½ speed** with captions naming each effect and its timing |

## 10. Technical design

### 10.1 Client

The live v1 controller stays. Only the screen it drives changes.

| Piece | Change |
|---|---|
| `StarterGui.UI.EquipScreen` | **replaced** by the Figma import (Drafts first). The Board is 1920×1080, all anchors 0.5, Center + Scaler as every import. The v1 template goes to `Drafts.EquipScreen_Temp`. |
| `EquipController.EquipView` | gets a sibling **`EquipViewV2`** (binder for the new names, §10.3). A dispatcher picks it from the template's `Style` attribute ("V2"), with V1 as the rollback (the go-live skill's dispatcher pattern). |
| `EquipModel` | **draft rules**: `slots` separate from `Loadouts[Selected]`; `edited()`; `save()` copies the slots into the selected card; `quick(i)` loads a card and drops the draft; `Random` is a value a slot or a card can hold (D7 A). The pure tests extend `EquipCore.spec`. |
| `EquipSender` | `Save(index, payload)` sends at once on the button (the debounce is only for picks today). New `Equip(slots)` sends `RequestEquipLoadout` with the slots; flush order is select → equip → saves. |
| `EquipMotion` | new curves: `sweep(t)`, `breathe(t)`, `stamp(t)` (SAVED!), flight targets for card cells. `T` keeps the v1 numbers; the new ones are listed in §8. |
| `UIController` / `LobbyController` hooks | unchanged: `BeforeRespawnNow` flushes (now select → equip → saves), and `deploy()` sends `LoadoutIndex`. |
| `EquipTiers` (new, tiny) | item id → tile tier (§7), read by the view. |

### 10.2 Server: unsaved picks for this life (D2 A)

Today the server spawns you with your *selected saved* loadout (`WeaponService.onCharacterSpawned` →
`savedSlots(player, …)`, WeaponService:986 / :1041). For "pick without saving" it needs to know the slots for the
next spawn:
- **New remote `RequestEquipLoadout`:**
  - `c2s("EquipLoadoutRequest", "InventoryService", 4, 1, "The Equip frame's slots for the next spawn in this match (not saved); validated like a save.")`;
  - payload `{ Primary, Secondary, Utility, Special, Skins }`, checked by `RequestSchemas` and the same ownership
    rules as `RequestSaveLoadout`;
  - the name has no result word, so `NoClientDamage.spec` (Damage / Health / Kill / Eliminat / Respawn / Heal) passes.
- **InventoryService** keeps `pendingEquip[player]`:
  - cleared when you load a card, when a save matches it, at match end and when you leave;
  - never written to the profile.
- **`savedSlots`** prefers `pendingEquip[player]` when it's set. A Random slot is rolled there among owned items
  (D7 A): one roll per spawn, done by the server.
- **Ordering:** the client sends the equip in the same frame as RESPAWN NOW / the lock / Spawn, before
  `RequestRespawnNow` / `RequestDeploy`. The server reads it at `CharacterSpawned`, after `_prepare` (map wait, up
  to 2 s), so even a late arrival lands in time. This is the same slack argument v1 relied on.
- **D7 A (Random saved in a card):**
  - `LoadoutRules` accepts the id `"Random"` for a slot with 2+ owned items;
  - profile v11, migration step 10: no data change, the validator just widens. The peer sessions took v9 and v10;
    re-check the current number first.
  - WeaponService rolls at the spawn.
- **Without D2 A** (D2 B), nothing on the server changes: picks auto-save as in v1, and Save Loadout becomes "save
  the slots into another card".

### 10.3 Template contract v2 (names the binder reads)

`Screen.Board.`:
- `Header.Label`
- `Slot1-4.{Base, Render, Badge.Number, ItemName}`
- `Outline`, `Tab.Label`
- `QuickLoadouts.Loadout1-4.{Base, Badge.Number, Item1-4.{Render, ItemName}, Edited, Saved}`, `CardRing`
- `Choices.Tile` (template: `Face.{Tier, Halftone, Stripes, Sweep, Shade}`, `Render`, `ItemName`, `Ring`, `Check`,
  `Lock`, `Price`)
- `SaveBtn.{Face, Stripes, Target, Label}`, `SpawnBtn.{Face, Stripes, Label, Keycap}`, `BackBtn`
- `Looks.TierCommon … TierLegendary` (the 5 tile faces, cloned per tile)

Rules:
- Name the layers like this in Figma before the import. The planner keeps Figma names, and "never name a child
  `Name`" still applies.
- Phones use `Touch*` attributes (height < 500 px):
  - tiles ×1.3 with names ×1.35;
  - cards become 4 round pips in a row above the slots (number + primary picture);
  - Save / Spawn at 0.8× along the bottom;
  - tap targets ≥ 44 px (`UiFx.MinTouchSize`).
- Checked by the layout probe at 11 sizes, like v1.

### 10.4 Performance
- At most 5 tiles + 4 slots + 16 card cells use ViewportFrames, which is the same count as v1.
- The renders are cached per item + skin, and pictures that fly are clones of the cached ones.
- Sweeps and breathe are UIGradient / UIScale tweens, so there are no new RenderStepped handlers. The v1 Heartbeat
  watch drives the lock.

## 11. Phones and controller
- **Phone:**
  - the death card covers less on a phone, but the tiles must stay ≥ 44 px, so the card column becomes pips (§10.3);
  - the RESPAWN NOW tap stays the only respawn control;
  - Save is a tap. There's no S key on a phone.
- **Controller:**
  - the selection starts on the active slot's first tile;
  - LB / RB change category and Y saves;
  - moving left from the tiles reaches the cards, and A on a card loads it;
  - X respawns (A picks), as v1.

## 12. Edge cases
- **Save during the lock window** (after the wipe starts): ignored, and the frame is already drying.
- **Save refused** (sold item, bad payload): §6. The slots keep the edit, so you still spawn with it this life.
- **Edit, then load another card:** the edit is dropped. If that becomes annoying in tests, keep one edit per card
  (D3 B).
- **A card holds an item you no longer own** (refund / admin): the card shows it locked, loading the card puts
  Random or the first owned item in that slot, and EDITED shows.
- **Splatted again right after a respawn:** the frame reopens with the current slots.
- **Gun Game / modes without own loadouts:** the frame stays off (v1 `NoLoadoutModes`).
- **Leaving mid-pick:** the pending equip is dropped server side, and saved cards are untouched.
- **Two quick Saves:** the second waits for a token (burst 4, 1 per second), and the stamp plays once per sent save.
- **Map / Tab held:** the frame hides, and timers and the lock still run.

## 13. Tests and checks
- **`EquipCore.spec`** (pure):
  - draft vs saved, `edited()`;
  - save copies the slots and clears edited;
  - quick drops the draft;
  - Random as a saved value, and a refused Random in a single-choice slot;
  - locked items can't be picked;
  - flush order select → equip → save.
- **`EquipView.spec`:** every contract name in §10.3 exists in the template; names fit (FitLine, no size
  constraint); tier faces per item; the Save target badge shows the card number.
- **Server specs:**
  - `RequestEquipLoadout` schema + ownership (refuses not-owned, wrong slot, Random with one owned);
  - `pendingEquip` is used at the next spawn and cleared on select / leave / match end;
  - `NoClientDamage` and `Contracts` remote counts updated.
- **UiScreens / Contracts / UiTemplatesLive:** the screen count stays 21; only the template is swapped.
- **Layout probe:** 11 sizes. Save never overlaps the death card; the card column never overlaps the avatar well.
- **Playtests** (ask the peer sessions first):
  1. join → pick 3 → Save → Spawn;
  2. respawn → 3 → edit → RESPAWN NOW (spawn with the edit, card 3 unchanged after a rejoin);
  3. Random saved → two respawns roll from owned items;
  4. the phone emulator.
- Rollback check: Style V1 brings back the temp frame.

## 14. Decisions (★ = recommended)

| # | Question | Options |
|---|---|---|
| D1 | Where the v2 additions are drawn | **A ★ in your Figma file** (Group 469 copy, C1-C10) and imported with the import skill; B built natively on top of the import |
| D2 | What a pick does | **A ★ changes this life only; Save Loadout writes the highlighted card; you spawn with the slots** (small server addition §10.2); B picks auto-save into the highlighted card as in v1 (no server change) and Save Loadout = "save the slots into another card"; C like A, but Save asks which card (1-4) |
| D3 | Unsaved edits when the frame reopens | **A ★ kept for the server session (EDITED stays)**; B one edit kept per card; C dropped every life |
| D4 | Tile colour | **A ★ price tier (`EquipTiers`)**; B the equipped skin's crate rarity; C one colour per category |
| D5 | Names | **A ★ short names (no "Ink ")**; B full names, shrink to fit |
| D6 | Not-owned items | **A ★ shown locked with the price** (hover tells you where to buy it); B hidden (v1) |
| D7 | Random | **A ★ a saved value; the server rolls at each spawn** (profile v11, validator change); B session only (v1, client rolls) |
| D8 | Motion pace | **A ★ ¼-speed entrances, full-speed feedback** (as v1 and the HUD); B everything at full speed (closest to the clip) |
| D9 | Card click after GO | **A ★ loads only** (then Space / F); B also respawns at once (v1 D10 B) |
| D10 | Pictures | **A ★ the 3D renders (show skins)**; B cartoon icons per weapon like your placeholder (art to make) |
| D11 | Slot badges | **A ★ 1-4 (order, fix the typo)**; B the in-game keys 1 / 2 / 3 / F |
| D12 | Spawn button look | **A ★ your button in gold**; B the lobby's green SPAWN jelly |

## 15. Build steps (after the decisions)

1. **Figma (D1 A):**
   - duplicate Group 469 as "Equip v2" on the Gameplay HUD page;
   - add C1-C10 and rename the layers to the §10.3 names;
   - keep the `Background` rect out of the export, or mark it for the planner's `skip`;
   - you adjust it; then I re-read it.
2. **Import:** `~/.claude/skills/figma-roblox-ui-import` (tree mode, transparent sprite sheet on a temp page, then
   upload batches of 10) → `StarterGui.UI.Drafts.EquipScreen_Import`. Run the Board checks (probe / inner / preview).
3. **Code** (in turns with the peer sessions on shared files):
   - EquipModel draft rules + specs;
   - EquipViewV2 + dispatcher (`Style` attribute);
   - EquipSender `Equip`;
   - server: `RequestEquipLoadout` + `pendingEquip` + `savedSlots`; D7 A validator + v11.
4. **Go live:** `~/.claude/skills/roblox-ui-go-live`:
   - pull → push manifests with checksums;
   - swap the template (v1 template → `Drafts.EquipScreen_Temp`), with `rollback.lua`;
   - specs, preview captures, then the 4 playtests in §13;
   - record everything in `build/CHANGES.md`.
5. **Rollback** at any point: template `Style = "V1"` (the temp frame), or `EquipController.Enabled = false` (no
   frame at all, the old respawn and deploy).

## 16. Facts the plan rests on (code mirror 2026-10-13 20:24 + the v1 build record; verify live first)
- `WeaponService.lua`:
  - `savedSlots` :986;
  - `ownLoadoutsAllowed` :1026;
  - `onCharacterSpawned` :1041: re-reads `savedSlots(player, record.Slots)` at every spawn when own loadouts are
    allowed;
  - `equipSlots` :735.
- `Remotes.lua`:
  - `RequestRespawnNow` :78;
  - `RequestDeploy` :84 (LoadoutIndex 1-4);
  - `RequestSaveLoadout` :88 (burst 4, 1 per second);
  - `RequestSelectLoadout` :89 (5, 2 per second).
- `NoClientDamage.spec` :15: `RESULT_WORDS = { "Damage", "Health", "Kill", "Eliminat", "Respawn", "Heal" }`.
- `InputConfig.lua`: Special = F / Q (pad Y / R3) :101-106; weapon slots 1 / 2 / 3 :122-140.
- `ItemCatalog.lua` :137-144 prices: AK 0, Burst Rifle 1,500, Shotgun 2,000, Sniper 3,000, Pistol 0, Grenade 0,
  RPG 3,500.
- `Rarity.lua`: Legendary = (232, 96, 104) coral; Common … Epic as in the file.
- `Migrations.CurrentVersion` = 8 in this mirror. The peers have since shipped v9 (passives) and v10 (consumables),
  so D7 A would be v11.
- Live v1 (2026-10-13, `reference/equip_frame/build/CHANGES.md`):
  - `Controllers.EquipController` 708050544 (+ EquipModel 2715604612, EquipMotion 1786106525, EquipSender
    3629143436, EquipView 4159698196);
  - `StarterGui.UI.EquipScreen` (Popup 7, DisplayOrder 53), 21 screens;
  - `Tests.Equip` 28/0.
- Death screen: SPLATTED BY pill centre (1017, 737), 300×62, −4° (top edge ≈ y 696); killer avatar well
  (695, 840) Ø156; countdown (1347, 840).

## 17. Risks and notes
- **A new remote:** it's small, but it's server work in a file the weapons session also touches (InventoryService).
  Take turns and check checksums before pushing.
- **Two numbered rows** (slot badges 1-4, card badges 1-4): only the cards react to 1-4. If testers press 2 to pick
  slot 2, use D11 B for the slots.
- **Unsaved edits** could surprise someone who expects auto-save (v1 behaviour, live since yesterday). The EDITED
  tag + breathing Save button is the answer. Watch it in playtests.
- **Locked tiles** advertise the shop mid-match. That's fine for coins; it isn't a Robux prompt.
- The preview's gun renders are default-skin, unpainted meshes. In game they're ViewportFrames with the card's skin.
