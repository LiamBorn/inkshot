# Equip frame — plan (2026-10-13)

**Request (user, 2026-10-13, with the RIVALS clip `reference_video/equip_reference.mov`):** a detailed plan for
equipping a Primary, Secondary, Utility and Ability:
1. animate, tween and add effects to the Equipping frame, like the clip;
2. pick all four every time you join a match and every time you respawn, with saves for quick spawning;
3. keep the current game's look;
4. every weapon has its name next to it.

**Status:** plan + interactive preview only. Nothing in the WIP place was changed. The decisions are in §12.

**Where things are**
- This plan: `reference/equip_frame/PLAN.md`.
- Interactive preview (the frame in the game's art, both flows, real timings): private Artifact
  https://claude.ai/artifact/6SSGHgM2VKu47j4shMCEp8, source `preview/` → `index.html` (published file; `python3 preview/build.py` rebuilds it, `index.local.html` runs on
  `python3 -m http.server 8861 --bind 127.0.0.1` from `preview/`).
- Reference clip copy and frame sheets: `reference_video/`, `reference_frames/` (pick1-3, exit, crops).
- Code snapshot the plan was checked against: `code/mirror/` (1,325 scripts, taken 2026-10-13 17:40 by the
  weapons-screen session). Re-read live scripts before building.
- Sibling plan: `reference/weapons_redesign/PLAN.md` (the lobby Weapons screen; same 4-loadout data and tile tokens;
  its §5 proposes per-gun passives in profile v9, so any schema field this plan adds comes after v9).
- Tools: `tools/prep_assets.py` (backdrops), `tools/render_guns.mjs` + `preview/guns.html` (gun pictures from the
  Studio meshes), `tools/shot.mjs` (headless Chrome stills, port 9377).

---

## 1. Summary

- **Respawn:** about 0.55 s after a splat, the Equip frame lands above the death card. The death screen stays as it
  is. You have until the respawn wipe starts: at least 5 s, up to 8.6 s.
- **Join:** the lobby's SPAWN opens the same frame over the blurred lobby. SPAWN (or F) inside it deploys.
- **The frame:**
  - a row of 4 slots: PRIMARY, SECONDARY, UTILITY, ABILITY;
  - under it, the choice tiles for one category at a time;
  - on the left, your 4 saved loadouts as QUICK LOADOUTS (keys 1-4).
  - Every tile, slot and card shows the item's name.
- **It opens pre-filled** with your selected loadout, so doing nothing respawns you exactly as today.
- **Picking:** a pick flies into its slot with an ink splat, then the frame moves to the next category. Categories
  with only one owned item (today: Secondary = Ink Pistol) are skipped with a pulse. Click a slot to jump back.
- **Saves:** a pick is saved into your selected loadout, so the next life (and the lobby) starts with it. A
  QUICK LOADOUT tap swaps all four at once.
- **No server change is needed:**
  - the frame uses the remotes the lobby already uses (`RequestSaveLoadout`, `RequestSelectLoadout`,
    `RequestDeploy{LoadoutIndex}`);
  - the server already re-reads the selected loadout at every spawn in TDM and CTF.
- **Look:** the live loadout and shop tiles (navy face, black outline, lime "selected"), FredokaOne names, the
  green SPAWN jelly, the InkSplat motion kit, and your team's ink for every splat.

## 2. What the reference clip does (measured, `reference_frames/`)

The clip is 5.06 s, 41.5 fps, 2928×1830: RIVALS' pre-duel loadout pick.

| t (s) | What happens |
|---|---|
| 0.00 | Picker over a blurred, purple-tinted arena. Header "Map: Arena". A row of 4 slots, the first with a thick white rounded outline. Choices below: Random, Assault Rifle, RPG. |
| 0.12 | Hover moves to RPG: the tile and its label grow (about ×1.1). |
| 0.32 | Pick. The icon is in slot 1 at once, the outline jumps to slot 2 with a small pop, and the Secondary row (Random, Handgun, Revolver, Shorty, Uzi) appears at once. |
| 1.36 | Secondary pick. The Melee row (Fists) appears with an **empty tile**; the picture pops in at 1.60 (late loading). |
| 2.04 | Melee pick. The outline lands on slot 4 bigger than its rest size and settles by 2.12. The Grenade tile is empty until 2.08. |
| 2.08-2.20 | Hover grow, about 0.12 s. |
| 2.72-2.92 | Press: the tile shrinks. |
| 2.96 | Picker gone; the HUD appears at once (2.98). |
| 2.98-3.30 | Blur and tint fade out (about 0.32 s). |
| 3.18-3.30 | Health bar and weapon bar slide in; the gun's name "Assault Rifle" shows. |
| 3.42-3.50 | First-person gun draw. |

Four picks take about 3 s. The motion is minimal (hover grow, press shrink, outline pop, blur out) and it has one
visible flaw: tiles show blank before their picture loads. Our version keeps the pace, adds ink effects and never
shows a blank tile.

## 3. When the frame shows

### 3.1 Respawn (TDM / CTF, the rotation's modes)

