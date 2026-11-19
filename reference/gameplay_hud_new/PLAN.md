# GameplayHUDNew: plan (2026-10-16)

> "Create me a detailed Plan including videos for Settings look within Figma under Splatoon UI and under the page InkShot
> and the frame would be labeled as "GameplayHUDNew". The GameplayHUD Frame will be for what players see during the
> gameplay … 1. Animate, Tween, and add effects to this Equipping Frame (Include slime effects where its needed)
> 1a. … whenever a user equips a gun the bar slot will be bigger than any … the name shown, but along with the name the
> color of the rarity … hidden in the frames for the different rarities. 1b. … Abilities … when they get used there is a
> cooldown starting at 10 seconds everytime. 2. Make sure that all the buttons work."

"Settings look" and "Equipping Frame" are read as **this frame**; both words were carried over from earlier requests (as in
the Settings and Loadout plans).

**Status (2026-10-16 evening): BUILT + LIVE in WIP.** The HUD is the live `StarterGui.UI.GameplayHUDScreen` (`Layout = "GameplayHUDNew"`); the record is `build/lead/CHANGES.md` (rollback `build/lead/code/rollback.lua`), with the parallel sessions' records in `build/*/CHANGES.md`.

**Plan status (before the build):** this is a plan, five preview videos, and an interactive preview. **Nothing is built.** Your Figma frame is
untouched. To export clean transparent art, I made a temporary page (`_tmp_export`) and deleted it right after.

**Published plan (private artifact, page + videos):** https://claude.ai/artifact/5j3bQ4dC7LZ4bxvDdBUcVR

**Where things are** (`reference/gameplay_hud_new/`)
- `PLAN.md` (this file); `code_map/MAP.md` (live code map with file:line).
- `figma/`: the frame export, your screenshot, and the black/white matte sheet.
- `ref_video/`: a copy of your recording, plus frames and contact sheets.
- `preview/`: `src/hud.js` + `kit.js` + `stage.css`, built by `build.py`.
- `videos/hudnew_{intro,weapons,abilities,buttons,match}.mp4`.
- `tools/`: `record.mjs` (port 9365), `pageshot.mjs` (port 9366), `matte_cut.py`, `mp4`, `render_videos.sh`.

---

## 1. What I looked at

### Your frame: `GameplayHUDNew` (node `965:1066`, a 1920×1080 group on InkShot at (-188, 3239))
- **Top**
  - A black bar 1399×27 and a black pill 176×60 holding the clock icon and "1:27".
  - 6 + 6 jelly-splat roster cards ("#rank", avatar well, an 81×7 HP bar, kills "31").
- **Under the roster**
  - Two "Points" splats (redesigned 16 Oct: `Group 492` lime / `Group 493` pink, a jelly splat body, four droplets,
    "Points" 30 + the score 35, tilted ±7°). They replace the earlier tilted cards.
  - The centre "10" (Fredoka 100, stroke 8) inside a glow ring.
- **Call-out:** "Pink" (pink gradient) + "Took Your Flag!" (white, Fredoka 75, soft glow) at y 311.
- **Centre:** the `IncomingShotIndicator` (a pink jelly arc above the crosshair) and a ring crosshair (`Group 482`, just
  outside the group).
- **Bottom-left:** the MAP card (M keycap + "MAP" pill + glass screen) and the HP bar: 400×50, track #2e2e2e, trail
  #b9fd81, fill #9afb4a, "200/200".
- **Bottom centre**
  - `XP Feed`: two lines, "[+75 Coins] Kill" and "[+25 Coins] Headshot", with a skull and a target icon.
  - **Three ability slots** (all three are named `WeaponSlot1`): 110×110 dark, key letters X / G / Z. Each has a
    `Cooldown` overlay anchored to the bottom whose height is the time left (7 / 10 / 4), and a hidden 5-tier `Rarities`
    name.
  - Version line "v12544 (BETA) • United States • 31ms".
- **Bottom-right**
  - `Weapon Bar` with three gun slots: slots 1 and 2 are 100×100, and slot 3 (held) is **110×110**. Each has the lime
    pistol picture and a number badge.
  - The **hidden `Rarities` stack**, five text + blur-bar pairs; Legendary is the visible one:

    | Tier | Text gradient (3 stops) |
    |---|---|
    | Common | #ffffff → #9c9c9c → #e0e0e0 |
    | Uncommon | #70ff91 → #00bc2c → #70ff91 |
    | Rare | #6efff3 → #0095ff → #6efff3 |
    | Epic | #ff00ee → #9900ff → #ff00ee |
    | Legendary | #ffea00 → #ff8000 → #ffea00 |

  - Key hints "Score TAB · Melee F · Drop B · Menu M".
- **Next to the frame:** a "Leading!" badge (`Group 479`, -13°, at the top-left of the HUD). There are also loose copies of
  the Common text and the "Assassin's Talon" name to the right of the frame.

### Your recording (RIVALS, KOTH, 4.6 s, copied to `ref_video/`)
- The held slot is clearly bigger than the other two. On the switch from Drum Shotgun to Assassin's Talon (2.9 → 3.0 s),
  the new slot grows in about 0.1 s and the name above the key row changes at once.
