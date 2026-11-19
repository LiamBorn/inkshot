# Lane C: MatchHud wiring, cues, key caps, HudMotion spec (2026-10-11)

## Files

| File | Goes to | len / sum |
|---|---|---|
| `new/Client.Controllers.UIController.MatchHud.lua` | `…UIController.MatchHud` (replaces 2390843645) | 108648 / 3499228147 |
| `new/Client.Controllers.UIController.MatchHud.HudKeycaps.lua` | `…MatchHud.HudKeycaps` (new ModuleScript) | 17129 / 2172978915 |
| `specs/HudMotion.spec.lua` | `ServerStorage.Tests.Hud.HudMotion.spec` | 13290 / 2768751351 |
| `specs/HudCues.spec.lua` | `ServerStorage.Tests.Hud.HudCues.spec` | 31324 / 2600178207 |

Sum = the manifest's `h = (h*31 + byte) % 2^32`. MatchHud is the base at 2390843645 (still equal to Studio at 12:40) plus the edits
below; the points-feed edits (CombatText OnKill / OnAssist, Zoomed, Device) are untouched. MatchHud hard-requires
`script.HudMotion` and `script.HudKeycaps`: install both with it, or MatchHud fails to load.

## What changed in MatchHud (all tagged `(2026-10-11, HUD redesign)`)

- **Gate**: `redesignOn(self)` reads `Redesign == true` live on the bound GameplayHUDScreen clone. Without it, no cue, no
  key caps, no feedback calls; behaviour is as today (only no-op calls are added).
- **State**: one field `_redesign` (Gui, Keycaps, Wipe, SwapAt, RevealDelay, IntroWait, Cue, CueAt, Hooks) and
  `_motion = HudMotion.new()`. Constants are in one frozen table `REDESIGN` (ShowDelay 0.35, CoverWait 3, SwapWindow 1,
  HeavyHit 60). There are 84 top-level locals (the base has 74).
- **Motion is passed only with Redesign**: `GameplayScreen.new(options)` gets `options.Motion = self._motion` when the
  screen has Redesign, `nil` otherwise. `AbilityBar.new(gui, { Motion = same })` is called through an `any` cast, so
  today's one-argument AbilityBar still type-checks. A1 (`_motion = if redesign then options.Motion else nil`), A2
  (`presenceOf`) and B (`AbilityBar.new(gui, options?)`) already treat a nil Motion as "rest".
- `abilities:Step` data gains `InkColor = store:InkColor(local entry.Id)`, set through an `any` cast (today's StepInfo
  has no InkColor field).
- **Cues** (`stepRedesign`, run after `applyScreens` and before the screens step, so a part that has to wait is hidden
  from its first frame):
  - `MatchHud.motionCue(wasShown, shown, respawnPhase, redesign, swapped)` returns `"Intro"`, `"Reland"` or nil. Only
    the HUD's wanted false→true counts. It returns `Reland` when the respawn swap happened within 1 s (`SwapAt`, set
    in `_swapToRound`) or the RespawnFlow phase is `Clearing`; any other show is `Intro`.
  - `swapped` is needed as well as the phase: a swap with no wipe (previews/specs) goes Dead→Idle in a single Step, so
    the phase is already `Idle` when the HUD shows.
  - **Map and Tab**: `MatchHud.wanted` never hides the GameplayHUDScreen for the map or the board. Both are Overlay
    screens and that layer is not exclusive (ScreenPolicy), so they never cue an intro. The spec asserts this.
  - `Motion:Clear()` (`clearMotion`) runs on `SetSource` always, and on a new match only while the HUD is hidden, so a
    show's own intro is never cut. Redesign turned off at runtime also clears a pending cue.
