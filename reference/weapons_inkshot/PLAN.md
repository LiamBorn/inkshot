# Weapons: your Figma frame as the in-game Weapons screen (plan v3.2, 2026-10-29)

**Requests (user):**
1. 2026-10-28: "Redesign the Plan look at the new frame to redesign the frame. The Figma Frame name is: "Weapons" located
   within Splatoon UI under the page InkShot (See Image of how it looks) Make sure to add videos of how it'll look,
   keep the same design as how the current loadout looks 1. Add Animations, Tweens, and Effects to this one (Feel free
   to add ink/gooey effects) Anything else I asked in the previous plan please do the same with the new one".
2. 2026-10-28: "Redo the plan but with the Max Plan".
3. 2026-10-29 (morning): "Remake the Weapons Loadout Plan include Videos and a walkthrough of how it'll look
   … 1. Make sure all the buttons are animated, tweened, and have some effects 2. Make sure its scaled correctly".
4. 2026-10-29 (afternoon): "Relook at the figma file and remake the plan of the changes I just did".
5. 2026-10-29: "Show mw what the recommended picks will look like in plan first".
6. **2026-10-29 (this version):** "There is not going to be any "Equip button so remove that", and, asked how players
   equip then: "No need on a Equip weapon because when a player joins in the match it'll allow the user to be able to
   pick there loadout".

**No Equip button (v3.2, your call).** Players pick their loadout when they join a match (the loadout screen that's
live today), so this screen doesn't equip anything:
- an owned weapon's row is **SKINS · PREVIEW**; the green tick on a card now means "in your loadout";
- a weapon you buy gets a second toast: "Pick it in your loadout when you join a match";
- skins still need a way on: **a press on a skin you own wears it** on that gun (a click, Enter or pad A; moving with
  the keys or D-pad only selects). It's kept per gun, for whenever you pick that gun (D43);
- the console's X turns from EQUIP into SKINS; the walkthrough, the button video and every other video are re-recorded
  without it, and the ★ picks gallery shows the new rows.

**Your second edit today (v3.1).** I compared the frame pixel by pixel with this morning's render: the only change is
the Buy row (`1404:814`, x 816–1360, y 823–874).
- **The Buy row is shown now**, and both buttons got new layers like the counters: a 49 px icon (`[Icon]` 1429:53 coin,
  1429:59 gem) and a white "999,999" in Fredoka Bold 38.6 with a 1.5 px black outline and a 1 px shadow (`[Number]`
  1429:55, 1429:57). Gold "Buy With Coins" at x 816.6, purple "Buy With Gems" at x 1094.8, 266 × 49 each.
- **So a locked weapon's buttons are now your row:** 🪙 + its coin price · 💎 + SOON · PREVIEW. Gems still don't
  exist, so the gem button says "Gems - coming soon" until you give the word on currency (D5).
- **The other labels match your new number style** (white, black outline, 30 px), so the row reads as one set, and
  PREVIEW turns ink magenta because your gem button is the purple one (D40, D41).
- **Two slips fixed while re-checking:** your buttons' gradients run top to bottom (the preview had them left to right),
  and the gem in the counter is tilted 15° at 54.6 px, as in your frame (the preview had it upright and bigger).
- The preview, all 11 videos and every picture on the page were redone with it.

**What changed in the morning's version (v3):**
- **Your frame changed.** The pink Slime Border (`1404:1317`) is gone. The Background (`1404:445`) is now a rounded
  panel: the game view inside a 10 px #BFBFBF edge with 50 px corners. The Coins and Gems holders are new layers
  (`1423:45`, `1423:38`), about 14 px further left; the ✕ moved 3 px right and 6 px down. Everything else is the same.
- **The opening is new.** With no slime to pour in, the panel now grows out of the lobby's WEAPONS button like a goo
  blob and lands with a wobble (§6). The idle drips went with the border; the goo lives in the motion now.
- **A walkthrough:** one 98 s video in 13 steps, and the same 13 steps as stills with notes (§2).
- **Every button is animated** (§5): hover, press and release are tweened, and each press splashes ink in the
  button's colour. A 57 s video shows them one by one.
- **Scaling** (§8): one board for every screen, shown on 7 devices with real numbers, and a check that every part of
  the preview sits where your frame puts it (within 0.5 px).
- Everything else from the Max plan stays: parity with today's Loadout (128 features), the game's real skins and
  passives, console controls, sounds, the decisions, the build plan.