- The ability numbers (3 / 4 / 8 / 40 → 2 / 3 / 7 / 39) are cooldowns that **tick down once per second**. Each slot has
  its label under the number (Iron Skin / UAV / Drone / Nuke).
- "Reload R" disappears from the key row when the held item has no ammo (the melee claw).

### The live game (code map, `code_map/MAP.md`)
**Studio was not connected today.** The map comes from the 10-13 to 10-15 local mirrors, so M0 re-checks it live.

| Area | What's live today |
|---|---|
| HUD | `GameplayHUDScreen` with `Layout = "GameplayNew"`, drawn by `MatchHud.Screens.GameplayNew` |
| Gun slots | 4: 1 Primary (AK / Burst / Shotgun / Sniper), 2 Secondary (Pistol), 3 Utility (Grenade or RPG), 4 = the Special (4 / Q / pad Y) |
| Grenade | quick throw on G (pad B, touch BOMB) |
| Melee / Emote / Map | F / B / M hold |
| Settings | K (reserved) |
| Leaderboard | Tab hold |
| Cursor | Left Alt frees it |
| Rarity | guns have none. Only skins do (`Shared.Config.Rarity`, where Legendary is coral). The Loadout uses price tiers: AK / Pistol / Grenade Common, Burst Uncommon, Shotgun Rare, Sniper Epic, RPG Legendary, Tidal Slam Rare, Ink Tempest Epic |
| Abilities | only one is real: the loadout's Special (Tidal Slam or Ink Tempest). Abilities 2-3 are SOON placeholders ("Rain Cloud", "Splash"). The only ability cooldown is SpecialService's 5 s lock (`SpecialLockedUntil`). The grenade costs 50 ink, with no cooldown |
| X and Z | X is unbound. Z is unbound and a spec pins it unbound. Every pad button is taken |
| Coins | 5 per splat, +3 headshot, +3 assist, +5 Dominating. Shown as "+5p Eliminated …" on CombatTextScreen |
| Version line | exists only in the InkShot Settings panel ("v<PlaceVersion> (BETA) • US • 31ms") |
| CTF | texts are fixed ("FLAG TAKEN!"); each event carries TeamId / FlagTeamId; palettes have ink names (Lime / Magenta …) |
| Countdown, arcs | the last-10-s countdown ring (HudCallouts) and the damage arcs exist |

---

## 2. The look: what a Build copy changes (your frame stays as it is)

The import works from a **"GameplayHUDNew · Build"** copy placed beside your frame, as the Settings and Loadout builds
were.

| # | Change in the Build copy | Why |
|---|---|---|
| C1 | Rename the three `WeaponSlot1` ability groups to **AbilityX / AbilityG / AbilityZ**. Inside each: `Base`, `Icon` (new, empty picture, **oversized**: 126 × 116 at (−8, −34), poking out over the top, your call 2026-10-16), `Clip` (clips the liquid only) holding `Cooldown` (frame anchored to the bottom), `Count`, `Key` and `Name`. **`Key`, `Count` and SOON are drawn in front of the icon, with a dark outline** (your call, 2026-10-16) | The importer and the code need unique names (and **never "Name" as a child name**). The ready state needs an icon (the Figma only shows cooling slots) |
| C2 | The gun slots become **one Slot prototype ×3** (`Base`, `Render` as an empty picture, `Number`) at 100×100. **Render is oversized** (your call, 2026-10-16, like the RIVALS reference): 120 % × 124 % of the slot, tilted −12°, poking 36 % out over the top and 8 % to the left, with the slot's `ClipsDescendants` off. **`Number` sits on a layer above all three slots**, outlined dark, so no oversized gun ever covers it (your call, 2026-10-16) | The code sets 110 on the held one and fills the gun picture; the picture scales with the slot |
| C3 | Keep the 5 `Rarities` stacks as hidden **state layers** (Common…Legendary); the text becomes the gun's name | The importer carries hidden layers as states (as in Equip v2). The blur bar can't be drawn natively, so each tier's bar is exported as a picture |
| C4 | The ability `Rarities` follow the same pattern (12 px names) | Ability names in their rarity |
| C5 | The B hint gets two text states, **Emote / Drop**. The Menu keycap letter becomes **K** | D6, D7 |
| C6 | Move "Leading!" (`Group 479`) into the HUD group, plus a pink twin (or one white base tinted by code) | It sits outside the group today. D17 |
| C7 | The countdown ring + "10" is kept as the **last-10-s countdown** skin | It replaces the live ring's look (HudCallouts) |
| C8 | `IncomingShotIndicator` (your pink jelly arc, `970:3061`) is imported **as drawn** and becomes the damage indicator | It **replaces the game's current white arrow** (DamageArcs' `IncomingShot.Indicator`); your request, 2026-10-16 |
| C9 | The call-out becomes two labels, `Team` (gradient) + `Rest` (white), laid out by text width | "Pink" + "Took Your Flag!" have different fills |
| C10 | `XP Feed` becomes one line prototype (`Icon` + `Text`) cloned per line; icons for Kill, Headshot, Assist, Dominating | Lines come and go |
| C11 | The HP bar's three rects become `Track / Trail / Fill` frames anchored left, plus one `Value` label | The fill and the trail move separately |
| C12 | The MAP card's glass `Screen` is the minimap viewport | The live minimap draws inside it |
| C13 | Roster: 12 cards built from one card (`Splat`, `Well` + avatar, `Rank`, `Hp`, `Kills`, `X`) | Same builder as GameplayNew, 6 per side |
| C14 | Leave out the `Background`, the ring crosshair (`Group 482`) and the "Assassin's Talon" placeholder texts | The live CrosshairRig stays (D19). Names come from the game |
| C15 | The version text is filled by code (D13) | Live place version + ping |
| C16 | The new Points splats (`Group 492` / `493`): body as one picture, the four droplets as their own layers, "Points" and the score as text tilted ±7° (Roblox `Rotation`) | The droplets have to move for the ink splat (M11) |

