# WEAPONS (Weapon Loadout) in Roblox: look, motion and scaling plan

**BUILT + LIVE in WIP (2026-11-17)**: `StarterGui.UI.WeaponsScreen` is this frame (Design "Loadout"; binder
`LobbyController.Screens.WeaponsScreenLoadout`); live playtest passed 2026-11-18. The FinalWeapons screen it replaced was
parked as `Drafts.WeaponsScreen_FinalV3`, then **deleted 2026-11-18 at the user's request** (no rollback left). Record:
`build/CHANGES.md`. Not published (publishing is the user's call).

2026-11-17 · the plan (written before the build). **★ picks applied 2026-11-17** (the user: "Add the ★ picks"):
every D1–D23 recommendation is now the choice, and the Figma frame holds them (see "★ picks applied" below).
**Ink splats removed 2026-11-17** (the user: "Remove the ink splats within the plan"): no ink anywhere on this screen; see
"Ink splats removed" below.

The user: "Now look at the Weapons Frame and Create a detailed plan using the plan Skill, make sure to include videos of how
it'll look within game. 1. Make sure everything is scaled Correctly for Mobile, Console, and PC 2. Make sure all the buttons
are tweened, animated, and added effects 3. Add the ink splats to the frames."

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → page **NewInkShot** `2214:918`):
- GROUP **"Teleporting"** `2214:919` = the WEAPONS screen, 1920 × 1080: Background (preview only), Group 550 `2214:921`
  (Loadout Tabs `2227:3050`, Weapon Thumbnails `2214:935`, Weapon List `2214:962`, Weapon Info `2228:3071`, Server Status
  `2214:1074`, Skins Button `2214:1083` = the SKINS / CHARMS / WRAPS bar), Title `2214:1091`, Title Underline `2214:1092`,
  Close Button `2226:3045`.
- History: built 11-16 from another game's armory screenshot (`reference/weapon_loadout_screen/NOTES.md`); your edits since:
  the slanted white + gold selected slot (11-16), CHARMS / WRAPS, Fredoka EQUIPPED, the red close button, the title.
- First round: Figma unchanged. **11-17 ★ picks:** the frame now holds the picks (copy, game pictures, PREVIEW, star, coins,
  the world behind), listed in "★ picks applied" below. Its splats were removed again the same day ("Ink splats removed").

**Motion reference:** no recording came with this request, so the pace is the one measured for FinalSettings, Missions,
Shop, Inventory and FinalWeapons (§1).

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with the frame's own art and Luckiest Guy / FredokaOne):

