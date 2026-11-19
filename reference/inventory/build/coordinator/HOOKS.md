# Coordinator hooks (apply after the Weapons session hands over; re-read every anchor first)

All edits: multi_edit with exact strings, checksum before/after, recorded in build/coordinator/CHANGES.md.

1. `Shared.Types.Keys` — `UiScreens` list += `InventoryScreen = "InventoryScreen"` (count 19 → 20 after Weapons' change).
2. `Client.Controllers.UiScreens.ScreenPolicy` — `InventoryScreen = { Layer = "Menu", Order = <free order, not 5 if it lands on 45 next to CrateOverlay>, Transition = "Pop", OpenSound = OPEN, CloseSound = CLOSE, OpenWipe = true },` + header line.
3. `LobbyController.LobbyFlow`
   - `ScreenNames` += `Inventory = "InventoryScreen"`.
   - `open()`: `elseif screen == "Inventory" then if top(state) == "Inventory" then return false end backToLobby(state) table.insert(state.Stack, "Inventory") return true`.
   - header ScreenId comment.
4. `LobbyController` (199/200 locals: no new top-level locals)
   - `function LobbyController:OpenScreen(screen: string): boolean return dispatch({ Kind = "Open", Screen = screen }) end`
   - `function LobbyController:Back(): boolean return dispatch({ Kind = "Back" }) end`
   - badge: in Start (task.spawn): lazily require `script.Parent.InventoryController`; on `BadgeChanged` → `lobbyBinder:SetBadge("Inventory", n)` when the binder has SetBadge.
5. `LobbyController.Screens.LobbyScreen.Hud`
   - `Hud.SoonButtons` drops `Inventory`.
   - the `{ "Inventory", "Pass" }` loop → Inventory gets `pressButton(b); actions.Open("Inventory")`.
6. Specs: UiScreens.spec / Contracts.spec / UiTemplatesLive.spec counts (+1), OpenWipe.spec list (+InventoryScreen), LobbyHud.spec (Inventory no longer "soon"), LobbyFlow.spec (+ Inventory open/back case).
7. Template: move `StarterGui.UI.Drafts.InventoryScreen` → `StarterGui.UI.InventoryScreen`.

## From C2's report (InventoryController 3586473111, Flow 1370166871, spec 2750374932; Inventory specs 81/0/5)
- Hud InventoryBtn → `InventoryController:Open()` (it asks LobbyController:OpenScreen("Inventory"), else UiScreens:Show).
- Hud badge ← `InventoryController:GetBadge()` + `InventoryController.BadgeChanged:Connect(n)` → `SetBadge("Inventory", n)`.
- `LobbyController:Back()` / `:OpenScreen(id)`; `GetScreen()` exists (drives the no-return-after-Esc check).
- Esc / B on the Inventory → generic flow Back (InputRouting Menu context) — check that LobbyFlow pops "Inventory".
- Require InventoryController lazily from LobbyController/Hud (it requires LobbyController lazily; Dependencies = {"UiScreens"}).
- DevBridge on a running client: "Mount", "FakeData", "FakeOpen" {CrateId, Count} (local preview show, nothing spent).
