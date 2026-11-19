# HUD redesign: template draft (M1)

Built 2026-10-11 in the WIP place, Edit mode only. Covers PLAN.md §1 and §3, step M1.

**Result:** `StarterGui.UI.Drafts.GameplayHUDScreen_Redesign` (ScreenGui, Enabled = false).
- It's a clone of the live `StarterGui.UI.GameplayHUDScreen`, with the changes below.
- It has 913 descendants: the live screen's 799, plus 114 new.
- 38 of the new instances are GuiObjects. Each carries a `Note` attribute.

**What was not touched:**
- the live screen (verified unchanged afterwards: 799 descendants, same sizes and attributes);
- CombatTextScreen;
- every script.

The only temporary instances were non-Archivable probe and preview ScreenGuis in StarterGui. Each was destroyed right away; none are left over (checked).

## Files (this folder)

| File | What |
|---|---|
| `build_draft.lua` | The builder I ran. It refuses if the draft exists. `{ Rebuild = true }` replaces only a draft that has `Redesign = true`. `{ DryRun = true }` builds the detached copy and reports. One pcall'd ChangeHistory recording. Changes are made on the detached clone, which is parented once at the end, and a failure leaves nothing behind. |
| `make_live.lua` | **NOT run** (only its read-only `{ DryRun = true }` path was exercised; it validates). It moves the live screen to `Drafts.GameplayHUDScreen_PreRedesign` and the draft to `UI.GameplayHUDScreen` (Enabled = false). It refuses if `Drafts.GameplayHUDScreen_PreRedesign` exists, if the live screen is already a redesign, if the draft isn't the builder's, if `UI` has ≠ 1 `GameplayHUDScreen`, or during a playtest. One pcall'd recording; a failure half-way puts both screens back. |
| `rollback.lua` | **NOT run** (its DryRun correctly refuses today: "nothing to roll back"). The exact reverse of `make_live.lua`, with the same guards. |
| `probe.lua` | The multi-size probe. It copies Screen + Overlays into an offset-sized host at x 6000 in a non-Archivable ScreenGui in StarterGui, then reads AbsolutePosition / AbsoluteSize / TextBounds. CombatTextScreen's PointsFeed is measured the same way. |
| `probe/` | `probe_draft.json`, `probe_live.json`, `analyse_probe.py` → `probe_tables.md` (every rect, both screens, 5 sizes). |
| `spec_check.lua` | Runs the specs' own template checks on detached copies of both screens (read only, FreshRequire). See "Spec risks". |
| `preview.lua` | The temporary Edit-mode preview used for the captures (create → capture → destroy). |
| `bridge.py` | A localhost bridge: it serves this folder, and `POST /save` writes to `probe/`. Run it with `python3 -I bridge.py 8871`. |
| `captures/` | See below. |

Running it: start `python3 -I bridge.py 8871` here, then in Studio:

```lua
loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:8871/<file>.lua"))()(options)
```

## What changed

All values are in 1920×1080 design px. Every Position and Size is Scale-only, relative to the part's parent, and every GuiObject is anchored 0.5, 0.5 (checked over all 430 GuiObjects of the draft: the live screen's 392 plus the 38 new ones).

Each changed existing part keeps its old values in `PrevPosition` / `PrevSize` strings and gets a `RedesignNote`.

The Figma provenance attributes DX/DY/DW/DH were left as they were. They were already stale on Controls.

**ScreenGui attributes:** `Redesign = true`, and `RedesignNote` = "2026-10-11 HUD redesign (reference/hud_redesign/PLAN.md): pills, label sizes, abilities x0.85, your-card ring, scrims, low-health edges".

### R1: key column

This applies to `Controls.LobbyKey`, `SettingsKey` and `InspectKey`, and to the runtime-hidden `EmoteKey` and `SlideKey`. The row frames are unchanged.

