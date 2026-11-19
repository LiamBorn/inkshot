# LoadoutSelect: live code map (WIP place, read 2026-10-17)

Read-only map of what the Figma "LoadoutSelect" (Map pill, Weapons/Abilities heading, 3 slots, tile grid, rarity-coloured
names) would replace or plug into. Every line was checked in Studio (studio 9708c834…, place WIP). Studio went into a
playtest started by another session for part of the read; only script reads ran then, instance reads ran in Edit.

Path aliases:
- `EC` = StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController. `EM` / `ES` / `EMo` / `EV` / `EV2` = its
  children EquipModel / EquipSender / EquipMotion / EquipView / EquipViewV2.
- `CC` = …Client.Controllers. `LC` = CC.LobbyController. `UIC` = CC.UIController. `MH` = UIC.MatchHud.
  `GHN` = MH.Screens.GameplayHUDNew.
- `UI` = StarterPlayer.StarterPlayerScripts.Client.UI. `RS` = ReplicatedStorage.Shared.
- `SV` = ServerScriptService.Server.Services. `Inv` = SV.InventoryService.Inventory. `Ars` = SV.InventoryService.Arsenal.
- `T.` = ServerStorage.Tests.

## A. Equip stack (today's pre-match / respawn picker)

### A1. Modules
| Module | Role |
|---|---|
| `EC` (1172 lines) | controller: respawn watch, join open, lock, remotes, blur, input, DevBridge (`EC:931-973`) |
| `EM` | pure rules. `Keys = {Primary, Secondary, Utility, Special}`, `Labels = {PRIMARY, SECONDARY, UTILITY, ABILITY}`, `Random = "Random"`, `LoadoutCount = 4` (`EM:25-28`). v1 functions + v2 draft `d*` functions (`EM:275-668`) |
| `ES` | rate-limited sender: Debounce 0.35 s, limits Save 4/1 s, Select 5/2 s, Equip 4/1 s (`ES:24-29`). Send order: select → equip → saves (`ES:99-130`) |
| `EMo` | curves and the T table (`EMo:29-42`), TimeScale 4 (`EMo:19`) |
| `EV` | dispatcher: gui attr `Version == "EquipV2"` or `Screen.Board.QuickLoadouts.CardRing` → `EquipViewV2`, else `EquipViewV1` (`EV:15-35`) |
| `EV2` (1532 lines) | LIVE binder, `.Design = "V2"` (`EV2:45`). `EquipViewV1` = rollback binder for `Drafts.EquipScreen_Temp` |
Attributes on `EC`: `Enabled` / `Respawn` / `Join` = true (inspected). `Enabled=false` is the rollback (`EC:20-21`, `EC:153-155`).
Required lobby/UI modules are loaded through `try()`; one missing module turns the frame off (`EC:64-90`, `EC:999-1001`).

### A2. Join (lobby SPAWN → frame → deploy)
- `LC:795-848` `deploy()`: if the frame is open → `equip:Confirm()` (F / SPAWN again). Else if `LobbyFlow.canSpawn` →
  `equip:OpenJoin({ Spawn = … })`. Without a frame, it deploys at once.
- `canSpawn` = lobby active, screens ready, not deployed, Deploy "Idle", top screen Lobby, phase nil or "Round"
  (`LC.LobbyFlow:170-191`).
- Between rounds a SPAWN press is queued. When SPAWN turns Ready it calls `deployNow` → `actions.Deploy` = `deploy`
  (`LC.Screens.LobbyScreen.Hud:726-754,1419-1430`; `LC:2480`), which opens the frame, so the frame appears at the round start.
- `EC:1048-1075` OpenJoin. It refuses when `Enabled`/`Join` is false or the profile is not loaded (`data.Source == "None"`).
  A press during BACK's fade reopens a fresh frame.
- Spawn = the SpawnBtn (`EC:341-343`), the lobby's F (→ `EC:Confirm`, `EC:1078-1086`) or pad X (`EC:424-427`) →
  `lock("Spawn")`. In v2 that sends `Equip` + `Flush`, then `task.spawn(Actions.Spawn)` (`EC:537-552`).
- `Actions.Spawn` reads `EC:Inspect().Model.Selected` → `RequestDeploy { LoadoutIndex = that }` (`LC:817-844`).
- The join frame closes itself ("Moved") once the player is deployed, or when ResultsScreen / MapVotingScreen shows
  (`EC:794-800`).
- BACK / Backspace / pad B closes it ("Back") (`EC:421-423`, `EC:1121-1140`).

### A3. Respawn (watch every Heartbeat, `EC:1014`, `EC:742-827`)
- Opens once per death (`deathKey`), and only when all of these hold (`EC:802-826`):
  - the frame is enabled, `Respawn ~= false` and bound;
  - the record has `Alive == false`, the player is `Deployed`, and the phase is in `LivePhases {Playing, FinalPhase}` (`EC:100`);
  - `RespawnAt` is a number, the mode is not in `NoLoadoutModes {GunGame}` (`EC:99`) and the profile is loaded;
  - **0.55 s** (`EMo:30` OpenDelay) have passed since the client saw the death (`EC:815`);
  - ServerNow < `RespawnAt − coverLead − 0.5`, otherwise the death is skipped (`EC:818`);
  - no SplatWipe / GooWipe / InkSplatter is playing (`EC:822`).
