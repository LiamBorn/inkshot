# GamemodeSelector background + TDM / FFA frames (2026-11-13)

The user (Splatoon UI › InkShot, group "GamemodeSelector"):
"Within 'GamemodeSelector' change up the background style to match the 1st image. Also … Create Frames for
'Team Deathmatch' & 'Free For All' (Make sure its the same size as the other frames within the 2nd image by taking up
the entire screen)".

- `ref1_inspect_background.webp`: the INSPECT card picture frame (1920 × 1080 at -8679, 15636; fill black 80 % + image,
  BFBFBF stroke). Its background, sampled from `ref1_frame_crop.png`: vertical gradient #382970 (top) → #251A4B (middle)
  → #140F2D (bottom); a soft warm glow behind the subject (#43253C, reddish-purple); lighter purple ink splats in the
  bottom-right / left corners (#372F52 on #16112E).
- `ref2_gamemode_selector.webp`: the GamemodeSelector frame today: dark grey game-view background, CLASSIC GAMEMODES
  header, CTF / TDM / FFA cards, a white torn-paper "Capture the Flag" panel, party slots, version line.

Status: not started in Figma. The claude.ai Figma connector used until 11-12 was removed from this session's
configuration, and the Figma plugin connector needs to be signed in first.

2026-11-13 (session 2): still blocked. This session has no claude.ai Figma connector (none listed) and
plugin:figma:figma reports needs_auth, so nothing was changed in Figma. Seen in image 2's layer tree: a
"News 1 (STORY MODE)" group (Subtitle, Title, Mechanic's Shack › Panel) sits just above GamemodeSelector; it is
probably the torn-paper "Capture the Flag" panel, i.e. one candidate for "the other frames". Check in Figma first.

2026-11-13 (session 3, 12:4x): the Gamemode Selector plan (`reference/gamemode_selector`, PLAN D1 ★) draws this purple background in its preview videos from the colours above (gradient + #43253C glow + two #372F52 InkSplat splats). Figma is still untouched (needs_auth). The TDM / FFA full-screen frames are its open question D20.
