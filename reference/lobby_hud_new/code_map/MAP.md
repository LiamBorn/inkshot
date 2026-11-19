# Lobby HUD code map (for the LobbyHUDNew swap)

Mapped 2026-10-19 from the WIP place (Studio `afe0ba5c-…`, Edit mode), read-only. Sources were pulled as exact
copies (byte count and checksum checked) and read locally. Line numbers are the real script lines. The final
checksum pass matched the first one, so nothing changed while this was read. No playtest was run.

The "live" lobby is the ScreenGui `StarterGui.UI.LobbyScreen`, which is Figma LobyHUD 708:146, live since 2026-10-12.
Short names used below:
- **LC** = `Client.Controllers.LobbyController`
- **LS** = `LC.Screens.LobbyScreen`
- **Hud** = `LS.Hud`
- **Motion** = `Hud.Motion`

---

## 0. The live template today

- **ScreenGui settings:** `Enabled=false`, `IgnoreGuiInset=true`, `ScreenInsets=DeviceSafeInsets`, `ZIndexBehavior=Sibling`,
  `ResetOnSpawn=false`.
- **ScreenGui attributes:** `DesignWidth=1920`, `DesignHeight=1080`, `Figma="708:146 LobyHUD"`, `FigmaNode`,
  `LiveSince="2026-10-12"`, `LobbyHudL1="2026-10-12"`. There is **no** `Version` / `Style` / `Layout` / `Enabled`
  attribute.
- **Size:** 281 descendants. Every GuiObject is anchored at 0.5, 0.5 (LobbyHud.spec checks this).
- **Attributes on parts:**
  - 57 UIStrokes, all with `BaseThickness`;
  - 5 UIShadows (`BaseBlur` / `BaseOffset` / `BaseSpread`);
  - 48 `FitLine` labels;
  - 6 `ShineMask` attributes (SPAWN Body plus the 5 hotbar Bodies);
  - `PrevText="Loadout"` on the LoadoutBtn title, which reads **"Weapons"** now;
  - 9 `NCD_Id`.
  - Nothing is marked `LobbyRuntime`.

Positions are in design pixels (1920x1080), centre points:

| Part | Centre / size | Notes |
|---|---|---|
| `Screen` | full screen | Frame, the fitTopbar root |
| `Screen.SpawnBtn` (ImageButton) | (960, 842), 350x159 | children `Blob{Bubble1-6, Body[ShineMask], Rim, Swirls, Shine}`, `Title{Text,Shadow}`, `Keycap{Key, UIGradient, UICorner, UIStroke, UIShadow}` |
| `SpawnBtn.Keycap` | at the button's (0.84, 0.09) | "F"; a copy of the match HUD keycap, tilted −8° (`build_l1.lua`) |
| `Screen.Hotbar` | (959, 992), 915x139 | `Plate` (ImageLabel) + `Categories.{Loadout,Inventory,Shop,Gamemodes,Pass}Btn` |
| each hotbar `…Btn` (ImageButton) | | `Blob{Bubble1-4, Body[ShineMask], Rim, Swirls}`, `Icon`, `Title{Text,Shadow}`, `Badge{Dot, Count}` |
| `Screen.Currency` | (200, 987), 330x148 | `Gems` (top) / `Coins` (bottom). Each row has `Bar{Outline}`, `Counter{Text,Shadow}`, `Icon`, `AddBtn{Shine, Icon, Outline}`. **AddBtn is on the LEFT** of each row (x 0.07 of the row). |
| `Screen.Players` | (1693, 200), 355x243 | `Heading{Plate, Title, Trophy}`, `Row1-6{Plate, PlayerName, Score}` |
| `Screen.Scrim` | y 760 → 1080, full width | Frame + UIGradient, ZIndex 0 |
| `Screen.LobbySettingsBtn` | (1428, 110), 85x88 | `Drip`, `Face`, `Hover`, `Pressed`, `Gear` (the "⚙" TextLabel) |

The figure the user designed is at `reference/lobby_hud_new/figma/lobbyhudnew.png`.

---

## 1. Binder contract

### 1a. How the dispatcher picks a binder: `LS.new` (LobbyScreen.lua:147-151)

```lua
local screen = gui:WaitForChild("Screen", 5)
if screen ~= nil and screen:FindFirstChild("Hotbar") ~= nil then
	return require(script.Hud).new(gui, actions, closeArt) :: any -- (2026-10-12) the LobyHUD design
end
```

- The rule is **structural only**. It checks for `Screen.Hotbar` and reads no attribute.
- Any other screen falls through to the Group 367 / 315 binder (`LS` lines 152-720). That binder reads
  `Screen.SideButtons`, `Screen.BottomPlates.{Orange,Lime,Purple}Plate` (`Pill.PressF`, `Title`, `Plate`) and
  `Screen.Currency`.
- The old binder is what makes the parked `Drafts.LobbyScreen_Group367` and `Drafts.LobbyScreen_Group315` rollbacks work.

### 1b. The interface

`LS.Binder` is declared at LobbyScreen.lua:44-59:
- fields: `Gui`, `Spawn`, `Vote`;
- methods: `SetSpawn(state, enabled, prompt)`, `SetVote(shown, text?)`, `SetCurrency(coins, gems?)`,
  `SetHints(settingsKey)`, `Notice(text?, kind?)`, `PlayIntro()`, `PlayExit()`, `EnsureRest()`, `GetDefault()`,
  `Inspect()`, `Destroy()`.

`Actions` is declared at LobbyScreen.lua:36-42: `Open(screen)`, `Deploy()`, `Settings()`, `Soon(button, what)`,
`Vote?()`.

Hud adds these on top of that interface. LC checks for each one before calling it:

| Extra | Where it is defined (Hud.lua) | How LC uses it |
|---|---|---|
| `SetBadge(name, count)` | 1534 | LC 1240-1248 (Shop); LC 2858-2864 (Inventory, through pcall) |
| `SetAlert(name, on)` | 1540-1550 | LC 526-534 (Loadout "!") |
| `SetOwned(owned)` | 1552-1572 | LC 518-520, 2488-2490 |
| `CanQueue = true` (field) | 1404 | LC 2059 (`routingContext.SpawnQueue`) |
| `SetRoster(entries)`, `Step(t)` | 1574, 1633 | **specs only**. Hud steps itself with its own RenderStepped loop (1387-1393) and reads the Players service itself (842-887). |

### 1c. Every call LC makes on `lobbyBinder` (LobbyController.lua)

