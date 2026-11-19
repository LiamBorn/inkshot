# INVENTORY (tabs) in Roblox: look, motion and scaling plan

**BUILT + LIVE in WIP (2026-11-17)**: `UI.InventoryScreen` Look = "Tabs" (binder `InventoryController.InventoryScreenTabs`); the 11-12 Pages look is parked as `Drafts.InventoryScreen_PagesParked` (rollback `build/lead/rollback.lua`); record `build/CHANGES.md`. Not published.

2026-11-17 · plan (written before the build). **★ picks applied 2026-11-17** (the user: "Add the ★
picks"): every ★ in §8 is now the plan, and your Figma frame carries them (the section below).

The user: "Now look at the Weapons Frame and Create a detailed plan using the plan Skill, make sure to include videos of how
it'll look within game. 1. Make sure everything is scaled Correctly for Mobile, Console, and PC 2. Make sure all the buttons
are tweened, animated, and added effects. See image of what this frame looks like". The attached picture is the INVENTORY
screen (your "Teleporting" board), so this plan is that screen.

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → page **NewInkShot** `2214:918`):
- GROUP **"Teleporting"** `2214:1093` = the INVENTORY screen, 1920 × 1080: Background `2214:1094` (the sky picture with the
  rounded #BFBFBF window: preview only), Group 551 `2214:1095` = Header `2214:1096` (Title, Title Underline, Close Button),
  Category Tabs `2214:1103` (ALL · CRATES · EFFECTS · EMOTES (selected) · NAME TAG), Emote Grid `2214:1134` (Card 1 · Default
  Dance (selected, equipped) wearing the loadout's `Selected Outline (RaritiesBackground)`; Card 2 · Ratdance and Card 3 · 6-7
  locked; Cards 4–6 · Empty Slot (placeholder, locked); Scroll Bar), Item Info `2214:1185`, Unequip Button `2214:1190`.
- History: built 11-16 from another game's inventory screenshot (`reference/inventory_emotes_screen/NOTES.md`). Your edits
  since: the loadout's gold selected frame and plain tiles (11-16); blacked-out locked cards and empty placeholder slots
  (11-16); the tabs renamed ALL / CRATES / EFFECTS / EMOTES / NAME TAG; the tab dot textures and build lines removed (11-17).
- ★ picks (11-17): DANCE copy, a preview-only World group (the blurred lobby + your character on the stage), the wallet, and
  hidden state layers (CONTENTS, odds, amounts, INSPECT, count splat). Ids in "★ picks applied" below.

**Code:** `code_map/CODE_MAP.md`, a read-only map of the WIP place (the whole-place dump of 11-14 02:36Z plus the three
later live copies on this path). The live Inventory is the **Pages** look of 11-12 (WIP only, not published).

**Motion reference:** no recording came with this request, so the pace is the one measured for FinalSettings and reused by
Missions, Shop, both Inventories, FinalWeapons and WEAPONS (§1).

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with the frame's own art, Luckiest Guy and Builder Sans;
re-rendered 11-17 with the ★ picks, the first round kept in `videos/v1_before_picks/`):

| Video | What it shows |
|---|---|
| `tour.mp4` (20.4 s) | Lobby → INVENTORY → the SPAWN wipe → the open (EMOTES) → hover pops your outline → a locked emote (UNEQUIP hides, your avatar previews it) → UNEQUIP / EQUIP → CRATES (the amounts pop in) → the Koi Crate → CONTENTS (its odds) → OPEN (x7 → x6) → NAME TAG → EQUIP Frost Glint (your name in that look over your head) → EFFECTS (GOO BURST plays) → close back to the lobby |
| `tour_halfspeed.mp4` (40.8 s) | The same at half speed, to read every tween |
| `controls.mp4` (17.4 s) | Hover on each control, the empty slots staying still, press, a locked item, a boost's amounts (x1 x2), USE (x2 → x1, toast, the amounts fold), ALL scrolling to a skin (INSPECT + UNEQUIP), UNEQUIP an effect |
| `console.mp4` (12.6 s) | TV, 92 % title-safe, pad glyphs, the focus ring, ◀ ▶ A X, RB / LB tabs, B close |
| `phone.mp4` (12.6 s) | A phone in its frame: lobby → INVENTORY → the one-screen phone layout, taps, UNEQUIP / EQUIP, CRATES, drag-scroll, NAME TAG, close |
| `scaling.mp4` (13.0 s) | The same screen on PC 16:9, ultrawide 21:9, tablet 4:3 (hit frames shown), phone 19.5:9 and a TV |

Every number in this plan is the value the videos use.

## ★ picks applied (2026-11-17)

The user: "Add the ★ picks". Every ★ D1–D29 in §8 is chosen. What changed, per place:

**Your frame** (NewInkShot `2214:918` › GROUP "Teleporting" `2214:1093`, still 1920 × 1080). Your own layers are untouched
apart from two copy edits and one rename. New layers are grouped and named; the state layers are hidden at rest
(`visible = false`: shown only for some items, never deleted).
- **D20 copy:** Card 1's name `2214:1147` "DEFAULT DANCE" → "DANCE" (centred in its box); the item name `2214:1187` →
  "DANCE"; the card group `2214:1135` is now "Card 1 · Dance (selected, equipped)". RATDANCE and 6-7 stay as stand-ins.
- **D9, the stage, and §3's world behind:** the new group "World (preview only · D9)" `2259:5` sits right above your
  Background `2214:1094`, which is still there, untouched (hide the group to see your sky). Inside it:
  - "Lobby (blurred · preview only)" `2259:2`: the lobby capture the videos use, in your rounded #BFBFBF window;
  - "Scrim (22 %)";
  - "Stage (ViewportFrame: your character · preview only)" `2259:4`: the R6 stand-in doing the Dance at (676, 479),
    559 × 558, cut out of the preview.

  The import skips this group: in the game the 3-D lobby blurs behind, and a ViewportFrame draws your real character.