Times are seconds after the splat. Server numbers: `RespawnDelay` 5, `RespawnNow.AutoGrace` 5, SplatWipe
`CoverLead` 1.4, `coverTime` 1.2.

| t | Today | With the Equip frame |
|---|---|---|
| 0 | Splat: killer-ink hit; border slams in from ×1.3; death cam on the killer; HUD hidden; cursor freed. | Same. |
| 0.18-1.5 | The SPLATTED BY card lands part by part. | Same. |
| 0.55 | — | The world blurs (BlurEffect 0 → 6), then the frame lands: header, slots, quick loadouts, PRIMARY tiles (§6). Clicks work from about 0.7 s. |
| 0-10 | Hold M to plan a Super Jump. | The frame hides while M (map) or Tab (leaderboard) is held, and comes back when it's released. |
| 5 | Countdown "GO"; "Respawn Now"; SPACE cap; "Auto respawn in 5". | Same. The frame stays open. After GO, a QUICK LOADOUT tap also respawns you (D10). |
| p ≥ 5 | Space / pad A / tap: RESPAWN NOW, then the wipe starts at p. | The frame **locks**: Random slots roll, a pending save is sent at once, then `RequestRespawnNow`. The frame dries away while the wipe covers. |
| 8.6 | No press: the timer wipe starts (RespawnAt − 1.4). | Same lock, then the frame closes. |
| 10 | Automatic spawn; `CharacterSpawned` makes WeaponService re-read the selected loadout. | Same. The new picks are equipped. |
| spawn | Reveal; HUD "Reland" (weapon list with the in-hand name, ability bar, 5 s special lock). | Same. Optional E1: the 4 picks deal into the HUD slots. |

**Why the picks always land in time:** a save leaves the client at the latest at the lock, 1.4 s before the
automatic spawn. On RESPAWN NOW, the save is sent in the same frame just before `RequestRespawnNow`. The server
reads the loadout only at `CharacterSpawned`, which comes after `_prepare` (map wait and stream-around, up to
2 s). So even an out-of-order arrival has slack.

### 3.2 Joining a match (lobby SPAWN)

| t | Today | With the Equip frame |
|---|---|---|
| 0 | SPAWN / F → `RequestDeploy{LoadoutIndex = Selected}` → server selects the loadout and spawns at once. | SPAWN / F opens the Equip frame. The lobby HUD plays its exit and the lobby view blurs (0 → 14). Header: the round you'll join, e.g. "TIDEWATER • TEAM DEATHMATCH". |
| … | — | Pick, or tap a quick loadout. BACK (Backspace / pad B) closes the frame; nothing is sent. |
| p | — | SPAWN / F / pad X: send a pending save, then the old SPAWN path (`deploy()`, or the between-rounds queue, "SPAWNING..."). |
| p + RTT | `onDeployed` → SplatWipe covers in 1.17 s; camera cut; HUD Intro under the cover. | Same. The frame closes as the wipe starts covering. |

Between rounds, the old SPAWN press was queued, with nothing sent. The frame's SPAWN does the same: it stays open
showing SPAWNING... (picks still allowed) and closes when the queued deploy fires.

### 3.3 When it doesn't show

- Modes where loadouts don't apply: `WeaponService.ownLoadoutsAllowed()` is false, for example Gun Game
  ("Progression"). The rotation runs only TDM and CTF today.
- Bots, spectators, the match-end show (Ended / Results / Resetting closes it), a duel round with respawns off.
- A splat while `RespawnAt` is nil (respawns disabled).
- The Settings switch "Loadout picker on respawn" (D1 C) is off, if that switch is built.

## 4. The frame

