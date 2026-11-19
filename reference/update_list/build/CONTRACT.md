# Update List build: contract (2026-11-11)

The user: "Build the Update List into Studio, scaled for Mobile, Console, and PC", then "Open up multiple chats/worktrees to
speed up the process". The plan is `reference/update_list/PLAN.md` (all 23 ★ picks applied: build them as written). The motion
numbers are the plan's §5 and the preview engine's (`reference/update_list/preview/updatelist.js`, the same numbers). Code facts:
`reference/update_list/source/CODEMAP.md` (from mirrors; re-read the LIVE scripts before editing).

Lead = this plan's session ("Updatelist frame UI plan"). Three linked sessions: **ul-data**, **ul-lobby**, **ul-screen**.
The project is not a git repo: no worktrees. Everyone shares `/Users/liamsantos/Roblox Splatoon` and ONE Studio (WIP).

## 1. Shared-Studio rules (everyone)

- Studio id `6aabb548-d4a2-4577-a016-1ad3431a079a` (WIP, placeId 116196356143708). Load the Studio tools with ToolSearch
  `select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__search_game_tree,mcp__Roblox_Studio__get_studio_state`.
- Read the memory note `wip-place-codebase` first (TestRunner, FreshRequire, MCP limits). **HTTP from execute_luau to 127.0.0.1 is
  blocked** (Assistant HTTP allowlist): create new scripts with `multi_edit` (className + empty old_string), edit existing ones
  with exact-string `multi_edit` hunks; for a big source, stage it into a StringValue in chunks and `UpdateSourceAsync` it after a
  length + `(h*31+byte) % 2^32` checksum check. A `X.spec` name: create under a plain name, then rename (dots split paths).
