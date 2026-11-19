# INKWAVE review: index

These reports are a full read of [jaydendavisnc/inkwave](https://github.com/jaydendavisnc/inkwave) at commit `53b9aa3`. That is the repo's only commit: "Cargo Terminal (online-only stage), What's New cards, Boss Battle beta". The code is MIT © 2026 Jayden Davis.

They were written on 2026-09-29 to feed the Roblox port described in [PLAN.md](../../PLAN.md). Each report reads one subsystem's source files in full. It records the exact constants, formulas, timings and state machines, cites `file:line` in the original, and ends with Roblox port notes.

## Reports

| # | Report | Covers |
|---|---|---|
| 01 | [Movement, camera, input, game loop](01-movement-camera-input-loop.md) | actor states and forms; surface queries; acceleration curves; jump buffer and coyote time; collision, step-up and ledge assist; wall climb and ledge pop; ink tank; HP, regen and respawn; special gauge; super jump; the camera rig and map diorama; bindings and aim assist; main.js boot and frame order; handling targets |
| 02 | [Weapons, sub, specials](02-weapons.md) | WeaponRunner state machines for all 7 weapons; projectile model and effective ranges; damage falloffs; paint contract; Splat Bomb; Tidal Slam; Ink Tempest; hitboxes, crosshair and magnetism; net hooks; weapon visual specs |
| 03 | [Ink painting, stages, minimap, nav](03-ink-stages-nav.md) | Level block model and flags; face frames; CPU paint grid and GPU atlas; the splat algorithm (`blobWobble`); coverage and queries; all 4 stage layouts as block tables; minimap; NavGraph; ink-rendering options on Roblox |
| 04 | [Match flow, bots, Boss Battle](04-match-bots-boss.md) | Match state machine and judge; XP and medals; the BotBrain (perception, modes, goals, pathing, aim model, combat, painting); Hullbreaker (HP formula, locomotion, move selection, move timings, hazards, crablets, weak points, BossNav); boss model and animation spec |
| 05 | [Networking and online lobby](05-netcode-lobby.md) | Transport and relay; lobby protocol; the 20 Hz tick format and flags; event records; playback-clock interpolation; ownership and host migration; ink replication; hit routing; the mock; a Roblox remote design with payload sizes; private rooms with codes; queues |
| 06 | [UI, HUD, menus, styles](06-ui-hud-styles.md) | Design tokens (colours, type, scale unit); components; signature motifs; motion and easing; UI sounds; navigation and focus; every screen; every HUD element; boss HUD; responsive rules; Roblox UI mapping; image asset list; fonts; mobile layout |
| 07 | [Squidkids: characters, animation, showcase](07-characters-animation-showcase.md) | Locker catalogue and style encoding; body build and 87-bone rig; materials; squid form and the transform gesture; the full animation list with timings; face; LOD triangle counts; pedestal, podium and lobby-alley choreography; rig and animation strategy on Roblox |
| 08 | [FX, screen FX, audio, music](08-fx-audio-music.md) | FX recipes and their triggers; screen effects; the SFX catalogue and how each sound is synthesized; music tracks, tempos and structure; Roblox FX and audio notes |
| 09 | [Environment, props, textures](09-environment-props-textures.md) | Lighting themes (day, golden, sunset); sky, water and backdrop; decor and spawn pads; prop catalogue per stage; murals and procedural textures; Roblox lighting presets |

## The original repo at a glance

**Stack**
- Plain ES modules on vendored three.js r186, with no build step.
- Everything is procedural: models, rigs, animation, textures, sounds and music.
- Only three kinds of asset are shipped:
  - 2 fonts: Titan One and Rubik
  - 8 stage renders, plus small versions, and 2 news images
  - 4 baked AO lightmaps

**Size**

| Directory | Files | Lines | What's there |
|---|---|---|---|
| `src/game` | 23 | 21,163 | actors, weapons, bots, camera, character (rig, geo, face, hair, materials, outfits, LOD), showcase and lobby set, match, minimap, nav, physics |
| `src/world` | 21 | 17,909 | level, paint, ink shading, maps and stages, environment, props (plaza, marina dock and vessels, cargo), texlib, murals, decor |
| `src/ui` | 9 | 8,238 | menus (14 screens), HUD, boss HUD, menu art, icons, news, diorama |
| `src/boss` | 10 | 4,474 | boss simulation, brain, hazards, nav, model, animation, materials, FX |
| `src/fx` | 4 | 4,152 | particles, event hooks, screen FX, swim wake |
| `src/audio` | 3 | 3,107 | SFX synthesis, the music sequencer and tracks, boss audio |
| `styles` | 2 | 3,598 | `ui.css` (menus and components) and `hud.css` |
| `src/net` | 4 | 1,656 | session (lobby), netmatch (match sync), transport, mock |
| `src/main.js` + `config.js` | 2 | 1,402 | boot, wiring, frame loop; all tuning tables |
| `server/` | 2 | 154 | Cloudflare Worker + Durable Object relay: one room per code, fan-out only |
| `tools/` | 40 | 6,482 | labs (audio, boss, character, core, FX, lobby set, model, props, texlib, UI), headless Chrome tools (shots, stage and light shots, measure-handling, net-test, play, reel, **audio-test with `--wav` export**, bake-ao), and build and release scripts |

**The original's own docs**, all worth reading next to these reports:
- `docs/CONTRACTS.md`: module APIs, art direction, the SFX name list.
- `docs/EVENTS.md`: the event bus.
- `docs/NET.md`: the netcode contract. Parts are out of date; see [05](05-netcode-lobby.md).
- `docs/BOSS.md`: the boss design. The code differs in places; see [04](04-match-bots-boss.md).
- `docs/RIG.md`: bones. The 40k-triangle budget it gives is out of date; see [07](07-characters-animation-showcase.md).

**Tuning:** every shared number lives in `src/config.js`. That covers `PLAYER`, `WEAPONS`, `SUB`, `SPECIALS`, `MATCH`, `DIFFICULTY`, `MAPS`, `PROGRESSION`, `DEFAULT_SETTINGS`, `QUALITY` and `TEAM_PALETTES`. It ports straight to `Shared/Config.luau`.
