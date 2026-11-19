# Lobby screens skipped after a slow client boot (2026-10-08)

## The latent bug
Same pattern as the death screen (reference/splatted_bootrace): a starved client once took ~55 s to bind the 14
designer screens (UiScreens binds one per frame). `LobbyController.bindScreens` waited with `UiScreens:WaitFor` (default
30 s each) for LobbyScreen, LoadoutScreen, LoadoutEditScreen and WeaponShopScreen, and `bindShowroomScreens` for
MonetizationPackScreen and GunPreviewScreen. A wait that ran out returned nil and that screen was skipped for the whole
session. LobbyScreen is 8th alphabetically, so a ~55 s boot would have left the lobby with no LobbyScreen at all (no
SPAWN plate, no buttons; only the F key). A late card also lost the join popup: `stepShowroom` set `joinPending = false`
before `openCard` found no binder.

## The fix
**New module `LobbyController.LateScreens`** (StarterPlayerScripts.Client.Controllers.LobbyController.LateScreens):
- `LateScreens.new(ui, { Bind, Missing }, timeout?)` gives a tracker:
  - `:Wait(name)` is the first pass (`ui:WaitFor`); nil puts the screen on the late list.
  - `:Watch()` after the first pass binds what UiScreens has now and, while anything is late, on `UiScreens.Bound`
    (one screen bound) and `UiScreens.Ready`.
  - `Bind(name, gui)` for a late screen once UiScreens has it. `Missing(name)` only once UiScreens is ready without
    it. Each late screen gets exactly one of the two.
  - A Bind that errors is logged (`error:<name>` in the history) and the rest still bind. A Bind that makes UiScreens
    bind another late screen gets a second pass. Signals are dropped once nothing is late, and on Destroy.
  - `:GetLate()`, `:IsLate(name)`, `:GetHistory()` (`wait:` / `late:` / `bind:` / `missing:` / `error:`).
- `LateScreens.catchUp(name, { Started, Shown, RoomOpen, Exiting }) -> { Show, Exit }` (pure): what the controller
  does for a late screen.

**LobbyController**:
- The six binders are now functions (`bindLobby`, `bindLoadouts`, `bindEdit`, `bindShop`, `bindCard`, `bindHud`) in
  `SCREEN_BINDERS`. The first pass is unchanged: all four lobby screens are waited for in the same order, then bound in
  the same order, then the card and the HUD, the gift picker and the chest button. Only the waits go through the
  tracker. The lobby's close-art fallback reads the other screens with `UiScreens:Get` at bind time.
- `catchUp(name, gui)` after a late bind:
  - LobbyScreen gets its chest button (`buildLobbyEntry`).
  - `refreshScreens()` (coins, loadouts, editor, store buttons) and `refreshDevice()` (key hints, HUD device,
    `apply(true)` once started).
  - The screen the flow already shows (UiScreens refused `Show` while it was unbound) is shown again through
    `showScreen`: filled, default selection, `UiScreens:Show`, and the lobby's entrance (which also starts the join
    popup's intro clock). Not while the showroom is open (closing it shows the screen).
  - A lobby screen bound under the deploy splatter plays its exit again.
  - Logs `<name> bound late (shown now)`.
- Warnings: `<name> is not bound yet (UiScreens is still binding); it binds when it appears` after the first pass;
  `<name> is not available; that part of the lobby is off` only when UiScreens is ready without it. The old aggregated
  "some lobby screens are missing" / "weapon showroom screens are missing" warnings are gone.
