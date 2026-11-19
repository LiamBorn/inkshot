# FinalWeapons build: CONTRACT (2026-11-04)

The user (2026-11-04): "Look at the entire plan and implement it into Studio 1. Make sure to import this frame from Figma
into Studio, make sure its scaled for all devices Mobile, Console, and PC 2. Make sure all the features that are from the
plan are working with Studio. I might change some stuff after its implemented if needed." Then: "Open up multiple
chats/worktrees to speed up the process".

- **Plan:** `reference/final_weapons/PLAN.md` (read §3, §4, §5, §5e, §5f, §6, §7, §8 and "★ picks applied"). Every ★ (D1–D29)
  is chosen. Page: https://claude.ai/artifact/6TFshEEVPCueXhciGcMrHg. Code map of the live game: `code_map/CODE_MAP.md`.
- **Preview (the look and every number):** `reference/final_weapons/preview/finalweapons.js` (BOARD, REST/SEL card boxes,
  touchGeom, motions M1–M13) and `preview/range.js` (the Test Range). Videos in `videos/`. When the plan and the preview
  disagree, the preview's numbers win (they were checked against Figma, mean difference 4 / 255).
- **Figma:** file `6bTQxv11dp3IMSu63qjgwm`, page InkShot, GROUP `FinalWeapons` `1639:2455` (1979 × 1080; its board is
  `Base Color` `1639:2456`, 1920 × 1080; the extra 59 px on the left is the PRIMARY splat's group box, clipped by the board).
- **Lead:** this build's lead session is **"Detailed Inventory plan with weapons"** (SendMessage `to` that name). It owns
  the dispatcher, the template swap, the full suite, every playtest, CHANGES.md and memory.
- **Inventory build** (lead "Inventory detailed plan with animations") shares this Studio too: StarterGui.UI.InventoryScreen
  (Final frame, `Look = "Final"`), InventoryController and its new modules, `ServerStorage.Tests.Inventory`. Stay out of them.

## Shared rules (every session)

1. Studio: WIP, `studio_id = b278d768-3c21-4f96-8fee-002646e87c81` (changed after the 22:37 UTC app restart; the old
   `f675547e-…` no longer connects: call `list_roblox_studios` if a call says "not connected"). Load tools with ToolSearch
   `select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__search_game_tree,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__screen_capture,mcp__Roblox_Studio__script_search,mcp__Roblox_Studio__upload_image,mcp__Roblox_Studio__get_console_output`.
2. Read first: memory `~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/wip-place-codebase.md` (test runner,
   FreshRequire, MCP sandbox limits, pushes) and `parallel-agents-workflow.md`.
3. Scripts you did not create: `multi_edit` with exact strings only, after reading the live source. Scripts you create:
   whole-file pushes are fine, checksum-verified (serve the file with `python3 -m http.server <your port>`, GetAsync in
   Studio, check `(h*31+byte) % 2^32`, then `ScriptEditorService:UpdateSourceAsync`; never yield inside its callback).
   Keep `reference/final_weapons/build/<your folder>/` with `CHANGES.md`, before/after copies and checksums.
4. **Never start or stop a playtest, never run the full suite.** Filtered specs only:
   `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); return F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "X" })`
   (print the first line of `Report` and `Failures`). If Studio is in Play mode, wait (read-only calls still work). Ask the
   lead when you need a playtest; it runs them.
5. **LobbyController** is at 194 / 200 top-level locals and is shared with other builds: do not edit it; send the lead the
   exact edit you need.
6. **Other builds share this Studio right now:** the Shop build (lead "Detailed Shop Plan with videos": WeaponShopScreen,
   ShopFinal/ShopMotion/ShopLayout/ShopInk/ShopDeals/ShopController, StoreService, profile schema v12 -> v13 gems,
   HudPolished's gem counter and "+", a "return to the Shop" hook in the Showroom's **bundle** room leave path), and maybe
   the Inventory and Missions builds. Never touch their screens or modules. `Showroom` is shared with the Shop build:
   exact-string edits only, and tell the lead which lines you changed so it can tell the Shop lead.
7. Only the import session writes to Figma (its own "TEMP import sheet (delete me)" page, deleted **by its id**; the Shop
   and Inventory imports make pages with the same name). **Figma lock** shared with the Shop and Inventory builds:
   `reference/admin_dashboard/build/.figma_lock` (`mkdir` = take it; write an `owner` file: who / what / until when;
   `rm -r` = release). Hold it from creating the TEMP page until it is deleted; if another import holds it, wait.
8. Ports (http servers): lead 8911, import 8912 (+ 8913), screen 8914, layout 8915, range 8916, specs 8917.
9. Don't write memory files. Report to the lead by SendMessage when you finish a milestone, when you are blocked, and at
   the end (what is done, checksums, specs, what still needs a live check).
10. No profile schema change and no new remotes in this build (UiScreens / Contracts specs stay at 25 screens and 14
    validators). If you find you need one, ask the lead first. (The Missions build will add 2–3 requests of its own and
    bump the counts; that's theirs.)
11. **Local HTTP from Studio is blocked today** (verified by the lead 2026-11-04: `HttpService request denied: domain
    127.0.0.1:<port> is not in the Assistant HTTP allowlist`, also `localhost`). So no GetAsync / PostAsync pushes, pulls or
    loaders until the user changes that setting. Instead:
    - create a new script with `multi_edit` (`className`, first edit `old_string = ""` = the whole source; split a very
      long file into a create + follow-up edits that append at a unique end marker);
    - change a script with exact-string `multi_edit` edits;
    - verify a push by computing the checksum in `execute_luau` from the script's `.Source` and comparing it with your
      local file (`(h*31+byte) % 2^32` over the bytes), and keep the local copy in `build/<you>/`;
    - run a generated builder (the import's `build.lua`, 20–45 KB) by pasting it inline as `execute_luau` code, or by
      creating a temporary ModuleScript (e.g. `ServerStorage.DevTools.Tmp_WF_<you>`) with `multi_edit` and requiring it
      through FreshRequire, then deleting it;
    - `upload_image` is the MCP's own fetch, not HttpService: test it with one picture before relying on it.

## Message addresses (SendMessage `to` = the session's `local_…` id; titles stopped resolving after the 21:45 UTC app restart)

| Short name | SendMessage `to` (id) | Title |
|---|---|---|
| lead | `local_d98febb4-3706-4707-b223-a25846081c94` | Detailed Inventory plan with weapons |
| wf-import | `local_36850141-6352-4b4c-95cb-949f0d55108a` | FinalWeapons: Figma → Studio template import |
| wf-screen | `local_1ef16cc5-ca0d-4088-a68a-adbfb9c479e2` | FinalWeapons: binder, model and motion |
| wf-layout | `local_85f3452c-b0a2-4b9d-a61f-e75e64b09b2f` | FinalWeapons: device layouts (PC, console, mobile) |
| wf-range | `local_9e87cd7e-d475-41bb-afaa-4d80efd15645` | FinalWeapons: the Test Range |
| wf-specs | `local_ea915336-40bf-4413-bfc9-88e002bfee35` | FinalWeapons: specs |
| Shop lead / Inventory lead / Missions lead | `Detailed Shop Plan with videos` / `Inventory detailed plan with animations` / `Missions page design plan` |

## Sessions and what each owns

| Session (name) | Owns (creates / edits) | Done when |
|---|---|---|
| **wf-import** | Figma TEMP page; `StarterGui.UI.Drafts.WeaponsScreen_Import`; `build/import/` (params, sheet, uploads, README, `TREE.md`, `ASSETS.md`) | the template below exists in Drafts with these exact names, 11-size checks pass, pictures uploaded; `TREE.md` + `ASSETS.md` written; screen / layout / range / specs / lead messaged |
| **wf-screen** | new `LobbyController.Screens.WeaponsScreenFinal` (binder), new `LobbyController.WeaponsFinalModel`, new `LobbyController.WeaponsMotion`; `build/screen/` | the binder binds the template (Edit preview), every §4 element works, M1–M13 + I1–I10 + E1–E12, SKINS, PASSIVES, BUY, toast, gamepad graph; `build/screen/API.md` |
| **wf-layout** | new `LobbyController.WeaponsFinalLayout`; `build/layout/` | PC / ultrawide (edge pins) / console (×0.92, glyph spots) / tablet / phone (three columns, PLAN §6 + `touchGeom`) laid out from one call; Edit captures at the importer's 11 sizes + the 5 plan devices |
| **wf-range** | `LobbyController.Showroom` and its children (shared with the Shop build, see rule 6), new range modules you create, `ReplicatedStorage.TestRange` (new model), a new `Range` frame inside `StarterGui.UI.GunPreviewScreen`; `build/range/` | TEST opens the Test Range of PLAN §5f (R1–R11, D17–D23, D27): Super Jump arrival, dummies with hit zones + red Ink numbers + goo burst, zoom/scope, grenade + ability sims, reset, DPS meter, BUY, EXIT back to Weapons as it was; switch to roll back to today's room; `build/range/API.md` |
| **wf-specs** | new specs under `ServerStorage.Tests.Lobby` (`WeaponsScreenFinal.spec`, `WeaponsFinalModel.spec`, `WeaponsFinalLayout.spec`) and `ServerStorage.Tests.Showroom` or `Tests.Lobby` (`TestRange.spec`); `build/specs/` | specs written against the APIs in this contract + each session's `API.md`, passing when the modules land |
| **lead** | `LobbyController.Screens.WeaponsScreen` (dispatcher), any LobbyController edit, `WeaponsScreen` template swap (`build/lead/swap.lua`, `rollback.lua`), full suite, playtests | live, playtested, CHANGES.md |

## The template (wf-import builds it; everyone codes against these names)

The importer builds `StarterGui.UI.Drafts.WeaponsScreen_Import` (ScreenGui, Enabled = false). Inside it, the root Frame is
named **`Final`** (Size 1, 0, 1, 0) so the lead's swap is one reparent into `StarterGui.UI.WeaponsScreen`. Every
GuiObject AnchorPoint 0.5, 0.5 (the importer's rule). Board = the importer's `--board` (one centred 16:9 Board, board origin
= `Base Color`). If the importer adds wrappers or a name has to differ, write the real paths into `build/import/TREE.md`
and message screen, layout, specs and the lead before they rely on it.

```
Final                                   Frame 1,0,1,0
├─ Background                           ImageLabel: Base Color #2FDD78 + Pattern (one picture, ScaleType Crop, fills the screen)
└─ Board                                the importer's 16:9 board (+ its Scaler)
   ├─ Title                             TextLabel "CUSTOMIZATION"
   ├─ Tabs                              Frame
   │  ├─ PrimaryTab / SecondaryTab / UtilityTab / AbilityTab    ImageButton, ONE white tab-shape picture tinted by ImageColor3
   │  │  │                                                      (open = #FFFFFF, closed = #171513)
   │  │  ├─ Label                       TextLabel (open = black, closed = white)
   │  │  ├─ Texture                     PrimaryTab only: the dark halftone ImageLabel (Tab Texture 1655:59)
   │  │  └─ Splat                       PrimaryTab only: your white splat ImageLabel (Splats On Border 1646:3258; ZIndex under the tabs)
   ├─ Grid                              Frame
   │  ├─ Fade                           your opaque green rect (Pattern Fade (Tabs) 1639:2463), lowest
   │  ├─ SplatsBehind                   Frame: SplatTR, SplatBR, SplatBL (white splat ImageLabels, 1655:47)
   │  └─ Card1 … Card4                  ImageButton per card (Card1 = your Selected card 1646:2908; Card2 = 1646:2922's card;
   │     │                              Card3 = Locked 1646:2947; Card4 = 1646:3002). Children:
   │     ├─ Edge                        Card1 only: the white 3 px outline of the selected plate, its own white picture
   │     ├─ Plate                       ImageLabel, WHITE silhouette tinted by ImageColor3 (rarity plate colour)
   │     ├─ Face                        ImageLabel, WHITE silhouette tinted by ImageColor3 (rarity face colour) (+ its drop shadow)
   │     ├─ Shade                       ImageLabel, the dark gradient
   │     ├─ Texture                     Card1 only: the white halftone (Card Texture 1655:54)
   │     ├─ Render                      ImageLabel, the gun picture (the binder may put a ViewportFrame here)
   │     ├─ Tag                         ImageLabel (dark tag) → Label (TextLabel "Lvl: 40")
   │     ├─ NameTag                     Card1 only: ImageLabel (cyan arrow tag) → Label (TextLabel "Ink AK")
   │     └─ Lock                        Card3 / Card4 only: Frame → Shade (ImageLabel), Icon (ImageLabel), Price (TextLabel), Coin (ImageLabel)
   ├─ ItemName                          TextLabel "INK AK"
   ├─ Kills                             Frame → Panel (ImageLabel), Caption (TextLabel "Total Kills:"), Count (TextLabel "196")
   ├─ Stage                             ImageLabel (the centre gun picture; the binder puts LoadoutStage's ViewportFrame here)
   ├─ TestBtn                           ImageButton (white TEST shape) → Splat (ImageLabel, Visible = false), Texture (ImageLabel), Label
   ├─ Side                              Frame → SkinsBtn (ImageButton → Label), PassivesBtn (ImageButton → Label),
   │                                    BuyBtn (ImageButton green, Visible = false → Coin, Label), Message (TextLabel, Visible = false)
   ├─ Stats                             Frame → BorderSplat, PanelLeft, PanelRight (ImageLabels),
   │                                    Stat1 … Stat6 (Frame → Ribbon (ImageLabel), Label (TextLabel), Value (TextLabel))
   ├─ Coins, Gems                       Frame → Holder, Icon, Amount (TextLabel), PlusBtn (ImageButton)
   └─ BackBtn                           ImageButton (red) → Label
```

Figma → names (wf-import): Title 1646:3235; tabs 1646:3254 / 3263 / 3271 / 3276; ItemName 1651:3576; Kills 1651:3578
(Caption 1651:3580, Count 1651:3582); Stage = Render 1646:3303; TestBtn 1651:3565 (Panel 1651:3566, Splat 1651:3568,
Texture 1655:64); Side 1666:57 (Skins 1666:48, Passives 1666:51, Buy 1666:55, Message 1666:56 — hidden in Figma: show them
for the export, hide again after); Stat1 = 1646:3321 group (Plate 3322, label 3323, value 1651:3559), Stat2 = 1650:3422
(3423, 1651:3538, 1651:3561), Stat3 = 1651:3535 (3536, 3540, 3563), Stat4 = 1651:3549 (3550, 3551, 3553), Stat5 =
1651:3543 (3544, 3545, 3555), Stat6 = 1651:3546 (3547, 3548, 3557); PanelLeft 1646:3280, PanelRight 1646:3281,
BorderSplat 1655:51; Coins 1639:2554, Gems 1639:2547; BackBtn 1639:2460. Skip Roblox Topbar 1646:3305 and the five hidden
cards (Card5–9). Recolourable white silhouettes are needed only for the tab panels and the card Plate / Face / Edge; every
other picture keeps its Figma colours.

**Card spots (board px, slot corner, rest card 175 × 198):** (72, 287), (272, 287), (478, 290), (72, 509), (273, 508),
(477, 508), (72, 727), (274, 727), (477, 727); more rows repeat at +220 px (the grid scrolls). The Selected look is
200 × 217 at (−11, 0) from its slot; inner boxes REST / SEL are in `preview/finalweapons.js` (lines with `const REST`).

## Module APIs

**Dispatcher (lead):** `WeaponsScreen.new(gui, ctx, actions)` binds `WeaponsScreenFinal` when the ScreenGui has a `Final`
frame and the gui attribute `Design == "Final"` (pcall; a failure warns once and falls back to today's Minimal / V2 / V1
route). Rollback = `Design = "Minimal"` (no code change). **No UiScreens edit:** `UiScreens.showsMinimal` already returns
false when `gui.Minimal` is not Visible, so the Final binder sets `gui.Minimal.Visible = false` and `gui.Screen.Visible =
false` while bound (and `Final.Visible = true`); the SPAWN wipe then plays (PLAN §2). The Inventory build does the same.

**WeaponsScreenFinal (wf-screen):** the same API as `WeaponsScreenMin` (read its header):
`new(gui, ctx, actions) -> binder` with `:Refresh(view)`, `:PlayIntro()`, `:SetCategory(name)`, `:CycleTab(dir)`,
`:Select(itemId, skinId?)`, `:GetSelection()`, `:SetCurrency(coins, gems?)`, `:Step(dt)`, `:Notice(text, kind)`,
`:SetInkColor(color)`, `:HandleBack()` (PASSIVES open → close it; SKINS → back to the guns; else it plays the M12 close and
returns true, then calls `actions.Back()` exactly once when folded; false once closed: lead decision 2026-11-04, so M12 plays;
`actions.Back` goes straight to the controller's `dispatch({ Kind = "Back" })`, not back through HandleBack), `:GetDefault()`,
`:Inspect()`, `:Destroy()`, the field `.Preview`, test hooks `_press(name)` / `_pick(key)`, `Design = "Final"`, and
`WeaponsScreenFinal.refs(final: Instance) -> { [string]: any }` (every template part by role, shared with layout + specs).
Actions it calls (LobbyController passes them today, no change needed): `Buy({ ItemId, SkinId, Group, Owned, Price })`
(one press, D8), `Preview(itemId, skinId?)` (= **TEST**, opens the Test Range), `WearSkin(itemId, skinId)`,
`SetPassives(itemId, list)`, `MarkSeen(keys)`, `Soon(topic, label)`, `Back()`. Reuse `WeaponsMinModel` / `WeaponsModel` /
`LoadoutModel` / `LoadoutStage` for items, stats, skins, passives, kills, prices; fix D21 in `WeaponsFinalModel`
(ability lock = `SpecialConfig.Specials.<Id>.Cooldown`, key X; RPG sustained DPS + COOLDOWN 8 s). Lvl = 1 + floor(kills / 5),
max 50 (D6). `WeaponsMotion` = PLAN §5 as data (`T.<Moment>.<Part> = { Time, Style, Dir, Delay, Stagger, From, To }`) +
`tween` / `at` / `bump` helpers, switches `InkFx`, `Textures`, `CornerSplats`, `RaritySheen`, `TestSplat` ("Select" | "Rest").

**WeaponsFinalLayout (wf-layout):** `Layout.mode(viewport: Vector2, input: string) -> "Desktop" | "Wide" | "Console" |
"Tablet" | "Phone"` (Phone < 500 pt tall on touch; Tablet = touch ≥ 500 pt; Console = gamepad / TenFoot; Wide > 2:1);
`Layout.apply(final: Instance, mode: string)` (moves / scales the Board's sections, hides Title on Phone, edge pins on Wide,
×0.92 on Console); `Layout.grid(mode) -> { Spots = { Vector2 }, Card = Vector2, RowStep = number, PerRow = 3, View = Rect }`
(the card spots the binder uses; touch = the plan's `touchGeom`); `Layout.glyphs(mode) -> { [string]: UDim2 }` (console pad
glyph spots: LB / RB on the tabs, Y on TEST, X on SKINS, B on BACK). Pure functions where possible so specs can test them.

**Test Range (wf-range):** entry = today's route: the binder calls `actions.Preview(itemId, skinId)` → LobbyController →
`Showroom.tryOutBundle` → `openRoom`. Make the try-out open the Test Range instead of the grey room, behind a switch (e.g.
a `TryOutScene = "Range" | "Room"` setting; "Room" = rollback). If the LobbyController side needs a change (the rarity-colour
wipe D18, BUY in the range, back to Weapons as it was), send the lead the exact edit. Write your API in `build/range/API.md`
for the specs session.

## Order

1. Now: everyone reads the plan + this contract. wf-import starts the Figma export; wf-screen, wf-layout, wf-range and
   wf-specs code against the names and APIs above.
2. wf-import messages "template ready" (with `TREE.md` / `ASSETS.md`) → wf-screen / wf-layout bind and preview in Edit;
   wf-range takes the uploaded picture ids it needs for the range HUD (panel, ribbon, BACK shape, name tag, tab shape).
3. The lead adds the dispatcher route + the wipe rule, then swaps the template in when wf-screen says it binds cleanly.
4. The lead runs the full suite and the playtests (one at a time, `reference/admin_dashboard/build/.playtest_lock`).
