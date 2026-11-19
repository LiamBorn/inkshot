# FinalInventory pages build: shared contract

Written by the lead session ("FinalInventory frame design plan") on 2026-11-11, before any build session starts. Every
session codes against the names here. If something is wrong or missing, message the lead; don't invent a different name.
The lead updates this file and messages every session when it changes (a dated line under §9).

## 0. What we're building

The user, 2026-11-11: "Build this plan within Studio under WIP place", then "Open up multiple chats/worktrees to speed up
the process".

- **The plan:** `reference/final_inventory_v2/PLAN.md`. Read its top (the 11-11 rounds), §3 How it will look, §4 the
  element table, §5 every tween (M1–M22), §5a ink (I1–I11), §5b effects (E1–E15), §6 scaling, §7 Building it, §8 the
  decisions. **Every ★ D1–D29 applies**, plus the user's 11-11 rounds: the count splat on EVERY card (skins / titles
  x1), the Selected look POPS UP on hover (0.22 s Back Out from 0.85), CONTENTS removed from crate pop-ups (amounts
  centred), the empty state has NO "Nothing here yet" title.
- **The motion reference:** the preview engine `reference/final_inventory_v2/preview/finalinventory.js` (+ `demos.js`):
  `BOARD`, `touchGeom`, `buildCard`, the strip (`relOf`, `fadeX`, `placeAt`, `moveTo`), the pager, `rowLayout`,
  `fillPop`, `ui.turn / wheel / drag / release / popOpen / popClose / equip / openCrates / returnFrom / removeCard / add`.
  When PLAN.md and the preview disagree, **the preview's numbers win**. Videos: `reference/final_inventory_v2/videos/`
  (tour, pages, popup, open, console, phone, scaling); look at a moment with `reference/final_inventory_v2/tools/sheet`.
- **The Figma frame:** Splatoon UI `6bTQxv11dp3IMSu63qjgwm`, page InkShot `863:146`, group **`FInalInventory`
  `1606:1144`** (1920 × 1080 at (−6587, 11300); board = `Base Color` `1606:1145`). Never edit or move the user's layers
  (temporary off-canvas copies for exports are fine, deleted by id). Notable nodes: rarity cards in `Item Cards · Row 1`
  `1620:1499`, `Row 2` `1620:1565`, `Row 3` `2001:318`; hidden `Selected · Legendary · Koi Crate` `1967:323`;
  `Empty Slots` `1987:46` (+ `Empty Slot 1–7` `2001:319–325`); `Pager` `1972:98`; hidden `Pager Click Splats (on click
  only)` `2001:349`; pop-up `CrateOpening` `1633:1803` with hidden `Skin / Title (state)` `2001:340` and hidden
  `Description (consumable state)` `1643:43`; parked hidden `2004:38` (CONTENTS, removed); hidden `Empty (state)`
  `1643:49` (one line + SHOP).
- **Where it goes:** a **fourth look `Pages`** inside the live `StarterGui.UI.InventoryScreen` (beside `Screen` = V2,
  `Minimal` = Lobby Minimal and `Final` = the 11-05 look, live today). ScreenGui name, DisplayOrder 42, the LobbyFlow id
  `Inventory`, the badge rule (hidden) stay. **Rollback = `Look = "Final"`**, no code change. The Final look and its
  binder must keep working exactly as today (it is the rollback): every shared module change is ADDITIVE.

The user's standing rules (never break them):
- A button's ink splat lands at its **LEFT end**, **only on a click** (never on hover / pad focus), in the **button's own
  colour** (INSPECT / PREVIEW `#5AB2FF`, amounts and EQUIP `#49F365`, BACK `#FF3D5E`, the X `#F34949`, pager arrows
  `#F4B4B4` centred on the square, "+" gold / blue).
- **Hide what can't be used**, pop it in when it can (UIScale 0 → 1, 0.28 Back Out). Amounts = `InventoryModel.useCounts`
  (1 → x1 · 3 → x1 x3 · 5 → x1 x5 · 7 → x1 x5 x7 · 10+ → x1 x5 x10). Pager arrows hidden on one page.
- Only the **bold halftone** on the selected pop-up button; no panel halftone, no stripes, no corner / border splats, no
  card halftone, no gooey / animated border, **no dim** behind the pop-up, no idle loops except the Legendary shine.
