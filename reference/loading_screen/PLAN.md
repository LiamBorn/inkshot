# INKSHOT loading screen (plan)

> **Built and live in WIP on 2026-10-10** with the recommended answers below: see CHANGES.md.

Status: written 2026-10-10 for the WIP place (116196356143708). **Nothing is built yet**; the plan waits for your go
and your answers to the decisions in §11.

Your request:
> Now create me a plan to animate this as a loading screen for the game.
> The loading screen will look like the video reference listed above, but also the image is listed above.

How I read it:
- A new loading screen for joining the game. It has the **same layout and beats as your reference video**:
  - the logo on a dark backdrop;
  - a red rules line, a rotating tip, and a progress bar with a status line under it;
  - when loading ends, the logo powers up and the whole screen crossfades into the lobby.
- **The logo is your INKSHOT image, and it is animated:**
  - an entrance;
  - a quiet idle;
  - the reference's power-up retold in ink. Ink chevrons replace the gold ones, a lock-on hits the crosshair "O",
    and an ink shot fires through it where the reference has a bullet.
- The bar follows the game's real loading steps, not a fake timer.

Sources (everything is in `reference/loading_screen/`):
- **The video** `reference_video.mov` (12.46 s, 55 fps, 2922×1836, **no audio track**) was measured frame by frame
  (`tools/measure.py`):
  - `frames/` every 0.25 s, `outro/` every 0.05 s, `outro_full/` full-resolution 9.38–9.89 s;
  - `storyboard_reference.jpg` is the beat sheet.
- **The logo** `logo_source.webp`: 1983×793 with a clean alpha channel.
- **Mock stills** of the plan, made from the real logo, the measured layout and Fredoka One. They're not final art:
  - `mock_loading.jpg`: the loading state;
  - `mock_powerup.jpg`: the power-up, 0.3 s after the burst.
- **A test cut of the logo** into INK / SHOT halves plus loose droplets: `split_test/` (made by `tools/split_test.py`).
- **Live WIP scripts**, read today (read-only):
  - Client.Bootstrap, Keys, UiScreens, UiPreload, LobbyController (+ ProfileAdapter);
  - InputController's CoreGui calls;
  - InkSplat, SplatWipe, UiFx.IsReducedMotion;
  - Onboarding tips, AudioController / MusicDirector, AdminService's ban.

---

## 1. In short

- **Where it lives:** a new `ReplicatedFirst` LocalScript, a module and a ScreenGui template.
  - It can't be a StarterGui.UI designer screen. Those reach the client only after the server boot moves them to
    `ReplicatedStorage.UITemplates`, and UiScreens binds them 5–11 s into a join (once ~55 s).
  - ReplicatedFirst is the only place that can draw in the first frame after Roblox's own join screen.
