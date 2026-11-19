# Loading screen v2 — build record (2026-10-11)

Request: "Now make this loading screen live within the game and replace the current one." Built from PLAN.md with every
recommendation (the user picked no decisions), using the user's transparent NL logo (no tile).

## In the WIP place

| Where | What |
|---|---|
| `ReplicatedFirst.LoadingScreen` (core, edited) | `Style()` / `TemplateName()`; the attribute `Style` picks the look ("V2" by default once v2's parts exist, "V1" = rollback); `newScreen` creates the screen in that style; `CORE` (stages, beats, Studio mode, `Emit`) is shared with V2 (`_core` for specs); DevBridge gains `Tap` / `Shoot`, and `Replay` / `Freeze` take `Dev` |
| `ReplicatedFirst.LoadingScreen.V2` (new) | v2's look and runtime: studio card, INKSHOT pop, dev silhouette with the typed tip bubble and the easter eggs, LOADING bar, blur reveal; pure beats for specs |
| `ReplicatedFirst.LoadingGuiV2` (new) | the template, built by `code/build_v2.lua` (211 descendants) |
| `ReplicatedFirst.LoadingBoot` (edited) | unless Style is "V1", it waits for LoadingGuiV2 and the V2 module first (no accidental v1 on a slow replication) |
| `ServerStorage.Tests.Loading.LoadingV2.spec` (new) | 16 tests: template contract, pure beats, card → logo → bubble, no early reveal, reveal + events, 5-tap secret, crosshair shot, Studio Short, Night, the Style switch |

Not touched: LoadingController, LobbyController (the gate keeps working off the same Revealing / Done events),
UiScreens, AudioController, v1's look and template (`LoadingGui` stays, for rollback).

## Art (art/assets.json; uploaded as LiamBorn, all load in Edit)

`NL_N` 134122149159867, `NL_L` 135323442212311, `NL_N_Mask` 101109486255694, `NL_L_Mask` 88158618245615 (cut from
the user's transparent logo by `tools/make_nl2.py`), `SoftGlow` 107213789844223. Reused from v1: the INKSHOT halves and
masks, the reticle, the vignette, InkSplat's splats. The devs' avatars are runtime `rbxthumb` Avatar 420 (Liam
68666864, Night 2353469988), tinted dark.

## Behaviour (1x; PLAN.md §3 has every beat)

- Studio card: N and L fly in as silhouettes (0.72 s), thud, fill white from the bottom (0.86–1.28 s), land with a glow,
  a ring and droplets, a shine and the "NightKillerYT × LiamBorn" caption, tumble out (2.14–2.66 s).
- INKSHOT pops at 2.74 s (0.86 → 1.035 → 1), glow, droplets; a 4 px float and a shine every 3.5 s.
- Dev (Liam or Night at random) in the bottom-left, a typed bubble: their welcome line (or the 1-in-20 rare line), then
  tips (the device's own from LoadingController) and their jokes every 5 s.
- LOADING / percentage / ink bar / status, real stages as v1 (from 0, FillRate 0.55/s, never back, 45 s cap, failed
  boot after 5 s). READY! at 100 %.
- Reveal when loading is done and the logo has shown 1.2 s: READY!, +0.32 s the screen fades (0.5 s) as the logo pushes
  ×1.12 and Revealing fires (the lobby's entrance plays); a `Lighting.LoadingRevealBlur` (Size 28) holds 0.3 s and
  clears over 1.4 s, then is destroyed. Done at the end of the fade.
- Easter eggs: tap the dev (replies, 5th = real colours + thank-you); click the crosshair O (lock-on ring, an ink splat
  on the screen that drips and dries, "Nice shot!").
- Studio "Short" (default in Studio): no studio card, ready 0.6 s after the logo, 0.8 s blur.
- Reduced motion: fades only, no blur. Low graphics: no droplets or trails.

## Rollback

Set the attribute `Style` on `ReplicatedFirst.LoadingScreen` to `"V1"` (v1 comes back at once). To remove v2 entirely:
also delete `ReplicatedFirst.LoadingGuiV2` and `ReplicatedFirst.LoadingScreen.V2`; originals in `code/orig/`.

## Checksums ((h*31+byte) mod 2^32; `code/` copies are identical)

| Script | Before | After |
|---|---|---|
| ReplicatedFirst.LoadingScreen | 3932223795 | 2168065807 |
| ReplicatedFirst.LoadingScreen.V2 | — | 2282804751 |
| ReplicatedFirst.LoadingBoot | 1583596982 | 3090781581 |
| Tests.Loading.LoadingV2.spec | — | 372330076 |

Attributes on `ReplicatedFirst.LoadingScreen`: `Style = "V2"`, `StudioMode = "Short"`. Originals: `code/orig/`.

## Verified

- Specs: Loading/ 67 passed (v1's 51 + LoadingV2 16). Full suite 4504 passed, 7 failed, 92 skipped with Studio in
  the background; the 6 timing specs (LobbyDrips, LobbySpawnShine ×2, UiFx Button ×2, UiFxOoze) then passed with Studio
  drawing (LobbyDrips on a re-run alone), and TidewaterPlaza "TestingMap validates" is the known map-content failure.
- Edit captures (`media/live/edit_*`): the fly-in silhouettes with trails, the bottom-up fill, the landing ring and
  droplets with Night speaking, the loading state with the INKSHOT logo and the striped bar.
- Studio join in "Full": `[LoadingScreen] V2 Liam: 2.93 Join, 2.93 Boot, 2.93 intro, 2.93 Save, 4.17 Lobby, 6.69
  Pictures, 6.89 ready, 7.22 reveal, 7.75 done`, no errors. Afterwards: the GUI and the reveal blur were gone,
  LobbyController's gate released (LoadingHeld / LoadingUp false, the entrance played), the bundle card popped.
- In Play (`media/live/play_*`): a DevBridge Replay drew correctly; 5 taps gave "Hey!" → "Stop poking me!" → "I'm
  loading as fast as I can!" → "Okay, okay..." → the secret (Liam in colour, gold bubble); Shoot gave the screen splat and
  "Nice shot!" (Night); a real mouse click on the dev's Hit button registered exactly one tap.
- Not yet: a published-server join, a phone-size capture, reduced motion seen live.

## Fix: 10-second minimum (2026-10-11)

Request: "Increase the loading screen time make the loading screen take 10 seconds for a player to load".

- The screen now stays up **at least `MinSeconds` = 10 s**, from its first frame until it's gone, in every mode
  (Full, Studio Short). READY waits until `MinSeconds − ReadyHold − FadeDur`, so the fade ends at about 10 s. A slower
  load still takes longer: the stages and the 45 s cap are unchanged.
- The bar is paced to fill evenly to 100 % about 0.25 s before that READY (`clamp01(t / fillBy)` caps the paced fill),
  so a quick join fills over the whole 10 s instead of sitting full.
- Tune it without code with the number attribute `MinSeconds` on `ReplicatedFirst.LoadingScreen` (not set = 10;
  0 = the old behaviour). It can also be passed as an option (`MinSeconds`). `Screen:Inspect().MinSeconds` reports it.
- Specs: the Short test passes `MinSeconds = 0`. New tests: "stays up at least 10 s even when loading is done at once,
  the bar filling over the whole time", and "takes the minimum from MinSeconds when given" (6 s). Loading/: **69 passed**.
- Studio joins (Short), the first after reopening the place:
  - cold: `4.12 intro, 10.05 Pictures, 10.12 ready, 10.85 done` (the real loading was the slow part);
  - warm: `2.20 intro, 5.67 Pictures, 9.41 ready, 9.61 reveal, 10.15 done` (the minimum held READY).

  Both times the GUI and the reveal blur were gone afterwards.

| Script | Before | After |
|---|---|---|
| ReplicatedFirst.LoadingScreen.V2 | 2282804751 | 1353085820 |
| Tests.Loading.LoadingV2.spec | 372330076 | 2014560995 |
