# LobbyHUDNewPolished build: contract between the sessions

2026-11-02. The user asked: "Now implement the "LobbyHUD" into Studio under the WIP place owned by NightXLiam.
1. Import all the frames from Figma into Roblox Studio, and make sure they are all scaled for Mobile, Console, and PC.
2. Make sure to look at the plan of how its Animated, Tweened, and add the effects from the plan", then "Open up
multiple Chats/Worktrees to speed up the process".

**The plan is the spec:** `reference/lobby_hud_polished/PLAN.md` (every ★ in §10 is chosen; the user's corrections,
the top bar section T1–T5 / D20–D24 and the Matching Bar section D25–D27 are in it). **The preview engine is the
motion reference with exact numbers:** `reference/lobby_hud_polished/preview/hud.js` (every tween, ring, drop, delay,
layout rule of the videos; `demos.js` drives it). Videos: `reference/lobby_hud_polished/videos/*.mp4`. Port from
hud.js rather than re-inventing timings.

Figma file `6bTQxv11dp3IMSu63qjgwm` ("Splatoon UI", page InkShot): frame **LobbyHUDNewPolished `1256:83`** (1920 ×
1080, its Background is NOT imported), page-level overlays **Leaderboard `1443:69`** and **TopBar `1522:1791`**, and
inside the frame the **Matching Bar `1528:1946`** (it goes to MatchmakingScreen, not to LobbyScreen).

| Session | Builds | Owns (only these) |
|---|---|---|
| **Lead** (the session that started you) | contract, re-pull, the LobbyScreen dispatcher branch, LobbyController wiring, the swap + rollback of both screens, the full suite, the playtest, records | everything not listed below |
| **lhp-import** | the Figma import of 1256:83 + Leaderboard + TopBar, and the runtime template `Drafts.LobbyScreen_Polished` (§2) | §5.1 |
| **lhp-hud** | `LobbyScreen.HudPolished` (+ `Motion`): the bottom of the HUD, currency, device layouts, opening / quick pop / rest / exit / focus, and it hosts the corner module | §5.2 |
| **lhp-corner** | `LobbyScreen.HudCorner`: the status line, the players list, the top bar, and their layout links | §5.3 |
| **lhp-matchbar** | the Matching Bar: its import, `Drafts.MatchmakingScreen_V2`, `MatchmakingController.Banner` refit | §5.4 |

## 0. Studio rules (everyone)

- Studio: **WIP** (placeId 116196356143708), studio id **`be834789-2c32-4110-8381-143fd213f677`** (it changes if the
  place is reopened; the lead will tell you). Load the Studio tools with ToolSearch
  (`select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__upload_image,mcp__Roblox_Studio__screen_capture`).
  Read the memory note `~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/wip-place-codebase.md` first (MCP
  sandbox limits, FreshRequire, test runner, Studio-must-draw).
- **Edit mode only.** Never start or stop a playtest. If Studio is in a playtest (get_studio_state), wait; don't act in
  it (it may be the user's or a peer's).
- **Never run the full test suite.** Run only your own spec through the TestRunner filter
  (`~/.claude/skills/roblox-ui-go-live/scripts/studio/run_tests.lua`), inside `task.spawn` writing an attribute.
- **Scripts:** create / change only your own scripts. Whole-file pushes with the go-live skill's checksum-verified
  manifests (`~/.claude/skills/roblox-ui-go-live/scripts/gen_push.py`, `checksum.py`): check the OLD source's checksum
  before you overwrite anything, confirm the Studio checksum after. Exact-string `multi_edit` for small edits.
  Keep before / after copies + checksums in your `build/<session>/` folder.
- **Instances:** only your own `StarterGui.UI.Drafts.*` names (§5) and your own non-Archivable preview copies (destroy
  them when done). Wrap changes in a ChangeHistory recording.
