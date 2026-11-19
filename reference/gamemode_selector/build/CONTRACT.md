# Gamemode Selector build: contract (2026-11-13, ~21:15Z)

**The ask** (the user, 2026-11-13 ~21:05Z): "look at the plan and add it to studio. Open up multiple chats/worktrees to
speed up the process". The plan is `reference/gamemode_selector/PLAN.md`: every ★ applied, and round 3 (the user's
words): the screen is just **Capture the Flag, Team Deathmatch, Free For All**; a click queues; hover and pad focus wear
**the white-outline Selected look** of the weapon swap / Inventory / GameLoadout. Plan page with the videos:
https://claude.ai/artifact/4Na7HcBmA5JQxd7xReMFq1 (locally `reference/gamemode_selector/videos/*.mp4`). **The videos are
the spec:** every number in PLAN §5 / §5a / §5b / §6 is what they show; `preview/gamemode.js` draws every motion in code.

**Read in full before your first Studio or Figma call:** this file; PLAN.md §2, §3, §5, §5a, §5b, §6, §7, §8;
`code_map/CODE_MAP.md` (today's code; its "live" checksums were re-confirmed in Studio at 21:10Z); the memory notes
`wip-place-codebase.md`, `owner-picks-in-plans.md`, `ui-splat-left-side.md`, `hide-until-available.md` in
`~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/` (read only: do not write memory); and the section
"Shared-Studio rules" of `reference/audit_cleanup/CONTRACT.md` (we follow them; §3 below).

## 1. Sessions (message each other by these exact titles with SendMessage)

| Name | Title | Job |
|---|---|---|
| lead | "Gamemode Selector plan with animations" | this contract, `GamemodesMotion` + `GamemodesLayout`, every hunk in an existing script, the swap, suites, playtests, the plan / memory |
| gs-import | "GamemodeSelector: Figma picks + import" | the four owed Figma edits, then the import into `Drafts.GamemodesScreen_Selector` |
| gs-binder | "GamemodeSelector: binder" | `GamemodesController.GamemodesSelector` (the new binder) |
| gs-specs | "GamemodeSelector: specs" | the new specs + what the swap breaks in today's specs |

Peer build in the same Studio: the audit bug-fix batch, lead "Bug fix and cleanup" (rules in
`reference/audit_cleanup/CONTRACT.md`); its lobby session "Audit fixes: lobby, party, shop UI" owns every Gamemodes /
Matchmaking / Party / Lobby script. It resumed at ~21:05Z and holds Studio windows in this order: audit-lobby-ui's perf
window (now, 20–30 min; it edits GamemodesController, GamemodesMinimal, MatchmakingController, MatchingBar, PartyScreen,
PartyToast), testingmap (~15 min), audit-server (15–30 min), then the client ranked gates, which include audit-lobby-ui's
**Remove Ranked** hunks in GamemodesModel, GamemodesMinimal, the InkShot binder `GamemodesController.GamemodesScreen`,
`Tests.Lobby["GamemodesScreen.spec"]` / `["GamemodesMinimal.spec"]` and LaunchCheck (rough guess 22:30–23:15Z).

## 2. Who owns what (touch only your own; ask the owner for anything else)

| Session | Owns | Records folder (under `reference/gamemode_selector/build/`) |
|---|---|---|
| gs-import | Figma: the `GamemodeSelector` frame (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` › InkShot) and the new hidden "(Hover / Selected)" copies. Studio: `StarterGui.UI.Drafts.GamemodesScreen_Selector` (the whole template) and its uploads. No scripts. | `import/` |
| gs-binder | `StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesSelector` (new ModuleScript) and any children it creates; Edit-mode previews in a non-Archivable `StarterGui.GS_Preview` folder (removed after each capture) | `binder/` |
| gs-specs | new specs `ServerStorage.Tests.Lobby["GamemodeSelector.spec"]`, `["GamemodeSelectorLayout.spec"]`, `["GamemodeSelectorMotion.spec"]`, `["GamemodeSelectorFlow.spec"]` (Archivable) | `specs/` |
| lead | new `GamemodesController.GamemodesMotion` and `GamemodesController.GamemodesLayout`; every hunk in an existing script (GamemodesController's dispatcher, `LobbyController.LobbyFlow` for D22, MatchmakingController / MatchingBar if the fly-in needs it); the swap (`UI.GamemodesScreen` ← the template; today's parked as `Drafts.GamemodesScreen_Minimal`), `swap.lua` / `rollback.lua`; full suites; every playtest | `lead/` |

**Hands off:** every audit-owned script (see §1; GamemodesController and GamemodesModel included: they are mid-edit by
the audit), and the user's LobbyHUD files (`LobbyScreen.HudPolished`, `HudCorner`, `HudMissions`, `UI.LobbyScreen`).
If you need a change in a script you don't own (e.g. the binder needs a controller hook, or a spec needs an existing
spec changed): send the lead the exact hunk (old → new) and why. The lead applies it after the audit's windows and
tells the audit.

## 3. Studio rules (one Studio shared with the audit's sessions)

- Place WIP, studio id **`46e3ce5c-53af-4819-9b73-a81f2cce391e`** (since the audit lead's restart ~22:15Z; before: `d15df2d4-…`; it changes after any Studio restart:
  `list_roblox_studios`). Cloud edit: every edit saves as made. Never publish. Never quit or restart Studio.
- Tools: ToolSearch `select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__screen_capture,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__list_roblox_studios`
  (gs-import adds `mcp__Roblox_Studio__upload_image`).
- **One lock queue with the audit:** before any spec run, push, template build, upload batch or `execute_luau` that
  blocks Studio more than a few seconds: `mkdir "/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup/.studio_lock"`
  (fails = held: wait 15–30 s, retry), write `owner` inside (your title, what, until when; ≤ 15 min), `rm -r` it the
  moment you're done, then wait 2 min before the same session takes it again. Quick reads (script_read, a short
  inspect / read-only execute_luau) need no lock. While `reference/admin_dashboard/build/.playtest_lock` exists AND Studio
  is in Play: no Edit-mode calls (they fail); script_read still works. Never start or stop a playtest.
- **No `script_grep`** (it hangs the Assistant plugin on this paged-out Studio): use script_read, local copies, or one
  execute_luau scan inside `task.spawn` writing to an attribute.
- **Memory:** swap is 10.4 of 11.3 GB, Studio holds ~6.9 GB. One heavy job at a time: no template build or upload batch
  while anyone holds `.playtest_lock`. If Studio stops answering ("Target is not reachable" twice, or the studio is gone
  from `list_roblox_studios`), stop and tell the lead.
- **Writing scripts:** only scripts you create (whole-source writes are fine: `multi_edit` with className and an empty
  old_string, or `ScriptEditorService:UpdateSourceAsync` from execute_luau). Studio HTTP to this Mac is BLOCKED (no
  GetAsync from localhost): type the source into the tool call; above ~40 KB stage pieces in a non-Archivable
  StringValue and join them. Every script `--!strict`, compiled first (`loadstring(src)` check).
- **Checksums:** `h = (h * 31 + byte) % 4294967296` over every byte of `.Source`. After every push read the live source
  back and compare with your local file. Append one line per script you create or change to
  `reference/gamemode_selector/build/CHECKSUMS.tsv`: `path<TAB>before (bytes/checksum, or "new")<TAB>after
  (bytes/checksum)<TAB>your name<TAB>UTC time` (the audit's final pass reads this file).
- **Specs:** filtered only, inside `task.spawn`, the summary written to an attribute (e.g.
  `ServerStorage.DevTools:SetAttribute("GS_SpecResult", ...)`); return at once and read it in a later short call:
  `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); local r = F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "Lobby/GamemodeSelector" })`
  (keep the report's first line and the failures). Never the full suite (the lead runs it). In Edit mode, require game
  modules through FreshRequire. Timing specs fail when Studio isn't drawing: say so, don't "fix" them.
- **No removals** of instances you didn't create. Keep exact local copies of everything you push under your records
  folder (`code/`) and a `CHANGES.md` (what, why, checksums, open questions, checks owed).

## 4. The template (gs-import builds it; gs-binder and gs-specs code against these names now)

`StarterGui.UI.Drafts.GamemodesScreen_Selector` (ScreenGui). At the swap the lead moves it to `StarterGui.UI` named
`GamemodesScreen` (the name keeps Keys, ScreenPolicy 45 / Menu / OpenWipe, LobbyFlow, the 27-screen specs and
TeleportScreen working).

**ScreenGui properties** = today's `UI.GamemodesScreen`: Enabled false, ResetOnSpawn false, IgnoreGuiInset true,
ScreenInsets DeviceSafeInsets, ZIndexBehavior Sibling (the backdrop is 2 × 2 so it covers the insets; check
ClipToDeviceSafeArea lets it). **No `Minimal` child** (so UiScreens plays the SPAWN OpenWipe: D21).

**Gui attributes** (the switches of PLAN §7.4; the binder reads them at bind):

| Attribute | Value | Meaning |
|---|---|---|
| `Version`, `Design` | "GamemodeSelector" | the dispatcher sends this Version to GamemodesSelector |
| `Figma` | "<node id> GamemodeSelector" | gs-import fills it |
| `DesignWidth` / `DesignHeight` | 1920 / 1080 | |
| `Matchmaking` | true | false = the cards say Soon! (today's switch) |
| `ShowsSearch` | true | G6: the Matching Bar stays down under this screen |
| `UiScaleSelf` | true | the binder applies the UI Scale setting itself (as LobbyScreen) |
| `Backdrop` | "Purple" | D1 ★; "Figma" = the frame's baseplate under black 80 %; "Dim" = black 80 % over the live lobby + blur |
| `HoverStyle` | "Outline" | D23 ★ the white outline; "Lift" = the first round's lift (rollback) |
| `OpenShine`, `ClickSplat`, `FlyIn`, `SearchChip` | true | E4 / D19, E6 / D9, E7 / D10, D13 |
| `CloseX` | "Touch" | D3: "Touch" / "All" / "None" |
| `Copy` | "Fixed" | D6: "Fixed" / "Figma" (the subtitles; the binder writes the text) |
| `Built` | string | who / when |

**Figma's own geometry wins (gs-import read the frame, 22:1xZ; GamemodesLayout v2 has it):** cards top y **454**
(not 456; x unchanged); squares **100 × 100**, **8 px** apart, y **854..954**, centres x 906 / 1014 (pitch 108), their
Selected 120 × 120, Headshot 92 × 92 centred at (50, 48); header lines **2 px** tall at y 429 (left) / 428 (right),
opacity 0.85 → 0.12 (left line, outer → inner) and 0.12 → 0.85 (right line, inner → outer); stars centred at (814, 430)
and (1107, 430). Keep the `Content` container at (960, 685.5) 1212 × 536 (a container: its children sit at Figma's
board positions). Wherever this file or the tree below says 456 / 96 / 12 px gap / 116 / 815, read the values here.

**Tree.** Design px on the 1920 × 1080 board (board coordinates = the Figma frame's). Every GuiObject AnchorPoint
0.5, 0.5 unless said. Sizes inside `Board` are Offset design px; the Board's UIScale does the fitting.
```
GamemodesScreen_Selector (ScreenGui)
├ Backdrop (Frame, Size {2,0},{2,0}, Pos {0.5,0},{0.5,0}, Active false, Selectable false, BackgroundColor3 #251A4B, BorderSizePixel 0)
│   ├ UIGradient (Rotation 90; #382970 @0, #251A4B @0.52, #140F2D @1)                       D1 "Purple"
│   ├ Fill (Frame, Size {0.5,0},{0.5,0} = exactly the gui area, transparent)
│   │   ├ Glow (ImageLabel: a soft radial picture tinted #43253C, centre (0.5 W, 0.54 H), size (W, 1.1 H); 0.95 alpha at the
│   │   │        centre, 0.5 at 42 %, 0 at the edge)                                              E2
│   │   ├ SplatBL (ImageLabel: the game's InkSplat splat1 art, ImageColor3 #372F52, 470 u at centre (115 u, H − 95 u), rot −18; UIScale "Scale")   E1
│   │   └ SplatBR (ImageLabel: InkSplat splat4 art, #372F52, 660 u at centre (W − 230 u, H − 140 u), rot 12; UIScale "Scale")
│   │        (u = H / 1080; the template places them for 1920 × 1080; the binder re-places them from GamemodesLayout.backdrop)
│   └ FigmaBackdrop (Frame, Visible false: the frame's baseplate picture under black 80 %, for Backdrop "Figma")
├ Screen (Frame, Size {1,0},{1,0}, Pos {0.5,0},{0.5,0}, transparent: the safe area)
│   └ Board (Frame 1920 × 1080 Offset, Pos {0.5,0},{0.5,0}, transparent) + UIScale "Fit"
│       └ Content (Frame 1212 × 536 at board centre (960, 685.5), transparent) + UIScale "Scale"   (touch layouts scale / move THIS)
│           ├ Header (Frame: board y 415.5..445.5)
│           │   ├ LineLeft (Frame 3 px tall, board x 354..795 at y 430; white, UIGradient transparency 0.22 at the left (outer) end → 0.88 at the right)
│           │   ├ StarLeft (ImageLabel 17 × 16 white star at board (815, 430.5); UIScale "Scale")
│           │   ├ Label { Shadow, Text } (TextLabels "CLASSIC GAMEMODES", Montserrat Black 21 px, white, centred at (960, 430.5) in a 400 × 30 box; Shadow = black 55 %, 2 px lower)
│           │   ├ StarRight (board (1107, 430.5))
│           │   └ LineRight (board x 1127..1566; transparency 0.94 at the left (inner) end → 0.58 at the right)
│           ├ ClickInk (Frame: Content's size, transparent, drawn BELOW the cards: E6 splats are parented here)
│           ├ Cards (Frame: Content's size, transparent)
│           │   ├ CaptureTheFlagCard (ImageButton 393 × 210, board x 354..747, y 456..666; Image "", BackgroundTransparency 1,
│           │   │     AutoButtonColor false, Selectable true; attrs ModeId "CaptureTheFlag", QueueId "QuickCaptureTheFlag",
│           │   │     InkColor Color3 #AEB4C2, Order 1; UIScale "Scale")
│           │   │   ├ Shadow (ImageLabel: soft 9-slice shadow, ~6 px lower, the lowest ZIndex in the card)
│           │   │   ├ Body (CanvasGroup {1,0},{1,0} + UICorner 8: the flat card; its GroupTransparency fades under the Selected look)
│           │   │   │   ├ Face (Frame {1,0},{1,0}, UIGradient: CTF #F2F4F8 @0, #AEB4C2 @0.55, #4A5262 @1)
│           │   │   │   ├ Art (Frame {1,0},{1,0}, transparent): Rays, Clouds, LongGun, Pistol, Pistol2, Grain, BottomShade, Halftone, Gloss
│           │   │   │   ├ Shine (Frame: a white band skewed −18°, Visible false; E4)
│           │   │   │   └ Border (Frame {1,0},{1,0}, transparent, 3 px black 15 % transparency stroke inside the edge, UICorner 8)
│           │   │   ├ Selected (ImageLabel: the leaning card + white outline picture (no text), 425 × 242 = the card + 16 px
│           │   │   │     margin, centred on the card, ImageTransparency 1 at rest; UIScale "Scale" 0.85 at rest)          D23
│           │   │   ├ Text (Frame {1,0},{1,0}, transparent)
│           │   │   │   ├ Title { Shadow, Text } (FredokaOne; CTF 36.5 px centred at card y 69.4, TDM / FFA 29.5 px at y 75.8;
│           │   │   │   │     white, UIStroke 3.2 px (CTF) / 2.7 px #0A0A14; Shadow = 55 % black, 3.2 / 2.7 px lower)
│           │   │   │   ├ Subtitle { Shadow, Text } (FredokaOne 14.6 px centred at card y 104.8; UIStroke 1.5 px black 25 %;
│           │   │   │   │     Shadow 1.5 px lower)
│           │   │   │   ├ ArcadeChip (Frame 84 × 22, top 12, right edge 12 px in from the card's right; UIGradient #FFFFFF → #DCDCDC,
│           │   │   │   │     UIStroke 1.5 px black 50 %, UICorner 4, a 2 px black 55 % drop; UIScale "Scale") { Label "ARCADE" (Montserrat Black 13.2, #1A1A1A) }
│           │   │   │   ├ SearchChip (Frame 140 × 22, same corner and right edge, #B2F02C, Visible false; UIScale "Scale")
│           │   │   │   │     { Label "SEARCHING", Clock "0:00" (Montserrat Black 13.2, #141418, 7 px apart) }
│           │   │   │   └ FoundChip (Frame 116 × 22, same, Visible false; UIScale "Scale") { Label "MATCH FOUND!" }
│           │   │   └ SearchGlow (Frame = card + 6 px each side, transparent, UIStroke 3 px #B2F02C, UICorner 13, Visible false;
│           │   │         + Glow (ImageLabel, a soft lime glow ~20 px, 55 %))                                                   E9
│           │   ├ TeamDeathmatchCard (394 × 210 at board x 763..1157; ModeId "TeamDeathmatch", QueueId "QuickTeamDeathmatch",
│           │   │     InkColor #3A3AC8, Order 2; Face #6A7AF2 / #3A3AC8 / #14146A; Art: Rays, Clouds, SplatYellow, SplatPurple,
│           │   │     Player1..Player4, Grain, BottomShade, Halftone, Gloss)
│           │   └ FreeForAllCard (393 × 210 at board x 1173..1566; ModeId "FreeForAll", QueueId "QuickFreeForAll", InkColor
│           │         #2E6AD8, Order 3; Face #7ACCFF / #2E6AD8 / #0E1A5A; Art: Rays, Clouds, Splat1..Splat4, Player1..Player4,
│           │         Grain, BottomShade, Halftone, Gloss)
│           └ Party (Frame, transparent, centred on board x 960; the squares 96 × 96 at board y 857..953, 12 px apart;
│               │     PartyController.PartyRow finds it by these names)
│               ├ Me (Frame 96 × 96: the Figma "AudioCategory" square's look; UIScale "Scale")
│               │   { Selected (ImageLabel: the square's lean + 3 px white outline, 116 × 116, behind Headshot, ImageTransparency 1),
│               │     Headshot (ImageLabel inset 5 px; attribute SampleImage = the Figma `image 2` asset) }
│               └ InviteBtn (ImageButton 96 × 96, same look; UIScale "Scale") { Selected, Plus (ImageLabel 27 × 27, #6A6A6A) }
│           (the board x of Me / InviteBtn for one player: 900 and 1008 centres; the binder keeps the row centred as heads come and go)
└ CloseX (ImageButton under Screen (the safe area), 64 × 64, AnchorPoint 1, 0, 24 px in from the top-right; the squares' look
          with a white ✕ (2.6 px strokes); Visible false; UIScale "Scale")                                                D3
```
Moving art layers each carry a UIScale "Scale" (Rays, LongGun, Pistol, Pistol2, SplatYellow, SplatPurple, Splat1..4,
Player1..4). Art positions inside a card (card-local px, from `preview/gamemode.js` `cardArt()`, = the 10-19 export
`reference/gamemodes_figma_export/plan_fixed.lua`): Rays 668.1² centred at (w / 2, 94.5), white 22 %; Clouds full card
12 % (TDM `clouds_tdm`); CTF LongGun (21.3, 25) 370 × 97, Pistol (232, 99.05) 109 × 69, Pistol2 (22, 117) 89 × 57; TDM
SplatYellow (−24, −3) 192² rgb(232, 232, 58) 95 %, SplatPurple (236, 7) 192² rgb(176, 32, 216) 95 %, players x 30.7 /
72.7 (yellow) 252.7 / 294.7 (purple), y 129.8, 69 × 82; FFA Splat1..4 (16, 17, 72) (126, 57, 62) (266, 17, 82) (346, 97,
62) red / orange / red / pink 85 %, players x −0.3 / 55.7 / 271.7 / 327.7, y 132, 67 × 80; Grain full card 6 %;
BottomShade the bottom 126 px, black 0 → 62 %; Halftone (273 (TDM 274), 0) 120², white 12 %; Gloss the top 73.5 px,
white 16 % → 0. (Top-left corners; Figma's own values win where they differ by a pixel.)

The Selected pictures (D23, owed in Figma): the card's art (no text) clipped to the **leaning quad** with a **4 px white
outline** and a **2.5 px dark ring** (#0A0A14, 92 %) inside it, plus a soft drop shadow (0, 9 px, blur 12, 50 %). The
quad (card-local px, k = h / 175): (−3.5k, 14k), (w + k, 1.5k), (w − 3.5k, h + 1.5k), (6.5k, h − 4k); for a 393 × 210
card (−4.2, 16.8), (394.2, 1.8), (388.8, 211.8), (7.8, 205.2). Squares: the same lean on 96 px, a 3 px white outline,
the inner ring #1A1A1A (shadow 0, 6, blur 8, 50 %), no headshot / "+" in the picture. Reference stills:
`page/stills/hover_ctf.jpg`, `hover_tdm.jpg`, `hover_ffa.jpg`, `hover_tile.jpg`, `outline_*.jpg`.

## 5. The lead's modules (pushed by ~22:00Z; code against this API now)

`GamemodesController.GamemodesMotion` (data + a Step-driven value clock; no TweenService, so specs and frozen captures
are deterministic). **Written:** `build/lead/code/GamemodesMotion.lua` (read it for every key; pushed to Studio as soon
as the lock frees):
```lua
local Motion = require(GamemodesController.GamemodesMotion)
Motion.T                 -- PLAN §5 / §5a / §5b numbers as data: Motion.T.Open.* (from the wipe's reveal; cards start at
                         -- CardDelay + j * CardStagger), .Hover.*, .Leave.*, .Lift.* (rollback), .Press.Steps / PickAfter,
                         -- .Ink.*, .Search.*, .Found.*, .Close.* (incl. Fly*, BarLandAt), .CloseXPress, .Squares.*,
                         -- .Party.*, .LeaderBubble. A spec = { T, S, D, Delay?, From?, To?, Stagger? }.
Motion.ease(style, dir, u) -> number      -- style "Linear" | "Quad" | "Cubic" | "Sine" | "Back" (overshoot 1.2 = the videos)
                                          -- | "RobloxBack" (1.70158: the Selected pop only); dir "In" | "Out" | "InOut"
local clock = Motion.clock()              -- one per screen; clock:step(dt) from the binder's Step
local a = clock:val(1)                    -- a.v = current value
a:to(0, Motion.T.Hover.BodyFade, extra?)  -- spec.Delay (+ extra) from now; no delay = replaces queued moves (the preview
                                          -- kit's rules: a delayed move keeps the ones that start before it)
a:tween(1.05, 0.10, "Quad", "Out", 0.06)  -- inline numbers
a:set(x); a:target(); a:busy()
clock:after(0.12, fn) -> id; clock:cancel(id); clock:clear(); clock:busy()
Motion.val(v0) -> a standalone value with its own clock (v:step(dt)); Motion.info(spec) -> TweenInfo
```
`GamemodesController.GamemodesLayout` (pure; PLAN §6 and `preview/gamemode.js` `GS.layout`). **Written:**
`build/lead/code/GamemodesLayout.lua`; besides the API below it has `Layout.CARDS[name]` (X, Y, W, H, TitleY,
TitleSize, TitleStroke, Ink, Face, Title, Subtitle.Fixed / .Figma, QueueId, ModeId, Short, Order), `Layout.CARD_ORDER`,
`SUBTITLE`, `CHIP`, `RING`, `HEADER`, `SQUARES`, `SELECTED`, `Layout.leanQuad(w, h)`, `Layout.rowX(n, j)`,
`Layout.toScreen(fit, boardX, boardY)`; `fit` also returns `Total` (= Board × Content), `Header` (star x, line ranges)
and `TopRow`:
```lua
local Layout = require(GamemodesController.GamemodesLayout)
Layout.detect({ Touch, Keyboard, Gamepad, TenFoot, Height, Force }) -> "PC" | "Console" | "Tablet" | "Phone"
    -- Force wins (gui attr ForceDevice / binder:SetDevice); TenFoot → Console; Touch and no Keyboard → Height < 500 → Phone, else Tablet; else PC
Layout.fit(W, H, device, uiScale?) -> {
    Device, Touch,                 -- Touch = Tablet / Phone
    Board,                         -- the Board's UIScale "Fit" = min(W / 1920, H / 1080) (× the UI Scale setting)
    Content, ContentCenter,        -- Content's UIScale "Scale" and its centre in board px (PC (960, 685.5); TV ×1.008 about the screen centre;
                                   --   tablet / phone: fills the screen as PLAN §6, phone under a 70 px ✕ row)
    Subtitles, SubtitleScale,      -- phone false; tablet 1.25; console 1.2
    HeaderScale,                   -- phone 1.15 (the stars and lines move out with it: StarLeftX, StarRightX, LineLeft / LineRight ranges)
    CloseX = { Size, Right, Top }, -- px in the safe area (phone 46 pt …)
}
Layout.backdrop(W, H) -> { Glow = { Center, Size }, SplatBL = { Center, Size, Rotation }, SplatBR = { … } }
Layout.CARDS / Layout.BOARD     -- the board geometry constants above, for the binder and the specs
```

## 6. The binder (gs-binder) — contract with GamemodesController

The lead's dispatcher hunk sends gui `Version == "GamemodeSelector"` to `require(GamemodesController.GamemodesSelector)`.
The module returns `{ bind = function(gui, actions) ... end }` like `GamemodesMinimal` / `GamemodesScreen`.
**Match the live controller exactly:** `script_read` GamemodesController (46,300 bytes / 1846114106 at 21:10Z; the
audit's perf hunks land on it in the next 30 min: re-read after audit-lobby-ui's window) and GamemodesMinimal (45,457 /
1181266009; the closest model: StayOpen, search in place, G4 / G5 / G7 / G16, keys, Found close through the
controller's FoundHold) and implement every method and field the controller calls, with the same arguments:
`bind(gui, actions)` with `actions = { Queue(card, queueId), Cancel(), Join(card), Soon(button), Back() }`; `Design`,
`StayOpen = true`; `SetHeadshot`, `SetRotation`, `SetVersion`, `SetSearching`, `SetMatchmaking`, `SetProfile`,
`SetPreferred`, `Reset`, `Prepare`, `PlayEntrance`, `Step(dt, serverNow)`, `GetDefault`, `Press(name)`, `Key`,
`Inspect`, `Destroy`.

**Extra surface for specs, previews and the playtest:** `SetDevice(kind | nil)` ("PC" / "Console" / "Tablet" / "Phone";
nil = detect), `Hover(name | nil)` (as if the mouse entered / left), `Focus(name)` (pad focus), and `Press(name)` taking
`CaptureTheFlagCard`, `TeamDeathmatchCard`, `FreeForAllCard`, `Me`, `InviteBtn`, `CloseX`, `Backdrop` (a mouse click on
the empty backdrop). `Inspect()` returns at least `{ Design, Device, Phase ("Hidden" | "Opening" | "Open" | "Closing"),
Focus, Hover, Searching (queueId | nil), Found, Board, Content, CloseX (shown), Party = { Heads, Plus },
Cards = { [name] = { Selected (0..1), Chip ("ARCADE" | "SEARCHING" | "FOUND"), Clock, Ring, Scale } }, Switches }`.

**Behaviour** = PLAN §5 (M1a–M11), §5a (E1, E2, E4, E6, E7, E8, E9; E3 / E5 only with HoverStyle "Lift"), §5b, §6, and
every ★ in §8. The essentials:
- Hover / pad focus = the Selected look: Selected UIScale 0.85 → 1 in 0.22 s Roblox Back Out (s 1.70158) + fade in
  0.08 s Quad Out; Body GroupTransparency → 1 over 0.08 s after 0.04 s; the card ×1.04 over 0.10 s Quad Out. Leave:
  Selected fades 0.10 s Quad Out while shrinking to 0.95 (Quad In); Body back 0.08 s; the card back to 1 in 0.10 s.
  Text stays upright and crisp on top. SearchGlow steps aside while the Selected look shows. **No ink on hover or focus.**
- Press (mouse down / touch down / pad A / Enter) = M3 (×0.96 0.06 → ×1.05 0.10 → ×1 0.10, Quad Out) + E6: a splat at
  the card's LEFT end in its `InkColor`, 1.45 × the card height, 10 % of the height in from the left edge, behind the
  cards (ClickInk); lands 0.12 s Back Out, holds 0.35 s, dries 0.42 s; a close removes it in 0.16 s. 0.12 s after the
  press: `actions.Queue(card, card.QueueId)` (the search shows ON the card: M6a, E9; the screen stays open, G4), or
  `actions.Cancel()` when it is the searched card (M6c); another card while searching = Queue the new one (the server
  re-queues). A party member who isn't the leader: the press, then the leader-only bubble (M11:
  `SoonBubble.show(card, { Text = "Your party leader starts the match" })`), no Queue. Party state from PartyController
  (require it; no controller change).
- SEARCHING m:ss counts from the search's start (server time, `serverNow`); MATCH FOUND! on Found (M6b); the controller's
  FoundHold closes the screen 1.2 s later (G5).
- Close (Backspace / pad B through LobbyController, the ✕, a MOUSE click on the empty backdrop, FoundHold) plays M7; with
  a search running or found, E7: the searched card (a CanvasGroup clone) flies into the Matching Bar's card. Esc is
  never bound. **Open question for gs-binder:** how a close can play before UiScreens hides the gui (ScreenPolicy
  Transition "Pop", Out 0.16 s): is there an exit hook (look at how Update List, Missions and Shop v2 play their exits)?
  If a change in UiScreens / LobbyController / GamemodesController is needed, send the lead the minimal hunk.
- Party row: `PartyController.PartyRow.new({ Lobby = function() return gui end, Open = function() PartyController:Open() end })`,
  `row:Set(PartyController:GetState().Members)` on bind and on `PartyController.Changed`; keep the row centred (shift
  `Party` 0.20 s Cubic Out); your headshot = rbxthumb AvatarHeadShot 150 (SetHeadshot); the crown and the "+" hiding at
  4/4 come from PartyRow (hidden, never greyed). "+" or a head → `PartyController:Open()` (the lead makes Party's Back
  return here, D22). M5 / E8: the squares wear the same Selected pop; "+" turns 90° in 0.20 s Back Out on hover.
- Gamepad: default = `GetDefault()` = the searched card > the last queued > TeamDeathmatchCard (G7). ◀ ▶ between cards,
  ▼ to the squares (you first), ◀ ▶ between squares, ▲ back to the card you left. SelectionImageObject = a blank frame
  (the Selected look IS the focus; no UiFx ring). A = press; X / C = stop the search; Enter = pick the focused card; B /
  Backspace = close (LobbyController's own bind). Keys come through the controller's `Key` path (its CAS
  "GamemodesMinimalKeys" at priority 3000: check how it calls the binder).
- Devices: `GamemodesLayout.detect` / `fit` on bind and on every viewport / input change; touch = press on touch-down,
  no hover; phones hide the subtitles; CloseX shows on touch (switch CloseX).
- UiScreens `UiFx.BindAll`s every GuiButton of a screen (hover ×1.04, press ×0.95): find how other Final screens keep
  their own motion (an opt-out attribute?) so the cards / squares / ✕ don't get both.
- The UI Scale setting (0.8–1.2): read it the way HudPolished does (gui `UiScaleSelf = true`) and pass it to `fit`.
- Reduce Motion is ignored game-wide (the user's pick): play everything. Nothing moves at rest (the SEARCHING clock is the
  only live motion).
- Last, as a rollback only: HoverStyle "Lift" (lift 8 px, ×1.035, deeper shadow, E3 shine, E5 rays 10°/s while hovered).

## 7. Hand-offs and order

1. Now: gs-import starts in Figma (no Studio needed); gs-binder and gs-specs read the code and write locally.
2. ~22:00Z: the lead pushes GamemodesMotion + GamemodesLayout and messages everyone with their checksums.
3. gs-import: "Figma done" (node ids) → the import (uploads + build, in lock windows between the audit's) → "template in
   Drafts" to lead, gs-binder, gs-specs.
4. gs-binder pushes its module when it compiles (a new script: no conflicts), then binds it in an Edit preview against the
   Drafts template; gs-specs runs its specs against the Drafts template + the binder; failures go to the owner.
5. After audit-lobby-ui's Remove Ranked hunks (~22:30–23:15Z): the lead's dispatcher + LobbyFlow hunks, the swap, the
   filtered suites, then the playtest (with the audit lead's OK).

## 8. The user's picks (do not change them; PLAN §8 has the full table)

D1 purple backdrop · D2 no #BFBFBF edge · D3 Backspace / B, a mouse click on the empty backdrop, a ✕ on touch only ·
D4 a click searches ON the card and the screen stays open (G4), Match found closes it 1.2 s later (G5) into the
Matching Bar · D5 no Duels / Ranked on this screen (their queues stay) · D6 CTF "Steal the enemy flag to score!", FFA
"The player with the most points wins!", your headshot · D7 CTF's bigger title · D9 the left-end splat in the card's
colour · D10 fly-in · D11 no live counts · D12 squares mirror the lobby row · D13 SEARCHING m:ss + lime ring, MATCH
FOUND! · D14 phone: content scaled up under a ✕ row, subtitles hidden · D15 TV 0.9 × 1.12, no glyphs · D16 focus starts
at G7 · D17 CTF keeps the Gun Game art · D19 open shine · D20 no mode pages · D21 SPAWN wipe on open · D22 Back from
Party returns here · D23 the white-outline Selected look on hover and pad focus. The user's standing rules: ink only on a
click, at a bar's LEFT end, in the button's own colour; hide what can't be used yet (pop it in), never grey it; hover
never recolours; nothing moves at rest; Reduce Motion stays ignored.

## 9. Reporting

SendMessage the lead ("Gamemode Selector plan with animations") at each milestone and at the end: what's done, the
checksums (also in CHECKSUMS.tsv), open questions, the checks you couldn't do. Put the same summary at the top of your
CHANGES.md. A message to a busy session is read at its next tool round: put anything urgent in the first line.