| Video | What it shows |
|---|---|
| `tour.mp4` (17.2 s) | Lobby → LOADOUT → the SPAWN wipe → the open → select a gun → EQUIP → a locked gun → BUY → slot switch → loadout 2 → SKINS → WRAPS (SOON) → close back to the lobby |
| `tour_halfspeed.mp4` (34.4 s) | The same at half speed, to read every tween |
| `controls.mp4` (16.6 s) | Hover on each control, press, not enough coins, equip, FAVORITE, SKINS → WEAR, loadout 3, UTILITY (the grenade's own stat words), PREVIEW → the Test Range wipe |
| `console.mp4` (13.6 s) | TV, 92 % title-safe, pad glyphs, the focus ring, ▼ A X, RB / LB slots, RT loadouts, Y skins, B back / close |
| `phone.mp4` (12.6 s) | A phone in its frame: lobby → LOADOUT → the three-column phone layout, taps on rows, EQUIP, BUY, slots, tabs, SKINS, close |
| `scaling.mp4` (13.0 s) | The same screen on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and a TV |

Every number in this plan is the value the videos use. Re-rendered without ink on 11-17; the videos with ink (all seven,
including the retired `ink.mp4`) are in `videos/v1_with_ink/`.

## Ink splats removed (2026-11-17, the user: "Remove the ink splats within the plan")

Every ink splat and droplet is out of this plan: the preview, the videos, the stills and your Figma frame. Removed at your
request; don't add back unless asked.

- **On the frames:** I1, the four green corner splats behind the panels, and I2, the open tab's white splat. In Figma their
  layers are deleted: groups `2241:10` and `2241:19` and the splat `2241:20` (19 layers); the frame stays exactly
  1920 × 1080.
- **On presses:** I3, the splat at a bar's left end (rows, EQUIP / BUY, PREVIEW) and in the middle of squares (tabs, slots,
  the bar's icons, X).
- **While selected:** I5, EQUIP / BUY wearing their splat under the pointer or pad focus (your CLAIM / TEST exception).
- **Droplets:** I4 (the check's green drops), I6 (BUY's yellow splat and drops; the grey "not enough coins" splat and
  drops), I7 (the unlock drops), and the tab, slot, star, PREVIEW and close drops.
- **I9:** the ink drying with the close, and the ink video (`ink.mp4`).

Nothing replaces them: the press squash (M5), the hover / focus grow (M4), the pops, counts, rolls and the deny shake already
carry each moment. The open loadout tab shows itself by its white tab, as your frame draws it.

**Kept, because they are wipes, not splats on the frames:** the SPAWN splat wipe when WEAPONS opens (your 10-13 menu rule,
Speed 3 since 11-06) and PREVIEW's hand-off wipe to the Test Range (D20). Say "remove the wipe too" to take those out.

**Switches** (Roblox: attributes on `WeaponLoadoutMotion`; preview: `WL.INK`, `WL.SPLATS`, `WL.SELSPLAT`): `InkFx = false`,
`CornerSplats = false`, `EquipSelectSplat = false`. **Archived:** the videos with ink in `videos/v1_with_ink/`, the stills
with ink in `page/stills_before_ink_removed/`, this plan before the removal in `work/PLAN_before_ink_removed.md`; the splat
art stays in `preview/art/ink/`, `preview/art/tex/` and `work/figma_up/`.

## ★ picks applied (2026-11-17, the user: "Add the ★ picks")

Every ★ in §8 is now the choice. The videos already showed the ★ choices, so the picks changed nothing in them (they were
re-rendered later the same day, without ink). What changed is your Figma frame (NewInkShot › Teleporting `2214:919`, still exactly 1920 × 1080; your layer names
kept, my placeholder layers renamed to what they now hold):

| Part | In the frame now | Decisions | Layers |
|---|---|---|---|
| Rows | ASSAULT RIFLE (selected, the Ink AK's picture) · BURST RIFLE (green) · SHOTGUN (teal) · SNIPER (purple, the sniper's render); the 5th card is **hidden, not deleted** ("Row · Spare (hidden · PRIMARY holds 4 guns)") | D3, D4 | `2214:998`, `2214:1006`, `2214:1016` (hidden), picture `2214:984` |
| Slots | the game's renders: Ink AK · Ink Pistol · Ink Grenade ("Thumb 1 · Primary …", "Thumb 2 · Secondary …", "Thumb 3 · Utility …") | D5 | pictures `2214:946`, `2214:954`, `2214:960` |
| Title card | INK AK; "Full-auto, no recoil: six body hits splat. Outrange shotguns; stay out of sniper lanes."; the FAVORITE star (outline, #8A8A90) on its corner | D4, D8, D12 | `2228:3082`, `2228:3083`, star `2241:36` |
| Ring | tier **2**, **140 / 150** kills, the arc at 93 % ("Progress Arc (93%)") | D6 | `2228:3086`–`2228:3090` |
| Stats | 34 · 30 · 64 · 600 · 1.6s (right edges kept) | D7 | `2228:3103` … `2228:3115` |
| Ink | ~~four green corner splats behind the panels; the open tab's white splat~~ **removed 11-17 at your request** (see "Ink splats removed") | D17, D18 (moot) | deleted: `2241:10`, `2241:19`, `2241:20` |
| PREVIEW | the white pill with ▶ under the gun | D11 | `2241:30` |
| Coins | the lobby's counter, 2,400, bottom-left | D13 | `2241:34` |
| SOON | bubbles over CHARMS and WRAPS, **hidden at rest** | D15 | `2241:39`, `2241:42` |
| The world behind | "World (preview only · D19)": the blurred lobby, the 22 % scrim, the 3-D Ink AK and its shadow, above your Background (kept, untouched) | D19, E8 | `2241:25` |

Unchanged on purpose: EQUIPPED (D9: your frame already draws it), your gold selected slot (D23), the title, bar, close and
server line. The Burst Rifle row stays drawn locked (a template row; the videos' demo profile owns it to show EQUIP).

**Check:** the Figma export with the picks (`work/figma_picks.png`) against the preview's `figma_picks` still (the same state):
mean difference **1.8 / 255**. After the ink removal (`work/figma_noink.png`): again **1.8 / 255** (text anti-aliasing, the
slot pictures a few px apart). Side by side: `page/stills/figma_picks_vs_preview.jpg` (no ink).

**Still yours to draw in Figma:** D5's ABILITY tile (a 4th tile in the slots row) and D15's own CHARMS and WRAPS icons (they
show your SKINS blaster for now).

## 1. The pace (no recording this time: the measured menu pace)

The user's Mamba recording (2936 × 1834 at 60 fps, 11.25 s), measured frame by frame for FinalSettings on 11-02 and reused
by Missions, Shop, Inventory and FinalWeapons (`reference/final_weapons/PLAN.md` §1):

| Moment | What happens | Measured |
|---|---|---|
| A screen of cards arrives | content swaps in 1–2 frames; cards fade in one by one with a small rise | 33–66 ms apart, ≈ 150 ms each |
| Rows of a list | top to bottom | ≈ 33 ms apart, ≈ 130 ms each |
| A menu opens | tabs slide in; the panel fades up; rows drop in; buttons come last | 50 ms apart; 200 ms; 35–50 ms apart; ≈ 0.6 s in all |
| Hover a button | it grows and its glow brightens | ≈ 5 %, ≈ 100 ms |
| Close | the menu fades out | ≈ 100–150 ms |

It never bounces whole panels, never loops, never moves on its own. **Pace rule (D2):** every control tween ≤ 300 ms; the
whole open ≈ 0.75 s after the SPAWN wipe. (Ink, which ran at its own quarter speed, is removed: see "Ink splats removed".)

## 2. Your earlier picks this plan keeps

- **10-13:** opening a menu plays the SPAWN splat wipe; closing has no wipe. **11-06:** menus at Speed 3, Hold 0.1 (≈ 0.8 s
  from click to open).
- **10-12:** Reduce Motion is ignored game-wide; every motion here plays for everyone.
- **10-29 / 10-30:** skins are worn per gun (`SkinByGun` + `RequestWearSkin`): the SKINS button opens exactly that.
- **10-12 (crates):** no Mythic: the five rarity tiers.
- **11-02 → 11-04, the menus' ink set:** `InkFx` at Size 0.6, ink at TimeScale 4, the Map Voting corner splats, no gooey or
  animated border (tried and undone on Settings 11-02). **Not on this screen since 11-17** (see the reversal below).
- **11-04 (Missions):** a button's splat lands at its **left end**, **only on a click**, in **the button's own colour**;
  hover and pad focus only grow a button; the main action wears its splat while selected (CLAIM, TEST). **Not on this
  screen since 11-17**: no splats at all now; hover and pad focus still only grow a button.
- **11-04 (Missions):** hide what can't be used yet and pop it in when it can be: BUY shows only on a locked gun, EQUIP only
  on an owned gun that isn't equipped; EQUIPPED is inert.
- **11-04 / 11-08:** TEST / PREVIEW → the Test Range: kept as PREVIEW under the 3-D gun (D11).
- **11-08:** FAVORITE, EDIT (skins), PREVIEW: FAVORITE moves to a star on the title card (D12), EDIT is your SKINS button.
- **11-10:** BUY as the yellow price splat: kept as D14's alternative (the ★ puts BUY on your action button; a splat badge
  would bring ink back, so it stays off while the ink is removed).
- **11-16 (this frame):** the selected slot wears your slanted white + gold outline (it moves with the open slot); the
  weapon row keeps its yellow outline (you undid the slanted row on 11-16); the panels keep your ui-resources corner
  halftones (Akie, 9 %).
- **11-17:** the NewInkShot slime pieces (DOUBLE SPLAT banner, jelly splat, pink splat ✕) were tried on this frame and
  undone the same day: not in this plan.
- **10-07 (match HUD):** the magazine count is off in matches; this screen shows AMMO only as information (D7).
- **Reversal, from your new frame:** **10-29 "There is not going to be any Equip button"**. Your WEAPONS frame draws
  EQUIPPED and an equipped check, so the plan follows the frame (D9) behind the switch `EquipButton` (false = no
  EQUIP, the 10-29 rule). **Accepted 2026-11-17** with the ★ picks: EQUIP stays (`EquipButton` = true) and GameLoadout's
  `BlankJoin` becomes false.
- **Reversal at your request, 2026-11-17:** "Remove the ink splats within the plan" turns off, for this screen, the menus'
  ink set (11-02 → 11-04) and the Missions splat rules (11-04), the main action's selected splat included. Switches
  `InkFx`, `CornerSplats`, `EquipSelectSplat` = false. The SPAWN wipe (10-13) stays.

## 3. How it will look in Roblox

- **Text:** Luckiest Guy is a Roblox font (`Enum.Font.LuckiestGuy`), so labels import 1 : 1. Its lowercase gives the mixed
  look of "Ammo", "Fire Rate", "Reload Time" (typed in normal case). Your EQUIPPED is Fredoka Bold → the importer's
  **FredokaOne at ×1.155**, fitted to the button (max 222 px). Outlines are `UIStroke` (Contextual): row names 3 px
  #4C4D5A (locked) / 3.2 px #8D8E99 (selected), the title card's name 3.4 px #8A8A90, EQUIPPED 3.4 px #5A5B66, the bar
  labels 3.4 px #05050C.
- **Shapes as pictures:** the slanted selected slot, the selected row (white card + yellow outline + its glow), the title
  card, the action button, the bottom bar, the close button, the lock, the check (+ its green glow), the bar icon, the
  underline. Glows are part of their pictures (Roblox has no drop shadows). The action button is one white-grey picture
  tinted by `ImageColor3` per state (EQUIPPED as drawn, EQUIP green, BUY yellow).
- **Rows:** a slanted card picture in white, tinted by the rarity colour with a top-down `UIGradient` (c0 → c1, §5d), a
  darker band picture on its right end, the gun's render as a dark silhouette (`ImageColor3` = the card's dark colour,
  55 %: Roblox has no multiply), the name, the lock.
- **Long names** shrink to their row (rest 236 px, selected 248 px; "ROCKET LAUNCHER" 27 px) and the title card's name to
  318 px ("INK BURST RIFLE"), the live `FitLine` helper.
- **The world behind:** the lobby, blurred (`Lighting.BlurEffect` Size 0 → 12 in 0.22 s) under a 22 % navy scrim, with the
  selected gun in 3-D centre stage (today's `LoadoutStage` ViewportFrame, still, the worn skin; drag spins it as today).

```
UI.WeaponsScreen (ScreenGui, DisplayOrder 41, IgnoreGuiInset true, ScreenInsets DeviceSafeInsets, Design = "Loadout")
├─ Scrim (Frame, 1 × 1, #06061A, BackgroundTransparency 0.78)              + Lighting.BlurEffect "WeaponsBlur"
├─ Stage (the 3-D gun: LoadoutStage ViewportFrame) · Preview (PREVIEW pill)
└─ Loadout (Frame 1920 × 1080, AnchorPoint 0.5 / 0.5, centre, UIScale = min(W / 1920, H / 1080) [× 0.92 console])
   ├─ Title (WEAPONS + Underline) · Close (X) · ServerStatus (region · ping · FPS · version)
   ├─ LoadoutTabs (Tab1..4: Tab, Number)
   ├─ Slots (Slot1..3: Tile, Picture, Strip, Selected = your slanted gold card)
   ├─ List (Panel, PanelTexture, Header, Divider, Rows (ScrollingFrame) → Row: Card, Band, Art, Name, Lock,
   │        Selected (outline picture, picture, name), Check)
   ├─ Info (Panel, PanelTexture, TitleCard (Name, Description, Favorite), Mastery (Ring, Arc, Tip, Tier,
   │        KillsNow, KillsGoal, Divider), Stats (Stat1..5: Label, Value), Action (Picture, Tint, Label))
   ├─ Bar (Bar, Skins / Charms / Wraps: Icon, Label, SoonBubble) · Coins (the lobby's pill)
   └─ Fx (toast)
```

**Copy fixes** (the frame's text was the other game's):

| In the frame | Becomes | Why |
|---|---|---|
| Rows ASSAULT RIFLE · BURST RIFLE · PUMPSHOTGUN · ROCKET LAUNCHER · SNIPER | the open slot's items: PRIMARY = ASSAULT RIFLE, BURST RIFLE, SHOTGUN, SNIPER (owned first, then price, live order) | the RPG is a UTILITY item (D4) |
| Row colours green · teal · purple · orange | the rarity colours, in your four colours: Uncommon green, Rare teal, Epic purple, Legendary orange; Common slate | D3 |
| Title card ASSAULT RIFLE | the gun's name, INK AK | `DisplayName` |
| Description "A fully automatic assault rifle…" | the game's line, e.g. "Full-auto, no recoil: six body hits splat…"; Burst / Pistol corrected to "six" hits | D8 |
| Stats 12 · 25 · 450 · 0.123 · 3.3s | the live numbers: Ink AK 34 · 30 · 64 · 600 · 1.6s | §4, D7 |
| Ring 0 · 40 · 100 | mastery: tier 2 · 140 · 150 kills | D6 |
| Slot pictures rifle · pistol · bat | the loadout's PRIMARY · SECONDARY · UTILITY (Ink AK, Ink Pistol, Ink Grenade) | melee is a fixed F move, not a slot (D5) |
| CHARMS / WRAPS icons (your SKINS blaster ×3) | their own icons (to draw) | D15 |

## 4. The screen, element by element

✅ live · 🆕 small client work · 🔧 a new system (`code_map/CODE_MAP.md`, cited lines there).

| Element | Game field / system | Default · range | Status |
|---|---|---|---|
| Loadout tabs 1–4 | profile `Loadouts[1..4]`, `SelectedLoadout`; switch `RequestSelectLoadout`, save `RequestSaveLoadout` (`actions.SelectLoadout`, 0.5 s spacing) | 1 · 1..4 | ✅ server · 🆕 tabs |
| Slots (3 tiles) | a loadout's Primary · Secondary · Utility (= the match hotbar 1 · 2 · 3); Ability (`Special`, X) not drawn (D5) | AK · Pistol · Grenade | ✅ data · 🆕 tiles |
| Rows | `ItemCatalog` per slot; owned = `Inventory.Items`; order owned → price → rarity (`WeaponsFinalModel`) | PRIMARY 4 · SECONDARY 1 · UTILITY 2 | ✅ |
| Row colour | `ItemRarity` (Common … Legendary) | — | ✅ |
| Lock | not owned (`Item.Locked`) | — | ✅ |
| Equipped check | `Item.InLoadout` (in the selected loadout) | — | 🆕 |
| Title card name | `DisplayName` | — | ✅ |
| Description | `UIController.Catalog` (7 items; abilities none; 2 stale) | 1–2 lines | 🆕 |
| Mastery ring | `WeaponKills[id]`, passive tiers 10 / 50 / 150 (`WeaponsModel` "38 / 50 kills") | tier 0..3 | 🆕 |
| DAMAGE · RANGE · FIRE RATE | `BalanceConfig` (HP per hit, studs, RPM) | AK 34 · 64 · 600 | ✅ |
| AMMO · RELOAD TIME | `WeaponConfig` magazine and `ReloadTime` (`WeaponStats` already formats "30 \| 100") | AK 30 · 1.6 s | 🆕 |
| Throwables' rows | grenade: DAMAGE 140, PER TANK 2, THROW 72, COOLDOWN 10 s, FUSE 0.95 s | — | 🆕 |
| Action button | EQUIP = `actions.Equip` → `RequestSaveLoadout` into the selected loadout; BUY = `RequestPurchaseItem` (coins); WEAR = `RequestWearSkin` | — | ✅ wiring · 🆕 button |
| SKINS | the live skins view data (14 looks on the AK, Default first, owned rarest first, locked with where they drop) | — | ✅ |
| CHARMS · WRAPS | none in the game | — | 🔧 each |
| FAVORITE star | `RequestSetFavorite` (a flag) | off | ✅ |
| PREVIEW | `Showroom.tryOutBundle` → the Test Range | — | ✅ |
| 3-D gun | `LoadoutStage` ViewportFrame, the worn skin | — | ✅ |
| Coins | profile `Currency` (the lobby's pill) | — | ✅ |
| Server status | `ServerStatus` module (region, ping, FPS, version) | — | 🆕 on this screen |
| Close X / B / Backspace | `HandleBack` → `actions.Back` | — | ✅ path · 🆕 button |

**What equipping does in a match (D9):** a spawn uses the selected loadout unless the respawn picker (GameLoadout) has
waiting picks. GameLoadout opens **blank** at join and prematch (`BlankJoin = true`), so a lobby EQUIP shows from the first
respawn on. `BlankJoin = false` (an existing attribute) pre-fills the join picker with it.

## 5. Motion: every tween

Pace: every control ≤ 300 ms; lists 35 ms apart; the open is done ≈ 0.75 s after the wipe. "+0.10" is a delay.

| # | Moment | What moves | TweenInfo |
|---|---|---|---|
| **M1** | **Open** (at the wipe's `OnReveal` + 0.05 s) | background | blur 0 → 12 + scrim, 0.22 Quad Out |
| | | title · underline | +0.05: Y −14 → 0, 0.15 Cubic Out + fade · +0.08: width ×0.6 → 1, 0.18 Cubic Out + fade |
| | | close · server line | +0.10: UIScale 0.6 → 1, 0.18 Back Out + fade 0.12 · +0.05: fade 0.15 |
| | | loadout tabs | +0.08 + 0.04·i: X −24 → 0, 0.15 Cubic Out + fade |
| | | slots | +0.14 + 0.035·i: Y −14 → 0, 0.15 Cubic Out + fade; then the open slot's gold look: UIScale 0.9 → 1, 0.18 Back Out |
| | | list panel · header · divider | +0.10: X −30 → 0, 0.18 Cubic Out + fade · +0.16: Y −10 → 0, 0.15 · +0.18: grows from the left, 0.20 Cubic Out |
| | | rows | +0.22 + 0.035·i: X −40 → 0, 0.15 Cubic Out + fade; locks UIScale 0.6 → 1, 0.18 Back Out (+0.04); the check 0 → 1, 0.24 Back Out (+0.06) |
| | | info panel · title card | +0.12: X +40 → 0, 0.18 Cubic Out + fade · +0.16: Y −16 → 0, 0.16 |
| | | mastery ring | +0.24: fade 0.15 + UIScale 0.9 → 1, 0.20 Back Out; +0.30: the arc sweeps to its share, 0.45 Cubic Out; kills count up 0.30 Quad Out |
| | | stats | +0.28 + 0.035·j: X +20 → 0, 0.15 + fade; values count up from 0 at +0.30 + 0.035·j, 0.30 Quad Out |
| | | action button | +0.34: UIScale 0.8 → 1, 0.18 Back Out + fade 0.12 |
| | | bar · icons | +0.20: Y +30 → 0, 0.18 Cubic Out + fade · +0.24 + 0.035·j: UIScale 0.6 → 1, 0.18 Back Out |
| | | 3-D gun · PREVIEW · coins | +0.18: UIScale 0.85 → 1, 0.24 Back Out + fade 0.12 · +0.30: 0.8 → 1, 0.18 Back Out · +0.10: Y +18 → 0, 0.16 |
| **M2** | **Loadout tab** (click, tap, LT / RT) | the tab | M5 squash; colours swap 0.12 Quad Out (white ↔ #100C18; number #2B3352 ↔ white) |
| | | slots | fold out (fade + Y +10, 0.09 Quad In, 15 ms apart); +0.10 rise with the loadout's guns (35 ms apart, 0.15 Cubic Out) |
| | | list | +0.12: the check moves to the loadout's gun; that gun is selected (M6) |
| **M3** | **Slot** (click, tap, LB / RB) | the tile | M5 squash |
| | | your gold look | the old fades 0.14 Cubic Out; the new: UIScale 0.9 → 1, 0.18 Back Out + fade |
| | | header | rolls: out 0.09 Quad In, in 0.14 Cubic Out (PRIMARY → SECONDARY) |
| | | rows | fold out (fade + X −16, 0.09 Quad In, 15 ms apart); the new rise (X −40 → 0, 0.15 Cubic Out, 35 ms apart); the check pops last; the equipped gun is selected (M6) |
| **M4** | **Hover / pad focus** | rows · slots · tabs · buttons | UIScale +3 % / +5 % / +6 % / +5–7 %, 0.10 Quad Out; leave 0.10 Quad Out. No ink. An inert EQUIPPED doesn't react |
| **M5** | **Press** (every control) | it | UIScale −6 % in 0.06 Quad In, back 0.14 Back Out |
| **M6** | **Select a row** (click, tap, A) | the old row | back to its rarity card, 0.14 Cubic Out |
| | | the new row | your white card + yellow outline slides in from 58 px left, 0.18 Back Out, with a pop (+8 %); the gun's picture pops out of its left end |
| | | info | the name rolls (0.16 Cubic Out); the description fades in (0.12); the ring re-sweeps (0.35 Cubic Out) and the kills count (0.30); stat words roll, values count 35 ms apart (0.30 Quad Out) with a bump (+8 %, 0.16) |
| | | 3-D gun | the old: UIScale 0.9 + fade 0.12 Quad Out; the new at +0.06: from 0.85 and −6° to 1 and 0°, 0.24 Back Out |
| **M7** | **The action button follows the row** | EQUIPPED · EQUIP · BUY 2,000 · WEAR · WORN · IN CRATES | the label rolls (0.16 Cubic Out); the colour crossfades 0.12 Quad Out; a bump (+8 %, 0.16) |
| **M8** | **Equip** (EQUIP, X) | button | M5 |
| | | check | +0.08: leaves the old row (UIScale → 0, 0.12 Cubic In), pops on the new one (0 → 1, 0.24 Back Out) |
| | | slot | the open slot takes the gun (bump +8 %, 0.20); EQUIP → EQUIPPED (M7) |
| **M9** | **Buy** (BUY, X) | enough coins | M5; coins count down 0.60 Cubic Out, the pill bumps (0.22), "−2,000" rises 22 px over 0.9 s; +0.25 the lock pops off (UIScale → 1.3, Y −20, fade, 0.22 Cubic Out), the name turns white, BUY → EQUIP; +0.42 the toast "INK SHOTGUN IS YOURS" (in 0.18, holds 2.6 s, out 0.16) |
| | | not enough | ±7 px shake, 3 swings, 0.25 s; nothing is spent |
| **M10** | **SKINS** (and back: SKINS again, B) | header · rows | the header rolls to SKINS; the rows fold and the gun's looks rise (M3); the action button: WEAR / WORN / IN CRATES |
| | | wear | M8, and the 3-D gun takes the look (0.24 Back Out) |
| **M11** | **Close** (X, B, Backspace) | rows | fold up bottom-first: fade + Y −10, 0.09 Quad In, 20 ms apart |
| | | everything | then every group fades 0.20 Cubic In (a toast still up goes with it); the blur and scrim 0.22; the lobby HUD returns, no wipe |
| **M12** | **Focus ring** (gamepad) | the ring | glides 0.12 Cubic Out; the focused thing wears M4 |
| **M13** | **Scroll** (skins: 14 on the AK; phones) | rows | momentum, 0.45 Cubic Out per flick; soft ends |
| **M14** | **SOON** (CHARMS, WRAPS) | the bubble | UIScale 0 → 1, 0.20 Back Out + fade 0.12; holds 1.3 s; out 0.15 Quad In |
| **M15** | **FAVORITE** | the star | M5 + a pop (0.22); fills gold; again = outline |
| **M16** | **PREVIEW** | pill · hand-off | M5; +0.15 the SPAWN wipe in the gun's rarity colour → the Test Range (unchanged, FinalWeapons §5f) |

**Roblox shape:** one `WeaponLoadoutMotion` module holds this table as data, like `ShopMotion` (`T.<Moment>.<Part> =
{ Time, Style, Dir, Delay, Stagger, From, To }` + `tween` / `at` / `bump`), with its switches as **gui attributes** (the
Shop v2 pattern): `EquipButton`, plus `InkFx`, `CornerSplats`, `EquipSelectSplat`, all false since 11-17 (ink removed). Rows fade
with the `fadeTree` helper (each descendant's transparency, no CanvasGroups, so text stays crisp).

```lua
-- WeaponLoadoutMotion.T.Open.Rows    = { Time = 0.15, Style = "Cubic", Dir = "Out", Delay = 0.22, Stagger = 0.035, From = -40 }
-- WeaponLoadoutMotion.T.Select.Slide = { Time = 0.18, Style = "Back",  Dir = "Out", From = -58 }          -- the selected card
-- WeaponLoadoutMotion.T.Equip.Check  = { Time = 0.24, Style = "Back",  Dir = "Out", Delay = 0.08, From = 0 }
-- WeaponLoadoutMotion.T.Buy.Lock     = { Time = 0.22, Style = "Cubic", Dir = "Out", Delay = 0.25, To = 1.3 }
local function tween(obj, spec, goal, delay)
	local info = TweenInfo.new(spec.Time, Enum.EasingStyle[spec.Style], Enum.EasingDirection[spec.Dir], 0, false, delay or 0)
	local tw = TweenService:Create(obj, info, goal); tw:Play(); return tw
end
```

### 5a. Ink splats: removed (2026-11-17, at your request)

The first round's ink set is out; the numbers stay so nothing is renumbered. Don't add back unless asked.

| # | Was | Now |
|---|---|---|
| I1 | four green corner splats behind the panels | removed (Figma layers deleted) |
| I2 | the open tab's white splat | removed (Figma layer deleted); the white tab marks the open loadout |
| I3 | a press splat at a bar's left end / a square's middle | removed; the press squash (M5) stays |
| I4 | the check's green drops | removed; the check still pops (M8) |
| I5 | EQUIP / BUY wearing their splat while selected | removed; hover / focus grow (M4) |
| I6 | BUY's yellow splat; the grey refusal splat and drops | removed; the deny shake stays (M9, E7) |
| I7 | the unlock drops | removed; the lock still pops off (M9) |
| I8 | no ink on hover and focus | moot (no ink anywhere) |
| I9 | the ink drying on close | moot |

### 5b. Effects

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | **SPAWN splat wipe** (10-13, Speed 3 since 11-06) | open from the lobby; PREVIEW → the range in the gun's rarity colour | `UiScreens.OpenWipe`; M1 starts at `OnReveal` |
| E2 | **The lobby behind** | blur + scrim while WEAPONS is open | `Lighting.BlurEffect` Size 0 → 12 + a scrim Frame, 0.22 Quad Out |
| E3 | **The selected row** | white card, yellow outline + glow, the picture popping out | two pictures crossfading + Position tween (58 px) |
| E4 | **The selected slot** | your slanted white + gold card | a picture over the tile, UIScale 0.9 → 1 Back Out |
| E5 | **Pop and squash** | presses, locks, the check, the gun, the bubble | UIScale tweens (a sine bump) |
| E6 | **Number count / roll** | kills, stats, coins, labels | a NumberValue tween; two TextLabels in a clip for rolls |
| E7 | **Deny** | BUY without enough coins | ±7 px shake (no splat since 11-17) |
| E8 | **The 3-D gun** | centre stage, the worn skin | `LoadoutStage` ViewportFrame, still (no idle spin) |
| E9 | **Toast** | "INK SHOTGUN IS YOURS", "RPG REPLACES YOUR GRENADE" | a dark pill, in 0.18, out 0.16 |
| E10 | **Focus ring** | gamepad | white 4 px ring + soft glow, glides 0.12 s |
| E11 | **Mastery ring** | the kills toward the next tier | a radial `UIGradient` arc (or 2 half-circle images) swept 0.45 Cubic Out; a white tip at its end |
| E12 | **UI sounds** | hover, click, select, tab, equip, buy, deny, SOON, close | UiHover / UiClick / UiConfirm / UiError / UiOpen / UiClose |

Left out on purpose: idle loops (no spinning gun, no pulsing selected row), bounces on whole panels, drips, any border
animation (your 11-02 undo), the NewInkShot slime pieces (your 11-17 undo), a dim behind the SOON bubble, and every ink
splat and droplet (removed 11-17 at your request).

### 5c. Textures

Your frame already wears the ui-resources textures from 11-16 (credited in `reference/weapon_loadout_screen/NOTES.md`):
the corner halftone (Akie) at 9 % in both panels. The preview keeps exactly those; nothing new is added. The row stripes,
title-card scratches and bar halftone of the 11-16 board are not in your NewInkShot frame and stay out.

### 5d. Rarity colours on the rows

| Rarity | Card (top → bottom) | Items |
|---|---|---|
| Common | #6A6C78 → #565864 | Ink AK, Ink Pistol, Ink Grenade |
| Uncommon | #2F8F50 → #25813F (your green) | Ink Burst Rifle |
| Rare | #1F7A92 → #1A6B86 (your teal) | Ink Shotgun |
| Epic | #8A1D90 → #771A86 (your purple) | Ink Sniper |
| Legendary | #8F6A20 → #845C1A (your orange) | Ink RPG |

The selected row is always your white card with its yellow outline. The splat colours that sat in this table went with the
ink on 11-17; PREVIEW's wipe still takes the gun's rarity colour: Common #9AA0AE, Uncommon #44BE5A, Rare #4467BE, Epic
#7844BE, Legendary #C58C3C.

## 6. Scaling: PC, console, tablet and phone

The board is your frame at 1920 × 1080, AnchorPoint 0.5 / 0.5, centred, `UIScale = min(W / 1920, H / 1080)`; the world behind
always fills the screen.

| Device | Layout | What changes |
|---|---|---|
| PC 16:9 | the board at 100 % | — |
| Ultrawide 21:9 / 32:9 | the board centred at full height | the blurred lobby fills the sides, no bars |
| Tablet 4:3 (touch, ≥ 500 pt tall) | the board at 0.556 (1024 × 768) | small targets get invisible hit frames to 44 pt (tabs 31 → 44 pt); no description, no server line (both under 14 pt) |
| Phone (touch, < 500 pt tall) | re-flowed into three columns on the 844 × 390 pt screen: left = tabs (59 px), slots (80 px), rows (58 px = 45 pt, pitch 66 px); centre = title, coins, the gun, PREVIEW, the bar; right = the name, the ring (×0.6, kills beside it), the five stats, the action button (64 px) | no PRIMARY header (the open slot shows it), no divider, no description, no server line; text ≥ 14 pt (stat labels 18.7 px = 14.4 pt); the Roblox top bar keeps its corner |
| Console / TV | the board × 0.92 (title-safe) | pad glyphs on every action; the focus ring; the description a step bigger (+2 px) |

**Gamepad graph:** open → the focus ring on the equipped gun's row. ▲ ▼ rows; ▲ from the first row → the slots (◀ ▶,
A opens) → ▲ the loadout tabs (◀ ▶, A switches); ▼ from the last row → the bar (◀ ▶ SKINS / CHARMS / WRAPS); ▶ from a
row → PREVIEW → ▶ the action button; **A** select / press, **X** the action (EQUIP / BUY / WEAR) from anywhere, **Y**
SKINS (again = back), **LB / RB** slots, **LT / RT** loadouts, **B** back from SKINS, else close. ContextActionService at
3050 (the lobby's `InputRouting` priority).

**Touch:** press on touch-down; a tap on a row selects it; long lists drag-scroll with momentum and soft ends; the 3-D
gun drag-spins (today's LoadoutStage); FAVORITE's star gets a 44 pt hit frame.

## 7. Building it (when you say go)

1. **Import** with `figma-roblox-ui-import --board` from NewInkShot GROUP `2214:919` (1920 × 1080) into
   `UI.Drafts.WeaponsScreen_Loadout`; the Background is preview only (the world draws behind).
2. **A new binder** `WeaponsScreenLoadout` behind the dispatcher (`Design = "Loadout"`), the binder API LobbyController
   relies on (Refresh / PlayIntro / SetCategory / CycleTab / Select / … / HandleBack); FinalWeapons stays the rollback
   (`Design = "Final"`). No new ScreenGui (the UIKit contract pins 27 screens) and no new remote (19 pinned).
3. **`WeaponLoadoutMotion`** (§5 as data) and **`WeaponLoadoutLayout`** (phone re-flow, tablet hit frames, console 0.92),
   reusing `WeaponsFinalLayout`'s device modes. No ink: the InkSplat kit isn't used on this screen (removed 11-17).
4. **🆕 small work:** loadout tabs → `RequestSelectLoadout`; EQUIP → `actions.Equip`; the check from `Item.InLoadout`;
   AMMO / RELOAD rows (`WeaponStats`); the mastery ring (`WeaponsModel`); the server status module on this screen; the
   description fixes; `BlankJoin = false` (D9); the blur + scrim. LobbyController has 195 of 200 top-level locals: new
   state goes in tables.
5. **🔧 later:** CHARMS and WRAPS (catalog, profile field, remote, renderer, spec counts each): SOON until then; the
   ABILITY tile after you draw it (D5).
6. **Go live** with `roblox-ui-go-live` (swap.lua / rollback.lua, specs, a live playtest).
7. **Checks:** the importer's 11 screen sizes; Studio device emulation (phone, tablet, console) and a real pad; the UIKit
   Contracts, Lobby/Weapons and OpenWipe specs + a new WeaponLoadout spec; your Player (Reduce Motion is on there and must
   change nothing).

## 8. Decisions (all ★ chosen 2026-11-17, the user: "Add the ★ picks"; D17 and D18 moot since the ink removal the same day)

| # | Question | ★ Chosen (11-17) | Other options (one switch or edit away) |
|---|---|---|---|
| D1 | Where does this screen go? | ★ It replaces FinalWeapons as `Design = "Loadout"` in `UI.WeaponsScreen` (LOADOUT opens it; FinalWeapons stays the rollback) | a 28th screen (breaks the 27-screen pin); keep FinalWeapons and drop this |
| D2 | The pace | ★ every control ≤ 300 ms, open ≈ 0.75 s after the wipe (the measured menu pace) | a quarter pace for everything (slow) |
| D3 | Row colours | ★ the rarity colours, in your four colours (+ Common slate) | one colour per slot; the live card plates |
| D4 | Row names | ★ the class names in your frame's style (ASSAULT RIFLE, SHOTGUN…); the gun's name on the title card | the game's names in the rows (INK BURST RIFLE fits only at 27 px) |
| D5 | Slots and the ABILITY | ★ your three tiles = PRIMARY / SECONDARY / UTILITY (the match hotbar 1 / 2 / 3); the ABILITY as a 4th tile in the same row, drawn by you in Figma first (four 85 px tiles fit the panel); until then abilities stay in GameLoadout | a round "X" chip beside the tiles; leave abilities to GameLoadout |
| D6 | The ring | ★ mastery: the number = passive tiers reached (0–3), the arc and "140 / 150" = kills toward the next (10 / 50 / 150); MAX at 150 | Lvl = 1 + kills ÷ 5 (max 50, FinalWeapons D); a real weapon XP system (🔧) |
| D7 | The stats | ★ DAMAGE (per hit; Shotgun "21 ×8"), AMMO (magazine), RANGE (studs), FIRE RATE (RPM), RELOAD TIME (s); throwables relabel (PER TANK, THROW, COOLDOWN, FUSE) | the live screen's set (DPS, HEADSHOT, FIRE MODE); the RPG shows COOLDOWN 8 s instead of 43 RPM |
| D8 | Descriptions | ★ the game's lines (Burst and Pistol corrected to "six" hits); one line each for the abilities, to write | your frame's sample line |
| D9 | EQUIP (reverses 10-29) | ★ follow your frame: EQUIP saves into the selected loadout (`EquipButton` = true), and GameLoadout's `BlankJoin = false` so the join picker starts from it | `EquipButton` = false (the 10-29 rule: no EQUIP, the action is BUY or nothing); keep `BlankJoin` (shows after the first death) |
| D10 | Loadout tabs | ★ the 4 saved loadouts (live server + action) | hide the tabs |
| D11 | PREVIEW (Test Range) | ★ kept, as a white pill under the 3-D gun | on the bar as a 4th button; retire it |
| D12 | FAVORITE | ★ kept, as a star on the title card's corner | retire it (a flag with no effect today) |
| D13 | Coins | ★ the lobby's coin pill stays up while WEAPONS is open (bottom-left; phones: under the title) | show it only during a buy |
| D14 | BUY | ★ on your action button: yellow "BUY 2,000", one press | your 11-10 yellow price splat by the gun |
| D15 | CHARMS / WRAPS | ★ shown with a SOON bubble until built (🔧 each); they need their own icons | hide them until built (your hide-until-usable rule) |
| D16 | PASSIVES | ★ as today, from the SKINS view of a gun that has them | a 4th bar button |
| D17 | Ink | **moot since 2026-11-17: no ink on this screen, at your request** (`InkFx` = false) | was ★: the menus' set (Size 0.6, TimeScale 4), click-only at the left end, EQUIP / BUY wearing theirs while selected |
| D18 | Corner splats | **moot since 2026-11-17: none, at your request** (`CornerSplats` = false) | was ★: four green #49F365 splats behind the panels; white |
| D19 | Behind the screen | ★ the lobby blurred (Size 12) + a 22 % scrim, the gun in 3-D in front | the showroom room behind; no blur |
| D20 | Wipes | ★ the SPAWN wipe on open (10-13, Speed 3); PREVIEW's wipe in the gun's rarity colour | no wipe on open (`OpenWipe` off for this screen) |
| D21 | Phones | ★ the three-column layout above | the board scaled (rows 35 pt: too small) |
| D22 | The RPG and the grenade | ★ the game's rule: equipping the RPG replaces the grenade, said in a toast | let both be equipped (a new loadout rule, 🔧) |
| D23 | The selected slot's colour | ★ your gold for every slot (11-16) | tint it by the item's rarity |

## 9. Files

| Path | What |
|---|---|
| `PLAN.md` | this plan |
| `code_map/CODE_MAP.md` | every element mapped to the live code (read-only, 11-14 place snapshot) |
| `source/figma_frame.png` | the frame exported from Figma before the picks (the first pixel check) |
| `work/figma_picks.png` · `work/figma_noink.png` · `page/stills/figma_picks_vs_preview.jpg` | the frame exported after the ★ picks and after the ink removal (both 11-17); the side by side is the no-ink one |
| `work/figma_up/` | the images uploaded to Figma on 11-17 (game renders, the blurred lobby, and the Map Voting splat and the kit's splat1, kept in case the ink comes back) |
| `preview/weaponloadout.js` · `.css` | the engine: `WL.build` (layouts pc / console / ultrawide / tablet / phone), motions M1–M16, ink I1–I9 (off since 11-17: `WL.INK` / `SPLATS` / `SELSPLAT` false, droplets included), `WL.wipe`, `WL.device`, switches `WL.INK` / `SPLATS` / `SELSPLAT` / `TEX` / `GUN3D` / `PREVIEW` / `COINS` / `FAV` |
| `preview/demos.js` | tour, controls, console, phone, scaling (+ the retired ink demo) + the still demos (`figma_check`, `figma_picks`, `rest`, `rest_phone`, `rest_console`) |
| `preview/art/` | the frame's art cropped from four frame-aligned Figma exports (`sheets/`, `boxes.json`), `guns/` (the game's LoadoutStage renders), `ink/` (the InkSplat kit's splats), `tex/` (the Map Voting splat, your corner halftone), `lobby/` (the lobby capture, blurred with its HUD painted out) |
| `tools/` | `crop_art.py`, `lobby_bg.py`, `lobby_bg_phone.py`, `compare.py`, `render_videos.sh` + the kit's Swift tools |
| `videos/` | the six videos + posters (no ink, 11-17); `videos/v1_with_ink/` = the first seven, with ink |
| `page/` | `index.html` (the plan page) and `stills/` (no ink); `stills_before_ink_removed/` = the stills with ink |

**Check:** the preview against your Figma export, the frame's own copy on its own background: mean difference 4.7 / 255
(the slot pictures differ: they show the game's guns).

**Ports:** videos 9207, stills and page checks 9208 (memory `headless-chrome-ports`).
