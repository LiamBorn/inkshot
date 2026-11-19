# Audit findings: Client UI meta (42)

Source: the InkShot code audit (12 Nov 2026), findings.json. Each id is AREA#n. Line numbers are from the audit's read of the place on 12 Nov; re-check the live source before editing.

## client_ui_meta#1 [High] `UI.SplatWipe`:259 (with 191, 338)
- **What:** Every `SplatWipe.Play` builds a new droplet `Spray`. `finish` only clears it into that spray's own pool and then drops the spray, so up to 12 `Droplet` frames (each with a UICorner) stay in the `SplatDroplets` layer after each respawn, spawn or menu wipe.
- **Why:** Instances pile up for the whole session in a ScreenGui that never resets.
- **Fix:** Cache the spray per ScreenGui as `InkSplatter` does (line 152), or destroy it in `finish`.
- **Library page:** Library/Performance and debugging/Hunting Memory Leaks Step by Step

## client_ui_meta#2 [High] `AdminController.Banner`:117, 129; `PanelModel`:806-818; `AdminDashboardController.DashView`:781-783
- **Note:** for the server audit
- **What:** An admin's free text (announce, kick and ban reasons) leaves the client raw in 64-byte chunks, and the banner draws the server's `Text` and `From` for every player exactly as they arrive.
- **Why:** Text one player types and others see must be filtered on the server, failing closed. The client cannot do it.
- **Fix:** Confirm the server runs `TextService:FilterStringAsync` on every free-text argument before it reaches another player.
- **Library page:** Library/Skills/nighty-roblox-chat/SKILL

## client_ui_meta#3 [Medium] `Shared.Config.AdminDashboardConfig` (row "Rig Next Crate"); server `CrateService.CrateRoll`:82-88
- **Note:** for the server audit
- **What:** The admin command `craterig` passes a `rigTier` into the crate roll. A rigged roll does not follow the odds the Shop shows.
- **Why:** Crates are bought with gems, and gems are sold for Robux, so they are paid random items whose shown odds must be the real odds.
- **Fix:** Limit `craterig` to Studio and test places, log every use, and never let it touch a crate a player paid for.
- **Library page:** Library/Monetization and live ops/Paid Random Items and Odds Disclosure in Practice

## client_ui_meta#4 [Medium] `IC`:931-936, 719-722, 1005-1008
- **What:** After 10 s without an answer the client drops a pending open, use or equip and says "Try again". A late server "Ok" is then ignored as "Stale".
- **Why:** On a slow server the crates still open, the player presses OPEN x10 again and spends twice, and the first opening gets no show.
- **Fix:** Say "Still waiting", or keep the request pending until the next `PlayerDataSync` shows the count changed.
- **Library page:** Library/Skills/nighty-roblox-networking/SKILL

## client_ui_meta#5 [Medium] `ShopController.ShopView`:582
- **What:** A Robux button shows the catalog's `ListPrice` when the server sent no `PriceRobux`.
- **Why:** The button can show a price that differs from the real product price in Roblox's prompt. The Library says every price on screen comes from the product info at run time.
- **Fix:** Show the "no price" text (`ShopView.NoPriceText`, line 113) when the server gave none.
- **Library page:** Library/Skills/nighty-roblox-monetization/SKILL

## client_ui_meta#6 [Medium] `IC.InventoryScreenPages`:3829-3855, 3907; `IC.InventoryMotion`:422
- **What:** Crate odds are shown in one place only: the Shop's "BUY WITH GEMS" confirm. The Inventory's crate pop-up (OPEN x1 / x5 / x10) shows none, because `Pages.Contents` is false (removed on 11-11).
- **Why:** The Library asks for odds behind a labelled control on every purchase surface. The game's side: the Inventory only opens crates already owned, and the odds were shown before the gems were spent. Bundles or deals that contain a crate were not checked.
- **Fix:** Keep an "Odds" control on the crate pop-up, and check every way a crate can be bought.
- **Library page:** Library/Monetization and live ops/Paid Random Items and Odds Disclosure in Practice

## client_ui_meta#7 [Medium] `StarterGui.UI.Drafts` (folder)
- **What:** 20,159 of the 27,953 instances in `StarterGui.UI` sit in `Drafts`: about 70 parked old designs and raw imports with 63 enabled `Scaler` scripts. Per the `UiScreens` header the server moves the whole `UI` folder to `ReplicatedStorage.UITemplates`, so all of it is still sent to every client. Only direct ScreenGui children are cloned, so Drafts is never used at run time.
- **Why:** Join time and client memory on phones for instances no player ever sees.
- **Fix:** Export `Drafts` to `.rbxm` files and remove it from the place, or keep it in ServerStorage. Belongs in Audit/Cleanup candidates.
- **Library page:** Library/Production/Case Study - Instance Cleanup and Place Size

