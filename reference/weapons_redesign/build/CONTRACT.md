# Weapons screen build: contract (2026-10-13)

Plan: `reference/weapons_redesign/PLAN.md` (user: "go with all the recommendations, implement, make it live"; the frame
itself is temporary, the data/server parts are not). Lead = the main session (client: WeaponsScreen template,
binder, LobbyController wiring, UIKit/Lobby specs). Helper S = server stream (this file's §2).

## 1. Shared (lead, LIVE already)
`ReplicatedStorage.Shared.Config.PassiveConfig` (checksum 769664528; local copy `code/new/PassiveConfig.lua`):
- `Unlocks = {10, 50, 150}`, `Slots = 2`, `EffectsEnabled = false`, `MaxSeen = 256`, `MaxSeenPerRequest = 32`,
- `Weapons[ItemId] = { {Id, Name, Text, Detail, Icon, Mods}, x3 }` for the 7 arsenal items,
- `get(itemId)`, `find(itemId, passiveId) -> (passive?, tier?)`, `unlockedCount(kills)`,
  `isUnlocked(itemId, passiveId, kills)`, `seenKey(kind, id)` ("Skin:<SkinId>", "Passive:<ItemId>.<PassiveId>").

## 2. Server stream (helper S owns these scripts)
### 2.1 Profile v9 (`DataService.Migrations`, `DataService.ProfileSchema`)
- `Migrations.CurrentVersion = 9`. New `Steps[8] = v8ToV9` (pure, additive, never reads tunable config except
  nothing; it may read the profile's own Inventory.Items):
  - `Passives = {}` when missing;
  - `Seen = {}` when missing, then add `"Skin:<SkinId>"` for every skin copy in `Inventory.Items` (entries with a
    SkinId that is not "Default"), unique, in item order, so existing skins don't all show NEW.
- Fields:
  - `Passives: { [ItemId]: { PassiveId } }`. reconcile keeps only PassiveConfig items, only ids of that item, no
    duplicates, at most `PassiveConfig.Slots` per item, drops empty lists. (Unlock state is NOT checked in reconcile;
    kills only grow.) validate: table of string -> array of <= Slots short strings.
  - `Seen: { string }`: an array of unique short strings (<= 64 chars), at most `PassiveConfig.MaxSeen`
    (reconcile keeps the newest = the last ones). validate accordingly.
  - KNOWN_FIELDS, `ProfileSchema.new` defaults (`Passives = {}`, `Seen = {}`), reconcile, validate, the stored type.
- View (`ProfileSchema.toView`): `Passives` (a deep copy) and `Seen` (a copy) at the top level of the view.
  `Types/Player.ProfileView` gets both fields (optional).
- `AdminService.Commands.resetdata` keeps working (it copies fields from `ProfileSchema.new`): check it.

### 2.2 Requests (`Networking.Remotes`, `Networking.RequestSchemas`, `InventoryService`)
- `RequestSetPassives { ItemId: string, Passives: { string } }` (c2s, owner InventoryService, rate like
  RequestSaveLoadout: burst 4, 1/s). Server checks, in order: `NotLoaded`, `Malformed`, `UnknownItem` (not a
  PassiveConfig item), `NotOwned` (Arsenal ownership of the gun), `UnknownPassive` (id not of that item),
  `Duplicate`, `TooMany` (> Slots), `Locked` (not `isUnlocked` with the profile's `WeaponKills[ItemId]`). An empty
  list is valid (takes all off). Saves `Passives[ItemId]` (nil for empty), then Notify
  `{ Kind = "PassiveResult", Data = { ItemId, Ok, Reason? } }` and the usual PlayerDataSync. Refusals with
  `UnknownItem` / `UnknownPassive` report to SecurityService like purchase's NotForSale (Low).
- `RequestMarkSeen { Keys: { string } }` (c2s, owner InventoryService, burst 4, 1/s). At most
  `MaxSeenPerRequest` keys; each must be `"Skin:<id>"` with a catalog skin id (ItemCatalog.Skins) or
  `"Passive:<ItemId>.<PassiveId>"` with a PassiveConfig passive; unknown keys are dropped silently (no error);
  appends the new ones (unique) to `Seen`, trims to MaxSeen (drop oldest), saves, PlayerDataSync. No Notify.
- RequestSchemas validators for both (the Contracts spec pins the validator count: 8 -> 10), RemoteFuzz TEMPLATES
  entries, `UIKit/Contracts.spec` table entries (Owner InventoryService, Payload names you choose in Remotes like
  "SetPassivesRequest" / "MarkSeenRequest"). Names contain no NoClientDamage result words.
- Public server API (for the lead's specs / DevBridge): `InventoryService:SetPassives(player, itemId, list)` ->
  (ok, reason?) and `:MarkSeen(player, keys)` -> number added.

### 2.3 Special kills (decision D11)
- `MatchService.MatchMachine` `killWeaponOf`: `SourceKind == "Special"` -> `event.SpecialId`.
- `ProgressionService.Rewards.sanitizeWeaponKills`: also accept `item.Kind == "Special"` ids.
- `ProfileSchema` reconcile/validate of WeaponKills must keep special ids (check they are not filtered).

### 2.4 Specs (helper S)
- Update: Data/Migrations (chain ends at v9, new describe "v8 -> v9 (weapons screen)"), Data/ProfileSchema (v9
  defaults, reject cases, view fields), new fixture `Data.Fixtures.ProfileV9`, Data/RecentMatches (v1 chain pins),
  Data/Integration/DataFlow if it pins the version, UIKit/Contracts (validators 10 + both requests' accepts/rejects),
  Security RemoteFuzz, Data/WeaponKills (a special kill counts), Data/ItemCatalog only if needed.
- New: `Data/Passives.spec` (SetPassives order of refusals, unlock by kills, Slots, empty list, MarkSeen filtering
  and trim). Run filters `Data`, `UIKit/Contracts`, `Security`, `Match` only.

## 3. Lead (client; helper S never edits these)
LobbyController (+LobbyFlow, InputRouting, LateScreens, ProfileAdapter, Screens/*, WeaponPreview, SpinMath),
UiScreens.ScreenPolicy, Shared.Types.Keys, StarterGui.UI templates, UIKit/UiScreens / OpenWipe / UiScale /
UiTemplatesLive specs, Lobby/* specs. The client reads `view.Passives`, `view.Seen`, sends the two requests, and
handles Notify `PassiveResult`.

## 4. Peers
Another session ("Guns & Ability equipping frame") only plans; it agreed not to edit any of these files.
