# Agent C: read-only review of the Weapons screen build (2026-10-13)

Reviewed: the live versions (checksums h*31+byte mod 2^32, equal to the push manifests and to agent A's run):
WeaponsScreen 1141240288, WeaponsModel 1500295954, LobbyController 440498839, Hud 1040968430, ProfileAdapter
249691149, LobbyFlow 624748204, InputRouting 494355356, Keys 2335212834, ScreenPolicy 2741831456, SpinMath 3806328493,
WeaponPreview 491842148. Line numbers below are those files (= `code/new` at 19:23). The live template
StarterGui.UI.WeaponsScreen was walked in Studio (read-only). No edits were made anywhere.

The mastery-bar bug (paintStats cancelling the mastery tween started just before it in paintCard) was in the first
`code/new` copy. It is already fixed in the live 1141240288 (`masteryTween`), so it is not listed.

## Checked and fine
- Template: every path the binder reads exists in the live template with the right class. That includes Tabs.*,
  SelectedFace.Splatter, Arsenal.Content.Loadouts.Pip1-4, Heading.Label, List.Row1 (Render, WeaponName, Sub, Chip.Value
  and Coin, Lock, Check, Badge, Glow), Stage.*, Card.Panel.*, Stats.Stat1-5 (Mode.Text, Track.Fill, Note, Delta.Value),
  Passives.Passive1-3, UsedIn.Pip1-4, EquipBtn.Face (Title, Coin, Timer.Fill), Skins.*, Currency.*.Counter / AddBtn /
  Icon, BackBtn and the Art attributes. Hint is a TextLabel, so its TextTransparency tween is valid.
- API calls match the mirror's signatures: Common (find, setLabel, label, notice, wobble, fitScreenTopbar returning
  {Disconnect}), UiFx (Button is idempotent, LinkSelection, Tween, IsReducedMotion), InkSplat (layer, Spray,
  land/landEnd/punch/burst), WeaponModels.icon / clone, WeaponPreview (Grab, Drag, Release, Viewport, GetState),
  ShopModel (press, resolve, idle, Entry, Purchase.Until), LoadoutRules (withItem, withSpecial, slotOf), Rarity.get,
  CrateConfig.ById and BundleCatalog.Bundles.
- Requests:
  - Payloads are `RequestSetPassives { ItemId, Passives }` and `RequestMarkSeen { Keys }`. Both match the live
    RequestSchemas (Passives ≤ 8, Keys ≤ PassiveConfig.MaxSeenPerRequest = 32, key ≤ 64 chars).
  - Each remote sends at most once per SAVE_SPACING (1 s) on its own clock. Net limits each remote separately
    (burst 4, 1/s), so this stays under the limit.
  - Seen batches hold 32 keys or fewer.
- rebuildData overlays: Passives and Seen are cloned and merged correctly. ProfileAdapter turns the view's Seen array
  into a set.
- onProfile clears confirmed overlays.
- PassiveResult refusals drop the overlay and show a notice.
- OnReveal → PlayIntro is guarded by `shownScreen == screen`.
- `lobbyBinder:SetAlert` is guarded. The live LobbyScreen binder is Hud.new, which has SetAlert.
- The `Weapons` devCommand is fine.
- LobbyController's top level holds 197 of the 200 locals. The largest closure captures about 48 upvalues.
- No other runtime script references the removed `Keys.UiScreens.LoadoutScreen` / `LoadoutEditScreen` (only specs
  and the parked binders do).
- Diffs:
  - Hud: alert logic is correct; old counts behave as before.
  - ProfileAdapter: additive.
  - LobbyFlow: the editor and the shop's Picker are unreachable, as intended.
  - InputRouting: Q/E and LB/RB are now sunk on the Weapons screen only.
  - SpinMath / WeaponPreview: Sway only when it is set, so the shop is unchanged.

---

## 1. HIGH: a crate skin makes the client think you own the gun (can't buy it, EQUIP is refused)
**Where:**
- `WeaponsModel.lua:95-98`, the local `owns`. `WeaponsModel.owns`, `items`, `row`, `button`, `passives`, `toggle`,
  `alert` and `count` all use it.
