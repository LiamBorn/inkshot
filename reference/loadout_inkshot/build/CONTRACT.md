# InkShot Loadout build: contract between the parallel sessions (2026-10-15)

The user approved the plan with **every ★ recommendation** (`../PLAN.md` §8 D1–D18) and asked for the build:
import the Figma frames into Studio, anchor points 0.5/0.5, and **replace the current Loadout (today's temp
`StarterGui.UI.WeaponsScreen`) in the WIP place** ("NightKillerYT X LiamBorn" group). Then: "open multiple
chats/worktrees to speed up everything". The preview of the target behaviour is `../preview/src/loadout.js` (+
`data.js`); the code facts are in `../code_map/MAP.md` (from local copies dated 10-13/14: **re-pull every file you
edit from Studio first**).

## Who owns what (never edit another session's files; message the lead instead)

| Session | Folder | Owns in Studio (creates / edits) |
|---|---|---|
| **Lead** (this chat) | `build/lead/` | the Figma "InkShotLoadout · Build" copy, the import into `StarterGui.UI.Drafts`, the runtime template, `LobbyController.Screens.WeaponsScreen` (becomes the dispatcher; the old binder is kept unchanged as `Screens.WeaponsScreenV1`), the new binder `Screens.WeaponsScreenV2` + its children (`Motion`, `Toasts`, `Search`), the swap / rollback, the final suite and the live playtest |
| **Model** | `build/model/` | NEW `LobbyController.LoadoutModel` (pure) + NEW spec `ServerStorage.Tests.Lobby.LoadoutModel.spec`. Reads `WeaponsModel` / `ItemCatalog`; edits nothing that exists |
| **Try-out** | `build/tryout/` | PREVIEW: `LobbyController.Showroom` (try-out open for one item, no bundle), `LobbyController.Screens.GunPreviewScreen` (try-out mode), and the **one** LobbyController edit of this build: a new `Preview` entry in the actions table passed to `WeaponsScreen.new` (see below) + `openRoom` taking a try-out request. New spec `Tests.Lobby.ShowroomTryOut.spec` |
| **Stage** | `build/stage/` | NEW `LobbyController.LoadoutStage` (the big 3D gun + the card picture, swaps, lock, idle motion) + NEW spec `Tests.Lobby.LoadoutStage.spec`. Reuses `WeaponPreview` / `WeaponModels` without editing them |

Hot shared files nobody but the owner touches: `LobbyController` (try-out only, one hunk), `Keys`, `ScreenPolicy`,
`LobbyFlow`, `InputRouting`, `LobbyScreen.Hud`, `ProfileAdapter`, `UiScreens`, `WeaponsModel`, `WeaponPreview`.

## Studio rules (one shared Studio, id from `list_roblox_studios`)

- Load the Studio tools with ToolSearch (`select:mcp__Roblox_Studio__execute_luau,...`). Read the project memory note
  `wip-place-codebase.md` first (TestRunner command, FreshRequire, push recipe, playtest recipes).
- **Edit existing scripts only with exact-string hunks** (multi_edit, or UpdateSourceAsync with a before-checksum
  check). Whole-file pushes only for scripts you created. Checksum = `(h*31 + byte) % 2^32` over the source.
- Keep `before/` and `after/` copies + checksums of every script you touch, and a `CHANGES.md`, in your folder.
- **Playtests and long Edit-mode builds need the lock**: `mkdir reference/admin_dashboard/build/.playtest_lock`
  (fails = someone has it), write `owner` (who, what, until when), `rm -r` it when done. Never stop someone else's
  playtest. Helpers don't need a playtest; the lead does the live checks.
- Run **filtered specs only** (`RunDetailed({ Filter = "Lobby/LoadoutModel" })` etc.), never the full suite.
- Don't write project memory. End with a report: what you pushed (paths + checksums), specs result, anything the
  lead must wire or check live.

## Interfaces

### LoadoutModel (Model session) — `LobbyController.LoadoutModel`, pure, `--!strict`

Ctx = the same table LobbyController builds for WeaponsModel (`weaponsUi.Ctx`: Catalog, Skins, Weapons, Stats,
WeaponStats, Passives, Rarity, Crates, Bundles, SpecialConfig). Data = ProfileAdapter.LobbyData. Loadout = the
selected loadout `{Primary, Secondary, Utility, Special, Skins}`.