- **Feedback** (`hudFeedback`: runs only with Redesign and when the GameplayScreen has the method, pcall'd, stops
  after 5 errors per method):
  - `OnShot(now)` ← `options.Weapon.LocalShot`, WeaponController's Signal fired in `handleShot` once per predicted
    shot. It is always the local player, so preview sources pass it too.
  - `OnHit(now, heavy)` ← `CombatFeedback` in `_onEvent`, skipping `Blocked` and victim == viewer.
    `heavy = MatchHud.heavyHit(Zone, Damage or Amount)` is `Zone == "Head"` (A2's suggestion) **or** damage ≥ 60
    (the brief's rule: a sniper body shot pops hard too). Head-only is a one-line change in `heavyHit` if A2 wants it.
  - `OnSplat(now)` ← `CombatantEliminated` with `KillerId == local` and `VictimId ~= local`.
  - `OnGrenade(now)` ← `Net.On("BombEvent")` where `MatchHud.grenadeThrown(payload, localId)` holds
    (`Kind == "Thrown"`, `OwnerId == local`). Live sources only: preview ids are invented. SubSpecialController has
    no public signal. This fires for the quick grenade (G / pad B) and also for a grenade-slot throw. It arrives one
    round trip after the release (no client prediction is reachable).
- **Key caps**: `HudKeycaps.new(root, { Clock = MatchHud clock })` is created with a Redesign screen. It is stepped
  while the HUD shows and rested at once when it hides.
- `:Inspect().Motion` = { Redesign, Cue (`Intro` | `Intro:Covered` | `Intro:Uncovered` | `Reland`), CueAt, Now,
  Waiting, RevealDelay, Busy, Timeline (HudMotion:Inspect), Keycaps }. History gets `motion:<cue>` entries.

## Timing chosen

- **Respawn (Reland)**: the HUD shows at the swap, under the cover (`OnSwap`, then `release()` right after in
  RespawnFlow). Every wipe opens at `max(release time, covered + Hold)`:
  - SplatWipe: `coverTime()` 1.2 s
  - GooWipe: `Close` 0.25 s
  - ink splatter: Timeline InEnd 0.5 s (5 splats)
  - Hold: `RespawnFlow.Hold` 0.12 s for all three

  MatchHud's `Play` wrapper records which wipe started and when (os.clock). At the swap,
  `MatchHud.revealDelay(kind, elapsed, hold)` gives the offset, and `Reland(now + offset)` is cued. In practice the
  offset is 0, or about 0.12 s when RESPAWN NOW's respawn came before the cover finished. Previews have no wipe: the
  reland starts at the swap. This matches the preview scene (`reland` at the wipe's cover end).
- **Deploy from the lobby (Intro)**:
  - LobbyController plays the same `SplatWipe` on the InkSplatterScreen; the ink splatter is the fallback. The HUD
    becomes visible at the wipe's `Covered` (`LobbyFlow` HudVisible), and the release comes after the character
    (≤ 1.5 s) plus `CAMERA_SETTLE` 0.35 s.
  - At the show, `readCover` checks whether `SplatWipe/GooWipe/InkSplatter.IsPlaying()`. If one is, it checks
    whether `Screen.SplatWipe.Hole.Visible`, which SplatWipe draws only while revealing.
  - If the screen is still covered, the intro is cued provisionally at `now + 3` (every part hidden). On the first
    frame the hole shows, it is re-cued at `now` (`Intro:Uncovered`). GooWipe and the splatter show no reveal, so
    the intro starts when they finish. MatchHud can't require LobbyController (it would be a require cycle), which
    is why module state is the signal.
- **Anything else (Intro)**: `now + 0.35`, after the HUD's 0.18 s Fade (ScreenPolicy).

## HudKeycaps

- **Caps and keys**:

  | Cap | Keys |
  |---|---|
  | `Controls.LobbyKey/SettingsKey/InspectKey.Keycap` | L / K, ButtonStart / V, DPadDown |
  | `KeyBar.GrenadeShortcut.GrenadeKey.Keycap` | G, ButtonB |
  | `KeyBar.LeaderboardShortcut.LeaderboardKey.Keycap` | Tab |
  | `Minimap.Keycap` | M, ButtonSelect |
  | `Abilities.Ability1Btn.KeyHint.Keycap` | F, Q, ButtonY, ButtonR3 |

  InputConfig actions use their `Keys` + `Buttons`. The fallbacks are Lobby (MatchHud reads L), Settings
  (LobbyController.InputRouting) and Scoreboard (Tab). All 7 paths exist on the live screen and on the Redesign
  draft (spec checks this).
- **Listening**: `UserInputService` InputBegan/Ended. `gameProcessed` is not checked, because InputController sinks
  its keys through CAS and that marks them processed. Typing in a focused TextBox is ignored. Presses only count
  while stepped (HUD shown), never on touch. Reduced motion means no movement.
- **Press**: down in 0.04 s (out-quad), held, back over 0.12 s on a back-out spring. A quick tap still reaches the
  bottom first. Depth is `round(2.5 × factor)` px, capped at the shadow's own rest offset (where UiScale puts it,
  from `BaseOffset`). The shadow's Offset comes up by the same amount, so the cap sits on its shadow.
  - Live caps: 3 px on a 3 px shadow. Redesign pills (BaseOffset 2.35): 2 px. Map cap: 2 px.
  - Offsets are whole px: UDim offsets are integers. The spring's small overshoot rounds away at these sizes.
- **No conflicts with other writers**: HudKeycaps writes only the cap's `Position` (base + offset) and its UIShadow's
  `Offset`.
  - GameplayScreen `_pinKeycaps` writes only `Loadout.Item*Btn.Keycap` (not bound here).
  - `_stepDevice` writes key text, row visibility and the TouchPosition parents.
  - `SetInspecting` / `SetLobby` bump the cap's `HudPop` UIScale.
  - A2's `Minimap.Keycap` `HudMotion` UIScale is a scale, so there is no conflict.
  - UiScale rewriting shadows on resize or Show is undone the next frame (`draw` compares the live property).
  - A cap moved by someone else while at rest becomes its new rest place. A device change re-reads every cap
    (`Rebind`).

## HudMotion (no bug found; optional changes, not required by C)

1. `local REST: Pose = {...}` is shared and returned by reference. A caller that mutates a pose would corrupt it for
   everyone. Suggest `local REST: Pose = table.freeze({ Scale = 1, Rotation = 0, Shown = true, Busy = false })`.
2. The card keys are **`Card1`..`Card10`** (1-based, slot order: middle slots 5 and 6 land first), not the preview's
   `card0..9`. A1 should match its `_cards` index.
3. There is no "Dry" cue. PLAN §2's "Splatted: … dry out together, about 0.7 s" is not implemented anywhere: MatchHud
   hides the whole gameplay HUD at the splat, as today. A dry would need HudMotion `:Dry(at)` plus MatchHud keeping
   the HUD wanted ~0.7 s after the death. Left out (not in the brief).
4. `Shine.new` copies `image.Image` once. If the source picture changes later (gun icons), the shine shows the old one.
5. `IntroLength` (2.99 s) adds the pour to the last landing whichever part pours, so `Busy` lasts about 1 s past the
   last landing. Harmless (spec documents it).

## Verification (Studio, Edit mode, the place never modified)

- **Compile**: `loadstring` passes for all four files.
- **Harness**: a *detached* `StarterPlayerScripts.Client:Clone()` with the new sources; spec sources are loaded with
  `StarterPlayer.StarterPlayerScripts.Client` swapped for the clone and run through `TestKit.collect`.

| Spec | Today's GameplayScreen / AbilityBar | A2's GameplayScreen + B's AbilityBar / HudCallouts |
|---|---|---|
| HudMotion | 12/12 | 12/12 |
| HudCues | 18/18 | 18/18 |
| DeathFlow, HudData, Leaderboard (the existing MatchHud specs) | 25 + 12 + 12, all pass | 25 + 12 + 12, all pass |

- **What HudCues covers**: real MatchHud rigs over copies of `Drafts.GameplayHUDScreen_Redesign` (the live screen once
  it has Redesign): intro on show, map / board → no cue, splat → `Reland` at the swap, menu close → intro, a
  Manual-driven SplatWipe → `Intro:Covered` → `Intro:Uncovered`, feedback calls with Redesign and none without.
- **Specs that were not run** (they create Workspace parts): HudScreens, HudPolish, TouchLayout.

## Risks

- **Not run live**:
  - Nothing has been playtested: the deploy wipe → intro sync, the BombEvent latency and the real key presses (CAS
    sinking) still need the M6 playtest.
  - Look at `Inspect().Motion` and History `motion:*` during a deploy and a respawn.
- If a future LobbyController deploy uses a transition other than SplatWipe/InkSplatter, the intro waits until it ends
  (at most 3 s).
- **OnGrenade** fires on the server echo (one round trip late). A predicted signal would need SubSpecialController to
  expose one.
- **heavy** combines head hits with ≥ 60 damage (see above).
- The key caps react to any InputConfig key of the action even when the action is refused (e.g. G with too little
  ink, F before the special is ready). It is key feedback, not confirmation; the plan's R3d grey-out shows
  affordability.
- Integration specs depend on `Drafts.GameplayHUDScreen_Redesign` (or a live screen with Redesign). Without one, they
  return early (pass silently).
