# TDM Gameplay HUD (Figma) — 2026-11-11

Figma: Splatoon UI › InkShot, GROUP `TDM Gameplay HUD` 1961:198 at (133278, 147), 1920×1080.
Source: `source.webp` (the user's 2000×1301 video-player frame). Game viewport x 1..1998, y 109.5..1240 mapped whole to
1920×1080 (sx 0.9614, sy 0.9553), see `scripts/mapping.py`. The player chrome (progress bar, mouse cursor) is not game UI and
was painted out of the background.

- `art/game_view.png` = the scene with every HUD piece painted out (`scripts/prep.py`), `art/reference.png` = the untouched crop
  (hidden, locked "Reference" layer), `art/map_art.png` = minimap picture with the player arrow and enemy ping painted out
  (both rebuilt as vectors), the rest = white alpha cut-outs used as masks under a "Colour" rectangle (recolourable).
- Text is live Barlow Semi Condensed (SemiBold / Bold). Names in the HUD (VANGUARD, EMBER, KR-7 CARBINE, Lumen, Vex, NOVA,
  Wraithe, Cinder, Juno, KITCHEN) are the source video's placeholders.
- `figma_render.png` = the Figma render after fixes (mean difference vs the reference 1.06 / 255).
