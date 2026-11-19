# LoadoutSelect: plan for your Figma design (2026-10-17)

**Request (user, 2026-10-17, with a RIVALS screen recording):** a detailed plan, with videos, for the Figma frame
**LoadoutSelect** (Splatoon UI › page InkShot). Loadout Select is where players pick their loadout right before going
into a match.
1. Animate, tween and add effects to the frame, with slime effects where they're needed.
2. Players pick their **weapons first**, then their **abilities**. A white stroke around one slot shows the slot being
   edited.
3. Under the weapon / ability slots is the list of weapons or abilities to pick from.
4. After the loadout picked when they first queue into the match, every death brings up the same screen, so they can
   change a gun or an ability.
5. Every gun and ability shows its name under its icon, in its rarity: Common, Uncommon, Rare, Epic or Legendary.

The recording "is how it should be made (take it as a reference)". "Settings look" in the request text was carried
over from earlier requests (as in the GameplayHUDNew and Teleporting plans).

**Status: BUILT + LIVE in WIP (2026-10-17)**, with every ★ pick and no Random tile. Record:
`build/lead/CHANGES.md`. Rollback: `build/lead/rollback.lua`.
**Change 2026-10-18 (you: "remove the 'Spawn' button I made in the plan, and just use the 'Spawn' button thats already
in the lobby"):** the screen no longer shows its own SPAWN. The lobby's SPAWN (and F) deploys with your picks while the
screen is open. Your button stays in the template, hidden on stand-by: set the EquipScreen attribute `OwnSpawn = true`
to bring it back. Wherever this plan says "your SPAWN button" below (C7, D4, M10, the keys table, the videos), read
"the lobby's SPAWN".
**Updates 2026-10-17:**
- you added your own SPAWN button to the frame (`Spawn` 1015:579); it replaced the gold Spawn [F] button in C7, the
  mock-up and the join / motion videos;
- you removed the Random weapon: no dice tile in any list (D13 decided, C9 dropped); the join, respawn and motion
  videos were re-rendered.

**Where things are** (`reference/loadout_select/`)
- `PLAN.md`: this plan.
- `code_map/MAP.md`: the live code, read in Studio on 2026-10-17 (every fact has a script and a line).
- `figma/`: screenshot and export of the frame (`loadoutselect_1014-147.png`, `export_1014-147.png`), the source
  images (`raw/`), and the InkShot DeathScreen screenshot.
- `design_reference.mov`: the recording (copied from the Desktop); frames in `ref_frames/f/` (every 0.05 s), strips in
  `ref_frames/`.
- `preview/`: the animated mock-up. `src/ls.js` (engine, demos), `src/kit.js` (the game's InkSplat curves),
  `stage.css`, `page.html` + `plan.html`, `build.py` → `index.html` (published), `index.local.html`, `record.html`.
- `videos/ls_{join,respawn,rarity,motion}.mp4` + posters. `tools/render_videos.sh` re-renders them.
- `tools/`: `record.mjs` (headless Chrome, port **9925**), `pageshot.mjs` (port **9926**), `mp4` (AVFoundation).
- Private artifact: https://claude.ai/artifact/16BkKwapq3yigtAee8hjDk

---

## 1. Summary

- **Your LoadoutSelect becomes the screen behind the lobby SPAWN and every respawn.** It replaces today's Equip screen
  (the Figma Group 469 design, live since 2026-10-14). The controller, the remotes and the timing stay; the template
  and its view binder are new; the old screen stays as the rollback.
- **Weapons first, then Abilities** (ask 2):
  - Weapons: slot **1 Primary**, **2 Secondary**, **3 Utility** (Grenade or RPG; the HUD throws it with G).
  - Abilities: **Ability 1 (X)**, the Special (Tidal Slam or Ink Tempest). Abilities 2 and 3 show as SOON, as they
    do in the lobby Weapons screen and on the HUD's Z key.
  - The white stroke sits on the slot being edited and glides to the next slot after each pick. A slot with fewer than
    2 owned items (or a SOON slot) is passed with a pulse and a small tag, as the live screen does.
  - After the last weapon, the heading turns from "Weapons" to "Abilities".
- **The list** (ask 3) under the slots shows the edited slot's items in your Inventory grid, 5 a row, in shop order
  (no Random tile: you removed it). Items you don't own show a padlock and their price. The item in the slot has a
  check.
- **Join:** like the clip, the screen deploys by itself 0.6 s after your last real pick. Your **SPAWN** button (or F)
  deploys any time before that, and Back returns to the lobby.
- **After every death** (ask 4): the same screen lands 0.55 s after the splat, above the killer card, filled with your
  loadout, with the stroke on slot 1. Change any gun or ability until the respawn wipe starts (8.6 s in TDM / CTF) or
  you press RESPAWN NOW. Q / E or the arrows jump between Weapons and Abilities.
- **Names** (ask 5): under every slot and tile, in your Rarities looks (the same gradients the match HUD already uses).
  Rare names glow, Epic names get a shine every 3 s, Legendary names a shine every 2 s plus sparkles.
- **Slime in three places only** (ask 1):
  1. a pick lands in its slot with a splat and two drips in the item's rarity colour;
  2. the category turns: "Weapons" melts, "Abilities" splats in over a team-ink splash;
  3. the white stroke stretches like goo as it glides between slots.
  Everything else is clean motion (hover growth, press, shine, rise-in), like your Figma.
- **New under the hood:** a `Rarity` field on every weapon and ability (today the tiers are three hard-coded copies of
  a price map), a V3 view binder, picks saved into your selected loadout (D11), number keys pick tiles.

## 2. Your frame, part by part

Figma file "Splatoon UI" (`6bTQxv11dp3IMSu63qjgwm`), page **InkShot** (863:146), group **`LoadoutSelect` (1014:147)** at
(261, 5861), 1920×1080. Positions below are relative to the frame.

| Figma part (node) | Where, size | What it is | Use in the game |
|---|---|---|---|
| `Background` (1014:148) | 0,0 1920×1080, r50, 10 px #BFBFBF inside stroke | baseplate picture | **mock backdrop, not imported**: the blurred world shows behind |
| `Group 481` (1014:149): `Rectangle 9764` + text | pill 617,101 690×75, r40, black → black at 0.85 | "Map: Test Map", Fredoka Bold 65, white | `Header`: "Map: <map name>" (as live) |
| `Categories` (1015:55): `Weapons` / `Abilities` (hidden) | 808,176 307×91 | Fredoka Bold 75, white, drop shadow 0/2 r50 #0A0712 75 % | `Heading`: shows the category being picked |
| `Weapons&Abilities` (1015:291): `WeaponSlot1Selected`, `WeaponSlot2`, `WeaponSlot3` | 751 / 897 / 1043, y 301, 135×135, gap 11 | the 3 slots of the current category | `Slots.Slot1-3` |
| — `Rectangle 9755` | 135×135, r5 | #262626 → #0B0B0B at 0.75, 3 px #666 inside stroke fading in | slot base |
| — `Rectangle 9756` (slot 1 only) | 135×135 + **6 px white OUTSIDE stroke**, r5 | the slot being edited | `Stroke`, one part that glides between slots |
| — `Render` | (3.2, 2.2) 128.5×129.6, not clipped | placeholder water gun ("Assassin's Talon") | the item's picture |
| — `Slot` › text | top right, Fredoka Bold 20 | 1 / 2 / 3 | slot key (1-3; abilities X / Z, C2) |
| — `Rarities`: `Legendary`, `Epic`, `Rare`, `Uncommon`, `Common` (shown) | (9.7, 103.7) 117.7×19.4 | name in Fredoka Bold 15, 3-stop gradient fill, 1.1 px black 28 % outline, 0/2 black 42 % shadow; `Rectangle 13` 117.7×7.6 under it, same gradient, layer blur 15 | `Name`, one look per tier |
| `Inventory` (1015:356): 10 × `WeaponSlot3` | x 614 / 756 / 898 / 1040 / 1182, y 477 / 623, 125×125, gaps 17 / 21 | the list, 5 a row, numbers 1-5 in each row | `List`: tiles cloned per item |
| `Spawn` (1015:579, **added by you 2026-10-17**): `Rectangle 9758` + text | 822,792 275×100, r19 | lime gradient #E1FF98 → #AFFF00 → #72CC00 top to bottom; "SPAWN" Fredoka Bold 40, white, 3.6 px #0A0712 outside stroke, 0/2 #0A0712 shadow (its text layer is named "Score") | `SpawnBtn` (join only), in place of today's gold Spawn [F] button |

**Rarity looks** (all left → middle → right, the same values as the live HUD's `WeaponName` gradients, MAP.md D):

| Tier | Name / bar gradient |
|---|---|
| Common | #FFFFFF → #9C9C9C → #E0E0E0 (bar ends #FFFFFF) |
| Uncommon | #70FF91 → #00BC2C → #70FF91 |
| Rare | #6EFFF3 → #0095FF → #6EFFF3 |
| Epic | #FF00EE → #9900FF → #FF00EE |
| Legendary | #FFEA00 → #FF8000 → #FFEA00 |

**Things found while reading the file**
- The slot row runs 751-1178, 4.5 px right of centre; the list (614-1307) and the pill are centred.
- The slots and the tiles are groups rotated 90° with their insides turned back (like the GameplayHUDNew slots). The
  import straightens them.
- All 10 list tiles are named `WeaponSlot3`, and their numbers repeat 1-5 in each row. Four tier texts are named
  "Uncommon" (their text is the gun name). Naming is fixed in the Build copy (C11).
- Fredoka Bold becomes FredokaOne in Roblox, as in every import (the mock-up uses FredokaOne).
- There was no way to deploy: you added the SPAWN button (1015:579) on 2026-10-17. Going back, what you own and which
  item is in the slot are still missing; C3-C10 add them.
- The list shows 10 tiles, but the biggest real list is 4 (the primaries; Random is gone, see D13). The grid grows as
  guns are added.

## 3. The reference clip, measured

`design_reference.mov` (6.47 s, 2940×1652, ~50 fps; RIVALS). Frames every 0.05 s are in `ref_frames/f/`.

| Time | What happens |
|---|---|
| 0.00-0.45 | the HUD hides, the world blurs |
| 0.50 | the whole screen appears at once: "Map: Playground" bar, 4 slots, the list (Random, Assault Rifle, RPG) |
| 0.55 | the white stroke lands on slot 1 (it pops in) |
| 0.60-0.70 | gun pictures pop in as they load; they are bigger than their tiles and tilted |
| 2.60-2.85 | the hovered tile is about ×1.1 and its name grows |
| 2.85-2.95 | press: the tile shrinks to about ×0.9, the name with it |
| 3.00 | instant swap: slot 1 holds the gun, the stroke is on slot 2, the list is the secondaries |
| 4.60-4.70 | the stroke pops onto the new slot (about ×1.15 → ×1) |
| 5.6 / 6.0 | single-item lists (Fists, Grenade) still need a click |
| 6.30 | after the 4th pick the screen is gone and the HUD is back |

**Taken from the clip:** the slot-by-slot order, the stroke that moves on by itself, names under the pictures,
oversized tilted guns, the hover growth, the press, and closing by itself after the last pick.
**Added:** motion between states (the clip snaps), three slime moments, rarity names, locked / owned states, and the
same screen after every death.

## 4. Changes to draw in a Figma Build copy (your group stays untouched)

| # | Change | Why |
|---|---|---|
| C1 | Centre the slot row on x 960 | it sits 4.5 px right |
| C2 | **Abilities state:** the same 3 slots. Key badges **X / Z / none** (Ability 1 = X; Ability 2 = Z, as on the HUD; Ability 3 has no key yet). The "Abilities" heading shown | ask 2 |
| C3 | **Check** on the tile of the item that is in the edited slot: white circle with a dark check, top left; the tile edge turns white | which item you have now |
| C4 | **Locked tile:** greyed picture, padlock, coin + price over it; the rarity name stays | shows what you can buy, and its rarity |
| C5 | **SOON slot:** greyed picture + a yellow "SOON" tag, tilted −8° | Abilities 2 and 3 |
| C6 | **Category arrows** beside the heading: ‹ with a Q key cap, › with an E key cap | jump to Abilities after a death |
| C7 | **Your SPAWN button** (1015:579), join only, where you drew it (822, 792; it replaces today's gold Spawn [F] button). F and pad X press it too. Under it, a hint line "Pick your weapons, then your abilities · 1–5 pick · F spawn now" (D16) | deploy without picking everything |
| C8 | **Back, join only:** black 0.85 pill, bottom left, Backspace cap + "Back" | the live join frame has it |
| ~~C9~~ | ~~Random tile~~. **Dropped (you, 2026-10-17: "Remove the random weapon").** No list shows a dice tile | your call |
| C10 | **Pass tag** ("ONLY ONE OWNED" / "SOON"): black, 2 px white edge, above a slot that's passed | why the stroke skipped it |
| C11 | Name the parts for the binder: `Header.Label`, `Heading.Weapons` / `.Abilities`, `Arrows.Prev` / `.Next`, `Slots.Slot1-3` {`Base`, `Render`, `Key`, `Name.<Tier>`, `Check`, `Soon`}, `Stroke`, `List.Tile` (one template), `SpawnBtn` {`Face`, `Label`} (your `Spawn` group; its text is named "Score" today), `Hint`, `BackBtn`, `PassTag`. Drop the mock `Background` | the importer names parts after layers |
| C12 | List numbers become key caps 1-5 per row in reading order (1-0 for 10) | number keys pick tiles (D15) |

## 5. How it works

### 5.1 Join (lobby SPAWN → match)
1. SPAWN (or F) in the lobby opens the screen, as today (`LC:795-848` → `EC:OpenJoin`). The lobby blurs (EquipBlur 14).
2. The slots hold your saved loadout. The stroke lands on the first weapon slot with a choice, and its list rises in.
3. Pick a tile (click or 1-5): the picture flies into the slot, lands with a splat, and the stroke glides on.
4. After the last weapon slot the heading turns to **Abilities** and the ability slots slide in. Pick Ability 1.
5. **★ D4 A:** 0.6 s after the last real pick the screen deploys by itself (sends the picks, then `RequestDeploy`,
   exactly the live `lock("Spawn")` path). Your SPAWN button (or F / pad X) does it any time before; Back closes
   without deploying.
6. Between rounds the SPAWN press is queued as today; the screen opens when the round is ready.

### 5.2 After a death (ask 4)
| t after the splat | What happens |
|---|---|
| 0 | the death screen lands as today (SplattedScreen, DisplayOrder 22) |
| 0.55 | **LoadoutSelect lands above the killer card** (DisplayOrder 53), filled with your loadout; the stroke on slot 1, its list open, your item checked; blur 6 |
| 0.75 | clickable |
| 5.0 | RESPAWN NOW turns green (Space / pad A / the card); unchanged |
| 8.6 | **lock**: `RespawnAt − 1.4`, the SplatWipe starts covering. Whatever is in the slots is what you spawn with |
| 10.0 | automatic respawn (wipe reveal 1.8 s) |

- Click any slot (or ← / →, Q / E) to edit it; picks move the stroke on as at join, but nothing forces you to finish.
- FFA locks at +6.6 s, Duel +5.6 s, Turf War +9.1 s. Gun Game never opens it. With AdminFastRespawn it never opens
  (MAP.md E, I.8).
- Hidden, not locked, while the map (M) or the Tab board is open, or the death card is hidden (as live).

### 5.3 Which slots stop the stroke (★ D3 A, as live)
- A slot stops the stroke when you own 2+ of its items.
- Today that means: **Primary** stops once you own a second primary; **Secondary** (Pistol only) always passes;
  **Utility** stops once you own the RPG; **Ability 1** always stops (both specials are owned at level 1); **Abilities 2
  and 3** pass as SOON.
- A brand-new player (AK, Pistol, Grenade) stops only at Ability 1. Their list for Primary still shows the locked guns
  when they click slot 1.

### 5.4 Saving (★ D11 A)
- Every pick is used for this life (`RequestEquipLoadout`, as live) **and** saved into your selected loadout
  (`RequestSaveLoadout`, debounced by EquipSender), so the next match and the next death open with it.
- The 4 saved loadouts in your profile stay. This screen edits the selected one (the lobby Weapons screen edits the
  same data).
- **B (today's v2 rule):** picks last until the match ends and are never saved; only the lobby saves.

## 6. Rarity (ask 5)

**Today** (MAP.md D): weapons and abilities have **no rarity field**. Three hard-coded copies of one map decide the tier
(`EquipViewV2.Tiers`, `LoadoutModel.Tiers`, `GameplayHUDNew.Tiers`), with a price rule as the fallback; tile names are
white. Skins have their own `Rarity` config with a coral Legendary.

| Item | Slot | Coins | Tier today |
|---|---|---|---|
| Ink AK | Primary | starter | Common |
| Ink Burst Rifle | Primary | 1,500 | Uncommon |
| Ink Shotgun | Primary | 2,000 | Rare |
| Ink Sniper | Primary | 3,000 | Epic |
| Ink Pistol | Secondary | starter | Common |
| Ink Grenade | Utility | starter | Common |
| Ink RPG | Utility | 3,500 | Legendary |
| Tidal Slam | Ability 1 | level 1 | Rare |
| Ink Tempest | Ability 1 | level 1 | Epic |
| Rain Cloud / Splash | Ability 2 / 3 | SOON | Common |

**Plan (★ D5 A):** add `Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"` to every weapon and ability in
`ItemCatalog`, starting from the tiers above; you can then set each one yourself. The three copies read it, so the
LoadoutSelect names, the lobby Weapons screen and the match HUD always agree. The price rule stays only as the fallback
for an item without a field.

**Looks** (★ D6 A: your Figma gradients for weapons and abilities everywhere; skins keep theirs):
- every name: the 3-stop gradient, the outline, the shadow and the blurred bar under it (bar sized to the text, like the
  HUD's `fitGlow`);
- Common, Uncommon: still;
- Rare: the bar breathes (72 % → 100 %, 2.4 s);
- Epic: + a white shine crosses the name every 3 s (0.7 s);
- Legendary: + a shine every 2 s and 3 sparkles that twinkle around the name;
- a locked item keeps its rarity name; a SOON slot's name is at 55 %.

## 7. Motion and effects (ask 1)

Curves are the game's InkSplat presets (`UI.InkSplat`, ported 1:1 in `preview/src/kit.js`). `ts` is the time scale (the
game's ink look is 4; feedback here runs at 1-2.2 so the screen feels quick at every death).

| # | Moment | What moves | Numbers | Slime |
|---|---|---|---|---|
| M1 | **Open** | world blur 0 → 14 (join) / 6 (respawn) in 0.3 s; Map pill drops 34 px + Panel land; heading Stamp; arrows Dot; slots Splat land (alternate tilt); list tiles rise 26 px + Panel land, 0.03 s apart, a shine crosses each; the stroke Dot-lands last | pill +0, heading +0.08, slots +0.14/0.19/0.24 (ts 2.2), tiles from +0.30 (ts 2), stroke +0.42 (ts 2); done ≈ 0.85 s | no |
| M2 | **Hover a tile** | tile ×1.08 and 4 px up, its edge brightens, the gun tilts 4° more, the name ×1.1, one shine sweep (0.34 s) | ease in 0.10 s, out 0.12 s; the clip measures about ×1.1 | no |
| M3 | **Press** | 0.93 → 1.06 → 1 | 0.26 s (HudMotion.press) | no |
| M4 | **Pick flight** | the picture flies tile → slot on an arc 120 px high, grows 125 → 135, turns −12° → 0 | 0.28 s outCubic | no |
| M5 | **Landing** | slot punch ×1.14 (0.19 s); a **splat in the item's rarity colour** lands behind the slot (Splat preset 0.3 → 1.12 → 1), holds 0.5 s, dries 0.35 s; 7 droplets; **2 drips** grow down from the slot's bottom edge (0.42 s), pinch (0.13 s), drop and fall (0.6 s); a thin ring; a shine across the new name | from the landing | **yes** |
| M6 | **Pass** | each passed slot pulses ×1.07, 0.16 s apart, with its tag (fades in 0.12 s, holds, fades 0.16 s; 0.8 s) | after the landing + 0.14 s | no |
| M7 | **Stroke glide** | spring k 420 / c 30 (a small overshoot); it stretches up to ×1.28 wide and ×0.9 tall with its speed, then settles | ≈ 0.3 s | **yes (goo)** |
| M8 | **List swap** | old tiles dry away (shrink 15 % + fade); new tiles rise in 0.03 s apart; the footer slides under the new last row | ts 1 / 1.5 | no |
| M9 | **Category turn** | the weapon slots pulse in turn (0.06 s apart); 0.24 s later "Weapons" **melts** (stretches ×1.3 down, slides 14 px, fades in 0.32 s, 3 white drips fall), "Abilities" stamps in over a **team-ink splash** (held 0.6 s) + 8 droplets; weapon slots slide 80 px left and dry; ability slots slide in from 70 px right (0.05 s apart); the stroke drops onto Ability 1 0.32 s later | ≈ 0.75 s | **yes** |
| M10 | **All set** | the stroke dries away; the slots pulse in turn; (join) your SPAWN button punches ×1.1 and a shine crosses it; ★ D4: deploy 0.6 s later | | no |
| M11 | **Close** | every part dries (ts 1.4) in a 0.012 s cascade; the blur drains in 0.3 s; the live SplatWipe covers (the deploy splat at join, MatchHud's respawn wipe after a death) | wipe cover 1.2 s, reveal 1.8 s | (the existing wipes) |
| M12 | **Locked press** | shake ±7 px fading over 0.32 s; toast "Sniper is locked: buy it in the Weapons screen for 3,000 coins" | | no |
| M13 | **Rarity names** | §6 looks (bar breathe, shine, sparkles) | scene-clock driven | no |
| M14 | **Respawn lock** | the screen dries away as the wipe starts; picks made before count | at RespawnAt − 1.4 or RESPAWN NOW | no |
| M15 | **Slot hover / SOON press** | slot ×1.04, 3 px up; a SOON slot shakes + "Ability 2 is coming soon" | | no |
| M16 | **Equipped check** | the check and white edge move with the pick | instant | no |

**Built in Roblox with:** Size / Position tweens through EquipMotion (the v2 binder's way: sizes, not UIScale, because
UiFx owns a UIScale on buttons); `InkSplat.layer` + `Spray` for droplets; the splat = a white blob picture tinted to the
rarity colour (ImageColor3) with a white gloss child (the tint + gloss split used for the GameplayHUDNew splats); drips
= small teardrop pictures stretched by Size; the stroke = a frame with a 6 px UIStroke, its X driven by a spring in the
binder's Step; the name shine = a UIGradient offset on the name's text (the HUD's tier gradients already live there).

## 8. Keys and devices

| Action | Keyboard / mouse | Gamepad | Touch |
|---|---|---|---|
| Pick a tile | click, or **1-5** (1-0 with 10 tiles) | d-pad / stick to the tile (thin focus ring), A | tap |
| Edit another slot | click it, ← / → | d-pad up to the slots, A | tap |
| Weapons ↔ Abilities | **Q / E**, the arrows | LB / RB | tap an arrow |
| Spawn now (join) | F, or click SPAWN | X | tap SPAWN |
| Back (join) | Backspace | B | Back |
| Respawn now (death) | Space (unchanged) | A (unless the selection is inside the screen) / X | tap the countdown |

- Bound only while the screen shows, ContextActionService priority 3100, as live (`EC:393-451`).
- 1-4 no longer load quick loadouts here (D15); they stay in the lobby Weapons screen.
- The gamepad focus ring is thinner than the 6 px white stroke, so "editing" and "focused" never look alike.

## 9. Wiring (how it plugs into the live code)

All facts are in `code_map/MAP.md`. Nothing here needs a new remote.

- **Template:** build the Figma Build copy (§4), import it with the figma-roblox-ui-import skill into
  `StarterGui.UI.Drafts.EquipScreen_LoadoutSelect` (anchor 0.5, scale units, Board + Touch* attributes), gui attribute
  `Version = "LoadoutSelect"`. Swap it in as `StarterGui.UI.EquipScreen` (same name: the screen count stays 21, same
  ScreenPolicy: Popup, Order 7, DisplayOrder 53). Park v2 as `Drafts.EquipScreen_V2` (the V2 spec looks for it there).
- **View:** new `EquipController.EquipViewV3` (same view API as V2: Show / Hide / Inspect / FirstSelectable / Step …).
  `EquipView` (dispatcher) learns `Version == "LoadoutSelect"` → V3; V2 and V1 stay.
- **Model:** EquipModel's draft functions stay (`dPick` already skips categories with < 2 owned and returns the passed
  ones). The view groups the 4 keys into two categories: Weapons = Primary / Secondary / Utility, Abilities = Special
  + two SOON slots that exist only in the view (MAP.md I.1: the data has one ability).
- **Saving (D11 A):** on each pick, EquipSender sends `RequestEquipLoadout` (this life, as live) and a debounced
  `RequestSaveLoadout` for the selected loadout (limits: Save 4 / 1 s, Equip 4 / 1 s, order select → equip → save).
  Join deploy = the live `lock("Spawn")` → `RequestDeploy { LoadoutIndex }`.
- **No Random (D13, decided):** the screen offers no Random tile and always sends `Random` = none, in the equip and in
  the auto-save. A loadout saved with Random on the old screen therefore spawns with the items it shows from its first
  use here (M0: check that `SaveLoadout` clears `.Random` when the payload has none, `Inv:250-278`). The server's Random
  roll (`Ars.rolled`) stays in the code, unused by this screen.
- **Rarity (D5 A):** `ItemCatalog` items and specials get `Rarity`. `EquipViewV2.Tiers`, `LoadoutModel.Tiers` and
  `GameplayHUDNew.Tiers` read it; `T.Lobby.LoadoutModel.spec:258` changes from "copy of EquipViewV2.Tiers" to "matches
  ItemCatalog Rarity".
- **SPAWN button:** built natively (Frame + UICorner 19 + a 3-key UIGradient at rotation 90 + a FredokaOne label with a
  3.6 px UIStroke and a 2 px shadow copy); no picture upload. The binder wires it as the live `SpawnBtn` (UiFx.Button,
  sizes animated by the binder), so F / pad X / click all run `lock("Spawn")`. Hidden after a death (the killer card
  sits there; RESPAWN NOW is the death screen's).
- **Blur, map name, timing, hide / lock rules:** unchanged (EquipBlur, `Catalog.mapName`, OpenDelay 0.55, coverLead 1.4).
- **Icons:** one map for the screen (guns: the v2 renders, `WeaponModels.icon` for skins; Tidal Slam 124187274230405,
  Ink Tempest 117359846651815). The "Rain Cloud" art is used for both Ink Tempest and the SOON ability today
  (MAP.md I.10): the SOON slots get their own art or a plain silhouette.
- **Respawn fit (D9 A):** with one-row lists (all of today's) the screen ends at y 602, clear of the killer card (from
  about y 696). A list that needs a 2nd row scales the Board ×0.86 above the card.
- **Specs:** a new `T.Equip.EquipViewV3.spec` (template parts, both categories, pass rules, locked / check / SOON,
  number keys, D4 auto-deploy, respawn fit, phone attrs); V2 spec on the parked template; Data spec for the Rarity
  field; counts unchanged.
- **Rollback:** `rollback.lua` swaps the v2 template back (no code change; the dispatcher picks V2 by its Version).

## 10. Decisions (★ = recommended; the videos show the ★ picks)

| # | Question | ★ Recommended | Other choice |
|---|---|---|---|
| D1 | Which screen does it replace? | **A ★** today's Equip screen, at join and after every death | B: only after deaths (keep v2 at join) |
| D2 | Slot model | **A ★** Weapons 1 Primary · 2 Secondary · 3 Utility; Abilities = Ability 1 (X) + Abilities 2-3 SOON | B: Abilities = X Special · G Utility · Z SOON (the HUD's bar), Weapons = 2 slots |
| D3 | Slots with one owned item | **A ★** passed with a pulse + tag (as live) | B: stop on every slot (like the clip) |
| D4 | End of the join picks | **A ★** deploy by itself 0.6 s after the last pick (like the clip); SPAWN (or F) any time | B: wait for SPAWN |
| D5 | Where rarity comes from | **A ★** a `Rarity` field per weapon / ability (you set it; starts at today's tiers) | B: keep the 3 price-map copies |
| D6 | Rarity colours | **A ★** your Figma gradients for weapons and abilities (gold Legendary, as the HUD); skins unchanged | B: one palette for skins too |
| D7 | How much slime | **A ★** 3 places (landing, category turn, stroke glide) | B: landing only · C: none |
| D8 | Landing splat colour | **A ★** the item's rarity colour | B: your team ink |
| D9 | Layout after a death | **A ★** full size; a 2-row list scales ×0.86 above the killer card | B: always ×0.86 · C: hide the killer card while the list is open |
| D10 | Where the stroke starts after a death | **A ★** slot 1, list open (same as join) | B: no stroke until you click a slot |
| D11 | Saving | **A ★** every pick is saved into your selected loadout | B: this match only (today's v2 rule) |
| D12 | Items you don't own | **A ★** shown: padlock + price + rarity name; shake + toast | B: hidden |
| D13 | Random tile | **Decided (you, 2026-10-17): no Random tile** | (was ★ A: keep it) |
| D14 | Category switch | **A ★** ‹ › arrows + Q / E | B: click the heading |
| D15 | List numbers | **A ★** keys 1-5 pick tiles | B: remove the numbers |
| D16 | Hint line | **A ★** at join only | B: none |
| D17 | Back at join | **A ★** keep (Backspace / pad B) | B: drop it |
| D18 | Gun pictures | **A ★** the game's renders, oversized and tilted (like the clip and your HUD) | B: new cartoon icons in your Figma style (new art per gun) |
| D19 | Ability slot keys | **A ★** X / Z / none (the HUD's keys) | B: 1 / 2 / 3 (the lobby's numbering) |
| D20 | Phones | **A ★** the same layout scaled, Touch* attributes (bigger tiles, no hint) | B: a separate phone layout later |

## 11. Build steps (when you say "build it")

- **M0:** re-check every MAP.md line live (scripts change daily).
- **M1:** Figma: duplicate `LoadoutSelect` into "LoadoutSelect · Build" next to it and draw C1-C12 there (your group
  stays untouched). Draw the Abilities state as a second frame.
- **M2:** import the Build frame with the figma-roblox-ui-import skill → `Drafts.EquipScreen_LoadoutSelect`.
- **M3:** go live with the roblox-ui-go-live skill, in parallel sessions:
  1. binder: EquipViewV3 + dispatcher + template contract + motion (M1-M16);
  2. data: the `Rarity` field + the three tier readers + specs;
  3. flow: auto-deploy (D4), auto-save (D11), number keys (D15), respawn fit (D9).
- **M4:** specs + smoke test in Edit mode; full suite.
- **M5:** swap the template (`swap.lua`); live playtest with your OK: join, a death with a change, RESPAWN NOW, the
  auto respawn, Q / E, a locked tile, a phone size.
- **M6:** `build/CHANGES.md` (checksums, rollback), memory update.

## 12. Risks and open questions

- **Only one real ability.** The Abilities step has one choice today (Ability 1). Real Abilities 2-3 need a profile
  migration (v13), the request schemas, Arsenal, SpecialService and the HUD (MAP.md I.1): a separate project.
- **Grenade / RPG sit in two places.** It's weapon slot 3 in data and the G key on the HUD (MAP.md I.2). D2 A keeps it a
  weapon; the screen shows "3".
- **Short window after a death:** about 8 s in TDM / CTF, 6 s in FFA, 5 s in Duel.
- **The v2 rule changes** if D11 A is picked: picks are saved, so the EDITED state and Save Loadout go away.
- **Old Random loadouts:** a loadout saved with Random on today's screen keeps rolling until this screen first sends it
  (D13 wiring note); after that it uses the items shown.
- **A spammed pick at the lock**: EquipSender's 4 / 1 s limit could hold the last equip past the deploy; the lock
  flushes first (as live), keep it.
- **Icons:** the Rain Cloud picture is shared with Ink Tempest (MAP.md I.10).

## 13. Videos

All 1920×1080, 30 fps, rendered from the mock-up (`tools/render_videos.sh`). Captions explain each moment.

| Video | What it shows |
|---|---|
| `ls_join.mp4` (11.6 s) | lobby SPAWN → Weapons: Burst Rifle (Uncommon), Pistol passes, RPG (Legendary) → the category turns → Ink Tempest (Epic), Abilities 2-3 pass → your SPAWN button shines → deploys by itself → HUD |
| `ls_respawn.mp4` (11 s) | splat → the screen lands above the killer card → slot 3 → Grenade → Abilities → Tidal Slam → RESPAWN NOW → back in |
| `ls_rarity.mp4` (9.2 s) | one item of each rarity hovered in turn, a Legendary pick, a locked Epic press |
| `ls_motion.mp4` (23 s) | the join demo at half speed with a caption per motion |

**Artifact:** https://claude.ai/artifact/16BkKwapq3yigtAee8hjDk (private; the interactive mock-up, the 4 videos and §1-§12). Republish with
`python3 preview/build.py` and the same `preview/index.html` path (videos + posters as files).
