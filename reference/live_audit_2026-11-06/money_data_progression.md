# Live audit 2026-11-06: money, saved data and progression

Auditor: money / data / progression (read-only). Studio WIP `2e70ede5-…`, Edit DataModel, script_grep / script_read /
FreshRequire reads only. Nothing was edited, no playtest, no spec run.

Scope: Final Shop (StoreService, ShopController, ShopFinal), bundles (BundleCatalog), Robux products, crates
(CrateService, Koi Crate), FinalInventory consumables / boosts, Titles, weekly Quests, Missions + the PASS track,
XP / coins (ProgressionService), unlocks, DataService / ProfileManager / ItemExists.

Paths are short: `Store` = `ServerScriptService.Server.Services.StoreService.Store`, `PM` = `…DataService.ProfileManager`,
`PS` = `…DataService.ProfileSchema`, `LC` = `StarterPlayerScripts.Client.Controllers.LobbyController`.

---

## 1. Live-only: confirmed

### 1.1 Every Robux price is dead on live servers: all product ids are 0 (H, Needs the user)
- **Evidence** (FreshRequire on Edit, 2026-11-06):
  - `BundleCatalog:60-61`: TestBundle `ProductId = 0`, `GiftProductId = 0`.
  - `ShopCatalog:135-139`: the packs Gems500 / Gems1200 / Gems3000 are all `0`.
  - `ShopCatalog:140-142`: `DEAL_PRODUCT_IDS = {}`, so all **48** daily deals have id 0.
  - The 48 deals are exactly the 48 crate skins: StreetPaint, NeonArcade, CosmicVault and Koi, 12 each.
  - No GamePass anywhere: no `GamePass` / `UserOwnsGamePassAsync` match in any script.
  - Nothing non-zero exists, so `GetProductInfo` had nothing to check.
  - The place is owned by group 342089293 "NightKillerYT X LiamBorn" (GetProductInfo of the place). The products
    must be created under that group's universe 10768615314.
- **Live symptom:**
  - The server refuses id 0: `StoreService.refreshPrices:129` skips it, and `Store` header lines 8-10 / 36-38 reply
    "NoProduct".
  - The Shop then reads **SOON** on the Featured card, all 3 deals and all 3 packs (`ShopView:546-553`).
  - The bundle card's buy and gift buttons read SOON, and a press says "This bundle opens soon"
    (`LC.StoreButtons:184-185, 741`).
  - Zero revenue is possible.
- **Why Studio hides it:**
  - `ShopCatalog.StudioTestPurchases = true` (`ShopCatalog:150`) together with `RunService:IsStudio()`
    (`StoreService:197-199`) turns every id-0 click into a fake receipt through the real handler.
  - So in Studio the Shop shows the ladder prices and BUY works.
- **Reproduce in Studio:** set `ShopCatalog.StudioTestPurchases = false` temporarily (or read
  `ShopView.price{ProductId=0, Studio=false}`). Every price turns into SOON.
- **Fix sketch:** create the Developer Products and fill in the ids:
  - **2** bundle products (buy + gift);
  - **3** gem packs;
  - one product per deal skin: **48** (or shrink the deal pool first).

  Then GetProductInfo-check them in a live server. The price shown comes from each product's own `PriceInRobux`.

### 1.2 Older servers erase Gems, Missions and SkinByGun (M today, H once gem packs sell)
- **Evidence:**
  - Gems, Missions and SkinByGun were added "ADDITIVE at v12, no version bump … a rolled-back server simply drops it"
    (`PS:67-85`).
  - `PS.reconcile` builds a fresh `result` table holding only the fields it knows (`PS:1145-1181`). Checked: an unknown
    top-level field does not survive reconcile.
  - Every save writes `record.Profile = deepCopy(profile.Data)` (`PM:868`).
  - The version check that would protect the data only fires on a higher SchemaVersion (`PM:657-668` "Future" → kick).
    That never happens here, because everything stays at 12 (`Migrations:71`).
- **Live symptom:** a profile saved by a new build and then loaded by a server still running an older build (from
  before 11-04, or any later build without a newer additive field) loses the field on that server's first save:
  - the gem balance goes to 0;
  - Missions progress, claims and the season track are gone;
  - the per-gun skins are lost.

  Studio never runs two builds at once.