- `coverLead()` = `SplatWipe.CoverLead` = `InkSplat.scaled(0.35)` = **1.4 s**, with fallback `EC.CoverLead = 1.4`
  (`EC:98,722-725`; `UI.SplatWipe:108`; `UI.InkSplat:31,77-79`).
- **Lock** (`EC:764-777`):
  - "Timer" at ServerNow ≥ `RespawnAt − 1.4`;
  - "Alive" when alive again;
  - "Left" when not deployed or the phase is not live;
  - "RespawnNow": UIController calls `EC:BeforeRespawnNow()` before it fires `RequestRespawnNow` (`UIC:158-166`, `EC:1092-1097`).
- **Hide, not lock**, while StageMapScreen (M) or LeaderboardQuestsScreen (Tab) is shown, or while SplattedScreen is hidden.
  `Screen.Visible` goes false, input is unbound and the blur goes to 0 (`EC:778-789`).
- `finishClose`: input off, blur 0, then `UiScreens:Hide(…, Fade)` 0.32 s later (`EC:516-527`).

### A4. Draft vs saved, Save, quick loadouts, Random, locked tiles (v2 = draft mode, `EC:220-223`)
- **Draft state.** `EM.draft` (`EM:405-460`):
  - `Slots` = this life's 4 picks. `Loadouts[1..4]` = the saved cards (copies). `Selected` = the highlighted card.
  - `Edited` = slots ≠ card, comparing items, Random flags and gun skins (`EM:496-513`).
  - `All` = every non-hidden item per category in shop order, built from `ItemCatalog.Arsenal` + `LoadoutRules.slotOf`;
    specials are sorted by SortOrder (`EC:232-259`).
  - `Choices` = only the owned items (`EC:171-188`). `Prices` = Arsenal.Price > 0 (`EC:262-271`).
- **Pick.** `EM.dPick` changes only the slots. It moves to the next category with ≥ 2 owned items and returns the skipped
  ones (the "ONLY ONE OWNED" tag); after the last category the state is Ready (`EM:515-566`; `EC:584-601`).
- **Tiles.** `EM.dChoices`: Random first when ≥ 2 are owned, then every item of `All`. Items you don't own are
  `Locked = true` with `Price` (`EM:464-480`).
- **Locked tile in the view** (`EV2:690-721, 816-826`):
  - render at 0.55 transparency, name hidden, Dim + Lock + Price{Coin, Amount "2,000"} shown;
  - a press gives a punch to 0.94 and the error cue, and never reaches `onPick`.
- **Save Loadout** (button, S, pad Y): `EM.dSave` + `ES:SaveNow` → `RequestSaveLoadout` sent at once (`EC:683-703`).
- **Quick loadouts 1-4.** Card click or keys 1-4 → `EM.dQuick` (the draft is dropped) → `RequestSelectLoadout`. In v2 it
  never respawns you by itself (`EC:643-656`). In v1 a quick pick after GO did auto-respawn (`EC:669-679`).
- **Random.** In v2 it is saved per card (`Loadouts[i].Random = {[slot]=true}`); the SERVER rolls it at the spawn
  (`EM:275-281`, `Ars:573-624`). v1 rolled on the client (`EC:555-561`).
- **Session draft.** At the lock, `EM.dSession` is stored. The next life reopens with the same slots and shows EDITED
  (`EC:287-300, 540`). It is forgotten when the phase leaves Playing/FinalPhase (`EC:752-754`) or when an Equip request is
  refused (`EC:891-893`).
- **Refusals.** Notify `LoadoutResult { Ok=false }` → `dReset` to the server's cards + error cue (`EC:883-925`).
- **Fresh profile.** `PlayerDataSync` → `ProfileAdapter.fromView` (`EC:855-881`). An idle frame takes the newer cards.

### A5. Remotes (all `RS.Networking.Remotes`, validators in `RS.Networking.RequestSchemas`; Schema tables are closed)
| Remote | Payload (validator) | Rate | Server |
|---|---|---|---|
| RequestEquipLoadout | `{Primary, Secondary, Utility, Special, Skins?, Random?}` (`RequestSchemas:83-90`) | 4, 1/s (`Remotes:99`) | `SV.InventoryService:150-153` → `Inv:1017-1026` → `EquipNextSpawn` (`Inv:963-975`): `Ars.validateSlots`, kept in memory (`_pending`) only, never saved. A refusal is answered with Notify LoadoutResult `{Action="Equip", Ok=false, Reason}` |
| RequestSaveLoadout | `{Index 1-4, Primary, Secondary, Utility, Special, Skins?, Random?}` (`:72-80`) | 4, 1/s (`:95`) | `Inv:363-373` → `SaveLoadout` (`Inv:250-278`) writes `profile.Loadouts[i]` and `.Random`. Always answered with Notify LoadoutResult `{Action="Save", Index, Ok, Reason}` |
| RequestSelectLoadout | `{Index 1-4}` (`:81`) | 5, 2/s (`:96`) | `Inv:376-386` → `SelectLoadout` (`Inv:281-309`): only a DIFFERENT index clears `_pending` / `_rolls`. Sets the Player attr `LoadoutIndex` |
| RequestDeploy | `{LoadoutIndex?}` (`:68`) | 3, 1/s (`:86`) | `SV.RotationService:544-546` → `RotationMachine.Deploy` (`:1494-1556`): `SelectLoadout(loadoutIndex)` (`:1546-1548`), then `AddParticipant` → spawn |
| RequestRespawnNow | `{}` (ClientReady) | 3, 1/s (`:80`) | MatchService + `RespawnNowRules.check` (`SV.MatchService.RespawnNowRules:50-87`) |
Payloads are built by `EM.dSavePayload` / `EM.dEquipPayload` (`EM:598-627`): non-default skins only, true Random flags only.
Validation rejects `WrongSlot` when an item does not belong to that slot (`Ars:177-180`) and `NotOwned` (`Ars:194-201`).

