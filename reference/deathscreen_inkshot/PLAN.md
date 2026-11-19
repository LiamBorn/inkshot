# DeathScreen: plan for your Figma design (2026-10-17)

**Request (user, 2026-10-17, with a screenshot of the frame):** a detailed plan, with videos, for the Figma frame
**DeathScreen** (Splatoon UI › page InkShot). It is the screen a player sees when they are splatted, and it replaces the
current death screen UI.
1. Keep the current animations, tweens and effects; just replace the UI with the new one.
2. Add new animations, tweens and effects where they're needed.

**Status: BUILT + LIVE in WIP (2026-10-17)**, every ★ pick (user: "Go with your recommendations"). What was built,
the checksums, the tests and the rollback (`build/rollback.lua`, no code change) are in `build/CHANGES.md`. The plan
below is unchanged from the version the videos show.

**Where things are** (`reference/deathscreen_inkshot/`)
- `PLAN.md`: this plan.
- `code_map/MAP.md`: the live code, read in Studio on 2026-10-17 (every fact has a script and a line).
  `code_map/live/SplattedScreen.lua` is an exact copy of today's binder (2,248 lines).
- `figma/`: the frame (`deathscreen_1025-583.png`), the older copy of today's card (`deathscreen_old_1006-189.png`),
  the RIVALS screenshot that sits above the frame (`rivals_reference_1006-3.png`), your screenshot, and `raw/`.
