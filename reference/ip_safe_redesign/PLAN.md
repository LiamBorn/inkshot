# InkShot: making it less like Splatoon (the squid, and everything else)

2026-10-12 · plan only, nothing in the game was changed.

Sources:
- the 2026-10-11 code copy in `reference/quest_toast_live/code/mirror` (1,192 scripts), plus the Titles
  and loading-screen v2 builds;
- a research pass on Nintendo's patents, takedowns and trademarks (Google Patents, USPTO, news and fan
  wikis). Links are in §3.

> **Not legal advice.** This is a game-design plan to lower the risk. Before the Robux bundles and cases
> go live, a paid consult with a US IP lawyer is worth the money. Bring this file; §3 lists exactly what
> they should read.

---

## 1. The short version

1. **Most of the risk is in game rules, and renaming doesn't fix rules.** Nintendo holds a family of US
   patents, active until at least 2034, many until 2042–2044. They cover:
   - **anything that changes how you move, look or act depending on the paint colour under you**:
     swimming fast in your ink, climbing your inked walls, hiding in it, being slowed in enemy ink;
   - **a button that changes your form while you're on your own colour** (the squid button);
   - **one shot that both damages enemies and paints the world**;
   - **splatting an enemy leaves your colour around them**;
   - **after a splat, picking a teammate or a spot on an overhead view of the stage to land on**;
   - the winner decided by painted area (together with the colour rules above).

   InkShot does every one of these today. Nintendo has already sued another game over gameplay patents
   (Palworld), and that developer patched the mechanics out.
2. **The squid's look is a registered design.** Nintendo has a US design trademark for a "fanciful squid
   character" (Reg. 7,583,228), in addition to copyright in the art. The InkShot squid has arrow-head
   fins, a mantle with an eye mask and tentacles, plus a "Tentacle Hair" cosmetic and an ink-tank
   backpack. All of that is Splatoon's silhouette.
3. **Splatoon words.** Players see about 90 lines that use Turf War, Splatted!, Super Jump,
   Double/Triple/Quad Splat, "inkling", Marina, Fresh and similar (`strings_inventory.txt`). Only
   SPLATOON itself is a Nintendo trademark. The rest aren't registered by Nintendo, but together they
   tell anyone reading that this is Splatoon. They're cheap to change.
4. **What actually got the last Roblox Splatoon game removed:** a Nintendo DMCA in 2022 against
   "Splatoon ALPHA" (later renamed Splatgoo) for **ripped models**, plus Splatoon names and a Turf War
   lobby. Other Splatoon-likes with original art are still up. So also check where every traced UI
   image came from (§6.4).

**Recommended direction: "ink is ammo and a weapon, not a road."**
- **Squid → Ink Surge**: a stamina slide plus slide-jumps on any surface.
- **Wall-swim → wall-run and mantle** on any wall.
- **Hiding → a Camo ability.**
- **Super Jump and respawn picking → respawn at base, with launch pads** that fling you back into the
  fight.
- **Map painting → short-lived ink splats** that fade, like bullet decals. No permanently painted map,
  no splat burst on kills.
- **Turf War → removed.**
- **Special gauge → charged by fighting.**

Your live game is already Team Deathmatch + Capture the Flag with Roblox-FPS guns, so most of this
removes old INKWAVE rules rather than rebuilding the game.

---

## 2. How a complaint could reach you

| Channel | What it covers | How it arrives | What fixes it |
|---|---|---|---|
| **Patent** | Game *rules*, even when every name and picture is original | A lawyer's letter (cease and desist) to the group owner, or a lawsuit. Roblox's DMCA form doesn't handle patents. US patents bind the game wherever US players can play it | Change the rule (§3, §5, §6.2) |
| **Copyright** | Art, models, characters, UI traced from screenshots, music, text | A DMCA notice to Roblox: the asset or the whole experience is removed, and the account or group can get a strike. This is how Splatgoo, Pokémon Brick Bronze and the 2018 Mario games went | Redraw / replace, and keep a record of where each asset came from (§6.4) |
| **Trademark** | SPLATOON, SPLATOON RAIDERS, and the squid character design mark | A Roblox IP report, which moderates the experience, badge or pass | Never use the name; replace the squid (§5) |
| **"Clone" look and feel** | The whole combination | Usually added to a copyright complaint. Mario Royale was pulled even after its Nintendo art was removed, because its levels were still too similar | Change enough signature pieces (§6) |

Risk goes up sharply with **money** (Robux bundles, cases) and **search terms** ("Splatoon" in the
title, description, tags or thumbnails).

---

## 3. Patents, precedents, trademarks

### 3.1 Nintendo patents that touch InkShot today

A game only infringes a claim if it has **every** element of that claim, so dropping one element is
enough. Dates are Google Patents' estimates (they ignore maintenance fees and disclaimers). Element
lists are paraphrased.

