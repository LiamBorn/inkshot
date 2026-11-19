# FinalInventory build: shared contract

Written by the lead session on 2026-11-04, before any build session starts. Every session codes against the names here.
If something here is wrong or missing, message the lead; don't invent a different name. The lead updates this file and
messages every session when it changes.

## 0. What we're building

The user, 2026-11-04: "Look at the entire plan and implement it into Studio 1. Make sure to import this frame from Figma
into Studio, make sure its scaled for all devices Mobile, Console, and PC 2. Make sure all the features that are from the
plan are working with Studio. I might change some stuff after its implemented if needed." Then: "Open up multiple
chats/worktrees to speed up the process".

- **The plan:** `reference/final_inventory/PLAN.md` (read the "★ picks applied" section, §3–§8). Every ★ D1–D33 applies.
  The page: https://claude.ai/artifact/QW8thPeq64EQuzPtTSuN6C.
- **The motion spec:** the preview engine `reference/final_inventory/preview/finalinventory.js` + `demos.js` (FI.build,
  BOARD, touchGeom, buildCard, popBtn, buildPop, rowLayout, makeFx, the motions M1–M15). When PLAN.md and the preview
  disagree, the preview's numbers win. The videos are in `reference/final_inventory/videos/` (look at their posters /
  contact sheets with `reference/final_inventory/tools/sheet` if you need to see a moment).
- **The Figma frame:** Splatoon UI `6bTQxv11dp3IMSu63qjgwm`, page InkShot, group **`FInalInventory` `1606:1144`** (1920 ×
  1080, board = `Base Color` `1606:1145`). Cards 1–7 visible (Cosmic Vault x12, Koi x7, Neon Arcade x3, Street Paint x1,
  2× XP Boost x2, 2× Coin Boost x5, Quest Reroll x1), cards 8–10 hidden; pop-up `CrateOpening` `1633:1803`; hidden states
  `Description (consumable state)` `1643:43` and `Empty (state)` `1643:49`. Never edit or move the user's layers.
- **Where it goes:** a third look **`Final`** inside the live `StarterGui.UI.InventoryScreen` (beside `Screen` = V2 and
  `Minimal` = Lobby Minimal). The ScreenGui name, DisplayOrder 42, the LobbyFlow id `Inventory`, the badge and every
  screen spec stay as they are. No new screens, no new remotes (25 screens / 14 request validators stay).

The user's standing rules (never break them):
- A button's ink splat lands at its **LEFT end**, **only on a click** (no ink on hover / pad focus), in the **button's own
  colour** (CONTENTS `#5AB2FF`, amounts `#49F365`, BACK `#FF3D5E`, the X `#F34949`, "+" gold / blue).
- **Hide what can't be used**, pop it in when it can (UIScale 0 → 1, 0.28 Back Out). The amounts are today's
  `InventoryModel.useCounts` rule: 1 → x1 · 3 → x1 x3 · 5 → x1 x5 · 7 → x1 x5 x7 · 10+ → x1 x5 x10.
- Only the **bold halftone** on what is selected; no panel halftone, no stripes, no grunge, **no gooey / animated border**,
  **no dim** behind the pop-up, no idle loops, no bounce on whole panels.
