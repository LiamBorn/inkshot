# InkShot Inventory — plan + preview (2026-10-13)

Status: **plan and playable preview only. Nothing is built in WIP.** The decisions are in §10; if one isn't
answered, its recommendation is what gets built.

The user's request:
- a brand-new Inventory screen, and a redesign of the current one. Today the lobby's Inventory button only says
  "coming soon". The reference, the RIVALS Backpack video, is redesigned in InkShot's look;
- it holds consumables, and most importantly crates to open;
- animated in InkShot's style;
- a list of the items you own;
- clicking a crate gives OPEN ×1 / ×5 / ×10 and a button to see what's inside, as in the video.

Files:
- **Preview page** (private artifact): playable prototype ("Try it") plus the scripted flows. The source is
  `preview/` (`python3 preview/build.py`, then `preview/index.html` and `preview/media/*.mp4`).
- **Videos** (1080p): `media/inventory_{open,crate,ten,consumable,back}.mp4`. 720p copies are in `media/web/`.
- **Stills**: 16 PNGs in `media/stills/`.
- **Reference**: `reference_video/inventory_ref.mov` (copied from the Desktop), with frames and contact sheets in
  `frames/`.
- **Figma**: screenshots of the newest designs (Shop 754:3221, Armory 779:7920/7921, LobyAdditions 747:146) in
  `figma/`.

---

## 0. What the reference video shows (RIVALS "Backpack", measured frame by frame)

| Time | What happens |
|---|---|
| 0–1.5 s | **Backpack** panel: a title with icon, the subtitle "extra loot goes here", and a red ✖. A grid of 6 columns × 2 rows of dark wells; owned items are capsule renders with a big **×2** count over the corner. |
| 1.575 → 1.600 | Click a capsule. The **pop-up appears in one frame**, with no tween, and the Backpack dims behind it. |
| | The pop-up holds: a title ("Charm Capsule"), a red ✖, a big icon with ×2, a blue **Contents / VIEW** button, and a green **Use / ×1** button. |
| 3.05 → 3.125 | VIEW. **"Your Odds"** replaces the pop-up in one frame. |
| | The list has a collapsible header row (▼ Charm Capsule · Lootbox for Grenade). Each row shows an icon, the name in its rarity colour (cyan Rare, green Common), a type line, and the % on the right. |
| | The list also has a scrollbar and fine print about duplicates. |
| 6.65 | ✖ goes back to the capsule pop-up, again in one frame. |
| 7.85 → 8.15 | Use ×1. The menu closes in one frame and the lobby HUD is back. |
| 8.4–12.8 | The capsule drops on the pad beside the player, then rolls and wobbles. |
| 12.8 / 12.9 | It opens, and the item card ("Life Buoy") pops above it. |

RIVALS animates none of this UI. InkShot keeps the same flow: a grid, a pop-up with the item's actions, a contents
list, and opening in the world. Everything moves in InkShot's ink-splat style.

## 1. What the game has today (read-only survey of WIP, 2026-10-13)

**Data**
- Profile schema **v8**. Crates are stored as `Crates = { [CrateId] = count }` (0..999); a crate opened down to
  zero stays as a 0 entry.
- `CrateLog` keeps the last 50 openings and is server-only.
- Skins are single copies in `Inventory.Items`, and there are no stacks. `MaxInventoryItems = 200`.
- **There are no consumables of any kind**: no boosts, tickets or keys.
- `ProfileView.Crates` reaches the owner in `PlayerDataSync`, but **no client script reads it**, ProfileAdapter
  included.

**Crates (`Shared.Config.CrateConfig`)**

| Id | Name | Value | Refund | Odds C/U/R/E/L | Accent |
|---|---|---|---|---|---|
| StreetPaint | Street Paint Crate | 1,500 | 750 | 52/27/13/6/2 | #C6FF3D |
| NeonArcade | Neon Arcade Crate | 3,000 | 1,500 | 45/28/15/8/4 | #2EF2FF |
| CosmicVault | Cosmic Vault Crate | 6,000 | 3,000 | 35/30/18/11/6 | #FFD166 |
| KoiCrate | Koi Crate | 5,000 | 2,500 | 35/30/18/11/6 | #FF3B3B |

