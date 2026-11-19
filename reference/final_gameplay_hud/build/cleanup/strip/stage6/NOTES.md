# Stage 6: StripFeed's top-right rows out (2026-10-29)

Local files only (no Studio). Checksums are `(h*31+byte) % 2^32`, as in STRIP.md. The before copies were staged from
`dump/view0151` with `tools/stage_before.py` (6 files: the 2 edited and 4 read for the audit). The coordinator's 02:20Z
live dump (`dump/live1029/src`) has all 6 byte for byte (re-checked here). StripFeed.lua is the 85,296-byte file
report/OLD_BRANCHES.md §12 was written against (it also equals the 00:16Z dump).

Edit scripts: `edits/StripFeed.py`, `edits/StripFeed_spec.py`. Each one asserts the before lines it cuts, so it fails
loudly on any other copy. Apply both: `python3 -I tools/patch_stage.py stage6` (or name them: `... stage6 StripFeed
StripFeed_spec`).

## Files written to `after/`
| Script | Before (bytes / checksum / lines) | After | Change |
|---|---|---|---|
| `MatchHud.Screens.GameplayScreen.StripFeed` | 85296 / 3507300964 / 2139 | 62109 / 3442996267 / 1572 | -23,187 B. The 10-19 top-right rows are out: their place, LeadInset and its spring, their parts' layout, looks, wipe and shine, the Barlow font switch and the FeedAnchor choice. Every strip feed is the bottom-left one, write for write as the live feed was |
| `Tests.Hud.StripFeed.spec` | 60187 / 765683789 / 1305 | 49204 / 1115574945 / 1032 | 24 -> 18 cases: 6 removed, 3 renamed, 4 changed under the same name. Stage 5's two describes are byte-identical |

