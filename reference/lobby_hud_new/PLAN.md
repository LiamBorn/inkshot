# LobbyHUDNew: plan for the new lobby HUD (motion, goo effects, working buttons)

2026-10-19. **Status:** BUILT + LIVE in WIP (2026-10-19), every decision on its ★: see `build/CHANGES.md` (swap, specs, full suite, live playtest, rollback). Built by three parallel sessions under `build/CONTRACT.md`.

- **Design:** Figma *Splatoon UI* › **InkShot** › group **LobbyHUDNew** `1049:606` (1920 × 1080).
- **Replaces:** the live lobby HUD, `StarterGui.UI.LobbyScreen` (Figma *LobyHUD* 708:146, live since 2026-10-12).
- **Files:** everything is in `reference/lobby_hud_new/`:
  - `code_map/MAP.md`: the live code, read-only, with line numbers and checksums;
  - `figma/`: exports of the frame;
  - `preview/`: the motion engine;
  - `videos/`;
  - `tools/`.

## 0. In one look

| | |
|---|---|
| **Works now** | SPAWN (also F / pad X), **Loadout**, **Inventory**, **Shop**, **Gamemodes**, **Pass** |
| **Not built yet ("Soon!")** | coins **+**, gems **+**, party **+** (your own party slot shows your headshot) |
| **Gap you should know about** | Today **Gamemodes** only opens the map vote while one is running; otherwise it says "coming soon". **Pass** always says "coming soon". To make them work, each needs a screen to open (D1, D2). |
| **Motion** | Uses today's lobby choreography, re-fitted to the new frame. Adds 4 gooey extras: a goo puddle that stretches between buttons, ink splashes on every press, "Soon!" ink bubbles, and a focus step-back while the Equip frame is open. |
| **Build** | Keep the ScreenGui name and today's part names, so today's binder (`LobbyScreen.Hud`) binds the new template. New behaviour sits behind the attribute `Version = "LobbyHUDNew"`. The old template is parked in Drafts, and rollback is a swap. |

## 1. The frame, part by part (design px)