### A6. Slots and where each choice list comes from
| Step | Key | Tab label | Items (shop order) | Owned list | Notes |
|---|---|---|---|---|---|
| 1 | Primary | PRIMARY | AK, Burst Rifle, Shotgun, Sniper | `LoadoutRules.candidates` (`LC.LoadoutRules:131-144`) | 4 items + Random = 5 tiles |
| 2 | Secondary | SECONDARY | Pistol only | same | always 1 item: skipped (`EM:144-153`) |
| 3 | Utility | UTILITY | Grenade, RPG | same | skipped unless the RPG is owned |
| 4 | Special | ABILITY | Tidal Slam, Ink Tempest | `catalog Kind=="Special"` + owned (`EC:177-187`) | both owned at level 1 |
Slot names come from `LoadoutRules.Slots` (`:37`), slot of an item from `WeaponConfig.Weapons[id].Slot` else FALLBACK (`:82-94`).

### A7. Template contract (`StarterGui.UI.EquipScreen`, ScreenGui, 311 descendants, inspected)
- **Gui attributes:**
  - `Version = "EquipV2"`, `Figma = "840:146 EquipScreen v2 · Import"`, `DesignWidth 1920`, `DesignHeight 1080`;
  - `Note` and `TouchNote` (text notes).
  - `ResetOnSpawn = false`, `IgnoreGuiInset = true`, `Enabled = false`.
  - The Scaler LocalScript is stripped by UiScreens.
- **Layer:** ScreenPolicy `EquipScreen = { Layer="Popup", Order=7, Transition="None", FreeCursor=true, OpenSound=false,
  CloseSound=false }`, so DisplayOrder = 46 + 7 = **53**. That is above SplattedScreen (22) and Results (47), and below the
  QuestCompleted toast (55) and the wipes (70) (`CC.UiScreens.ScreenPolicy:73,79,89,114,146-149`). It is not an OpenWipe
  screen. Key `Keys.UiScreens.EquipScreen` (`RS.Types.Keys:266`).
- **Parts EV2 requires** (`need`, else it errors "EquipScreen (V2): missing …"): Header.Label, Slot1.Render, Slot4.ItemName,
  Outline, Tab.Label, QuickLoadouts.Loadout4.Item4.Render, QuickLoadouts.CardRing, Choices.Tile1.Render, Choices.Tile2.Face,
  Looks.TierLegendary, SaveBtn.Target.Number, SpawnBtn, BackBtn, SkipTag.Label (`EV2:356-367`).
- **Parts EV2 also reads** (`EV2:397-528`): Slot1-4 {Render, ItemName}, Loadout1-4 {Saved, Edited, Item1-4 {Render, ItemName}},
  SaveBtn.Face.Main.UIGradient, Looks.Tier{Common, Uncommon, Rare, Epic, Legendary}.
  - Runtime tiles are clones of `Choices.Tile2` named `Tile_<itemId>`, with Face, Render, ItemName, Dim, Lock,
    Price{Coin, Amount}, Ring{UIStroke}, Check (tree inspected).
- **Geometry (design px, Board 1920×1080 with UIAspectRatioConstraint):**
  - Header 696×75 at y≈216 (inspected);
  - Slot 128×128;
  - Choices 696×128 at (960, 499) (scale 0.3625×0.1185, pos 0.5/0.462);
  - Tile2 = 0.184 of Choices width (128 px). Tile ItemName: FredokaOne, TextScaled, **TextColor3 white**, attr FitLine
    (inspected).
  - Tiles go in ONE centred row, `TileStep` = **142** design px (`EV2:56-58`, `EV2:778-783`).
