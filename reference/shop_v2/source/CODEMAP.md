# FinalShop v2: code map of the live Shop (read-only, 2026-11-11)

**Source read.** The newest WIP autosave,
`~/Library/Application Support/Roblox/RobloxStudio/AutoSaves/116196356143708_AutoRecovery_9.rbxl` (place 116196356143708,
mtime **2026-11-11 07:00:41**, 7,530,525 bytes, sha256 d2f27a0f…e3f0e5, 37,482 instances, 1,885 scripts), read offline
with `reference/weapon_inspect/tools/rbxl_scripts.mjs` (every source dumped to the session scratchpad only). Every
`Module:line` below is a line in those dumped sources. This copy is the place's last Studio state: Team Create dropped
the session when the Mac woke at 07:00, Studio wrote this recovery file and quit (~07:04; `reference/weapon_inspect/build/lead/CHANGES.md`
"Lid closed, Studio closed"). Studio is not running now (only its StudioMCP helpers), so nothing newer exists locally.
Image asset ids were read with a scratch copy of the parser that also keeps the `Image` property; no other
properties (sizes, positions, colours) were read. Nothing in the game, Studio, Figma or memory was changed.

Cross-checks: `reference/shop/build/` (the 11-05 records). **Every Shop module is byte-identical to its 11-05 go-live
checksum**; only shared files moved since (other builds). The new frame's numbers (2160-tall board, cards, prices) come
from the task brief, not from Figma or code.

Module sizes / checksums in the autosave (rbxl_scripts checksum), all = the 11-05 records:
ShopFinal 110,434 / 1291303652; ShopFinal.ShopMotion 15,855 / 26986576; ShopFinal.ShopLayout 63,875 / 1800575136;
ShopFinal.ShopInk 63,572 / 2790280724; ShopFinal.StandIn 17,714 / 1069185873; dispatcher Screens.WeaponShopScreen
2,928 / 2745223834; WeaponShopScreenV1 48,194 / 3726054272; ShopController 50,757 / 2930929159; ShopController.ShopView
31,274 / 4068051857; ShopCatalog 19,449 / 1132528643; StoreService 14,437 / 4077889083; StoreService.Store
68,940 / 2053526126; StoreService.StoreConfig 2,251 / 1903160590; StoreService.GiftInbox 8,289 / 3053551226;
DataService.Gems 3,162 / 3479034972; BundleCatalog 4,300 / 238763190; LobbyController.GiftPicker 29,316 / 2297447381.
Specs Tests.Shop: ShopFinal 34,736 / 1075525673, ShopController 43,820 / 1789950834, ShopInk 45,977 / 2348780902,
ShopLayout 66,766 / 3713516238, ShopCatalog 13,788 / 1132288158, ShopMotion 8,488 / 3342294874, StorePacks
27,951 / 2109855005 (≠ 11-05 only by the v13 assert, line 595).
Shared files that moved since 11-05: LobbyController 131,762 / 302032660 (was 129,958); HudPolished 114,245 / 2086540522
(was 100,461); RequestSchemas 9,998 / 1864181740; Remotes 16,173 / 3043506488; ProfileSchema 74,141 / 1594820641.

Paths: `Client` = StarterPlayer.StarterPlayerScripts.Client; `LC` = Client.Controllers.LobbyController. ShopFinal,
ShopMotion, ShopLayout, ShopInk = LC.Screens.ShopFinal(.x); ShopController / ShopView = Client.Controllers.ShopController(.ShopView);
ShopCatalog, BundleCatalog, CrateConfig, ConsumableConfig, ItemCatalog, Rarity, ItemRarity = ReplicatedStorage.Shared.Config;
Store, StoreConfig, GiftInbox = ServerScriptService.Server.Services.StoreService.x; Gems, ProfileSchema, Migrations =
…Services.DataService.x; GiftPicker, ProfileAdapter, InputRouting, LobbyFlow, WeaponsFinalModel, WeaponModels = LC.x;
HudPolished = LC.Screens.LobbyScreen.HudPolished; ScreenPolicy, OpenWipe = Client.Controllers.UiScreens.x;
CardShine, InkSplat = Client.UI.x; InventoryModel, InventoryScreenFinal = Client.Controllers.InventoryController.x.