- Each crate holds 12 skins: 4 Common, 3 Uncommon, 2 Rare, 1 Epic, 2 Legendary. There's no Mythic.
- A roll picks the tier first, then a skin within that tier at even odds. **Per-skin % is computed nowhere**: it is
  tier % ÷ the skins in that tier. Street Paint gives 13 / 9 / 6.5 / 6 / 1 %, Neon Arcade 11.25 / 9.33 / 7.5 / 8 / 2 %,
  and Cosmic and Koi 8.75 / 10 / 9 / 11 / 3 %.
- `MaxOpen 10`, `MaxOwned 999`. `CrateConfig.oddsOf(id)` and `skinsOf(id, tier)` exist. **There are no icon ids**.
  Only Koi has a real model, `ReplicatedStorage.CrateModels.KoiCrate`; the other crates are code-built placeholders
  (`Client.Crates.CrateModels`).

**Opening (`CrateService` / `CrateCore`)**
- `:Open(p, id, n)` checks, in order: the crate is known → the player is in the lobby (`Deployed ~= true`) →
  1 ≤ n ≤ 10 → the player owns enough → the player isn't already opening.
- It then rolls on the server and grants everything in one `GrantCopiesAsync`. A duplicate refunds half the value.
- Finally it broadcasts **Notify "CrateShow"** with `StartAt = server now + 0.35`. All N crates play in one show on
  the lobby plate, in front of the opener, and everyone sees it.
- **No player→server crate remote exists.** Only the admin commands `crate`, `opencrate` and `craterig` open
  crates.

**Show durations** (`CrateMath.times`, End = seconds after StartAt; the results strip leaves at End + 2):

| | Default | Default, Legendary+ | Koi | Koi, Legendary+ |
|---|---|---|---|---|
| ×1 | 7.60 | 8.60 | 8.93 | 9.93 |
| ×5 | 7.96 | 8.96 | 9.41 | 10.41 |
| ×10 | 8.41 | 9.41 | 10.01 | 11.01 |

**Lobby**
- The live LobbyScreen is LobyHUD, with the binder `LobbyScreen.Hud`. Its hotbar button
  `Hotbar.Categories.InventoryBtn` (red ink, `Hud.Inks.Inventory` 248,73,85) calls `actions.Soon` → "Inventory -
  coming soon".
- `Hud:SetBadge("Inventory", n)` already works.
- Screens open through `actions.Open("X")` → LobbyFlow (unknown ids return false) → `showScreen` →
  `UiScreens:Show`. A Back never wipes.
- **LobbyController's top level is at 199 of 200 locals.**

**Screens**
- Every ScreenGui under `StarterGui.UI` is cloned, and `Keys.UiScreens` lists 20.
- These specs pin that count: `UiScreens.spec` L36, `Contracts.spec` L197, `UiTemplatesLive.spec` L61, plus the
  explicit list in `OpenWipe.spec` L66.
- ScreenPolicy's Menu layer is Exclusive, so it hides the lobby HUD. Orders 0–4 are taken; **order 5 lands on
  DisplayOrder 45, the same as CrateOverlay.**

**Motion kit**
- `Client.UI.InkSplat` (TimeScale 4):
  - `land` presets: Splat 0.92 s, Panel 0.96 s, Stamp 0.72 s, Dot 0.56 s, Wipe 0.8 s;
  - `dry` 0.64 s, `punch` 0.88 s, `burst` 1.6 s;
  - Spray droplets.
- `UiFx`: Button (hover / press / DripStyle "Ooze"), Shine, Gradient, LinkGrid.
- `SplatWipe`, through `UiScreens.OpenWipe`: covered at ~1.2 s, a 0.35 s beat, then the hole opens; about 2.5 s
  from click to open.
