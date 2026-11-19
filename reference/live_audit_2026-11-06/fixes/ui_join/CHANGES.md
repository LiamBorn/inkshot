# UI / join fixes from the 2026-11-06 live audit (ui_join helper)

Four fixes from `../../FINDINGS.md`: #3 (the TEST BUNDLE card after every match), #4 (the parked UI copies downloaded
on every join), and two items from "Broken everywhere" (the map vote's picture preload, and UiPreload's unnamed
"(2 failed)"). Audits: `money_data_progression.md` §1.3, `client_runtime_anticheat.md` C1 / C2,
`assets_permissions.md` S3 / B2.

Every script was edited with `multi_edit` exact strings, with a checksum check ((h*31+byte) mod 2^32) before and
after. The specs have dots in their names, so they went through `ScriptEditorService:UpdateSourceAsync`, guarded by
the before checksum and the expected after checksum. Exact copies: `before/`, `after/`; the edits themselves:
`edits/*.json` (`tools/apply.py before/X.lua edits/X.json out.lua` rebuilds `after/X.lua` and prints its checksum);
the spec push snippets: `push/`.

## Checksums

| Script | Before | After |
|---|---|---|
| StarterPlayer…Controllers.LobbyController (bundle-pop lines only) | 196863323 | 1668762986 |
| …LobbyController.Screens.MonetizationPackScreen | 1055778688 | 2062626853 |
| ServerScriptService.Server.Services.UiTemplateService | 31331053 | 729042330 |
| …UIController.MatchHud.Screens.MapVotingScreenV2 | 2303555560 | 4244628179 |
| StarterPlayer…Client.UI.UiPreload | 3642113439 | 3969746389 |
| ServerStorage.Tests.Lobby.BundleCard.spec | 4188295876 | 3336372450 |
| ServerStorage.Tests.UIKit.Contracts.spec | 3339461220 | 1698736713 |
| ServerStorage.Tests.UIKit.Integration.UiTemplatesLive.spec | 1754199204 | 1624343359 |
| ServerStorage.Tests.UIKit.UiPreload.spec | 1868012134 | 4261511145 |
| ServerStorage.Tests.Hud.MapVotingScreenV2.spec | 3694994123 | 2754128304 |

## Specs (Edit, filtered, 2026-11-07 ~03:06Z): all green
- Lobby/BundleCard: 11 / 0 / 0. Two new tests: the trip-back and product rules, and every popReason;
  `isTripBack` agrees with `MatchReconnect.isTripBack`; LobbyController's popupContext wiring is pinned by source.
- UIKit/Contracts: 12 / 0 / 0. Two new tests:
  - detached folders: Drafts parked + stale replaced + scripts stripped + old 2-arg call unchanged + bad arg throws;
  - Edit: no UITemplateDrafts.
- UIKit/UiPreload: 8 / 0 / 0. Two new tests: FailedIds and the per-drain line ("loaded on retry", holder path,
  later headshot only); the FailedKeep cap with "+N more", and a whole failed batch.
- Hud/MapVotingScreenV2: 21 / 0 / 0. New "picture preload" test: holders deduped, unparented, non-Archivable; the
  real MapPictures count.
- UIKit/Integration: 0 / 0 / 1 skipped. Live-only: UiTemplatesLive.spec has a new Drafts check for a playtest
  server.
- Regression filters: Lobby/LateScreens 13 / 0 / 0, UIKit/UiScreens 16 / 0 / 0.
- A peer's playtest (02:59:36–03:04:10Z) already booted the new code:
  - server `[UiTemplateService] moved StarterGui.UI to ReplicatedStorage.UITemplates (25 screens, 78 scripts removed; 15354 parked instance(s) kept in ServerStorage.UITemplateDrafts)`;
  - client `lobby ready`, `bound 25 designer screen(s)`, `preloaded 584 UI asset(s) … (0 failed)`;
  - no errors.

## 1. TEST BUNDLE card after every match (#3)

**Cause.** `LobbyController` `joinPending = true` lives in client memory. Live, every match server → lobby trip is a
new client session, so the "once per join" card popped after every match. It showed an unbuyable SOON price (the
product ids are 0) and blocked hotkeys. Studio's trip keeps the lobby client, which hid this.

