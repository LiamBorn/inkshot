# Tutorial gameplay HUD (ROUND WON frame) → Figma

- 2026-11-15. The user first sent ref_gameplay_hud.webp ("Now Build this one"), then mid-build "Actually do this picture instead" → ref_round_won.webp (2000×1301 video frame, game view y 137..1188).
- Figma: "Splatoon UI" InkShot page, GROUP "Tutorial Gameplay HUD · Round Won" 2116:41 at (135298, 147), 1920×1080. Groups only (0 frames), 25 live texts.
- Mapping: X = x×0.96; top Y = (y−137)×0.96; centre Y = 540+(y−662.5)×0.96; bottom Y = 1080−(1188−y)×0.96.
- art/: reference_gameview.png (hidden locked Reference, 1920×1010 top-aligned), preview_background.png (HUD painted out + blurred; "Game View (Preview Only, not UI)"), icon_rifle/pistol/bat.png (placeholder cut-outs from the screenshot).
- figma_board_final.png = final Figma screenshot.
- Later 2026-11-15: the shared parts were swapped for clones of the Pick A Map board's (2116:220) so both boards match: Roblox Top Bar 2124:38, Tutorial Progress 2124:56, Match Bar 2124:77 (state set for this frame: L4/L3 won, blue eliminated with skull, timer 1.3), Level 2124:103. My first versions were deleted.

## Rocket launcher frame (2026-11-15, "now do this")
- ref_rocket_launcher.webp: 2000×1135 full-screen capture (no window chrome). Mapping X = x×0.96; top Y = y×0.96; centre Y = y×0.96−4.8; bottom Y = y×0.96−9.6.
- This capture's pixel-sized UI (Roblox topbar, LEVEL badge, health bar, weapon panel, build lines) is ~1.3× the video's; the score bar (scale-sized) is the same size.
- Figma: GROUP "Gameplay HUD · Rocket Launcher" 2128:38 at (137318, 147), cloned from the Round Won board and set to this frame: Tutorial Progress / Kill Feed / Round Result / Elimination removed; Match Bar = 1 red point won, blue alive (cyan border, avatar), timer 1:17; Level icon = local player head; Health Bar shown (+ faint Dot Texture); Weapon Panel = Rocket Launcher selected (magenta rarity frame + glow, white bottom strip, magenta slab), 1 | ∞, slanted Quick Utility panel; Crosshair ticks at ±69..85 px and one solid quarter-circle Ammo Arc (1 round); Roblox chat icon = filled bubble (outline icon + badge hidden).
- art_rocket/: reference.png, preview_background.png, icon_rocket.png, avatar_red.png, avatar_blue.png, avatar_local_head.png (placeholders). figma_board_rocket_final.png = final screenshot.