- **Never touch:** any live screen in `StarterGui.UI` (the lead swaps at the end), `Drafts.LobbyScreen_LobbyHUDNew*`,
  `Drafts.LobbyMinimal`, `LobbyController` source and children other than your own new module, the
  `Screens.LobbyScreen` dispatcher source, `Screens.LobbyScreen.HudNew` / `.Hud` (read them, don't edit), `UiScreens`,
  `Shared.Types.Keys`, `ScreenPolicy`, `Client.UI.*` shared modules (`InkSplat`, `UiFx`, `SoonBubble`, `SplatWipe`,
  `MinimalKit`: read and use them; ask the lead for a change), specs other than your own, the match HUD
  (`UIController.MatchHud` and children, `StarterGui.UI.GameplayHUDScreen`).
- **Studio draws only in front.** Tweens don't advance and screen_capture times out when the Studio window is in the
  background or the Mac is locked. Drive your motion from your own `Step(now)` (specs and previews step a fake clock),
  and check layouts with real AbsolutePosition dumps (`reference/lobby_minimal/build/tools/dump_layout.lua` +
  `render_dump.py`) instead of captures. Your binder needs a `Refit()` (AbsoluteSize signals don't fire in Edit).
- **Figma:** only one TEMP import page at a time. Take the lock: `mkdir reference/lobby_hud_polished/build/.figma_lock`
  (fails = someone has it; wait), write who / what into `.figma_lock/owner`; `rm -r` it when your TEMP page is deleted.
  lhp-import goes first; lhp-matchbar after. No other Figma writes. Load the `figma:figma-use` skill before use_figma.
- **Ports** (check `lsof -ti tcp:<port> -sTCP:LISTEN` first; refuse a port that answers): lead 8701–8702,
  lhp-import 8711–8714, lhp-hud 8721–8724, lhp-corner 8731–8734, lhp-matchbar 8741–8744.
- **Don't write memory** (the lead does). Blocked, or need a change in a file you don't own? SendMessage the lead and
  keep going on something else. Messages to a busy session queue until its turn ends.
- **Record** `reference/lobby_hud_polished/build/<session>/CHANGES.md` (go-live `references/changes-template.md`):
  what you built, paths, bytes + checksums, spec results, what is not done. Then message the lead.

## 1. Decisions every session follows

All ★ of PLAN §10, the user's corrections and the later sections, in short:
- **Party row** next to SPAWN = your headshot + "+" only (Soon). No gear / admin / bundle squares. Admin = `]`.
- **Status line** keeps the frame's transparency: #C9CBCF at 55 %, FPS at 75 %, no shadow; threshold colours (D11) at
  the same transparency; right-aligned row with even gaps (D10). Region = your country (D9's geo lookup needs HTTP on:
  NOT built; fall back to the country, as today's version line). "Version " + `game.PlaceVersion` (D12).
- **Coins / gems ×0.8** of the frame from the bottom-left corner (gui attribute `CurrencyScale`, default 0.8).
- **Tabs:** LOADOUT lit at rest; the light follows hover / pad focus and glides back 0.5 s after leaving the bar (D1);
  each tab's own ink (D2: Loadout blue as drawn, Inventory red, Shop yellow, Gamemodes orange, Pass purple); badges
  full strength on dim tabs (D3); FredokaOne for all five labels (D4); the taffy glide (D15) replaces the goo puddle.
- **Players list:** top 4 + you (D7); ▶ slides it off the right edge (D8), remembered for the session, phones start
  tucked away.
- **Top bar:** gear alone at rest, hover says "See more" (D20/D21); click / A / tap opens it (T2); names drop under
  the hovered button, "See less" on X (D21); Settings opens Settings with today's open wipe; Playtime Rewards / Codes /
  News / Daily Rewards show "Soon!" in the name pill + a shake (D22); X / B closes; it stays open through menus (D24).
  **Layout links:** the status row sits 14 design px left of the top bar pill's left edge, on its centre line (y 46),
  and slides with it; while a name pill shows, the players list drops 24 design px (computed from the pill bottom).
- **Matching Bar:** D25 on "Match found!" the ✖ spins out, the button turns lime with a dark ✓ (switch
  `FoundButton = "Dry"` = old behaviour). D27 mode names keep "1v1"'s left edge, shrink to fit 100 design px.
  **D26 (the card picture and the character are Fall Guys-style placeholder art, another studio's IP): do NOT upload
  or ship that art.** Default until the user answers: the character = the player's own avatar thumbnail
  (`rbxthumb://type=AvatarBust&id=%d&w=420&h=420`, nothing to upload), the card = the card SHAPE alone (exported
  without its picture) in a neutral grey, behind gui attributes `Character = "Avatar" | "None"` and
  `CardArt = "Shape" | "None"`. Say so in your record.
- **Motion rules kept** (PLAN §4): splats at the game's 1/4 speed (`InkSplat` TimeScale 4), feedback full speed; only
  SPAWN idles (+ the badge nudge every 6 s, a + shine every 8 s); SPAWN wipe on deploy; Reduce Motion ignored.
- Anchor every GuiObject at 0.5, 0.5 (the user's standing rule); Scale units; no full-screen `Active` frame (free
  mouse in the lobby, 10-18).

## 2. The LobbyScreen template (lhp-import builds it; lhp-hud / lhp-corner code against it)

`StarterGui.UI.Drafts.LobbyScreen_Polished` (ScreenGui; `Enabled = false`, `IgnoreGuiInset = true`,
`ScreenInsets = DeviceSafeInsets`, `ZIndexBehavior = Sibling`, `ResetOnSpawn = false`, `DisplayOrder = 0`), built by
a script `reference/lobby_hud_polished/build/import/template_v3.lua` from the import. Gui attributes:
`Version = "LobbyHUDNewPolished"`, `Figma = "1256:83 LobbyHUDNewPolished"`, `DesignWidth = 1920`,
`DesignHeight = 1080`, `Built = "<date> template_v3.lua"` and the switches with their defaults:
`CurrencyScale = 0.8`, `LitRest = "Loadout"`, `LightInk = "Tab"`, `BadgeDim = false`, `LabelFont = "Fredoka"`,
`StatusStyle = "Figma"`, `PlayersRows = "Top4You"`, `PlayersArrow = "Slide"`, `PhoneLayout = "Touch"`,
`TvSafe = 0.9`, `TvScale = 1.12`, `Glide = true`, `FocusStepBack = true`, `SoonStyle = "Bubble"`,
`TopBarRest = "Gear"`. (The lead copies the live gui's other attributes, e.g. `SpawnAction`, at the swap.)
Keep the standard `Scaler` LocalScript (copy it from the live LobbyScreen).

Required tree (names are the contract; a part the art needs on top is fine, document it in `build/import/TREE.md`):

```
Screen (Frame, full screen, transparent)
├ Scrim                 Frame: today's soft dark fade under the bottom row (copy it from the live LobbyScreen)
├ Hotbar                section, bottom centre (design ≈ 583–1339 × 898–1080)
│ ├ Plate               ImageLabel: bar + halftone + grain + edge flattened (633–1289 × 954–1052)
│ ├ Light               Frame: Glow, Shadow, Holder (ImageLabels, WHITE art: tinted at runtime with ImageColor3)
│ └ Categories          Frame: LoadoutBtn, InventoryBtn, ShopBtn, GamemodesBtn, PassBtn (ImageButtons, hit areas
│                       124 × 98), each: Icon (ImageLabel, full colour), Title (TextLabel, FredokaOne),
│                       Badge (Frame) { Dot (Frame, red #FF3333 + UIStroke 2.2 #0A0712, UICorner), Count (TextLabel) }
├ SpawnBtn              ImageButton (836–1086 × 818–929): Blob { Bubble1–6, Body (attribute ShineMask = a white
│                       silhouette asset), Shade, Swirls, Shine }, Title { Shadow, Text } (TextLabels, "SPAWN"),
│                       Keycap { Key } (hidden)
├ Party                 Frame (1097–1203 × 843–893): Me (Frame, the dark square) { Headshot (ImageLabel) },
│                       InviteBtn (ImageButton, the dark square) { Plus (ImageLabel) }
├ Currency              section, bottom left: Coins, Gems (Frames), each: Holder (the dark bar), Icon (ImageLabel),
│                       Counter (TextLabel), AddBtn (ImageButton) { Icon } — at FRAME size (the binder applies ×0.8)
├ Status                section, top right (1467–1886 × 26–52): Region, Ping, Fps, Version (TextLabels, Montserrat
│                       ExtraBold), Pin (ImageLabel)
├ Players               section, top right (Leaderboard, ≈ 1539–1887 × 77–323): Arrow (ImageButton),
│                       Header { Bar (ImageLabel), Title (TextLabel "PLAYERS [25 / 25]"), Trophy (ImageLabel) },
│                       Slot1–Slot5 { Bar (ImageLabel, dark), PlayerName (TextLabel), Wins (TextLabel) },
│                       YouBar (ImageLabel, the white "you" bar, 334 wide)
└ TopBar                section, top right (1647–1841 × 29–93 with the name pill): Pill (Frame #121418 at 95 %,
                        UICorner 17), CloseBtn (TextButton "X", FredokaOne 20), SettingsBtn, NewsBtn,
                        DailyRewardsBtn, CodesBtn, PlaytimeRewardsBtn (ImageButtons, each: Hover (Frame circle
                        #C9C9C9 at 75 %), Icon (ImageLabel, white)), Tip { Pointer (ImageLabel), Pill (Frame white,
                        UICorner 15), Label (TextLabel, FredokaOne 15 black) }
```
Texts are TextLabels with the real fonts (FredokaOne; status = `rbxasset://fonts/families/Montserrat.json`
ExtraBold). Never name a part `Name`. Every picture uploaded (record the asset ids in TREE.md). The import itself
goes to `Drafts.LobbyScreen_PolishedImport` (checks at 11 sizes as the skill says).

## 3. The binders

### 3.1 `LobbyScreen.HudPolished` (lhp-hud)

`StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.LobbyScreen.HudPolished` (new
ModuleScript, child of the dispatcher) + its child `Motion`. The lead adds the dispatcher branch:
`gui:GetAttribute("Version") == "LobbyHUDNewPolished" and script:FindFirstChild("HudPolished")` →
`require(script.HudPolished).new(gui, actions, closeArt)`. **Same public interface as the live `HudNew`** (re-pull
it: `LobbyScreen.Binder` type + every extra LobbyController calls: grep LobbyController for the binder calls), so
LobbyController needs no change. It owns: the tab bar + lit splat glide, SPAWN (M6–M7, the breath / shine / drips),
the party row, the currency (×0.8, count-up, coin flip, "+N", gem twinkle, Soon), badges (M10), the scrim, the
notice line, device detection + per-section layout (PLAN §8), one RenderStepped loop while enabled (`Step(now)` for
specs), `Refit()`, the opening (M1) / quick pop (M2) / rest (M3) / exit (M15) / focus step-back (M14), the gamepad
graph (PLAN §3). If `script.Parent:FindFirstChild("HudCorner")` exists it requires it, builds
`HudCorner.new(screen.Status/Players/TopBar parent = Screen, ctx)` and forwards Layout / Step / PlayIntro / QuickPop /
PlayExit / SetFocus / Inspect / Destroy to it (pcall-guarded; the HUD must work without it).

**Device rule** (shared; HudPolished computes it and hands it to the corner as `LayoutInfo`):
`TV` = `GuiService:IsTenFootInterface()`; else touch (`UserInputService.TouchEnabled and not KeyboardEnabled`, or the
gui attribute `ForceDevice`) and viewport height < 500 → `Phone`, touch otherwise → `Tablet`; else `PC`.
`LayoutInfo = { Device: "PC"|"TV"|"Tablet"|"Phone", ViewSize: Vector2, Unit: number (= view height / 1080, design px →
screen px), Safe: number (TV: 0.05 of each edge, else 0), Factor: number (TV 1.12, else 1) }`. Section factors
(PLAN §8): Phone: Hotbar + SpawnBtn + Party ×1.5 (bottom centre), Currency ×1.4 of its 0.8 (bottom left; the coins
row moves up 33 design px), Status ×1.5 ping + FPS only, Players ×2 tucked away, TopBar ×2.4 with 51 design px between
buttons; Tablet: as designed, TopBar ×1.22 with 51 px spacing; every touch target ≥ 44 pt (invisible hit frames);
TV: ×1.12 inside the 90 % title-safe area.

### 3.2 `LobbyScreen.HudCorner` (lhp-corner)

`…Screens.LobbyScreen.HudCorner` (new ModuleScript, a sibling of HudPolished, so it never depends on it):
```lua
HudCorner.new(screen: Frame, ctx: {
    Actions: any,              -- LobbyController actions: Settings(), Soon(button, what), Has(id)?
    Players: boolean?,         -- false: no live roster / stats (specs, previews feed SetRoster / SetStats)
}) -> Corner
corner:Layout(info: LayoutInfo)       -- §3.1; called on every layout change, before the first Step
corner:Step(now: number, dt: number)  -- every frame while the lobby screen is enabled (HudPolished's loop)
corner:PlayIntro(t0: number)          -- M1: top bar lands +0.50, status fades in +0.55 (0.4 s), players header then rows 0.60 → 0.96
corner:QuickPop(t0: number)           -- M2: the top-right group ×0.15 → 1, 0.26 s Back Out (1.6), delay 0.09
corner:PlayExit(t0: number)           -- M15: the top right slides out right
corner:SetFocus(on: boolean, t: number) -- M14: the top right fades to 30 % while the Equip frame is open
corner:SetRoster(list: { { Key: string, Name: string, Wins: number, You: boolean } }) -- specs / previews
corner:SetStats(stats: { PingMs: number?, Fps: number?, Region: string?, Version: string? }) -- specs / previews
corner:GetPad(): { Gear: GuiObject?, Buttons: { GuiObject }, Arrow: GuiObject? } -- for HudPolished's gamepad graph
corner:Inspect(): { [string]: any }
corner:Destroy()
```
It owns the status line (D9–D12, M13; ping every 1 s via `GetNetworkPing`, FPS averaged over 1 s, country via
`LocalizationService:GetCountryRegionForPlayerAsync` in a pcall, region names like `LoadoutModel.Countries`), the
players list (M12: `Wins` Player attribute, joins / leaves / glides, your white bar, the count punch, ▶ slide; top 4
+ you), the top bar (T1–T5, D20–D24; Settings → `ctx.Actions.Settings()`), and both layout links.

### 3.3 Matching Bar (lhp-matchbar)

`StarterGui.UI.Drafts.MatchmakingScreen_V2`: a copy of the live `MatchmakingScreen` settings (DisplayOrder 54, its gui
attributes: Dock, Enabled, PhoneHeight, PhoneScale…) with `Version = "MatchingBar"`, `Figma = "1528:1946 Matching
Bar"`, switches `FoundButton = "Check"`, `Character = "Avatar"`, `CardArt = "Shape"`, `ModeFit = 100`, and:
```
Screen
└ Bar                   section, top centre (design 661–1261 × 77–253)
  └ Pose                Frame: the moving group (land / dock / shake)
    ├ Pill              ImageLabel (white notched capsule)     ├ PillLime   ImageLabel (lime copy, transparent)
    ├ Card              Frame { Shape (ImageLabel: the card shape, grey), Mode (TextLabel "1v1": FredokaOne,
    │                   black at 52 % + a 5 px white UIStroke) }
    ├ Character         ImageLabel (the avatar thumbnail by default; pops out of the card's top left)
    ├ Panel             Frame { Plate (ImageLabel: panel + grunge), Hourglass (ImageLabel), Status (TextLabel
    │                   "Matching..."), Clock (TextLabel "0:45") }
    └ CancelBtn         ImageButton (170 px) { Base (ImageLabel, pink), BaseLime (ImageLabel, lime, transparent),
                        X (ImageLabel), Check (ImageLabel, transparent) }
```
`MatchmakingController.Banner` binds `Screen.Bar` when it exists (else the old `Screen.Banner`, unchanged: that is the
rollback), runs B1–B12 on the new parts exactly as PLAN §6 M11 / hud.js `renderBanner`, the ✓ state (D25), the mode
fit (D27), the dock (×0.8 from the top centre, up 62 px), devices (Phone ×1.25 from the top centre, TV ×1.12 inside
the safe area). Keep the CancelBtn path the pad graph uses (grep for `CancelBtn` users and keep them working, or tell
the lead). MatchmakingController's calls into Banner stay the same.

## 4. Order of events

1. lhp-import takes the Figma lock, imports, builds `Drafts.LobbyScreen_Polished`, writes `build/import/TREE.md`,
   releases the Figma lock, and messages **the lead, lhp-hud and lhp-corner** ("template ready" + TREE.md path).
2. lhp-hud / lhp-corner start at once against §2 / §3 (re-pull the live code first; build against a minimal fake
   tree in specs until the template lands), then test against clones of `Drafts.LobbyScreen_Polished`.
3. lhp-matchbar re-pulls MatchmakingController + Banner + its spec, waits for the Figma lock, imports the Matching Bar
   (leave out the card's picture and the character art: D26), builds `Drafts.MatchmakingScreen_V2`, refits Banner.
4. The lead adds the dispatcher branch (inert until the swap), writes swap / rollback, then swaps both screens when all
   four report, runs the full suite and the playtest.

## 5. Ownership

### 5.1 lhp-import
Figma TEMP page (while holding the lock), `Drafts.LobbyScreen_PolishedImport`, `Drafts.LobbyScreen_Polished`,
`reference/lobby_hud_polished_figma_export/`, `reference/lobby_hud_polished/build/import/`.

### 5.2 lhp-hud
`Screens.LobbyScreen.HudPolished` + children (not HudCorner), `ServerStorage.Tests.Lobby["LobbyHudPolished.spec"]`,
`reference/lobby_hud_polished/build/hud/`, non-Archivable preview copies named `_lhp_hud_*`.

### 5.3 lhp-corner
`Screens.LobbyScreen.HudCorner` + children, `ServerStorage.Tests.Lobby["LobbyHudCorner.spec"]`,
`reference/lobby_hud_polished/build/corner/`, previews `_lhp_corner_*`.

### 5.4 lhp-matchbar
Figma TEMP page (while holding the lock), `Drafts.MatchmakingScreen_MatchingBarImport`, `Drafts.MatchmakingScreen_V2`,
`MatchmakingController.Banner` (+ new children), the banner's spec(s), `reference/lobby_hud_polished/build/matchbar/`,
`reference/matching_bar_figma_export/`, previews `_lhp_mb_*`.