**Not written** (checked, no change needed; their before copies are staged for the coordinator's re-check):
- **`MatchHud.Screens.GameplayScreen`** (228640 / 2929813250, stage 8's).
  - It calls StripFeed.enabled / Rows / Life / new / Layout / Step / Inspect / Destroy. All of these keep their
    signatures.
  - Its `_layoutFeed` strip branch (:2817-2822) only passes `self._feed:GetItems()` and `now` on to Layout.
  - It never reads FeedAnchor or LeadInset.
  - Its Inspect passes StripFeed's table through as `StripFeed`.
  - The comments that are now stale are in "Optional hunks".
- **`GameplayScreen.FeedLook`** (12272 / 1280727841, stage 8's).
  - StripFeed still uses `kindOf` and `pop`.
  - `iconColor` was used here only by the removed top-right drawRow. The pills (GameplayScreen :2737) still use it.
- **`Tests.Hud.FinalHud.spec`** (28616 / 2511184764). It reads only `StripFeed.LeftFrame` (kept) and the template's
  FeedAnchor / FeedStyle / TouchPosition attributes (the template is unchanged). Its GameplayScreen binds run the
  bottom-left feed, as before.
- **`Tests.Hud.FeedModel.spec`** (12874 / 3481121619). It tests the FeedModel queue and lines only; it never requires
  StripFeed.
- **Read, not staged:**
  - Trythis (stage 5's): it writes LeadInset.
  - MatchHud: no StripFeed / FeedAnchor / LeadInset read.
  - The lead's HudScreens.spec, both the view0151 copy and the 71,847 B copy in live1029. It reads only the `#Inspect().Feed`
    counts on the live template and the KillFeed.Kill1 / Kill2 rects.
  - FinalXPFeed.spec: only the "[StripFeed" warn prefix.
  - TouchLayout.spec: it reads KillFeed's frame rect only.
  - Hud/Integration/KillFeedLive.spec, Hud/Playtest/KillFeedScene.spec and Support/KillFeedCases: FeedModel only.
  - The playtest kits.

## The audit's list, checked item by item (report/OLD_BRANCHES.md §12)
Every line range matched the 85,296-byte file. All of these were reached only when `left` was false. On the live
template `left` is true: its KillFeed has FeedStyle "Strip" and FeedAnchor "BottomLeft".

1. **Design constants (:87-120): confirmed.**
   - Removed: Right, Top, Height, RowStep, Cut (never read), NameY, GunY, GunHeight, GunMargin, PictogramSize, SplatBox,
     SplatCentre and Gap.
   - Also removed: InsetAttribute (:84) and ShadowDrop (:106). ShadowDrop was only setText's default, and only the
     top-right rows used it (decision 5).
   - Kept, because they are shared:
     - TextSlack and ShadowTransparency;
     - NameSize / WordsSize: nameSet's first text size, and BottomLeft.WordsSize's 22.1 / 23.4 ratio;
     - Outline: nameSet's first stroke, before buildLeftParts sets BottomLeft's.
   - Motion (:119-148) is shared, but 8 of its keys were the top-right rows' own and are removed: KillerAt, GunAt,
     SplatAt, VictimAt, WordsAt, ShineWidth, ExitSlide and InsetRate. The bottom-left rows read BottomLeft.Motion,
     BottomLeft.ShineWidth and BottomLeft.ExitSlide instead.
2. **killLayout / eventLayout / rowTop (:382-409): confirmed.** The Layout section keeps leftRowTop,
   leftKillLayout, leftEventLayout and kindOf.
3. **gunWidth (:445-467): confirmed.** Also removed: its `ratios` cache (:441), and `ReplicatedStorage` (:65), which
   only gunWidth read (WeaponModels).
4. **drawRow's right path (:1394-1483): confirmed.** All of drawRow (:1387-1482) is gone, including its dispatch to
   drawLeftRow; Layout now calls drawLeftRow itself. drawLeftRow's `row.GradientX = -1` went too, since only stepRow
   read it.
5. **stepRow's right path (:1813-1992): confirmed.** All of stepRow (:1808-1990) is gone; Step now calls stepLeftRow
   itself, with the same 6 arguments stepRow forwarded.
6. **The LeadInset spring (:2000-2020): confirmed.** The spring is :2000-2017 in Step. It also had:
   - the bind-time seed (:1169-1172);
   - the `_inset` / `_insetV` / `_insetTarget` fields;
   - Motion.InsetRate and InsetAttribute;
   - TargetTop's inset term;
   - Inspect's Inset / InsetTarget (decision 4).
7. **The FeedAnchor choice (:410-416): confirmed.** Removed: anchorOf, AnchorAttribute (:187), the `_left` field and
   its 9 branches (new, Layout, Step x3, Inspect x3, rowTopOf). BottomLeftAnchor stays: it is Inspect's Anchor.

**Beyond the list.** These were also reached only by the top-right rows:
- **Their looks:** Looks and Names (:156-178), NameTint and NameStrokeTransparency (:180-181), and inkLook
  (:1243-1248).
- **Their wipe, glow and shine:** `place` (:1574-1585), GLOW_MARGIN (:273) and shineKeys (:627-645).
- **rowTopOf (:1214-1217):** it picked the right or left top.
- **The Barlow switch (decision 3):**
  - FontAsset (:326), FontName (:329), Barlow's advance table and average (:334-341, :351), fontFace (:353-358),
    SetFont (:1190-1203), the D16 load check (:1173-1186) and the `_face` field.
  - FontName was read only when not left. SetFont was called only by that check's Barlow fallback.
- **`_src`:** the top-right pictures' px per design px. It was 1 on the left.
- **Row fields only stepRow / drawRow read:** GunWidth, IconColor, IconTransparency and GradientX.

## StripFeed: what changed (before line numbers)
| Lines | Bytes | What |
|---|---|---|
| 2-63 | 6068 -> 4506 | Header rewritten. It is now the bottom-left feed: the 10-21 paragraph's place, looks and motion, plus the 10-19 paragraph's parts that still hold (rows in code, FeedStyle switch, events, K6, the fade's `still`, reduced motion). Then the dated stage-6 paragraph: what went, and what a template without the anchor gets. The Inspect / pure lists are updated |
| 64-67 | 114 -> 50 | `ReplicatedStorage` (gunWidth's) |
| 83-148 | 2369 -> 1601 | The design numbers: the top-right place and parts out (dated note); NameSize / Outline commented (first values only); Motion without its 8 top-right keys; StepRate's comment "step-down" -> "step" |
| 156-183 | 1636 -> 445 | Looks, Names, NameTint, NameStrokeTransparency out (dated note); NameLighten, Cause, Gloss stay |
| 185-188 | 352 -> 301 | AnchorAttribute out; the section comment no longer says "FeedAnchor = BottomLeft"; BottomLeftAnchor commented as Inspect's Anchor |
| 272-274 | 251 -> 163 | GLOW_MARGIN |
| 322-375 | 2772 -> 1632 | The font section: FredokaOne only. The ADVANCE rows are the old FredokaOne rows moved out by one tab; AVERAGE 51.5; textWidth(text, size) with the same arithmetic; a dated note on the Barlow switch |
| 381-417 | 1479 -> 162 | killLayout, eventLayout, rowTop, anchorOf (dated note) |
| 440-466 | 930 -> 1 | `ratios`, gunWidth |
| 499, 504, 510, 537 | 321 -> 405 | Comments only: wipe (from the left edge), slide (slideLeft mirrors it), splatPop (the » pop; turn unused), exit (BottomLeft.ExitSlide, to the left) |
| 627-646 | 782 -> 0 | shineKeys |
| 688-736 | 1360 -> 1356 | Row: GunWidth, IconColor, IconTransparency, GradientX out; a dated comment on the 10-19 parts kept hidden; Y "its top (design px)" |
| 947-961 | 256 -> 187 | buildRow's record: the same 4 fields out; `Y = StripFeed.leftRowTop(0)` (was StripFeed.Top, overwritten with this by buildLeftParts) |
| 1049-1051 | 109 -> 76 | buildLeftParts: its `row.Y = StripFeed.leftRowTop(0)` (now buildRow's) |
| 1064-1086 | 826 -> 651 | Fields: `_face`, `_inset`, `_insetV`, `_insetTarget`, `_left`, `_src` out |
| 1128-1186 | 1909 -> 1124 | new(): no anchor read; `font = "FredokaOne"`, `face = Font.fromName(font)`; `_slice = 1`; every row gets buildLeftParts; no LeadInset seed; no D16 load check |
| 1190-1204 | 514 -> 0 | SetFont |
| 1214-1218 | 272 -> 0 | rowTopOf |
| 1243-1249 | 479 -> 0 | inkLook |
| 1266, 1274 | 73 -> 46 | setText: `drop: number` (was `number?`), `0.5 + drop / size` (was `(drop or StripFeed.ShadowDrop) / size`) |
| 1295, 1301 | 135 -> 106 | layoutLeft: `textWidth(text, px / scale)` (no font argument); no `row.GunWidth = 0` |
| 1382-1483 | 4370 -> 49 | drawLeftRow's `row.GradientX = -1`; all of drawRow |
| 1496-1497 | 207 -> 214 | Layout's comment: "the newest at the bottom" |
| 1528, 1532, 1537, 1555 | 203 -> 204 | Layout: `drawLeftRow(...)`; `StripFeed.leftRowTop(slot)` x2; `if added > 0 and ...` (was `self._left and added > 0 and ...`) |
| 1574-1586 | 466 -> 0 | place |
| 1808-1991 | 6981 -> 0 | stepRow |
| 1992-2051 | 2407 -> 1421 | Step: no LeadInset spring (and its `local m`); `layoutLeft` and `leftSlices` without the `_left` tests; `slice = self._scale` (was `/ self._src`, = 1); `stepLeftRow(self, row, now, step, still, reduced)` |
| 2053-2124 | 2694 -> 2448 | Inspect: Frame always; TargetTop = leftRowTop(Slot); the left-only fields always set (the `if frame ~= nil` block unwrapped); no Inset / InsetTarget; Anchor = BottomLeftAnchor; Scale = `_scale` |

## Spec: Tests.Hud.StripFeed.spec (24 -> 18 cases; Hud/ -6)
| Lines | What |
|---|---|
| 21 | header: + a dated stage-6 paragraph (4 lines) after the 10-28 one |
| 53-54, 69-70 | stripCopy's comments only: no FeedAnchor is the bottom-left feed too now. Its code is unchanged (stage 5's cases use it) |
| 163-183 | removed: "places rows at the Figma spots…" (Right, Height, rowTop + inset, killLayout, eventLayout; its Rows / Life checks moved to :611) |
| 185-207 | "measures names in Barlow… sizes the gun by its model" -> "measures names in FredokaOne, the HUD's font…": FredokaOne widths ("VEXA" 243, x0.1932, "", "é") + the 19 removed exports are nil |
| 254-278 | "keeps the strip's colours put… the shine a soft band" -> "samples a gradient's stops and windows them…; kindOf…": sample / sampleColor / window on the 10-19 dark strip's stops as literals, kindOf unchanged; the shineKeys and Looks.Mine / Died checks out (LeftLooks and bandKeys: the D3 case) |
| 282-324, 326-372, 374-421, 423-453, 502-573 | removed: the top-right geometry, K1 / K2, D12, D7 and the Barlow font switch cases |
| 455-457, 492 | D15 on `leftCopy`; its strip check reads `top.Clip.Body`'s gradient (#08080b, the dark strip) instead of `top.Body` (#1e2026) |
| 611-618 | bottom-left pure case: the anchorOf switch checks -> `StripFeed.Rows` 5 / `Life` 8 |
| 662-670, 695 | D2 case: no FontName set-aside (a plain `GameplayScreen.new`); `textWidth` without the font argument |
| 922-923 | LeadInset case: `view.Inset` / `view.InsetTarget` are nil (were 0) |
| 971-1001 | "without FeedAnchor… today's top-right one: no clip, no », right edge 1889.7" -> "(2026-10-29) without FeedAnchor (or with another value) the strip feed is the bottom-left one: the clip, the », left edge 41 over the HP bar, wherever KillFeed sits" (decision 1's proof) |
| 1041-1305 | unchanged: stage 5's two describes and the closing `end` (10,789 B / 1602390133 as a tail, byte-identical) |

**Removed (6):**
- "places rows at the Figma spots: right edge 1889.7, tops 217 + 38.4 a slot (+ the LeadInset), 33.6 tall";
- "builds its rows in code: newest on top at y 217, 38.4 apart, right edge 1889.7; 5 rows, each for 8 s"; the
  bottom-left "(F2/F3…) rows at x 41…" case covers the same on the live geometry;
- "K1 / K2: wipes in from the right edge, slides the killer and gun, pops the splat, stamps the victim; old rows step
  down"; covered by "(F1/F2) a new row wipes in from its left edge…";
- "D12: the viewer's splat is a gold strip…; both pop x1.08"; covered by "(F4, D3/D5) gold strip…";
- "D7: the rows follow KillFeed's LeadInset down 52 px on a spring (no overshoot) and back up";
- "(user 2026-10-19) new feeds write the names in FredokaOne…; Barlow still works when set".

**Renamed (3), listed above:**
- the FredokaOne widths case;
- the gradient-windows case;
- the "(2026-10-29) without FeedAnchor…" case. It is the new behaviour's proof. It runs on a copy whose KillFeed is set
  up as the Trythis templates had theirs, for both "" and "TopRight":
  - moved to 380 x 104 about (1698, 230);
  - no TouchPosition;
  - LeadInset 52.

  It checks:
  - Anchor "BottomLeft" and FredokaOne;
  - "OKKO » VEXA" with no gun and the » shown;
  - Left 41 and Top 933.216;
  - ScreenLeft 41 and ScreenBottom 961.4784 on PC, and ScreenLeft still 41 after Touch steps;
  - the strip's pictures are in the Clip, and the Arrow is there.

**Changed, same name (4):**
- D15: on the bottom-left copy. GameplayScreen's dedupe, repeat window, words, looks, shimmer and Reset are unchanged;
- the bottom-left pure case;
- the D2 rows case;
- "LeadInset does not move the bottom-left rows".

**Unchanged (11):**
- the K1 curves; (D3); (F1/F2) the wipe; (F4); (F2) the sixth row; (D29) touch; the Final template case;
- stage 5's 4: OnRefused, MapStyle / Design, specialEdges, and "event rows reach the strip feed…". That last one binds
  MatchHud on `stripCopy`: its feed is now bottom left, and the event rows' Drawn strings are the same, so it should
  pass unchanged.

**Per filter:**
- Hud/: -6.
- A "Gameplay" name filter: -5 (the 5 removed "GameplayScreen with a strip KillFeed" cases).
- CrossPlatform/, UIKit/, Lobby/, Quests/, SuperJump/, "Settings", Menus/: 0. No other spec changed.

## Decisions
1. **A template without FeedAnchor = "BottomLeft" gets the bottom-left rows, at the live spot on the screen.**
   - **Which templates:** I read the 30 backups with a GUI-reading copy of `tools/rbxl_dump.js`
     (`scratchpad/stage6/guidump.js`; the instance counts match manifest.json).
     - Only TrythisCards and TrythisPlates have a strip feed without the anchor (FeedStyle "Strip", LeadInset 0, no
       FeedAnchor, no TouchPosition).
     - FinalV1 has "BottomLeft" and LeftFrame's Position / TouchPosition.
     - Every other HUD template has no FeedStyle, so it gets GameplayScreen's pills and StripFeed is never built
       (stage 8's).
   - **What they get:**
     - FeedAnchor is not read any more. The rows are placed in the screen's design px, relative to KillFeed's
       bind-time rect, so they draw where the live rows draw whatever KillFeed's own place: left edge x 41, the newest
       row y 933.2-961.5, five rows up to y 802.
     - No error and nothing half-drawn: the same rows, looks and motion as the live feed.
     - The template's Kill1 / Kill2 pills stay hidden, as before.
     - The Trythis binder's LeadInset writes are ignored.
   - **What that looks like on the Trythis templates** (rects from the backups):
     - Their KillFeed box is top right (x 1508-1888, y 178-282).
     - Their round Minimap is bottom left (x 107.7-340, y 710-959; Minimap ZIndex 1, KillFeed 3).
     - On PC the rows (x 41 to about 300, y 802-961) overlap the lower part of the map.
     - On touch the Minimap moves up the left side (its TouchPosition: 0.059, 0.34). KillFeed has no TouchPosition, so
       the rows stay bottom left: the corner the Final layout clears on touch (D29).
   - **Why not the alternatives:**
     - **(B) "the rows ride KillFeed's own box"** (shift the stack so its bottom-left corner sits on KillFeed's).
       - It needs about 8 new lines that keep reading FeedAnchor (or compare the box with LeftFrame).
       - On Trythis the stack would grow up from y 282 to about 122 at x 1508+. That is over Top.EnemyScore's right end
         (x 1442-1547, y 131-173) and the LeadingR badge (x 1529-1802, y 45-284) whenever it shows: the overlap
         LeadInset's step-down was there to avoid.
       - So it is not clearly better, and it is new code.
     - **(C) "draw nothing".** The kill feed is a shared part the live HUD still draws, not "a part nothing draws any
       more" (stage 4's Decision 1), and the authored Kill1 / Kill2 pills would still need hiding.
     - **Precedent:** this is stage 3's rule (every crosshair box draws NewCrossHair, every coin feed gets XP's): the
       template attribute stops mattering and the live look is drawn.
   - **For the polish lead:** if a Trythis rollback is ever revived and its rows should sit at KillFeed's own place, B
     is a small, separate change.
2. **The runtime tree stays as it was.**
   - buildRow still builds the 10-19 row's parts, and the bottom-left path keeps them hidden, as it did: Gun, Pictogram
     with its Skull icon, Splat with its Pop scale, and the Shine frame with its gradient.
   - Removing them would change the instance tree and the writes at bind (stage 4's Decision 7 rule). The bottom-left
     spec cases also read them (Gun has no WeaponView; Splat and Pictogram are hidden).
   - Their references stay in Row. Only the top-right path's state fields went.
   - Art, SRC and STRIP_SLICE / GLOW_SLICE stay:
     - buildRow's first pictures and SliceScale;
     - the leftArt stand-in (Art.Strip, STRIP_SLICE).
3. **The Barlow switch went with the top-right rows.**
   - FontName was read only for a feed that wasn't bottom left (D2: the bottom-left feed is always FredokaOne).
   - SetFont was called only by the D16 load check's fallback, and that fallback needed a Barlow feed.
   - So these went: FontAsset, FontName, fontFace, SetFont, the load check (a GetTextBoundsAsync at bind), `_face`, and
     Barlow's advance table.
   - textWidth now measures FredokaOne only. Its font argument went; the table and the arithmetic are the same, so the
     numbers are identical.
   - On the live path the only loss is that one TextService call per bind (its params instance was never parented).
     No HUD write followed it, because Final's font was never "Barlow".
4. **Inspect:**
   - Inset and InsetTarget went. They were always 0 on the bottom-left feed, and only StripFeed.spec read them (see
     Greps).
   - Anchor is always "BottomLeft".
   - Frame, Scale and each row's Left / Bottom / Arrow / ArrowColor / ScreenLeft / ScreenTop / ScreenBottom are always
     set, as they were on the live template.
   - GameplayScreen passes the table through unchanged.
5. **Smaller choices:**
   - Motion keeps the 20 keys the bottom-left rows and the pure curves read.
   - BottomLeftAnchor stays for Inspect; AnchorAttribute went.
   - setText's shadow drop is now required, since every call passes BottomLeft.ShadowDrop. ShadowDrop went: it was only
     the default the top-right path used.
   - Row.KillerWidth / VictimWidth stay. Both paths wrote them and nothing ever read them; that is not this stage's to
     change.
6. **GameplayScreen needs no change** (see "Not written"). Nothing in the new behaviour needs it: it never chose the
   anchor.

## Live behaviour verified untouched, and how
**The live template is FeedStyle "Strip" + FeedAnchor "BottomLeft".**
- FinalHud.spec asserts both.
- FinalV1's backup shows the same KillFeed at LeftFrame (Position and TouchPosition).
- The brief and OLD_BRANCHES.md's header say the same of FinalV2.

So `left` was true on every live bind, and every removed branch was the `not left` side.

**Function by function** (`scratchpad/stage4/funcs.py`, top-level functions by exact text; diffs:
`scratchpad/stage6/funcdiff.py`):
- **47 are byte-identical before and after:**
  - the whole per-frame path: stepLeftRow, setScale, setVisible, nameAlpha, imageAlpha, placeIn, artBox, spring, hideRow;
  - the bind-time parts: nameSet, stripImage, newScale, leftSlices;
  - drawLeftRow's helpers: teamInk, setLook, lighten, sizeText, applyStroke, colors, alphas, textPixels;
  - the helpers: every curve, sample / sampleColor / window, bandKeys, kindOf, the left layouts, leftArt, designRect,
    enabled, figma, rgb, axis, rowFor;
  - Destroy.
- **13 are removed:** drawRow, stepRow, place, inkLook, rowTopOf, SetFont, rowTop, killLayout, eventLayout, gunWidth,
  shineKeys, anchorOf and fontFace.
  - On the live template the left path reached none of them, except through three dispatchers that went to the left
    side: drawRow -> drawLeftRow, stepRow -> stepLeftRow, rowTopOf -> leftRowTop.
  - fontFace("FredokaOne") was `Font.fromName("FredokaOne")`, now written inline.
- **10 are changed.** Each was traced on the live template:
  - **new:** the same reads, minus KillFeed's FeedAnchor and LeadInset attributes.
    - The same instance writes in the same order: Kill1 / Kill2 hidden, then per row buildRow and buildLeftParts.
    - `face` is the same Font. `_slice` = 1 (it was `1 / src` with src = 1).
    - The removed D16 task wrote nothing to the HUD here (decision 3).
  - **buildRow:** the same instance writes. The record starts with `Y = leftRowTop(0)`, which buildLeftParts set right
    after anyway, and drops the 4 fields only the top-right path read.
  - **buildLeftParts:** its `row.Y` line moved into buildRow (same value, set before any read).
  - **Layout:** drawLeftRow and leftRowTop are what drawRow / rowTopOf resolved to; `self._left and` was true.
  - **drawLeftRow:** `row.GradientX = -1` went (only stepRow read it).
  - **layoutLeft:** textWidth returns the same number (decision 3); `row.GunWidth = 0` went.
  - **setText:** `(drop or ShadowDrop) / size` became `drop / size`. Every caller passes a non-nil BottomLeft.ShadowDrop,
    so the same Shadow.Position is written.
  - **textWidth:** the same FredokaOne sums.
  - **Step:**
    - On the left, the inset block only read LeadInset and wrote Lua fields: the target was forced to 0, and `_inset` /
      `_insetV` never left 0, so insetMoving was false.
    - `self._scale / self._src` with `_src` = 1 is exactly `self._scale` (IEEE division by 1).
    - The `_left` branches took their left side.
    - stepLeftRow gets the same 6 arguments.
  - **Inspect:** the same values on the left, minus Inset / InsetTarget (both 0 there).

**Numbers checked in Python:**
- The FredokaOne table has 95 entries.
- `textWidth("VEXA", 100)` = 243; `textWidth("VEXA", 19.32)` = 243 x 0.1932 (difference 0).
- The new case's expectations, with float32 UDim2 scales: Left 41 - 2.2e-5, Top 933.216 - 3.3e-6, Bottom 961.4784 -
  3.4e-6 (the tolerance is 1e-3).

**Specs that run the live path, unchanged:**
- FinalHud.spec: GameplayScreen with Touch; KillFeed at LeftFrame.
- The lead's HudScreens.spec: 5 rows for 8 s on the live template.
- TouchLayout.spec and FinalXPFeed.spec.
- StripFeed.spec's bottom-left cases: unchanged, or they only lost lines about the removed switches.

## Grep results (code only, comments / strings stripped: `scratchpad/stage6/greps6.py`)
- **after/StripFeed.lua: 0 hits** for every removed name:
  - exports: InsetAttribute, Right, Top, Height, RowStep, Cut, NameY, GunY, GunHeight, GunMargin, PictogramSize,
    SplatBox, SplatCentre, ShadowDrop, Gap, Looks, Names, NameTint, NameStrokeTransparency, AnchorAttribute, FontAsset,
    FontName, fontFace, killLayout, eventLayout, rowTop, anchorOf, gunWidth, shineKeys, SetFont;
  - Motion's 8 keys;
  - locals: ReplicatedStorage, GLOW_MARGIN, ratios, inkLook, rowTopOf, drawRow, place, stepRow, insetMoving;
  - fields: `_inset`, `_insetV`, `_insetTarget`, `_left`, `_src`, `_face`, GunWidth, IconColor, IconTransparency,
    GradientX.

  Negative control: the before copy has 189 hits.
- **dump/view0151 and dump/live1029, outside StripFeed.lua:**
  - The removed exports are read only by StripFeed.spec: 30 reads (:164-206, :255-273, :503-665), all in the cases
    this stage removes or retargets.
  - after/StripFeed.spec: 0. Its 4 hits are its own `ReplicatedStorage` service; the 19 names appear only as strings.
- **Motion's 8 keys:** no reader outside StripFeed (GameplayScreen's SplatAt fields are its own).
- **Inspect's Inset / InsetTarget / Anchor / Frame / Scale:** read only by StripFeed.spec.
  - 0 hits in strip/playtest/kit.lua, PT_PolishRunner.lua and build/polish/playtest/snippets.lua (their "inset" is
    GuiService's).
  - 0 in the lead's live1029 HudScreens.spec (its "inset" is CombatTextScreen.guiInset).
- **FeedAnchor:** no code reads it after this stage. FinalHud.spec :335 asserts the template still has it.
- **LeadInset:** written by Trythis (:1457-1460) and the specs; read by nothing after this stage.
- **SetFont, FontName, fontFace and StripFeed.textWidth:** no caller outside StripFeed and its spec (other modules'
  `textWidth` functions are their own locals).

**Structural checks pass on both after files:**
- `scratchpad/luacheck.py` (blocks / brackets / indentation);
- `scratchpad/unused.py` (unused locals);
- `scratchpad/coins_stage3/coinscheck.py` (blocks, brackets, free names, unused top-level locals).

Negative controls (`scratchpad/stage6/neg/`) are all caught:
- a missing `end`: luacheck and coinscheck;
- drawRow called after its removal: a free name, plus drawLeftRow reported unused;
- a stray GLOW_MARGIN local: unused;
- a stray `(`: both.

## Risks
- **Not compiled or run here.** The Studio compile and the Hud/ run are the real check. Expect Hud/ -6 (StripFeed.spec
  24 -> 18) and nothing else to move.
- **New spec assumptions:**
  - The "without FeedAnchor" case assumes GameplayScreen moves only the root children that have a UDim2 TouchPosition
    (its device layouts, :1044-1056), and that nothing else poses KillFeed's Position. Its Redesign "Feed" pose is
    skipped while a strip feed exists (:2308).
  - D15 on the left copy reads the Body's gradient by name ("UIGradient", stripImage's default), under Clip.
- **Stage 5 edits the same spec.** My hunks:
  - the header (an insert after :21);
  - stripCopy's two comments (:53-54, :69-70);
  - lines :162-1039.

  Stage 5's two describes and the closing `end` (from :1041) are byte-identical. stripCopy's code is unchanged. Keep
  stripCopy even if stage 5 drops its describes: my renamed "without FeedAnchor" case uses it.
- **Behaviour changes only off the live path:**
  - the Trythis rollbacks' kill feed (decision 1);
  - a template with FeedAnchor "TopRight", which none has;
  - `StripFeed.FontName = "Barlow"` set from outside, which nothing does: it is now ignored.
- **Rollbacks that now give less.** They also need the .rbxm revived first (CHANGES.md §7):
  - `final_gameplay_hud/build/lead/rollback.lua` (TrythisCards);
  - `gameplay_hud_trythis/build/weapons/rollback.lua` / `swap.lua` (TrythisPlates / TrythisCards).

  Instead of Trythis' top-right strips, their kill feed is the Final one: bottom left over the round map, » rows,
  no gun or splat, FredokaOne, no step-down under Leading!.

## For the coordinator / the polish lead / later stages
1. **Nothing players see on the live HUD changes**, so nothing here needs the lead's OK. Decision 1 is the only
   behaviour choice, and it touches only the Trythis rollbacks. If the lead would rather have those rows at KillFeed's
   own place (B), say so before the push.
2. **Stage 5 (Trythis):** after this stage nothing reads `Trythis.LeadInset` (:71), its KillFeed
   `SetAttribute("LeadInset", …)` (:1457-1460) or its Inspect field (:1523). They can go with the Trythis top bar.
3. **Stage 8 (GameplayScreen):** no code change is needed for this stage. Its header (:93-96) and one Inspect comment
   (:5564) still describe the top-right strips and "the inset" (see "Optional hunks"). FeedLook.iconColor now serves the
   pills only.
4. **The live template (the lead's):** nothing reads KillFeed's `FeedAnchor = "BottomLeft"` and `LeadInset = 0` any
   more; FinalHud.spec still asserts FeedAnchor, which is harmless. The ScreenGui's FinalNote names the attribute.
5. **For a later tidy:**
   - the hidden 10-19 parts in each row (decision 2);
   - Row.KillerWidth / VictimWidth (written, never read, before and after);
   - the spec's `FeedModel` require (already unused before this stage).

## Optional hunks (not applied: comments only, in files this stage doesn't push)
```diff
--- MatchHud.Screens.GameplayScreen :93-96 (stage 8)
-  * Screen.KillFeed FeedStyle = "Strip": the kill feed is the Figma strips (child GameplayScreen.StripFeed): rows built in
-    code (no Kill1 template), right edge x 1889.7, the newest row's top y 217, 33.6 tall, 38.4 apart, 5 rows for 8 s, plus
-    KillFeed's LeadInset (GameplayHUDNew, D7); gold / red rows for the viewer's splat / splat (D12); event rows from
+  * Screen.KillFeed FeedStyle = "Strip": the kill feed is the Figma strips (child GameplayScreen.StripFeed): rows built in
+    code (no Kill1 template), (2026-10-29) bottom left over the HP bar, 5 rows for 8 s (the 10-19 top-right rows and
+    KillFeed's LeadInset went in the old HUD cleanup's stage 6); gold / red rows for the viewer's splat / splat (D12); event rows from
--- MatchHud.Screens.GameplayScreen :5564
-		StripFeed = stripView, -- (2026-10-19, Trythis) the strip rows (design px), the inset, the font (nil: today's pills)
+		StripFeed = stripView, -- (2026-10-19, Trythis) the strip rows (design px and on the screen), the font (nil: the pills)
--- GameplayHUDNew.Trythis :28 / :71 (stage 5): "KillFeed's LeadInset" / "the strip feed steps down under the right
--- badge": nothing reads LeadInset since 2026-10-29
--- Tests.Hud.FinalHud.spec :9 / :52: FeedAnchor = "BottomLeft" is the template's mark only since 2026-10-29 (StripFeed
--- draws every strip feed bottom left)
--- Tests.Hud.StripFeed.spec (after) :219, the K1 curves case
-			-- the step-down spring: from rest, never past its target
+			-- the step spring (the rows step up): from rest, never past its target
```