```lua
LoadoutModel.Slots            -- { "Primary", "Secondary", "Utility" } (the slot cards, left to right)
LoadoutModel.AbilityKeys      -- { "Ability1", "Ability2", "Ability3" } (Ability1 = loadout.Special; 2-3 = soon)
LoadoutModel.Tiers            -- itemId -> "Common"|"Uncommon"|"Rare"|"Epic"|"Legendary" (Equip v2's price tiers,
                              --   EquipViewV2.Tiers; read live); fallback by price
LoadoutModel.tierOf(id, ctx) : string
LoadoutModel.slotItem(slotKey, loadout, ctx) : string?      -- what a slot card / ability tile shows ("Soon1"/"Soon2" for 2-3)
LoadoutModel.categoryOf(id, ctx) : "Primary"|"Secondary"|"Utility"|"Ability"
LoadoutModel.list(slotKey, query, data, ctx) : { Entry }    -- this slot's items first (WeaponsModel.items order),
    -- then, only when query ~= "", matches from the other slots (ranked like AdminController.PanelModel.matchTier:
    -- exact 0, prefix 1, word start 2, substring 3; copy the logic, don't require the admin module).
    -- Entry = { Id, Name, ShortName (drops "Ink "), Tier, Category, InSlot: boolean, Owned, Equipped, Soon,
    --           Price, Affordable, Locked }
LoadoutModel.skinList(itemId, query, data, loadout, ctx) : { SkinEntry }  -- WeaponsModel.skins order;
    -- SkinEntry = { SkinId, Name, Tier (skin rarity), Owned, Equipped, Source = { Kind, Name } }
LoadoutModel.card(id, skinId?, data, loadout, ctx) : Card
    -- Card = { Title ("Ink AK" or "Ink AK · Rice Paper"), Kills (number), ShowKills (owned and not soon),
    --          Tier, Kind = "Gun"|"Utility"|"Ability"|"Soon",
    --          Rows = { { Label, Value, Arrow = "Up"|"Down"|nil } x6 } }
    -- Gun rows: DAMAGE PER SECOND, DAMAGE, HEADSHOT DAMAGE, FIRE RATE ("600 RPM"), RANGE ("64 STUDS"), FIRE MODE
    --   (values from WeaponsModel.stats / WeaponStats, with the equipped passives' deltas as today).
    -- Grenade rows: DAMAGE, BLAST RADIUS, INK COST, THROW SPEED, FUSE, TYPE. Ability rows: EFFECT, DAMAGE, AREA,
    --   LASTS, LOCK AFTER USE, KEY (from WeaponsModel.abilityRows / SpecialConfig). Soon: "—" x6.
    -- Arrow: compare with the item equipped in the same category (higher is better for DPS, damage, headshot, fire
    --   rate, range; lower for ink cost and fuse); nil when equal, not numeric, or the same item.
LoadoutModel.buttons(id, skinId?, view, ctx) : { Button }   -- view = { Data, Loadout, Purchase } as WeaponsModel.button
    -- Button = { Role = "Equip"|"Preview"|"Skins"|"Buy", Face = "Green"|"Grey"|"Purple"|"Blue"|"Gold",
    --            Text, Coin: boolean, Enabled: boolean, Kind (WeaponsModel.button's Kind) }
    -- Owned gun: Equip (EQUIP / EQUIPPED grey), Preview, Skins. Owned utility / ability: Equip, Preview.
    -- Not owned: Buy (gold, "3,000" with Coin, or "SURE?" while the purchase is in its Confirm phase), Preview.
    -- Skins mode (skinId ~= nil): Equip (or grey "IN CRATES"/"IN BUNDLE" for a locked skin), Skins (Text "WEAPONS").
    -- Soon: one grey "SOON" (Enabled false).
LoadoutModel.toast(kind, info) : (string, "Gold"|"Green"|"Red"|"White")   -- the message texts of PLAN §5.5
LoadoutModel.version(placeVersion, country, pingMs) : string  -- "v12544 (BETA) • United States • 34ms"
```
Spec: ≥ 40 cases on plain tables (no instances), in the style of `Tests.Lobby.WeaponsModel.spec`.