| Call | Lines |
|---|---|
| `LobbyScreen.new(gui, actions, closeArt)` | 2476-2486 |
| `SetCurrency(data.Coins, nil)` (gems always nil) | 517 (refreshScreens), 604 (showScreen), 2487 (bind) |
| `SetOwned(data.Owned)` | 518-520, 2488-2490 |
| `SetAlert("Loadout", alert)` | 526-534 |
| `GetDefault()` | 560 (defaultFor), 776 |
| `PlayIntro()` | 636 (showScreen), 2767 (the loading screen's Revealing) |
| `PlayExit()` | 684 (startSplatter), 2634 (a late bind while exiting) |
| `EnsureRest()` | 768 |
| `SetSpawn(p.Spawn, p.SpawnEnabled, InputRouting.spawnPrompt(device, padStyle))` | 771 |
| `SetVote(p.Vote, voteText())` | 774, and every frame while a vote shows (2186-2189) |
| `Notice(text, kind)` | 436 (soon), 468 ("The vote is over"), 779 (flow notice, "Error"), 862 (profile loading), 1080 ("Next map: …", "Good"), 1099 (loadoutNotice), 1288 (overlayNotice) |
| `SetBadge("Shop", n)` | 1248 (refreshLobbyEntry) |
| `SetBadge("Inventory", n)` | 2862 (WireInventoryBadge) |
| `SetHints(InputRouting.keyText("Settings", device, padStyle))` | 2170 (refreshDevice) |
| `Inspect()` | 2350 (DevBridge "State" → `Lobby`) |
| `.Spawn` | 2084-2089: F / pad X → `UiFx.Activate(Spawn)`, or `deploy()` when there is no Spawn |

`Destroy()` is never called in the live game.

The `actions` table at LC 2476-2486:
- `Open = dispatch({Kind="Open", Screen})`
- `Deploy = deploy`
- `Settings = openSettings(true)`
- `Soon = soon`
- `Vote = reopenVote`
- `closeArt` = `WeaponShopScreen.Screen.CloseBtn` (LC 2474-2475). **That part no longer exists** (checked), so `closeArt` is nil.

### 1d. What Hud reads from the template, and what happens when a part is missing

- **`Screen`: required.** Hud runs `WaitForChild("Screen", 5)` (Hud:120) and later reads `screen.AbsoluteSize` (Hud:427).
- **Everything else is optional.** Parts are found with `Common.find`, and every use checks for nil:
  - `track()` returns nil for a missing part;
  - `bind(nil)` does nothing;
  - `SetCurrency` skips a row with no `Counter`;
  - a missing keycap means no key is shown.

The paths Hud reads:

| Area | Paths | Hud.lua lines |
|---|---|---|
| SPAWN | `SpawnBtn`, `.Blob`, `.Title`, `.Blob.Body` (attribute `ShineMask`), `.Blob.Swirls`, `.Keycap`, `.Keycap.Key`, `.Blob.Bubble1-6` (5 and 6 are the drips; each gets 2 hidden `FallingDrop` copies) | 200-219, 566-585 |
| Hotbar | `Hotbar`, `Hotbar.Plate`, `Hotbar.Categories.<Name>Btn` with `.Blob`, `.Blob.Body` (ShineMask), `.Blob.Bubble1-4`, `.Icon`, `.Title`, `.Badge`, `.Badge.Count`. Names come from `Motion.Buttons = {Loadout, Inventory, Shop, Gamemodes, Pass}` (Motion:48). | 221-280 |
| Currency | `Currency`, `Currency.{Gems,Coins}` with `.Icon`, `.Counter`, `.AddBtn`, `.AddBtn.Icon`, `.AddBtn.Shine` (the shines), `.Bar.Outline` (its UIStroke flashes) | 282-302, 786-797 |
| Players | `Players`, `.Heading`, `.Heading.Trophy`, `.Row1..6` with `Plate`, `PlayerName`, `Score`. A runtime `YouRing` UIStroke is added on each `Plate`. | 304-366 |
| Gear | `LobbySettingsBtn`. If it is missing **and** `closeArt` exists, a clone of the close art is used at (1428, 110). Since `closeArt` is nil today, no gear would appear. | 368-384 |

- **Never read by code:**
  - `Scrim`, `Blob.Rim`, `Badge.Dot`, `Heading.Plate` / `.Title` (template art only; specs pin some of them);
  - Hud's header comment (Hud.lua:25) mentions `Scrim`, but no code line touches it.
- **Label convention:**
  - `Title`, `Counter`, `PlayerName`, `Score` and `Count` are written with `Common.setLabel`, which handles a Frame
    holding `Text` + `Shadow` TextLabels or a bare TextLabel;
  - `setColor` only recolours the `Text` child (Hud:183-191).

### 1e. Runtime parts Hud adds to the clone

All are marked `LobbyRuntime`:
- `LobbyMotion` UIScale on each inner part;
- `YouRing`, `InkBurst`, `HoverShine`, `FallingDrop`;
- `LobbySettingsHint` (the "K" under the gear);
- `LobbyNotice`, from `Common.notice` at (0.5, 712/1080), ZIndex 40;
- the droplet layer `LobbyInkFx`, which is placed on the **ScreenGui**, not on `Screen` (Hud:422-425), so that
  `fitTopbar` does not switch to its Root mode.

LC also adds `Screen.LobbyBundleBtn` (§6).

---

## 2. What each button does today

How `Soon` works (LC `soon`, 427-442):
- the button shakes (`Common.wobble`, Common:268-289; skipped under reduced motion);
- the notice line shows `"<what> - coming soon"` while the lobby screen shows.

All Hud buttons use `UiFx.Button(…, {HoverScale=1, PressScale=1, SelectionRing=false})` (Hud:603-613), because Hud
draws the hover and press looks itself.

| Button | Hud handler | Path in LC / the flow | Screen that opens |
|---|---|---|---|
| **LoadoutBtn** (title "Weapons") | 658-662: press FX, `loadoutSeen()` (clears its badge), `actions.Open("Loadouts")` | LobbyFlow.open 234-244. `ScreenNames.Loadouts = "WeaponsScreen"` (LobbyFlow:90-96). | **WeaponsScreen**. The dispatcher `LC.Screens.WeaponsScreen` (lines 21-33) picks **WeaponsScreenV2** (InkShot Loadout) when the gui `Version="LoadoutV2"`. Plays the OpenWipe. |
| **InventoryBtn** | 667-670: `Open("Inventory")` | LobbyFlow 245-252, which maps to `"InventoryScreen"` | **InventoryScreen** (InventoryController binds it). OpenWipe. |
| **ShopBtn** | 663-666: `Open("Shop")` | LobbyFlow 253-266 (mode "Shop") | **WeaponShopScreen** (Group 364). OpenWipe. |
| **GamemodesBtn** | 680-691: while a vote shows, `actions.Vote()`; otherwise `Soon("Game modes")` | `reopenVote` (LC 463-470) → `UIController:ReopenVote` (UIController:274-277) → `MatchHud.ReopenVote` (MatchHud:1566-1575) clears `_closedVote`. If that fails: Notice "The vote is over". | The map vote panel (**MapVotingScreen**) only while a vote runs under the lobby. Otherwise nothing ("Game modes - coming soon"). **Yes, Gamemodes is the vote**, but only during a vote. |
| **PassBtn** | 671-679: `Soon("Pass")` | soon | Nothing ("Pass - coming soon"). Pass does nothing else. |
| Gems **AddBtn** | 692-702: 4 droplets, then `Soon("Gems")` | soon | Nothing ("Gems - coming soon") |
| Coins **AddBtn** | same | soon | Nothing ("Buying coins - coming soon") |
| **LobbySettingsBtn** | 757-771: `UiFx.Button(settings)` → `actions.Settings()`; adds the K hint label | `openSettings(true)` (LC 974-989): toggles `UIController:OpenMenu("Settings")` | **SettingsScreen** (InkShot settings through the menu facade). Settings layer, OpenWipe, and the lobby stays under it. |
| **SpawnBtn** | 738-755 | §4 | **EquipScreen** first, then the deploy wipe |
| `LobbyBundleBtn` (runtime chest, LC) | LC 1940-1946 | `showroomEntry("Lobby")`, else `soon(button, "Bundles")` | **MonetizationPackScreen** (the bundle card) |

**Keys.** One ContextActionService action, `"Inkwave.Lobby"`, at priority 3050 (LC 136-137):
- bound once at Start (`bindInput`, LC 2149-2157 / 2786) and **never unbound** (only `CARD_ACTION` is, LC 1381);
- the key table is InputRouting.lua:32-39 and the gate is `allowed` at 55-74;
- the handlers are LC `runAction` 2065-2128 and `onAction` 2130-2147.

| Key | Action | When it is allowed |
|---|---|---|
| F / pad X | Deploy | Screen is "Lobby", and `SpawnEnabled` **or** `SpawnQueue`; settings closed; not busy (busy = deploying, the card, or the room). Blocked while the join loading screen is up (LC 2066-2068). Over the bundle card it closes the card first (2069-2079). It runs `UiFx.Activate(lobbyBinder.Spawn)`, so it looks and sounds the same as a click. |
| K / pad Start | Settings | Whenever not busy, **in the lobby and in a round**. Start only opens, never toggles (2138-2145). On a gamepad, `GuiService.MenuOpened` also opens settings (2721-2726). K is a reserved, non-rebindable key (KeyBinds:31). |
| Backspace / pad B | Back | Loadouts, LoadoutEdit, Shop, Inventory |
| Q / E, LB / RB | TabPrev / TabNext | Shop, Loadouts, Inventory |
| R / pad Y | Skin | Shop, LoadoutEdit |
| Esc | never bound | Roblox menu |

- `]` (admin dashboard) is a separate `UserInputService` handler (AdminDashboardController:9, 459).
- Walking and the camera belong to LobbyWalk.
  - A drag only turns the camera when the input was not processed by the GUI (LobbyWalk:1087-1101).
  - So an Active full-screen frame in the template would block drag-to-look.

---

## 3. Badges

| Badge | Count source | Who calls |
|---|---|---|
| **Loadout** | Item/skin pairs that are not in the session baseline. The baseline is the first `SetOwned` of the session (Hud:1552-1572), so it resets on rejoin. Pressing Loadout clears it (`loadoutSeen`, 643-646). | LC `refreshScreens` 518-520, `bind` 2488-2490 |
| Loadout "!" | While the count is 0, `SetAlert("Loadout", any WeaponsModel.alert(cat, data, ctx))` makes the badge show **"!"**: an affordable gun, a new skin or a new passive. It is stored as the gui attribute `BadgeAlert<Name>` (Hud:1540-1550, 621-626). | LC 526-534 |
| **Inventory** | `InventoryController.BadgeChanged` → `Flow.badge(state)` = every unopened crate + each consumable marked NEW with count > 0 (InventoryController.Flow:344-356) | LC `WireInventoryBadge` 2849-2872 (called at Start 2789) |
| **Shop** | Bundles on sale (`bundleOnSale`) that are `BundleCatalog.isNew` and not owned | LC `refreshLobbyEntry` 1237-1249 (runs from `syncStore` 1266-1275) |
| **Gamemodes** | Only while a vote shows: the vote's seconds (`SetVote(true, "12s")` writes the digits into `Badge.Count`, Hud:1459-1467). There is no `SetBadge` caller otherwise. | LC 774, 2188 |
| **Pass** | No caller, so it is always hidden | — |

How a badge looks (Hud `setBadge` 615-641, step 1195-1248):
- **Count 0:** the badge "dries" away (`Motion.dry`) and then `Badge.Visible = false`.
- **First count:** it pops in (`Motion.dot`).
- **Count changes:** it punches to ×1.22 and stamps the new number.
- **Over 9:** shows **"9+"**.
- **Count rises:** 3 red droplets.
- **Nudge:** one visible badge nudges (×1.16) every 6 s.
- **Before the first Step:** the template's authored "2" shows, then it is hidden.

---

## 4. The SPAWN flow

**States** come from `LobbyFlow.present` (LobbyFlow:390-401):

| State | When |
|---|---|
| `"Off"` | not in the lobby |
| `"Spawning"` | a deploy is not idle |
| `"Loading"` | phase is Loading **or Voting** |
| `"Waiting"` | phase is Results |
| `"Ready"` | otherwise |

`SpawnEnabled = LobbyFlow.canSpawn` (184-191). It requires all of:
- lobby active;
- screens bound (Ready);
- not deployed;
- deploy idle;
- the lobby is the top screen;
- phase is nil or Round.

The lobby screen itself is hidden during Results / Voting unless the player asked for the lobby (the LOBBY button or
the vote's X; `screensHidden` 174-177).

**Hud `SetSpawn`** (1406-1439):
- **Title:** `SPAWN`, or `SPAWNING...` while Spawning or queued. Each change stamps the title.
- **Keycap:** shows the key parsed from `"Press X"` (`keyOfPrompt`, 113-116). It hides on touch (`"Tap to Spawn"`),
  while Spawning, and while queued.
- **Shine:** on unless Spawning or queued.
- **Attributes:** sets `SpawnState` and `SpawnQueued` on the button.

**A press** (Hud 738-755):

| Situation | Result |
|---|---|
| Spawning or already queued | Ignored. The button is never greyed out. |
| `Ready` and enabled | `deployNow` (726-737): burst, 10 lime droplets, `actions.Deploy()` |
| Loading / Waiting / Ready-but-disabled | **Queued**: title `SPAWNING...`. When `SetSpawn("Ready", true)` arrives, `deployNow` runs (deferred). |

**`InputRouting` SpawnQueue:** `routingContext` (LC 2053-2063) sets
`SpawnQueue = lobbyBinder.CanQueue == true and p.Spawn ∈ {Loading, Waiting}`, so F / X are taken between rounds.

**`deploy()`** (LC 795-848):
1. While the join loading screen is up (`LoadingUp()`), return.
2. **The EquipScreen comes first.** Unless the call came back from the frame (`EquipPassed`):
   - if `EquipController:IsOpen()`, call `equip:Confirm()`, which locks and deploys with the picks;
   - otherwise call `equip:OpenJoin({Spawn = …})` and return.

   So the first SPAWN / F opens **EquipScreen** (LoadoutSelect, EquipViewV3). The frame then:
   - deploys by itself 0.6 s after the last pick (`AutoDeployDelay`, EquipController:117, D4);
   - or deploys when the **lobby's** SPAWN / F is pressed again: `Confirm` → `lock("Spawn")` → `actions.Spawn`
     sets `EquipPassed = true` and calls `deploy()` again (LC 816-832).
3. Then `LobbyFlow DeployPressed`, then `fire("RequestDeploy", {LoadoutIndex = EquipIndex or data.Selected})`
   (840-847).

Without the frame (the module is missing, its `Enabled` / `Join` attributes are false, or there is no profile yet),
SPAWN deploys at once.

**`OwnSpawn`** is a gui attribute on `StarterGui.UI.EquipScreen`, currently `false`:
- with it false, the frame's own SPAWN is hidden at join (EquipViewV3:15-18, 1733-1738);
- the **lobby's** SPAWN, under the EquipScreen, is the deploy button. EquipScreen sits on the Popup layer at
  DisplayOrder 53; the lobby is at 40.
- Other EquipScreen attributes: `ShowArrows=false`, `Version="LoadoutSelect"`.
- EquipController module attributes: `Enabled=true`, `Join=true`, `Respawn=true`.

**Server answer:**
- **Deployed:** the server sets the Player attribute `Deployed`. Then `dispatch Deployed` → flow `Entering` →
  `Presentation.Splatter` → `startSplatter` (LC 679-720):
  - `lobbyBinder:PlayExit()`;
  - **`SplatWipe.Play({Color = inkColor(), Screen = InkSplatterScreen})`** when `SplatWipe.Supports(screen)`,
    otherwise `UiScreens:PlaySplatter`;
  - `inkColor` (LC 358-377) = team colour, else the paint owner's colour, else `Common.LobbyInk` (178, 240, 44);
  - **Covered:** cut the camera to the character and `dispatch Covered`; the lobby screen leaves;
  - wait up to 1.5 s for the character, then 0.35 s of settle, then `Release`;
  - **Done:** `Entered`.
- **Refused:** `Notify Deploy Ok=false` → `DeployRefused` → a notice (the reason texts are LobbyFlow:100-117).
- **Timeouts:** `DeployTimeout` 8 s and `EnterTimeout` 6 s (LobbyFlow:84-85).

---

## 5. Motion today

There is one RenderStepped loop while the gui is enabled (Hud:1384-1393), plus `Step(t)` for specs. Writes only happen
when a value changes. Hotbar and SPAWN buttons scale through **Size**, because UiFx already owns their UIScale; inner
parts scale through a `LobbyMotion` UIScale. Nothing writes transparency on authored parts. (UiScreens.Transitions
records transparencies during fades.)

### Entrance (`PlayIntro`, Hud:1578-1610)

The **full** opening plays on first arrival and after a match: `fullNext` is set by `PlayExit`. Back from a menu,
the **quick** pop plays instead.

`Motion.Opening` (Motion:56-90). Delays are real seconds; the presets play at `InkSplat.TimeScale = 4`:

| Part | Delay | Preset / motion |
|---|---|---|
| Plate | 0.04 | Panel, from ×0.15, rises 50 px |
| Jellies | Shop 0.12, Inventory / Gamemodes 0.22, Loadout / Pass 0.32 | Splat; middle out; each with bubbles (+0.3), an icon hop (+0.18), a title stamp (+0.3) and its badge (+0.62) |
| Spawn.Blob | 0.46 | Lime burst + 8 droplets |
| Spawn bubbles | 0.8 + 0.06k | |
| Spawn.Title | 0.86 | |
| Keycap | 1.05 | |
| Gems / Coins | 0.56 / 0.66 | Slide in from the left, 60 px |
| Heading | 0.62 | From the right |
| Rows | 0.72 + 0.06k | Spring from 420 px |
| Gear | 0.8 | |

`openingEnd()` is under 2.6 s (a spec pins this).

**Quick pop** (`Motion.quick`, 152-164):
- `QuickTime` 0.26 s, an outBack from ×0.15;
- section delays: Hotbar 0, Spawn 0.04, Currency 0.07, Players 0.09, Gear 0.1.

### Exit

**`PlayExit`** (1612-1617) plays only on a deploy. Opening a menu has **no** Hud exit: UiScreens' exclusive Menu
layer just fades the lobby out (Fade Out 0.14 s, UiScreens:456-463) as the OpenWipe starts.

`Motion.exit` (167-185):
- delays: Hotbar 0.1, Currency 0.16, Players 0.16, Gear 0.16, Spawn 0.32;
- moves: Hotbar (0, 36), Currency (−36, 0), Players (36, 0);
- shrink 1 − u² over `InkSplat.dryEnd()`;
- hotbar buttons go from the edges first (Hud:1152-1154).

`EnsureRest` (1620-1624) replays the full opening after an exit that was taken back.

### Hover / gamepad selection

UiFx `StateChanged` `"Hot"` / `"Pressed"` drives it (Hud:588-602). `Motion.hover` eases in over 0.18 s with an
overshoot and out over 0.15 s.

| Element | Hover look |
|---|---|
| Hotbar button | Lifts 8 px and grows ×1.1; the jelly wobbles; bubbles drift out 5 px; the icon grows ×1.04 and tilts (−7°); the title turns yellow (255, 226, 64); one `HoverShine` crosses the Body's mask (0.55 s) |
| SPAWN | ×1.06 and the same look |
| + button | ×1.12 and its icon turns 90° |

**Press** (`Motion.press`, 0.26 s): 0.93 → 1.06 → 1, an `InkBurst` behind the jelly, and droplets. The keycap sinks
4 px (`keySink`).

### SPAWN at rest (only SPAWN moves, R5)

- **Breathing:** a 1.6 % squish every 2.2 s.
- **Bubbles:** each bobs on its own clock.
- **Swirls:** drift.
- **Shine:** `UiFx.Shine` on `Body`'s `ShineMask`, `{Period 2, Sweep 0.8, Linear, Width 0.2, Strength 1, Rotation 20}`
  (Hud:77, 710-724).
- **Drip** while hovered: `Motion.Drip` (228-238), applied to Bubble6 and then Bubble5.
  - The drop stretches ×1.6 from its top, lets a droplet fall (gravity 1100 px/s²), snaps to ×0.78 and wobbles.
  - Cycle 1.4 s; Bubble5 starts half a cycle later.
  - It goes back to rest 0.3 s after the hover ends.
  - This is Hud's own maths, **not** UiFx `DripStyle "Ooze"`; that one is only on the Group 367 plates.
- **Elsewhere:** one badge nudge every 6 s, and a + button shine every 8 s (the coin one 4 s after the gem one,
  780-797).

### Currency count-up

`SetCurrency` (1471-1520): a NumberValue tween, 0.6 s, Quad Out. When coins **increase**:
- the coin icon spins (0.7 s);
- the row punches to ×1.06;
- `Bar.Outline` flashes from (255, 246, 196) back to its rest colour, which it stores in the attribute `RestColor`;
- 5 gold droplets fall.

Values are set at once when there is no previous value, the gui is off, or motion is reduced.

### Reduced motion

`UiFx.IsReducedMotion()` (UiFx:216-235) returns the `Configure` override, else Roblox's setting **only if** the UiFx
module attribute `HonorReducedMotion` is true. It is **false** today, so everyone gets full motion.

When it is on, Hud plays:
- no opening, hover growth, press squish or breathing;
- no drips, shines or splashes;
- counts are set instantly;
- **the hovered title still turns yellow**, and the keycap stays.

### Tunables

| Module | Tunables |
|---|---|
| Hud (50-86) | `Yellow`, `Inks` (Spawn, Loadout, Inventory, Shop, Gamemodes, Pass, Coins, Gems, Badge), `MaxRows 6`, `PhoneRows 4`, `PhoneHeight 500`, `PhoneScale 1.45`, `NudgeEvery 6`, `AddShineEvery 8`, `SpawnShine`, `COUNT_TIME 0.6`, `NOTICE_POSITION` / `SIZE`, `SpawnTitle` / `SpawningTitle` / `VoteTitle`, `SoonButtons`, `SoonCurrency` |
| Motion | `Opening` / `ButtonStart`, `QuickDelay` / `QuickTime`, `ExitDelay` / `ExitMove`, `Drip`, breathe / bob constants, `spring` rate 9, `slot` 0.35 s |
| InkSplat | `TimeScale = 4` (a module constant, InkSplat:31, **not** an attribute) |

None of these are attributes. The only motion switch is the UiFx `HonorReducedMotion` attribute.

---

## 6. Live parts the new design drops

### Players list

- Hud reads `Players:GetPlayers()` and the Player attribute **`Wins`** (Hud:81, 842-887).
  - Each player's `Wins` change is watched.
  - Rows are sorted by wins, then join order.
  - You are always shown (on the last row if you rank lower), in yellow with a `YouRing`.
  - Rows slide when the order changes.
- **Phones** (gui under 500 px tall): the list is ×1.45, 4 rows, top edge kept (`layoutPhone`, 984-1000).
- The **server** mirror is DataService `flushSyncs` (DataService:98-118). It copies `view.Stats.Wins` into
  `player:SetAttribute(Keys.PlayerAttributes.Wins)` (Keys:105-107) on every sync.
- **Hud is the only reader** of `Wins` (grep).

### `LobbySettingsBtn` (the gear) and its "K" hint

- **Keyboard:** K opens settings everywhere through LC's own binding (§2).
- **Gamepad:** Start does the same.
- **Touch:** in the lobby the gear is the **only** way to open settings.
  - MobileController's touch controls, including its gear, are hidden unless the input context is Gameplay or Map
    (MobileController:335-338).
  - The lobby runs in the `Menu` context.
- **Admin badge:** AdminDashboardController.HudEntry anchors the gold Admin badge to the gear.
  - It finds `LobbySettingsBtn` in the PlayerGui LobbyScreen (HudEntry:79-120) and places the badge 1.54 gear-widths
    to its left (240-255).
  - **With no gear, there is no lobby Admin badge.** The `]` key still works.
- **Chest button:** LC's `LobbyBundleBtn` copies the gear's X and size (LC 1903-1912). It falls back to x 0.9308 when
  there is no gear.

### "NEW!" icon at the top right

This is **`Screen.LobbyBundleBtn`**, a runtime ImageButton made by **LobbyController `buildLobbyEntry`** (LC 1895-1953).
It is not part of the template.

- **Position:** y 0.25, at the gear's X.
- **Render:** the picked bundle's `CardImage`, bobbing.
- **Tag:** the label `"NEW!"` (LC 1930), shown while `pickBundle(true)` is new and not owned (`refreshLobbyEntry`,
  1250-1263).
- **Press:** opens the bundle card (MonetizationPackScreen).
- **Switch:** the module constant `LOBBY_ENTRY = true` (LC 152). It is not an attribute.
- **Other "NEW!" texts in client code:** only MonetizationPackScreen's `NewTag`.
- **Crate notices are separate:**
  - crate shows in the lobby use CrateController's own `CrateOverlay` and feed pill, not LobbyScreen
    (CrateController:1-31);
  - InventoryController can **hide** the whole LobbyScreen during a crate show (`HideLobbyHud = true`, 141-143, and
    `env.LobbyHud` 369-378: `UiScreens:Hide` / `Show(LobbyScreen, {Wipe=false})`).

### SPAWN `Keycap`

- **Template:** `SpawnBtn.Keycap.Key`. Hud sets its text and visibility in `SetSpawn`; it sinks on press.
- `Inspect().Prompt` reads it as `"Press <key>"` (Hud:1657), and **LateScreens.spec pins `Prompt == "Press F"`**.
- LobbyHud.spec and UiScreens.spec also pin `SpawnBtn.Keycap.Key` (§8).

### `Scrim`

- Template-only art: no code reads it.
- **LobbyHud.spec pins `Screen.Scrim`** (spec:117).
- It must not reach under the top bar, or `fitTopbar` switches to Root mode (§8).

### The death screen's copy of SPAWN

`StarterGui.UI.SplattedScreen.Screen.Board.SplatCard.SpawnButton.Blob` is a **template copy** of today's lobby
`SpawnBtn` Blob (made 2026-10-18).
- SplattedScreenV2's "Jelly" mode re-implements Hud's SPAWN motion (SplattedScreenV2:32-39, 146-152, 2116).
- It copies `JELLY_YELLOW` = `Hud.Yellow` and `JELLY_INK` = `Hud.Inks.Spawn`.
- Swapping the lobby template does **not** change it, because it is not linked at runtime.

---

## 7. Data for the new parts

### (a) Party / invite / friends

**Server:** a full **PartyService** (`ServerScriptService.Server.Services.PartyService`, header 1-14, Init 80-115,
API 140-215).
- Pure rules live in **PartyCore**: create / invite / accept / decline / leave / kick / promote, ready state, invite
  expiry, reconnect grace (`ACTIONS` PartyCore:64).
- Helpers live in **SocialKit** (`NetPort`, `SocialSchemas`, `Validate`, …).
- Remotes (Remotes:73, 139):
  - `RequestPartyAction` (c2s, `"PartyActionRequest"`);
  - `RequestSetReady`;
  - `PartyUpdated` (s2c).
- Config: `QueueConfig.Party`; `Shared.Ranked.PartyRules`. MatchmakingService and QueueService use parties.
- Specs: `Social/PartyCore`, `Social/SocialKit`, `Social/Integration/SocialFlow`, `Security/InviteFlood`.

**Friends:**
- `RotationService.FriendLinks` keeps friends and people who came together on one team (`IsFriendsWith`,
  `FollowUserId`, `PartyId`).
- `AvatarService.FriendSource` uses `GetFriendsAsync`.

**Client:** **nothing listens to `PartyUpdated` and nothing fires `RequestPartyAction`.**
- "Party" appears only in the old code-built menus (`UIController.Menus`: PlaylistModel reason texts, a Play icon,
  `Room`).
- `Room` is private rooms through `RequestCustomLobbyAction` / `CustomLobbyUpdated`, not parties.
- Those menus are unreachable: `OpenMenu` is only ever called with `"Settings"`.

**Nearest client UI:** `LC.GiftPicker` lists the players in this server (headshot, display name, @name) and searches
usernames (`GetUserIdFromNameAsync`) (GiftPicker:3-14).

### (b) Version / region / ping line

It already exists, in the exact format of the new design.

- **`LC.LoadoutModel.version(placeVersion, country, pingMs)`** (LoadoutModel:920-933, documented at :30) returns
  `"v12544 (BETA) • United States • 34ms"`.
  - It is pure.
  - `LoadoutModel.Countries` (211+) maps ISO codes to names.
- **Users of the line:**
  - **WeaponsScreenV2**: country from `LocalizationService:GetCountryRegionForPlayerAsync` (1103-1111), ping every
    1 s from `GetNetworkPing` (1405-1414), shown in `P.Version`;
  - **GameplayHUDNew** (header :35; country 1258-1270; text 2216-2236, which shows the ISO code, not the name);
  - **SettingsInkShot** (1937-1961);
  - **StageMapScreen** (701, 791-792).
- All of them use `game.PlaceVersion` and the literal `" (BETA)"`.

### (c) Coins and gems

- **Coins** = `data.Coins` from `ProfileAdapter.fromView`: `view.Currency or view.Coins` (ProfileAdapter:288) or
  `Inventory.Coins` (301-303).
- Quest coins are held back until their eruption lands (`applyHold` 382-388; `HoldChanged` makes LC refresh,
  LC 2747-2754).
- `SetCurrency` callers are listed in §1c.
- **Gems:** there are none.
  - The profile schema has `Currency` (= coins) only; ProfileSchema has 0 occurrences of "Gem".
  - LC always passes `gems = nil`, which shows 0.
  - InventoryController.Flow reads `view.Gems` with a default of 0 ("the game has no gems yet", Flow:206).

### (d) Headshot helpers for the party avatar slot

All use `"rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"`:
- `MatchHud.Ui.headshot(userId)` (Ui:142-144);
- `GiftPicker.HeadshotUrl` (:57);
- `UiPreload.HeadshotFormat` (:35). UiPreload warms headshots for combatants.
- Also used in SplattedScreenV1 (1601), SplattedScreenV2 (1494) and MapController.MapView (1127).
- `GetUserThumbnailAsync` is not used anywhere.
- 3-D avatar alternative: `LobbyWalk.GetAvatar()` / `current()`, which the Titles build uses.

---

## 8. Rules and pins

### ScreenPolicy

| Screen | Line | Rule |
|---|---|---|
| `LobbyScreen` | 93 | Layer **Menu** (DisplayOrder 40 + Order 0). Exclusive, FreeCursor, Modal (a SelectionGroup keeps the gamepad inside it). Transition Fade (In 0.18 s, Out 0.14 s). **No OpenWipe.** |
| WeaponsScreen / InventoryScreen / WeaponShopScreen | | Menu 41 / 42 / 43, OpenWipe. Opening one hides the lobby (exclusive layer). |
| MonetizationPackScreen | | Popup 46 |
| EquipScreen | 114 | Popup 53, FreeCursor, no transition, no wipe |
| SettingsScreen | | Settings 57, OpenWipe. Does not hide the lobby. |
| InkSplatterScreen | | Transition 70 |

### How UiScreens registers screens

- `build()` (UiScreens:260-314) binds **every ScreenGui child** of `ReplicatedStorage.UITemplates`, which is
  `StarterGui.UI` moved there by UiTemplateService. Children are sorted by name, one per frame.
- `Drafts` is a Folder, so it is never bound.
- The smoke check expects exactly `#Keys.UiScreens` screens (553-600).
- Today there are **21**: `Keys.UiScreens` (Keys:238-267) = the 21 ScreenGuis in `StarterGui.UI`.
- `UIKit/UiScreens.spec` pins 21 (lines 32-38 and 259-268, each with `DesignWidth` / `DesignHeight`).
- The ScreenGui **must keep the name `LobbyScreen`**: Keys, ScreenPolicy, LC, InventoryController, FXController,
  HudEntry and the specs all use that name.

### Specs that pin the LobbyScreen template or its binder

| Spec | What it requires |
|---|---|
| `Lobby/LobbyHud.spec` (tmpl :28-40) | Picks the live screen **with `Screen.Hotbar`**, else `Drafts.LobbyHUDScreen`; **skips** if neither exists. Asserts: every GuiObject anchored 0.5 / 0.5; `Hotbar.Categories.{Loadout,Inventory,Shop,Gamemodes,Pass}Btn` (GuiButton) each with `Blob.Body` (string `ShineMask`), `Icon`, `Title`, `Badge.Dot`, `Badge.Count`; `SpawnBtn` (GuiButton), `SpawnBtn.Keycap.Key`, `SpawnBtn.Blob.Body` (`ShineMask`), `SpawnBtn.Blob.Bubble1-6`; `Players.Row1-6.PlayerName`; `Scrim`; `LobbySettingsBtn`; `Currency.{Gems,Coins}.Counter` and `.AddBtn` (GuiButton). Behaviour tests: routing `Open = {Loadouts, Inventory, Shop}`, `Soon = {Game modes, Pass, Gems, Buying coins}`, Settings 1; SPAWN, queue, badges, roster, vote, gamepad links (SPAWN Up = gear, Loadout Left = Coins +), opening, quick / exit, calm rest, drip, reduced motion. |
| `Lobby/LobbyScreens.spec` | Group 367 tests use the live screen if it has `Screen.BottomPlates`, else **`Drafts.LobbyScreen_Group367`** (54-64). The test at line 182 has no nil guard, so that parked copy must stay. Group 315 is guarded (313-319). Lines 718-741: `LobbyScreen`, `WeaponsScreen` and `WeaponShopScreen` templates must exist with **no `LobbyRuntime`** descendants. |
| `Lobby/LobbyLayout.spec` | Clones the live LobbyScreen, binds it with `LS.new`, and audits it at 7 sizes (1080p, 720p, 21:9, 4:3, 844x390 phone with insets L47 / R47 / B21, 900x1000, 800x600). Every visible element must be inside the safe frame (2.5 px bleed) and below a 58 px top bar after `fitTopbar` with `TOP_ELEMENTS = {LobbySettingsBtn, CloseBtn, Tabs, Header, Players}` (42). Lines 147-154 require **`Screen.SideButtons` or `Screen.Currency`** to start ≥ 4 px right of the safe-frame edge. The "come home" test (239-267) needs `Screen.Hotbar` (→ `PlayExit` / `EnsureRest` → `Cue "Open"`) or `Screen.SideButtons.LoadoutBtn`. |
| `Lobby/LobbyDrips.spec`, `Lobby/LobbySpawnShine.spec` | Use the Group 367 live screen or `Drafts.LobbyScreen_Group367` (22-33 / 24-35). |
| `Lobby/LateScreens.spec` (360-410) | Binds the live screen through `LS.new`. `Inspect().Currency.Coins == "1,250"`; `Inspect().Prompt == "Press F"`; activating `Spawn` deploys; a descendant named **`ShopBtn`** opens `"Shop"`. |
| `UIKit/UiScreens.spec` (293-345) | If `Screen.Hotbar` exists: the 5 hotbar buttons with `Title` and `Badge.Count`, `SpawnBtn` with `Title`, `SpawnBtn.Keycap.Key` (TextLabel) and `Players.Row1.PlayerName`. **Otherwise it requires the Group 367 layout** (`SideButtons.*`, `BottomPlates.*.Title`, `Pill.PressF`). Always: `Currency.{Gems,Coins}.Counter` and `.AddBtn`. |
| `UIKit/UiScale.spec` (202-…) | The authored LobbyScreen at 3 resolutions: strokes with `BaseThickness` and shadows scale. |
| `UIKit/OpenWipe.spec` (65-80) | LobbyScreen must **not** have OpenWipe. |
| `Lobby/LobbyCamera.spec` (107-123) | LobbyScreen frees the cursor. |
| `Hud/Leaderboard.spec` (177) | The Tab board sits under LobbyScreen. |
| `Lobby/LobbyFlow.spec`, `BundleCard.spec`, `Inventory/InventoryController.spec`, `UIKit/Contracts.spec` | Only the screen name |

### fitTopbar and Layout rules for a bottom-anchored HUD

- **Hud's call:** `Common.fitScreenTopbar(gui, {"Screen.LobbySettingsBtn", "Screen.Players"})` (Hud:775).
- **Top elements:** only those listed elements move down under Roblox's top bar.
- **Root mode:** if any **other** visible child or descendant of `Screen` has its top above inset + 6 px, the
  **whole `Screen` root** shrinks from the top. Its top moves down and its bottom stays (Layout.topbarPlan 117-158;
  Common.fitTopbar 29-80).
- **Ignored names:** `Backdrop` and `Drip%d*` (Layout:99-103).
- **Safe insets:** the template uses `ScreenInsets = DeviceSafeInsets`, and the LobbyLayout.spec audit uses the phone's
  safe frame.

### Phone, touch and gamepad

- **Phone:** the only phone rule is Hud's Players-list scaling (`PhoneHeight 500`). The hotbar, SPAWN and coins have no
  phone code, and the template has no `Touch*` attributes.
- **Touch:**
  - the keycap is hidden (the prompt is "Tap to Spawn");
  - the K hint is hidden (`keyText` returns "" on touch);
  - UiFx gives buttons touch hit areas.
- **Device changes:** `InputController.DeviceChanged` → LC `refreshDevice` (2159-2176) → `SetHints` + `apply(true)`.
  `apply` re-sends the prompt through `SetSpawn`.
- **Gamepad** (`relink`, Hud:800-835):
  - the hotbar is a horizontal row and every button's Up goes to SPAWN;
  - SPAWN Down goes to Shop, or to Gamemodes during a vote;
  - SPAWN Up goes to the gear, and SPAWN Left goes to the + column (Gems → Coins);
  - Loadout Left goes to Coins +;
  - the default selection is `GetDefault()`: SPAWN, or Gamemodes during a vote.
- **LobbyController top level:** **194 of Luau's 200** top-level locals (counted from the exact source; matches the
  comment at LC 2818). Older comments say 199 (LC 237-238).

---

## 9. Rollback hooks

- **On the lobby:** none. There is no Style / Version / Enabled attribute on `StarterGui.UI.LobbyScreen`, LS, Hud,
  Motion or LC. The binder is chosen only by `Screen.Hotbar`.
- **Switches nearby:**

| Switch | Where |
|---|---|
| `HonorReducedMotion=false` | UiFx |
| `Enabled=true`, `Style="Full"`, `Hold=0.35` | UiScreens.OpenWipe |
| `Enabled`, `Join`, `Respawn` | EquipController |
| `OwnSpawn`, `ShowArrows`, `Version` | EquipScreen |
| `CameraStyle`, `LobbyGun` | LobbyWalk |
| `LobbyPlateConfig.Enabled` | LobbyPlateConfig |
| `WalkDuringShow`, `HideLobbyHud` (module fields) | InventoryController |
| `LOBBY_ENTRY` (constant) | LC 152 |

- **Compared with other screens:**
  - WeaponsScreen dispatches on the gui `Version="LoadoutV2"`;
  - EquipView dispatches on `Version="LoadoutSelect"`;
  - the match HUD uses the attributes `Layout` / `Design` / `Version`.
- **`reference/lobby_hud_live/rollback.lua`** (2026-10-12) does one ChangeHistory step:
  - **Before it runs**, it asserts that the live screen has `Screen.Hotbar`, that `Drafts.LobbyScreen_Group367` exists,
    and that `Drafts.LobbyHUDScreen` does **not** exist.
  - Then it moves `UI.LobbyScreen` (LobyHUD) → `UI.Drafts.LobbyHUDScreen`, and `UI.Drafts.LobbyScreen_Group367` →
    `UI.LobbyScreen`.
  - **The problem:** a new live design without `Screen.Hotbar` would make this script refuse.
- **`make_live.lua`** did the reverse:
  - disabled the screen and parked Group 367;
  - set `FigmaNode` and `LiveSince` on the new screen.
- **CHANGES.md** there records the 2026-10-12 checksums. Several have changed since:

| Script | 2026-10-12 | Now |
|---|---|---|
| Hud | 1896576286 | 2193237845 (the Inventory and Weapons builds) |
| LobbyController | 1737492212 | 3538448186 |
| LobbyHud.spec | 1275624390 | 3600430194 |
| LobbyScreens.spec | 835633452 | 660097850 |
| LobbyLayout.spec | 3116334561 | 4257385500 |
| UiScreens.spec | 3332339467 | 596138557 |
| DataService | 1354557420 | 1148923537 |
| Keys | 2304455971 | 3837839135 |

  LS 3782993642 and Motion 3997008438 are unchanged.
- **Parked copies in `Drafts` today:** `LobbyScreen_Group367` and `LobbyScreen_Group315`. There is **no**
  `LobbyHUDScreen`.

---

## 10. Checksums

(h*31+byte) mod 2^32 over `.Source`; lines = newlines + 1. All values taken 2026-10-19 in Edit mode.

| Script | Lines | Checksum |
|---|---|---|
| Client.Controllers.LobbyController | 2875 | 3538448186 |
| …LobbyController.Screens.LobbyScreen | 720 | 3782993642 |
| …Screens.LobbyScreen.Hud | 1711 | 2193237845 |
| …Screens.LobbyScreen.Hud.Motion | 360 | 3997008438 |
| …LobbyController.LobbyFlow | 438 | 9499963 |
| …LobbyController.InputRouting | 99 | 846563448 |
| …LobbyController.Common | 363 | 872305322 |
| …LobbyController.Layout | 161 | 3470177778 |
| …LobbyController.LobbyWalk | 1160 | 1990294526 |
| …LobbyController.LateScreens | 223 | 4227402197 |
| …LobbyController.ProfileAdapter | 461 | 2893615475 |
| …LobbyController.GiftPicker | 839 | 2297447381 |
| …LobbyController.LoadoutModel | 936 | 2839124231 |
| …Screens.WeaponsScreen (dispatcher) | 36 | 616208801 |
| …Screens.WeaponsScreenV2 | 1497 | 2999708456 |
| …Screens.MonetizationPackScreen | 657 | 1055778688 |
| Client.Controllers.UiScreens | 800 | 1843097722 |
| …UiScreens.ScreenPolicy | 169 | 2828751578 |
| …UiScreens.OpenWipe | 278 | 3661662640 |
| …UiScreens.Transitions | 303 | 3673904656 |
| Client.UI.UiFx | 1588 | 3393644005 |
| Client.UI.InkSplat | 447 | 477999377 |
| Client.UI.SplatWipe | 515 | 54102899 |
| Client.UI.UiPreload | 329 | 3642113439 |
| Client.Controllers.EquipController | 1382 | 3698175285 |
| …EquipController.EquipViewV3 | 2434 | 3546558450 |
| Client.Controllers.InventoryController | 1418 | 3476210457 |
| …InventoryController.Flow | 508 | 1370166871 |
| Client.Controllers.CrateController | 913 | 964358602 |
| Client.Controllers.AdminDashboardController | 550 | 2741696658 |
| …AdminDashboardController.HudEntry | 357 | 302342564 |
| Client.Controllers.MobileController | 1098 | 3178204466 |
| …MobileController.TouchView | 550 | 3137728549 |
| Client.Controllers.FXController | 2520 | 1379175978 |
| Client.Controllers.UIController | 388 | 383128895 |
| …UIController.MatchHud | 3097 | 2282628231 |
| …MatchHud.Ui | 159 | 336578174 |
| …MatchHud.Screens.GameplayHUDNew | 2399 | 2203276059 |
| …MatchHud.Screens.SplattedScreenV2 | 2524 | 4147041590 |
| …MatchHud.Screens.StageMapScreen | 1129 | 1132907470 |
| …UIController.Menus.Screens.SettingsInkShot | 2257 | 1462347791 |
| …UIController.Menus.Screens.Room | 441 | 955912892 |
| ReplicatedStorage.Shared.Types.Keys | 291 | 3837839135 |
| ReplicatedStorage.Shared.Input.KeyBinds | 864 | 1045084884 |
| ReplicatedStorage.Shared.Networking.Remotes | 150 | 704329971 |
| ReplicatedStorage.Shared.Ranked.PartyRules | 73 | 2509405032 |
| SSS.Server.Services.DataService | 445 | 1148923537 |
| …DataService.ProfileSchema | 1739 | 298384617 |
| …Services.PartyService | 234 | 2560524738 |
| …PartyService.PartyCore | 876 | 629269009 |
| …PartyService.SocialKit.SocialSchemas | 69 | 2849057238 |
| …RotationService.FriendLinks | 437 | 3917054695 |
| …AvatarService.FriendSource | 360 | 1908617572 |
| Tests.Lobby["LobbyHud.spec"] | 420 | 3600430194 |
| Tests.Lobby["LobbyScreens.spec"] | 742 | 660097850 |
| Tests.Lobby["LobbyLayout.spec"] | 270 | 4257385500 |
| Tests.Lobby["LobbyDrips.spec"] | 129 | 2152739382 |
| Tests.Lobby["LobbySpawnShine.spec"] | 150 | 1288924480 |
| Tests.Lobby["LobbyFlow.spec"] | 311 | 1905295956 |
| Tests.Lobby["LateScreens.spec"] | 413 | 2482474122 |
| Tests.Lobby["LobbyCamera.spec"] | 224 | 1079279483 |
| Tests.Lobby["BundleCard.spec"] | 273 | 4188295876 |
| Tests.UIKit["UiScreens.spec"] | 348 | 596138557 |
| Tests.UIKit["OpenWipe.spec"] | 286 | 3497927495 |
| Tests.UIKit["UiScale.spec"] | 247 | 3907572478 |
| Tests.UIKit["Contracts.spec"] | 344 | 206787921 |
| Tests.Inventory["InventoryController.spec"] | 827 | 569352037 |
| Tests.Hud["Leaderboard.spec"] | 454 | 2952329455 |
| Tests.Equip["EquipViewV3.spec"] | 791 | 3067899985 |

Pulling exact copies worked like this: run a localhost receiver, then call `HttpService:PostAsync(url, script.Source)`
from execute_luau in Edit mode. The byte counts and checksums matched.

---

## Unverified

- **Whether SPAWN stays clickable under the open EquipScreen at every screen size.** Nothing in the code keeps it
  clear; it rests on the 2026-10-18 on-screen playtest (memory: a real click on the lobby SPAWN deployed). A new
  SPAWN position needs that re-checked. Memory also notes the join hint line sits on the lobby's bottom bar and Back
  touches the coin counter.
- **What `MatchHud.ReopenVote` shows.** It only clears `_closedVote`. MapVotingScreen coming back on the next MatchHud
  step was not traced.
- **Touch players having no lobby settings route without the gear.** This is inferred from MobileController:335-338.
  It was not tested on a device.
- **UiFx.Button being called twice on the same button.** UiScreens `BindAll` binds it, then Hud calls it again with
  its options. Assumed to reuse or update the handle; the UiFx internals for this were not read.
- **The live look.** No playtest or capture was taken. Behaviour comes from code and specs only. CHANGES.md "live
  checks still owed" (quick pop, queue, gamepad, phone, a 2nd player) were not re-checked.
- **The top-level local count (194/200)** is a static count of the source. `loadstring` in execute_luau accepted 300
  locals, so the compile limit could not be probed there.
- **Which "NEW!" crate icon the user meant.** It is mapped to LC `LobbyBundleBtn` (the bundle card's chest), the only
  runtime "NEW!" in the lobby. If the user meant something else, the crate show's own overlay is CrateController's
  `CrateOverlay`.
