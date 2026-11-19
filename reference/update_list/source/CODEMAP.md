# Update List: code map (read-only, 2026-11-11)

A read-only subagent surveyed the live code for PLAN.md §4. Studio was not reachable (no instance listed), so it read the newest
local mirrors under `reference/`:

| Module | Mirror |
|---|---|
| HudCorner (lobby top bar, status line, players list) | `lobby_hud_polished/build/size/code/HudCorner.lua` (11-03; same as the 11-03 20:20 snapshot in `mobile_gameplay/live/src`) |
| LobbyController | `live_audit_2026-11-06/fixes/ui_join/after/LobbyController.lua` |
| UiScreens, UiPreload, LoadingController | `live_audit_2026-11-06/fixes/ui_join/round2/after/` |
| ScreenPolicy | `shop/build/lead/pull/ScreenPolicy.lua` (+ PartyScreen 11-08, `party_ui/build/CHANGES.md`) |
| ProfileSchema v13 | `live_audit_2026-11-06/fixes/data_v13/after/` |
| HudPolished | `party_ui/build/r2/party-client/code/HudPolished.lua` |

Line numbers are from those files and may have drifted in the live place. Re-pull the live code before a build.

## 1. The top bar
- Drawn by `LobbyController.Screens.LobbyScreen.HudCorner`, hosted by `HudPolished` (l.1340) with `{Actions = actions}`. ✅
- `HudCorner.Keys` (l.71), right to left: Close, Settings, **News**, DailyRewards, Codes, PlaytimeRewards; template parts `<Key>Btn` in
  `TopBar`; News icon id 109752726061338 (`build/import/TREE.md` l.179). ✅
- The name pill is the `Tip` frame (Pointer, Pill, Label); labels from `HudCorner.Labels`; "See more" / "See less"; on touch it shows
  1.4 s after a tap. ✅
- **News today:** `pressTop` (l.851–880): only Settings acts (`actions.Settings()` → `UIController:OpenMenu("Settings")`). News, Daily
  Rewards, Codes and Playtime Rewards shake, the pill reads **"Soon!"** for 1.35 s, with the Error sound. No route. ✅ (soon)