## client_ui_meta#8 [Medium] ScreenGui properties in `StarterGui.UI`; `PC.Missions.MissionsLayout`:127-131; `CrateController.CrateOverlay`:388-394; `IC.InventoryLayout`:138, 196, 219
- **What:** 24 of 27 screens use `ScreenInsets = DeviceSafeInsets` and `PassScreen` uses `None`; no code changes these. The Missions phone layout puts DAILY / RESET / BACK 14 px from the left edge of a `None` screen. The code-built crate overlay sets `IgnoreGuiInset` and no `ScreenInsets`. The Inventory layout uses a fixed 240 x 64 box for Roblox's top bar instead of `GuiService.TopbarInset`.
- **Why:** A button near the top-left can sit under Roblox's own buttons, and one near an edge under a notch or home bar. The Library says tappable UI uses `CoreUISafeInsets`; the game's side is that full-height panels may use the top band when nothing tappable is near the top-left.
- **Fix:** Check each screen on a notched phone; give `PassScreen` and the crate overlay a safe inset; read the top bar from `GuiService.TopbarInset`.
- **Library page:** Library/UI and UX/Safe Areas and Insets

## client_ui_meta#9 [Medium] `UI.UiFx`:219-235; module attribute `HonorReducedMotion = false`; `UI.Titles` (whole)
- **What:** Roblox's Reduce Motion setting is ignored game-wide. All the reduced-motion code exists but is switched off (a deliberate choice of 2026-10-12 per the header). `UI.Titles` has no reduced-motion path: `Looks.Glitch` re-randomises tears 20 times a second and `Looks.GoldVolt` flashes the name white.
- **Why:** Players who asked for less motion still get full-screen wipes, shakes and fast flashes on other players' heads.
- **Fix:** Decide on purpose. Suggested: honour the setting for full-screen wipes and title flashes.
- **Library page:** Library/UI and UX/UI Motion Language and Timing

## client_ui_meta#10 [Medium] `EC`:1307-1349 with 864-911
- **What:** A refused save or equip is only shown while the screen is open and unlocked. But the equip is sent by `lock()`, which locks and closes the screen in the same call, so the refusal arrives when the handler skips it.
- **Why:** The player spawns with a different loadout than the one on screen and gets no message.
- **Fix:** Show a HUD notice and the error sound for a refusal that arrives after the lock.
- **Library page:** Library/Skills/nighty-roblox-ui-code/SKILL

## client_ui_meta#11 [Medium] `EC.EquipSender`:80-87, 99-129; `IC`:1197-1211
- **What:** The pending save or equip is cleared before `send` and the result of the fire is ignored. The Inventory does the same with its batch of seen marks.
- **Why:** A failed send looks like a good one: the pick, or the "seen" marks, are lost with no retry.
- **Fix:** Clear the pending entry only when the fire succeeded.
- **Library page:** Library/Skills/nighty-roblox-networking/SKILL

## client_ui_meta#12 [Medium] `EC`:864-911 with `EquipSender`:99-139
- **What:** `lock("Spawn")` flushes and then runs the spawn action without checking `sender:Pending()`. With an empty token bucket (a player who picks faster than one per second) the equip goes out after the deploy request.
- **Why:** The server may spawn the player with the previous loadout.
- **Fix:** Delay the spawn until `Pending() == 0` (with a cap), or send the slots inside the deploy request.
- **Library page:** Library/Skills/nighty-roblox-networking/SKILL

