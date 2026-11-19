# Weapons: your Figma frame as the in-game Weapons screen (Max plan, 2026-10-28)

**Requests (user, 2026-10-28):**
1. "Redesign the Plan look at the new frame to redesign the frame. The Figma Frame name is: "Weapons" located within
   Splatoon UI under the page InkShot (See Image of how it looks) Make sure to add videos of how it'll look, keep the
   same design as how the current loadout looks 1. Add Animations, Tweens, and Effects to this one (Feel free to add
   ink/gooey effects) Anything else I asked in the previous plan please do the same with the new one".
2. Then: "Redo the plan but with the Max Plan".

"Max Plan" is not a term in the project, so I read it as **the most complete plan possible**. Compared with the first
version (earlier today):
- **Checked live.** Every game fact was re-checked against the live WIP place, not yesterday's copy: 25 files,
  byte-identical.
- **Full audit of today's Loadout** (`code_map/PARITY.md`): 128 features, 78 tests, every rule and toast text. Each one
  is mapped onto the new screen, so nothing is lost.
- **The game's real data everywhere:**
  - all 50 skins with their real colours, sources and order;
  - all 21 passives with their real names and numbers;
  - the real ability lock (10 s, not the 5 s today's screen shows);
  - the game's own menu sounds.
- **Every state and input**, each with a video:
  - passives (tooltips, two at a time, the numbers they change);
  - NEW badges;
  - grid scrolling;
  - the ⓘ extra numbers;
  - edge cases;
  - console / gamepad with a focus ring and prompts;
  - a slow-motion breakdown of every goo effect;
  - a phone layout (wireframe).
- **A full build spec:** the motion spec with every timing and easing, the Roblox instance tree and asset list, the V3
  binder's contract, the tests, rollback, performance budget, risks and a QA matrix.

**Carried over from the 10-15 plan** (still required):
- the opening drops in **like a list**, showing all the information;
- **every button works**;
- Home = Primary, Secondary, Utility, Abilities, plus Currency (**left alone until you give the word**);
- Select = Stats, Search (any weapon or ability) and the List;
- Locked = Stats, Buying, Preview (test before buying);
- "if I'm missing any information, make sure it happens" (the fixes in §4).

**Status: plan, interactive preview and 9 videos. Nothing is built.** Page (private):
https://claude.ai/artifact/9o2VakSGfnnRrnpzWZ9U1i
- Figma was only read.
- The WIP place was only read (Edit mode, no changes).

**Where things are** (`reference/weapons_inkshot/`):
- `PLAN.md` (this file).
- `code_map/`:
  - `MAP.md` (items, stats, coins, buying);
  - `PARITY.md` (today's Loadout, every feature with file:line).
- `figma/`: the render, the SVG exports, `raw/`.
- `preview/`:
  - the engine `src/weapons.js` and the data `src/data.js`;
  - `make_skins.py` (skin pictures from CrateConfig);
  - `patch_max1-3.py` (today's engine changes, kept for the record);
  - `build.py` (the page).
- `videos/weapons_*.mp4` (+ posters); `tools/render_videos.sh` (headless Chrome on port 9915, then AVFoundation).

---

## 1. The frame

`1404:444` "Weapons" (Splatoon UI → InkShot, 1920 × 1080). From the bottom up:

| Part | Figma | What it shows |
|---|---|---|
| Background | `1404:445` | the game view |
| Slime Border | `1404:1317` | Backing, Slime (gradient #BE01A8 → #F00AE0, inner shadow), **11 Drips** (Fill / Shade / Swirl / Shine each), Droplets, Shade, Swirls, Shine |
| Coins / Gems | `1407:1424` / `1407:1417` | holder, icon, "999,999", the + buttons |
| Title | `1404:646` | "Weapons", gold gradient #ffe14a → #f5a300, brown outline |
| Close | `1404:660` | red ✕, 161 × 53 |
| Filters | `1404:663` | RARITY: LOWEST ▾, OWNED: ALL ▾, divider; a hidden open Owned dropdown (ALL / UNOWNED / OWNED) |
| Kart Cards | `1404:677` | 175 × 175 cards in five looks (grey, green, blue selected with a white frame, pink, gold); locked = 50 % dark + padlock + price; "1 Lvl" badges |
| Kart Details | `1404:749` | name (54 px), type tag + rarity tag, 4 stat rows (icon, label, 5 segments, number) |
| Kart Level | `1404:797` | "Level 1", "0 / 150 XP", a yellow bar |
| Locked Kart (Buy) | `1404:814` (hidden) | "Buy With Coins 30,000" gold, "Buy With Gems 1,500" purple |
| Description / Render | `1404:825` / `1404:829` | a paragraph with an info icon; the big weapon picture (400 × 424) |

It's a kart shop reskinned; the kart stats, "$" prices, 999,999 counters and XP are leftovers. All of them get real
data (§4).

<!--fig:compare-->

## 2. What's checked, and how

- **Live code.** On 2026-10-28, 25 scripts were checksummed in the live WIP place (Edit mode). All matched yesterday's
  dump byte for byte:
  - the Weapons dispatcher, `WeaponsScreenV2`, `LoadoutModel`, `LoadoutStage`, `LoadoutRules`, `ShopModel`,
    `Showroom`, `WeaponsModel`, `WeaponPreview`, `WeaponStats`, `LobbyFlow`, `InputRouting`, `Catalog`, `MenuSounds`;
  - `ItemCatalog`, `ItemRarity`, `PassiveConfig`, `WeaponConfig`, `SubWeaponConfig`, `SpecialConfig`, `CrateConfig`,
    `BundleCatalog`, `AudioConfig`, `SkinLook`;
  - the LobbyController.
  - `UI.WeaponsScreen` is the 10-15 InkShot Loadout (Version `LoadoutV2`).
- **Today's Loadout, fully audited** (`code_map/PARITY.md`): the binder API, actions, ctx, 128 user-facing features,
  every toast text, input, motion, edge cases, 78 tests and 25 surprises. §3 maps each onto this design.
- **Real data in the preview:**
  - items, prices, rarity, classes, stats and descriptions;
  - 50 skins (`CrateConfig` + the TEST BUNDLE) with each skin's Ivory / Dark colours, material and source;
  - 21 passives (`PassiveConfig`) with names, texts and the numbers they change;
  - ability locks (`SpecialConfig.Lock`: 5 s after a spawn, **10 s after a use**);
  - menu sounds (`AudioConfig` cues).
  - Kill counts, coins (2,600) and owned items are made-up examples.

## 3. Today's Loadout → the new screen (parity)

Every row of `PARITY.md` §3 is covered. The groups:

| Today (InkShot Loadout V2) | In the new screen |
|---|---|
| Home page: 3 slot cards (equipped item + skin), 3 ability tiles, hover preview | **Tabs** PRIMARY / SECONDARY / UTILITY / ABILITIES, each showing its equipped item's picture in its skin; the screen opens on PRIMARY with the equipped item selected |
| Select page: a row of 115 px tiles, owned first, scrolls past 8 | **The card grid**: 175 px cards, 4 across, scrolls with a goo bounce (C20); sort by the RARITY filter, OWNED filter |
| The weapon card: picture flip, 6 rows (DPS, DAMAGE, HEADSHOT, FIRE RATE, RANGE, FIRE MODE; grenade and ability rows) with ▲ / ▼ and count-ups | **4 stat bars + numbers** (DAMAGE, FIRE RATE, RANGE, MOBILITY; grenade and ability sets), ▲ / ▼ against the equipped item, count-ups; DPS, HEADSHOT, FIRE MODE, MAG, RELOAD move to the **ⓘ extra numbers** (C18) |
| Numbers include equipped passives | Same, and the changed numbers turn **green** (C6) |
| Kills pill "1,243" | The **Level panel**: "38 / 50 KILLS", Level 1 / 2 / 3 / MAX (C7) |
| The big 3D gun (LoadoutStage): side fit, sway, bob, roll, drag to spin, padlock drop, unlock burst | Kept: the same stage in the frame's render box, tilted like your render (D9) |
| Buttons: EQUIP / EQUIPPED, SKINS, PREVIEW, price → SURE? (3 s) → BUYING... (8 s), Need shake | The same buttons and rules in the frame's Buy row (C3) |
| Skins mode: Default, owned rarest first, locked rarest first; IN CRATES / IN BUNDLE / LOCKED; skin equip puts the gun in too; per-slot skins | Same rules; SKINS flips the cards (C14) |
| Search: across every slot, ranked; slot chips; "<n> found"; 'Nothing matches "…"'; "/" focuses it | Same, in the filter row (C2) |
| Passives: I / II / III badges, 10 / 50 / 150 kills, two at a time, three toasts | Badges with real icons, a tooltip, a gold pour (C8) |
| PREVIEW: try-out room, returns exactly as it was | Same, with an ink-splat wipe (M12), and it now wears the slot's skin (C22) |
| Coin / gem counters, + "coming soon" | Same; gems show 0 (C11) |
| Toasts: exact texts, colours, 4 visible, 2.9 s | Same texts (§5 lists them), as ink pills (M14) |
| BACK button, Backspace / B, Q / E · LB / RB, ← / →, Enter | ✕, Backspace / B (in steps), Q / E · LB / RB, ← → ↑ ↓, Enter, "/" (C16) |
| Version line | Dropped (D16) |
| Wired, never used: MarkSeen (NEW badges), SelectLoadout | MarkSeen now used: NEW badges, which also clear the lobby's red "!" for new skins and passives (C19); loadouts still switch in the Equip frame (D32) |

## 4. Fixes and additions (all drawn in your frame's style)

| # | What | Why |
|---|---|---|
| C1 | **Category tabs** at y 166 (black boxes like the filters, 172 × 44). The open tab gets a white pill that gloops between tabs. Each tab shows its equipped item's picture in its skin, plus a pink dot when something inside is NEW. | The frame can't pick a slot. Today's Home had the slot cards. |
| C2 | **Search** in the filter row (524–790): every weapon and ability; another slot's hit carries a chip; "<n> found"; 'Nothing matches "<query>"'; "/" focuses it. | Your Select page; today's search rules. |
| C3 | **Button row** where the hidden Buy row sits (y 823, 266 × 49, the frame's gradients + texture). The states are in the table below. | Equip, Skins and Preview were missing; there are no gems. |
| C4 | **Card states**: selected (white frame), equipped (green tick), locked (dark + padlock + coin price), owned (level badge "2 Lvl"), SOON, search hit (slot chip), NEW (pink dot). | Every state needs a look. |
| C5 | **Coin prices** with the coin icon: 1,500 / 2,000 / 3,000 / 3,500. | Coins are the currency. |
| C6 | **Stats**: 4 bars (segments = ceil(5 × value ÷ the arsenal's best)) and the real number. Guns: DAMAGE, FIRE RATE, RANGE, MOBILITY. Grenade: DAMAGE, BLAST RADIUS, INK COST, THROW SPEED. Abilities: DAMAGE, AREA, DURATION, LOCK AFTER USE. ▲ / ▼ use today's rules (LoadoutModel). Numbers an equipped passive changes turn green (e.g. Long Flight: RPG RANGE 118). | The kart stats mean nothing here. |
| C7 | **Level = weapon mastery from kills**: Level 1, 2 at 10 kills, 3 at 50, MAX at 150 (the passive unlocks). "38 / 50 KILLS", the card badge "2 Lvl"; a locked weapon says "BUY TO START". | There's no per-weapon XP; kills per weapon exist. |
| C8 | **Passives**: three badges next to the Level panel. Locked: grey with a padlock. Unlocked: gold ring and the passive's icon. On: gold fill and a tick. A note "PASSIVES 1/2 ON · NEXT: II AT 50 KILLS". Hover or pad focus opens a **tooltip** (name, tier, what it does, the real numbers, its state). Click toggles, two at a time, with today's toasts. | Passives are live; the frame has no spot; today's badges say only "I / II / III". |
| C9 | **Tags**: the item's own rarity in the frame's colours (SOON = grey) and its class; "<class> skin" in skins mode. | Real data. |
| C10 | **Descriptions** from the game (`Catalog.lua`); the grenade's text says 70 ink, the config says 50 (fix the text). | Replaces the kart paragraph. |
| C11 | **Gems**: the counter shows 0; its + says "Gems - coming soon". | Gems don't exist; currency waits for you. |
| C12 | **Card colours** by rarity: your five cards (grey Common, green Uncommon, blue Rare, pink Epic, gold Legendary; the game already holds these looks). | Your art. |
| C13 | **Abilities tab**: Tidal Slam, Ink Tempest (always owned) and two SOON cards (COMING SOON → "More abilities are on the way"). LOCK AFTER USE reads **10 s** (today shows the 5 s spawn lock). | As today, with the right number. |
| C14 | **Skins**: SKINS flips the cards to that gun's skins (AK 14, Pistol 11, Shotgun 9, Sniper 9, Burst 8, RPG 5; the grenade has none, so no SKINS button). Order: Default, owned rarest first, locked rarest first. Locked cards name their source (STREET PAINT, NEON ARCADE, COSMIC VAULT, KOI CRATE, BUNDLE). IN CRATES → "Drops from the <Crate>"; IN BUNDLE opens the bundle card. A skin's EQUIP puts the gun and the skin into the slot. | Today's skins rules. |
| C15 | **Real art**: the game's 3D guns in their skins (the preview recolours renders with each skin's real Ivory / Dark colours and material). | Placeholders. |
| C16 | **Keys and pads**: Backspace / B back in steps; Q / E or LB / RB tabs; ← → ↑ ↓ cards; Enter = the first button; "/" search. On a console, a **focus ring** with A / B / X (EQUIP) / Y (PREVIEW) and a prompt bar (§9). | Every button works with every input. |
| C17 | **Phones**: a phone layout (§8, D14). | 175 px cards become 63 pt on a phone. |
| C18 | **ⓘ extra numbers**: the info icon flips the description to "MAG 30 · RELOAD 1.6 s · FULL AUTO · HEAD 60 · DPS 340 · DIFFICULTY ●○○○○" (abilities: keys and locks). Passive changes are green. | Keeps today's DPS / HEADSHOT / FIRE MODE rows, and the frame's icon gets a job. |
| C19 | **NEW badges**: a pink NEW tag on a new skin or a newly unlocked passive; pink dots on its card, tab and SKINS button; gone once looked at. Calls the existing `MarkSeen`, which also clears the lobby button's red "!" for new skins and passives (the "!" for an affordable gun stays). | The action is wired today but never called. |
| C20 | **Grid scrolling** with a goo scrollbar and an end bounce; keys / pad keep the selection in view. | 14 AK skins don't fit in 3.9 rows. |
| C21 | **Sounds**: only the game's existing AudioConfig cues (§7). | Feedback without new uploads. |
| C22 | **Fixes of today's quirks** (`PARITY.md` §8): see the list below. | Found in the audit. |

The fixes in C22:
- IN BUNDLE opens the skin's own bundle (its BundleId), not the first bundle for the gun.
- PREVIEW wears the slot's skin.
- Stale toasts are dropped when the screen opens.
- The lock text reads 10 s.
- The "two passives" and "10 kills" texts read PassiveConfig.
- Gamepad selection follows page changes.

The button row (C3), per state:

| State | Buttons |
|---|---|
| Owned, equipped | EQUIPPED (grey, off) · SKINS (blue, guns with skins) · PREVIEW (purple) |
| Owned | EQUIP (green) · SKINS · PREVIEW |
| Locked | 🪙 price (gold) → SURE? (3 s) → BUYING... (off, up to 8 s) · PREVIEW |
| Short of coins | the price stays; a press shakes it, blinks the counter red, toasts "Not enough coins · you need <n> more", sends nothing |
| SOON | COMING SOON (grey; a press says "More abilities are on the way") |
| Skins, owned | EQUIP / EQUIPPED · WEAPONS |
| Skins, locked | IN CRATES / IN BUNDLE (grey) · WEAPONS |

## 5. Every button and what it does

| Press | What happens | Game code |
|---|---|---|
| a card | selects it: the white frame gloops over, the details swap | binder |
| a tab, Q / E, LB / RB | that slot's cards; selects its equipped item | binder (`CycleTab`) |
| RARITY ▾ / OWNED ▾ | opens LOWEST / HIGHEST, or ALL / UNOWNED / OWNED; the cards re-sort or filter | binder (`ItemRarity.rank`) |
| search, "/" | type to search every weapon and ability; a pick from another slot moves to it | `LoadoutModel` search |
| EQUIP | equips into the slot (abilities → Ability 1); "Equipped to PRIMARY" … "Equipped to ABILITY 1 (your Special)" | `actions.Equip(id, skin)` |
| SKINS / WEAPONS | flips the cards | binder |
| 🪙 price | SURE? → BUYING... → "<Item> unlocked! Get 10 kills with it for its first passive"; refusals use the server's reason | `actions.Buy` → `ShopModel` → `RequestPurchaseItem` |
| IN CRATES | "Drops from the <Crate>" | binder |
| IN BUNDLE | opens that skin's bundle card, else "No bundle with this skin is on sale right now" | `actions.Bundle` |
| PREVIEW | the try-out room (test fire, views, buy there) | `actions.Preview(id, skin)` |
| a passive badge | on / off ("Quick Mag on: Reload 1.6 s → 1.36 s"); a locked one: "<Passive> unlocks at <n> kills with this gun"; a third: "Two passives at a time: turn one off first" | `actions.SetPassives` |
| ⓘ | flips the description to the extra numbers and back | binder |
| coin + / gem + | "Buying coins - coming soon" / "Gems - coming soon" (on hold until you say) | `actions.Soon` |
| ✕ · Backspace, B | ✕ closes the screen; Backspace / B go back one step: dropdown → ⓘ → search → skins → close | `actions.Back` · `HandleBack` |
| Enter | the first button | binder |

Toast texts that can show are today's (PARITY.md §3.15). In addition there are the server reasons ("You already own it",
"The price changed - try again", "Purchase failed - no answer"), the save notices ("Loadout not saved (…)", "Passive not
saved (…)") and "Your profile is still loading".

## 6. Motion, tweens and goo (every number is in `preview/src/weapons.js`)

The opening runs about 1.95 s. t = 0 is the click on WEAPONS.

| # | Element | Motion | Start (s) | Length · easing |
|---|---|---|---|---|
| M1 | Background | fades in, zooms 1.06 → 1 | 0 | 0.25 fade · 0.5 outCubic |
| M1 | Slime ring | squeezes in from ×1.32, then wobbles (1.8 % at 2.4 Hz) | 0 | 0.36 outCubic · wobble 0.7 |
| M1 | 11 drips | grow down one by one | 0.28 + 0.045 per drip | 0.42 outBack 2.6 |
| M1 | Droplets, shade, swirls, shine | fade in with the ring | 0.42 | 0.30 |
| M2 | Title | drops 120 px, untilts 6° | 0.30 | 0.42 outBack 2 |
| M2 | ✕ | pops | 0.50 | 0.42 outBack 2 |
| M2 | Coins / gems | slide in 300 px; coins count up | 0.38 / 0.44 · count 0.5 | 0.36 outCubic · 0.8 |
| M2 | Tabs | drop 40 px one by one | 0.55 + 0.05 per tab | 0.34 outBack 2.2 |
| M2 | Filters, search | unfold | 0.70 / 0.76 / 0.82 | 0.32 outBack 2 |
| M2 | Divider | draws left to right | 0.85 | 0.40 outCubic |
| M2 | Cards | fall 70 px one by one, squash on landing (×1.12 wide, ×0.86 tall) | 0.85 + 0.07 per card | 0.30 outCubic + 0.28 squash |
| M2 | Name · tags | drop 50 px · slide 80 px | 0.95 · 1.02 | 0.36 outBack 1.8 |
| M2 | Stat rows | drop 30 px like a list; segments fill one by one (pop ×1.8) | rows 1.08 + 0.07 · segments 1.25 + 0.1 per row, 0.06 apart | 0.30 outBack 2 · 0.16 pop |
| M2 | Level panel · bar | drops 40 px · fills | 1.05 · 1.30 | 0.34 outBack 1.8 · 0.6 outCubic |
| M2 | Big gun | swings in from +200 px, −30°, ×0.6, over an ink splat | 1.00 | 0.50 outBack 1.6 · splat 0.30 outBack 2.2 |
| M2 | Passive badges | pop one by one | 1.40 + 0.06 per badge | 0.30 outBack 2.4 |
| M2 | Description · ⓘ | unrolls left to right · fades | 1.35 · 1.45 | 0.40 outCubic · 0.20 |
| M2 | Buttons | pop one by one | 1.45 + 0.06 per button | 0.30 outBack 2.2 |

The moments after the opening:

| # | Moment | What moves (timings) |
|---|---|---|
| M3 | **Idle** | Each drip stretches ×1.36 over 1.5 s, lets a drop fall (2,200 px/s², stretching up to ×1.5), then springs back (outElastic 0.55 s). Each drip repeats every 4.6–7.1 s. Glints twinkle every 6.5 s. The gun bobs 7 px over 3.7 s and sways 2.2° over 7 s; the splat under it breathes 2 %. |
| M4 | **Select a card** | The white frame gloops over (0.30 s outBack 1.4), stretching up to 35 % along the move. A rarity ink ring splats out (0.55 s). The name goes up and out (0.1 s), the new one drops in (0.32 s outBack 2), the tags slide (0.26 s), and the bars re-count (0.3 s, rows 0.04 s apart) with ▲ / ▼. The old gun flips out (0.2 s) and the new one swings in (0.42 s outBack 1.7). The description cross-fades with a pink sweep (0.45 s). |
| M5 | **Tabs** | The pill's front edge leads (0.24 s outBack 1.6) and the back follows (0.3 s, 0.07 s later), squishing to 82 % tall. The labels darken as it passes. Old cards melt into puddles (0.26 s, 0.025 s apart); new ones fall in (0.18 + 0.055 s each). |
| M6 | **Dropdown** | Pours open (scaleY 0.3 s outBack 1.6), options pop (0.06 + 0.04 s each); a drip stretches ×1.4 below it (0.35 s) and pulls back (0.5 s); closes in 0.18 s. |
| M7 | **Filter / search** | Cards that stay slide over (0.32 s outCubic); cards that go melt flat (0.26 s); a hit from another slot drops in with its chip. |
| M8 | **Skins** | Cards squeeze to edge-on (0.14 s) and open as skins (0.16 s outBack 2, 0.045 s apart); the gun takes the skin; a locked skin gets the padlock. |
| M9 | **Buy** | SURE? with a pulsing white ring (3 s window). BUYING... until the server answers. When it lands: 8 coins arc from the counter to the card (0.05 s apart, 0.55 s, 180 px high, spinning), and the counter counts down (0.8 s). The card's dark ink drains from the top (0.5 s), the padlock pops off and falls (0.8 s), 12 rarity ink blobs burst (0.5 s), UNLOCKED! stamps on (×1.8 → 1, 0.3 s outBack 2.5) and the buttons become EQUIP. |
| M10 | **Refused** | Short of coins: the button shakes (0.42 s, 10 px), the counter blinks red (0.9 s at 8 Hz), a red toast. A server refusal shakes the button and shows the reason; nothing else changes. |
| M11 | **Equip** | The tick splats on (×2.2 → 1, 0.3 s outBack 2.6) with an ink ring; the tab's picture pops (×1.35). |
| M12 | **Passives** | Gold pours in from the bottom (0.4 s outBack 1.6); off drains (0.3 s); the tick pops (×2 → 1); a refused badge shakes (0.4 s, 5 px); the tooltip unfolds (0.22 s outBack 1.8). |
| M13 | **NEW · dots · ⓘ · scroll** | NEW tags wobble ±8 % and spin off when seen (0.35 s). Dots pulse ±12 %. The ⓘ panel flips in 0.25 s. Scrolling eases 0.42 s (outBack 1.25) with a 26 px end bounce. |
| M14 | **PREVIEW** | A magenta splat grows over the screen (×3.2 and 30°, 0.32 s outCubic), the room appears under it, the splat clears (0.28 s). Back does the same, and the list is exactly as left. |
| M15 | **Close** | The content falls away (0.25 s, staggered), the drips pull up (0.22 s, 0.02 s apart), the ring swells 30 % and fades; gone at 0.75 s. |
| M16 | **Toasts · presses · focus** | Toasts drop in as ink pills (0.3 s outBack 2.2), stack 58 px apart and shrink away at 2.5–2.85 s. A press squashes and bounces (0.3 s); hover lifts cards 5 px ×1.04. The console focus ring moves in 0.22 s (outBack 1.6) and pulses. |

**In Roblox**, all of it is Step-driven like today's binder (one clock, poses as pure functions of time; no
TweenService):
- The timings live in one `WeaponsMotion` table and the easing functions (outBack with its own overshoot, outElastic)
  in a tested module.
- Today's rule stays: template parts never animate transparency (UiScreens restores recorded transparencies). Fades
  happen only on runtime-made parts (toasts, drops, blobs, coins), or by scaling to zero.
- Masks don't exist in Roblox:
  - the ink drain is a dark Frame shrinking inside a ClipsDescendants frame;
  - the gold pour is a gold Frame growing inside the badge's clip;
  - splats are one white splat picture tinted with `ImageColor3`.

## 7. Sounds (the game's own AudioConfig cues; no new uploads)

| Cue | Plays on |
|---|---|
| `UiOpen` / `UiClose` (Whoosh) | the screen opens / closes (today's too) |
| `UiHover` | hovering or pad-focusing a button, tab or passive (not every card) |
| `UiClick` | picking a card, a dropdown option, the search box, a + button, IN CRATES; the price's first press |
| `UiToggle` | a tab, SKINS / WEAPONS, ⓘ |
| `UiDrip` | a dropdown pours open |
| `UiConfirm` | EQUIP, a passive on, the second buy press |
| `CoinPickup` | the purchase lands (the coins fly) |
| `UiError` | not enough coins, a refusal, a locked or third passive, COMING SOON |
| `UiBack` | each Back step, a passive off |
| `UiSplatIn` / `UiSplatClear` | the PREVIEW wipe in / out |

The videos show each cue as a "♪ name" chip at the moment it plays.

## 8. Phones (D14)

On a phone the frame shrinks to 0.36: 175 px cards become 63 pt and 22 px text becomes 8 pt. A phone layout is needed
(★A). For landscape phones (a 2340 × 1080 design canvas, 130 px safe insets for the notch):

- **List view:**
  - tabs and filters at ×1.5;
  - the grid in 3 columns of 300 px cards (≈ 108 pt) that scroll;
  - on the right, a quick panel: the big gun, name, rarity, and two big buttons (EQUIP or the price, and DETAILS), each
    ≥ 98 px (≈ 35 pt).
- **Details sheet:** DETAILS (or tapping the selected card again) slides a goo sheet up over the grid. It holds the
  stats, Level and passives (tap = tooltip, tap again = toggle), SKINS, PREVIEW and the description. Drag it down or
  press ✕ to close it.
- Touch keeps today's 44 px minimum hit areas, one-finger drag to spin the gun and pinch to zoom.

The page shows two mock-ups (`preview/figs/phone_*.jpg`), laid out from the preview's own parts. They're a layout
sketch, not built UI; phone videos come once you approve the layout.

<!--fig:phone-->

## 9. Console / gamepad

| Input | Effect |
|---|---|
| D-pad / left stick | moves a goo focus ring: tabs ↔ filters ↔ cards; right of the last card → the buttons; up from the buttons → the passives |
| A | presses what's focused; on a card it jumps to its buttons |
| B | back: a dropdown, then buttons / passives → the card, then the Back order |
| LB / RB | previous / next tab |
| X / Y | EQUIP / PREVIEW from anywhere (D26) |
| right stick | spins the 3D gun (today's) |
| Start | settings (today's) |

A prompt bar along the top edge shows A Select · B Back · LB RB Tabs · X Equip · Y Preview while a pad is in use. The
dropdowns take Up / Down + A. Focus lands on the shown card when the screen opens and after PREVIEW. The live preview
page works with a real controller (browser Gamepad API).

## 10. Videos (1920 × 1080, 30 fps, captions + sound chips)

<!--fig:videos-->

| File | Length | Shows |
|---|---|---|
| `weapons_open.mp4` | 13 s | the lobby → WEAPONS → the slime pours in → the list drop → hovers → idle drips |
| `weapons_browse.mp4` | 28 s | cards (stats re-count, guns swap), ← →, the four tabs, SOON abilities, RARITY, OWNED, search "rpg" across tabs, Backspace clears |
| `weapons_buy.mp4` | 17 s | Sniper refused (needs 400 more), Burst Rifle: SURE?, bought (coins, ink drain, padlock, burst), EQUIP |
| `weapons_skins.mp4` | 17.5 s | the AK's 14 real skins, a NEW skin, equip Rice Paper, scrolling, IN CRATES (Koi Crate), IN BUNDLE, WEAPONS |
| `weapons_preview.mp4` | 15.5 s | PREVIEW wipe, test fire, back, coin + coming soon, ✕ closes |
| `weapons_passives.mp4` | 22.6 s | tooltips, a locked passive, two at a time, off / on with the gold pour, NEW dots and tag, ⓘ with a green passive number |
| `weapons_edge.mp4` | 16.5 s | an empty search, a server refusal (nothing changes), extra clicks while BUYING, SOON, Back from a dropdown |
| `weapons_gamepad.mp4` | 21 s | console: D-pad, LB / RB, A to the buttons, EQUIP, the passives by pad, SKINS, B back and close |
| `weapons_goo.mp4` | 58 s (0.4×) | every goo effect in slow motion with its timing |

## 11. Decisions (★ = my recommendation)

| # | Question | Options |
|---|---|---|
| D1 | Which screen it replaces | **★A** today's Weapons screen, same name, a V3 binder behind the dispatcher; V2 parked as the rollback · B a separate screen |
| D2 | Picking a slot | **★A** the four tabs · B a TYPE dropdown · C one long list |
| D3 | Stats | **★A** 4 bars + numbers, the other rows behind ⓘ · B bars only · C today's 6 text rows |
| D4 | Level | **★A** from kills (10 / 50 / 150) · B real per-weapon XP (new data + server work) · C no level panel |
| D5 | Gems | **★A** no Buy With Gems; the counter shows 0 + "coming soon" · B a greyed gems button |
| D6 | How much goo | **★A** everything in §6 · B the border + PREVIEW wipe only · C the border only |
| D7 | Card colours | **★A** your five cards by rarity · B one colour per tab |
| D8 | Descriptions | **★A** the game's texts · B new texts from you |
| D9 | The big gun | **★A** the real 3D model in the render box, tilted like your render, drag to spin · B flat pictures |
| D10 | Leaving | **★A** ✕ closes; Backspace / B go back in steps (Esc is Roblox's menu) · B a BACK button that steps back like today's |
| D11 | Buy confirm | **★A** two presses (SURE?) as today · B one press |
| D12 | PREVIEW | **★A** today's try-out room · B a turntable in the screen |
| D13 | Skins | **★A** SKINS flips the cards · B a fifth tab |
| D14 | Phones | **★A** a phone layout (§8) · B shrink the whole frame |
| D15 | The SPAWN splat wipe on open | **★A** none here: the slime pour is the entrance · B the wipe, then the pour |
| D16 | The version line | **★A** drop it · B keep it small under the description |
| D17 | Open state | **★A** PRIMARY, the equipped item, LOWEST, ALL; back from PREVIEW keeps everything |
| D18 | Abilities' Level panel | **★A** none (kills aren't counted per ability) · B count ability kills (server work) |
| D19 | Sounds | **★A** the existing cues (§7) · B new slime sounds (uploads) · C silent |
| D20 | Skins order | **★A** today's: Default, owned rarest first, locked rarest first · B catalog order · C the RARITY filter sorts skins too |
| D21 | NEW badges | **★A** NEW tags + pink dots, cleared on sight through MarkSeen · B none |
| D22 | A third passive | **★A** today's refusal ("turn one off first") · B it replaces the oldest |
| D23 | The ⓘ icon | **★A** flips to the extra numbers · B a separate stats popup · C decoration |
| D24 | More cards than fit | **★A** scroll with a goo bounce · B pages |
| D25 | Console | **★A** a focus ring over everything + prompt bar · B Roblox selection on the cards only (today) |
| D26 | X / Y shortcuts | **★A** X = EQUIP, Y = PREVIEW · B none |
| D27 | Card pictures | **★A** the gun in the slot's skin · B always the default look |
| D28 | IN BUNDLE | **★A** opens the skin's own bundle card (fix) · B today's first-bundle-for-the-gun |
| D29 | Server refusal | **★A** red toast with the reason, nothing changes · B a popup |
| D30 | Hover sounds | **★A** buttons, tabs, passives · B every card too · C none |
| D31 | Passive tooltip on touch | **★A** first tap shows it, second tap toggles · B long-press shows it |
| D32 | Switching loadouts here | **★A** no (the Equip frame's QUICK LOADOUTS does it) · B four loadout pips in the header |
| D33 | Badge colours | **★A** gold (your frame's level-bar yellow) · B today's green |

## 12. Build plan (once you say "go")

1. **Figma Build copy.** Copy `1404:444` to "Weapons · Build" and draw in it the tabs, search, button states, card
   states, NEW tag / dot, passive badges and tooltip, the ⓘ panel and the prompt bar. Your frame stays untouched.
2. **Import** (figma-roblox-ui-import) into `StarterGui.UI.Drafts.WeaponsScreen_Import`:
   - every part separate, AnchorPoint 0.5, 0.5, scaled for phone, tablet, console and PC, checked at 11 sizes;
   - about 55 pictures: the slime backing, body, 11 drips, droplets, shade, swirls, shine, 5 card faces + the frame,
     the padlock, title, ✕, coin, gem, the two +, the button texture, ⓘ, 10 stat icons, 10 passive icons, the white
     splat, chevron, magnifier.
3. **Runtime template** `UI.WeaponsScreen`, Version `WeaponsV3`:
   - `Board` → `Slime` (`Ring`, `Drips/Drip1-11` holders with the top as pivot, `Deco`), `Header`, `Tabs` (`Tab1-4`,
     `Pill`), `Filters` (`RarityBtn`, `OwnedBtn`, `Search` with a TextBox, `Divider`), `Grid` (clipped, `Cards`,
     `SelFrame`, `Empty`, `Scrollbar`);
   - `Details`: `Name`, `Tags`, `Stats/Row1-4`, `Level`, `Passives/P1-3`, `Tooltip`, `Render` (the LoadoutStage
     frame), `Description` (`Text`, `More`), `InfoBtn`, `Buttons/Btn1-3`;
   - `Dropdowns`, `Fx`, `Toasts`, `FocusRing`, `PadBar`, `Wipe`;
   - `Templates`: `Card`, `Toast`, `Drop`, `Blob`, `Coin`.
   - Rules: everything hidden or disabled as today's spec requires, no runtime-marked parts.
4. **V3 binder** `WeaponsScreenV3` with V2's whole API:
   - `new`, `Refresh`, `SetCurrency`, `PlayIntro`, `Step`, `CycleTab`, `HandleBack → boolean`, `GetDefault`,
     `GetSelection`, `Notice`, `SetInkColor`, `SetCategory`, `Select`, `Inspect`, `Destroy`, `.Preview`, `_press`,
     `_pick`;
   - `Notice`, `GetDefault` and `GetSelection` never throw (the controller calls them directly).
   - Model additions in `LoadoutModel`: bar segments, the level from kills, the passive note, skins order and labels,
     the ⓘ line, green passive values.
   - `LoadoutStage` gets the tilted pose in the render box.
   - The dispatcher picks V3 by Version.
5. **Specs** (`Tests/Lobby/WeaponsScreenV3`, `LoadoutModel` additions):
   - the template contract;
   - every button per state; tabs, filters, search;
   - the buy flow (arm, buy, refusal, need, double press);
   - equip (item, skin + gun, ability); skins order and sources; passive rules;
   - MarkSeen keys; ⓘ; the Back order; pad navigation (every move);
   - deterministic Step (poses at set times);
   - "no dead buttons".
6. **Swap + playtest:** V2 parked as `Drafts.WeaponsScreen_V2`, and `rollback.lua` restores it.
   - Lobby playtest: open, tabs, filters, search, buy (admin coins), equip, skins, PREVIEW, passives, ⓘ, close.
   - Studio's gamepad emulator; the device emulator (iPhone 14 landscape).
   - The full suite.
7. **Records:** CHANGES.md, memory.

Steps 4–5 split into parallel sessions with their own files, as the 10-15 build did: model + specs, stage pose, binder.

**Performance budget:**
- About 350 GuiObjects. Per-frame writes only where something moves (dirty checks).
- 11 drips, 6 glints and up to 11 falling drops idle.
- ViewportFrames: 1 big gun. Card pictures come from LoadoutStage's cached pictures, not one live viewport per card
  (D27).

**Risks:**
- Card pictures for 14 skins.
- Text outlines need UIStroke plus a shadow label.
- Fades only on runtime parts (UiScreens).
- The slime border is a fixed 16:9 picture (ultrawide shows background at the sides).
- The phone layout is a second layout pass.
- The 3D gun frame eats clicks, so nothing pressable may sit under it.

## 13. QA checklist

- **Sizes:** 11 screens from iPhone SE to 4K, no overlaps, nothing off screen, anchors 0.5.
- **Inputs:** mouse + keys, touch (44 px targets), gamepad (every focus move, prompt bar), Studio's emulators.
- **States:**
  - every tab and every card state;
  - buy: arm, buy, refusal, need, double press, close mid-purchase;
  - skins: owned, locked crate, bundle, the Default skin;
  - passives: locked, on, off, third;
  - NEW seen → the lobby "!" for new skins / passives clears;
  - ⓘ, empty search, PREVIEW return, re-open.
- **Server:** a profile still loading, refused saves, no answer (8 s).
- **Motion:** the opening settles by 2 s; no frame leaves a part half-faded; idle stays smooth.