- **How mixed builds happen live:**
  - Roblox keeps old servers alive after a publish.
  - Matchmaking teleports make players hop between servers. Returns use `TeleportAsync(placeId)` with no instance
    (`TeleportAdapter:63-67`).
  - Arcade match servers vote and play on indefinitely (`MatchPlaceReceiver:28-41`) and admit late joiners
    (OpenMatches).
  - MatchReconnect sends players back into their old reserved server.
  - Join-friend lands on any server.
- **Reproduce in Studio:** FreshRequire an older `ProfileSchema` copy (for example a `reference/*/code/mirror` one from
  before 11-04) and reconcile a profile that has `Gems = 500`. The Gems field is gone.
- **Fix sketch** (either one):
  - (a) make reconcile carry unknown top-level fields through untouched (forward-compatible);
  - (b) bump to v13 for additive fields, so old servers hit the existing FutureVersion kick instead of wiping data.

  Publish with **"Migrate to Latest Update"** (or shut down all servers) every time.

### 1.3 The TEST BUNDLE card pops up after every match return (M)
- **Evidence:**
  - `LC:256` `local joinPending = true -- … (client memory: every rejoin pops again)`.
  - Only the popup decision clears it (`LC:1871-1883`).
  - `MonetizationPackScreen.popDecision:136-150` shows the card whenever a bundle is on sale and not owned.
  - `pickBundle:111-129` ignores the product id.
  - TestBundle is on sale until 2027-01-16 (`BundleCatalog:62-63`).
  - Nothing checks the arrival's TeleportData (Kind "Return").
- **Live symptom:**
  - Each match server → lobby trip is a fresh client join. After every match, once the lobby intro ends, the
    "TEST BUNDLE" card pops with a SOON price that can't be bought (see 1.1).
  - The card blocks hotkeys like K while it is open (wip-place-codebase memory).
  - The internal name "TEST BUNDLE" is shown to the public.
- **Why Studio hides it:** the Studio trip keeps the same lobby client, so the card pops only once per playtest.
- **Reproduce in Studio:** after a trip, set `joinPending` back to true (DevBridge / a client re-require). It pops
  again.
- **Fix sketch:**
  - skip the popup when `MatchReconnect.isTripBack(GetJoinData())` or the join data Kind is "Return", or limit it to
    once per session / day through a profile field or a client attribute;
  - skip it while the bundle's `ProductId == 0` on live servers;
  - rename the bundle.

---

## 2. Live-only: suspected

### 2.1 Lock handover on every teleport: never exercised in Studio (L)
- **What happens live:**
  - The lobby releases at PlayerRemoving (`DataService:270-275` → `PM.ReleaseAsync:928`).
  - The arriving server retries the lock every 1 s for 10 s, then every 5 s, and steals at 30 s
    (`PM:594-629`, `DataConfig:80-87`).
  - Saves refuse to write over a foreign session (`PM:851-863`), so the two servers never overwrite each other. Good.
- **The risk:**
  - The match server starts with bots after `RosterWait = 20` s (`QueueConfig:397`), and only counts a player once
    their profile has loaded (`MatchPlaceReceiver:13-14`). That is shorter than `LockWaitMax = 30`.
  - A lobby whose leave save is slow can therefore leave a player out of the roster at the start. The leave save can
    be slow because critical saves wait up to `CriticalBudgetWait 10` s, then 5 retries with backoff 1+2+4+8 s.
- **Studio:** the trip keeps one server and one profile, so no release / acquire ever happens.
- **Also:** each hop counts as a login (`PM:670` `Logins += 1`; nothing reads it today).

### 2.2 DataStore request cost per lobby ↔ match hop (L, fine at today's scale)

| Step | DataStore requests | Where |
|---|---|---|
| Arrive: acquire the lock | 1 UpdateAsync, +1 per retry while the old server still holds the lock (≈1-3 typical, up to ~14) | `PM._tryAcquire:380-439` |
| Arrive: claim the gift inbox | 1 GetAsync (`GiftInbox_<id>`; +1 UpdateAsync only when gifts are waiting) | `Store.OnProfileLoadedAsync:1617-1623` |
| While there: autosave | 1 UpdateAsync / 60 s | `DataConfig:74` |
| Leave: release | 1 UpdateAsync | `PM.ReleaseAsync:946` |