## client_ui_meta#13 [Medium] `PC`:538; `QuestController`:371; `EC`:1450 (step 1250-1271); `IC`:1651-1654; `ShopController`:1916; `UpdateListController`:797-817; `AdminDashboardController`:341-354
- **What:** Seven controllers connect `Heartbeat` or `RenderStepped` once and never stop. Hidden, they still run every frame: Pass steps its binder and ink; Quests builds two closures and runs three pcalls; Equip does two `FindFirstChild` and about eight `GetAttribute` calls; Inventory runs a pcall and its mark queue; Shop rebuilds its whole view once a second; for admins the dashboard does about ten lookups and several writes.
- **Why:** Constant per-frame work and garbage during matches for menus that are closed. Each is small, but none ever stops, and they add up on phones.
- **Fix:** Connect on Shown and disconnect on Hidden; drive Equip's open check from attribute-changed signals.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_ui_meta#14 [Medium] `EC.EquipViewV5`:1088-1249; `IC.InventoryScreenPages`:5312-5623; `PC.Missions`:3647-3651, 3915-3921
- **What:** While shown, these binders redo their whole screen every frame even when nothing moves: Equip writes `Size` and `Position` on every card and calls `GetDescendants()` in prematch; Inventory re-applies all cards, wells and the pop-up with a pcall per card; Missions formats every count and the timer string each frame while a gamepad selection is on screen.
- **Why:** Layout work and garbage every frame; the Inventory's cost grows with the number of owned items.
- **Fix:** Write only on change; skip the apply pass when nothing is animating.
- **Library page:** Library/UI and UX/Virtualized Lists and Large Inventories

## client_ui_meta#15 [Medium] `UiScreens.Transitions`:74-98, 136-145
- **What:** A screen fade records and rewrites every descendant's transparency each frame, with no `Visible` check. `InventoryScreen` holds four looks (890 template descendants); three are hidden and are faded anyway.
- **Why:** Hundreds of property writes per frame on every menu open and close: a hitch risk on phones.
- **Fix:** Skip subtrees whose root has `Visible = false`.
- **Library page:** Library/Skills/nighty-roblox-performance/SKILL

## client_ui_meta#16 [Medium] `IC.InventoryScreenPages`:1576-1597, 2512-2517, 2608-2627
- **What:** The page wheel and swipe listen to global `UserInputService` events and never check `gameProcessed`. `SettingsScreen` and `MonetizationPackScreen` are not in the exclusive Menu layer, so scrolling or dragging on them also turns the Inventory pages underneath.
- **Why:** Input meant for the top screen changes the screen below.
- **Fix:** Ignore the input when it was processed and the pointer is not inside the `Pages` frame.
- **Library page:** Library/Skills/nighty-roblox-input/SKILL

## client_ui_meta#17 [Medium] `UI.InkSplatter`:308-381; `UI.GooWipe`:331-360; `UI.SplatWipe`:440-469; :131, :286, :360
- **What:** Three transitions share `InkSplatterScreen` but only partly cancel each other, and each disables the ScreenGui when it finishes. With the wipe art missing, `GooWipe` and `SplatWipe` never fire `Covered` or `Done`. A wipe that waits for `Release()` has no upper time limit.
- **Why:** A transition can be cut short or play invisibly; a caller waiting on a signal could hang; a missed release leaves the player behind a full-screen ink cover. Callers were not checked.
- **Fix:** One shared owner for the transition screen; fire both signals in a `task.defer`; add a `MaxHold` auto-release.
- **Library page:** Library/UI and UX/UI Motion Language and Timing

## client_ui_meta#18 [Medium] `UI.TeleportScreen` (whole file; 304-357)
- **What:** The module never listens to `TeleportService.TeleportInitFailed` and has no timeout; callers must set the "Retry" / "Failed" phase. While up, a RenderStepped loop does lookups, pcalls and a table each frame and clones the whole screen every 0.5 s.
- **Why:** A missed failure leaves an opaque screen up with every screen under it switched off. The callers are in the matchmaking part.
- **Fix:** Verify the callers; add a watchdog; re-snapshot only when the text changes.
- **Library page:** Library/Skills/nighty-roblox-teleport/SKILL

## client_ui_meta#19 [Medium] `AdminDashboardController.DashView`:1113-1128, 1397-1401, 1648-1658
- **What:** The per-frame attribute sync writes the old value back into a slider that is not being dragged (only toggles are protected). A gamepad D-pad step therefore sends the old value, and a mouse-dragged slider flicks back until the server answers.
- **Why:** The four admin sliders (speed, jump, fire rate) do not work from a gamepad.
- **Fix:** Mark the row optimistic in the drag-end and D-pad paths, as toggles do.
- **Library page:** Library/UI and UX/Gamepad and Console UX