- The same rule is in `ProfileAdapter.lua:389-398` (`owns(data, id, nil)`). ShopModel.grid and ShopModel.resolve use
  that one.

```lua
local function owns(data: any, id: string): boolean
	local skins = data.Owned[id]
	return skins ~= nil and next(skins) ~= nil   -- ANY skin copy counts as the gun
end
```

The server's rule (`InventoryService.Arsenal.ownsItem`) is different: you own a gun only with a copy of it with no
SkinId. ProfileAdapter stores that copy as `Owned[id].Default`. Crates are not filtered by ownership:
`CrateRoll.lua:93-95` picks from the whole crate pool. Since the 2026-10-12 crates, a player can own
`InkSniper_<x>` without owning the Ink Sniper.

**Failure:** a new player opens a Street Paint crate, gets a Sniper skin and opens WEAPONS.
- The Sniper row shows as owned: kills chip, no price, no padlock. The tab reads "2/4".
- The action button says EQUIP, not BUY. Pressing it sends RequestSaveLoadout, the server answers NotOwned, and the
  player sees "Loadout not saved (NotOwned)".
- The gun can never be bought on this screen.
- The hotbar "!" never lights for it, even when it is affordable.
- In the shop it sits under OWNED. If a purchase is ever started, `ShopModel.resolve` sees "owned" and reports Done
  on the next frame, before the server has answered.

**Fix:** a gun counts as owned only with its own copy, the same rule as the server. It also fixes the shop and
ShopModel.resolve. Specials still work, because grantByLevel grants them as Default.
```lua
-- WeaponsModel.lua
local function owns(data: any, id: string): boolean
	local skins = data.Owned[id]
	return skins ~= nil and skins[WeaponsModel.DefaultSkin] == true -- the gun's own copy (Arsenal.ownsItem)
end
-- ProfileAdapter.lua, ProfileAdapter.owns
	if skinId == nil then
		return skins[LoadoutRules.DefaultSkin] == true
	end
```
`newKeys` can keep reading `data.Owned[id]` for skins. Add a spec case: a profile with only a crate skin of the
Sniper shows BUY.
**Confidence:** confirmed by reading (client and server rules, crate roll).

## 2. HIGH (risk): any error in the Weapons binder stops the whole lobby
**Where:**
- `LobbyController.lua:2383-2457`, `binders[WeaponsScreen]`. Its WaitForChild calls (PassiveConfig, Rarity,
  CrateConfig, SpecialConfig) have no timeout.
- `LobbyController.lua:2532`: `binders[name](gui)` is not protected.
- `LobbyController.lua:2644-2651`: `task.spawn(function() bindScreens(); started = true; ...; bindInput();
  RenderStepped:Connect(step) end)`.

**Failure:** if `WeaponsScreen.new` throws, or a config is missing and WaitForChild waits forever, the rest of
`bindScreens` never runs. That means:
- the shop and showroom binders are never bound;
- `tracker:Watch` never runs;
- `started` stays false, so `apply` does nothing;
- there is no input binding and no RenderStepped step.

So: no SPAWN, no menus, the whole lobby is dead.

This is likely when the template changes: PLAN and the binder header say the frame is temporary and the user will
replace it. For example, renaming Row1, or turning the Arsenal Content into a ScrollingFrame, breaks the binder.
Errors inside `Refresh` would also reach `apply` / `onProfile` (`refreshScreens` at LobbyController.lua:517;
`showScreen` at 600-602, before `UiScreens:Show`).

**Fix:** contain it. The top level is at 197 locals, so put the helper on `weaponsUi`.
```lua
binders[Keys.UiScreens.WeaponsScreen] = function(weaponsGui: ScreenGui)
	local ok, problem = pcall(function()
		local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
		local passives = Config:WaitForChild("PassiveConfig", 10)
		if passives == nil then
			error("PassiveConfig missing")
		end
		-- ... the current body (ctx, edit, WeaponsScreen.new, SetInkColor) ...
	end)
	if not ok then
		weaponsUi.Binder, weaponsUi.Ctx = nil, nil
		log:Error("WeaponsScreen binder failed (the lobby stays up without it): %s", tostring(problem))
	end
end
-- and wherever Refresh is called (refreshScreens / showScreen / buy / onNotify / step):
weaponsUi.Refresh = function()
	local binder = weaponsUi.Binder
	if binder ~= nil then
		local ok, problem = pcall(binder.Refresh, binder, weaponsUi.View())
		if not ok then log:Error("WeaponsScreen:Refresh: %s", tostring(problem)) end
	end
end
```
**Confidence:**
- Confirmed by reading: the code path is unprotected.
- Not seen: an actual throw. Agent A's 9 specs bind the live template without one.

