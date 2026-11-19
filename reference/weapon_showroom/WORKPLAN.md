# Weapon showroom: parallel build plan (2026-10-08)

The approved plan is `PLAN.md` (decisions answered in §13, S1–S18). This file splits the build into four parallel
streams. Every stream works in the **same Studio** (the WIP place), so each owns a fixed set of scripts and never
edits another stream's files. The lead (the session that wrote this) integrates. The lead also owns the shared
spec counts, the full test suite and all playtests.

## Studio

- Studio id `8248b112-4f01-4542-8955-6e9ab8cab2de`: place **WIP** (placeId 116196356143708, group "NightKillerYT X
  LiamBorn"). Work in **Edit** mode only.
- **Never start or stop a playtest.** The lead and the user playtest. If Studio is in Play mode, read-only tools
  still work; wait before writing.
- The designer screens are already imported (by another session) as drafts:
  - `StarterGui.UI.Drafts.MonetizationPackScreen`: the bundle card. Notes in `../monetization_export/README.md`.
  - `StarterGui.UI.Drafts.GunPreviewScreen`: the showcase HUD. Notes in `../gunpreview_export/README.md`.
- **Lead-made contract modules** (already in Studio):
  - `ReplicatedStorage.Shared.Config.BundleCatalog`: TestBundle, its skins `InkAK_Koi` and `InkPistol_Koi`,
    product ids 0 until the user creates them.
  - `ReplicatedStorage.Shared.Config.Rarity`
  - `StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom`: the room's **API stub**.
  Sources are in `code/new/`.

## Claimed by other sessions: never edit
- "UI element tweening (fork 3)" (GameplayPolishing2.0, 2026-10-08) changed `UIController.MatchHud.Screens.GameplayScreen`
  (now 776056732), the `StarterGui.UI.GameplayHUDScreen` template (old one in `UI.Drafts.GameplayHUDScreen_PrePolishing2`)
  and the specs `HudScreens.spec` (982137980) and `HudPolish.spec` (1695422618). Its claim is released, but these are
  still out of every stream's scope, and so is `MatchHud.WeaponIcon`. Ask the lead.
- "Gun zoom aiming system": `WeaponController` changed today (TriggerGate). The room never uses it.

## Rules for every stream

1. **Read first:** `PLAN.md` (your sections), this file, and the frames in `frames/`. The reference video is
   `~/Desktop/Screen Recording 2026-10-08 at 1.16.57 PM.mov`. Its frames are already extracted into `frames/`;
   don't re-extract.
2. **Code snapshot:** `code/mirror/<Full.Name>.lua` holds all 957 scripts as of 2026-10-08. Grep there. Re-read a
   script from Studio (`script_read`) right before editing it, because the snapshot may be stale.
3. **Edit only your own scripts and instances** (lists below). Create new scripts only under your own paths. If you
   need a change in someone else's file, don't make it: put the exact request in your report under **REQUESTS**.
4. **Pushing code:**
   - Small edits: `multi_edit` with exact `old_string`.
   - Big edits or new files: write the full source to `code/new/<Stream>_<Script>.lua`. In `execute_luau`:
     1. `HttpService:GetAsync("http://127.0.0.1:8831/<file>", true)`;
     2. `loadstring` it to prove it compiles;
     3. check that the script's current Studio source still has the checksum you based the edit on (else stop and
        re-read). Checksum = `(h*31 + byte) mod 2^32` over the bytes, as in `code/checksum.py`;
     4. `ScriptEditorService:UpdateSourceAsync`, or `.Source` for a brand-new script.

   Keep `before`/`after` copies under `code/<stream>/` for rollback.
5. **ChangeHistory:** wrap every write in `TryBeginRecording` → `pcall` → `FinishRecording` (Commit on success,
   Cancel on error). If `TryBeginRecording` returns nil, carry on without a recording. **Never leave a recording
   open**: one stuck recording blocks every session.
6. **Specs:** run only yours.

   ```lua
   local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
   local r = F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "<yours>" })
   return r.Report:match("[^\n]*") .. "\n" .. game:GetService("HttpService"):JSONEncode(r.Failures)
   ```

   - Don't run the whole suite; the lead does.
   - `execute_luau` can't create instances under `ServerStorage.Tests`. Create the spec with `multi_edit` under a
     plain name (className ModuleScript), then rename it to `X.spec` with `execute_luau`.
   - In Edit mode, require game modules through FreshRequire.
   - If Studio isn't drawing, TweenService doesn't advance: probe first and skip timing checks if so.
