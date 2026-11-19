# INKSHOT loading screen — what was built (2026-10-10)

Request: "Look at this plan, and create me a loading screen for the game" (PLAN.md, the INKSHOT logo, the Hypershot
reference video). Built in the WIP place (116196356143708) with the plan's recommended answers to D1–D12 (see the end).

## In the place

| Where | What |
|---|---|
| `ReplicatedFirst.LoadingBoot` (LocalScript, new) | starts the screen in the first frames, then removes Roblox's default join screen; an error never hides the game |
| `ReplicatedFirst.LoadingScreen` (ModuleScript, new) | the screen: timeline, progress, runtime, DevBridge (Studio). Attribute `StudioMode` = `Short` / `Full` / `Off` |
| `ReplicatedFirst.LoadingGui` (ScreenGui, new) | the template, built by `code/build.lua` (from `tools/make_build.py`) |
| `Client.Controllers.LoadingController` (new) | reports Save / Lobby / Pictures, sends the device's tips, holds the lobby music, plays the outro's two hits (burst `SpecialReady`, zoom `ShootCharger`) |
| `Client.Controllers.LobbyController` (edited) | the gate: the entrance and the bundle card wait for `Revealing` (`LoadingHeld()`), SPAWN waits until the screen is gone (`LoadingUp()`, so the deploy wipe never plays under its fade). 8 additive edits, no new top-level locals; `tools/apply_lobby_edits.py` re-applies them onto a fresh copy |
| `Client.Controllers.UiScreens` (edited) | `:InspectPreload()` |
| `Client.Controllers.AudioController` (edited) | `:HoldMusic(held, fade?)` (the Music bus) |
| `ServerStorage.Tests.Loading.*` (new) | LoadingTimeline / LoadingProgress / LoadingAssets / LoadingGate specs |

Checksums ((h*31+byte) mod 2^32), local copies in `code/` are identical:

