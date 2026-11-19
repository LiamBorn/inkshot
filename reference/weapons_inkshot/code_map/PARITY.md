# Weapons screen parity checklist (today's InkShot Loadout, binder V2)

Read-only audit, 2026-10-28, for the "Weapons" redesign (a V3 binder with V2's API). Source: the byte-exact dump of
the live place, `reference/final_gameplay_hud/build/cleanup/dump/stage3/src/` (every path below is relative to it).
Static template texts (the kills pill's caption, the BACK label, any icons baked into tiles) are in the
`StarterGui.UI.WeaponsScreen` template, which this dump does not contain (`tree.json` lists scripts only).

Abbreviations (all `file:line`):

| short | file |
|---|---|
| LC | `StarterPlayer/StarterPlayerScripts/Client/Controllers/LobbyController` |
| CTL | `StarterPlayer/StarterPlayerScripts/Client/Controllers/LobbyController.lua` |
| D | `LC/Screens/WeaponsScreen.lua` (dispatcher) |
| V2 | `LC/Screens/WeaponsScreenV2.lua` (today's binder) |
| V1 | `LC/Screens/WeaponsScreenV1.lua` (the rollback binder) |
| LM | `LC/LoadoutModel.lua` |
| WM | `LC/WeaponsModel.lua` |
| ST | `LC/LoadoutStage.lua` |
| WP | `LC/WeaponPreview.lua` |
| LR | `LC/LoadoutRules.lua` |
| SM | `LC/ShopModel.lua` |
| SR | `LC/Showroom.lua` |
| GP | `LC/Screens/GunPreviewScreen.lua` (the showroom HUD, try-out mode) |
| IR | `LC/InputRouting.lua` |
| LF | `LC/LobbyFlow.lua` |
| CM | `LC/Common.lua` |
| HN | `LC/Screens/LobbyScreen/HudNew.lua` (the live lobby HUD) |
| POL | `StarterPlayer/StarterPlayerScripts/Client/Controllers/UiScreens/ScreenPolicy.lua` |
| FX | `StarterPlayer/StarterPlayerScripts/Client/UI/UiFx.lua` |
| PC | `ReplicatedStorage/Shared/Config/PassiveConfig.lua` |
| IC | `ReplicatedStorage/Shared/Config/ItemCatalog.lua` |
| SC | `ReplicatedStorage/Shared/Config/SpecialConfig.lua` |
| SPv2 | `ServerStorage/Tests/Lobby/WeaponsScreenV2.spec.lua` |
| SPlm | `ServerStorage/Tests/Lobby/LoadoutModel.spec.lua` |

---

## 1. Binder API

### 1.1 Construction and the dispatcher

| what | details | refs |
|---|---|---|
| `WeaponsScreen.new(gui, ctx, actions)` | The controller's only constructor call. The dispatcher binds V2 when `gui:GetAttribute("Version") == "LoadoutV2"`, else V1. V2 is required lazily. | D:21-33; CTL:2577 |
| When | At boot, in bind order Lobby → Weapons → Shop; a late screen binds later through LateScreens (then `catchUp` refreshes it and, if the flow already shows it, re-shows it with its entrance). | CTL:2696-2713, 2681-2692, 2660-2679 |
| Failure | The whole bind runs in `pcall`. Any error (a missing template part: V2 `need()` raises "WeaponsScreenV2: the template has no <path>") leaves `weaponsUi.Binder = nil` and logs "the Weapons screen failed to bind (the lobby carries on without it): …". The screen is then off. | CTL:2538, 2630-2633; V2:150-156 |
| Dispatcher exports | `Tabs`, `SkinsPerPage` (6), `ConfirmWindow` (V1 re-exports, no live reader), `V2Version = "LoadoutV2"`, `isV2(gui)` (SPv2 uses the last two). Types: `Actions = V1.Actions & { Preview? }`, `View`, `Binder` = V1's. | D:13-25; V1:39-72; SPv2:248-257 |

### 1.2 Methods the controller calls

"Contained" = called through `weaponsUi.Call` (pcall; each failing method is logged once as "WeaponsScreen:%s failed: %s",
CTL:504-514). Everything else is called **directly**: a V3 that throws there breaks the controller path.

| method | args → returns | called from (CTL) | when | what V2 does |
|---|---|---|---|---|
| `Refresh(view)` | `view = { Data, Loadout, Purchase }` (CTL:498-500) | `weaponsUi.Refresh` 515-517 ← `refreshScreens` 527-528 (every profile update 1040, every local edit 891/915/2588/2601, refusals 1178/1195, overlay expiry 2244/2259, quest coin hold 2805, late bind 2673); `showScreen` 620 (before showing, after resetting `purchase` to idle 619); `buy` 982-984; PurchaseResult 1160-1162; purchase resolve in `step` 2276 (the last three only while shown). Contained. | many times; also while hidden | Unlock burst if the shown item just became owned while `gui.Enabled` (1120-1125); rebuilds `ownedSeen` (1126-1130); slot cards' names + pictures with the slot's skin (1131-1137); ability tiles' names ("SOON") + pictures (1138-1145); first call or no item → show the hovered slot's equipped item, else repaint the card (1146-1150); on Select re-lays the tiles with fresh flags (1151-1153). V2:1116-1154 |
| `SetCurrency(coins, gems?)` | gems always `nil` from the controller | `refreshScreens` 529, `showScreen` 621. Contained. | with every refresh / show | First call sets the counter at once, later changes count up 0.7 s; gems shown as given (0). V2:1215-1226 |
| `PlayIntro()` | – | `showScreen` → `UiScreens:Show{ OnReveal }` 634-640, only when it is not a Back (stack got shallower, 596) and the screen is still the shown one. Contained. | each fresh open, as the open wipe's hole opens | Resets to Home / Primary / items / no search if it was left on Select, in skins or with a query; replays the open dropdown; whoosh sound. V2:1155-1168 |
| `Step(dt)` | seconds | `step` 2297-2298 every frame while `shownScreen == WeaponsScreen` (also while the PREVIEW room covers it). Contained. | every frame while shown | The only clock: stage, motion, tiles, buttons, passives, toasts, version ping. dt clamped 0..0.25, NaN → 0. V2:1289-1415 |
| `CycleTab(direction)` | -1 / +1 | `runAction` TabPrev/TabNext 2129-2131 (Q / E, LB / RB). Contained. | key press | Order Primary → Secondary → Utility → Ability1 (wraps). Home: previews the next slot's equipped item; Select: re-enters the list of the next slot. V2:38, 1179-1191 |
| `HandleBack() → boolean` | – | `runAction("Back")` 2118-2127 (Backspace / gamepad B), in `pcall`; true = handled, else `dispatch{Kind="Back"}` 2128. Optional (checked with `~= nil`). Also V2's own BACK button (1033-1038). | Back key | focused search → release; query → clear; skins → items; Select → Home; Home → false. V2:1240-1258 |
| `GetDefault() → GuiObject?` | – | `defaultFor` 566-567 ← `showScreen` 626-630 (SetDefaultSelection; selected at once on gamepad), settings closing 2224-2226, bundle card closing 1415-1417, PREVIEW returning 1594. Direct. | on show / after an overlay | Select: the shown tile's button, else EquipBtn; Home: the hovered slot's card, else PrimaryCard. V2:1277-1284 |
| `GetSelection() → (itemId?, skinId?)` | – | `skinsItem` 1638-1640 ← `showroomEntry("Skins")` ← the `Bundle` action. Direct. | IN BUNDLE press | Returns the shown item and the skins-mode skin. V2:1212-1214 |
| `Notice(text?, kind?)` | kind "Good" / "Error" / nil | `soon` 443, `profileReady` 873, `buy` 966, `loadoutNotice` 1119, PurchaseResult 1149 / 1157, `overlayNotice` 1308, `step` 2274. Direct. | any controller message | A toast: "Good" Green, "Error" Red, else White; text containing "unlocked!" Gold; empty text ignored. V2:1227-1236 |
| `SetInkColor(color)` | Color3 | once after `new` with `Common.LobbyInk` 2628 (inside the bind pcall) | bind | No-op ("no ink in this design"). V2:1237-1239 |
| `SetCategory(name)` | "Primary" / "Secondary" / "Utility" / "Abilities" / "Special" / "Ability" / "Ability1" | DevBridge "Weapons" only 2451-2453. Direct. | Studio tools | Opens that slot's list (ability names → Ability1). V2:1169-1178 |
| `Select(itemId, skinId?)` | – | DevBridge "Weapons" only 2454-2456. Direct. | Studio tools | Opens the item's slot list, shows it; a non-default skin switches to skins mode on it. V2:1192-1211 |
| `Inspect() → table` | – | DevBridge "State" 2373, "Weapons" 2457. Direct. | Studio tools / specs | See 1.4. V2:1417-1458 |
| `Destroy()` | – | never called by the controller (the binder lives for the session); specs only (SPv2:160, 739). | – | Disconnects, destroys tiles, passives, toasts, stage, pictures and every descendant marked `LoadoutRuntime`; idempotent. V2:1460-1491 |

### 1.3 Fields the controller reads

| field | reader | meaning | refs |
|---|---|---|---|
| `.Preview` | DevBridge "Drag" 2417-2428 (`Grab` / `Drag(x, y, dt)` / `Release` / `GetState`) | the stage's WeaponPreview while a 3D gun shows, nil while an icon shows | V2:265, 346, 479, 1298; ST:30-32, 704 |
| `.HandleBack` | existence check 2122 | V1 has none | CTL:2122 |
| `.Gui`, `.Design = "V2"` | none live (`Design` only in `Inspect` / specs) | | V2:34, 265 |
| DevBridge "Press" `{ Screen = "WeaponsScreen", Path }` | activates any template path with `UiFx.Activate` (playtest recipes depend on V2's paths) | | CTL:2399-2403 |

Semi-private fields V2 exposes on the binder: `_p` (the parts table, 302), `_card` (the current card, 474), `_buttonSig`
(737), `_currencySet` (1220-1224), `_layoutTiles(instant)` (624-663).

### 1.4 Test hooks

| hook | behaviour | refs |
|---|---|---|
| `_press(name) → boolean` | Runs a wired button's handler as a click would. Names: `Equip`, `Grey`, `Buy`, `Preview`, `Skins` (the five Select buttons), `Primary`, `Secondary`, `Utility` (slot cards), `Ability1`-`Ability3`, `CoinAdd`, `GemAdd`, `Back`. false = unknown name. A hidden or disabled button still does nothing (the handler checks `Visible` / `Enabled`). | V2:1260-1269, 933-938 |
| `_pick(key) → boolean` | Picks a list tile by item id (items mode) or skin id (skins mode); false when the tile doesn't exist or is hidden by the search ("a click can't reach it either"). | V2:1270-1276 |
| `Inspect()` | `{ Design, Page ("Home" / "Select"), Slot, HoverSlot, Item, Skin, ListMode ("Items" / "Skins"), Search, Title, Kills (nil when the pill is hidden), Rows = {Label, Value}×6, Buttons = {Role, Face, Text, Kind, Enabled}, Tiles (visible keys in order), Toasts (texts), Coins (counter text), Version, Passives (badge count), Stage (stage:Inspect()), Selected (Data.Selected) }` | V2:1417-1458 |
| Module statics | `Design`, `RuntimeAttribute = "LoadoutRuntime"` (SPv2:261), `Slots`, `AbilityKeys`, `TabOrder`, `PhoneHeight = 500` (unused), `Motion` (pure motion functions) | V2:33-39, 54-135 |
| Stage | `stage:Inspect()` → `{ ItemId, SkinId, Kind, Visual ("Model"/"Icon"/"None"), Locked, Soon, Swapping, Dim, Flash, Padlock{Visible, Drop, Alpha, Scale, Rotation}, Bursting, Shards, Bob, Sway, Tilt, Roll, Slide, Pop, Alpha, Ghost, Tint, HasModel, Look, Icon, PlaceholderLock, Now }` | ST:772-804 |

### 1.5 Template contract V2 relies on (for comparison with the V3 template)

`Screen.Board.` + : `Title`, `KillsPill` (+`.Count`), `Currency` (+`.CoinCounter`, `.GemCounter`, `.CoinAddBtn`,
`.GemAddBtn`), `WeaponCard` (+`.Picture` {`Face`, `ItemName`, `Icon`, `Passives`}, `.Row1`-`.Row6` {`Label`, `Value`}),
`Render`, `BigLock` (its `Image` is the padlock art), `Home.Cards.{Primary,Secondary,Utility}Card` {`Icon`, `ItemName`},
`Home.Abilities.Ability1`-`3` {`Icon`, `ItemName`}, `Select.Buttons.{EquipBtn, GreyBtn, BuyBtn, PreviewBtn, SkinsBtn}`
(each `Label`, optional `Coin`), `Select.SearchBar` {`Input` (TextBox), `Placeholder`, `Count`, `Ring`}, `Select.List`
{`Scroll` (ScrollingFrame), `Empty`}, `BackBtn`, `Version`, `Toasts`, `Templates` {`Tile` {`Face`, `Icon`, `ItemName`,
`Locked`, `Lock`, `Price`, `Selected`, `Equipped`, `Chip`{`Label`}, `Sheen`}, `Toast`, `Passive` {`Tier`}}
(V2:266-301, 599-601, 843; SPv2:195-207). Attributes: ScreenGui `Version = "LoadoutV2"` (D:21); `Face_Common` …
`Face_Legendary` on `Templates.Tile` and `WeaponCard.Picture` (V2:332-337). Template rules the spec enforces: every
GuiObject anchored 0.5, 0.5; no runtime-marked instance in the template; no Border UIStroke on a TextLabel;
`Templates`, `Select`, `BigLock` hidden; ScreenGui disabled (SPv2:267-293). A text may be a TextLabel or an imported
`Frame{Text, Shadow}` (both written) (V2:158-185).

---

## 2. Actions and ctx

### 2.1 Actions (built at CTL:2577-2627)

| action | args | V2 calls it | what the controller does | refs |
|---|---|---|---|---|
| `Equip` | `(itemId, skinId?)` | EQUIP press (Kind "Equip"); specials pass `nil` skin; items mode always passes `nil` (resets the slot's skin) | `edit`: index = `data.Selected`; a Special → `LR.withSpecial`; else slot = `LR.slotOf` (WeaponConfig) or `Arsenal.Slot`; no slot → ignored; `LR.withItem` (skin `nil`/Default clears the slot's skin) → `editLoadout`: `profileReady` check, overlay shown at once (until now + 4 + 0.35 + 1 s), save after 0.35 s, max 1 RequestSaveLoadout a second | V2:956-964; CTL:2560-2576, 907-934, 138-142; LR:165-190 |
| `Buy` | `({ ItemId, SkinId = "Default", Group = "ForSale", Owned = false, Price })` | price press (Kind "Buy" and "Confirm"); never for Kind Need / Source / Bundle / Soon / Pending | `buy`: `profileReady`; `ShopModel.press` → Confirm (3 s window) or Pending (8 s timeout) + send; < 1 s since the last send → idle + "Please wait a moment"; `RequestPurchaseItem { ItemId, SkinId? }`; a failed fire → `refuse`; Refresh if shown | V2:948-955; CTL:952-985; SM:80-81, 267-311 |
| `SelectLoadout` | `(index)` | **never** | `selectLoadout`: `profileReady`; same index → click sound; pending select shown 4 s; RequestSelectLoadout spaced 0.5 s | CTL:2580, 880-904 |
| `SetPassives` | `(itemId, list)` | passive badge toggle | `profileReady`; overlay `weaponsUi.Passives[item]` (until now + 4 + 2 s); queued in `PassiveSends`; `step` sends one `RequestSetPassives { ItemId, Passives }` a second | V2:827-830; CTL:2581-2589, 2279-2288 |
| `MarkSeen` | `(keys)` | **never** | adds unseen keys to `weaponsUi.Seen` + `SeenQueue`; `step` sends batches of ≤ 32 `RequestMarkSeen { Keys }` a second | CTL:2590-2603, 2289-2296 |
| `Bundle` | `(itemId)` | grey "IN BUNDLE" press (Kind "Bundle") | `showroomEntry("Skins")`: if the card or a room is open → nothing; item = `binder:GetSelection()`; the first bundle **on sale with any skin for that item** → `openCard(bundle, wipe = true)`; none → "No bundle with this skin is on sale right now" (Error) | V2:965-966; CTL:2604-2609, 1619-1662, 1358-1396 |
| `Soon` | `(button, what)` | coin + ("Buying coins"), gem + ("Gems"), PREVIEW when no `Preview` action ("Preview") | `what == "Skins"` / the shop's chest string may open the bundle card; else `Common.wobble(button)` + Notice "<what> - coming soon" (White) | V2:1025-1032, 941-945; CTL:432-447; CM:268-289 |
| `Preview` | `(itemId, skinId?)` | PREVIEW press (items mode: skin always `nil`) | ignored while the card or a room is open; `Showroom.tryOutBundle` nil → "This can't be previewed"; `openRoom(request, 1, nil)` false → "The preview room isn't ready yet" | V2:940-945; CTL:2613-2623, 1464-1560; SR:204-224 |
| `Back` | `()` | BACK button when `HandleBack()` returns false (Home) | `dispatch{ Kind = "Back" }` → LobbyFlow pops "Loadouts" → the lobby | V2:1033-1038; CTL:2624-2626; LF:409-418 |

### 2.2 ctx (built at CTL:2547-2558)

| field | value | read by | refs |
|---|---|---|---|
| `Catalog` | `ItemCatalog.Items` | WM.price/name/slotOf/owns(special)/items; LM.kindOf | WM:67-121, 125; LM:293-296, 358 |
| `Skins` | `ItemCatalog.Skins` | LM.card (skin title); WM.skinSource / skins | LM:722; WM:489, 522 |
| `Weapons` | `WeaponConfig.Weapons` | **nothing on this screen** (the controller's `edit` reads WeaponConfig directly) | CTL:2550, 2568 |
| `Stats` | `STATS { Weapons, Subs, HeadMultiplier, MaxInk }` | `WeaponStats.definition`, WM.stats | CTL:338-343; LM:364, 592; WM:378 |
| `WeaponStats` | the WeaponStats module | LM.kindOf / definitions; WM.stats / fire mode | LM:362, 588; WM:176, 377 |
| `Passives` | PassiveConfig | LM.definitions (EffectsEnabled, find); WM.passives / toggle / newKeys / stats | LM:596; WM:384, 557, 583, 614 |
| `Rarity` | Config.Rarity (`Order`) | WM.rarityRank (skins order) | WM:510-517 |
| `Crates` | `CrateConfig.ById` | WM.skinSource (crate DisplayName) | WM:495-497 |
| `Bundles` | `BundleCatalog.Bundles` | WM.skinSource (bundle DisplayName) | WM:500-502 |
| `SpecialConfig` | SpecialConfig | LM ability rows; WM.abilityRows | LM:685-699; WM:460-463 |
| `AbilityKey` (optional) | not set by the controller | LM KEY row override (default "Q / 4") | LM:197-198, 699 |

### 2.3 view fields read

`Data`: `Coins`, `Owned[itemId][skinId]`, `WeaponKills`, `Passives[itemId]`, `Seen[key]`, `Loadouts`, `Selected`
(WM:96, 166, 532, 551, 576; LM:284-291, 506, 801; V2:393, 1456). `Loadout`: `Primary`, `Secondary`, `Utility`,
`Special`, `Skins[slot]` (LM:372-407; V2:921, 1135). `Purchase`: `Phase`, `ItemId`, `SkinId` (LM:783-797; WM:238-252).
Before the first Refresh V2 uses `{ Coins = 0, Owned = {}, Loadouts = {}, Selected = 1 }` (V2:392-397).

---

## 3. User-facing features (numbered checklist)

### 3.1 Getting there, pages, leaving
1. Opened from the lobby HUD's Loadout (Weapons) button: `actions.Open("Loadouts")`; the press also zeroes that button's NEW count (HN:800-803, 829-833). LobbyFlow maps "Loadouts" / "LoadoutEdit" / "Weapons" to `WeaponsScreen`, one level above the lobby (LF:100-103, 304-314).
2. Opening plays SPAWN's splat wipe (OpenWipe) and the "Pop" transition (fade + scale 0.94 → 1), sounds "UiOpen" / "UiClose"; coming back to it (shallower stack) skips the wipe (POL:37-40, 85-86, 97; CTL:595-597, 631).
3. The entrance intro plays at the wipe's reveal on every fresh open (CTL:634-640; V2:1155-1168).
4. The lobby avatar steps out of the shot while the screen shows: the screen has its own 3D gun (CTL:582-585, 601).
5. One screen, two pages: **Home** (slot cards + ability tiles) and **Select** (the list for one slot); the "locked" look is the Select page showing something not owned (V2:11-12).
6. On both pages: title, kills pill, coin / gem counters, the weapon card (picture + 6 rows), the big gun, BACK, the version line, toasts (V2:268-283).
7. A fresh open starts on Home, Primary, items list, empty search (if it was left on Select, in skins or with a query) (V2:1158-1165; reason in V2:1156-1157).
8. Coming back from PREVIEW keeps page, slot, list, search and the shown item (no intro) (V2:1156-1157; CTL:1574-1596).
9. Leaving: BACK on Home, or Backspace / gamepad B once there is nothing left to back out of (V2:1033-1038, 1240-1258; CTL:2112-2128) → the lobby (LF:409-418).

### 3.2 Home page
10. Three slot cards, left to right PRIMARY, SECONDARY, UTILITY: the equipped item's full name (DisplayName) and a static picture wearing the slot's equipped skin (V2:36, 1131-1137). Design size 455 × 150, 22 px apart (SPv2:297-306).
11. Hovering a slot card previews its equipped item (title, kills, card, big gun) without opening it (V2:996-1001).
12. Clicking a slot card opens its list (V2:992-995, 865-879).
13. Three ability tiles (120 × 120, SPv2:307-310): Ability 1 = the loadout's Special (its name + white art); Abilities 2 and 3 read "SOON" with the Rain Cloud / Splash art tinted (150,146,172) (V2:1138-1145; LM:119-121; ST:157-163, 865).
14. Ability 1 opens the abilities list (V2:1003-1012).
15. Abilities 2 / 3 (or Ability 1 without a Special) stay on Home: white toast "Ability slots 2 and 3 open when new abilities arrive" (V2:1005-1010; LM:911-912).
16. Hovering an ability tile previews it; SOON tiles preview a "Rain Cloud" / "Splash" card of dashes (V2:1013-1018; LM:121).
17. No action buttons on Home (V2:729; SPv2:419).
18. Q / E (LB / RB) on Home moves the previewed slot (Primary → Secondary → Utility → Ability 1, wrapping) without opening it (V2:38, 1179-1191).

### 3.3 Header, currency, version, BACK
19. Title = the card title: the item's name, or "<item> · <skin>" for a non-default skin ("Ink AK · Koi") (LM:719-727; V2:451).
20. Kills pill: `Count` = all-time kills with the item, comma formatted ("1,243"), counting to a new value in 0.4 s; shown only for owned, unlocked (gun and skin), non-SOON items, and for abilities only above 0 kills (V2:452-459, 1371-1372; LM:750-751).
21. Coin counter "2,500" from the profile; a change counts up in 0.7 s, the first value is instant (V2:1215-1226, 1367-1368; SPv2:695-705).
22. Gem counter always "0" (the controller passes no gems) (CTL:529, 621; V2:1225, 1370).
23. Coin "+": white toast "Buying coins - coming soon" and the button wobbles (V2:1025-1028; CTL:432-447; CM:268-289).
24. Gem "+": "Gems - coming soon" (V2:1029-1032).
25. Version line "v<PlaceVersion> (BETA) • <Country> • <ping>ms", the ping refreshed every second; country from LocalizationService (12 codes named in V2, 43 in LM, else the raw code), "United States" until it answers; missing parts left out (V2:387, 1103-1111, 1405-1414; LM:210-255, 919-933).
26. BACK: backs out inside the screen first (search, skins, list), then leaves (V2:1033-1038).

### 3.4 The weapon card
27. Card picture: the rarity's face art (template attributes `Face_<Tier>`), the card title, a small static render (guns tilted -6°; abilities' 2D art at 84 %; SOON art tinted) (V2:332-337, 480-500; ST:166-167, 830-895).
28. The picture flips round in 0.24 s when the item changes; the face and name swap halfway (V2:118-124, 485-500).
29. Gun rows (Primary, Secondary and the RPG): "DAMAGE PER SECOND", "DAMAGE" (shotgun "<n> x8"), "HEADSHOT DAMAGE", "FIRE RATE" ("600 RPM"), "RANGE" ("64 STUDS"), "FIRE MODE" ("AUTO" / "BURST" / "PUMP" / "CHARGE" / "SEMI" / "SINGLE") (LM:181, 642-659; SPlm:223-230, 685-716).
30. Grenade rows: "DAMAGE" ("<max> → <min>"), "BLAST RADIUS" ("<r> STUDS"), "INK COST" ("<n> INK"), "THROW SPEED" ("<n>"), "FUSE" ("<s> s"), "TYPE" ("THROW") (LM:182, 660-674; SPlm:718-731).
31. Ability rows: "EFFECT" ("LEAP + SLAM" / "STORM CLOUD"), "DAMAGE" (Slam "<max> → <min>", Tempest "<n> /s"), "AREA" ("<r> STUDS"), "LASTS" (Slam "INSTANT", Tempest "<d> s"), "LOCK AFTER USE" ("5 s"), "KEY" ("Q / 4") (LM:183, 196-198, 675-699; WM:459-486; SPlm:733-764).
32. SOON and unknown items: the ability labels with six "—" (LM:117, 184, 700-704; SPlm:766-781).
33. ▲ / ▼ after a value, against the item equipped in the same category when it is a different item of the same kind: green "▲" (#7DFF5A) = better, red "▼" (#FF5A5A) = worse; higher is better except the grenade's INK COST and FUSE; FIRE MODE / TYPE / KEY never; abilities compare AREA only; equal at one decimal = no arrow; the RPG (Gun) and the grenade (Utility) never compare (LM:187-193, 708-744; V2:49, 518-521; SPlm:846-895).
34. Row values count from the previous card's numbers (same kind only), suffixes kept, rows 30 ms apart over 0.32 s (V2:466-473, 501-524).
35. The numbers include the equipped passives' changes while `PassiveConfig.EffectsEnabled` (true) (LM:585-608, 642-674; PC:49; SPlm:897-917).
36. Fallback card when LoadoutModel errors: the title is the id, rows empty (V2:404-406).

### 3.5 The big gun (LoadoutStage)
37. A 1000 × 500 frame showing the live 3D model for guns and the grenade, with the shown skin's look (V2:340-346; ST:18-19, 681-691; SPv2:311-313).
38. Bench view: "Side" fit, rest heading -12°, WeaponPreview idle sway ±6°; plus the stage's bob (6 px, 3.2 s) and roll (1.6°, 4.4 s) (V2:340-345; ST:27-29, 144-147; SPv2:328-379).
39. Abilities and SOON items show 2D art instead (Tidal Slam = splash, Ink Tempest = rain cloud, Rain Cloud, Splash) (ST:153-162, 683, 692-700).
40. Drag (mouse / one finger) spins it freely with inertia, the gamepad right stick spins it, the wheel / a pinch zooms, it eases back upright when left; the frame eats clicks, so nothing pressable may sit under it (WP:7-11, 118, 257, 315-358; SPv2:314-319).
41. Every change animates a swap (the old picture slides out left and fades, the new one slides in tilted and pops) (ST:19-20, 106-117).
42. Locked (an unowned gun, or an unowned skin): greyed and darkened, the padlock (the template's `BigLock` image) drops on with a bounce, again for every new locked item (ST:20-22, 118-125; V2:343, 476-478).
43. SOON: dimmed to 60 % of the locked look, no padlock (ST:22, 121, 706).
44. The unlock moment when the shown item becomes owned while the screen shows: the padlock grows, turns and fades, 8 white shards fly out, the gun flashes white and gets its colour back (V2:1120-1125; ST:23-26, 723-737).

### 3.6 Select page: the list
45. Opens with the sideways page hand-off and a click sound, on the slot's equipped item (V2:97-110, 865-879).
46. One 115 px tile per item, 127 px apart, left to right; the row scrolls sideways only past 8 tiles (V2:552-558, 643, 683-686).
47. Order: owned first, then the shop order (AK, Burst Rifle, Shotgun, Sniper / Pistol / Grenade, RPG); abilities: Ink Tempest, Tidal Slam, then Rain Cloud, Splash. Today: Primary {InkAK, InkBurstRifle, InkShotgun, InkSniper}, Secondary {InkPistol}, Utility {InkGrenade, InkRPG}, Ability {InkTempest, TidalSlam, Soon1, Soon2} (WM:33, 123-163; IC:147-154; SPv2:434-439).
48. Tile face by rarity (Common, Uncommon, Rare, Epic, Legendary) from ItemRarity (the ItemCatalog Rarity field), else by price (LM:123-169, 302-317; V2:688).
49. Tile name = the short name ("AK", "Burst Rifle", "Tempest": a leading "Ink " dropped) (LM:327-329; V2:689-690).
50. Unowned (not SOON) tile: dark `Locked` overlay, padlock `Lock`, price label "1,500" (V2:691-707).
51. SOON tile: no padlock, label "SOON" (V2:691-693, 708-710).
52. `Selected` marker on the tile being shown; `Equipped` marker on the equipped one (V2:713-714).
53. Hover: the tile grows ×1.06, lifts 5 px, shows its `Sheen`; a press punches it (V2:680-686, 719).
54. Clicking a tile shows that item (card, gun, buttons) (V2:895-911).
55. Tiles land one by one on a fresh list (30 ms apart, 0.2 s after the page enters) (V2:132-135, 621, 679, 876).

### 3.7 Select page: buttons (items mode)
56. One to three buttons on fixed spots (one: centre; two: halves; three: thirds of the 587 px row) (V2:726-776).
57. Owned and equipped: "EQUIPPED" (grey, off) · "PREVIEW" (purple) · "SKINS" (blue, guns only) (LM:824-834; SPv2:473; SPlm:958-965).
58. Owned, not equipped: "EQUIP" (green) · "PREVIEW" · "SKINS" (guns only) (LM:827-833; SPlm:947-956).
59. Owned grenade or ability: EQUIP / EQUIPPED · PREVIEW, no SKINS (LM:831; SPlm:967-978).
60. Unowned gun: the gold price "1,500" with a coin · "PREVIEW" (LM:790-804; SPlm:980-989).
61. The first press arms it: "SURE?" (no coin) for 3 s, then the price again (SM:80, 272-281, 299-301; LM:792-797; CTL:2264-2277).
62. A second press within 3 s buys: "BUYING..." (gold, off) until the profile shows the gun, at most 8 s (SM:81, 277-279, 287-303; LM:785-786; CTL:968-977).
63. Not enough coins: the price stays (gold, coin, pressable); a press sends nothing, plays the error sound, shakes the button 0.36 s, blinks the coin counter red 0.9 s and toasts red "Not enough coins · you need <n> more" (V2:949-953, 754, 1369; LM:799-801, 857-863; SPv2:501-508).
64. Bought: gold "<Item> unlocked! Get 10 kills with it for its first passive", the confirm sound, the unlock moment, then EQUIP · PREVIEW · SKINS (CTL:1141-1150; V2:1120-1125; SPv2:715-724).
65. EQUIP: equips into the selected loadout at once (saved shortly after); green "Equipped to PRIMARY" / "Equipped to SECONDARY" / "Equipped to UTILITY" / "Equipped to ABILITY 1 (your Special)" (V2:956-964; LM:171-177, 886-891; CTL:2560-2576).
66. SOON item: one grey "SOON" (off) that still answers a press with white "More abilities are on the way" (LM:778-780; V2:937, 970-971).
67. Unowned and not for sale (price 0): grey "SOON", same toast (LM:787-788).
68. PREVIEW opens the try-out room for the shown item (3.11) (V2:940-945).
69. SKINS opens the gun's skins list (3.8) (V2:946-947).
70. Buttons pop in whenever the set of buttons changes; hover ×1.05; a press punches (V2:733-758).
71. Enter / Keypad Enter presses the first button (V2:1078-1083).

### 3.8 Skins mode (same page)
72. SKINS turns the list into the gun's skins and shows the skin the slot wears (when this gun is in its slot), else Default; the search empties (V2:912-932).
73. Order: Default, then owned skins (rarest first), then locked ones (rarest first), ties by SortOrder (WM:519-548).
74. Skin tile: face by the skin's rarity (Default = Common), the skin's name, a picture wearing the skin (V2:604-605, 688-690; LM:556-579).
75. Locked skin tile: padlock + "BUNDLE" (bundle skins) or the crate's name in capitals, " CRATE" dropped when longer than 10 letters ("STREET PAINT", "NEON ARCADE", "COSMIC VAULT", "KOI CRATE"); coin / unknown sources get no label (V2:695-703).
76. Picking a skin puts it on the big gun and in the title; an unowned skin locks the card (padlock, kills hidden) (LM:721-729, 751; SPv2:593-596; SPlm:814-824).
77. Owned skin: "EQUIP" (green) or "EQUIPPED" (grey, off) · "WEAPONS" (blue) (LM:806-821; SPlm:1036-1049).
78. Locked crate skin: grey "IN CRATES" (pressable) → gold "Drops from the <Crate>" ("Drops from the Koi Crate") (LM:817; V2:967-969; LM:844-845; SPlm:1051-1061).
79. Locked bundle skin: grey "IN BUNDLE" → opens the bundle card (the first bundle on sale with a skin for this gun), else red "No bundle with this skin is on sale right now" (LM:817; V2:965-966; CTL:2604-2609, 1619-1662; SPv2:597-600).
80. Locked skin with another source: grey "LOCKED" → gold "Sold in the Shop for <n> coins" or "You don't own this skin yet" (LM:817, 851-854).
81. Skin EQUIP puts the gun and the skin in the slot: green "<Skin> skin on <Gun>" ("Koi skin on Ink AK"); the Default skin toasts "Equipped to <SLOT>" (V2:956-964; LR:165-174; LM:892-893).
82. WEAPONS (or Back) returns to the items list (V2:924-926, 1249-1252; SPv2:603-605).
83. Skins are never bought with coins here and skins mode has no PREVIEW (LM:821; V2:955).

### 3.9 Search
84. A search box on the Select page: placeholder "Search..." (items) / "Search skins..." (skins), hidden while it has focus or text; a ring while focused (V2:1377-1385; SPv2:592).
85. "/" puts the cursor in it; the list filters as you type; only the first 24 characters count (V2:1039-1049, 1084-1088).
86. Items search: this slot's matches first (in list order), then matches from every other slot and the abilities, ranked exact > starts with > a word starts with (camelCase and digits count) > contains, a name before a class alias, then slot order Primary, Secondary, Utility, Ability (LM:114, 418-480, 512-554; SPlm:403-605).
87. Class aliases: "Assault Rifle", "Burst Rifle", "Shotgun", "Sniper", "Pistol", "Grenade", "Launcher", "Special" ("launcher" finds the RPG, "special" both abilities) (WM:37-47; SPlm:593-605).
88. A hit from another slot carries a slot chip "PRIMARY" / "SECONDARY" / "UTILITY" / "ABILITY" (V2:715-718; SPv2:619-624).
89. Count line "<n> found" while a query is typed (V2:662; SPv2:625).
90. Empty state: 'Nothing matches "<query>"' (V2:658-661; SPv2:633-636).
91. Picking another slot's hit moves the page to that slot (ability hits → Ability 1) (V2:906-909; SPv2:627-630).
92. Clearing the search puts the list back on the shown item's slot (V2:1043-1046).
93. Tiles slide to close the gaps; filtered-out tiles shrink away and come back with a pop (V2:643-656, 671-686).
94. Skins search: by skin name, the list keeps its order (LM:556-579; SPlm:663-675).
95. Hidden / retired weapons and cosmetics never appear, even when searched (WM:128, 151; SPlm:607-616).
96. The search empties on every page change, tab change, skins toggle and fresh open (V2:872-873, 886-889, 927-928, 1160-1161).

### 3.10 Passives
97. An owned gun, grenade or RPG in items mode shows three badges "I", "II", "III" on the card picture; none for abilities, unowned items, skins mode or Home (V2:790-847; WM:556-580).
98. Badge look: equipped = green (125,240,90); unlocked = dark grey (46,46,52); locked = near black (20,20,22) at 35 % transparency (V2:844-845).
99. Tiers unlock at 10 / 50 / 150 kills with that weapon; up to 2 equipped per weapon, kept in every loadout (PC:6-9, 47-48; WM:567-568).
100. Clicking an unlocked badge toggles it: green "<Passive> on: <Detail>" / "<Passive> off: <Detail>" ("Quick Mag on: Reload 1.6 s -> 1.36 s") (V2:822-830; PC:55).
101. Clicking a locked badge: white "<Passive> unlocks at <n> kills with this gun" (V2:831-832).
102. A third passive: red "Two passives at a time: turn one off first" (V2:833-834).
103. Saved through SetPassives (shown at once, sent once a second); refused: red "Passive not saved (<reason>)"; no answer: red "Passive not saved - no answer from the server" (CTL:2581-2589, 2279-2288, 1166-1180, 2247-2263).
104. Equipped passives change the card's numbers (feature 35).

### 3.11 PREVIEW (the try-out room)
105. PREVIEW opens the weapon showroom in try-out mode on the shown item in its default skin (CTL:2613-2623, 1464-1560; SR:53-59, 204-224).
106. Banner "PREVIEW · TRY IT BEFORE YOU BUY" / "PREVIEW · YOU OWN THIS" over "<ITEM> · <SKIN>" (GP:32-36, 202, 218-220, 1306).
107. Notes: specials "Specials can't be tried in the room yet · use yours in a match"; the grenade "Test throws come later · throw it in a match" (GP:283-290).
108. Views: a gun Front / Shoulder / Item Only; the grenade Front / Item Only; specials Front only, empty-handed (SR:169-202, 963-966).
109. Key bar: keyboard "LMB Test fire · R Reload · F Inspect · V View · Backspace Back"; gamepad "A Buy · RT Test fire · X Reload · Y Inspect · D-pad Up View · B Back"; none on touch (FIRE / RELOAD / INSPECT buttons there) (GP:211-215, 252-280).
110. A gold price button: "1,500" + coin → "SURE?" → "BUYING..." → "OWNED!" (green, 1.2 s), an "UNLOCKED!" slam and "<Item> unlocked!"; gamepad A buys (GP:36-40, 204, 232-248, 1140-1197, 1251-1261).
111. Room refusals: "Not enough coins · you need <n> more" + shake, "Your profile is still loading", "Please wait a moment", "Purchase failed - try again" after 8 s, the server's reason texts (GP:205, 223-228, 1187-1189, 1199-1249).
112. Leaving the room (its BACK, Esc, Backspace, B) returns to the Weapons screen exactly as it was: no wipe, no intro, gamepad selection back on its default (CTL:1569-1606, 2022-2024, 2790-2797; `LC/Showroom/Input.lua:41`).
113. Never opens over an open bundle card or room; "This can't be previewed"; "The preview room isn't ready yet" (CTL:2614-2622).

### 3.12 Abilities and loadouts
114. Specials (Ink Tempest, Tidal Slam) are "owned by level": always owned, never priced, never locked (WM:100-108).
115. EQUIP on an ability sets the loadout's Special (ability slot 1) (CTL:2563-2566; LR:186-190).
116. Abilities 2 and 3 are placeholders "Rain Cloud" / "Splash", listed as SOON at the end of the abilities list (LM:119-121; WM:32, 144-146).
117. A loadout is `{ Primary, Secondary, Utility, Special, Skins = { [slot] = skinId } }`; 4 saved loadouts exist (LR:17-23, 38; IC:459).
118. The screen shows and edits only the selected loadout (`data.Selected`); it offers no way to switch (SelectLoadout is wired but never called; loadouts switch in the Equip frame's QUICK LOADOUTS, `StarterPlayer/StarterPlayerScripts/Client/Controllers/EquipController/EquipSender.lua:101-103`) (CTL:498-500, 2560-2562).
119. Edits show at once and save 0.35 s later (at most one save a second); refused: red "Loadout not saved (<reason>)"; no answer: red "Loadout not saved - no answer from the server" (CTL:138-142, 907-934, 1183-1197, 2229-2246).
120. Before the profile has loaded, Equip / Buy / passive changes stop with red "Your profile is still loading" and the error sound (CTL:864-878).
121. The lobby's Weapons button shows a red "!" for an affordable gun or an unseen owned skin / unlocked passive (CTL:531-539; WM:603-643; HN:1729-1738); this screen itself shows no NEW badges.

### 3.13 Toasts
122. Toasts stack at the top centre: newest on top, older ones pushed down 46 px, 4 visible (6 kept), each lives 2.9 s (V2:125-131, 411-431, 1389-1404).
123. Colours Gold (255,240,150), Green (190,255,175), Red (255,200,200), White; controller notices "Good" → Green, "Error" → Red, else White; any text containing "unlocked!" → Gold (V2:46-48, 1227-1236).
124. Every text that can show is listed in 3.15.

### 3.14 Devices
125. No phone / tablet / console layout in code (`PhoneHeight = 500` is never used); the scale-based template and the UiScale module adapt strokes, shadows and big text (V2:39; `StarterPlayer/StarterPlayerScripts/Client/UI/UiScale.lua:1-20`).
126. Touch: buttons get a 44 px minimum hit area; one-finger drag / pinch on the gun; the search box raises the on-screen keyboard; no hover previews or hover looks (FX:88; WP:60-63, 354; V2:592-595).
127. Gamepad: LB / RB tabs, B back, A presses the selected button, the right stick spins the gun; the three slot cards and the three ability tiles are linked left / right (no wrap); default selection = the shown tile or EQUIP on Select, the hovered (else Primary) card on Home; no key / glyph hints on this screen (V2:1090-1102, 1277-1284; CTL:626-630; IR:32-39).
128. Keyboard on the Select page: ← / → step through the tiles, Enter presses the first button, "/" focuses the search (V2:1056-1089).

### 3.15 Toast and notice catalogue (exact texts)

| text | colour | when | refs |
|---|---|---|---|
| "Equipped to PRIMARY" / "Equipped to SECONDARY" / "Equipped to UTILITY" | Green | EQUIP (items mode, or the Default skin) | V2:963; LM:886-891 |
| "Equipped to ABILITY 1 (your Special)" | Green | EQUIP on an ability | LM:888-889 |
| "<Skin> skin on <Gun>" | Green | EQUIP on a non-default skin | V2:959-961; LM:892-893 |
| "Not enough coins · you need <n> more" ("Not enough coins" when n ≤ 0) | Red | price press short of coins | V2:949-953; LM:857-863 |
| "Drops from the <Crate>" | Gold | IN CRATES press | V2:967-969; LM:844-845 |
| "Sold in the Shop for <n> coins" / "You don't own this skin yet" | Gold | LOCKED skin press | LM:851-854 |
| "More abilities are on the way" | White | grey SOON press | V2:970-971; LM:909-910 |
| "Ability slots 2 and 3 open when new abilities arrive" | White | Ability 2 / 3 tile | V2:1008; LM:911-912 |
| "<Passive> on: <Detail>" / "<Passive> off: <Detail>" | Green | passive toggle | V2:830 |
| "<Passive> unlocks at <n> kills with this gun" | White | locked passive | V2:832 |
| "Two passives at a time: turn one off first" | Red | third passive | V2:834 |
| "Buying coins - coming soon" / "Gems - coming soon" | White | coin + / gem + | V2:1027, 1031; CTL:439 |
| "Preview - coming soon" | White | PREVIEW without a Preview action (V1-era controller) | V2:944; CTL:439 |
| "Your profile is still loading" | Red | any request before the profile | CTL:869 |
| "Please wait a moment" | Red | two buy sends within 1 s | CTL:960-967 |
| "<Item> unlocked! Get 10 kills with it for its first passive" | Gold | PurchaseResult ok, screen shown | CTL:1147-1150 |
| "Not enough coins" / "You already own it" / "Not for sale" / "Please wait a moment" / "The price changed - try again" / "Your profile is still loading" / "Purchase failed" | Red | PurchaseResult refused (reason map, else "Purchase failed") | CTL:1108-1115, 1156-1158 |
| "Purchase failed - no answer" | Red | 8 s without the item | CTL:2272-2275 |
| "Loadout not saved (<reason>)" / "Loadout not saved" | Red | LoadoutResult refused | CTL:1183-1197 |
| "Loadout not saved - no answer from the server" | Red | an edit's overlay lapsed | CTL:2242-2246 |
| "Passive not saved (<reason>)" / "Passive not saved" | Red | PassiveResult refused | CTL:1166-1180 |
| "Passive not saved - no answer from the server" | Red | a passive overlay lapsed and the server differs | CTL:2257-2262 |
| "No bundle with this skin is on sale right now" | Red | IN BUNDLE with nothing on sale | CTL:2604-2608 |
| "This can't be previewed" / "The preview room isn't ready yet" | Red | PREVIEW failures | CTL:2617-2622 |
| "You owned it already - it's now a gift for a friend" / "Your copy: #0001" / "New skins: <names>" | Green | store results / an opened gift landing while this screen shows with no card or room | CTL:1727-1737, 1775-1781, 1300-1312 |
| "The store opens soon" / "Gifting opens soon" / "This bundle can't be gifted right now" | Red | store buttons (normally the card / room gets them) | CTL:1319-1327, 1429-1432 |

### 3.16 Not on today's screen (context for the new design, not counted)
Rarity filter, owned filter, sort control, a type tag or rarity tag text, stat bars, a Level panel, item descriptions
(they exist in `UIController/Catalog.lua`, used by the showroom HUD, CTL:2008-2010), a gem economy, NEW badges,
loadout pips / "used in" (V1 had both: V1:10, 654-670), mastery progress (V1:14), skin purchase with coins.

---

## 4. Input

### 4.1 Keyboard

| key | where | effect | refs |
|---|---|---|---|
| Backspace | anywhere on the screen, no TextBox focused | `runAction("Back")`: back sound, then `HandleBack()`, else leave | IR:34, 65-71; CTL:2112-2128, 2153 |
| Q / E | no TextBox focused | `CycleTab(-1 / +1)` | IR:35-36, 72-74; CTL:2129-2131 |
| K | anywhere | settings panel (toggle); while it is open Back / tabs are off | IR:38, 56-61; CTL:2146-2147 |
| F | – | Deploy is not allowed here (Lobby only) | IR:63-64 |
| R | – | "Skin" is Shop / LoadoutEdit only; never on this screen (its stack id is "Loadouts") | IR:75-76; LF:304-313 |
| Esc | – | **not bound** by the lobby (Roblox's menu). Only the bundle card (while open) and the PREVIEW room bind it. | IR:10; CTL:1380-1385; `LC/Showroom/Input.lua:41` |
| ← / → | Select page, no TextBox focused, `gui.Enabled`, not processed | the previous / next visible tile (sorted by position, clamped at the ends) | V2:1057-1077 |
| Enter / Keypad Enter | same | presses the first button | V2:1078-1083 |
| / | same | focuses the search box (deferred) | V2:1084-1088 |
| typing | search focused | filters (first 24 characters); lobby keys pass to the TextBox | V2:1039-1049; CTL:2153 |

### 4.2 Mouse
Click on every button / tile / card (UiFx.Button with HoverScale = PressScale = 1, so the binder animates them;
sounds "UiClick" / "UiHover") (V2:606, 979-991; FX:79-88). Hover (MouseEnter / Leave) on slot cards and ability
tiles (preview + lift), tiles, buttons, BACK, the + buttons (V2:610-617, 983-1019). Drag on the gun spins it, the
wheel zooms (WP:315-352). The tile row scrolls when it is wider than the list (V2:552-558).

### 4.3 Gamepad

| input | effect | refs |
|---|---|---|
| A | activates the selected GuiButton (UiFx / Roblox selection) | FX:1178 |
| B | Back (as Backspace) | IR:34 |
| LB / RB | CycleTab | IR:35-36 |
| Start | opens settings (never toggles) | CTL:2160-2166 |
| X / Y | nothing here (Deploy / Skin not allowed) | IR:63-64, 75-76 |
| D-pad / left stick | Roblox selection; slot cards linked left/right, ability tiles linked left/right, both without wrap; nothing else linked | V2:1090-1102; FX:844-860 |
| right stick | spins the big gun | WP:257 |
| default selection | on show (and selected at once on gamepad), after settings, after the bundle card, after PREVIEW: `GetDefault()` | CTL:626-630, 2224-2226, 1415-1417, 1594 |

### 4.4 Touch
Taps are clicks (44 px minimum hit area on touch devices; V2 strips a cloned `UiFxHitArea` from each tile copy so UiFx
can add a fresh one) (FX:88; V2:592-595). One-finger drag spins and a pinch zooms the gun (WP:60-63, 354). The search
box uses the on-screen keyboard. No touch-only controls on this screen.

### 4.5 The Back order (`HandleBack`, V2:1240-1258)
1. The search box has focus → release it (true).
2. A query is typed → clear it (true; the Text handler resets the query and re-homes the slot, 1039-1049).
3. Select page in skins mode → back to the items list (true).
4. Select page → Home (true).
5. Home → false: the controller dispatches Back → the lobby (CTL:2128; LF:409-418); the BACK button calls `actions.Back` (V2:1035-1037).
Over the screen: the bundle card takes Esc / Backspace / B first (priority 3060 > the lobby's 3050) (CTL:137, 148, 1340-1355, 1380-1385); the PREVIEW room takes Esc / Backspace / B and returns here (CTL:2790-2797). Back and tabs are off while deploying, a card / room is open, or settings are open (IR:59-61; CTL:2075-2085).

---

## 5. Motion

All of V2 runs off one clock `t` advanced only by `Step(dt)` (dt clamped 0..0.25, V2:1293); poses are pure functions
of the time since their moment (`WeaponsScreenV2.Motion`, V2:51-135). Motion writes Size / Position / a UIScale named
"Pose" / Rotation / Visible, **never transparency** (UiScreens' transitions restore recorded transparencies)
(V2:17-18, 205-225; ST:59-60). No TweenService in V2, LoadoutStage or WeaponPreview (ST:29); no reduced-motion branch
in them. Before any `PlayIntro` everything sits at its end pose (`introAt < -5`, V2:1301).

| element | motion | driver | timing | refs |
|---|---|---|---|---|
| Title | drops 70 px into place, hidden until it starts | Step | 0.05 s, 0.36 s, outBack 1.6 | V2:86, 1304-1308 |
| Title | punch on every new item (0.94 → 1.07 → 1) | Step | 0.26 s | V2:73-83, 1307 |
| Kills pill | width stretches in | Step | 0.16 s, 0.26 s, outCubic | V2:86, 1309-1311 |
| Kills count | counts | Step | 0.4 s outCubic | V2:452-457, 1371 |
| Currency group | slides in 140 px from the right | Step | coin 0.10 s / gem 0.17 s, 0.30 s, outBack 1.2 (the later one) | V2:86, 1312-1314 |
| Coin counter | counts; red blink after a "not enough coins" press | Step | 0.7 s outCubic; blink 0.9 s at 8 Hz | V2:1367-1369 |
| Weapon card | unrolls downward from its top | Step | 0.06 s, 0.32 s, outCubic | V2:87, 1315-1318 |
| Card rows 1-6 | each grows and drops 14 px | Step | from 0.30 s, 0.05 s apart, 0.22 s each | V2:90, 1319-1325 |
| Card picture | scale 0.82 → 1 | Step | 0.18 s, 0.34 s, outBack 1.5 | V2:87, 1326 |
| Card picture | flip on change (width × abs(cos)) | Step | 0.24 s | V2:118-124, 485-500 |
| Row values | count from the previous card | Step | 0.32 s, 0.03 s stagger | V2:501-517 |
| Big gun frame | rises 40 px, scale 0.8 → 1 | Step | 0.20 s, 0.40 s, outBack 1.3 | V2:87, 1330-1335 |
| Big gun frame | Home ↔ Select size blend (both sizes equal since 10-15: no visible change) | Step | 0.3 s | V2:111-116, 328-329 |
| BACK | slides in 280 px from the left; hover ×1.05; press punch | Step | 0.45 s, 0.30 s, outCubic | V2:87, 1336-1339 |
| Version | appears | Step (Visible) | at 0.60 s | V2:88, 1340 |
| Ability tiles | pop in; hover ×1.06 + lift 6/120; press punch | Step | from 0.36 s, 0.06 s apart, 0.32 s, outBack 1.8 | V2:91, 1349-1356 |
| Slot cards | rise from 120/150 of their height, hidden until their start; hover ×1.035 + lift 10/150; press | Step | from 0.40 s, 0.07 s apart, 0.36 s, outBack 1.5 | V2:92, 1357-1365 |
| Page hand-off | outgoing page slides away (inCubic 0.22 s), incoming slides in (outBack 0.9, after 0.05 / 0.06 s, 0.32 s); 1300/1920 of the board; Home exits right, Select enters from the left | Step | | V2:97-110, 1341-1347 |
| Tiles | land one by one | Step | 30 ms apart, 0.28 s outBack 1.8 (+0.2 s on page entry) | V2:132-135, 876 |
| Tiles | slide to close gaps; hide / show (shrink 9/s, grow 6/s; a returning tile pops in place) | Step | 0.22 s outCubic | V2:643-656, 671-678 |
| Tiles | hover ×1.06, lift 5 px, Sheen; press punch 0.9 / 1.08 | Step | 0.26 s | V2:680-686, 719 |
| Buttons | pop in when the set changes; hover ×1.05; press 0.9 / 1.08 | Step | 0.24 s outBack 2 | V2:733-758 |
| Buy button | shake (not enough coins) | Step | 0.36 s, sin(52 t) × 9 px, decaying | V2:754 |
| Toasts | pop from 30 %, stack slide 46 px, shrink to 40 % and go | Step | in 0.16 s outBack 2; slide 0.14 s; out from 2.6 s over 0.3 s; gone at 2.9 s | V2:125-131, 1389-1404 |
| Stage swap | old picture slides 60 px left and fades; new one from +70 px, 8° tilt, pop 0.9 → 1 | stage Step | 0.34 s (old out 0.12 s) | ST:106-117, 502-514 |
| Stage lock | grey 75 %, dark 45 % (SOON 60 % of it) | stage Step | 0.22 s | ST:118-121, 489-499 |
| Padlock | drops 90 px with a bounce, fades in | stage Step | 0.36 s outBack 2.2; fade 0.1 s | ST:122-125, 528-533 |
| Unlock | padlock ×1.5, +18°, fades; 8 shards fly 190 × 160 px, spin 220°, shrink; white flash; colour back | stage Step | burst 0.3 s; shards 0.5 s (life 0.6 s); flash 0.05 s delay + 0.35 s; colour 0.3 s | ST:126-143, 515-557, 723-737 |
| Idle | bob 6 px / 3.2 s; roll 1.6° / 4.4 s about the view axis | stage Step | continuous | ST:144-147, 739-757 |
| 3D gun | WeaponPreview sway ±6° around -12°, drag inertia, eases upright | WeaponPreview Step | | V2:344; WP:7-11 |
| + buttons | wobble 7°, -6°, 4°, -2°, 0° (skipped with reduced motion) | **TweenService** (`Common.wobble`) | 0.06 s each, Sine Out | CM:268-289 |
| Screen open / close | SPAWN splat wipe + Pop (fade + 0.94 → 1; reduced motion = Fade) | UiScreens | | POL:37-40, 97 |
| PREVIEW | TV-on / TV-off | Showroom transition | in: covered 0.12 s, reveal 0.33 s, open 0.58 s; out: covered 0.30 s, closed 0.45 s | SR:30-32 |

Sounds: intro "Whoosh" (else Click) (V2:1167); list open Click (878); Home Back (893); not enough coins Error (951);
UiFx buttons "UiClick" / "UiHover" (FX:80-81); BACK button "Back" (1038); controller: Back on the Back key
(CTL:2113), Confirm on a purchase (CTL:1143), Error on profile not ready (CTL:868).

---

## 6. Edge cases the code handles

- **Purchase pending**: "BUYING..." is off and presses do nothing (LM:785-786; V2:937; SM:273-275). The confirm window expires after 3 s → the price again (SM:299-301; CTL:2264-2277). No item after 8 s → "Purchase failed - no answer" (SM:289-298; CTL:2272-2276).
- **Spacing**: a second send within 1 s resets the purchase and says "Please wait a moment" (CTL:141, 960-967). A failed `fire` refuses the purchase (CTL:974-976).
- **Refused by the server**: `ShopModel.refuse` → idle; reason text (red); Refresh if shown (CTL:1151-1162). The refusal notice goes to the binder even when the screen is hidden (no `shownScreen` check at 1156; also 965 for the spacing notice).
- **Landed**: the controller toasts only while shown (1147); the unlock burst needs `gui.Enabled` and the bought item to be the shown one (V2:1121); otherwise the lock just clears (Show is idempotent, ST:667-670).
- **Not enough coins**: client-side Kind "Need" sends nothing (V2:949-953); a server InsufficientFunds reads "Not enough coins" (CTL:1109). Armed, then coins drop → "SURE?" with Kind Need, a press shakes instead of buying (LM:792-801; SPlm:1018-1022). Another item's armed purchase doesn't arm this one; pressing a different item re-arms on it (LM:792; SM:276-280; SPlm:1002-1005).
- **Screen closed mid-purchase**: `purchase` is reset to idle on every show (CTL:619), so a sent purchase reads as the price again on reopen; its result still arrives (toast only if shown). The same `purchase` state is shared with the Shop and the PREVIEW HUD (CTL:211, 1494-1499).
- **Profile not loaded**: `profileReady` refuses Equip / Buy / SetPassives / SelectLoadout (CTL:864-878, 881, 908, 953, 2582). The binder's Equip toast is optimistic and shows anyway (V2:956-964).
- **Lost / refused edits**: overlays expire (loadout 4 + 0.35 + 1 s, passive 4 + 2 s), the profile wins again and a red notice explains (CTL:912, 2585, 2229-2263, 1166-1197). Two quick passive toggles send only the latest list (CTL:2586).
- **Item in another slot**: every item has one slot; a skin equip also puts its gun in the slot (LR:165-174); a gun that is not in its slot wears no skin and shows Default in skins mode (LM:399-407; V2:921-922); equipping another gun clears the slot's skin (LR:168-172). Specials ignore skins (V2:957-958).
- **Missing data**: defaults before the first Refresh (V2:392-397); a stub card if LoadoutModel errors (V2:404-406); `safe()` around every model / stage call, warning "[WeaponsScreenV2] …" (V2:244-254); empty lists / buttons on error (V2:545-547, 732); LM's nil / NaN-safe helpers and "—" values (LM:261-291, 117, 639). A missing template part fails the bind and the lobby carries on (V2:150-156; CTL:2630-2633).
- **Contained calls**: Refresh / SetCurrency / PlayIntro / Step / CycleTab via `weaponsUi.Call` (CTL:504-514); HandleBack in pcall, falling back to the screen's Back (CTL:2121-2127).
- **Re-open**: PlayIntro resets only when left on Select / skins / a query (V2:1158-1165); Refresh and SetCurrency run before every show (CTL:618-621); toasts are not cleared.
- **PREVIEW return**: no Refresh / PlayIntro, state kept; `Step` keeps running under the room (shownScreen is unchanged, CTL:2297); the screen re-shows without transition or sound, gamepad re-selected (CTL:1589-1596). A buy in the room clears the lock on return without the burst (V2:1121) and also queues the "unlocked!" toast here (CTL:1147-1150).
- **Overlays**: PREVIEW and IN BUNDLE do nothing while a card or room is open (CTL:2614-2616, 1648-1650). The bundle card sits over the screen (Popup layer) without disabling it.
- **Search**: hidden tiles can't be picked (V2:897-899, 1271-1273); queries are trimmed and case-insensitive in the model (LM:277-282, 443-446); a cross-slot pick moves the slot (V2:906-909) and clearing re-homes it (V2:1043-1046); tiles refresh their flags when visible (V2:638-642).
- **Buttons**: a hidden or disabled button ignores presses, except the grey SOON (Kind "Soon") (V2:937).
- **Rounds**: a deployed player's menus close under the results, lobby players keep theirs (LF:241-247, 386-388); a deploy's cover returns to the lobby (LF:434-440); card / room close when the lobby screen goes (CTL:1608-1616).
- **Late binding**: the screen binding after the lobby started is shown with its entrance if the flow already shows it (CTL:2660-2679).
- **Lifecycle**: Destroy is idempotent and a late Step is harmless (V2:1290-1292, 1461-1463; SPv2:745).
- **Version line**: a failed country lookup keeps "United States"; a failed ping keeps the last value (V2:1103-1111, 1408-1411).
- **Abilities**: no kills pill at 0 kills (V2:458-459); Ability 1 without a Special (or a SOON id) answers like a SOON slot (V2:1005-1010).
- **Unowned gun + skins**: an unowned gun never enters skins mode; its buttons stay Buy · PREVIEW (LM:782-805; SPlm:1077-1083).

---

## 7. Tests

### 7.1 `SPv2` (17 tests; skipped when the V2 template is absent, SPv2:233-236)
Rig: a non-Archivable clone, Scaler removed, starters owned, loadout AK / Pistol / Grenade / Tidal Slam ×4, 2,500 coins,
12 AK kills, recorded actions (SPv2:104-157).

| # | test | asserts |
|---|---|---|
| 1 | dispatcher: binds the InkShot Loadout with V2 and the parked temp frame with V1 | `isV2` true for the template, false for `Drafts.WeaponsScreen_Temp`; `V2Version`; Inspect Design "V2"; RuntimeAttribute "LoadoutRuntime" (246-263) |
| 2 | template: has every part the binder needs, hidden helpers, and every anchor at 0.5, 0.5 | the 35 PATHS exist; Version; Templates / Select / BigLock hidden; Input is a TextBox; Scroll a ScrollingFrame; all anchors 0.5; no runtime instance; no Border stroke on text; gui disabled (267-293) |
| 3 | sizes: slot cards 455 x 150, ability tiles 120, a 1000 x 500 gun frame that covers no button | card sizes and 22 px gap; ability 120 px; render 1000 × 500 overlapping none of Abilities / Cards / Buttons / WeaponCard / BackBtn / KillsPill / Currency; BACK clear of the cards (297-326) |
| 4 | sizes: the side fit: through its whole idle sway every item fits the 1000 x 500 frame; long guns fill its width | every gun stays inside the frame across ±6° sway; AK / Sniper / RPG span ≥ 85 %, Burst / Shotgun ≥ 65 % (328-379) |
| 5 | opening: drops the card's rows down one by one, then the cards rise in | at 0.1 s row 6 and UtilityCard hidden; at 0.45 s row 1 visible, row 6 not; at the end both visible at design size (383-404) |
| 6 | home: shows the equipped gun's card, the coins, the three slot cards and the ability tiles | Page Home, Item InkAK, title, Kills "12", Coins "2,500", row 1 label, no buttons, card names, Ability 1 name, Abilities 2 / 3 "SOON", Version has "(BETA)" (408-428) |
| 7 | home: each card opens its slot's list; ability slots 2 and 3 say they're coming | each card → Select with `LoadoutModel.list` tiles (named ids present), HandleBack → Home; Ability 2 / 3 stay Home with the SoonSlot toast (430-464) |
| 8 | buttons: equipped: EQUIPPED (off) + PREVIEW + SKINS; another owned gun: EQUIP equips it into its slot | the three buttons; disabled EQUIPPED sends nothing; owned Burst Rifle → "Equip Green EQUIP" → `Equip InkBurstRifle nil` + "Equipped to PRIMARY" (468-486) |
| 9 | buttons: locked: the gold price buys it; short of coins it shakes and says how many are missing | "Buy Gold 1,500" + PREVIEW, no kills, stage locked; Buy sends `{InkBurstRifle,1500}`; Sniper 3,000 > 2,500: no call, Poor toast for 500 (the shake itself isn't asserted) (488-510) |
| 10 | buttons: PREVIEW asks for the try-out of what is shown, for guns and abilities | `Preview InkShotgun nil`, `Preview InkTempest nil` (512-530) |
| 11 | buttons: no dead buttons: every enabled button on every item does something | for every tile of every slot, each enabled button makes a call, a toast or a mode change (532-575) |
| 12 | skins: SKINS lists the gun's skins; a bundle skin's button opens the bundle; WEAPONS goes back | ListMode Skins, Skin Default, tile count = skinList, first tile Default, buttons "EQUIPPED off" + "WEAPONS", placeholder has "skins"; Koi → title has "Koi", locked, grey Kind Bundle → `Bundle InkAK`; hidden Equip unreachable; WEAPONS → Items (579-607) |
| 13 | search: finds weapons of other slots and abilities, with their slot chip; picking one moves to its slot | "rpg" on Primary → {InkRPG}, chip "UTILITY", "1 found", Burst Rifle unpickable; pick → Slot Utility; "tempest" → {InkTempest}; "zzz" → none, Empty shows the query (611-638) |
| 14 | search: Back clears the search first, then leaves the skins, then the list, then hands over | the HandleBack order; false on Home with no Back call; the BACK button calls Back (640-664) |
| 15 | reopening: a fresh open (PlayIntro) starts on Home with no search; without it (back from PREVIEW) the list stays | Refresh alone keeps Select + "rpg"; PlayIntro → Home, empty search, Items, Primary, InkAK, empty TextBox (668-691) |
| 16 | coins and purchases: the coins count up, the + buttons say what's coming, a purchase landing unlocks the gun | 4,000 counts through mid values to "4,000"; `Soon CoinAddBtn Buying coins` / `Soon GemAddBtn Gems`; owning the Shotgun + Refresh + Notice → unlocked stage, "Equip Green EQUIP", top toast has "unlocked!" (695-726) |
| 17 | lifecycle: Destroy leaves no runtime instance in the clone and never touches the template | no LoadoutRuntime descendant after Destroy; late Step harmless; template clean (730-752) |

### 7.2 `SPlm` (61 tests)

| # | test | asserts |
|---|---|---|
| 1 | slot cards, ability tiles, search order, button roles | Slots, AbilityKeys, Categories, Roles, DefaultSkin, SoonOf, SoonNames (247-257) |
| 2 | Tiers: LoadoutModel.Tiers and the live EquipViewV2.Tiers both read ItemRarity (+ the Random tile) | Tiers = ItemRarity.Tiers + Random; EquipViewV2.Tiers equal; PriceTiers = ItemRarity's (259-284) |
| 3 | tierOf: the Tiers table first (each item's ItemRarity tier); SOON slots and unknown ids are Common | (286-300) |
| 4 | tierOf: the price fallback steps at 1, 2,000, 3,000, 3,500 (ItemRarity's price rule) | fake prices map to the five tiers; TwinAK 500 → Uncommon (302-326) |
| 5 | name and shortName: catalog names, the SOON slots' icons, a leading "Ink " dropped | DisplayNames, "Rain Cloud", "Splash", unknown id, short names (328-343) |
| 6 | categoryOf: the arsenal slot, Ability for specials and SOON, nil for anything else | (345-357) |
| 7 | categoryOfSlot and slotKeyOf: the three ability tiles share the Ability list | (359-372) |
| 8 | kindOf: guns (the RPG too), the grenade, abilities, SOON and unknown ids | Gun / Utility / Ability / Soon (374-385) |
| 9 | slotItem: the slot cards, Ability 1 = the Special, 2-3 = the SOON slots | (387-400) |
| 10 | exact 0, prefix 1, word start 2, substring 3, no match nil | (404-411) |
| 11 | case-insensitive; camelCase and digit word starts; an empty query is a prefix | (413-420) |
| 12 | each slot lists WeaponsModel.items in its order, all InSlot | owned Sniper moves up behind the AK (424-439) |
| 13 | the three ability tiles list the specials, then Rain Cloud and Splash (SOON, never locked) | SOON entries not owned / locked / equipped / affordable; Tidal Slam owned + equipped (441-465) |
| 14 | an owned starter: owned, equipped, free, not locked; its tier and short name | the full AK Entry (467-485) |
| 15 | unowned guns: locked with their price; Affordable only with enough coins | (487-503) |
| 16 | Equipped reads the selected loadout; a loadout argument overrides it | Selected 2, explicit loadout, no loadouts (505-522) |
| 17 | without a query only this slot is listed | InSlot, no Match; "   " = "" (524-533) |
| 18 | a query filters this slot (order kept) and appends the other slots' matches | "burst", "sniper" from Secondary, "ink" from Primary (535-556) |
| 19 | other slots' matches rank exact, prefix, word start, substring (names before aliases) | "r" from Ability1 order; in-slot first, ranks ascending (558-581) |
| 20 | a query is trimmed and case-insensitive; no match lists nothing | (583-591) |
| 21 | class lines are aliases: "launcher" finds the RPG, "assault" the AK, "special" both abilities | "pistol" alias exact beats name word start (593-605) |
| 22 | the hidden old weapons and cosmetics are never listed, even when searched | (607-616) |
| 23 | WeaponsModel.skins order: Default first (Common); rarity tiers, owned, sources | owned Koi New = true (620-641) |
| 24 | Equipped = the skin the loadout wears on this gun (Default when none) | (643-653) |
| 25 | a gun that is not in its slot wears no skin | (655-661) |
| 26 | a query filters skins by name, in order | "koi", "default", "zzz" (663-675) |
| 27 | the grenade and the abilities only have their Default | (677-681) |
| 28 | gun rows: the six labels with WeaponConfig's numbers for every arsenal gun | labels + values from config, no Delta (685-706) |
| 29 | the Ink AK reads 600 RPM over 64 studs; the shotgun's pellets show as x8 | (708-716) |
| 30 | grenade rows: damage, blast radius, ink cost, throw speed, fuse, THROW | (718-731) |
| 31 | Tidal Slam rows: effect, damage, area, instant, lock, key | "LEAP + SLAM", "INSTANT", Lock.Seconds, "Q / 4" (733-746) |
| 32 | Ink Tempest rows: storm cloud, damage a second, area, duration, lock, key | (748-759) |
| 33 | the KEY row follows ctx.AbilityKey | "Y" (761-764) |
| 34 | SOON cards: six dashes, no kills, no padlock, no arrows | (766-781) |
| 35 | the title names a previewed skin; Default and other guns' skins keep the plain name | "Ink AK · Koi" (783-794) |
| 36 | kills: WeaponKills for any item; shown only for owned, unlocked, non-SOON items | AK 1243 shown, Sniper 5 hidden, Tidal Slam 74 shown, Pistol 0 (796-812) |
| 37 | a locked skin locks the card: padlock on, kills hidden | (814-824) |
| 38 | tier, kind and category on every card | (826-844) |
| 39 | arrows: an unowned gun against the equipped one (higher is better; fire mode none) | Sniper vs AK = Down, Up, Up, Down, Up, none (846-863) |
| 40 | no arrows for the equipped item itself, or across kinds (the RPG against the grenade) | and the AK vs an equipped Sniper flips (865-876) |
| 41 | no arrow where the numbers are equal (a twin of the Ink AK) | (878-886) |
| 42 | ability arrows: AREA only (Ink Tempest against Tidal Slam) | (888-895) |
| 43 | passive deltas: the RPG's Long Flight range, the grenade's Long Throw and Short Fuse | modded values and "+…" / "-…" deltas; plain numbers with effects off (897-917) |
| 44 | Passives: the gun's three tiles (WeaponsModel.passives); none for abilities | 60 kills: tier II unlocked, III not (919-928) |
| 45 | an owned gun: EQUIP (green), PREVIEW (purple), SKINS (blue) | exact Button tables (947-956) |
| 46 | the equipped gun reads EQUIPPED (grey, off) whatever skin it wears | (958-965) |
| 47 | an owned grenade or ability: Equip and Preview, no Skins | (967-978) |
| 48 | an unowned gun: the gold price with a coin, then PREVIEW | "3,000", Armed false, Need 0 (980-989) |
| 49 | SURE? while its purchase waits for the second press; another item's confirm doesn't arm it | (991-1006) |
| 50 | not enough coins: Kind Need, the price stays, Need = the coins missing (SURE? once armed) | Need 400 (1008-1023) |
| 51 | BUYING... (off) while the purchase is pending | (1025-1034) |
| 52 | skins mode: EQUIP / EQUIPPED for owned skins, then WEAPONS | (1036-1049) |
| 53 | skins mode: a locked crate skin reads IN CRATES, a bundle skin IN BUNDLE (grey, pressable) | Kind Source / Bundle, Source table (1051-1066) |
| 54 | SOON items: one grey SOON, off | (1068-1075) |
| 55 | skins mode only for owned guns; the loadout falls back to the selected one | (1077-1083) |
| 56 | bought and equipped | "Ink Shotgun unlocked!" Gold; "Equipped to …" incl. Slot / SlotKey / Special; "Rice Paper skin on Ink AK" (1087-1102) |
| 57 | money: not enough coins (with what is missing) and the server's reasons | Poor texts; every PurchaseReasons text; Need variant; "Purchase failed"; Text pass-through; "Loadout not saved (NotOwned)" (1104-1122) |
| 58 | where a locked skin comes from (crate, bundle) | "Drops from the …", "Comes with the …", "Koi" vs "TEST BUNDLE" (1124-1137) |
| 59 | white notes: currency, SOON, ability slots 2-3; unknown kinds pass their text | (1139-1154) |
| 60 | v<place version> (BETA) • <country> • <ping>ms | codes → names, rounding (1158-1162) |
| 61 | missing parts are left out; unknown codes show as given | (1164-1170) |

Related specs not covered here: `ServerStorage/Tests/Lobby/LoadoutStage.spec.lua`, `PreviewInput.spec.lua`,
`ShowroomTryOut.spec.lua`, `WeaponsModel.spec.lua`, `ShopModel.spec.lua`, `LobbyFlow.spec.lua`, `WeaponsScreen.spec.lua`
(V1, requires V1 directly, `ServerStorage/Tests/Lobby/WeaponsScreen.spec.lua:40`).

---

## 8. Anything surprising

1. **Two actions are wired and never used**: `SelectLoadout` and `MarkSeen` (CTL:2580, 2590-2603) are never called by V2 (V1 used both: V1:1003, 1402, 1514). So: no loadout switching on this screen (4 loadouts exist, only `data.Selected` is edited), no NEW badges, and the lobby's red "!" for new skins / passives (WM:603-643 → CTL:531-539) can never be cleared from this screen.
2. **Computed but never shown**: passive `Row.Delta` ("+19.6", LM:621-631; tested SPlm:897-917); `Entry.Affordable` / `Locked` / `Match`; `SkinEntry.New`; `Card.Passives` / `Category` / `Owned` / `Name` (V2 reads `WeaponsModel.passives` itself, V2:793); `Button.Armed` / `Source`; a passive's `Name` / `Text` / `Icon` / `Have` / `Need` / `New` appear only inside toasts or not at all (badges show only "I" / "II" / "III", V2:843).
3. **Dead code / no-ops**: `GuiService` (V2:21) and `PhoneHeight = 500` (V2:39) unused; `TIER_INK` used only for the equipped-passive green (V2:42-45, 844); `Motion.renderMix` blends two identical sizes (V2:328-329, 1330-1333); `SetInkColor` is a no-op (V2:1237-1239); `ctx.Weapons` is never read by the screen; the dispatcher's `Tabs` / `SkinsPerPage` / `ConfirmWindow` have no reader (D:18-20); `SetCategory` / `Select` are reachable only from the DevBridge (CTL:2444-2457); `Destroy` is never called live.
4. **Model texts the live path never uses**: `LoadoutModel.toast` kinds "Bought", "Refused" (and its "you need N more" variant), "Crate", "Bundle", "Currency" ("Coin & gem store: coming soon") and "NotSaved" (LM:884-915) are bypassed: the controller sends its own strings ("… unlocked! Get 10 kills …", the reason map, "Buying coins - coming soon", "Loadout not saved (…)"). The bundle source text ("Comes with the … (Shop)", LM:846-850) is unreachable because bundle skins open the card instead.
5. **Duplicated tables that must stay in sync**: `LoadoutModel.PurchaseReasons` copies the controller's `PURCHASE_REASONS` (LM:200-208 vs CTL:1108-1115); V2's 12-country table (V2:1108) duplicates `LoadoutModel.Countries` (43 codes, LM:210-255); "Ability" → "Ability1" is re-implemented four times instead of `LoadoutModel.slotKeyOf` (V2:907, 1045, 1170, 1197 vs LM:349-352).
6. **Text vs config mismatches**:
   - "LOCK AFTER USE" shows `SpecialConfig.Lock.Seconds` = 5 s (the spawn lock) while the real lock after a use is `Lock.UseSeconds` = 10 s (WM:463 → LM:698; SC:29-34).
   - "Two passives at a time: turn one off first" is hard-coded (V2:834) against `PassiveConfig.Slots = 2` (PC:48); "Get 10 kills with it for its first passive" (CTL:1149) against `Unlocks[1] = 10` (PC:47); KEY "Q / 4" is hard-coded (LM:197-198).
   - A not-for-sale unowned gun gets the grey "SOON", and pressing it says "More abilities are on the way" (LM:787-788; V2:970-971); no such gun exists today (IC:147-154).
7. **IN BUNDLE can open the wrong bundle**: the controller picks the first on-sale bundle with any skin for the *gun* (CTL:1619-1631), not the previewed skin's `BundleId`; with two AK bundles on sale it could open the other one.
8. **PREVIEW never shows a skin**: PREVIEW exists only in items mode, where V2 passes `skinId = nil` (V2:442-444, 941-942; LM:821), so the try-out always uses the default look even if the slot wears a skin.
9. **Comments that disagree with the code**: V2's header promises "HandleBack() (Esc / B …)" but Esc is never routed by the lobby (V2:10 vs IR:10, 34); V2:1090 says the gamepad links "the buttons row, the tiles row" but only the cards and abilities rows are linked (V2:1091-1102); CTL:2119 lists the Back order reversed; the controller's header still describes the V1 screen with pips and BUY → CONFIRM (CTL:70-75).
10. **HandleBack's first step is nearly unreachable from keys**: while a TextBox has focus, the lobby passes Backspace / B to it (CTL:2153) and V2 ignores keys (V2:1058); only the BACK button can hit the `focused` branch.
11. **Hover-only Home preview**: previewing a slot's equipped item on Home happens on MouseEnter only (V2:996-1001, 1013-1018); gamepad selection changes and touch don't preview (no SelectionGained); only LB / RB changes it.
12. **No gamepad selection hand-off**: V2 never sets `GuiService.SelectedObject` when the page changes; `GetDefault` is read only on show and after overlays close (CTL:626-630, 1415-1417, 1594, 2224-2226).
13. **Toasts sent while hidden freeze**: `Step` runs only while shown (CTL:2297), but refusal and spacing notices reach the binder even when it is hidden (CTL:965-967, 1156-1158), so a stale toast plays at the next open.
14. **Keys keep working under the bundle card**: the card (Popup layer) doesn't disable the Weapons gui and V2's ←, →, Enter and "/" handlers check only `gui.Enabled` (V2:1058).
15. **PlayIntro keeps the hovered slot on Home**: the reset runs only when left on Select / skins / a query (V2:1158), so after hovering SECONDARY and leaving, the next open shows the Secondary's item.
16. **Country default**: until (or unless) LocalizationService answers, every player's version line says "United States" (V2:387, 1103-1111).
17. **Search box vs query**: only the first 24 characters are searched but the box keeps the full text (V2:1040); a spaces-only query shows "<n> found" over the unfiltered list (V2:662; LM:277-282).
18. **Kills pill rule split**: the model says abilities show kills (LM:751) but V2 hides the pill at 0 (V2:458-459).
19. **Optimistic equip toast**: "Equipped to …" shows even when the controller then refuses with "Your profile is still loading" (V2:956-964; CTL:908-910).
20. **Unlock burst needs the screen visible**: a gun bought in the PREVIEW room (or anywhere while hidden) unlocks silently on return (V2:1121).
21. **Double sounds**: BACK plays UiFx's Back sound and goHome's (V2:1038, 893); the Backspace path plays the controller's Back sound and goHome's (CTL:2113; V2:893); a slot card plays UiFx's click and goSelect's (V2:980, 878).
22. **Every list open builds a tile (and a static render) for every item of every slot** so search can reveal them (V2:559-623).
23. **Runtime marker split**: the stage marks its root `LobbyRuntime` (ST:315), not `LoadoutRuntime`; V2's Destroy sweep (V2:1486-1490) doesn't cover it (stage:Destroy does).
24. **"Owned by level" without a level check**: specials are always owned ("both are level 1") (WM:104-106).
25. **The model spec still requires a parked module**: SPlm test 2 requires `EquipController.EquipViewV2` (SPlm:275), the Equip screen that has since been replaced.
