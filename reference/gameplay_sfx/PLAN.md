# InkShot gameplay sounds: plan (2026-10-30)

**Ask (the user, 2026-10-30):** use the ElevenLabs key in `~/Downloads/elevenlabs.key` to make sounds for the gameplay
of InkShot (WIP place, group "NightKillerYT X LiamBorn"): shooting (every weapon, ability, trail and impact), all the
UI, teleporting to another player, spectating; a detailed plan of which sound goes with what, with videos; double-check
and add anything missing. **Nothing in the game is changed yet**: the plan waits for the user's picks and decisions.

## Where things are

| Path | What |
|---|---|
| `catalog.py` → `catalog.json` | The 187 cues: category, status, moment, code hook, ElevenLabs prompt, length, loop, variations, notes. |
| `sounds/raw/<Cue>__t<k>.mp3` | Every ElevenLabs take as generated (`log.jsonl`: prompt, status per request; no key). |
| `sounds/final/<Cue>__t<k>.wav / .m4a` | Cleaned takes (lead-in trimmed, tail faded, peak 0.95), mono 44.1 kHz. |
| `sounds/analysis.json` | Per take: length, peak, RMS peak, onset, clipping, centroid, inner gap, AudioConfig Volume, problems. |
| `picks.json` (+ `picks_override.json`) | Per cue: the takes in the plan (`use`), the alternates, flagged takes. The override (from the page's picks) wins. |
| `sheets/NN_<cat>.wav`, `sheets/sheets.json` | The plan's takes packed as 10 upload sheets + each take's region (Start / Length / Volume). |
| `videos.json`, `videos/sfx_*.mp4` | The 9 plan videos (1080p) and which cues each shows; `.cues.json` = the exact sound timeline. |
| `preview/` | The canvas kit (copied from `tester_build/preview`), `sfx.js` (header + sound pills), one folder per video. |
| `page/` | The review page (built by `tools/build_page.py` from `tools/page_template.html`). |
| `tools/` | `generate.py` (ElevenLabs), `process.py` (checks/clean/picks), `sheets.py`, `soundtrack.py`, `render.sh`, `record.mjs` (ports 9301-9309), `build_page.py`, Swift `vframes` / `mux` / `mp4` / `web720` / `sheet`. |

Regenerate a cue: `python3 -I tools/generate.py ~/Downloads/elevenlabs.key --only Cue --takes N` (keeps existing takes;
`--force` remakes), then `python3 tools/process.py`, `python3 tools/sheets.py`, re-render the videos that show it
(`tools/render.sh preview/<v>/record.html <v> <port> <poster>`), `python3 tools/build_page.py`.

## The sound set

- 187 cues, 206 sounds in the plan (shots, footsteps, splats and clicks have 2-3 variations), 413 takes made
  (2+ per cue), ~3,900 ElevenLabs credits (Starter plan; 7,339 → ~11,300 of 40,000 used this month, resets 11-19).
- Status: 93 Replace (cues the game plays today, new sample), 92 New (silent moments, new cue + hook), 1 Wire
  (BombBeep: defined, never played), 1 Keep (CoinPickup: the user's 10-08 Daily Sounds coin stays unless D1 says new).
- One look for the set: wet gooey ink + punchy toy-like guns + bright arcade UI; no voices, no music except stingers
  and jingles. The style suffixes are in `catalog.py` (`STYLE`, `STINGER`, `UI`).
- Not changed: ShootDualies and DodgeRoll (no gun uses them), the music (MusicBattle / MusicFinal / MusicLobby, D9).

## Owner decisions kept (check before changing)

- CoinPickup = the Daily Sounds coin (10-08) unless D1.
- Grenade fuse = soft wet tick; the user rejected a harsh beep (tester_build PLAN S9).
- No effects on HUD ability slots (10-16): GrenadeReady / SpecialReady are sounds only.
- LOW INK text stays removed (10-12).
- Gun direction = punchy body + wet ink tail (tester_build D23 ★).
- From tester_build PLAN §6 (S1-S22) the sound items are all covered here except S6 music and S15 announcer
  (D9 / D10), S12 ambience and S13 heartbeat are optional cues (D3 / D2).

## Decisions (asked on the page; answers land in the page db `decisions/<Dn>`)

D1 coin (★ keep) · D2 low-health heartbeat (★ off) · D3 map ambience (★ on, quiet) · D4 spectate muffle (★ muffle +
bed) · D5 remote reloads audible (★ yes, 3D quiet) · D6 hit-tick climb (★ climb) · D7 rotate variations (★) ·
D8 upload as 10 sheets (★) · D9 music (★ not now) · D10 announcer voice (★ none).

## Build steps (after the user's go)

1. Read the page db (`review/<Cue>` = {use, redo, note}, `decisions/<Dn>`); write `picks_override.json`; regenerate
   redo cues with the note folded into the prompt; `process.py`, `sheets.py`.
2. The user uploads the 10 sheets to the group (Asset Manager → Bulk Import in the group-owned place, or Creator Hub)
   and sends the asset ids. Roblox caps monthly audio uploads (10 / month without ID verification, 100 with, as last
   known) and moderates new audio. Assets must belong to the group (or be granted to the universe).
3. AudioConfig: a `SamplesV2` table (sheet id + Start / Length from `sheets.json`, Volume from analysis), the cues
   repointed, the new cues added, `SoundSet` attribute switch (V1 = today's samples) as the rollback. AudioController
   already plays regions (PlaybackRegion / LoopRegion from SampleSpec Start / Length, line ~353).
4. Variations (D7): a cue may list several samples; AudioController picks one per play (no repeat twice in a row).
5. Hooks for the 93 New/Wire cues: the `hook` field of each cue names the script and moment. Mostly one-line
   `AudioController:Play` calls in FXController, WeaponController, SubSpecialController, MovementController,
   EmoteController, MapController/JumpMarkers, DeathCam, AdminSpectate, Final/Announce + XPFeed, CombatTextScreen,
   HudCallouts, QuestToast, CrateController, Inventory/Store, MatchTripController, RankedController, PassController.
   CTF ours-vs-theirs: AudioCues.banner needs the carrier's / scorer's team. Remote reloads (D5) need the reload state
   replicated (or the remote ReloadStart from the weapon state). Lobby walker footsteps → StepDry.
6. Specs: AudioFX CueMapping / SamplePreload / CoinDrop updated; new specs for the hooks; full suite; AudioController
   DevBridge `VerifyCatalog` (every region loads); playtest listen-through with the user.
7. CHANGES.md here + memory.

## Videos

`sfx_guns`, `sfx_impacts`, `sfx_abilities`, `sfx_movement`, `sfx_superjump`, `sfx_spectate`, `sfx_hud`,
`sfx_results`, `sfx_ui`: every cue appears in at least one (check: `videos.json`). Made by five parallel helper
agents from `VIDEO_BRIEF.md`, on the tester_build canvas kit with real in-game stills and frames of the live screens'
plan videos; the soundtrack is mixed from the plan's takes by `tools/soundtrack.py`.