| Script | Before | After |
|---|---|---|
| ReplicatedFirst.LoadingBoot | — | 1583596982 |
| ReplicatedFirst.LoadingScreen | — | 1810392918, 2782106959 (bar from the beginning), 3932223795 (animated splats) |
| Controllers.LoadingController | — | 1298382510 |
| Controllers.LobbyController | 1739596999 (the spawn session's SplatWipe edit) | 1633373475 |
| Controllers.UiScreens | 623853487 | 3830499552 |
| Controllers.AudioController | 2349733988 | 2750008495 |
| Tests.Loading: Timeline / Progress / Assets / Gate | — | 3287832716 / 2264747130 / 331361054 / 3852873646 |

Originals: `code/orig/`.

## Look and timing (1x, the reference's speed)

- Loading: the INKSHOT logo still on a navy ink backdrop (two faint splats, vignette); red rules line "Cheaters get
  banned. Play fair!"; a tip every 4.5 s; the bar (blue → purple fill, splat head riding the edge) with the status line.
  A shine crosses the logo every 3 s.
- Intro (1.0 s): INK slams in from the left and SHOT from the right (turned ±10°), they collide at 0.18 s, punch x1.06,
  throw the 9 loose droplets; a lock-on ring spins onto the crosshair O (0.30–0.55) with a flash; texts and bar fade in.
- Outro (3.35 s): texts and bar out in 0.08 s → logo alone → 0.64 burst (ink-neon chevrons, glow, sparkles, brighter
  logo) → 0.86 zoom x1.35 about the baseline + ink shot out through the O and the T, lock-on ring, shake → settle →
  2.35 `Revealing` (the lobby's entrance plays, music fades in) and a 1 s fade → 3.35 `Done`, GUI destroyed.
- Reduced motion: fades only (no slam, shake, zoom, shot, sparkles). Low graphics (quality ≤ 3): no sparkles / glow.
- Studio: `StudioMode` "Short" by default (no 2.5 s minimum, outro in 1.4 s); "Full" plays the real thing; "Off" none.

## Progress

Join (game.Loaded) 0.25 · Boot (client BootState) 0.15 / 30 s · Save (first PlayerDataSync) 0.25 / 20 s · Lobby
(LobbyController's first StateChanged) 0.20 / 30 s · Pictures (UiPreload first wave) 0.15 / 6 s. Timeouts run from
when the stages before are done; the running stage creeps to 35 %. The bar never goes backwards. Outro after all are
done + intro done + 2.5 s shown; whatever happens after 45 s ("Almost there..."); a failed boot after 5 s.

## Art (art/, ids in art/assets.json, uploaded as LiamBorn, all load in Edit)

LogoInk / LogoShot (halves at 0.88, 2 px overlap so no seam), LogoInkMask / LogoShotMask, LogoGlow, Drops (9),
Chevrons, InkShot (trail + head rects), Reticle, Sparkle, Vignette. Reused: InkSplat.Art.Splats (backdrop, bar head).
Tools: `tools/slice_logo.py` (add-back check: max diff 0), `tools/draw_fx.py`, `tools/make_build.py`.

## DevBridge (Studio, on the client: `ReplicatedFirst.LoadingScreen.DevBridge`)

`State`, `Replay { Mode?, Hold? }`, `Freeze { Kind = "intro"|"idle"|"outro", T, Fill? }`, `Stage { Name, Fraction? }`,
`Outro`, `Destroy`. Phase times also land on PlayerGui attributes `LoadingIntroAt / OutroAt / RevealAt / DoneAt`, and a
`[LoadingScreen] ...` line prints the stage times at the end (use it to tune the weights on a published server).

## Verified

- Specs: Loading/ 46 passed; Lobby/ 165 passed. Full suite 4272 passed, 1 failed, 91 skipped (the failure is
  Maps/TidewaterPlaza "TestingMap validates without errors": 23 map errors in ServerStorage.Maps.TestingMap, map content
  this work doesn't touch).
- Edit-mode stills (Manual + Pose) of the loading state, the slam, the burst/zoom/shot and the settled hold.
- One Studio join in "Full": `[LoadingScreen] 0.00 Save, 3.75 Join, 3.75 Boot, 3.75 intro, 5.00 Lobby, 10.25 Pictures,
  10.32 outro, 12.81 reveal, 13.71 done` (Studio drew its first frame at 3.75 s). After it: the GUI was destroyed, the
  lobby's entrance had played (IntroOwed false), the bundle card popped after it, the lobby music came back (Music bus
  0.28), no errors or warnings. A DevBridge Replay rendered correctly in Play (pictures + Fredoka One).
- Not yet: a published-server join (real stage times for tuning the weights), phones / 4:3 / 21:9 captures, and
  listening to the two outro cues (picked by name: SpecialReady, ShootCharger).

## Change: the bar starts from the beginning (2026-10-10, user request)

"make it so that the the bar starts from the beginning for the loading screen". Before, the stages that finished before
the bar faded in (in a Studio join: Join, Boot and Save, 65 %) were already in the fill when it appeared, so it showed
up partly full and jumped. Now (`LoadingScreen` only):
- the fill stays at 0 until the bar has faded in (intro 0.79 s), then runs toward the real progress at most
  `Times.FillRate` = 0.55 bar-widths a second (a fully loaded join takes about 1.8 s to fill), with the same
  critically damped chase on top; it never goes backwards;
- the bar's splat head punches as the fill passes each finished stage (it used to punch when the stage finished,
  often before the bar was visible);
- the outro waits for the bar to be visibly full (fill >= 0.995, or 0.5 s after the paced fill reached 1); the 45 s cap
  and a failed boot still leave regardless. `Inspect()` has `Paced`.
- Spec: Loading/LoadingProgress "starts the bar empty when it comes in and fills it from 0, even when loading is
  already done"; the minimum-time and Short-mode specs allow for the run.
- Verified: Loading/ 47 passed, Lobby/ 165 passed; live in a playtest, a DevBridge Replay with every stage done from the
  start: fill 0 until 0.71 s, 0.15 at 1.21 s, 0.60 at 2.01 s, 0.99 at 2.81 s, outro at ~2.9 s, monotonic over 267
  frames. The real (Short) join: `0.00 Save, 4.74 Join, 4.74 Boot, 4.74 intro, 6.93 Lobby, 10.59 Pictures, 10.83 outro,
  11.83 reveal, 12.24 done`, no errors.

## Change: the faint backdrop splats animate (2026-10-10, user request)

"Within the loading screen the little faded splats, have it tween/animate". `LoadingScreen` only (the template is
unchanged; every `Ink...` picture under `Fader.Backdrop` is animated, so a splat added there later moves too):
- they land with the intro (0.04 s and 0.12 s): x0.55 -> x1.05 -> x1 over 0.57 s, turning in from 12 degrees, fading in
  over 0.15 s (they used to sit there from the first frame);
- then they drift: a slow swell (±5–6 %), turn (±5–6 degrees) and sway (about 1–1.5 % of the screen), each on its own
  7–13 s sine waves that start from rest and ease in over 1.5 s, so the two splats never move in step;
- in the outro they swell x1.07 with the burst and x1.1 with the zoom, and glow (up to 1.7x their opacity, settling
  at 1.3x), then fade with the screen;
- reduced motion: a 0.3 s fade, no movement. Pure: `Timeline.splat(i, t, reduced?)`; outro pose `SplatPunch`,
  `SplatGlow`.
- Spec: Loading/LoadingTimeline "the backdrop's faint ink splats" (4 tests: landing, bounded drift out of step, smooth
  frame to frame, outro swell / reduced motion).
- Verified: Loading/ 51 passed. Edit stills (intro 0.16 s landing; idle 2.5 / 5 / 7.5 / 10 s: left splat rotation
  -20 -> -29 degrees, size 0.675-0.735, right 155-166 degrees, 0.71-0.78); a StepAt run at 60 fps: hidden at 0, largest
  per-frame change 0.0007 after landing, outro peak x1.11.

## Rollback

Delete `ReplicatedFirst.LoadingBoot` (the screen never starts; every gate falls back by itself). To remove fully: also
delete `ReplicatedFirst.LoadingScreen`, `ReplicatedFirst.LoadingGui`, `Controllers.LoadingController`,
`Tests.Loading`, and restore `code/orig/*` (LobbyController / UiScreens / AudioController) if wanted (the edits are
inert without the module).

## Decisions taken (the plan's recommendations)

D1 INKSHOT on this screen only · D2 halves slam in · D3 1x speed · D4 crossfade · D5 ink-neon chevrons + lock-on + ink
shot · D6 "Cheaters get banned. Play fair!" · D7 dark ink backdrop · D8 Studio Short · D9 music held until the reveal ·
D10 the outro's burst and zoom play AudioConfig cues (the intro is silent: no controller runs that early) · D11 chat / top bar left alone · D12 Onboarding's device tips + lobby keys
(note: Onboarding says "squid" and "Super Jump", flagged in the IP review).