Design size 1920×1080, every GuiObject anchored at 0.5, 0.5 (the user's standing rule). Centres:

| Part | Where | What it shows |
|---|---|---|
| `Header` | (960, 138), 660×54 pill | Map • mode of the round, e.g. TIDEWATER • TEAM DEATHMATCH |
| `Slots.Caption1-4` | y 190 | PRIMARY · SECONDARY · UTILITY · ABILITY |
| `Slots.PrimarySlot`… `AbilitySlot` | y 282, 128 px, 156 apart (x 726/882/1038/1194) | the current pick's picture |
| `Slots.Name1-4` | y 380 | the current pick's name ("Ink AK", "Random") |
| `Outline` | on the active slot, slot + 24 px | the thick white rounded ring from the clip |
| `Category` | (960, 446) | `Q ◀ PRIMARY ▶ E`; READY! in lime when all four are set |
| `Description` | (960, 490) | name • class • one line (UIController.Catalog descriptions) for the hovered or current item |
| `Choices.Tile1..n` | y 604, 164 px, 190 apart, centred | Random (dice) + owned items; picture + **name** on every tile; current = lime outline + check |
| `QuickLoadouts.Title` | (222, 262) | QUICK LOADOUTS + `1-4` cap |
| `QuickLoadouts.Loadout1-4Btn` | x 222, y 334/430/526/622, 276×84 | number, primary + secondary pictures, utility and ability minis, the primary's **name**; selected = lime + check; "SAVED" tag |
| `SpawnBtn` (join only) | (960, 852), 440×202 | the lobby's green SPAWN jelly + F cap, idle shine |
| `BackBtn` (join only) | (214, 996) | the red BACK jelly |
| death card (respawn only) | unchanged, bottom centre | the live SplattedScreen; the frame never covers it |

The death card starts at y 706 (SPLATTED BY pill). The lowest frame part (tiles, hovered) ends at y 695.

**Names everywhere (requirement 4).**
- Tiles: the full display name under the picture, using FitLine, so "Ink Burst Rifle" shrinks instead of being cut.
- Slots: the name under each slot.
- Quick loadouts: the primary's name. Hovering a card shows all four names in the Description line.
- HUD after the spawn: the weapon list already prints the in-hand gun's name (GameplayScreen 3384).

Names come from `ItemCatalog.DisplayName` through `Common.itemName` (lobby) / `Catalog.weapon(id).Name` (HUD):
Ink AK, Ink Burst Rifle, Ink Shotgun, Ink Sniper, Ink Pistol, Ink Grenade, Ink RPG, Tidal Slam, Ink Tempest, and
"Random" for the dice.

**What fills each category** (owned only, shop order, `LoadoutRules.candidates`):

| Category | Items in the game today | Notes |
|---|---|---|
| PRIMARY | Ink AK (starter), Ink Burst Rifle (1,500), Ink Shotgun (2,000), Ink Sniper (3,000) | + Random when 2+ are owned |
| SECONDARY | Ink Pistol (starter) | only one exists, so the step is skipped with a pulse |
| UTILITY | Ink Grenade (starter), Ink RPG (3,500) | the RPG is a Utility weapon (WeaponConfig 575) |
| ABILITY | Tidal Slam, Ink Tempest | the loadout's `Special`; both owned by everyone. Ability bar slots 2-3 stay "soon" |

**Pictures.**
- Guns: `WeaponModels.icon(container, itemId, skinId, tilt)`, the same 3D renders as the LOADOUT editor and shop
  tiles, with the loadout's skin for that slot. On choice tiles the ViewportFrame is 124 % of the tile and pokes
  out of the top, like the clip.
- Abilities: `Icons.forSpecial` pictograms, already on the LoadoutScreen. The HUD's white rain cloud
  (`rbxassetid://91607049072825`) can stand in for Ink Tempest.
- Random: the shop's dice art.
- **Everything is built and cached when the screen binds and when the profile changes** (UiPreload already
  preloads WeaponModels), so no tile is ever blank.

**Phones** (height < 500 px, `Hud.PhoneHeight`), set through `TouchPosition` / `TouchSize` attributes like the HUD:
- tiles ×1.3, names ×1.35, the Description line hidden;
- quick loadouts become 4 round pips in a row above the slot row (number + primary picture);
- tap targets stay ≥ 44 px (UiFx `MinTouchSize`).

Checked by the layout probe at 11 sizes (667×375 … 4K) and the `LobbyLayout.spec` list.

## 5. How picking works

The model is pure and testable (`EquipModel`):

1. **Open:** slots = the selected loadout. Step = PRIMARY (or the first category with 2+ choices). The current pick
   has the lime outline and check.
2. **Pick a tile:** the slot takes it, then the model saves it into the selected loadout (§7) and steps to the next
   category with 2+ choices. A single-choice category in between pulses ("ONLY ONE OWNED") and is passed.
3. **After ABILITY: READY.** The outline leaves, the slots turn lime one by one and the category line reads READY!.
   Nothing about respawn timing changes (D9).
4. **Jump:** click any slot, or Q / E (pad LB / RB), to reopen that category, READY included.
5. **Quick loadout (1-4 or click):** selects that saved loadout (`RequestSelectLoadout`), flips all 4 slots and
   goes READY. After GO on the death screen, it also respawns you (D10).
6. **Random:**
   - the slot shows the dice and "Random";
   - at the lock, the client rolls one of the owned items for that category and saves it;
   - "Random" stays chosen for the rest of the session (client memory), so it re-rolls every life.
   - Persisting Random needs a schema field (D5).
7. **Lock** (the respawn wipe starts, or SPAWN at join): roll Random, flush the save, close.
8. **Refused save** (`LoadoutResult` with `Ok = false`): the slot shakes and goes back to the server's loadout. A
   one-line toast gives the reason: "You don't own that yet" for NotOwned.

**Keys and devices**

| Action | Keyboard / mouse | Gamepad | Touch |
|---|---|---|---|
| Pick | click a tile; ←/→ then Enter | d-pad / stick to move, **A** | tap |
| Previous / next category | Q / E, or click a slot | LB / RB | tap a slot |
| Quick loadout | 1-4, or click a card | d-pad to the card column, A | tap a card |
| Respawn now (after GO) | Space (unchanged) | **X** while the frame is open (A picks), D8 | tap the countdown, as today |
| Spawn (join) | F or click SPAWN | X (the lobby's Deploy key) | tap SPAWN |
| Back (join) | Backspace | B | BACK |
| Plan a Super Jump | hold M; the frame hides meanwhile | as today | the map button |

- **Bindings:** ContextActionService at a priority above the weapon `Slot1..3` actions. They are bound only while
  the frame is shown and the map is closed, so keys 1-9 still pick Super Jump pins in the map.
- **Lobby:** the lobby's own `InputRouting` handles F, Backspace and Q/E (new screen context "Equip"), so the
  frame needs no second binding there.

## 6. Motion and effects (requirement 1)

**Rule, as in the HUD and lobby work:**
- decoration (entrances, exits) uses the InkSplat kit at the game's 1/4-speed look (`InkSplat.TimeScale = 4`);
- feedback (hover, press, pick, outline) runs at full speed, so the frame never feels slow;
- the frame is clickable before its entrance finishes.

| Moment | What moves | Curve / numbers | vs the clip |
|---|---|---|---|
| Open | world blur 0 → 6 on respawn, 0 → 14 at join, plus a navy scrim | outCubic, 0.30 s | the clip is blurred from the first frame |
| Open | header pill | InkSplat `Panel`, TimeScale 4 | static in the clip |
| Open | 4 slots | `Splat`, TimeScale 4, 0.05 s stagger, alternating turn | appear at once |
| Open | slot captions and names | `Stamp`, TimeScale 2 | — |
| Open | quick loadout cards | `Panel` + slide in from 60 px left, 0.06 s stagger | — |
| Open | choice tiles | `Splat`, 0.035 s stagger, 3 team-ink droplets each (`InkSplat.Spray`) | appear at once |
| Open | selection outline | `Dot`, TimeScale 2 | as the clip, with a pop |
| Hover / gamepad select | tile | ×1.10 and lift 6 px; ease in 0.10 s, out 0.12 s; white outline; gun tilts −5° and rises 6 px | ×1.1 in ~0.12 s |
| Press | tile | 0.93 → 1.06 → 1 in 0.26 s (`HudMotion.press`) | shrink on press |
| Pick | the picture flies tile → slot | quadratic arc 150 px high, outCubic, 0.30 s, −10° → 0°, 3 droplets on the way | instant in the clip |
| Land | slot | punch 1.18 (0.22 s); team-ink ring (`burst`, 0.4 s); 6 droplets; name `Stamp` | — |
| Next category | outline | slides 0.16 s outCubic, then pops from 0.82 (`Dot`) | the clip's pop on arrival |
| Next category | tiles | old ones `dry` (0.16 s); new ones `Splat` at TimeScale 1.5, 0.035 s stagger | instant swap |
| Single-choice skip | that slot | punch 1.08 + "ONLY ONE OWNED" tag for 0.9 s | — |
| Quick loadout | 4 slots | flip (scale X 1 → 0 → 1, 0.24 s, 0.06 s stagger, picture swaps mid-flip); lime ring on the card | — |
| Ready | slots | turn lime one by one (0.07 s stagger, punch 1.07); READY! `Stamp` | — |
| Saved | the selected card | "SAVED" tag for 1.1 s + punch 1.06 | — |
| Close | every part | `dry` at TimeScale 1.5, 0.012 s stagger; blur → 0 in 0.30 s | blur out 0.32 s |
| Spawn | — | the existing SplatWipe and HUD Intro / Reland, unchanged | HUD slides in |

- **Sounds** (UiFx cue names): hover `UiHover`, pick `UiClick`, slot land `UiSplatIn` at low volume, READY
  `UiConfirm`, BACK `UiBack`. The open and close are silent: the death screen and the wipes have their own sounds.
- **Reduced motion:** the game ignores the Roblox setting on purpose (`HonorReducedMotion` attribute,
  see the 2026-10-12 live audit). The frame reads `UiFx.IsReducedMotion()` like everything else, so that switch covers it.

**Optional extras (not in the core build):**
- **E1:** the picks "deal" into the HUD after the reveal. The 3 guns fly to the weapon list and the ability to the
  ability bar, then the HUD's Reland punch plays.
- **E2:** hovering a gun shows a small stats strip (damage, range, fire rate) from WeaponConfig, in the shop
  StatsCard style.
- **E3:** a per-weapon passives pip on each gun tile, read-only, if the weapons-screen plan's passives are built.

## 7. Saves and quick spawning (requirement 2)

- **Picks save into the selected loadout (D3 A).**
  - Each change updates the local copy of that loadout through `LoadoutRules.withItem` / `withSpecial` (skins: the
    slot's saved skin stays if it belongs to the new item, else Default).
  - It is sent as `RequestSaveLoadout(LoadoutRules.payload(index, loadout))`, debounced 0.35 s like
    `LobbyController.flushSaves`.
  - The rate limit is 4 burst, 1 per second. Four picks in 3 s stays inside it, and the debounce merges quick
    changes.
- **Quick loadouts are the 4 loadouts the lobby already has** (LOADOUTS screen, `ItemCatalog.LoadoutCount = 4`).
  If the weapons-screen plan's WEAPONS frame replaces the two lobby loadout screens, they are its LOADOUT 1-4 pips:
  the same data, so nothing here changes.
  - A tap sends `RequestSelectLoadout{Index}` (rate 5 / 2 per s) and shows that loadout's 4 picks.
  - At join, `RequestDeploy{LoadoutIndex}` carries the selection too.
- **Flush points:** the lock (respawn wipe start), RESPAWN NOW (the save first, in the same frame), SPAWN at join,
  and closing the frame.
- **What the player sees:** the selected card shows "SAVED" for 1.1 s after each sent save, and the lobby's
  LOADOUTS screen shows the same picks next time.
- **Data:** no schema change (v8 stays). Random-forever, a 5th "last picks" loadout or loadout names would each need
  a step after the weapons-screen plan's proposed v9 (cross-plan note: that session proposes per-gun passives in v9).

## 8. Matching the current game (requirement 3)

- **Tokens shared with the weapons-screen plan** (agreed with that session on 2026-10-13):
  - tile gradient (25,20,48) → (11,8,22);
  - outline (10,7,18), 3 px;
  - corner 18;
  - drop shadow 0,4 at 0.5;
  - selected = lime (174,238,34) outline + glow;
  - the selected loadout card also gets the LOADOUTS screen's blue fill.
- **Art reused, nothing new needed:**
  - the shop's tile face, check and dice (Group 364);
  - the LOADOUTS card look (Group 357);
  - the lobby's SPAWN jelly (LobyHUD) and BACK jelly;
  - the HUD key caps.
  - Uploads can reuse those asset ids (the import pipeline matches pixels).
- **Text:** FredokaOne, white with a black UIStroke and a Shadow label (UiScale `FitLine`, `BaseThickness`).
- **Team ink:** droplets, rings and the slot splat use the player's team ink (`OpenWipe.inkColor()`). The death
  screen keeps the killer's ink.
- **Design source (D11 B, recommended):** draw the frame in the Figma file (Gameplay HUD page, next to the Loadout
  frames) from this preview, using the existing components. You adjust it, then the figma_import pipeline builds
  `Drafts.EquipScreen` with all anchors 0.5. This is how every live screen was made.

## 9. Technical design

### 9.1 New and changed pieces (client)

| Piece | Kind | What |
|---|---|---|
| `StarterGui.UI.Drafts.EquipScreen` → `StarterGui.UI.EquipScreen` | template | parts from §4; `DesignWidth` 1920 / `DesignHeight` 1080; root `Screen`; FitLine labels; anchors 0.5 |
| `Keys.UiScreens.EquipScreen` | contract | integrator-owned key list (20 → 21) |
| `ScreenPolicy.SCREENS.EquipScreen` | rule | `{ Layer = "Popup", Order = 7, Transition = "None", FreeCursor = true, OpenSound = false, CloseSound = false }`. DisplayOrder 53 is free: above the death screen (22), map (23) and leaderboard (24); under the quest toast (55) and the wipes (70). Popup is Modal, so gamepad selection stays inside. No `OpenWipe`. |
| `Controllers.EquipController` (new) | controller | owns the screen; `OpenRespawn(deathInfo)`, `OpenJoin(actions)`, `Lock(reason)`, `Close(reason)`, `SetHidden(bool)`, `Flush()`, `IsOpen`; reads the profile view (owned items, 4 loadouts, selected); `Enabled` attribute = rollback; DevBridge `State` / `Open` / `Pick` / `Quick` for playtests |
| `EquipController.EquipModel` | pure | the step machine in §5 |
| `EquipController.EquipMotion` | pure | curves and timelines in §6, on InkSplat |
| `EquipController.EquipView` | binder | builds tiles from the template's `Tile1` (cloned at bind, before any fade), runs one RenderStepped loop, UiFx buttons with `HoverScale` / `PressScale` 1 (own hover through Size, the lobby rule) |
| `EquipController.EquipSender` | client net | debounced saves, select, flush; mirrors the rate limits; handles `LoadoutResult` |
| `MatchHud` (hooks) | edit | `showDeath` → `OpenRespawn`; RespawnFlow cover start → `Lock`; `splatGate` and the Tab board → `SetHidden`; `TryRespawnNow` → `Flush` first; match end → `Close` |
| `LobbyController` (hook) | edit | SPAWN press: if Equip is enabled and closed → `OpenJoin{ Spawn = <old press path>, Back = … }`. **LobbyController is at 199 of 200 locals:** no new top-level locals; require EquipController inside the handler (the SplatWipe pcall pattern). |
| `LobbyController.InputRouting` | edit | context "Equip": Deploy F/X, Back Backspace/B, TabPrev/TabNext Q/E (LB/RB) |
| blur | small | reuse `UIController.Menus.Overlays.Backdrop` (camera BlurEffect "InkMenuBlur", tweened) or a twin "EquipBlur" |
| `SettingsController.SettingsSchema` (optional, D1 C) | edit | "Loadout picker on respawn" On/Off |

### 9.2 Server

- **Nothing required.** Facts:
  - `WeaponService.onCharacterSpawned` re-reads `InventoryService:GetLoadout(player)` at every spawn when
    `ownLoadoutsAllowed()` (TDM, CTF).
  - `RequestSaveLoadout` / `RequestSelectLoadout` are accepted mid-match.
  - `reequipOutsideMatch` never changes the current life inside a match; the spec
    `MatchFollowupsLive.spec:307` says "a saved loadout never changes weapons mid-match".
- **Security stays as is:**
  - no new client→server remote, so nothing to add to NoClientDamage, RemoteFuzz or `Contracts.spec`;
  - ownership and slot checks stay in `Arsenal.validateSlots`.
  - If a later version needs its own remote (for example D3 B, a one-life override), its name must avoid
    "Respawn" and the other result words, it must live outside Respawn/Spawn/DamageService, and it needs a RemoteFuzz
    template.
- **Optional hardening:** log (Low) a save sent while alive in a match. It's harmless (it applies next spawn), but a
  burst of them is a scripted client.

### 9.3 Performance

- **ViewportFrames:** up to 6 choice tiles, 4 slots and 16 quick-loadout minis = 26.
  - The minis can use the HUD's flat "Sketch" style (cheap), or only primary + secondary (8).
  - `WeaponModels.icon` caches by item and skin.
- **Motion:** one RenderStepped loop while the frame is visible, none while hidden.
- **Droplets:** pooled, and capped by `InkSplat.dropletCount` per graphics tier.

## 10. Edge cases

- Splatted again right after a respawn: the frame reopens. Its state comes from the profile, not from the last life.
- A splat while the frame is still closing: the old instance is cancelled first (show serial, like UiScreens).
- Match ends with the frame open: it closes without saving partial Random rolls. Saves already sent stay.
- The profile view changes while open (a gun bought on another device, or an admin `give`): the tiles rebuild at the
  next category change, never mid-hover.
- Team change or mode change between rounds: the header updates. Gun Game closes the frame.
- The loading screen is still up: SPAWN is already ignored then (`LoadingUp` gate), so the frame can't open.
- Super Jump planning: picks and plans are independent. The planned jump still launches after the spawn.
- A device change (keyboard → pad) mid-frame: selection moves to the hovered or current tile (UiScreens selection
  rules).
- Touch: the death screen's RESPAWN NOW button stays the only respawn control. The frame adds no FIRE-cluster
  buttons.
- Rate limit hit (a fast clicker): EquipSender merges into one save; nothing is dropped silently.
- The template is missing or not yet bound: EquipController stays off, and the old flow runs (late-bind pattern,
  `UiScreens.Bound`).

## 11. Tests and checks

**New specs (Tests/Equip/):**
- `EquipModel.spec`:
  - pre-fill from the selected loadout;
  - step order and the single-choice skip;
  - jump by slot and Q/E;
  - Random roll is owned-only, sticky for the session, saved at the lock;
  - quick loadout;
  - lock and refusal revert;
  - closed in non-loadout modes.
- `EquipMotion.spec`: timeline lengths (feedback ≤ 0.3 s; the frame is clickable ≤ 0.2 s after it opens); the fly
  path ends exactly on the slot; deterministic stepped clock.
- `EquipSender.spec`:
  - debounce 0.35 s; ≤ 1 save per second sustained, burst ≤ 4;
  - flush before `RequestRespawnNow` in the same frame;
  - the payload equals `LoadoutRules.payload`;
  - `LoadoutResult` handling.
- `EquipScreen.spec`: template contract (part names, anchors 0.5, DesignWidth / Height, FitLine, Tile1 template);
  touch targets ≥ 44 px at phone sizes.

**Updated specs:**
- `UIKit/UiScreens.spec` l.36 and titles (20 → 21);
- `UIKit/Contracts.spec` l.197 (20 → 21);
- `UIKit/Integration/UiTemplatesLive.spec` l.61 (≥ 21);
- `UIKit/OpenWipe.spec` (EquipScreen: no open wipe);
- `Lobby/LobbyLayout.spec` l.159 list;
- the Hud specs that drive `showDeath` / RespawnFlow (HudScreens, RespawnGrace);
- `CrossPlatform/TouchLayout.spec` sizes.

**Integration and playtest (coordinator, one playtest at a time):**
- `Match/Integration/EquipRespawnLive.spec`: a splat, a save of another Primary, the respawn, then the record's
  `WeaponPrimary` is the new gun.
- Sea-death playtest:
  - pick Burst Rifle + RPG + Ink Tempest, wait for the auto respawn, check the HUD names;
  - again with RESPAWN NOW pressed 0.1 s after the last pick;
  - quick loadout 3 after GO;
  - map hold while picking (frame hides, comes back);
  - Tab hold;
  - touch layout (`UIController.DevBridge Device "Touch"`) and gamepad.
- Join playtest: SPAWN → frame → quick loadout → F; and the between-rounds queue (SPAWNING... while picking).
- Full suite in `task.spawn` with the summary on DevTools attributes (MCP timeout rule).

## 12. Decisions (recommendations marked ★)

| # | Question | Options |
|---|---|---|
| D1 | When does it show on respawn? | **A ★ every splat, automatically, above the death card**; B only when you press E on the death screen; C automatic, plus a Settings switch to turn it off |
| D2 | Join flow | **A ★ the lobby's SPAWN opens the frame; SPAWN / F in it deploys** (no server change); B deploy first and pick behind the deploy cover over the arena (needs a new server "equipping" hold before the first spawn); C no frame at join |
| D3 | What do picks save to? | **A ★ the selected saved loadout, automatically**; B this life only, with a SAVE button (needs a new one-life override on the server); C a 5th "last picks" loadout (schema step after v9) |
| D4 | Step flow | **A ★ guided steps, pre-filled, single-choice categories skipped, click a slot to jump**; B strict RIVALS (empty slots, all 4 every time); C all four rows at once |
| D5 | Random tile | **A ★ in categories with 2+ owned; re-rolls every life; remembered for the session**; B no Random; C Random saved across sessions (schema) |
| D6 | Items you don't own | **A ★ hidden** (you can't buy mid-match); B shown greyed with a padlock and price ("Buy in the Shop") |
| D7 | Speed | **A ★ entrance at the 1/4-speed ink look, usable at once; feedback at full speed**; B everything 2× faster |
| D8 | Gamepad | **A ★ A picks, X = RESPAWN NOW / SPAWN while the frame is open, LB / RB category**; B keep A = RESPAWN NOW and pick with X |
| D9 | Does READY speed up the respawn? | **A ★ no: Space / RESPAWN NOW or the 10 s auto respawn, as today**; B READY respawns you the moment RESPAWN NOW opens (5 s) |
| D10 | Quick loadout tap after GO | **A ★ equip + respawn now (one tap)**; B only equip |
| D11 | Design source | A build it natively from the live screens' art (fastest); **B ★ I draw it in your Figma file from this preview, you adjust, then we import**; C you design it |
| D12 | Blur | **A ★ 6 on respawn (the death cam stays readable), 14 at join**; B 12 both, like the clip |

## 13. Build steps (once the decisions are in)

1. **E0 Design:** the Figma frame (D11), or a native template, as `Drafts.EquipScreen`. Run the probe at 11 sizes
   and the inner-part check.
2. **E1 Pure core:** EquipModel + EquipMotion + EquipSender with specs. No Studio state is touched.
3. **E2 Binder:** EquipView on a ScreenCloner copy of the draft (the zero-risk FreshRequire injection trick from
   group364_live), with previews in Edit mode.
4. **E3 Registry:** promote the draft. Keys + ScreenPolicy + spec counts in one push. The `Enabled` attribute
   stays false until E5.
5. **E4 Hooks:** MatchHud (death, cover, map / Tab gates, RESPAWN NOW flush, match end), then LobbyController SPAWN
   (199-locals rule) and InputRouting context.
6. **E5 Live:** `Enabled = true`. Full suite, then the playtests in §11. Record everything in `CHANGES.md` (checksums,
   before / after copies, rollback).
7. **E6 Polish:** phone layout, gamepad pass, sounds, optional E1-E3.

- **Rollback:** `EquipController.Enabled = false`. The death screen and the lobby SPAWN behave exactly as today. The
  template can stay.
- **Parallel streams** (if asked to "open multiple chats"):
  - A template + binder;
  - B model / motion / sender + specs;
  - C MatchHud + LobbyController hooks;
  - D registry, specs and live checks (coordinator).
  - Hot shared files: MatchHud, LobbyController (199 locals), SplattedScreen, InputRouting.
  - The weapons-screen session edits LobbyController and the lobby loadout screens: SendMessage before touching
    them.

## 14. Facts the plan rests on (code/mirror, 2026-10-13; verify live before building)

**Profile**
- `DataService.Migrations` CurrentVersion **8**.
- `ProfileSchema` :80-86: `LoadoutData = {Primary, Secondary, Utility, Special, Skins}`.
- :161-162: `Loadouts` (exactly `ItemCatalog.LoadoutCount` = 4) and `SelectedLoadout` 1..4.
- `validateLoadouts` :952-983 rejects unknown fields, so a Name field needs a migration step.
- Starter: Ink AK / Ink Pistol / Ink Grenade / Tidal Slam (ItemCatalog :389-394).

**Slots** (`ItemCatalog.LoadoutSlot` :73, `FALLBACK_SLOTS` :121-129)
- Primary: AK, Burst Rifle, Shotgun, Sniper. Secondary: Pistol. Utility: Grenade (sub) or RPG (WeaponConfig :575
  `Slot = "Utility"`). Special: TidalSlam / InkTempest (:313-314, owned by all).
- Retired weapons are hidden (:185-189).

**Remotes** (`Remotes.lua`)
- `RequestSaveLoadout` :88 (InventoryService, 4 / 1), `RequestSelectLoadout` :89 ("applies on the next spawn",
  5 / 2), `RequestDeploy` :84 (RotationService, 3 / 1).
- Schemas: RequestSchemas :41-57. Handlers: `Inventory.lua` :345 / :358.
- Client: `LobbyController.selectLoadout` :780, `editLoadout` / `flushSaves` :807-834, `deploy` :750-761.

**Apply at spawn**
- `WeaponService.onCharacterSpawned` :1041-1068 (`ownLoadoutsAllowed` :1026) after `CharacterService.CharacterSpawned`.
- `equipInitial` :991; `reequipOutsideMatch` :1006-1023 returns early in a match.
- `SpecialService` :1004-1012 sets `SpecialLockedUntil` +5 s.

**Respawn**
- `RespawnModel._scheduleAfterLife` :353-356: `RespawnReadyAt` = death + delay, `RespawnAt` = ready + grace.
- Delays (TDM / CTF): `RespawnDelay` 5. `PlayerConfig.Respawn.RespawnNow = {AutoGrace 5, MinRemaining 0.3}` :341-345.
- `RespawnNowRules.check` :50-87.
- RespawnFlow: the timer cover at `RespawnAt − CoverLead` (1.4); SplatWipe `coverTime` 1.2.
- SplattedScreen: countdown → "GO" :660-670, `autoRespawnText` :694-705, `SetRespawnKey` → SPACE (HUD :2206).
- The Super Jump pill shows M at runtime (HUD :2207).

**Join**
- `RotationMachine.Deploy` :1427-1519 → `SelectLoadout` :1479-1481 → `AddParticipant` → `_admit` → `SpawnNow`
  (MatchMachine :2302-2332).
- The SPAWN queue is in `LobbyScreen.Hud` :728-740, :1395-1428. Lobby keys: `InputRouting` :32-73.

**UI registry**
- `Keys.UiScreens` :215-241 (20 screens).
- `ScreenPolicy` layers (Overlay 22: SplattedScreen 22, StageMapScreen 23, LeaderboardQuestsScreen 24; Popup 46;
  Toast 55; Transition 70). Free DisplayOrders: 25-39, 45, 53, 54.
- `UiScreens:Show` options :79-88. Transitions record and restore transparencies (the fade gotcha).

**Motion kit**
- `InkSplat` (TimeScale 4; presets Splat / Panel / Stamp / Dot / Wipe; `Spray`).
- `UiFx.Button` (HoverScale 1.04, PressScale 0.95, MinTouchSize 44), `UiFx.Shine`, `LinkGrid`.
- `HudMotion.press`. Camera blur: `Menus.Overlays.Backdrop` ("InkMenuBlur", 14 menu / 6 pause, 0.25 s).

**Pictures**
- `LobbyController.WeaponModels.icon` :127 (ViewportFrame, skins).
- `Icons.forSpecial` :318 (pictograms).
- `WeaponIcon.Set(..., "Sketch")` (HUD).
- `Common.itemName` :164-174.

**Security**
- `NoClientDamage.spec`: no client remotes owned by Damage / Respawn / SpawnService. Result words (Damage, Health,
  Kill, Eliminat, Respawn, Heal) are banned in c2s names. `REVIEWED_REQUESTS = { RequestRespawnNow }`.
- New remotes need a Remotes entry with a rate limit, `Types.Net`, a closed Schema, and a RemoteFuzz template.

## 15. Risks and notes

- **Pacing:** the frame adds no delay by default (D9 A). If players stop pressing RESPAWN NOW because they're
  busy picking, average respawns get slower (up to 10 s). Watch it in playtests; D9 B is the fix.
- **Death cam readability:** a strong blur hides the killer. D12 A keeps it light on respawn.
- **Preset overwrite (D3 A):** a pick changes the selected saved loadout. Players who keep 4 curated presets switch
  cards instead. The SAVED tag makes it visible. If that annoys testers, D3 B is the alternative (server work).
- **Shared files:** LobbyController is at 199 / 200 locals. MatchHud is edited by HUD sessions. Re-pull and check
  checksums before every push.
- **IP:** nothing here copies Splatoon. The frame adds no overhead-map teammate pick (see
  `reference/ip_safe_redesign/PLAN.md`); names stay the game's own.

## 16. Update 2026-10-13 (later): the weapons-screen plan is being built

The user approved every recommendation of `reference/weapons_redesign/PLAN.md`, and that session is building it in
WIP now. What this changes for this plan:
- **Locked files until it hands over with checksums:**
  - Client: LobbyController, LobbyFlow, InputRouting, LateScreens, ProfileAdapter, `Screens.LobbyScreen.Hud`
    (+ `Hud.Motion`), `UiScreens.ScreenPolicy`, `Keys.UiScreens`.
  - Server: ProfileSchema, Migrations, InventoryService (+ Inventory / Arsenal), RequestSchemas / Remotes, MatchMachine,
    `ProgressionService.Rewards`.
  - Specs: UIKit, Lobby, Data.
- **The profile becomes v9** (Passives + a Seen list). Any field this plan adds would be v10.
- **The LOADOUTS and LOADOUT editor screens move to Drafts.**
  - The new WEAPONS screen's LOADOUT 1-4 pips are the same 4 loadouts this plan's Quick Loadouts use.
  - Re-check `LoadoutRules` / `ProfileAdapter` names after that build: §9.1 relies on them.
- **The screen count and free DisplayOrders may change.** Re-read `Keys.UiScreens` and ScreenPolicy before using
  Popup Order 7 (53) and "20 → 21".
- **Before any Equip-frame edit,** SendMessage the "Weapon Plan UI redesign" session and take turns on the shared
  files.