- Attributes: gui `TopBarSize` 1.75, `TopBarAlign` "Leaderboard", `StatusSize` 1.25, `PlayersSize` 1.3. (`Badges = false` is the
  hotbar's switch.) ✅
- Gamepad: the selection walks the open bar (NextSelectionLeft/Right, l.1023); B closes it at CAS 3055 while the selection is in the bar;
  View toggles the players list (3055). ✅
- Touch: tablet ×1.22, phone ×2.4, buttons 51 px apart, ≥ 44 pt (l.94–100). ✅
- **News → a screen:** a branch in `pressTop` calling `actions.Open("UpdateList")` when `actions.Has` allows it, "Soon!" as the fallback
  (like `HudPolished.openScreen`, l.1584); `LobbyFlow.ScreenNames.UpdateList`; the spec `Lobby/LobbyHudCorner` (l.635–702) expects
  "soon" for News and needs the new case. 🆕
- **A 7th button:** a new button in the Figma TopBar + re-import; `xi(5)` (pill width, l.1689) and `for slot = 0, 4` (l.1023) are
  hard-coded for six; at 1.75 the pill would push the status row further left. 🔧

## 2. Update log, version
- UpdateLog / Changelog / WhatsNew / PatchNotes / LastSeenUpdate: **not found** in any mirror. 🔧 (new)
- The status row shows `"Version " .. game.PlaceVersion` (`versionText`, l.370). ✅
- INKWAVE's design doc describes a "What's New, shown once per update" (`docs/inkwave-review/06-ui-hud-styles.md` l.387).

## 3. Screens
- Register: ScreenGui in `StarterGui.UI` (moved to ReplicatedStorage.UITemplates at boot, cloned once); an entry in
  `Keys.UiScreens`; a `ScreenPolicy.Screens` rule (no rule = Overlay order 9, DisplayOrder 31). ✅
- Rule fields: Layer, Order, Transition, OpenSound, CloseSound, OpenWipe, FreeCursor; `:Show(name, {Wipe, OnPresent, OnReveal, Select})`. ✅
- The Menu layer (40) is exclusive; LobbyFlow keeps one level above the lobby; Popup (46) is modal, not exclusive; Settings 57. ✅
- **Back = Backspace / ButtonB** (InputRouting, CAS 3050) → the screen's `HandleBack`. **Esc is left to Roblox's menu.** ✅
- Lobby DisplayOrders: Party 37, CrateOpen 38, Pass 39, Lobby 40, Weapons 41, Inventory 42, Shop 43, GunPreview 44, Gamemodes 45,
  bundle card 46, Equip 53, Matchmaking 54, Quest banner 55, Settings 57, InkSplatter 70.
- **Pattern to copy: PartyController + PartyScreen (11-08):** own controller; Keys + ScreenPolicy (Menu −3, OpenWipe) +
  `LobbyFlow.ScreenNames.Party`; opens with `LobbyController:OpenScreen`, closes with `:Back()`; binds its keys at CAS 3102 only while
  shown; an `Enabled` rollback switch. 🆕
- LobbyController's top level is at the 200-local limit: new code goes in module fields.

## 4. Player data
- Profile schema v13; since 11-06 every new top-level field needs a version bump + migration. ✅
- Client reads: `PlayerDataSync` → `ProfileAdapter.fromView` → `LobbyController:GetData()`; settings via `SettingsController:GetValue`. ✅
- Seen precedent: `Seen = {key}` (v9), `RequestMarkSeen` → `InventoryService:MarkSeen` (known keys only, `Passives.isSeenKey`). ✅
- **Lightest home for `LastSeenUpdate`:** a Hidden setting in `Shared.Config.SettingsConfig` (`{Kind="number", Default=0, Min=0,
  Hidden=true}`, like `OnboardingDone`): no schema bump, no new remote (saves through `SettingsController:Set` → RequestSaveSettings);
  add it to `Types.Player` PlayerSettings and its spec (as was done for `MatchView`). 🆕

## 5. Join timing
- The loading screen stamps PlayerGui `LoadingDoneAt` (+ `LoadingRevealAt` / `LoadingOutroAt`); signals `Revealing` / `Done`; helpers
  `LobbyController.LoadingHeld()` / `LoadingUp()`. ✅
- The bundle card pops once per join (`MonetizationPackScreen.popDecision`, polled every 0.25 s; `popupContext` l.1839): waits for the
  lobby intro and for nothing busy (settings, deploy, vote, card, results, loading screen); skipped on a trip back from a match. Live
  product ids are still 0, so it most likely never pops live. ✅
- QuestToast queues its banners (≤ 4); not a join popup. ✅
- **No shared popup queue:** each popup checks for itself. 🔧

## 6. Images
- `Client/UI/UiPreload` warms every picture in bound screens; bare id strings preloaded alone report Failure, so wrap ids in throwaway
  ImageLabels (EquipViewV4 l.620). ✅
- Data-module precedent: `Shared.Config.MapPictures` (`Pictures` table + `For()`), preloaded by MapVoting; TitleTextures is similar. ✅

## 7. Menu input
- LB / RB and Q / E: InputRouting TabPrev / TabNext (3050) → the shown screen's `CycleTab` (Weapons, Inventory, Missions, Shop); Party
  binds its own at 3102. ✅
- Mouse-wheel paging: not found (MouseWheel only zooms WeaponPreview, LobbyWalk, gameplay). 🆕
- Swipe paging: not found (ShopFinal only tells a tap from a drag, TAP_SLOP 12 px). 🆕
- CAS priorities: InputController 3000, Party P 3045, lobby keys 3050, top bar 3055, bundle card 3060, map vote 3070, firing range 3090,
  menu framework 3100, Missions / FinalInventory / FinalSettings pads 3101, Party 3102, Shop stand-in 3200.

## 8. Admin dashboard
- Pages: Powers, Players, Match, Data, Moderation (`AdminDashboardConfig.Pages`). ✅
- Live config writes: none. No MessagingService anywhere; DataStore only for profiles and RankedService; MemoryStore for the queue and
  parties; "Announce" reaches only the same server. An "Updates" page that posts without a publish needs a new DataStore record, a
  cross-server broadcast or poll, and text filtering. 🔧
