# Shop build — shop-controller CHANGES (2026-11-04)

Session "Shop build: ShopController" (shop-controller). Contract: `../CONTRACT.md` §4.6, §5, §6 (PLAN.md §4, §5 M4–M8, §6,
D1, D7–D11, D14, D18). The user's ask (2026-11-04): "Look at the entire plan and implement it into Studio … Make sure all
the features that are from the plan are working with Studio." Studio: "WIP (placeId: 116196356143708)", studio id
`b278d768-3c21-4f96-8fee-002646e87c81` since the 22:17 UTC app restart. No HTTP (Studio 0.746): new scripts were created
with `multi_edit` (a boot-safe stub first), their sources set with inline long-bracket `execute_luau` +
`ScriptEditorService:UpdateSourceAsync` after a `loadstring` compile check, small changes with exact-string `multi_edit`;
every checksum below was computed in Studio (`h = (h * 31 + byte) % 2^32`) and matches the local copy in `code/`.

## Pushed (my own scripts)

| Script | Bytes | Checksum | Local copy |
|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController` | 50303 | 4187293205 | `code/ShopController.lua` |
| `…Controllers.ShopController.ShopView` | 31274 | 4068051857 | `code/ShopView.lua` |
| `ServerStorage.Tests.Shop.ShopController.spec` | 42405 | 268473351 | `code/ShopController.spec.lua` |

Order of the pushes (so a playtest boot could never require a half-pushed controller — the client Loader requires every
child of Controllers and aborts the whole boot on an error): ShopController as a 6-line valid stub → ShopView (stub, then
its source) → ShopController's full source. Intermediate versions (fixed after the first spec run): ShopController 48661 /
2149433786 → 48689 / 330017307 (rebuild uses the frame's clock) → 48814 / 1054232118 (the real `IsLive` is false in Edit
mode, so HudPolished's specs don't pull LobbyController in through the "+") → 50303 / 4187293205 (D18 persisted, below);
ShopView 29499 / 1100805875 → 29566 / 459043298 (a Packs map keyed by PackOrder without Id fields keeps its keys) → 31274 /
4068051857 (D18's Seen keys); spec 38160 / 1772654594 → 42405 / 268473351 (D18 cases; edits in
`proposals/spec_d18_edits.json`, checked to rebuild the old copy in reverse).

## What it does (header of ShopController has the full contract)

- **Loader unit** `ShopController` (Dependencies UiScreens; nothing yields in require / Init / Start). Init listens to Net
  "Notify" (StoreCatalog / StoreResult) and "PlayerDataSync" (re-reads `LobbyController:GetData()` the next frame) and
  `MarketplaceService.PromptProductPurchaseFinished`; Start follows `UiScreens.Shown / Hidden("WeaponShopScreen")`, steps
  on **Heartbeat** (timers and timeouts keep going when Studio doesn't draw) and installs the Studio DevBridge. Every live
  entry point is guarded (one bad call warns once; `Inspect().LastError`).
- **ShopView** (pure): the CONTRACT §5.2 view from ShopCatalog (shop-systems, 19449 / 1132528643; read lazily, so the
  controller boots without it: `ShopView.Fallback` = today's bundle, three SOON deals, the plan's packs), BundleCatalog,
  the StoreCatalog (Bundles / Deals / Packs entries, `StudioTest`, `Day`) and the profile (Coins, Gems, owned skins).
  Price states Owned (✓ OWNED, D9) > Soon (no store / not on sale / product id 0 live, D10) > Wait (this key's prompt) > Buy
  ("R$ 799": the store's PriceRobux, else ListPrice). Studio + `ShopCatalog.StudioTestPurchases` + product id 0 (and the
  server's StoreCatalog `StudioTest` not false): Buy with the ListPrice text, `Test = true`. The Featured's
  `REFRESH IN` / `ENDS IN` are ShopCatalog's `refreshText` / `endsText` (its padded `shortTime`: "72D 01H", "5H 12M",
  "1M" in the last minute).
- **Bind** (ShopFinal.new's last step): returns `{ OnBuy(key), OnInspect(key), OnPlus(which), OnBack() -> boolean }`,
  calls `binder:SetActions(actions)` when it has one, then `SetShop(view)` + `SetCounters(coins, gems)` at once. SetShop is
  sent again only when something it draws changes (a signature: timers change once a minute / hour); the counters when they
  change. The controller never steps the binder (LobbyController does).
- **Buy** (`:Buy(key)`, keys Featured / Deal1–3 / Pack1–3): SOON → `Purchase(key, "Soon", { Text })`; owned → a notice;
  another purchase open → `Failed { Reason = "Busy" }`; under 1 s after the last request (STORE_SPACING) → `Failed Busy
  "Please wait a moment"`; profile not loaded → `Failed NotLoaded`; else `Purchase(key, "Prompt", { Kind, Studio })` and
  `RequestStorePurchase` `{ Kind = "Buy", BundleId }` / `{ Kind = "Deal", DealId }` / `{ Kind = "Pack", PackId }`.
- **Studio stand-in prompt** (product id 0 + StudioTestPurchases): `ShopMotion.T.Select.PromptDelay` (0.12 s) after the
  press, a code-built non-Archivable ScreenGui `PlayerGui.ShopTestPrompt` (DisplayOrder 95): "Studio test purchase", the
  item, "R$ 449 · nothing is charged", BUY / CANCEL (mouse, touch, gamepad A on the selected button; Enter = Buy,
  Backspace / gamepad B = Cancel through CAS priority 3200). BUY fires the normal request (the server's StoreSimulate path
  answers with `Simulated = true`); CANCEL never reaches the server. `:HandleBack()` / the binder's `OnBack()` cancel it
  (true = handled); the Shop hiding cancels it too.
- **Answers**: StoreResult (matched by PackId / DealId / BundleId; gifts never) → Granted / Cancelled / Failed (with the
  notice Text) / Soon (NoProduct). Granted items read ✓ OWNED at once (a local mark until a StoreCatalog covers them); a
  pack's gems (or a deal's "Refunded" gems) show on the counter at once — the server's `Balance` when it says — until the
  profile has them (10 s at most). Roblox's prompt closing unpurchased → Cancelled at once; purchased → the grant is
  awaited 30 s more (then "still being processed"); no answer within `T.Buy.PromptTimeout` (60 s) → Cancelled Timeout.
- **Timers / flip**: the view is rebuilt every second; a new UTC day = a new `Day` + the day's deals (the binder plays M7
  while shown).
- **D18 badge** (persisted, the lead's call 2026-11-04): today's deals not seen at the last visit, buyable and not owned;
  the Shop in view is a visit. The last visit = the newest `Shop:<UTC day>` key in `LobbyData.Seen` (the profile view's
  `Seen`, a set on the client), else this session's own visit, whichever is newer; a visit today (or a later day) = 0;
  otherwise the deals that were at that visit (`ShopCatalog.dealsFor(lastDay)`) don't count again. The first view of the
  Shop each day fires `RequestMarkSeen { Keys = { "Shop:<day>" } }` once per session — not when the profile already has
  it, not before the profile is loaded, never under a DevBridge FakeDay; switch `ShopController.PersistVisit` (false =
  session only). The server half (shop-systems: `Shop:<day>` in `InventoryService.Passives.isSeenKey`, keeping one Shop
  key) is theirs; until it lands the key is ignored by the server and the session fallback counts. SOON deals don't count,
  so with product ids 0 on a live server the badge is 0 (as Lobby Minimal D9). `.BadgeChanged(count)` → the lead's
  `LobbyController.WireShopBadge`.
- **`:Open()`** = `LobbyController:OpenScreen("Shop")` (true when open or opening). **`:OpenAtPacks()`** (D11): false when
  the live Shop isn't the Final design (`LobbyController.shopFinal()`; Edit mode: false); else opens the Shop and calls
  `binder:PointAtPacks()` 0.7 s after it comes into view (the open wipe's reveal), at once when it is already up. The
  Inventory build calls both (colon, no arguments).
- **Inspect** (D8, `:InspectItem(key)`): `LobbyController:OpenShowroom({ BundleId })` for the Featured / a bundle deal,
  `{ ItemId, SkinId, Name }` (a `Showroom.tryOutBundle` try-out) for a skin deal; packs have nothing to inspect. The lead
  pushed `OpenShowroom` (my proposal, all 3 edits) on 2026-11-04: LobbyController 125198 / 3798944650 (125529 /
  2782974317 in Studio at 23:05 UTC after a later lead edit). Without it, Inspect would say "Inspect opens soon".
- **DevBridge** (Studio, running client: `PlayerScripts.Client.Controllers.ShopController.DevBridge`): `State`, `Open`,
  `OpenAtPacks`, `Press { Path }` (under the Shop's gui), `Buy { Key }`, `FakeResult { Key, Ok, Reason? }` (opens the key's
  purchase first when none is open), `FakeDay { Offset (days) | Seconds | BeforeReset (s left) }`, `Device { Name }`
  (binder SetDevice + Refit), `Prompt { Choice = "Buy" | "Cancel" }` (the stand-in), `Inspect { Key }`, `Reset`.

## Spec

`ServerStorage.Tests.Shop.ShopController.spec` (Edit mode, a stand-in env / binder, nothing sent):
`Filter = "Shop/ShopController"` → **25 passed, 0 failed, 0 skipped**, last run 2026-11-04 ~23:06 UTC on the pushed
versions above (19.5 s that time, a busy shared Studio; 3 s alone). D18 cases: the Seen keys (newest Shop key, lists and
sets, malformed keys), the last visit (profile vs session), MarkSeen once a day / not when the profile has it / a new day
while shown / not before the profile loads / the switch off. Covers: formats and short times, the §5.2 view (fake catalog + the place's real ShopCatalog), every
price state, the fallback and both catalog shapes, StoreResult reading / matching, the badge rule; the controller's Bind,
every buy path, Studio stand-in (cancel / Back / buy / hidden), results + Roblox's prompt + timeout + processing + send
failure, Refunded + Balance, the server's StudioTest switch, timers, the flip, the badge across visits and days,
OpenAtPacks, Open, Inspect, Inspect().

## Shared scripts

### HudPolished "+" (D11) — PUSHED 2026-11-04 22:58 UTC under `.push_lock`
`…LobbyController.Screens.LobbyScreen.HudPolished` before: 99498 / 3125597986 (= `../lead/pull`, re-checked in Studio
right before; copy `before/HudPolished.lua`). Two exact-string edits (`proposals/hudpolished_plus.json`): a module function
`HudPolished.openShopAtPacks()` (lazy pcall-require of `Controllers.ShopController`, then `:OpenAtPacks()`; no new
top-level locals) after `HudPolished.PlusColors`, and the coins / gems "+" handler calls it first, else today's shake +
"Soon!". **After: 100461 / 2034047828** in Studio (= `code/HudPolished.lua`), compiles. `Filter = "Lobby/LobbyHudPolished"`
→ 25 passed, 0 failed, 0 skipped after the edit (Edit mode: the Shop isn't live there, so "+" still says Soon!).

### Showroom — NOT edited (on purpose)
The bundle room's leave → bundle card is `LobbyController.closeRoom`
(`if backToCard and not tryOut and cardBundle ~= nil and cardAllowed() then openCard(cardBundle) end`); `Showroom.lua` only
runs the TV-off with the caller's callbacks, and `openRoom` is a LobbyController local the controller can't reach. So the
"return to the Shop" is a LobbyController change (the lead's). wf-range ("FinalWeapons: the Test Range", owner of the
try-out path) was told, and asked to keep "back to the screen the lobby flow shows" in the try-out leave path.

### LobbyController — proposal sent to the lead (not applied by me)
`proposals/lobbycontroller_showroom.json` (3 exact-string edits; `make_showroom_edits.py` checks each matches once):
a public `LobbyController:OpenShowroom({ BundleId } | { ItemId, SkinId?, Name? })` (bundle room via `BundleCatalog.get`,
or `Showroom.tryOutBundle`; sets the module field `RoomFromShop`, no new top-level locals) and `closeRoom` treating a
Shop-opened room like a try-out (back to the shown screen with the gamepad default, never the bundle card). Checked against
the lead's `code/LobbyController.lua` 123430 / 1167237476 → 125198 / 3798944650 (`proposals/LobbyController.after_showroom.lua`).

## D18 persistence: what RequestMarkSeen could and couldn't do (before the lead's 2026-11-04 call)

`RequestMarkSeen { Keys }` (InventoryService) keeps only keys that pass `InventoryService.Passives.isSeenKey`:
`Skin:<an ItemCatalog skin id>` and `Passive:<item>.<passive>`; anything else is dropped silently, and Seen keeps the newest
256 keys. A visit day can't be stored, and using `Skin:` keys for deals would clear the Weapons screen's NEW badges and
couldn't tell a repeat deal. The lead chose (2026-11-04) a `Shop:<day>` key in `Passives.isSeenKey` that replaces any
older `Shop:*` key (server half: shop-systems) and the client half above. Checked first: the server's owner view copies
`Seen` (ProfileSchema, `Seen = if type(data.Seen) == "table" then table.clone(data.Seen) else {}`), its reconcile keeps
unique short keys without a prefix rule, and the client reads it into `LobbyData.Seen` (ProfileAdapter `readSeen`, a
set; LobbyController merges the Weapons screen's local keys into the same set).

## Owed / for the lead

- Live check of Inspect (OpenShowroom is in): Featured → bundle room → BACK → the Shop, no bundle card; a deal → try-out /
  Test Range → back to the Shop.
- D18's server half is LIVE (shop-systems, 2026-11-04: `InventoryService.Passives` accepts canonical `"Shop:<UTC day>"`,
  keeps only the newest Shop key, reconcile keeps it). Live check owed: open the Shop → `LobbyData.Seen` gets
  `Shop:<today>`, a rejoin keeps the SHOP badge at 0 the same day.
- shop-systems' final store shapes (their `../systems/CHANGES.md`) checked against the controller 2026-11-04: requests,
  StoreResult (`Kind` / `Action` / `PackId` | `DealId` | `BundleId`, `Gems`, `Balance`, `Refunded`, `Simulated`, the
  refusal reasons, Cancelled), StoreCatalog (`Packs`, today's `Deals`, `Day`, `StudioTest`, re-sent at the UTC day turn)
  and `LobbyData.Gems` all match what ShopController / ShopView read; no change needed.
- shop-screen's ShopFinal must call `ShopController:Bind(self)` as its last step and route its BACK / HandleBack through
  `actions.OnBack()` first (sent to shop-screen with the full handshake).
- Live checks (playtest, the lead's): the stand-in prompt on PC / touch / gamepad, a Studio test purchase of a deal and a
  pack end to end (StoreSimulate grant → ✓ OWNED / gems fly → counter), the "+" from the lobby HUD → the Shop at CURRENCY
  PACKS, the SHOP badge, the flip via `FakeDay { BeforeReset = 5 }`.
- Rollback: delete `Controllers.ShopController` (nothing else requires it eagerly: LobbyController.WireShopBadge,
  HudPolished and the Inventory build look it up lazily) and revert the HudPolished edits (`before/HudPolished.lua` or the
  inverse of `proposals/hudpolished_plus.json`).
