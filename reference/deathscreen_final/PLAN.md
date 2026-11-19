# DeathScreenFinal: plan for your redesigned Figma frame (2026-10-21)

**Request (user, 2026-10-21, with a screenshot of the frame):** "Redesign the plan. Make sure to include all the
information as what you showed before, but matching the new design Figma name is called 'DeathScreenFinal'."

The plan before this one ("DeathScreen", 2026-10-17, `reference/deathscreen_inkshot/PLAN.md`, built and live since
that day) asked:
1. keep the current animations, tweens and effects; just replace the UI with the new one;
2. add new animations, tweens and effects where they're needed.

Both still apply. This plan redoes every part of that plan for the new frame.

**Then (2026-10-21):**
- "Make the splat have like a wiggle animation effect." Added as M13: the splat wiggles like jelly once it has landed.
- "Have the border have like a constant motion wave effect as well as keeping the dripping." Added as M14: the border
  ripples all the time, and the drips ride the waves and keep dripping.

The videos show both (§7).

**Status: BUILT + LIVE in WIP (2026-10-21)**, by the lead and four parallel sessions; see `build/CHANGES.md` (rollback:
`build/lead/rollback.lua`). M0 found all 59 MAP checksums unchanged in Studio. (Written as a plan the same morning, when
Studio could not open the WIP place: the code facts came from the newest saved copy of each script, `code_map/MAP.md` §0.)

**Where things are** (`reference/deathscreen_final/`)
- `PLAN.md`: this plan.
- `code_map/MAP.md`: the live code, mapped on 2026-10-21 from the newest saved copies (every fact has a script and a
  line); `code_map/live/` holds those 59 copies byte for byte.
- `figma/`: the frame (`deathscreenfinal_1025-583.png`), the card at 2× (`card_group361_2x.png`), its pictures
  (`raw/`), your screenshot.
- `preview/`: the animated mock-up. `src/ds.js` is the engine: the live death screen, the ink-splat kit and the respawn
  wipe ported line by line, today's live card and DeathScreenFinal. Also `src/kit.js`, `art/`, `page.html`, and
  `build.py` → `index.html` (published), `record.html`.
- `videos/ds_{death,lobby,compare,parts,cases}.mp4` + posters. `tools/render_videos.sh` re-renders them.
- `tools/`: `record.mjs` (headless Chrome, port **9935**), `pageshot.mjs` (port **9936**), `mp4` (AVFoundation).
- Private artifact: https://claude.ai/artifact/FSUStERKtfuoBAJGkUqcvH (the 2026-10-17 plan keeps its own page,
  https://claude.ai/artifact/SRnG3T2wThkcuxyCnuTAv8)

---

## 1. Summary

- **DeathScreenFinal becomes the death screen in every match.** The border, its drips and every animation stay
  exactly as the live screen plays them. The card moves to the bottom centre without the killer's picture and health,
  SPAWN becomes your flat lime button with its key under the word, and a new LOBBY button sits next to it.
- **Kept, 1:1 with the live code** (ask 1):
  - the killer's ink hits the whole screen, and the border slams in from ×1.3;
  - 16 droplets fly in and stick to the glass, and the 9 drips drip for real and let their drops fall;
  - the card lands part by part (splat, gun, name, weapon line, SPLATTED BY, droplet), and the gun swings in, kicks
    and gets a glint;
  - the number stamps every second;
  - the ready punch with green droplets, the ready sound and the shine;
  - the respawn splat wipe, and the killer's ink on the border and the splat;
  - the death camera, the 3-2-1 ticks, the map hiding the screen, Tab, FullMotion and the Goo switch.
- **Changed by your design:**
  - the card sits in the bottom centre (x 669-1251); its splat and the SPLATTED BY pill are 0.884× today's, the texts
    keep their sizes;
  - the killer's headshot and live HP bar are gone (D7);
  - SPAWN is your flat lime face again, with "[SPACE]" under the word. It replaces the lobby jelly from 2026-10-18
    (D2), and the key cap goes;
  - **LOBBY**, new: one press takes you back to the lobby, the same way the HUD's Lobby key does.
- **New motion** (ask 2):
  - **the border ripples all the time** once it has slammed in: waves travel around the frame and fade into the
    corners, and the drips ride them and keep dripping (M14, your ask);
  - **the splat wiggles like jelly** once it has landed, and wobbles harder when something hits the card (SPAWN
    lighting up, a press); its droplet bobs with it (M13, your ask). The texts on it stay still, so they stay
    readable;
  - SPAWN fills with lime as the countdown runs, so it never looks like the grey LOBBY (D3);
  - LOBBY lands a beat after SPAWN, waits out your combat lock dimmed, and pops when the lock ends;
  - LOBBY says "LEAVING..." when pressed, or shakes with "In combat" if pressed too soon;
  - the splat wipe takes you to the lobby (D10).
- **Two things your drawing meets in the game:**
  - **"[M]":** M is the Super Jump map, and it works while you're splatted (you plan your jump there). The HUD's Lobby
    key is L. ★ D8: LOBBY uses L and reads "[L]"; your [M] is option B.
  - **Your combat lock.** Your 2026-10-11 rule ("out of combat only": no leaving within 5 s of a hit) also counts the
    killing hit. In a TDM / CTF round that is exactly SPAWN's 5 s. ★ D9 keeps the rule: LOBBY waits dimmed and
    lights up with SPAWN. Matchmade servers have no lock, so LOBBY works there at once.
- **Today you can't leave from the death screen at all.** The HUD is hidden while you're splatted, and the Lobby key
  only works with it (MAP B2). LOBBY is the first way out of a round from this screen, by key, click or tap.
- **With your LoadoutSelect:** it still lands on top 0.55 s after the splat. Its list ends at y 602 (one row) or 631
  (two rows), above the new card (656). Only its 1.6 s "locked / SOON" toast can cross the card's top (D16).
- **The death camera:** the killer's feet sit at 65 % of the screen height, behind the new centred card (its top is
  at 61 %). ★ D12 lowers one number so they end above it.
