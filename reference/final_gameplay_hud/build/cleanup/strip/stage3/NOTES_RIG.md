# Stage 3, crosshair: the per-class "Rig" crosshairs out, NewCrossHair everywhere (2026-10-28)

Local files only (no Studio). Sources: `strip/stage3/before/` (each one byte-identical to `dump/stage3/src`, the
02:27Z dump). Output: `strip/stage3/after/` via `strip/stage3/edits/Rig_*.py`
(`python3 -I tools/patch_stage.py stage3 Rig_CrosshairRig Rig_CrosshairConfig Rig_CrosshairPreview Rig_CrosshairRig_spec
Rig_CrosshairNew_spec Rig_CrosshairSettings_spec`). Checksums are `(h*31+byte) % 2^32`. Line numbers are the before
file's unless marked "after". The `Coins_*` edits in the same folder are the other helper's; no file overlaps.

## Files written to `after/`
| Script | Before (bytes / checksum / lines) | After | Change |
|---|---|---|---|
| `MatchHud.Screens.CrosshairRig` | 106957 / 2431458379 / 2738 | 94142 / 751885590 / 2409 | -12,815 B: the six class drawings, their parts, hit ticks, switch swing-in, pose scale and the NewStyle switch out |
| `Shared.Config.CrosshairConfig` | 21424 / 1652560242 / 342 | 21228 / 2892894915 / 333 | -196 B: the per-class sizes / labels, Motion's swing-in and hit-tick numbers, `Look.Navy.SniperWidth` out (+ comments) |
| `MatchHud.Screens.CrosshairPreview` | 12822 / 841985850 / 318 | 10224 / 1814354628 / 277 | -2,598 B: stage 1's template read out (SetStyle's Reset stays) |
| `Tests.Hud.CrosshairRig.spec` | 72198 / 314213626 / 1692 | 73558 / 104128562 / 1696 | 17 cases retargeted onto NewCrossHair / the arc's drawn spot; none removed |
| `Tests.Hud.CrosshairNew.spec` | 42009 / 121796793 / 952 | 41707 / 78469837 / 931 | the switch case rewritten (attribute + NewStyle ignored); the Rig halves out of 3 cases |
| `Tests.Hud.CrosshairSettings.spec` | 38208 / 191261911 / 829 | 32483 / 1421157203 / 701 | 21 -> 19 cases: settings cases on NewCrossHair, 2 template / per-class cases out |