- **Budget:** each server gets 60 + 10·players requests per minute, so a hop costs about 3-5 requests.
- **Not verified:** whether the 1 s retries on the same key are throttled by Roblox's per-key limits. A queued or
  throttled UpdateAsync would only slow the load.

### 2.3 `Global_ItemExists`: one key written by every server (L at today's scale)
- **How it is written:**
  - UpdateAsync of `Global_ItemExists` in the profile store (`DataConfig:116-135`).
  - Deltas are flushed at most every 60 s, only when copies are pending (`ItemExists.Step:649-664`).
  - A serial reservation writes at once.
  - Each server writes once more at BindToClose when it has deltas or pooled serials (`ItemExists:671-700`).
  - Every active server re-reads the key every 120 s.
- **Today:**
  - 57 catalog keys, so the record is about 2 KB.
  - Match servers rarely create copies: only level-up unlocks do.
- **At scale:** many servers mean many UpdateAsync conflicts and retries on one key. A failed reservation only delays
  a serial (`ReserveTimeout 8`), so nothing is lost. Watch the DataStore dashboards after launch.

---

## 3. Broken everywhere

- **Gems have nothing to spend on.**
  - No code spends gems: `Gems.add` with a negative amount appears only in specs, and `DataService:AddGems:432` has
    no caller.
  - Gems are only granted: by pack receipts (`Store:1152`) and Missions claims (`MissionsCore:411`).
  - Once the packs get product ids, the Shop sells a currency that has no use yet. Fact only; it is the user's call.
- **Placeholder art on the Featured card and all deal cards** (shop-build memory D2 / D28: Chronos and the Sandino
  Beanie). This is the same in Studio, and it is an IP issue before release.

---

## 4. Needs the user

1. **Developer Products** (Creator Dashboard > universe 10768615314 > Monetization), then paste the ids:
   - TestBundle buy + gift → `BundleCatalog:60-61`;
   - Gems500 / 1200 / 3000 → `ShopCatalog:135-139`;
   - one per deal skin → `ShopCatalog:140-142` (48 skins; the ladder is R$ 149 / 199 / 279 / 349 / 449 by rarity).

   Then make one real purchase on a live server from an alt. That is the only way to test ProcessReceipt for real.
2. **Rename "TEST BUNDLE"** and replace the placeholder art before release.
3. **Publish with "Migrate to Latest Update"** (or shut down all servers) every time while 1.2 stands.
4. **Paid random items:**
   - Today no crate can be bought with Robux, gems or coins. Crates come only from:
     - the Missions track tiers 12 (StreetPaint) and 19 (KoiCrate) (`MissionsConfig:71, 78`);
     - the admin `crate` command.
   - The odds are shown: Inventory YOUR ODDS (`InventoryModel:518` `CrateConfig.oddsOf`).
   - Nothing calls PolicyService (`ShopCatalog:45` says it is not needed for the Shop).
   - If crates or keys ever sell for Robux or Robux-bought gems: add `PolicyService:GetPolicyInfoForPlayerAsync`
     `ArePaidRandomItemsRestricted` and keep the odds on the buy screen.
   - Live odds:

     | Crate | Common | Uncommon | Rare | Epic | Legendary |
     |---|---|---|---|---|---|
     | StreetPaint | 52 | 27 | 13 | 6 | 2 |
     | NeonArcade | 45 | 28 | 15 | 8 | 4 |
     | CosmicVault | 35 | 30 | 18 | 11 | 6 |
     | Koi | 35 | 30 | 18 | 11 | 6 |
5. **The TestBundle sale window ends 2027-01-16 00:00 UTC** (`BundleCatalog:63`). After that the Featured card loses
   its "ENDS IN" and the bundle goes off sale.

---

## 5. Checked and fine

- **The ProcessReceipt handler:**
  - It is bound exactly once (`StoreService:216-218`); the only `.ProcessReceipt =` in the place.
  - It returns NotProcessedYet:
    - before Start and after Stop (`StoreService:281-287`);
    - when the buyer is not on this server or their profile has not loaded within `ReceiptLoadWait = 15` s
      (`Store._waitForProfile:743-758`, `StoreConfig:40`);
    - for read-only or temporary profiles (`Store:911-914`);
    - for unknown products (`Store:950`).
  - It is idempotent:
    - the PurchaseId is checked and recorded inside the same profile update as the grant (`Store:787-806`);
    - PurchaseGranted is returned only after SaveAsync succeeds (`Store:816-820`);
    - a replay settles without granting again (`Store:761-780`);
    - the newest 200 receipt ids are kept (`PS:262`).
  - A receipt that arrives on a match server after a teleport is handled the same way, because every service and
    DataService run there too.