- The join popup decides only once the card is bound (`joinPending and cardBinder ~= nil`).
- DevBridge `State` has `LateScreens` (still late) and `ScreenHistory` (the tracker's history).
- A late card leaves the gift picker on `GiftPicker.DefaultGiftImage`, which is the card's own gift art.

**Spec** `ServerStorage.Tests.Lobby.LateScreens.spec` (filter "Lobby"). A fake UiScreens returns nil from WaitFor
until a screen is "bound" and has Bound / Ready signals. It covers:
- the late list in wait order (the default 30 s timeout is still used)
- binding on Bound, once and in UiScreens' order
- binding at Watch what was bound in between
- Ready-only binding (no Bound signal)
- giving up only once UiScreens is ready without the screen (also when it was ready before the wait)
- Destroy, an erroring binder, a re-entrant bind
- the catch-up rule
- every waited screen is an authored template
- the real LobbyScreen binder bound late over a detached clone (coins, SPAWN, Shop button)

**Luau local limit.** The first build did not compile: `Out of local registers when trying to allocate LOBBY_SCREENS:
exceeded limit 200`. LobbyController's top level already had 197 of Luau's 200 locals (it had room for 3 more). The
binders and `catchUp` are therefore locals of `bindScreens` / `bindShowroomScreens`, and `type Binders` is a type alias
(no register). The fix adds 2 top-level locals (`LateScreens`, `lateScreens`), which leaves room for 1. A comment at
`lateScreens` says so. Probe used: compile the source with N extra `local` lines inserted before `bindScreens`.

## Checksums ((h*31+byte) mod 2^32)
| script | before | after |
|---|---|---|
| Client.Controllers.LobbyController | 3289072064 | 2654213998 |
| Client.Controllers.LobbyController.LateScreens | (new) | 4227402197 |
| ServerStorage.Tests.Lobby.LateScreens.spec | (new) | 2106526412 |
| Client.Controllers.UiScreens | 1992219810 | 1992219810 (unchanged; restored after playtest A) |

Local copies: `orig/` (before), `fix/` (live now), `instr/UiScreens.lua` (temporary playtest build, NOT in the place:
`make_instr.py` builds it from `orig/UiScreens.lua`; it holds the screen named by the ReplicatedStorage attribute
`DbgHoldScreen` until `LocalPlayer.DbgRelease = true`). `code/server.py` is the transfer server (port 8841: POST saves to
`received/`, GET serves this folder).

## Tests (Edit mode, after the push)
- `Lobby/LateScreens`: 13 passed, 0 failed, 0 skipped.
- `Lobby`: 215 passed, 3 failed, 1 skipped. The 3 failures are the tween-timing specs `LobbyDrips` ("drips only the
  hovered plate") and `LobbySpawnShine` (2 cases). Studio was not drawing: a 0.05 s NumberValue tween probe stayed at 0
  after 0.3 s, and the playtests' viewport was 1×1. These specs load only ScreenCloner, UiFx and LobbyScreen, none of
  which changed. Re-run them with Studio in front.

## Playtests (2026-10-08; Studio in the background, so checks went through state and the console, no screenshots)
- **A: late LobbyScreen.** The instrumented UiScreens held LobbyScreen's bind.
  - LobbyController's 30 s wait ran out. History: `late:LobbyScreen`, then `wait:` for the other five.
  - The lobby started with `Shown = LobbyScreen`, nothing in UiShown, `LateScreens = {LobbyScreen}`.
  - Console: `LobbyScreen is not bound yet (UiScreens is still binding); it binds when it appears`, then
    `Show(LobbyScreen) before the screens are bound` (UiScreens).
  - After the release, the binder existed 0.07 s later. `bind:LobbyScreen` was logged, `LateScreens = {}`, and UiShown
    was `{LobbyScreen}`. `PlayerGui.LobbyScreen.Enabled` was true. The screen showed Prompt "Press F" and 4,137 coins,
    the settings button, and the chest button (LobbyBundleBtn, visible). The join popup decision turned to "Show".
  - Console: `LobbyScreen bound late (shown now)`, `[UiScreens] bound 14 ... in 39.7 s`.
  - SPAWN (DevBridge Action "Deploy") deployed: Deployed = true, covered, Deploy back to Idle, lobby gone, HUD
    visible, Gameplay context.
  - The popup itself never opened, because `stepShowroom` runs from RenderStepped, which doesn't fire while Studio
    isn't drawing.
- **B: clean normal boot** (live UiScreens restored):
  - History `wait:` for all six, in the original order. Nothing late. No LobbyController warnings.
    `bound 14 ... in 3.1 s`.
  - These all switched screens as expected: Open Shop / Back / Loadouts / LoadoutEdit 2 / Back / Back, Press
    SideButtons.ShopBtn / Back, Bundle (card opens over the lobby) / CloseCard.
  - SPAWN deployed (`RotationService LiamBorn deployed on team 1`).
- Both playtests wrote to the Studio test profile (`InkwaveProfiles_Studio`) only.

## Not verified
- The join popup opening after a late card or lobby. The decision reached "Show", but RenderStepped wasn't running.
- Visuals: no screenshots were possible (viewport 1×1).