## client_ui_meta#20 [Medium] `TitleController.OverheadTitles`:258-276; `LobbyTitle`:195-211; `TitleMount`:227-250
- **What:** When the renderer declines a title, a BillboardGui, frame and UIScale are created and destroyed again on every pass: 10 times a second in a match, per affected character.
- **Why:** Constant instance churn for a title id that passes `TitleConfig.IsTitle` but has no look.
- **Fix:** Remember the failure per entry; retry only when the title changes.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_ui_meta#21 [Medium] `UI.Titles.TitleRender`:316-334; `TitleText`:997-1081, 469, 111-184
- **What:** At "Lite" LOD each look's full `Draw` still runs. Inferno, Glitch and TidalWave are always in per-letter mode (about 100 TextLabels and 80 UIStrokes for a 20-character Inferno name); TidalWave rebuilds a 20-stop gradient per letter 15 times a second. Measuring a name makes one yielding call per character, and the layout cache is never trimmed.
- **Why:** Thick text strokes are among the most costly UI on phones, and an overhead title exists per visible player.
- **Fix:** Skip effects at Lite; word labels for rows and Lite; one gradient per flush; share one measure per name; cap the cache.
- **Library page:** Library/Skills/nighty-roblox-performance/SKILL

## client_ui_meta#22 [Medium] `PC.Missions`:2922-2961, 442-455
- **What:** RESET's `Sending` flag is cleared only by the server's answer (Claim has a 4 s timeout). The size and input-type handlers re-lay out all 27 cards with no "is shown" check.
- **Why:** One lost answer disables RESET for the session; switching between gamepad and keyboard in a match re-lays out a hidden screen.
- **Fix:** Give Reset the Claim timeout; return early when hidden.
- **Library page:** Library/Skills/nighty-roblox-networking/SKILL

## client_ui_meta#23 [Medium] `UI.UiFx`:1533-1538
- **What:** `UiFx.Shine` starts a tween that repeats forever and stops only through the returned handle; a second shine on the same target does not cancel the first tween.
- **Why:** An endless tween on a destroyed gradient if a caller drops the handle. Callers not checked.
- **Fix:** Cancel on `overlay.Destroying`; one shine per target.
- **Library page:** Library/Roblox docs/Cleaning up connections

## client_ui_meta#24 [Medium] `EmoteController.EmoteWheel`:156-167
- **What:** The six wheel options are sized from a 150 x 64 px design; on a phone they draw at about 55-70 x 22-30 px with no enlarged hit area.
- **Why:** Below the 44 px tap minimum.
- **Fix:** A larger touch layout, or a 44 px hit area per option.
- **Library page:** Library/Skills/nighty-roblox-ui-code/SKILL

## client_ui_meta#25 [Medium] `UiScreens`:424-433, 492-503
- **What:** `WaitFor` polls every 0.1 s although `Bound` / `Ready` signals exist. `Show(name)` before the screens are bound returns false and drops the request.
- **Why:** A controller that shows its screen early ends with no screen and one log line.
- **Fix:** Wait on the signals; queue an early `Show`.
- **Library page:** Library/Skills/nighty-roblox-architecture/SKILL

## client_ui_meta#26 [Medium] `PC`:839-859; `PC.Missions`:2627
- **Note:** not verified
- **What:** When Missions is the bound design nothing hides the older `Screen` frame; only `SoonMinimal.bind` hides it.
- **Why:** If the Minimal style is ever switched off while `PassScreen` still holds a visible `Screen` frame, two designs draw on top of each other.
- **Fix:** Hide `Screen` whenever Missions is bound.
- **Library page:** Library/Skills/nighty-roblox-ui-code/SKILL

## client_ui_meta#27 [Low] Player attribute `IsAdmin`; `Shared.Config.AdminDashboardConfig`; `AdminController.NameTags`:142-146
- **What:** The admin gate is a replicated Player attribute, so every client can see who is an admin and which powers are on. 58 command names with argument templates replicate to everyone. Setting the attributes on your own client switches on the long-range name tags (data the client already has).
- **Why:** Fine if the server checks the sender on every call, as the Library allows ("ship the code, not the risk"); it still tells exploiters exactly what to try.
- **Fix:** Tell each admin through a per-player remote; keep the dashboard config with the server-given screen.
- **Library page:** Library/Performance and debugging/Gated Tester Commands and Debug Panels

## client_ui_meta#28 [Low] `AdminDashboardController.HudEntry`:80-81, 123-124, 221-333; `DashView`:1303-1309, 1622-1630
- **What:** For admins: once a second two recursive `FindFirstChild(name, true)` searches of the whole PlayerGui, and per-frame `GetDescendants` calls while the dashboard is open.
- **Why:** Admin clients only.
- **Fix:** Look the two ScreenGuis up as direct children; cache references.
- **Library page:** Library/Skills/nighty-roblox-performance/SKILL

