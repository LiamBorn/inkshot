# inv-ink: InventoryInk + InventoryFx (FinalInventory build, 2026-11-04)

Session: inv-ink, one of five build sessions under `reference/final_inventory/build/CONTRACT.md` (§4.2 / §4.3). The user,
2026-11-04: "Look at the entire plan and implement it into Studio … Make sure all the features that are from the plan
are working with Studio", then "Open up multiple chats/worktrees to speed up the process".

## What is in Studio

Both are NEW ModuleScripts (no "before" copies: nothing existed at these paths). Pushed through the contract's staged
recipe (HttpService can't reach localhost today): `multi_edit` into `ServerStorage.InvStage.invink_<Name>`, checksum +
`loadstring` check, `ScriptEditorService:UpdateSourceAsync` into a new ModuleScript, re-checksum, stage destroyed.
Checksum = `(h * 31 + byte) mod 2^32` over the UTF-8 bytes.

| Studio path | Local copy | bytes | checksum |
|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryInk` | `InventoryInk.lua` | 43885 | 3941180375 (v2, 23:08Z; v1 was 43437 / 3008083163, 22:41Z) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryFx` | `InventoryFx.lua` | 38817 | 3793533977 (22:45Z) |
| `ServerStorage.Tests.Inventory.InventoryInk.spec` | `InventoryInk.spec.lua` | 22885 | 181947843 (created 23:10Z) |
| `ServerStorage.Tests.Inventory.InventoryFx.spec` | `InventoryFx.spec.lua` | 17125 | 3027989898 (created ~23:35Z, after Studio froze 23:14–23:29Z) |

v2 of InventoryInk went in as a 3-hunk `multi_edit` (checksum 43437 / 3008083163 checked first): the header note, the
burst hold, and the Flash-as-panel sizing (see "Checked on the real template").

Nothing else was touched: not `Client.UI.InkSplat`, not `InventoryController`, `UiScreens`, `SoonBubble` or any template.
Both modules read `InventoryController.InventoryMotion` (the lead's; 17016 / 3793594840 at push time) and require
`Client.UI.InkSplat`; InventoryFx also reads `Client.UI.SoonBubble`'s look constants (pcall'd, with today's values as
the fallback).

## InventoryInk (PLAN §5a, I1-I10) — the shape of FinalSettings' SettingsInk

The user's rule (Settings 11-02, Missions 11-04): a button's splat lands at its LEFT end, ONLY on a click, in the
button's OWN colour. There is no hover / focus call at all.

- `InventoryInk.new(Board.FlyLayer, { Size = 0.6, Tier?, Pixel?, Seed? })`
- `ink:Press(btn, color?, { Drops?, Hold?, Held?, Splat? })` — the button's own `Splat` child (the template places it at
  the left end) shows in `color` (default its own), lands (kit Stamp: ×1.6 → ×0.96 → ×1, turning in, at TimeScale 4),
  throws droplets from its centre (6 → 5 at the knob; tier: High all / Medium 60 % / Low none), holds 0.35 s, dries
  0.20 s Quad In (×0.85 + fade), hides and puts the template back (colour, rotation, transparency). Open1-3 default to
  Held + 10 drops (8 at the knob) until `ink:Release(btn)`. A Splat VISIBLE at rest (the X's) lands again (+ drops) and
  stays. A square button ("+") bursts its Splat (the preview's makeFx.press). No Splat child: a kit-art splat in a
  runtime holder just under the button at its left end (1.43 × h, 7.5 % in, −9°; square: centred ×2.2); nothing on
  anything taller than 150 design px (cards).
- `ink:Stamp(splat, { Drops?, Color?, Delay? })` — I2 count splats / I5 the X: shows it and lands it ITSELF (UIScale
  "InkLand" + Rotation offset only, never its transparency — the card / pop-up fades own that).
- `ink:OpenFlash(Popup.Box, plate, face, Popup.Flash)` — I1: Ink1 (plate colour, +0.02 s) and Ink2 (face colour,
  +0.22 s, ×0.94, turned 180°, above Ink1) land under the Box (Panel preset), (1 + 0.6 Size) × (1 + 0.8 Size) = 1.36 ×
  1.48 of it (sized in the Flash frame's scale units, so they ride the pop-up's grow), hold 0.25 and fade 0.40 kit s.
  Missing Ink1 / Ink2 are made at runtime (non-archivable, destroyed with the ink).
- `ink:Dot(target, color?, drops?, reach?)` — I7 / I9: a Dot-preset plop at the target's size just under it (peeks
  out ×1.15 while it lands) + 3 droplets (2 at the knob) from 0.35 × its size (a target named "Icon": 0.6, the preview's).
- `ink:Dry(target, opts?)` — I8: ×0.85 + fade 0.30 Quad In, then hidden with its look put back; `ink:Dry(Popup.Flash)`
  dries the flash (0.20 Quad In, M8).
- `ink:Release(btn, { Now? })`, `ink:Close(seconds? = 0.45)` (I10: every click splat, the held amount, the flash, dots
  and droplets dry within the screen's close; staying splats settle at rest), `ink:Step(dt) -> busy`, `IsBusy`,
  `Count`, `Inspect` {Clock, Splats, Holders, Drops, Pool, Clicks, Stamps, Dries, Held, Flash, Size, InkFx, Busy},
  `Clear`, `Destroy`.
- Deterministic: its own clock moves only with `Step(dt)` and only while something is live; nothing connects to
  anything. `InventoryMotion.InkFx = false` → no ink (Stamp only shows the splat at rest).

## InventoryFx (PLAN §5b) — Step-driven

- `InventoryFx.new({ Layer = Board.FlyLayer, Pixel?, Format? })`
- `fx:Bump(obj, peak?, time?)` E3 — 1 → peak → 1 (sin(π q), q Quad Out; default T.Pop 1.08 / 0.22 s) on a UIScale
  "FxBump" (or Size when the object already wears a UIScale), put back.
- `fx:Deny(target)` E5 — Position X ±7 design px, 3 swings, dying out over 0.25 s (MinimalKit K9's shape), in the
  parent's scale units (no double scaling under a UIScale), re-based if the screen moves it mid-shake; the Art (or the
  target's own image) flicks grey #9a9a9a and back over 0.15 s; both put back.
- `fx:Roll(labelOrHolder, fromText, toText, { Rise? })` E6 — the label gets `toText` at once and hides; two runtime
  copies in a clipping frame at its box roll (old up and out, new in; 0.18 Cubic Out; 20 design px for a count label,
  22 for a button's), then the label shows again at 0.20 s. Same text, or an auto-layout parent: the text just changes.
- `fx:CountUp(label, from, to, { Icon?, Format?, Bump? })` E7 — commas, 0.60 Cubic Out; the number bumps ×1.08 and the
  icon ×1.18, twice (0.16 Quad Out at 0 and +0.45); a second count starts from what it shows.
- `fx:Gain(label, text)` E7 — the hidden "+N" label shows, rises 22 design px (Cubic Out of a linear 0.9 s), in by 1/6,
  out after 60 %, then hides; position, text and stroke transparency put back.
- `fx:Spin(spinner, on, { Label? })` E11 — +0.06 the ring fades in (0.12 Quad Out) and turns 540°/s while its sibling
  "Label" fades out; off: back, then the ring hides with its rotation / transparency put back.
- `fx:Soon(btn, { Text?, Side?, Shake? })` — the lobby's SoonBubble look and timing (±10° shake 0.45 s at 14 Hz; dark
  pill + tail, yellow FredokaOne "Soon!"; lands at the kit's Dot ×2.4 pace, dries 1.35 s after), built and stepped
  here; below a button in the layer's top 22 % (the coin / gem "+"), above otherwise; kept on screen (pill slides,
  tail keeps pointing at the button); all in scale units.
- `fx:Step(dt) -> busy`, `IsBusy`, `Count`, `Inspect` {Clock, Bumps, Denies, Rolls, Counts, Gains, Spins, Soons, Busy},
  `Clear`, `Destroy`; pure helpers `InventoryFx.commas`, `soonPose`, `soonShake`, `soonEnd`, `denyShake`.

## Property ownership (agreed with inv-binder)

- Click Splats (hidden at rest): Visible, ImageColor3, ImageTransparency, Rotation, the "InkLand" UIScale — the ink's.
- Count.Splat / CloseBtn.Splat: scale + rotation only while landing; transparency stays the binder's (except during
  ink:Dry, which then hides it).
- Popup.Flash.Ink1 / Ink2: entirely the ink's (the binder's pop-up fade skips them, or Step runs after it).
- Roll / CountUp: the label's Text; Gain: Text, Visible, Position, transparency; Deny: Position offset + the art colour;
  Spin: spinner Visible / ImageTransparency / Rotation + its label's TextTransparency; Soon: the button's Rotation.

## Verification

- Stage smoke runs (Edit, code-built board in an unparented 800 × 600 ScreenGui, FreshRequire, fake `script`): press →
  ×1.6 / −37° (−31 − 6), 5 drops; t 0.30 ×0.96; t 0.40 drying (0.0625); t 0.60 hidden, InkLand gone, −31° back. Open1
  held 2 s then Release → hidden in 0.21 s; X re-land stays; "+" burst ×1 / 0.1 at 0.32 s; fallback holder; InkFx off →
  nothing. Stamp + Delay hidden through the delay; Dry 0.9625 / 0.25 at 0.15 s; OpenFlash 1.360 × 1.480 of the Box,
  Ink2 1.278, centred; Dot holders; Close → nothing left at 0.46 s; Clear.
- Fx: bump 1.147 at 0.05 s; deny 0.41 px at 0.04 s, colour mid-flick, all put back; roll positions −0.040 / 0.577 at
  0.09 s; count-up 134,584 → 136,211, "+2,500" rising, icon bumps twice; spinner hidden through 0.06, ×540°/s, label
  back; Soon below the "+" (y 58 > 48) and above SHOP, both centred, gone after 2.3 s.
- Specs: see below (filtered runs only; the full suite and playtests are the lead's).

## Specs

Created with `multi_edit` under plain names, compile-checked, renamed to `X.spec` (never the full suite: filtered runs
through FreshRequire, `RunDetailed({ Filter = ... })`). Results from Studio's log (`[FLog::CreatorOutput]`; its clock
ran ~14 min behind after the 23:14Z freeze):

| Filter | Result |
|---|---|
| `Inventory/InventoryInk` | **23 passed, 0 failed, 0 skipped** |
| `Inventory/InventoryFx` | **13 passed, 0 failed, 0 skipped** |

What they cover: InventoryInk — set-up (TimeScale 4, Size 0.6, the four button colours, no hover / focus / flick API,
idle does nothing); a click lands the button's own Splat at its spot in the given colour (×1.6 → ×0.96, the Stamp turn),
5 / 3 / 0 droplets by tier, holds 0.35 s, dries 0.20 s Quad In, hides and puts colour / rotation / transparency back;
a re-press restarts; Open xN holds (8 drops) until Release (or Release Now); the X re-lands and stays; the "+" bursts and
is not cut short by the hold; the kit fallback at the left end (1.43 × h, 7.5 % in), nothing on a card; Stamp with a
delay; a stamp never writes transparency; Dry ×0.85 + fade; OpenFlash 1.36 × 1.48, Ink2 0.94 above Ink1, 0 / 180°,
timings, and sized from the Flash frame when it is the panel inside the Box; Dry(Flash) and runtime-made inks; Dot
holders + droplets; Close within 0.45 s with staying splats left at rest; InkFx = false; Clear / Destroy; a destroyed
button. InventoryFx — the plan's numbers and SoonBubble's pose / shake / end time match; bump (own UIScale or Size);
deny (≤ 7 design px, 5 crossings, put back, re-based when moved, grey flick); roll (20 / 22 design px, clip, strokes,
no roll for the same text or an auto-layout parent); count-up with commas and the double icon bump; a second count
starting from the shown number; "+N" rise / fade / put back; spinner delay, fade, 540°/s, label back; Soon below the top
"+" and above SHOP, centred, gone by its end, one bubble per button, own rotation kept; Clear / Destroy.

## Checked on the real template (read-only clone of Drafts.InventoryScreen_Final, unparented, 22:56Z)

The importer's §3 tree matches what the modules expect: every button wears its `Pose` UIScale and a `Splat` child with
no UIScale (so "InkLand" goes on the Splat), CloseBtn.Splat is visible at rest (stamp path), PlusBtn / Gems PlusBtn are
square (burst path, their Splats 1.32 × the button = the preview's 2.2 × 0.6), BACK / SHOP Splats 1.43 × h at −9°.
Presses, held Open1, X re-land, card Count.Splat stamp + dot, "Soon!" under the coin "+" (centred, below it), deny,
roll, spinner, count-up and "+2,500" all ran on the real parts. Two fixes came out of it (pushed as v2, below):

1. **The flash measured the wrong box.** `Popup.Box` is the panel PLUS its baked 35 % shadow (661 × 334 design px; its
   `Panel` attribute marks the 635.52 × 308.16 panel inside), while `Popup.Flash` is exactly the panel. Sized from the
   Box, Ink1 came out 1.415 × 1.604 of the panel instead of the preview's 1.36 × 1.48. Now: when the Flash frame sits
   inside the Box, the flash is sized from the Flash frame (the panel); otherwise from the Box, as before.
2. **The "+" burst was cut short** by a click's 0.35 s hold + 0.20 s dry; the preview's "+" burst fades by itself over
   its 1.6 s. A burst press now holds until its burst ends.

## Gotchas met

- Luau "Ambiguous syntax" on a line starting with `(x :: any).Prop = …` right after a call statement (InventoryFx line
  453 in the first stage): use a typed local instead. The stage's `loadstring` check caught it before any apply.
- The app restarted twice mid-push (studio id changed to b278d768-…); the staged copy survived and was re-checked by
  checksum before applying.
- **My mistake, 23:22:16Z:** after the third restart I `rm -r`'d `.push_lock` believing it was still mine; it had been
  re-taken by inv-binder at 23:19:35Z. inv-layout's queue took it a second later, so the two overlapped (different
  targets; Studio was disconnected at the time). I told inv-binder, inv-layout and the lead at once. Rule from now on:
  read `.push_lock/owner` and release only when it names inv-ink.