### Try-out (Try-out session)

- The actions table that LobbyController passes to `WeaponsScreen.new(gui, ctx, actions)` gains
  **`Preview = function(itemId: string, skinId: string?) end`**. It opens the showroom (`Showroom:Open`) with a
  one-item list `{ { ItemId = itemId, SkinId = skinId or "Default" } }` and no bundle, in **try-out mode**; BACK /
  Backspace / the showroom's exit returns to the Weapons screen exactly where it was (`ShownDepth` / Back flow, no
  open wipe on return).
- `GunPreviewScreen` try-out mode: banner "PREVIEW · TRY IT BEFORE YOU BUY" (or "PREVIEW · YOU OWN THIS"), the
  key bar, the gold price button (two presses, the same `buy(entry)` path the Weapons screen uses; after a buy it reads
  OWNED), no gift / offer / bundle price. Specials: the room plays the Special on its dummy if the showroom supports
  it; otherwise test fire is hidden for specials and the card says so (report which).
- Spec `Tests.Lobby.ShowroomTryOut.spec`: open args without a BundleId, the HUD mode, return path (Edit-mode, no
  playtest).
- Report the final action signature and anything the lead must call (e.g. `binder:OnTryOutClosed()` — avoid if you
  can: the lead's binder only calls `actions.Preview(id, skin)` and keeps its own state).

### LoadoutStage (Stage session) — `LobbyController.LoadoutStage`

```lua
local stage = LoadoutStage.new(host: Frame, opts) -- host = the template's Render frame (the gun area, 0.5/0.5)
    -- opts = { LockImage: string? (asset id of the padlock picture), Layout: WeaponPreview layout overrides? }
stage:Show(itemId: string, skinId: string?, state: { Locked: boolean, Soon: boolean, Kind: "Gun"|"Utility"|"Ability"|"Soon" }, how: "Swap"|"Instant")
    -- Swap = old model slides out left 60 px and fades, the new one slides in from +70 px with an 8° tilt and a pop
    --   (PLAN M4, ~0.3 s). Guns / grenade: a live 3D model (WeaponModels.clone / WeaponPreview, SkinLook applied, drag
    --   to spin as today). Abilities: their 2D icon (ItemCatalog / AbilityBar icons; ask the lead if none found).
    -- Locked: darkened + desaturated model (ViewportFrame ImageColor3 / Ambient) and the padlock dropping in with a
    --   bounce (M5). Soon: dimmed icon, no padlock.
stage:Unlock()      -- the buy moment (M6): padlock bursts (x1.5, spin, 8 white shards), white flash, colour back
stage:SetFrame(rect) -- optional: the binder tweens host's Size/Position itself between Home (368x347) and Select (451x426)
stage:Step(dt)      -- everything time-based runs from here (idle bob 6 px / 3.2 s, sway 1.6° / 4.4 s); deterministic
stage:Inspect() : { ItemId, SkinId, Locked, Swapping, ... }
stage:Destroy()
LoadoutStage.picture(host: Frame, itemId, skinId?) -- the small card picture: a static WeaponModels.icon (or the
    -- ability icon); returns an object with :Set(itemId, skinId?) and :Destroy()
```
Spec: construction on a plain Frame in a non-Archivable folder, Show/Unlock/Step timings, Destroy cleans up.

### The lead's template (for reference; the lead builds it)

`StarterGui.UI.WeaponsScreen` (after the swap) with attribute `Version = "LoadoutV2"`; under `Screen`:
`Backdrop`, `Title`, `KillsPill`, `Currency.{Coin,Gem}.{Icon,Counter,AddBtn}`, `WeaponCard.{Panel, Picture, Row1-6}`,
`Render` (the stage host), `Home.{Abilities.Ability1-3, Cards.PrimaryCard/SecondaryCard/UtilityCard}`,
`Select.{Buttons.{EquipBtn,PreviewBtn,SkinsBtn,BuyBtn}, SearchBar, List}`, `BackBtn`, `Version`, `Toasts`,
`Templates` (hidden prototypes). Every GuiObject AnchorPoint 0.5, 0.5. The old temp template is parked as
`StarterGui.UI.Drafts.WeaponsScreen_Temp2` (rollback = swap back, no code revert).
