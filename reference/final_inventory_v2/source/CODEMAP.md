# FinalInventory v2: code map of the live Inventory (read-only, 2026-11-11)

**Source read.** The newest WIP autosave,
`~/Library/Application Support/Roblox/RobloxStudio/AutoSaves/116196356143708_AutoRecovery_9.rbxl` (place 116196356143708,
mtime **2026-11-11 07:00:41**, 7,530,525 bytes, 37,482 instances, 1,885 scripts), read offline with
`reference/weapon_inspect/tools/rbxl_scripts.mjs` (sources dumped to the session scratchpad only). Every `Module:line`
below is a line in those dumped sources. Roblox Studio was not connected (no Studio listed), so an edit made in Studio
after 07:00 today is not seen. Unless a row says otherwise, a fact comes from that autosave.

Cross-checks: `reference/final_inventory/build/` (the 11-05 mirrors). InventoryLayout and InventoryPad are byte-identical
to the autosave. The live InventoryScreenFinal is the 11-05 mirror plus the 11-08 LegendaryShine hunk (4 small hunks,
nothing else). The new-design numbers (5 × 3 grid, Pager, Empty Slots) come from the 11-11 Figma notes in memory
(figma-hud-file), not from code. The 11-03 client dump (`reference/mobile_gameplay/live/src/`) was not used: it is
older than the Final build. Nothing in the game or in Studio was changed.

Module sizes / checksums in the autosave (rbxl_scripts checksum): InventoryScreenFinal 132,254 / 1646174670;
InventoryController 54,397 / 285749488; InventoryModel 53,694 / 2867579509; InventoryLayout 23,527 / 2144883957;
InventoryPad 27,966 / 2683230419; InventoryMotion 17,016 / 3793594840; InventoryController.Flow 19,439 / 2520541423;
ProfileSchema 74,141 / 1594820641; spec Tests.Inventory.InventoryFinal 44,983 / 4217961367.

Legend: ✅ live today · 🆕 small client work · 🔧 needs a new system / data.

## The table