| Patent (expires) | What claim 1 needs | InkShot today | After this plan |
|---|---|---|---|
| **US 10,500,492** (2034-09) | You paint an area your colour + your character's **look or movement differs while on its own colour**. Dependent claims add: faster on own paint, slower on enemy paint, blending in, an overhead paint map | ✔ swim, wall-swim, hide, enemy-ink slow | ✘ no colour-based rules |
| **US 11,471,767** (2034-09) | Two characters, each with a colour painted + the game **checks the colour under you and controls you by it** | ✔ (enemy ink slow and damage, own-ink swim) | ✘ |
| **US 9,943,758** (2036-03) and **US 11,058,951** (2034-09) | Painting + **winner by comparing painted area** + control by the colour under you | ✔ Turf War (in the code and queues) | ✘ Turf War removed and colour rules gone |
| **US 11,771,986** (2034-09) | One input paints + **a second input changes your look while on your own colour** | ✔ the squid button | ✘ no form change (Option A). Option B would be a question for counsel |
| **US 10,617,953** (2035-06) | Move with one input, paint with another + attack enemies + **the paint shot is the same action as the attack** | ✔ every gun paints where it hits | ✘ shots leave only fading impact splats (§6.2, D9). Ask counsel whether short-lived splats are far enough |
| **US 12,397,230** (2034-09) | **A successful attack paints the area around the enemy** in the attacker's colour | ✔ a splatted victim bursts into the killer's ink (DamageModel victim burst, `RESPAWN.VictimBurstRadius`) | ✘ the death goo burst stays as VFX only, with no paint |
| **US 12,048,879** (2034-09) + pending US 2025/0345707 | Players choose among **paint pattern types** (per weapon) + the other side's colour is also painted | Likely ✔ (each gun paints a different shape) | ✘ with fading splats; otherwise give every weapon one splat shape |
| **US 12,053,698** (≈2043-01) + US 12,370,446 + pending US 2025/0319397 | After an enemy splats you: **an overhead view of the stage**, choose to land **at a spot or at a teammate / beacon**, control resumes | ✔ "Plan your Super Jump for the respawn" on the death screen + StageMapScreen | ✘ respawn at base (§6.2) |
| **Map family** US 10,694,163 (≈2037-11), 11,050,989, 11,310,474, 11,589,025 | A **3D model of the stage filmed by a second camera** with position markers (variants: hidden markers drawn differently, user-turned cameras, a cursor tied to the main camera) | Partly: the diorama map swoops the rendered camera over the real stage with pins | ✘ a flat 2D tactical map |
| **US 12,482,186** (2044-03) | A specific paint **rendering** method: surfaces generated from collision geometry + a second texture updated by colour events | Possibly close (EditableImage canvases on map faces, updated by SplatRecords) | ✘ with fading decals (the pooled-decal path already exists in PaintRenderer) |
| US 11,771,991 / 12,186,666 ("surge" up an inked wall), US 11,738,265 (hidden roll jump), US 12,515,136 (three-team mode) | Charge-and-launch up an inked wall; a direction-reversing jump out of hiding; three teams with a centre spawn | Not built | Don't build them |

**Searched, no US claim found:** faster ink refill in your own paint (the broad colour claims could
still be argued to reach it), a special gauge, a mid-life jump to a teammate with no death and no
overhead view, a flat 2D minimap. None of this is a clearance opinion.

