# Crosshair settings + live preview (settings-crosshair session, 2026-10-15)

Part of the InkShot Settings build (plan `reference/settings_inkshot/PLAN.md` §5.3, decisions D5 ★A / D6 ★A; contract
`../CONTRACT.md`). The 8 crosshair fields the coordinator added to `SettingsConfig` now restyle the real match crosshair,
and the Settings panel gets a live preview that draws the same rig. Everything is in the **WIP** place, Edit mode only;
no playtest was started or stopped.

## What changed in Studio

| Script | Before | After | How |
|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.CrosshairRig` | 765112847 (33060 B) | **3424276879** (44326 B) | 39 `multi_edit` hunks in 3 calls (32 + 1 + 6); `tools/rig_hunks.py` rebuilds the same file from `before/` (checksum-verified) |
| `…MatchHud.Screens.CrosshairPreview` (NEW ModuleScript) | – | **379652745** | created with `multi_edit`, source pushed (own script) |
| `ServerStorage.Tests.Hud.CrosshairSettings.spec` (NEW) | – | **558299207** | created as `CrosshairSettings`, source pushed, renamed |
| attribute `UseSettings = true` on the CrosshairRig ModuleScript (NEW) | – | – | the switch, visible in Properties |

Not touched: SettingsConfig, Types.Player, SettingsLayout, the InputCamera/Settings spec, CrosshairConfig, GameplayScreen,
MatchHud, the HUD template. Checksums are `(h*31+byte) mod 2^32`. Copies: `before/` (CrosshairRig 765112847, its spec
1812914437), `after/` (the three scripts above). `received/` holds read-only pulls (GameplayScreen 1259179625,
GameplayNew 1130232151, SettingsController 1723198352, CrosshairConfig 2690684550) used for reading only.

## How the settings map onto the rig

`CrosshairRig.lookFrom(values)` turns the 8 fields into a look (pure; clamped into SettingsConfig's ranges, junk = the
default; a local FALLBACK keeps today's look if a field ever goes missing from SettingsConfig):

| Setting | Effect on every class (shapes kept) |
|---|---|
| `CrosshairDot` (3) | every class's dot × value / 3 (Rifle / Pistol / SMG / Explosive / Shotgun 2.7, Sniper 3.4 at the default) |
| `CrosshairWidth` (3) | every line and ring width × value / 3: cross bars, SMG arcs, sniper brackets **and** its charge ticks (RingWidth), the rocket ring, notches and dashes, the shotgun ring and ticks. A thicker shotgun ring pushes its 4 ticks out by the extra width (the same gap). |
| `CrosshairLength` (8) | Rifle / Pistol bars × value / 8; the bars **grow outward** (their inner end, the gap, stays where it is today). The other 4 classes have no bars and ignore it. |
| `CrosshairR/G/B` (255) | the base colour that replaces `Look.White` on every front part (dot, lines, rings, sniper charge ticks). The enemy-hover red (`Look.Hostile`) and the splat red still lerp from it; the sniper's gold full-charge flash too. |
| `CrosshairOutline` (on) | off = every navy back layer hidden (bars, dots, arcs, rings, and the hit ticks) |
| `CrosshairOutlineT` (0.2) | the back layers' transparency at full alpha (was the constant `Look.OutlineTransparency` 0.2) |

- **0 hides that part** (Dot 0 = no dot, Bar Thickness 0 = no lines or rings, Bar Length 0 = no cross bars).
- **Whole-px floor:** Frame offsets are whole px in Roblox (UDim offsets truncate: today's 2.7 px bars already draw as 2).
  So a *changed* size keeps at least 1 design px (Dot 1 / Bar 1 would otherwise draw nothing). The default sizes
  (factor exactly 1) are untouched.
- Unchanged on purpose: the hit-marker ticks keep their sizes and white / gold / red (they follow only the Stroke
  setting); the ink gauge (drop + bar) keeps its own look and outline; motion, bloom, tilt, kicks.
- **At the defaults the rig is bit-identical to before**: the old source (in a scratch module) and the new live module
  were driven side by side through every gun and state (bloom, shots, hostile, squid tilt both ways, sniper charge and
  zoom, rocket unloaded / reload, hit / head / kill ticks, gauge, pose, reduced motion, still frames): **692,048 property
  comparisons over 6,216 frames, 0 differences**, both with no settings and with every default applied explicitly.

## Where the values come from

- `CrosshairRig.new(crosshair, options?)` — `options.Settings`: a source with `GetValue(key)` + `Changed(key, value)`;
  **nil** (GameplayScreen's call, unchanged) = the client's `SettingsController` when the game is running on a client
  (none in Edit mode, so specs and Edit previews draw the defaults); **false** = none (ApplySettings only).
- A bound rig reads the 8 values at once and re-reads them on every `Changed` of a Crosshair key, so the match crosshair
  follows the panel live; the connection is dropped on `Destroy`.
- New rig API: `ApplySettings(values?)`, `BindSettings(source)`, `SetBoxSize(px?)` (the preview's own size), Inspect()
  gains `Look`; statics `lookFrom`, `SettingKeys`, `DefaultLook`, `liveSettings`, `readSettings`; `StepInput.Style`
  forces a class (the preview).

## The preview API (for the coordinator's binder)

**Path:** `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.CrosshairPreview`
(`require(<Controllers>.UIController.MatchHud.Screens.CrosshairPreview)`)

```lua
local preview = CrosshairPreview.new(previewFrame, { Style = "Rifle" })  -- the Figma "Preview" box (885:591)
preview:Apply({ CrosshairDot = 5 })   -- every slider change: only the keys given change (cheap: changed props only)
preview:Apply()                        -- re-read all 8 from SettingsController (e.g. after RESET ALL)
preview:Pop()                          -- x1.25 -> 1 over 0.18 s (UIScale "PreviewPop" on its holder)
preview:SetStyle("Sniper")             -- optional: Rifle / SMG / Sniper / Explosive / Shotgun / Pistol
preview:Destroy()
```

- It builds a holder Frame `CrosshairPreview` (fills the frame, centred, ZIndex = frame's + 1 or `opts.ZIndex`) and the
  real rig inside it, idle: no bloom, hostile, tilt, gauge or swing-in.
- It follows `SettingsController.Changed` by itself in a running client (so `Apply` is only needed for values the
  panel hasn't `Set` yet, e.g. while dragging). `opts.Settings = false` = no source (Edit-mode previews: the defaults
  plus whatever `Apply` gives).
- **Size:** the crosshair draws at **match size**: the rig's 200-px design box = 200 / 269.76 of the frame's height (the
  Figma Preview box is 395.52 × 269.76 design px). Pass the Preview box itself; for another frame pass
  `opts.DesignHeight` (its height in design px). `opts.Scale` multiplies on top. UIScales on the frame or its
  ancestors (a scaled panel, the M11 ×1.08 ease-in) are divided out, so the crosshair isn't scaled twice; a resized
  frame redraws by itself. The sniper's brackets reach ±97 design px, so keep the box ≥ ~210 design px wide.
- The rig's `UseSettings` switch applies to the preview too (off = today's look whatever the sliders say).

## Rollback

- **Switch (instant, no code change):** attribute `UseSettings = false` on the CrosshairRig ModuleScript → every rig and
  the preview draw today's fixed look and ignore the settings (new rigs; a running match's rig changes on the next
  setting change). `UseSettings = false` on a HUD template's `Crosshair` box does the same for that screen only.
- `CrosshairStyle = "Classic"` on the template's Crosshair is still the rollback to the old Reticle + InkTank.
- **Full:** `tools/rollback.lua` (serve `before/` on 8857 first; it refuses if CrosshairRig's checksum isn't
  3424276879): restores CrosshairRig 765112847, removes the attribute, CrosshairPreview and the spec. Remove the panel
  binder's use of CrosshairPreview first.

## Specs (filtered runs, Edit mode, Studio drawing)

| Filter | Result |
|---|---|
| `Hud/CrosshairSettings` (NEW, 19 tests) | **19 passed, 0 failed, 0 skipped** |
| `Hud/CrosshairRig` (unchanged spec) | **21 passed, 0 failed, 0 skipped** (after each push) |
| `Hud/HudPolish` | 20 passed, 0 failed |
| `Hud/HudRedesignAim` | 11 passed, 0 failed |
| `Hud/HudScreens` | 39 passed, 0 failed |

`Hud/CrosshairSettings` pins: the 8 fields and their defaults / ranges; `lookFrom` (defaults, scaling, clamping, junk,
colour rounding); at the defaults every class draws CrosshairConfig's numbers and exactly the same parts with no
settings, every default applied, or a source at its defaults; Dot / Bar Thickness / Bar Length per class (0 hides, the
1-px floor, the gap kept, other classes ignore Length); colour + hostile mix + navy backs + sniper ticks; Stroke off /
transparency (rings and hit ticks too); extremes (all 0 / all max) through every state; following a source and letting
go on Destroy; no SettingsController in Edit mode; the UseSettings switch (and that the place's module switch is on);
the preview idle + centred, Apply merging, Changed following, Apply() re-read, SetStyle for every class, Pop, sizing
maths (`boxFor`, `uiScaleOf`), Destroy.

Visual check (Edit mode, a temporary non-archivable SurfaceGui, removed): all 6 classes through the preview at the
defaults, Dot 6 / Bar 5 / Len 16 green, Dot 1 / Bar 1 / Len 4 pink without stroke, Dot 0 / Bar 8 / Len 30 yellow at
stroke 0.7: shapes kept, gap kept, colours and strokes as set.

## Live checks owed (a playtest only the coordinator runs)

1. In a match: change Dot / Bar Thickness / Bar Length / colour / Stroke in the Settings panel and see the HUD crosshair
   follow at once (the rig binds `SettingsController.Changed`), for at least the Rifle and one ring class.
2. The settings survive a rejoin (saved by SettingsController → DataService; the coordinator's schema work).
3. Enemy hover still turns a custom-coloured crosshair red; a splat still flashes red; the sniper's gold flash.
4. The panel preview in the lobby (no character) and in a match: centred in the Preview box at match size, `Pop` on
   change, no double scaling while the panel eases in.
5. `UseSettings = false` on the CrosshairRig module before a match → today's look with non-default settings saved.
6. No `[GameplayScreen] CrosshairRig:… failed` warnings in the console (rigCall would drop to the classic crosshair).

## Notes

- Tools: `tools/server.py` (127.0.0.1:8857 bridge, this folder only), `tools/cs.py` (checksums), `tools/rig_hunks.py`
  (the hunks, the export one folded into H6; `new/rig_hunks.json` is the multi_edit form), `tools/rollback.lua`.
- A user-facing detail worth knowing: a red-ish custom colour makes the enemy-hover red hard to tell apart (it still
  lerps to `Look.Hostile`); not changed.
- Strict-mode typing was not run through Script Analysis; the code compiles (`loadstring`) and every spec above passes.