- **Reduce Motion is ignored game-wide** (the user's own Player has it on): never add a reduced-motion branch.
- Today's **crate frame** (`CrateOpenScreen`, Lobby Minimal 10-29) stays exactly as it is (D11 / D30); Done brings the
  Inventory back **with the pop-up still on that crate**.
- Opening the screen plays the **SPAWN splat wipe** (10-13 pick; `UiScreens.showsMinimal` already returns false when
  `gui.Minimal` is not Visible, so no UiScreens edit is needed: the Final binder hides `Minimal` while bound).

## 1. Studio and the sharing rules (every session)

- `studio_id = 5bfbe2fc-ef4a-48c4-88ec-3846648332f5` (2026-11-05 11:27Z, after the user's ⌘Q + reopen; was 5ba61b59-…, 9645bafc-…, b278d768-…, f675547e-…) (it can change on a reconnect: `list_roblox_studios`, place
  "WIP (placeId: 116196356143708)").
- Load the tools with ToolSearch `select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__search_game_tree,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__screen_capture,mcp__Roblox_Studio__list_roblox_studios`
  (+ `mcp__Roblox_Studio__upload_image` for the import).
- Read these memory notes first (`~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/`): `wip-place-codebase.md`
  (sandbox limits, FreshRequire, the test runner, the push recipe), and the go-live skill's gotchas
  `~/.claude/skills/roblox-ui-go-live/references/gotchas.md`.
- **The live code is mirrored locally** and matches Studio byte for byte (checked 2026-11-04 by the lead):
  `reference/mobile_gameplay/live/src/StarterPlayer/StarterPlayerScripts/Client/Controllers/InventoryController.lua` and
  `InventoryController/{Flow, InventoryModel, Motion, InventoryScreen, InventoryScreenMin, InventoryScreenV1,
  InventoryScreenV2}.lua`, `UiScreens.lua`, `CrateController/*.lua`, `Client/UI/MinimalKit.lua`. Read them there.
  Studio checksums `(h*31+byte) mod 2^32` at the start:

  | Script | bytes | checksum |
  |---|---|---|
  | InventoryController | 53769 | 3575865724 |
  | InventoryController.InventoryScreen (dispatcher) | 2681 | 2101398060 |
  | InventoryController.InventoryModel | 43775 | 86426369 |
  | InventoryController.InventoryScreenMin | 71143 | 1141614002 |
  | InventoryController.InventoryScreenV2 | 59191 | 1680505465 |
  | InventoryController.Flow | 19439 | 2520541423 |
  | InventoryController.Motion | 15662 | 3637022302 |
- **Editing:** existing scripts only with `multi_edit` exact strings, after checking the old source's checksum.
- **TODAY Studio's HttpService refuses localhost** ("domain 127.0.0.1 is not in the Assistant HTTP allowlist", checked by
  the lead 2026-11-04), so the old GetAsync push recipe and the importer's `GetAsync(build.lua)` loader don't work.
  `upload_image` from `http://127.0.0.1:<port>/...` DOES work (the lead uploaded a probe picture). The recipe instead:
  1. **Stage:** `multi_edit` with `className = "ModuleScript"`, an empty `old_string` and the whole file as `new_string`,
     creating `ServerStorage.InvStage.<YourSession>_<Name>` (create the `InvStage` Folder with execute_luau if missing).
  2. **Check + apply** in one `execute_luau`: the stage's `(h*31+byte) mod 2^32` checksum and length equal your local
     file's; `loadstring(stage.Source)` compiles; the target's current checksum is the one you expect (or it is new);
     then `ScriptEditorService:UpdateSourceAsync(target, function() return src end)` (fetch `src` BEFORE the call: the
     callback must not yield), re-checksum the target, destroy the stage.
  3. **Builders** (the importer's `build.lua`, template builders, previews): stage them the same way and run
     `loadstring(stage.Source)()`; split anything over ~200 KB into parts.
  4. **Studio → local** copies: `script_read` (output over the cap lands in a tool-results file as "N→line": strip the
     prefixes and checksum it) or return the source from `execute_luau` in slices.
  If the user re-allows localhost, the lead will say so and the old recipe is fine again.
- Specs: create under a plain name with `multi_edit`, then rename to `X.spec`.
- **Ports:** lead 8871 · import 8872 · binder 8873 · ink 8874 · layout 8875 · specs 8876 (8861 is taken by another build).
- **Locks** (mkdir = take, an `owner` file says who / what / until when, `rm -r` = release):
  - `reference/admin_dashboard/build/.playtest_lock`: playtests and full suites. Only the lead takes it. While anyone holds
    it (another build shares this Studio: the FinalWeapons build), do read-only work only.
  - `reference/admin_dashboard/build/.figma_lock`: the Figma page "TEMP import sheet (delete me)"; only one may exist (the
    FinalWeapons build imports at the same time). The import session takes it.
  - `reference/final_inventory/build/.push_lock`: hold it for the few seconds of any Studio write (push, multi_edit,
    template build, rename).
- **Never** start or stop a playtest, and never run the full suite: filtered specs only
  (`RunDetailed({ Filter = "Inventory/..." })` through FreshRequire), each `execute_luau` under ~25 s (long runs in
  `task.spawn`, the result written to an attribute).
- **Hot files nobody but the lead edits:** `StarterGui.UI.InventoryScreen` (the live template), the dispatcher
  `InventoryController.InventoryScreen`, `InventoryController` itself (ask the lead for any change there), `UiScreens`,
  `LobbyController`, `CrateController`, `Client.UI.InkSplat` (read it, don't change it).
- **Records:** keep `reference/final_inventory/build/<your folder>/CHANGES.md` with before / after copies and checksums of
  every script you touch. Don't write memory files.
- **Reporting:** message the lead with SendMessage when you push something others need, when you finish, and when
  you're blocked: what is pushed (path + bytes + checksum), what is still owed, what you need. Find the lead with
  `mcp__ccd_session_mgmt__list_sessions {"linked": true}` (the session that started you; its title is **"Inventory detailed
  plan with animations"**) and send to its exact **title**
  (short names and ids don't always resolve; a title is delivered at the receiver's next tool round). The build
  sessions' titles: "Inventory build: Figma import + Final template" (inv-import), "Inventory build: InventoryScreenFinal
  binder" (inv-binder), "Inventory build: InventoryInk + InventoryFx" (inv-ink), "Inventory build: device layouts +
  gamepad graph" (inv-layout), "Inventory build: model section + specs" (inv-specs). The FinalWeapons build's sessions:
  "FinalWeapons: Figma → Studio template import" (also takes `.figma_lock`), "FinalWeapons: binder, model and motion",
  "FinalWeapons: device layouts (PC, console, mobile)", "FinalWeapons: the Test Range", "FinalWeapons: specs"; its lead is
  "Detailed Inventory plan with weapons" (ports 8911–8917). A **Shop build** shares the Studio too (lead "Detailed Shop
  Plan with videos"; sessions "Shop build: store systems (gems, packs, deals)", "Shop build: ShopController", "Shop build:
  ink effects", "Shop build: device layouts"). If a title doesn't resolve (a session that isn't running), the lead wakes it
  with `mcp__ccd_session_mgmt__send_message` and its `local_…` id.

## 2. Who owns what

`IC` = `StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController`. Specs live in
`ServerStorage.Tests.Inventory`.

| Session | Folder | Owns (Studio) |
|---|---|---|
| **lead** | `build/lead/` | `IC.InventoryMotion` (§5, pushed first), the dispatcher edit (`designOf` → "Final"), any `InventoryController` edit, the swap / rollback of the live template, integration previews, the full suite, every playtest, the final CHANGES.md |
| **inv-import** | `build/import/` + `reference/final_inventory_figma_export/` | the Figma import (`figma-roblox-ui-import --board`) into `StarterGui.UI.Drafts.InventoryScreen_FinalImport`, the uploaded pictures, and the runtime template `StarterGui.UI.Drafts.InventoryScreen_Final` (§3) |
| **inv-binder** | `build/binder/` | `IC.InventoryScreenFinal` (the binder, §4.1) and `IC.InventoryFinalStandIn` (a code-built stand-in of the §3 tree for smoke tests and specs) |
| **inv-ink** | `build/ink/` | `IC.InventoryInk` (§4.2) and `IC.InventoryFx` (§4.3), with `InventoryInk.spec`, `InventoryFx.spec` |
| **inv-layout** | `build/layout/` | `IC.InventoryLayout` (§4.4) and `IC.InventoryPad` (§4.5), with `InventoryLayout.spec`, `InventoryPad.spec` |
| **inv-specs** | `build/specs/` | the marked "Final look" section at the end of `IC.InventoryModel` (§4.6) + `InventoryModelFinal.spec`, `InventoryMotion.spec`, `InventoryFinal.spec` (the binder's flows, §7), and retargeting any existing spec the swap would break |

## 3. The template (inv-import builds it; everyone else codes against these names)

`StarterGui.UI.Drafts.InventoryScreen_Final` is a ScreenGui holding one Frame **`Final`**; at the swap the lead moves
`Final` into the live `UI.InventoryScreen` and sets the ScreenGui attribute `Look = "Final"`. Design px = the 1920 × 1080
board (the Figma frame from its Base Color corner); the importer converts them to Scale. AnchorPoint 0.5, 0.5 on every
GuiObject. Fredoka → FredokaOne at TextSize 1.155 × Figma px (TextScaled labels as the importer makes them).

```
Final                      Frame, full screen, BackgroundTransparency 1, Visible = false (the binder shows it)
                           attrs: Version "InventoryFinal", Figma "1606:1144 FInalInventory", DesignWidth 1920, DesignHeight 1080
  Background               Frame #FF5C5C covering the whole screen at any aspect (outside the Board)
    Pattern                ImageLabel: the frame's Pattern layer (covers the screen like the Figma, any aspect)
  Board                    Frame: the 1920 x 1080 board, centred, UIAspectRatioConstraint (the --board scaling)
    SplatsBehind           Frame > TopRight, BottomRight, BottomLeft: ImageLabel each, the white Map Voting splat,
                           ImageColor3 #49F365, Rotation = -Figma (12 / 10 / -18 deg in Figma), Figma centres (1700,213)
                           120x120, (820,913) 159x150, (262,896) 130x130. The binder re-places them (InventoryLayout).
    Grid                   ScrollingFrame, transparent, no bar at rest; its box leaves room around the cards for the
                           corner splats (the cards span x 260..1706, y 205..921). Holds the runtime Card_<Id> clones.
    Left                   Frame (pinned left on wide screens) > BackBtn
      BackBtn              ImageButton (17, 970, 265.29 x 83.47) > Art (the rough BACK shape), Label "BACK", Splat
                           (hidden, #FF3D5E, at the left end), Pose (UIScale)
    Right                  Frame (pinned right) > Coins, Gems
      Coins / Gems         Frame > Holder (bar), Icon, Amount (TextLabel, right-aligned to the holder), PlusBtn
                           (ImageButton > Art, Label "+", Splat hidden, Pose), Gain (TextLabel "+2,500", hidden)
                           Figma boxes: coin hold (1439.6, 34.3, 192.4 x 42.9), plus (1593.3, 38.2, 34.7), icon (1414, 31,
                           49.5); gem hold (1670.7, 33.1, 193.3 x 43.1), plus (1823.2, 36.9, 34.4), icon (1640, 24, 61)
    Popup                  Frame = the CrateOpening group's box, Visible = false at rest
      Pose                 UIScale (the grow 0.4 -> 1)
      Flash                Frame > Ink1, Ink2: ImageLabels (the game's splat art), hidden; the binder tints them (I1)
      Box                  ImageLabel: the dark notched panel #212121 with its 35 % shadow, ONE picture (635.52 x 308.16)
      BorderSplat          (OPTIONAL since 2026-11-04 22:5xZ: the splat 1637:51 is no longer in the user's Figma frame, so the
                           template has none; code must check it with FindFirstChild)
      CloseBtn             ImageButton (the Box's top-right corner, 120 x 120 hit box) > Splat (red #F34949 splat
                           117.68 x 115.36, Figma 10.41 deg), X (TextLabel "X"), Pose
      Title                TextLabel ("Koi Crate")
      Art                  ImageLabel (the crate picture, 147.84 x 144.96 slot)
      Owned                TextLabel ("x7")
      Desc                 Frame (hidden; the consumable state 1643:43): Bg (#2E2E2E rough 159 x 50), Line1, Line2
      List                 Frame (hidden; CONTENTS view, builder-made in the pop-up's style, see the preview's buildPop):
                           Row1..Row5 > Bar (Frame), Tier (TextLabel), Skins (TextLabel), Track (Frame) > Fill (Frame),
                           Chance (TextLabel)
      ContentsBtn          ImageButton > Pose (UIScale), Art (the WHITE rough 159 x 50 shape + its 0,4,r6 35 % shadow,
                           ImageColor3 #5AB2FF), Texture (WHITE bold halftone cut to the button's right end, 55.39 x 69.9,
                           ImageTransparency 1 at rest), Splat (hidden, #5AB2FF, the user's spot: 5.3 px in, 62 % down,
                           60.31 x 57.18, Figma 31 deg), Label "CONTENTS"
      Open1, Open2, Open3  ImageButton each (the WHITE 75 x 50 shape, ImageColor3 #49F365) > Pose, Art, Texture, Splat
                           (hidden, #49F365, 8.7 px left of the button, mid-height, 81.33 x 79.73, Figma 32.5 deg), Label
                           ("x1" / "x5" / "x10"), Spinner (ImageLabel ring, hidden)
      Notice               TextLabel (builder-made, hidden): a refusal line under the buttons
    Empty                  Frame (hidden; the Empty state 1643:49) > Title, Sub, ShopBtn (ImageButton > Art, Label "SHOP",
                           Splat hidden, Pose)
    FlyLayer               Frame, full board, transparent, above everything: ink droplets and flying splats
    FocusRing              Frame (hidden): white 4 px UIStroke + green glow (gamepad)
  Templates                Frame, Visible = false: parts the binder clones
    Card                   ImageButton (transparent, 270 x 335 = the plate box) > Pose (UIScale),
                           Plate (ImageLabel, WHITE notched 270 x 335, ImageColor3 = the plate colour),
                           Face (ImageLabel, WHITE notched 262 x 327 at (4, 4) with its 0,2,r6 35 % shadow baked, ImageColor3
                           = the face colour), Shade (ImageLabel #151515 face copy + UIGradient: clear at the top, solid
                           from 87 %), Texture (WHITE bold halftone cut to the face's top-right corner, 143 x 144.5,
                           ImageTransparency 1 at rest), Art (ImageLabel at (61, 96) 147.84 x 144.96, ScaleType Fit),
                           ItemName (TextLabel, centred, y 253, 25 tall), Subtitle (TextLabel, centred, y 278, 18 tall),
                           Count (Frame on the top-left corner > Splat (white splat #49F365, 87.17 x 85.45, Figma 10.41 deg),
                           Label "x1")
```

- The import session writes `build/import/README.md` with the final tree, the picture → asset id table (incl. the white
  plate / face / buttons / halftones, the Map Voting splat id it reuses, the spinner ring) and the 11-size check results.
- The binder and specs sessions start before it lands: build against these names with `IC.InventoryFinalStandIn`, then
  switch to the real `Drafts.InventoryScreen_Final` when inv-import messages "template ready".
- If the importer's shapes need a different structure (e.g. a Holder image that already includes the coin icon), keep
  these names on the parts the binder touches and message the lead + inv-binder.

## 4. Module APIs

### 4.1 `IC.InventoryScreenFinal` (inv-binder)

Same API as `InventoryScreenMin` (read its header), so InventoryController is unchanged:
- `InventoryScreenFinal.bind(gui, { Back, Open(id, n), Use(id, slot?), Seen(id) }) -> binder`;
- `binder:SetState(state)` (Flow.State: Crates, Consumables, Boosts, Now, Coins, Gems, OwnedSkins, New, Busy, Quests),
  `:PlayEntrance()`, `:Step(dt)`, `:Reset()`, `:Destroy()`, `:GetDefault()`, `:Inspect()`;
- `:OpenCard(id) -> boolean` (opens that item's pop-up), `:CloseCard()`, `:IsCardOpen()` (true while the pop-up is open:
  InventoryController's Esc / B / Backspace close it first through this), `:CardItem()`;
- `:SetTab()` / `:CycleTab()` are no-ops here (no tabs), `:Throw(id) -> 0`, `:Feedback(kind, id, text?)` ("OpenRefused",
  "Used", "UseRefused"), `:PunchCount(id)`;
- `:Refit()` (re-lay for the current viewport; Edit fires no AbsoluteSize signals), `:SetDevice("Mouse" | "Gamepad" |
  "Touch" | nil)` (override for previews / specs);
- test hooks `_press(name)`, `_hover(name, on)` that do exactly what a click / hover does (refusing hidden parts).
- `Inspect()` returns `Design = "Final"`, `Mode`, `Device`, `Cards` (Id, Count, Color, slot box), `Popup` (Open, Item,
  Amounts, Contents, Desc), `Empty`, `Coins`, `Gems`, `Busy`, `Focus`, and the running motion / ink counts.

Behaviour (PLAN §5 M1–M15, §5a I1–I10, §5b E1–E12, §6; the preview is the reference):
- At bind: hide `gui.Screen` and `gui.Minimal`, show `gui.Final`; clone cards from `Final.Templates` at bind / SetState
  (never mid-fade), at rest.
- One card per owned item type in `InventoryModel.items(state)` order (crates NEW first then by value, then consumables);
  colours, subtitles and descriptions from the model's Final section (§4.6).
- **The return (D11):** InventoryController calls `PlayEntrance()` and then `PunchCount(id)` in the same frame when the
  crate frame's Done brings the screen back. So PlayEntrance only arms the entrance and the next `Step` plays it: M1 when
  no PunchCount came, else M10 (no card drop-in: fade-in 0.20 + UIScale 0.985 → 1, the pop-up open at rest on that item,
  then the count roll and the re-lay; M11 when that stack ran out). Keep the counts / coins you last showed across
  `Reset` (the screen is hidden while the crate frame shows) so the roll and the coin count-up start from them.
- Consumables: the pop-up shows `Desc` where CONTENTS is and the USE amounts (`InventoryModel.finalAmounts`). A ×N use is
  N `actions.Use(id)` calls in a row, the next one after each `Feedback("Used", id)` (`RequestUseItem` takes no count and
  allows a burst of 3 at 1 / s: keep ≥ 1.05 s between the 3rd and later calls); a refusal stops the chain. Quest Reroll:
  ×1 only, no slot (the controller rerolls the first unfinished quest).
- "+" and the empty state's SHOP (Shop plan D11, agreed with the Shop build's lead 2026-11-04): when the module
  `Client.Controllers.ShopController` exists and has the method, "+" calls `ShopController:OpenAtPacks()` (the Shop at
  CURRENCY PACKS) and SHOP calls `ShopController:Open()` — through a lazy `pcall(require, …)` at press time, never at
  bind; otherwise (today) a shake + "Soon!" bubble (InventoryFx). Gems: `state.Gems` already comes from `view.Gems`
  (Flow), which the Shop build adds (field `Gems`); nothing to do here.
- A tap / click outside the pop-up closes it (D32): a transparent catcher under the Popup while it is open.
- Transparency gotcha: `UiScreens.Transitions` own transparency during the screen fades; fade against live values,
  never clone mid-fade, set placeholders at bind (memory `wip-place-codebase`, "Screen transitions gotcha"). During the
  close fade (M13) only move position / scale.
- FitLine gotcha: if you resize an imported FitLine TextLabel (touch layouts), write the box into its `BaseSize`
  attribute and call `UiScale.FitLine(label)` (go-live gotchas, 2026-11-02).
- `UiFx.Button` owns a "UiFxScale" UIScale: if you use it for sounds, pass HoverScale / PressScale = 1 and animate our own
  `Pose` UIScale.

### 4.2 `IC.InventoryInk` (inv-ink): the plan's ink (§5a), on `Client.UI.InkSplat`

Copy the shape of `UIController.Menus.Model.SettingsInk` (FinalSettings, live since 11-02):
- `InventoryInk.new(layer: Frame, opts: { Size = 0.6, Tier: (() -> string)? }) -> Ink` (layer = `Board.FlyLayer`);
- `ink:Press(button: GuiObject, color: Color3, opts?)`: I3 / I5 / I6 — shows the button's own `Splat` child at its LEFT end
  (Stamp preset), throws droplets of the same colour (6; Open ×N 10), holds 0.35 s, dries 0.20 (Open ×N holds until
  `ink:Release(button)`);
- `ink:Stamp(splat: ImageLabel)` (I2 count splats, I5 the X), `ink:OpenFlash(box: GuiObject, plate: Color3, face:
  Color3, flash: Frame)` (I1 on `Popup.Flash.Ink1 / Ink2`, 1 + 0.6·Size by 1 + 0.8·Size of the Box, hold 0.25, fade 0.40),
  `ink:Dot(target, color, drops?)` (I7 / I9), `ink:Dry(splat, opts?)` (I8), `ink:Close()` (I10), `ink:Release(button)`;
- `ink:Step(dt)`, `ink:Clear()`, `ink:Destroy()`; deterministic (its clock only moves with Step); droplets follow
  `InkSplat.dropletCount` (10 High / 6 Medium / 0 Low); nothing steps while idle; `InventoryMotion.InkFx = false` → no-op.

### 4.3 `IC.InventoryFx` (inv-ink): the other effects (§5b), Step-driven

- `fx:Deny(target)` E5 (±7 px, 3 swings, 0.25 s, a grey flick), `fx:Roll(holder, fromText, toText)` E6 (two labels in a
  clipping frame), `fx:CountUp(label, from, to, opts?)` + `fx:Gain(label, text)` E7 (0.60 Cubic Out; "+N" rises 22 px over
  0.9 s; the icon bumps ×1.18 twice), `fx:Spin(spinner, on)` E11, `fx:Soon(button)` (shake + a "Soon!" bubble),
  `fx:Bump(obj, peak, time)` E3; `InventoryFx.new(opts) -> fx`, `fx:Step(dt)`, `fx:Clear()`, `fx:Destroy()`.

### 4.4 `IC.InventoryLayout` (inv-layout): pure geometry, PLAN §6 = the preview's `BOARD` + `touchGeom`

- `InventoryLayout.mode(viewport: Vector2, device: "Mouse" | "Gamepad" | "Touch") -> "PC" | "Wide" | "Console" |
  "Tablet" | "Phone"` (phone = touch and < 500 pt tall; tablet = touch ≥ 500 pt; Wide = aspect > 16:9 + 0.01; Console =
  gamepad, the board ×0.92 for the title-safe area);
- `InventoryLayout.geometry(mode, n, viewport) -> Geo`: the canvas (1920 × 1080 / tablet 1067 × 800 / phone 1097 × 507),
  each card's box + scale, the Grid box and its scroll (phone: one row, `maxScroll`), the three corner splats (D31: the
  same offsets from the grid's corner cards), the pop-up's box + scale, BACK / coins / gems boxes (Wide: edge pins), the
  empty state's box, text sizes;
- `InventoryLayout.popupRow(amounts: { number }, kind: "Crate" | "Consumable") -> { Contents = box?, Desc = box?, Open
  = { box } }` (the preview's `rowLayout`: CONTENTS then the amounts, 64 px after CONTENTS, 24 px between amounts, the row
  centred where the user centred it);
- `InventoryLayout.reflow(n, removedIndex) -> { from, to }` (M11 slides);
- pure functions only, numbers from the preview, a spec for every device and n = 0..12.

### 4.5 `IC.InventoryPad` (inv-layout): the gamepad graph (PLAN §6, D17)

- `InventoryPad.new(opts) -> pad`: links NextSelection* through the grid (◀ ▶ ▲ ▼; ▶ at a row's end goes on to the next
  row; ▲ from the first row → the gem "+"; ▼ from the last row → BACK), the pop-up's buttons (◀ ▶ between CONTENTS / Desc
  and the amounts you can use), the ring (`FocusRing`: glides 0.12 s Cubic Out, Step-driven), `SelectionImageObject` set
  so Roblox's blue box never draws (MinimalKit v5's fix), X = CONTENTS while the pop-up is open (CAS priority 3101, the
  Settings / Missions pattern); B is already InventoryController's (CloseCard first, then Back);
- `pad:Grid(cards, perRow)`, `pad:Popup(buttons)`, `pad:Focus(obj)`, `pad:Step(dt)`, `pad:SetEnabled(on)`, `pad:Destroy()`.

### 4.6 `IC.InventoryModel`, the Final section (inv-specs; appended at the end, marked, nothing above changes)

- `InventoryModel.FinalColors = { Grey = { Face = #e9e9e9, Plate = #4d4d4d }, Green = { #01f511, #44be5a }, Blue = {
  #0192f5, #4467be }, Purple = { #bc01f5, #7844be }, Orange = { #f58f01, #c58c3c } }`;
- `InventoryModel.FinalCardColor = { StreetPaint = "Grey", NeonArcade = "Green", CosmicVault = "Purple", KoiCrate =
  "Orange", XpBoost = "Blue", CoinBoost = "Blue", QuestReroll = "Blue" }` (D4; unknown crates Grey, unknown consumables
  Blue); `InventoryModel.finalColor(item) -> { Name, Face, Plate }`;
- `InventoryModel.finalSubtitle(item)`: crates "Weapon Skin Crate"; "Doubles XP for 30 min", "Doubles coins for 30 min",
  "Swaps a weekly quest"; `InventoryModel.finalDesc(item) -> { line1, line2 }`: { "Doubles XP", "30 min each use" },
  { "Doubles coins", "30 min each use" }, { "Swaps one", "weekly quest" };
- `InventoryModel.finalAmounts(item, have) -> { number }` = `useCounts` (Quest Reroll: { 1 } when owned);
- `InventoryModel.finalTiers(crateId, owned) -> { { Tier, Label, Color, Skins, Owned, Chance, Text } }` (5 rows, best
  first; the list's colours are the user's five: Legendary orange, Epic purple, Rare blue, Uncommon green, Common grey,
  D20); `InventoryModel.finalCountText(n)` ("x12");
- the crate pictures stay `InventoryModel.CrateIcons` (Koi = the user's art), consumables `item.Icon`.
- **As pushed by inv-specs (2026-11-04, 53694 / 2867579509):** also `FinalTierOrder`, `FinalTierColor`,
  `FinalCrateSubtitle`, `finalIcon(item)`; `finalTiers` rows carry `Plate`, `ColorName`, `SkinsText` ("2 skins · 1 owned")
  and `Fill`. Lead decisions: boosts get the crate rule (x1 x5 max, the plan's popup video / D3), Quest Reroll { 1 };
  `finalAmounts(item, have, { Boosts, Now }?)`: a boost at its 10 h cap gives { } (the binder shows no USE buttons and the
  Notice line "Maxed (10 h)"), near the cap the max is the uses that still fit. The new motion spec is
  `InventoryMotionFinal.spec` (`InventoryMotion.spec` already exists for the old `InventoryController.Motion`).

## 5. `IC.InventoryMotion` (the lead writes it first; read-only for everyone else)

PLAN §5 as data, the SettingsMotion pattern: `InventoryMotion.T.<Moment>.<Part> = { Time, Style, Dir, Delay?, Stagger?,
From?, To?, Peak? }` for every M1–M15 line, plus `info / tween / ease / at / bump`, the switches (`InkFx`, `Textures`,
`CornerSplats`, `ClickSplatSide = "Left"`, `SelectSplat = "Click"`, `PopFrom = "Card"`, `HideUnusable = true`,
`PopupDim = false`) and the colours `InventoryMotion.C`. The local copy is `build/lead/InventoryMotion.lua`; until it is in
Studio, read the numbers there.

Deterministic motion: tweens never move inside execute_luau in Edit (and specs run there), so drive everything the specs
check from your own `Step(dt)` with `InventoryMotion.at` / `ease` (TweenService only for cosmetic extras).

## 6. Swap and rollback (lead)

- Swap: move `Drafts.InventoryScreen_Final.Final` into `UI.InventoryScreen`; set the ScreenGui attribute `Look = "Final"`.
  The dispatcher's `designOf` returns `"Final"` when `gui:GetAttribute("Look") == "Final"` and a `Final` frame exists
  (checked before Min), so `InventoryScreenFinal` binds.
- Rollback: `Look = nil` → the Lobby Minimal Inventory binds again (as today); the `Final` frame stays, hidden. No code
  change.

## 7. Done means

- `Drafts.InventoryScreen_FinalImport` passes the importer's 11-size checks; `Drafts.InventoryScreen_Final` holds the §3
  tree with every picture loaded.
- Every module above is pushed and verified by checksum, with its filtered specs passing.
- `InventoryFinal.spec` covers the user's rules on real cards: the amounts per count (1, 3, 5, 7, 12), hidden buttons pop in
  / out, CONTENTS toggles and back, a consumable's Desc + USE chain, Busy / refusals / timeouts, the return to the pop-up
  after Done (PlayEntrance + PunchCount), a stack running out (the card leaves, the rest slide, the corners follow), the
  empty state, tap-outside closes, Esc / B through IsCardOpen / CloseCard, every device layout (PC, Wide, Console, Tablet,
  Phone) and no dead buttons.
- Lead: dispatcher + swap; the full suite; live playtests on PC, gamepad and phone emulation (open, hover, pop-up, CONTENTS,
  open ×1 / ×5 through today's crate frame and back, a stack running out, BACK); CHANGES.md; the plan's status line.