- **Studio-only purchase paths are all gated:**
  - test purchases (`StoreService:197-199`);
  - `StoreService:DevCommand` / `MissionsService:DevCommand` error outside Studio (`StoreService:312`,
    `MissionsService:397`);
  - the server DevBridge is only created in Studio (`Bootstrap:84`) and is a BindableFunction clients can't reach;
  - debug commands are open to everyone only in Studio (`DebugCommands:93-96`);
  - admins are `{2353469988, 68666864}` (`AdminConfig:34-37`);
  - the mock DataStore, MemoryStore and teleports are Studio only (`DataService:143`, `TeleportAdapter:12`,
    `UseMocksInStudio = true`);
  - Ranked DataStores are off (`RankedConfig:173`).
- **DataStores:**
  - Live uses `InkwaveProfiles`, Studio `InkwaveProfiles_Studio` (`DataConfig:64-65`, `DataService:142-154`); live
    never falls back to the mock.
  - Keys per player: `Player_<id>` (+ `GiftInbox_<id>` only when gifted), plus the one global key.
  - Schema v12; migrations v0→v12, with a backup copy kept in the record on a migration (`PM:869-871`).
- **Profile size:**
  - A new profile is 2.1 KB.
  - The worst case of the capped lists is about 46 KB: 200 items, 200 receipts, 50 crate log entries; RecentMatches
    max 10; MaxSeen 256. Even with the migration backup it stays far under 4 MB.
  - 57 catalog keys against `MaxInventoryItems = 200`.
- **Time-based resets use the server clock, in UTC:**
  - Weekly quests: Monday 00:00 UTC (`QuestWeek:5`).
  - Missions: UTC day, `DayOffsetHours = 0` (`MissionsConfig:31`). RESET sends the view's server-stamped Day.
  - Shop deals: UTC day from the server, which re-sends catalogs at rollover (`StoreService:252-268`).
  - Boosts: server `os.time()` until-times (`ConsumableConfig:20-21`).
  - Crate times: server-side.
  - Every live client countdown uses `GetServerTimeNow()`, with `os.time()` only as a pcall fallback:
    `ShopController:226-228`, `PassController:278-280`, `InventoryController:214-216`, `MissionsController:81`,
    `QuestController:79`.
  - `os.date` is used only in a spec.
  - The `os.time()` bases in InventoryScreenV1 / V2 / Min belong to rollback looks, not the live Final.
- **Rewards on live match servers:**
  - ProgressionService listens to MatchEnded on whichever server runs the match (`ProgressionService:141-145`) and
    writes through `DataService:Update` + `RequestSave` (`:120-125`).
  - The match source is "Queue" unless the settings say Custom or Test (`MatchMachine:846-850`).
  - NoRewards, Custom, Test and admin-power rounds pay nothing (`ProgressionService:181-190`, `RewardPolicy:26`).
  - Reward idempotency keys on a GUID MatchId (`MatchService.Environment:217-219`), so fresh reserved servers can't
    collide.
  - The profile moves with the player (2.1), and the match server saves before the trip back at Resetting + 1 s.
  - Boosts are read from the profile on the match server.
- **Crates:**
  - Rolls happen server-side from `oddsOf` (`CrateRoll:47`).
  - Opening is lobby-plate only.
  - No paid random item is live.
- **Already reported on 10-12, not repeated:** the bundle ids (now a wider set, see 1.1) and Max Players 60
  (`Players.MaxPlayers` is still 60).
- **Fixed since 10-12:** Profile "N min ago" now uses the server clock (`MenuTypes:34`).

---

## Could NOT verify
- Which build is published live, and whether it already has Gems / Missions / matchmaking. This decides whether 1.2
  hits at the next publish. Needs Creator Hub.
- Any real GetProductInfo or ProcessReceipt call: no non-zero ids exist.
- Live DataStore throttling or errors (per-key limits on the lock retries and on `Global_ItemExists`). Needs Creator
  Hub > DataStores observability.
- Whether Roblox matchmaking ever places a `TeleportAsync(placeId)` return on an older-version server. OpenMatches and
  reconnect paths into old reserved servers exist regardless.