## client_ui_meta#29 [Low] `UI.Titles.TitleRender`:269-290; `Looks.Inferno`:38-84; `Looks.ShadowAura`:125-198
- **What:** Two looks put real instances on the character (a ParticleEmitter; 3 Beams and 6 Attachments). The renderer removes them only when its caller sends LOD "Off", `SetWorld` or `Destroy`; it has no cleanup of its own. Today `TitleController` destroys the render when the entry is released.
- **Why:** Any new caller that just stops stepping would leak particles and beams.
- **Fix:** Hook `root.Destroying` to `Destroy` inside `TitleRender.new`.
- **Library page:** Library/Roblox docs/Cleaning up connections

## client_ui_meta#30 [Low] `UI.MinimalKit`:985-989, 1056-1079, 934-944
- **What:** Every `reveal`, `fxButton`, `fxCard` and `fxToast` registers a per-step function that is never removed; a reveal re-applies the transparency of every descendant each step even at rest. Chip, tab and hint widths are guessed from the byte length of the text.
- **Why:** Per-frame writes while a minimal frame is stepped; wrong widths for non-ASCII text.
- **Fix:** Skip the apply when the value did not change; measure text.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_ui_meta#31 [Low] `Client.Crates.CrateShow`:958-1059 with `CrateController`:467-474; `CrateReveal`:294-306
- **What:** The show handle has no `SetLod`, so the controller's Full / Lite switch never reaches a running show and the "3 Full at most" budget can be exceeded. Each visible card writes its offset and stroke every frame.
- **Why:** A far show that started Full stays Full.
- **Fix:** Add `SetLod`, or drop the unused branch.
- **Library page:** Library/Skills/nighty-roblox-performance/SKILL

## client_ui_meta#32 [Low] `CrateController.CrateOpenScreen`:754-757; `IC.Flow`:678, 692
- **What:** The coin chip counts up to the passed-in coins plus the sum of the server's refunds (a client-side sum shown as the balance). Unknown refusals show "Nothing was spent", which the client cannot know.
- **Why:** Display only, but both can be wrong for a moment.
- **Fix:** Use the balance from the server's answer; use a neutral refusal line.
- **Library page:** Library/Skills/nighty-roblox-ui-code/SKILL

## client_ui_meta#33 [Low] `EC`:864-1108; `IC.InventoryScreenPages`:308-399, 462-569, 693-783, 1123-1298; `IC.InventoryModel`:472-1322
- **What:** Rollback and stand-in code inside live modules: about 250 lines of v1 paths in `EquipController` (including the only place where the client rolls a random item, dead with V5), about 600 lines of stand-ins in the Pages binder, and view-model code for the old looks.
- **Why:** Dead code that looks live; duplicated numbers that can drift; a broken sibling module is hidden by a silent fallback.
- **Fix:** Delete with the old binders after the rollback window.
- **Library page:** -

## client_ui_meta#34 [Low] `EC.EquipViewV4`:89-140; `IC.InventoryScreenPages`:149-157, 435; `IC.InventoryModel`:171-193, 1128-1144; `CrateController.CrateOpenModel`:45-50; `ShopView`:232-248, 1081-1160
- **What:** Per-item pictures, sizes, rarity fallbacks, crate icons (three copies), card colours (two copies) and old fallback price tables are hard-coded in UI modules.
- **Why:** A new weapon or crate needs edits in several UI files; old plan prices sit in client code.
- **Fix:** Move into `ItemCatalog`, `CrateConfig` and `ConsumableConfig`.
- **Library page:** -

## client_ui_meta#35 [Low] `IC.InventoryScreenPages`:132, 4986-4988; `IC.Flow`:748, 221; `EquipSender` buckets; `AdminDashboardController`:90-103
- **What:** Server rate limits and size limits are copied by hand into client code.
- **Why:** If a server limit changes, requests start being refused part-way with no error.
- **Fix:** Read the limits from the shared `Remotes` declarations.
- **Library page:** Library/Skills/nighty-roblox-networking/SKILL

## client_ui_meta#36 [Low] `EC.EquipViewV5`:412-566, 1022-1049; `MinimalKit`:699-704
- **What:** The live equip design has no on-screen Back button (Back is Backspace or pad B in join mode). "Phone" is decided only by screen height below 500 px.
- **Why:** A possible dead end on touch (check the lobby part); a small PC window gets the phone layout.
- **Fix:** Confirm a visible way back; combine size with `UserInputService.PreferredInput`.
- **Library page:** Library/UI and UX/Responsive UI for Phone Tablet Console and PC

