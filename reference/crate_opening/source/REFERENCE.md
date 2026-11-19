# Rivals case opening, measured (2026-11-11)

Source: YouTube eO3Wm9Ps7UE ("I Opened 100 SKIN CASES In Roblox Rivals"), 1920 × 1080, **60 fps**, 12:42.
Studied in the built-in browser without downloading the video: frames drawn to a canvas at exact `currentTime`
steps (1/60 s, 1/30 s, 0.1–0.5 s), sheets saved from the browser captures into `frames/` (local study record only,
not published). The facecam and the "LEGENDARY 17/20" counter are the YouTuber's edits, not game UI.

## The ×9 opening (press at 3:20.78; times below are seconds after the press)

| t (s) | Video | What happens | Measured |
|---|---|---|---|
| −4.5 … 0 | 3:16.2–3:20.75 | Backpack over a dark, blurred lobby; "Skin Case" pop-up: case picture, ×9, VIEW (blue) + Use ×1 / ×3 / ×9 (green) | — |
| 0 | 3:20.78 | Use ×9 pressed: the Backpack and the pop-up vanish in ONE frame (no close animation) | 0 ms |
| 0 … 0.25 | 3:20.78–3:21.03 | the lobby comes back under a dark purple zoom-blur that clears | ≈ 0.25 s, fast start |
| 0.14 … 0.45 | 3:20.92–3:21.23 | nine dark cases APPEAR DIRECTLY ON THE GROUND around the player, one after another (corrected 2026-11-11, round 4: the first read said "thrown out of the player"; at 1/60 s, sheets `frames/r4_*`, they appear on the ground and rock; the user saw the same) | ≈ 2 frames (≈ 35 ms) apart |
| 0.45 … 0.85 | 3:21.23–3:21.63 | the cases rock to rest around the player, tilted, some resting on each other | at rest by ≈ +0.6 s |
| 0.85 … 2.9 | 3:21.63–3:23.70 | the cases sit; at most a faint rattle | ≈ 2.1 s wait |
| 2.92 … 3.8 | 3:23.70–3:24.60 | the cases open ONE AT A TIME: the lid flips up (≈ 0.1 s) and the item pops out above it | ≈ 0.1 s apart (9 in ≈ 0.9 s) |
| each pop | e.g. 3:23.94–3:23.97 | the card grows from ≈ 0.5 to full size in 3–4 frames, no visible overshoot | ≈ 50–70 ms |
| after the pop | 3:23.97–3:25.3 | the card drifts up slowly and settles; it then floats in place | ≈ 16 px (1080p) in the first 0.1 s |
| 3.8 … 7.8 | 3:24.6–3:28.6 | the cards float over their open, empty cases; other players walk through | ≈ 4 s hold |
| 7.82 … 8.5 | 3:28.60–3:29.30 | the cards zip back INTO THE PLAYER one by one, each leaving a streak in its rarity colour, a white sparkle at the player | ≈ 0.1 s each, ≈ 80 ms apart |
| 8.5 + | 3:29.5 | (the video cuts to the facecam) | — |

## The card (billboard in the world)

- A **square** in the rarity colour (a light-to-dark vertical gradient: green "Compound Bow" 0:35, red / black
  "Pixel Flamethrower", purple "Glitter Warp"), the item art drawn BIGGER than the square so it pokes out of it
  (the Nuke Launcher's rocket, the flamethrower's barrel), and the item name in white with a dark outline under it.
- It lives in the 3-D world: size by distance (nearer = bigger), hidden behind nothing (always on top of the floor),
  seen by every player in the lobby (0:34–0:36: a single card floating beside the opener while others stand by).
- No reel, no spinner, no results panel, no slam text, no camera shake, no bounce on the cards, no idle bob beyond
  the slow drift. The empty cases stay on the floor until the cards leave.

## ×1 (0:29.2–0:36.5, jump-cut)

- The same beats with one case: it lands just in front of the player (third-person camera behind them), opens, one
  card floats beside the player ("Compound Bow", green) for several seconds.

## After (4:14, 4:20)

- Re-opening the Backpack blurs the lobby again; the case shows its new count (×33 → ×31 → ×30) and the new items wear
  a "+1" badge.

## What this plan copies (pace and character), and what it doesn't

- Copies: the press → instant close; cases appearing on the ground around the player (round 4); a short wait; cases opening one at a
  time with a ≈ 0.1 s stagger; cards popping in ≈ 60 ms; a ≈ 4 s hold; the cards pulled back one by one.
- INKSHOT's own look instead of Rivals': the user's rarity cards (CrateOpeningUI), FredokaOne, ink splats, the
  game's crates (Koi chest / Default crates) and the game's ink VFX.
- The user's own addition: at the end the cards fly into the **Inventory button**, not into the player.