- **Reduce Motion is ignored game-wide** (the user's own Player has it on): never add a reduced-motion branch.
- The SPAWN splat wipe plays on open (UiScreens already does it when `gui.Minimal` is not Visible).
- Never silently undo an earlier pick of the user's (memory `owner-picks-in-plans`).

## 1. Studio and the sharing rules (every session)

- `studio_id = 0303b932-e19f-4d85-a3a6-2bf7cb91a582` (since the user's restart ~01:33Z; was 8d7e5f7d-…, 6aabb548-…; it changes on a reconnect:
  `list_roblox_studios`, place "WIP (placeId: 116196356143708)").
- Load the tools with ToolSearch `select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__search_game_tree,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__screen_capture,mcp__Roblox_Studio__list_roblox_studios`
  (+ `mcp__Roblox_Studio__upload_image` for the import).
- Read first (`~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/`): `wip-place-codebase.md` (sandbox limits,
  FreshRequire, the test runner), `final-inventory-plan.md` (how the 11-05 Final look was built and its lessons),
  `final-inventory-pages-plan.md` (this plan), and the go-live gotchas
  `~/.claude/skills/roblox-ui-go-live/references/gotchas.md`.
- **Read-only source copies** (the 07:00 autosave, every script):
  `/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/017819ae-957c-4a0b-96ce-5b66e7805a36/scratchpad/as9/src/<dotted path>.lua`
  (e.g. `StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryScreenFinal.lua`). Studio is
  the truth: before you edit any script, `script_read` it (or checksum it in Studio) and work from that.
  Code map of the live Inventory: `reference/final_inventory_v2/source/CODEMAP.md`.
- **Checksum** everywhere = `(h * 31 + byte) mod 2^32` over the source bytes (+ the length).
- **Pushing code (Studio's HttpService refuses localhost, "Assistant HTTP allowlist"):**
  - **A new script you own:** `multi_edit` with `className` and one edit `old_string: ""` = the whole source; then
    checksum it in Studio against your local file.
  - **Replacing a script you own** (or anything over ~60 KB): stage it — `multi_edit` creates
    `ServerStorage.InvPagesStage.<session>_<Name>` (ModuleScript, the whole file; split into `_part1..N` if one call
    fails), then ONE `execute_luau` checks the stage's length + checksum = your local file's, `loadstring` compiles it, the
    target's current checksum is the one you expect, fetches the source into a local first and calls
    `ScriptEditorService:UpdateSourceAsync(target, function() return src end)` (the callback must not yield), re-checks the
    target's checksum and destroys the stage.
  - **A shared script you don't own:** only `multi_edit` exact-string hunks, after checking its current checksum; mirror
    the edit locally, re-check, and message its owner what you changed (other builds' owners too, §1 "Other builds").
  - Specs: create under a plain name with `multi_edit`, then rename to `X.spec` with execute_luau.
- **Locks** (`mkdir` = take it; write an `owner` file: session, what, until when; `rm -r` = release; wait in a
  background loop, never in a foreground sleep):
  - `reference/final_inventory_v2/build/.studio_lock` — ours: take it for every spec run, template build and push bigger
    than a few KB; hold it for minutes, not hours. **Since 01:0xZ (the Shop v2 build resumed) the two builds' locks are one
    queue:** before taking ours, wait until `reference/shop_v2/build/.studio_lock` is free too (never take theirs); they
    do the mirror image.
  - `reference/admin_dashboard/build/.figma_lock` — the Figma page "TEMP import sheet (delete me)": one at a time across
    ALL builds (the Shop v2 import may hold it). Delete only your own TEMP page, by id.
  - `reference/admin_dashboard/build/.playtest_lock` — place-wide playtests and full suites: **the lead only**. While
    anyone holds it (now: the weapon inspection plan, since 17:13 EST), Studio is in Play: do local work, read the Server
    datamodel only if you must, and wait for Edit before any write.
- **Never** start or stop a playtest, never run the full suite: filtered specs only (`RunDetailed({ Filter =
  "Inventory/..." })` through FreshRequire), each `execute_luau` under ~25 s (long runs in `task.spawn`, the result
  written to an attribute you poll).
- **Studio must be drawing** for TweenService and `screen_capture` (Mac unlocked, window not minimized). Drive everything
  a spec checks from your own `Step(dt)` clock, never from TweenService.
- **Hot files only the lead edits:** the live `StarterGui.UI.InventoryScreen`, the dispatcher
  `IC.InventoryScreen`, `IC.InventoryScreenFinal` (the rollback), `UiScreens`, `LobbyController` (also edited by
  the Shop v2 and Update List builds: ask the lead), `CrateController`, `Client.UI.InkSplat`, `Client.UI.CardShine`.
- **Records:** keep `reference/final_inventory_v2/build/<your folder>/CHANGES.md` with before / after copies and
  checksums of every script you touch. Don't write memory files.
- **Reporting:** SendMessage to the lead's exact title **"FinalInventory frame design plan"**: when you push something
  others need, when you finish, when you're blocked. Say what is pushed (path + bytes + checksum), which specs ran
  (pass / fail), what is owed. Messages to busy sessions arrive at their next tool round.
- **Other builds in this Studio right now** (don't touch their files without the owner's OK; message them if you must):
  - Shop v2 (lead "Splatoon Page InkShot frame"; "Shop v2 build: import + page template", "Shop v2 build: page binder +
    motion", "Shop v2 build: store systems"). **"Shop v2 build: store systems" owns `RequestSchemas`, Remotes / Types.Net
    entries for RequestGiftCheck, `UIKit.Contracts.spec` and `QA.Integration.RemoteFuzz.spec` edits**: inv2-data adds
    RequestEquipTitle to the same files with exact-string hunks and tells that session each time. Its lock:
    `reference/shop_v2/build/.studio_lock`.
  - Update List (lead "Updatelist frame UI plan"; "Update List: data + seen mark", "Update List: screen code", "Update
    List: top bar + join pop"): owns HudCorner, LobbyFlow, MonetizationPackScreen, InputRouting edits and small
    LobbyController hunks. Its lead already changed (22:xxZ) UiScreens.Keys, ScreenPolicy and the UIKit specs UiScreens /
    **Contracts (screen count 26 → 27)** / OpenWipe, SettingsConfig, Types.Player; new UpdateListScreen +
    UpdateListController. So `UIKit.Contracts.spec` has hunks from BOTH other builds: re-read it right before any edit.
    The Update List may auto-open on join (close it in playtests). Its spec lock: `reference/update_list/build/.studio_lock`.
  - "Weapon inspection animations plan": runs playtests (holds the playtest lock now).

## 2. Who owns what

`IC` = `StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController`. Specs live in
`ServerStorage.Tests.Inventory` unless said otherwise. Folders are under `reference/final_inventory_v2/build/`.

| Session (exact title) | Short | Owns (Studio) | Folder |
|---|---|---|---|
| FinalInventory frame design plan | **lead** | this contract; `IC.InventoryMotion` (a new `Pages` section, §5, pushed first); `IC.InventoryLayout` (a new `pages` function family, §4.4); `IC.InventoryPad` (paging options, §4.5); the dispatcher `IC.InventoryScreen` (`designOf` → "Pages"); the swap / rollback of the live template; integration previews; the suites; every playtest; CHANGES.md; PLAN status; memory | `lead/` |
| Inventory pages: Figma import + template | **inv2-import** | the import `StarterGui.UI.Drafts.InventoryScreen_PagesImport` (figma-roblox-ui-import `--board`), every uploaded picture, and the runtime template `StarterGui.UI.Drafts.InventoryScreen_Pages` (§3) | `import/` + `reference/final_inventory_v2_figma_export/` |
| Inventory pages: InventoryScreenPages binder | **inv2-binder** | `IC.InventoryScreenPages` (§4.1) + `IC.InventoryPagesStandIn` (a code-built copy of §3 for smoke tests and specs) + `InventoryPages.spec` | `binder/` |
| Inventory pages: data, title remote + actions | **inv2-data** | a marked **"Pages"** section appended to `IC.InventoryModel` (§4.3); `IC.Flow` additions (§4.2); `IC` (InventoryController) actions + results (§4.2); the server **RequestEquipTitle** (§4.6: TitleService, Remotes, RequestSchemas, Types.Net, Contracts / RemoteFuzz entries); specs `InventoryModelPages.spec`, `InventoryController.spec` additions, `Tests.Titles.EquipTitleRemote.spec` | `data/` |

## 3. The template (inv2-import builds it; everyone else codes against these names)

`StarterGui.UI.Drafts.InventoryScreen_Pages` is a ScreenGui (Enabled = false) holding one Frame **`Pages`**; at the swap
the lead moves `Pages` into the live `UI.InventoryScreen` and sets `Look = "Pages"`. Design px = the 1920 × 1080 board
(the Figma frame from its Base Color corner); the importer converts them to Scale. AnchorPoint 0.5, 0.5 on every
GuiObject. Fredoka → FredokaOne at TextSize 1.155 × Figma px. **Reuse the live `UI.InventoryScreen.Final` parts and
their already-uploaded pictures wherever the Figma is unchanged** (Background / Pattern, BACK, the coin / gem bars, the
whole pop-up incl. Box, X, Desc, Open1–3, Notice, Flash, FocusRing): clone them from `Final` and keep their names. New
uploads: the 5 rarity bodies + 5 Selected looks (exported 2× from the frame; the plan's
`reference/final_inventory_v2/preview/art/inv/card_<Rarity>.png` / `sel_<Rarity>.png` are exactly these, 480 × 580 = 240 ×
290 board px placed at (−20, −20) from the card's top-left), the Empty Slot well, the pager's arrow chevron if it can't be
a TextLabel, and the pop-up's INSPECT / EQUIP art if it differs from the amounts' art.

```
Pages                       Frame, full screen, BackgroundTransparency 1, Visible = false (the binder shows it)
                            attrs: Version "InventoryPages", Figma "1606:1144 FInalInventory", DesignWidth 1920, DesignHeight 1080
  Background                Frame #FF5C5C covering the whole screen at any aspect (outside the Board too)
    Pattern                 ImageLabel (as Final's)
  Board                     Frame: the 1920 × 1080 board, centred, UIAspectRatioConstraint 16:9 (the importer's --board)
    Wells                   Frame, transparent, the Band's box: the binder clones Templates.Well into it per slot
    Band                    Frame, transparent, x 360–1560 / y 100–960 board px, ClipsDescendants = FALSE (the strip has no
                            hard clip: cards fade by their centre x, §5). The binder makes the runtime page frames here.
    Pager                   Frame = the Figma Pager group's box (its top-left at (785, 972), 350 × 76.16). The group's 35 %
                            is written as each part's own transparency (Image 0.65 / Background 0.65 / Text 0.65).
      PrevBtn               ImageButton, the ‹ square (75 × 76, #F4B4B4) > Pose (UIScale), Box (Frame or ImageLabel #F4B4B4),
                            Label (TextLabel ">" turned 180°, #7A3A3A FredokaOne 46.2), Splat (ImageLabel, hidden: the Map
                            Voting splat #F4B4B4, 94.15 × 92.29, 4 px above the square's centre, Rotation +14 (measured)), Glyph (ImageLabel or
                            TextLabel "LB", hidden; console only)
      Count                 Frame = the Page Count pill (186.94 × 76.16) > Pill (the pill shape #F4B4B4), Clip (Frame,
                            ClipsDescendants) > LabelA (TextLabel "1/3"), LabelB (TextLabel, TextTransparency 1)
      NextBtn               ImageButton, the › square: as PrevBtn (Label ">", Splat Rotation −14, Glyph "RB")
    Left                    Frame (pinned left on wide screens) > BackBtn (as Final: Art, Label "BACK", Splat, Pose)
    Right                   Frame (pinned right) > Coins, Gems (as Final: Holder, Icon, Amount, PlusBtn > Art, Label, Splat,
                            Pose; Gain)
    Popup                   as Final's Popup (Visible = false): Pose, Flash > Ink1 / Ink2, Box, CloseBtn (Splat, X, Pose),
                            Title, Art, Owned, Desc (Bg, Line1, Line2), Open1 / Open2 / Open3 (Pose, Art, Texture, Splat,
                            Label, Spinner), Notice — PLUS:
      ArtView               Frame = the Art box (transparent): holder for a skin's ViewportFrame / a title's TitleRender
      Rarity                TextLabel (hidden): "Legendary · Ink Burst Rifle" in the rarity colour (Figma 2001:340's line)
      InspectBtn            ImageButton (hidden; Figma 2001:340's INSPECT, #5AB2FF, 159 × 50) > Pose, Art, Texture (bold
                            halftone, ImageTransparency 1 at rest), Splat (hidden, #5AB2FF, at the LEFT end), Label "INSPECT"
      EquipBtn              ImageButton (hidden; 2001:340's EQUIP, #49F365, 159 × 50) > Pose, Art, Texture, Splat (#49F365,
                            LEFT end), Label "EQUIP"
      ContentsBtn, List     (hidden, cloned from Final: only used when InventoryMotion.Pages.Contents = true; default off)
    Empty                   Frame (hidden; the edited Empty (state) 1643:49) > Sub ("Open crates and play Missions to fill
                            it"), ShopBtn (ImageButton > Art, Label "SHOP", Splat hidden, Pose). NO Title.
    FlyLayer                Frame, full board, transparent, above everything: ink droplets
    FocusRing               Frame (hidden): as Final's (white 4 px UIStroke + green glow)
  Templates                 Frame, Visible = false: parts the binder clones
    Card                    ImageButton, transparent, 194.4 × 241.2 (the card box; slot 1's top-left at (439.4, 148))
                            attrs: Body_Common, Body_Uncommon, Body_Rare, Body_Epic, Body_Legendary, Sel_Common … Sel_Legendary
                            = "rbxassetid://…" (the binder sets Body / Selected .Image by rarity)
      Pose                  UIScale (M2 grow 1.04, M3 press 0.96)
      Body                  ImageLabel 240 × 290 at (−20, −20) from the card's top-left (the rarity body, Legendary at rest)
      SelectedArt           ImageLabel 240 × 290 at (−20, −20), ImageTransparency 1 at rest > SelPose (UIScale 1)
                            (renamed from "Selected" 00:3xZ: a child named Selected collides with GuiObject.Selected)
      Shine                 Frame, ClipsDescendants, the face (5.3, 5.3, 183.8 × 230.6): UI.CardShine mounts its band here
      Item                  ImageLabel (crates / boosts: the Figma Item box (43.9, 69.1, 106.4 × 104.4)), ScaleType Fit
      ItemWide              Frame (10, 72, 174.4 × 100), transparent: holder for a skin's ViewportFrame / a title's TitleRender
      ItemName              TextLabel (centred, (9, 182.2, 176.4 × 18), FredokaOne 17.1, white)
      Subtitle              TextLabel (centred, (9, 200.2, 176.4 × 13), FredokaOne 12.6, the Figma grey; "Equipped" #49F365)
      Count                 Frame 80 × 80 (centre (2.9, 2.9) = the card's top-left corner) > Splat (ImageLabel, the white Map
                            Voting splat, ImageColor3 #49F365, 62.76 × 61.53 as measured, Rotation −10.41), Clip (Frame at
                            (0, 24) 80 × 32, ClipsDescendants) > LabelA ("x7", FredokaOne 24.9), LabelB (TextTransparency 1)
    Well                    ImageLabel: the Empty Slot silhouette (194.4 × 241.2), ImageColor3 black, ImageTransparency 0.84
```

- If the import needs a different structure, keep these names on the parts the binder touches and message the lead +
  inv2-binder at once.
- inv2-import writes `import/README.md`: the final tree, the picture → asset id table, the 11-size check results.
- inv2-binder starts before the template lands: code against these names with `IC.InventoryPagesStandIn`, then switch to
  the real `Drafts.InventoryScreen_Pages` when inv2-import messages "template ready".

## 4. Module APIs

### 4.1 `IC.InventoryScreenPages` (inv2-binder)

**Start from a copy of `IC.InventoryScreenFinal`** (its return-from-the-crate-frame, hold, Busy, USE chain, transparency
and Reset rules are proven live) and change what the plan changes. Same API, so InventoryController's calls are unchanged:
- `InventoryScreenPages.bind(gui, actions) -> binder`, actions = `{ Back, Open(id, n), Use(id, slot?), Seen(id),
  Equip(kind: "Skin" | "Title", id), Inspect(kind, id), Shop(where: "Coins" | "Gems"), MarkNew(keys: { string }) }` (the four new
  ones may be missing: treat a missing action as "Soon!" via InventoryFx:Soon).
- `:SetState(state)` (Flow.State + §4.2's new fields), `:PlayEntrance()`, `:Step(dt)`, `:Reset()`, `:Destroy()`,
  `:GetDefault()`, `:Inspect()`; `:OpenCard(key) -> boolean`, `:CloseCard()`, `:IsCardOpen()`, `:CardItem()`,
  `:HandleBack()`, `:SetTab()` (no-op), **`:CycleTab(dir)` = a page turn** (M16), `:Throw(id) -> 0`,
  `:Feedback(kind, id, text?)` ("OpenRefused", "Used", "UseRefused", **"Equipped", "EquipRefused", "ShopRefused"** (id = "Coins" | "Gems": the Shop could not open → "Soon!" on that button)), `:PunchCount(id)`,
  `:Refit()`, `:SetDevice(...)`, `:SetViewport(size?)`; new: `:TurnPage(dir) -> boolean`, `:GoPage(n)`, `:Page()`,
  `:PageCount()`.
- Test hooks `_press(name)` / `_hover(name, on)` (names: `"Card_<Key>"`, `"Open1".."Open3"`, `"Inspect"`, `"Equip"`,
  `"Close"`, `"Back"`, `"CoinsPlus"`, `"GemsPlus"`, `"Shop"`, `"Outside"`, `"Prev"`, `"Next"`), `_wheel(z)`, `_drag(dx)`,
  `_release(vx)`.
- `:Inspect()` returns `Design = "Pages"`, `Mode`, `Device`, `Page`, `Pages`, `PerPage`, `Strip = { Pos, Target, Moving }`,
  `Cards` (Key, Kind, Count, Rarity, Page, Slot, Box, Fade, Selected), `Pager = { Text, Arrows }`, `Popup = { Open, Key,
  Kind, Buttons, Amounts }`, `Empty`, `Coins`, `Gems`, `Busy`, `Focus`, running motion / ink counts.

Behaviour (PLAN §5 M1–M22, §5a I1–I11, §5b E1–E15, §6; the preview is the reference; numbers from
`InventoryMotion.Pages` and the existing `InventoryMotion.T`):
- Cards = `InventoryModel.pagesCards(state)` in that order (D2 / D3), split into pages of `geo.PerPage` from
  `InventoryLayout.pages(mode, viewport)` (PC / Wide / Console 15, Tablet 10, Phone 5). Body / Selected pictures by
  `card.Rarity`. The count splat on EVERY card (`Pages.CountOnAll`). Subtitles hidden on touch (`geo.Subtitles = false`).
- **The strip:** page p's cards sit at `rel(p) × geo.Pitch + slotX` (rel wraps with 2+ pages, §5 `relPage`); a turn eases
  the strip position (0.30 Cubic Out, retargets from where it is mid-slide, no queue); each card's (and well's) fade =
  smoothstep of its centre x in `geo.Fade = { L0, L1, R1, R0 }` written every frame **only while the strip moves** (and once
  at rest), through the live `fadeTree` way (each descendant's own transparency × the fade; no CanvasGroups). Cards with
  fade 0 are Visible = false. **D14: page 1 on every open.**
- **Input:** CycleTab (Q / E, LB / RB) turns; the wheel turns one page per notch (down = next), at most one per 0.18 s,
  ignored while a pop-up is open, only while the screen is shown (UserInputService.InputChanged MouseWheel; mark it
  handled so the lobby camera ignores it); touch swipe follows the finger 1 : 1 and turns past 18 % of the pitch or on a
  flick (≥ `Pages.Swipe.Flick` px/s), else springs back (0.22 s); the ‹ › buttons (M3 + I11 pink splat centred); a key /
  bumper / wheel turn lights that arrow to full for 0.22 s (0.08 up, 0.16 down).
- **Pager (D7–D9, M20):** "page/pages" in LabelA; the count rolls (0.18 Cubic Out) up for next, down for previous; the
  pill bumps +10 % (0.20 Quad Out) when the page COUNT changes; the arrows are hidden with one page, pop in (0.28 Back Out,
  40 ms apart) when page 2 opens, shrink out (0.6 + fade, 0.16 Cubic In) when it closes; at rest every part keeps its 35 %
  look; hover lights an arrow to full + 6 %.
- **Cards:** M1 drop-in for the shown page only (other pages are placed at rest, invisible); M2 hover / focus = grow 4 %,
  item lift 8 px, **the Selected picture pops up** (SelPose 0.85 → 1, 0.22 Back Out with Roblox's 1.70158 overshoot,
  ImageTransparency 1 → 0 in 0.08 Quad Out; leave = fade 0.10 + SelPose 0.95 0.10 Quad In); the card whose pop-up is open
  keeps it. M21 a NEW card shines once (CardShine band, 0.8 s, 80 ms apart) the first time it is on the shown page with no
  pop-up over it, then `actions.MarkNew({ card.SeenKey })`; M22 Legendary cards loop the band every 2 s (as Final).
- **Skins / titles art (D23):** a skin = `WeaponModels.icon(viewportOrLabel, card.ItemId, card.SkinId, tilt)` (see how
  `EquipController.EquipViewV3` / FinalWeapons call it) in `ItemWide`, created only for the shown page (+ the
  neighbour while sliding), destroyed when it leaves; a title = `TitleRender.new(ItemWide, id, name, { Size, Surface =
  "Preview" })`, `:Step` only while visible.
- **Pop-ups (D17, D26, D29):** one `Popup`, filled per `card.Kind`:
  - Crate: Title, Art (crate picture, the Final ART_BOTTOM rule), Owned "xN", the usable amounts **centred on the Box
    (x 304 Box px; 24 px apart)**, no CONTENTS (`Pages.Contents = false`), X.
  - Use (consumable): Desc where CONTENTS was, then the USE amounts 64 px after it (Final's rule, the same chain).
  - Skin: Title = skin name, Rarity line ("Legendary · Ink Burst Rifle"), ArtView = the ViewportFrame, InspectBtn
    "INSPECT" + EquipBtn "EQUIP" (159 each, 64 apart, centred); worn → EquipBtn reads "EQUIPPED", #2E2E2E, no press.
  - Title: as Skin with "PREVIEW" (client only: the ArtView swaps to `TitleRender` Surface "Overhead" at 1.3× for 3 s, the
    button holds its selected look; a press again restarts) and EQUIP / EQUIPPED (`state.EquippedTitle`).
  - EQUIP press: M19 (M3 + green splat at its left end, the label rolls to EQUIPPED 0.18 Cubic Out, darkens to #2E2E2E
    0.18 Quad Out +0.12) **optimistically**, then `actions.Equip(kind, id)`; `Feedback("EquipRefused", key, text)` rolls
    it back + Deny + the Notice line. The cards' subtitles follow (the newly worn one "Equipped" #49F365; the one it
    replaced back to its gun name / "Title").
  - Its ink lands in the card's rarity colours (I1: face then plate from `InventoryModel.FinalColors`).
- **Opening:** amounts → `actions.Open(id, n)` exactly as Final (M9 hold / spinner, the crate frame, Done → M10 back on the
  pop-up); new skins are already in place when it comes back; if a page was added, M20 at +0.40.
- **Re-flow (M11 / M12 across pages, D19):** a stack that runs out leaves; everything after it moves back one slot (0.22
  Cubic Out, 30 ms apart); the next page's first card slides in from the band's right edge into the last slot; an empty
  last page closes (if you were on it you move to the new last page). A new card slides in at its place; later cards move
  one slot; M20 if a page opens.
- The coin "+" → `actions.Shop("Coins")`, the gem "+" and the Empty SHOP → `actions.Shop("Gems")` (D22; the Shop v2 lead, 22:50Z: each "+" goes to its own pack row), with the M3 press; the empty state = Empty frame.
- Gamepad: `InventoryPad` with the paging options of §4.5 (the ring starts on page 1's first card; A on a card = its
  pop-up with the ring on x1 / EQUIP; X = INSPECT / PREVIEW; B closes the pop-up first).
- Transparency: as Final (UiScreens' Transitions own transparency during screen fades; write a part's transparency only
  when your value for it changes; never clone mid-fade). Runtime instances carry the attribute `InventoryRuntime`.

### 4.2 Data: Flow, State, InventoryController (inv2-data)

- `Flow.readView(view)` also returns (none of these needs a schema change; all are in the profile view today):
  `Skins = { [SkinId] = { SkinId, ItemId (the gun), AcquiredAt: number?, Serial: number? } }` (from `Inventory.Items`
  copies with a SkinId), `SkinByGun = { [ItemId] = SkinId }`, `Titles = { [TitleId] = true }` (OwnedCosmetics entries
  whose ItemCatalog / TitleConfig entry is a title; Developer only when owned), `EquippedTitle: string?`, `Seen = { [key]
  = true }` (the view's Seen keys). Missing fields → empty tables (never error).
- `Flow.buildState` copies them into State (fields of the same names). `Flow.merge` (DevBridge FakeData) also takes
  `Skins` (a list of SkinIds or the map), `SkinByGun`, `Titles`, `EquippedTitle`, `Seen`, so the lead can test a full
  80-thing profile in Studio without touching the save.
- **InventoryController** (`IC`): `ACTIONS` gains
  - `Equip("Skin", skinId)` → `RequestWearSkin { ItemId = <the skin's gun>, SkinId }` (live); `Equip("Title", id)` →
    `RequestEquipTitle { TitleId = id }` (§4.6). Answers (Notify `WearSkinResult` / `EquipTitleResult`) →
    `binder:Feedback("Equipped" | "EquipRefused", key, text?)` with key = the card key (§4.3).
  - `Inspect("Skin", skinId)` → `LobbyController:OpenShowroom({ ItemId, SkinId, Name })` (lazy require, pcall; find out
    where the showroom returns to and make Done / Back bring the Inventory back with the pop-up on that skin if
    `OpenShowroom` supports a return target; if it needs a LobbyController change, write the exact hunk in your report and
    the lead applies it).
  - `Shop("Coins")` → `ShopController:OpenAtPacks("Coins")` (the COIN PACKS row, Shop v2), `Shop("Gems")` / anything else →
    `ShopController:OpenAtPacks()` (GEM PACKS); lazy pcall at press time, never at bind; it returns false when the live Shop
    isn't the Final / Page design → "Soon!".
  - `MarkNew(keys)` → `RequestMarkSeen` (check what key prefixes the server keeps; `Skin:<SkinId>` is the Weapons screen's;
    add `Title:<Id>` support on the server if it drops them, with a spec).
  - `InventoryController:Inspect()` gains the new fields.
  The binder must never send RequestUseItem for a skin or title (guard it in the controller too).

### 4.3 `IC.InventoryModel`, the "Pages" section (inv2-data; appended at the end, marked, nothing above changes)

- `InventoryModel.PagesRarity = { StreetPaint = "Common", NeonArcade = "Uncommon", CosmicVault = "Epic", KoiCrate =
  "Legendary", <every consumable> = "Rare" }` (D4); skins use their catalog Rarity; titles their TitleConfig rarity with
  **Mythic and Developer → "Legendary"** cards (`RarityText` keeps "Mythic" / "Developer").
- `InventoryModel.pagesCards(state) -> { PageCard }` in **D3 order**: crates (NEW first, then by Value 6,000 / 5,000 /
  3,000 / 1,500, then SortOrder), consumables (Order; a card stays while its boost runs, as today), then **skins and titles
  newest first** (skins by AcquiredAt desc; titles have no time → after the skins, best rarity first, then TitleConfig
  order; say in your report if titles do carry a time). `PageCard = { Key: string ("Crate:<id>" | "Use:<id>" |
  "Skin:<SkinId>" | "Title:<id>"), Kind: "Crate" | "Use" | "Skin" | "Title", Id: string, Count: number (skins / titles 1),
  Rarity: "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary", RarityText: string, Name: string, Subtitle: string
  ("Weapon Skin Crate", the consumable lines, "<Gun name> skin", "Title"; "Equipped" when worn), Equipped: boolean, New:
  boolean (skins / titles whose SeenKey is not in state.Seen; crates / consumables: state.New), SeenKey: string?
  ("Skin:<SkinId>", "Title:<id>"), Icon: string? (crates / consumables), ItemId: string? (a skin's gun), GunName: string?,
  SkinId: string? }`.
- `InventoryModel.pagesSplit(cards, perPage) -> { { PageCard } }`, `InventoryModel.pagesRarityLine(card) -> string`
  ("Legendary · Ink Burst Rifle", titles "Mythic · Title"), `InventoryModel.RarityColors` = the five face / plate pairs of
  `FinalColors` keyed by rarity (Common Grey, Uncommon Green, Rare Blue, Epic Purple, Legendary Orange).
- Unknown ids are skipped, never errors. Spec: `InventoryModelPages.spec` (order, rarity map, keys, splits of 0 / 1 / 15 /
  16 / 80 / 81 cards, the subtitles, equipped flags).

### 4.4 `IC.InventoryLayout`, the pages functions (lead; pure, additive)

`InventoryLayout.pages(mode: string, viewport: Vector2?) -> PagesGeo` = the preview's `BOARD` (PC / Wide / Console) and
`touchGeom` (Phone / Tablet): `{ Mode, Board: boolean, Canvas: Vector2, K: number (card scale), Cols, Rows, PerPage,
Pitch, Fade = { L0, L1, R1, R0 } (card-centre x, canvas px), Slot = function(j) -> (x, y) (card top-left, canvas px),
CardSize: Vector2, Pager = { X, Y, K }, Popup = { X, Y, K }, Back = box, Coins / Gems = boxes, Empty = { X, Y, W, S },
TextSize = { Name, Sub, Count }, NameLines: 1 | 2, Subtitles: boolean, Console: boolean (×0.92 safe area) }`; plus
`InventoryLayout.pagesPopupRow(kind: "Crate" | "Use" | "Skin" | "Title", amounts) -> { [buttonName] = box }` (the preview's
`rowLayout` / `rowLayout2`, Box px). `InventoryLayout.mode` is unchanged. The lead pushes this first (with a spec) and
messages inv2-binder; until then read the numbers in the preview (`BOARD`, `touchGeom`, `rowLayout`).

### 4.5 `IC.InventoryPad`, paging (lead; additive)

`pad:Grid(cards, perRow, { OnEdge = function(dir: number, row: number) end })`: with OnEdge, ▶ from a row's last column
and ◀ from its first call OnEdge(±1, row) (the binder turns the page and focuses the same row's first / last column on the
new page after the slide; the ring rides it, 0.30 s) instead of wrapping rows; ▲ from the top row → the gem "+", ▼ from
the bottom row → BACK (as today). `pad:Popup(buttons, { X = <InspectBtn> })` binds X to that button (today X = CONTENTS).
Without the new options the pad behaves exactly as today (the Final look).

### 4.6 RequestEquipTitle (inv2-data; server)

- Client → server **`RequestEquipTitle { TitleId: string }`** (`""` = take it off). Remotes: `c2s("EquipTitleRequest",
  "TitleService", 4, 1, "...")`; RequestSchemas validator (string ≤ the longest title id; "" allowed); Types.Net entry;
  TitleService registers `Net.Server.SetValidator` + `Net.Server.On` in Start, calls `TitleService:Equip(player, id)`
  (must own it; Developer only for developers) and answers Notify **`EquipTitleResult { TitleId, Ok, Reason? }`**, then the
  usual PlayerDataSync (EquippedTitle changes the overhead titles as the admin command does).
- Specs: a new `Tests.Titles.EquipTitleRemote.spec` (owned → ok; not owned → NotOwned; Developer for a normal player →
  refused; "" → off; malformed → refused); the client-remote counts / templates in `UIKit.Contracts.spec`,
  `Core.Contracts.spec` and `QA.Integration.RemoteFuzz.spec` (TEMPLATES `RequestEquipTitle = { Fields = { field("TitleId",
  "string", "QaNoSuchTitle") } }`) — those three files are being edited by "Shop v2 build: store systems" too (it adds
  RequestGiftCheck): re-read right before, exact-string hunks only, message it after.

## 5. `IC.InventoryMotion.Pages` (the lead writes it first; read-only for everyone else)

PLAN §5 as data, the existing `Spec { Time, Style, Dir, Delay?, Stagger?, From?, To?, Peak? }` + `info / tween / ease /
at / bump`: `InventoryMotion.Pages.T.<Moment>.<Part>` for M1 (open: the shown page's cards, count stamps, coins / gems /
BACK / pager), M2 (+ `SelectPop`), M5–M6, M8–M13, M15–M22, plus `Pages.Turn = { Time = 0.30, Style = "Cubic", Dir =
"Out", Wrap = true }`, `Pages.Wheel = { Gap = 0.18 }`, `Pages.Swipe = { Threshold = 0.18, Flick = 600, Time = 0.26, Back =
0.22 }`, `Pages.ArrowLight = { Up = 0.08, Down = 0.16, Hold = 0.22 }`, `Pages.PagerAlpha = 0.35`, switches `Pages.Enabled`,
`Wrap`, `PagerArrows`, `NewShine`, `CountOnAll = true`, `SelectPop = true`, `Contents = false`, `InkFx`, `Textures`, and
`Pages.robloxBackOut(x)`. Local copy: `lead/InventoryMotion.lua`; until it is in Studio read the numbers there (or in
PLAN §5).

## 6. Swap and rollback (lead)

- Swap: move `Drafts.InventoryScreen_Pages.Pages` into `UI.InventoryScreen`; set `Look = "Pages"`. The dispatcher's
  `designOf` returns `"Pages"` when `Look == "Pages"` and a `Pages` frame exists (checked first), so
  `InventoryScreenPages` binds; `"Final"` as today.
- Rollback: `Look = "Final"` → the 11-05 look binds again; the `Pages` frame stays, hidden. No code change.

## 7. Done means

- `Drafts.InventoryScreen_PagesImport` passes the importer's 11-size checks (0 overlaps, 0.00 px, anchors 0);
  `Drafts.InventoryScreen_Pages` holds the §3 tree with every picture loaded.
- Every module is pushed and verified by checksum in Studio, its filtered specs passing; the old Inventory specs still
  pass (Final look untouched).
- `InventoryPages.spec` covers on real cards: pages per device (15 / 10 / 5), wrap, the wheel gate, swipe threshold /
  flick / spring-back, CycleTab, arrows hidden on one page and popping in at two, the count roll, the strip fade (no card
  visible outside the band), every pop-up kind (crate amounts centred with no CONTENTS, boost Desc + USE chain, skin
  INSPECT / EQUIP / EQUIPPED, title PREVIEW / EQUIP), EQUIP refusal rollback, the return after Done (PlayEntrance +
  PunchCount), a stack running out on a page boundary, a new card arriving that opens page 2, the empty state, tap-outside,
  B / Backspace through IsCardOpen / CloseCard / HandleBack, and no dead buttons.
- Lead: dispatcher + swap; filtered suites (Inventory, Crates, Lobby, UIKit, QA RemoteFuzz, Titles, Data); a live
  playtest (PC, gamepad, touch emulation): open, hover pop, pages by every input, each pop-up, open ×1 / ×5 and back, EQUIP
  a skin and a title, BACK; CHANGES.md; the plan's status line.

## 8. Ports

lead 9391 · inv2-import 9392 · inv2-binder 9393 · inv2-data 9394 (9383 / 9384 are the plan's video / still servers).

## 9. Changes to this contract

- 2026-11-11 22:2xZ: first version.
- 2026-11-11 22:5xZ: `actions.Shop(where)` takes "Coins" | "Gems" (the Shop v2 lead: `ShopController:OpenAtPacks("Coins")` points
  at the new COIN PACKS row, no argument = GEM PACKS). The client-remote count in UIKit.Contracts.spec becomes 19 with both
  RequestGiftCheck (Shop v2) and RequestEquipTitle: whoever edits second sets it.
- 2026-11-11 23:0xZ: §1 "Other builds": the Update List lead's edits (screen count 26 → 27 in UIKit.Contracts.spec, UiScreens,
  ScreenPolicy, OpenWipe); UIKit.Contracts.spec now has hunks from both other builds; the Update List may auto-open on join.
- 2026-11-11 23:5xZ: Studio closed at 23:45Z (Team Create disconnect under memory pressure) and was restarted: new studio_id
  8d7e5f7d-…. At 23:55Z it is paged out (swap 11.5 of 12.3 GB) and its MCP link is down: no Studio writes until
  `list_roblox_studios` lists it again; then verify your pushes survived (checksums) before building on them.
- 2026-11-12 00:3xZ: the template is built (inv2-import, "template ready" 00:22Z: `Drafts.InventoryScreen_Pages`, 198 nodes;
  `Drafts.InventoryScreen_PagesImport` passes the 11-size checks). §3 follows the Figma where inv2-import measured it: the
  card's selected picture is now **`SelectedArt`** ("Selected" collides with GuiObject.Selected: `card.Selected` is the
  boolean); Count is an 80 × 80 Frame with its Clip at (0, 24) and a 62.76 × 61.53 splat; the pager click splats are
  94.15 × 92.29, 4 px above centre, PrevBtn +14 / NextBtn −14; text boxes are their text size tall; ArtView carries
  SkinBox / TitleBox attributes; Open1–3 sit on the Figma's centred row. Records: `import/README.md`, `import/CHANGES.md`.
- 2026-11-12 01:0xZ: the user resumed the Shop v2 build ("resume the shop", via its lead). Our `.studio_lock` and
  `reference/shop_v2/build/.studio_lock` are now one queue: check theirs is free before taking ours (§1). Tell the lead
  before anything long; the lead tells the Shop v2 lead before our playtest or a full suite.
- 2026-11-12 01:3xZ: the user quit and reopened Studio (it held 7.8 GB); new studio_id 0303b932-…; every push survived
  (lead check). Another build ("Third-person shooter polish") takes `.playtest_lock` for ~10–15 min: no Studio work until the
  lead says it ended.