---

## 3. Ask 1a: the held gun is bigger, and its name wears its rarity

> **Changed 2026-10-16 (your call):** "Remove this effect when a weapon gets selected, it should just be bigger than all
> the other weapons like how I made it in figma." The goo cap, droplets, rarity rim, jelly squash, gun swing, number pop
> and the faded idle guns are gone. The name drip-off / stamp / shine went with them: the name now cross-fades in its
> rarity colour.

- **Size**
  - The held slot is **110**; the other two are **100** (your Figma values, D4).
  - The row keeps its **right edge at x 1894 and 18 px gaps**: `x3 = 1894 − w3`, `x2 = x3 − 18 − w2`,
    `x1 = x2 − 18 − w1`. With slot 3 held this gives exactly your 1548 / 1666 / 1784, so nothing jumps.
  - The size change is a smooth tween with no overshoot (about 0.2 s). The slot stays anchored to the bottom (y 1021).
- **Nothing else changes on a switch.** No goo, no rim, no squash. Every gun stays full colour, as drawn (D5 B).
- **Oversized gun pictures (your call, 2026-10-16, like the RIVALS reference):** each gun is bigger than its slot
  (120 % × 124 %, tilted −12°). It pokes out over the top and only 8 px to the left, so it never covers the next slot's
  number or the gun name. The slot numbers sit on a layer above every slot, outlined, so they always read in front of the
  guns.
- **Name** (right-aligned to x 1537, as in the Figma)
  - Shows the gun name in its tier's three-stop gradient, with the blurred tier bar under it.
  - On a switch, the old name fades out and the new one fades in over 0.15 s.
- **Where the rarity comes from (D1 ★):** the held gun's **price tier**, the same one the Loadout screen colours by
  (`LoadoutModel.tierOf(store:Local().Weapons[ActiveSlot])`):

  | Tier | Guns |
  |---|---|
  | Common | AK, Pistol, Grenade |
  | Uncommon | Burst Rifle |
  | Rare | Shotgun |
  | Epic | Sniper |
  | Legendary | RPG |

  Option B uses the equipped skin's rarity when a skin is on.
- **New loadout (respawn):** the pictures change and slot 1 is held. No pop.
- **Inputs (live):** 1 / 2 / 3, the mouse wheel, pad d-pad ← ↑ → and RB, a touch tap, and a click (Left Alt held).

## 4. Ask 1b: abilities, a 10 s cooldown on every use

**Which ability is on which key (D8 ★)**

| Slot | Key | Ability | What changes |
|---|---|---|---|
| X | X (pad Y, touch SPECIAL) | **your Special**, Tidal Slam or Ink Tempest (Loadout "Ability 1") | Moves off gun slot 4 (4 / Q); the gun row has 3 slots, as drawn |
| G | G (pad B, touch BOMB) | **the Ink Grenade quick throw** (live key, hold to aim) | The slot shows its cooldown. With an RPG utility, G still selects slot 3 and the slot shows the RPG (no cooldown) |
| Z | Z | **Ability 2** ("Rain Cloud") | SOON in the game: the slot is locked ("SOON", dim icon) and a press only shakes. When Ability 2 ships, it unlocks with a pop and follows the same 10 s rule. Z stays unbound until then, so the spec pinning Z unbound still passes |