Links:
[492](https://patents.google.com/patent/US10500492B2/en) ·
[758](https://patents.google.com/patent/US9943758B2/en) ·
[953](https://patents.google.com/patent/US10617953B2/en) ·
[951](https://patents.google.com/patent/US11058951B2/en) ·
[767](https://patents.google.com/patent/US11471767B2/en) ·
[986](https://patents.google.com/patent/US11771986B2/en) ·
[879](https://patents.google.com/patent/US12048879B2/en) ·
[230](https://patents.google.com/patent/US12397230B1/en) ·
[2025/0345707](https://patents.google.com/patent/US20250345707A1/en) ·
[698](https://patents.google.com/patent/US12053698B2/en) ·
[446](https://patents.google.com/patent/US12370446B2/en) ·
[991](https://patents.google.com/patent/US11771991B2/en) ·
[666](https://patents.google.com/patent/US12186666B2/en) ·
[265](https://patents.google.com/patent/US11738265B2/en) ·
[136](https://patents.google.com/patent/US12515136B2/en) ·
[186](https://patents.google.com/patent/US12482186B2/en) ·
[map family](https://patents.google.com/patent/US11310474B2/en) ·
[Japanese original JP5980266B2](https://patents.google.com/patent/JP5980266B2/en)

### 3.2 Precedents

- **Splatgoo** (formerly "Splatoon ALPHA", 2.2 M visits): removed by a Nintendo DMCA on 2022-12-08 for
  **ripped models**. It used a ripped Splatoon 2 map, "Splattershot" and a "Turf war" lobby. A remake was
  removed again on 2025-03-21
  ([fan wiki](https://roblox.fandom.com/wiki/Player:Noobot9k/Splatgoo)).
- **Still live on Roblox:** Splashout and OverSplash, which use original art (small: about 55–70 k visits).
- **Pokémon Brick Bronze** (2018, ripped assets, monetized) and the **2018 Pokémon and Mario waves**:
  removed by DMCA. Roblox then filtered those franchise names
  ([wiki](https://roblox.fandom.com/wiki/Roblox_Copyright_and_trademark_infringement)).
- **Palworld:** Nintendo sued in Japan in 2024 over gameplay patents (throwing to summon, gliding).
  Pocketpair patched both, and Nintendo later narrowed the claim to the old versions
  ([Automaton](https://automaton-media.com/en/news/nintendo-and-the-pokemon-company-have-reportedly-narrowed-palworld-lawsuit-to-older-versions-of-the-game-only-likely-thanks-to-preventive-updates-by-pocketpair/)).
  **Lesson: patching the mechanic out is the accepted fix.**
- **Mario Royale** (2019): pulled even after its Nintendo assets were replaced, because the levels were
  still too similar ([Wikipedia](https://en.wikipedia.org/wiki/Mario_Royale)).
- **Sepia GO!** (2016): a Splatoon copy shut down, then relaunched in 2018 with new character designs
  ([SoraNews24](https://soranews24.com/2018/01/08/chinese-knockoff-of-splatoon-to-be-released-with-original-content-no-one-takes-it-seriously/)).
- Shipped "paint" games that stayed clear:
  - **Brawl Stars "Paint Brawl"** (2024): coverage wins, but paint comes from a thrown paint ball, a
    separate tool;
  - **Decksplash** (2017): paint by skateboard tricks, no guns;
  - **Disney Infinity "Squid Wars"** (2015): ink guns, no transformation.

### 3.3 Trademarks (USPTO, checked 2026-10-12)

- **Nintendo's:** SPLATOON (7 live registrations in game classes), SPLATOON RAIDERS, and the **squid
  character design mark 7,583,228**.
- **Not filed by Nintendo:** TURF WAR, SPLATFEST, SALMON RUN, INKLING, OCTOLING, SPLAT ZONES, TOWER
  CONTROL, RAINMAKER, CLAM BLITZ, SPLATTERSHOT, SPLAT BOMB, SUPER JUMP, BOOYAH, STAY FRESH, INKOPOLIS,
  SPLATTED.
- Some of those words belong to unrelated companies (INKLING for software, SUPER JUMP for toys, and
  others).
- So the word changes in §6.1 are about not *reading* as Splatoon, and they cost little.

---

## 4. What InkShot has today (inventory)

Risk: **H** high · **M** medium · **L** low. Type: **P** patent · **C** copyright / character / design
mark · **F** look and feel.

### 4.1 The squid (all of it)

| What | Where | Patent / issue | Risk |
|---|---|---|---|
| Hold Shift to turn into a squid; "most recent press wins" against fire | `Shared/Movement/SquidForm`, InputConfig action `Squid` | '986 | **H** P F |
| Swim on your own ink at 47.2 studs/s (run 24, dry squid 11.6) | `SquidMovement` (SquidSwimming), `PlayerConfig.Movement.Swim` | '492, '767 | **H** P |
| Climb walls painted in your ink | `WallSwim`, `PlayerConfig.WallSwim` | '492, '767 | **H** P |
| Ink refills 42/s while submerged vs 9/s as a kid | `PlayerConfig.Ink.RefillSubmerged` | broad colour claims | **H** P |
| Health regenerates 120/s submerged vs 44/s | `PlayerConfig.Health.RegenRateSubmerged` | broad colour claims | **H** P |
| Swimmers hidden from aim assist; swim "ghost" / mound visuals | `PlayerConfig.Hurtbox`, PoseSheet `SwimGhost` / `SwimMound` | '492 claim 4 (blending in) | **H** P |
| Enemy ink: speed capped at 7.6, jump ×0.72, 40 dmg/s | `PlayerConfig.EnemyInk`, states KidEnemyInk / SquidEnemyInk, HUD warning (GameplayScreen ~2846) | '492 claim 7, '767 | **H** P |
| Swim-jump momentum (dolphin jump), ledge pop | SquidAir handler, `WallSwim.LedgePop` | — | M F |
| Squids pass through grates | `Movement/Grates`, tags `InkwaveGrate` / `InkwaveSquid` | — | M F |
| Squid model: arrow-head fins, mantle with eye mask, six tentacles | `Shared/Characters/SquidRig`, SquidPoser, GestureCurves `ToSquid` | design mark 7,583,228 + copyright | **H** C |
| Bots route faster over their own ink | `Server/Bots/NavInk` (OwnInkScale) | follows the rule | follows |
| Swim wake, dive / form-change goo, speed lines | FXController FormSplash / DiveSplash / SwimWake / WallWake, SpeedLines | follows the rule | follows |
| Text: "SWIM AS A SQUID", "Hold {key} to turn into a squid…", "Toggle squid form", "Swim (squid)", "Squid button", quest "Swim {n} studs as a squid" | Onboarding, SettingsLayout, Pause, Glyphs, QuestCatalog | — | M F |

### 4.2 Paint, modes, respawn, specials

| What | Where | Patent / issue | Risk |
|---|---|---|---|
| Every shot paints the map where it lands, and damages | ProjectileService / PaintService / SplatRecords | '953 | **H** P |
| Each weapon paints its own shape | archetype paint specs | '879 | M P |
| **A splatted victim bursts into the killer's ink** | DamageModel ("victim burst", `RESPAWN.VictimBurstRadius`) via DamageService.Adapter → PaintService | '230 | **H** P |
| Paint drawn into EditableImage canvases on map faces | Client PaintRenderer / SurfaceCanvas | '186 (to check) | M P |
| **Turf War**: most floor painted wins | ModeCatalog, `Server/Modes/TurfWarMode`, QueueConfig (QuickTurfWar, RankedTurfWar, DevTurfWar, DevRanked), TurfGridService | '758, '951 | **H** P |
| Judging reveal of turf % | Widgets/JudgeScreen ("InkJudge"), JudgingMeterScreen, JudgeDrumroll / JudgeReveal | — | M F |
| Special gauge fills from painted turf | `PlayerConfig.Special.ChargeRate`, SpecialGauge | none found | M F |
| **Super Jump**: as a squid, jump mid-match to a teammate or base from the map; arc; landing ring | SuperJumpService, MapController, JumpMarkers, StageMapScreen | map family; Splatoon term | M P F |
| **Respawn planning**: dead → overhead stage view → pick a teammate or base → land there | SplattedScreen "to plan a Super Jump", StageMapScreen "Plan your Super Jump for the respawn", `SuperJump.RespawnPlanWindow` | **'698**, '446 | **H** P |
| Diorama map: the rendered camera swoops over the stage with pins, showing the turf raster | MapController MapCamera, `SuperJump.Map` | map family, '492 claim 23 | M P |
| Tidal Slam (leap, hang, slam blast) / Ink Tempest (canister, drifting rain cloud) | SpecialService | look like Splashdown / Inkstorm | L-M F |
| Awards "Turf King", "Top Splatter", "PurePainter", "TopInker"; profile "TURF INKED", "SPLAT RATIO"; quest "Ink {n}p of turf" | Awards, Accolades, Catalog, ProfileModel, QuestCatalog | — | M F |
| Kill feats Double / Triple / Quad / Multi Splat, Splat Streak, First Splat | KillFeats | — | M F |

### 4.3 Characters, weapons, words

| What | Where | Risk |
|---|---|---|
| Ink-tank backpack on every character (Canister parts, liquid level = ink) | GearRig, CharacterVisualConfig (~373) | M C/F |
| "Tentacle Hair" (a starter cosmetic) and "Squid Hoodie" | ItemCatalog | M-H C |
| Hidden weapon classes Roller / Slosher / Splatling / Charger / Dualies (with dodge roll); old ids Spritzer, Glint Charger, Twinfin Dualies | ItemCatalog (Hidden), archetypes, DataService.Migrations | L today (hidden), M if ever shown |
| "Every inkling for themselves" (FFA) | ModeCatalog | M F |
| Bot name "Marina" (a Splatoon 2 idol), bot difficulty "Fresh" | BotConfig | L-M F |
| Kill verb "splat" everywhere; the "Splatted!" banner | SplattedScreen, ModeCatalog, LoadoutModel, Catalog, QuestCatalog… | M F |
| Loading tips: "Ink the ground: the team with the most turf wins", "Swim through your own ink…", "Inking fills your special gauge" | LoadingScreen v2 | M F |
| Squid icon (the fallback for unknown icons) | UI/Icons `Squid` | M C |
| Ranks Splash → Leviathan, seasons First Wave / Deep Current / Riptide | RankedConfig | ✅ original, keep |

### 4.4 UI, art and housekeeping

| What | Risk |
|---|---|
| Figma file named **"Splatoon UI"**; live ScreenGuis carry `FigmaNode = "Splatoon UI › …"` attributes that every client downloads | M (trivial fix) |
| HUD / screen art traced from images you supplied: Splatted-by banner, respawn timer, ink border, turf meter, team badges, Victory splash, Lime scoreboard (with Drop / Splat / **Squid** header icons), lobby buttons | **Unknown.** **H** if any source was a Splatoon screenshot, official art or fan art. That's exactly what got Splatgoo removed |
| Lime vs magenta team inks | L |
| Fonts (Fredoka One, Titan One, Lilita One, Baloo 2, Rubik): free Google fonts, not Splatoon's font | ✅ keep |
| Audio from APM / the Roblox library | ✅ keep |
| VFX textures (commSplats2 by purpl3_dev / rider286) re-uploaded under LiamBorn without recorded permission | **H** C (from those creators, not Nintendo, but the same DMCA button) |
| Ivory Arsenal gun models: licence not documented | M C |
| INKWAVE (MIT): Credits screen unreachable; says "no INKWAVE code or art is included" (may not be true); "WELCOME TO INKWAVE!" (HowToPlay) and "INKWAVE" (Home) left in old screens | M |
| Credits blurb "turf painting, squid swimming and team battles" | M |

---

## 5. The squid: redesign

### 5.1 What to keep, what to cut

The squid gives players four good things:

1. **Fast travel**.
2. **A refill rhythm**: stop shooting, recover, go again.
3. **Vertical routes**.
4. **Ambush**.

The patents aren't about those four things. They're about **switching them on with the colour under
your feet** and **a form-change button on your own colour**. So: keep the four things, cut every link to
paint colour, and drop the form change.

| Today (tied to paint colour) | After (works anywhere) |
|---|---|
| Swim fast only in own ink | Ink Surge slide on any surface, limited by stamina |
| Climb only own-inked walls | Wall-run + mantle on any wall, short and readable |
| Refill 42/s + heal 120/s only while submerged | One refill rate and one heal rate everywhere (the guns' top-up stays) |
| Hidden only while submerged | Camo ability on a cooldown, anywhere, breaks when you shoot |
| Enemy ink slows and hurts | Paint never slows or hurts; area denial comes from a gadget's own zone (§5.5) |
| Grates only squids pass | "Vents": low gaps you can only pass while sliding |
| Turn into a squid | Stay your Roblox avatar; slide with an ink spray |

### 5.2 Options for the Shift move

| Option | What it is | Distance from the patents / Splatoon | Fun kept | Work |
|---|---|---|---|---|
| **A. Ink Surge (recommended)** | Hold Shift: drop into a fast slide with an ink skid trail. Stamina meter; slide-jump keeps momentum; can't shoot while sliding. Any surface | **Far.** No form change, no colour rule | Travel ✔, refill rhythm ✔, chained jumps ✔ | XL (one movement rework) |
| B. Goo Form | Hold Shift: become a shapeless ink blob (no fins, eyes or tentacles). Same speed on every surface and colour, climbs any wall for 1.5 s, fixed refill, always visible | Medium. No colour rule, but it's still a form-change button ('986 says "while on own colour"; ask counsel). Still *feels* like Splatoon | Everything but hiding | L (keeps most squid code) |
| C. Ink Jets | Hold Shift: short boosts and hover that burn the gun's ink | Far | Travel ✔, vertical ✔, refill ✘ | XL + new map design + new anti-cheat |
| D. Ink Grapple (ability, not Shift) | Fire an ink line at any surface and get pulled | Far | Vertical ✔ | L |
| ✘ Ink rails you paint yourself | Grind on a line you shoot | **Close** ("faster on own colour") | | rejected |
| ✘ Keep the squid, rename it | | None | | rejected |

A, with D as an optional utility ability, is the strongest mix. Option A also fits the Roblox-FPS
direction: RIVALS-style slides, and ability slots 2–3 are empty placeholders today.

### 5.3 The recommended kit: Ink Surge in detail

Starting numbers, to tune in playtests:

| Piece | Rule |
|---|---|
| Input | Same `Squid` action and key (Shift / pad / touch), renamed **Surge**. The hold-vs-toggle setting stays ("Toggle squid form" becomes "Toggle slide") |
| Stamina | Surge meter 0–100. It drains 30/s while sliding and refills 35/s after 0.6 s off. A slide needs ≥ 20 to start. Shown as a thin arc beside the crosshair ink gauge |
| Speed | Run 24. A slide bursts to ~40 and settles to ~32 over 0.8 s; downhill holds speed. (Swim was 47.2; without ink gating it would dominate) |
| Slide-jump | Jumping out of a slide keeps horizontal speed (today's SquidAir rule). It replaces the dolphin jump and "squid-jump out of ink to leap higher" |
| Shooting | No shooting while sliding. Keep SquidForm's "most recent press wins" and the emerge delay as they are, renamed |
| Body | Crouch-height collider (today's 2.2-stud squid collider), so sliders are smaller targets |
| Ink and health | One ink refill rate everywhere (kid rate 9/s plus the guns' top-up when you stop firing; optional +50 % while sliding, which is fine because it isn't colour-based). One health regen (44/s after 1.3 s). Delete RefillSubmerged, RefillSquidExposed, RegenRateSubmerged |
| Enemy paint | No slow, no damage, no jump cut. Delete the EnemyInk block and the KidEnemyInk / SquidEnemyInk states (keep their numeric ids reserved) |
| Walls | Wall-run on any wall for up to 1.0 s, with a jump-off; mantle any ledge up to ~6 studs (reuse LedgePop and the ledge-assist numbers). No charge-and-launch up walls (that's '991 / '666) |
| Visibility | Always visible. Aim assist treats sliders like anyone else |
| Look | Your Roblox avatar in a slide pose, an ink spray and goo flecks off the heels (recolour today's SwimWake / ShotVfx recipes). No squid model, no form-change burst |
| Sound | Re-key SquidIn / SquidOut / SwimLoop / SwimSplash as SlideStart / SlideEnd / SlideLoop |
| Vents | Grates become **vents**: low gaps and crawl tunnels only passable while sliding (reuses the squid collider group that passes grates) |
| Server checks | MovementValidator drops the friendly-ink probes (`Squid.Validation`) and checks the stamina budget and speed caps |
| Bots | Drop NavInk's own-ink discount; bots slide on long straight runs; the "refill" mode becomes "retreat and recover" |
| Rollback | `PlayerConfig.Movement.Style = "Surge"`, with `"Classic"` as the switch back. For a launch build, Classic should be deleted, not just switched off |

**Scripts this touches** (from the code copy):
- **Movement:** SquidForm, SquidMovement, KidMovement, MovementCore, GroundModel (its `enemyInk` path),
  WallSwim, Grates, FormFit, MovementEnvironment, CharacterState labels.
- **Config:** PlayerConfig (Ink, Health, EnemyInk, Squid, WallSwim), AudioConfig keys.
- **Server:** MovementValidationService / MovementValidator.
- **Client:** MovementController (+ SwimWake and the DevBridge `Override {Squid}`), FXController squid
  effects, CameraController (squid camera height), CrosshairRig (squid tilt).
- **Characters:** CharacterVisualController, Puppet, SquidRig, SquidPoser, GestureCurves,
  PuppetAnimator.
- **UI and text:** GameplayScreen (enemy-ink warning), Onboarding, LoadingScreen tips, SettingsLayout,
  Pause, Glyphs, QuestCatalog.
- **Bots:** NavInk and the brain modes.
- **Specs:** the Movement, Characters, Paint and Bots specs.

**Size:** the biggest item here, about the size of the original movement milestone. Build it behind the
`Style` switch with parallel helpers by file (your usual workflow), then one playtest pass.

### 5.4 If you'd rather keep a transformation (Option B, Goo Form)

- **No squid features:** a rounded goo drop with a glossy highlight (your jelly-blob Figma art is the
  right style). It needs a new model in place of SquidRig.
- Speed, climbing and refill are **the same on every surface and every colour**. Climbing is capped by
  stamina.
- No hiding, and nothing that only blobs can pass (vents are fine).
- It's called **Goo Form** / "go goo", with no "squid" anywhere.
- Ask counsel about '986 before shipping it.

### 5.5 What replaces "enemy ink slows you" and "hide in ink"

- **Camo** (utility ability, slot 2): 4 s of near-invisibility anywhere, 20 s cooldown, breaks on
  shooting or damage, with a shimmer outline within 10 studs.
- **Sticky Grenade** (utility; not "Sticky Grenade", which is close to Splatoon's Ink Mine): a timed zone (3 s, radius 8) that slows the other team. The
  slow comes from the **gadget's own zone and timer**, never from the paint grid. Its puddle is just a
  visual.

---

## 6. Everything else: replacements

### 6.1 Words (Phase 0, about 90 lines; see `strings_inventory.txt`)

| Today | Why change | Alternatives (first = recommended) |
|---|---|---|
| Kill verb **splat** / "Splatted!" banner | Splatoon signature | **"Inked" / "You got INKED!"** · "KO'd" · "Popped" · "Eliminated" |
| Double / Triple / Quad / Multi Splat, Splat Streak, First Splat | Same | **Double / Triple / Quad Ink**, "Ink Streak", "First Blood" · the generic "Double Kill" family |
| Turf War / "Quick Turf War" / "TURF WAR" | Mode removed (§6.2) | — |
| Super Jump (about 25 lines) | Splatoon term; the system changes (§6.2) | "Launch Pad" texts |
| "Every inkling for themselves" | Splatoon's species name | **"Every shooter for themselves. Your ink is friendly only to you."** |
| Squid / swim / "SWIM AS A SQUID" | Splatoon core | "Surge" / "slide" (A) or "Goo Form" (B) |
| Kid (internal state names) | Splatoon's "kid form" | Internal only: rename labels to Runner / Slider when convenient |
| Turf King, Top Splatter, PurePainter, TopInker, "TURF INKED", "SPLAT RATIO", quest "Ink {n}p of turf" | Same flavour, and turf is gone | **Top Gun, Sharpshooter, Ink Lord** · "K/D", "Damage Dealt" · quest "Deal {n} damage" |
| Bot "Marina" | Splatoon 2 character | **Mira** (keep Kelp, Coral, Nori, Wasabi…; avoid Callie, Marie, Pearl, Shiver, Frye, Big Man, Judd, Sheldon) |
| Bot difficulty "Fresh" | "Stay Fresh" catchphrase | **Chill / Sharp / Fierce** |
| "Ink tank" (reload text, tips) | Splatoon's tank | "your ink" |
| Tentacle Hair, Squid Hoodie | Inkling look and name | **Wave Hair** (new model, no tentacles) · **Ink Hoodie** |
| Gyre Splatling, Tidebucket Slosher, Swell Roller (hidden) | Splatoon class names | **Ink Minigun, Splash Bucket, Ink Sweeper** before they ever come back |
| Loading tips + onboarding that teach swim / turf / "inking fills your special" | They teach the patented rules | Rewrite around slide, objectives, combat-charged special, coins, quests |
| Credits "turf painting, squid swimming and team battles"; "WELCOME TO INKWAVE!"; Home "INKWAVE" | Splatoon pitch + old brand | "A Roblox ink shooter: team battles, flags and loot." · INKSHOT everywhere |

Keep the Credits line saying InkShot is **not affiliated with Nintendo**, but don't name Splatoon in the
game or on the store page.

### 6.2 Systems

| Today | Replace with (first = recommended) | Why |
|---|---|---|
| **Map painting**: every shot paints the map permanently, in a per-weapon shape, drawn into canvases ('953, '879, '186) | **Fading impact splats**: each hit leaves a team-coloured splat decal that fades in ~6 s, the same shape for every weapon (sized by damage), drawn with PaintRenderer's existing pooled-decal path. No TurfGrid ownership at runtime · *or* keep the permanent cosmetic paint **only if counsel clears '953 / '186** | Impact decals are decades older than these patents. The permanent team-painted map is what the patents protect |
| **Victim burst** into the killer's ink on a splat ('230) | **Death goo burst as VFX only** (it already exists as GooBurst); delete the PaintService call in DamageModel | Removes a whole patent in one line |
| **Respawn planning** on an overhead view ('698) and the mid-match **Super Jump** via the diorama map | **Respawn at base + launch pads**: 2–3 launch pads by each base fling you along fixed arcs toward the mid (your JumpPads code; launchers like Halo's man cannons) · *or* a **Rally Beacon** utility teammates can teleport to **while alive** with one key, with no map and no death screen (close to Splatoon's Squid Beakon sub weapon, so it's only the fallback) · *(keeping the teammate pick: rejected)* | Fixed spawns and launch pads are unclaimed; the death → overhead view → pick a teammate flow is '698 to ~2043 |
| Diorama map with the turf raster (map family, '492 claim 23) | A **flat 2D tactical map / minimap**: players, flags, zones; no turf picture, no swooping 3D camera | Flat 2D maps turned up no claims |
| **Turf War** (in QueueConfig and ModeCatalog; the live rotation is TDM + CTF) | **Remove.** For a fourth team mode: **Coin Rush** (kill-confirmed with your coin drops) · **Hot Zone** (hold a moving zone) · **Ink Points** (3 capture points) | No paint-area scoring at all |
| Judging reveal of turf % | Keep the match-end show for **team scores / flags**; rename "Judge" to "Tally" internally | — |
| Special gauge fills from painting | **Combat charge**: +1 per 2 damage, +15 per kill, +8 per assist, +10 per flag action, slow trickle | Paint no longer matters; RIVALS / Overwatch style |
| Grates (squids only) | **Vents** (slide only) | §5.3 |
| Ink-tank backpack | **Hip canister** or a glowing **cartridge in the gun**; the ink level stays on the crosshair gauge | Removes a Splatoon silhouette piece |
| Tidal Slam / Ink Tempest | Keep the names (original), give them InkShot looks: a **meteor ground-pound** and an **acid cloud**. Their impacts make fading splats, like everything else | Low risk; don't copy Splashdown's or Inkstorm's visuals |
| Squid icon (UI fallback) | The InkShot drop logo or a goo blob | — |

### 6.3 New ink uses that aren't "move on your colour"

So ink keeps mattering beyond decoration:

- **Ink Wall** (utility): shoot a goo barricade that hardens into cover for 6 s, then melts. Splatoon's Splash
  Wall sub weapon is a thin ink curtain that blocks shots, so keep this a solid barricade that also blocks
  movement, like cover walls in other shooters.
- **Goo Pad** (utility): place a bounce pad anyone can use (your jump-pad code).
- **Ink is the gun's ammo** (already true): the tank and top-up economy stays.
- If you ever want a painting mode again, follow Brawl Stars' Paint Brawl, and ask counsel first:
  - paint only from a **separate tool** (a thrown paint ball), not from your attacks;
  - every source paints the same shape;
  - paint never affects movement;
  - no splash around splatted enemies.

### 6.4 Art audit

1. Rename the Figma file **"Splatoon UI" → "InkShot UI"**, and rewrite or strip every `FigmaNode`
   attribute in StarterGui.UI (one script).
2. For every frame traced from an image you supplied (§4.4), write down its source: you / a teammate /
   AI-generated / bought / downloaded. **Any Splatoon screenshot, official art or fan art → redraw it
   from scratch with a different layout.** Ripped and traced art is what got Splatgoo removed.
3. Remove the squid icons from the scoreboard header and any player badges, and use avatar headshots
   (already on the death screen and kill bar).
4. The splat-and-drip style itself is generic. The risk is in copying specific Splatoon screens (the
   top bar with a squid per player, the "Splatted by" card layout, the judge) and Splatoon's font,
   which you don't use.

### 6.5 Third-party assets (not Nintendo, same takedown button)

| Asset | Fix |
|---|---|
| commSplats2 VFX textures (purpl3_dev / rider286) | Get **written permission** (a DM screenshot is enough), or replace them with your own or generated textures |
| Ivory Arsenal gun models | Find and save the licence page or a permission message |
| INKWAVE (MIT) | Make Credits reachable from the lobby; keep the MIT notice; fix the "no INKWAVE code or art" line |

### 6.6 Store page and marketing

- Title, description, tags, icon, thumbnails, badges, passes, dev products, ads, and YouTube / TikTok
  posts: **never** "Splatoon", "Inkling", "Turf War", "squid", "Nintendo", Splatoon screenshots or
  Splatoon characters.
- No "Splatoon on Roblox" or "Splatoon but…". "Ink shooter" is fine.
- Keep this plan and a short log of the design changes. A record of deliberate, independent design
  helps if a letter ever arrives.

---

## 7. Phases

| Phase | What | Size | Needs |
|---|---|---|---|
| **0. Words and metadata** | All §6.1 renames, FigmaNode attributes, Figma file name, Credits fix and link, INKWAVE leftovers, bot name and difficulty, quests, tips, onboarding | S (one session) | D5 |
| **1. Quick patent removals** | Delete the victim paint burst ('230); remove Turf War playlists, mode, turf quest and awards ('758 / '951); remove respawn planning and the mid-match Super Jump; add base launch pads ('698); special gauge on combat events; tally screen without turf | M | D4, D6, D7 |
| **2. Squid → Ink Surge (or Goo Form)** | §5.3 behind `Movement.Style`; vents; bots; server checks; VFX / sound re-key; specs | XL | D1–D3 |
| **3. Paint and map** | Fading impact splats on the pooled-decal path, one splat shape, TurfGrid off at runtime ('953 / '879 / '186); flat 2D tactical map (map family); ink-tank swap; cosmetics; Camo / Sticky Grenade / Ink Wall | L | D8, D9 |
| **4. Art and third-party audit** | §6.4, §6.5 | M (mostly your input) | your list of image sources |
| **5. Store page + lawyer check** | §6.6; the consult before bundles and cases go live | S | — |

Phases 0 and 1 are cheap and remove the most obvious flags plus three patents. Phases 2 and 3 are the
big ones: build each behind a switch, then delete the old path before launch.

---

## 8. Decisions for you

| # | Question | Options (first = recommended) |
|---|---|---|
| D1 | What replaces the squid on Shift? | **A Ink Surge slide** · B Goo Form · C Ink Jets |
| D2 | Vertical movement | **Wall-run + mantle on any wall** · Ink Grapple ability · launch / jump pads only |
| D3 | Ambush / hiding | **Camo ability** · none |
| D4 | Turf War | **Remove** · keep (high patent risk, §3.1) |
| D5 | Kill verb | **"Inked"** · "KO" · keep "splat" (a generic word, but on-brand for Splatoon) |
| D6 | Super Jump / respawn picking | **a. Base respawn + launch pads** · b. Rally Beacon while alive, no map (close to Splatoon's Squid Beakon) · *(keep the teammate pick: high risk, '698)* |
| D7 | Special charge | **Combat charge** · time-based |
| D8 | Extra ink gadgets | **Ink Wall + Goo Pad** · none for now |
| D9 | Map paint | **Fading impact splats, one shape** · keep the permanent cosmetic paint only after counsel clears '953 / '186 |

## 9. What stays as it is

The InkShot name, ink-themed guns, colourful ink impacts and goo VFX, team ink colours, coin drops,
fonts, TDM / CTF / FFA / Gun Game / Duels, ranks (Splash → Leviathan), seasons, quests, crates, titles,
the lobby plate, the HUD layout (minus squid icons), and the RIVALS-style crosshair and loading screen.

---

## 10. Redesign videos (added 2026-10-13)

Eight side-by-side mock-up clips: today on the left, the replacement on the right. They're simple 3D made for
this plan, not game footage, so the feel and numbers are approximate. They're also in the Claude Doc.

| # | Clip | Decision | File |
|---|---|---|---|
| 1 | Squid → Ink Surge slide | D1 | `media/redesign_squid.mp4` |
| 2 | Option A Ink Surge vs Option B Goo Form | D1 | `media/redesign_options.mp4` |
| 3 | Wall-swim → wall-run + mantle | D2 | `media/redesign_wall.mp4` |
| 4 | Super Jump → base respawn + launch pads | D6 | `media/redesign_respawn.mp4` |
| 5 | Permanent map paint → fading impact splats | D9 | `media/redesign_paint.mp4` |
| 6 | Hiding + enemy-ink slow → Camo + Sticky Grenade | D3 | `media/redesign_hide.mp4` |
| 7 | Splatoon words → InkShot words | D5, D7 | `media/redesign_words.mp4` |
| 8 | New ink uses: Ink Wall + Goo Pad | D8 | `media/redesign_gadgets.mp4` |

The doc gets 960-px animated WebP loops (`media/web/`); stills are in `media/stills/`.

Re-render:
- Serve `preview/` on 127.0.0.1:8873 (`python3 -m http.server 8873 --bind 127.0.0.1`).
- Run `tools/render_all.sh [scene…]`. It uses headless Chrome with SwiftShader WebGL, then `tools/mp4`.
- Make the WebP loops with `python3 tools/webp.py media/frames/<scene> media/web/redesign_<scene>.webp`.

The scenes are in `preview/src/scenes.js`; each is a pure function of time.