7. **Style:** `--!strict`. Start each module with a header comment saying what it is and why ("weapon showroom,
   2026-10-08"). Match the neighbouring code. Keep pure helpers pure, so specs can test them.
8. **Never edit** `ServerStorage.Tests.UIKit.Contracts.spec` or `ServerStorage.Tests.UIKit.UiScreens.spec`; they
   hold the screen and validator counts. The lead updates them. Say in your report what they need.
9. **UI previews:** if you enable a screen for a `screen_capture`, disable it right after. Never leave a Drafts screen
   enabled.
10. **Notes:** write `reference/weapon_showroom/<STREAM>_NOTES.md` (what changed, checksums, specs, how to verify,
    rollback). End with a short report: built / specs and results / left or blocked / REQUESTS.

## The streams

### A: Skins render (PLAN §12.1, phase 0a)
**Owns:**
- `ReplicatedStorage.Shared.Config.ItemCatalog`
- `ServerScriptService.Server.Services.InventoryService.Arsenal` (coin purchase rules, `purchasePlan`) and
  `ReplicatedStorage.Shared.Weapons.Arsenal`
- `StarterPlayer…LobbyController.WeaponModels`
- `StarterPlayer…CharacterVisualController.Puppet`
- new `ReplicatedStorage.Shared.Weapons.SkinLook`
- new `ReplicatedStorage.WeaponSkins`
- specs `ST.Data.ItemCatalog.spec`, `ST.Data.Integration.DataFlow.spec`, new `SkinLook.spec`

**Builds:**
- `SkinLook.apply(model, skinId)`: idempotent; `"Default"`/nil restores the authored look.
- The two TEST BUNDLE skins as ItemCatalog SKINS entries, `InkAK_Koi` and `InkPistol_Koi`: `Rarity = "Legendary"`,
  `BundleId = "TestBundle"`, `Premium = true`, no coin price. Premium skins never appear in the coin shop
  (`ShopKeys`, `ValueOf`), and a coin purchase of one is refused with `NotForSale`.
- Their looks in `WeaponSkins`: a koi-fish recolour (pearl white body, red-orange, gold trim) on the `Ivory` and
  `Dark` MeshParts. Clone a ready-made SurfaceAppearance or set Color/Material; check what the meshes allow.
- Wiring: `WeaponModels.clone(itemId, skinId)` and `Puppet:SetWeaponModel(weaponId, skin)` apply the look, so
  lobby previews, icons, the display character and match puppets all show skins.

### B: Store server + data (PLAN §§9–10, phases 0b, 7, 8; S1, S3, S4, S6, S11, S13, S18)
**Owns:**
- new `ServerScriptService.Server.Services.StoreService` (and children), plus its boot registration
- `ServerScriptService.Server.Services.InventoryService` and its `Inventory` module (the grant path; it already
  numbers copies with global serials: `TakeSerial` / `EnsureSerialsAsync` / `ScheduleNumbering`, so **reuse it,
  no new Serials DataStore**)
- `Shared.Config.BundleCatalog` and `Rarity` (from now on)
- DataService `ProfileSchema` + `Migrations` (v5: `Receipts`, `GiftTokens`, `PendingGift`, `WeaponKills`), with a
  fixture and spec
- `Shared.Networking.Remotes`, `RequestSchemas`, `Shared.Types.Net`
- `ST.QA.Integration.RemoteFuzz.spec`
- the per-weapon kill counting (wherever kills are counted or paid, e.g. MatchMachine / Rewards)
- `StarterPlayer…UIController.Catalog` (add `Difficulty` + `Description` for all 7 weapons)
- the server DevBridge command for store tests

(Gun-zoom session request: in `UIController.Catalog`, keep the 2026-10-07 key-hint fallbacks: KEYBOARD_KEYS
SubWeapon = "G", Zoom = "RMB"; Gamepad SubWeapon = "B", Zoom = "LS".)

**Builds:**
- **StoreService:**
  - prompts the purchase itself after validating;
  - `ProcessReceipt` grants once (idempotent by PurchaseId). It reserves serials first, then one
    `DataService:Update`, then `SaveAsync`, and only then returns `PurchaseGranted`;
  - the base weapon is included when not owned (S11);
  - sale windows;
  - gift tokens + pending gift + `GiftInbox` DataStore (claimed on join);
  - serials through InventoryService's existing numbering;
  - `NoProduct` when product ids are 0.
- **Studio test path:** a DevBridge command that runs the receipt handler with a fake receipt, so grants can be tested
  without real products.

**Contract the client relies on:**
- c2s `RequestStorePurchase`, payload `{ Kind: "Buy" | "Gift", BundleId: string, RecipientUserId: number? }`.
- Server → client on the existing `Notify` remote:
  - `{ Kind = "StoreCatalog", Data = { Bundles = { [id] = { PriceRobux: number?, OnSale: boolean, Owned: boolean, Purchasable: boolean } } } }`.
    Sent on join and after every grant.
  - `{ Kind = "StoreResult", Data = { BundleId, Action = "Buy" | "Gift", Ok: boolean, Reason: string?, Granted: { string }?, Serials: { [string]: number }?, RecipientUserId: number? } }`.
    `Reason = "Cancelled"` when the prompt is closed.
  - `{ Kind = "GiftReceived", Data = { BundleId, FromUserId, FromName } }`.
  - `WeaponKills` is visible in the client's profile view (`toView`).

### C: Screens (PLAN §§2, 6, 8–10 client side; S6, S14–S17)
**Owns:**
- both draft screens; promote them **live** under their own names, `StarterGui.UI.MonetizationPackScreen` and
  `StarterGui.UI.GunPreviewScreen`
- `Shared.Types.Keys` (UiScreens)
- `UiScreens.ScreenPolicy`: a non-exclusive modal **Popup** layer at 46 for the card; the HUD as Menu
- `StarterPlayer…LobbyController` (the main module)
- new `LobbyController.Screens.MonetizationPackScreen` and `LobbyController.Screens.GunPreviewScreen` binders
- new `LobbyController.StoreButtons`, `LobbyController.GiftPicker`, `LobbyController.StatsCard` (factored out of
  `Screens.WeaponShopScreen`, which C also owns for that refactor)
- `LobbyController.ProfileAdapter`

**Builds:**
- **Template additions** in the drafts' own style:
  - a close button on the card (S15);
  - a Robux icon on both PriceBtns (S14);
  - in the HUD: the rarity header (skin name in its rarity colour, weapon name, stars + tier) and a description line
    in the StatsCard (S16), plus a view tile beside the item tiles (S17).
- **Card:** shows on every join and rejoin after the lobby intro, unless the bundle is owned or not on sale (S6).
  Countdown (`BundleCatalog.formatCountdown`), NEW!, the §2 tweens. Inspect → `Showroom:Open`, which hides the card
  in `OnCovered` and shows the HUD.
- **HUD binder:** shared StatsCard with `WeaponStats`, values counting up and tweening between items; item tiles
  call `Showroom:SetItem`; the view tile calls `Showroom:CycleView`; KillsChip reads `WeaponKills`. BACK and
  `Showroom.ExitRequested` → `Showroom:Close`, back to the card.
- **StoreButtons** (§9 states and tweens) and **GiftPicker** (§10).
- **While the room is open, lobby input routing must be off.** F is SPAWN in the lobby, so pressing F to inspect in
  the room must never deploy.
- DevBridge commands `Bundle` and `Showroom` for previews.

### D: The room (PLAN §§3–5, 7; S2, S7–S9, S17 logic)
**Owns:**
- `LobbyController.Showroom`: replace the stub, **keep its API**
- its new child modules: Transition, Scene, Camera, Character, TestFire, …
- new `ReplicatedStorage.Showroom`: the room model, grid texture, assets
- `LobbyController.LobbyView`: add Suspend/Resume
- `CharacterVisualController` (the main module): DisplayPuppet `PlayAction` + `SetAim`
- `Shared.Characters.PuppetAnimator` if needed
- **Not** `WeaponController`: it changed today (checksum 1803918850, TriggerGate). The room never uses it.

**Builds:**
- The TV-on/off transition: its own ScreenGui, DisplayOrder 71, §3 timings.
- The grid room built by a builder script; the fog lighting preset, restored on close.
- The camera: suspend LobbyView and its depth of field, keep CameraController "Scripted", bind
  `InkwaveShowroomCamera`.
- The player's own display character holding `Items[Index]` with its skin. It aims at the cursor.
- Views Shoulder / Front / Item (Item = turntable with `SpinMath`, drag and zoom, click toggles the spin with a ⏸ / ▶
  badge).
- Procedural Draw / Inspect / Reload; no authored animation assets.
- Client-only test fire with `WeaponConfig` numbers and the match's visuals (`ProjectileRenderer`,
  `FXController:Play("MuzzleSplash")`, shot sound), with ink splats on the back wall.
- Implement every stub call, including `SetFiring` / `Reload` / `Inspect` (the HUD's touch buttons call them) and
  `Celebrate` (purchase success).
- The room's own input, bound with ContextActionService at high priority while open:
  - fire: LMB / RT / touch;
  - reload R / X; inspect F / Y; view V / D-pad up; items Q/E or LB/RB;
  - exit Esc / B → `ExitRequested`.

## Integration (lead)
The lead does the rest:
- the spec counts (`Contracts` and `UiScreens` specs);
- full suite runs;
- playtests (card on join → Inspect → room → test fire → buy via the Studio test path → gift between two test
  players);
- cross-stream fixes; `CHANGES.md`; the plan and artifact updates.
