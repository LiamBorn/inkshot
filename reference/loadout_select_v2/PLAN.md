# LoadoutSelect v2: the look and the motion of your clip (plan, 2026-10-27)

**Request (user, 2026-10-27, with the RIVALS recording `Screen Recording 2026-10-17 at 12.45.43 AM.mov`):** "Change the
animation for the Loadout Select (See Video) also change the overall design of the select to match how the video looks,
make sure to add the design within Figma". Then: "Dont import it into Studio yet, just show me what it'll look like in a
plan first".

**Status: BUILT + LIVE in WIP (2026-10-27)**: the user said "go with the recommendations and make it live" (import from Figma first, scaled for mobile, console and PC). Record: `build/CHANGES.md` (import: `../loadout_select_v2_figma_export/README.md`). Plan page with the videos: https://claude.ai/artifact/4SkVfz66Mjb4BiR1WFiriZ (built by
`page/build.py`). The new design is in Figma (Splatoon UI › InkShot, section **"LoadoutSelectNew · plan
2026-10-27"**, 1319:2). Since the build it is the live `StarterGui.UI.EquipScreen`; the 2026-10-17 LoadoutSelect
(`reference/loadout_select/`) is parked as `Drafts.EquipScreen_V3` (rollback: `build/rollback.lua`). Your own LoadoutSelect group (1014:147) was left as it is. The weapon cards you placed in the
join frame are used as you placed them.

**Change 2026-10-27 (you, with a screenshot of your weapon cards placed under the list):** "Where the players can select
what weapons & abilities that want to use change it to show these weapons for players to select from (Its within
figma)". The list is now **your weapon cards**: the five you placed (Golden ×2, Pump Shotgun, Firework, Funny Guy) are
the join frame's list. The other lists use the same card style. Card colour = rarity, and the card you're on wears your
white "Selected" frame. The dark clip tiles and their gradient names are gone. Gun pictures now turn up-right like your
card art. The videos were re-recorded.

## 1. Summary

- **The look becomes the clip's.**
  - A dark "Map: …" bar that fades out at both ends.
  - One row of **4 dark slots** (Primary, Secondary, Utility, Ability) with a thick white stroke on the slot being
    picked.
  - Under it, one row of **your weapon cards** (changed 2026-10-27). The card colour is the rarity (grey Common, green
    Uncommon, blue Rare, pink Epic, gold Legendary), the picture spills over the top, and the name sits in the card's
    band. The card you're on wears your white Selected frame.
  - Builder Sans text, the clip's font.
- **The motion becomes the clip's.**
  - The world blurs, and the whole screen appears at once.
  - The stroke pops onto its slot, and pictures pop in.
  - A hovered card grows x1.1 and puts on the Selected frame; a pressed one shrinks to x0.9.
  - A pick swaps at once: the slot holds the item, the stroke pops onto the next slot, and the list is the next
    slot's.
  - After the last pick the screen is gone 0.3 s later.
  - No slime effects (the clip has none).
- **Your earlier picks stay:**
  - empty slots at join / prematch (10-23);
  - only the lobby's SPAWN deploys (10-18);
  - no Random tile (10-17);
  - every item shows its rarity (your ask 5 on 10-17), now as the card's colour;
  - the same screen after every death;
  - picks saved as you make them;
  - number keys pick cards.
- **Gone, to match the clip:**
  - the "Weapons" / "Abilities" heading and the two-row layout;
  - the SOON Ability 2-3 slots;
  - the key badges on slots and tiles;
  - the hint line and the Back pill (they overlapped your lobby bar);
  - the pass tags;
  - the slime moments.
- **Videos (§11):**
  - `ls2_compare.mp4`: your clip and the new screen side by side, on the same clock, half speed;
  - `ls2_join.mp4`: join, with captions;
  - `ls2_respawn.mp4`: after a death, over your DeathScreenFinal card;
  - `ls2_motion.mp4`: the join at half speed.

## 2. The clip, measured

The clip is 6.47 s at 2940×1652. Sizes below are scaled to a 1920×1080 screen (×0.653).

| Part | Clip | New screen |
|---|---|---|
| Header | dark bar ~550 px wide, faded both ends; "Map: Playground" white bold | 620×54 bar, black 0 → 62 % → 0; "Map: Tidewater Plaza", Builder Sans ExtraBold 32 |
| Slots | 4 dark rounded squares, ~106 px, 120 apart, row centred | 4 × 106 px, 120 apart, x 727-1193, y 265 |
| Stroke | white ring, ~116 px outside, ~12 px thick, round corners | 118 px, 12 px white inside, radius 20 |
| List items | dark tiles, ~137 px, 178 apart | **your weapon cards** (2026-10-27): 125×125, 10 apart, row centred; card colour = rarity (§6) |
| Pictures | bigger than the tile, tilted, barrel up-left | your card art as you drew it, spilling over the top; the game's guns turned 25° (barrel up-right like your art) |
| Names | white bold ~28 px on the tile's bottom edge | your cards' titles: Fredoka Bold 12, white with a rarity-coloured outline, in the card's band |
| Position | upper middle: header ~19 % down, tiles ~44 % | header y 175, slots y 265, cards y 413-538 (the card body from 422; the art pokes above it) |

## 3. The new design in Figma

Section **"LoadoutSelectNew · plan 2026-10-27"** (1319:2), at the right end of the InkShot page.

| Frame | What it shows |
|---|---|
| `LoadoutSelectNew` (1319:24) | Join: every slot empty, the stroke on Primary; the list is your five cards as you placed them (Pump Shotgun selected) |
| `LoadoutSelectNew · Picking` (1319:102) | Pump Shotgun in, the Pistol filled itself, the stroke on Utility: Grenade (Common) and RPG (Legendary, selected) cards; the "Pick your utility first" toast |
| `LoadoutSelectNew · After a death` (1319:157) | Your loadout in all four slots; the Pump Shotgun card selected (the one you have); Funny Guy locked with its price (3,500) |
| `Components` | `LoadoutSelectNew/Slot` (change it and every slot follows). The list uses your own card groups |

**Parts (the names the importer will keep):**
- `Header` {`Bar`, `Label`}.
- `Slots` {`Slot1`-`Slot4`}, each {`Base`, `Render` (gun), `Icon` (ability)}.
- `Stroke`.
- `List` {your cards}. A normal card is {`Card` {`Bottom`, `Diamond Pattern`, `Lightning Band`, `Top Shine`}, `Render`,
  `Title`}. The Selected card is {`White Frame`, `Panel` {`Top Fill`, `Bottom`, `Diamond Pattern`, `Lightning Band`,
  `Top Shine`}, `Render`, `Title`}. A locked card adds {`Lock Shade`, `Padlock`, `Coin`, `Price`}.
- `Toast` {`Bar`, `Label`}.
- `Background (mock)` is only there to show the blur, and won't be imported.

**Fonts:** the header and toast use Nunito Sans ExtraBold in Figma. The importer turns it into Roblox's Builder Sans
ExtraBold, the clip's font, which the videos already use. The cards keep your Fredoka Bold titles.

## 4. The motion

| Beat | Clip | New screen | In game |
|---|---|---|---|
| Open | 0-0.45 s: the HUD hides, the world blurs | world blur 0 → 14 in 0.45 s (join / prematch); 7 after a death | EquipBlur, as today |
| Appear | 0.50 s: everything at once | header, slots and list at once (a 0.06 s fade) | parts Visible; no landing motion |
| Stroke | 0.55 s: pops onto slot 1 | x1.15 → x1 in 0.12 s | the stroke's UIScale |
| Pictures | 0.60-0.70 s: pop in as they load | x0.85 → x1 in 0.1 s, 0.02 s apart | each picture's UIScale |
| Hover | 2.60-2.85 s: the tile ~x1.1, its name too | the card x1.1 and it puts on your Selected frame, eases in ~0.1 s | the card's UIScale + the Selected layers |
| Press | 2.85-2.95 s: ~x0.9 | x0.9 while held | the same |
| Pick | 3.00 s: instant swap | the slot shows the item (x1.15 → 1), the stroke pops onto the next slot, the list swaps; a one-item slot (the Pistol) fills itself on the way | |
| Last pick | 6.0 → gone at 6.30 | the screen is gone 0.3 s after the last pick, the world clears in 0.25 s, then you deploy | |
| After a death | (not in the clip) | appears 0.55 s after the splat, locks at RespawnAt − 1.4 (8.6 s in TDM / CTF), both as today | |
| Refusals (ours) | (not in the clip) | SPAWN with an empty slot: the stroke goes to it, it shakes ±7 px for 0.32 s, and a toast says "Pick your primary first". A locked card shakes, and the toast gives its price | |

## 5. How it works

- **Join and the matchmaking prematch.**
  - The screen opens with every slot empty (your 10-23 rule).
  - Pick each slot. A slot where you own one item (today the Pistol) fills itself when the stroke passes it.
  - SPAWN (the lobby's, or F / pad X) does nothing until every slot is filled. The empty slot shakes and the toast
    says what to pick.
  - After the last pick, the screen closes and you deploy.
  - The prematch timer locks it before the match starts. Anything still empty takes your saved item.
- **After a death:**
  - The same screen appears above the death card, holding your loadout. The card you have in the edited slot wears
    the Selected frame (until you point at another card).
  - Click a slot to change it. Nothing deploys by itself.
  - It locks when the respawn wipe starts.
- **Saving:** every pick is saved into your selected loadout (as today).
- **Keys:**
  - 1-0 pick the cards of the edited slot (as today).
  - Q / E move the stroke to the previous / next slot (D13).
  - Backspace / pad B close the join screen (as today).
  - Pad: the selection starts on the first card; the selected card wears the Selected frame.
- **Locked cards** stay in the list under a 50 % shade, with a padlock and the coin price. Pressing one shakes it and
  says what it costs.

## 6. Rarity

Every item still shows its rarity (your ask 5): the card's colours come from your five cards, chosen by the item's tier
in ItemCatalog's `RARITY` table (`ItemRarity`) (D3).

| Tier | Card body (top → 60 %) | Band (bottom) | Lightning band | Title outline | Your card |
|---|---|---|---|---|---|
| Common | #FFFFFF → #D2D2D2 | #DDDDDD → #A6A6A6 → #505050 | #737373 | #565656 | Golden (grey) |
| Uncommon | #BDF6C2 → #A8EEA6 | #55ECA0 → #2EE16D → #02C914 | #02C70E | #0B7A22 | Golden (green) |
| Rare | #34D4FF → #1FB2F8 (Selected) | #2C9BF2 → #30AEFA → #2ECAFC | #38D2FF | #0B5BB4 | Pump Shotgun |
| Epic | #FFBDFC → #F8B0FC | #C159FE → #E560FF → #FE61FE | #FF5FFD | #8E1AA0 | Firework |
| Legendary | #FFDCA6 → #FFE2A0 | #FF9437 → #FFAE3B → #FFC634 | #FEC535 | #B85A08 | Funny Guy |

The diamond pattern takes the tier colour at 30-50 %. The Selected frame is white (#FFFFFF → #EEF6FF) with a slanted
panel inside.

## 7. What the new look drops (and why)

| Live screen today | v2 | Why |
|---|---|---|
| "Weapons" / "Abilities" heading, two rows of 3 slots, the category turn | one row of 4 slots, no heading | the clip |
| Ability 2-3 SOON slots | gone (D1) | the clip has 4 slots; your game has 4 real slots |
| Key badges (1, 2, 3, X on slots; 1-5 on tiles) | gone (D5) | the clip; the keys still work |
| Hint line and Back pill (join) | gone (D6) | the clip; they also overlapped your lobby bar (10-18) |
| Pass tags ("ONLY ONE OWNED") | a quick pop of the slot | the clip |
| Slime: landing splat + drips, heading melt + ink splash, gooey stroke glide | none (D4) | the clip |
| Grey tiles with gradient names under them | your weapon cards, coloured by rarity | your request, 2026-10-27 |
| Check circle on the current item | your white Selected frame (D10) | your card design |

## 8. Decisions (★ = recommended; the videos show the ★ picks)

| # | Question | ★ Recommended | Other |
|---|---|---|---|
| D1 | Ability 2-3 SOON slots | **A ★** drop them: one row of 4 like the clip | B: keep them greyed as slots 5-6 |
| D2 | Gun pictures in game | **A ★** the 3D gun renders the screen already uses, turned 25° (barrel up-right like your card art) | B: flat pictures |
| D3 | How rarity shows | **A ★** your cards' colours (grey, green, blue, pink, gold) | B: the old gradient names under the cards |
| D4 | Slime effects | **A ★** none, like the clip | B: keep the landing splat in the rarity colour |
| D5 | Key badges on slots / cards | **A ★** hidden; the keys still work | B: small numbers in the corners |
| D6 | Hint line + Back pill at join | **A ★** removed | B: keep them, moved clear of the lobby bar |
| D7 | After the last pick | **A ★** gone 0.3 s later, then deploy (the clip) | B: today's "All set" beat + 0.6 s (1.45 s) |
| D8 | One-item slots (Pistol) | **A ★** fill themselves as the stroke passes (today's rule) | B: need a click, like the clip's Fists / Grenade |
| D9 | Items you don't own | **A ★** keep them, locked with the price | B: hide them (the clip only shows owned items) |
| D10 | The item you have now (after a death) | **A ★** your white Selected frame | B: a check circle |
| D11 | Hover / press sizes | **A ★** x1.1 / x0.9 (the clip) | B: x1.06 / x0.95 |
| D12 | Phones | **A ★** the whole screen x1.25 when the screen is under 500 px tall | B: as on PC |
| D13 | Q / E with one row | **A ★** move the stroke to the previous / next slot | B: unbound |
| D14 | How it goes live | **A ★** a new template beside today's; switching back is a template swap | B: change today's screen in place |
| D15 | Which card wears the Selected frame | **A ★** the card you're on (mouse or pad); when you're on none, the item you have | B: only the item you have |

## 9. Build steps (only when you say "build it")

1. **Import** the Figma frame `LoadoutSelectNew` (1319:24) into `StarterGui.UI.Drafts` (skip `Background (mock)`). Check
   it at 11 screen sizes.
2. **Template:**
   - `Slots.Slot1-4`, `Stroke`, `List` + `Templates.Card` (your normal card with the Selected frame and panel as
     extra layers), and `Toast`;
   - UIScales for the pops (stroke, pictures, cards);
   - `Version = "LoadoutSelectNew"`.
3. **Binder `EquipViewV4`:**
   - the same calls as today's V3 (Open, Refresh, Went, Picked, Incomplete, Refused, Close, Step, Inspect);
   - the clip motion above;
   - 3D gun renders turned up-right;
   - each card coloured by its tier from your palettes (§6) via ItemRarity.
4. **Controller:**
   - the dispatcher picks V4 for the new Version;
   - today's V3 rules also apply to V4 (empty join slots, auto-save, SPAWN refusal);
   - Q / E step slots (D13).
   No server change.
5. **Specs:** a new `EquipViewV4.spec`; today's V3 spec moves to the parked template. Then the Equip / UIKit / Lobby
   filters and the full suite.
6. **Swap:** today's screen is parked as `Drafts.EquipScreen_V3`. `rollback.lua` puts it back.
7. **On-screen playtests** (Studio in front):
   - join (preview);
   - a matchmaking prematch;
   - a death with a change;
   - SPAWN too early;
   - a locked card;
   - a phone size.

## 10. Risks and open questions

- **Gun renders in game.** In game the guns are 3D renders, so each gun's camera has to show it at the same up-right
  tilt as your art. Checking every gun's framing is part of step 3.
- **Prematch time.** In the Studio matchmaking trip the prematch screen was open about 1 s before the match started
  (10-23). With empty slots, players may not get to pick. You chose not to change this on 10-23; it's still open.
- **The weapons on your cards.** Your cards show Golden, Pump Shotgun, Firework and Funny Guy. The game's weapons today
  are AK, Burst Rifle, Shotgun, Sniper, Pistol, Grenade and RPG. Building this screen gives every owned weapon a card in
  your style. Making these four real weapons (models, stats, prices) is separate work.
- **Small screens:** the lobby HUD stays visible under the compact screen; overlaps get checked at the import's 11
  sizes.

## 11. Videos

| File | What it shows |
|---|---|
| `ls2_compare.mp4` (12.9 s) | Your clip (left) and the new screen (right) on the same clock, half speed, with the beat named under them |
| `ls2_join.mp4` (10.6 s) | Join: empty slots; your cards; SPAWN too early; the locked Funny Guy; Pump Shotgun (the Pistol fills itself); RPG; key 2 picks Ink Tempest; gone 0.3 s later |
| `ls2_respawn.mp4` (10.4 s) | After a death, over your DeathScreenFinal: your loadout in the slots, the Pump Shotgun card selected, click Utility, pick the Grenade card, the lock at 8.6 s |
| `ls2_motion.mp4` (21.2 s) | The join at half speed, no captions, to see each pop |

**How they were made:**
- The preview is `preview/src/ls2.js` (a stepped clock, no randomness), recorded with `tools/record.mjs` (headless
  Chrome, port 9951) and encoded with `tools/mp4`.
- The compare frames come from `tools/compose_compare.py`.
- Pictures:
  - your weapon cards, rendered from the Figma section on white and on black, so their transparency is exact;
  - the game's gun renders and ability icons;
  - your DeathScreenFinal border and card (from Figma);
  - the baseplate world your Figma frames use.
