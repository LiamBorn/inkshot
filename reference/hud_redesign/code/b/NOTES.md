# Lane B — HudCallouts + AbilityBar (HUD redesign, 2026-10-11)

Everything is gated on the HUD ScreenGui attribute `Redesign == true`, read once when each module binds.
Without the attribute both modules behave exactly as the base (checked: the classic paths are untouched; the
existing specs pass against the new files, see "Verified").

## Files

| Local file | Studio path | Base sum | New sum (bytes) |
|---|---|---|---|
| `new/Client.Controllers.UIController.MatchHud.Screens.HudCallouts.lua` | `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.HudCallouts` | 1789713235 | **382289902** (63530) |
| `new/Client.Controllers.UIController.MatchHud.Screens.AbilityBar.lua` | `…MatchHud.Screens.AbilityBar` | 3998900689 | **611992985** (26748) |
| `specs/HudRedesignCallouts.spec.lua` | `ServerStorage.Tests.Hud["HudRedesignCallouts.spec"]` (new) | — | **2643324545** (26875) |

The live sources still matched the base sums when checked at the end of this session. Sums use the manifest's
`(h*31+byte) mod 2^32`.

**Install order:** both modules now `require(script.Parent.Parent.HudMotion)` at the top level (`core/HudMotion.lua`
→ `MatchHud.HudMotion`). Push HudMotion first or in the same batch. Without it both modules fail to load and the
whole MatchHud with them. The spec has to be created under a plain name and then renamed to `HudRedesignCallouts.spec`
(MCP sandbox limit).

## What changed (Redesign only)

### HudCallouts
- **Callout** (1 Minute / 30 Seconds / QUEST COMPLETE!): today's slide (0.45 of its width, ×0.6→1, Back 1.9, 0.38 s) is
  replaced by a kit **Panel landing** where it sits: ×0.6→1.04→1, turning in 4°, fading in. The words (`Label`, on
  their `SlamScale`) stay hidden until 0.16 s, then **stamp** from ×1.5 (`HudMotion.stamp`). It holds `CalloutHold`
  (2.6 s) once landed, then **dries** (`InkSplat.dry`: ×0.85 while fading, 0.64 s). The slot holds for 0.96 + 2.6 +
  0.64 = 4.2 s (was 3.28 s). All slot-sharing and priority rules are unchanged; they read `calloutIn/calloutOut`. The
  quest call-out's `QUEST_MAX` grows by the longer landing (+0.58 s), so its hold stays the same.