- `LobbyScreen.Hud.Motion`: quick 0.26 s, hover 0.18 / 0.15 s, press 0.93→1.06→1 in 0.26 s.

## 2. The screen (1920×1080 design space; the preview draws exactly this)

```
 ┌──────────────────────────────────────────────────────────────────────────────────────────────┐
 │ [INVENTORY title splat]   [ALL] [CRATES] [CONSUMABLES]                        [+][💎      0] │
 │  52,34 536×207            pills at x 640, y 112, h 66                         [+][🪙 48,250] │
 │ ╔═ jelly panel 110,252 1700×688 (blue rim, navy glass, pattern + dust, bubbles) ══════════════╗ │
 │ ║ ───────────────── CRATES (26) ─────────────────                                            ║ │
 │ ║ [Koi ×7][Cosmic ×1][Neon ×6][Street ×12][ well ][ well ][ well ]   tiles 206×232, gap 24   ║ │
 │ ║ ───────────────── CONSUMABLES (6) ─────────────                                            ║ │
 │ ║ [2×XP ×3][2×Coins ×2][Reroll ×1][ well ][ well ][ well ][ well ]                           ║ │
 │ ╚═════════════════════════════════════════════════════════════════════════════════════════════╝ │
 │ [BACK]                                    Crates open on the lobby plate — everyone nearby gets │
 └──────────────────────────────────────────────────────────────────────────────────────────────┘
```

**Where the pieces come from.** Every piece is an existing InkShot part:
- the title splat: Loadouts / Settings R59;
- tab pills: the Settings tabs;
- the jelly panel: Shop, drawn natively;
- section rules: Shop's "—— OWNED ——";
- BACK: the Loadouts red jelly;
- ✖: the Settings red jelly;
- currency: the Shop / Loadouts bars.

**Tiles.** The tiles use the new Figma Shop's card look (gradient + sunburst + checker + gloss). Each is coloured per
crate (its accent) or per consumable.

**Backdrop.** The blurred, dimmed lobby, like Settings: a dim frame plus a Lighting `BlurEffect` tweened 0→12.

**Tabs.** "All" shows both sections, one row each, with empty wells filling the row as in the reference. "Crates" and
"Consumables" show two rows. Later items scroll (ScrollingFrame; CanvasSize scale is relative to the parent).

**Tiles show:**
- the icon;
- the name band;
- a RIVALS-style **×N** count over the art's corner;
- a **NEW** sticker (cleared once opened);
- a **live timer chip** while a boost runs.

A crate that reaches 0 dries out of the grid.

### Proposed template (StarterGui.UI.InventoryScreen)
```
Screen
  Title { Splat, Text, Shadow }      Tabs { All, Crates, Consumables }  (pill: Body, Gloss, Dots, Label)
  Currency { Gems, Coins }           (copied from LoadoutScreen)
  Panel { Rim, Body, Pattern, Dust, Bubbles } → Grid (ScrollingFrame)
      Templates: Section { RuleL, Label, Badge, RuleR }, Tile { Card, Rays, Pattern, Gloss, Icon, NameBand, Name,
                 Count{Text,Shadow}, New, Timer, Drip1, Drip2 }, Well
  Back (red jelly + BACK)            Footer (hint text)
  Popup { Dim, Card { Rim, Body, Pattern }, Close,
          CrateView { Title, Sub, Showcase { Rays, Glow, Icon, Sparkles, Own }, Odds { Row×5 {Pill, Track, Fill, Pct},
                      Refund }, Buttons { Contents, Open1, Open5, Open10 (each: Body, Gloss, Small, Big, Lock, Need) } },
          ContentsView { BackArrow, Title, Sub, List (ScrollingFrame; TierHeader / SkinRow templates), Fineprint },
          ConsumableView { Title, Sub, Showcase, Desc, Status { Track, Fill, Label }, Use } }
```