Legend: ✅ live today · 🆕 small client work · 🔧 needs a new system / data.

## The table

| Element | Game field / system (Module:line) | Default / range | Status |
|---|---|---|---|
| **SHOP opens** | Lobby tab `HudPolished:1611` `actions.Open("Shop")` → `LobbyController.soonRoute :3046-3049` keeps "Shop" while `shopFinal() :3037-3043` (gui Version "ShopFinal" and no BindError) → LobbyFlow `Shop = "WeaponShopScreen"` (`LobbyFlow:104`, pushed on the stack `:327-339`) → UiScreens:Show. Also `ShopController:Open()` → `LobbyController:OpenScreen("Shop")` (`ShopController:760-778`). | Tab "Shop"; no hotkey | ✅ |
| Dispatcher / binder | `Screens.WeaponShopScreen.designOf :26-28`: Version "ShopFinal" → `ShopFinal.new` in a pcall; a failure sets gui `BindError` and returns an inert binder, so SHOP falls back to coming-soon (`:53-71`); else V1 (Group 364, parked `Drafts.WeaponShopScreen_Group364`). `ShopFinal.new :557-607` builds template → ShopLayout → runtime → fader → ShopInk → buttons → input → pad graph, then `ShopController:Bind` last. Children ShopMotion / ShopLayout / ShopInk / StandIn are pcall-required (no-op stand-ins). | — | ✅ |
| Wipe, transition, order | `ScreenPolicy:100` WeaponShopScreen: Menu layer, Order 3 → **DisplayOrder 43**, Transition "Pop", `OpenWipe = true`; Menu = Exclusive, FreeCursor, Modal (`:75`). OpenWipe attributes in the autosave: Enabled true, Style "Full", **Speed 3, Hold 0.1** (defaults `OpenWipe:72-73`). M1 starts at the wipe's OnReveal (`LobbyController:640-651`) + `T.Open.Start` 0.05 (`ShopMotion:54`). Bundle card = Popup 46 (`ScreenPolicy:115`). | ≈0.75 s open | ✅ |
| ShopMotion switches | `ShopMotion:184-194`: InkFx true, InkSize 0.6, InkTimeScale 4, Textures true, CornerSplats true, ClickSplatSide "Left", SelectSplat true, **RestSelected false, SelectOn "Click"**, OldPriceTilt 8, TagTexture false. A gui attribute of the same name wins (`switch :270-278`); the live gui sets none (its attributes: DesignWidth 1920, DesignHeight 1080, Figma, Note, Version). SelectedBuy turn −2.15 / Featured −2 (`T.Select :114-121`). | — | ✅ keep |
| ShopController tunables | `ShopController:142-155`: Tick 1 s, Spacing 1 s, PromptDelay 0.12, PromptTimeout 60, GrantWait 30, GemsHold 10, PointDelay 0.7, PointTimeout 8, Studio stand-in DisplayOrder 95 / CAS 3200, PersistVisit true (D18 `Shop:<day>` Seen key). DevBridge commands in the header (`:51-55`). | — | ✅ |
| BACK / close | `InputRouting:35` (Backspace, ButtonB), Shop allowed `:66-69`; `LobbyController:2209-2212` → `ShopFinal:HandleBack` (Studio prompt first) → M9 fold + fade (`ShopMotion:164-170`, Total 0.40 s) → actions.Back. | 0.40 s | ✅ |
| **PC layout / scrolling** | `ShopLayout.modeFor :269-280`: Board (≤ 16:9 + 0.02), Wide (pins Left / Right to the edges `:900-909`), Console (× 0.92 `:75`, `:881`). One fixed 1920 × 1080 board (`boardScale = min(W/1920, H/1080)` `:293-296`; template Board has a UIAspectRatioConstraint); ClearTopbar fits it below Roblox's bar (`:878-893`). **No scrolling on PC / console**: the template has no ScrollingFrame; ShopLayout's `Row` is built hidden (`:575-589`) and hidden again for every board mode (`_restore :831`). | 1920 × 1080 | ✅ (no scroll) |
| Touch row | Phone (< 500 px tall → canvas 507) / Tablet (canvas 800, × 1.3) (`:72-74`, `:283-290`). SplatsBehind, Featured, DailyDeals, CurrencyPacks are re-parented into `Row`, a ScrollingFrame on **X** (`:110`, `:1052-1056`). `CanvasSize = fromScale(CW/W, RH/H)` because its Scale counts in the PARENT (11-05 live fix `:1046-1049`); ScrollingEnabled only when maxScroll > 0 (`:1050`); soft ends 22 / 30 px (`:79-80`); `ScrollTo` (Start / Featured / Deals / Packs / End / a part) works **only in touch modes** (`:1347-1395`, guard `:1349`); glide `T.Scroll` 0.52 Cubic Out, MaxTime 0.70 (`ShopMotion:172`). | — | ✅ |
| 2160-tall vertical page | Nothing exists. Needs: a Y ScrollingFrame for the board modes with BACK + counters outside it; the 16:9 aspect / `DESIGN_H` 1080 constants (`ShopFinal:66`, `ShopLayout:70-71`; the Scaler reads gui DesignHeight for strokes); `ScrollTo` for board modes (M8 "+" → screen 2); pad focus scrolling (Inventory's `scrollFor`, `InventoryScreenFinal:2991`); wheel (native, or SettingsFinal's own `WHEEL_STEP` 90 `:94`, `:2831`); M1 / M9 for off-screen cards; a phone / tablet decision (today: one sideways row). | 1920 × 2160 | 🔧 layout rework |
| **Featured data** | `ShopCatalog.Featured :289-343`: BundleId "TestBundle" (`:108`); Title = bundle DisplayName "TEST BUNDLE" (`:327`, `BundleCatalog:53`); Subtitle "KOI SKIN BUNDLE" (`:328`); Rarity "Legendary", Tags {FEATURED, LEGENDARY} (`:329-331`); IncludesText "INCLUDES 2 WEAPON SKINS" (guns counted only when not start-owned, `:310-321`); ListPrice 799 / OldPriceText "1,149" / DiscountText "-30%" (`:109-110`, `:323`, `:333-338`); **Art = nil** (`:339`) → the template's K_ART picture rbxassetid://95848255658199 stays. The frame's "KOI · SKIN BUNDLE" is a copy change. | R$ 799, −30 % | ✅ (🆕 copy, 🔧 art) |
| TestBundle | `BundleCatalog:51-66`: InkAK_Koi + InkPistol_Koi, **ProductId 0, GiftProductId 0**, StartsAt 1791417600 (10-08), EndsAt +100 d (2027-01-16 00:00 UTC), Limited (serials). ENDS IN = `ShopCatalog.endsText :350-356` with `shortTime :179-192` ("2D 14H" / "5H 12M" / "12M") → ≈ "ENDS IN 65D 03H" this evening. | Ends 2027-01-16 | ✅ |
| Featured buy / price | Target `{ Kind = "Buy", BundleId }` (`ShopView:640-655`). Price rule `ShopView.price :542-562`: Owned > Soon (product id 0 on a live server, not on sale) > Wait > Buy; Studio + `StudioTestPurchases` (`ShopCatalog:150`) = Buy at ListPrice through the stand-in prompt. | Live: SOON | ✅ flow · 🔧 product |
| Inspect | Card-art hits → OnInspect (`ShopFinal:1306-1314`), pad Y (CAS 3101, `:69`, `:1655-1675`) → `ShopController:InspectItem :821-847` → `LobbyController:OpenShowroom :3205-3226`: the bundle room (with its own buy / gift buttons) or `Showroom.tryOutBundle` for a skin; `RoomFromShop` returns to the Shop. Packs: nothing. | — | ✅ |
| Featured gift button | Not on the Shop template (Featured = Art, SplatOnBorder, FeaturedTag, Title, Subtitle, RarityTag, Includes, Timer, Price, Pose). Today a bundle gift starts from the bundle card `MonetizationPackScreen…ChestSingle.GiftBtn` or the room HUD `GunPreviewScreen.Screen.Offer.GiftBtn` → `openGift`, a LobbyController **local** (`:1451-1466`, picker local `:250`). So Shop → Inspect → room → GIFT works now; a Shop gift button needs a public module-field entry that hosts GiftPicker in the Shop's gui. | — | 🆕 (bundle only) |
| **Daily deals: pool** | `ShopCatalog.DealPool :228-258`: every ItemCatalog skin whose gun is usable, not Premium, not in a bundle = the **48 crate skins** (16 Common, 12 Uncommon, 8 Rare, 4 Epic, 8 Legendary). Name = SKIN NAME, Sub "<GUN> SKIN", `Item = nil` (`:246`). | 48 | ✅ |
| Rotation | `dealsFor(day) :413-427` (Park-Miller shuffle per 16-day cycle `:362-411`, DaysPerCycle 48 // 3 `:260`; no repeat inside a cycle or vs the day before); `dayIndex / secondsToReset / refreshText` "REFRESH IN 5H 12M" (`:198-212`). Server re-sends StoreCatalog at the UTC turn (`StoreService:251-268`, DayCheck 15 s `StoreConfig:44`); client M7 flip (`ShopMotion:145-151`). Replicated offline: **today (day 20768) = Golden Carp (Epic), Paper Lantern (Uncommon), Lotus (Rare)**; 11-12 = Dragon Gate, Koi Pond (Legendary), Aurora. | 3 / day, 00:00 UTC | ✅ |
| Deal prices / refund | `DEAL_PRICES :113-119`: Common 149, Uncommon 199, Rare 279, Epic 349, Legendary 449 (= the frame: Golden Carp Epic 349 `CrateConfig:173`, Lotus Rare 279 `:172`, Stencil Uncommon 199 `:111`). `RefundGems = floor(ListPrice × 500 / 99)` (`:222-226`, `:250`) = 752 / 1,005 / 1,409 / 1,762 / 2,267 gems. | R$ 149-449 | ✅ |
| Deal tags | `DEAL_TAGS :122-125`: Epic → "EPIC", Legendary → "LEGENDARY", else none (`:245`). The binder recolours a tag from `Templates.Tags` (EPIC, NEW, POPULAR, BEST VALUE; `ShopFinal._setTag :2213-2238`). **No NEW rule** (only bundles have `BundleCatalog.isNew`, 7 days, `:82-85`). | — | 🆕 NEW rule |
| Card colours | Live cards are coloured **per column**, not rarity: each Face.Art is a baked image (green R25 / blue R34 / purple R42 = ShopMotion.C.Plates / Faces `:225-226`). The rarity five exist as data: `WeaponsFinalModel.Colors :37-44` (= `InventoryModel.FinalColors :1128-1134`). | 5 pairs | 🆕 |
| Deal product ids | `DEAL_PRODUCT_IDS = {}` (`ShopCatalog:140-142`) → all 48 at 0 → SOON live. | 48 products | 🔧 (yours) |
| OWNED rule | Client `ShopView:665-670`: a local "Deal:<id>" mark, else StoreCatalog `Deals[id].Owned`, else the profile owns the skin. Server `Store.ownsDeal :982` → "AlreadyOwned" (`:1061`); owned by receipt time → pays RefundGems, Reason "Refunded" (`:1176-1179`). | ✓ OWNED | ✅ |
| Deal purchase | `RequestStorePurchase { Kind = "Deal", DealId }` (`ShopView:696`; validator `RequestSchemas:88-115`; Remotes burst 2, 1 / s `:125`) → `Store._handleShopRequestAsync :1085`: exists → not misconfigured → today's ("NotOnSale") → not owned → product ≠ 0 ("NoProduct") → prompt. Receipt: skin + missing base gun via `GrantCopiesAsync` in one update, save, then PurchaseGranted (`:1134-1230`). | — | ✅ |
| **Crates (data)** | `CrateConfig`: StreetPaint Value 1,500, odds 52/27/13/6/2 (`:101-103`); **NeonArcade 3,000**, 45/28/15/8/4 (`:120-122`); **CosmicVault 6,000**, 35/30/18/11/6 (`:139-141`); KoiCrate 5,000 (`:160-162`). Value = "placeholder shop price (coins)" (`:45`). MaxOwned 999 (`:57`), MaxOpen 10 (`:56`). Pictures `InventoryModel.CrateIcons :676-680` (NeonArcade rbxassetid://103735045190258, CosmicVault rbxassetid://78237156454492). No gem price field (the frame's 300 / 600 gems = Value ÷ 10). | — | 🔧 gem prices |
| Crate sources | Profile `Crates = {[CrateId] = count}` (`ProfileSchema:38-40`, v8). Granted only by `CrateService:Give :332` ("for now only admin commands give", `CrateService:4-5`, `CrateConfig:11`) and the Missions track inside its claim write (`MissionsCore:426-428`). Opened by RequestOpenCrate (`Remotes:116`). | 0-999 each | ✅ (no buy path) |
| Consumables | `ConsumableConfig:56-60`: XpBoost / CoinBoost (×2, 30 min) / QuestReroll, icons rbxassetid://101572024976062 / 76431255525009 / 135136708363230; MaxOwned 999 (`:47`). Profile `Consumables` + `Boosts` (`ProfileSchema:55-56`, v10). Granted by weekly quests (`QuestRewards :92`), Missions (`MissionsCore:422-424`), admin `item` (`ConsumableService:Give :207`). "Quest Reroll ×5" = Consumables.QuestReroll + 5. | 0-999 | ✅ data · 🔧 buy |
| Count splat "x5" | The Inventory's card splat: `rec.CountSplat` (`InventoryScreenFinal:2069`), text `InventoryModel.finalCountText` "x12" (`:1307`). | — | 🆕 |
| **Spending gems** | **No server path spends gems.** `Gems.add` accepts a negative amount ("NotEnough" when short) (`Gems:21-24`, `:52-76`), but every caller adds: Store (`:1152`, amount > 0), Missions (`MissionsCore:397-413`), `DataService:AddGems :435` (no callers). No admin gems command. Coins are spent only by `InventoryService:Purchase :363` (weapons; `Inventory:791` `profile.Currency -= Price`). | — | 🔧 |
| "Buy for gems" remote | Model = `MissionsCore:395-436` (one `DataService:Update`: `Gems.check` → `Gems.add` → `Crates` / `Consumables` += n, capped 999). A new remote needs: a `Remotes` c2s entry (+ Types/Net payload; RequestOpenCrate's 2 / 0.67 as a guide), a `RequestSchemas.Validators` entry (UIKit.Contracts.spec pins **17** at `:77`, owners `:29`), a RemoteFuzz `TEMPLATES` entry (`RemoteFuzz.spec:58`; models `:258`, `:282`), a Notify answer, and a PolicyService gate for crates. Or a new Kind in RequestStorePurchase (`RequestSchemas:88-115`, `Store.HandleRequestAsync :653`). | — | 🔧 |
| **Gems** | Profile `Gems` (`ProfileSchema:233`, MaxGems 1e9 `:287`, known `:323`, default 0 `:421`) → view `Gems` (`:1844`) → `LobbyData.Gems` (`ProfileAdapter:71`, `:249`). Schema **v13** (`Migrations:76`; v13 = a version-only bump, `:46-49`). Sources: Missions + gem packs. | 0-1e9 | ✅ |
| Coins | Profile `Currency` (`ProfileSchema:8`, `:295`, default 0 `:393`) → view `Coins` (`:1803`) → `LobbyData.Coins` (`ProfileAdapter:310`); cap `ProgressionConfig.CurrencyMax` 1e9 (`:95`). | 0-1e9 | ✅ |
| Shop counters | ShopController owns them while bound: `ShopView.build :743-753` → `SetCounters`; `gemsShown :414-433` holds `GemsBefore` while a purchase is pending, then the granted total for GemsHold 10 s; the binder's `_dataCounters` ignores LobbyController's Refresh when bound (`ShopFinal:1848-1867`, the 11-05 double-count fix); E7 count-up 0.6 s Cubic Out (`ShopMotion:176`). Lobby HUD: `HudPolished.SetCurrency :2707` fed at `LobbyController:522`, `:617`. Coins have no hold (nothing buys coins yet). | — | ✅ (🆕 coin hold) |
| "+" buttons | Shop: `_activatePlus :1526-1546` → `OnPlus(which)` → `ShopController:PointAtPacks()`, **`which` ignored** (`:884-886`) → M8 (`ShopFinal:2626-2653`: header pop + I10 splat, prices bump; touch scrolls to "Packs"). Lobby coins + gems "+": `HudPolished.openShopAtPacks :111-122` (rows `:1634-1642`) → `ShopController:OpenAtPacks :792-802`; Missions too (`Missions:31`). Inventory Final "+": still "Soon!" (`InventoryScreenFinal:1451`, `:1466`). | — | 🆕 coins → COIN PACKS |
| **Gem packs** | `ShopCatalog PACKS :128-132`: Gems500 R$ 99 ("Currency"), Gems1200 R$ 219 ("+8% Bonus", POPULAR), Gems3000 R$ 479 ("+24% Bonus", BEST VALUE); bonus computed vs the base pack (`:264-281`); `PACK_PRODUCT_IDS` all 0 (`:135-139`). The frame's 6,500 / R$ 899 and wide 15,000 / R$ 1,799 give "+43%" / "+65%" by the same formula. | R$ 99-479 | ✅ 3 · 🔧 +2 rows, products |
| Pack grant | `Store._grantShopAsync :1134-1230`: receipt id + `Gems.add` in one update (`:1152`), SaveAsync, then PurchaseGranted; StoreResult Kind "Pack", Gems, Balance (`Store` header `:44-45`). Gems fly E6: `ShopInk.Gems :1179` (5 gems, 0.52 s InOut Cubic, `ShopMotion:133`), called at `ShopFinal:2462`; Templates.Gem rbxassetid://136366662359174. | — | ✅ |
| Slot counts | Exactly 3 deals + 3 packs: `ShopView.deals` / `.packs` loop `1, 3` (`:327`, `:393`); binder KEYS (`ShopFinal:75`) and `need(…, "Card" .. i)` for i = 1..3 (`:675-677`); `ShopCatalog.Keys :153-157`; pad graph `:1573`. The frame has 1 + 3 + 3 + 5 + 5 = 17 prices (+ a wide card per pack row). | 7 prices | 🆕 |
| **Coin packs** | Nothing exists: no catalog rows, products, Store Kind, grant, StoreResult field or coin flight (the only mention is the coming-soon row "Gems and coin packs", `SoonMinimal:33`). A grant would add to `Currency` (cap 1e9) inside the receipt's update. The frame's coin packs are exactly 10 × the gem packs at the same prices. | — | 🔧 |
| **Gifting (server)** | Decision S3 "gifts to anyone" (`StoreService:3-7`). `{ Kind = "Gift", BundleId, RecipientUserId }` (`RequestSchemas:83-93`); **RecipientUserId only with a bundle** (`:111-112`). Checks: not yourself ("SelfGift" `Store:610-611`); the recipient exists (in this server, else `GetNameFromUserIdAsync`, `StoreService:84-98`; Studio's negative ids only while present `Store:509-510`); doesn't own it; on sale; **GiftProductId ≠ 0** (`:636-637`); < 50 tokens (`:639-641`) → PendingGift (10 min, `StoreConfig:37`) → prompt GiftProductId. | any Roblox user | ✅ bundles |
| Gift delivery / receipts | Buyer: a GiftToken {BundleId, PurchaseId, At, RecipientUserId} (`Store:876`). Recipient in this server: copies at once, Receipts "gift:<PurchaseId>" (`Store:1352-1390`, `StoreConfig:46`) + Notify GiftReceived. Elsewhere: a GiftInbox entry in the profile store ("GiftInbox_<id>", 50 max, `StoreConfig:32-34`; Entry = {PurchaseId, BundleId, FromUserId, FromName, At} `GiftInbox:16-22`) claimed on their next join (`Store:1600`, `:1617`). A gift that can't be delivered stays with the buyer as a token. | — | ✅ bundles |
| Gifting (client) | `GiftPicker:1-19`: lists **the players in this server** (headshot, @name) + **username search** (`GetUserIdFromNameAsync :200-205`); no friends list. SEND → `requestStore("Gift")` (`LobbyController:2132-2135`, spacing `:1355-1360`); sent animation (box drops, shakes, confetti). Recipient: toast with OPEN / PREVIEW (`GiftPicker:14`; queued `LobbyController:1801-1809`, shown in the lobby `:1814`). Gift icon rbxassetid://78677599692313 (`GiftPicker:58`). | — | ✅ bundles |
| Gifting packs / deals / crates | Impossible today: the validator refuses RecipientUserId with Pack / Deal (`RequestSchemas:111-112`); inbox entries carry only a BundleId (`GiftInbox:16-22`); each giftable item needs its own gift product (`BundleCatalog:8-9`); `ShopView` never matches a gift result. | — | 🔧 |
| PolicyService / odds | **No `PolicyService` use anywhere** (only the comment `ShopCatalog:45` "Nothing on this screen is random"). The only odds view is the Inventory pop-up's CONTENTS → YOUR ODDS rows (`InventoryModel.finalTiers :1264-1300` from CrateConfig.Odds; `InventoryScreenFinal:309`, toggle M7 `:2721`), still live in code. The Shop has none. | — | 🔧 |
| Gamepad | No pad module: the graph is `ShopFinal._linkGraph :1556-1602` (Featured ▶ Deal1; deals ◀ ▶, ▼ packs, ▲ gem "+"; first card ◀ Featured; packs ▼ BACK). Default = the Featured price (`GetDefault :1880`); ring 0.12 s (`ShopMotion:174`); Y = Inspect (CAS **3101**); B = Back (lobby CAS **3050**, `LobbyController:137`); stand-in **3200**. Modal → `SelectionGroup` (`UiScreens:264-267`). LB / RB / Q / E reach the Shop (`InputRouting:76`) but `CycleTab` is a no-op (`ShopFinal:1870`): a ready hook for screen 1 ↔ 2. | — | ✅ (🆕 new graph) |
| Touch details | Tap vs swipe `TAP_SLOP` 12 px (`ShopFinal:70`, `_touchGuard :1343`); "+" grown to 44 pt (`ShopLayout:24-26`, `:78`); texts ≥ 14 pt (`:77`); **ClearTopbar true** (`:88-90`, `_topband :737-741`; gui attribute `ClearTopbar = false` = the approved video layout). | — | ✅ |
| CardShine | `UI.CardShine:1-58`: `attach(picture)` (a UIGradient "Band"), `step(picture, since, shown)`; Tier "Legendary", Period 2 s, Pass 0.8 s, Strength 0.9, Rotation 20. Used by InventoryScreenFinal (`:2094`), WeaponsScreenFinal, EquipViewV5, GameplayScreen; not the Shop. | — | 🆕 |
| Ink kit | `UI.InkSplat`: TimeScale 4 (`:31`); presets **Splat / Panel / Stamp / Dot / Wipe** (`:38-44`); land / dry / punch / burst / Spray (`:11-22`); five white splats (`:47-55`). "Press" and "Close" are ShopInk methods: Open I1, Press, Stamp, Dry, Grant, Gems, Dot, Sticker, Point, Deny, Close (`ShopInk:19-46`, `:1043-1422`). | — | ✅ |
| Item pictures | No skin renders anywhere: ItemCatalog skins carry no image (`ItemCatalog:192-208`), `ShopCatalog` Item = nil (`:246`, `:273`). All six template cards show R27 rbxassetid://79204804223139 (the placeholder). Live gun pictures = `WeaponModels.icon` ViewportFrame (`:127`). Crates and consumables have uploaded icons (above). | — | 🆕 deals (viewport) · 🔧 pack / featured art |
| Rarity data | Skin `Rarity` in ItemCatalog SKINS (crate skins from CrateConfig, `ItemCatalog:204-208`). Colours: `Rarity:29-35` (showroom stars) and `ItemRarity:80-84` differ from the card five (`WeaponsFinalModel.Colors :37-44`). | 5 tiers, no Mythic | ✅ |

## Facts the plan must respect

1. **PC never scrolls today.** The live Shop is one fixed 1920 × 1080 board (Board / Wide / Console); only touch re-flows
   into a sideways `Row`. A 2160-tall page is a layout rework (template, ShopLayout, binder), not a switch.
2. **Slot counts are hard-wired to 3 + 3** (`ShopFinal:75`, `:675-677`, `ShopView:327`, `:393`, `ShopCatalog:153-157`).
   The frame needs 17 prices, so cards must be cloned from a template (as InventoryScreenFinal does) and keyed by section.
3. **Every product id is 0** (TestBundle buy + gift, 3 packs, 48 deals): live servers show SOON on every price; Studio
   test-buys through the stand-in prompt. Two more gem packs, five coin packs and any gift products are new products.
4. **Gifting is bundle-only.** It works for the TestBundle (any Roblox user, in-server pick or username search, inbox
   for offline players) once its GiftProductId exists; deals, packs and crates can't be gifted without a new system.
5. **Gems are real but nothing spends them.** `Gems.add(profile, −n)` is ready; MissionsCore's one-write claim is the
   pattern for "gems → crate / reroll".
6. **Crates bought with gems that were bought with Robux are paid random items.** The game has no PolicyService check
   and the Shop has no odds view (only the Inventory pop-up has one, and the 11-11 Inventory Figma drops it).
7. **No coin packs exist.** Coins are profile `Currency` (0-1e9); a coin pack needs a catalog row kind, products, a
   grant inside the one ProcessReceipt, a StoreResult field and a coin flight (`Templates.Coin`).
8. Prices rest flat; SelectedBuy appears only on click (`SelectOn "Click"`, `RestSelected false`). Keep.
9. Frame prices already match the data: deals 349 / 279 / 199 by rarity; crate gem prices = CrateConfig.Value ÷ 10;
   coin packs = gem packs × 10 at the same Robux prices.
10. Today's live deals (UTC day 20768) include Golden Carp and Lotus, as in the frame; Stencil is not today's third
    (Paper Lantern is). Deals change at 00:00 UTC for everyone.
11. Cards are coloured by column today; rarity colours exist as data (WeaponsFinalModel.Colors). The NEW tag has a look
    but no rule; deal tags are EPIC / LEGENDARY only.
12. Both Shop "+" buttons point at the gem packs (`which` is ignored); the Inventory's "+" still say "Soon!".
13. Keep the 11-05 counter rule: while bound, ShopController owns the counters (pending gems held until the flight
    lands); a coin flight needs the same hold.
14. LobbyController is at its 200-local limit (`LobbyController:2582`, `:3011`): new entry points (e.g. a Shop gift
    button) must be module fields, like `OpenShowroom` / `shopFinal` / `PassCall` (`:3205`, `:3037`, `:3234`).
15. Specs that pin today's shape: Tests.Shop (7), UIKit.Contracts (17 validators), QA RemoteFuzz (TEMPLATES),
    Data.StoreService, Data.BundleCatalog, Lobby.LobbyLayout / LobbyScreens, UIKit.UiScale.

## Open questions

- What K_ART (rbxassetid://95848255658199, the Featured picture) shows today; the contract kept the reference game's
  art as a stand-in. A Koi bundle render does not exist in code.
- Real Robux prices and product ids for the Featured, 5 gem packs, 5 coin packs, 48 deals, and gift products.
- Should gift buttons be bundle-only (works today) or for every card (new gift products, a GiftInbox format with
  Kind / Id, validator and Store changes)? Who may receive (any user, as today, or friends only)?
- How a restricted player (ArePaidRandomItemsRestricted) sees the crate cards, and where odds show before a gem buy.
- Whether Street Paint and Koi crates are left out of CRATES & BOOSTS on purpose, and gem prices for them.
- The phone / tablet form of a 2160-tall page (vertical scroll vs today's sideways row).
- The NEW tag's rule (new today? not seen? new skin?) and whether coins "+" should point at COIN PACKS.
- Whether a coin pack is a Robux product or a gems → coins exchange (the frame prices them in Robux).
- Whether a cloud Team Create edit happened after the 07:00 recovery file (none is recorded in `reference/`).
