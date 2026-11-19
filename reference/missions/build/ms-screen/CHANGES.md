# ms-screen — "Missions build: screen binder + motion" (2026-11-04)

Contract: `reference/missions/build/CONTRACT.md` (§0, §1, §2, §3, §5 binding). Plan: `reference/missions/PLAN.md` §3–§8.
Reference engine: `reference/missions/preview/missions.js` + `demos.js`.

Checksums are `(h * 31 + byte) % 2^32` over the exact Source (`python3 ~/.claude/skills/roblox-ui-go-live/scripts/checksum.py`).
HTTP from Studio to 127.0.0.1 is blocked (probed 17:2x EST: "not in the Assistant HTTP allowlist"), so every push is
`multi_edit` (new / own scripts) or `execute_luau` + `ScriptEditorService:UpdateSourceAsync` with a long-string source,
then a checksum read-back.

## Pushes

| Time (EST) | Script | Bytes / checksum | What |
|---|---|---|---|
| 17:2x | `Client.Controllers.PassController.Missions` (NEW) | 547 / 2444348152 | stub parent (`Missions.Stub = true`) so MissionsMotion and MissionsInk have a home; replaced by the binder below |
| 17:2x | `Client.Controllers.PassController.Missions.MissionsMotion` (NEW) | 22549 / 1506176443 | PLAN §5 as data (M1–M11, I-timings, E-timings), `Switches` + `Colors` exactly as CONTRACT §5, pure pose helpers (`press`, `pop`, `shake`, `complete` = M11 / PopClaim, `claim` = M6, `flyPoint` = E6, `openEnd`, `closeLength`); FreshRequire OK. Sent to ms-ink. |

## Live code seen before editing (for the exact-string edits)

| Script | Bytes / checksum | When |
|---|---|---|
| PassController | 34932 / 4259114182 | 17:1x, before any edit |
| PassController.SoonMinimal | 12322 / 3898701489 | 17:1x |
| LobbyController | 123430 / 1167237476 | 17:1x (the Shop lead's StoreResult early return since the contract's 123171 / 2439410728) |
| LobbyController.InputRouting | 4197 / 1094005340 | 17:1x |

## Notes while building (17:5x)

- LobbyController moved again under us: **125529 / 2782974317** at 17:52 (another session's edit after the lead's 123430 /
  1167237476). Exact local copy: `before/LobbyController.lua` (pulled by script_read → tool-results file, prefixes stripped,
  checksum matched). `before/PassController.lua` 34932 / 4259114182 and `before/InputRouting.lua` 4197 / 1094005340 pulled
  the same way (a padded non-Archivable temp ModuleScript in ServerStorage, deleted right after).