- **Under the hood:**
  - the same screen and binder (`SplattedScreen`, `SplattedScreenV2`), with a "Final" mode;
  - LOBBY goes through the HUD's own `LobbyLeave` model and the existing `RequestLeaveMatch`: no new remote, no server
    change with the ★ picks;
  - the key lines come from `KeyHints`;
  - today's template is parked as the rollback.

## 2. Your frame, part by part

Figma file "Splatoon UI" (`6bTQxv11dp3IMSu63qjgwm`), page **InkShot** (863:146), group **`DeathScreenFinal`
(1025:583)** at (2281, 5581), 1920×1080. It is the same group as the 2026-10-17 `DeathScreen`, renamed and redrawn.
Positions are frame pixels (the centre of each part); Figma turns counter-clockwise, so 6° there is −6 in Roblox.

| Figma part (node) | Where, size | What it is | Use in the game |
|---|---|---|---|
| `Background` (1025:584) | full frame | baseplate picture | mock backdrop, **not imported** |
| `Group 383` › `Slime Border` (1025:586) | full frame | the slime border with its drips | **unchanged**: the same art as the live `Border` (8 tiles + 9 cut-out drips), kept as it is |
| `Group 361` (1025:687) | centre 960.2, 834.1; 582×356 | the whole card: x 669-1251, y 656-1012 | the card, now **in the bottom centre** |
| `Group 499` › `Splat` ×2 (1025:688 / 689) | centre 876.3, 784.6; 415×236 | the jelly splat (gradient, a swirl texture and 30 % noise, 3 px black outline) + its white 50 % inner outline | the live `Splat` / `SplatOutline` pictures (white art painted in the killer's ink + Shine), **0.884× today's** |
| `Left` / `Bottom` / `Top Gloss` (1025:691-693) | 933.7, 848.5 / 967.6, 729.1 / 733.8, 841.2 | white glosses, −80.8° / 62° / 143.5° | the live glosses, 0.884×, moved with the splat |
| `Droplet 2` (1025:694) | 693.4, 837.7; 22×22 | the splat's droplet | the live `Droplet`, 0.884× |
| `Ability` › `Pill` › `SPLATTED BY` (1025:698) | 875.5, 694.8; 265×44, 5° | dark pill (r26, 2.6 px dark edge), Fredoka Bold **35**, 4 px black outline | the live `SplattedBy`: the pill 0.884×, the words their size |
| `Score` "LIAMBORN" (1025:690) | 871.3, 772; box 254×63, 6° | Fredoka Bold 50, white, 5 px #0A0712 outline, 0/4 shadow | the live `KillerName` (box 300 → 254 px) |
| `Score` "Splatted by Ink Blaster" (1025:728) | 876.3, 816.6; box 266×31, 6° | Fredoka Bold 25, #DADADA | the live `WeaponLine` (box 300 → 266 px) |
| `Render` (1025:712) | 1124.2, 784.2; 254×256 | the lime water gun placeholder | the live `KillerGun`: the killer's real gun, 0.886× |
| `Spawn` (1025:733) › `Rectangle 9758` (1025:734) | 806.5, 962.2; 275×100, r19 | lime #E1FF98 → #AFFF00 → #72CC00 | **SPAWN**: the same face as your 2026-10-17 SPAWN |
| › `Score` "SPAWN" (1025:735) | glyphs 7.7 px above the face's centre | Fredoka Bold 40, 3.6 px #0A0712 outline, 0/2 shadow | its word |
| › `Score` "[SPACE]" (1198:811) | glyphs 28 px below the face's centre | Fredoka Bold 20, white, no outline | **new**: the key line (replaces the live key cap) |
| › `5` (1025:741) | 944, 912.7: on the face's top-right corner | Fredoka Bold 55, 5 px black outline | the corner number (as live) |
| `Spawn` (1198:812) › `Rectangle 9758` (1198:813) | 1112.5, 962.2; 275×100, r19 | grey #FFFFFF → #969696 → #555555 | **new LOBBY** |
| › `Score` "LOBBY" (1198:814), "[M]" (1198:815) | as on SPAWN | Fredoka Bold 40 / 20 | its word and key line |

**Things found while reading the file**
- **Gone from the frame:** the killer's picture (`Group 494` › `Well`, 1025:718) and the HP bar (1025:737). The plan
  follows the drawing (D7).
- **The splat group and the pill shrank to 0.884×; the texts didn't.** The name box is 254 px wide instead of 300, so
  long names shrink a little sooner. "LIAMBORN" fits as drawn.
- **The SPAWN face is the one you drew on 2026-10-17** (same size, radius and gradient), and the one your LoadoutSelect
  uses. It is not the lobby jelly that replaced it on 2026-10-18. The lobby itself has a new SPAWN since 2026-10-19
  (LobbyHUDNew), so today's death screen no longer matches the lobby either. This plan follows the new drawing (D2).
- **LOBBY is a copy of the SPAWN group** (it is also named "Spawn") with a grey face. Its key line reads **[M]**; in the
  game M is the Super Jump map key (§8, D8).
- The number still sits on SPAWN's top-right corner, so it now sits between the two buttons.
- The buttons reach y 1012, about 12 px over the border's bottom band in the middle. Kept as drawn: the card is drawn
  over the border.
- The splat's Figma fill has two textures (a swirl, 37fce527, and noise at 30 %, 97556ed2). The live card's pictures
  already carry that look (white art + Shine); they are reused, so the killer's ink still paints the splat.
- Both button groups are named "Spawn", the texts "Score" and both faces "Rectangle 9758"; the Build copy names them
  (C1).

## 3. What stays exactly as today (ask 1)

"Today" is the live InkShot death screen: `MatchHud.Screens.SplattedScreenV2` (`SSV2`, live since 2026-10-17, its
SPAWN the lobby jelly since 2026-10-18) on V1's own motion helpers, `UI.InkSplat` and `UI.SplatWipe`. Times are real
seconds after the splat; the game plays its ink motion at ¼ speed (`InkSplat.TimeScale = 4`).

| # | Today's effect | Numbers | On the new screen |
|---|---|---|---|
| K1 | The killer's ink hits the whole screen (`splatHit`) | Splat1 grows ×0.25 → ×1 in 0.28 s at 96 %, then blows off to ×1.35 while fading, gone at 1.28 s | unchanged |
| K2 | The border slams in (`splatFrame`), then stays still | ×1.3 → ×1 from 0.08 s, 0.56 s, quartic ease-out | the slam is unchanged; **then the border keeps rippling** (M14) |
| K3 | Droplets stick to the glass | 16 droplets at 0.4 s fly 6-17 % inward from the border and stay until the respawn | unchanged |
| K4 | The drips drip for real (`dripCycle`) | each of the 9 drips stretches 1.3-2.1 s, lets its drop go (it falls behind the bottom band), snaps back, swells a new drop, rests 0.3-1.1 s | unchanged, and each drip rides the top edge's wave at its column; a let-go drop falls straight from where it let go (M14) |
| K5 | The killer's ink paints the art | white tint pictures × the ink; the Shine pictures stay white | unchanged (the gun is not painted) |
| K6 | The card lands part by part (`cardMotion`), then stays still | splat 0.72 s (turning −24°), name 1.12 s (stamps from ×1.9), SPLATTED BY 1.44 s, droplet 1.6 s, avatar 1.76 s | the same parts and times at their new places; the avatar's slot goes with it. **Once landed, the splat now wiggles** (M13): the 10-09 "Splat" style left the whole card still after it landed, and your wiggle ask changes that for the splat and its droplet only |
| K7 | The card splat throws droplets | 8 droplets at 0.8 s | unchanged (a 0.884× radius) |
| K8 | SPAWN lands in the old countdown well's slot | 2.0 s (from ×0.6, +8°); its number stamps from ×1.45 with it, then every second | unchanged; **LOBBY** lands 0.12 s later (M5) |
| K9 | The weapon line rises | 1.28 s, 22 px over 1 s | unchanged |
| K10 | The gun swings in, kicks once, then a glint | lands 0.9-1.78 s from 150 px right (×0.72 → ×1.06, +14°), 18 px kick, a 0.55 s glint | unchanged, at 0.886× (its slide and kick too) |
| K11 | RESPAWN NOW turns ready | punch ×1.12, 4 green droplets upward, the "SpecialReady" sound, a shine every 2 s | unchanged on the flat SPAWN; the key cap becomes the "[SPACE]" line (D5) |
| K12 | A press | confirm sound (error sound if early), "SPAWNING...", one request, re-armed after 2 s with no answer | unchanged; the flat face flashes white 0.3 s |
| K13 | The respawn splat wipe (`UI.SplatWipe`) | 5 splats of your ink + a backdrop, covered at 1.2 s; a splat-shaped hole blasts open in 1.8 s with a white rim flash | unchanged; LOBBY leaves the same way (D10) |
| K14 | The killer's headshot | `rbxthumb` AvatarHeadShot, the person icon without one | **gone** (D7) |
| K15 | The map and Tab | the map (M) fades the screen out and back; Tab shows the board | unchanged |
| K16 | Switches | `FullMotion = true`; `MotionStyle = "Goo"` (the 10-07 goo look) | kept; the Goo style gives SPAWN and LOBBY plain fades |
| K17 | The death camera | holds 0.7 s on the splat spot, swings to the killer (0.65 s + 0.004 s a stud, at most 1.2 s) and follows them | kept; one framing number changes (D12) |
| K18 | The countdown ticks | "CountdownTick" at 3, 2, 1 before the ready time | unchanged |
| K19 | The killer's live HP bar and the X when they're splatted (live since 10-17) | drain, ghost, red ≤ 25 %, grey photo, X stamp | **gone** with the picture (D7) |
| K20 | The jelly SPAWN's motion (live since 10-18) | breathe, bubbles, wobble, drips, yellow title on hover | replaced by your flat button's motion (§7); hover keeps the yellow word |

## 4. Changes to draw in a Figma Build copy (your group stays untouched)

Optional: the template can be built straight from the live one (§9), the way the 2026-10-17 build was. If you'd
rather see them in Figma first, duplicate `DeathScreenFinal` into "DeathScreenFinal · Build" and draw:

| # | Change | Why |
|---|---|---|
| C1 | Name the parts: `SplatCard` {`Splat`, `SplatOutline`, `LeftGloss`, `BottomGloss`, `TopGloss`, `Droplet`, `SplattedBy`, `KillerGun`, `KillerName`, `WeaponLine`, `SpawnButton` {`Face`, `Fill`, `Label`, `Key`, `Seconds`}, `LobbyButton` {`Face`, `Label`, `Key`}}. Leave out `Background`; the border stays the live one | the binder finds parts by name; both button groups are "Spawn" today |
| C2 | SPAWN's waiting look: the face at 42 % brightness, a lime `Fill` across 60 % of it, "SPAWN" at 75 %, "[SPACE]" at 60 % | D3 A |
| C3 | LOBBY's locked look: the face at 62 %, "LOBBY" at 60 %, its key line at 45 % | D9 A |
| C4 | LOBBY's key line: "[L]" | D8 A |
| C5 | The refusal line: "IN COMBAT", Fredoka 20, #FF5A5A with a 2.5 px dark outline | M11 |
| C6 | The weapon line: a 2 px #0A0712 outline at 55 % (as live) | D14 A |
| C7 | `KillerGun` becomes an empty 254×256 frame (the game draws the gun in it) | D6 A |

## 5. How it works

### 5.1 A splat in TDM or CTF (the videos)
| t after the splat | What happens |
|---|---|
| 0 | the killer's ink hits the screen (K1); the camera holds on the spot, then swings to the killer (K17) |
| 0.08 | the border slams in (K2) |
| 0.40 | droplets fly in and stick to the glass (K3) |
| 0.55 | your LoadoutSelect lands on top (not drawn in the videos; see the figure) |
| 0.55-0.84 | the drips start dripping, each on its own rhythm (K4) |
| 0.72 / 0.80 | the splat lands and throws its droplets (K6, K7) |
| 0.90 | the gun swings in (K10) |
| 1.12 | the name stamps |
| 1.28 | the weapon line rises (K9) |
| 1.44 / 1.60 | SPLATTED BY stamps; the droplet pops |
| 2.00 | **SPAWN lands**, dark lime and already 40 % filled, its number stamping "3" (M4, M6) |
| 2.12 | **LOBBY lands** next to it, dimmed: your combat lock (M5, D9) |
| 5.00 | **SPAWN is ready**: the fill completes, punch, green droplets, sound, shine; the number turns lime and counts the automatic spawn (5 → 1). **LOBBY pops and lights up** (M7) |
| a SPAWN press | flash, "SPAWNING...", LOBBY dries away, the wipe covers in 1.2 s and opens in 1.8 s (M9, K13) |
| a LOBBY press (from 5 s) | "LEAVING...", SPAWN dries away, the server takes you out of the round, the wipe opens on the lobby (M10, D10) |
| 8.60 | without a press, the wipe starts by itself |
| 10.00 | the automatic respawn |

### 5.2 Times per mode
RESPAWN NOW works from the ready time until 0.3 s before the automatic spawn. For a player the automatic spawn is the
ready time + 5 s (AutoGrace); bots have no grace.

The combat lock counts from your **last hit**, and a splat by a gun, grenade or special is a hit (MAP B1). So in a
rotation round LOBBY waits 5 s from the splat. A splat by the sea, a kill volume or an admin records no hit: only an
earlier hit counts, so LOBBY usually works at once. **Matchmade servers set no lock.**

| Mode | Ready (SPAWN lights up) | Automatic spawn | Where it runs today | LOBBY lights up |
|---|---|---|---|---|
| Team Deathmatch | 5 s | 10 s | rotation rounds; matchmade | 5 s (rotation) · at once (matchmade) |
| Capture the Flag | 5 s | 10 s | rotation rounds; matchmade | 5 s (rotation) · at once (matchmade) |
| Free for All | 3 s | 8 s | matchmade | at once |
| Duel (1v1-4v4 vs bots) | 2 s, between rounds | 7 s | matchmade | at once |
| Turf War | 5.5 s | 10.5 s | not in the rotation | 5 s, before SPAWN |
| Gun Game | 3 s | 8 s | no (its card opens CTF) | — |
| Admin fast respawn | at once | 1.5 s | — | as the mode |

### 5.3 Who splatted you (what the card shows)
| Splat by | Name | Weapon line | Gun |
|---|---|---|---|
| a gun | the killer | "Splatted by Ink Shotgun" | that gun, with its skin |
| a grenade / the RPG | the killer | "Splatted by Ink Grenade" | the grenade / RPG |
| a special | the killer | "Splatted by Tidal Slam" | the special's icon |
| the sea, credited to the last attacker | the killer | "Splatted into the sea" | none |
| Quick Melee (F) | the killer | "Splatted by Quick Melee" | none (no picture exists) |
| the sea or a fall, no one credited (also a fall on your own) | "The sea" | none | none |
| an admin kill | "Splatted!", no SPLATTED BY | none | none |
| a teammate (only with friendly fire on) | the teammate, in your ink | their weapon | their gun |

Enemy ink can't splat, and no weapon can splat its owner. With no killer, the border takes the other team's ink, as
today. SPAWN and LOBBY are the same in every case (only the lock differs, §5.2).

## 6. The parts

### 6.1 The killer's gun (D6, as today)
- **Which item:** the splat event carries it: `WeaponId` (a gun, the RPG, Quick Melee), `SubWeaponId` for a grenade,
  `SpecialId` for a special.
- **Its skin:** read on the client from the killer's loadout in the match Store (`Weapons[1..3]` / `Skins[1..3]`: the
  skin on the slot that holds the killing item), as MatchHud's `killerSkinOf` does today (`MH:1587-1602`). No server
  change.