- **Phones (< 500 px tall, `EV2:54`):** Board children's attrs TouchPosition / TouchSize / TouchHidden (`EV2:294-313,
  895-946`). Examples: Header `{0.5,0.0398}/{0.3187,0.0611}`; Slot1 `{0.3558,0.1639}`; Choices `TouchSpacing 184.6`.
- **Motion:** runtime instances carry the attribute `EquipV2Runtime` (`EV2:53`). Ink layer `InkSplat.layer(board, "EquipInk", 30)`
  (`EV2:539`).

### A8. Input (bound only while shown; ContextActionService "InkEquipFrame", priority **3100**, `EC:393-451`)
| Input | Action |
|---|---|
| 1-4 | quick loadout |
| Q / E, pad LB / RB | previous / next category with a choice |
| S, pad Y | Save Loadout (v2 only) |
| Backspace, pad B | BACK (join only) |
| pad X | Spawn on join; `EC.RespawnNow` → `hud:TryRespawnNow()` on respawn (`UIC:205-207`) |
| Space / pad A | Jump = RESPAWN NOW, unless `EC:BlocksJump()`: a pad with the selection inside the frame (`UIC:195-203`, `EC:1100-1109`) |
| Gamepad selection | `UiScreens:Show(…, Select = view:FirstSelectable())` (`EC:482`). `EV2:HoverTile` exists but the controller never calls it |

### A9. Specs that pin it
- **`T.Equip.EquipCore.spec`:** describes EquipModel (`:36`), EquipSender (`:141`) and EquipMotion (`:188`), the v1 rules.
- **`T.Equip.EquipView.spec`:** V1 against `Drafts.EquipScreen_Temp` (`:70-80`).
  - Blocks: template (`:282`), names (`:345`), steps (`:383` "opens on PRIMARY with 5 tiles…").
  - Also: quick (`:470`), close (`:495`), Destroy (`:527`).
- **`T.Equip.EquipDraft.spec`:** "EquipModel draft" (`:99`) and "EquipSender equip" (`:522`).
  - The EDITED rules: `:142,215,289,405,466`.
  - The 4/1 s limit (`:540-541`) and the order select → equip → save (`:568-571`).
- **`T.Equip.EquipViewV2.spec`:** the template is the live EquipScreen if `Version=="EquipV2"`, else `Drafts.EquipScreen_V2`
  (`:34-55`). It errors with "no v2 EquipScreen template" at `:162`.
  - `Version` (`:303`), tier faces + phone attrs (`:330`), dispatcher (`:352`).
  - Flows: open on PRIMARY with locked + prices (`:374`), pick → EDITED (`:405`), Save (`:438`), phones (`:529`).
- **`T.Data.EquipLoadout.spec`:** pending slots, one roll per RollWindow (`:135`), refusals answered (`:183`), remote +
  validators (`:198-204`).
- **Screen and request counts:**
  - `T.UIKit.UiScreens.spec:38` `#SCREEN_NAMES == 21`; `T.UIKit.Contracts.spec:258` `screens == 21`;
  - `T.UIKit.Contracts.spec:70` 13 client requests (RequestEquipLoadout `:26`);
  - `T.UIKit.Integration.UiTemplatesLive.spec:62` `Screens >= 21`; `T.QA.Integration.RemoteFuzz.spec:238`.
- **`T.Lobby.LoadoutModel.spec:258`:** "Tiers is a copy of the live EquipViewV2.Tiers".

## B. Loadout data
- **Profile schema v12** (`SV.DataService.Migrations:71`). v11 added `Random` on loadouts (`:43`), v12 added KeyBinds (`:44`).
- **Loadouts** = exactly 4 (`ProfileSchema:190`), `SelectedLoadout` 1..4 (`:191`).
- **`LoadoutData`** = `{Primary, Secondary, Utility, Special, Skins{[slot]=skinId}, Random?{[slot|"Special"]=true}}`
  (`ProfileSchema:108-115`). That is 3 gun slots + 1 ability slot (Special); no other ability fields.
- **Validator counts:** `RequestSchemas.SlotCount = 3`, `SlotNames = {Primary, Secondary, Utility}` (`:27,63-65`).
- **Ownership.** A gun is owned when `profile.Inventory.Items` has a copy (`Ars:94-106`); starters are granted at load.
  Specials are owned by `Level >= UnlockLevel` (`Ars:118-121`); both are level 1 (`ItemCatalog:239-251`).