- Decisions inside my scope (PLAN gaps, recorded so the lead can veto):
  - The ring = (Tier + Xp / TierXp) / Tiers, so every claim moves it (D7 track fed by claims); the pill stays Tier/Tiers.
  - REWARDS tier counts read in XP ("200/200", "140/200", "0/200") instead of the stand-in's "1/1".
  - The claimable tag hides at 0 claimable; tapping / clicking it opens REWARDS (it gets the plan's 44 pt touch area).
  - DAILY press: its splat lands again and, from REWARDS, it opens CHALLENGES.
  - Switch values not built (they need art or ink the contract doesn't have): ClaimReveal "Dark" (falls back to PopUp),
    ClickBurst true (ignored). SelectSplat "Hover", ClaimSplat "Rest", ClickSplatSide "Center", Textures, CornerSplats,
    InkFx are built.

## Ready to push (built locally while Studio was on hold, 18:2x–18:5x)

| Local file | Bytes / checksum | Goes to |
|---|---|---|
| `code/Missions.lua` | 150319 / 1142786232 | `PassController.Missions` Source (replaces the stub 547 / 2444348152; children stay) — five pieces 1–790 / 791–1600 / 1601–2472 / 2473–3460 / 3461–end, each checksummed, joined, `loadstring`-checked, then UpdateSourceAsync |
| `after/PassController.lua` | 46822 / 449647735 | 19 exact-string edits (`after/PassController.edits.json`) on 34932 / 4259114182 |
| `after/LobbyController.lua` | 129448 / 19023051 | 5 exact-string edits on **125529 / 2782974317**: `soonRoute` Pass branch + the minimal branch's visibility, `WirePassBadge()` call after `WireShopBadge()`, the Back hook (`PassCall("HandleBack")`), the TabPrev / TabNext Pass branch (`PassCall("CycleTab")`), `LobbyController.PassCall` + `LobbyController.WirePassBadge` before `return LobbyController` (module fields: no new top-level locals) |
| `after/InputRouting.lua` | 4416 / 1160459010 | 2 edits: TabPrev / TabNext allowed on "Pass" + the header line |
| `code/MissionsFake.lua` | see checksum run | `Tests.Lobby.MissionsFake` (helper, not a spec) |
| `code/MissionsScreen.spec.lua` | see checksum run | `Tests.Lobby.MissionsScreen.spec` |
| `code/MissionsRouting.spec.lua` | see checksum run | `Tests.Lobby.MissionsRouting.spec` |

`tools/edits.py` re-applies every exact-string edit to `before/` and refuses any anchor that isn't unique (all 26 unique).

Local review fixes before any push: three statements that started with `(` right after an expression line (Luau would read
them as a call) rewritten with locals; RESET / tab / button faders no longer overlap the SURE?, tab-art and glow writers;
the "+" fade only (they ride their counter's slide); the close keeps its closed pose until Hidden (no flash if Back is late).

## 18:5x: ms-systems' MissionsController notes + the lead's three spec checks (Studio still on hold)

- MissionsController is pushed (14594 / 839180535, ms-systems). Folded in locally: the track's own "Crate" kind (the gold
  word reads CRATE / TITLE / BOOST / ITEM), and PassController's coins / gems now prefer `MissionsController:GetBalances()`
  (PlayerDataSync Currency / Gems), else the lobby's data. New sums: binder **150540 / 4124028483**, PassController after
  **47267 / 3912319894** (19 edits).
- The lead approved the Back hook (`PassCall("HandleBack")`, M9 on B / Backspace) and the TabPrev / TabNext Pass branch.
- The lead's checks, read from the newest local copies (to re-verify against Studio by checksum after "Studio go"):
  1. `Tests.Lobby.PassScreen.spec` — its `template()` takes the live PassScreen only while Version = "QuestsPass", else
     `Drafts.PassScreen_V2`. Plan: exact-string edit so the fallback is `Drafts.PassScreen_QuestsPass` (the swap's parked
     rollback), `PassScreen_V2` kept as the last resort. Its rig drops the Minimal frame, so PassController binds the
     quests panel as before (no Missions frame there): my PassController edits don't change that path.
  2. `Tests.Lobby.SoonMinimal.spec` builds its own gui (legacy Screen + Minimal), so PassController binds SoonMinimal only
     (Design "SoonMinimal") as before. `PassController.SoonMinimal` already nil-guards the legacy Screen (`if legacy and
     legacy:IsA(...)`, `LegacyHidden = legacy == nil or ...`), so the new template (no Screen) needs no change there; the
     template shape itself (Missions + Minimal, Topic "Shop") is covered by `Tests.Lobby.MissionsRouting.spec`.
  3. `Tests.UIKit.OpenWipe.spec` checks only `ScreenPolicy.rule("PassScreen").OpenWipe == true` (unchanged). The wipe
     itself depends on `UiScreens.showsMinimal`, which the soonRoute edit makes false for PASS (Minimal hidden first).
  All three get a filtered run after the push.

## 22:1x–23:0x: "Studio go" (studio 5ba61b59-c4fe-4c66-8797-77c63de7e1a1, after the restart)

Every live sum was re-checked first and matched (PassController 34932 / 4259114182, stub 547 / 2444348152, MissionsMotion,
MissionsLayout, MissionsInk 72797 / 563322063, LobbyController 125529 / 2782974317, InputRouting 4197 / 1094005340,
MissionsController 14594 / 839180535). Each script was checked again right before its own write.

| Script | Before | After (= local file) | How |
|---|---|---|---|
| `Client.Controllers.PassController.Missions` | 547 / 2444348152 (stub) | **150540 / 4124028483** | 5 pieces to `_G` (each checksummed), joined, `loadstring` OK, UpdateSourceAsync; FreshRequire OK (Design "Missions"); children MissionsMotion / MissionsLayout / MissionsInk kept |
| `LobbyController.InputRouting` | 4197 / 1094005340 | **4416 / 1160459010** | multi_edit, 2 edits (`after/InputRouting.edits.json`) |
| `Client.Controllers.LobbyController` | 125529 / 2782974317 | **129448 / 19023051** | multi_edit, 5 edits; compiles; FreshRequire OK (PassCall, WirePassBadge, soonRoute). Sum sent to "Detailed Shop Plan with videos" |
| `Client.Controllers.PassController` | 34932 / 4259114182 | **47267 / 3912319894** | multi_edit, 19 edits; compiles; FreshRequire OK (CycleTab, HandleBack) |
| `ServerStorage.Tests.Lobby.MissionsFake` (NEW, helper) | — | **12527 / 3987561062** | multi_edit create; then 1 fix (lines 29-31 started with `(` after an expression: Luau "ambiguous syntax"; now a local) |
| `ServerStorage.Tests.Lobby.MissionsScreen.spec` (NEW) | — | **24414 / 3009847785** | created as MissionsScreenSpec, renamed; then 2 spec fixes (below) |
| `ServerStorage.Tests.Lobby.MissionsRouting.spec` (NEW) | — | **9585 / 2012527624** | created as MissionsRoutingSpec, renamed |
| `ServerStorage.Tests.Lobby.PassScreen.spec` (the lead's task 1) | 21102 / 2617563331 | **21397 / 1917801364** | renamed for the edit and back; `template()` falls back to `Drafts.PassScreen_QuestsPass`, then `PassScreen_V2` (+ the skip text); `after/PassScreen.spec.edits.json` |

The fake's track tier 19 is now the "Crate" kind (as MissionsController sends it).

### Filtered spec runs (one at a time; the template was ms-import's `Drafts.PassScreen_Missions`, 214 descendants)

| Filter | Result |
|---|---|
| `Lobby/MissionsScreen` | first run: compile error in MissionsFake (fixed); second: 21 / 2 (both spec mistakes: the ring was sampled after a later step had moved the clock past it; SURE? was sampled inside its 0.12 s fade-out); **final 23 passed / 0 failed** |
| `Lobby/MissionsRouting` | **9 / 0** |
| `Lobby/PassScreen` | **22 / 0** (live PassScreen is still QuestsPass, so the new fallback isn't used yet) |
| `Lobby/SoonMinimal` | **9 / 0** |
| `UIKit/OpenWipe` | **9 / 0** |

The lead's task 2 directly on the template (Missions + copied Minimal, no legacy `Screen`): PassController binds both;
Topic "Shop" -> Active Soon, SoonMinimal shown (Topic Shop, LegacyHidden true), Minimal visible, Missions hidden;
Topic "Pass" -> Active Missions, Minimal hidden, Missions opening, Missing 0. SoonMinimal needed no change.

### Previews

`tools/preview_open.lua` bound the binder on a non-Archivable clone of the template in StarterGui (viewport 1249 x 640,
phase open, Missing 0, warnings 0, ink loaded), but **screen_capture failed** ("Target is not reachable
(DMN_RSRVD_FOCUSED)"): the Mac's screen is locked (`CGSSessionScreenIsLocked` true), so Studio isn't drawing. Instead, a
geometry pass per layout (key parts' boxes relative to the board): PC, Wide (2520 x 1080: the left column and coins /
gems pinned past the board, D11), Console (fit 0.92, LB / RB / X / B glyphs on; the Reward Panel reaches past the inset
board to the screen edges, D21), Phone (canvas 1097 x 507, both lists scroll), Tablet (canvas 800 tall): nothing
missing, nothing zero-sized, nothing misplaced. Preview closed (no clone left in StarterGui); `_G` pieces cleared.
**Owed:** the pictures, once Studio draws: `tools/preview_open.lua` -> `tools/preview_device.lua` (PC / Wide / Console /
Phone / Tablet) + screen_capture each -> `tools/preview_close.lua`; compare with `reference/missions/page/stills/rest_*.jpg`.

## 23:1x–23:4x: fitted to ms-import's template notes (`reference/missions/build/ms-import/README.md` §3)

ms-import's message + README showed four things the code-built fake had hidden. Binder (live = local `code/Missions.lua`):
150540 / 4124028483 -> 156418 / 4259800592 (12 exact-string edits) -> **156780 / 3567615776** (2 more, below). The pushed
150540 version is kept as `before/Missions_150540.lua`.

1. **Board Fit:** the template's Board is 1920 x 1080 OFFSET px under UIScale "Fit" (Scale 1 = full size: it would
   overflow any smaller screen). New `_fitBase()`: offset board -> Board.Size = the layout's canvas (offset), Fit =
   Safe x min(screenW / canvasW, screenH / canvasH) from the drawn screen; a Scale board (the fake) keeps Fit = Safe.
   `drawn()` (PlayerGui / StarterGui / CoreGui) guards it: a spec's unparented clone reads a default 800 x 600, so off
   screen it uses the size the layout used (first try failed the TV spec with Fit 0.383 for that reason). The claimable
   tag's 44 pt touch constraint is divided by Fit.
2. **Tabs:** the import authors the closed tab's ArtOn / Texture / Glow at 1 and its ArtOff at 0, so the faders (which
   skip parts at >= 0.999) could never show REWARDS open. At bind both tabs get each look's visible value; the tab glow
   is drawn with its look (open 0.61, hover 0.21; the closed tab none); the closed label's 3 px lower spot (REWARDS)
   rises as a tab opens (board layout).
3. **Section tags:** the one `SectionTag` is the SPECIAL look. DAILY = Art hidden, ArtDaily shown, Glow 0.61, white
   label at the template Box height / 38 (keeps Figma's 23.1 px).
4. **Ring gradients:** left alone when they already carry the cut (the import's do); a plain gradient still gets it.

Spec `MissionsScreen.spec` gains a tab-look check (REWARDS' ArtOn < 0.5 and CHALLENGES' > 0.95 after the switch):
**24936 / 2909800296**. Runs on the template: `Lobby/MissionsScreen` **23 / 0**, `Lobby/MissionsRouting` **9 / 0**.
Preview (closed again): tags and tabs as above (DAILY ArtDaily + 0.61 glow + white; SPECIAL Art + #ffc24a; the tab
looks swap exactly), Fit 0.593 PC / 0.545 TV / 1.138 phone / 0.800 tablet in the 1249 x 640 viewport, ring 0.984 (arcs
180 / 354.3), Missing 0. The two warnings are the binder's own board <-> touch relayout notes. The screen is still
locked: no pictures, and AbsoluteSize stays stale without rendered frames, so the board's on-screen size per device is
unverified beyond the Fit values.

Others' changes seen meanwhile (no action here): MissionsInk v2 **72952 / 1875038709** (ms-ink, API unchanged; specs above
ran with it); LobbyController **129590 / 3203544509** (the Shop lead's `shopFinal()` BindError check on top of my 129448;
any further LobbyController edit of mine must start from it and its sum goes to the Shop lead).

## 23:5x: the lead's screen-lock note (locked since ~23:05 EST; TweenService frozen, nothing draws)

- **Owed: re-run unlocked:** the five layout pictures (`tools/preview_open.lua` -> `tools/preview_device.lua` x PC / Wide /
  Console / Phone / Tablet + screen_capture -> `tools/preview_close.lua`, vs `reference/missions/page/stills/rest_*.jpg`)
  and the board's on-screen size per device (AbsoluteSize stays stale while no frame renders).
- No code here was changed over a tween- or capture-only failure. The binder, MissionsInk and the Missions specs run
  on the binder's own Step clock (no TweenService). Every fix answered a failure that doesn't depend on the lock:
  a compile error, two spec timing mistakes, the 800 x 600 unparented-clone size, and ms-import's template notes.

## 2026-11-05 07:0x: the lead's touch-layout bugs (edit-mode pictures `../lead/captures/edit_{phone,tablet}_BUG.jpg`)

Prepared LOCALLY while the lead holds `.playtest_lock` (studio 5bfbe2fc-ef4a-48c4-88ec-3846648332f5); no Studio call.
Push only after the lead's "Studio go". Before copies: `before/Missions_156780.lua`, `before/MissionsScreen.spec_24936.lua`;
diffs: `after/Missions_156780_to_160208.diff`, `after/MissionsScreen.spec_24936_to_30191.diff` (BUG 4 included).

| Script | Live now (expect) | New |
|---|---|---|
| `Client.Controllers.PassController.Missions` | 156780 / 3567615776 | **160208 / 993737534** (with BUG 4; 159074 / 61441305 before it) |
| `ServerStorage.Tests.Lobby.MissionsScreen.spec` | 24936 / 2909800296 | **30191 / 727671253** (with BUG 4; 28600 / 1643378337 before it) |

Binder edits (`code/Missions.lua`):
1. **BUG 1, giant counters after board <-> touch.** `_relayout`, after `_measureParts()` (next to `timer.Base = nil`):
   refresh every counter's `IconSize` / `AmountSize` from the sizes the layout just wrote. E7's bump wrote the bind-time
   (board) sizes into the touch layout's full-canvas Coins / Gems every frame (Coins.Icon {0.2275,0},{1,0} = 194 x 639 px).
2. **BUG 2, squeezed chip icons on touch.** `_layoutCard`, touch only: each chip is laid out in card px as the plan's
   (missions.js): a square icon of `iz = 23 * chipFs / 20`, the amount `iz + 4` px from the chip's left, one line of
   `chipFs * 1.155 * 1.155` (touch sizes are Figma-style, PLAN §3), centred on the icon; the chip frame spans icon to
   amount, and `posFor` moves it as before (right-aligned, left of CLAIM, M11 slide). The board keeps the import's spots.
3. **MINOR 3, RESET's pill hid its T.** `_layoutTouch`'s `tab()`: the DAILY / RESET labels (and SURE?) are one-line boxes
   of the plan's size (`lab[5] * 1.155 * 1.155`), vertically centred in the tab, same x / width (centred text). They had
   the whole tab height, so TextScaled filled the box width: RESET ~20 % too big over its pill, DAILY ~39 %. The timer
   text gets the same rule (`time[5] * 1.334`: 24.3 not 28.6 on tablet) and, as a centred label, is centred where the
   plan's left-aligned sample "19H 14M" sits (right after the clock).

Spec additions (`MissionsScreen.spec`, "layouts and the pad"): board -> tablet counters (icon box = the layout's, a
count-up bumps <= x1.2 and lands back); touch chips on tablet + phone (icon aspect 1 +- 0.02, icon = iz, amount 4 px right,
centred on the icon; > 10 chips; board again: square icons); DAILY / RESET / SURE? label = one line of the plan's size,
centred in the plan's box, word narrower than the box (height-limited).

`tools/preview_open.lua`: clones `UI.Drafts.PassScreen_Missions`, else the live `UI.PassScreen` (Version "Missions").

No local Luau compiler here (no luau / luau-analyze installed): block / bracket balance checked by script; Studio's
`loadstring` compile check runs before the push as usual. **Owed after "Studio go":** push both (checksum-check first),
`Lobby/MissionsScreen` filtered run, retake Phone / Tablet / PC pictures vs `../../page/stills/rest_*.jpg`.

### 07:3x: BUG 4 (the lead's live playtest): SURE?'s red bar never showed

`ResetBtn.Sure.Art` read at ImageTransparency >= 0.999 when the binder bound, and the faders skip such parts, so armed
SURE? drew its label on the black panel (`../lead/captures/play_pc_sure_BUG_noart.jpg` vs `../../page/stills/picks_sure.jpg`).
ms-import's `template.lua` authors it at 0 (no ImageTransparency on line 181), and RESET's own bar showed at rest in the
same playtest, so the 1 came from the instance as it was at bind; one way the binder itself could leave it there:
`_restAll` (Destroy, screen off) never put back the SURE? subtree or RESET's art / label, so a Destroy left the rest pose
(1) on the gui for a later bind to read as authored. Both covered:
4. `_findParts`: every picture / word under `ResetBtn.Sure` found at >= 0.999 gets its visible value (0) before the
   faders read it (its frame stays hidden; Step shows it while armed).
5. `_restAll`: `_sure.F` / `_sure.Art` / `_sure.Label` back to authored (alpha 1, forced) and the Sure frame's authored
   Visible (false), so Destroy leaves the template as it found it.
Spec: M5's first test checks armed SURE? (frame visible, `Sure.Art` ImageTransparency < 0.5, its label < 0.5); a new test
builds the world with `Sure`'s pictures at 1 (`world(prep)`), checks rest 1 -> armed < 0.5, and that Destroy leaves 0 with
the frame hidden. If the red bar still doesn't show live after this, the next suspect is the picture itself (R17
103626554416573 never shown anywhere else: template_check counted 119 of 122 nodes, likely without the hidden Sure).

### 2026-11-05: the lead's "Studio go" (studio 5bfbe2fc-ef4a-48c4-88ec-3846648332f5, Edit, under the lead's .playtest_lock)

Pushed with ONE self-checking call each (`tools/make_push.py` builds it from `before/` + `code/`). Each call checks the
live sum, then applies the exact-string edits (each found once), checks the result is the local file, compiles it with
`loadstring`, writes it with `ScriptEditorService:UpdateSourceAsync` and reads it back. If any step fails, nothing is
written.

| Script | Before (checked live) | After (read back) |
|---|---|---|
| `StarterPlayerScripts.Client.Controllers.PassController.Missions` | 156780 / 3567615776 | **160208 / 993737534** (8 edits) |
| `ServerStorage.Tests.Lobby["MissionsScreen.spec"]` | 24936 / 2909800296 | **30191 / 727671253** (5 edits) |

FreshRequire: the binder loads (`bind` function, 2 tabs); the spec loads. Filters, one at a time:
`Lobby/MissionsScreen` **27 / 0 / 0** (9.0 s; was 23: +4 new tests), `Lobby/MissionsRouting` **9 / 0 / 0** (3.7 s),
`Lobby/MissionsInk` **24 / 0 / 0** (3.7 s). The first run's call dropped ("Target is not reachable" while the 9 s run held
Studio). Its report was read back from `_G.msSpecResult`, which was cleared afterwards.

Not done, at the lead's call: no pictures, nothing parented into StarterGui (it holds only `UI`), no Play, no full
suite. The lead takes the Phone / Tablet / PC pictures, plus SURE? armed.