**The cooldown, 10 s every time** (D9 / D10 ★)
- **Special:** `SpecialConfig` gets a use lock of **10 s** (counted from when the special ends, the server's rule today).
  The 5 s spawn lock stays as it is. The lock already refills the gauge when it ends, so the Special works as a pure
  10 s cooldown. It is enforced in `SpecialService.submitUse` and replicated as `SpecialLockedUntil`.
- **Grenade:** BombService gets a **10 s per-throw cooldown**: a new record attribute `GrenadeLockedUntil` (ServerTime),
  and throws are refused with "Cooldown". The 50 ink cost stays (D10 B drops it). **No new remote** is needed:
  `RequestThrowBomb` and `RequestUseSpecial` already exist.
- **The HUD counts down from those ServerTime attributes**, as GameplayNew's slot-4 lock does today. So the number is
  right after lag or a rejoin, and a refused press is refused by the server too.

**How it looks**

> **Changed 2026-10-16 (your call):** "Remove this effect from the Abilities … Make sure to keep the liquid effect from
> the cooldown." The slime splash, droplets and rings on use (and the ring + droplets on ready) are gone. The liquid
> cooldown stays.

- **On use**
  - The slot gives a small press (0.93 → 1.06 → 1). There is no splash.
  - Dark liquid **floods the slot in 0.18 s** and shows **10**. The liquid stays inside the slot's edges.
- **While cooling (kept as is)**
  - The liquid level is time left ÷ 10 × the slot height, with a **wavy, sloshing surface** (1.3 px idle, +4.5 at the use,
    +2.2 on each second) and three bubbles rising.
  - The number stamps every second (10, 9, … 1). The key letter dims to 45 % and the name to 35 %.
- **Pressed while cooling (or SOON):** the slot shakes ±7 px for 0.32 s and the number flashes red. Nothing fires.
- **Ready:** the last of the liquid drains, the icon comes back with a light shine, and the name brightens.
- **Oversized icons (your call, 2026-10-16):** a ready ability's icon is bigger than its slot (126 × 116) and pokes out
  over the top, like the reference. The key letter stays on top, and only the cooldown liquid is clipped to the slot.
- **Names in their rarity:** Tidal Slam Rare (cyan), Ink Tempest Epic (purple), Ink Grenade Common (white-grey). Rain
  Cloud has no tier yet; the preview uses Uncommon.

## 5. Ask 2: every button works

| Button in the frame | Key | Pad / touch | Does | Today |
|---|---|---|---|---|
| Gun slots 1 / 2 / 3 | 1 / 2 / 3, wheel, click | d-pad ← ↑ →, RB / tap | switch guns (`RequestSwitchSlot`) | live |
| Ability X | X, click | Y / SPECIAL | your Special, 10 s cooldown | key moves from 4 / Q |
| Ability G | G (hold, release), click | B / BOMB | grenade throw, 10 s cooldown | live + cooldown |
| Ability Z | Z, click | none yet / none | Ability 2 when it ships; SOON shake now | placeholder |
| Score | TAB hold; a click toggles | none (cap hides) / BOARD | the live Leaderboard + Quests | live |
| Melee | F, click | R3 / MELEE | the live Quick Melee | live |
| Emote → Drop | B, click | hold d-pad ↓ / EMOTE | the emote wheel; **while you carry the flag it reads "Drop" and drops it** (`RequestObjectiveAction "DropFlag"`, which exists server-side) | live + new caller |
| Menu | K, click | Start | the live InkShot Settings panel | relabel (cap K) |
| MAP card | M hold, click | View / tap | the live Stage map | live |
| (no hint) | R reload, C / LCtrl slide, V inspect, L lobby, Shift squid, RMB zoom | as today | unchanged | live |

- Clicks need **Left Alt** held, because the cursor is locked in play. That is the live rule.
- Hovered buttons lift (cap ×1.12, label ×1.06, warm white).
- Rebinding (Settings → Controls) keeps working: the hint caps follow rebound keys, as KeyHints does today. The Special
  row's default becomes X.

## 6. Motion and effects (all in the videos)

The game's 1/4-speed ink look (InkSplat TimeScale 4) is used for entrances; feedback runs at full speed. **Slime is used
where something lands, is spent or is replaced:**
- the liquid cooldown (no splash on use or ready);
- the Points splats' ink splat (load-in and every score);
- roster splats;
- the call-out blob.

Gun selection has no effect at all: the slot is just bigger. Ability use has no splash; only the liquid moves. Both were
your calls.

It is left off the clock digits, HP numbers, version line and plain key presses, which stay crisp and readable.

| # | Moment | Motion |
|---|---|---|
| M1 | Match start / respawn | Bar + pill stamp; cards splat on from the clock outward (0.07 s stagger, droplets); Points cards slap in from the sides; Leading! splats; MAP card rises; HP pours to 200 (overshoot); ability slots stamp in (0.09 s stagger); gun slots deal in from the right (held one already 110); the name fades in; key hints and version slide in. About 3.3 s |
| M2 | Gun switch | §3: the held slot just grows to 110 and the old one goes back to 100 (smooth, no overshoot); no other effect |
| M3 | Name swap | a 0.15 s cross-fade in the rarity colour |
| M4 | New loadout | the pictures change; slot 1 is held |
| M5–M8 | Ability use / cooling / refused / ready | §4: small press, the liquid floods in, drains with a sloshing surface and bubbles, per-second number; a refused press shakes; the icon comes back when ready (no splash, no rings, no droplets) |
| M9 | Key hints | press: cap sinks 2 px + press curve; Emote ↔ Drop swap punches ×1.25 with droplets; hover lift |
| M10 | Roster | kills punch ×1.12; splatted: grey + X stamps + droop 7°; respawn splats back on; an enemy HP bar shows only within 4 s of a hit (live rule) with a pale trail |
| M11 | Points + Leading! | **the ink splat, on load-in and on every score (your call, 2026-10-16, with the new splat design):** the splat squashes ×1.14 (on load-in it lands with the Splat curve), its four drawn droplets are thrown out from the middle and land on their spots with a little overshoot (0.34 s, 0.035 s apart), and 8 more ink droplets in the team's ink spray out and fade. The number punches ×1.38 with a ±4° wobble. On a lead change the old Leading! badge dries away and the new one splats on at the leader's end of the roster |
| M12 | Clock + countdown | clock yellow under 1:00 (live), red in the last 10 s with a per-second punch; **the ring turns the same red as the clock when the countdown starts** (your call, 2026-10-16; it is green only in your Figma still); the number stamps every second and pulses; at 0 the ring bursts |
| M13 | Call-out | team word stamps in its ink with a translucent slime blob + droplets; rest slides in 70 px; holds 2.6 s; drips away |
| M14 | Incoming-damage indicator | your pink arc (replacing the white arrow): points at the shooter, pops 0.55 → 1.08 → 1, a light jelly wobble, fades (the live 6 s linger rule stays) |
| M15 | Coins feed | lines stamp in at the bottom, older lines spring up 36 px, each drips away after 3 s |
| M16 | HP bar | the fill drops at once, the pale trail waits 0.35 s then follows, the bar shakes; heals pour in; under 30 % the live warning colours, the pulse and red edges |
| M17 | MAP card | M = jelly squash; the minimap lives in the glass screen |
| M20 | Incoming-damage border | enemy ink: the gooey border lands from the edges, breathes, drips ooze and drops fall off them, fades out on leaving; a shot: goo splashes in on that edge with droplets, and drops run down / fall off it |
| M19 | Kill feed | rows slide in from the right (0.32 s), older ones spring down 56 px; your gold and red rows pop ×1.08; rows fade out after 8 s or when pushed past 5 |
| M18 | Crosshair (from your reference video) | per-weapon crosshairs with bloom / kick / charge / re-arm; in squid mode the crosshair and the ink bar snap 20° toward your movement and ease back on pop-out; ink bubbles rise off the bar while it refills; your hits tint it white / yellow / red (§7) |

## 7. The rest of the frame, wired to the game

- **Roster (D11 ★)**
  - 6 cards per team: the top 6 by kills, and **you are always shown** with your real rank (e.g. "#8" in a 10v10).
  - "#n" is your place on your team. #1 sits next to the clock on both sides.
  - On 5v5 maps (most) the outermost card stays empty.
  - Avatars sit in the wells (live headshots).
- **Points cards:** `store.Match.TeamScores`, with your team on the left. **Leading!** sits at the leader's end of the
  roster, hidden on a tie (D17).
- **Countdown:** the live last-10-s ring (HudCallouts) wears your ring + big number, centred between the Points cards,
  only while Live and not in overtime (live rule). The ring is **red, the clock's red (#ff4b4b)**, while it counts down,
  so the clock and the ring match.
- **Call-outs (D20 ★):** the line is built from the CTF event's TeamId / FlagTeamId and the palette's ink name, e.g.
  "Magenta Took Your Flag!" or "Lime Captured The Flag!", with the team word in that ink. Other notices keep the small
  pill (moved to y 420).
- **Incoming-damage indicator (your call, 2026-10-16):** the game's current white arrow is **replaced by your
  `IncomingShotIndicator`**: the pink jelly arc with its black outline, shading and tip gloss, exactly as drawn (D21).
  The live DamageArcs logic stays: it sits on its ring around the crosshair (above it for a shot from the front, as in
  your frame) and turns to point at the shooter. It keeps the live 6 s linger at 80 % and fades when the shooter is
  splatted.
- **Coins feed (D12 ★)**
  - Your XP Feed spot shows the **live amounts**: [+5 Coins] Kill, [+3 Coins] Headshot / Assist, [+5 Coins] Dominating.
  - The old "+5p" side feed (CombatTextScreen.PointsFeed) turns off on this layout with a switch. Damage numbers stay.
- **MAP card + HP bar:** the live minimap in the card's screen; HP x / 200 from the store.
- **Version line (D13 ★):** the Settings panel's text ("v" + PlaceVersion + " (BETA) • US • 31ms"). Roblox gives a
  country code, not a server region.
- **Crosshair, from your reference video (your call, 2026-10-16).** "Change the cursor to look like the video reference":
  the RIVALS clip (`crosshair_redesign/reference_video/reference.mov`, the same clip the live crosshair was measured from
  on 10-12; full-res crops in `ref_xhair/`).
  - **The look (D23 ★):** pure white parts like the video, with only a faint soft edge (the live rig's navy outline
    goes); a tiny dot; the video's sizes (dashes 2.7 × 8 design px, arm centre 25) and chunky "( )" brackets
    (stroke 3.8). The ink drop and bar keep the video's spot and size: drop 30.7 px at (+63.7, +63), bar 42 × 8 at
    (+63.7, +93.3), translucent white track, the drop's unfilled share see-through.
  - **A crosshair per weapon (ask 1):**

    | Gun | Crosshair |
    |---|---|
    | Ink AK, Ink Burst Rifle | the video's 4-dash cross + dot; blooms open as you fire |
    | Ink Pistol | a compact cross; each click kicks hard and snaps back |
    | Ink Shotgun | a ring with 4 ticks that punches out on each blast |
    | Ink Sniper | the video's "( )" brackets; they close in as the charge ring fills, and kick out on the shot |
    | Ink RPG | a blast ring with 4 notches and a dashed splash ring; dimmed while unloaded, the splash ring spins back on when it re-arms |
    | Ink Grenade (held) | the default cross |

    A gun switch keeps the live swing-in (the old one collapses, the new one swings in from −30°).
  - **Squid mode (ask 2):** the whole crosshair **and the ink bar turn 20° toward the way you're going**: right =
    clockwise, left = counter-clockwise. They snap in 0.05 s (the video does it in one frame), snap across when you
    change direction, and ease back upright when you pop out (τ 0.075 s). The centre never moves, so aim stays true.
    This is the live rig's rule (10-12), now shown with the ink bar.
  - **Recharge bubbles (ask 3, new):** while the ink bar refills, ink bubbles rise off its filled part and out of the
    drop. They are 1.6–3.4 px, about 15 a second, rising 10–22 px with a small wobble, and pop in a tiny white ring.
    They turn with the bar in squid mode and stop when it is full. The bar refills when you stop firing (the live
    0.5 s top-up) and while you swim in your ink.
  - **Hit colours (ask 4, your earlier rule):** the whole crosshair and its hit ticks flash white (regular hit), yellow
    (headshot or critical, D22) or red (the splat), then settle back to white:

    | Hit | Colour | How long |
    |---|---|---|
    | Regular hit | **white** flash + white ticks (the rig's own hit pop) | 0.1 s, then back over 0.15 s |
    | Headshot or critical | **yellow** #ffd23f + gold ticks | 0.25 s + 0.2 s |
    | The splat | **red** #ff3b3b + longer red ticks | 0.45 s + 0.25 s |

    It is driven by the attacker-only `CombatFeedback`: `Killed` → red; `Zone == "Head"` or 60+ damage → yellow;
    other hits → white; blocked hits don't flash. A stronger colour is never cut short by a weaker hit.
- **Incoming-damage border (your call, 2026-10-16).** Slime / ink goo around the screen's edges, in the enemy's ink.
  It uses the game's `Screen.EnemyInkBorder` art (your Figma "Ink Border · 1920×1080", `162:4600`: the death screen's
  gooey drip border, white art painted in the enemy team's ink, gloss left white).

  | When | What |
  |---|---|
  | **Standing or swimming in enemy ink** (live since 10-07, `KidEnemyInk` / `SquidEnemyInk`) | the border lands from all the edges (×1.3 → ×1, quartic, 0.64 s; fades in 0.12 s), stays while you're in it, breathes (±0.6 %), and its drips ooze down and back (2.6 s cycle). Leaving, it fades out over 0.6 s as it grows to ×1.05. Hidden while the map is open. |
  | **Getting shot by an enemy (new)** | the same goo splashes in on the edge the shot came from (the damage arc's direction): masked to that side, in 0.06 s at ×1.12 → ×1, held 0.1 s, gone over 0.6 s, stronger for bigger hits (55 % + damage / 90). 8 ink droplets fly in from that edge. |
  | Shot while in enemy ink | the border squeezes in (×0.97 punch) and the hit side splashes on top |
  | **Dropping ink (your call, 2026-10-16)** | in enemy ink, about 3 drops a second stretch off the border's 11 drip tips at their longest and fall, stretching with speed (gravity 2400 px/s², gone after ~1.1 s). On a shot, 3–6 drops (more for bigger hits) leave the splashed goo: they run slowly down the left / right goo then fall, drop from the nearest top drips, or fall off the bottom goo. Teardrops in the enemy's ink with a white gloss dot. |
  | Under 30 % HP | the live red low-health edges keep pulsing underneath |

  The splash reads the same hit the damage arc uses (the attacker's direction from the live DamageArcs model), so it
  needs no new server data (D26).
- **Kill feed (D15 ★, colours your call 2026-10-16):** the game's live kill feed is included, moved under the pink
  roster (top right, pills from (1508, 176)), because the 6 + 6 roster now reaches x 1712.
  - It keeps the live layout: 380 × 48 pills, 8 px apart, up to 5, newest on top, sliding in from the right. Each row is
    killer · white gun sketch · victim, and a long name scales its text down to fit.
  - **Colours (D25 ★):**

    | Row | Pill |
    |---|---|
    | Anyone else's splat, teammates included | the **normal** dark navy pill, white 50 % edge, names in their team inks (live) |
    | **Your** splat | a **gold** pill (#ffe36b → #ffb31a) with dark names and a soft gold glow; it pops in |
    | **You** get splatted | a **red** pill (#ff5d67 → #d41f35) with white names and a soft red glow; it pops in |

    This replaces the live "yellow outline on your own splats".
  - Rows leave after 8 s, or when a 6th pushes them out.
- **Gone with this design:** the player plate (avatar / name / CRITICAL HEALTH!) and the "TDM 5v5 / First to 100!" line
  (D16).

## 8. Collisions and what moves

- **Kill feed:** the 6 + 6 roster spans x 208–1712, so the live kill feed (top right) moves down to y ≈ 175.
- **Points feed:** the "+5p" feed at (1290, 472) turns off on this layout; the coins feed takes over.
- **Notification pill:** moves under the call-out line (y ≈ 420).
- **Quest banner:** QuestCompletedScreen `CoverParts` must name the new top parts (`Top`, `Points`, `Leading`).
- **Touch (D18 ★):** gun slots move bottom centre (like today's TouchSlots), and the ability row sits above them as tap
  buttons. The SPECIAL and BOMB touch buttons stay. Key hints hide on touch (live rule).
- **Gamepad:** the caps show pad glyphs (KeyHints): X → Y, G → B, Melee R3, Emote hold ↓, Menu Start; Score hides (no
  pad button). Z has no pad button until Ability 2 ships, and the Coverage rule forbids a keyboard-only action, so Z stays
  unbound until then.

## 9. Decisions (★ = recommended; the videos show ★)

| # | Question | Options |
|---|---|---|
| D1 | Where the gun's rarity comes from | **★ A** the gun's price tier (Loadout colours) · B the equipped skin's rarity when a skin is on, else A · C add a Rarity field to every gun |
| D2 | Legendary colour | **★ A** your gold (as on the Loadout screen) · B the skins' coral red (Rarity.lua) |
| D3 | Name text | **★ A** the gun name ("Ink Shotgun") · B gun + skin ("Ink AK · Koi") · C the skin name when a skin is on |
| D4 | Held size | **Decided (you, 2026-10-16):** just bigger, 110 vs 100 as in your Figma, no effects |
| D5 | Guns not held | **Decided:** full colour, as drawn |
| D6 | "Drop B" | **★ A** reads Emote; while you carry the flag it reads Drop and B drops it · B always Drop (greyed outside CTF), emote moves to another key · C always Emote |
| D7 | "Menu M" | **★ A** opens Settings, cap reads K (M stays the map) · B Menu on M, the map moves |
| D8 | X / G / Z | **★ A** X Special, G Grenade, Z Ability 2 (SOON until it ships) · B Abilities 1 / 2 / 3 on X / G / Z, the grenade throw moves to T · C as A but Z hidden until Ability 2 |
| D9 | Special cooldown | **★ A** 10 s after each use (from its end), 5 s spawn lock kept · B 10 s after spawns too · C counted from the press |
| D10 | Grenade cooldown | **★ A** 10 s per throw, 50 ink cost kept · B 10 s and no ink cost · C no cooldown (ink only) |
| D11 | Roster | **★ A** top 6 per team by kills, you always shown · B top 12 across both teams |
| D12 | Coins feed | **★ A** your XP Feed with the live amounts, the old "+5p" feed off on this layout · B both · C keep the old feed only |
| D13 | Version line | **★ A** live (place version, country, ping) · B hide |
| D14 | Rows not in the frame (Reload, Slide, Inspect, Lobby…) | **★ A** keys keep working with no hint · B a small second hint row bottom-left |
| D15 | Kill feed | **★ A** keep it, moved under the pink roster · B remove |
| D16 | "TDM 5v5 / First to 100!" | **★ A** drop it · B a small line under the clock |
| D17 | Leading! | **★ A** at the leader's end of the roster, hidden on a tie · B always on your side ("Behind!" when losing) |
| D18 | Touch | **★ A** ability row as tap buttons above the bottom-centre gun row, SPECIAL / BOMB stay · B ability row display-only |
| D19 | Crosshair | **Decided (you, 2026-10-16):** the live CrosshairRig, with your hit colours |
| D20 | Call-out text | **★ A** "<Ink> Took Your Flag!" in that team's ink · B the fixed "FLAG TAKEN!" in the big style |
| D21 | Damage indicator colour | **★ A** your pink arc exactly as drawn, for every shooter · B tinted to the shooter's team ink (a white copy + ImageColor3) |
| D22 | What counts as "critical" (yellow) | **★ A** a headshot, or any hit of 60+ damage (the live "heavy hit") · B headshots only |
| D23 | Crosshair edge | **★ A** the video's look: pure white with a faint soft edge · B keep the live navy outline (reads better on white floors) |
| D26 | Goo when you're shot | **★ A** on the edge the shot came from, sized by the damage · B the whole border flashes on any hit · C no goo on hits (enemy ink only, as today) |
| D25 | Kill feed colours | **★ A** normal dark pill for everyone else, gold pill for your splats, red pill when you're splatted · B keep the live yellow outline only · C your splats in your team's ink |
| D24 | Bubble and bar colour | **★ A** your team's ink (the live bar fill since 10-12) · B white, like the video's bar |

## 10. Build steps (after you approve)

1. **M0 – re-check live.** Re-check every MAP.md line in Studio (it was offline today). Re-pull MatchHud, GameplayNew,
   GameplayScreen, HudCallouts, DamageArcs, SpecialService / Config, BombService, InputConfig, KeyBinds and
   CombatTextScreen with checksums.
2. **M1 – Figma.** Make "GameplayHUDNew · Build" beside your frame with C1–C16 (yours untouched).
3. **M2 – Import** with the figma-roblox-ui-import skill into `Drafts.GameplayHUDNewScreen_Import`: anchor 0.5, scale
   units, 11 screen sizes, tier bars as pictures.
4. **M3 – Server (its own session).**
   - Special use lock 10 s (spawn 5 s).
   - BombService 10 s grenade cooldown + `GrenadeLockedUntil` + refusal.
   - The client caller for `DropFlag` on B while carrying.
   - Specs; no new remote.
5. **M4 – Input (its own session).**
   - Special → X (KeyBinds default; pad Y, touch SPECIAL unchanged); 4 / Q freed.
   - Update `UI.Layout.spec` / HudCues "4".
   - B context Drop; Menu hint K; Z left unbound.
6. **M5 – HUD** with the roblox-ui-go-live skill.
   - Same ScreenGui name `GameplayHUDScreen` (the 21-screen count stays), `Layout = "GameplayHUDNew"`.
   - A new binder `MatchHud.Screens.GameplayHUDNew` drawing §3–§7.
   - GameplayScreen keeps the kill feed (moved), crosshair and minimap host.
   - HudKeycaps caps for the new rows.
   - CrosshairRig: the video look (D23: `CrosshairConfig` outline → a faint soft edge, sniper bracket width 3.8) and
     the recharge bubbles (a small emitter on the gauge while the fill rises; it turns with the rig).
   - A branch in `DevTools.HudV1Template`; QuestCompleted `CoverParts`.
   - A PointsFeed off-switch for this layout.
7. **M6 – Specs.**
   - New `Hud.GameplayHUDNew.spec` (layout, rarity tiers, cooldown from the attributes, refused press, Leading!).
   - GameplayNew.spec reads the parked template.
   - TouchLayout parts; HudCues caps count; KeyBinds rows.
8. **M7 – Swap + live playtests** (a DEV round and a CTF round).
   - Every key and click.
   - Cooldowns refused by the server.
   - All five tier colours through the Equip frame.
   - Flag drop; the touch / pad overrides.
   - Then CHANGES.md + `rollback.lua`.

M1, M3 and M4 touch different files, so they can run as parallel sessions. M5 waits for M2.

**Rollback**
- `rollback.lua` swaps the template back to GameplayNew (parked as `Drafts.GameplayHUDScreen_GameplayNew`).
- Switches:
  - Special use lock back to 5;
  - `GrenadeCooldown = 0`;
  - an InputConfig attribute returns the Special to 4 / Q.

## 11. Risks

- **Balance:** a 10 s Special and a 10 s grenade change how fights feel (D9 / D10). Both are one config value each.
- **Studio was offline** for the map: anything edited after 10-15 is re-checked in M0.
- **Six specs pin today's HUD** (GameplayNew paths, TouchLayout parts, 14 keycaps, Special "4", KeyBinds 18 rows,
  QuestCompleted parts). M6 updates them deliberately.
- **Ability 2 doesn't exist yet:** the Z slot is ready for it but stays SOON.

## 12. The videos (`videos/`, 1920×1080, 30 fps)

| File | Length | Shows |
|---|---|---|
| `hudnew_intro.mp4` | 6 s | the entrance (M1) |
| `hudnew_weapons.mp4` | 15 s | ask 1a: switches across all five tiers, two respawn loadouts, zoomed on the gun row (re-rendered without the selection effects) |
| `hudnew_abilities.mp4` | 19 s | ask 1b: X and G cooling from 10, a refused press, Z SOON then unlocked, the icon back when ready, 10 s again on reuse; zoomed on the ability row (re-rendered without the splash) |
| `hudnew_buttons.mp4` | 19 s | ask 2: every button by click with Alt, plus the flag-carry Drop |
| `hudnew_match.mp4` | 23.5 s | your hits (white / yellow / red crosshair), coins feed, roster, hits taken + your pink damage indicator + low HP, call-out, Points + Leading!, the red last-10-s ring |
| `hudnew_damage.mp4` | 13.5 s | incoming damage: goo splashes on the right / left / bottom / top edges for shots, the enemy-ink border landing, breathing and leaving, a hit while in enemy ink, low HP |
| `hudnew_feed.mp4` | 11.5 s | the kill feed, zoomed: normal rows for teammates and enemies, your splats in gold, your splat in red, stacking and fading |
| `hudnew_crosshair.mp4` | 24.5 s | the crosshair from your reference video, zoomed: one per weapon (AK, Pistol, Shotgun, Sniper, RPG), the squid tilt with the ink bar (right, left, upright), the recharge bubbles, and the white / yellow / red hit colours |

The preview's backgrounds:
- the in-game arena for the match views;
- your Figma baseplate for the zoomed views.

The gun pictures are the game's real models, used in place of the Figma placeholder pistol.