## 3. MEDIUM: hidden refreshes mark passives as seen, so NEW and the hotbar "!" never show
**Where:**
- `WeaponsScreen.lua:976-978`: `focusPassive` → `actions.MarkSeen`.
- `focusPassive` is reached from `paintCard` → `paintPassives:1038` on every `Refresh` (`:1618`).
- LobbyController's `refreshScreens` (`:515-518`) calls `Refresh` even while the screen is hidden.

**Failure:** at match end the PlayerDataSync brings WeaponKills, and the AK passes 10 kills. While the Results /
lobby screen shows, the hidden Refresh focuses tier I of the selected primary. That tile is New, so it is sent as
seen at once. The player never sees the NEW badge, the row / tab "!", or the hotbar "!" for the most common unlock.

The same thing happens on the first login after the v9 migration: the selected primary's focused passive is marked
seen without being shown. It also sends RequestMarkSeen before any user action.

**Fix:** only mark while the card is really on screen. PlayIntro (OnReveal) and the user's hovers and clicks then
still mark it. `showScreen` refreshes before `UiScreens:Show`, while Enabled is still false.
```lua
if tile.New and gui.Enabled then
	actions.MarkSeen({ "Passive:" .. id .. "." .. passive.Id })
end
```
**Confidence:** confirmed by reading.

## 4. MEDIUM: the skins tray is rebuilt on every Refresh, including hidden ones (in-match hitches, flicker, a growing connection list)
**Where:**
- `WeaponsScreen.lua:1619`: Refresh → `paintSkins(false)`.
- `:1257-1356`: paintSkins destroys every tile and builds new ones. Each tile does a `WeaponModels.icon` → full
  `WeaponModels.clone` (gun model clone, SkinLook, a corner-box pass over every part) plus a ViewportFrame.
- `:1345`: each tile appends a connection to `connections`, which is never pruned. `buildRows:761` does the same.

**Failure:**
- `refreshScreens` runs on every PlayerDataSync: coins from kill rewards, the Exists-count re-sync when anyone in the
  server buys or opens a crate, quests. It also runs on every MarkSeen / SetPassives / loadout edit.
- So during a round, the hidden Weapons screen clones up to 6 gun models (plus the row icons if a key changed) per
  sync. That is a frame hitch on phones in combat.
- While the screen is shown, hovering a NEW passive or equipping rebuilds the tray, and the tiles blink for a frame.
- `connections` keeps growing for the whole session. Each entry holds a closure that references a destroyed button.

**Fix:**
- Do not repaint the tray while hidden, and paint it on open (PlayIntro / showScreen).
- Skip a rebuild when nothing changed.
- Keep each tile's connection on its parts and disconnect it on rebuild. Do the same for rows.
```lua
type SkinParts = { Holder: Frame, Button: GuiButton, SkinId: string, Connection: any }
local traySignature = ""
paintSkins = function(animate: boolean)
	local id = currentItem()
	-- signature: item, page, shown skin, equipped skin, owned/new per skin
	local sig = (id or "") .. "|" .. skinPage .. "|" .. (if id ~= nil then skinOf(id) else "") .. "|" .. ...
	if not animate and sig == traySignature then return end
	traySignature = sig
	for _, parts in skinTiles do
		parts.Connection:Disconnect()
		parts.Holder:Destroy()
	end
	...
end
-- Refresh: if gui.Enabled then paintSkins(false) end
```
**Confidence:**
- Confirmed by reading: the rebuild path and the connection growth.
- Plausible: the hitch size. It was not measured.

## 5. MEDIUM: gamepad focus is lost on every tab change and every skin press
**Where:** `WeaponsScreen.lua:740-743` (buildRows destroys every row) and `:1257-1260` (paintSkins destroys every
tile). The skin tile's own Activated handler calls `previewSkinChange` → `paintSkins(false)` (`:1255`).