- **The picture:** the LoadoutSelect's own rule: the uploaded render for the default skin, a skinned 3D model for any
  other skin, the ability art for the specials; a glint picture per gun.
- **Where:** your `Render` box (254×256, centre 1124.2, 784.2), overlapping the splat's right end as drawn.
- **None** for Quick Melee, the sea and no killer.

### 6.2 The weapon line (as today)
- "Splatted by " + the weapon's display name; specials and grenades use their own names; the sea: "Splatted into the
  sea". A long line shrinks to fit its 266 px box.
- The live 2 px #0A0712 outline at 55 % stays (D14): your #DADADA line doesn't read on lime or yellow inks without it.

### 6.3 SPAWN (D2-D5)
- **Look:** your flat face (275×100, r19, the lime gradient), "SPAWN" with its outline and shadow, the key line under
  it. It is the same face as your 2026-10-17 SPAWN (parked as `Drafts.SplattedScreen_InkShotFigmaSpawn`) and as your
  LoadoutSelect's SPAWN, so the binder's "Face" mode already drives most of it (MAP F).
- **Waiting** (splat → ready): dark lime; a lime fill grows from its left edge in step with the time since the splat;
  "SPAWN" at 75 %, the key line at 60 %. An early press plays the error sound, as today.
- **Ready** (ready → the wipe): full lime with today's punch, green droplets and ready sound; a shine crosses it every
  2 s; hover grows it ×1.05, lifts it 3 px and turns its word yellow (the lobby's hovered title).
- **Pressed:** the face flashes white, "SPAWNING...", the number and the key line fade, LOBBY dries away. The press is
  sent (today's `RequestRespawnNow`); with no answer in 2 s it re-arms (today's `PENDING_TIMEOUT`).
- **Once the timer's cover starts** (8.6 s in TDM / CTF): it reads "SPAWNING..." and takes no presses, as today.
- **The key line** is the player's real Jump key in brackets: "[SPACE]" (or a rebound key), "[A]" / "[CROSS]" on a
  pad, nothing on touch (D5; `KeyHints.text("Jump", device)`).

### 6.4 LOBBY (D8-D11)
- **Look:** your grey face, "LOBBY", the key line "[L]" (D8).
- **Locked** (rotation rounds, from the splat until the lock ends): the face at 62 %, "LOBBY" at 60 %, the key line
  at 45 %. When the lock ends, it pops (×1.08) and lights up. With a gun / grenade / special splat in TDM or CTF that
  is the same moment SPAWN lights up. On matchmade servers there is no lock, and LOBBY lands lit.
  - The client knows when it ends: the splat's time + the round's lock (5 s) for a splat by a gun, grenade or
    special, on a lobby server. The server's answer is still final.
  - Optional, for an exact value: RotationService publishes its `QuitCombatLock` as a ReplicatedStorage attribute
    while its policy is on (one line).
- **A press while locked:** a shake, the error sound, and "IN COMBAT" in red under the word for 2 s, as the HUD's
  Lobby key answers today. Nothing is sent, which saves the remote's rate limit (2 quick tries, then one every 5 s).
- **A press once lit:** the confirm sound, a white flash, "LEAVING...". MatchHud sends `RequestLeaveMatch {MatchId}`
  through the HUD's own `LobbyLeave` model, the same path as the Lobby key (`MH:1456-1486`). The model's answers show
  on the card:
  - "Leaving..." until you're out;
  - "In combat" if the server still refuses;
  - "Wait a sec" past the rate limit;
  - "Can't now" after 6 s with no answer.
- **After the server says yes** (MAP B3):
  - **Rotation round:** you are benched (not deployed) on the same server, and the lobby comes back through the
    splat wipe (D10). A later SPAWN in the lobby puts you back into the same round with your stats.
  - **Matchmade match:** you are teleported to a lobby server ("RETURNING TO LOBBY", then the Return loading screen),
    as the Lobby key does there today.
  - Either way that match gives you no results row (no end-of-round XP or coins); splat coins already earned stay.
- **No confirmation step:** your one-press rule (2026-10-11).
- **Keys:** L (rebindable, the HUD's Lobby row in Settings), Y / TRIANGLE on a pad while splatted (D11), a click or a
  tap.

### 6.5 The corner number (D4, as today)
- It counts down to the ready time in white (5 → 1), then the automatic spawn in lime (5 → 1), stamping from ×1.45
  every second. Today's "Auto respawn in n" words stay in Inspect for the specs.
- It sits on SPAWN's top-right corner, between the two buttons, as drawn.

## 7. Motion and effects (ask 2)

The new motion uses the game's ink-splat kit (`UI.InkSplat`), at the card's own timing. Feedback (hover, press) runs
at full speed. No new slime (D13).

| # | Moment | What moves | Numbers |
|---|---|---|---|
| M1 | Every kept moment | K1-K18 | as today |
| M2 | The gun | as today: slides in from the right while it lands, kicks once as it hits, a glint crosses it; the slide and kick shrink with its box (×0.886) | lands 0.9-1.78 s; glint 0.55 s |
| M3 | The weapon line | as today: rises 22 px and fades in | 1.28 s, 1 s |
| M4 | SPAWN lands | the countdown well's landing (from ×0.6, +8°, turning in from the right), as today; its number stamps from ×1.45 with it, then every second | 2.0 s |
| M5 | **LOBBY lands** | the same landing 0.12 s later, turning in from the other side, so the pair lands like a one-two | 2.12 s |
| M6 | **SPAWN fills while you wait** (D3) | the face at 42 % brightness; a lime fill (the face's corners and gradient) grows from its left edge in step with the time since the splat | full at the ready time |
| M7 | Ready | the fill completes, dark → lime in 0.15 s; today's punch ×1.12, 4 green droplets, the ready sound; SPAWN's words to full white; a white shine every 2 s (0.8 s, the lobby SPAWN's `UiFx.Shine` sweep). **LOBBY pops** (×1.08, full speed) and lights up when the lock ends | 5 s in TDM / CTF |
| M8 | Hover / gamepad selection | SPAWN (once ready) or LOBBY (once lit): ×1.05 and 3 px up, the word turns yellow (#FFE240, the lobby's hovered title); LOBBY's face lightens 18 % | `UiFx.Button` hover |
| M9 | SPAWN pressed | 0.93 → 1.06 → 1, the face flashes white 0.3 s, "SPAWNING...", the number and the key line fade in 0.3 s; LOBBY dries away (InkSplat dry) | today's press |
| M10 | **LOBBY pressed** | 0.93 → 1.06 → 1, a white flash, "LEAVING..."; SPAWN and the number dry away; once the server says yes, the way out (D10) | the server answers in the same frame |
| M11 | **LOBBY refused** | a shake (±6 px, 12 Hz, 0.3 s), the error sound, "IN COMBAT" in red under the word for 2 s (or the server's reason: "Wait a sec", "Can't now") | the HUD row's `RefusedHold` 2 s |
| M12 | Respawn / leave | today's splat wipe in your ink: back into the match after SPAWN, onto the lobby after LOBBY (D10) | K13 |
| M13 | **The splat wiggles** (your 2026-10-21 ask) | once it has landed, the splat group (splat, outline, glosses) squashes and stretches like jelly about its centre, x and y in opposite phase (a second, faster wave on top so it never looks mechanical), and sways; its droplet bobs. When something hits the card it wobbles harder: SPAWN lighting up, a SPAWN or LOBBY press, a refused LOBBY press. The texts on it stay still | ±3.4 % at 1.25 a second, sway ±2° at 0.6 a second, eased in over 0.4 s from 1.64 s; an impact ±9 % at 3.2 a second, gone in about 0.8 s; the droplet ±4 px |
| M14 | **The border ripples** (your 2026-10-21 ask) | once the slam has settled, the slime's inner edge moves in and out in waves that travel clockwise around the frame, with a smaller ripple running the other way; the waves fade to nothing in the four corners, so the thick corner pools stay put. The 9 drips ride the top edge's wave and keep dripping | the edge moves ±10 px; main wave 760 px long at about 290 px a second, ripple 430 px; eased in over 0.5 s from 0.62 s |

**Built in Roblox with:**
- the binder's own Step (no TweenService), like today; each new part gets an `EnterScale` and a role in `CARD_ROLES`
  (`LobbyButton` → "Lobby", ENTER 0.53);
- the fill is a lime Frame with the face's UICorner 19 and its own top-to-bottom UIGradient, grown from the face's left
  edge. Its Size X is the fraction, never less than its height, so its rounded end keeps its shape;
- the dark → lime and locked → lit changes swap the faces' UIGradient keypoints;
- the shine is the lobby's `UiFx.Shine` sweep on a white mask of the face;
- the refusal shake is an offset on the button's home position;
- the border's wave (M14) uses the same pictures, cut into strips: 96 strips along the top, 96 along the bottom and
  30 down each side, each a 20 px slice of a tile picture (`ImageRectOffset` / `ImageRectSize`), in tint + Shine
  pairs (504 ImageLabels). Each strip is anchored at its screen edge, and Step stretches its length so the slime's
  inner edge moves by the wave at that point. The template builder measures how deep the slime runs in each strip.
  The strips cover all of the slime (the middle of the screen has none), so the 8 whole tiles hide while they show;
- the splat's wiggle (M13) is part of the splat group's pose in the binder's Step: each part (`Splat`, `SplatOutline`,
  the three glosses) takes its home Size × (1 + w, 1 − w) and its home offset from the splat's centre × the same
  factors, plus the sway on its Rotation; the landing's `EnterScale` stays uniform. Five parts a frame; the droplet
  gets a small offset. With Roblox's Reduce Motion on and the screen's `FullMotion` off, or with the Goo style, the
  splat stays still.

## 8. Keys and devices

| Action | Keyboard / mouse | Gamepad | Touch |
|---|---|---|---|
| SPAWN (once ready) | Space (Jump), or click SPAWN | A / CROSS; X while the LoadoutSelect has the selection | tap SPAWN |
| LOBBY (once lit) | **L** (the HUD's Lobby key, rebindable; ★ D8), or click LOBBY | **Y / TRIANGLE** while splatted (★ D11) | tap LOBBY |
| Super Jump map | M: tap to latch, hold to peek; it fades the death screen while open | VIEW / TOUCHPAD | the MAP button |
| Leaderboard | hold Tab | as today | as today |

- **The key lines** read `KeyHints.text(action, device)` (MAP C5), the same text the HUD uses:
  - SPAWN: "[SPACE]" or a rebound key, "[A]" / "[CROSS]" on a pad, nothing on touch;
  - LOBBY: "[L]" or a rebound key, "[Y]" / "[TRIANGLE]" on a pad (D11), nothing on touch.
  - They refresh on every device change and after a rebind, as SPAWN's key does today (`MH:1306-1312,2566-2571`).
- **Why not M:**
  - M is the Super Jump map, and it works while you're splatted: picking a teammate there plans your Super Jump for
    the respawn, and the death screen fades out while it is open (MAP C1).
  - Settings' rebinding gives a key to one action only, so [M] on LOBBY would take M away from the map, or leave M
    doing two things on the death screen.
  - L is already the Lobby key in the HUD (since 2026-10-11) and in Settings.
- **Touch:** there is no Jump while splatted (the touch controls show only MAP then), so SPAWN and LOBBY are the tap
  targets, 275×100 design px each.
- **Phones and tablets:** the card sits in the 16:9 board inside the screen (D15).

## 9. Wiring (how it plugs into the live code)

Every fact is in `code_map/MAP.md` (from the newest saved copies, §0).

- **The screen keeps its name, `SplattedScreen`.** The LoadoutSelect hides whenever "SplattedScreen" isn't shown
  (`EC:995-1004`), and the 24-screen counts and `Keys.UiScreens` pin it.
- **Template** (`template_final.lua`, building `Drafts.SplattedScreen_Final` from the live template):
  - keeps `Border` (8 tiles, 18 drip pictures, `BaseShade`), `FullMotion = true` and `Layout = "InkShot"` (the
    dispatcher still picks V2);
  - adds `Border.Wave`: the 252 strips (tint + Shine) for the wave (M14), each with its slime depth as an attribute;
  - keeps the card pictures (`Splat`, `SplatOutline`, the glosses, `Droplet`: its art also makes the border's falling
    drops, `SSV2:1149`), `SplattedBy`, `KillerName`, `WeaponLine` and `KillerGun`, re-laid inside a centred
    582×356 card (attributes `DesignW` / `DesignH`): the splat group and the pill ×0.884, the gun box 254×256, the name
    and line boxes 254 / 266 px;
  - removes `AvatarWell` and `KillerHealth`;
  - `SpawnButton`: the parked Figma face (`Face`, `Label`, `Seconds`) plus a new `Fill` and `Key`. `LobbyButton`:
    `Face`, `Label`, `Key`. Both native (UIGradient faces, FredokaOne labels): nothing to upload;
  - gui attribute `Spawn = "Final"`.
- **Binder:** `SplattedScreenV2` gets a "Final" mode, with the same API, so MatchHud only adds data.
  - It feature-detects the button: `LobbyButton` → Final, `Blob` → Jelly, `Face` → Face. Jelly and Face stay for the
    parked templates.
  - **Roles:** no Avatar / Health (V2 already skips missing parts); a new role `Lobby` (ENTER 0.53).
  - **The border's wave** (M14): `stepBorderWave` sets each strip's length from the wave at its place along the frame,
    and the drips' positions ride the top edge's wave at their column (the copied V1 drip code adds that offset);
    painting in the killer's ink and the slam work on the strips as they do on the tiles today. With Roblox's Reduce
    Motion on and `FullMotion` off, or with the Goo style, the strips stay still.
  - **The splat's wiggle** (M13): after the splat role's landing, `stepEntrance` multiplies the splat parts' Size and
    their offsets from the splat's centre by the wiggle and adds its sway; impacts come from the ready time and the
    presses the binder already records.
  - **SPAWN:** the Face mode's states, plus the fill (D3) and the key line.
  - **LOBBY:** the states Locked / Lit / Leaving / Refused (reason, 2 s) / Gone. New methods: `SetLobbyKey(key)`,
    `SetLeave(text, tone)` (the model's label) and `TryLeave()` → `host.RequestLeave()`.
  - **Inspect:** `Lobby = {State, Text, Key, LockedUntil}` and `SpawnFill`.
- **MatchHud:**
  - **A host call `RequestLeave()`:** `LobbyLeave:Press` with the MatchId and phase, as `PressLobby` does
    (`MH:1456-1486`), but allowed while the death screen shows. Today `PressLobby` needs the gameplay HUD
    (`MH:1457`), which is why L does nothing while you're splatted.
  - **The reply:** `Notify LeftMatch` (`MH:1974-1986`) already reaches the model. Step writes `LobbyLeave.label` onto
    the card (`SetLeave`), as it does for the HUD (`MH:2652-2661`).
  - **The keys:** `_hookLobbyKey` (`MH:1292-1314`) calls the card's `TryLeave` while you're splatted. The pad's Y is
    read the same way (UserInputService), only while the death screen shows (D11).
  - **The key lines:** `SetLobbyKey(KeyHints.text("Lobby", device))` next to `SetRespawnKey` (`MH:2566-2571`), plus a
    pad entry for Lobby in KeyHints' fallback (D11). Use KeyHints, not `Catalog.key`, which returns "" for Lobby.
  - **The lock:** from the death info (`DiedAt`, `SourceKind`) and whether this is a match server.
  - **Kept for the parked templates:** the `KillerHealth` host call and `KillerUserId` / `KillerId`. `killerSkinOf`
    still feeds the gun.
- **The way out (D10):**
  - MatchHud starts the splat wipe on the press, as `RF:Cover("RespawnNow")` does for SPAWN (`MH:967-975`).
  - The lobby swaps in under the cover. LobbyFlow applies the lobby in the same frame as the Deployed change today, so
    it waits for "covered" while a leave cover runs.
  - On a match server the teleport's own screen (TeleportScreen, 69) covers it, as for the Lobby key today.
- **Death camera (D12):** `CameraConfig.Spectate.FollowPivotHeight` 2.6 → 1.6 (`CAMCFG:209-210`). The
  `DeathCamRig.spec:94-97` allows 1.5-4.
- **LoadoutSelect:** no change for the list (it ends at 602 / 631). Its locked-tile toast is D16.
- **Studio preview:** the DevBridge "Death" scene shows the new card as it is (its killer's HP is simply not drawn).
- **Specs:**
  - `Hud.SplattedScreenV2.spec`: the template contract (no AvatarWell / KillerHealth, the two buttons) and the Final
    mode (the fill, the key lines, LOBBY's states, the lock, a refusal, the leave call, Gone). The Jelly and Face tests
    move to their parked templates;
  - `Hud.DeathFlow.spec` (`:806` needs a SplatCard: kept) and `Hud.RespawnGrace.spec` (Design V2: unchanged);
  - `InputCamera.DeathCamRig.spec`: 1.6 is inside its range;
  - a MatchHud test: `RequestLeave` while splatted, and L / Y routing.
- **Rollback:** `rollback.lua` swaps the parked template (`Drafts.SplattedScreen_InkShotJelly`) back. The binder's Jelly
  mode drives it again; no code edits.

## 10. Decisions (★ = recommended; the videos show the ★ picks)

| # | Question | ★ Recommended | Other choice |
|---|---|---|---|
| D1 | What gets rebuilt | **A ★** the card only; the live border and its cut-out drips stay (same art) | B: re-import the whole frame, border included (no visible gain) |
| D2 | SPAWN's look | **A ★** your flat face as drawn, "[SPACE]" under the word. This **reverses your 2026-10-18 request** ("replace it with the 'Spawn' button from the lobby"): that jelly is the old lobby's art, the lobby itself changed on 2026-10-19, and your new frame draws the flat face | B: keep the jelly (it stays parked as the rollback: one swap) |
| D3 | SPAWN before it can be pressed | **A ★** dark lime that fills with lime as the countdown runs. This **reverses the 2026-10-17 grey**: next to your grey LOBBY, two grey buttons would look alike (a template switch keeps grey) | B: grey, then lime (as built on 10-17) · C: lime from the start; an early press shakes |
| D4 | What the corner number counts | **A ★** as today: down to the ready time (white), then the automatic spawn (lime) | B: one countdown to the automatic spawn (10 → 1) |
| D5 | The key lines | **A ★** the player's real key per device ("[SPACE]" / "[A]"; "[L]" / "[Y]"; none on touch) | B: always the words as drawn |
| D6 | The gun | **A ★** as today: the killer's own gun with its skin | B: always the plain render |
| D7 | The killer's picture and HP bar | **A ★** gone, as drawn (the code stays for the parked templates) | B: keep a small headshot and bar left of the splat |
| D8 | LOBBY's key | **A ★** **L**, the HUD's Lobby key; the line reads "[L]". This **changes your "[M]"**: M is the Super Jump map, which works while you're splatted | B: M as drawn: M then leaves the match while you're splatted, and the map needs another key |
| D9 | LOBBY right after a splat | **A ★** your rule stays (2026-10-11, "out of combat only"): in rotation rounds LOBBY waits 5 s from the killing hit, dimmed, and lights up with SPAWN; matchmade servers have no lock | B: splatted players skip the lock (a server change). A leave + quick redeploy could then beat the 5 s respawn wait, so the redeploy would need its own wait |
| D10 | The way out after LOBBY | **A ★** the respawn splat wipe in your ink, opening on the lobby (SPAWN and LOBBY leave the same way; the lobby swaps in under the cover) | B: a quick fade (0.14 s), then the lobby's own opening, as the HUD's Lobby key does |
| D11 | LOBBY on a gamepad | **A ★** Y / TRIANGLE while splatted (A = respawn, VIEW = map, X / B / LB / RB = the LoadoutSelect; Y to be confirmed free in Studio) | B: none, as the HUD's Lobby today (keyboard, mouse and touch only) |
| D12 | The death camera with a centred card | **A ★** `FollowPivotHeight` 2.6 → 1.6: the killer's feet end at about 60 % of the screen height, above the card's top (61 %) | B: unchanged: the card hides their shins and feet |
| D13 | New slime | **A ★** none; the new parts move cleanly | B: an ink splash where the gun lands |
| D14 | The weapon line on light inks | **A ★** keep the live 2 px dark outline | B: as drawn |
| D15 | Phones and tablets | **A ★** the card in the 16:9 board fitted inside the screen, the border stretched to the edges (as today) | B: a bigger card on phones (×1.15) |
| D16 | The LoadoutSelect's locked-tile toast over the card's top | **A ★** leave it: it shows for 1.6 s after a press on a locked tile | B: move it above the tile list on the respawn screen |

## 11. Build steps (when you say "build it")

- **M0:** with Studio reachable again, re-check every MAP.md checksum and line live (scripts change daily; several
  sessions edit the same place).
- **M1:** (optional) the Figma Build copy with C1-C7.
- **M2:** `template_final.lua`: from the live `SplattedScreen` into `Drafts.SplattedScreen_Final`:
  - re-lay the card in the centre (the Board's 16:9 stays): the splat group and the pill ×0.884, the gun box, the name
    and line boxes;
  - remove `AvatarWell` and `KillerHealth`;
  - put in your flat `SpawnButton` (Face + Fill + Label + Key + Seconds) and `LobbyButton` (Face + Label + Key);
  - add `Border.Wave` (the 252 strip pairs, measured from the tile pictures);
  - set `Spawn = "Final"`.
  - Preview it in Edit mode, or with the layout dump + redraw if Studio isn't drawing.
- **M3:** go live with the roblox-ui-go-live skill, in parallel sessions (one owner per script, a CONTRACT.md):
  1. **binder:** `SplattedScreenV2` "Final" mode (the roles without Avatar / Health, the fill, the key lines, LOBBY's
     states, the splat's wiggle, the border's wave, M4-M14); Jelly and Face stay for the parked templates;
  2. **MatchHud:** `RequestLeave`, the reply on the card, L and Y while splatted, the key lines, the lock, the leave's
     wipe; LobbyFlow waiting for the cover;
  3. **camera:** `FollowPivotHeight` 1.6 (D12);
  4. **specs.**
- **M4:** specs and the full suite.
- **M5:** `swap.lua` (today's screen parked as `Drafts.SplattedScreen_InkShotJelly`). Then a live playtest with your
  OK:
  - splats by a bot with a gun, a grenade and a special, and a sea splat;
  - SPAWN early, ready and pressed, and the automatic spawn;
  - LOBBY during the lock and after it, by click, L and Y;
  - the map and Tab while splatted;
  - a matchmade match (LOBBY → the teleport);
  - a phone size, and the Goo switch.
- **M6:** `build/CHANGES.md` (checksums, `rollback.lua`), memory update.

## 12. Risks and open questions

- **Not checked live today.** Studio couldn't open WIP on this network (Fortinet TLS inspection). M0 re-checks
  everything; edits made in Studio after the last saved copies would not be in MAP.md.
- **[M] vs the map** (D8): with B, Settings' rebinding rules have to move the map off M.
- **The lock on the client** is an estimate. After a sea splat that follows an earlier hit, LOBBY may light up a
  little early or late; the server's answer stays final ("In combat" if it refuses).
- **Leaving costs the round's results row** (no end-of-round XP or coins), as the Lobby key does today. There is no
  confirmation, by your one-press rule.
- **The LoadoutSelect's toast** can cross the card's top for 1.6 s (D16). With the LoadoutSelect open, X / B / LB / RB
  belong to it; D11 uses Y.
- **Duels on match servers:** a splat can end a round (2 s between rounds). The death screen and LOBBY there haven't
  been played since the matchmaking build (MAP open question 10).
- **Update() re-applies everything:** the gun must not restart its entrance (as today).
- **The Goo style** (`MotionStyle = "Goo"`, a rollback switch) isn't in the videos; SPAWN and LOBBY only fade there.
- **"Ink Blaster" isn't a weapon:** the line uses the game's names (Ink Shotgun, Ink RPG, Ink Grenade, Tidal Slam…).
- **The narrower name box** (254 px) shrinks long names a little sooner (the cases video).
- **The border's wave costs 504 small updates a frame** while you're splatted. A `WaveSlice` template attribute can
  pick 40 px strips (252 ImageLabels) if phones need it; the steps along the edge stay under 2 px at 20 px and about
  4 px at 40 px.
- **The wave stops in the corners** on purpose: the thick corner pools and the seams between the strip groups stay
  still there.
- **The wiggle moves the splat under still texts.** At ±3.4 % the name and the weapon line stay inside the splat; a
  bigger wiggle would need the texts to ride with it.
- **The death camera:** with 1.6 the killer's head sits at about 35 % of the screen height. Walls shorten the boom,
  which makes the killer bigger; the card can then still cover their feet.

## 13. Videos

All 1920×1080, 30 fps, rendered from the mock-up (`tools/render_videos.sh`). Captions name each moment; they show the
★ picks.

| Video | What it shows |
|---|---|
| `ds_death.mp4` | a splat in a real match (cobalt killer, Ink Shotgun): hit, the border slamming in and rippling, droplets, the card landing in the bottom centre, the splat wiggling, SPAWN filling, SPAWN and LOBBY lighting up at 5 s (the splat wobbles), the press, the wipe, back in |
| `ds_lobby.mp4` | a tangerine sniper splat: LOBBY pressed during the lock ("In combat"), then at 5 s: "LEAVING...", SPAWN dries away, the splat wipe opens on the lobby |
| `ds_compare.mp4` | today's live screen and DeathScreenFinal side by side, the same death: every kept moment lines up; only the new side's border ripples and its splat wiggles |
| `ds_parts.mp4` | the new card up close at half speed: gun, name, weapon line, the splat starting to wiggle, SPAWN and LOBBY landing, the fill, ready (the splat wobbles), hover LOBBY, hover and press SPAWN |
| `ds_cases.mp4` | four killers: tangerine with a sniper, lime with a special, purple with a long name and the RPG, and the sea (no hit, so LOBBY is lit at once) |

**Artifact:** https://claude.ai/artifact/FSUStERKtfuoBAJGkUqcvH (private; the videos, the mock-up and §1-§12). Republish with `python3 preview/build.py`
and the same `preview/index.html` path (videos and posters as files).