**Status: plan, interactive preview, the ★ picks gallery and 11 videos (all re-recorded for v3.2). Nothing is built.**
Page (private):
https://claude.ai/artifact/9o2VakSGfnnRrnpzWZ9U1i
- Figma was only read (the frame's layers and two renders, morning and afternoon).
- The WIP place was not touched today. The game facts come from the live check on 2026-10-28 (§3).

**Carried over from the 10-15 plan** (still required):
- the opening drops in **like a list**, showing all the information;
- **every button works**;
- Home = Primary, Secondary, Utility, Abilities, plus Currency (**left alone until you give the word**);
- Select = Stats, Search (any weapon or ability) and the List;
- Locked = Stats, Buying, Preview (test before buying);
- "if I'm missing any information, make sure it happens" (the fixes in §4).

**Where things are** (`reference/weapons_inkshot/`):
- `PLAN.md` (this file).
- `figma/v3/`: today's renders of the frame (`…_1029.png` morning, `…_1029b.png` with your Buy row).
- `code_map/`: `MAP.md` (items, stats, coins, buying) and `PARITY.md` (today's Loadout, every feature with file:line).
- `preview/`:
  - the engine `src/weapons.js` and the data `src/data.js`;
  - `patch_v3.py`, `patch_v3b.py`, `patch_v3c.py`, `patch_v3d.py`, `patch_v3e.py` (today's changes, applied in that
    order to the copy in `preview/v2_backup/`; `v3e` = the Buy row, `v3f` = the picks gallery's switches, `v3g` = no
    Equip);
  - `make_figs_v3.py` (the page figures), `make_skins.py` (skin pictures from CrateConfig);
  - `build.py` (the page).
- `videos/weapons_*.mp4` (+ posters), `videos/v2/` (yesterday's, with the slime border);
  `tools/render_videos.sh` (headless Chrome on port 9915, then AVFoundation).

---

## 1. The frame

`1404:444` "Weapons" (Splatoon UI → InkShot, 1920 × 1080). From the bottom up:

| Part | Figma | What it shows |
|---|---|---|
| Background | `1404:445` | the game view in a rounded panel: a 10 px #BFBFBF edge (inside), 50 px corners |
| Coins / Gems | `1423:45` / `1423:38` | a #0E0E0E holder at 90 %, the icon (the gem tilted −15°), "999,999" in Fredoka Bold 38.6, a + button |
| Title | `1404:646` | "Weapons", gold gradient #ffe14a → #f5a300, brown outline, a 3 px drop shadow |
| Close | `1404:660` | red ✕ (#ff3d5e → #e8163f), 161 × 51, a white X with a 7 px stroke |
| Filters | `1404:663` | RARITY: LOWEST ▾, OWNED: ALL ▾, divider; a hidden open Owned list (ALL / UNOWNED / OWNED) |
| Kart Cards | `1404:677` | 175 × 175 cards in five looks (grey, green, blue selected with a white frame, pink, gold); locked = 50 % dark + padlock + price; "1 Lvl" badges |
| Kart Details | `1404:749` | name (54 px), type tag + rarity tag, 4 stat rows (icon, label, 5 segments, number) |
| Kart Level | `1404:797` | "Level 1", "0 / 150 XP", a yellow bar |
| Locked Kart (Buy) | `1404:814` (shown since your afternoon edit) | "Buy With Coins" gold and "Buy With Gems" purple, 266 × 49 each, top-to-bottom gradients + a 10 % texture; each a 49 px coin / gem `[Icon]` and a "999,999" `[Number]` (Fredoka Bold 38.6, white, 1.5 px black outline) |
| Description / Render | `1404:825` / `1404:829` | a paragraph with an info icon; the big weapon picture (400 × 424) |

It's a kart shop reskinned: the kart stats, "$" prices, 999,999 counters and XP are leftovers. All of them get real
data (§4).

<!--fig:compare-->

## 2. Walkthrough: how it will look, step by step

The walkthrough video (first in §10) plays these 13 steps in one take. Each picture is a frame from it.

<!--fig:walk-->

1. **Open it from the lobby.** Hover WEAPONS: it lifts and a shine runs across it. Click: it splashes blue ink and
   the panel grows out of it like a goo blob, overshooting in height like jelly, then lands with a wobble while its grey
   edge flashes white. Then the screen drops in like a list: title, coins, tabs, filters, cards, stats, the gun, buttons.
2. **The parts.** 1 Title · 2 Coins + · 3 Gems + · 4 Close · 5 Tabs · 6 Sort + filter · 7 Search · 8 Cards ·
   9 Name + tags · 10 Stats · 11 Level (kills) · 12 Passives · 13 The gun · 14 Buttons · 15 Description ·
   16 ⓘ extra numbers.
3. **Pick a card.** The white frame gloops over to it, the stats re-count with ▲ / ▼ against what's in your loadout, the old
   gun flips out and the new one swings in. A locked card shows its coin price, and a padlock drops onto the gun.
4. **Tabs.** PRIMARY, SECONDARY, UTILITY, ABILITIES (two SOON slots). The white pill gloops from tab to tab, the old
   cards melt and the new ones fall in.
5. **Sort and filter.** RARITY re-sorts the cards (they slide). OWNED hides what you don't have (it melts away); ALL
   brings it back.
6. **Search.** Any weapon or ability, in any tab; a hit from another slot carries its slot on a chip.
   Backspace / B clears it.
7. **Buy.** A locked weapon shows your Buy row: the coin button with its price, the gem button (SOON) and
   PREVIEW. Short of coins: the coin button shakes, the counter blinks red, a toast says how many you need. Enough:
   the first press asks SURE?, the second buys. Coins fly from the counter to the card, the dark ink drains off it, the
   padlock pops, UNLOCKED! stamps on, and a toast says to pick it in your loadout when you join a match (no Equip here).
8. **Skins.** SKINS flips the cards to that gun's skins (the AK has 14). A NEW tag pops off once you've seen it.
   Press a skin you own and you wear it: the gun, its card and its tab show it. A locked skin names the crate it drops
   from.
9. **Passives and ⓘ.** Hover a badge for its tooltip (what it does, the real numbers, how many kills it needs). Two
   can be on; gold pours in or drains out. ⓘ flips the description to the extra numbers.
10. **PREVIEW.** An ink splat wipes you into the try-out room; Backspace / B wipes you back to the list as you left it.
11. **Console.** The focus ring moves with the D-pad, LB / RB switch tabs, A presses, B goes back; the prompt bar sits on
    top. The focused button lifts like a hovered one.
12. **Phone.** The same screen fills the phone's height inside its safe area, with bigger small text and taps instead
    of hover (§8).
13. **Close.** ✕ splashes red ink, the content falls away, and the panel shrinks back into the WEAPONS button, which
    squashes as it catches it.

## 3. What's checked, and how

- **Your frame, today (2026-10-29), read twice.** Morning: the layer tree, fills, strokes, fonts and a render. Afternoon:
  the same again, then a pixel diff of the two renders; only the Buy row differs. The pictures (coin, gem, both +, the
  background) are the same images as yesterday (the Buy row reuses the counters' coin and gem), so the art is unchanged.
- **The preview against your frame.** Every part's box, measured in the preview at rest, against its Figma layer
  (table in §8): all within 0.47 px.
- **Live code (2026-10-28).** 25 scripts checksummed in the live WIP place (Edit mode), all byte-identical to the dump:
  - the Weapons dispatcher, `WeaponsScreenV2`, `LoadoutModel`, `LoadoutStage`, `LoadoutRules`, `ShopModel`,
    `Showroom`, `WeaponsModel`, `WeaponPreview`, `WeaponStats`, `LobbyFlow`, `InputRouting`, `Catalog`, `MenuSounds`;
  - `ItemCatalog`, `ItemRarity`, `PassiveConfig`, `WeaponConfig`, `SubWeaponConfig`, `SpecialConfig`, `CrateConfig`,
    `BundleCatalog`, `AudioConfig`, `SkinLook`;
  - the LobbyController. `UI.WeaponsScreen` is the 10-15 InkShot Loadout (Version `LoadoutV2`).
- **Today's Loadout, fully audited** (`code_map/PARITY.md`): the binder API, actions, ctx, 128 user-facing features,
  every toast text, input, motion, edge cases, 78 tests and 25 surprises. §4 maps each onto this design.
- **Real data in the preview:** items, prices, rarity, classes, stats and descriptions; 50 skins (`CrateConfig` + the
  TEST BUNDLE) in each skin's own colours, material and source; 21 passives (`PassiveConfig`); ability locks
  (`SpecialConfig.Lock`: 5 s after a spawn, **10 s after a use**); the menu sounds (`AudioConfig`). Kill counts,
  coins (2,600) and what you own are made-up examples.

## 4. Today's Loadout → the new screen (parity) and the fixes

Every row of `PARITY.md` §3 is covered. The groups:

| Today (InkShot Loadout V2) | In the new screen |
|---|---|
| Home page: 3 slot cards (equipped item + skin), 3 ability tiles, hover preview | **Tabs** PRIMARY / SECONDARY / UTILITY / ABILITIES, each showing your loadout's item in its skin; opens on PRIMARY with that item selected |
| Select page: a row of 115 px tiles, owned first, scrolls past 8 | **The card grid**: 175 px cards, 4 across, scrolls with a goo bounce; RARITY and OWNED filters |
| The weapon card: picture flip, 6 rows (DPS, DAMAGE, HEADSHOT, FIRE RATE, RANGE, FIRE MODE) with ▲ / ▼ and count-ups | **4 stat bars + numbers** (DAMAGE, FIRE RATE, RANGE, MOBILITY; grenade and ability sets), ▲ / ▼, count-ups; DPS, HEADSHOT, FIRE MODE, MAG, RELOAD move to the **ⓘ extra numbers** |
| Numbers include equipped passives | Same, and the changed numbers turn **green** |
| Kills pill "1,243" | The **Level panel**: "38 / 50 KILLS", Level 1 / 2 / 3 / MAX |
| The big 3D gun (LoadoutStage): sway, bob, roll, drag to spin, padlock drop, unlock burst | Kept, in the frame's render box, tilted like your render |
| Buttons: EQUIP / EQUIPPED, SKINS, PREVIEW, price → SURE? (3 s) → BUYING... (8 s), Need shake | SKINS, PREVIEW and the buying rules on your Buy row; **no EQUIP** (your call): the loadout is picked when you join a match |
| Skins mode: Default, owned rarest first, locked rarest first; IN CRATES / IN BUNDLE / LOCKED; a skin's EQUIP puts the gun in too; skins per slot | Same order and sources; SKINS flips the cards; **a press on a skin you own wears it**, kept per gun (D43) |
| Search: every slot, ranked; slot chips; "<n> found"; 'Nothing matches "…"'; "/" focuses it | Same, in the filter row |
| Passives: I / II / III badges, 10 / 50 / 150 kills, two at a time, three toasts | Badges with real icons, a tooltip, a gold pour |
| PREVIEW: try-out room, returns exactly as it was | Same, with an ink-splat wipe, and it wears the gun's skin |
| Coin / gem counters, + "coming soon" | Same; gems show 0 |
| Toasts: exact texts, colours, 4 visible, 2.9 s | Same texts, as ink pills |
| BACK button, Backspace / B, Q / E · LB / RB, ← / →, Enter | ✕, Backspace / B (in steps), Q / E · LB / RB, ← → ↑ ↓, Enter, "/" |
| Version line | Dropped |
| Wired, never used: MarkSeen (NEW badges), SelectLoadout | MarkSeen now used (NEW badges, which also clear the lobby's red "!" for new skins and passives); loadouts still switch in the Equip frame |

The additions, all drawn in your frame's style:

| # | What | Why |
|---|---|---|
| C1 | **Category tabs** at y 166 (black boxes like the filters, 172 × 44), a white pill that gloops between them, each with your loadout's item in its skin and a pink dot when something inside is NEW | The frame can't pick a slot |
| C2 | **Search** in the filter row (524–790), with today's rules | Your Select page |
| C3 | **Button row** on your Buy row (y 823, 266 × 49, your gradients + texture). A locked item shows your row as drawn (coin + price, gem + SOON) plus PREVIEW; an owned one SKINS and PREVIEW (no EQUIP: the loadout is picked when you join a match). Labels in your number style (white, black outline, 30 px) | Skins and Preview were missing (and Equip stays out: your call) |
| C4 | **Card states**: selected (white frame), in your loadout (green tick), locked (dark + padlock + coin price), owned (level badge), SOON, search hit (slot chip), NEW (pink dot) | Every state needs a look |
| C5 | **Coin prices** with the coin icon, on the card and on your coin button: 1,500 / 2,000 / 3,000 / 3,500 | Coins are the currency |
| C6 | **Stats**: 4 bars (segments = ceil(5 × value ÷ the arsenal's best)) and the real number; passive-changed numbers turn green | The kart stats mean nothing here |
| C7 | **Level = weapon mastery from kills**: 2 at 10 kills, 3 at 50, MAX at 150 (the passive unlocks); a locked weapon says "BUY TO START" | There's no per-weapon XP |
| C8 | **Passives**: three badges by the Level panel (locked / unlocked / on), a note "PASSIVES 1/2 ON · NEXT: II AT 50 KILLS", a tooltip, two at a time with today's toasts | Passives are live; the frame has no spot |
| C9 | **Tags**: the item's rarity in the frame's colours (SOON = grey) and its class | Real data |
| C10 | **Descriptions** from the game (`Catalog.lua`); the grenade's text says 70 ink, the config says 50 (fix the text) | Replaces the kart paragraph |
| C11 | **Gems**: the counter shows 0; its + and your gem button say "Gems - coming soon"; the gem button shows SOON where its number goes | Gems don't exist; currency waits for you |
| C12 | **Card colours** by rarity: your five cards | Your art |
| C13 | **Abilities tab**: Tidal Slam, Ink Tempest and two SOON cards; LOCK AFTER USE reads **10 s** | Today shows the 5 s spawn lock |
| C14 | **Skins** flip the cards (AK 14, Pistol 11, Shotgun 9, Sniper 9, Burst 8, RPG 5; the grenade has none); a press on one you own wears it, per gun | Today's skins rules, without EQUIP |
| C15 | **Real art**: the game's guns in their skins | Placeholders |
| C16 | **Keys and pads**: Backspace / B back in steps; Q / E or LB / RB tabs; arrows; Enter; "/"; a console focus ring and prompt bar (§9) | Every button works with every input |
| C17 | **Phones**: phone mode (§8) | 175 px cards are 64 pt on a phone |
| C18 | **ⓘ extra numbers**: "MAG 30 · RELOAD 1.6 s · FULL AUTO · HEAD 60 · DPS 340 · DIFFICULTY ●○○○○" | Keeps today's DPS / HEADSHOT / FIRE MODE rows |
| C19 | **NEW badges** through the existing `MarkSeen` | Wired today, never called |
| C20 | **Grid scrolling** with a goo scrollbar and an end bounce | 14 AK skins don't fit |
| C21 | **Sounds**: only the game's existing cues (§7) | No new uploads |
| C22 | **Fixes of today's quirks**: IN BUNDLE opens the skin's own bundle; PREVIEW wears the gun's skin; stale toasts dropped on open; the lock text reads 10 s; the "two passives" and "10 kills" texts read PassiveConfig; pad selection follows page changes | Found in the audit |
| C23 | **The panel's entrance and exit**: out of the WEAPONS button and back into it (§6) | The slime border is gone |
| C24 | **Button motion and effects** on every button (§5) | Your request today |
| C25 | **One board on every screen**, phone mode (§8) | Your request today |

The button row, per state:

| State | Buttons |
|---|---|
| Owned (in your loadout or not) | SKINS (blue, guns with skins) · PREVIEW (magenta); no EQUIP |
| Locked (your Buy row) | 🪙 + price (gold) → SURE? (3 s) → BUYING... (off, up to 8 s) · 💎 + SOON (purple: "Gems - coming soon") · PREVIEW |
| Short of coins | the price stays; a press shakes it, blinks the counter red, toasts "Not enough coins · you need <n> more", sends nothing |
| SOON | COMING SOON (grey; a press says "More abilities are on the way") |
| Skins, owned | WEAPONS (press the card to wear it; the tick shows the one you wear) |
| Skins, locked | IN CRATES / IN BUNDLE (grey) · WEAPONS |

## 5. Every button: motion, effects and what it does

One motion language for all of them:
- **Hover** (or the console's focus) eases in over 0.16 s (outBack 2.2, so it overshoots a little) and out over 0.14 s
  (outCubic). On the way in, a **shine** (a white band) sweeps across the button once in 0.45 s.
- **Press** squashes and bounces: down in 0.06 s, up past full size in 0.09 s, settle in 0.15 s.
- **Release** splashes **ink in the button's colour** from where you pressed: 7 drops (12–19 px) fly 46–76 px in
  0.42 s and fall (380 px/s²) as they shrink, and a ring spreads to 54 px in 0.32 s. All gone by 0.62 s.
- **A label that changes rolls**: the old one slides up and out (0.16 s), the new one comes up from below (0.25 s).
- **A button that's off** (COMING SOON) doesn't lift; a press makes it wiggle (±3.5°, 0.36 s) with no ink.
- **Touch** has no hover; press and splash still play.

| Button | Hover (or focus) | Press → effect | Sound | What it does |
|---|---|---|---|---|
| WEAPONS (lobby) | lifts 4 px, ×1.06, shine | squash; blue ink; the panel grows out of it. On close it catches the panel (squash ×0.82 → ×1.1) | `UiOpen` | opens the screen |
| ✕ | lifts 2 px, ×1.05, the X turns 90°, shine | squash; red ink; the content falls, the panel shrinks into WEAPONS | `UiClose` | closes |
| Coins + · Gems + | ×1.12, the + turns 90°, shine; a glint every 6 s (3 s apart) | squash ×0.8 → ×1.15; gold / blue ink; the coin or gem hops 30 px and lands with a squash | `UiClick` | "Buying coins - coming soon" / "Gems - coming soon" |
| Tabs (4) | lifts 3 px, ×1.03, the icon wiggles ±9°, shine | squash; white ink; the pill gloops over; old cards melt, new ones fall | `UiHover` · `UiToggle` | that slot's cards |
| RARITY ▾ · OWNED ▾ | lifts 2 px, ×1.025, the arrow bobs 2.5 px, shine | squash; white ink; the arrow flips 180° (0.32 s outBack 2.2); the list pours open with a drip | `UiDrip` | opens the list |
| Options in the lists | ×1.05; a highlight bar (white, gold edge) slides under the pointer (0.2 s outBack 1.6, stretching 30 %) | white ink; the value rolls (LOWEST → HIGHEST); the cards slide or melt | `UiClick` | sorts or filters |
| Search | lifts 2 px, ×1.02, the magnifier tilts −14°, shine | white ink; the white ring draws in (×1.08 → 1, 0.24 s), the magnifier looks around; each typed letter pops | `UiClick` | search |
| A card | lifts 5 px, ×1.04, leans up to 3° toward the pointer, shine | squash ×0.9 → ×1.07; ink in its rarity's colour + the rarity ring; the white frame gloops over | `UiClick` | selects it |
| A skin card you own | as a card | its rarity's ink; the tick splats on; the gun, card and tab put it on | `UiConfirm` | wears it (per gun) |
| COMING SOON | none (off) | a wiggle, no ink | `UiError` | "More abilities are on the way" |
| SKINS · WEAPONS | lifts 3 px, ×1.045, 12 % brighter, shine | blue ink; the cards squeeze edge-on and open as skins (or back) | `UiToggle` | flips the cards |
| Coin price (your Buy With Coins) | as SKINS; a glint every 4 s | gold ink; the coin + price roll away to SURE? with a pulsing ring (3 s); press again: BUYING with bouncing dots, then coins fly, the ink drains, the padlock pops, UNLOCKED!, SKINS · PREVIEW and "Pick it in your loadout when you join a match" | `UiClick` · `UiConfirm` · `CoinPickup` | buys (two presses) |
| Gems (your Buy With Gems) | as SKINS | purple ink | `UiClick` | "Gems - coming soon" (until you give the word) |
| Price, short of coins | as SKINS | no ink: the button shakes 10 px (0.42 s), the coin counter blinks red | `UiError` | "Not enough coins · you need <n> more" |
| PREVIEW | as SKINS | magenta ink; the magenta splat wipe | `UiSplatIn` | the try-out room |
| IN CRATES · IN BUNDLE | as SKINS | grey ink | `UiClick` | names the crate · opens the bundle card |
| Passive badge | ×1.1, wobbles ±6°, the tooltip unfolds (0.22 s outBack 1.8), shine | squash ×0.85 → ×1.12; gold ink; gold pours in (0.4 s) or drains (0.3 s); the tick pops. Locked or a third: it shakes, no ink | `UiConfirm` · `UiBack` · `UiError` | on / off, two at a time |
| ⓘ | ×1.12, wiggles ±10°, a gold glow | squash ×0.8 → ×1.15; gold ink; the description flips to the extra numbers | `UiToggle` | the extra numbers |
| BACK (try-out room) | lifts 3 px, ×1.05, shine | squash; red ink; the wipe back | `UiSplatClear` | back to the list |

**In Roblox** each button gets a `UIScale` (hover and press), a white shine Frame whose `UIGradient` Offset slides
from −1 to 1 (it follows `UICorner` shapes, so no clipping frame is needed), `Rotation` for the turns, and ink drops
taken from a pool of 24 runtime Frames with `UICorner`. One Step drives all of it, like today's binder (no
TweenService); the timings live in one `ButtonFx` table.

## 6. Motion, tweens and goo (every number is in `preview/src/weapons.js`)

The opening takes about 2.4 s. t = 0 is the click on WEAPONS; the content starts at 0.6 s.

| # | Element | Motion | Start (s) | Length · easing |
|---|---|---|---|---|
| M1 | WEAPONS | squash, blue ink | 0 | 0.3 |
| M1 | The panel | grows out of the button to full screen: across over 0.52 s (outBack 1.25), up over 0.58 s (outBack 1.6), so it overshoots taller, like jelly; corners 22 → 50 px | 0.04 / 0.02 | 0.52 / 0.58 |
| M1 | Jelly | the button's blue fades into the sky picture | 0.16 | 0.34 |
| M1 | Landing | a jelly wobble (1.6 % at 2.4 Hz); the grey edge flashes white and fades back | 0.58 | 0.7 · 0.45 |
| M1 | Lobby | dims to 50 % | 0 | 0.3 |
| M2 | Title | drops 120 px, untilts 6°; a shine runs across it (and every 7 s after) | 0.90 · 1.35 | 0.42 outBack 2 · 0.9 |
| M2 | ✕ | pops | 1.10 | 0.42 outBack 2 |
| M2 | Coins / gems | slide in 300 px; coins count up | 0.98 / 1.04 · count 1.10 | 0.36 outCubic · 0.8 |
| M2 | Tabs | drop 40 px one by one | 1.15 + 0.05 per tab | 0.34 outBack 2.2 |
| M2 | Filters, search | unfold | 1.30 / 1.36 / 1.42 | 0.32 outBack 2 |
| M2 | Divider | draws left to right | 1.45 | 0.40 outCubic |
| M2 | Cards | fall 70 px one by one, squash on landing (×1.12 wide, ×0.86 tall) | 1.45 + 0.07 per card | 0.30 outCubic + 0.28 squash |
| M2 | Name · tags | drop 50 px · slide 80 px | 1.55 · 1.62 | 0.36 outBack 1.8 |
| M2 | Stat rows | drop 30 px like a list; segments fill one by one (pop ×1.8) | rows 1.68 + 0.07 · segments 1.85 + 0.1 per row | 0.30 outBack 2 · 0.16 |
| M2 | Level panel · bar | drops 40 px · fills | 1.65 · 1.90 | 0.34 outBack 1.8 · 0.6 outCubic |
| M2 | Big gun | swings in from +200 px, −30°, ×0.6, over an ink splat | 1.60 | 0.50 outBack 1.6 |
| M2 | Passive badges | pop one by one | 2.00 + 0.06 per badge | 0.30 outBack 2.4 |
| M2 | Description · ⓘ | unrolls left to right · fades in | 1.95 · 2.05 | 0.40 outCubic · 0.20 |
| M2 | Buttons | pop one by one | 2.05 + 0.06 per button | 0.30 outBack 2.2 |

The moments after the opening:

| # | Moment | What moves (timings) |
|---|---|---|
| M3 | **Idle** | The title shines every 7 s; the coin and gem + glint every 6 s, 3 s apart; the price button glints every 4 s. The gun bobs 7 px over 3.7 s and sways 2.2° over 7 s; its splat breathes 2 %. NEW tags wobble, dots pulse, the level bar's shine runs. |
| M4 | **Select a card** | The white frame gloops over (0.30 s outBack 1.4), stretching up to 35 % along the move. A rarity ink ring splats out (0.55 s). The name goes up and out (0.1 s), the new one drops in (0.32 s outBack 2), the tags slide (0.26 s), the bars re-count (0.3 s, rows 0.04 s apart). The old gun flips out (0.2 s), the new one swings in (0.42 s outBack 1.7). The description cross-fades with a pink sweep (0.45 s). |
| M5 | **Tabs** | The pill's front edge leads (0.24 s outBack 1.6), the back follows (0.3 s, 0.07 s later), squishing to 82 % tall. The labels darken as it passes. Old cards melt into puddles (0.26 s, 0.025 s apart); new ones fall in (0.18 + 0.055 s each). |
| M6 | **Dropdown** | Pours open (0.3 s outBack 1.6), options pop (0.06 + 0.04 s each), a drip stretches ×1.4 below it (0.35 s) and pulls back (0.5 s); closes in 0.18 s. |
| M7 | **Filter / search** | Cards that stay slide over (0.32 s outCubic); cards that go melt flat (0.26 s); a hit from another slot drops in with its chip. |
| M8 | **Skins** | Cards squeeze edge-on (0.14 s) and open as skins (0.16 s outBack 2, 0.045 s apart); the gun takes the skin; a locked skin gets the padlock. |
| M9 | **Buy** | SURE? with a pulsing white ring (3 s window). BUYING... until the server answers. When it lands: 8 coins arc from the counter to the card (0.05 s apart, 0.55 s, 180 px high, spinning), the counter counts down (0.8 s), the card's dark ink drains from the top (0.5 s), the padlock pops off and falls (0.8 s), 12 rarity ink blobs burst (0.5 s), UNLOCKED! stamps on (×1.8 → 1, 0.3 s outBack 2.5). |
| M10 | **Refused** | Short of coins: the button shakes (0.42 s, 10 px), the counter blinks red (0.9 s at 8 Hz), a red toast. A server refusal shakes the button and shows the reason; nothing else changes. |
| M11 | **Wear a skin** | The tick splats on (×2.2 → 1, 0.3 s outBack 2.6) with an ink ring; the gun and the tab's picture change. |
| M12 | **Passives** | Gold pours in from the bottom (0.4 s outBack 1.6); off drains (0.3 s); the tick pops (×2 → 1); a refused badge shakes (0.4 s, 5 px); the tooltip unfolds (0.22 s outBack 1.8). |
| M13 | **NEW · dots · ⓘ · scroll** | NEW tags wobble ±8 % and spin off when seen (0.35 s). Dots pulse ±12 %. The ⓘ panel flips in 0.25 s. Scrolling eases 0.42 s (outBack 1.25) with a 26 px end bounce. |
| M14 | **PREVIEW** | A magenta splat grows over the screen (×3.2 and 30°, 0.32 s outCubic), the room appears under it, the splat clears (0.28 s). Back does the same; the list is exactly as you left it. |
| M15 | **Close** | The content falls away (0.25 s, staggered). The panel swells a few percent, then shrinks back into the WEAPONS button (0.24–0.6 s, inBack 1.6 across and 2.2 up), turning blue again; the button catches it with a squash; the lobby undims. |
| M16 | **Toasts · focus** | Toasts drop in as ink pills (0.3 s outBack 2.2), stack 58 px apart and shrink away at 2.5–2.85 s. The console focus ring moves in 0.22 s (outBack 1.6) and pulses. |

**In Roblox**, all of it is Step-driven like today's binder (one clock, poses as pure functions of time):
- The timings live in one `WeaponsMotion` table; the easing functions (outBack with its own overshoot, inBack,
  outElastic) in a tested module.
- The panel is a `CanvasGroup` with a `UICorner` and a 10 px `UIStroke`, so its sky picture is clipped to the rounded
  corners while it grows. At rest it switches to a plain Frame (CanvasGroups draw through a texture, which costs memory
  at 4K).
- Today's rule stays: template parts never animate transparency (UiScreens restores recorded transparencies). Parts
  that fade in the preview slide or scale in instead; fades happen only on runtime-made parts (the jelly, toasts, drops,
  blobs, coins).
- Masks don't exist in Roblox: the ink drain is a dark Frame shrinking inside a clipping frame, the gold pour a gold
  Frame growing inside the badge, and every splat is one white splat picture tinted with `ImageColor3`.

## 7. Sounds (the game's own AudioConfig cues; no new uploads)

| Cue | Plays on |
|---|---|
| `UiOpen` / `UiClose` (Whoosh) | the screen opens / closes (today's too) |
| `UiHover` | hovering or pad-focusing a button, tab or passive (not every card); the first tap on a passive (phone) |
| `UiClick` | picking a card, an option, the search box, a + button, IN CRATES; the price's first press |
| `UiToggle` | a tab, SKINS / WEAPONS, ⓘ |
| `UiDrip` | a dropdown pours open |
| `UiConfirm` | wearing a skin, a passive on, the second buy press |
| `CoinPickup` | the purchase lands (the coins fly) |
| `UiError` | not enough coins, a refusal, a locked or third passive, COMING SOON |
| `UiBack` | each Back step, a passive off |
| `UiSplatIn` / `UiSplatClear` | the PREVIEW wipe in / out |

The videos show each cue as a "♪ name" chip at the moment it plays.

## 8. Scaled correctly: one board on every screen

**Scaled to your frame.** The preview is built at your frame's 1920 × 1080. Measured at rest, every part sits where
your Figma layer is:

| Part | Figma (x, y, w, h) | Preview | Off by |
|---|---|---|---|
| Background `1404:445` | 0, 0, 1920, 1080 (edge 10 px, corners 50 px) | 0, 0, 1920, 1080 (edge 10 px, corners 50 px) | 0.00 px |
| Close `1404:660` | 1731, 83, 161.3, 51 | 1731, 83, 161, 51 | 0.31 px |
| Coins holder `1423:46` | 1200.6, 83.0, 233.4, 51.6 | 1200.6, 82.9, 233.4, 51.6 | 0.05 px |
| Coins + `1423:47` | 1387.2, 87.8, 42, 42 | 1387.2, 87.8, 42, 42 | 0.03 px |
| Gems holder `1423:39` | 1474.7, 83.8, 230.3, 51.0 | 1474.7, 83.8, 230.3, 51 | 0.05 px |
| Gems + `1423:40` | 1658.8, 88.6, 41.4, 41.4 | 1658.8, 88.6, 41.4, 41.4 | 0.04 px |
| Filter Rarity `1404:664` | 38.1, 225.0, 227.3, 43.8 | 38, 225, 227, 44 | 0.27 px |
| Filter Owned `1404:670` | 281.7, 225.0, 224.7, 43.8 | 282, 225, 225, 44 | 0.35 px |
| Divider `1404:676` | 38.1, 285.1, 752.3, 3.9 | 38, 285, 752, 4 | 0.33 px |
| Cards `1404:677` | columns 31 / 210 / 389 / 568, row 313.1, 175 × 175 | the same, row 313 | 0.10 px |
| Name · type tag · stats | 814.8, 286.5 · 815, 362.1 · 829.7, 429.2 | 815, 286 · 815, 362 · 830, 429 | 0.46 px |
| Kart Level `1404:797` | 1526.5, 295.6, 363.1, 58.8 | 1526, 296, 363, 59 | 0.47 px |
| Render `1404:829` | 1254, 377.1, 400, 424 | 1254, 377, 400, 424 | 0.10 px |
| Buy row `1404:815` / `1404:820` | 816.6 / 1094.8, 823.1, 265.8, 49.0 | 817 / 1095, 823, 266, 49 | 0.41 px |
| Coin icon · number `1429:53` / `1429:55` | 868, 823, 49, 49 · 917, 823, 148, 49 | 868.4, 823, 49, 49 · 917.4, 823, 148, 49 | 0.41 px |
| Gem icon · number `1429:59` / `1429:57` | centre 1170.5, 847.5 · 1195, 823, 148, 49 | centre 1170.7, 847.5 · 1195.4, 823, 148, 49 | 0.41 px |
| Counter gem `1423:44` | centre 1475.44, 109.44, 54.6 px, −15° | centre 1475.43, 109.43, 54.6 px, 15° clockwise | 0.01 px |
| Description `1404:827` · ⓘ `1404:828` | 814.6, 888.4, 1074.9, 124.1 · 1845.2, 875.3, 35.3, 39.2 | 815, 888, 1075, 124 · 1845, 875, 35, 39 | 0.39 px |

**The rule for every screen.** The board (your 1920 × 1080 frame) scales so that the panel fits the whole screen and
its content (x 31–1892, y 76–1015: everything inside the empty margin) fits the device's safe area:
- scale = min(width ÷ 1920, height ÷ 1080, safe width ÷ 1861, safe height ÷ 939);
- centred, then nudged so the content clears the insets (notch, camera, home bar, TV edge);
- one scale for everything: nothing moves relative to anything else, nothing is cropped, the 10 px edge, the corners,
  outlines and text all keep your proportions;
- outside the board (ultrawide, iPad), the dimmed lobby shows;
- Roblox's own buttons (44 px, top-left) sit in the panel's empty top-left corner; the title starts at y 84, below them.

| Screen | Size | Safe area | Board | Body text | A card |
|---|---|---|---|---|---|
| PC monitor | 1920 × 1080 px | the whole screen | ×1.00 | 22.1 px | 175 px |
| Ultrawide | 3440 × 1440 px | the whole screen | ×1.33 (lobby at the sides) | 29.5 px | 233 px |
| iPad Air | 1180 × 820 pt | home bar 20 pt | ×0.61 (lobby above and below) | 13.6 pt | 108 pt |
| Steam Deck | 1280 × 800 px | the whole screen | ×0.67 | 14.7 px | 117 px |
| TV (Xbox / PlayStation) | 1920 × 1080 px | 5 % TV-safe edge | ×0.93 | 20.5 px | 162 px |
| iPhone 15 | 852 × 393 pt | island 59 + 59 pt, home bar 21 pt | ×0.36, phone mode | 9.5 pt | 64 pt |
| Android 20:9 | 800 × 360 dp | camera 32 dp | ×0.33, phone mode | 8.7 dp | 58 dp |

<!--fig:devices-->

**Phone mode** (screens under 500 pt tall, like the live Inventory's phone UIScale):
- the small texts grow where they have room: stat labels 14 → 18 px, stat numbers 16 → 20, descriptions 22 → 26, card
  names 18 → 21, button labels 18.6 → 22.5, filter labels 18 → 20, the XP line 11 → 15, toasts 21 → 26, the passive
  tooltip ×1.22;
- touch has no hover: the first tap on a passive opens its tooltip, the second turns it on or off (D31);
- ✕, the + buttons, ⓘ and the passive badges get bigger invisible hit pads (up to about 40 pt tall) where nothing else
  sits;
- one finger drags the 3D gun, pinch zooms it (today's).

**In Roblox (the build rules):**
1. Every GuiObject inside the board is in Scale (fractions of 1920 × 1080) with AnchorPoint 0.5, 0.5, as in every
   Figma import here.
2. The `Scaler` reads the screen size (`workspace.CurrentCamera.ViewportSize`) and the safe area (a ScreenGui with
   `ScreenInsets = DeviceSafeInsets`: its AbsolutePosition and AbsoluteSize), applies the rule above to the Board, and
   multiplies every `UIStroke` thickness, `UICorner` radius and the panel's 10 px edge by the board's scale.
3. Text: `TextScaled` labels in boxes sized like your frame's; phone mode swaps in the larger boxes (a `Phone` set)
   under 500 pt tall.
4. A full-screen `Dim` Frame behind the board (50 %) covers the lobby while the screen is open.
5. Checked like every Figma import: 11 sizes from iPhone SE to 4K; no overlaps, nothing off screen, 0.00 px from the
   design, every anchor 0.5, 0.5; plus Studio's device emulator for the 7 screens above.

A separate phone layout (v2's option, below) stays possible if you want bigger cards on phones (D14 B):

<!--fig:phone-->

## 9. Console / gamepad

| Input | Effect |
|---|---|
| D-pad / left stick | moves a goo focus ring: tabs ↔ filters ↔ cards; right of the last card → the buttons; up from the buttons → the passives. The focused button lifts like a hovered one |
| A | presses what's focused (with its ink splash); on a card it jumps to its buttons |
| B | back: a dropdown, then buttons / passives → the card, then the Back order |
| LB / RB | previous / next tab |
| X / Y | SKINS / PREVIEW from anywhere (D26) |
| right stick | spins the 3D gun (today's) |
| Start | settings (today's) |

A prompt bar along the top shows A Select · B Back · LB RB Tabs · X Skins · Y Preview while a pad is in use. In skins
mode, A on a skin you own wears it; the D-pad only moves. The lists
take Up / Down + A. Focus lands on the shown card when the screen opens and after PREVIEW. The live preview page works
with a real controller (the browser's Gamepad API).

## 10. Videos (30 fps, captions + sound chips)

<!--fig:videos-->

| File | Length | Shows |
|---|---|---|
| `weapons_walkthrough.mp4` | 98 s (1280 × 720) | the 13 steps of §2 in one take, with a step chip |
| `weapons_buttons.mp4` | 58 s | every button one by one (your gem and coin buttons included): hover, press, release, its ink and what it does |
| `weapons_scaling.mp4` | 41 s | the same screen on PC, ultrawide, iPad, iPhone, Android, Steam Deck and TV, used on each |
| `weapons_open.mp4` | 12.6 s | the lobby → WEAPONS → the blob → the list drop → hovers → idle glints → ✕ back into the button |
| `weapons_browse.mp4` | 28 s | cards, ← →, the four tabs, SOON abilities, RARITY, OWNED, search "rpg" across tabs |
| `weapons_buy.mp4` | 17 s | Sniper refused (400 short), Burst Rifle: SURE?, bought (coins, ink drain, padlock, burst, the loadout toast) |
| `weapons_skins.mp4` | 17.5 s | the AK's 14 real skins, a NEW skin, wear Rice Paper with a press, scrolling, IN CRATES, IN BUNDLE |
| `weapons_preview.mp4` | 15.5 s | the PREVIEW wipe, test fire, back, coin + coming soon, ✕ closes |
| `weapons_passives.mp4` | 22.6 s | tooltips, a locked passive, two at a time, the gold pour, NEW dots, green passive numbers |
| `weapons_edge.mp4` | 16.5 s | an empty search, a server refusal, extra clicks while BUYING, SOON, Back from a list |
| `weapons_gamepad.mp4` | 21 s | console: D-pad, LB / RB, A to the buttons, passives by pad, SKINS, B back and close |

## 11. Decisions (★ = my recommendation)

On the page, **"The ★ picks, shown"** has a picture of every ★ pick as it will look (and the other options where your
edits changed the pick today), each with a ▶ link to that moment in a video (`preview/make_picks.py`,
`tools/render_picks.sh`).

Changed today: D6, D14 and D15 follow your new frame (morning); D5 follows your Buy row and D40–D41 are new (afternoon);
D26, D32 and D42–D43 follow "no Equip button"; D34–D39 are new. (These were my recommendations, not your picks, so nothing you chose is undone.)

| # | Question | Options |
|---|---|---|
| D1 | Which screen it replaces | **★A** today's Weapons screen, same name, a V3 binder behind the dispatcher; V2 parked as the rollback · B a separate screen |
| D2 | Picking a slot | **★A** the four tabs · B a TYPE dropdown · C one long list |
| D3 | Stats | **★A** 4 bars + numbers, the other rows behind ⓘ · B bars only · C today's 6 text rows |
| D4 | Level | **★A** from kills (10 / 50 / 150) · B real per-weapon XP (new data + server work) · C no level panel |
| D5 | Gems (changed) | **★A** your Buy With Gems as drawn, showing SOON where the price goes and saying "Gems - coming soon" until you give the word · B a proposed gem price (coin price ÷ 10) shown but not buyable · C hide the gem button until gems exist |
| D6 | How much goo (changed) | **★A** goo in the motion: the blob open / close, an ink splash on every press, the PREVIEW wipe, the list drips, card melts, the purchase; the frame itself stays clean like your new Figma · B also drips along the panel's edge · C splashes only |
| D7 | Card colours | **★A** your five cards by rarity · B one colour per tab |
| D8 | Descriptions | **★A** the game's texts · B new texts from you |
| D9 | The big gun | **★A** the real 3D model in the render box, tilted like your render, drag to spin · B flat pictures |
| D10 | Leaving | **★A** ✕ closes; Backspace / B go back in steps (Esc is Roblox's menu) · B a BACK button that steps back like today's |
| D11 | Buy confirm | **★A** two presses (SURE?) as today · B one press |
| D12 | PREVIEW | **★A** today's try-out room · B a turntable in the screen |
| D13 | Skins | **★A** SKINS flips the cards · B a fifth tab |
| D14 | Phones (changed) | **★A** the same board everywhere, with phone mode (§8) · B a separate phone layout (v2's mock-ups above; a second layout to build and test) · C plain scale. v2 recommended B; with your new frame and "scaled correctly" I now recommend A: it keeps your design on every screen, as the live Inventory does |
| D15 | The entrance (changed) | **★A** the panel grows out of WEAPONS as a goo blob and shrinks back into it · B today's SPAWN splat wipe, then the list · C both |
| D16 | The version line | **★A** drop it · B keep it small under the description |
| D17 | Open state | **★A** PRIMARY, your loadout's item, LOWEST, ALL; back from PREVIEW keeps everything |
| D18 | Abilities' Level panel | **★A** none (kills aren't counted per ability) · B count ability kills (server work) |
| D19 | Sounds | **★A** the existing cues (§7) · B new goo sounds (uploads) · C silent |
| D20 | Skins order | **★A** today's: Default, owned rarest first, locked rarest first · B catalog order · C the RARITY filter sorts skins too |
| D21 | NEW badges | **★A** NEW tags + pink dots, cleared on sight through MarkSeen · B none |
| D22 | A third passive | **★A** today's refusal ("turn one off first") · B it replaces the oldest |
| D23 | The ⓘ icon | **★A** flips to the extra numbers · B a separate stats popup · C decoration |
| D24 | More cards than fit | **★A** scroll with a goo bounce · B pages |
| D25 | Console | **★A** a focus ring over everything + prompt bar · B Roblox selection on the cards only (today) |
| D26 | X / Y shortcuts (changed) | **★A** X = SKINS, Y = PREVIEW · B none |
| D27 | Card pictures | **★A** the gun in the skin it wears · B always the default look |
| D28 | IN BUNDLE | **★A** opens the skin's own bundle card (fix) · B today's first-bundle-for-the-gun |
| D29 | Server refusal | **★A** red toast with the reason, nothing changes · B a popup |
| D30 | Hover sounds | **★A** buttons, tabs, passives · B every card too · C none |
| D31 | Passive tooltip on touch | **★A** first tap shows it, second tap toggles · B long-press shows it |
| D32 | Switching loadouts here | **★A** no: you pick your loadout when you join a match (the live loadout screen) · B four loadout pips in the header |
| D33 | Badge colours | **★A** gold (your frame's level-bar yellow) · B today's green |
| D34 | Button effects (new) | **★A** every button: eased hover lift + shine, press squash, an ink splash in its colour, label rolls, a wiggle when off (§5) · B hover + press only · C as today (a press bounce) |
| D35 | Idle glints (new) | **★A** the title every 7 s, the + buttons every 6 s, the price every 4 s · B none |
| D36 | Cards lean toward the pointer (new) | **★A** up to 3° on hover · B lift only |
| D37 | Small texts on PC (new) | **★A** your frame's sizes on PC, the bigger ones in phone mode only · B the phone sizes everywhere (stat labels and numbers are 14 / 16 px in your frame, from the kart template) |
| D38 | Screen fit (new) | **★A** the panel fits the screen and the content fits the safe area (§8) · B the whole panel inside the safe area (about 5 % smaller on notched phones) |
| D39 | The lobby around the board (new) | **★A** dimmed 50 % · B dimmed and blurred · C not dimmed |
| D40 | Button labels (new) | **★A** your new number style (white, black outline, 1 px shadow) at 30 px for SKINS, PREVIEW, SURE? and the rest · B the smaller 18.6 px labels from the morning |
| D41 | PREVIEW's colour (new) | **★A** ink magenta, like its splat wipe (your gem button is purple) · B purple as before |
| D42 | Equipping (your call, 2026-10-29) | No Equip button: players pick their loadout when they join a match. This screen browses, buys, previews and changes skins; the green tick shows what's in your loadout |
| D43 | Wearing a skin without a button (new) | **★A** a press on a skin you own wears it on that gun, kept per gun for whenever you pick it · B a WEAR button · C skins picked with the loadout when you join a match (that screen has no skins today) |

## 12. Build plan (once you say "go")

1. **Figma Build copy.** Copy `1404:444` to "Weapons · Build" and draw in it the tabs, search, button states, card
   states, NEW tag / dot, passive badges and tooltip, the ⓘ panel and the prompt bar. Your frame stays untouched.
2. **Import** (figma-roblox-ui-import) into `StarterGui.UI.Drafts.WeaponsScreen_Import`:
   - every part separate, AnchorPoint 0.5, 0.5, scaled for phone, tablet, console and PC, checked at 11 sizes;
   - about 40 pictures (no slime pictures now): the sky, 5 card faces + the frame, the padlock, title, coin, gem, the two
     +, the button texture, ⓘ, 10 stat icons, 10 passive icons, the white splat, chevron, magnifier.
3. **Runtime template** `UI.WeaponsScreen`, Version `WeaponsV3`:
   - `Dim`, `Board` → `Panel` (CanvasGroup: `Sky`, `Jelly`, `UICorner`, `UIStroke`), `Header` (`Title`, `TitleShine`,
     `Coins`, `Gems`, `CloseBtn`), `Tabs` (`Tab1-4`, `Pill`), `Filters` (`RarityBtn`, `OwnedBtn`, `Search` with a
     TextBox, `Divider`), `Grid` (clipped, `Cards`, `SelFrame`, `Empty`, `Scrollbar`);
   - `Details`: `Name`, `Tags`, `Stats/Row1-4`, `Level`, `Passives/P1-3`, `Tooltip`, `Render` (the LoadoutStage
     frame), `Description` (`Text`, `More`), `InfoBtn`, `Buttons/Btn1-3` (each with `Label`, `Label2` for the roll,
     `Shine`, and on a price your `Icon` + `Number`);
   - `Dropdowns` (each with `Highlight`), `Fx` (the ink pool), `Toasts`, `FocusRing`, `PadBar`, `Wipe`;
   - `Templates`: `Card`, `Toast`, `Drop`, `Blob`, `Coin`, `InkDrop`.
4. **V3 binder** `WeaponsScreenV3` with V2's whole API:
   - `new`, `Refresh`, `SetCurrency`, `PlayIntro`, `Step`, `CycleTab`, `HandleBack → boolean`, `GetDefault`,
     `GetSelection`, `Notice`, `SetInkColor`, `SetCategory`, `Select`, `Inspect`, `Destroy`, `.Preview`, `_press`,
     `_pick`; `Notice`, `GetDefault` and `GetSelection` never throw (the controller calls them directly);
   - new modules: `WeaponsMotion` (timings + easings), `ButtonFx` (hover clocks, shines, press, the ink pool, label
     rolls, wiggles), the `Scaler` with the screen rule and phone mode;
   - model additions in `LoadoutModel`: bar segments, the level from kills, the passive note, skins order and labels,
     the ⓘ line, green passive values; **skins worn per gun** (today they're per slot, `Loadout.Skins[slot]`): a new
     per-gun skin map in the profile (a schema bump), which the join-time loadout pick applies; no equip calls from V3; `LoadoutStage` gets the tilted pose; the dispatcher picks V3 by Version.
5. **Specs** (`Tests/Lobby/WeaponsScreenV3`, `LoadoutModel` additions): the template contract; every button per state;
   tabs, filters, search; the buy flow; no equip path anywhere; wearing skins per gun; passives; MarkSeen keys; ⓘ; the
   Back order; pad navigation;
   **button motion** (each button's hover, press and splash poses at set times); **the screen rule** (the 7 screens
   above + the 11 sizes) and phone mode; deterministic Step; "no dead buttons".
6. **Swap + playtest:** V2 parked as `Drafts.WeaponsScreen_V2`; `rollback.lua` restores it. Lobby playtest of every
   step in §2; Studio's gamepad and device emulators (iPhone 15, iPad, 4K); the full suite.
7. **Records:** CHANGES.md, memory.

Steps 4–5 split into parallel sessions with their own files, as the 10-15 build did: model + specs, stage pose, binder,
ButtonFx + Scaler.

**Performance budget:**
- About 380 GuiObjects; per-frame writes only where something moves (dirty checks).
- 24 pooled ink drops; one shine Frame + UIGradient per button (about 30).
- The panel's CanvasGroup only while it opens or closes. One ViewportFrame (the big gun); card pictures come from
  LoadoutStage's cached pictures.

**Risks:**
- Card pictures for 14 skins.
- Text outlines need UIStroke plus a shadow label.
- Fades only on runtime parts (UiScreens).
- CanvasGroup quality and memory at 4K (hence a plain Frame at rest).
- Phone mode's larger text boxes are a second set to check.
- The 3D gun frame eats clicks, so nothing pressable may sit under it.

## 13. QA checklist

- **Sizes:** the 7 screens in §8 and the 11 import sizes (iPhone SE to 4K): no overlaps, nothing off screen, content
  inside the safe area, anchors 0.5, phone mode under 500 pt.
- **Buttons:** each row of §5: hover in / out, press, splash colour, label roll, wiggle when off, its sound; the same
  with the pad's focus; touch (no hover, the bigger pads). Your Buy row: price and icon in place, SURE? and BUYING roll
  over them, the gem button only toasts.
- **Inputs:** mouse + keys, touch, gamepad (every focus move, prompt bar), Studio's emulators.
- **States:**
  - every tab and every card state;
  - buy: arm, buy, refusal, need, double press, close mid-purchase;
  - skins: owned, locked crate, bundle, the Default skin;
  - passives: locked, on, off, third;
  - NEW seen → the lobby "!" for new skins / passives clears;
  - ⓘ, empty search, PREVIEW return, re-open.
- **Server:** a profile still loading, refused saves, no answer (8 s).
- **Motion:** the blob lands by 0.6 s and the list by 2.4 s; the close is back in the button by 0.6 s; no frame leaves
  a part half-faded; idle stays smooth.