- `preview/`: the animated mock-up. `src/ds.js` (the engine: the live death screen, the ink-splat kit and the respawn
  wipe ported line by line, plus the new parts), `src/kit.js`, `art/` (the live template's own pictures), `page.html`,
  `build.py` → `index.html` (published), `index.local.html`, `record.html`.
- `videos/ds_{death,compare,parts,cases}.mp4` + posters. `tools/render_videos.sh` re-renders them.
- `tools/`: `record.mjs` (headless Chrome, port **9935**), `pageshot.mjs` (port **9936**), `mp4` (AVFoundation).
- Private artifact: https://claude.ai/artifact/SRnG3T2wThkcuxyCnuTAv8

---

## 1. Summary

- **Your DeathScreen becomes the death screen in every match.** Today's border, its drips and every animation stay
  exactly as they are. The card is new: it moves to the bottom right, and the countdown becomes your SPAWN button.
- **Kept, 1:1 with the live code** (ask 1): the killer's ink hits the whole screen; the border slams in from ×1.3;
  16 droplets fly in and stick to the glass; the 9 drips drip for real and let their drops fall; the card lands part
  by part (splat, name, SPLATTED BY, droplet, avatar); the number stamps every second; the ready punch with green
  droplets, the ready sound and the key; the respawn splat wipe; the killer's ink on the border and the splat; the
  killer's headshot; the death camera that swings to the killer and follows them; the 3-2-1 ticks; the map hiding the
  screen; Tab; FullMotion.
- **Changed by your design:**
  - the countdown well and the "Respawn" label become **your SPAWN button**, landing in the countdown's slot, with the
    number at its corner. It waits in grey until it can be pressed, then lights up lime (★ D3);
  - the number counts down to SPAWN as today, then keeps counting the automatic spawn in lime; today's
    "Auto respawn in 5" line moves into it (★ D2);
  - the killer's name is smaller and tilted, the whole card sits bottom right;
  - the "Hold M To Plan A SuperJump" pill is gone, as you drew it (★ D9).
- **New parts, each with its own motion** (ask 2):
  - **the killer's gun**: the real gun and skin they splatted you with, swinging in from the right, kicking once, then
    a glint;
  - **"Splatted by Ink Shotgun"** under the name, rising in like today's "Respawn" label;
  - **the killer's HP bar** under their picture: it fills as it lands, then follows them live. At 25 % or less it is
    red and pulses; if they're splatted while you watch, it empties, their picture greys and the HUD roster's X
    stamps on it;
  - **SPAWN**: today's ready punch and green droplets, plus the lobby SPAWN's shine every 2 s and the key cap; hover
    grows it; a press flashes it and reads "SPAWNING...".
- **No new slime.** The only ink effects are today's. Everything new is clean motion, like your Figma.
- **With your LoadoutSelect** (live since today): it still lands on top of the death screen 0.55 s after the splat.
  With today's one-row lists its tiles end just above the new card (see the figure); a two-row list needs a slightly
  smaller shrink (D14).
- **Under the hood:** a template built from today's (the border and the card pictures are reused); today's binder kept
  as V1 behind a dispatcher, and a V2 binder with the same API for the new card (§9); the killer's id and skin added to
  the death info on the client (no server change, no new remote); today's screen parked as the rollback.

## 2. Your frame, part by part

Figma file "Splatoon UI" (`6bTQxv11dp3IMSu63qjgwm`), page **InkShot** (863:146), group **`DeathScreen` (1025:583)** at
(2281, 5581), 1920×1080. Positions are frame pixels; Figma turns counter-clockwise, so 6° there is −6 in Roblox.

| Figma part (node) | Where, size | What it is | Use in the game |
|---|---|---|---|
| `Background` (1025:584) | full frame | baseplate picture | mock backdrop, **not imported** |
| `Group 383` › `Slime Border` (1025:586) | full frame | Backing, Slime, Drips 1-11, Droplets, Shade, Swirls (27), Shine (17) | **unchanged**: the same art as today's live `Border` (8 tiles + 9 cut-out drips); kept as it is |
| `Splat` ×2 (1025:688 / 689) | centre 1432.5, 723.4; 469×267 | the jelly splat (black 3 px outline) + its white 50 % inner outline | today's `Splat` / `SplatOutline` pictures (white art painted in the killer's ink + Shine), moved |
| `Left` / `Bottom` / `Top Gloss` (1025:691-693) | around the splat | white glosses | today's glosses, moved |
| `Droplet 2` (1025:694) | centre 1225.5, 783.6; 25×25 | the splat's droplet | today's `Droplet`, moved |
| `Ability` › `Pill` › `SPLATTED BY` (1025:698) | centre 1431.6, 621.9; 300×50, 5° | dark pill, Fredoka Bold 35, 4 px black outline | today's `SplattedBy`, moved |
| `Group 494` › `Well` › `Glyph`, `Avatar` (1025:718) | centre 1110, 723; 150×150 | dark round well, person icon | today's `AvatarWell`: the killer's headshot (the icon without one), moved |
| `HP bar` (1025:737): `Rectangle 4`, `Rectangle 5` | 1035, 810; 150×12, r11 | black track; lime fill #DAFA19 → #6AF105 (top to bottom), 1.5 px white 40 % edge, at 65 % | **new** `KillerHealth` |
| `Render` (1025:712) | 1569, 578; 287×290 | a placeholder lime water gun | **new** `KillerGun`: the killer's weapon |
| `Score` "LIAMBORN" (1025:690) | centre 1433.5, 705.2; 6° | Fredoka Bold 50, white, 5 px #0A0712 outline, 0/4 shadow | today's `KillerName` (85 → 50, tilted) |
| `Score` "Splatted by Ink Blaster" (1025:728) | centre 1439.9, 752; 6° | Fredoka Bold 25, #DADADA | **new** `WeaponLine` |
| `Spawn` (1025:733): `Rectangle 9758`, `Score` "SPAWN", `5` | 1296, 889; 275×100, r19; the digit centred on the button's top-right corner (1571, 889.5) | lime #E1FF98 → #AFFF00 → #72CC00; "SPAWN" Fredoka Bold 40, 3.6 px outline, 0/2 shadow; "5" Fredoka Bold 55, 5 px black outline | **new** `SpawnButton`, replacing today's `Countdown` well, `RespawnLabel` and the invisible `RespawnButton` |

**Things found while reading the file**
- The splat, its glosses and droplet, SPLATTED BY and the avatar well moved by exactly **(+413, −117)** from today's
  card. Only the name, the countdown well and "Respawn" changed. So the import reuses today's card pictures.
- The SPAWN button is the same size, radius and gradient as the one you drew for LoadoutSelect (1015:579).
- The number at the corner is the only countdown: no "Respawn Now", no "Auto respawn in 5". §6.4 and D2 cover it.
- A second, older `DeathScreen` (1006:189) is a copy of today's card; this plan uses 1025:583 (the one in your
  screenshot). The RIVALS screenshot above the frame (1006:3) shows the same idea: the killer's picture with their
  health, "eliminated you with Shotgun", and their gun drawn big at the card's edge.
