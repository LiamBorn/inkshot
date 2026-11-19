# CTF Gameplay HUD (Figma) — 2026-11-11

Figma: Splatoon UI › InkShot, GROUP `CTF Gameplay HUD` 1997:216 at (133278, 147), 1920×1080, no frames.
Source: `source.webp` (the user's 2000×1125 screenshot of a Rivals-style Capture the Flag match), scaled whole to 1920×1080.

Sections: Screen Mask · Game View (Preview Only) · Dot Grid (Overlay) · Objective (icon + "Capture the flag!") ·
Score Banner (traced outline, Blue Team / Timer / Red Team bodies, tabs, 3 + 3 glowing spikes, "First to 15!", 5, 03:04, 10) ·
Player Cards (7: outline, textured body, corner tab, "#1", score) · Emote Slots (4: pill, accent, key box, X, label) ·
Health (shield icon, HP, Health Bar: ring, track, gradient fill, 2 shines, 3 dividers) · Ability Slots (3, slot 2 = cooldown
shade + "2s") · Reference (hidden, locked).

Textures (ui-resources.com, the site states no licence; credit kept here):
- **"wave"** (id 521843805, "Random provided Wave texture", Textures/Dump) → `art/wave_streaks.png` (inverted, auto-contrast,
  blur 1.5, gamma 2) = the white streaks on every team-coloured body: a SCREEN layer at 70 %, rotated +27°, over an editable
  "Colour" gradient, masked by the shape (`Streak Texture (ui-resources)`). Recolour = change the Colour gradient.
- "Swirl Pattern" (id 481097356) was tried first and dropped: its marble look was busier than the reference's smooth sweeps.
- The dot grid is a 24 px tile made here (`art/dot_tile.png`, TILE at scaling 0.5, layer opacity 35 %), phase-matched to the
  screenshot's lattice (dots at x ≡ 23, y ≡ 11 mod 24).

Fonts: Montserrat Black Italic (all numbers, labels) and ExtraBold (timer) stand in for the game's font.
Render vs reference: mean difference 5.8 / 255 over the whole screen; card colours within ~10 levels.
Scripts: `scripts/prep.py` (background clean-up, dot removal, banner tracing), `vt.py` (tracer), `pair.py` (comparisons).
