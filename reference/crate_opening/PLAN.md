# Crate opening in Roblox: look, motion and scaling plan

2026-11-11 · plan only, nothing in the game or in Studio has changed. Plan page (private, with every video):
https://claude.ai/artifact/K2HwGWFdf3q1czZTvyG27i

**★ picks applied (2026-11-11, round 2, the user: "Add all the recommended picks and then regenerate the videos in the
plan").** Every ★ in §8 (D1–D26, D28) is now the plan; D27 (Mythic) stays "not yet". What changed:
- **Figma, CrateOpeningUI `1969:38` (edited in place, layer names kept, still exactly 1920 × 1080):**
  - your frame is now the **×10 state** (D5): two new cards in Crate Rewards, `Common · Primer Grey Pistol` `1977:38`
    (S9, 560, 860, 165) and `Common · Brick Red Burst Rifle` `1977:74` (S10, 1360, 860, 165), copies of Chalk AK with
    their Render boxes re-fitted to the pistol / rifle;
  - **every card's Render shows its skin** (D6): ten pictures recoloured with each skin's look (`tools/skin_guns.py`)
    were uploaded onto the existing Render rects; the plain gun pictures are kept in `preview/art/guns`;
  - **`Dup Sticker` `1977:110`** (D17) on Brick Red's top-right corner: a dark pill, the game's coin picture
    (`Coin` `1977:111`), "+750", turned 8° clockwise;
  - **`Skip Hint` `1977:113`** (D13) at the bottom centre (875, 984, 170 × 50): [Space] Skip;
  - **`Inventory Tag (+N) · over INVENTORY at the collect` `1977:117`** (D12; deleted in round 5), hidden: the green "+9" the game places
    over the bar's INVENTORY icon.
- **Preview:** the cards show the skinned guns (switch `CO.SW.skins`, D6); the Koi Crate opens the same way with your
  chest at case size (D23); other players' view (D21: world cards over each crate, every second one higher, then a zip
  back into you, plus the Legendary feed line). Your frame vs the preview: mean difference 3.9 / 255.
- **Videos:** all nine re-rendered with the skins, plus two new ones: `koi_x5.mp4` (D23) and `watchers.mp4` (D21).
- **Kept for going back:** `videos/v1_before_picks/`, `page/stills_before_picks/`, `preview/*_v1_first_round.js`,
  `source/PLAN_v1_first_round.md`, `preview/art/figma/frame_full_v1_before_picks.png`. The Figma changes can be undone by
  deleting the five new layers and re-uploading the plain gun pictures (their hashes are in §9).

**Round 3: every card over its own crate (2026-11-11, the user: "Have the cards appear above the crate (See Image)",
with a frame of the video at 2:26: each card floating right above its open case).** This replaces round 2's slot layout
(your frame's ten spots around you, D5 / D8 as picked an hour earlier) at your request; `CardPlace = "Slots"` brings the
slots back.
- **The cards pop up over their crates and stay there** through the hold, like the video: 0.8 × the crate's width (×1 1.3,
  ×2 1.2, ×3–×6 1.15), the best item in the crate nearest your camera (the biggest card), farther cards floating higher
  so they clear the near ones (§5c). Everyone sees the same cards in the same places: other players as world cards.