- Edit ONLY the scripts you own (§4). Need a change in someone else's script? SendMessage its owner (or the lead).
- **Never start or stop a playtest.** Edit-mode only. If Studio is in Play (someone else's), wait.
- Spec runs and big pushes take the lock `reference/update_list/build/.studio_lock` (`mkdir` = take it; write `owner` with
  your name + what + until when; `rm -r` = release). Filtered specs only (`RunDetailed({ Filter = "UpdateList" })` etc.), inside
  `task.spawn`, reading the `TESTS PASSED / FAILED … [filter: X]` line from the newest `~/Library/Logs/Roblox/*Studio*_last.log`.
  Never the full suite (the lead runs it).
- Before editing a live script, check its checksum against `ServerStorage.UpdateList_Rollback.<Name>_before` (attributes
  `Checksum`, `Length`, `Path`) or your own last after-checksum: another session or the user may have edited it.
- Keep `reference/update_list/build/<session>/CHANGES.md`: every script touched, before / after checksums + lengths, copies of
  new sources in `build/<session>/code/`, what you tested. Don't write memory notes (the lead does). End your turn with a short
  report to the lead (SendMessage to "Updatelist frame UI plan"): what is pushed, checksums, specs run, anything owed.
- Other Claude sessions may use this Studio (e.g. a weapon-inspection plan). The place-wide playtest lock is
  `reference/admin_dashboard/build/.playtest_lock` (`owner` file): never take it; the lead does the playtest.
- HudCorner, HudPolished and LobbyController are big, hot files. Edit with small unique hunks only, and re-read right before.

## 2. What exists now (lead, done)

- Draft `StarterGui.UI.Drafts.UpdateListScreen_Import` (Figma 1701:101 with the picks; 11 sizes 0.00 px, inner 0.00 px, every
  picture loaded). Tree (all GuiObjects AnchorPoint 0.5, 0.5; sizes / positions in scale):
  ```
  UpdateListScreen_Import (ScreenGui: IgnoreGuiInset, ScreenInsets DeviceSafeInsets, ZIndexBehavior Sibling, Enabled false,
  │                        attrs DesignWidth 1920 / DesignHeight 1080 / Figma)
  ├ Scaler (LocalScript: UIStroke / UIShadow scaling, FitLine labels past 100 px)
  └ Screen (Frame, full screen)
    ├ Scrim (Frame, Size 2,2 scale, black, BackgroundTransparency 0.2, ZIndex 0: the black 80 %, also under notches)
    └ Board (Frame, 16:9 UIAspectRatioConstraint FitWithinMaxSize, ZIndex 1)
      ├ Pager (Frame 350 x 76.2 at 960, 931.1)
      │ ├ Count (Frame) ├ Pill (ImageLabel, white, ImageTransparency 0.65) └ CountText (TextLabel "1/3", black, 0.65, FitLine)
      │ ├ NextBtn (ImageButton) ├ Box (Frame, white, 0.65) └ Glyph (TextLabel ">", black, 0.65)
      │ └ PrevBtn (ImageButton) ├ Box └ Glyph ("<")
      ├ CloseBtn (ImageButton 75 x 76 at 1699.5, 158) ├ Box └ Glyph ("X")
      ├ Title (Frame) ├ Shadow (TextLabel) └ Text (TextLabel "WHAT’S NEW")
      └ Cards (Frame 1550 x 459 at 958, 539.5)
        └ Card1 … Card4 (ImageButton 350 x 459; Card1 at x 175 in Cards, 400 px steps)
          ├ Art (ImageLabel 350 x 336, the update picture, ScaleType Stretch)
          ├ Panel (ImageLabel 352 x 154, white torn panel, ImageColor3 white)
          ├ UpdateName (TextLabel, paragraph box 225 x 57.7 at 135.5, 360.9 in the card; left; #151515; Figma 21.9 -> 25.3 px)
          ├ Description (TextLabel, paragraph box 273 x 55.8 at 160.5, 417.9; left; #3A3A3A; 15.8 px)
          └ Tag (TextLabel "UPDATE 5", Rotation -90, 82 x 15.8 at 329, 372.05, left = its bottom end, #3A3A3A 40 %, FitLine)
  ```
  Paragraph labels are built TextScaled: the binder sets TextScaled = false, TextWrapped = true, TextSize = design px x the
  board's scale (Board.AbsoluteSize.Y / 1080), TextYAlignment Top, TextTruncate AtEnd (keep the UITextSizeConstraint off them).
- Pictures (uploaded 11-11): panel `rbxassetid://104578988844899` (704 x 308 PNG = 2 x 352 x 154; 9-slice SliceCenter
  Rect(40, 60, 664, 264) for the opened card), pill `rbxassetid://136009915459530`. Sample update pictures (700 x 672):
  inspect 80668492854686, parties 79973072185837, sniper 136812102879088, thirdp 103759012617544, arsenal 76316938167879,
  skins 102114117333381, raincloud 106138414045781, ffa 98291442862906, specials 84329480351948, grenade 104528174874275,
  tidepool 83942664520413 (spare). Files: `reference/update_list_figma_export/` (`uploads.json`).
- Rollback snapshots of every live script below: `ServerStorage.UpdateList_Rollback.<Name>_before` (taken before launch).

## 3. Interfaces (code against these names)

**ReplicatedStorage.Shared.Config.UpdateLog** (ModuleScript, data only, ul-data). Returns the list in PLAN §4b's shape, oldest
first, the 10 sample blocks of the plan (Updates 3–5: ROCKET LAUNCHER, 36 NEW SKINS, RAIN CLOUD, FREE FOR ALL, SPLASH SPECIAL,
INK GRENADES, WEAPON INSPECT, PARTIES ARE HERE!, SNIPER REBUILT, THIRD PERSON — copy, dates and order exactly as
`UL.LOG` in `preview/updatelist.js`, Date as "YYYY-MM-DD") with the ids above. A header comment says how to add one (PLAN §4b).

**ReplicatedStorage.Shared.UpdateLogModel** (ModuleScript, ul-data). Pure, no Instances:
- `entries(): {Entry}` — valid blocks, newest Update first, blocks of one Update in written order. `Entry = { Update: number,
  Name: string, Description: string, Image: string, Date: string, DateText: string ("10 Nov 2026"), Index: number }`. Invalid
  blocks (Update not a whole number >= 1, Name 1–40 chars, Description 1–300, Image not "rbxassetid://<digits>", bad Date) are
  skipped; `problems(): {string}` lists them (the controller `warn`s them once).
- `latest(): number` (0 when there is no valid block) · `pages(perPage: number): {{Entry}}` · `pageCount(perPage): number`
  (at least 1) · `isNew(entry, lastSeen: number): boolean` (entry.Update > lastSeen).
- `setSource(list)` / `reset()` for specs only.

**Setting `LastSeenUpdate`** (ul-data): a Hidden number in `Shared.Config.SettingsConfig` (Default 0, Min 0, Max 1000000), in
`Types.Player` PlayerSettings, saved with the existing RequestSaveSettings path. Read `SettingsController:GetValue("LastSeenUpdate")`,
write `SettingsController:Set("LastSeenUpdate", n)` (ul-data confirms the exact live calls and puts them in its report).

**StarterPlayer.StarterPlayerScripts.Client.Controllers.UpdateListController** (ModuleScript + children, ul-screen):
- `:Open(opts: { Source: "TopBar" | "Join" }?)` → through `LobbyController:OpenScreen("UpdateList", …)` like Party: the SPAWN
  wipe for "TopBar" (D2), NO wipe for "Join" (M14); M1 runs at `OnReveal`. `:Close()` (M8, no wipe, `LobbyController:Back()`).
  `:IsOpen()`, `:ShouldAutoOpen(): boolean` (enabled, AutoOpen on, `latest() > LastSeenUpdate`, not already shown this session),
  `:MarkSeen()` (LastSeenUpdate = latest(); called on close).
- Children: `UpdateListScreen` (the binder), `UpdateListMotion` (§5 as data + tween helpers), `UpdateListLayout` (§6 device
  geometry: pc / tv / tablet / phone, from `UL.geom` in the preview engine).
- Attribute switches on the controller: `Enabled` (false = News says "Soon!" again), `AutoOpen`, `Wrap`, `Shine`, `InkFx`,
  `Blur`, `DetailCard` (all true).
- `UpdateListController.Changed` (signal or BindableEvent) fires on open / close, so the lobby can gate other pop-ups.

**Screen name** `UpdateListScreen` (the live ScreenGui the lead makes from the draft, same tree as §2, name without
`_Import`). LobbyFlow route name `"UpdateList"`.

## 4. Ownership (one writer per script)

| Session | Owns (create / edit) |
|---|---|
| **ul-data** | NEW `ReplicatedStorage.Shared.Config.UpdateLog`, NEW `ReplicatedStorage.Shared.UpdateLogModel`; EDIT `ReplicatedStorage.Shared.Config.SettingsConfig` (LastSeenUpdate only), `ReplicatedStorage.Shared.Types.Player` (the field only); NEW specs `ServerStorage.Tests.UpdateList.UpdateLogModel.spec` (+ the setting's spec cases where the settings specs live) |
| **ul-lobby** | EDIT `…LobbyController.Screens.LobbyScreen.HudCorner` (News → Update List: label, route, "Soon!" fallback when Enabled is false or `latest() == 0`, D1 / D23), `…LobbyController.LobbyFlow` (ScreenNames / route "UpdateList"), `…LobbyController` (actions.Open / Has for "UpdateList" if that is where they live; the join auto-open call with the bundle card's gate, D14, in a module field: LobbyController is at the 200-local limit), `…Screens.MonetizationPackScreen` (the bundle card waits while the Update List is open or about to open), `…LobbyController.InputRouting` only if needed; specs `ServerStorage.Tests.Lobby.LobbyHudCorner.spec`, `LobbyFlow.spec` (News cases) |
| **ul-screen** | NEW `…Client.Controllers.UpdateListController` and its children; NEW specs `ServerStorage.Tests.UpdateList.UpdateListScreen.spec` (bind against a clone of the draft / template in Edit) |
| **lead** | The live ScreenGui `StarterGui.UI.UpdateListScreen` (from the draft), `ReplicatedStorage.Shared.Types.Keys` (UiScreens), `…UiScreens.ScreenPolicy` (Menu −4, OpenWipe = true, FreeCursor), `ServerStorage.Tests.UIKit.UiScreens.spec` (counts); the full suite, previews, the playtest, CHANGES, rollback, memory |

Until the lead registers the live screen, ul-screen tests against `StarterGui.UI.Drafts.UpdateListScreen_Import` (clone it in
specs; never Enable or edit the draft). The lead messages everyone when `UI.UpdateListScreen` + ScreenPolicy are live.

## 5. The user's picks to build (PLAN §8, all ★, applied 11-11)

D1 News becomes "Update List" (same slot / icon). D2 SPAWN wipe at menu speed from the top bar. D3 newest Update first. D4 the
description starts under the name (3 lines under a two-line name, 4 under one line; "…"; long names shrink to 70 % at most).
D5 importer text sizes (FredokaOne x 1.155). D6 pager 35 %, a box lights to 100 % + grows 6 % on hover / press / key / wheel.
D7 the ✕ box + Backspace / B / a click on the dark space close. D8 a card grows into the whole update (detail; sideways on
phones). D9 "1/1" alone, arrows only from page 2 (pop in 0.28 s Back Out); a short last page centred. D10 touch layouts, 3 a
page: phones names only (x 1.25), the detail sideways; tablets keep the description. D11 wrap. D12 UpdateLog module. D13 Q / E,
LB / RB, ◀ ▶ past the edge, the wheel (one page per notch, 0.18 s gate), swipe (1 : 1, 18 % or a flick, 0.26 / 0.22 s). D14
auto-open once per new update after the loading screen, before the bundle card, not after a match. D15 the hidden setting. D16
new updates shine once (UI.CardShine), no NEW badge, nothing on the top bar. D17 sample pictures. D19 black 80 % + Blur 6, no
border. D20 page 1 on open. D21 others dim to 30 % while a card is open. D22 Menu screen like Party. D23 empty log keeps "Soon!".
Ink (I1–I4): white splats only on a click (pager boxes centred 108 px ±14°, ✕ centred, the opened card's panel left end), none
on hover / focus; use the game's InkSplat kit (`Client.UI.InkSplat`) as the other menus do. Earlier picks it keeps: PLAN §2.