- **What you see** (times are 1×, at the reference's speed, D3):

  | When | What |
  |---|---|
  | first frame | dark ink backdrop (no images needed, so it can't pop in) |
  | logo art loaded (~0.2–1 s) | **Intro, 1.0 s**: "INK" slams in from the left and "SHOT" from the right. They collide in the middle, punch once, throw their droplets, and a lock-on ring snaps onto the crosshair O. Then the texts and bar come in. |
  | while loading | logo **still** (as in the reference, and the InkSplat kit's "then it sits still" rule), a shine sweep every 3 s, bar jumps per real stage, status line per stage, tip changes every 4.5 s |
  | loading done (O = 0) | **Outro, 3.35 s, timed from the reference**: texts and bar cut out → 0.64 s logo alone → **burst** (ink-neon chevrons, sparkles, glow, +30 % brightness) → +0.86 s **zoom ×1.35 + an ink shot through the O** → glow settles → +2.35 s **crossfade** into the lobby, while the lobby's own entrance plays → +3.35 s gone |

- **Real progress (§4):** five stages:
  - Join: `game.Loaded`;
  - Boot: the client `BootState`;
  - Save: the first `PlayerDataSync`;
  - Lobby: the lobby screens bound and its flow ready;
  - Pictures: the UI preload's first wave.

  Each stage has a weight and a timeout. The bar never goes backwards. Whatever happens, the screen leaves after 45 s.
- **Hand-off (§5):** these wait for the reveal:
  - the lobby's entrance (`LobbyScreen:PlayIntro`);
  - the bundle card that pops 0.9 s after it;
  - the SPAWN key.

  The lobby otherwise boots underneath as it does today.
- **Studio (D8):** a short version by default, so your playtests and the other sessions' captures aren't held up.

---

## 2. The reference, measured

### 2.1 Beats (video time)

| Time | Beat | Measured |
|---|---|---|
| 0 – 8.80 s | Loading | the logo is **static**: logo pixels change < 1/255 frame to frame, only video noise; no float, no shine |
| 0 – 8.8 s | Bar | fills **in jumps**, each one a quick tween: ≈7 % → 23 % (1.5 s) → 47 % (2.25 s) → 58–61 % (4.75–5.0 s) → 95 % (6.0 s) → 96–99 % |
| 6.0 s | Status | "Fetching your save…" → "Loading…" once the bar is almost full |
| 2.25 / 4.75 s | Tip | "Bunny hop…" disappears at 2.25 s; the next tip appears at 4.75 s |
| **8.83 s** | Cut | bar, rules line, tip and status vanish **in one frame** (no fade) |
| 8.85 – 9.45 s | Pause | logo alone, still, 0.6 s |
| **9.47 s** | Burst | gold nested chevrons, sparkles and a glow pop in **instantly**; the logo's brightness rises +32 % |
| **9.69 s** | Zoom | logo jumps to **×1.36** in a frame or two (letter height 0.141 → 0.192 of the screen). It grows **upward**: the letters' bottom stays put. A bullet leaves through the O and T with a smoke trail. Brightness peaks at +57 %. |
| 9.75 – 10.5 s | Settle | the glow decays to +27 %, then holds |
| **11.18 – 12.2 s** | Crossfade | the whole screen (backdrop, logo, effects) fades into the lobby in ~1 s (the client dropped frames here) |

- The dark band over "HY" in the outro is **Roblox's chat window** covering the logo. It isn't part of the animation.
- No sound: the recording has no audio track, so sound is our call (D10).

### 2.2 Layout (fractions of the screen)

| Part | Reference | INKSHOT at 1920×1080 (design px, centre) |
|---|---|---|
| Logo | y 0.27–0.47 (centre 0.37), x 0.23–0.80 | 960 × 384, centre (960, 389). INKSHOT is 2.5:1, much taller than HYPERSHOT, so it's 0.50 of the width, not 0.57. |
| Rules line (red) | y 0.692–0.711 | centre y 757, 30 px |
| Tip (white) | y 0.741–0.762 | centre y 812, 33 px |
| Bar | y 0.857–0.891, x 0.335–0.659 | 620 × 38, centre (960, 944) |
| Status (white) | y 0.900–0.925 | centre y 986, 36 px |

`mock_loading.jpg` is this table drawn with the real logo.

---

## 3. The INKSHOT version, beat by beat

### 3.1 The screen (template `ReplicatedFirst.LoadingGui`)

Every GuiObject has AnchorPoint 0.5, 0.5 (your rule for imports). Positions are design pixels on a 1920×1080 Board.

```
LoadingGui            ScreenGui: ScreenInsets None, ResetOnSpawn false, ZIndexBehavior Sibling,
                      DisplayOrder above every ScreenPolicy layer, Enabled false in the template
└ Fader               CanvasGroup, full screen (the crossfade fades everything evenly)
  ├ Backdrop          Frame, navy gradient (#0A0C18 → #12142A)
  │ ├ InkLeft         one of the five white splats, tinted blue, 87 % transparent (bottom left)
  │ ├ InkRight        another, tinted purple (top right)
  │ └ Vignette        radial darkening
  └ Board             Frame, 16:9, aspect-locked, FitWithinMaxSize (like ResultsScreen)
    ├ Logo            Frame 960×384 at (960, 389)
    │ ├ Glow          blurred white silhouette, UIGradient blue → purple (outro aura)
    │ ├ Chevrons      three nested V's, UIGradient blue → purple (outro)
    │ ├ Ink           the "INK" half (letters + blue splash)
    │ ├ Shot          the "SHOT" half (letters + purple splash)
    │ ├ InkShine/ShotShine   white silhouettes + a UIGradient band (the shine sweep)
    │ ├ InkFlash/ShotFlash   white silhouettes (the brightness flashes)
    │ ├ Drops         Drop1..Drop9: the loose droplets, one sprite sheet
    │ ├ Reticle       lock-on ring + ticks, centred on the O
    │ ├ InkShot       the shot: head + tapered trail, from the O to the right edge
    │ └ Sparkles      Sparkle1..Sparkle14
    ├ Rules           TextLabel, red (#FF2B2B), dark stroke
    ├ Tip             TextLabel, white, dark stroke
    ├ Bar             pill Frame (UICorner, 4 px white UIStroke, #08091A inside)
    │ ├ Fill          UIGradient blue → purple, Gloss strip on top
    │ └ Head          a small splat riding the fill's edge
    └ Status          TextLabel, white, dark stroke
```

- Fonts: Fredoka One. It's already the game's font, and it matches the reference's rounded type.
- Names are a contract. The specs and the module find parts by name, so renaming a part breaks them, as with the
  other screens.

### 3.2 Intro (I = 0 when the logo art has loaded; 1.0 s)

It follows the InkSplat language: hit fast, overshoot once, throw droplets, then sit still.

| I (s) | What happens |
|---|---|
| 0.00–0.18 | **Ink** flies in from 0.30 W left, turned −10°. **Shot** flies in from 0.30 W right, turned +10°. Both ease out quart and are opaque within 0.04 s. |
| 0.18 | **Impact** at the seam: both halves punch 1 → 1.06 → 1 (up 0.06 s, down 0.16 s); a 3 px shake decays over 0.12 s |
| 0.18–0.40 | The 9 **droplets** fly out from the seam to their spots in the art (Dot preset: from 0, peak ×1.15), 0.015 s apart |
| 0.30–0.55 | **Lock-on**: the Reticle shrinks from ×2.2 onto the O while it fades in, and lands with a white flash on the O (0.6 → gone in 0.2 s) |
| 0.55–0.85 | Rules, Tip, Bar and Status fade in and rise 12 px, 0.06 s apart |
| 1.00 | At rest. The idle starts. |

### 3.3 Idle (while loading)

- The logo **doesn't move.** That matches the reference, and the kit's rule: "no wobbles, springs or breathing".
- **Shine:** a white band crosses both halves left to right, one 0.8 s linear pass every 3 s, the first at I 1.2.
  - It uses the SPAWN-shine timing you approved.
  - It's built from a white silhouette with a moving UIGradient band, so it brightens the purple SHOT too. UiFx.Shine's
    copy-of-the-image trick only works on white art.
- **Bar:**
  - the Fill chases its target on a critically damped spring (~0.25 s per jump: the reference's quick jumps) and
    never goes backwards;
  - the Head splat rides the edge and punches ×1.15 when a stage finishes.
- **Tip:** a new one every 4.5 s (0.2 s fade out, swap, 0.2 s fade in).
- **Status:** follows the stage (§4).

### 3.4 Outro (O = 0 when loading is done; 3.35 s, the reference's timing)

| O (s) | Reference | INKSHOT |
|---|---|---|
| 0.00–0.08 | one-frame cut | Rules, Tip, Bar and Status fade out in 0.08 s (a hard cut can look like a glitch) |
| 0.08–0.64 | logo alone | the same |
| **0.64** | gold chevrons, sparkles and glow pop in; +32 % brightness | **Burst**: Chevrons pop in (×0.9 → 1 in 0.06 s); Glow comes on at 35 %; 14 Sparkles burst out, 0.02 s apart, then twinkle; Flash at 0.30 |
| **0.86** | ×1.36 zoom, bullet through the O and T, +57 % | **Zoom and shot**: Logo ×1 → ×1.35 in 0.06 s, about the letters' baseline, so it grows upward like the reference. The Chevrons and Glow scale with it. The Reticle snaps onto the O with a white rim flash. **The ink shot** leaves the O's centre, and its head is off the right edge by O 1.02. The trail stays behind, blue → purple, with 8 droplets falling off it. Flash peaks at 0.55; 4 px shake. |
| 0.86–1.60 | glow decays to +27 % | Flash 0.55 → 0.12, Glow 35 → 20 %; the trail dries (thins to ×0.85 and fades, the kit's dry); the droplets fall and fade |
| 1.60–2.35 | hold | hold; the sparkles twinkle twice |
| **2.35–3.35** | crossfade ~1 s | **Reveal**: `Revealing` fires (the lobby plays its entrance now) and the Fader fades 0 → 1 over 1.0 s (D4) |
| 3.35 | lobby | `Done` fires and the ScreenGui is destroyed |

`mock_powerup.jpg` shows O ≈ 1.0: chevrons, glow, the lock-on ring on the O, and the ink shot leaving through the T.

- **Minimum time:** the outro never starts before the intro has finished, nor before 2.5 s on screen, so a fast join
  still shows the bar move.
- **Reduced motion** (`GuiService.ReducedMotionEnabled`, the same source as `UiFx.IsReducedMotion`) turns off the
  slams, shake, zoom, shot and sparkles:
  - the intro becomes a 0.3 s fade;
  - the outro becomes the brightness flash, a hold, then the fade.

---

## 4. Real progress: what the bar waits for

| # | Stage | Done when | Signal (where it comes from) | Weight | Timeout | Status line |
|---|---|---|---|---|---|---|
| 1 | Join | the initial replication arrived | `game.Loaded` / `game:IsLoaded()`. Between ticks, `ContentProvider.RequestQueueSize` creeps the bar. | 0.25 | none (Roblox ends it) | "Joining the server…" |
| 2 | Boot | every client controller has loaded | `PlayerScripts.Client` attribute `BootState` = "Ready" (Client.Bootstrap sets it after `Loader.Load`; "Failed" → §9) | 0.15 | 30 s | "Starting up…" |
| 3 | Save | the profile has arrived | the first `PlayerDataSync` (DataService → the owner) | 0.25 | 20 s, then go on with "Your save is taking a while…" (the lobby already copes with no profile: ProfileAdapter "None") | "Fetching your save…" |
| 4 | Lobby | the lobby can show | LobbyController has bound its four screens and handled "Ready" (`StateChanged` + `IsInLobby()`), or `UiScreens.Ready` | 0.20 | 30 s (LateScreens binds stragglers later) | "Loading the lobby…" |
| 5 | Pictures | the first preload wave is in | UiPreload `Inspect()`: (Loaded + Failed) / Queued, capped at 6 s (it keeps warming match art in the background afterwards) | 0.15 | 6 s | "Loading…" |

- **Who reports what:**
  - stages 1–2: the ReplicatedFirst script itself (they come before any controller);
  - stages 3–5: a new **LoadingController** (Client/Controllers, Dependencies `UiScreens`, `LobbyController`). It
    listens to `PlayerDataSync` in Init, like QuestController, so the first view isn't missed.
- **How they talk:** both sides `require(ReplicatedFirst.LoadingScreen)`. The client runs them in one Luau VM, so
  it's the same table. No new Keys entries are needed: the ReplicatedFirst code can't require Keys before
  `game.Loaded` anyway.
- **The bar's target** = the finished weights plus the running stage's fraction. The shown fill eases toward it.
- **The 45 s cap:** after 45 s the outro starts regardless and the status reads "Almost there…". Nobody is ever
  trapped.

---

## 5. Hand-off to the lobby

What happens today, from LobbyController:
- `Start` binds the four lobby screens (in a `task.spawn`) and logs "lobby ready".
- The first `showScreen(LobbyScreen)` calls `lobbyBinder:PlayIntro()` and sets `lobbyIntroAt`.
- The bundle card pops `INTRO_TIME` (0.9 s) later.

Under a loading screen, all of that would play unseen.

Changes:
1. **Entrance at the reveal:** while the loading screen is up, the first `showScreen(LobbyScreen)` doesn't call
   `PlayIntro`. On `Revealing`, the lobby plays `PlayIntro()` and stamps `lobbyIntroAt`, so its entrance runs during
   the crossfade.
2. **Bundle card:** its popup decision also needs `IsDone()`. It's then timed from the new `lobbyIntroAt` by itself.
3. **SPAWN key:** Deploy (F / gamepad X / tap) is ignored until the reveal. Keyboard binds go through
   ContextActionService, so a covering GUI wouldn't stop them, and a player could deploy blind under the screen.
4. **Feature-detected:** without `ReplicatedFirst.LoadingScreen` (or after `Done`) every path is today's behaviour.
5. **Locals:** LobbyController's top level holds **199 of Luau's 200 locals**. The gate goes in a field on the
   `LobbyController` table (or inside functions), never in a new top-level `local`.

Elsewhere:
- **Music (D9):** AudioController starts the lobby track as soon as the player isn't deployed, so it would play under
  the loading screen. The recommendation is to hold the Music bus at 0 until `Revealing`, then fade it in over 1 s.
- **Roblox chat and top bar (D11):** InputController already turns off the Backpack and PlayerList. The reference
  leaves chat over its loading screen, and the plan does the same.
- **Respawns and rejoins:** the screen is made once per join (`ResetOnSpawn = false`) and destroyed at `Done`, so it
  never comes back mid-session.
  - If the game ever teleports between places, `TeleportService:SetTeleportGui` can show the same art on arrival.
    That's not needed today.

---

## 6. Art

| Image | Size | Made from | Notes |
|---|---|---|---|
| `LogoInk` | ≈969×673 | the logo, INK half at 0.88 scale | colour cut (white / blue → INK, purple → SHOT, outlines and shadows to the nearest side; white only counts as INK when it joins the K's body), then a hairline touched up by hand. Check: the two halves added together = the source, pixel for pixel. |
| `LogoShot` | ≈1017×698 | the logo, SHOT half at 0.88 scale | the halves are 1101 / 1156 px at full size, over Roblox's 1024 cap, hence 0.88 |
| `LogoInkMask`, `LogoShotMask` | same | white silhouettes of the halves | the shine band and the brightness flashes |
| `LogoGlow` | 1024×512 | the logo's silhouette blurred, with padding | tinted by a UIGradient. The padding matters: an early mock clipped the blur to a box. |
| `Drops` | one sheet | the 9 loose droplets (alpha components outside the body, found automatically) | ImageRectOffset per drop; they're cut out of the halves |
| `Chevrons` | 1024×384 | drawn (three nested V's, white core) | tinted blue → purple by a UIGradient |
| `InkShot` | 1024×128 | drawn (a glossy head + a tapering trail) | white, tinted |
| `Reticle` | 512×512 | drawn (a ring + 4 ticks matching the O) | white |
| `Sparkle` | 128×128 | drawn (a 4-point star) | white, tinted per sparkle |
| `Vignette` | 512×512 | drawn | radial |
| reused | | `InkSplat.Art.Splats` (the five white splats, already uploaded) | backdrop splats and the bar's Head |

- **Sharpness:** the halves add up to 1745 px wide.
  - At 1080p the logo is drawn at 960 px, or 1296 px zoomed: sharp.
  - At 1440p it's 1280 / 1728 px: still sharp.
  - At 4K, zoomed, it's slightly soft. That's acceptable for a 2-second beat.
- **Uploads:**
  - about 11 images, through the usual pipeline: a localhost `http.server` on port 8791 (not 8787) and
    `upload_image` in batches of 11 or fewer, under LiamBorn like every other game image;
  - then check every id with ContentProvider statuses, in Edit **and** in a playtest (the shot-VFX permission
    lesson);
  - ids go in `assets.json`.
- **The crosshair O isn't cut out to spin.** Its ticks overlap the H and the T, so a rotating disc would turn pieces
  of those letters too. The lock-on is a separate ring on top.

---

## 7. Code, script by script

**New**
- `ReplicatedFirst.LoadingBoot` (LocalScript, a few lines). It:
  - calls `RemoveDefaultLoadingScreen()`;
  - waits for its siblings (they replicate after the script starts);
  - requires LoadingScreen and starts it, inside a pcall: on an error the GUI is destroyed, so the game is never
    hidden.
- `ReplicatedFirst.LoadingScreen` (ModuleScript, self-contained; it requires nothing from ReplicatedStorage before
  `game.Loaded`).
  - Runtime:
    - clones the template into PlayerGui;
    - preloads its own pictures and texts with a 2 s cap (the reference had a frame where its texts drew in a
      different, thin font; preloading ours rules that out);
    - runs one step function on RenderStepped, time-based, so frame drops don't stretch it;
    - handles stages 1–2.
  - API: `Report(stage, fraction)`, `Finish(stage)`, `IsDone()`, `Revealing` / `Done` (BindableEvents),
    `Inspect()`.
  - Pure (for specs):
    - `LoadingScreen.Timeline.intro(t)`, `.idle(t)`, `.outro(t)`: a pose per part;
    - `LoadingScreen.Progress.target(stages)`.
  - `Options.Manual`: no RenderStepped, driven by `StepAt(t)`, like SplatWipe.
  - The curves (land, punch, dry, drop) are copied from InkSplat rather than required. InkSplat lives under
    PlayerScripts, which isn't there at the first frame, and its TimeScale 4 would stretch the reference timing (D3).
  - Studio only: `LoadingScreen.DevBridge` with "State", "Replay", "Freeze" {t}, "Stage" {name, fraction}, "Outro".
- `ReplicatedFirst.LoadingGui`: the template, made by `build.lua` (refuses to overwrite; your Studio edits stay
  yours).
- `Client/Controllers/LoadingController`: reports stages 3–5 (§4).

**Edited (additive)**
- `LobbyController`: §5 points 1–3, behind the feature check, with no new top-level locals.
- `UiScreens`: `UiScreens:InspectPreload() -> UiPreload.Inspection?`. The preload handle is a private local today.
- `AudioController` (only if D9 = hold): the Music bus waits for `Revealing`.

**Not touched**
- `Keys.UiScreens` stays at 18: the loading GUI isn't a designer screen, so UiScreens.spec, Contracts.spec and
  UiTemplatesLive keep their counts.
- InkSplat, SplatWipe, UiFx.

**Tests** (`ServerStorage.Tests.Loading.*`, created with `multi_edit` and then renamed to `X.spec`, per the MCP
sandbox rule)
- `LoadingTimeline.spec`:
  - the intro is at rest by 1.0 s; the outro cuts at 0, bursts at 0.64, is ×1.35 at 0.92, has faded by 3.35;
  - reduced motion only fades;
  - Studio "Short" fits in 1.5 s.
- `LoadingProgress.spec`:
  - the weights add up to 1; the bar never goes backwards;
  - minimum time; each timeout moves on;
  - the 45 s cap; BootState "Failed" shows the error line.
- `LoadingGate.spec`:
  - while the gate is up: no PlayIntro, no card, no deploy;
  - `Revealing` plays PlayIntro once;
  - without the module, behaviour is unchanged.
- `LoadingAssets.spec`: no id is 0, and every drop's rect is inside the sheet.
- Then the full suite, run in `task.spawn` with the summary written to an attribute (it takes 45–110 s).

---

## 8. Studio, previews and checks

- **Studio mode** (`StudioMode` attribute on LoadingScreen; `RunService:IsStudio()` only):
  - "Short", the default: no minimum time, the outro squeezed into ~1.4 s;
  - "Full";
  - "Off".

  Playtests, the QA/Playtest runner and the other sessions' captures then aren't covered for 10 s.
- **Edit preview:** the viewport-preview recipe:
  - a non-Archivable StarterGui folder;
  - `Manual` + `StepAt` at the storyboard instants (intro 0.18 / 0.5 / 1.0; idle; outro 0.7 / 1.0 / 2.0 / 2.85);
  - `screen_capture`, compared with `storyboard_reference.jpg`.

  Done at five sizes: phone, iPad 4:3, 16:9, 21:9 and 4K.
- **Play check:**
  - one Studio join in "Full", with the phase times logged to PlayerGui attributes (Play captures lag 5–8 s);
  - Studio must be in front, or RenderStepped stops.
- **Real timings:** Studio joins too fast for the bar to show its stages. One join on a published private server
  shows the real Join / Save / Lobby times, and the weights in §4 get tuned from it.

---

## 9. Devices, accessibility, failures

- **Layout:**
  - the Board is a centred, aspect-locked 16:9 frame, so the logo, texts and bar keep the reference's proportions on
    every screen;
  - the backdrop is full-bleed under the notch and top bar;
  - texts use TextScaled with a UITextSizeConstraint;
  - on phones the tip may wrap to two lines.
- **Tips (D12):**
  - first a device-neutral tip, before `game.Loaded`;
  - then the game's own `Onboarding.tips(device)` (Fire / Squid / Jump / Bomb / Special / Map, with the right key
    for keyboard, Xbox / PlayStation pads and touch);
  - plus lobby tips: Tab for quests, K for settings, F to spawn.
- **Low graphics** (`SavedQualityLevel` ≤ 3): no sparkles, 4 shot droplets, no glow.
- **Performance:**
  - about 30 GUI objects, one step function, about 11 images;
  - everything is destroyed at `Done`;
  - CanvasGroup quality or memory trouble on low-end phones falls back to fading each part (the halves don't
    overlap, so that still looks right).
- **Boot failure** (`BootState` = "Failed"): the status reads "Something went wrong. Rejoin if the game doesn't
  start." and the outro starts after 5 s, so the player isn't left on a frozen logo.

---

## 10. Build order

| Step | Work |
|---|---|
| **L0** | Your answers to §11. Check the live checksums of LobbyController and UiScreens. Tell the peer sessions which files I'll touch: the spawn-in session plans LobbyController `startSplatter` edits, and the quests session changed LobbyController / ProfileAdapter today. |
| **L1** | Art: `slice_logo.py` (the halves, masks, glow and drops, with the add-back check); the drawn effects; upload; `assets.json` |
| **L2** | Template: `build.lua` → `ReplicatedFirst.LoadingGui`; Edit captures at five sizes |
| **L3** | Runtime: LoadingScreen, LoadingBoot, the timeline, progress; Timeline / Progress / Assets specs |
| **L4** | Integration: LoadingController, the LobbyController gate, `UiScreens:InspectPreload`, (AudioController); LoadingGate spec; full suite |
| **L5** | Verify: Edit previews at the storyboard instants, a Full Studio join, a published-server join; `CHANGES.md` with checksums and the rollback (delete the three ReplicatedFirst objects; the gate falls back by itself) |

---

## 11. Decisions (my recommendation in bold)

| # | Question | Options |
|---|---|---|
| D1 | The logo says **INKSHOT**. The code, docs and earlier plans say INKWAVE, and PLAN.md D1 (name) was still open. | **Use INKSHOT on the loading screen now; renaming the rest is its own task** / rename everything now |
| D2 | Logo entrance (the reference has none: its recording starts with the logo up) | **The halves slam in and collide (needs the cut, §6)** / the whole logo splats in (no cut) / no entrance |
| D3 | Speed | **Reference speed (1×) for the loading screen** / the UI kit's 1/4 speed (the outro alone would take ~13 s) |
| D4 | Reveal | **Crossfade, like the reference** / the respawn wipe's splat hole, opening from the O |
| D5 | Power-up look | **Ink-neon chevrons (blue → purple) + lock-on ring + ink shot through the O** / the reference's gold chevrons and a bullet / just the shot |
| D6 | The red line. Bans today are only the admin `ban` command (`Players:BanAsync`; "all accounts" needs its alt-account option). | **"Cheaters get banned. Play fair!"** / the reference's "Cheating = permanent ban on all accounts, no second chances." / no line |
| D7 | Background | **Dark ink backdrop (navy, faint blue / purple splats, vignette)** / dimmed key art like the reference's gun (art to make) / a blurred live view of the lobby |
| D8 | Studio playtests | **Short by default** / Full / Off |
| D9 | Lobby music | **Hold it until the reveal, then fade it in** / let it start under the loading screen |
| D10 | Sound (the reference has none) | **A splat on the intro impact; a shot and a whoosh on the zoom (AudioConfig cues if they fit, else new sounds)** / silent |
| D11 | Roblox chat and top bar | **Leave them, like the reference** / hide the chat window while loading |
| D12 | Tips | **Onboarding's device-aware tips + 3 lobby tips** / your own list. Onboarding's texts say "squid" and "Super Jump", which the IP review flagged as Splatoon terms. |

---

## 12. Risks and gotchas

- **ReplicatedFirst runs first:**
  - nothing from ReplicatedStorage can be required before `game.Loaded`;
  - the script's own siblings can still be replicating when it starts (WaitForChild);
  - Roblox's own join screen (icon and name) always shows for the first moment. The custom screen can only take over
    from there.
- **Studio is too fast** to show the stages. Tune the weights on a published server.
- **InkSync / Rojo can overwrite Studio-only scripts:** keep local copies under `code/` plus `CHANGES.md`, as for
  every feature.
- **LobbyController** is at 199 / 200 locals and other sessions are editing it: announce the edit and compare
  checksums before pushing.
- **CanvasGroup:** check full-screen quality and memory on a phone; fall back to per-part fades.
- **Images:** ≤ 1024 px; uploads by LiamBorn; check permission in Play.
- **The screen is visual only:** it blocks no scripts and controllers keep booting under it. Only the lobby's SPAWN
  is gated.
- **Never trap the player:** the 45 s cap, plus the failed-boot path.
- **Studio must be drawing** (window in front) for any timing check. Play-mode captures lag 5–8 s, so verify motion
  with Edit `StepAt` captures and logs.