- **The crates spread wider** (a 400 + 22 × count px ring at the avatar's depth, ≈ 9 studs for ×10) and below ×10 no two
  crates share a screen column, so no card hides another crate.
- **Figma CrateOpeningUI `1969:38`:** the ten cards were resized and moved over their crates (the PC ×10 hold), stacked
  far-first; a new group **`World Crates · preview only (3-D crate models in the game)` `1978:168`** holds the ten open
  crates under them (the importer skips it, like `Background`). Still exactly 1920 × 1080; the sticker, the skip chip and
  the hidden "+9" tag are unchanged. Your frame vs the preview: mean difference 8.6 / 255 (the crate drawings differ).
- **Unchanged:** the throw, the charge, the open order, every timing, the pull into INVENTORY, the coins, the "+9", the
  return to the pop-up, the Koi Crate and the other-players view.
- **Kept for going back:** `videos/v2_picks_cards_in_slots/`, `page/stills_before_above_crates/`,
  `preview/*_v2_slots.js`, `source/PLAN_v2_picks.md`, `preview/art/figma/frame_full_v2_slots.png`; your screenshot is in
  `source/user_images/`.

**Round 4: the real crate, spawned on the ground (2026-11-11, the user: "Make sure when implemented into game it shows
the actual crate the player is opening, it shoudn't be UI. Also it'll spawn the same way as it shows in the video.
(Spawning directly on the ground)").**
- **The crate is the real 3-D crate, never UI (D31).** Opening ×N of a crate spawns N copies of **that crate's own
  model** in the world: `CrateModels.build(crateId)` = `ReplicatedStorage.CrateModels.<CrateId>` when it exists (your Koi
  chest today; each crate's real model when you make it), else the game's current model for that crate type (Street
  Paint: wood planks, dark frame, a pink and a cyan spray stripe, the lime ink-drop "?"; Neon Arcade: black gloss, neon
  tubes; Cosmic Vault: deep purple, gold trims). They live in `Workspace.InkFx.Crates` on the lobby plate, so every
  player sees them; nothing about a crate is a ScreenGui, ImageLabel or ViewportFrame. They open with their own parts:
  the Lid on its hinge (the Koi chest: latch, then lid), the Seam glows the rarity.
- **They appear directly on the ground, like the video (D2).** A closer look at the video (1/60 s steps, sheets
  `source/frames/r4_*`) agrees with you: the cases appear on the ground around the player, one after another, and rock
  to rest; there's no flight (my first read, "thrown out of the player", was wrong). Now each crate appears at its spot
  on the ground 35 ms after the last, pops in (0.18 s) and rocks to rest (0.3 s), with its floor ink at once (M5).
  The whole show is 0.45 s shorter: ×10 is back on the pop-up at 10.3 s.
- **Figma:** the crates group from round 3 is gone from your UI frame (CrateOpeningUI now holds only UI: the cards at
  their over-crate spots, the skip chip, the hidden "+9"). Frame vs preview: 6.2 / 255.
- **Preview:** the crates are drawn like the game's own models (the Street Paint model's colours and badge; your Koi
  chest: black with white-and-red koi and white corner caps). In the game they're the 3-D models themselves.
- **Kept for going back:** `videos/v3_cards_over_crates_thrown/`, `page/stills_before_ground_spawn/`,
  `preview/*_v3_thrown.js`, `source/PLAN_v3_over_crates.md`, `preview/art/figma/frame_full_v3_with_crates.png`.

**Round 5: no count over INVENTORY (2026-11-11, the user: "Remove the +4 UI that shows up within the plan of how many
items get put into the Inventory").**
- **The "+N" tag is gone (D12 → none, M14 removed).** After the pull nothing counts the new items over INVENTORY. Each
  card still dives in with its ink streak, the icon still punches and splats once per card (M12), and a duplicate still
  turns into coins (M13). Switch `CrateBurst.PlusTag = true` brings rounds 1–4's green ink tag back. Your 11-05 rule (no
  badges on the lobby bar) now holds completely.
- **★ Back on the pop-up sooner (D10):** the 0.9 s wait after the last card was there so the tag could be read; it's
  0.5 s now, enough for the last splat and icon punch. ×10 is back on the pop-up at 9.94 s (was 10.34 s), ×1 at
  6.99 s. `ReopenDelay = 0.9` = rounds 1–4.
- **Figma:** the hidden `Inventory Tag (+N) · over INVENTORY at the collect` layer (`1977:117`, added in round 2) is
  deleted from CrateOpeningUI, which now holds `Background`, `Crate Rewards`, `Roblox Top Bar` and `Skip Hint` (still
  1920 × 1080). Nothing visible in the frame changed.
- **Videos:** the nine that end with the collect are re-rendered (burst_x10 and its half-speed copy, open_x1,
  collect_halfspeed, rarities, console, phone, tablet, koi_x5); scaling and watchers never showed the tag.
- **Kept for going back:** `videos/v4_ground_spawn_plus_tag/`, `page/stills_before_no_tag/`,
  `preview/*_v4_plus_tag.js`, `source/PLAN_v4_ground_spawn.md`.

**Round 6: the cards 10 % smaller (2026-11-11, the user: "Scale down the Item Frames just a little bit").**
- **Every item card is 10 % smaller:** 0.72 × its crate's width (0.8 in rounds 3–5). The boosts stay (×1 1.3, ×2 1.2,
  ×3–×6 1.15, tablet 1.15), so every count and screen shrinks by the same 10 %; names still never go under 14 pt on touch
  screens, and TV names stay 1.1 ×. Each card still sits just over its open crate, so it ends 11–14 px lower at 1080p
  (PC ×10: the front cards 176 → 159 px, the farthest 111 → 100 px). Every motion, timing and effect is unchanged.
- **Figma:** the ten cards in `Crate Rewards` `1971:314` are rescaled to 90 % (their text, strokes and shadows with them)
  and moved to the new spots; CrateOpeningUI is still 1920 × 1080. Your frame vs the preview: 5.6 / 255.
- **Videos:** all 11 re-rendered.
- **Kept for going back:** `videos/v5_no_tag/`, `page/stills_before_smaller_cards/`, `preview/*_v5_no_tag.js` and
  `record_v5_no_tag.html`, `source/PLAN_v5_no_tag.md`, `preview/art/figma/frame_full_v5_before_smaller_cards.png`.

**Round 7: every name readable (2026-11-11, the user: "Yes, fix it", to fixing the phone ×10 names).** Measuring
every screen at every count showed more than the phone: from ×7 up, the names of the cards at the back of the ring
fell behind nearer cards on every screen (PC ×10: Chalk AK's name was fully covered, Traffic Cone's three quarters).
- **★ D32, the name rule** (`CO.placeNames`; in Roblox the same check with `TextService:GetTextSize`): going from the
  nearest card to the farthest, a name sits **under its card** (the video's look) unless a nearer card or an already
  placed name would cover it; then it sits **over its card**; a sideways nudge of up to 0.3 × the card takes any last
  overlap. Names stay below Roblox's top bar and inside the screen, and avoid a duplicate's coin sticker.
- **Touch screens at ×7 and more** (names at their 14 pt floor): the skin name only ("Checker Tag", not "Checker Tag
  Sniper"); the gun is in the picture. ×1–×6 and PC / console keep the full name.
- **Result:** the worst leftover overlap on PC, console, ultrawide, tablet and phone at ×1–×10 is 0.2 % of a name
  (was up to 100 %). Typical moves: PC ×10 Traffic Cone Shotgun and Chalk AK over their cards; phone ×10 Traffic Cone,
  Chalk and Primer Grey over theirs, Checker Tag and Brick Red nudged sideways.
- **Figma:** in CrateOpeningUI the names of `Common · Traffic Cone Shotgun` (`1971:274`, 11.6 px left) and
  `Common · Chalk AK` (`1971:313`) now sit over their cards, mirrored at the same 3.5 px gap. Frame vs preview 5.7 / 255.
- **Videos:** burst_x10 (+ half speed), collect_halfspeed, phone and scaling re-rendered; the others (×1–×6) had no
  hidden names and are unchanged.
- **Kept for going back:** `videos/v6_smaller_cards/`, `page/stills_before_name_fix/`, `preview/*_v6_smaller_cards.js`
  and `record_v6_smaller_cards.html`, `source/PLAN_v6_smaller_cards.md`, `preview/art/figma/frame_full_v6_before_name_fix.png`.

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → InkShot `863:146`):
- **CrateOpeningUI** GROUP `1969:38` at (−4546, 11300), 1920 × 1080: `Background` `1969:39` (a baseplate photo, preview only),
  **Crate Rewards** `1971:314` (your eight rarity cards around the player), `Roblox Top Bar` `1969:40` (Roblox's own).
- The cards are clones of **Weapon Selectors · Rarities** `1898:162` (Common `1898:38`, Uncommon `1898:69`, Rare `1874:364`,
  Epic `1898:100`, Legendary `1898:131`). Read only; the art was exported from temporary off-canvas copies, deleted by id.

**Motion reference:** the Rivals video you sent (YouTube `eO3Wm9Ps7UE`, 60 fps), measured frame by frame in the built-in
browser without downloading it (`source/REFERENCE.md`, study sheets in `source/frames/`, kept local).

**Videos** (`videos/`, 1920 × 1080 at 30 fps, drawn from your Figma card art in Roblox's FredokaOne over today's lobby):

| Video | What it shows |
|---|---|
| `burst_x10.mp4` (13.4 s) | Inventory → Street Paint ×10 → the real crates appear on the ground around you → charge → open one by one → every card over its crate → pulled into INVENTORY (a duplicate pays coins) → back on the pop-up |
| `burst_x10_halfspeed.mp4` (26.8 s) | The same at half speed, to see every tween |
| `open_x1.mp4` (10.2 s) | ×1: one crate appears on the ground front-right of you, its card over it at 1.3 ×, into INVENTORY, back on the pop-up (x12 → x11) |
| `collect_halfspeed.mp4` (14.8 s) | Skip (Space) → every crate opens now → collect now → the pull into INVENTORY up close: streaks, the icon punch, the duplicate's coins, then back on the pop-up |
| `rarities.mp4` (11.4 s) | ×5 with one of each rarity: how the effects grow from Common to Legendary |
| `console.mp4` (12.2 s) | TV, 92 % title-safe, gamepad: A opens ×5, A skips, the HUD's TV layout, the ring back on x1 |
| `phone.mp4` (13.6 s) | Phone 19.5:9 (844 × 390 pt), touch: tap x10, "Tap to skip", cards over their crates (the world fills the wide screen, so they're already ≈ 1.2 × the UI), names ≥ 14 pt |
| `tablet.mp4` (11.6 s) | Tablet 4:3 (1024 × 768 pt), touch: ×5 |
| `scaling.mp4` (11.0 s) | The ×10 hold on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and TV |
| `koi_x5.mp4` (12.6 s) | **New (D23):** the Koi Crate pop-up → ×5 → your black Koi chests appear on the ground around you → Koi Garden skins (Koi Pond last) → Bamboo's +2,500 → into INVENTORY → back on the Koi pop-up (x7 → x2) |
| `watchers.mp4` (10.2 s) | **New (D21):** another player's screen while you open ×6: their HUD stays, world cards over each crate, the "Liam unboxed Wildstyle AK" feed line, the cards zip back into you |

Every number in this plan is the value the videos use.

---

## 1. What the video does (measured)

1920 × 1080 at **60 fps**. The opening studied in full is ×9 at 3:16–3:30 (press at 3:20.78); a ×1 at 0:28–0:37 and the
Backpack afterwards (4:14, 4:20) confirm it. Times are from the press.

| Moment | What happens | Measured |
|---|---|---|
| Press Use ×9 | The Backpack and its "Skin Case" pop-up vanish in one frame | 0 ms |
| The lobby returns | A dark purple zoom-blur over the lobby clears | ≈ 0.25 s |
| Cases appear (corrected 11-11, round 4) | Nine dark cases appear **directly on the ground** around the player, one after another; no flight | ≈ 35 ms apart, from +0.14 s |
| Settle | They rock to rest, tilted, some on each other | all at rest by ≈ +0.6 s |
| Wait | The cases sit; at most a faint rattle | ≈ 2.1 s |
| Open | **One at a time**: the lid flips up (≈ 0.1 s) and the item pops out above its case | ≈ 0.1 s apart (9 in ≈ 0.9 s), from +2.92 s |
| Card pop | The card grows from ≈ 0.5 to full size, no visible overshoot | 3–4 frames (≈ 60 ms) |
| Settle | The card drifts up slowly and stops | ≈ 16 px (1080p) in the first 0.1 s |
| Hold | Cards float over their open, empty cases | ≈ 4 s |
| Collect | The cards zip back **into the player** one by one, each with a streak in its rarity colour; a white sparkle | ≈ 0.1 s each, ≈ 80 ms apart |
| Backpack after | The case shows its new count; new items wear "+1" | — |

The card: a square in the rarity colour, the item art drawn bigger than the square so it pokes out, the name in white
with a dark outline under it. It is a world billboard: nearer is bigger, and everyone in the lobby sees it.

**What it never does:** no reel or spinner, no results panel, no slam text, no camera shake, no bounce on the cards, no
idle bob beyond that first drift. That gives the pace rule: **fast pops (≤ 0.3 s), short staggers (≤ 0.1 s), one
anticipation beat (the wait), one hold, one quick collect.** The facecam and "LEGENDARY 17/20" are the YouTuber's edits.

## 2. Your earlier picks this plan keeps

- **10-12 (skin crates):** crates open only in the lobby and everyone there sees them (D1); no Mythic yet (D3); a
  duplicate refunds half the crate's value (D4: Street Paint +750); no pity (D5); **the seam glow climbs to the result
  during the charge** (D6); one opening opens together (D7, see D3 below); each skin gets its own model later (D10).
- **10-12 (crate VFX v2):** the crates' world ink is the game's own (CrateInk: landing splats, geysers, goo fireworks).
- **10-12 (game-wide):** Reduce Motion is ignored; the show plays as designed.
- **10-13:** the lobby buttons hide while the crates open (HideLobbyHud). They come back here only for the collect.
- **10-29 (Lobby Minimal crates):** no slam text and no edge burst for the opener (C7); Back never cancels, it skips (C9);
  a new opening while a show still runs is queued (C11, QueueMax 12 s).
- **11-04 (FinalInventory):** opening starts from the pop-up's x1 / x5 / x10 (only usable amounts, D8); the Open press
  is M3 + its green splat at the bar's left end (your 11-04 rule); **after an opening you're back on that crate's pop-up**
  (D11); the pad ring starts on x1 there (D17).
- **11-05:** no notification badges on the lobby bar (Badges = false). Since round 5 there's no count over INVENTORY either.
- **11-08:** every Legendary card shines like the PLAY button (CardShine).
- **11-09 / 11-11:** your rarity card design (the Weapon Selectors row) is the card everywhere; your frame's layout,
  sizes and names are used as drawn.

**Reversals, each behind a switch** (see §8):
- The crates no longer **fall from the sky** onto a Super Jump marker (10-12 PLAN §5): they **appear directly on the ground
  around you** like the video (round 4; rounds 1–3 threw them out of you, `Spawn = "Throw"`). `CrateConfig.Show = "Drop"`
  brings the sky drop back.
- The opener's **2-D crate frame** (Lobby Minimal 10-29: build-up, face-down cards, summary with Done) is replaced by your
  CrateOpeningUI burst. `CrateController.OpenerUi = "Frame"` brings it back.
- Crates open **one at a time, 90 ms apart** instead of at the same instant (10-12 D7). `OpenStagger = 0` = together.
- The **Koi Crate's own sky-drop opening** (10-12 §14) is used only under `Show = "Drop"`; in the burst the Koi chest
  appears on the ground and opens on its hinge like the others (D23).
- **Round 3 (11-11, your request):** the cards float over their own crates instead of flying to your frame's ten slots
  (round 2's D5 / D8). `CardPlace = "Slots"` = round 2.

## 3. How it will look in Roblox

**Two layers, one show.**
1. **The world (everyone):** the **real 3-D models of the crate you open** appear on the lobby plate around you
   (round 4: directly on the ground), thump, open; never UI. For other players each item floats over its crate as a
   world card (BillboardGui, your card look), then zips back into you.
2. **The opener's screen:** your **CrateOpeningUI** as a ScreenGui. Each card leaves its crate and flies to your frame's
   slot; at the end it is pulled into the INVENTORY button on the lobby bar. Your own world cards are hidden (no doubles).

**How the importer draws it** (`figma-roblox-ui-import --board`):
- The five card faces are uploaded pictures (sunburst, checker, corner accent and the notched corners are textures,
  Roblox can't draw them natively), one per rarity, 420 px. One picture per rarity serves every size.
- The gun (`Render`) is a **ViewportFrame** of the real gun wearing the skin (`WeaponModels.clone(itemId, skinId)` +
  `SkinLook.apply`, as today's crate frame does), not your placeholder pictures (D6).
- Names: Fredoka Bold → **FredokaOne at 1.155 ×** (≈ 6 % wider), white, a dark **UIStroke** (#0F0F14, Thickness = 0.14 ×
  the Figma size, so 3.4 px on the Legendary). Size ≈ 0.115 × the card (24 px on the 210 px card).
- The drop shadow is part of the card picture (Roblox has no drop shadows).

**Screen tree:**
```
StarterGui.UI.CrateBurstScreen   (ScreenGui: DisplayOrder 46, IgnoreGuiInset = true, ScreenInsets = DeviceSafeInsets,
                                  ResetOnSpawn = false; attribute Version = "Burst")
└ Board        (Frame 1920 × 1080 design, AnchorPoint 0.5 / 0.5, centred, UIScale = min(W/1920, H/1080) × device factor)
   ├ Slots     (10 Frames, your 8 + S9 / S10, AnchorPoint 0.5 / 0.5, at the board positions in §5c; never shown)
   ├ Cards     (runtime clones of Templates.Card; round 3: each one placed every frame at its crate's screen point,
   │            sized by the crate's distance, far ones drawn first)
   ├ Ink       (splats behind the cards, the trail dots)
   └ SkipHint  (pill at the bottom centre: [Space] Skip · Ⓐ Skip · Tap to skip)
└ Templates
   └ Card      (Frame S × S: Face (ImageLabel, the rarity picture), Shine (CanvasGroup-free clip: a Frame with
                ClipsDescendants + the band), Gun (ViewportFrame), Name (TextLabel + UIStroke), Dup (coin sticker))
```
The world part has no ScreenGui: crates are the existing crate models under `Workspace.InkFx.Crates`, the watcher
cards are BillboardGuis (`CrateReveal.card`, restyled).

**Copy fixes (your frame's placeholders):**

| In the frame | Becomes | Why |
|---|---|---|
| Default gun pictures in `Render` | The skinned gun (ViewportFrame) | They showed the plain gun; since the picks round your frame shows a recoloured picture of each skin as the stand-in |
| `Background` (baseplate photo) | The live lobby | Preview only |
| `Roblox Top Bar` | Roblox's own top bar | Roblox draws it |
| 8 cards | 1–10 cards (§5c) | Openings are ×1 to ×10 (x1 / x5 / x10 or your max) |
| Names | `<Skin> <Gun>` from CrateConfig ("Wildstyle AK") | They already match the Street Paint skins |

## 4. Every part, mapped to the game

Mapped from this morning's saved copy of WIP (`AutoRecovery_9.rbxl`, 07:00, read offline; Studio was not opened).

| Part | Today (live in WIP) | In this plan | Status |
|---|---|---|---|
| Open ×N | Inventory (Look = Final) pop-up → `RequestOpenCrate { CrateId, Count }` | unchanged | ✅ |
| Server roll / save | `CrateService` + CrateCore (busy lock, queue `QueueMax` 12 s), CrateRoll (no pity), duplicates refund `RefundFraction` 0.5 | unchanged | ✅ |
| Start delay | `CrateConfig.MenuLead` 1.6 s (it covered the old splat wipe) | **0.35 s** for the burst (D20) | 🆕 one number |
| Crate spots | `CratePlacement` / `CrateMath.layout`: arcs 10–15.5 studs ahead, raycast onto the plate | **a ring around the walker** (§5c), same raycasts | 🔧 new layout |
| The world show | `Client.Crates.CrateShow` (Default) / `Styles.Koi`: Super Jump marker, fall, 3 thumps, open together, the gun rises + world card, collect into you, melt | **`Styles.Burst`**: the crate's own model (`CrateModels.build(crateId)`) appears on the ground in a ring, charge (3 thumps), open one by one, world cards, zip back into you, melt | 🔧 new style |
| World ink | `CrateInk` (VFX v2): landing splat, dive ripples, CrateOpen goo, CrateGeyser / Big, CrateFirework | the same calls at the new moments | ✅ reused |
| World card | `CrateReveal.card` (BillboardGui: rarity pill, stars, "Ink AK \| Wildstyle") | your card look (face picture + gun + name) | 🆕 restyle |
| The opener's 2-D | `CrateController.OpenerUi` "Auto" → `CrateOpenScreen` (Lobby Minimal frame, Version "CrateMinimal"); the opener's own 3-D show is suspended while it's up | **`CrateBurstScreen`** (your frame); the opener's show is NOT suspended (they watch it), only their world cards hide | 🆕 new screen + binder |
| Hand-off | `InventoryController.CrateHandoff` "Auto" → "Frame" | **"Burst"**: Inventory fades at `CrateResult` Ok, the burst plays, then the Inventory comes back on the pop-up (M10) | 🆕 |
| Lobby HUD | `LobbyScreen.HudPolished` (bar LOADOUT / INVENTORY / SHOP / GAMEMODES / PASS, PLAY, coins, list) hidden by `HideLobbyHud` during the show | comes back for the collect; INVENTORY's icon is the target (its AbsolutePosition), `Punch("Inventory")` (no count tag since round 5) | 🆕 small hooks |
| Coins | coin bar counts up on a refund (Inventory M10) | duplicates fly to the bar's coin icon, then it counts up | 🆕 |
| Legendary shine | `Client.UI.CardShine` (PLAY's timing) | on the Legendary card | ✅ reused |
| Lobby feed | `CrateFeedToast` (Legendary+: "X unboxed …") | unchanged | ✅ |
| LOD | `CrateLod` (Full ≤ 110 studs, Lite ≤ 220) | unchanged; Lite = crates + cards only | ✅ |
| Sounds | none in the crate show today | the SFX plan's crate cues (D22) | 🔧 uploads owed |
| Rarity colours | `Rarity.lua` (Legendary coral red 232, 96, 104) | the burst's ink uses your card colours (Legendary orange #F58F01) | 🆕 (D16) |

## 5. Motion: every tween

**Pace rule (from §1):** pops ≤ 0.3 s, staggers ≤ 0.1 s, one anticipation beat (the charge), one hold, one quick collect.
Arrivals Cubic Out, pops Back Out, pulls Quad In. Times are seconds from the press (×10 / ×1).

### 5a. The timeline

| Beat | ×10 | ×1 | Rule |
|---|---|---|---|
| Press Open ×N | 0 | 0 | the Inventory's M3 + its green splat (10 drops) |
| `CrateResult` Ok (preview's guess; live 0.1–0.3 s) | 0.15 | 0.15 | the Inventory fades |
| StartAt = Ok + MenuLead 0.35 | 0.50 | 0.50 | the first crate appears on the ground |
| Last crate appears / settled | 0.815 / ≈ 1.0 | 0.50 / 0.68 | 35 ms apart; pop 0.18 s, rock 0.3 s (round 4) |
| Charge | 1.10 → 2.60 | 0.78 → 2.28 | the last pop + 0.10; 1.5 s, thumps at +0.30, +0.75, +1.20 |
| Opens | 2.60 → 3.32, best 3.71 | 2.28 | worst first, 90 ms apart, the best after a 0.3 s beat |
| All cards over their crates | 4.05 | 2.62 | open + 0.04 + 0.30 |
| Hold ends | 8.05 | 5.82 | 3.2 s; 4.0 s with a Legendary |
| Pull | 8.30 → 9.44 | 6.07 → 6.49 | after the bar's 0.25 s return; 80 ms apart, 0.42 s each |
| Back on the pop-up | 9.94 | 6.99 | last arrival + 0.5 s (round 5; 0.9 s while the "+N" tag showed) |

For comparison: today the minimal frame shows the first result ≈ 1.6 s after the press and the plate show opens at
4.7 s (×1); Rivals opens at 2.92 s. Here the first ×10 crate opens at 2.6 s and every card is up by 4.05 s.

### 5b. Tweens (M#)

| # | Moment | What moves | TweenInfo / numbers |
|---|---|---|---|
| **M1** | Press Open ×N (Inventory) | the button / its splat | UIScale 1 → 0.94, 0.06 Quad In, back 0.14 Back Out; green splat at its left end, 10 drops, holds through the hand-off (FinalInventory M3 / M9) |
| **M2** | `CrateResult` Ok | the Inventory | fade 0.20 Cubic In + UIScale 1 → 0.985; its background 0.22 (FinalInventory M9). No wipe |
| **M3** | (the lobby) | the bar, PLAY, coins | stay hidden (HideLobbyHud) |
| **M4** | the skip chip | SkipHint | fade in 0.16 Quad Out at StartAt + 0.2; out 0.14 Quad In when the hold ends |
| **M5** | (round 4) The crates appear on the ground | each crate (its real model) | at its spot on the plate, 35 ms apart in ring order: `Model:ScaleTo` 0.6 → 1, 0.18 s Back Out; a tilt of ±6–12° that rocks to rest (a damped swing, 0.3 s); its floor ink lands at once (0.14 Back Out at 92 %) with 4 drops. Rounds 1–3 (switch `Spawn = "Throw"`): thrown from your chest on 0.5 s arcs |
| **M6** | Landing (rounds 1–3 only, `Spawn = "Throw"`) | the crate | squash 1.18 / 0.80 → 1, 0.20 Back Out; its floor ink (the crate's accent, lime for Street Paint) lands 0.14 Back Out at 92 %; 4 drops |
| **M7** | Charge (your D6) | every crate at once | 3 thumps at +0.30 / +0.75 / +1.20: squash Y 0.88 → 1.05 (0.09 Quad Out) → 1 (0.12 Back Out), hop 0.13 × its size (0.09 Quad Out up, 0.11 Quad In down); the **seam**: white 45 % → up to Rare 70 % → the real rarity 100 %, its glow growing; Epic+ flash on the 3rd thump (inner glow 90 % → 25 %, 0.26 s); a rattle building to ±2.2° (12 Hz) between thumps |
| **M8** | Open | the crate | the lid flips back on its hinge (ScaleY 1 → −0.85, 0.17 Back Out; its underside darker); the seam goes (0.12); the inner glow in the rarity colour 85 % (0.09) → 45 % (0.5 s, after 0.3 s); body squash 1.08 → 1 (0.18 Back Out) |
| **M8b** | Skip (click / Space / A / B / tap) | the rest | every unopened crate opens now, 30 ms apart, best last; the thumps that haven't come are skipped. A second press = M11 now |
| **M9** | The card leaves its crate | the card | (round 3) it rises out of the crate's top to its spot over the crate on a small arc (26 px): **0.30 s Cubic Out**; UIScale 0.35 → 1, 0.36 s Back Out; fade in 0.08 s; starts 0.04 s after the lid. Its spot follows the crate on screen every frame (`Camera:WorldToViewportPoint`) |
| **M10** | Settle + hold | the card / name / sticker | drifts up 6 px, 0.8 s Cubic Out (the video's settle); the name fades in 0.12 Quad Out with Y +6 → 0 (0.14 Cubic Out); a duplicate's coin sticker pops 0.20 Back Out after 0.24 s. No idle loop, except the Legendary shine |
| **M11** | The bar comes back | LobbyScreen HUD | fade 0.22 Quad Out + Y +26 → 0, 0.25 Cubic Out; the cards ride above it |
| **M12** | Pulled into INVENTORY | each card, worst first, 80 ms apart | along a curve that rises ≈ 120 px, then dives in: **0.42 s Quad In**; UIScale 1 → 0.2; Rotation 0 → ±12°; the name fades 0.12 s; the card fades in its last 0.08 s |
| **M12b** | Arrival | INVENTORY's icon | UIScale 1.16 → 1, 0.18 Back Out; a splat in the card's rarity colour behind it (118 px × the bar's scale, holds 0.12 s, dries 0.42 s) |
| **M13** | A duplicate | its card | UIScale 1 → 1.12 (0.07) → 0 (0.12); "+750" rises 30 px over 0.9 s; **6 coins fly to the coin bar** (0.5 s Quad In, 40 ms apart); the bar counts up (0.6 s Cubic Out), its number bumps 1.12 → 1, a gold splat |
| ~~M14~~ | "+N" over INVENTORY | — | **Removed in round 5 (your call, 11-11).** Rounds 1–4 (`PlusTag = true`): a green pill (#49F365, dark "+9", 3 px dark ring) on a green splat, UIScale 0 → 1 0.28 Back Out, rose 14 px over 1.0 s, faded at +1.2 s |
| **M15** | The crates melt | each crate, 50 ms apart from the hold's end + 0.1 | ScaleY 1 → 0, 0.35 Quad In + fade; its floor ink dries (0.5 s) |
| **M16** | Back on the pop-up (your D11) | the Inventory | fade-in 0.20 Quad Out, UIScale 0.985 → 1 (0.22 Cubic Out); +0.25: x12 → x2 rolls (0.18), the buttons re-lay (x1 x2), the refund counts up (0.6 s) — FinalInventory M10 |

**Roblox shape:** one `CrateBurstMotion` module holds this table as data (`T.<Moment>.<Part> = { Time, Style, Dir,
Delay, Stagger, From, To }`, like `InventoryMotion`), plus the timeline in `CrateMath.burst(count, best)` that the server
busy lock and the client share. The card's flight and the pull follow Bézier curves stepped from the show clock
(`now − StartAt`), so a late joiner or a skip lands on the same frame. Cards fade with `fadeTree` (each descendant's
transparency, no CanvasGroups, so text stays crisp).

### 5c. Layout (round 3: every card over its crate)

- **Where:** each card is centred over its own crate, its bottom 0.1 × its size above the open lid; the farther the crate,
  the higher the card floats: an extra (0.5 − 0.5 × sin θ) × 0.8 × its size, where θ is the crate's angle around you
  (90° = in front of you, toward the camera). Far cards draw first, so the near ones sit in front.
- **Size:** 0.72 × the crate's width (round 6: 10 % smaller than rounds 3–5's 0.8; the video's ≈ 0.75 × its case), × 1.3 for ×1, × 1.2 for ×2, × 1.15 for ×3–×6;
  tablet 1.15 ×; phone 1 × (it follows the world) with names never under 14 pt; TV names 1.1 ×.
- **Names (round 7, D32):** under the card; over it when a nearer card or name would cover it; nudged up to 0.3 × the card
  sideways for the last overlap; touch screens at ×7+ show the skin name only (names keep their 14 pt floor).
- **Which crate holds what:** the best item takes the crate nearest your camera (the biggest card), then down by nearness
  (ties: the more central crate). The open order stays worst first, best last, so the finale is the big card in front.
- **The ring (degrees around you, 0 = right, 90 = toward the camera):** ×1 −25 · ×2 −140, −40 · ×3 −150, −30, 90 ·
  ×4 −155, −25, 65, 115 · ×5 −165, −125, −55, −15, 90 · ×6 −165, −125, −55, −15, 65, 115 · ×7 −170, −135, −45, −10, 40,
  90, 140 · ×8 −170, −140, −40, −10, 25, 70, 110, 155 · ×9 −170, −140, −40, −10, 20, 55, 90, 125, 160 · ×10 −168, −140,
  −40, −12, 15, 165, 45, 70, 110, 135. Below ×10 no two crates share a screen column. Radius 400 + 22 × count px at the
  avatar's depth (≈ 9 studs for ×10; ×1: 300 px ≈ 4.5 studs).

**Round 2 (switch `CardPlace = "Slots"`): your frame + two slots**

Board px (card centre x, y, card size): **S1** 960, 300, 210 · **S2** 620.5, 405.5, 165 · **S3** 1300.5, 405.5, 165 ·
**S4** 330, 640, 200 · **S5** 1590, 640, 200 · **S6** 760, 665, 150 · **S7** 1160, 665, 150 · **S8** 960, 860, 180 ·
**new S9** 560, 860, 165 · **new S10** 1360, 860, 165. The best item takes S1, then down your frame's order.

| Count | Slots | Notes |
|---|---|---|
| 1 | S1 | 1.3 × (273 px), 10 px lower |
| 2 | S2, S3 | 1.1 × |
| 3 | S1–S3 | |
| 4 | S1–S3, S8 | |
| 5 | S1–S5 | |
| 6 | S1–S5, S8 | |
| 7 | S1–S7 | |
| 8 | S1–S8 | your first frame |
| 9 | S1–S7, S9, S10 | |
| 10 | S1–S10 | exactly your frame since the picks round |

**The crate ring** (around the walker, computed by the server so everyone sees the same spots): radius ≈ 7 studs for ×10,
≈ 6 for ×5, ≈ 4.5 for ×1 (the preview's 360 + 13 × count px at the avatar's depth); the side behind you as the camera
sees it (−90° ± 35°) stays empty so nothing hides behind your avatar. ×1 lands front-right (−25°, where your shoulder camera sees it). Which crate holds which item is matched to the
slot directions, so every card's flight is short and no two cross.

### 5d. Effects (E#), by rarity

| # | Effect | Common | Uncommon | Rare | Epic | Legendary | Roblox |
|---|---|---|---|---|---|---|---|
| E1 | Floor ink under each crate | ✓ | ✓ | ✓ | ✓ | ✓ | CrateInk landing splat (the crate's accent) |
| E2 | The seam climbs (your D6) | grey | green | blue | purple + flash | orange + flash | crate Seam part colour + Highlight-free glow |
| E3 | Open splat + drops | 4 drops | 6 | 8 | 10 | 12 | CrateInk CrateOpen (goo burst), the rarity colour |
| E4 | Rarity column | — | — | slim, faint (1.4 s) | slim (1.4 s) | tall + 2 goo fireworks (2.4 s) | CrateGeyser / CrateGeyserBig / CrateFirework |
| E5 | Ink behind the 2-D card | — | — | ✓ | ✓ + drops | ✓ + drops | the InkSplat kit, card colour |
| E6 | Card shine | — | — | — | — | every 2 s | CardShine (0.8 s linear pass, 20°) |
| E7 | Pull trail | ✓ | ✓ | ✓ | ✓ | ✓ | 11 ink dots in the rarity colour, each dries in 0.24 s |
| E8 | Hold | 3.2 s | 3.2 s | 3.2 s | 3.2 s | 4.0 s | `T.Hold` / `T.HoldBig` |

Colours: your card art (Common #E9E9E9 / #4D4D4D, Uncommon #01F511 / #44BE5A, Rare #0192F5 / #4467BE, Epic #BC01F5 /
#7844BE, Legendary #F58F01 / #C58C3C).

**Left out on purpose:** slam text, the screen-edge ink burst and the results strip (your C7; the cards say it all),
camera shake on the opener, idle bobbing, a reel or spinner, bounces on whole panels.

### 5e. Sounds (D22)

| Moment | Cue | Until the uploads |
|---|---|---|
| Press | UiClick (existing) | ✓ |
| Each crate appearing | CrateDrop (SFX plan) — a short soft pop | silent |
| Each crate settling (end of its rock) | CrateLand, quiet | silent |
| Each thump | CrateShake | UiClick, quiet |
| Each open | CrateOpen + RevealCommon / Rare / Epic / Legendary by rarity | UiConfirm on the best only |
| Each pull / arrival | new **CardPull** (soft whoosh) / **CardIn** (pop at INVENTORY) | UiHover, quiet |
| Duplicate coins | the coin sound (CoinDrop) | ✓ |

## 6. Scaling: PC, console, tablet and phone

**The board rule:** your 1920 × 1080 frame, AnchorPoint 0.5 / 0.5 at the screen centre, UIScale = min(W / 1920, H / 1080)
× the device factor. The world part needs no scaling (it's 3-D). The pull's target is read from INVENTORY's
AbsolutePosition at the collect, so it follows the HUD's own device layout. **Since round 3 the cards follow their
crates** (each one at its crate's screen point, sized by the crate's distance, with the device factors in §5c); the board
rule still places the skip chip.

| Device | Layout | What changes |
|---|---|---|
| PC 16:9 | your frame 1:1 | — |
| Ultrawide 21:9 | the board centred, height-fit | the extra width stays world |
| 4:3 / 5:4 | width-fit | — |
| Console / TV | board × 0.92 (title-safe) | names 1.1 ×; the chip shows Ⓐ Skip; the HUD's TV layout (90 %) is the target |
| Tablet (touch, ≥ 500 pt tall) | width-fit | cards 1.15 × (over their crates too), names ≥ 14 pt; in the Slots layout the bottom row sits 40 px lower |
| Phone (touch, < 500 pt tall) | height-fit | over their crates the cards stay 1 × (the 3-D world already fills the wide screen, ≈ 1.2 × the UI); in the Slots layout 1.12 ×, spread 1.2 ×, the bottom row 40 px lower; names ≥ 14 pt (one line); the chip says "Tap to skip" |

Checked on every screen at every count (round 7, D32): no name is covered by a card or another name (worst 0.2 %), and
nothing sits under Roblox's top bar. Touch screens at ×7+ show the skin name only.

**Gamepad:** no selection while the show runs (`GuiService.SelectedObject = nil`): **A** skips (M8b), a second **A**
collects now, **B** does the same (never cancels). Back on the pop-up the ring is on x1 (your D17). No new binds;
the screen's CAS action sits at the lobby's menu priority.

**Touch:** the whole screen is the skip button while the show runs (a full-screen transparent TextButton, Active); a
press starts on touch-down; the chip "Tap to skip" sits at the bottom centre, ≥ 14 pt.

**Keyboard:** Space or Enter skips, Backspace too (never cancels).

## 7. Building it (when you say go)

1. **Import** CrateOpeningUI with `figma-roblox-ui-import --board`: the five card faces as pictures, the slots as
   frames, into `Drafts.CrateBurstScreen_Import`; the template card from the Legendary card.
2. **Server:** `CrateConfig.Show = "Burst"` + `MenuLead` 0.35 for the burst; `CratePlacement` ring around the walker;
   `CrateMath.burst` timeline (busy lock = its duration, ≈ 9.9 s for ×10). Specs: Crates/CratePlacement (ring, raycast),
   CrateMath (times), CrateService (busy, queue).
3. **World:** `Client.Crates.Styles.Burst` on the existing CrateInk calls: for each crate it builds **that crate's own
   model** with `CrateModels.build(crateId)` (never UI, D31), places it on the ground at the server's spot (M5: pop +
   rock, round 4), then the charge, the one-by-one open with the model's own Lid / Seam (Koi: Latch), world cards, the
   zip into the opener and the melt; `CrateReveal.card` in your card look; the opener's own world cards hidden.
4. **Opener:** `CrateController.CrateBurst` binder + `CrateBurstMotion` (§5 as data), `OpenerUi = "Burst"`
   (`"Frame"` = today's minimal frame, the rollback); the skip input; `InventoryController.CrateHandoff = "Burst"`.
5. **HUD hooks:** `HudPolished` exposes INVENTORY's icon (`GetTabIcon("Inventory")`), `Punch` and the coin
   count-up; HideLobbyHud returns the bar at the collect.
6. **Sounds** when the SFX sheets are uploaded (D22).
7. **Go live** with `roblox-ui-go-live`: swap / rollback scripts, specs (CrateBurst timing, layout per count, the pull
   target per device, skip), the importer's 11 sizes, Studio device + gamepad emulation, a lobby playtest ×1 / ×5 / ×10
   and a 2-player watch (the world cards). Reduce Motion is on in your Player and must change nothing.

## 8. Decisions (★ = recommended; the videos show the ★ choices)

**★ Chosen 2026-11-11** (the user: "Add all the recommended picks"): every ★ below is the plan. D27 stays open until a
crate has a Mythic skin.

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| **D1** | The new opening vs today's crate show | **Combine:** a new "Burst" show for everyone (the real crates appear on the ground around you, cards over them) + your CrateOpeningUI cards on the opener's screen; replaces the opener's minimal crate frame and the sky drop. Switches `OpenerUi = "Frame"`, `Show = "Drop"` | (b) keep the sky drop for everyone, swap only the opener's frame for your cards · (c) your cards for the opener only, no world change |
| **D2** | Where the crates come from | **Round 4 (your 11-11 request): they appear directly on the ground around you, like the video** (reverses the 10-12 sky drop, switch `Show = "Drop"`) | thrown out of you (rounds 1–3, `Spawn = "Throw"`) · the sky drop + Super Jump marker |
| **D3** | Open order | **One at a time, worst first, 90 ms apart, the best last after a 0.3 s beat** (≈ the video's ripple) | all at the same instant (your 10-12 D7 as built, `OpenStagger = 0`) · around the ring |
| **D4** | The wait before the open | **Keep your seam glow + three thumps** (D6), 1.5 s (was 1.9) to match the video's ≈ 2 s wait | the video's still wait · keep 1.9 s |
| **D5** | Layout for 1–10 cards | **Round 3 (your 11-11 request): every card over its own crate** (§5c) | round 2: your frame's 8 slots + S9 / S10 (`CardPlace = "Slots"`) · a 2 × 5 grid |
| **D6** | The gun on the card | **The skinned gun** (ViewportFrame) | your placeholder pictures (shows the plain gun) · a picture per skin (50 renders) |
| **D7** | Card names | **"Wildstyle AK"** (your frame) | today's world card "Ink AK \| Wildstyle" |
| **D8** | The opener's cards: screen or world | **Screen cards that follow their crates** (crisp, a device minimum size, they fly into the HUD); other players see the same cards as world cards in the same places | BillboardGuis for everyone (the opener too) |
| **D9** | Where the cards go | **Into the INVENTORY button** (your ask); duplicates into the coin bar | into your avatar (Rivals) · the WEAPONS button (where skins are worn) |
| **D10** | After the collect | **Back on that crate's pop-up** (your 11-04 D11), 0.5 s after the last card (round 5; 0.9 s while the "+N" tag showed) | stay in the lobby (your 10-29 C3) |
| **D11** | The lobby HUD | **Hidden during the show** (your 10-13 pick), back for the collect | visible throughout |
| **D12** | A count over INVENTORY | **None (your call, 11-11 round 5):** nothing counts the new items; the punch and splat show each card arriving | a green "+N" ink tag that dries in 1.2 s (rounds 1–4, `PlusTag = true`) · a lasting NEW dot (reverses 11-05) |
| **D13** | Skip | **Any press skips** (every crate opens now); a second press collects; never cancels (your C9) | no skip |
| **D14** | Hold | **3.2 s, 4.0 s with a Legendary** (video ≈ 4 s; today 3.4 / 4.4) | until a press |
| **D15** | Rarity escalation | **§5d**: splats for all, columns from Rare, fireworks + shine + longer hold for Legendary; no slam (your C7) | bring back "LEGENDARY!" · the same for every rarity |
| **D16** | Rarity colours | **Your card colours for the burst's ink** (Legendary orange); `Rarity.lua` stays for stars and other screens | make Rarity.Legendary orange game-wide |
| **D17** | Duplicates | **A "+750" coin sticker on the card's corner**; at the collect it turns into coins → your coin bar (your 10-12 D4 refund) | under the name · a grey card |
| **D18** | Device scaling | **§6** | a phone grid of 2 × 5 |
| **D19** | Camera | **Unchanged** (your lobby camera pick) | frame the avatar during the show |
| **D20** | Start delay | **MenuLead 0.35 s** (nothing to cover now) | keep 1.6 s |
| **D21** | Other players | **They see the burst around you, world cards in your card look, zipping back into you**; LOD + feed toast as today | they keep today's sky drop |
| **D22** | Sounds | **The SFX plan's crate cues + CardPull / CardIn** (§5e); UiFx stand-ins until uploaded | silent (today) |
| **D23** | The Koi Crate | **The same burst** (the chest at case size, opening on its hinge) | the Koi keeps its own opening (§14 of the crate plan) |
| **D24** | Reduce Motion | **Plays as designed** (your 10-12 game-wide pick) | a fade-only version |
| **D25** | Opening again mid-show | **Accepted and queued** (QueueMax 12 s, as today) | wait for the show to end |
| **D26** | Leaving mid-show (PLAY, a match) | **The show stops; items are saved; the HUD returns** (as today) | finish the show first |
| **D27** | Mythic | Not yet (your D3); a sixth card colour needs your design first | — |
| **D28** | Pad focus during the show | **None** (A / B skip) | a focusable Skip button |
| **D29** | Which crate holds the best card (round 3) | **The crate nearest your camera** (the biggest card, opened last) | any crate (the server's order) · the crate straight ahead |
| **D30** | How far cards stack (round 3) | **Farther cards float higher** (tiers by distance), so far cards clear near ones | every second card higher (today's world-card rule) · all at the same height (more overlap) |
| **D31** | What the crates are (round 4, your rule) | **The real 3-D model of the crate you open** (`CrateModels.build`: your Koi chest, the other crates' models), spawned in the world for everyone; never UI | — (your rule, not a choice) |
| **D32** | Names that would be hidden (round 7) | **Under the card, else over it, else nudged sideways; touch at ×7+: the skin name only** | raise the back cards higher (they leave the screen on phones at ×9–10) · two-line names · names only on the best three |

## 9. Files and ports

| Path | What |
|---|---|
| `source/REFERENCE.md` | the video measured (this §1 in full) |
| `source/frames/` | study sheets from the browser (×9 press → collect, ×1, Backpack after); local only |
| `preview/crateopening.js` / `.css` | the engine: `CO.geom` (devices), `CO.card` (your card), `CO.plan` (slots + ring + matching), `CO.burst` (M5–M15), `CO.rest`, `CO.opening`, switches `CO.SW` |
| `preview/demos.js` | burst_x10, open_x1, collect, rarities, console, phone, tablet, scaling + stills |
| `preview/art/cards/` | the five rarity cards exported from your frame (2 ×, with their shadow) |
| `preview/art/guns/` | your frame's Render placeholders (from deathscreen_final); their Figma hashes: AK `5ccbe153…`, Burst Rifle `d71f0c1e…`, Shotgun `be8f4b0d…`, RPG `6a241150…`, Sniper `b3879bf1…`, Pistol `dddbc9…` (the Stencil card's) |
| `preview/art/skins/`, `tools/skin_guns.py` | (picks round) the 24 Street Paint + Koi skins: each gun picture recoloured with the skin's Ivory / Dark look from CrateConfig (D6) |
| `preview/crateopening_v1_first_round.js`, `demos_v1_first_round.js` | the round-1 engine and demos (no skins, no Koi, no watchers) |
| `preview/crateopening_v2_slots.js`, `demos_v2_slots.js`, `videos/v2_picks_cards_in_slots/` | round 2: the cards at your frame's slots |
| `source/user_images/cards_above_cases_rivals_2-26.webp` | your round-3 screenshot (the video at 2:26) |
| `preview/crateopening_v3_thrown.js`, `demos_v3_thrown.js`, `videos/v3_cards_over_crates_thrown/` | round 3: cards over crates, crates still thrown |
| `preview/crateopening_v4_plus_tag.js`, `demos_v4_plus_tag.js`, `record_v4_plus_tag.html` (renders round 4 again), `videos/v4_ground_spawn_plus_tag/`, `page/stills_before_no_tag/`, `source/PLAN_v4_ground_spawn.md` | round 4: crates on the ground, the "+N" tag still shown |
| `preview/crateopening_v6_smaller_cards.js`, `demos_v6_smaller_cards.js`, `record_v6_smaller_cards.html`, `videos/v6_smaller_cards/`, `page/stills_before_name_fix/`, `source/PLAN_v6_smaller_cards.md` | round 6: cards 10 % smaller, back names could hide |
| `preview/crateopening_v5_no_tag.js`, `demos_v5_no_tag.js`, `record_v5_no_tag.html`, `videos/v5_no_tag/`, `page/stills_before_smaller_cards/`, `source/PLAN_v5_no_tag.md` | round 5: no count over INVENTORY, the cards at 0.8 × their crate |
| `source/frames/r4_*` | round 4: the video re-measured at 1/60 s (the cases appear on the ground) |
| `preview/art/figma/` | your frame's render and background (the comparison still, round 6: mean difference 5.6 / 255) |
| `preview/fi/` | your FinalInventory plan's engine + art (copy; only its art path changed) |
| `preview/pu/` | your PartyUI plan's lobby + HUD (copy; art paths and two handles added: tab icons, coin text) |
| `kit/`, `tools/render_videos.sh` | the preview kit, the recorder, the Swift video tools |
| `videos/` | the videos + posters |
| `page/` | the plan page (`index.html`) and `stills/` |

Recorder ports: **9375** (videos) / **9376** (stills, page checks) — also in memory `headless-chrome-ports`.