**Change.**
- MonetizationPackScreen:
  - `PopContext` gained `TripBack?` and `Buyable?` (nil keeps the old rule).
  - `popReason(ctx)` names the rule: Show / Done / TripBack / Away / Unknown / NoBundle / Unbuyable.
    `popDecision` maps it to Show / Skip / Wait.
  - **TripBack** skips the card for the session at once.
  - **Buyable == false** skips it when it would show.
  - Pure helpers:
    - `isTripBack(teleportData)`: Kind "Return", the same field the server's `MatchReconnect.isTripBack` reads.
    - `productReady(bundle, studio)`: ProductId > 0, or Studio.
  - Client readers:
    - `tripBack()`: `TeleportService:GetLocalPlayerTeleportData()`, read once and cached.
    - `buyable(bundle)`: Studio keeps popping an unmade product, since its test purchases work there.
  - Studio-only stand-ins for a playtest check, as LocalPlayer attributes:
    - `BundlePopArrival = "Return"`;
    - `BundlePopLiveRules = true`.
- LobbyController (bundle-pop lines only; **no new top-level local**, it stays at 199/200):
  - `popupContext` passes `TripBack = MonetizationPackScreen.tripBack()` and `Buyable = MonetizationPackScreen.buyable(bundle)`.
  - A Skip logs `[LobbyController] join bundle card skipped (<reason>)`.
  - DevBridge State `Showroom.PopRules = { TripBack, Buyable }`.
- **Live today:** every product id is 0, so the card never pops on its own live until the products exist. The shop's
  NORMAL CHEST / SKINS and the lobby chest button still open it. This is what the lead asked for.

## 2. Parked UI copies downloaded on every join (#4)

**Cause.** `UiTemplateService.Relocate` moved all of `StarterGui.UI`, Drafts included (15,407 instances, 68 % of the
UI), to ReplicatedStorage.

**Change.** `Relocate(sourceParent, destinationParent, draftsParent?)`. With `draftsParent`, `UI.Drafts` goes to
`draftsParent.UITemplateDrafts` instead (an older one is replaced; its scripts are stripped first, as before).
- `Init` passes ServerStorage, so the Drafts land in `ServerStorage.UITemplateDrafts`.
- The report gained `Drafts` / `DraftsMoved`.
- The boot line now reads `... (25 screens, 78 scripts removed; 15354 parked instance(s) kept in ServerStorage.UITemplateDrafts)`.
  This was seen in a peer's playtest at 02:59:40Z.

**Runtime readers of Drafts, checked by a grep of every client, shared and server script.** Only comments and four
Studio-only paths match:
- InventoryController / PassController / GamemodesController DevBridge "Mount" `findTemplate`: these fall back to the
  live screen by name, and those screens are live.
- `ShopFinal.StandIn.template()`: nothing requires it at run time.

**Edit mode.** Untouched: Relocate runs only at server boot. Edit-mode specs, swap.lua and rollback.lua still read
`StarterGui.UI.Drafts`.

**Side effect.** A Drafts-reading Hud / Lobby spec run *inside a playtest server* (through `ScreenCloner.FindTemplates`
→ UITemplates) no longer finds Drafts. Those specs are Edit-mode specs.

## 3. MapVotingScreenV2 picture preload (B2)

`MapVotingScreenV2.pictureHolders(pictures)` returns one unparented, non-Archivable ImageLabel per distinct MapPictures
id. The bind preloads those holders, then destroys them, instead of 7 bare `rbxassetid://` strings, which always
reported Failure for images.
- Measured in Edit: holders 7/7 Success, strings 7/7 Failure.
- `Client.UI.UiPreload` follows the same rule.

## 4. UiPreload "(2 failed)" names its ids (S3)

Logging only; what loads and when is unchanged.
- `handle:Inspect().FailedIds` holds the distinct content ids behind Failed: the first `UiPreload.FailedKeep` (20), in
  order.
