# tester_build mock-up toolchain

Everything here makes the plan's mock-up videos without ffmpeg or audio software.

| Tool | What it does |
|---|---|
| `preview/mk.js` | Shared canvas kit (1920×1080, hand-stepped clock, Fredoka One, ink blobs / splats / bursts / shots / crosshair / keycaps / panels, title card, captions, sound tags). Imports `preview/kit.js` (the game's InkSplat curves). |
| `tools/record.mjs` | Headless Chrome frame capture of a page that uses mk.js. Ports **9950-9969** belong to tester_build. |
| `tools/render_video.sh` | One video start to finish: frames → MP4 (bitrate capped so files stay < 11 MB) → optional soundtrack from the scene's `cues` → poster JPG. Takes the `chrome` lock. |
| `tools/mp4` (`mp4.swift`) | JPEG frames → H.264 MP4 (AVFoundation). |
| `tools/muxav` (`muxav.swift`) | Adds a WAV soundtrack to an MP4 (AAC). |
| `tools/sfx.py` | Placeholder SFX synthesizer: `list`, `bank`, `mix <cues.json> <out.wav>`. Announcer lines through macOS `say`. Extra sounds go in `tools/sfx_<video>.py` (see `sfx_example.py`); never edit `sfx.py` from a parallel session. |
| `tools/turntable.py` | Blender helpers (stage, materials, primitives, turntable render). Run Blender headless under the `blender` lock. |
| `tools/lock.sh` | `tools/lock.sh <chrome|blender> <command…>`: take turns on heavy renders (8 cores / 8 GB shared with Studio). |

## A video page

`preview/<video>/record.html`:
```html
<!doctype html><html><head><meta charset="utf-8"><title>vfx_combat</title></head>
<body><script type="module" src="vfx_combat.js"></script></body></html>
```
`preview/<video>/vfx_combat.js`:
```js
import * as M from "../mk.js";
const K = M.K;                                  // InkSplat curves: K.land(t, K.Presets.Splat, timeScale), K.Presets...
M.boot({ art: { arena: "../art/bg_arena1.jpg" } });
const CAPS = [{ a: 2.4, b: 6, id: "V1", cat: "VFX", title: "Hit marker", line: "White tick on every hit, yellow on a headshot" }];
M.scene("vfx_combat", 30, (t, g, o) => {
  M.bg(g, "arena", t, { shake: [{ t0: 3.2, amp: 14, dur: 0.35 }] });
  M.shot(g, 960, 760, 1180, 470, M.u01(t, 3.0, 3.2), M.C.ally);
  M.inkSplat(g, 1180, 470, 60, M.C.ally, { seed: 5, grow: K.land(t - 3.2, K.Presets.Splat, 1).s });
  M.burst(g, t, 3.2, 1180, 470, { color: M.C.ally, n: 22 });
  M.crosshair(g, 960, 540, { hit: t > 3.2 ? Math.max(0, 1 - (t - 3.2) / 0.3) : 0 });
  M.soundTag(g, t, 3.2, "hitmarker");
  M.mockBadge(g, "VFX");
  M.captions(g, t, CAPS, o.captions);
  M.titleCard(g, t, { cat: "VFX", title: "Combat feedback", sub: "What every hit, splat and death should look like" });
}, { cues: [{ t: 3.0, name: "shot_ak" }, { t: 3.2, name: "hitmarker", gain: 0.8, pan: 0.2 }] });
```
Then:
```
node tools/record.mjs preview/<video>/record.html still vfx_combat 3.3 /tmp/check.jpg 9952   # look at one frame
tools/render_video.sh preview/<video>/record.html vfx_combat videos/vfx_combat.mp4 9952 audio 3.3
```
Scenes must be pure functions of `t` (no Date, no Math.random — use `M.rand(seed)`), so any frame can be drawn alone.

## Backgrounds (`preview/art/`)
Real in-game stills (Roblox WIP place, team inks orange = ally `M.C.ally`, blue = enemy `M.C.enemy`):
- `bg_arena1.jpg`, `bg_arena2.jpg`: third-person, the player (orange tank) bottom-centre at about (800, 830); HUD-free.
- `bg_tp1.jpg`, `bg_tp2.jpg`: third-person over the shoulder (player bottom-centre), HUD-free.
- `bg_alive.jpg`, `bg_spawn.jpg`: third-person near the spawn.
- `bg_hud.jpg`: the LIVE GameplayHUDNew HUD over the arena (from the gameplay_hud_new preview): roster splats, Points cards,
  MAP card + 200/200 HP bar bottom-left, abilities X / G / Z (SOON) bottom-centre, guns 1-3 bottom-right, key hints. HUD team
  colours there are lime (yours) / pink (theirs) while the world ink is orange / blue: use the HUD colours for HUD pieces.
- `bg_match.jpg`: WITH the old live HUD (top bar, roster, abilities) — only for "today" comparisons.
- `bg_lobby.jpg`: the lobby plate (flat grey baseplate).
The crosshair sits at screen centre (960, 540).