- Both text layers are named "Score" and the HP fill "Rectangle 5"; the Build copy names them (C1).
- The weapon line (#DADADA, no outline) is hard to read on light inks such as lime (see the cases video): C3.

## 3. What stays exactly as today (ask 1)

All from `MatchHud.Screens.SplattedScreen` (`SS`), `UI.InkSplat` and `UI.SplatWipe`, read 2026-10-17. Times are real
seconds after the splat; the game plays its ink motion at ¼ speed (`InkSplat.TimeScale = 4`).

| # | Today's effect | Code | Numbers | On the new screen |
|---|---|---|---|---|
| K1 | The killer's ink hits the whole screen | `splatHit` `SS:581-595` | Splat1 grows ×0.25 → ×1 in 0.28 s at 96 %, then blows off to ×1.35 while fading, gone at 1.28 s | unchanged |
| K2 | The border slams in | `splatFrame` `SS:566-577` | ×1.3 → ×1 from 0.08 s, 0.56 s, quartic ease-out, no overshoot | unchanged |
| K3 | Droplets stick to the glass | `stepSplat` `SS:1502-1514` | 16 droplets at 0.4 s fly 6-17 % inward from the border and stay until the respawn | unchanged |
| K4 | The drips drip for real | `dripCycle` `SS:606-632`, `placeFall` `SS:1098-1134` | each of the 9 drips stretches 1.3-2.1 s, lets its drop go (it falls with gravity behind the bottom band), snaps back, swells a new drop, rests 0.3-1.1 s | unchanged |
| K5 | The killer's ink paints the art | `paint` / `applyInfo` `SS:1562-1596` | white tint pictures × the ink, Shine pictures stay white | unchanged (the gun is not painted) |
| K6 | The card lands part by part | `cardMotionSplat` `SS:512-536`, `SPLAT_ENTRANCE` `SS:169-179` | splat 0.72 s (turning −24°), name 1.12 s (stamps from ×1.9), SPLATTED BY 1.44 s, droplet 1.6 s, avatar 1.76 s | the same parts, the same times, at their new places |
| K7 | The card splat throws droplets | `SS:1515-1520` | 8 droplets at 0.8 s | unchanged |
| K8 | The countdown well lands, its number stamps each second | `SS:2182-2193` | 2.0 s (well landing, +8°), number from ×1.45 every second | **SPAWN takes the slot**; its corner number stamps the same way |
| K9 | "Respawn" rises under the well | `SS:516-526` | 2.64 s, 22 px over 1 s | the SPAWN label lands with the button; the rise moves to the new weapon line |
| K10 | The Super Jump hint lands | `SS:2208-2219` | 3.4 s, panel landing | **gone** (D9) |
| K11 | RESPAWN NOW turns ready | `SS:1936-1949`, `SS:1521-1533`, `SS:2090-2094` | punch ×1.12 (0.88 s), 4 green droplets upward, the "SpecialReady" sound, the key cap shows | **on the SPAWN button**, plus a shine (§7 M7) |
| K12 | A press | `SS:1674-1684`, `SS:1922-1925` | confirm sound (error sound if early), the face flashes white 0.3 s, "Respawning..." | the same on SPAWN, reading "SPAWNING..." |
| K13 | The respawn splat wipe | `UI.SplatWipe` | 5 splats of your ink + a backdrop, covered at 1.2 s; a splat-shaped hole blasts open in 1.8 s with a white rim flash | unchanged |
| K14 | The killer's headshot | `SS:1597-1608` | `rbxthumb` AvatarHeadShot of `KillerUserId`, the person icon without one | unchanged |
| K15 | The map and Tab | MatchHud `splatGate`, Tab board | the map (M) fades the screen out and back; Tab shows the board | unchanged |
| K16 | Switches | gui attributes | `FullMotion = true` (full motion even with Reduce Motion on); `MotionStyle = "Goo"` (the 10-07 goo look) | kept; the Goo style gives the new parts plain fades |
| K17 | The death camera | `MH.DeathCam`, `CameraConfig` | holds 0.7 s on the splat spot, swings to the killer (0.65 s + 0.004 s a stud, at most 1.2 s) and follows them from behind and above, their chest mid-screen; without a killer it circles the spot | unchanged; it already does what your RIVALS screenshot shows, and the killer stays clear of a bottom-right card |
| K18 | The countdown ticks | `AudioController:987-1016` | "CountdownTick" at 3, 2, 1 before the ready time | unchanged |

## 4. Changes to draw in a Figma Build copy (your group stays untouched)

Optional: the template can be built straight from today's (§9, like the Teleporting build). If you'd rather see them in
Figma first, duplicate `DeathScreen` into "DeathScreen · Build" and draw:

| # | Change | Why |
|---|---|---|
| C1 | Name the parts: `SplatCard` {`Splat`, `SplatOutline`, `LeftGloss`, `BottomGloss`, `TopGloss`, `Droplet`, `SplattedBy`, `AvatarWell`, `KillerHealth` {`Track`, `Fill`}, `KillerGun`, `KillerName`, `WeaponLine`, `SpawnButton` {`Face`, `Label`, `Seconds`, `KeyCap`}}. Leave out `Background`; the border stays today's | the binder finds parts by name |
| C2 | SPAWN's waiting look: your button in greys (#E8E8EC → #BEBEC4 → #8C8C94), label at 75 % | D3 A |
| C3 | Weapon line: a 2 px #0A0712 outline at 55 % | it reads on light inks (lime, yellow, orange) |
| C4 | Key cap on SPAWN's left end, tilted −8°: a light cap, 3 px dark edge, "SPACE" | D10 A |
| C5 | HP bar, low: red #FF8B7A → #FF2B2B | D6 A |
| C6 | The killer-down X over the avatar (the HUD roster's X, red) | D8 A |
| C7 | `KillerGun` becomes an empty 287×290 frame (the game draws the gun in it); the placeholder blaster goes | D4 A |

## 5. How it works

### 5.1 A splat in TDM or CTF (the videos)
| t after the splat | What happens |
|---|---|
| 0 | the killer's ink hits the screen (K1); the camera holds on the spot, then swings to the killer (K17) |
| 0.08 | the border slams in (K2) |
| 0.40 | droplets fly in and stick to the glass (K3) |
| 0.55 | your LoadoutSelect lands on top (live since today; not drawn in the videos, see the figure) |
| 0.55-0.84 | the drips start dripping, each on its own rhythm (K4) |
| 0.72 / 0.80 | the splat lands and throws its droplets (K6, K7) |
| 0.90 | **the gun swings in** (M2) |
| 1.12 | the name stamps |
| 1.28 | **"Splatted by Ink Shotgun" rises** (M3) |
| 1.44 / 1.60 | SPLATTED BY stamps; the droplet pops |
| 1.76 | the avatar lands with **its HP bar**; the bar fills from 2.1 s (M4) |
| 2.00 | **SPAWN lands, grey**, its number stamping ("3"); then each second (M6) |
| 5.00 | **SPAWN is ready**: lime, punch, green droplets, sound, key cap, shine; the number turns lime and counts the automatic spawn (5 → 1) (M7) |
| press | flash, "SPAWNING...", the wipe covers in 1.2 s, the hole opens in 1.8 s (M9, K13) |
| 8.60 | without a press, the wipe starts by itself |
| 10.00 | the automatic respawn |

Other modes keep their own times (§5.2); only TDM and CTF are in the rotation today.

### 5.2 Times per mode
RESPAWN NOW works from the ready time until 0.3 s before the automatic spawn (`RNR:50-87`, MinRemaining). For a
player the automatic spawn is the ready time + 5 s (AutoGrace); bots have no grace (MAP D1).

| Mode | Ready (SPAWN lights up) | Automatic spawn | In the rotation |
|---|---|---|---|
| Team Deathmatch | 5 s | 10 s | yes |
| Capture the Flag | 5 s | 10 s | yes |
| Turf War | 5.5 s | 10.5 s | no |
| Free for All | 3 s | 8 s | no |
| Gun Game | 3 s | 8 s | no (no LoadoutSelect after a death) |
| Duel | 2 s, between rounds | 7 s | no |
| Admin fast respawn | at once | 1.5 s | — |

### 5.3 Who splatted you (what the card shows)
| Splat by | Name | Weapon line | Gun | HP bar |
|---|---|---|---|---|
| a gun | the killer | "Splatted by Ink Shotgun" | that gun, with its skin | live |
| a grenade / the RPG | the killer | "Splatted by Ink Grenade" | the grenade / RPG | live |
| a special | the killer | "Splatted by Tidal Slam" | the special's icon | live |
| the sea, credited to the last attacker | the killer | "Splatted into the sea" | none | live |
| Quick Melee (F) | the killer | "Splatted by Quick Melee" | none (no picture exists) | live |
| the sea or a fall, no one credited (also a fall on your own) | "The sea" | none | none | none |
| an admin kill | "Splatted!", no SPLATTED BY | none | none | none |
| a teammate (only with friendly fire on) | the teammate, in your ink | their weapon | their gun | live |

Enemy ink can't splat, and no weapon can splat its owner (MAP C2). With no killer, the border takes the other team's
ink, as today.

## 6. The new parts

### 6.1 The killer's gun (D4)
- **Which item:** the splat event already carries it: `WeaponId` (a gun, the RPG, Quick Melee), `SubWeaponId` for a
  grenade, `SpecialId` for a special (MAP C1-C2).
- **Its skin:** not in the event, but every client already has every combatant's loadout: the record attributes
  `WeaponPrimary/Secondary/Utility` and `SkinPrimary/Secondary/Utility`, in the Store as `Weapons[1..3]` and
  `Skins[1..3]`. The skin is the one on the slot that holds the killing item ("Default" otherwise), exactly how the
  server picks the gun for the match-end showcase (`MM.skinOf`, `MM:1998-2017`). No server change.
- **The picture:** the LoadoutSelect's own rule (`EV3.setPicture`, `EV3:385-417`): the uploaded render for the
  default skin, a skinned 3D model (`WeaponModels.icon` + `SkinLook`) for any other skin, the ability art for the
  specials. The gun on the death card looks exactly like the same gun in the LoadoutSelect list. The HUD's
  `WeaponIcon` can't draw skins, so it isn't used.
- **Where:** your `Render` box (287×290 at 1569, 578), aiming up-right like your drawing; it overlaps the splat's
  right end, as drawn.
- **None** for Quick Melee, the sea and no killer (D5).

### 6.2 The weapon line
- "Splatted by " + the weapon's display name (`Catalog.weapon(id).Name`, the same name today's code already computes
  as the "weapon line", `SS:733-752`); specials and grenades use their own names; the sea: "Splatted into the sea".
- A long line shrinks to fit 300 px (TextScaled), as the name does.

### 6.3 The killer's HP bar (D6-D8)
- **The data is live already:** every combatant record carries `HP` / `MaxHP` (max 200), `Alive` and `Present`. Hits
  are sent at once, regeneration at most 10 times a second, and nothing stops while you're splatted (MAP C5). The
  death info just doesn't say who the killer is: it gets the event's `KillerId`, and the screen reads the killer's
  entry every frame.
- **Look** (D6 A): your lime gradient; at 25 % or less, red with a white pulse, so a weak killer stands out.
- **Motion** (D7 A, M4-M5): it fills as it lands; a hit drains it in 0.35 s behind a white piece (the model is the
  enemy bars' ghost, `EB:445-464`); it refills as they regenerate (from 1.3 s after their last hit).
- **The killer splatted while you watch** (D8 A): it empties, their picture greys, and the HUD roster's X stamps on
  it. A teammate's revenge, shown on your screen.
- **A killer who left** (`Present = false`): the bar fades out; their name and picture stay.
- **None** when nobody splatted you.

### 6.4 SPAWN (D2, D3, D10)
- **Waiting** (splat → ready): grey, label at 75 %, the number counts down to the ready time (as today's well). An
  early press plays the error sound, as today.
- **Ready** (ready → the wipe): lime with today's punch, green droplets and ready sound; the key cap pops onto the left
  end; a shine crosses it every 2 s. The number turns lime and counts the automatic spawn.
- **Pressed**: the face flashes white, "SPAWNING...", the number fades; the press is sent (today's
  `RequestRespawnNow`); if no answer comes in 2 s it re-arms (today's `PENDING_TIMEOUT`).
- **Once the timer's cover starts** (8.6 s in TDM / CTF): it reads "SPAWNING..." and takes no presses, as today's label
  does once the respawn is under way (`SS:2100-2107`). The server refuses a press in the last 0.3 s anyway.
- Keys: Space (Jump), pad A, the LoadoutSelect's pad X, a click or a tap: all as today (§8).

## 7. Motion and effects (ask 2)

The new motion uses the game's ink-splat kit (`UI.InkSplat`), at the card's own timing. Feedback (hover, press) runs
at full speed. No new slime (D11).

| # | Moment | What moves | Numbers |
|---|---|---|---|
| M1 | Every kept moment | K1-K18 | as today |
| M2 | The gun | slides in from 150 px right while it lands (from ×0.72, turning +14° → its drawn tilt, peak ×1.06); kicks once as it hits (18 px back, muzzle 7° up, back in 0.34 s); a glint crosses it 0.95 s later | lands 0.9-1.78 s; glint 0.55 s |
| M3 | The weapon line | rises 22 px and fades in | 1.28 s, 1 s (today's "Respawn" rise) |
| M4 | The HP bar arrives | lands with the avatar (panel landing); the fill grows from 0 to the killer's health | 1.76 s; fill 2.1-2.6 s |
| M5 | The HP bar lives | a drop drains in 0.35 s behind a white piece that fades in 0.5 s; ≤ 25 %: red + a white pulse (1.6 Hz); the killer splatted: it empties, their picture greys (0.25 s), the X stamps | live |
| M6 | SPAWN lands | the countdown well's landing (from ×0.6, +8°); its number stamps from ×1.45 with it, then every second | 2.0 s |
| M7 | SPAWN ready | grey → lime in 0.15 s; today's punch ×1.12, 4 green droplets, ready sound; the key cap pops (0.14 s); a white shine crosses it every 2 s (0.8 s, the lobby SPAWN's `UiFx.Shine` sweep) | at the ready time |
| M8 | Hover (mouse) | ×1.05 and 3 px up | `UiFx.Button` hover |
| M9 | Press | 0.93 → 1.06 → 1, the face flashes white 0.3 s, "SPAWNING...", the number fades in 0.3 s | today's press |
| M10 | Respawn | today's splat wipe | K13 |

**Built in Roblox with:** the binder's own Step (no TweenService), like today: each new part gets an `EnterScale` and a
role in `CARD_ROLES` / `SPLAT_ENTRANCE`; the gun's kick is an offset on its home position; the glint is a moving
UIGradient on a white silhouette copy of the render (one small upload per gun), or, for a skinned 3D model, the
ViewportFrame's `LightDirection` swept across it; the SPAWN shine is
`UiFx.Shine` with `Sweep`, a white mask of the button; the HP fill is a Frame with a UIGradient whose Size follows the
health; the grey → lime change swaps the button's UIGradient keypoints.

## 8. Keys and devices

| Action | Keyboard / mouse | Gamepad | Touch |
|---|---|---|---|
| SPAWN (once ready) | Space (Jump), or click SPAWN | A (Jump); X while the LoadoutSelect has the selection | tap SPAWN |
| Super Jump map | M (hides the death screen while open) | as today | the MAP button |
| Leaderboard | hold Tab | as today | as today |

- The key cap shows the Jump key: "SPACE", the pad's A glyph, nothing on touch (today's `SetRespawnKey`, `SS:1821-1833`).
- On phones and tablets the card sits in a 16:9 board inside the safe area (D13); SPAWN is the tap target (275×100
  design px, bigger than today's invisible button). While splatted, touch has no Jump: tapping SPAWN is the way.

## 9. Wiring (how it plugs into the live code)

Every fact is in `code_map/MAP.md`. No new remote and no server change.

- **The screen keeps its name, `SplattedScreen`.** The LoadoutSelect frame hides whenever it isn't shown
  (`EC:956-967`), and the 21-screen counts and `Keys.UiScreens` pin it (MAP H2).
- **Template** (`template_inkshot.lua`, building `Drafts.SplattedScreen_InkShot` from today's template):
  - keeps `Border` (8 tiles, 18 drip pictures, `BaseShade`) and `FullMotion = true`;
  - keeps the card pictures (`Splat`, `SplatOutline`, the glosses, `Droplet`: its art also makes the border's falling
    drops, `SS:1014-1055`), `SplattedBy` and `AvatarWell`, moved by (+413, −117) inside the new 821×411 card;
  - restyles `KillerName` (Shadow + Text, the 50 px look, rotation −6);
  - adds native parts: `WeaponLine` (FredokaOne, #DADADA, 2 px outline), `KillerHealth` (Track + Fill with a
    UIGradient), `KillerGun` (an ImageLabel for renders and a slot for the 3D model), `SpawnButton` (an ImageButton:
    Face with a UIGradient and UICorner 19, `Label`, `Seconds`, `KeyCap`);
  - removes `Countdown`, `RespawnLabel` and `SuperJumpHint`; sets `Layout = "InkShot"`;
  - puts `SplatCard` in a 16:9 board fitted inside the device's safe area (D13), while the border keeps running to the
    screen edges (`ScreenInsets = None`, as today).
- **Binder:** today's binder (2,248 lines) can't take this card as it is. Without the hint it builds a code-made one,
  and its press area and key cap hang off `Countdown` (MAP I.5-I.6). So, as the go-live pattern does elsewhere:
  - `SplattedScreen` becomes a dispatcher: `Layout = "InkShot"` → **`SplattedScreenV2`**, anything else → today's
    binder as **V1** (Group 310 and today's layout, unchanged);
  - V2 has the same API (`new`, `Show`, `Update`, `Hide`, `SetHintKey` (kept, does nothing), `SetRespawnKey`,
    `TryRespawnNow`, `WantsCursor`, `Inspect`, `Step`, `Destroy`), so MatchHud only adds data;
  - V2 reuses V1's pure functions (`splatHit`, `splatFrame`, `dripCycle`, `dropFall`, `cardMotion`, `readyTime`,
    `respawnNowState`, `headlineFor`) and the same drawing of the border, drips, droplets and hit;
  - new in V2: the roles `Gun`, `Line`, `Health`, `Spawn`; the SPAWN states; the number's second phase; the key cap
    on the button; the weapon line's words; the gun picture; the HP bar.
- **MatchHud** (`MH.deathInfo`, `MH:1485-1520`): adds `KillerId` and `KillerSkin` (from the killer's Store slots), and
  a host callback `KillerHealth(id)` → HP, MaxHP, Alive, Present from the Store.
- **The press:** SPAWN is a real button. UiScreens' UiFx binding gives it hover and press; its `Activated` calls
  `TryRespawnNow`, as today's invisible button does. Space / pad A keep going through `MH.TryRespawnNow`.
- **Studio preview:** the DevBridge "Death" scene's killer (#4) gets slots, a skin and lower HP, so the new parts show
  in Edit-mode previews (MAP I.14).
- **LoadoutSelect after a death:** with today's lists (one row) its tiles end at y 602, above the new card (see the
  figure). Its two-row rule (×0.86, tuned for today's centred card, `EV3:1395-1397`) would cover the avatar; it becomes
  ×0.82 (D14).
- **Specs:** a new InkShot block in `Hud.SplattedScreen.spec` (template parts, SPAWN states and words, the number's two
  phases, the press, the key cap, the weapon line and the gun for each kind of splat, the HP bar from a fake store, the
  entrance roles). Today's Deathscreen tests run on the parked template, the way the Group 310 test already does.
  `Hud.RespawnGrace.spec:265-279` reads `ButtonText` / `AutoText`: V2 reports "SPAWN" and the lime count there.
- **Rollback:** `rollback.lua` swaps the parked template back; the dispatcher then picks V1 again.

## 10. Decisions (★ = recommended; the videos show the ★ picks)

| # | Question | ★ Recommended | Other choice |
|---|---|---|---|
| D1 | What gets rebuilt | **A ★** the card only; today's border and its cut-out drips stay as they are (same art) | B: re-import the whole frame, border included (no visible gain; the drips would need cutting again) |
| D2 | What the corner number counts | **A ★** as today, down to SPAWN (white), then the automatic spawn (lime); today's "Auto respawn in 5" line moves into it | B: one countdown to the automatic spawn (10 → 1), SPAWN lights up halfway · C: as today plus a small "Auto spawn in 5" line under SPAWN |
| D3 | SPAWN before it can be pressed | **A ★** grey, then lime with today's ready punch | B: lime from the start; an early press shakes with the error sound |
| D4 | The gun | **A ★** the killer's own gun with its skin, drawn the way your LoadoutSelect draws it (the render, or a skinned 3D model), big and aiming up-right as drawn | B: always the plain render (skins not shown) · C: new cartoon pictures per gun in your Figma style (new art for every gun and skin) |
| D5 | Specials, grenades, the sea | **A ★** their own picture and name; nothing in the gun spot for the sea or no killer | B: the gun spot shows only guns |
| D6 | HP bar colour | **A ★** as drawn (lime), red + pulse at 25 % or less | B: the HUD's health colours (green → red), as your own bar |
| D7 | HP bar updates | **A ★** live while you watch | B: frozen at the splat |
| D8 | Killer splatted while you watch | **A ★** the bar empties, the picture greys, the roster's X stamps | B: nothing beyond the empty bar |
| D9 | The Super Jump hint | **A ★** gone, as you drew it (M still opens the map) | B: a small "Hold M · Super Jump" line under SPAWN |
| D10 | The key cap | **A ★** on SPAWN's left end once it can be pressed | B: none (Space and A still work) |
| D11 | New slime | **A ★** none; the new parts move cleanly | B: an ink splash in the killer's ink where the gun lands |
| D12 | The weapon line on light inks | **A ★** a thin dark outline (C3) | B: as drawn |
| D13 | Phones and tablets | **A ★** the card in a 16:9 board fitted inside the screen, the border stretched to the edges (as today) | B: a bigger card on phones (×1.15) |
| D14 | LoadoutSelect's two-row list after a death | **A ★** shrink it ×0.82 instead of ×0.86, so it ends above the avatar (a one-line change in the LoadoutSelect) | B: leave it (it only happens with 6+ items in one slot; none today) |

## 11. Build steps (when you say "build it")

- **M0:** re-check every MAP.md line live (scripts change daily).
- **M1:** (optional) the Figma Build copy with C1-C7.
- **M2:** `template_inkshot.lua`: clone today's `SplattedScreen` into `Drafts.SplattedScreen_InkShot`, move the kept
  card parts by (+413, −117) design px, resize and tilt the name, add the native new parts (C2-C7), drop the countdown
  well, "Respawn" and the hint, and set `Layout = "InkShot"`. Preview it in Edit mode.
- **M3:** go live with the roblox-ui-go-live skill, in parallel sessions:
  1. binder: the dispatcher and `SplattedScreenV2` (roles, SPAWN states, the gun, the line, the HP bar, motion
     M2-M9), today's binder kept as V1;
  2. data: `KillerId` and `KillerSkin` in the death info, the `KillerHealth` host callback, the DevBridge killer with
     slots, a skin and lower HP, LoadoutSelect's ×0.82 (D14);
  3. specs: `Hud/SplattedScreen.spec` InkShot tests, the Deathscreen tests moved to the parked template.
- **M4:** specs and the full suite.
- **M5:** `swap.lua` (today's screen parked as `Drafts.SplattedScreen_Deathscreen`); a live playtest with your OK: a
  splat by a bot with a gun, a grenade and a special; a sea splat; SPAWN early, ready and pressed; the automatic spawn;
  the map and Tab while splatted; a phone size; the Goo switch.
- **M6:** `build/CHANGES.md` (checksums, `rollback.lua`), memory update.

## 12. Risks and open questions

- **LoadoutSelect lands on top after every death** (DisplayOrder 53 vs 22, 0.55 s after the splat). With today's
  one-row lists there's no overlap (figure); D14 covers two rows.
- **Phones:** the screen ignores the safe area so the border reaches the edges; the card goes in a board inside the
  safe area, or a bottom-right card could sit under a rounded corner or the home bar.
- **Touch has no Jump while splatted** (MAP D2): SPAWN is the tap target, and it is bigger than today's.
- **"GO" goes away:** at the ready time the number switches to the lime automatic-spawn count (D2 A).
- **Update() re-applies everything** (`MH:2262-2266`): the gun and the HP bar must not restart their entrance. The
  3D model helper already skips a repeat of the same item and skin.
- **A killer who left** keeps a stale entry (`Present = false`): the HP bar hides.
- **The Goo style** (`MotionStyle = "Goo"`, a rollback switch) isn't in the videos; the new parts only fade there.
- **"Ink Blaster" isn't a weapon:** the line uses the game's names (Ink Shotgun, Ink RPG, Ink Grenade, Tidal Slam…).
- **Death camera:** unchanged. It already holds 0.7 s on the spot, swings to the killer and follows them with their
  chest mid-screen, clear of a bottom-right card (MAP G), like your RIVALS screenshot.

## 13. Videos

All 1920×1080, 30 fps, rendered from the mock-up (`tools/render_videos.sh`). Captions name each moment.

| Video | What it shows |
|---|---|
| `ds_death.mp4` | a splat in a real match (cobalt killer, Ink Shotgun): hit, border, droplets, the card landing, the killer's HP dropping when a teammate hits them, SPAWN ready, the press, the wipe, back in |
| `ds_compare.mp4` | today's card and the new one, side by side, the same death: every kept moment lines up |
| `ds_parts.mp4` | the new parts up close at half speed: gun, weapon line, HP bar (hit, low, the killer splatted), SPAWN waiting, ready, hover, press |
| `ds_cases.mp4` | four killers: tangerine with a sniper, lime with a special, purple with a long name and low health, and the sea |

**Artifact:** https://claude.ai/artifact/SRnG3T2wThkcuxyCnuTAv8 (private; the videos, the mock-up and §1-§12). Republish with `python3 preview/build.py` and the same
`preview/index.html` path (videos and posters as files).
