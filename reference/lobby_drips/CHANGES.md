# Lobby plate drips (WIP place, 2026-10-05)

User request: hovering the lobby's **GAMEMODES**, **SPAWN** and **PASS** buttons should make the droplets right under each button drip, like the reference video (`Screen Recording 2026-10-05 at 11.06.55 PM.mov`).

## The reference, measured

The reference is a Splatoon timer with one drop hanging under it. 30 fps frames, plus the drop's bottom edge measured frame by frame, give this loop (about 3.9 s per cycle):

| Phase | Time | Motion |
| --- | --- | --- |
| Run | 1.3 s | Slides down, starting quickly and slowing at the bottom |
| Hang | 0.4 s | Stays at the bottom |
| Pull | 0.8 s | Pulled back up, starting slowly and snapping up at the end |
| Rest | 1.4 s | Stays tucked up, then runs down again |

## What changed in Studio

| Where | Change |
| --- | --- |
| `StarterGui.UI.LobbyScreen.Screen.BottomPlates.{Orange,Lime,Purple}Plate` | Changes to each plate, all made by `apply_template.lua`:<br>• `Plate` uses the same art without its two bottom droplets.<br>• The droplets are separate pictures, `Drip1` (left) and `Drip2` (right). They use ZIndex 0, behind the art, and anchors 0.5, 0.5. Each is placed at its Figma rect with `DX`/`DY`/`DW`/`DH`.<br>• The plate's attribute is `DripStyle = "Ooze"`. |
| `StarterPlayerScripts.Client.UI.UiFx` | The new opt-in **"Ooze"** drip style; details below. Checksum 1314034254 → **2691888549**. |
| `…UI.UiFx.DripMath` | The ooze curve (`DripMath.Ooze`, `oozeStretch`, `oozePeriod`, `styleOf`). Checksum 2075101420 → **737652465**. |
| `ServerStorage.Tests.UIKit["UiFxOoze.spec"]` | New, 10 tests: the curve and the button behaviour. Checksum 3362530675. |
| `ServerStorage.Tests.Lobby["LobbyDrips.spec"]` | New, 2 tests: the live template, and the bound lobby screen (the real binder on a clone). Checksum 754769032. |

The lobby binder (`LobbyController/Screens/LobbyScreen`) is **unchanged**. It already binds each plate with `UiFx.Button(plate)`, and UiFx now reads the plate's `DripStyle` attribute.

## The "Ooze" drip style (UiFx)

A button opts in with `DripStyle = "Ooze"`, either as an option to `UiFx.Button` or as an attribute on the button (designer-friendly). Every other button keeps the kit's drips exactly as before: hidden at rest, growing out on hover.

- **At rest:** the drips show their authored shape. They are part of the design.
- **Hover or gamepad selection:** the drips loop the reference motion. Each drip stretches down from a fixed top: it runs to about 1.5–1.66× its height, hangs, is pulled up to about 0.7×, rests, and runs again.
  - The first run starts at once from wherever the drip is.
  - The second drip of a plate starts 0.35 s later and is a little longer, so the two never move as one.
- **Leave:** back to the authored shape in 0.22 s. The same happens on `Reset` (the screen hides), on disable, and on `Destroy`.
- **Click:** the kit's usual splash (pull up, drop fast). The loop then resumes if the plate is still hovered.
- **Touch:** the kit's press drip, then back to the authored shape.
- **Reduced motion:** the drips keep their authored shape.

How it works:
- A frame-driven loop (`RunService.Heartbeat`) takes each drip's stretch from the shared pure function `DripMath.oozeStretch`. Specs test that same function.
- The loop runs only while a plate is hovered, and stops as soon as the button is left, reset, disabled or destroyed.
- `DripSet:IsOozing()` and `GetState().Oozing` / `.Style` support specs and DevBridges.

## The art

All of it comes from Figma Group 367, exported at 2× on a transparent temporary page, which was deleted afterwards.

- **Droplet layers:**
  - GAMEMODES: "Bubble 1" / "Bubble 5" in Group 369.
  - SPAWN: "Bubble 6" / "Bubble 5" in Group 368.
  - PASS: "Bubble 6" / "Bubble 5" in Group 370.
- **Plates without droplets:** same framing as the live pictures (`../group367_export/layers/*Blob.png`).
- **Checks:**
  - The re-exported plates *with* droplets match the live pictures (mean difference about 0.2 / 255).
  - Each droplet composited behind its droplet-free plate rebuilds the original (max difference 17 / 255, anti-aliasing).
- **Asset ids:** in `assets.json`.

## Verified

- **Edit-mode previews:**
  - `preview_rest_long_short.jpg`: GAMEMODES at rest, SPAWN fully run down (1.6×), PASS pulled up (0.7×).
  - A real-time sample of SPAWN's drips on a hover. Drip 1 runs 1.0 → 1.5 by 1.3 s, hangs, is at 0.72 by 2.5 s and runs again at 3.9 s. Drip 2 follows 0.35 s later. Leaving brings both back to 1.0 within 0.25 s.
- **Tests:**
  - UiFxOoze: 10 passed.
  - LobbyDrips: 2 passed.
  - UIKit: 93 passed, 0 failed.
  - Lobby: 132 passed, 0 failed.
  - **Full suite: 3215 passed, 0 failed, 88 skipped.**
  - The timed tests in UiFxOoze.spec and LobbyDrips.spec need Studio to be drawing, like UiFx.spec's motion test. With Studio in the background, Edit-mode tweens don't advance. A one-off failure there is the window, not the code: re-run with Studio in front.

