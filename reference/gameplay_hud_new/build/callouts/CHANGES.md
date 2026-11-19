# GameplayHUDNew build: callouts session (2026-10-16)

The three modules below are live in WIP: pushed in Edit mode, with no playtest. Each change is feature-detected, so the
parked templates (V1, the Redesign HUD and GameplayNew) keep today's behaviour. **The rollback is a template swap: no
code needs reverting.** Plan rows: PLAN.md §6 M12–M14 and §7 (Countdown, Call-outs, Incoming-damage indicator, Coins
feed), decisions D12, D20, D21. Motion: `preview/src/hud.js`, in real seconds at 1x.

## Checksums (`(h*31+byte) mod 2^32` over the whole Source)

| Script | Before (pulled 16:5x, matched the lead's) | After (pushed, verified) |
|---|---|---|
| `…MatchHud.Screens.HudCallouts` | 63968 / 161713358 | **96860 / 2276932097** |
| `…MatchHud.Screens.DamageArcs` | 19827 / 1440824670 | **25507 / 1420304607** |
| `…MatchHud.Screens.CombatTextScreen` | 58740 / 3258007675 | **60606 / 3775668863** |
| `ServerStorage.Tests.Hud.HudRedesignCallouts.spec` | 27020 / 597126514 | **53409 / 1453175552** |

Copies: `pull/` (as pulled), `before/` (the same files: the rollback sources), `after/` (pushed), `specs/` (spec work).
Tools: `server.py` (the 8866 bridge), `tools/seeded_run.lua` (runs specs against local files without touching the
place). Spec reports: `results/` (baseline / seeded / newspec2 / after).

## What changed

### HudCallouts: the countdown (M12)

- **Detection (per part):**
  - `Screen.Countdown` attribute `RingTint` is a Color3: the new look, in that tint.
  - No attribute, but the ScreenGui's `Layout == "GameplayHUDNew"`: the new look in the clock's red, #ff4b4b.
  - `RingTint = false`: the old look, even on the new layout.
- **The number:** `Number`, or the Figma import's `Count`. It can be a TextLabel or a designer text frame.
- **While it counts** (the live rule: the last 10 s, only while Live and not in overtime):
  - The ring (white art) is tinted the whole time.
  - The box stamps on (the kit's Stamp at half speed, ×1.6 → 1 in 0.36 s).
  - Every second the number stamps from ×1.6 (0.5 s) and the box pulses ×(1 + 0.08 e^(−7 s)).
  - From 3 the number turns pale red, #ffd0d0 (the preview's "hot").
- **At 0** (the count ran out; a clock that jumps back above 10 never bursts):
  - "0" shows, and the box grows to ×1.5 while it fades over 0.5 s.
  - A white ink ring (runtime `Screen.CountdownBurst`, Archivable = false) bursts out of it: InkSplat.burst at ×1.2,
    220/175 of the box, an 8/175 line.
  - Plus 10 white droplets at 1x.
- **Reduced motion:** fades only, with no burst ring or droplets.

### HudCallouts: the call-out (M13, D20)

- **Detection:** `Screen.Callout` has `Team` and `Rest` and **no `Label`**. Templates with `Label` keep every old path
  (Panel landing / slide, quest call-out).
- **New public method:** `HudCallouts:TeamCallout(word: string, ink: Color3?, rest: string, now: number)`.
  - On the new call-out:
    - The line is centred on the Callout frame. Its widths come from TextService: the FredokaOne line at the labels'
      height, which is what the labels' TextBounds read once drawn. The labels are widened to fit if needed.
    - The team word is right-aligned and ends one space before Rest, which is left-aligned.
    - The word's UIGradient becomes light → ink → dark (`HudCallouts.inkGradient(ink)`); its Shadow takes the ink 55 %
      darker.
    - The word stamps in (Stamp at 1x) over a translucent slime blob. The blob is `Callout.Blob` if the template has one;
      otherwise it is a runtime ImageLabel (Archivable = false, the white `InkSplat.Art.Splats[2]` tinted with the ink,
      42 % peak, 140 × 77 px, ×0.25 → 1.08 → 1, gone by 0.9 s).
    - 7 ink droplets fly off the blob (radius 80 px, at 1x).
    - The rest slides in 70 px from 0.06 s (0.3 s, outCubic) while it fades in.
    - It holds `CalloutHold` (2.6 s) **from its start**, then drips away (`CalloutDrip` 0.45 s: it falls 26 px while it
      fades). Roblox text can't stretch on one axis, so the preview's 1.3× vertical stretch is left out.
  - On a call-out with a `Label`: the whole line ("Magenta Took Your Flag!") shows in the Label.
  - On a screen without a call-out: the line goes to the notification pill.
  - It takes the slot like a time call-out: the latest call-out wins, and a quest call-out showing gives way and comes
    back afterwards.
- **The other call-outs on the new template** (1 Minute Left!, 30 Seconds Left!, QUEST COMPLETE!): the text shows in
  `Rest` alone, centred (TextXAlignment Center). Team is hidden and there is no blob. The same slide and drip.
- **Ink name helper:** TeamConfig only holds data and has no helper function, so `HudCallouts.inkName(teamId, palette?)`
  is exported. `palette` can be:
  - a TeamConfig palette, or its Id ("LimeMagenta");
  - the team's ink Color3 (the palette whose ink it is, including the colour-blind Sun / Sea);
  - nothing: TeamConfig.DefaultPaletteId.

  It returns "" when unknown. In MatchHud, `store:TeamName(teamId)` already returns the same name: Bindings reads the
  team folder's `DisplayName`, which TeamManager sets to `palette.Names[teamId]`. Use that first and `inkName` as the
  fallback.
- **New pure helpers for specs:** `calloutLine`, `newCalloutLook`, `newCountdownLook`, `inkGradient`.
- **New `Inspect()` fields:** `CountdownLook`, `CountdownRing`, `CountdownBurst`, `CalloutLook`, `CalloutTeam`,
  `CalloutRest`, `CalloutInk`.

### DamageArcs: the pink arc as drawn (M14, D21)

These attributes are on the Indicator (`IncomingShot.Indicator`) and are read when the arcs bind:
- **`NoTint = true`:** the art is never tinted with the attacker's ink (★A "exactly as drawn, for every shooter").
- **`JellyPop`:** on by default when `NoTint = true`. `false` turns it off; `true` turns it on for a tinted arrow too.
  - A new arc, or one fainter than 50 %, pops 0.55 → 1.08 (outQuart, 0.18 s) → 1 (0.2 s) **about the ring's centre**,
    so it comes out from the crosshair as in the preview.
  - It wobbles lightly: x × w and y ÷ w, with w = 1 + 0.07 sin(20 s) e^(−3 s).
  - A hit on an arc that is showing re-pops it from 0.9, at most once per pop (0.38 s). Steady fire therefore gives a
    gentle pulse, not a jitter.
  - Reduced motion: no pop.
- **`RingRadius`** (optional): design px (1080p) from the screen centre to the arrow's middle. The Figma frame puts it
  at **67.5** (IncomingShot centre y 472.5). Without it, the live ring is used (216 px).
- **Unchanged:** the ring angle, tracking, intensity (size 0.9–1.1, opacity), the 6 s linger at 80 %, and the fade when
  the shooter is splatted.
- **New pure helpers:** `DamageArcs.jelly(age, from?)`, `DamageArcs.indicatorStyle(indicator)`.
- **New `Inspect()` fields:** `Tinted`, `JellyPop`, `RingRadius`, and per row `Tint` (hex) and `Jelly` (current pop
  scale).

### CombatTextScreen: the PointsFeed switch (D12)

- **New method:** `CombatTextScreen:SetPointsFeedEnabled(enabled: boolean)`. The feed is on by default.
  - Off: OnKill / OnAssist draw nothing in PointsFeed (they only count `FeedSkipped`), and a feed that is showing goes at
    once.
  - Damage numbers are untouched.
- **Rollback without code:** set the attribute `PointsFeedOnHudNew = true` on the CombatTextScreen module. The feed then
  stays on whatever MatchHud asks; it is read at every event.
- **New `Inspect()` fields:** `FeedEnabled`, `FeedSkipped`.

## What the lead uses (MatchHud / the template)

| Need | Use |
|---|---|
| Countdown look | Nothing more to do: `Layout = "GameplayHUDNew"` on the ScreenGui is enough. Optional: `Screen.Countdown` attribute `RingTint` (Color3 #ff4b4b). `RingTint = false` gives the old look. The child must be named `Number` (`Count` also works) |
| CTF call-out | `screens.Callouts:TeamCallout(store:TeamName(teamId), store:TeamColor(teamId), "Took Your Flag!", now)`. If the name is "Alpha" / "Bravo" / "", fall back to `HudCallouts.inkName(teamId, store:TeamColor(teamId))` |
| Arc as drawn | The Indicator attribute `NoTint = true`. Also set `DW` / `DH` to the arc's design size: the import's IncomingShot is **302 × 77**; without them it is drawn at 218.5 × 72. Optional `RingRadius = 67.5` (the Figma spot; leave it out to keep the live 216 ring) and `JellyPop = false` to turn the pop off |
| "+5p" feed off | `screens.CombatText:SetPointsFeedEnabled(false)` when the bound HUD template's `Layout == "GameplayHUDNew"` (`true` otherwise, e.g. after a swap back) |

## Rollback

- **Template swap** (the plan's rollback): the parked templates have no `Layout = "GameplayHUDNew"`, no `RingTint`, a
  `Callout.Label` and an Indicator without `NoTint`, so all three modules draw exactly as before.
- **Per switch, without code:**
  - `Countdown.RingTint = false`: the old countdown.
  - `Indicator.NoTint = false` (or removing it): the arc tinted again, with no jelly.
  - `Indicator.JellyPop = false`: no jelly.
  - The CombatTextScreen module's `PointsFeedOnHudNew = true`: the "+5p" feed back.
- **Full code revert:** push `before/*.lua` back. Those checksums are in the "Before" column above.

## Specs

Filtered runs only, Edit mode, FreshRequire in `task.spawn`. Reports are in `results/`.

| Filter | Baseline (live, before) | Seeded (new modules) | After push (live) |
|---|---|---|---|
| Hud/HudRedesignCallouts | 8 / 0 | 18 / 0 (with the new spec) | **18 / 0** |
| Hud/HudPolish | 20 / 0 | 20 / 0 | 20 / 0 |
| Hud/HudOverlays | 11 / 0 | 11 / 0 | 11 / 0 |
| Hud/HudScreens | 40 / **1** | 40 / **1** | 40 / **1** |
| Hud/DeathFlow | 25 / 0 | 25 / 0 | 25 / 0 |
| Quests/QuestBurst | 13 / 0 | 13 / 0 | 13 / 0 |
| Quests/QuestToast | 11 / 0 | 11 / 0 | 11 / 0 |
| Data/KillRewards | 7 / 0 | 7 / 0 | 7 / 0 |
| Hud/HudData, Hud/Emote, UIKit/UiScreens | – | – | 12 / 0, 25 / 0, 15 / 0 |
| Hud/HudCues | – | – | 17 / **1** |

The two failures are not from these modules:
- **HudScreens:851**, "draws GameplayPolishing2.0 feed pills: names in team ink…". It expects the old pill colour. It
  failed in the baseline too, before any change of mine: the kill feed is GameplayScreen (feedborder's D25 dark pill).
- **HudCues:436**, "HudKeycaps (pure) > presses each cap with its action's keys and pad buttons". It comes from the
  Special moving to X (input session); the fix is in `build/input/for_lead/spec_hunks.md` (HudCues :434–438), for the
  lead.

**The 10 new cases in HudRedesignCallouts.spec** (they run on the lead's draft when it exists, else on the raw import
shaped like it: `Count` → `Number`, IncomingShot → Frame > `Indicator` with `NoTint`):
- the new countdown, end to end: tint, stamp, pulse, hot number, burst, no burst on a clock jump, overtime, cleanup;
- `RingTint` override / `false`;
- TeamCallout: text, gradient, centred layout, first-frame stamp and slide, 7 droplets, blob at 0.2 s, landed, hold,
  drip halfway, gone, blob destroyed;
- the time call-out centred in Rest, then the quest call-out in Rest, then a team call-out;
- TeamCallout on the Label template (old path);
- `inkName`;
- the NoTint arc: never tinted, pops from 0.55 at 0.55 R, the peak, settled, the re-pop from 0.9 without a restart, the
  live linger / splatted fade;
- `RingRadius` + `JellyPop = false`, and the old tinted arrow;
- the `jelly` curve;
- `SetPointsFeedEnabled` + the `PointsFeedOnHudNew` override. The test sets the attribute on the real module and
  restores it in all cases.

Not verified: how it looks on screen in a playtest (the lead's playtest), and the lead's final template: specs ran on the
raw import reshaped.

## Re-run on the lead's draft (2026-10-16, later)

The lead's `StarterGui.UI.Drafts.GameplayHUDScreen_HUDNew` now exists (`Layout = "GameplayHUDNew"`, `Redesign = true`).
Its parts match what the code detects:
- `Countdown.Number` (designer text frame) + `Ring` (white art, #D8FFCA);
- `Callout.Team` / `Rest` (text frames, the UIGradient on Team's Text, no `Label`);
- `IncomingShot` (Frame) > `Indicator` with `NoTint = true`.

My scripts were unchanged since the push (checksums re-read). The specs now use the draft directly (`results/draft*.txt`):

| Filter | Result |
|---|---|
| Hud/HudRedesignCallouts | **18 / 0** |
| Hud/HudOverlays | 11 / 0 |
| Hud/HudPolish | 20 / 0 |
| Hud/HudScreens | 40 / 1 (the same pre-existing kill-feed pill colour, :851) |

The countdown needs **no attribute**: the ScreenGui's `Layout = "GameplayHUDNew"` turns the look on (`RingTint` stays
optional, `RingTint = false` turns it off).

Still open on the draft: the Indicator has no `DW` / `DH`, so the arc is drawn at the old arrow's 218.5 × 72. Set
`DW = 302`, `DH = 77` (its IncomingShot frame) to draw it at its Figma size. `RingRadius = 67.5` is optional: the Figma
spot; without it the arc sits on the live 216 px ring.

## Spec fix after the swap (2026-10-16, evening)

The lead swapped the HUD: `StarterGui.UI.GameplayHUDScreen` now has `Layout = "GameplayHUDNew"`, and its
`Screen.IncomingShot.Indicator` carries `NoTint = true`, `DW = 302`, `DH = 77`, `RingRadius = 67.5`. One case,
`HudRedesignCallouts.spec:971` ("NoTint: the pink arc as drawn … pops 0.55 -> 1.08 -> 1 about the ring's centre"),
assumed the live 216 px ring and failed: expected 0.28, got 0.43125.

| Script | Before (re-pulled, = my push) | After (pushed, verified) |
|---|---|---|
| `ServerStorage.Tests.Hud.HudRedesignCallouts.spec` | 53409 / 1453175552 | **54561 / 506272694** |

Spec-only change; no game code changed. The three modules are still at 96860 / 2276932097, 25507 / 1420304607 and
60606 / 3775668863.
- **The NoTint arc case** reads the Indicator it binds:
  - its ring from `RingRadius` (`DamageArcs.indicatorStyle`), else the live 216 ring;
  - its drawn size from `DW` / `DH` (`DamageArcs.indicatorSize`). New check: the arc starts at 0.55 of that size.
  - `Inspect().RingRadius` must match the attribute.
  - If a template ever sets `JellyPop = false`, the case switches it back on for its own copy, since it tests the pop
    itself.
- **The countdown case** expects the template's `RingTint` when it sets one (else #ff4b4b).
- **The call-out case** only expects the blob to be destroyed when it was the runtime one (a template-owned
  `Callout.Blob` stays).

**Result:** `Hud/HudRedesignCallouts` passes **18 / 0** on the live template, both seeded before the push
(`results/live_seeded*.txt`) and live after it (`results/live_after.txt`). I waited for two of the lead's playtests to
finish before touching Studio.