**Failure:**
- On a gamepad, A on a skin tile previews it, then destroys the very tile that holds `GuiService.SelectedObject`.
  The selection becomes nil, so the next D-pad press does nothing. You can't preview two skins in a row.
- LB/RB (`CycleTab` → `buildRows(true)`) does the same to a selected row.
- Any Refresh (point 4) also drops the selection from the tray.

PLAN §4.1: the D-pad moves through the list, the skins tray and the card.

**Fix:** remember what was selected, rebuild, then select the new copy.
```lua
local GuiService = game:GetService("GuiService")
local function reselect(list: { any }, key: string, value: string?, fallback: GuiObject?)
	if value == nil then return end
	for _, parts in list do
		if parts[key] == value then GuiService.SelectedObject = parts.Button return end
	end
	GuiService.SelectedObject = fallback
end
-- in paintSkins, before destroying:
local sel = GuiService.SelectedObject
local was: string? = nil
for _, parts in skinTiles do if parts.Button == sel then was = parts.SkinId end end
-- ... rebuild ...
reselect(skinTiles, "SkinId", was, if skinTiles[1] ~= nil then skinTiles[1].Button else nil)
-- same in buildRows with key "Id" and fallback self:GetDefault()
```
**Confidence:** confirmed by reading. It was not run on a pad.

## 6. MEDIUM-LOW: the default selection and the list order are frozen at the first Refresh
**Where:**
- `WeaponsScreen.lua:1598-1606`: `selected[...]` and `buildRows` run only when `first or #rows == 0`.
- Rows are never rebuilt on data changes; `paintRows` repaints them in place.

**Failure:**
- **First Refresh before the profile:** if it runs on `ProfileAdapter.empty()`, the screen opens on the Default
  loadout's AK, not on the real loadout's primary (PLAN §4.1). This happens when `apply` runs before PlayerDataSync,
  which is common on a slow DataStore load. The rows also stay in plain shop order, not owned first.
- **After a purchase:** the bought gun stays among the for-sale rows, after the guns you don't own, until a tab change.

**Fix:**
```lua
local loadedBefore = previousView ~= nil and previousView.Data.Source ~= "None"
local justLoaded = not loadedBefore and d.Source ~= nil and d.Source ~= "None"
if first or #rows == 0 or justLoaded then
	if justLoaded then table.clear(selected) end
	-- ... current first-time path ...
end
-- and after paintRows(): rebuild when the category's order changed
local order = table.concat(WeaponsModel.items(category, d, ctx), ",")
if order ~= rowsOrder then buildRows(false) end  -- rowsOrder set in buildRows
```
**Confidence:**
- Confirmed by reading: the code path.
- Plausible: the timing on a live server.

## 7. LOW: the purchase flood repaints whatever gun is shown
**Where:** `WeaponsScreen.lua:1630` sets `flood` 0.6 s after the purchase. `:919-926` lerps
`preview.Viewport.ImageColor3` to WHITE for 0.7 s, whatever is selected by then.

**Failure:** you buy the Shotgun and, within about 1.3 s, click the Sniper, which you don't own. The flood keeps
setting the colour to WHITE and ends on WHITE. The locked Sniper then shows in full colour, with no silhouette, under
its padlock until you select it again.

A second Refresh inside the 0.6 s wait also flashes the gun white, because paintLock runs before the flood starts.

**Fix:** remember the item in the flood and drop the flood when the selection changes.
```lua
flood = { Start = now, Item = id }
-- stepStage:
if f ~= nil and f.Item ~= currentItem() then flood = nil
elseif f ~= nil then ... end
```
**Confidence:** confirmed by reading.

## 8. LOW: BACK and Coins "+" get a second UIScale, and AddBtn's wobble is overwritten every frame
**Where:**
- `WeaponsScreen.lua:1670` `land(back, "Dot", 0.3)` and `:1521` `punch(add, 1.25, 3)`. Both are UiFx buttons that
  already have a `UiFxScale`. The binder's own comment at `:138` says such buttons must be wrapped.
- `stepMotions` (`:215-247`) then writes `add.Rotation` every frame for good, because motion entries are never
  removed while the button lives.