**Icons (D9).** Crate tiles and the pop-up showcase use a **ViewportFrame** with the real crate model:
`CrateModels.build` for the placeholders, the KoiCrate model for Koi. The icon then always matches what drops; it
turns slowly in the pop-up and tilts on hover. The other route is rendered PNG icons with the game's sticker outline,
as in this preview, uploaded as images.

**Skin icons** in the Contents list use `LobbyController.WeaponModels.icon(container, itemId, skinId)`. Rows are
built lazily (12 per crate).

## 3. Items

**Crates: live data.** Counts come from `view.Crates`, through ProfileAdapter. Names, values, odds and pools come
from CrateConfig.

**The count must not change before the show.** PlayerDataSync delivers the decremented count right after the save,
which is before the reveal. The Inventory holds the shown count until it comes back (the `applyHold` pattern), and
only then punches it down.

**Consumables: new, all three are proposals (D1, D2).**

| Id | Name | Effect | Stack rule | Icon |
|---|---|---|---|---|
| XpBoost | 2× XP Boost | Match XP ×2 for 30 min | Using another adds 30 min | Lime flask with an "XP" label (drawn in the game's icon style) |
| CoinBoost | 2× Coin Boost | Match coins and splat or kill bonuses ×2 for 30 min | Adds 30 min | Two coins with a lime up-arrow |
| QuestReroll | Quest Reroll | Swap one of this week's quests for a new one | One per use | The Shop's dice |

**Data (schema v9).**
- `Consumables = { [Id] = count }` (0..999).
- `Boosts = { XpUntil = os.time, CoinsUntil = os.time }`.

**Server.**
- `ConsumableService:Use(p, id, arg)` checks the count. For a boost it sets
  `until = max(now, until) + 1800`, then saves.
- Rewards multiplies XP and coins when `until > now` at payout.
- `QuestService:Reroll(p, slot)` handles the reroll.

**Quest Reroll's Use.** It opens a "pick a quest" list of your 3 quests on the same card. The preview only shows the
stamp.

**Boost timers.** They show on the tile, and should also show as a small chip by the lobby currency and in the match
HUD (a follow-up).

## 4. Clicking an item

**Crate card.** The card holds:
- the title and the line "12 SKINS INSIDE · OPENS ON THE LOBBY PLATE";
- a showcase: the crate turning on rays in its accent, a glow, sparkles, and "YOU OWN ×7";
- **DROP ODDS**: 5 rarity pills with bars (scaled to the crate's biggest tier) and %;
- the line "Already own the skin? +N coins";
- the buttons **CONTENTS / VIEW** (blue, magnifier) and **OPEN ×1 / ×5 / ×10** (lime).

**Locked buttons.** A button with n > owned turns grey, gets a lock, and shows "NEED k MORE". Pressing it shakes the
button and sends nothing. Every OPEN greys out while an opening is running (`CrateService:IsBusy` /
one-session rule).

**Contents ("What's inside").**
- The header has a back arrow, "WHAT'S INSIDE", and "Koi Crate · 12 skins · odds per crate".
- Tiers run best first, with a ▼ header for each: the rarity pill, "6% · 2 skins", and stars.
- Each skin row shows the skinned gun icon, the skin name in its rarity colour, "Ink AK skin", its own %, and
  **OWNED · +2,500** when you have it.
- The list scrolls, with a scrollbar. The fine print explains the tier-then-skin roll and duplicates.
- This is also what Roblox needs before crates are ever sold (§9).

**Consumable card.** Same frame. It holds:
- "WHAT IT DOES";
- "LASTS 30:00 · NOT ACTIVE", or a live bar "ACTIVE · 24:13 LEFT";
- **USE ×1**.

Pressing Use stamps "ACTIVE!", fills the bar, punches the count, and the card closes itself after 1.5 s.

## 5. Motion (all curves are the live kit; the preview runs the same maths)

| Moment | What happens | Curve / time |
|---|---|---|
| Hotbar press | Hud press + red ink burst + droplets | Hud.Motion press 0.26 s |
| Open | `UiScreens.OpenWipe` (the SPAWN splat wipe) covers, the screen goes up under the cover, then the hole opens on it | ~1.2 s cover + 0.35 s + reveal; **OnReveal** starts the entrance |
| Title | Splats in, turned 24° → 0 | land Splat, 0.92 s |
| Tabs | Pop in order, alternating turn, 0.05 s apart | land Dot, 0.56 s |
| Panel | Settles from ×0.94 | land Panel, 0.96 s |
| Tiles | Wave from the top-left: delay 0.14 + 0.035 × (col + row) s, alternating turn; wells fade in the same wave | land Dot |
| Counts | Stamp 0.16 s after their tile | land Stamp, 0.72 s |
| NEW stickers | Pop 0.12 s after the count, wobble every 3 s; the tile shines every 3 s until opened | land Dot · wobble 9°/2.4 Hz · UiFx Shine 0.6 s |
| Rest | Calm: nothing else idles (the lobby HUD rule) | — |
| Hover tile (full speed) | Lift 8 px, ×1.06, yellow outline (gamepad-select look), one shine sweep, icon bobs ±5 px / tilts ±4°, two Ooze drips under the tile (the drop lets go at the end of each cycle) | outBack 0.18 s in / 0.15 s out · Ooze 1.4 s |
| Press | Squash and pop + ink burst + 6 droplets in the item's colour | 0.93 → 1.06 → 1, 0.26 s |
| Pop-up open | Grows from the tile's centre to the screen centre, dim 0 → 62 % | land Panel at **2×** (0.48 s) + position outCubic 0.3 s |
| Pop-up content | Header stamps, the crate splats in, odds rows pop with bars filling, buttons stamp left to right | 2× kit, bars outCubic 0.5 s |
| Locked OPEN | Damped shake | wobble 12 px / 7 Hz |
| VIEW / back | Card body slides sideways on a spring; rows slide in, 0.04 s apart | spring 14/s |
| Scroll | Smooth | inOutSine 0.25 s per wheel step |
| Close (✖ / outside / Esc) | Card dries | dry at ×1.8 (0.36 s), dim out 0.2 s |
| Tab switch | Old grid dries while the new one lands | dry 0.32 s + land Dot |
| OPEN ×N | Lime burst, the crate squashes (0.12 s) and leaps 360 px up out of the card, the card shakes and dries, the splat wipe starts 0.3 s after the press | see §6 |
| Return | The wipe opens back on the Inventory, the screen lands again, the count punches ×7 → ×2 (×1.35) | punch, 0.44 s |
| Use | "ACTIVE!" stamp (−10°), bar fills, count punch, the icon punches ×1.25 | Stamp · punch |
| Back | **No wipe** (UiScreens rule): the screen dries, the lobby HUD quick-pops | dry 0.22 s · Hud quick 0.26 s |

Reduce Motion is ignored game-wide, as in the user's live game (`HonorReducedMotion`). The binder still takes the
`reduced` flag the kit passes.

## 6. Opening from the Inventory (hand-off to the live crate show)

1. Press OPEN ×N. The client sends `RequestOpenCrate {CrateId, Count}`. The button shows its press and the crate
   leaps out.
2. The server runs `CrateService:Open` (the existing checks).
   - **Proposed:** openings from the Inventory get `StartAt = now + 1.6` instead of 0.35 (a `CrateConfig.MenuLead`).
     The opener's wipe is then covered right when the marker ring appears, so they don't miss the fall. Other lobby
     viewers just see it 1.6 s later.
   - If the server refuses (busy, not in the lobby), the button shakes and the card stays open.
3. Client:
   - The splat wipe covers.
   - Under the cover the Inventory hides with `UiScreens:Hide`, no wipe, and the lobby view is back. The lobby HUD
     stays hidden while the show runs; the opener sees only the show and its overlay.
   - CrateController plays the show (it already handles the slam text, the edge burst and the results strip).
4. When the results strip leaves (StartAt + End + 2), or at End + 0.5 for ×1:
   - the wipe covers again and the Inventory is shown again (D3);
   - the hole opens and the screen lands;
   - **the count punches down** (held until now, §3);
   - refund coins tick on the coin bar.
5. Deploying during a show: CrateController already cuts shows on deploy. The Inventory stays closed.

These are the times the preview uses, from the press:
- the wipe starts at +0.3 s and is covered at +1.5 s;
- the show runs;
- the return wipe starts at results-gone − 1.2 s;
- the screen re-lands 0.35 s after its cover.

## 7. Build plan (after your answers)

| Step | What | Where |
|---|---|---|
| I1 | `RequestOpenCrate {CrateId, Count}` remote, rate limit 1 per 1.5 s, into `CrateService:Open` (+ MenuLead) | Shared.Networking.Remotes, Types.Net, RequestSchemas, CrateService; specs: Contracts (names 8 → 9), RemoteFuzz template, new Crates/RequestOpenCrate.spec. NoClientDamage: the name has no result words |
| I2 | Client reads crates | LobbyController.ProfileAdapter: `Crates` into LobbyData (+ held count) |
| I3 | Template `StarterGui.UI.InventoryScreen` from existing parts (§2), first in `Drafts` | Keys.UiScreens (20 → 21), ScreenPolicy (Menu, `OpenWipe = true`, an order that isn't DisplayOrder 45), UiScreens / Contracts / UiTemplatesLive / OpenWipe spec pins |
| I4 | Binder `LobbyController.Screens.InventoryScreen` + pure `Motion` (the curves above) | New modules. LobbyFlow gets an "Inventory" screen id + `defaultFor` / `refreshScreens` branches; Hud's InventoryBtn calls `actions.Open("Inventory")`. **199/200 locals: new state goes in tables** |
| I5 | Show hand-off (§6) + badge `Hud:SetBadge("Inventory", unopened + new)` | LobbyController, CrateController (a "ShowDone" signal) |
| I6 | Consumables (D1, D2): schema v9, `ConsumableService`, `RequestUseItem`, Rewards multipliers, QuestService reroll, boost chips | Server + specs (ProfileSchema, Migrations, DataFlow) |
| I7 | Devices (§8) + a live playtest: open ×1 / ×5 / ×10, locked, contents scroll, use, back, deploy mid-show, a second player watching | — |

**Peers in the same Studio (2026-10-13)**
- The **Equip-frame** session (`reference/equip_frame`) and the **Weapons-screen** session (`weapons_redesign`) will
  also edit ScreenPolicy, Keys.UiScreens, LobbyController, InputRouting and the UIKit count specs.
- Message them and take turns ([[parallel-agents-workflow]] rules: checksum before each push, multi_edit only).
- The Equip session was told on 2026-10-13 that this plan touches those files later.

## 8. Devices

- **Phone** (844×390 class):
  - 4 columns, tiles ×1.15;
  - the pop-up fills 92 % of the height, with buttons in a 2 × 2 grid (VIEW | OPEN ×1 / OPEN ×5 | OPEN ×10);
  - the title splat shrinks to ×0.7 and moves under Roblox's top bar.
- **Gamepad:**
  - `UiFx.LinkGrid` over the tiles; the selection is the hover look (yellow outline + drips);
  - LB / RB switch tabs, A opens, B goes back / closes;
  - in the pop-up, the D-pad moves along the button row and the shoulder buttons scroll the contents.
- **Touch:** a tap is a click. There's no hover, so the shine plays on press.

## 9. Roblox rules (before crates are ever sold)

Crates bought with Robux, or with Gems bought with Robux, are **paid random items**:
- The odds must show before purchase. The Contents view already does this.
- Check `PolicyService:GetPolicyInfoForPlayerAsync(p).ArePaidRandomItemsRestricted`. Where it's true, the Inventory
  still opens crates the player *earned*, but the Shop must not sell them.
- No trading until `IsPaidItemTradingAllowed` is checked.

## 10. Decisions for you

| # | Question | Recommendation (built if unanswered) |
|---|---|---|
| D1 | Consumables now or later? | Build the screen with crates now, then add the three consumables as the next step |
| D2 | Which consumables, and from where? | 2× XP, 2× Coins, Quest Reroll, earned as weekly-quest rewards first; Shop later |
| D3 | After a crate show | Come back to the Inventory on its own (RIVALS stays in the lobby) |
| D4 | Wipe into the show | The SPAWN splat wipe, plus `MenuLead` so the fall isn't missed |
| D5 | Pop-up speed | 2× kit (≈0.5 s), because it answers a click; the alternative is ¼ speed (≈1 s) |
| D6 | Art route | Build from existing InkShot parts in Studio; the alternative is you design a Figma frame and I import it |
| D7 | Hotbar badge | Unopened crates + new consumables |
| D8 | Phones and gamepads in the first build | Yes (§8) |
| D9 | Crate icons | ViewportFrames with the real crate models; the alternative is rendered sticker PNGs as in the preview |

## 11. Risks and gotchas

- **The count arrives before the show.** Hold it (§3), or the tile drops to ×2 while the crate is still falling.
- **DisplayOrder 45 collision** with CrateOverlay if the new screen takes Menu order 5.
- **OpenWipe and the crate show share InkSplatterScreen.** A wipe can't start while another owns it (OpenWipe skips
  when busy). The return wipe must wait for the results strip, not overlap a deploy wipe.
- **Busy rule:** one opening at a time per player. The OPEN buttons must reflect `IsBusy` (a re-open during the
  return wipe would be refused).
- **LobbyController 199/200 locals.**
- **ScrollingFrame CanvasSize** scale is relative to the parent (LeaderboardScreen note).
- **Studio must be drawing** for tween-timing specs; skip the timing checks when the probe tween doesn't move.
- **Peers:** Equip-frame and Weapons-screen sessions edit the same registry files (§7).

## 12. Files here

| Path | What |
|---|---|
| `PLAN.md` | This plan |
| `preview/src/` | Preview engine. `engine.js`, `parts.js`, `inks.js` and `lobby.js` come from lobby_hud_motion. `lobby_scenes.js` is its scenes with `SCENES`/`stateAt` renamed. `data.js` mirrors the live CrateConfig. `skins.js` is the crate preview's skin painter. `inventory.js` is new (layout + drawing), as are `scenes.js` (state, events, scenes) and `main.js` (frame, wipe, cursor, stills). `page_head.html` / `page_body.html` are the page with the live prototype |
| `preview/assets/` | Art. Crate sticker icons were rendered from `skin_crates/preview` (three.js) by `tools/icons`; the rest are exported InkShot parts (title splat, Back, Close, pattern, lock, dice, coin, gem, …) |
| `preview/media/` | 720p 3D crate shows for the page (koi1, koi5, sp1, sp10) |
| `tools/record.mjs` | Headless Chrome recorder (stills / frame / video; overlay PNG + `overlay.json` during crate shows) |
| `tools/compose.py` | Puts the 3D show under overlay frames |
| `tools/render_all.sh` | Every scene → MP4 |
| `tools/crate3d/` | The crate shows: `inv3d.html` + `inv3d_scenes.js` (koi1, koi5, sp1, sp10 on the lobby plate, no captions), run through `skin_crates/preview` via `<base>` |
| `media/` | Videos, stills, frames (`frames/`, `frames3d/` can be deleted) |
| `reference_video/`, `frames/` | The user's RIVALS clip and its contact sheets |
| `figma/` | Screenshots of the newest Figma frames used as the style reference |
