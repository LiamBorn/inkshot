# LobbyHUD — the PLAY button replaces the jelly SPAWN, LIVE in WIP (2026-11-06)

The user (Figma screenshot, "LobbyHUDNewPolished1" › Play Button): "Replace the old "Spawn" button within the LobbyHUD
with the new one (See Image) 1. Make sure to include an animation & tween for this button 2. Make sure its scaled for
all devices (Mobile, Console, and PC) 3. Make sure its the same size as the previous button".

Figma: `1727:38` "Play Button" in `1256:83` at 863–1057 × 858–932 (194 × 74): `Border` 1727:39 (white ticket shape:
a 7 px step in the top edge after x 103, a 6 px step in the bottom edge before x 108; drop shadow 0 / 2.9 / r 3.8 /
black 45 %), `Fill` 1727:40 (#141418, 868–1052 × 868–922.9), `Label` 1727:41 "PLAY" Fredoka Bold 30 white, centred. The
jelly SPAWN group (440) is gone from the frame and the two party squares moved by (−25, +27) to 1072 / 1128, 870.

## What is live now

| Instance | What |
|---|---|
| `StarterGui.UI.LobbyScreen` | the PLAY version (gui `SpawnDesign = "Play"`, `SpawnTitle = "PLAY"`, `SpawningStem = "JOINING"`, `SpawnSize = 1.55`, `SpawnSizeJelly = 1.25`); every other switch kept (bar, badges off, BottomDrop 18, sizes …) |
| `Drafts.LobbyScreen_PolishedJelly` | the jelly SPAWN lobby (rollback) |

`Screen.SpawnBtn` (box 858.16–1062.16 × 856.04–940.04 = the border picture with its shadow; aspect 204 : 84;
attribute `Pivot = (960, 932)`, its bottom centre):
- `Body` { `Border` ImageLabel 113349879346074 (white + shadow, tinted by HudPolished), `Fill` Frame #141418 }
- `Title` { `Text` "PLAY" FredokaOne, white, no stroke (Figma has none); 170 × 34.65 on Figma's label centre }
- `Keycap` (hidden unless gui `SpawnKeycap`), now at the button's top-right corner.
`Screen.Party` moved (−25, +27) like Figma.

**Same size as the previous button:** the jelly's body (219 × 100) at its SpawnSize 1.25 was ≈ 274 × 125 px at 1080p;
PLAY (194 × 74) at `SpawnSize = 1.55` is 301 × 115 px: the same footprint (area ratio 1.01, spec-checked). Adjust with
`SpawnSize` (1 = Figma's 194 × 74).

## Motion (HudPolished + `Motion.Play`)

SPAWN's own motion carries over to the PLAY section: the opening land (it pops in with the bottom row, then PLAY stamps
in), the hover lift (+6 % and 4 px up, 0.18 s in / 0.16 s out), the focus step-back pulse, the quick pop back from
menus, the deploy exit, the lime ink ring + drops on a press (now from PLAY's centre). New for PLAY:

| What | Tween |
|---|---|
| Hover | the white border turns lime #B2F02C and the dark fill lifts to #22252E (with the hover value, 0.18 s in) |
| Press | the button pops 0.93 → 1.06 → 1 in 0.26 s (body and label together; the jelly's squash-stretch is not used) |
| At rest | a soft breath (up to +1.2 % every 2.2 s, about its centre) and a white shine band (28 %) sweeping across the fill every 2 s |
| Joining | "JOINING." / ".." / "..." cycling, the border pulsing lime every 0.7 s, the shine every 0.9 s |

## Devices (Edit preview + spec)

| Layout | PLAY drawn | gap to the bar | gap to the party | touch target |
|---|---|---|---|---|
| PC 1920 × 1080 / 21:9 | 301 × 115 px | 27.5 | 23 | 316 × 130 |
| Tablet 1024 × 768 | 214 × 82 | 19.6 | 16.5 | 225 × 93 |
| Phone 844 × 390 / 667 × 375 | 109 × 41 / 104 × 40 | 12 | 8 | 114 × 47 / 110 × 45 (≥ 44 pt) |
| TV 1920 × 1080 | 337 × 128 (safe area) | 30.8 | 26 | — |

## Code (checksum = (h*31+byte) % 2^32)

| Script | Bytes | Checksum | Was | Change |
|---|---|---|---|---|
| `LobbyScreen.HudPolished` | 105778 | 3454057821 | 102178 / 903435764 | `HudPolished.spawnWords` (gui SpawnTitle / SpawningStem), `HudPolished.spawnPivot` (SpawnBtn `Pivot`) used in place of SPAWN_PIVOT; the PLAY body / border / fill motion; the shine band on the fill; press / opening rings at PLAY's centre; title pops with the body; `Inspect().Play`, `.SpawnPivot` |
| `LobbyScreen.HudPolished.Motion` | 19451 | 851219963 | 18805 / 451964712 | `Motion.Play` (Breath, periods, Border lime, Fill, Shine) |
| spec `Lobby/LobbyHudPolished` | 69998 | 2101357803 | 62604 / 4202771887 | `template()` prefers the parked jelly (the jelly cases keep testing the rollback); `playTemplate()`; new describe "the PLAY button": defaults, template, same size + every device, motion |

Without the PLAY parts and attributes HudPolished draws the jelly exactly as before (the defaults are SPAWN's words and
pivot). Pushes: `multi_edit` (Motion, HudPolished) and an `execute_luau` splice for the spec (its name has a dot).
Lesson: `multi_edit`'s `replace_all` silently did nothing (2 edits lost, caught by the checksum): give every edit a
unique context instead.

Art: `art/final/play_border.png` 408 × 168 (12300 / 2203742205) → 113349879346074 (Figma TEMP page with a transparent
background, deleted; lock taken and released). Builder: `tools/build_play.lua` (5878 / 1970655738).

## Checks

- Draft: anchors 0.5 everywhere (0 off); Edit preview with the real binder (`captures/preview_rest.jpg`,
  `preview_hover.jpg`): PLAY, hover lime + lift, the shine on ~half the samples, press 0.94 → 1.07, JOINING dots, back to
  PLAY.
- Specs: before the swap LobbyHudPolished 31 / 0 (PLAY cases on the draft), Lobby 962 / 0 / 1; after the swap Lobby
  962 / 0 / 1, UIKit 135 / 0 / 1.
- Live playtest (shared lock; ~15 fps, 1464 × 640): PlayerGui LobbyScreen SpawnDesign Play, Body yes, Blob no, title
  PLAY; the join bundle card closed by its ✖; mouse over PLAY → border #B2F02C, fill #22252E (`captures/live_hover.jpg`);
  a click opened the Gamemodes screen (SpawnAction Matchmaking); logs: nothing from the lobby code (known asset notes
  only). The 3-D lobby drew black in that capture (not this change).
- Not seen live: touch / gamepad, the JOINING state in a real queue (spec + preview only).

## Rollback

`rollback_play.lua` (DRY by default) puts `Drafts.LobbyScreen_PolishedJelly` back as `UI.LobbyScreen` and parks the PLAY
one as `Drafts.LobbyScreen_PolishedPlay`. No code change needed. The swap: `swap_play.lua`.

## Figma's colours on hover (2026-11-06, later)

The user: "change it to the color that is shown in figma" (after the hover capture with the lime border). PLAY now keeps
Figma's white border and #141418 fill in every state (rest, hover, joining); hover still lifts it 4 px and grows it
6 %, a press still pops it with the ink splash, the shine still passes. The lime border / lifted fill moved behind a
gui switch: `PlayTint = true` on `StarterGui.UI.LobbyScreen` brings them back (unset = Figma).

| Script | Bytes | Checksum | Was | Change |
|---|---|---|---|---|
| `LobbyScreen.HudPolished` | 106033 | 3685778906 | 105778 / 3454057821 | `local tint = switch("PlayTint") == true` gates the border lime and the fill lift |
| spec `Lobby/LobbyHudPolished` | 70436 | 1212131092 | 69998 / 2101357803 | the motion case: hover keeps white / #141418; PlayTint true gives the lime |

Tests: LobbyHudPolished 31 / 0, Lobby 962 / 0 / 1. No screenshot: Studio went into another session's playtest right
after the tests (the hover colours are spec-checked).