## client_ui_meta#37 [Low] `PC.Missions`:2667-2697, 790-793, 63; `QuestController.QuestPanel`:571; `QuestToast`:596-609
- **What:** `Hidden()` never clears the job list (a "close" job can run at the next open). Gamepad hints use Xbox letters and colours. `Tiers = 19` is a client constant. The panel shows "Done!" from its own arithmetic. A finished daily mission's banner prints "<coins> Coins" before anything was paid.
- **Why:** Small display mistakes.
- **Fix:** Clear jobs on hide; take glyphs from `Shared.Input.Glyphs`; build rows from the server's track; word the banner "Reward: N".
- **Library page:** Library/UI and UX/Gamepad and Console UX

## client_ui_meta#38 [Low] `UiScreens.ScreenPolicy`:98-106, 161-164; `UiScreens`:309-320
- **What:** Unknown screens all get DisplayOrder 31; `GamemodesScreen` and the code-built crate overlay both use 45. If the server did not move the templates, the client waits 20 s before it falls back.
- **Why:** Undefined draw order; 20 s with no UI in the fallback case.
- **Fix:** Warn for unknown names; move one of the two; check `StarterGui.UI` first.
- **Library page:** Library/Skills/nighty-roblox-ui-code/SKILL

## client_ui_meta#39 [Low] `EmoteController.EmoteWheel`:102-257; `AdminController.PanelView`; `CrateController.CrateOverlay`; `UI.SoonBubble`:136-202; `UI.MinimalKit`; `UI.Titles` (all); `EC`:518-572
- **What:** Whole pieces of UI are built with `Instance.new`: the emote wheel, the admin bar, the crate overlay, the "Soon!" bubble, every Minimal frame, every title, the equip backdrop dim.
- **Why:** The house rule says script the creator's frames. The wheel also gets none of the kit (hit areas, sounds, scaling).
- **Fix:** Design the wheel and the bubble as frames; record titles and the "temp" Minimal kit as deliberate exceptions.
- **Library page:** Library/Skills/nighty-roblox-ui-code/SKILL

## client_ui_meta#40 [Low] `UI.UiPreload`:494-506; `UI.UiFx`:364, 408; `UI.Titles.TitleRender`:260-266; `TitlePainter`:56-74; `ShopController`:282-295; `UpdateListController`:199-207, 357-585
- **What:** Small lifecycle items: two connections per combatant record kept until `Stop`; drip tweens connect `Completed` without `Once`; a look that errors leaves a mixed style; a missing `TitleTextures` or a failed `LobbyController` require is cached for the session; a 3 s per-frame poll for the wipe phase; `MarkSeen` called three times per close.
- **Why:** Slow table growth; one early load problem degrades a feature until rejoin.
- **Fix:** Disconnect on `ChildRemoved`; retry failed lookups; call `MarkSeen` once.
- **Library page:** Library/Roblox docs/Cleaning up connections

## client_ui_meta#41 [Low] Old binders: `EquipViewV1`:742, 751; `EquipViewV2`:828; `EquipViewV3`:1217-1236; `InventoryScreenFinal`:2112-2141, 3388-3698; `InventoryScreenV1`:1657; `InventoryScreenMin`:1930
- **What:** Not live. If a look were switched back: connections that grow with every row rebuild, per-frame lookups, a full page rebuild with a ViewportFrame per crate on every open, and in `InventoryScreenFinal` "+" and SHOP buttons that only say "Soon".
- **Why:** Matters only for a rollback.
- **Fix:** Delete with the rollback window, or fix before switching back.
- **Library page:** -

## client_ui_meta#42 [Low] Studio `DevBridge` BindableFunctions in 13 controllers (`ShopController`, `EquipController`, `PassController`, `QuestController`, `MissionsController`, `UiScreens`, `EmoteController`, `InventoryController`, `CrateController`, `UpdateListController`, `AdminController`, `AdminDashboardController`, `TitleController`) and their spec hooks
- **What:** Each bridge is created only when `RunService:IsStudio()`, so none exists in a live game. The code (fake results, fake days, a local crate roll, "press any button") still ships to every client, and public spec hooks such as `SetFakeData` are callable live.
- **Why:** Readable by exploiters; only local display can be faked.
- **Fix:** Move to a dev-only module that is not shipped.
- **Library page:** Library/Performance and debugging/Gated Tester Commands and Debug Panels