Not written (checked, no change needed): **GameplayScreen** (it already builds the rig for anything but "Classic":
`rigHolder:GetAttribute("CrosshairStyle") ~= "Classic"`, :1165), CrossPlatform/TouchLayout.spec, Hud/HudPolish.spec,
Hud/HudRedesignAim.spec (they read only `Gauge.Shown / Fraction / Alpha`, `InkTankShown`, the Classic rollback or the
rig's root name). No file was copied into before/.

## CrosshairRig: what changed (before line numbers)
| Lines | Bytes | What |
|---|---|---|
| 3-48, 64-66, 83 | 4,680 -> 4,793 | Header: now describes NewCrossHair for every gun, the classes (bloom, kick, rest spread, sniper ticks, rocket re-arm), the Scale drawing, the settings (pointing at the polish Settings bullet), D23 on the ticks, D22's gold as the headshot mark; polish paragraph without the attribute / kill switch; + a dated stage 3 paragraph. The Trythis / stage 1 paragraphs and the polish bullets are unchanged. |
| 99 (+2 lines) | 84 -> 232 | `local ARC_SHIFT: Vector2 = NEW.ArcOffset`: the arc's drawn spot as a constant (it was the `_arcShift` field: ArcOffset on a New frame, else zero). |
| 103 | 83 | `STYLE_ORDER` (unused before this stage too). |
| 138-142, 146-149 | 254 | `backOut` (the rocket's dashes, the switch swing-in) and `hash` (the SMG's jitter). |
| 250-251, 268, 285-286, 303, 354-355, 447 | -172 | Sim: `PrevGap`, `PrevLoaded` (only the old style's collapse read them) and `HitAt` (only `drawTicks` read it) from SimState, `Sim.new`, `Sim.step`, `Sim.hit`. `HitKind` stays (the tint). |
| 346, 434, 476, 484, 504-505, 529-530, 874 | comments | Sim.step / shot / arms, the settings section, `Look`, `sized`, NewParts. |
| 589-597 | 399 | `newStyleOn` (the box's CrosshairStyle + the module's NewStyle). |
| 827 | 74 | export `CrosshairRig.newStyleOn`. |
| 939-940, 943, 981-983 | -342 | RigData `_segs`, `_rings`, `_kick`, `_newOn`, `_arcShift`. |
| 1001-1021 | 845 | `newRing` (the Explosive / Shotgun rings). |
| 1312 | text | root `Note`: "... 2026-10-28: NewCrossHair) + the ink arc". |
| 1320-1321, 1324, 1360-1361 | 88 | the same fields' initial values. |
| 1364-1382 | 675 | the per-class parts made at the bind: 76 segments (Rifle 5, Pistol 5, SMG 17, Sniper 27, Explosive 13, Shotgun 5, hit Ticks 4 = 152 Frames) + 2 rings (4 Frames). |
| 1389-1392 | 126 -> 113 | `buildNew(data)` on every box. |
| 1456-1461 | 202 -> 350 | `SetPose`: `_kick` no longer stored (the parameter stays: GameplayScreen passes it); comment. |
| 1506-1511 | | `Draw.K` (the old style's collapse) out; comments. |
| 1526-1739 | 8,742 | `stroke` 557, `dot` 115, `ring` 1,872, `arc` 545, `drawStyle` 4,267 (the six classes), `drawTicks` 839 (hit-marker ticks). |
| 1745-1746 | | `arcPlace`: `shift = ARC_SHIFT`. |
| 2185-2187 | comment | drawNew. |
| 2482-2498 | 872 -> 296 | Render: the `newStyleOn` toggle and the per-class root scale (pose x kick x ready pop) out: `scale = box / 200`. |
| 2527, 2536-2565 | 1,257 -> 146 | Render: `K = 1` and the style branch (old-style collapse, swing-in, `drawStyle`, `drawTicks`, `_arcShift` write) out: `drawNew(self, d, now)`. |
| 2588 | | Reset: `_kick = 1`. |
| 2632-2636, 2709 | | Inspect: `New` whenever `_new` exists (always), `Arc.Offset = ARC_SHIFT`. |

**The live box draws write for write as before.** On a CrosshairStyle = "New" box the old Render's toggle only fired on
the first frame, where it set `Pending = true` / `Clock = nil`, both already so; the scale was `base` already; drawNew,
drawArc and drawBubbles get the same `d` minus `K` (none of them read it) and the same shift. A function-by-function
comparison of before and after finds **62 functions byte-identical**, among them `drawNew`, `drawArc`, `drawBubbles`,
`spawnBubble`, `spawnBurst`, `buildNew`, `buildArc`, `strokeScaled`, `strokeRing`, `putScaled`, `put`, `Sim.shot`,
`Sim.tint`, `Sim.arms`, `styleFor`, `minSpread`, `lookFrom`, `liveSettings`, `readSettings`, `edgeTransparency`,
`ApplySettings`, `BindSettings`, `Hit`, `Shot`, `Refused`, `SetGauge(Alpha)`, `SetBoxSize`. Changed: Inspect, Render,
Reset, SetPose, new, Sim.hit, Sim.new, Sim.step, arcPlace (the diffs above only). Removed: arc, backOut, dot, drawStyle,
drawTicks, hash, newRing, newStyleOn, ring, stroke.

## CrosshairConfig: what changed
| Lines | What |
|---|---|
| 3-5, 12-15, 27-29 | Header: what the config holds now; D23 on the charge ticks; New for every gun + a dated stage 3 paragraph. |
| 37-55 | Styles: per class only what the Sim and NewCrossHair read. Kept (values unchanged, checked by parsing both files): `Kind`, `Kick`, `PerDeg`, `Max` on all six; `Radius` on Explosive / Shotgun (`Sim.arms`: Inspect().Arms in px for a ring class's kick ratio); `UnloadedAlpha`, `ArmTime` on Explosive (NewCrossHair's rocket ring). Out: `Label`, `Len`, `Width`, `Dot`, `Rest`; SMG `Radius`, `Arc`, `Jitter`, `JitterTime`, `Segments`; Sniper `Height`, `Sag`, `Zoomed`, `Charged`, `Ring`, `RingWidth`, `RingTicks`, `Segments`; Explosive `Notch`, `Outer`, `Dashes`, `DashArc`, `DashWidth`, `DashAlpha`; Shotgun `Tick`, `TickGap`. |
| 94-109 | Motion: `SwitchOut`, `SwitchOutScale`, `SwitchIn`, `SwitchSpread`, `SwitchTurn`, `HitTicks`, `KillTicks`, `HitTickRadius`, `HitTickGrow`, `HitTickLen`, `KillTickLen`, `HitTickWidth`, `KillTickWidth` out (dated comment); the reload comment now says the lines / the ring. |
| 114, 120-121, 130-134, 141-143, 183-185, 240-241, 330-331 | Comments: FullFlash = the charge ticks'; D23 on the ticks; `Look.Navy.SniperWidth` out; HitTint's gold marks a headshot (no ticks); SoftEdge / HitTint switch notes; New on every box; the ticks' pattern no longer "the Brackets'". |

Every other code line of the config is byte-identical. `StyleName`, `Weapons`, `ByReticle`, `Default`, `Look`,
`HitTint`, `Bubbles`, `Switches`, `Arc`, `New`, `Reduced` unchanged.

## CrosshairPreview: what changed
Back to its pre-stage-1 form plus stage 1's `SetStyle` Reset (needed on NewCrossHair) and a dated header paragraph. Out:
the `ReplicatedStorage` / `StarterGui` services, `Keys` and `ScreenCloner` requires (stage 1's risk 6, the relative
ScreenCloner require, is gone with them), `FALLBACK_STYLE` / `CrosshairPreview.FallbackStyle`, `Options.Templates`,
`CrosshairPreview.matchStyle`, `_crosshairStyle` / `_fromTemplate`, the holder's `CrosshairStyle` attribute,
Inspect's `CrosshairStyle` / `FromTemplate`. `Styles`, `uiScaleOf`, `boxFor`, `new`, `Render`, `Apply`, `Pop`,
`SetStyle`, `Inspect`, `Destroy` unchanged in behaviour. SettingsInkShot calls it the same way (`{ Style = "Rifle" }`).

## Decisions
1. **NewCrossHair on every box.** `newStyleOn`, the module attribute `NewStyle` and the rig's read of `CrosshairStyle`
   are gone: "New", "Rig", none or anything else draw NewCrossHair, and its parts are made at the bind. GameplayScreen
   is unchanged: "Classic" still means no rig (the old Reticle + InkTank).
2. **The class stays** (styleFor, minSpread, Sim): NewCrossHair reads the class's rest (`New.Classes`), bloom (Gap /
   Max), kick (Kick / Styles Kick), the sniper's charge ticks (`Kind = "Brackets"`, FullFlash gold) and the rocket's
   re-arm (`Kind = "Blast"`, ArmTime, UnloadedAlpha). `Kind` keeps its old values ("Cross", "Arcs", "Ring" too) as tags.
3. **Sim loses only dead per-class state:** `PrevGap` / `PrevLoaded` (the old style's collapse) and `HitAt` (the hit
   ticks). No reader anywhere (dump, specs, both playtest kits). `HitKind`, `PrevStyle`, `SwitchAt` and the rest stay.
4. **`Inspect().Arms` is unchanged**, so `Radius` stays on Explosive / Shotgun.
5. **Inspect fields: every one kept.** What changes:
   - `New` is never nil. Before it was nil until a New box's first drawn frame, and always nil on a Rig box. Before the
     first frame it now holds the starting values (K 1, Land 0, LandAt -inf, Lines at 0).
   - `New.On` is always true (`NewOn` in the kits).
   - `Arc.Offset` is New.ArcOffset from the bind. Before it was zero until the first frame, and on a Rig box always.
   - `Scale` is the box's px / 200 on every box. On a Rig box it used to multiply the pose, the kick and the ready pop.
   - `Gauge.Style` is still always "Arc".
6. **`SetPose(scale, shown, kick, red)` keeps its signature.** `kick` is ignored now (NewCrossHair ignored it already);
   `scale` still starts NewCrossHair's land (H1) and `red` still tints it.
7. **The arc's shift is a constant** (`ARC_SHIFT`) instead of a per-frame field (same value on every drawn frame).
8. **CrosshairPreview reads no template**: the rig no longer reads the attribute, so the read had nothing left to do.
9. **No GameplayScreen / TouchLayout / HudPolish / HudRedesignAim edit**: none needed (comment-only staleness listed below).

## Grep results (whole `dump/stage3/src` minus CoreGui; the six before/ files stand in for their dump copies; plus
`build/polish/playtest/snippets.lua`, `strip/playtest/kit.lua`, `PT_PolishRunner.lua`)
- **Removed CrosshairRig locals / exports / fields** (`STYLE_ORDER`, `newStyleOn`, `drawStyle`, `drawTicks`, `_segs`,
  `_rings`, `_kick`, `_newOn`, `_arcShift`, `PrevGap`, `PrevLoaded`, `Sim` `HitAt`, `Draw.K`, `stroke` / `dot` / `ring` /
  `arc` as module functions): no reader outside CrosshairRig. `backOut` / `newRing` / `hash` names exist elsewhere only
  as other modules' own locals (UiFx, Banner, CrateFx, HudKeycaps, Titles ...). `CrosshairRig.newStyleOn` was read only by
  CrosshairNew.spec (retargeted to assert it is nil).
- **`NewStyle`**: CrosshairConfig / CrosshairPreview comments and CrosshairNew.spec (retargeted). The polish snippets
  (:68) only print the module attribute. The polish docs (CHANGES.md :156, crosshair/CHANGES.md :7 :20, CONTRACT.md
  :70) describe it as a rollback, which this stage removes (the lead documents that).
- **`CrosshairStyle`**: GameplayScreen :1165 ("Classic", kept), HudPolish.spec :196 ("Classic", kept), CrosshairRig.spec's
  hudCopy (sets "Rig"/"Classic": kept, now draws NewCrossHair), CrosshairNew.spec (retargeted), comments. The
  template's `Screen.Crosshair` also carries a `CrosshairNote` attribute (polish `template_v2.lua` :41: "Rig = the
  per-class rig") that is now stale; the template is not mine.
- **Removed config keys** (the Styles sizes / labels, the 13 Motion keys, `Look.Navy.SniperWidth`): read only by
  CrosshairRig and the three crosshair specs. AdminDashboardController reads only `CrosshairConfig.Weapons` (kept);
  HudPolish.spec requires CrosshairConfig but reads nothing from it. "Zoomed" / "Charged" hits elsewhere are weapon /
  bot states, not these keys. After the edit the rig reads only `st.Kind / Kick / Max / PerDeg / Radius / ArmTime /
  UnloadedAlpha` and Motion / Look keys that are all still in the config.
- **Preview** (`matchStyle`, `FallbackStyle`, `FALLBACK_STYLE`, `FromTemplate`, `Templates`, `_crosshairStyle`): only
  CrosshairSettings.spec (retargeted). LobbyWalk's `matchStyle` is its own local. SettingsInkShot calls only `new`,
  `Apply`, `Pop` (and checks `.new` / `.Pop` exist).
- **DevBridge / admin / Loadout / Equip**: no reference to CrosshairRig, NewStyle, CrosshairStyle or the Styles
  geometry. MatchHud and UIController mention the rig only in comments.
- After files: no reference to any removed name (only the specs' deliberate "is nil" / "not made" checks).

## Shared behaviour checked untouched (how)
| Behaviour | Check |
|---|---|
| Ink Form tilt of the crosshair and the arc | `Sim.step`'s tilt block unchanged (its diff is 2 removed writes in the gun-switch branch + a comment); `drawNew` / `drawArc` / `drawBubbles` byte-identical; `arcPlace` only takes the shift from `ARC_SHIFT` (same value as `_arcShift` on every New frame). Specs: the squid cases (CrosshairRig.spec I7 with the drawn spot, CrosshairNew.spec H8). |
| Arc share / low pulse / ghost / shine / refused | `drawArc` identical; `Arc` config identical (Low.PulseRate 9). |
| Bloom and kick | `Sim.step` / `Sim.shot` bloom and kick lines identical; Styles `PerDeg` / `Max` / `Kick` / `Kind` values identical (parsed). |
| Splat bursts and droplets | `spawnBurst` and `drawNew` identical; `New.Burst` / `New.Drops` identical. |
| Headshot gold flash | `Sim.hit` keeps `HitKind` -> `TintKind`; `Sim.tint` identical; Render's HitTint block identical; `HitTint` values identical. NewCrossHair's x1.7 headshot dot (`N.HeadAt`) identical. Spec: CrosshairRig.spec's D22 case now checks NewRing / NewDot / NewLineTL take #ffd23f on "head". |
| Sniper / RPG ticks | drawNew's tick block identical; `strokeScaled` identical; `New.Ticks`, `Motion.FullFlash(Grow)`, Explosive `ArmTime` / `UnloadedAlpha` identical. |
| Settings (Dot, Bar Length, RGB; Width / Stroke / Stroke T on the ticks) | `lookFrom`, `SettingKeys`, `DefaultLook`, `liveSettings`, `readSettings`, `edgeTransparency`, `settingsOn`, `sized`, `ApplySettings`, `BindSettings` identical; Render's `Back` / `BackT` / `BackColor` / `OW` identical; `Look` values identical. Specs: CrosshairSettings.spec cases moved onto NewCrossHair and its ticks. |
| The drawnRig box (TouchLayout) | The root is still the `CrosshairRig` Frame of the box. HudGeometry also counts hidden parts, but every never-drawn part sits at the same default 100 x 100 rect at the root's corner; the remaining NewCrossHair / arc / bubble parts already filled that rect, so the measured crosshair bounds of the live "New" template do not change. On a "Rig" box they can only shrink. |
| Structure | A block / bracket checker (strings and comments stripped; function / do / while / for / statement if / repeat against end / until, plus each end's indentation) passes on all 6 after files and on every before/ file; it fails a copy with one `end` or one `)` removed. An unused-local sweep finds nothing in the after files (`STYLE_ORDER` was the only one in the before rig). |

## Specs
Expected Hud/ count: **-2** (CrosshairSettings 21 -> 19). Renamed cases show as removed + added in the run lists.

**CrosshairRig.spec** (38 cases + 3 `test`, unchanged count). Header: + a dated stage 3 paragraph. New locals: `NEW`,
`SHIFT` (= New.ArcOffset), `DRAWN_CENTRE` (= ARC_CENTRE + SHIFT). hudCopy's comment: a "Rig" box draws NewCrossHair.
- Removed: none. Added: none.
- Renamed and retargeted:
  - "hides with the HUD's pose and shows again; the pose's scale reaches the rig" -> "... the pose's scale and kick
    leave NewCrossHair's size, its red tints it" (Scale stays 1; the 0.5 red on `Color` and NewLineTL).
  - "pops x1.12 when a reload ends (not with reduced motion)" -> "pops NewCrossHair's ring x1.12 when a reload ends (not
    with reduced motion); the root's scale stays" (`New.Ring` peak / rest = 1.12 ± 0.02; 1 with reduced motion).
  - "keeps the video's sizes, draws pure white parts over a 0.7 px edge at about 26 %, the sniper's brackets at 3.8" ->
    "draws NewCrossHair's charge ticks pure white over a 0.7 px edge at about 26 %; the navy look stays one switch away"
    (a charging sniper: NewTick1 white, NewTick1Back LOOK.Outline at Soft.Transparency, 2 x 0.7 px wider, 2.4 px thick).
  - "SoftEdge = false on the Crosshair box brings back the navy outline and the 2.8 brackets, live" -> "... the navy
    outline on the charge ticks, live".
  - "tints every part for each hit's hold, then eases back over its fade; the ticks and the gauge keep their colours" ->
    "tints every part for each hit's hold (a headshot gold: no hit ticks since 2026-10-28), then eases back over its
    fade; the gauge keeps its colours" (NewRing / NewDot / NewLineTL take each tint; warm-up 0.6 s).
  - "HitTint = false on the Crosshair box: only the ticks colour" -> "HitTint = false on the Crosshair box: no hit colour
    (2026-10-28: NewCrossHair has no ticks to colour instead)".
  - "sits at its Figma spot and crops the fill along the arc as SetGauge moves; the round end sits on the crop line" ->
    "sits at its drawn spot (the Figma arc + New.ArcOffset) and crops ..." (positions + SHIFT; crops unchanged).
- Same title, body changed:
  - "keeps the motion the plan measured: ..." (SwitchOut / SwitchIn / Rifle.Rest out; asserts 8 removed Motion keys, 5
    Rifle keys and `Look.Navy.SniperWidth` are nil).
  - "shows the gauge's share and fade as GameplayScreen sets them, and the low state" (counts the shown parts after
    0.6 s, past NewCrossHair's land, instead of 0.1 s).
  - "maps the Stroke Transparency setting onto the soft edge: ..." (NewTick1Back of a charging sniper).
  - "never cuts a stronger colour short with a weaker hit while it holds; ..." (the hit ticks' gold line out).
  - "I1", "I2", "I3", "I5", "I7" (drawn positions + SHIFT; bubble sides against DRAWN_CENTRE).
  - test "builds the rig in the live template's Crosshair, hides the old reticle and tank, and follows the gun in hand"
    (+ `New.On` on the "Rig" copy).
- Unchanged bodies (now drawing NewCrossHair): the class map, the first-shot cone, "builds its parts ...", "follows the
  gun in hand ...", "renders each class's states ...", the 5 tilt cases, the 3 arms cases, "marks hits, head hits and
  splats, and starts over on Reset", the 4 bubble cases, "draws the Figma Ink Arc ...", "is every box's gauge ...",
  "I4", "Reset starts the arc over ...", the Classic test and the GaugeStyle test.

**CrosshairNew.spec** (16 cases, the live-template one a skip without a template; unchanged count). Header rewritten (dated). bench's comment: the rig
reads neither mark.
- Renamed and retargeted:
  - "is switched by the box's CrosshairStyle = \"New\" and the module's NewStyle kill switch, live both ways" -> "is
    drawn on every box whatever its CrosshairStyle says, live; the module's old NewStyle attribute is ignored; no
    per-class part is made". A no-attribute box has NewCrossHair's parts at the bind and none of Rifle1 / Pistol1 / SMG1 /
    Sniper1 / Explosive1 / Shotgun1 / ExplosiveRing / ShotgunRing / Ticks1; `CrosshairRig.newStyleOn` is nil;
    "New" / "Rig" / "Classic" / "Something" set live keep NewCrossHair with no new land; `NewStyle = false` set on the
    live module (always restored) changes nothing.
  - "draws the ink arc at its drawn spot (Arc.Path + (19.91, 3.11)) only in New; the Rig keeps the 10-21 spot (H11)" ->
    "... on every box (H11; 2026-10-28: the Rig's 10-21 spot is gone)" (New, Rig and none alike).
  - "draws no hit ticks in New (the lines are the marker)" -> "draws no hit ticks on any box (the lines are the marker;
    2026-10-28: the Rig's ticks are gone)" (New and Rig; Ticks1 not even made).
  - describe "GameplayScreen with NewCrossHair (the template's attribute alone)" -> "GameplayScreen with NewCrossHair
    (\"Classic\" alone keeps the old reticle)"; its case "the live template follows its Crosshair's CrosshairStyle: ..." ->
    "the live template draws NewCrossHair unless its Crosshair says \"Classic\" (no rig: the old reticle)" (+ the skip's
    text). `checkNew` now asserts Rifle1 is not made.
- Unchanged: the config case and the other 11 rig cases.

**CrosshairSettings.spec** (21 -> 19). Header: + dated paragraph. `SETTLE = 0.6` (past the 0.44 s land): `settled()`
and the source bench settle that long. Out: `StarterGui`, `ScreenCloner`, `STYLES`, `DOT`, `LINE`, `stroke()`,
`templatesSaying()`.
- Removed:
  - "follows the template's CrosshairStyle: \"New\" = NewCrossHair, anything else the per-class rig; no template = \"New\""
  - "SetStyle on the per-class rig (a template saying \"Rig\") draws each class idle at once (no swing-in)"
- Renamed and retargeted:
  - "every class keeps CrosshairConfig's sizes, spots, white fronts and the default back layer (D23: ...)" -> "every
    class draws NewCrossHair at the design's spots and sizes in white; the charge ticks keep the default back layer
    (D23: the faint soft edge)"
  - "Dot scales every class's dot (x value / 3); 0 hides it and leaves the rest" -> "Dot scales NewCrossHair's dot for
    every class (x value / 3); 0 hides it and leaves the rest" (the old "keeps 1 design px" check is gone: the dot
    places with Scale)
  - "Bar Thickness scales every line and ring (x value / 3); 0 hides them and leaves the dot" -> "Bar Thickness scales
    the sniper's and the rocket's charge ticks (x value / 3); 0 hides them; the ring, dot and lines stay"
  - "Bar Length scales the cross bars outward (the gap stays); the other classes ignore it; 0 hides the bars" -> "Bar
    Length scales NewCrossHair's four lines for every class (x value / 8, about their spots); 0 hides them and leaves
    the ring and dot"
  - "Red / Green / Blue colour every class's fronts; the hostile red still mixes in; the back layer stays navy" -> "Red /
    Green / Blue colour NewCrossHair for every class; the hostile red still mixes in; the charge ticks fill in it over
    their dark back"
  - "Stroke off hides every navy back layer (rings and hit ticks too); Stroke Transparency sets theirs" -> "Stroke off
    hides the charge ticks' back layers (the sniper's and the rocket's); Stroke Transparency sets theirs"
  - "draws what the live HUD template's Crosshair says, idle and centred ..." -> "draws NewCrossHair idle and centred in
    a detached frame (Rifle by default, no bloom / tilt / gauge / land)" (+ asserts the holder carries no
    CrosshairStyle, Inspect has none, `matchStyle` / `FallbackStyle` are nil)
- Same title, body changed: "draws exactly the same parts with no settings, ..." (all three benches settle 0.6 s);
  "reads a source at once, ..." and "the switch: UseSettings = false ..." (NewDot's size and colour instead of Rifle5);
  "Apply changes only the keys given; ..." and "SetStyle on NewCrossHair ..." (no templates folder).
- Unchanged: the three fields / lookFrom cases, "draws every class through its states at the extremes ..." (settles
  longer through `settled()`), "binds no SettingsController ...", "Pop starts at x1.25 ...", "sizes the crosshair at
  match size ...".

## For the coordinator / the lead
1. **Push the six files together.** CrosshairSettings.spec asserts `matchStyle` / `FallbackStyle` are nil (new
   preview), CrosshairNew.spec asserts `newStyleOn` is nil and that NewStyle / CrosshairStyle are ignored (new rig),
   CrosshairRig.spec asserts the removed config keys are nil (new config).
2. **Before the push**, one look at the live module: `CrosshairRig:GetAttribute("NewStyle")` must not be `false`. If it
   is, the HUD shows the per-class rig today and would switch to NewCrossHair (visible). The stage 1 playtest saw
   NewOn true, so it should be unset. The template must still say CrosshairStyle "New" (STRIP.md: it does); with
   anything but "Classic" it now draws NewCrossHair anyway.
3. **The 10-27 polish rollback's crosshair half is gone** (the lead documents it). "Rig" and `NewStyle = false` draw
   NewCrossHair; only "Classic" changes the look (the old reticle, GameplayScreen). The template's `CrosshairNote`
   attribute (polish `template_v2.lua` :41) still says "Rig = the per-class rig": the template is the lead's.
4. **Playtest kit K6** (strip/playtest/kit.lua) searches `CrosshairHost` for "CrosshairRig" and reads `CrosshairStyle`
   off a "Crosshair" descendant. In SettingsInkShot's source the preview's holder is `Preview.CrosshairPreview`, a
   sibling of `Preview.CrosshairHost`, and after this stage it carries no CrosshairStyle. Its `Rig` / `NewParts` /
   `Style` may come back empty: search from the Preview frame (or SettingsScreen) for "CrosshairRig" instead and drop
   `Style`. I could not check what K6 returned at stage 1.
5. **Settings info texts that now describe nothing on any crosshair** (not mine; SettingsInkShot / InkShotLayout /
   SettingsLayout / SettingsConfig are another screen's):
   - InkShotLayout :139 Bar Thickness "Thickness of the crosshair's lines." (only the charge ticks);
   - InkShotLayout :140 Bar Length "Adjusts the length of the crosshair's bars." (scales each line picture: longer and
     thicker, about its centre);
   - InkShotLayout :146 Stroke "A dark outline around the crosshair, so it stays readable on bright ink." and :147
     Stroke Transparency "How see-through the outline is." (only the charge ticks' back layer);
   - SettingsLayout :160 / :161 / :165 / :166 hints (same four);
   - SettingsConfig :14-15 "the rig scales each style by setting / default".
6. **Optional comment-only hunks, not applied:**
   - GameplayScreen (its stage): :79-83 "one per weapon class (CrosshairConfig), the horizontal ink gauge under it" ->
     "NewCrossHair for every gun (CrosshairConfig.New), the ink arc beside it"; :1160-1161 "(a crosshair per weapon
     class, the ink gauge under it, the squid tilt)" -> "(NewCrossHair, the ink arc beside it, the squid tilt)";
     :2993-2994 "(no bubbles: the new gauge is an 8 px bar)" -> "(the rig's arc draws its own bubbles)"; :5168 "the
     class's kick" (still true); :5181 "hit-marker ticks (gold: heavy)" -> "the hit colour (gold: heavy)"; :5192 "the
     red splat ticks" -> "the splat's diamond and red".
   - TouchLayout.spec :300-305 "the per-class rig's few Offset parts can only measure larger" -> "the bubbles' few
     Offset parts can only measure larger".
   - HudPolish.spec :182-186 "the rig's horizontal gauge ... the 8 px bar has no room" (stale since stage 1) and its
     unused `CrosshairConfig` require (:18).

## Risks and things I could not check
1. **No compiler or spec run here.** Structural check passes (see above); Studio compile + the Hud/ and CrossPlatform/
   filters are the real check. Strict-mode points to watch: RigData / SimState / Draw lost fields (all their writes are
   gone with them); `ARC_SHIFT: Vector2 = NEW.ArcOffset` (`NEW` is `any`); `SetPose`'s now-unused `kick` parameter (at
   most a lint warning).
2. **The retargeted spec numbers are worked out by hand, frame by frame, not run.** The ones to watch:
   - Settle times: 0.6 s, past the 0.44 s land.
   - The ready pop: peak 1.11998 sampled at 1/240 s against 1.12 ± 0.02.
   - The ticks: 8 shown at Charge 0.5, 2.4 px thick, +1.4 px back layer.
   - The arc positions now include (19.91, 3.11), the same drawn spot CrosshairNew.spec already pins at (46.91, 0.11).
   - The rocket's re-arm ticks are still showing 0.1-0.14 s into the 0.3 s ArmTime.
   - The gauge case's shown-part count after the land: ring, dot, 4 lines and the 2 always-Visible `Art` labels of the
     ring halves, at both counts.
3. **Inspect().New before the first frame** is a table of starting values now, not nil. The kits and snippets read it
   after the HUD has drawn, and they tolerate either.
4. **The per-class look is gone for good.** Any box, preview or template that still says "Rig" or nothing (a
   restored backup, a draft) now shows NewCrossHair. Only "Classic" keeps an alternative (the old reticle). The live
   look does not change.
5. **The other helper's `Coins_*` edits** share `strip/stage3/edits`. Running `patch_stage.py stage3` with no names
   applies both sets; no file is touched by both.