- **D23 wallet:** "Wallet (coins · gems · D23)" `2259:16` in Group 551. The Coins and Gems pills sit at (18, 948) and
  (18, 1010), 236 × 52, #0E0E12 at 90 %, corner 12. Each has the game's icon (46 × 46 at +6, +3), the value in Luckiest
  Guy 32 at +60, and a "+" (36 × 36 at +194, +8) that opens the Shop's packs.
- **Hidden states**, in "States (hidden at rest · ★ picks 11-17)" `2259:69`:
  - **D24** "Contents Pill (crates only · D24)" `2259:19`: (1706, 844), 152 × 42, #5AB2FF, CONTENTS in Luckiest Guy 22.
  - **D24** "Odds Panel (CONTENTS · D24)" `2259:52`: (685, 412), 600 × 400, #06061A at 88 % with a 3 px white edge. It
    holds "KOI CRATE · ODDS" and five rows: Legendary 6 % (2 skins · 1 owned), Epic 11 % (1 · 0), Rare 18 % (2 · 1),
    Uncommon 30 % (3 · 2), Common 35 % (4 · 3). Each row has a 250 px bar, filled by its share of the top chance.
  - **D25** "Amounts (stacks only · D25)" `2259:62`: chips x1 (chosen: white, the green ring) · x5 · x7 at x 1233 / 1327 /
    1421, y 958, 84 × 54.
  - **D26** "Inspect Pill (skins only · D26)" `2259:65`: (1325, 958), 180 × 54, the chips' spot (a skin has no amounts).
  - **D12** "Count Splat template (crate · boost · skin · title cards only, never emotes · D12)" `2259:68`: the Map Voting
    splat in #49F365 with "x7", 72 × 62, turned 10° anticlockwise, at a card's top-left (−14, −16).
- **D13:** Figma keeps your Rubik Bold for the description (Builder Sans isn't in Figma); the import maps it to Builder Sans
  Bold.
- **No layer of their own:** D1–D8, D10, D11, D14, D16–D19, D21, D22 and D27–D29 are code, data or motion. The first-round
  videos already showed them.
- The pictures uploaded onto those layers are in `work/figma_up/`.

**D15, said plainly:** your frame keeps the emotes-as-items look (phase 2: Dance equipped, locked stand-ins, empty slots).
Until that 🔧 system exists, the EMOTES tab lists the six live emotes, all yours, nothing locked.

**The preview and videos:**
- The emote's name is now "DANCE" (D20).
- `IV.avatar` is exposed for the stand-in cut-out, with the demos `figma_picks`, `avatar_black`, `avatar_white` and
  `avatar_key`.
- All six videos were re-rendered. The first round is in `videos/v1_before_picks/`, its stills in
  `page/stills_before_picks/`.

**Checks:**
- Your frame vs the preview's `figma_picks` still: **1.27 / 255** inside your window (3.27 counting the window's grey edge,
  which the game doesn't draw). The visible differences are the description font (D13) and the window edge.
- The hidden states, switched on for one picture and hidden again, against the preview's Koi Crate CONTENTS still: the
  same rows, chips and pill.

## 1. The pace (no recording this time: the measured menu pace)

The user's Mamba recording (2936 × 1834 at 60 fps, 11.25 s), measured frame by frame for FinalSettings on 11-02 and reused
since (`reference/final_weapons/PLAN.md` §1, `reference/weapon_loadout_plan/PLAN.md` §1):

| Moment | What happens | Measured |
|---|---|---|
| A screen of cards arrives | content swaps in 1–2 frames; cards fade in one by one with a small rise | 33–66 ms apart, ≈ 150 ms each |
| A menu opens | tabs slide in; the panel fades up; rows drop in; buttons come last | 50 ms apart; 200 ms; 35–50 ms apart; ≈ 0.6 s in all |
| Hover a button | it grows and its glow brightens | ≈ 5 %, ≈ 100 ms |
| Close | the menu fades out | ≈ 100–150 ms |

It never bounces whole panels, never loops, never moves on its own. **Pace rule (D2):** every control tween ≤ 300 ms; the
whole open ≈ 0.6 s after the SPAWN wipe. Two things move on their own on purpose: your avatar's emote (the 3-D world, like the
lobby) and the Legendary shine you kept on 11-08.

## 2. Your earlier picks this plan keeps

- **10-13:** opening a menu plays the SPAWN splat wipe; closing has no wipe. **11-06:** menus at Speed 3, Hold 0.1.
- **10-12:** Reduce Motion is ignored game-wide; every motion here plays for everyone.
- **10-12:** "name tags" became **Titles**. Your tab still says NAME TAG (you kept it on 11-17), so the tab keeps your word
  and lists your titles (D16).
- **11-04 (FinalInventory):** only the amounts you can use (x1 · x5 · max ≤ 10), and an emptied stack's card leaves (the
  rest slide in). Kept as chips beside OPEN / USE (M15, D25) and D28.
- **11-04 (Missions) hide-until-usable:** a locked item shows no button; buttons pop in when usable (UIScale 0 → 1, 0.28 Back Out).
- **11-08:** the Legendary shine (a band every 2 s) and a NEW card's one-time shine. Kept (M17, E11).
- **11-11 (Pages):**
  - D2, everything you own is in the Inventory, skins included. Kept: skins sit in ALL (D14).
  - D3, the order: crates, then boosts, then skins newest first, then titles best rarity first. Kept for ALL and the tabs (D4, D5).
  - The count splat on every card ("Add the Splat UI to all the different frames…"). Kept on crates, boosts, skins and
    titles (D12).
  - "Selected outline pops up over a Frame when a user is hovering". Kept as M3 (switch `SelectPop`).
  - D17: skins have INSPECT (your try-out room). Kept (D26).
  - "Remove the Nothing here yet": the empty state stays without a title.