**Failure:**
- Only one of the two UIScales applies. So either BACK's landing or its hover/press scale is lost.
- After one NEED press, the Coins "+" no longer shows Common.wobble when pressed ("Buying coins - soon").

**Fix:** `wrap()` BACK and the two AddBtns like the other buttons and animate the holders, or punch
`find(gui, "Screen.Currency.Coins")` instead.
**Confidence:**
- Confirmed: the second UIScale and the rotation override.
- Plausible: the exact rendering effect.

## 9. LOW: PlayIntro's later landings are overwritten
**Where:** `WeaponsScreen.lua` PlayIntro:
- It lands the passive holders at 0.55, Title at 0.45 and the action button at 0.8 (`:1680-1683`).
- Then `paintCard(id, true)` (`:1695`) lands them again at 0.1, 0 and 0.3.

**Failure:** title, passives and the button arrive with the first wave, not on PLAN §6's timeline. It is cosmetic.

**Fix:** call `paintCard(id, false)` in PlayIntro, then keep only its own lands. Or give paintCard a delay offset.
**Confidence:** confirmed by reading.

## 10. LOW: a previewed skin stays after the screen is closed
**Where:** `previewSkin` (`WeaponsScreen.lua:1242`) is never cleared.

**Failure:**
- You preview a crate skin, press BACK and reopen WEAPONS. The gun still wears the locked skin, the ribbon says
  "PREVIEW …" and the button says "FROM … CRATE".
- The row renders use `skinOf()` too, so the row shows the previewed skin as well.

**Fix:** `table.clear(previewSkin)` at the start of PlayIntro, or in a binder `Open()` called by showScreen.
**Confidence:** confirmed by reading. Whether to keep the preview is a product choice; PLAN only says previewing never
changes the loadout.

## 11. LOW: feedback is shown even when the action was refused
**Where:**
- The Equip handler (`:1509` stamps EQUIPPED!).
- The passive toggle (`:1491` "X on: …").
- The pip handler (`:1450` "Loadout N selected").

**Failure:** while `profileReady()` is false, the controller shows "Your profile is still loading" and does nothing.
The binder then overwrites that notice and stamps success anyway.

**Fix:** let the actions return a boolean, for example `Equip/SelectLoadout/SetPassives -> boolean`, and celebrate
only on true.
**Confidence:** confirmed by reading.

## 12. LOW: passive overlays expire silently
**Where:** `LobbyController.lua:403-408` and the step (`:2146-2155`).

**Failure:**
- An unconfirmed passive edit stops counting after `Until`, but nothing repaints the screen or says "not saved".
  Loadout overlays do both.
- A request dropped by the rate limiter or lost in transit keeps showing as equipped until some other refresh.
- When a PassiveResult refusal arrives while a newer list for the same gun is still queued, the overlay is cleared
  but the queued list is still sent.

**Fix:**
- In the step, give expired passive overlays the same treatment as loadout overlays: drop them, rebuildData,
  refreshScreens, "Passive not saved".
- On a refusal, also `weaponsUi.PassiveSends[itemId] = nil`.

**Confidence:** confirmed by reading. Rare in practice.

## 13. LOW: smaller items
- `WeaponsScreen.lua:906` fires the surface splash only while `t < 0.02`, so it depends on frame rate. At 30 fps or
  lower (t ≈ 0.033 on the first Surface frame) there is no splash; at 144 fps there are two. Use a `Splashed` flag on
  the dive.
- `LobbyController.lua:926` and `:938`: `cycleSpecial` / `cycleSkin` are now dead top-level locals. Removing them
  frees 2 of the 200 slots.
- Hud setBadge: the first call with an unchanged count no longer returns early, because the initial badge has no
  `Alert` field (nil ≠ false). It restarts a "dry" animation on a 0 badge, which is invisible. Initialise
  `Alert = false, Raw = 0` in `badges[name] = {...}` (Hud.lua:405) to keep the old behaviour exactly.
- PLAN gaps, not bugs:
  - Pad X (equip/buy) and Y (cycle loadout) are not bound.
  - The pip notice lacks the 4 item names.
  - An equip shows no "Equipped in Loadout N".
  - On touch there is no hover, so a passive's NEW can only be cleared by tapping it, which also toggles it.
