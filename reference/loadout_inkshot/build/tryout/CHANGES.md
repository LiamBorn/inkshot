# Try-out (PREVIEW) — what this session changed in the WIP place (2026-10-15)

InkShot Loadout build, decision D13 ★A: the Weapons screen's PREVIEW opens the existing weapon showroom for **one item,
without a bundle**, with a try-out HUD (test fire, views, buy from inside). Contract: `../CONTRACT.md` ("Try-out").
Everything was pulled live first; every push was checksum-guarded (`(h*31 + byte) % 2^32`). No playtest was started.

## Scripts

| Script (Studio) | Before | After | How |
|---|---|---|---|
| `StarterPlayerScripts.Client.Controllers.LobbyController` | 2870256802 (2,799 lines) | 1244697303 (2,865 lines) after hunks 1-2; **3538448186** after hunk 3 (lead's request) | 3 exact-string hunks (`hunks/hunk1_*`, `hunk2_*`, `hunk3_*`), UpdateSourceAsync with before + after checksums |
| `LobbyController.Showroom` | 415164141 | **3105417433** | UpdateSourceAsync, before-checksum checked (I own it) |
| `LobbyController.Screens.GunPreviewScreen` | 2600910169 | **2338744158** | UpdateSourceAsync, before-checksum checked (I own it) |
| `ServerStorage.Tests.Lobby.ShowroomTryOut.spec` | (new) | **2558059036** | created (multi_edit placeholder, source pushed, renamed) |

Copies: `before/` (as pulled, incl. the Showroom children and the specs read), `after/` (as pushed, incl.
`after/specs/ShowroomTryOut.spec.lua`). LobbyController has the same 194 top-level `local` lines before and after: no new
top-level local (state lives in the room: `State.TryOut`; everything else is function-local in `openRoom` / `closeRoom`).

## The action (final signature)

```lua
-- in the actions table LobbyController passes to WeaponsScreen.new(gui, ctx, actions)
Preview = function(itemId: string, skinId: string?) end
```

- Builds `Showroom.tryOutBundle(itemId, skinId, Common.itemName(itemId, catalog))` and calls `openRoom(request, 1, nil)`.
- Does nothing while the bundle card or the room is open. Cosmetics / unknown ids: notice "This can't be previewed".
  Room or HUD not bound yet: notice "The preview room isn't ready yet" (both through `overlayNotice`, i.e. the
  Weapons binder's `Notice`).
- The lead's binder only calls `actions.Preview(id, skin)`. **Nothing to call back**: no `OnTryOutClosed`; leaving the
  room re-shows the Weapons screen as it was (see "Return path").

## LobbyController hunks

1. `openRoom` … `closeRoom` (one contiguous block, ~94 → ~155 lines)
   - `openRoom` takes a try-out request (`bundle.TryOut == true`): `roomBundle = nil` (no store, no gift),
     `cardBundle` untouched, `room:Open({ BundleId = nil, TryOut = true, Items = … })`, and the HUD gets
     `View.TryOut` hooks:
     - `State()`: `{ Ready = profileReady(), Owned, SkinOwned (ProfileAdapter.owns), Price = itemPrice(id), Coins, Phase = purchase.Phase for this item }`;
     - `Buy()`: **the same `buy(entry)` the Weapons screen uses** (`{ ItemId, SkinId = Default, Group = "ForSale", Owned = false, Price }`): ShopModel's two presses, `PURCHASE_SPACING`, `RequestPurchaseItem`;
     - `Celebrate()`: `showroom:Celebrate()`;
     - `Results(handler)`: a `Net.Client.On("Notify")` listener for `PurchaseResult` (reason through `PURCHASE_REASONS`), returns the unsubscribe (the HUD drops it on its outro).
   - `closeRoom` reads `room:GetState().TryOut` first: a try-out never reopens a bundle card, and on a gamepad the
     shown screen gets `Select = defaultFor(screen)`. Bundle rooms behave exactly as before.
2. The `Preview` entry in the Weapons screen's actions table (above `Back`).
3. (added at the lead's request, 1244697303 → 3538448186) the lobby input handler's `action == "Back"` branch, after
   the Inventory's CloseCard check: on the Weapons screen, Esc / B first asks the binder's optional `HandleBack()`
   (V2: list → Home, skins → weapons, a focused search → cleared; `true` = handled, stop). V1 has none, so today's
   screen is unchanged. Contained in a `pcall` like every Weapons binder call (a failing HandleBack falls through to
   the screen's Back); the Back sound still plays first. Base copy: `before/LobbyController_hunk3_base.lua`.

## Return path (no open wipe)

BACK / Backspace / Esc / gamepad B → `room.ExitRequested` or the HUD's Back → `closeRoom(true)` → under the TV-off cover:
`UiScreens:Hide(GunPreviewScreen)` and `UiScreens:Show(shownScreen = WeaponsScreen, { Transition = "None", … })`.
UiScreens wipes only when no Transition is asked (`opts.Transition == nil and rule.OpenWipe`), so **no SPAWN splat
wipe**; `showScreen` is not called, so no `PlayIntro`, no `Refresh`-on-open, `ShownDepth` unchanged: the binder is
exactly where it was. (While the room is open `shownScreen` stays `WeaponsScreen`; UiScreens fires `Hidden` /
`Shown` for it because GunPreviewScreen is in the same Menu layer: the V2 binder must not reset itself on those.)

## Showroom (room) changes

- `OpenArgs.BundleId` is optional; new `OpenArgs.TryOut`; new `State.TryOut` (kept until the next Open, so
  `closeRoom` can read it after the room closed).
- `Showroom.TryOutId = "TryOut"`, `Showroom.tryOutInfo(id) -> { Kind, CanFire, HasModel }?`,
  `Showroom.viewsFor(info) -> { View }`, `Showroom.tryOutBundle(id, skin?, name?) -> TryOutBundle?`.
- A try-out room offers only the item's views (V / CycleView skips the others; SetView refuses them):

| Item | Kind | Room | Views | Test fire |
|---|---|---|---|---|
| AK, Burst Rifle, Shotgun, Sniper, Pistol | Gun | holds it | Front, Shoulder, Item Only | yes (real numbers, client only) |
| Ink RPG | Utility | holds it | all three | yes (rockets + blast) |
| Ink Grenade | Utility | holds it | Front, Item Only | **no** (no WeaponConfig entry; note "Test throws come later · throw it in a match") |
| Tidal Slam, Ink Tempest | Special | **empty-handed** (no WeaponModels model) | Front | **no** (note "Specials can't be tried in the room yet · use yours in a match") |

**Specials: not played on a dummy.** The room has no dummy and the game has no client-only special visual to play there
(Tidal Slam / Ink Tempest are drawn from server events); test fire is hidden and the HUD says so. Proposed follow-up.
- `describe()` gains `TryOut`, `Views`; `OpenArgs` reads "TryOut" for a try-out.

## GunPreviewScreen (HUD) try-out mode

- On `Open(view)` with `view.TryOut`: GiftBtn, PriceBtn and the item tiles hide; the view tile sits centred (hidden for a
  special). Runtime parts (marked runtime, anchors 0.5/0.5): `Screen.TryOut` (Banner: "PREVIEW · TRY IT BEFORE YOU BUY" /
  "PREVIEW · YOU OWN THIS" over the item name; Note; Keys) and `Screen.Offer.TryBuyBtn` (a copy of PriceBtn in gold with
  the coin `rbxassetid://98454709120077`, Equip v2's price coin).
- Price button: "3,000" + coin → "SURE?" → "BUYING..." (until the profile shows the gun) → "OWNED!" (green, 1.2 s) → gone.
  Short of coins: no request, red "Not enough coins · you need N more" + shake. Refused: the lobby's reason text + shake.
  Profile not loaded: "Your profile is still loading". On the buy landing: the room's Celebrate, the HUD's stars,
  "UNLOCKED!" slam, "Ink Sniper unlocked!", the banner pops to YOU OWN THIS, the kills chip appears.
- Kills chip only for an owned gun. Touch: FIRE / RELOAD only when the item fires, INSPECT only with a model.
- Key bar (Input's keys): KBM "LMB Test fire · R Reload · F Inspect · V View · Backspace Back"; gamepad adds **A Buy**
  (the HUD listens for ButtonA while a try-out is up: the room keeps the gamepad selection off the HUD and doesn't bind A);
  none on touch.
- Banner drops in with the intro (0.34 s Back, 0.12 s delay), goes up on the outro; the outro also unsubscribes and stops
  polling. The next bundle `Open` restores the bundle HUD exactly (gift, price, tiles, touch row).
- `Inspect()` gains `Mode` ("TryOut" / "Bundle") and `TryOut = { ItemId, Kind, CanFire, HasModel, Owned, Awaiting,
  Closed, Subscribed, Banner, Title, Note, Keys, Button{Visible,Text,Coin,Face,Enabled}, GiftShown, PriceShown,
  ViewShown, TouchShown }`.

## Specs (filtered, Edit mode, Studio drawing)

| Filter | Result |
|---|---|
| `Lobby/ShowroomTryOut` (new) | 24 passed, 0 failed (again after hunk 3, with ShowroomRoom 39, WeaponsScreen 9, LobbyScreens 10) |
| `Lobby/ShowroomRoom` | 39 / 0 |
| `Lobby/ShowcaseHud` | 12 / 0 |
| `Lobby/WeaponsScreen` | 9 / 0 |
| `Lobby/LobbyScreens` | 10 / 0 |
| `UIKit/Contracts`, `Lobby/LateScreens`, `UIKit/OpenWipe` | 9 / 0, 13 / 0, 9 / 0 |

`ShowroomTryOut.spec` opens a **real** Showroom (fresh FreshRequire loader with its Scene, Input, Settings and Audio
stubbed: nothing enters the Workspace or the Lighting, every opening closes in the same frame; camera checked unchanged),
drives the HUD on a detached template clone with a fake lobby behind the hooks, and pins LobbyController's wiring in its
source (Preview action, `openRoom` without a BundleId, the Transition-None return, no card, < 200 top-level locals).
Not run: a strict type check (no Luau analyzer here); all three sources compile (`loadstring`).

## For the lead

- Add `Preview: ((itemId: string, skinId: string?) -> ())?` to the dispatcher's `WeaponsScreen.Actions` type: the table
  LobbyController passes now has that field, and V1's `Actions` type lacks it (Script Analysis may flag the extra field
  until the dispatcher's type has it; runtime is unaffected). Guard `actions.Preview ~= nil` in V2 (rollback removes it).
- `onNotify` still sends its Weapons-screen notices for `PurchaseResult` to `weaponsUi.Binder:Notice` while the room is up
  (`shownScreen` stays WeaponsScreen): if V2's toasts queue while hidden, "… unlocked! Get 10 kills …" shows on return.
  Keep or drop that as you like; the room shows its own.
- A skin PREVIEW of a skin you don't own: banner "TRY IT BEFORE YOU BUY", no price button (skins aren't bought with
  coins); the button only ever buys the gun.

## Live checks owed (the lead's playtest; Client DevBridge = `PlayerScripts.Client.Controllers.LobbyController.DevBridge`)

1. Open the Weapons screen (`Invoke("Weapons")` or the hotbar), select an unowned gun (Ink Sniper), press PREVIEW
   (`Invoke("Press", { Screen = "WeaponsScreen", Path = "<V2 PreviewBtn path>" })`).
2. `Invoke("Showroom.State")`: `RoomOpen = true`, `Room.TryOut = true`, `Room.BundleId = nil`,
   `Describe.OpenArgs = "TryOut"`, `Describe.Views = {Front, Shoulder, Item}`, `Hud.Mode = "TryOut"`,
   `Hud.TryOut.Banner = "PREVIEW · TRY IT BEFORE YOU BUY"`, `Hud.TryOut.Button.Text = "3,000"`. Look: banner top centre,
   gold button with the coin above the view tile, key bar at the bottom.
3. Click in the room (Front → Shoulder), hold LMB: `Describe.Fire.Shots` grows; V cycles; Item Only spins.
4. Buy from inside with enough coins (server admin `give <you> coins 5000`): `Invoke("Press", { Screen =
   "GunPreviewScreen", Path = "Screen.Offer.TryBuyBtn" })` twice → "SURE?" → "BUYING..." → "OWNED!" (green), banner
   "YOU OWN THIS", "Ink Sniper unlocked!", the room's flash. Short of coins: the red shortfall + shake, no request.
5. Backspace (or `Invoke("CloseRoom", false)`): back on the Weapons screen **without the splat wipe**, same item / page,
   no bundle card; the gun now reads owned there. Gamepad: B back, selection on the binder's default.
6. PREVIEW the Ink Grenade (Front + Item Only, note, no shots) and Tidal Slam (Front only, empty-handed, note).

## Rollback

`tools/rollback.lua` (run in Edit mode while `python3 tools/bridge.py` serves this folder on 127.0.0.1:8867): restores
Showroom / GunPreviewScreen from `before/` if they are still what was pushed, reverses LobbyController's three hunks, and
deletes the spec.