| Element | Game field / system | Default / range | Status |
|---|---|---|---|
| Open from INVENTORY | LobbyScreen (Version `LobbyHUDNewPolished`) `Screen.Hotbar.Categories.InventoryBtn` → `HudPolished:1605` `actions.Open("Inventory")` → LobbyController dispatch Open → LobbyFlow `Inventory = "InventoryScreen"` (`LobbyFlow:105`; one level above the lobby, `:318`) → UiScreens:Show. InventoryController binds the gui through the dispatcher `InventoryScreen.designOf` (`InventoryScreen:41-51`): `Look = "Final"` + a `Final` frame → **InventoryScreenFinal**; otherwise Min / V2 / V1 (the rollbacks). | Tab 2 of 5 (Loadout, Inventory, Shop, Gamemodes, Pass). Mouse, touch or pad A; no keyboard hotkey. | ✅ |
| Open wipe | ScreenPolicy `InventoryScreen` has `OpenWipe = true`, Transition `"Pop"` (`ScreenPolicy:99`). The UiScreens.OpenWipe attributes are `Enabled = true`, `Style = "Full"`, `Speed = 3` and `Hold = 0.1`. The Final binder hides gui.Minimal, so `UiScreens.showsMinimal` (`UiScreens:82`) is false and the SPAWN splat wipe plays. Back has no wipe: M13 folds the cards (0.09 s Quad In, 20 ms apart), then UiScreens fades. The return from the crate frame calls `Show { Wipe = false }`. | About 0.8 s from click to open | ✅ |
| DisplayOrder | Menu layer 40 + Order 2 = **42**: Exclusive, FreeCursor, Modal (gamepad SelectionGroup). Orders already taken: Party 37, CrateOpenScreen 38, Pass 39, Lobby 40, Weapons 41, Shop 43, GunPreview 44, Gamemodes 45, bundle card 46, Equip 53, Matchmaking 54, Settings 57, InkSplatter 70. | 42 | ✅ keep |
| Grid slots | `Board.Grid` is a ScrollingFrame with no children at rest. The binder clones one card per item from `Final.Templates.Card` and names it `Card_<Id>` (`_makeCard :2019`). PC board (`InventoryLayout.boardLayout :103`): 5 per row, first card at (260, 205), step 294 × 381, card 270 × 335, so 2 rows = **10 cards in view**. There are no empty-slot silhouettes; only the parked V2 look had "wells" (`InventoryModel.wellCount :733`). New Figma (11-11, memory): 5 × 3 = 15 cards at 0.72 (194.4 × 241.2; x 439.4 + 211.68·col, y 148 + 274.32·row), `Empty Slots` 1987:46, `Pager` 1972:98 at y 972. | 10 in view today; the new design has 15 per page | 🆕 |
| Card order | `InventoryModel.items :361`. First, crates with a count: NEW first, then by Value from high to low (Cosmic Vault 6,000, Koi 5,000, Neon Arcade 3,000, Street Paint 1,500), then by SortOrder. Then consumables by Order (XP Boost 1, Coin Boost 2, Quest Reroll 3) that have a count or a running boost. NEW is a session-only tracker (Flow) and Final never shows it; opening a card marks it seen. | Crates and consumables only | ✅ (🆕 an order for the new kinds) |
| Paging / scroll | **No pages and no pager.** On PC / Wide / Console / Tablet the grid scrolls on Y by whole rows once there are more than 2 rows (`InventoryLayout:336`, MaxScroll = (rows − 2) × 381). The phone row scrolls on X, but not when the scroll would be under 12 px, so 4 cards don't scroll. The binder only turns scrolling on in those cases (`InventoryScreenFinal:1747-1757`; bar 6 px, white at 80 %). Mouse wheel and touch drag are Roblox's own ScrollingFrame. Gamepad focus eases the scroll to the focused card's row (`scrollFor`, `:2988-2999`, T.Scroll 0.52 s Cubic Out). Q / E and LB / RB already reach `binder:CycleTab`, which is an empty no-op (`:3244`). | Today at most 7 cards, so the PC grid never scrolls | 🆕 |
| Crates | Profile `Crates` = {[CrateId] = count} (schema v8) → view.Crates → `Flow.readView :183`. Ids: StreetPaint, NeonArcade, CosmicVault, KoiCrate (`CrateConfig:101-176`). | 0-999 of each (`CrateConfig:57`). Admin `crate` gives at most 100 per call; one request opens at most 10. | ✅ |
| Consumables | Profile `Consumables` = {[ItemId] = count} and `Boosts` = {Xp, Coins = unix time it runs until} (v10). Items (`ConsumableConfig:56`): XpBoost and CoinBoost (each use adds 30 min, capped at 600 min, ×2) and QuestReroll. | 0-999 of each. A card stays at x0 while its boost runs. | ✅ |
| Skins | Owned as copies in profile `Inventory.Items[instanceId]` = {ItemId (the gun), SkinId, Serial, AcquiredAt}. The view sends `Inventory.Items` = {Id, ItemId, SkinId, Serial}, but Flow.readView keeps only a set of owned SkinIds (used for the odds rows). Catalog = ItemCatalog SKINS (`:192`, `:206`): 48 crate skins + 2 premium Koi skins (TestBundle). The skin worn on each gun is `SkinByGun` (set by RequestWearSkin). Skins show today on the Weapons screen's skin list, the crate frame, the Shop deals, the showroom and the gun in hand. | 0-50, one copy each | 🆕 cards (the data is ✅) |
| Titles | `OwnedCosmetics` (ItemCatalog Slot "Title", Hidden) + `EquippedTitle` (v7); both are in the view (`ProfileSchema:1819`, `:1825`). TitleConfig has 24 entries (`TitleConfig:49-105`): 23 titles + Developer (only the 2 developer accounts). | 0-23 (24 for developers) | 🆕 cards, 🔧 equip |
| Other things a player owns | **Weapons:** 7 arsenal copies in Inventory.Items. InkAK, InkPistol and InkGrenade are free; Burst Rifle 1,500, Shotgun 2,000, Sniper 3,000, RPG 3,500. Each has an ItemCatalog.Rarity (`:167`); they are managed on the Weapons screen. **Specials** (2) are owned by level and never stored. **8 placeholder cosmetics** (Hair / Hat / Eyes / Outfit, 3 start-owned) sit in OwnedCosmetics, but no screen uses them. **Emotes:** 6 fixed ones everyone has; no profile field. **Passives** are kill unlocks (3 per gun), not items. | Weapons: 3-7 | 🆕 weapons if wanted; leave the rest out |
| Card colour / rarity | `InventoryModel.FinalColors :1128` holds the five rarity colours (face / plate): Grey #E9E9E9 / #4D4D4D, Green #01F511 / #44BE5A, Blue #0192F5 / #4467BE, Purple #BC01F5 / #7844BE, Orange #F58F01 / #C58C3C. These are the same five as WeaponsFinalModel.Colors. The colour is picked **per item id, not by rarity**: `FinalCardColor :1136` gives Street Paint Grey, Neon Arcade Green, Cosmic Vault Purple, Koi Orange and every consumable Blue. Crates and consumables have no Rarity field. Skins have one (Common to Legendary); titles use Common / Rare / Epic / Legendary / Mythic / Developer. Orange cards carry the LegendaryShine band (UI.CardShine, 11-08, `:2094`). The new rarity art (sunburst, checker, corner accent tinted per rarity) exists only in WeaponsScreenFinal (11-10, `:1716`) and the match HUD cards. | 5 colours | 🆕 |
| Names / subtitles / pictures | **Crates:** DisplayName + "Weapon Skin Crate" + `CrateIcons :676` (4 uploaded pictures; Koi = rbxassetid://84947905280829). **Consumables:** Name + "Doubles XP for 30 min" / "Doubles coins for 30 min" / "Swaps a weekly quest" + ConsumableConfig.Icon. Each picture needs an `ART_BOTTOM` entry (`InventoryScreenFinal:102`), or it is shrunk to fit. **Skins:** DisplayName + the gun's name (the Shop deal card writes "INK AK SKIN"). No uploaded skin pictures exist anywhere: the game draws a live ViewportFrame of the gun in its placeholder SkinLook (`WeaponModels.icon`, `LoadoutStage.picture :849`), as the crate frame and FinalWeapons do. **Titles:** DisplayName; the look comes from `TitleRender.new(..., { Surface = "Preview" })`, drawn live. | — | ✅ crates / consumables; 🆕 skins / titles |
| Counts | "xN" on a splat at the card's top-left (`finalCountText`). In the pop-up, "xN" sits under the picture (`OWNED_DROP` 13 px). | Crates 1-999, consumables 0-999, skins / titles always 1 | ✅ (🆕 decide whether to hide the count at 1) |
| Pop-up: crate | `Board.Popup` (Box 635.52 × 308.16 at (656, 395)) grows out of the clicked card (0.24 s Cubic Out from 0.4). It holds the Title, the Art, "xN", CONTENTS, Open1-3, a red X and a Notice line; a tap outside closes it. Code: `_popOpen :2506`, `_popData :2356`. | — | ✅ |
| Pop-up: consumable | `Desc` (2 lines) takes CONTENTS' place, then the USE amounts (`finalAmounts :1245`). A boost only offers the uses that still add time under its 10 h cap; Quest Reroll offers x1 only. USE xN sends N RequestUseItem calls one after another (UseGap 1.05 s from the 4th on). | — | ✅ |
| Pop-up: skin | WEAR already exists: RequestWearSkin {ItemId, SkinId} (`Remotes:110`) → Notify WearSkinResult (LobbyController shows refusals). INSPECT already exists: `LobbyController:OpenShowroom { ItemId, SkinId, Name }` opens a try-out room. `WeaponsFinalModel.skins :440` already gives Rarity, Owned, Worn and Source ("KOI CRATE", "TEST BUNDLE"). | — | 🆕 |
| Pop-up: title | EQUIP / TAKE OFF has no remote. `TitleService:Equip` exists on the server, but TitleService registers no remotes ("only the admin `title` command changes titles for now"). | — | 🔧 a new RequestEquipTitle + RequestSchemas + RemoteFuzz template |
| CONTENTS / odds | CONTENTS toggles `List` Row1-Row5 = `finalTiers :1264`. Each row shows the tier name in its colour, "N skins · M owned", the chance % and a bar (its share of the commonest tier). Data = CrateConfig.Odds + the owned SkinIds. There is no per-skin list in Final (the Min look had one). | Koi: 35 / 30 / 18 / 11 / 6 % | ✅ (🆕 a per-skin list) |
| x1 / x5 / x10 | `useCounts :696` / `finalAmounts`. Own 1 → x1; 3 → x1 x3; 5 → x1 x5; 7 → x1 x5 x7; 10 or more → x1 x5 x10. A button is never locked or shown twice. The switch `InventoryMotion.HideUnusable = true`; set to false, it always shows x1 x5 x10, with the unusable ones dark and the notice "You need N more." | At most CrateConfig.MaxOpen = 10 | ✅ |
| Opening, hand-off, return | Pressing an amount (`_amount :2759`) calls `InventoryController:RequestOpen :518`, which refuses Busy / NotInLobby / NotEnough itself, then sends RequestOpenCrate {CrateId, Count} (`Remotes:116`, burst 2, 0.67 / s). CrateService checks it (lobby only; StartAt = now + MenuLead 1.6 s; QueueMax 12 s) and answers Notify CrateResult. **`CrateHandoff = "Auto"`** (`:157`) resolves to **"Frame"**, because MinimalStyle has no LobbyStyle attribute, so isMinimal is true (`CrateController:FrameAvailable :1067`). CrateController:OpenFrame shows **CrateOpenScreen**, the Lobby Minimal 2-D frame at DisplayOrder 38: a build-up, the cards lowest rarity first, Skip, Open ×N again and Done. Done runs `frameDone :605` → UiScreens:Show { Wipe = false } → PlayEntrance + PunchCount → `_startReturn :3071`. **The pop-up is back, at rest, on that crate**; the counts roll at +0.25 s and a refund counts up 0.10 s after that. | ×1-×10 | ✅ |
| A stack runs out | M11, `_runOut :2259` / `_leave :2279`. The pop-up closes (0.75 s), the card shrinks to 0.85 and fades (0.18 s), the rest slide one place back (0.22 s, 30 ms apart) and the corner splats follow. With no cards left, the Empty state shows: "No crates yet" / "They'll be in the Shop when it opens" / SHOP (→ "Soon!"). | — | ✅ (🆕 re-flow across pages; the empty-state text is out of date) |
| Coins | view.Inventory.Coins (else Currency) → `Board.Right.Coins`. During an opening the counter holds the value from before the open (Flow Hold); a refund then counts up (0.60 s Cubic Out, "+N"). | 0-1,000,000,000 | ✅ |
| Gems | Profile `Gems` (added 11-04 by the Shop build, protected by the v13 bump on 11-06) → ProfileView.Gems (`ProfileSchema:1844`) → `Flow.readView :209` → `Board.Right.Gems`. **It shows the real balance**; the comment "the game has no gems yet" is out of date. Sources: Missions (daily 10, Weekly3 25, track tiers 5-25) and the Shop gem packs (product ids still 0). Nothing spends gems yet. | 0-1,000,000,000 | ✅ |
| "+" buttons | Coins.PlusBtn, Gems.PlusBtn and Empty.ShopBtn call `_soon` ("Soon!", `:1451`, `:1466`, `:2843`); InventoryFinal.spec `:814` pins that. `ShopController:OpenAtPacks()` exists (opens the Shop at CURRENCY PACKS), and the lobby HUD (`HudPolished:111`) and Missions already use it. | — | 🆕 |
| Gamepad | InventoryPad builds a NextSelection graph in reading order: ▲ from row 1 goes to the gem "+", ▼ from the last row to BACK. A opens a card; the ring `Board.FocusRing` glides in 0.12 s. X = CONTENTS (CAS **3101**, bound only while the pop-up shows). B → LobbyController "Back" (CAS **3050**) → CloseCard (the crate frame first, then the pop-up) → HandleBack (M13) → Back. LB / RB → TabPrev / TabNext (CAS 3050) → `CycleTab`, a no-op. | — | ✅ (🆕 page turn + wrap at the edges) |
| Keyboard | Backspace = Back; Q / E = TabPrev / TabNext (no-op here); K = Settings. Esc is never bound; no arrow keys. | — | ✅ (🆕 Q / E turn pages) |
| Mouse wheel | Roblox's own ScrollingFrame scroll (only past 10 cards). The lobby camera's wheel zoom (LobbyWalk) ignores input that is already handled. A custom wheel handler exists in SettingsFinal (`_scrollBy(-Z × WHEEL_STEP)` while ScrollingEnabled = false). | — | 🆕 wheel → page |
| Touch | A tap opens a card (the press starts on touch-down, M4); a tap outside closes the pop-up (D32). Hit boxes are at least 44 pt. Drag scrolling is Roblox's own: the phone row on X, tablet rows on Y. | — | ✅ (🆕 swipe between pages) |
| Layouts | `InventoryLayout.mode :272` picks by the last input. **PC:** 1920 × 1080 board. **Wide** (wider than 16:9 + 0.01): BACK and the bars pinned to the screen edges. **Console** (gamepad): board × 0.92. **Tablet** (touch, short side ≥ 500 pt): canvas H 800 (W ≥ 1067), 2 × 5 at 0.7 (189 × 234.5, steps 205.8 × 266.7), pop-up × 1.1, BACK 228.8 × 75.4. **Phone** (short side < 500 pt): canvas 1097 × 507 (W ≥ 900), one row at 0.9 (243 × 301.5, step 263, x0 44, strip y 56-432), pop-up × 1.14 at y 110, BACK 176 × 58. | — | ✅ (🆕 for 5 × 3 + pager) |
| INVENTORY badge | `Flow.badge :349` counts every unopened crate + NEW consumables → `LobbyController.WireInventoryBadge :3138` → HudPolished SetBadge("Inventory", n). The LobbyScreen gui has **`Badges = false`** (since 11-05), so the badge never shows (`HudPolished:2271`). The template still holds Hotbar.Categories.InventoryBtn.Badge (Dot + Count). | Hidden | ✅ (keep it off) |
| Specs to keep green | Tests.Inventory (16 modules: CrateHandoff, ConsumableService, InventoryController, InventoryFinal, InventoryFx, InventoryInk, InventoryLayout, InventoryModel, InventoryModelFinal, InventoryMotion, InventoryMotionFinal, InventoryPad, InventoryScreen, InventoryScreenMin, InventoryScreenV2, RequestOpenCrate) and Tests.Crates (13). Also: UIKit.Contracts (26 screens, `:331`), UIKit.OpenWipe (InventoryScreen is in the wipe list, `:73`), UIKit.UiScreens (unique DisplayOrders), Lobby.LobbyFlow (Inventory → InventoryScreen, `:104`), Core.Contracts, QA.Integration.RemoteFuzz (every client remote needs a TEMPLATES entry, `:58`), Data.ProfileSchema (a new top-level field = a version bump + a migration step, the 11-06 rule), Data.WearSkin, Titles.*. **Paging will change these:** InventoryLayout.spec (two rows + row scroll `:487`, phone row `:534`, scrollFor `:715`), InventoryFinal.spec (order and colours `:360`, "Soon!" `:814`, CycleTab `:352`, layouts `:923`), InventoryPad.spec (the ring follows a scroll, `:398`). | Last runs (11-05): Inventory 351 / 0, Crates 165 / 0, Lobby 951 / 0 | must stay green |

## Facts

1. **What the screen is.** The ScreenGui `StarterGui.UI.InventoryScreen` has the attributes `Look = "Final"`,
   `Version = "InventoryV2"`, `FinalFigma = "1606:1144 FInalInventory"` and Design 1920 × 1080. It holds three
   looks: `Screen` (V2), `Minimal` (Lobby Minimal) and `Final` (hidden at rest, 167 nodes), plus the `Scaler`
   LocalScript. Rollback = remove `Look` (`reference/final_inventory/build/lead/rollback.lua`).
2. **What it lists.** Only crates and consumables are Inventory items today (`InventoryModel.items :361`).
   Skins, titles, weapons and gems are owned and synced, but the Inventory doesn't list them (gems only as the counter).
3. **Why it never fills.** The most cards possible today is 7 (4 crate types + 3 consumables), so the PC grid never
   uses its 10 slots and never scrolls. Rows past 10 are built (ScrollingFrame, row scroll) but have never been
   needed. The phone row scrolls from 5 cards.
4. **Page keys are already wired.** Q / E and LB / RB already reach the Inventory: `InputRouting:76` allows
   TabPrev / TabNext on "Inventory" → `LobbyController:2224-2225` → `InventoryController:CycleTab :1426` → the
   binder's `CycleTab`, an empty no-op (`InventoryScreenFinal:3244`). That is a ready hook for page turns. The pad
   graph takes the card list after every re-lay (`InventoryPad.Grid :392`), so it can be given one page at a time.
5. **What the client data lacks.** `Flow.readView :183` reads Crates, Consumables, Boosts, Coins, Gems, Quests and a
   set of owned SkinIds. It does not read OwnedCosmetics, EquippedTitle, SkinByGun, Seen or the full item list, and
   the Studio DevBridge `FakeData` only takes Crates / Consumables / Boosts. The binder treats every non-crate as a
   consumable (`_popData`, `_amount` → actions.Use), so new kinds need their own pop-up branches and must never send
   RequestUseItem.
6. **(b) Skin catalog.** CrateConfig has 4 crates × 12 skins = **48**. Each crate holds 4 Common, 3 Uncommon,
   2 Rare, 1 Epic and 2 Legendary. SkinId = `<ItemId>_<Name without spaces or dashes>`; the ids, in CrateConfig
   order:
   - **StreetPaint** (Value 1,500; odds 52/27/13/6/2): InkPistol_PrimerGrey, InkShotgun_TrafficCone,
     InkBurstRifle_BrickRed, InkAK_Chalk, InkAK_DripStripes, InkSniper_CheckerTag, InkPistol_Stencil,
     InkShotgun_BubbleLetters, InkRPG_HazardTape, InkBurstRifle_ThrowUp, InkAK_Wildstyle, InkSniper_Masterpiece.
   - **NeonArcade** (3,000; 45/28/15/8/4): InkPistol_CabinetBlack, InkAK_ButtonBlue, InkShotgun_JoystickRed,
     InkSniper_TokenGold, InkBurstRifle_Scanline, InkAK_PixelCamo, InkRPG_GridRunner, InkShotgun_NeonTube,
     InkPistol_HoloChip, InkSniper_Synthwave, InkAK_HiScore, InkBurstRifle_Overclock.
   - **CosmicVault** (6,000; 35/30/18/11/6): InkPistol_MoonDust, InkShotgun_NightSky, InkAK_CometGrey,
     InkRPG_Satellite, InkBurstRifle_Starfield, InkSniper_OrbitRings, InkPistol_Aurora, InkAK_Meteorite,
     InkShotgun_GildedComet, InkPistol_Supernova, InkSniper_Nebula, InkAK_EventHorizon.
   - **KoiCrate** (5,000; 35/30/18/11/6): InkPistol_RiverStone, InkShotgun_Bamboo, InkAK_RicePaper, InkRPG_InkWash,
     InkBurstRifle_CherryBlossom, InkSniper_Tide, InkPistol_PaperLantern, InkAK_TidePool, InkShotgun_Lotus,
     InkSniper_GoldenCarp, InkAK_KoiPond, InkBurstRifle_DragonGate.
7. **Total skins = 50:** the 48 crate skins + the 2 premium TestBundle skins InkAK_Koi and InkPistol_Koi (Legendary,
   Robux only). By gun: AK 13, Pistol 10, Shotgun 8, Sniper 8, Burst Rifle 7, RPG 4, Grenade 0. By rarity: 16 Common,
   12 Uncommon, 8 Rare, 4 Epic, 10 Legendary. No skin is Mythic. The Shop's daily deals sell the crate skins for
   Robux, so they add no new skins.
8. **(b) A skin is owned at most once.**
   - Crates grant only a first copy, plus the base gun when it is missing (`CrateCore:19-20`, `:501`).
   - A duplicate refunds half the crate's Value: Street Paint 750, Neon Arcade 1,500, Cosmic Vault 3,000, Koi 2,500
     coins.
   - Admin `give` reports an owned item instead of granting it.
   - A Shop deal pays gems instead when the skin became owned before its receipt.

   So a skin card is always x1. Since the base gun is always granted too, wearing a crate skin can't fail with
   "NotOwned".
9. **(a) Titles.** There are 24: Common 1, Rare 4, Epic 6, Legendary 8, Mythic 4, plus Developer. Mythic and
   Developer fall outside the five card colours.
   - **Where they show:** overhead in matches (TitleController.OverheadTitles), in the TAB leaderboard rows (RowTitles)
     and over lobby walkers / the pedestal (LobbyTitle). The Missions track names two as rewards, as text
     ("TITLE: FRESH INK").
   - **No menu lists owned titles or equips them.**
   - **Equipping:** only the admin `title <id | none>` command (TitleService:GiveAndEquip). Developers wear Developer
     automatically on load.
   - **Granting without equipping:** Missions track tiers 10 (Fresh Ink) and 16 (Tidal Wave). An already-owned title
     pays 500 coins instead.
10. **Gems are real now** (the old PLAN §4 marked them 🔧). Nothing in the game spends gems; they can't buy crates.
11. **Shop links still say "Soon!".** The Inventory's "+" buttons and its SHOP button still answer "Soon!", although
    the Shop is live (`WeaponShopScreen` Version "ShopFinal") and `ShopController:OpenAtPacks()` already serves the
    lobby HUD and Missions. The empty-state line "They'll be in the Shop when it opens" is out of date for the same
    reason.
12. **Skin pictures.** No skin pictures are uploaded anywhere in the game (ShopCatalog: "no skin renders exist yet").
    Every skin picture is a live ViewportFrame of the gun in its placeholder colour look. A page of 15 skins = 15
    ViewportFrames.
13. **Crate sources:** the admin `crate` command and the Missions track (tier 12 Street Paint, tier 19 Koi).
    **Consumable sources:** weekly quests (slot 1 XP Boost, 2 Coin Boost, 3 Quest Reroll), Missions track tiers 3, 5,
    8 and 14, and the admin `item` command.
14. **The crate opening today** is the Lobby Minimal 2-D frame (CrateHandoff Auto → Frame). The 11-11 crate-opening
    plan is not built (memory: crate-opening-plan): 3-D "Burst" crates on the ground, MenuLead 1.6 → 0.35 s, back on
    the crate's pop-up (D11), no "+N" tag. Any new Inventory must keep the PunchCount / `_startReturn` hook that
    re-opens the pop-up on the crate.
15. **(c) No badge or count shows on the INVENTORY button.** It is computed, but `Badges = false` hides it. The 11-05
    no-badges rule and the crate plan's round 5 say: don't add counts or badges to the lobby bar unless asked.
16. **TV detection differs.** The lobby HUD uses `GuiService:IsTenFootInterface()` (× 1.12 inside a 90 % safe area).
    The Inventory's Console layout (× 0.92) follows the last input being a gamepad.
17. **Profile caps.** Weapons + skins are copies capped at `DataConfig.MaxInventoryItems` = 200; a maxed profile uses
    57. OwnedCosmetics is capped at 500; the Seen keys ("Skin:<SkinId>" NEW marks, used by the Weapons screen) at 256.
    The schema is **v13** (`Migrations:76`). Every ownable is already in the view, so the redesign needs no schema
    change unless it stores new state (e.g. "seen in Inventory"); that would be a version bump + a migration step.
18. **Phone page size is open.** Today's phone layout is one sideways row of 0.9-size cards (4 in view on 1097 px).
    A 5 × 3 page at that size does not fit the 507 px tall phone canvas, so the phone and tablet page sizes are plan
    decisions.
19. **Total ownable items, maxed profile (sizes the pages):**
    - **80 cards** for a normal player: 4 crate stacks + 3 consumable stacks + 50 skins + 23 titles = **6 pages of 15**
      (the last page holds 5).
    - **81** for a developer (+ Developer).
    - With the 7 weapons added: **87 / 88**, still 6 pages (the last holds 12 / 13).
    - Adding the 8 unused placeholder cosmetics would make 95 / 96 = 7 pages (not recommended).
    - The Figma pager sample "‹ 30/50 ›" is far above anything a profile can reach.