- Each time the queue drains with new failure reports, UiPreload logs one line:
  `[UiPreload] failed ids (N failure report(s) so far): <id> x<reports>[ loaded on retry][ @ <holder path>], …[, +K more id(s)]`.
  - It prints just before UiScreens' `preloaded … (N failed)` line.
  - Later drains, for example a bot headshot that fails, name only what is new.
- UiScreens' own line (UiScreens:354, not this helper's file) is unchanged. Optional: append `seen.FailedIds` there.
- New option: `Log` (for specs).

## Live-check recipe (lead's playtest)
1. **Drafts (#4)**
   - Server log at boot: `… 15354 parked instance(s) kept in ServerStorage.UITemplateDrafts`.
   - Client: `game.ReplicatedStorage.UITemplates:FindFirstChild("Drafts")` is nil, and
     `#game.ReplicatedStorage.UITemplates:GetDescendants()` is about 7.2k (it was 22.6k).
   - Server: `game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "UIKit/Integration" })` runs
     the new UiTemplatesLive check.
   - After publish: the live client log's "Join snapshot timer" should fall back from 18.9 s (11-07).
2. **Bundle card (#3)**
   - Studio, a fresh playtest: the card still pops once (the Studio rule).
   - Trip-back check, Client datamodel, within the first ~10 s (under the loading screen):
     `game.Players.LocalPlayer:SetAttribute("BundlePopArrival", "Return")`.
     - Expected: no card, the log line `[LobbyController] join bundle card skipped (TripBack)`, and
       `LobbyController.DevBridge:Invoke("State").Showroom.PopRules.TripBack == true`.
   - The same with `BundlePopLiveRules = true` gives `skipped (Unbuyable)`.
   - Live: no card on the first join (`skipped (Unbuyable)` while the product ids are 0), and none after a match
     (`skipped (TripBack)`). Hotkeys like K work right away.
3. **Map vote pictures (B2):** on the first vote of a fresh client, the cards show their map pictures at once (no
   blank-then-fill). Nothing is logged; the preload is in a pcall.
4. **UiPreload (S3):** whenever `[UiScreens] preloaded … (N failed)` has N > 0, the line just before it reads
   `[UiPreload] failed ids (N failure report(s) so far): <id> x2 … @ <holder>`. In play,
   `UiScreens` DevBridge "Preload" (or `UiScreens:InspectPreload()`) has `FailedIds`.

## Rollback
Put back the `before/` copies with their checksums (multi_edit for the scripts, UpdateSourceAsync for the specs).
`UiTemplateService` alone can be rolled back by passing no third argument in `Init`; Drafts then replicate as before.

---

# Round 2 (2026-11-07): the loading screen's Pictures gate (audit C2)

**Cause.**
- The V2 loading screen's `Pictures` stage (Timeout 6 s, counted from when the stage before it is done) finished only
  when UiPreload's whole first wave was done: every bound designer screen + WeaponModels, ~500–585 assets, 40 at a
  time, in tree order (alphabetical screens), with no priority.
- On a cold cache it timed out, e.g. Studio 03:00Z `V2 Night: … 10.93 Lobby, 18.01 Pictures timed out, 18.14 ready`,
  so the reveal waited ~7 s for pictures the player wasn't about to see.
- The lobby art itself competed with that queue.

**Change.** The gate now covers only what the reveal shows. The rest keeps warming after the reveal.

- **UiPreload (`Client.UI.UiPreload`):** a priority set.
  - `options.Priority` (roots) or `handle:Prioritize(roots)`: those roots' art goes to the head of the queue. New ids
    come first, then the holders of their ids that are already waiting.
  - Ids already tried count as settled. A later call replaces the set.
  - `Inspect().Priority = { Queued, Settled, Failed, Done, Seconds }`:
    - Settled = tried once, loaded or failed, so a 5 s retry never holds the gate;
    - Seconds = from the Prioritize call to Done.
  - Batches mark their ids as tried when they come back. Everything else is unchanged.
- **UiScreens:** `:PrioritizePreload(names, extra?)`.
  - Asked before the preload starts: kept, and passed as `Priority` when `build` starts the preload, once the screens
    are bound.
  - Asked after: applied at once (the Studio trip's later screens).
  - Unbound names are skipped (an empty set is done at once). Extra roots count only while they are still parented.
- **LoadingController:**
  - `attach` (every screen, including the trip's later ones) asks for `priorityScreens(Variant, ServerRole)`:
    - join / Return → `LobbyScreen`;
    - Variant "Match" or ServerRole "Match" → `GameplayHUDScreen + EquipScreen + InkSplatterScreen`;
    - plus the loading screen's own Gui (its art).
  - `picturesStep(info)` (pure): with a Priority set, only that set ends the stage. Without one (an older UiScreens),
    the old whole-wave rule applies.
  - Once the set is done it logs `[LoadingController] Pictures N in X s (<screens> + loading art, F failed); M more in the background`.
  - Inspect has `Pictures = { Names, Logged }`.
- **Unchanged:** the stage's 6 s Timeout (a safety cap), the 10 s minimum (V2 MinSeconds), the stage list, and
  ReplicatedFirst.LoadingScreen / V2 themselves.
- **Sizes in Edit (UiPreload.collect):**
  - LobbyScreen 28 ids, LoadingGuiV2 16;
  - GameplayHUDScreen 114, EquipScreen 11, InkSplatterScreen 9;
  - all 25 screens 496 ids + WeaponModels 21.

| Script | Before | After |
|---|---|---|
| StarterPlayer…Client.UI.UiPreload | 3969746389 | 4224855565 |
| StarterPlayer…Controllers.UiScreens | 1710517764 | 3569715094 |
| StarterPlayer…Controllers.LoadingController | 2512398985 | 1404320280 |
| ServerStorage.Tests.Loading.LoadingGate.spec | 3852873646 | 4261699512 |
| ServerStorage.Tests.UIKit.UiPreload.spec | 4261511145 | 1088412727 |

Copies: `round2/before`, `round2/after`, `round2/edits/*.json`, `round2/push/*.luau`. Scripts were pushed with
multi_edit and specs with guarded UpdateSourceAsync, all checksum-verified (Studio d80832c9).

**Specs (Edit, filtered, 2026-11-07 03:31Z): all green.**
- UIKit/UiPreload: 10 / 0 / 0. Two new tests:
  - Priority roots first, with their own Queued / Settled / Done / Seconds; a shared id counted.
  - Prioritize mid-run: a waiting holder jumps the queue, the batch in flight finishes first, tried ids settle, and
    re-asking or an empty set is Done at once.
- Loading/LoadingGate: 9 / 0 / 0. New "(2026-11-07) the Pictures gate" describe:
  - priorityScreens for join / Return / Match / ServerRole Match, all real Keys.UiScreens names;
  - picturesStep with and without a priority set;
  - the log line;
  - attach / build wiring by source;
  - `UiScreens.PrioritizePreload` exists.
- Loading (all 131) 131 / 0 / 0, UIKit/UiScreens 16 / 0 / 0, Lobby/LateScreens 13 / 0 / 0.

**Studio check (a fresh Play, read the client output):**
- `[UiScreens] bound 25 designer screen(s) …`.
- Then `[LoadingController] Pictures 44 in 0.x s (LobbyScreen + loading art, 0 failed); ~450 more in the background`:
  - 28 + 16 ids; fewer if they overlap;
  - "more" is whatever is still queued at that moment.
- The `[LoadingScreen] V2 <Dev>: …` line shows `Pictures` with no `timed out`. It can come before `Lobby`; ready is at
  the 10 s minimum.
- `[UiScreens] preloaded … (N failed)` still comes later, for the whole wave.
- Studio trip:
  - `Pictures ~150 in 0.0 s (GameplayHUDScreen + EquipScreen + InkSplatterScreen + loading art, …)` on the Match
    arrival;
  - `Pictures 44 in 0.0 s (LobbyScreen …)` on the Return (already warm).
- Client DevBridge: `UiScreens.DevBridge:Invoke("Preload").Priority` and `LoadingController:Inspect().Pictures`.
- **Live:** a first join's loading line should end `… Lobby, ~Lobby+1–2 s Pictures, … ready` instead of
  `Pictures timed out`.