- **Countdown**: a Panel landing when "10" first shows. Every second the whole countdown punches ×1.1 (kit punch,
  PolishScale on `Countdown`) and the `Number` stamps from ×1.45 (its PolishScale; the `Ring`'s PolishScale stays 1).
  It turns red from 3 as today (the ring's tint). The number uses a runtime `RedGradient` UIGradient on `Number.Text`
  with the damage numbers' RedHit colours (253,182,186)→(251,71,84)→(235,15,35), rotation 90, white TextColor3. It is
  only created if the label has no UIGradient of its own; otherwise today's red applies. `Inspect().CountdownRed`
  counts the gradient too.
- **SpecialPrompt**: a Panel landing instead of the Back pop. It dries away (0.64 s). A line **cut short** by a more
  important one (e.g. GO! cut by the special) clears in today's `PROMPT_OUT` (0.18 s), so the special doesn't wait for
  a full dry. A used special's prompt dries normally (the mockup).
  - **Shine** while the special's prompt shows: `Pill.HudShine`, a runtime full-size white Frame (UICorner copied from
    the pill, `Archivable=false`, AnchorPoint 0.5). Its UIGradient has a transparency band: half-width 0.12, strength
    0.28. The band moves by `Offset` each frame.
  - Timing (`HudCallouts.promptShine(age)`): first sweep 0.6 s in, then every 2.0 s; each sweep takes 0.6 s
    (in-out sine) and goes from 2 band widths left of the pill to 2 past it.
  - No shine on other notes or under reduced motion.
- Landing and drying alpha go through `UI/Fade` (like the banner). Each part's look is captured at bind, written only
  when the amount changes, and written again when a hidden part shows. Parts with Rotation write the authored turn plus
  the landing's turn.
- Pure looks for specs: `HudCallouts.calloutLook(age, outAge?, reduced?)`, `countdownLook(landAge, secondAge,
  reduced?)`, `promptLook(age, outAge?, cut?, reduced?)` → `{Scale, Rotation, Alpha, Inner}`; `promptShine(age) →
  number?`.
- `Inspect()` adds `Redesign = true` and `PromptShine` (nil without the gate). `Destroy` forgets the Fade captures and
  removes the band and the gradient.
- The KillBanner is untouched.

### AbilityBar
- **One UIScale per button** under Redesign: the button's `UiFxScale`. This is UiFx's own name. `UiFx.Button` adopts a
  UIScale already named that, so the button keeps one UIScale whichever binds first. `Ui.pop` is never called on the
  button, which fixes the two-UIScale bug under the gate. To avoid fighting UiFx's hover/press tweens, the bar writes
  that scale only while its own motion changes it.
- **Presence**: `Motion:Pose("Ability1".."3", now)` is multiplied into each button's scale and its turn is added to the
  button's authored Rotation. `Pose("AbilityKey")` goes on the F cap (`Ability1Btn.KeyHint.Keycap`, its `HudPop`).
- **Ready** (Locked/Charging → Ready, never on the first bind from "Off"):
  - the icon turns white (as today);
  - punch ×1.12 at kit time;
  - one `HudMotion.Shine` over the Icon, 0.1 s after (0.6 s, Width 0.2, Strength 0.9).
  - Slot 1 only:
    - 5 white droplets (`InkSplat.Spray`; radius 0.465 of the plate's on-screen width = 70 px at 1080p with the ×0.85
      plates; Distance {0.2, 0.6}; Size {8, 15}; Medium 3, Low 0);
    - the F cap pops ×1.18 over 0.5 s real time (`HudMotion.kick`).
  - Slots 2-3 (which turn ready after each spawn lock) get the punch and the shine, like the mockup's `readyAll`.
- **Use** (slot 1: `SpecialReady` true→false while alive and shown, on consecutive frames):
  - press (`HudMotion.press` 0.93→1.06→1);
  - 0.04 s later a burst of the player's ink lands behind the plate: `InkBurst`, a runtime ImageLabel with
    `InkSplat.Art.Splats[1]`, ×1.35 the plate's width (square), one ZIndex under the button's lowest part, its own
    `InkScale`, driven by `InkSplat.burst`. It is tinted by a UIGradient `UiFx.ShadeSequence(InkColor, 0.12)`, as the
    preview's `shade(..., 0.12)` does; white when `InkColor` is nil;
  - the shade snaps full (today's Charging fill at charge 0).
- **Lock seconds**: each new value of `Seconds` stamps from ×1.45 on its `HudPop`, frame-stepped (no tween). The shade
  drain is unchanged.
- **Hidden** (map/HUD off): the droplets are cleared, because they live on the screen's layer and not in the bar.
- **Pure curves**: `AbilityBar.slotScale(pose, readyAge, usedAge, reduced?)`, `keyScale(pose, readyAge, reduced?)`,
  `secondsScale(age, reduced?)`.
- `Inspect()` adds `Redesign`, `Droplets` and, per slot, `Scale`, `Turn`, `KeyScale`, `SecondsScale`, `Shine` and
  `Burst` (nil or absent without the gate).
- New `:Destroy()` (MatchHud doesn't call it today; the screen clone takes the parts with it).
- Reduced motion: no movement. The pose is at rest, and there is no punch, press, stamp, pop, shine or droplets. The
  burst only flashes (the kit's reduced burst).

## What MatchHud must pass (helper C)
1. `AbilityBar.new(gui, { Motion = <the HudMotion instance MatchHud cues with :Intro / :Reland> })`. Without `Motion`
   the slots rest; everything else still works.
2. `abilities:Step({ ..., InkColor = <the local player's ink Color3> })`. If nil, the burst is white.
3. HudCallouts: nothing new.
4. Optional: `abilities:Destroy()` when the HUD screen is unbound.

## Item 9 (touch)
The draft `Drafts.GameplayHUDScreen_Redesign` (checked read-only in Studio):
- `Abilities.Size` is ×0.85 (0.2408 × 0.1369, bottom kept at y 1066), with no UIScale.
- `TouchSize` (0.1983, 0.1128) and `TouchPosition` (0.5, 0.77) are unchanged.

GameplayScreen's device layouts record the bound Size/Position (×0.85 on PC) and apply `TouchSize`/`TouchPosition` on
touch. AbilityBar never sizes the section. Every redesign size is relative to the plate: the burst in the button's
scale space, the droplet radius from the plate's AbsoluteSize. So the touch row keeps its old size and the effects
follow it. The SpecialPrompt keeps its `TouchPosition` and the redesign never writes its Position.

## Verified (Studio Edit mode, read-only)
- **Compile:** `loadstring` passes for both modules and the spec, served from 8872.
- **Harness:** a detached `Client:Clone()` (never parented), with the local HudCallouts/AbilityBar sources plus
  `core/HudMotion.lua` added as a detached ModuleScript. Modules load FreshRequire-style from those sources. Specs run
  through `TestKit.collect`. Nothing in the place was created or changed.
- **New spec:** 8/8 on the real `Drafts.GameplayHUDScreen_Redesign` (it appeared mid-session) and 8/8 on a detached
  copy of the live HUD with `Redesign=true`. With no redesigned template, all 8 skip with the reason.
- **Existing specs, classic path, new modules, live template:** HudPolish `HudCallouts >` 5/5 and HudScreens
  `AbilityBar >` 1/1.
- **Simulated swap** (a Redesign copy in place of the live HUD): HudScreens AbilityBar 1/1; HudPolish HudCallouts 3/5
  (below).

## HudPolish.spec after the swap
Read and confirmed by a simulated run. Its `hudCopy` clones the live `GameplayHUDScreen`, so after the swap it runs
the gated paths:
- KillFeats tests: pure. Unaffected.
- **"counts the last ten seconds down…"**: passes. `CountdownRed` includes the gradient, and the ring tint is unchanged.
- **"calls out 1 minute and 30 seconds…"**: passes. The call-out stays at home, so the "no slide" Position check holds.
- **"shows one feat at a time in the kill banner…"**: passes (the banner is untouched).
- **"prompts the ready special…"** FAILS at its last check, `Now = 5 → Prompt nil`. The used prompt now dries over
  0.64 s and is gone at 5.14. The 3.8 s check still passes thanks to the cut rule.
- **"gives the banner's slot to the 1 minute / 30 seconds call-out…"** FAILS at `Now = 5.95`. The call-out holds the
  slot until 6.80, so "1 Minute Left!" is still showing. The 30 s part fails at `Now = 33.5` the same way (slot free at
  34.30).

**Verified fix:** these 3 lines pass in BOTH modes (5/5 classic, 5/5 Redesign), so the change can land before the swap.

```
-callouts:Step({ Now = 5, Dt = 1 / 60 }, state({ SpecialReady = false }))
+callouts:Step({ Now = 5.2, Dt = 1 / 60 }, state({ SpecialReady = false }))
-callouts:Step({ Now = 5.95, Dt = 0.1 }, state({ Remaining = 56.55 }))
+callouts:Step({ Now = 6.85, Dt = 0.1 }, state({ Remaining = 55.65 }))
-callouts:Step({ Now = 33.5, Dt = 1 / 60 }, state({ Remaining = 26.5 }))
+callouts:Step({ Now = 34.35, Dt = 1 / 60 }, state({ Remaining = 25.65 }))
```

The alternative is `gui:SetAttribute("Redesign", nil)` in HudPolish's `hudCopy`, which keeps that spec on the
classic (rollback) path. HudScreens' AbilityBar test needs nothing.

## Decisions / assumptions
- **Use trigger** = `SpecialReady` true→false while alive, not the lock's start. SpecialService locks *when the
  special ends* (`lockFrom(record, now())` after the behaviour stops; `SpecialConfig.Lock`: "from the moment it ends").
  Waiting for the lock would delay the press by the special's whole duration. A death (Alive false that frame) is never
  a use.
- **Droplet layer**: droplets go on the Screen root's shared full-size `InkFx` layer (z 15, the one GameplayScreen and
  the banner use), not on a layer inside `Abilities`. The kit sizes droplets by the layer's height
  (`pixel = layer.AbsoluteSize.Y / 1080`), so a layer inside the 0.14-tall bar would shrink them to 1–2 px. In the
  mockup the sprays draw above the HUD as well.
- **Shine tilt**: the band leans about 10° on screen. This assumes UIGradient rotates in the frame's own 0..1 space, so
  the code sets about 1.2° on the 8.5:1 pill. If that assumption is wrong the band just stands almost upright.
- **Callout words**: they pop in at ×1.5 when their stamp starts (scale-hidden before, like the banner title). The
  mockup's 0.16 s alpha ramp on the words is skipped because the whole call-out shares one Fade.
- **Stamps** start at `from` on their very first frame. `HudMotion.stamp(0)` returns 1, which would flash the rest size
  for one frame, so a local `stamped()` handles age 0.
- **Ready effects** fire from the slot's state change. If the special becomes ready while the bar is hidden (map
  open), they play when it shows again, as today's pop does.

## Risks
- **Slot timing**: the call-out holds the banner slot about 0.9 s longer, so kill-feat lines wait longer behind it.
  Stale limits are relative to the slot freeing, so lines aren't dropped sooner.
- **UiFx hover vs motion**: if the cursor hovers or presses an ability plate *during* a punch, press or landing, UiFx's
  tween and the bar both write `UiFxScale` for a moment. At rest the bar doesn't write, so hover still works.
- **Fade vs screen transitions** (the known UiScreens issue): a call-out, countdown or prompt that is mid-fade when a
  HUD transition starts can have that partial transparency written back when the transition ends. The bar rewrites the
  look whenever the part re-shows after being hidden, and the HUD hiding hides these parts the same frame. The case
  left is a part that lands *during* a HUD show-fade after being hidden mid-fade: it can stay semi-transparent until
  its dry starts. That needs a death mid-call-out followed by the same part reappearing within the ~0.3 s show fade.
- **Key cap**: the F cap's single UIScale is now `HudPop`, owned by AbilityBar. A key-press "sink" for F (PLAN §2,
  KeyBar/keycaps, another lane) must move the cap or its shadow, or multiply into this same `HudPop`. It must not add
  a second UIScale.
- **No strict-mode analysis**: there is no luau-analyze on this Mac, so the `--!strict` typing was reviewed by hand.
  Studio's Script Analysis should be checked once the files are pushed.