- **Playtest** (Studio, 1920×1080, a real mouse hover, drip heights logged every frame on the client):
  - Before the hover, SPAWN's droplets sit at their authored size, 40 px.
  - While hovered, SPAWN's left drip runs to 1.56× in about 1.3 s, hangs, is pulled up to 0.75×, rests, and runs again about every 4 s. The figures include the kit's 4 % hover grow on the button: 1.5× and 0.72× without it.
  - Leaving brings it back to 1.00.
  - GAMEMODES and PASS also peak at 1.56× while hovered and are back at 1.00 after.
  - The other plates don't move while one is hovered.
  - No errors in the output.
  - Screenshot: `playtest_hover_spawn.jpg`. `drip_preview.gif` is an offline render of the same art and curve.
  - The playtest used the Studio test profile only.

## Re-apply after an InkSync / Rojo overwrite

1. Serve this folder with `python3 server.py`. It serves files on port 8803 and saves POSTs to `received/`.
2. **UiFx / DripMath:** `code/patch_uifx.py` rebuilds `code/UiFx.lua` and `code/DripMath.lua` from fresh pulls (anchored edits that fail loudly). Push them with `ScriptEditorService:UpdateSourceAsync` after checking the live checksums.
3. **Template:** run `apply_template.lua` in Studio. It checks everything first and refuses to run twice.
4. **Specs:** `code/UiFxOoze.spec.lua` and `code/LobbyDrips.spec.lua`. Create each with multi_edit under a plain name, push the source, then rename it to `*.spec`.

## Undo

1. Run `rollback_template.lua`. It restores the plate art and removes the drips and the attribute.
2. Optionally restore `code/UiFx.before.lua` and `code/DripMath.before.lua`. Nothing else uses the Ooze style.
3. Delete the two new specs.


# SPAWN shine (2026-10-06)

User request: every couple of seconds, a transparent line should sweep across the lobby's SPAWN button, as in the reference video (`Screen Recording 2026-10-06 at 8.17.34 AM.mov`).

## The reference, measured

In 0.1 s frames, a soft white diagonal band crosses the button from left to right.
- **Shape:** the band leans like "/". It stays inside the button's shape and lights up its outline as it passes.
- **Timing:** one pass every 2.0 s. Each pass crosses the visible button in about 0.55–0.6 s at a near-even speed.

## What changed in Studio

| Where | Change |
| --- | --- |
| `…UI.UiFx` (`UiFx.Shine`) | Three opt-in options. Without them nothing changes (the GameplayScreen special shine is untouched). Checksum 2691888549 → **4162576909**.<br>• `Sweep`: seconds a pass takes. Default 35 % of `Period`.<br>• `Easing`: the pass's easing. Default Sine.<br>• `Mask`: the band's shape, needed for coloured art. A copy of coloured art can't brighten it, so the band uses a white silhouette instead. |
| `…LobbyController.Screens.LobbyScreen` (binder) | Changes to the binder (`code/patch_shine.py`). Checksum 1468780772 → 3244735602 → **2811202850** (band strength tuned).<br>• `LobbyScreen.SpawnShine`: Period 2, Sweep 0.8, Linear easing, Width 0.2, Strength 1, Rotation 20.<br>• The binder puts `UiFx.Shine` on SPAWN's plate art while SPAWN can be pressed (`SetSpawn`). It removes it while deploying or waiting, and on `Destroy`.<br>• `Inspect().SpawnShine`.<br>• Art without a `ShineMask` gets no shine. This covers Group 315's rollback art. |
| `StarterGui.UI.LobbyScreen…LimePlate.Plate` | Attribute `ShineMask = rbxassetid://106349886044129`: SPAWN's body and outline as a white silhouette, without the floating bubbles (`layers/LimeShineMask.png`). |
| `ServerStorage.Tests.Lobby["LobbySpawnShine.spec"]` | New, 4 tests. Checksum 3020205923.<br>• The template's mask.<br>• The bound screen: the shine is on SPAWN only, a full pass happens within a period, it's off while SPAWN is disabled and back when ready, and it's removed on Destroy.<br>• None with reduced motion.<br>• `UiFx.Shine`'s new options, and its unchanged defaults. |

## Verified

- **Studio preview:** the real binder on a clone, with the band frozen mid-pass.
  - `preview_spawn_shine.jpg` is the first try (0.85 strength).
  - `preview_spawn_shine_strong.jpg` is the shipped look: a bright white streak that also lights the top outline.
- **Repeating tweens (measured):** a repeating tween waits its DelayTime before every pass and holds the end value meanwhile. That's why the band rests off the right edge between passes.
- **Tests:**
  - LobbySpawnShine 4/4, LobbyDrips 2/2, all 35 UiFx tests.
  - **Full suite: 3221 passed, 0 failed, 88 skipped.**
  - An earlier full run took 90 s, because Studio was throttled, and one drip test missed its fixed wait. LobbyDrips.spec and UiFxOoze.spec now wait until the drips have settled (up to 2 s) instead of a fixed time. New checksums 1716747175 / 3848735315.
- **Playtest:**
  - In the real lobby, SPAWN ("Press F", state Ready) carries the shine with the mask image.
  - Sampled every 0.25 s, the band crosses the plate, rests off the right edge, and crosses again about 2 s later.
  - The client drew only about 15 fps (Studio in the background), and the tweens still ran.
  - `playtest_spawn_shine.jpg` shows the band frozen mid-pass; the 3D scene is black in play-mode captures.
  - `spawn_shine_preview.gif` is an offline render of the same mask and settings.

## Undo

1. Remove the `ShineMask` attribute. Without it, the binder adds no shine.
2. For a full revert:
   - Restore `code/LobbyScreen.before.lua` (the binder) and `code/UiFx.shine.before.lua` (UiFx).
   - Delete `LobbySpawnShine.spec`.