- **11-12 (audit D5, your call):** CONTENTS (each crate's odds) came back because crates are sold for gems. Kept as a
  CONTENTS pill that shows the odds over the stage (M14, D24).
- **11-16 (this frame):** the loadout's gold selected frame and plain tiles. Locked items are blacked out and see-through
  (tile 30 %, strip 60 %, black 72 % on top). Empty placeholder frames hold nothing.
- **11-17 (WEAPONS, the sibling screen):** "Remove the ink splats within the plan". This plan has no ink effects: no click
  splats, no corner splats, no droplets (D3). The SPAWN wipe stays, as on WEAPONS. The count badge (above) is your 11-11
  card design, not an effect.
- **11-17 (this frame):** your tab names, and no dots on the tabs.
- **Reversal, stated (D19):** on 11-11 the Pages inventory got pages at your request. Your new frame draws a scroll bar,
  so this look scrolls. `Pages = true` brings the pages back here, and the live Pages look keeps its pages either way.
- **Replaced by your frame, stated:**
  - BACK (bottom-left) → your X top-right; Backspace and pad B still go back.
  - Title PREVIEW → the stage shows the title over your avatar the whole time (D26).
  - The pager → scroll (D19).

## 3. How it will look in Roblox

- **Text:** Luckiest Guy is a Roblox font (`Enum.Font.LuckiestGuy`): INVENTORY, the tabs, card names, the item name,
  the button and the pills import 1 : 1. The description is Rubik Bold in Figma; Roblox has no Rubik, so it becomes
  **Builder Sans Bold** (a little narrower: "the classic" 110 px where Rubik drew 124 px).
  - Outlines are `UIStroke` (Contextual): UNEQUIP 4.5 px #058A62, the count text 2.5 px #0B2A10.
  - The title's dark drop (3, 4 px #2A0C1A 85 %) and the tabs' drop (2, 2 px #1B0B16 80 %) are each a second TextLabel
    underneath, because Roblox has no text shadow.
- **Shapes as pictures:**
  - the tab plates (dark 42 % and white);
  - the close button's rim and plate, the underline, the two dividers;
  - the button's rim (#04FF98 → #3BFFE4) and plate (#11D386 → #29D2B2);
  - your gold selected outline with its 3 px white edge;
  - the check badge, and the count splat (the Map Voting splat, #49F365).

  The plain tiles are Frames with a `UIGradient` (#FCFCFC → #C8C8CB). The bottom strip is a picture, for its slanted top.
- **The selected card** grows from its slot (160 × 176) into your selected frame (204.5 × 222.4, 40.6 px left and 49.4 px up,
  like Card 1 in your frame). The rest card and the selected card are two Frames that cross-fade while both follow one
  growing box. The selected look keeps its own name size (26 px) and picture placement.
- **Locked and empty:** the tile at 30 % and the strip at 60 % let the world show through, and a black Frame at 72 % covers
  the card (`Locked Shade`). A selected locked card keeps your gold outline with a 50 % shade inside it, and no count.
- **The world behind:** the lobby, blurred (`Lighting.BlurEffect` Size 0 → 12 in 0.22 s) under a 22 % navy scrim. This
  replaces the Pages look's opaque red background. Your sky Background is preview only.
- **Centre stage (D9):** a `ViewportFrame` with a `WorldModel` display puppet of your character (`DisplayOptions.Parent = a
  WorldModel`, the old Locker precedent).
  - Emotes: it plays the selected emote through `DisplayPuppet:SetEmote` (re-set to loop). Only you see it: EmoteService
    refuses emotes outside a match.
  - Name tags: it wears the selected title over its head (`TitleRender`).
  - Effects: it plays the selected one once.
  - Crates, boosts and skins: the stage shows their picture instead (a skin on its gun).
  - The videos draw a stand-in R6 figure.

```
UI.InventoryScreen (ScreenGui, DisplayOrder 42, IgnoreGuiInset true, ScreenInsets DeviceSafeInsets, Look = "Tabs")
├─ Scrim (Frame, 1 × 1, #06061A, BackgroundTransparency 0.78)          + Lighting.BlurEffect "InventoryBlur"
├─ Stage (ViewportFrame: WorldModel puppet; or the item picture) + Odds (CONTENTS panel: Title, Row1..5: Rarity, Skins, Bar, Pct)
└─ Tabs (Frame 1920 × 1080, AnchorPoint 0.5 / 0.5, centre, UIScale = min(W / 1920, H / 1080) [× 0.92 console])
   ├─ Header (Title + TitleShadow, Underline, Close (Rim, Plate, X))
   ├─ CategoryTabs (Tab1..5: Dark, White, Label, LabelShadow)
   ├─ Grid (ScrollingFrame; ScrollBar (Track, Thumb) drawn by us)
   │   └─ Card (Rest: Tile, PictureClip (art, Shine), BottomStrip, Name, Count (Splat, Text), LockedShade
   │            Selected: Outline (5 rarity pictures), Picture (Tile, art, Shine, Strip, Name, Shade), Count, Badge)
   ├─ ItemInfo (DividerTop, Name, Description, Contents pill, DividerBottom)
   ├─ Amounts (Chip x1 · x5 · max) | Inspect pill · Action (Rim, Plate, Label)
   ├─ Wallet (Coins, Gems: Icon, Value, Plus)
   └─ Fx (toast)
```

**Copy fixes** (the frame's names are another game's, D20):

| In the frame | Becomes | Why |
|---|---|---|
| DEFAULT DANCE "the classic" | the live **Dance** (the game's six: Wave · Cheer · Dance · Point · Laugh · Salute) | D15 |
| RATDANCE · 6-7 | stand-ins for new emotes, until emotes are items | D15 |
| a locked card's line | where it comes from: "Comes from the Koi Crate", "A Missions reward (tier 16)" | D8 |
| Tabs ALL / CRATES / EFFECTS / EMOTES / NAME TAG | kept as you named them | 11-17 |

## 4. The screen, element by element

✅ live · 🆕 small client work · 🔧 a new system. Citations and file names are in `code_map/CODE_MAP.md`.

| Element | Game field / system | Default · range | Status |
|---|---|---|---|
| The screen | `UI.InventoryScreen` (DisplayOrder 42, Pop, UiOpen / UiClose, OpenWipe on); a new `Look = "Tabs"` branch in the dispatcher; Pages stays the rollback | Look "Pages" today | ✅ · 🆕 the look |
| Open / close | lobby INVENTORY → LobbyFlow "Inventory"; Back = CloseCard → HandleBack → Back (Backspace, pad B) | — | ✅ · 🆕 the X top-right |
| Tabs | the V1 look's tab filter is the precedent (`SetTab`); Q / E + LB / RB already reach the Inventory (CAS 3050), where they turn pages today | 5 tabs | 🆕 |
| CRATES: crates | CrateConfig: Cosmic Vault (Epic, 6,000) · Koi (Legendary, 5,000) · Neon Arcade (Uncommon, 3,000) · Street Paint (Common, 1,500); profile `Crates` | 0..999 each | ✅ |
| CRATES: boosts | ConsumableConfig: 2× XP Boost, 2× Coin Boost (30 min a use, 10 h cap), Quest Reroll; all Rare; profile `Consumables` + `Boosts` | 0..999 each | ✅ (in CRATES: D27) |
| OPEN | `RequestOpenCrate { CrateId, Count 1..10 }` → the crate frame → back here with the count punched | x1 · x5 · max ≤ 10 | ✅ · 🆕 the chips |
| USE | `RequestUseItem { ItemId }`; ×N = 3 at once then 1.05 s apart | — | ✅ · 🆕 the chips |
| CONTENTS | CrateConfig tier odds (Koi 6 / 11 / 18 / 30 / 35 %) + owned per tier; on since 11-12 (audit D5) | 5 rows | ✅ data · 🆕 the pill + panel |
| EMOTES | EmoteConfig: six procedural emotes (Wave 2.4 s · Cheer 2.2 · Dance 4.8 · Point 1.8 · Laugh 2.6 · Salute 2.2), everyone's, wheel in matches only (B / d-pad down / touch EMOTE) | 6, fixed | ✅ list · 🔧 own / lock / equip |
| EFFECTS | nothing to own: the death goo burst, coin drop and MVP show are one look for everyone | — | 🔧 the whole tab |
| NAME TAG | Titles: 23 + Developer, rarities Common · Rare · Epic · Legendary · Mythic (no Uncommon); `OwnedCosmetics`, `EquippedTitle`; EQUIP = `RequestEquipTitle` (live 11-12); shown over heads in matches, in TAB rows, over lobby walkers | 0..23 | ✅ |
| UNEQUIP | the servers already take `TitleId = ""` and `SkinId = "Default"`; the Inventory never sends them (equipPlan refuses "", EQUIPPED takes no press) | — | 🆕 client only |
| Skins (ALL) | ItemCatalog.Skins (50, one copy each); EQUIP = `RequestWearSkin`; INSPECT = the try-out room (`OpenShowroom`) | ≤ 50 | ✅ |
| ALL | the Pages list (crates, boosts, skins newest first, titles best rarity first) + the new kinds | ≤ 80 (+6 emotes) | ✅ · 🆕 new kinds |
| Rarity | crates, skins, titles and boosts have one; emotes and effects none. Card faces / plates: Common #E9E9E9 / #4D4D4D · Uncommon #01F511 / #44BE5A · Rare #0192F5 / #4467BE · Epic #BC01F5 / #7844BE · Legendary #F58F01 / #C58C3C (your gold outline = the Legendary plate) | — | ✅ |
| Locked cards | new: the Inventory only ever listed what you own. Lists exist for crates (4), boosts (3), titles (24; only Fresh Ink and Tidal Wave have a source), skins (50, with source lines) | — | 🆕 |
| Count splat | the Pages count splat ("x7"), on every card since 11-11 | — | ✅ |
| Shines | CardShine: Legendary 0.8 s pass every 2 s; NEW once + `RequestMarkSeen` | — | ✅ |
| Centre stage | a `WorldModel` display puppet in a `ViewportFrame` + `SetEmote` (local) | — | 🆕 (emote poses on an unarmed puppet not checked yet) |
| Wallet | the lobby's coin + gem pills, "+" → `ShopController:OpenAtPacks()` | — | ✅ |
| Sounds | UiHover · UiClick · UiConfirm · UiBack · UiError · UiOpen · UiClose (`UiFx.Button`) | — | ✅ |

**Pins to respect:**
- 27 ScreenGuis: reuse InventoryScreen, no new one.
- 19 request validators: each new remote adds one, plus Types.Net and a RemoteFuzz template.
- Profile schema v15: a new top-level field (emote slots, effects) means v16 plus a migration step.
- LobbyController is at 195 of 200 top-level locals: new state goes in tables.

## 5. Motion: every tween

Pace: every control ≤ 300 ms; cards 35 ms apart; the open is done ≈ 0.6 s after the wipe. "+0.10" is a delay.

| # | Moment | What moves | TweenInfo |
|---|---|---|---|
| **M1** | **Open** (at the wipe's `OnReveal` + 0.05 s) | world behind | blur 0 → 12 + scrim, 0.22 Quad Out |
| | | title · underline | +0.05: Y −14 → 0, 0.15 Cubic Out + fade · +0.08: width ×0.6 → 1, 0.18 Cubic Out + fade |
| | | close | +0.10: UIScale 0.6 → 1, 0.18 Back Out + fade 0.12 |
| | | tabs | +0.08 + 0.04·i: Y −12 → 0, 0.15 Cubic Out + fade |
| | | cards (reading order) | +0.18 + 0.035·i: Y +16 → 0, 0.15 Cubic Out + fade; the selected card grows into your outline (from 70 %, 0.18 Back Out, +0.06); the check pops 0 → 1, 0.24 Back Out (+0.12) |
| | | dividers · name · line | +0.20 / +0.26: grow from the left (0.4 → 1, 0.20 Cubic Out) + fade · +0.24: the name fades 0.15 · +0.28: the line 0.15; the info slides X +30 → 0, 0.18 Cubic Out (+0.20) |
| | | button · pills · chips | +0.34 / +0.36: UIScale 0.8 → 1, 0.18 Back Out + fade 0.12 |
| | | wallet | +0.10 + 0.04·k: Y +18 → 0, 0.16 Cubic Out + fade |
| | | centre stage | +0.15: fade 0.16 + UIScale 0.9 → 1, 0.24 Back Out; the emote starts |
| **M2** | **Tab** (click, tap, LB / RB, Q / E) | the tab | M4 squash; the white plate cross-fades 0.12 Quad Out; the label white ↔ #080B4A |
| | | cards | fold out (fade + Y +10, 0.09 Quad In, 15 ms apart); then the tab's cards rise (Y +16 → 0, 0.15 Cubic Out, 35 ms apart); the check pops (0.24 Back Out) |
| | | selection | the tab's equipped item is selected (M5); ALL and tabs with nothing equipped select their first card |
| **M3** | **Hover / pad focus** | a card | UIScale +5 %, 0.10 Quad Out; **your outline pops over it** (it leans 40 % toward the selected look, 0.22 Back Out; leave 0.10 Quad Out; switch `SelectPop`) |
| | | tabs · button · pills · X | +6 % / +5 % / +6 % / +7 %, 0.10 Quad Out; leave 0.10. No ink. Empty slots don't react |
| **M4** | **Press** (every control) | it | UIScale −6 % in 0.06 Quad In, back 0.14 Back Out |
| **M5** | **Select a card** (click, tap, A) | the old card | back to its slot, 0.14 Cubic Out |
| | | the new card | grows into your gold outline (204.5 × 222.4), 0.18 Back Out; rest look out, selected look in (both ride one box) |
| | | item info | the name rolls (out 0.09 Quad In, in 0.14 Cubic Out); the line fades in 0.12 (+0.06) |
| | | button · pills · chips | the label rolls + a bump (+8 %, 0.16). Locked: it hides (fade + UIScale 0.8, 0.12 Quad In). What only this kind has pops in (UIScale 0 → 1, 0.28 Back Out, +0.12): CONTENTS (crates), INSPECT (skins), the amounts (stacks, 40 ms apart) |
| | | centre stage | emotes: the avatar starts that emote (a locked one too, as a preview); tags: your name in that look over its head; effects: plays once; crates, boosts, skins: the avatar fades 0.12 and the picture pops (0.85 → 1, 0.24 Back Out, +0.06) |
| **M6** | **EQUIP** (button, X) | button | M4; the label rolls to UNEQUIP + a bump; optimistic (a refusal rolls it back with M16's shake and a notice, as today) |
| | | check | +0.08: leaves the old card (UIScale → 0, 0.12 Cubic In), pops on the new one (0 → 1, 0.24 Back Out) |
| | | stage | the emote starts / the tag pops over the head (0.6 → 1, 0.24 Back Out) / the effect plays |
| **M7** | **UNEQUIP** | check · label · stage | the check pops off (0.12 Cubic In); the label rolls to EQUIP; the avatar goes back to idle / the tag shrinks away (0.12) |
| **M8** | **Locked** | button | hidden (M5); nothing to press. The card's shade stays; its line says where it comes from |
| **M9** | **OPEN** (crates) | button · hand-off | M4; your crate opening takes over (today's crate frame, or the crate-opening plan once built). Back here, the stack counts down by the chosen amount (x7 → x6) with a bump (+8 %, 0.20), and the chips re-fit (x1 x5 x6) |
| **M10** | **USE** (boosts) | count · toast · chips | M4; +0.12 the count rolls (x2 → x1) with a bump; +0.20 the toast "2× XP · 30 MIN" (in 0.18, holds 2.4 s, out 0.16); amounts no longer usable fold away (fade + UIScale 0.8, 0.12 Quad In) |
| **M11** | **Close** (X, B, Backspace) | cards | fold up bottom-first: fade + Y −10, 0.09 Quad In, 20 ms apart |
| | | everything | then every group fades 0.20 Cubic In (a toast still up goes with it); blur and scrim 0.22; the lobby HUD returns, no wipe |
| **M12** | **Focus ring** (gamepad) | the ring | glides 0.12 Cubic Out; the focused card wears M3 |
| **M13** | **Scroll** (the grid) | cards · bar | momentum 0.45 Cubic Out per flick / wheel notch; soft ends; the thumb follows (its height = visible ÷ all rows) |
| **M14** | **CONTENTS** (crates; pill, Y) | pill · stage | M4; the pill turns white; the crate picture fades 0.12 and the odds panel pops (0.92 → 1, 0.20 Back Out, +0.06); rows drop in 35 ms apart (Y −10 → 0, 0.15 Cubic Out); each bar fills to its share 0.30 Quad Out. Again (or selecting another card) folds it (0.12 Quad In) and the picture returns |
| **M15** | **Amounts** (chips) | chips | pop in with the stack (0.28 Back Out, 40 ms apart); a press: M4 + the chip turns white (the others dark) |
| **M16** | **INSPECT** (skins; pill, Y) | pill · hand-off | M4; +0.15 the SPAWN wipe in the skin's rarity colour → your try-out room (unchanged); back on this card |
| **M17** | **Shines** | Legendary cards · NEW cards | a white 20° band passes in 0.8 s (linear), every 2 s on owned Legendary cards; once on a NEW card when it first shows, then `RequestMarkSeen` |

**Roblox shape:** one `InventoryTabsMotion` module holds this table as data, next to `InventoryMotion.Pages`
(`T.<Moment>.<Part> = { Time, Style, Dir, Delay, Stagger, From, To }` + `tween` / `at` / `bump`). Its switches are gui
attributes:

| Switch | Default |
|---|---|
| `SelectPop` | true |
| `OutlineByRarity` | false |
| `AvatarStage` | true |
| `CountOnAll` | true |
| `Shine` | true |
| `Contents` | true |
| `Pages` | false |
| `InkFx` | false |

Cards fade with the `fadeTree` helper (each descendant's transparency, no CanvasGroups, so text stays crisp).

```lua
-- InventoryTabsMotion.T.Open.Cards    = { Time = 0.15, Style = "Cubic", Dir = "Out", Delay = 0.18, Stagger = 0.035, From = 16 }
-- InventoryTabsMotion.T.Select.Grow   = { Time = 0.18, Style = "Back",  Dir = "Out" }                 -- slot → your outline
-- InventoryTabsMotion.T.Hover.Pop     = { Time = 0.22, Style = "Back",  Dir = "Out", To = 0.4 }       -- SelectPop
-- InventoryTabsMotion.T.Equip.Check   = { Time = 0.24, Style = "Back",  Dir = "Out", Delay = 0.08, From = 0 }
-- InventoryTabsMotion.T.Contents.Rows = { Time = 0.15, Style = "Cubic", Dir = "Out", Delay = 0.12, Stagger = 0.035, From = -10 }
local function tween(obj, spec, goal, delay)
	local info = TweenInfo.new(spec.Time, Enum.EasingStyle[spec.Style], Enum.EasingDirection[spec.Dir], 0, false, delay or 0)
	local tw = TweenService:Create(obj, info, goal); tw:Play(); return tw
end
```

### 5a. Effects

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | **SPAWN splat wipe** (10-13, Speed 3 since 11-06) | INVENTORY from the lobby; INSPECT to the try-out room | `UiScreens.OpenWipe`; M1 starts at `OnReveal` |
| E2 | **The lobby behind** | blur + scrim while the screen is open | `Lighting.BlurEffect` Size 0 → 12 + a scrim Frame, 0.22 Quad Out |
| E3 | **The selected card** | your gold outline, the card grown 1.28× | two Frames cross-fading inside one growing box (Back Out) |
| E4 | **Locked / empty** | blacked out and see-through | tile 30 %, strip 60 %, black 72 % (selected: 50 %) |
| E5 | **Pop and squash** | presses, the check, the button, the pills, the chips, the tag | UIScale tweens (a sine bump) |
| E6 | **Label roll / count** | the item name, the button label, x7 → x6 | two TextLabels in a clip; the count tween |
| E7 | **Centre stage** | your avatar doing the emote / wearing the tag / playing the effect; the crate, boost or skin picture | `ViewportFrame` + `WorldModel` + `SetEmote` (re-set to loop), no camera motion |
| E8 | **Toast** | "2× XP · 30 MIN" | a dark pill, in 0.18, out 0.16 |
| E9 | **Focus ring** | gamepad | white 4 px ring + soft glow, glides 0.12 s |
| E10 | **UI sounds** | hover, click, select, tab, equip, unequip, open, use, close | UiHover / UiClick / UiConfirm / UiOpen / UiClose |
| E11 | **Shines** | owned Legendary cards (every 2 s), NEW cards (once) | `CardShine` (live) |
| E12 | **Count splat** | crates, boosts, skins, titles | the Map Voting splat picture (#49F365) + a TextLabel, turned −10° |
| E13 | **Odds panel** | CONTENTS over the stage | a dark panel with five rows; bars are Frames scaled on X |

Left out on purpose:
- every ink effect (click splats, corner splats, droplets): D3, your 11-17 removal on WEAPONS;
- idle motion on the UI (no pulsing selected card, no bobbing tabs);
- bounces on whole panels;
- any border animation (your 11-02 undo);
- dots on the tabs (you removed them 11-17).

## 6. Scaling: PC, console, tablet and phone

The board is your frame at 1920 × 1080, AnchorPoint 0.5 / 0.5, centred, `UIScale = min(W / 1920, H / 1080)`; the world behind
always fills the screen. The device modes are the live `InventoryLayout.mode` (PC · Wide · Console · Tablet · Phone).

| Device | Layout | What changes |
|---|---|---|
| PC 16:9 | the board at 100 % | — |
| Ultrawide 21:9 / 32:9 | the board centred at full height | the blurred lobby fills the sides, no bars |
| Tablet 4:3 (touch, ≥ 500 pt tall) | the board at 0.556 (1024 × 768) | the tabs (26 pt tall) get invisible 44 pt hit frames; the line a step bigger (27 px → 14 pt); cards are 89 × 98 pt (fine) |
| Phone (touch, < 500 pt tall) | one screen on 844 × 390 pt (see below) | the grid scrolls with momentum; Roblox's top bar keeps its corner |
| Console / TV | the board × 0.92 (title-safe) | pad glyphs (LB / RB on the tabs, X on the button, Y on CONTENTS / INSPECT, B on X); the focus ring |

**The phone layout, top to bottom:**
- the title (50 %) and X (62 %, a 44 pt hit frame) on top;
- the tabs (72 %, 44 pt hit frames) under them;
- the grid on the left at 80 % (cards 98 × 108 pt, names 14 pt);
- your avatar in the centre (50 %);
- the item info on the right (62 %, the line 30 px = 14 pt), with the wallet in one row under it (55 %);
- the amounts above the button, and the button bottom-right (70 %).

**Gamepad graph:**
- On open, the focus ring sits on the selected card.
- ◀ ▶ ▲ ▼ move through the cards; empty slots are skipped.
- ▲ from the top row reaches the tabs (◀ ▶, A switches).
- ▶ from the right column reaches the amounts, then the button.
- **A** selects, **X** does the action (EQUIP / UNEQUIP / OPEN / USE) from anywhere, **Y** opens CONTENTS / INSPECT.
- **LB / RB** switch tabs (the live `CycleTab`, also Q / E on a keyboard). **B** closes CONTENTS first, then the screen.
- ContextActionService runs at the lobby's priority, 3050.

**Touch:** a press registers on touch-down; a tap selects; the grid drag-scrolls with momentum and soft ends; the avatar
doesn't spin (no drag on the stage, D9).

## 7. Building it (when you say go)

1. **Import** with `figma-roblox-ui-import --board` from NewInkShot GROUP `2214:1093` (1920 × 1080) into
   `UI.Drafts.InventoryScreen_Tabs`. The Background and the "World (preview only · D9)" group are preview only (the world
   draws behind; a ViewportFrame draws the stage). The wallet, pills, chips, odds panel and count splat have Figma layers
   since the ★ picks (11-17); the states are hidden at rest and the binder shows them per item.
2. **A new binder** `InventoryScreenTabs` behind the InventoryScreen dispatcher (`Look = "Tabs"`). It keeps the binder API
   that InventoryController and LobbyController rely on (SetState / PlayEntrance / Step / OpenCard / CloseCard / HandleBack
   / SetTab / CycleTab / PunchCount / SetDevice …). The Pages look stays the rollback (`Look = "Pages"`). No new ScreenGui
   and no new remote for the ✅ / 🆕 parts.
3. **`InventoryTabsMotion`** (§5 as data) and **`InventoryLayout.tabs`** (the phone one-screen layout, tablet hit frames,
   console 0.92), next to `InventoryLayout.pages`.
4. **🆕 small work:**
   - the tab filter and the orders (D4, D5); empty slots; the locked look and its lines (D8);
   - the action per kind, with UNEQUIP sending `TitleId = ""` / `SkinId = "Default"`;
   - the chips, the CONTENTS panel, INSPECT, the wallet;
   - the centre stage puppet; the blur + scrim; the toast; CycleTab → tabs.
5. **🔧 systems** (D15), each its own plan. Each needs a catalog, ownership, an equipped field (schema v16 + a migration
   step), a request (19 → 20 validators) and a renderer:
   - **EMOTES as items**: wheel slots and new emotes, with the wheel reading your slots;
   - **EFFECTS**: FXController's death burst reading the killer's choice.
6. **Go live** with `roblox-ui-go-live` (swap.lua / rollback.lua, specs, a live playtest).
7. **Checks:**
   - the importer's 11 screen sizes;
   - Studio device emulation (phone, tablet, console) and a real pad;
   - Tests.Inventory, Titles, Crates, Audit/Lobby/CrateOdds, UIKit Contracts / OpenWipe, Lobby.LobbyFlow, plus a new
     InventoryTabs spec;
   - your Player (Reduce Motion is on there and must change nothing).

## 8. Decisions (all ★ chosen 2026-11-17; the videos and your frame show them)

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| D1 | Where does this screen go? | ★ A new look in `UI.InventoryScreen`, `Look = "Tabs"`; the live Pages look (11-12) stays the rollback (`Look = "Pages"`) | replace Pages outright; park this frame |
| D2 | The pace | ★ every control ≤ 300 ms, the open ≈ 0.6 s after the wipe (the measured menu pace, as WEAPONS) | the ink's quarter pace for everything (slow) |
| D3 | Ink effects | ★ none on this screen (your 11-17 "Remove the ink splats" on WEAPONS; `InkFx = false`) | the menus' ink set: a click splat at a bar's left end in its own colour (your 11-04 rules) |
| D4 | What ALL shows | ★ everything you own in your 11-11 order (crates by value, boosts, skins newest first, titles best rarity first), then emotes and effects; no locked items | everything, locked included; ALL = crates only |
| D5 | Order in a category tab | ★ what you own in that live order, then locked (rarest first), then the empty slots; each tab opens on its equipped item | equipped first; hide locked items |
| D6 | Empty placeholder slots | ★ fill the last row, never fewer than two rows (your 11-16 placeholders); they don't react and the pad skips them | no empty slots; always three rows |
| D7 | The outline's colour | ★ your gold (= the Legendary plate) marks the selection on every card, like WEAPONS' gold slot | `OutlineByRarity = true`: the outline in the item's rarity (your five variants match the game's plates) |
| D8 | Locked items | ★ show what has an in-game source (crates and boosts: no, D28; titles: Fresh Ink, Tidal Wave; skins: their crate), selectable: your avatar previews it, no button (your 11-04 rule), the line says where it comes from | show every catalog item (21 titles would read "not available"); not selectable |
| D9 | Centre stage | ★ a `ViewportFrame` display puppet of your character: the emote on loop (local only), the title over its head, the effect once; crates, boosts and skins show their picture | your own lobby walker with camera framing (heavier, the menu camera holds still); nothing (your frame's empty middle) |
| D10 | The action button | ★ one button in your teal for every action: EQUIP · UNEQUIP · OPEN · USE; hidden when locked | a colour per action (green EQUIP, teal UNEQUIP, gold OPEN) |
| D11 | OPEN | ★ hands over to your crate opening (today's crate frame; the crate-opening plan once built); back on this card with the count down | open inside this screen |
| D12 | Counts (your 11-11 ask) | ★ the green count splat on crates, boosts, skins and titles ("x1" on one-of-a-kind things); none on emotes or effects (your frame draws none) and none on locked cards | plain "x7" text, no splat; counts on stacks only (reverses 11-11) |
| D13 | The description font | ★ Builder Sans Bold (Roblox has no Rubik) | FredokaOne |
| D14 | Weapon skins (your 11-11 D2) | ★ kept: skins sit in ALL, newest first, with INSPECT and EQUIP / UNEQUIP; WEAPONS keeps its own SKINS view | a SKINS tab here (a 6th tab); skins only on WEAPONS (reverses 11-11, switch `Skins = false`) |
| D15 | EMOTES and EFFECTS (no ownership exists) | ★ EMOTES now: your six (Wave · Cheer · Dance · Point · Laugh · Salute; DEFAULT DANCE = Dance) with the preview (🆕); then 🔧 emotes as items: wheel slots, new emotes from crates / Missions shown locked, EQUIP = onto your wheel. EFFECTS: 🔧 its own plan (your splat burst = what your victims burst into); until then the tab shows GOO BURST, today's burst, equipped, and nothing locked | hide EFFECTS until its system exists; build both systems first |
| D16 | NAME TAG | ★ = your titles (renamed 10-12); the tab keeps your 11-17 word "NAME TAG"; cards show your name in each look; UNEQUIP = no title | label the tab TITLES (your 10-12 rename) |
| D17 | Gamepad | ★ LB / RB tabs (the live `CycleTab`), the arrows through the cards, A select, X the action, Y CONTENTS / INSPECT, B close (CONTENTS first) | a bumper per row |
| D18 | Phone | ★ one screen: grid left at 80 %, your avatar centre, the item right with the wallet under it, amounts over the button; 44 pt hit frames on the tabs and X | two panes with a toggle |
| D19 | Scroll or pages (reverses your 11-11 pages) | ★ scroll, as your frame draws a scroll bar (`Pages = false`) | pages of 9 with the Pages look's pager (`Pages = true`) |
| D20 | Copy | ★ the game's own names: Dance for DEFAULT DANCE; RATDANCE / 6-7, CONFETTI / GRAVESTONE stay stand-ins until D15's systems exist | keep the other game's names |
| D21 | New things | ★ shine once (your 11-11 Pages pick), no NEW badge | a NEW badge |
| D22 | Hover | ★ your 11-11 pop: the outline pops over the hovered card (`SelectPop`) | hover only grows the card |
| D23 | Coins and gems | ★ keep the lobby's coin + gem pills bottom-left, "+" → the Shop's packs (as the Pages look) | hide them (the lobby shows them after close) |
| D24 | CONTENTS (your 11-12 audit call) | ★ a blue CONTENTS pill at the item line's right end on crates; the odds open over the stage | a second button beside OPEN; a small "i" on the card |
| D25 | Amounts (your 11-04 rule) | ★ chips beside OPEN / USE with only the usable amounts (x1 · x5 · max ≤ 10), x1 chosen; they fold when they stop being usable | OPEN opens one; a stepper |
| D26 | INSPECT / PREVIEW | ★ skins keep INSPECT (your try-out room) as a pill beside the button; a title's PREVIEW is the stage itself | keep a PREVIEW pill for titles too |
| D27 | Boosts (no tab in the frame) | ★ in CRATES, after the crates (both are things you spend) | ALL only; a 6th tab |
| D28 | An emptied stack (your 11-04 D12) | ★ its card leaves and the rest slide in; crates and boosts you have none of don't show locked | show it locked with where to get it |
| D29 | BACK | ★ retired: your X top-right does the same; Backspace and pad B still go back | keep a BACK button bottom-left |

## 9. Files

- `code_map/CODE_MAP.md`: the read-only map of the live code. `source/` is empty (no recording this round).
- `preview/inventoryv3.js`: the engine. It holds `IV.build`, the layouts, the cards (rest + selected looks on one growing
  box), the R6 avatar stand-in, the odds panel, the chips, the wallet, motions M1–M17, the wipe and the device frames.
- `preview/inventoryv3.css`, `preview/demos.js`, `preview/record.html`.
- `preview/art/`:
  - the frame's exports, one per layer (17 Nov), `art/figma/frame_full.png` (the whole frame, first round) and
    `art/figma/frame_picks.png` (with the ★ picks);
  - from the WEAPONS and Pages plans: the lobby captures, crate and boost pictures, three skin renders, the Map Voting
    splat, and the coin and gem icons.
- `kit/`, `tools/render_videos.sh` (`VIDEO_PORT=9211`), `tools/cmp.py` (frame vs preview), `tools/plan2html.py` (the page
  = `page/head.html` + this PLAN.md).
- `videos/` (with posters); `page/index.html` and `page/stills/`. The page: https://claude.ai/artifact/R8KEpcVSxNoEFn3cu1hSQg
- Archives: `videos/v1_before_picks/` and `page/stills_before_picks/` (the first round, before the ★ picks).
- `work/figma_up/`: the pictures uploaded onto the picks' Figma layers; `work/picks_check/`: the Figma exports and checks.
- **Ports:** 9211 (videos) / 9212 (stills, page checks).
- **Checks:**
  - first round: your frame vs the preview's `figma_check` still, mean difference **0.45 / 255**;
  - with the ★ picks: your frame vs `figma_picks`, **1.27 / 255** inside the window (`page/stills/figma_vs_preview.jpg`;
    before / after in `page/stills/figma_picks.jpg`, the hidden states in `page/stills/figma_states.jpg`).
