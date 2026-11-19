# Video brief: InkShot gameplay SFX plan (2026-10-30)

The owner of the INKWAVE / InkShot Roblox game (WIP place) asked for a sound plan **with videos** that show which
sound goes with each gameplay moment. 186 sound cues were generated with ElevenLabs and live in this folder. Your job:
render plan videos (1920×1080, 30 fps, with audio) where every listed cue plays at the moment it belongs to, with a
pill on screen naming it. The owner will watch them to approve sounds, so the moment on screen and the sound must
match, and every pill must be readable.

## What's here (`reference/gameplay_sfx/`)

| Path | What |
|---|---|
| `videos.json` | **Your cue list per video** (name → title, agent, port, cues). Every cue listed must play with a pill. |
| `catalog.json` | Every cue: `moment` (when it plays in the game), `hook` (code), `status`, `prompt` (what the sound is). Read the moments of your cues before planning scenes. |
| `preview/mk.js` | Canvas kit (copied from `reference/tester_build/preview`): bg stills, ink shots, splats, bursts, crosshair, keycaps, panels, squid kid, title card, image sequences (`M.seq`). Read its header and `reference/tester_build/tools/README.md` (API + "Backgrounds" section describing each still in `preview/art`). |
| `preview/sfx.js` | **Use this for the overlay**: `S.header(g, t, {badge, title, sub, chapters, at})` and `S.feed(g, t, CUES)` (the sound pills). Read it: the cue fields are documented at the top. |
| `preview/catalog.js` | Generated cue → status / moment / length (used by sfx.js). |
| `preview/art/` | Real in-game stills (third-person arena, over-the-shoulder, spawn, HUD, lobby). |
| `tools/render.sh` | `tools/render.sh preview/<video>/record.html <video> <port> <posterTime>` → `videos/<video>.mp4` (+ `.jpg` poster, `.cues.json`). The soundtrack is mixed from your scene's `cues` by `tools/soundtrack.py` from the real sounds. |
| `tools/record.mjs` | Checks: `node tools/record.mjs <page> still <video> <t> <file.jpg> <port>`, `... frames <video> 1.0,2.5,4 <dir> <port>`, `... list <port>`. |
| `tools/vframes` | Pull frames from an existing MP4 for a background sequence: `tools/vframes <in.mp4> <outDir> <fps> <start> <end> 1920 1080` → `f00000.jpg…` (the names `M.seq(dir, fps, count)` loads). Put them under your `preview/<video>/` folder. |
| `tools/sheet` | Contact sheet of a video, to find moments: `tools/sheet <video> <out.jpg> <start> <end> <step> <cols> <cellW>`. |
| `sounds/final/<Cue>__t<k>.wav`, `picks.json` | The sounds (you don't need to touch them). |

## Visual sources you may use

- **Example scenes** to copy code from (don't edit them; copy into your own folder):
  `reference/tester_build/preview/{combat,abilities,world,ctf,flow,sfx_guns,sfx_match,teach,tools,fixes}/*.js`.
  They already draw guns, shots, hits, headshots, multi-splats, grenades, Tidal Slam, Ink Tempest, jump pads, enemy
  ink, flags, match flow, results, emote wheel, UI panels. `sfx_guns.js` / `sfx_match.js` show sound moments.
- **Footage of screens that are LIVE in the game now** (mock-up renders or captures; pull frames with `tools/vframes`,
  look at a contact sheet first; they may carry their own captions, so dim / crop / cover them as needed):
  - Super Jump map: `reference/teleport_inkshot/videos/tp_open.mp4`, `tp_pick.mp4`, `tp_states.mp4`
  - Death screen: `reference/deathscreen_final/videos/ds_death.mp4`, `ds_lobby.mp4`
  - Match HUD: `reference/final_gameplay_hud/videos/final_match.mp4`, `final_streaks.mp4`, `final_feed.mp4`,
    `final_top.mp4`, `final_coins.mp4`, `final_intro.mp4`, `polish_xp_feed.mp4`
  - Results: `reference/top3_show/videos/top3_show.mp4`, `top3_cases.mp4`; map vote:
    `reference/map_voting/videos/map_vote_flow.mp4`, `map_vote_final.mp4`
  - Matchmaking / teleport screen: `reference/matchmaking/videos/mm_banner.mp4`, `mm_teleport.mp4`, `mm_return.mp4`
  - Quest banner: `reference/quest_toast_live/video/quest_banner_in_game_v2.mp4`
  - Lobby + menus: `reference/lobby_minimal/videos/lobby_tour.mp4` (the live lobby), `settings_inkshot/videos/settings_general.mp4`,
    `inventory_v2/media/web/inv2_open.mp4`, `inv2_consumable.mp4`, `loadout_select_v2/videos/ls2_respawn.mp4`
  - Crates: `reference/skin_crates/media/crates_single.mp4`, `crates_rarities.mp4`
  - NOT live, don't use: anything in `weapons_inkshot`, `fp_rework`, `tester_build/videos` (plans not built).

## Rules

1. Every cue in your list plays at least once **with a pill** (`S.feed`). The pill's second line defaults to the
   cue's catalogue moment; override with `sub` only to be more specific.
2. Show the moment when the sound plays: the shot leaves the muzzle on the shot sound, the splat grows on the splat
   sound, the banner lands on its stinger, the button visibly presses on the click. Sound and picture within a frame.
3. Don't design new UI, HUD or VFX: visuals only illustrate the moment. Keep the live look. Don't add effects to the
   HUD ability slots (the owner removed them on 10-16). World ink in the stills: orange = your team, blue = enemy;
   HUD team colours: lime (yours) / pink (theirs).
4. Distinct sounds ≥ 0.35 s apart so each is heard and its pill read; at most ~3 new pills a second (S.feed shows
   the newest 5). Rapid fire = one cue with `count` + `every`. A second layer that fires in the same instant as a
   pilled sound may use `pill: false` only if the pill of that layer appears elsewhere in the video.
5. Gains: guns 0.7–0.85, impacts 0.45–0.7, footsteps 0.35–0.5, UI 0.5–0.7, stingers 0.7–0.85, loops 0.45–0.6
   with `len` (seconds held). The soundtrack soft-limits only when it would clip.
6. 40–80 s per video. Open with `M.titleCard(g, t, { cat: "SFX", title, sub })` (2 s), then `S.header` on every
   scene (badge like `"1 · GUNS"`, the scene title, a short sub, and the chapter strip with the current one lit).
7. No Nintendo / Splatoon names in on-screen text. Use the game's words (Splat, Super Jump, Ink Tempest...).
8. **Don't edit shared files** (`preview/mk.js`, `preview/sfx.js`, `preview/catalog.js`, `tools/*`, `catalog.*`,
   `picks.json`, `sounds/`, other agents' folders). Everything you make goes in `preview/<video>/`
   (`record.html` + `<video>.js` + helpers + frames). Need a kit change? Copy the function into your folder.
9. Use only your port (`videos.json`); never kill a Chrome you didn't start. Don't touch Roblox Studio.
10. Scenes are pure functions of `t` (no Date, no Math.random; `M.rand(seed)`), so any frame can be drawn alone.
11. The demo name passed to `M.scene` = the video name (e.g. `sfx_guns`). `record.html` is
    `<!doctype html><html><head><meta charset="utf-8"><title>sfx_guns</title></head><body><script type="module" src="sfx_guns.js"></script></body></html>`.

## Workflow

1. Read `videos.json` (your cues), their `moment` in `catalog.json`, `preview/sfx.js`, the top of `preview/mk.js`,
   `reference/tester_build/tools/README.md`, and the example scenes closest to your topic.
2. Plan the scenes and the cue timeline. Write `preview/<video>/<video>.js`.
3. Check stills at several key times (`record.mjs ... still`), then **Read the JPGs** and fix what looks wrong
   (pills overlapping art, wrong timing, unreadable text, captions from source footage clashing).
4. Render with `tools/render.sh`. Confirm `soundtrack.py` printed no `missing sounds`, and look at 3–4 frames of
   the final video (`tools/sheet videos/<video>.mp4 /tmp/s.jpg 0 <len> <step> 4 480` then Read it).
5. Report back: per video the file, length, a list of time → cue, anything you couldn't show well, and the
   frames you checked.