- **Spawn pick:**
  - `WeaponService.spawnSlots` → `InventoryService:GetSpawnLoadout` (`SV.WeaponService:1237-1244`; `SV.InventoryService:214-220`).
  - `Inv:998-1013`: base = `_pending[player]` (the frame's RequestEquipLoadout) or `Loadouts[SelectedLoadout]`.
    `Ars.rolled` rolls each Random slot among the owned items; a changed item resets its skin to Default (`Ars:573-624`).
  - One roll is cached for `RollWindow = 2` s (`Inv:956`) so `equipInitial` + `onCharacterSpawned` agree.
  - It is used by `equipInitial` (`WeaponService:1246-1257`) and `onCharacterSpawned` (`:1296-1318`).
  - Own loadouts apply only when the mode has `WeaponRules.Mode=="Loadout"` and no AllowedWeapons (`:1281-1292`).
  - `_pending` clears on SelectLoadout of another index, on Forget, and on ClearPending when the phase leaves Playing /
    FinalPhase (`Inv:944-949,978-986`; `SV.InventoryService:127-137`).
  - Admin override: Player attr `AdminWeapon` "the weapon id this player spawns with" (`RS.Types.Keys:100`).
- **HUD gun slots (GameplayHUDNew, live: gui attr `Layout="GameplayHUDNew"`, `Version="GameplayHUDNewV1"`, inspected):**
  - `GunSlots.Slot1-3` show the record attrs `WeaponPrimary` / `WeaponSecondary` / `WeaponUtility` (`MH.Store:133-137`;
    `RS.Types.Keys:56-58`), with fallbacks WeaponId / SubWeaponId (`GHN:1687-1697`).
  - Rendered by `WeaponIcon.Set(…, "Model")` (`GHN:1820-1827`).
  - Slot 3 = the Utility item: Ink Grenade or Ink RPG.
  - The held slot springs to 110 px, the others to 100 (`GHN:76-79,1775-1799`).
  - The held gun's name shows in its tier look (`GHN:1829-1859`).
- **HUD abilities** (`GHN:1912-1961`):
  - **X** = `SpecialId` (Tidal Slam / Ink Tempest). Lock after a spawn 5 s, after a use 10 s
    (`RS.Config.SpecialConfig:32-35`); the key is X (`RS.Config.InputConfig:141-151`).
  - **G** = the Utility gun slot's item (`GHN:1938-1944`). The grenade has a 10 s cooldown (`SubWeaponConfig:25`); the RPG has
    none (`GHN:1122`). The key is G (`InputConfig:130-136`).
  - **Z** = `"RainCloud"`, `Soon = key=="Z"` (`GHN:897,1947-1949`). It shows "SOON" (`GHN:2001`), and a press is refused
    with a shake (`GHN:1109-1111,1134-1138`).
  - Icons come from the Abilities frame attrs `Icon_<item>` / `IconDefault` (`GHN:1885`):
    - `Icon_InkTempest` = `IconDefault` = rbxassetid://91607049072825;
    - `Icon_TidalSlam` = 77976707559129;
    - `Icon_RainCloud` = 86076751100347 (inspected).
  - G draws the 3D model instead (`GHN:1879-1883`).
- **Lobby Loadout screen** (the other editor of the same data):
  - `LoadoutModel.Slots = {Primary, Secondary, Utility}`, `AbilityKeys = {Ability1, Ability2, Ability3}`.
  - Ability1 = `loadout.Special`. Ability2/3 = SOON `Soon1` "Rain Cloud" / `Soon2` "Splash" (`LC.LoadoutModel:111-121,349-364`).

## C. Item catalog (`RS.Config.ItemCatalog`; economy `:137-145`, items `:301-314`, starter loadout `:389-394`)
| Id | Name (short) | Slot | Kind / archetype | Coins | Default owned | Order | Tier | Equip v2 picture (`EV2:76-87`) |
|---|---|---|---|---|---|---|---|---|
| InkAK | Ink AK (AK) | Primary | Weapon, Shooter | 0 | starter | Shop 1 | Common | rbxassetid://111065336247886 |
| InkBurstRifle | Ink Burst Rifle | Primary | Weapon, Shooter+Burst | 1,500 | no | Shop 2 | Uncommon | 124722380147483 |
| InkShotgun | Ink Shotgun | Primary | Weapon, Shooter+Pellets | 2,000 | no | Shop 3 | Rare | 130211859010797 |
| InkSniper | Ink Sniper | Primary | Weapon, Charger | 3,000 | no | Shop 4 | Epic | 93123389535738 |
| InkPistol | Ink Pistol | Secondary | Weapon, Shooter SemiAuto | 0 | starter | Shop 5 | Common | 107787265805588 |
| InkGrenade | Ink Grenade | Utility | SubWeapon (Bomb) | 0 | starter | Shop 6 | Common | 111038891178405 |
| InkRPG | Ink RPG | Utility | Weapon, Blaster | 3,500 | no | Shop 7 | Legendary | 78019984292297 |
| TidalSlam | Tidal Slam | Special (ABILITY/X) | Special, Kind "Slam" | n/a | level 1 | Sort 1 | Rare | 124187274230405 |
| InkTempest | Ink Tempest | Special | Special, Kind "Storm" | n/a | level 1 | Sort 2 | Epic | 117359846651815 |
| Random | Random | any slot | pseudo item | n/a | n/a | first tile | Common | 134007797322667 |
| Soon1 / Soon2 | Rain Cloud / Splash | Ability2/3 (lobby only) | client placeholders | n/a | never | after specials | Common | LoadoutStage 91607049072825 / 77976707559129 |
| RainCloud | Rain Cloud | HUD Z only | id string in GHN | n/a | n/a | n/a | Uncommon (GHN copy) | HUD 86076751100347 |
- **Hidden + Retired:** SwellRoller, TidebucketSlosher, GyreSplatling (`ItemCatalog:185-189`; `WeaponConfig:310,638,698`).
  They are never offered.
- **Gun slots** come from the `WeaponConfig` Slot fields (`:203,258,391,456,517,575`) and SubWeaponConfig (`:68`).
- **Starters:** `ItemCatalog:138,142,143`.
- **Short names:** "Ink " is dropped (`EV2:109-118`; `LoadoutModel.shortName:304-306`).
- **Long names:** ItemCatalog DisplayName / `UIC.Catalog:43-104`.
- **Picture sources:**
  - **Equip v2:** `EV2.Images` (Figma renders, default skin). Guns on a skin, or with no image, use `WeaponModels.icon` (3D
    ViewportFrame). `CropInBig` for AK, Burst Rifle, Shotgun, RPG (`EV2:101,139-161`).
  - **Shared 3D:** `LC.WeaponModels.icon(container, itemId, skinId)` renders `ReplicatedStorage.WeaponModels.<ItemId>`
    (`LC.WeaponModels:8-15`).
  - **HUD:** `MH.WeaponIcon.Set(container, id, size, "Model"|"Sketch")`, where Sketch = a white silhouette (kill feed, plate)
    (`MH.WeaponIcon:9-17`).
  - **Lobby stage:** `LC.LoadoutStage.Icons` (2D abilities): TidalSlam 124187274230405, InkTempest 117359846651815, Soon1
    91607049072825, Soon2 77976707559129 (`:157-162`). Guns use the 3D WeaponPreview there.
  - **v1 (rollback):** `EquipViewV1.Images`: InkTempest 91607049072825, TidalSlam 77976707559129, dice 93019946411126 (`:55-59`).
  - **Price coin:** rbxassetid://98454709120077 (`LC.Screens.GunPreviewScreen:203`).
  - **Tile faces** (`EquipScreen.Screen.Board.Looks`, inspected): Common 87706819010450, Uncommon 79256649585173, Rare
    97726513480790, Epic 121006818489807, Legendary 108038275279588.

## D. Rarity
- **Skins only:** `RS.Config.Rarity` tiers, Common first (`:27-35`).
  - Common (180,186,196) 1★, Uncommon (112,214,120) 2★, Rare (90,160,255) 3★, Epic (184,110,255) 4★.
  - Legendary (232,96,104) 5★, a coral red.
  - Only `CatalogSkin.Rarity` uses it (`ItemCatalog:85-96,162-182`; crate skins from CrateConfig).
- **Weapons and abilities have NO rarity field.** `CatalogItem` has none (`ItemCatalog:98-118`). The tier is a hard-coded map
  by id, copied three times:
  - `EV2.Tiers` (`EV2:89-97`) and `LC.LoadoutModel.Tiers` (`:126-137`; pinned equal by `T.Lobby.LoadoutModel.spec:258`):
    Random/AK/Pistol/Grenade Common, Burst Rifle Uncommon, Shotgun Rare, Sniper Epic, RPG Legendary, TidalSlam Rare,
    InkTempest Epic ("abilities (free): picked for looks").
  - `GHN.Tiers` (`GHN:97-108`) is the fallback copy and adds `RainCloud = "Uncommon"`.
- **Price rule fallback** (`LoadoutModel.PriceTiers:141-146`, `tierOf:279-294`): price < 1 Common, < 2000 Uncommon,
  < 3000 Rare, < 3500 Epic, else Legendary. Soon items are Common.
- **HUD order** `GHN.tierOf` (`:186-203`): LoadoutModel.Tiers → GHN.Tiers → LoadoutModel.tierOf → "Common".
- **HUD name colours** (template UIGradients on `GunSlots.WeaponName.<Tier>.Text.Text`, Rotation 0, colour stops 0 / 0.5 / 1,
  inspected):
  - Common (255,255,255)/(156,156,156)/(224,224,224);
  - Uncommon (112,255,145)/(0,188,44)/(112,255,145);
  - Rare (110,255,243)/(0,149,255)/(110,255,243);
  - Epic (255,0,238)/(153,0,255)/(255,0,238);
  - Legendary (255,234,0)/(255,128,0)/(255,234,0).
  - Shown by `showName` / `setTier` with a blurred `Bar` glow sized by `fitGlow` (`GHN:1708-1757,1892-1910`).
- **Equip v2 tiles:** the tier shows only as the face picture (`EV2:685-688`); the name stays white.
- **Other palette:** `WeaponsScreenV2.TIER_INK` (`LC.Screens.WeaponsScreenV2:42-45`; used only for one passive background,
  `:844`).

## E. Respawn flow (rotation modes TDM/CTF: delay 5 s, `TeamDeathmatchMode:67`, `CaptureTheFlagMode:81`)
| t (s after splat) | What happens | Source |
|---|---|---|
| 0 | `Alive=false`. MatchHud hides the HUD, SplattedScreen (layer 22) shows the death card with its own Splat motion | `MH:51-59`; `MH.Screens.SplattedScreen:57-73` |
| 0.55 | Equip frame opens over the card (DisplayOrder 53), blur Size 6 | `EMo:30,41`; `EC:815,483` |
| 5.0 | `RespawnReadyAt`: the countdown reaches 0 and RESPAWN NOW turns green. Allowed until RespawnAt − 0.3 (MinRemaining) | `RS.Types.Keys:35-39`; `RespawnNowRules:74-86`; `PlayerConfig:341-345` |
| 8.6 | `RespawnAt − 1.4`: the frame locks (sends RequestEquipLoadout) and MatchHud's SplatWipe cover starts | `EC:774`; `MH:495-497` |
| 9.8 | SplatWipe covered (`coverTime` = 0.3 × 4 = 1.2 s) | `UI.SplatWipe:100,135-137` |
| 10.0 | `RespawnAt` = ReadyAt + AutoGrace 5: automatic respawn → reveal 0.45 × 4 = 1.8 s | `PlayerConfig:343`; `SplatWipe:101` |
- **Other modes:** FFA delay 3 → lock at +6.6; Duel 2 → +5.6; TurfWar 5.5 → +9.1 (`FreeForAllMode:68`, `DuelMode:87`,
  `PlayerConfig:320`). GunGame never opens the frame.
- **RESPAWN NOW:** the card button, Space / pad A, or the frame's pad X → `EC:BeforeRespawnNow` (lock) → `RequestRespawnNow`.
  The server checks Locked phase / Benched / Held / Spawning / NotPending / TooEarly / AlmostDue (`RespawnNowRules:9-19`).
- **Wipe choice:** InkSplatterScreen has both `Screen.SplatWipe` and `Screen.GooWipe` (inspected). MatchHud prefers SplatWipe
  (`MH:62-64,484-493`).
  - GooWipe values: Close 0.25, Reveal 0.6, CoverLead 0.45 (`UI.GooWipe:88-93`).
  - The splatter fallback lead is 0.5 (`MH.RespawnFlow:73`).
- **What hides or closes the frame:** M map, Tab board, death card hidden → hide. Alive, not deployed, or match leaving
  Playing/FinalPhase → lock + close. No damage path applies (the player is dead).

## F. Join flow
- **Rotation** (`RS.Config.RotationConfig:69-87`): rounds of TeamDeathmatch / CaptureTheFlag, 600 s each, ScoreLimit 100 / 10,
  OvertimeMax 60.
  - Then Results 20.35 s + vote 10 s. MinTeamSize 5 (TestingMap 10), MaxPlayers 20.
  - Each round starts at once and humans deploy into it (`SV.RotationService:3-9`).
- **Match phases:** Loading 1, **Intro 4.2** (a "Ready" call-out, `SV.MatchService.MatchMachine:3132-3138`), Playing,
  FinalPhase, Ended 2.6, Results 20.35, Resetting 1 (`RS.Config.MatchConfig:87-94`).
- **Deploy accepted:** when the rotation phase is "Round" (else "Loading" / "RoundOver") and the match phase is Intro /
  Playing / FinalPhase (`RotationMachine:242,1498-1511`). So the join frame works in Intro too.
  - BUT the respawn watcher only runs in Playing / FinalPhase (`EC:100`).
- **Mid-match:** the team is the one with the most friends, else balance; a bot is removed to make room (`RotationMachine:1520-1545`).
- **Deploy splat:** `LC.startSplatter` plays SplatWipe (`LC:679-712`).
- **Refusal texts:** `LC.LobbyFlow:100-117`.
- **Not started / between rounds:** SPAWN shows Loading / Waiting and queues the press (A2). The frame opens when the round is Ready.

## G. Map name
- ReplicatedStorage attribute `MapId` (`RS.Types.Keys:122`, written by MatchService) → `UIC.Catalog.mapName`
  (`:255-260`) → the v2 header "Map: <name>", else "Choose your loadout" (`EC:303-307`).
  - v1 used "MAP • MODE" upper-case (`EC:200-209`).
- **Names** (`UIC.Catalog:116-120`): TestArena "Test Arena", TidewaterPlaza "Tidewater Plaza", TestingMap "Testing Map".
  Unknown ids are prettified (`:148-161`).
- **Rotation maps:** TidewaterPlaza, TestArena, TestingMap (`RotationConfig:70-72`).

## H. Effects helpers for UI motion
- **`UI.UiFx`** `Button(button, opts)` → handle with Activated / StateChanged, hover 1.04 / press 0.95, drips, sounds,
  gamepad ring, touch hit area 44 px. `DripStyle "Ooze"` keeps the drips oozing while hovered. `Shine(target, opts)` is a
  sweeping band. Also `TeamColor`, `PlaySound(UiFx.Sounds.*)` (`:6-43,112-125`). EV2 wires buttons with
  HoverScale = PressScale = 1 and animates sizes itself (`EV2:337-354`).
- **`UI.InkSplat`** `TimeScale 4`. Presets Splat / Panel / Stamp / Dot / Wipe; `land` / `dry` / `punch` / `burst` /
  `scaled`; `layer(parent, name, z)` + `Spray.new(layer):Launch(...)` droplets (`:7-44`).
- **`EMo`** is the Equip copy of the curves: `land(t, preset, ts)`, `dry`, `punch`, `press` (0.93→1.06→1 in 0.26 s), `burst`,
  `flip`, `fly(u, from, to, rise)`, `ease`, plus T timings (`EMo:8-42`).
- **`UI.SplatWipe`** `Play({Color, Hold, Screen, Skip})` → handle (Covered / Done, Release). CoverLead 1.4, cover 1.2,
  reveal 1.8 (`:21-30,98-108`). **`UI.GooWipe`** has the same handle API (`:14-16`).
- **`CC.UiScreens`** `Show(name, {Transition, Select, Sound, Wipe, OnPresent, OnReveal})`. A ScreenPolicy `OpenWipe = true`
  plays the SPAWN splat wipe on open (`:17-46`).
- **`MH.HudMotion`** gives the presence timeline (`Intro` / `Reland` / `Pose`) and `stamp` / `punch` / `press` / `kick`,
  plus `HudMotion.Shine.new(image)` one-shot sweeps (`:6-33`).
- **Blur:** `EC.setBlur` / `stepBlur` creates `EquipBlur` (BlurEffect) under `CurrentCamera`, ramping at BlurJoin/Blur =
  14/0.3 per s to 14 (join) or 6 (respawn) (`EC:356-387`; `EMo:41`).
  - Other BlurEffects: `UIC.Menus.Screens.SettingsInkShot:2009`, `CC.AdminDashboardController.DashView:1241`.
  - DepthOfField: `LC.LobbyView:416`, `MH.MatchEndShow:750`.
- **`GHN` fitGlow / glowBox** sizes a tier's blurred Bar to the rendered text + 16 design px a side (`GlowPad`)
  (`GHN:1699-1733`).
- **`LC.LoadoutStage`** is the 3D gun stage: swap slide/tilt/pop 0.34 s, padlock drop, unlock burst, idle bob (`:3-43,106-151`).

## I. Gaps and risks for LoadoutSelect (3 weapon slots, then 3 ability slots, rarity per item, same screen at join and every death)
1. **There is only ONE ability slot in data.** The profile, the validators and the server have 3 gun slots + `Special`
   (`ProfileSchema:108-115`, `RequestSchemas:72-90` closed tables, `Ars.validateSlots`).
   - Ability 2-3 are placeholders: Lobby `Soon1/Soon2`, HUD Z `RainCloud` SOON.
   - Three real ability slots need: profile v13 + migration, schemas, Arsenal, WeaponService/SpecialService, HUD,
     Contracts/RemoteFuzz specs.
2. **What counts as an ability differs.** The HUD's ability bar is X = Special, G = the Utility gun slot's item, Z = SOON
   (`GHN:1934-1949`). The Grenade/RPG is a weapon slot (3) in data but an ability key (G) on the HUD, and it shows twice.
   LoadoutSelect must decide whether Grenade/RPG sit under Weapons or Abilities.
3. **Slots are typed** (Primary/Secondary/Utility; `WrongSlot`). Secondary has 1 item and Utility 2 (RPG 3,500), so the
   slot-by-slot walk auto-skips them (`EM.next` needs ≥ 2 owned). A new player usually picks only Primary + Ability. A 10-tile
   grid per slot does not exist in the catalog: 4 primaries + Random is the biggest list.
4. **Rarity is not data.** It lives in 3 copies of a price map (`EV2.Tiers`, `LoadoutModel.Tiers`, `GHN.Tiers`) with
   abilities "picked for looks", plus a spec pinning two of them equal.
   - Name colours exist only as HUD gradients (gold Legendary) and the tile-face pictures. `Rarity.lua` (skins) has a coral
     Legendary, so there are three palettes.
   - Tile names are white today.
5. **The layout differs.** EV2 lays out one centred row (TileStep 142, Choices 696×128); the Figma has a grid with 1-5 number
   badges.
   - Keys 1-4 already mean quick loadouts (`EC:405-408`). In-match, 1-3 switch gun slots and 1-9 are Super Jump while M is held.
6. **The Figma has no cards, Save button, Spawn/Back or category tab.**
   - EV2's `need` list errors without them, so a new binder (V3) and a new Version string are needed; `EV:20-35` only knows
     V1/V2.
   - The join still needs a confirm (today SpawnBtn / F / pad X).
   - `EV2:HoverTile` exists for keyboard hover but is unused.
7. **The swap must keep specs and rollback working.**
   - `EquipViewV2.spec` finds its template by `Version=="EquipV2"` or `Drafts.EquipScreen_V2`. Park v2 there or the spec
     fails (`:162`).
   - The screen count is pinned at 21 (UiScreens / Contracts / UiTemplatesLive): replace in place, or bump all three plus
     Keys.UiScreens and ScreenPolicy.
   - Adding a remote bumps `Contracts.spec:70` (13).
8. **Short windows and ordering.**
   - Respawn picking time = splat + 0.55 s → RespawnAt − 1.4 s: about 8 s in TDM/CTF, 5 s in Duel. With AdminFastRespawn
     (1.5 s) the frame never opens (`EC:818`).
   - RESPAWN NOW ends it early.
   - The lock must still send RequestEquipLoadout before RequestDeploy / RequestRespawnNow. ES rate limits (Equip 4, 1/s) can
     hold a spammed equip past the deploy, which then uses the selected card.
9. **Draft lifetime.** The sessionDraft and the server's `_pending` survive deaths but die at match end, on a different
   SelectLoadout or on a refusal. Changing "one gun or ability after a death" fits this draft model; dropping cards removes
   the only way to save.
10. **Icon conflicts.** "Rain Cloud" is both Ink Tempest's art (HUD `Icon_InkTempest`, v1, LoadoutStage `Soon1` all use
    91607049072825) and the SOON ability's name. EV2 uses different special art (124187274230405 / 117359846651815). One icon
    map is needed.
11. **Header is already done.** "Map: <name>" exists in v2. Map names live only in the client `Catalog.MAPS`; new maps need
    an entry there.
12. **Phone layout.** It needs Touch* attributes on the new template's Board children (or a new phone layout) under 500 px
    tall.