- **`Pill`** (new Frame, ZIndex 0, below Label 1, Keycap 2 and LobbyKey's Hit 3):
  - Rect: x 1690–1888, 46 px tall, centred on the row (Lobby 442–488, Settings 502–548, Inspect 562–608).
  - Fill: white with `BackgroundTransparency` 0.1, and a `UIGradient` (42,34,70) → (21,16,41) at rotation 90 (gradient transparency 0).
  - `UICorner` 0.5.
  - `UIStroke`: (10,7,18), 3 px, Outer, `BaseThickness` 3.
  - `UIShadow` (a clone of KeyBar.ModeBar's): black, Transparency 0.55, Offset (0,4), Spread (5,5), Blur 0, ZIndex −1. Attributes `BaseOffset` (0,4), `BaseSpread` 5, `BaseBlur` 0.
  - Child `Outline` (new Frame): inset 2 px (194×42), `UICorner` 0.5, `UIStroke` white, 2 px, Transparency 0.9, `BaseThickness` 2.
- **`Label`:**
  - Now 30 px tall (was 35), centred on the row, same width, right edge at 1834 (was 1828).
  - Shadow/Text strokes: `BaseThickness` and `Thickness` go 3.3 → 2.8.
- **`Keycap`:**
  - Now 36×36 (was 46), centred at (1860, row centre): 1842–1878.
  - `UIStroke` `BaseThickness` 3 → 2.348.
  - `DropShadow`: `BaseOffset` (0,3) → (0,2.348), `BaseSpread` 6 → 4.696. The properties are set to what UiScale writes at 1080p: Offset (0,2), Spread (5,5).
  - `Key` is Scale-sized, so it follows the cap.

### R2: sizes

- **`Top.GoalLabel.Goal` and `ModeLabel.Mode`:**
  - Both go 37 → 30 px, with the same centre and the same width, so both edges stay put (Goal 301–623 right-aligned; Mode 1295–1711 left-aligned).
  - Strokes: `BaseThickness` and `Thickness` go 3.6 → 3.2.
  - The GoalLabel and ModeLabel frames are unchanged.
- **`Abilities`:**
  - ×0.85: 688–1232 × 892–1066 → 728.8–1191.2 × 918.1–1066, so the bottom edge stays at 1066 and the x centre at 960.
  - Size (0.2408, 0.1369), Position (0.5, 0.91856).
  - The `UIAspectRatioConstraint` stays at 3.1264, which still matches.
  - `PrevPosition` / `PrevSize` hold the old values. The earlier `PrevPosition` ({0.5, 0}, {0.876851857, 0}) is overwritten here, but it is still on the old screen.
  - `TouchPosition` / `TouchSize` are unchanged.

### R3: your-card ring

This is on all 10 cards (`Top.Roster.LimePlayer1..5` and `MagentaPlayer1..5`), as siblings of `Well`. Both frames have `Position` = the Well's, a transparent background, `UICorner` 0.5, ZIndex 4 and Visible = false.

- **`YouRing`:**
  - Size: the Well + 9 px (0.5047 of the card; 53.6 px for a 44.6 px Well).
  - `UIStroke`: white, 3.4 px, `BaseThickness` 3.4.
- **`YouRingEdge`:**
  - Size: the Well + 14.4 px (0.5555 of the card).
  - `UIStroke`: (10,7,18), 2 px, Transparency 0.1, `BaseThickness` 2.

### R4 + R6: `Overlays`

`Overlays` is a new Frame and a direct child of the ScreenGui, placed after `Screen` in the child order. It is full screen, transparent, Active = false, ZIndex 0.

The ScreenGui's `ZIndexBehavior` is **Sibling** and `Screen` is ZIndex 1, so the whole Overlays subtree draws behind every HUD part. The capture confirms it. It has no aspect constraints.

- **`TopScrim`:**
  - Rect: (0.5, 150/1080), size (1, 300/1080).
  - Colour (8,6,20), BackgroundTransparency 0.
  - `UIGradient`: rotation 90, transparency keypoints (0, 0.70), (0.55, 0.88), (1, 1).
- **`BottomScrim`:**
  - Rect: (0.5, 970/1080), size (1, 220/1080).
  - Same colour.
  - `UIGradient`: rotation 90, transparency (0, 1), (1, 0.74).
- **`LowHealthEdge`:**
  - Full screen, transparent, ZIndex 2, **Visible = false**.
  - It has four children, `Left`, `Right`, `Top` and `Bottom`: colour (170,12,44), BackgroundTransparency 0, and a `UIGradient` with transparency (0, 0.45), (1, 1) at rotations 0, 180, 90 and 270, at the positions and sizes the brief gave.

## Decisions and deviations (please check)

1. **The text shadows' drop scales with the box.** In Goal, Mode and the key labels, the `Shadow` TextLabels keep their Scale offset, so the drop goes from 2.0 px to 1.6–1.7 px at 1080p.
   - My first build re-offset them to keep exactly 2 px. But GameplayScreen copies `ModeLabel.Mode` at runtime into the `Toast` (in the 45 px ToastSlot).
   - That version grew the Toast's bounds by 0.2–0.6 px on all 21 TouchLayout viewports.
   - With the Scale offset kept, every TouchLayout input is now identical to the live screen's or smaller.
   - Side effect that stays: the Toast inherits Mode's 3.2 px stroke (was 3.6). PLAN.md says the ToastSlot is unused.
2. **`BorderStrokePosition = Center` on the two ring strokes**, with the brief's sizes (Well + 9 and Well + 14.4).
   - This puts the white ring at 25.3–28.7 px from the photo's centre and the dark edge at 28.7–30.7 px: exactly what the approved preview (`preview/src/hud.js`) draws.
   - With the codebase's usual Outer, they'd sit 1.7 px further out and overlap each other by 0.7 px.
   - To get Outer instead, change two lines in `buildRings`.
3. **Pill look:** the fill transparency is BackgroundTransparency 0.1 with a gradient at 0, as the brief says. ModeBar itself uses a 0.05 gradient transparency over a solid background. The pills have no `Shine` image; ModeBar has one, but the brief didn't ask for it.
4. **The labels are centred on the row centre**, 0.53 px higher than the live label's centre, so the caption, cap and pill share one centre line.
5. **Abilities pivot on the frame's bottom (y 1066), as the brief says.**
   - The approved preview scaled them around y 1042, the plate bottom.
   - As built, the plates end at 1046.5 instead of 1043: 3.5 px lower than in the preview. The key caps still end at 1066.
   - The inner key-cap strokes and shadows inside Abilities were **not** scaled ×0.85. Touch keeps the old size (`TouchSize`), so scaling them would have thinned the touch caps.
6. **`LobbyKey.Hit` is unchanged** (HudScreens.spec requires Size (1,1)). It covers the row frame (1718–1886), so the leftmost 28 px of the Lobby pill (1690–1718) aren't clickable.
7. **EmoteKey and SlideKey** got pills too. They are Visible in the template and overlap the Lobby and Inspect rows there, as they already did; GameplayScreen hides them at runtime. The preview captures hide them.
8. **ChangeHistory:** `TryBeginRecording` returned nil. `IsRecordingInProgress()` was already true before any of my edits, as the gun-inspect C session also saw; the MCP plugin seems to wrap each call in a recording. The builder handles both cases. No recording was left open by my scripts.

## Verification

### Probe

The probe ran the engine layout on copies of both screens at 5 sizes. Full tables are in `probe/probe_tables.md`; the excerpt below is the draft, as x0–x1, y0–y1 px of the host.

| Part | 1920x1080 | 1280x720 | 844x390 | 1024x768 | 2560x1080 |
|---|---|---|---|---|---|
| Lobby pill | 1690-1888, 442-488 | 1127-1259, 295-325 | 752-823, 160-176 | 901-1007, 334-359 | 2291-2489, 442-488 |
| Settings pill | 1690-1888, 502-548 | 1127-1259, 335-365 | 752-823, 181-198 | 901-1007, 366-391 | 2291-2489, 502-548 |
| Inspect pill | 1690-1888, 562-608 | 1127-1259, 375-405 | 752-823, 203-220 | 901-1007, 398-423 | 2291-2489, 562-608 |
| Settings label box | 1604-1834, 510-540 | 1069-1223, 340-360 | 721-804, 184-195 | 855-978, 371-387 | 2205-2435, 510-540 |
| Settings keycap | 1842-1878, 507-543 | 1228-1252, 338-362 | 807-820, 183-196 | 982-1002, 369-388 | 2443-2479, 507-543 |
| Inspect keycap | 1842-1878, 567-603 | 1228-1252, 378-402 | 807-820, 205-218 | 982-1002, 401-420 | 2443-2479, 567-603 |
| Top.GoalLabel.Goal | 301-623, 49-79 | 201-416, 33-53 | 184-300, 18-28 | 161-333, 60-76 | 621-943, 49-79 |
| ModeLabel.Mode | 1295-1711, 49-79 | 863-1141, 33-53 | 586-736, 18-29 | 691-912, 37-53 | 1796-2212, 49-79 |
| Abilities | 729-1191, 918-1066 | 486-794, 612-711 | 339-505, 332-385 | 389-635, 666-745 | 1049-1511, 918-1066 |
| LimePlayer4.YouRing | 773-826, 170-224 | 515-551, 113-149 | 354-374, 61-81 | 412-441, 124-153 | 1093-1146, 170-224 |
| LimePlayer4.YouRingEdge | 770-829, 167-226 | 513-553, 111-151 | 353-375, 60-82 | 411-442, 123-154 | 1090-1149, 167-226 |
| Overlays.TopScrim | 0-1920, 0-300 | 0-1280, 0-200 | 0-844, 0-108 | 0-1024, 0-213 | 0-2560, 0-300 |
| Overlays.BottomScrim | 0-1920, 860-1080 | 0-1280, 573-720 | 0-844, 311-390 | 0-1024, 612-768 | 0-2560, 860-1080 |
| LowHealthEdge Left / Right | x 0-346 / 1574-1920 | x 0-230 / 1050-1280 | x 0-152 / 692-844 | x 0-184 / 840-1024 | x 0-461 / 2099-2560 |
| LowHealthEdge Top / Bottom | y 0-238 / 842-1080 | y 0-158 / 562-720 | y 0-86 / 304-390 | y 0-169 / 599-768 | y 0-238 / 842-1080 |

The drawn text (TextBounds, right-aligned) always sits inside its pill:

| Drawn text | 1920x1080 | 1280x720 | 844x390 | 1024x768 | 2560x1080 |
|---|---|---|---|---|---|
| Lobby | 1759-1834 (pill from 1690) | 1173-1223 (pill from 1127) | 779-804 (pill from 752) | 938-978 (pill from 901) | 2360-2435 (pill from 2291) |
| Settings | 1736-1834 | 1156-1223 | 770-804 | 925-978 | 2337-2435 |
| Inspect | 1746-1834 | 1164-1223 | 774-804 | 931-978 | 2347-2435 |
| "In combat" (Lobby refused, the longest state) | 1714-1834 | 1142-1223 | 763-804 | 914-978 | 2315-2435 |

**Probe checks**, comparing the draft against the same probe on the live screen:
- **Nothing is off-screen** at any size, new parts included.
- **There are no new overlaps.** Every new or changed part was checked against every other section: the 4- and 5-row kill feed, ModeLabel, TopBar, Roster, GoalLabel, Reticle, InkTank, AmmoSlot, HealthBar, Minimap, KeyBar, WeaponPanel and its Plate's drawn box, Abilities, Countdown, Callout, SpecialPrompt, KillBanner, IncomingShot, ToastSlot and CombatTextScreen.PointsFeed. Only overlaps that already existed remain: the Goal and Mode text boxes against the TopBar frame's empty margins, and Abilities against the first-person gun zone. Both are now smaller.
- **Every unchanged part is exactly where the live screen has it** at all 5 sizes (to 0.01 px).
- **PointsFeed:** at its MaxRight reach the feed ends at x 1513 at 1080p. The pills start at 1690, a gap of 177 px (94–354 px across the sizes).

**Coordinator's points:**
- **Settings wiring:** the hints read `K` / `L` / `V`, Emote is hidden, and SetLobby writes "In combat" to Text + Shadow in red. All are identical on live and draft (spec_check binder smoke).
- **Inspect row:**
  - The pill is 562–608. The weapon plate's drawn box is 1564–1884 × 657–759: **49 px clear**. WeaponPanel starts at 657.
  - The spec's `inspectRect.Max.Y < WeaponPanel.Min.Y − 40` holds: 608 < 617.
  - The 14 px gap under Settings, the row height and the cap column (1878 = 1878) all pass. PrevPosition is untouched.
- **First-person gun** (x 1000–1600, y 600–1080 at 1080p):
  - No pill, cap, label or ring reaches it. The pills start at x 1690; the label boxes start at 1604, transparent, with text from 1714.
  - Abilities now cover less of it: x 1000–1191 instead of 1000–1232.
  - `BottomScrim` (≤ 26 %, y 860–1080) covers it, as allowed.
  - **Also `Overlays.LowHealthEdge`, only while it is shown (≤ 30 % HP):**
    - its `Bottom` band (y 842–1080) is up to 55 % red at the screen's bottom edge;
    - its `Right` band starts at x 1574, but at x 1600 it is still about 96 % transparent.
  - That is the approved R6 look, but it does tint the gun's lower part at low HP.

### Edit-mode captures

The Studio viewport is 1919×1080 ≈ 1080p. Each capture's preview was destroyed right after it was taken. The preview hides what the PC runtime hides: Loadout, Emote, Slide, Points and the InkTank.

- `captures/draft_edit_1080p_lowhp_ring.jpg`: **the requested shot.** The draft, with YouRing on LimePlayer4 and LowHealthEdge shown.
- `captures/draft_edit_1080p_calm.jpg`: the draft without the low-health edges (pills, labels, abilities, scrims).
- `captures/live_before_edit_1080p.jpg`: the live screen, with the same hides, for comparison.
- Zoomed before/after crops: `captures/zoom_key_column_before_after.png`, `zoom_goal_mode_before_after.png`, `zoom_abilities_before_after.png`, `zoom_your_ring.png`.
- The 3-D view is the Edit camera's sky.

## Spec risks if this template replaces the live screen

I ran each spec's own measuring code on detached copies of both screens (`spec_check.lua`). The live screen passes everything below; the draft breaks two assertions.

| # | Spec | Line | What breaks | Suggested fix |
|---|---|---|---|---|
| 1 | `Hud/HudPolish.spec` ("lays the new parts out clear of the HUD…") | 834–837 | `column = rectOf("Controls.SettingsKey.Keycap").Max.X` and the three `Loadout.ItemNBtn.Keycap` Max.X must be within 0.5 of it. Draft: the column is 1878 (the 36 px cap centred at 1860); the Loadout caps are 1886. **Fails 3×.** | Measure the column from the row: `local column = (rectOf("Controls.SettingsKey") :: Rect).Max.X` (1886, unchanged). Or, when the screen has `Redesign`, expect the cap at 1878 (centre 1860) separately; the Loadout row only shows on touch. |
| 2 | `CrossPlatform/TouchLayout.spec` ("measures the mode label like the engine lays it out") | 300–302 | `t.expect(bounds.Max.Y > pos.Y + rectSize.Y).toBe(true)`, commented "the bounds hold the goal line below the mode name". Group 356 has `Top.GoalLabel`, so GameplayScreen adds no goal line under the mode name. The check only passed because Mode's Shadow overhung the ModeLabel frame by about 1.5 px. With Mode at 30 px the bounds equal the frame bottom. **Fails at 375x667** (equal values); it passes at 844x390, 1131x770 and 2560x1080 only through float noise. | Assert `bounds.Max.Y >= pos.Y + rectSize.Y - 1e-3`. Or keep the strict check only when the template has no `Top.GoalLabel` (that is when the goal copy exists). |

**Checked and still passing on the draft:**
- **HudScreens Inspect row** (L237–264): Slide-slot Y, X 0.5357, PrevPosition string, the 14 px gap, the height, the cap column (1878 = 1878), WeaponPanel −40.
- **HudScreens Lobby row** (L340–369): EmoteKey's Y, Settings' X, the 14 px gap, the height, the cap column, the 5-row feed above Lobby, `Hit` (1,1) and transparent.
- **HudScreens hints and binder:** "K", "L", "V"; Emote and Scoreboard hidden; touch hides Controls.
- **HudScreens other template checks:** wells cleared (rings aren't named `Well`); roster has 10 visible cards; mode, goal, scores; the points-feed overlap list (row rects unchanged, Abilities smaller); AbilityBar.
- **HudPolish clear-of-HUD matrix:** the `Controls`, `ModeLabel` and `Top.GoalLabel` frames are unchanged. The 5-row feed is above Settings. Countdown is in front of every `Screen` child; Overlays is not under Screen. The anchor rule list is unaffected.
- **TouchLayout spec inputs** (HudGeometry bounds of every touch part + Top.*, the map card and the mode label, on a copy stepped on Touch, at all 21 viewports):
  - 294 bounds are identical, 63 are smaller (the label shadows no longer overhang), **0 are larger**.
  - So the overlap tests can't newly fail. MapHint.spec uses the same mode-label rect (not in its MAP column), so it is unaffected too.
- **Not affected:**
  - `UIKit/UiScreens.spec`: its clone-count check is relative, and Drafts aren't among the 19.
  - `UIKit/Contracts.spec`: no template checks.
  - `UIKit/Integration/UiTemplatesLive.spec`: `Screens >= 19`, and scripts are stripped anyway.
  - DeathFlow, HudData, HudOverlays, HudText, QuestBurst, Coverage and UiPreload: their template use doesn't involve the changed parts.

## For M2 (code) and the swap

- **Old code works on the draft.** GameplayScreen and AbilityBar smoke results are identical. With today's code the rings and LowHealthEdge simply stay hidden, but the **scrims always show** with the HUD, including while the map is open. GameplayScreen.SetMapOpen hides Top and ModeLabel but doesn't know about `Overlays`, so M2 may want to hide `Overlays.TopScrim` with them.
- **Fades:** `UiScreens.Transitions` records and restores every transparency in the ScreenGui, Overlays included. LowHealthEdge's pulse should be rewritten every frame, as planned, so a fade can't freeze a stale value.
- **Safe area:** the ScreenGui uses DeviceSafeInsets, so on notched phones the scrims and edges cover the safe area, like `Screen`.
- **Spec fixes:** HudPolish L834 and TouchLayout L302 (table above) belong with the swap.
- **Rollback:** `rollback.lua`, or set `Redesign = false` once M2 reads it.

**Recipe used:** bridge on 8871 → builder: DryRun, then a real build (later `Rebuild`) → `spec_check.lua` → `probe.lua` (draft + live) → `probe/analyse_probe.py` → `preview.lua`, capture, destroy.