| Part | Figma layers | Where / size | Text |
|---|---|---|---|
| **SPAWN** | Group 440 › Group 368: Bubble 1-6, Body ×2, Shade, Swirls, Shine, "SPAWN" | 806-1114 × 756-901 (body 819-1089 × 762-886). Bubble 5 and 6 are the two drips. | Fredoka Bold 50, 4 px stroke #0A0712, shadow 0 2 |
| **Party row** | Group 471 (your avatar), Group 470 (+ invite) | 923, 675 and 1003, 675; 75 × 75 dark slots (#262626 → #0B0B0B, #666 stroke, r 5) | none |
| **Bottom menu** | Bottom Menu 1050:723: Bar, Halftone, Grain, Bar Edge + 5 FavoriteBtn | 526-1394 × 906-1066. Buttons are 156 × 160, 178 px apart: Loadout 526, Inventory 704, Shop 882, Gamemodes 1060, Pass 1238. | Titles Fredoka Bold 35, 3 px stroke, hard shadow 0 1 |
| **Each button** | Group 367: Bubble 1-4, Body ×2, Shade, Swirls (+ Title); Check (red badge); the icon picture | jelly about 116 × 118; badge 37 px at the top right | Badge count Fredoka Bold 20 |
| **Coins row** | Icon, Counter, AddBtn (yellow) | icon 28, 878 (66 px); number at 98, 893; + at 237, 883 (46 px) | Fredoka Bold 30, 3.3 px stroke, shadow 0 2 |
| **Gems row** | Icon, Counter, AddBtn (blue) | icon 28, 967; number at 98, 973; + at 237, 967 | same |
| **Version line** | "v12544 (BETA) • United States • 31ms" | centred, 1043-1067 | Fredoka Bold 20, black 38 % |
| Background | the Roblox baseplate picture | preview only, not imported | |

**What the live HUD has that the frame does not:**
- the Players list (top right);
- the settings gear with "K";
- the "F" keycap sticker on SPAWN;
- the bottom Scrim.

Two more things are not in the template at all:
- the bundle chest with "NEW!" is added at runtime by LobbyController;
- the Admin badge anchors itself to the gear.

The frame's part-by-part check: the exported layers, re-assembled, match Figma's own render to 0.7/255 on average. The script is `figma/rows.txt`, and the parts are in `preview/art/parts/`.

## 2. What every button does

| Button | Today (live) | In this plan |
|---|---|---|
| **SPAWN** · F · pad X | The 1st press opens the **Equip frame** (LoadoutSelect). The next press, or 0.6 s after the last pick, deploys with today's lime splat wipe. Between rounds the press is **queued** ("SPAWNING..."). | Same flow. While the Equip frame is open, the HUD steps back (D7). |
| **Loadout** | WeaponsScreen (InkShot Loadout) + the menu-open wipe. Badge: new items since you last opened it, or "!" when something is affordable or new. | Same. The title reads **"Loadout"** (D5). |
| **Inventory** | InventoryScreen + wipe. Badge: unopened crates + new consumables. | Same. |
| **Shop** | WeaponShopScreen + wipe. Badge: new bundles on sale that you don't own. | Same. |
| **Gamemodes** | The map vote, but **only while a vote runs** (badge = seconds left). Otherwise "Game modes - coming soon". | **D1 ★:** opens your **InkShot Gamemodes** screen (962:26). The vote still opens during a vote. |
| **Pass** | "Pass - coming soon". No Pass system exists. | **D2 ★:** opens **this week's quests** until a Season Pass is designed. |
| Coins **+** / Gems **+** | Shakes + the notice line "… - coming soon" | Stand-by: shakes + a **"Soon!"** ink bubble at the button (D6) |
| Party: your slot | none | Your real headshot (rbxthumb AvatarHeadShot). No action. |
| Party **+** | none | Stand-by: "Soon!". The server's PartyService exists but no client uses it yet. The invite design for later is *InkShot Invite Players* 890:425 / 929:255. |
| Settings gear (kept, D3) | SettingsScreen; K / pad Start | Same, moved to the top-right corner |
| Gamepad | A row of 5; Up → SPAWN. From SPAWN: Down → Shop (Gamemodes during a vote), Up → gear, Left → coins +. Default selection is SPAWN. | Same links. The select look = the hover look. |

## 3. Your earlier picks: kept, reversed, added

**Kept** (from memory, with dates):
- **10-12, calm screen:** only SPAWN idles: a 1.6 % breath every 2.2 s and a shine every 2 s (0.8 s pass). One badge nudge every 6 s.
- **10-12, hover = the gamepad-select look:** lift 8, ×1.1, yellow title #FFE240, jelly wobble, bubbles drift out, icon −7° ×1.04, one hover shine (0.55 s).
- **10-12, SPAWN is always pressable:** between rounds the press is queued as SPAWNING...
- **10-12 follow-up, SPAWN drips** while hovered or selected: ×1.6 from the top, the drop falls behind the bar, 1.4 s cycle, the two drops half a cycle apart.
- **10-12, badges show real counts only.** The frame's five "2"s are placeholders.
- **10-09, the 1/4-speed ink look** (InkSplat `TimeScale 4`) for splats; feedback (press, hover) runs at full speed.
- **10-13, the menu-open splat wipe** is unchanged. Back plays no wipe.
- **10-10, SPAWN plays the respawn SplatWipe:** unchanged.
- **10-12, Reduce Motion is ignored game-wide.**
- **10-18:** only the lobby's own SPAWN / F deploys (EquipScreen `OwnSpawn = false`).
- **10-18, free mouse in the lobby:** drags on the open 3D area turn the camera. So the new template must not have a full-screen `Active` frame.

**Reversed,** because your new frame drops or changes them. Each one is behind a switch:

| # | What | Was | Switch |
|---|---|---|---|
| R1 | Players list removed | 10-12 lobby HUD | none needed: no part means Hud skips it; rollback = the old template |
| R2 | No "F" keycap sticker on SPAWN | 10-12 readability pick R1 | `SpawnKeycap = true` brings it back (D10) |
| R3 | Title "Loadout" instead of today's runtime "Weapons" | 10-13 weapons screen | `LoadoutTitle` |
| R4 | Version line in white 55 %, not the frame's black 38 % | your frame | `VersionStyle = "Frame"` (D9) |

**Added** (not in the frame):

| # | What | Why |
|---|---|---|
| A1 | The settings gear + "K", moved to the top-right corner | Touch players have no other way into Settings in the lobby. The Admin badge and the bundle chest anchor to it. (D3) |
| A2 | The bottom Scrim (today's: #0A0712 up to 32 %) | Keeps titles and the version line readable over the bright floor ring |
| A3 | The **goo trail** under the bar | Your gooey request (D8) |
| A4 | The notice line moves from y 712 to y 628 | y 712 is now the party row |

## 4. Motion and effects

Times are seconds. "×4 time" means the InkSplat curve at the game's TimeScale 4. The videos show every item below.

**M1 Full opening.** It plays on first arrival and after a match, about 2.4 s, in the same order as today's `Motion.Opening`:

| t | Part | Motion |
|---|---|---|
| 0.00 | Bar | rises 170 px, outBack 0.5 s (fades in over 0.12 s) |
| 0.12 / 0.22 / 0.32 | Shop / Inventory + Gamemodes / Loadout + Pass | InkSplat **Splat land** (×0.2 → 1.12 → 1, ±24°, ×4 time), plus an ink ring and 6 drops in the button's own ink |
| each jelly + 0.62 | its badge | Dot land (0 → 1.15 → 1) |
| 0.46 | SPAWN | Splat land + a lime ring (150 px) + 8 drops |
| 0.56 / 0.66 | coins / gems rows | slide 60 px from the left; the numbers count up over 0.6 s |
| 0.80 | gear + K | Dot land |
| 0.86 | SPAWN title | stamp ×1.35 → 0.95 → 1 |
| 1.00 / 1.08 | your slot / + slot | Dot land |
| 1.40 | version line | fades in over 0.5 s |
| 2.40 | SPAWN shine | first sweep, then one every 2 s |

**M2 Quick pop.** Back from a menu: 0.26 s, outBack from ×0.15. Delays: bar 0, SPAWN 0.04, coins 0.07, party 0.09, gear and version 0.1.

**M3 At rest** (the calm screen): only SPAWN moves.
- **Breath:** ±1.6 % every 2.2 s.
- **Shine:** UiFx.Shine through the Body mask: Period 2, Sweep 0.8, linear.
- **Bubbles:** bob ±1.4 px.
- **Elsewhere:** today's single badge nudge every 6 s and the + shine every 8 s stay.

**M4 Hover / gamepad select.**
- **Button:** eases in over 0.18 s and out over 0.15 s. It lifts 8 px, grows ×1.1, the jelly wobbles (a spring), the bubbles drift out, the icon tilts −7° and grows ×1.04, the title turns #FFE240, and one shine crosses the jelly.
- **SPAWN:** grows ×1.06, lifts 4 px, wobbles, and the drips run (M6).

**M5 Goo trail (new).**
- **What:** a glossy puddle of the hovered button's ink lies on the bar under it. Moving to another button stretches it like taffy, and it snaps across and changes ink.
- **How:** two springs, lead k 520 / c 34 and tail k 150 / c 20. The puddle is 66 px tall and thins by up to 26 px while stretched; blur 4, 90 %.
- **Off** when nothing is hovered. Switch `GooTrail`.

**M6 SPAWN drips.**
- Each drop stretches ×1.6 from its top (0.62 s), lets go, and the droplet falls behind the bar at 1100 px/s².
- The drop snaps to ×0.78 and wobbles back.
- The cycle is 1.4 s, with Bubble 5 half a cycle after Bubble 6. The current cycle finishes after the hover ends.

**M7 Press (the five buttons).**
- **The press:** 0.93 → 1.06 → 1 in 0.26 s, plus an ink ring (70 px) and 9 drops with gravity, in the button's own ink.
- **Then:** today's menu-open wipe in lobby lime (178, 240, 44), with a 0.35 s covered beat. The lobby fades under the menu.

**M8 SPAWN press.**
- **Squash:** 1.1 × 0.86 in 0.07 s, then a damped wobble.
- **Splash:** a lime ring (160 px) and 10 drops.
- **Title:** stamps to SPAWNING..., the dots cycling 3 times a second. The shine stops.
- **Queued** (between rounds): the breath grows to ±3 % every 0.7 s and the shine runs every 0.9 s, until the round says Ready. Then it deploys like a normal press.

**M9 Exit** (deploy only), in this order:
1. The buttons drop from the edges first (0 / 0.05 / 0.1 s, 190 px, 0.42 s).
2. The bar follows.
3. Coins slide out to the left; the party, gear and version dry away.
4. SPAWN dries last (0.32 s).

Today's SplatWipe covers the screen.

**M10 Badges.**
- The first count lands like a drop.
- A change gives one punch to ×1.32 and stamps the new number.
- Over 9 it shows "9+".
- "!" is the Loadout alert.
- At 0 the badge dries away.
- A rising count throws 3 red drops (live).

**M11 Coins / gems.**
- **Counter:** rolls up over 0.6 s.
- **Coin:** flips twice (0.7 s), with a gold ring and 7 drops. "+N" floats up and fades over 1.3 s, and the number punches ×1.1.
- **Gem:** punches ×1.22 and twinkles.
- **The +:** sits right after the number (a row layout), so it slides along as the number grows.

**M12 Stand-by buttons** (coins +, gems +, party +):
- A press shakes the button ±10° over 0.45 s.
- A dark "Soon!" bubble lands above it and dries after 1.35 s.

**M13 Focus step-back** while the Equip frame is open over the lobby:
- **Bar:** sinks 200 px and fades (0.3 s).
- **Coins:** slide 70 px left and fade.
- **Party and version:** fade and shrink 25 %.
- **Scrim:** halves.
- **SPAWN:** stays, and pulses ×1.035 every 0.9 s because it is the confirm button.
- **When the frame closes without a deploy:** everything comes back in 0.25 s.

Without this step-back:
- the Equip list (y 477-748) covers the party row;
- its hint line (y 902-942) sits on the badges;
- its Back button covers the gems row.

**M14 Version line.**
- It reuses `LoadoutModel.version(game.PlaceVersion, country, ping)`, the same line the Loadout screen shows.
- The country is the player's (LocalizationService), not the server's.
- The ping comes from `GetNetworkPing` every 1 s.

**M15 Reduced motion:** ignored game-wide today. If `HonorReducedMotion` is ever switched on:
- Hud's reduced paths apply: no opening, hover growth or drips, and counts are set at once;
- the goo trail is off;
- "Soon!" appears without its land.

## 5. Phone, tablet, console

**Layout:** the template's anchors follow the frame:
- SPAWN, party, bar and version: bottom centre;
- coins: bottom left;
- gear: top right, under the Roblox top bar;
- safe insets: `DeviceSafeInsets`.

**Phone (844 × 390):**
- At ×1, the jelly buttons are 42 pt (Apple's minimum is 44) and the + buttons 17 pt.
- **D11 ★** ×1.2 under 500 px tall: 50 pt and 20 pt.
- See `videos/phone_asdesigned.jpg` vs `phone_bigger.jpg`.

**Touch:** no keycaps. The gear is the only way into Settings.

**Gamepad:** today's links (§2), with the hover look as the select look.

## 6. Videos (`videos/`, 1920 × 1080, 30 fps, captions)

| Video | Shows |
|---|---|
| `lobbynew_intro.mp4` (9.5 s) | M1 full opening, then M3 rest |
| `lobbynew_hover.mp4` (12.5 s) | M4 hover across all five, M5 goo trail, SPAWN hover with M6 drips |
| `lobbynew_menus.mp4` (12.5 s) | M7 press → today's wipe → Shop (stand-in card) → Back → M2 quick pop → Inventory |
| `lobbynew_newscreens.mp4` (13 s) | D1 Gamemodes → your Gamemodes design; D2 Pass → this week's quests (stand-in) |
| `lobbynew_spawn.mp4` (14.5 s) | SPAWN → Equip frame + M13 focus → picks → SPAWN → M8 → M9 → deploy wipe; then the queued press between rounds |
| `lobbynew_badges.mp4` (11 s) | M10 badges (land, bump, "!", dry, "9+"), M11 coins +250 |
| `lobbynew_standby.mp4` (8.5 s) | M12: coins +, gems +, party + → "Soon!" |
| `phone_asdesigned.jpg`, `phone_bigger.jpg` | D11 |

**Background:** the real lobby capture from 2026-10-12 (`reference/lobby_hud_live/live_lobby.jpg`), with the old HUD painted out by `tools/clean_bg.py`. The walker still held a gun then; since 10-18 it is unarmed. A fresh capture can replace it once Studio is free.

**Stand-ins:** the Shop / Inventory cards, the Equip frame and the Pass quests are stand-ins, labelled in the video. The Gamemodes screen is your own Figma design.

## 7. Decisions (★ = recommended, and shown in the videos)

| # | Question | ★ Recommendation | Other option |
|---|---|---|---|
| **D1** | What Gamemodes opens | Your **InkShot Gamemodes** screen (962:26) as a new live screen. The modes the rotation plays today (TDM, CTF) show the current round and Join (= SPAWN). The rest say Soon, because they need the playlist queue, which rotation servers switch off; QueueConfig already defines QuickPlay / Duels / Ranked. During a map vote the button still opens the vote. The design has no CTF card yet. | Keep today's behaviour (the vote only) |
| **D2** | What Pass opens | **This week's quests** (the live Quests panel, shown in the lobby) until a Season Pass is designed. The real pass becomes its own plan: design + PassService + rewards. | Keep it as "Soon!" |
| **D3** | The settings gear | Keep it, at the top-right corner | Drop it (K / pad Start only; touch loses Settings) |
| **D4** | The Players list | Drop it, as the frame does. `Wins` keeps syncing. | Keep it under the gear |
| **D5** | Loadout's title | "Loadout" (your frame) | "Weapons" (today) |
| **D6** | How not-built buttons answer | Shake + a "Soon!" bubble at the button | Today's notice line |
| **D7** | When the Equip frame opens over the lobby | The focus step-back (M13) | Leave the HUD as it is (it overlaps) |
| **D8** | The goo trail | On | Off |
| **D9** | Version line colour | White 55 % | The frame's black 38 % (hard to see on the dark floor) |
| **D10** | The SPAWN keycap | None, as the frame (F / X still work) | Today's F sticker |
| **D11** | Phone size | ×1.2 under 500 px tall | As designed |
| **D12** | Badges | Real counts only. Pass has no badge until it has something new. | Always show the frame's numbers |
| **D13** | Gems row | Show it (it reads 0: there are no gems in the game yet) | Hide it until gems exist |

## 8. Build plan (when you say go)

**B0. Pull and announce.**
- Re-pull every script in MAP.md §10 and check its checksum.
- Tell any peer session which files you'll edit. The Trythis HUD build was live in this Studio on 10-19.

**B1. Import** the frame with the `figma-roblox-ui-import` skill.
- Source: LobbyHUDNew without its Background.
- Target: `Drafts.LobbyScreen_LobbyHUDNewImport`.
- Jelly layers stay split, texts stay editable, anchors are 0.5, and the checks run at 11 screen sizes.

**B2. Build the template** with `template_v2.lua` into `Drafts.LobbyScreen_LobbyHUDNew`, using today's part names so the live binder recognises it:
- `Screen.SpawnBtn` › `Blob{Bubble1-6, Body[ShineMask], Rim, Swirls, Shine}`, `Title`, and a hidden `Keycap` (D10);
- `Screen.Hotbar` › `Plate` (Bar + Halftone + Grain + Edge), and `Categories` › `LoadoutBtn … PassBtn`, each with `Blob{Bubble1-4, Body[ShineMask], Rim, Swirls}`, `Icon`, `Title`, `Badge{Dot, Count}`;
- `Screen.Currency` › `Coins` / `Gems`, each a row of Icon, Counter and AddBtn with a UIListLayout;
- new parts: `Screen.Party` › `Me`, `Invite`, and `Screen.Version`;
- kept parts: `Screen.Scrim`, and `Screen.LobbySettingsBtn` at the corner;
- gui attributes: `Version="LobbyHUDNew"`, `Figma="1049:606"`, `GooTrail`, `VersionStyle`, `SpawnKeycap`, `LoadoutTitle`, `PhoneScale`.

**B3. Hud** (same file, gated on `Version == "LobbyHUDNew"`). It adds:
- the goo trail;
- the Soon bubbles;
- the party headshot;
- the version line with a 1 s ping refresh;
- the row reflow;
- the focus step-back, hooked to the EquipController opening and closing;
- the notice at y 628;
- Party and Version in the opening;
- drips and shine sized to the new SPAWN;
- the "Loadout" title.

**B4. LobbyController.** It is at 194 / 200 top-level locals, so new state goes in a table. It gets:
- the Gamemodes (D1) and Pass (D2) actions;
- the stand-by actions;
- the focus hook.

**B5. Gamemodes screen** (D1):
- import 962:26 as `StarterGui.UI.GamemodesScreen`;
- write a binder that reads the rotation state (mode, map, time left);
- add Join and the Soon cards;
- add a ScreenPolicy entry (Menu layer, OpenWipe);
- add Keys entries. That makes **22** registered screens, so update UiScreens.spec and Contracts.spec.

**B6. Pass → Quests** (D2): let QuestController show its Quests panel in the lobby when asked. Today the Tab board only shows in rounds.

**B7. Specs.**
- Extend `LobbyHud.spec` with a V2 branch: Party, Version, no Players, hidden keycap.
- `UiScreens.spec` and `LobbyLayout.spec` must still pass, the layout at 7 sizes including the phone.
- `LateScreens.spec` reads `Prompt == "Press F"` from the hidden keycap.
- Add a new `Lobby/LobbyHudNew.spec` for the goo trail, Soon, focus, version line, quick pop and reflow.
- `OpenWipe.spec` gets the Gamemodes screen.

**B8. Swap.**
- Park the live screen as `Drafts.LobbyScreen_LobyHUD`.
- The new template becomes `StarterGui.UI.LobbyScreen`.
- Write a **new** `rollback.lua` / `swap.lua`. Don't reuse the 10-12 rollback: it assumes `Drafts.LobbyHUDScreen` is absent.

**B9. Playtest** with Studio in front, after any peer playtest. Check:
- the opening;
- every button;
- the Gamemodes and Pass screens;
- each Soon;
- SPAWN → focus → deploy;
- back from a match;
- the quick pop after a menu;
- touch, gamepad, phone size, and a second player.

**In parallel after B2:** three sessions with a CONTRACT.md, as in the LoadoutSelect build:
- **lead:** template + Hud + LC;
- **Gamemodes screen:** B5;
- **Pass / Quests:** B6.

## 9. Risks and notes

- **LobbyController local limit:** 194 / 200 top-level locals.
- **Specs that pin today's template** (MAP.md §8). The Hotbar contract keeps most of them passing.
- **Studio must be in front** for tween specs and captures.
- **Gems** don't exist in the profile yet.
- **The version line's country** is the player's, as on the other screens.
- **Not seen in game:** everything here is from code, Figma and the preview engine.
