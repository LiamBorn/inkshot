# INKWAVE skin crates: plan (2026-10-12)

Skin crates give a player a random **weapon skin**. A crate **drops out of the sky in front of the player, live, in
the 3D world**, so everyone nearby sees it land, shake, burst open and show the skin it held. A player can open
**up to 10 at once**. They all drop together, then open at the same moment.

The request covered:
1. The drop + open animation, seen by other players in real time, with up to 10 crates at once.
2. A demo crate with its open animation. The model is a placeholder that gets swapped for the real crate later.
3. Three crate types with Common, Uncommon, Rare, Epic, Legendary and sometimes Mythic skins.
4. No shop yet. For now an admin gives themself crates through the admin panel.

> Your message says "give themself **a name tag** through the admin panel". That reads like a copy from the
> name-tags request, so this plan gives the admin **crates** (command `crate`, §8). Say so if you meant something else.

Nothing in the game was changed. This is the plan plus preview videos.

**Shareable page (private):** https://claude.ai/artifact/JXeLJdMkYZMLUpmY6iZ8xx (source `page/index.html`; it embeds the 720p videos).

**Videos** (`media/`, 1920×1080, 30 fps; 720p copies in `page/media/`). They are drawn by the preview renderer
(`preview/`, three.js), not captured from Roblox. Timings, layout, colours and odds are the ones this plan specifies.

| File | Shows |
|---|---|
| `crates_single.mp4` | The **demo crate**, OPEN ×1, from the player's own match camera (Epic) |
| `crates_closeup.mp4` | The same demo crate up close, orbiting camera, so the model and every step are easy to see (Legendary) |
| `crates_x10.mp4` | Crate panel → OPEN ×10 Cosmic Vault → ten drop, open together → results strip (2 duplicates paid as coins) |
| `crates_types.mp4` | The **3 crate types** side by side, opening together, then their odds |
| `crates_rarities.mp4` | One crate per rarity, Common → **Mythic**, showing how the effects grow |
| `crates_spectator.mp4` | **What another player sees** when someone opens 5 crates nearby, plus the server-wide "unboxed" line |
| `crates_admin.mp4` | The admin test path: `\` → `crate` → `me` → `Cosmic Vault` → `10`, then OPEN ×10 (rolls a Mythic) |

Reference: `refs/crate_ref.mov` (copy of the 2026-10-12 12:25 recording) with contact sheets in `refs/`.

## Your answers (2026-10-12) — these override the rest of this plan

| # | Answer | What it means in the build |
|---|---|---|
| D1 | Crates open **only in the lobby**, and everyone in the lobby sees it | The lobby is now the shared walkable plate (built by the lobby-plate session the same day). Crates drop in front of your avatar on the plate; every lobby player sees the whole show. No crates in rounds |
| D2 | "Crate" | Crate everywhere |
| D3 | Mythic only if the crate has a Mythic skin; **none for now** | No crate can roll Mythic yet. Each crate's former Mythic skin is a second Legendary. The tier stays supported in code for later crates |
| D4 | A duplicate refunds **half the crate's value** | Street Paint 1,500 → 750 coins, Neon Arcade 3,000 → 1,500, Cosmic Vault 6,000 → 3,000 (placeholder values until the shop) |
| D5 | No pity | Pure odds |
| D6 | Seam glow: yes | As planned |
| D7 | All open together: yes | As planned |
| D8 | "Only in spawn" | Read as the lobby (where you spawn in). Opening works anywhere on the lobby plate |
| D9 | Claude picks | All 36 skins get placeholder looks now |
| D10 | Each skin gets its **own model and VFX** | The placeholder looks are replaced skin by skin when the models exist |
| D11 | **Only admin commands open crates for now** | `crate` gives, `opencrate` opens, `craterig` forces your next rarity. No player panel or shop yet |
| D12 | Claude picks | Schema **v8** (Titles took v7) |

New odds (no Mythic): Street Paint 52 / 27 / 13 / 6 / 2, Neon Arcade 45 / 28 / 15 / 8 / 4, Cosmic Vault 35 / 30 / 18 / 11 / 6
(Common / Uncommon / Rare / Epic / Legendary). The preview videos were made before these answers: they show a round
instead of the lobby plate and a Mythic in two clips.

Build: **LIVE in WIP 2026-10-12** — `build/CHANGES.md` (what's live, checksums, playtest, rollback); contract `build/CONTRACT.md`.

---

## 0. What the reference video shows

It is 10.6 s of another Roblox game. Backpack → "Wrap Box 2" → VIEW (contents) / USE ×1:

| Time | What happens |
|---|---|
| 0.0–1.25 s | Backpack grid → item popup with **VIEW** (contents) and **USE ×1** |
| 1.3 s | The UI fades and the player is back in the 3D lobby, third-person camera behind them |
| 1.4–2.0 s | The box **falls from above the camera** and lands beside the player (~0.6 s) |
| 1.9–2.35 s | It **tumbles and bounces** sideways, then settles upright |
| 2.4–5.9 s | It sits there for ~3.5 s with no visible build-up |
| 5.97–6.35 s | The **four flaps burst open** (~0.35 s) |
| 6.41–6.54 s | A **reveal card** pops up above the open box with overshoot: item picture, name ("Titanium"), border in the rarity colour (green) |
| 6.5–8.2 s | The card floats over the open box. Other players in the lobby can see all of it |

Plan changes to the reference:
- The 3.5 s dead wait becomes a **1.9 s charge**: the crate shakes, thumps three times and its seam glows in the
  rarity colours (§5.2).
- The rarity is shown with **effects** as well as a border: beams, sparkles, confetti and ink splats in the rarity colour (§5.4).
- The reveal shows the **real gun with the skin applied**, spinning, under a card.
- **Cleanup:** the gun flies into the player, the crate melts into its ink splat, and nothing is left behind.

---

## 1. What the game has today (code survey, quest_toast_live mirror, 2026-10-11)

| Area | Today | What it means for crates |
|---|---|---|
| **Lobby** | **Players in the lobby have no character.** `RotationService.holdInLobby` despawns them. The lobby is a client-only stage (`LobbyView`, folder `InkLobbyStage`, a pedestal + your own display puppet): each client sees only its own avatar | **There is no shared space outside a round.** Other players can only see a crate in a running round (§2) |
| **Rounds** | The rotation runs a round all the time. Map = `Workspace.ActiveMap`. Spawn pads are tagged `SpawnPoint`. Enemies are kept out by `PlayerConfig.SpawnBarrierRadius = 16.8` (`SpawnService:GetSpawnBarriers()`) | Your own spawn area is a safe, shared place to open crates |
| **Effects everyone sees** | Always **client-drawn from one server event**: CoinDrop (`CombatantEliminated`), Super Jump (`SuperJumpEvent` + `LateJoinReplay`), quest eruption (`Notify` Kind `QuestComplete`, `MaxConcurrent 2`, `ViewDistance 220`) | Crates follow the same pattern: one `Notify` per opening, every client builds the crates locally (§6.3) |
| **Skins** | `ItemCatalog.SKINS` has only `InkAK_Koi` and `InkPistol_Koi` (Legendary, premium, bundle-only). `SkinLook.apply` recolours / re-materials the Ivory and Dark halves, clones a SurfaceAppearance and adds Decor parts. Looks live in `ReplicatedStorage.WeaponSkins.<SkinId>` | The crate skins are new catalog entries + looks. The grenade has no `WeaponModels` model, so no grenade skins in v1 |
| **Rarity** | `Shared.Config.Rarity`: Common (180,186,196), Uncommon (112,214,120), Rare (90,160,255), Epic (184,110,255), Legendary (232,96,104). **No Mythic** | Mythic must be added (§3.3). The Titles plan wants it too |
| **Inventory** | `InventoryService.GrantCopiesAsync` = serials + **one atomic `DataService:Update`** with a caller `apply(profile)`. **One copy per item, no stacks** anywhere. `MaxInventoryItems = 200` | Crates need a new **count** field. Duplicate skins need a rule (§3.5) |
| **Data** | Schema **v6**. The Titles plan already claims **v7** (`EquippedTitle`). Only one DataStore is allowed (`SingleStore.spec`) | Crates take the **next** version (v8 if Titles ships first) |
| **Admin panel** | 37 commands, one ModuleScript each in `AdminService.Commands`, auto-registered. ArgTypes Player(s), Number, Choice, Item… Titles plans `title` at Order 435 | Add `crate` and `craterig` (§8). Both names are free |
| **Loot code** | None. The only weighted pick is `QuestDraw`. **No PolicyService** anywhere | New `CrateRoll` module. The paid-random-item rules apply once crates are sold (§9) |
| **Shop UI** | `WeaponShopScreen` has a locked **NORMAL CHEST** holder and "Chests"/"Skins" *soon* slots. The lobby's `soon("Chests")` goes to the bundle card | The shop hooks are already there for later |

---

## 2. Where crates open (decision D1)

The user wants other players to see the crate. In this game that is only possible **inside a round**, because the lobby is private.

| Option | How | Others see it? | Cost |
|---|---|---|---|
| **A (recommended)** | **In a round: in your own spawn area.** Allowed when you're deployed, alive, not in combat (the 5 s InCombat lock the Lobby button uses) and within `SpawnBarrierRadius` of your team's spawn. **In the lobby: on your lobby pedestal**, which only you can see (the same rule as the quest eruption's `LobbyAnchor`) | Yes, in rounds | Low: the systems already exist |
| B | Rounds only (the lobby button just says "open these in a match") | Yes | Lowest |
| C | Build a **walkable lobby plaza** where everyone has a character (like the reference game) | Yes, everywhere | Large: changes `holdInLobby`, the lobby camera, deploy flow, streaming. A separate project |

With A, the crates land **in front of you in your spawn**, enemies can't reach you there, and teammates and
spectators see the whole show. You can walk away mid-show: the crates stay where they landed and finish on their own.

---

## 3. The three crates

### 3.1 Crate types

| Id | Name | Look (placeholder model, same parts as the demo crate) | Landing ink | Mythic? |
|---|---|---|---|---|
| `StreetPaint` | **Street Paint Crate** | Wooden plank crate, dark frame, spray-paint tags and drips, lime "?" ink-drop badge | Lime `#C6FF3D` | rare (0.2 %) |
| `NeonArcade` | **Neon Arcade Crate** | Glossy black crate, cyan + magenta neon tubes on the edges, "PRESS START" screen on the front | Cyan `#2EF2FF` | 0.5 % |
| `CosmicVault` | **Cosmic Vault Crate** | Galaxy-print vault with gold trims, a gold star badge and a gold gem on the lid | Gold `#FFD166` | 1 % |

They follow the weapon-ideas plan's collections (Street Paint, Neon Arcade, Cosmic) and only use guns that have models
today: Ink AK, Ink Burst Rifle, Ink Shotgun, Ink Sniper, Ink Pistol, Ink RPG.

### 3.2 Odds (percent per opening)

| Crate | Common | Uncommon | Rare | Epic | Legendary | Mythic |
|---|---|---|---|---|---|---|
| Street Paint | 52 | 27 | 13 | 6 | 1.8 | 0.2 |
| Neon Arcade | 45 | 28 | 15 | 8 | 3.5 | 0.5 |
| Cosmic Vault | 35 | 30 | 18 | 11 | 5 | 1 |

The tier is rolled first, then one skin of that tier from the crate's pool, all equally likely. Each skin's own chance
is tier % ÷ skins in that tier. The VIEW button shows both.

**Pity (D5):** each crate type keeps two counters. The 10th opening without an Epic or better is forced to Epic+.
The 60th without a Legendary or better is forced to Legendary+. So a fresh **OPEN ×10 always holds at least one Epic or better**.

### 3.3 Mythic, the 6th tier (D3)
- `Rarity.Order` gets `Mythic` = 6 stars, **gold `#FFC93D`**, and the card shows a rainbow shimmer (Legendary is already red).
- These have to change with it:
  - `Tests.Data.BundleCatalog.spec` l.162-173, which pins exactly 5 tiers;
  - GunPreviewScreen's Star1-Star5 glyphs: show 5 gold stars + shimmer, or add a Star6;
  - the Titles plan, which also uses Mythic. Add it once, for both.

### 3.4 Skin pools (12 per crate: 4 C, 3 U, 2 R, 1 E, 1 L, 1 M)

Skin ids follow the Koi pattern `<ItemId>_<Name>` (e.g. `InkAK_Wildstyle`). The "look" column says how it is drawn (§4).

**Street Paint Crate**

| Rarity | Gun | Skin | Look |
|---|---|---|---|
| Common | Ink Pistol | Primer Grey | Paint job |
| Common | Ink Shotgun | Traffic Cone | Orange/white stripes |
| Common | Ink Burst Rifle | Brick Red | Paint job |
| Common | Ink AK | Chalk | Paint job |
| Uncommon | Ink AK | Drip Stripes | Pattern: lime drips on black |
| Uncommon | Ink Sniper | Checker Tag | Pattern: checker + tag |
| Uncommon | Ink Pistol | Stencil | Pattern: "INK" stencil + overspray |
| Rare | Ink Shotgun | Bubble Letters | Pattern + gloss |
| Rare | Ink RPG | Hazard Tape | Pattern: yellow/black tape |
| Epic | Ink Burst Rifle | Throw-Up | Painted art (graffiti) |
| Legendary | Ink AK | Wildstyle | **Animated**: graffiti with a moving shine + pink shot trail |
| Mythic | Ink Sniper | Masterpiece | **Animated**: scrolling rainbow drips, sparkles, paint-burst kill effect |

**Neon Arcade Crate**

| Rarity | Gun | Skin | Look |
|---|---|---|---|
| Common | Ink Pistol | Cabinet Black | Paint job |
| Common | Ink AK | Button Blue | Paint job |
| Common | Ink Shotgun | Joystick Red | Paint job |
| Common | Ink Sniper | Token Gold | Paint job |
| Uncommon | Ink Burst Rifle | Scanline | Pattern: cyan scanlines |
| Uncommon | Ink AK | Pixel Camo | Pattern: pixel camo |
| Uncommon | Ink RPG | Grid Runner | Pattern: magenta grid |
| Rare | Ink Shotgun | Neon Tube | Material: Neon strips |
| Rare | Ink Pistol | Holo Chip | Material: iridescent foil |
| Epic | Ink Sniper | Synthwave | Painted art (sunset + grid) |
| Legendary | Ink AK | Hi-Score | **Animated**: scrolling scanlines + counting score digits, pixel shot trail |
| Mythic | Ink Burst Rifle | Overclock | **Animated**: RGB glitch bars, pixel kill effect |

**Cosmic Vault Crate**

| Rarity | Gun | Skin | Look |
|---|---|---|---|
| Common | Ink Pistol | Moon Dust | Paint job |
| Common | Ink Shotgun | Night Sky | Paint job |
| Common | Ink AK | Comet Grey | Paint job |
| Common | Ink RPG | Satellite | Paint job |
| Uncommon | Ink Burst Rifle | Starfield | Pattern: stars |
| Uncommon | Ink Sniper | Orbit Rings | Pattern: orbit rings |
| Uncommon | Ink Pistol | Aurora | Pattern: aurora bands |
| Rare | Ink AK | Meteorite | Material: rock with glowing cracks |
| Rare | Ink Shotgun | Gilded Comet | Material: gold |
| Epic | Ink Pistol | Supernova | Painted art (star burst) |
| Legendary | Ink Sniper | Nebula | **Animated**: drifting nebula clouds, star shot trail |
| Mythic | Ink AK | Event Horizon | **Animated**: swirling black-hole rings, star kill effect |

### 3.5 Duplicates (D4)
Inventory has one copy per item, so a skin you already own can't be granted again. Recommended: **pay coins instead**:
Common 100, Uncommon 250, Rare 600, Epic 1,500, Legendary 4,000, Mythic 10,000. The card and the results strip show
"+250" (see `crates_x10.mp4`). Later option: "Ink Shards" that craft a chosen skin.

---

## 4. Skins: how each look is drawn ("VFX included", D10)

| Look | Roblox | Built with |
|---|---|---|
| Paint job | `Color` on the Ivory / Dark parts | `WeaponSkins.<Id>` Configurations (exists) |
| Pattern | `TextureID` per part | Uploaded textures (our own art only, see the IP review) |
| Material | `Material` / `MaterialVariant` / `Reflectance` (Neon, Foil, Slate + glow cracks, gold) | Exists |
| Painted art | `SurfaceAppearance` | Exists |
| **Animated** (Legendary, Mythic) | Texture offset scroll / colour pulse / Neon blink | **New:** a small client `SkinFx` animator. It runs only for guns within 60 studs and is capped at the nearest 8 |

**Skin VFX** (recommended; "w/ VFX included"):
- **Epic+:** a faint sparkle emitter on the gun while it's held.
- **Legendary+:** the shot trail is tinted to the skin (a `ShotVfx` variant).
- **Mythic:** its own kill burst (a `GooBurst` variant: paint burst, pixel burst, star burst).

All of it is client-only and cosmetic. It never touches hit, damage or ink rules.

The preview videos draw each skin on the gun's HUD silhouette (thick cut-out). In the game the reveal uses the
**real gun model**, `LobbyController.WeaponModels.clone(itemId, skinId)` + `SkinLook.apply`.

---

## 5. The opening sequence

### 5.1 Layout (server picks the spots)
- **1 crate:** 12 studs ahead, 30° to the right, so the shoulder camera sees it beside the player (like the reference).
- **2–4 crates:** one arc, 8.5 studs ahead, up to 100° wide.
- **5–10 crates:** two arcs:
  - front arc: ⌈n/2⌉−1 crates, 10 studs out, 22° apart;
  - back arc: the rest, 15.5 studs out, 20° apart.
- Crates drop **middle first, then outwards**, 0.09 s apart.
- The server raycasts each spot onto `ActiveMap` (excluding characters and FX). A spot that hits a wall, a ledge or the
  void moves along its ray toward the player. The final positions go into the broadcast, so every client uses the same ones.

### 5.2 Timeline (one crate; ×10 adds 0.81 s of stagger + 1 s extra hold)

| Phase | Time from StartAt | What happens | Who sees it |
|---|---|---|---|
| Press OPEN | −0.25 s | Panel closes. Server validates, rolls, saves, broadcasts `StartAt = now + 0.25` | Opener |
| Marker | 0.00 | Ink ring in the crate's colour on the landing spot, tightening | Everyone |
| Fall | 0.10–0.65 | Crate falls 34–40 studs (ease-in), spins, stretches, ink streak behind it. Opener's hand goes up | Everyone |
| Land | 0.65 | Squash & stretch, **ink splat** in the crate colour, 12 globs, white ring, 1-stud bounce, wobble. Small camera kick (opener) | Everyone |
| Settle | 0.65–1.2 | Wobble dies out | Everyone |
| **Charge** | 1.2–3.1 (1.9 s) | Shake that builds up, **3 thumps** (+0.35, +0.95, +1.5 s). **Seam glow climbs:** thump 1 white → thump 2 up to Rare → thump 3 = the real tier (D6). Epic+ "leaks" a flash on the last thump | Everyone |
| **Open** | 3.1 | Lid **blasts off** and tumbles away. Flash, shock ring, globs and a ground splat in the **rarity colour** + the tier extras (§5.4) | Everyone |
| **Reveal** | 3.18–3.75 | Gun (real model + skin) rises 2.7 studs with overshoot, spins 2 turns, settles facing the viewer. **Card** pops 0.2 s later: rarity pill, stars, "Ink AK \| Wildstyle" | Everyone |
| Opener extras | 3.1–5 | Slam text "EPIC!" / "LEGENDARY!" / "MYTHIC!", screen-edge ink burst (Legendary+), **results strip** for ×2+ | Opener |
| Hold | 3.1–6.5 (Legendary+ 7.5) | Gun bobs and sways, beam and sparkles keep going | Everyone |
| Collect | 6.5–7.0 | Gun **flies into the opener** and shrinks; card fades | Everyone |
| Melt | 6.7–7.3 | Crate sinks into its ink splat; splats fade; everything is destroyed by 7.6 s | Everyone |

A single opening takes **≈ 7.9 s** from the press to a clean floor (the reference takes ≈ 7 s to its card). ×10 takes ≈ 9.7 s.

### 5.3 ×10 rules (D7)
- All crates **open at the same moment**. The best one gets the opener's slam text.
- Cards: with 5+ crates only **Rare and better** get a floating card (Common / Uncommon show the gun only), so the
  cards don't stack. The **results strip** at the bottom lists all ten, best first, with duplicates marked "+coins".
- One opening session per player at a time. OPEN is greyed out until the current show ends.

### 5.4 Effect ladder by rarity

| Tier | Colour | Open burst | Extras | Opener only | Everyone |
|---|---|---|---|---|---|
| Common | grey | flash, ring, 12 globs, splat | — | — | — |
| Uncommon | green | + 16 globs | — | — | — |
| Rare | blue | + 20 globs | **light beam** (27 studs) | — | — |
| Epic | purple | + 24 globs | beam + **sparkles**, last-thump leak | slam "EPIC!" | — |
| Legendary | red | + 28 globs | taller beam + **confetti**, hold +1 s | slam + **edge ink burst** | **server-wide feed line** "X unboxed Ink AK \| Wildstyle" |
| Mythic | gold + rainbow | + 32 globs, **double shock ring** | **second beam**, 40 sparkles, rainbow card | slam + gold edge burst | feed line + (optional) server banner |

### 5.5 Limits and level of detail
- The **opener** always gets full detail.
- **Other viewers:** full detail within 110 studs; lite between 110 and 220 (beams, card and crate only); nothing beyond 220.
  At most 3 full sessions at once; the rest run lite.
- Viewers must be deployed; lobby players don't see round crates. This follows `FXConfig.Quality`'s EffectDistance.
- Globs, sparkles and confetti go through `FXController.Particles` per-frame slots. Ink colours go through
  `ShotVfx.paintTint`, so splats match the floor paint.
- Each crate is ~12 client parts + 3 emitters + 1 BillboardGui. 10 crates ≈ 120 parts, for ≈ 8 s.
- Crate parts:
  - Anchored, `CanCollide`/`CanQuery`/`CanTouch` = false, collision group `InkwaveVisual`;
  - under `Workspace.InkFx.Crates`, never in `ActiveMap`;
  - no `Highlight` (the 31-highlight budget is taken by team outlines).
- **Phase rules** (like CoinDrop):
  - a show is cut short on Loading / Results / Lobby;
  - the opener's results strip still shows, because the items are already saved.

---

## 6. Architecture

### 6.1 Server: `CrateService` (new) + `Shared.Config.CrateConfig` (new) + `Shared.Crates.CrateRoll` (new)

`RequestOpenCrate {CrateId, Count}` → `CrateService:Open(player, crateId, count)`:
1. **Validate.**
   - `crateId` is in CrateConfig, and `count` is an integer 1–10 that is ≤ the crates the player owns.
   - No open session yet: a busy lock that lasts until the show ends.
   - Where: deployed, alive, not InCombat and inside your spawn barrier, **or** in the lobby (D1).
2. **Roll.**
   - `CrateRoll.roll(crateCfg, pity, rng)` returns `{tier, skinId}` per crate, applying pity.
   - `rng` is a server `Random.new()`, never seeded from the UserId, so results can't be predicted.
   - `craterig` (admin) can force the next N tiers for its own caller only.
3. **Save atomically.** `InventoryService:GrantCopiesAsync(player, grants, apply)`. `apply(profile)` does all of this
   in **one** `DataService:Update`:
   - decrements `Crates[crateId]`;
   - updates `CratePity`;
   - adds duplicate coins;
   - appends `CrateLog`.

   If the save fails, nothing was spent and nothing is shown.
4. **Broadcast** one `Notify` to all players: Kind `CrateShow`, about 0.6 KB for 10 crates (§6.3).
5. **Feed:** for a Legendary or Mythic, `Notify` Kind `CrateFeed` to all players (the MatchHud pill, or the lobby notice).
6. **Late joiners:** active sessions are kept until they end and replayed to clients that load in, like `SuperJumpEvent`'s `LateJoinReplay`.

### 6.2 Client: `CrateController` (new) + `CrateShow` + `CratePanel`
- **`CrateShow.play(payload)`:**
  - builds each crate from `ReplicatedStorage.CrateModels.<CrateId>` (§7);
  - drives everything from `workspace:GetServerTimeNow() - StartAt` in PreRender, so all clients are in step and a late frame catches up;
  - uses the payload's per-crate `Seed` for spin, tilt and lid direction, so the tumble is identical on every screen.
- **`CratePanel`:**
  - a code-built panel for now (like AdminController's bar), so the 20-screen `UiScreens` count doesn't change. A Figma screen comes later;
  - 3 crate cards (3D thumbnails via ViewportFrame), the count, **VIEW** (odds + every skin), **OPEN ×1** and **OPEN ×N** (up to 10, or what you own).
- **Opening it (D8):**
  - lobby: a "CRATES" plate, which replaces the `soon("Chests")` entry;
  - in a match: key **K** (InputConfig action `Crates`, gamepad DPad-Down). It shows as "Crates [K]" in the HUD key column only while you own crates and stand in your spawn.
- **Opener-only UI:** slam text, edge ink burst, results strip, camera kick. The kick is skipped if you've turned camera shake off.

### 6.3 Network

```
c2s RequestOpenCrate  { CrateId: string (≤32), Count: integer 1..10 }      RateLimit 1 / 1.5 s
s2c Notify Kind="CrateShow" Data = {
  SessionId, UserId, CombatantId?, CrateId, StartAt (server time), Lobby: bool,
  Origin = {x,y,z}, Yaw,
  Items = { { SkinId, Rarity, Pos = {x,y,z}, Seed, Dupe? (coins) } … }   -- index order = drop order
}
s2c Notify Kind="CrateFeed" Text="LiamBorn unboxed Ink AK | Wildstyle" Data = { UserId, SkinId, Rarity }
```

A new c2s remote must also add:
- a `c2s()` entry in `Shared.Networking.Remotes` (Owner CrateService, Description, RateLimit) and a `Types.Net` payload;
- a `RequestSchemas.Validators` entry, registered with `Net.Server.SetValidator`;
- `Tests.UIKit.Contracts.spec`: the REQUESTS table and the **`#names` pin 8 → 9**;
- a `Tests.QA.Integration.RemoteFuzz.spec` template. It spends a persisted item, so it needs two independent invalid fields;
- `Core.Contracts` (name ≤ 50 characters);
- `NoClientDamage`: the name and fields contain no Damage / Kill / Health / Respawn words. "OpenCrate" passes.

### 6.4 Data (schema bump, D12)

| Field | Type | Notes |
|---|---|---|
| `Crates` | `{ [CrateId]: integer }` | 0–999 per type |
| `CratePity` | `{ [CrateId]: { SinceEpic: integer, SinceLegendary: integer } }` | |
| `CrateLog` | array of `{ At, CrateId, SkinId, Rarity, Dupe }` | Last 50, for support and odds checks |

- **Migration:** `Steps[N]` adds the three empty tables, plus a `ProfileV<N>` fixture and spec.
- Also update `ProfileSchema` `KNOWN_FIELDS` / `new` / `reconcile` / `validate` / `toView` and `Types.Player`.
- The **Titles plan claims v7**. Crates take v8, or both ship in one combined step.

**Catalog:**
- 36 new `ItemCatalog.SKINS` entries, each with `Crate = "<CrateId>"`, no `Price` and not Premium.
- `ShopKeys()` must drop `Crate` skins. Today it would list them.
- `Ownership.isAutoUnlocked` must never grant them. Same trap as the Titles plan: check what it does with a missing Price.
- `ItemCatalog.spec` pins the exact skin list and `CatalogKeys()`; update both.
- `SkinLook.spec` requires a `WeaponSkins` look for every catalog skin that visibly changes the gun.

---

## 7. The crate model contract (for the permanent model)

The placeholder `ReplicatedStorage.CrateModels.Demo` is built from Parts in the same layout as the preview:
- a body;
- 4 corner posts and a bottom band;
- a lid with a rim;
- a seam strip;
- front/back badges.

The 3 types reuse it with their own colours and decor. **To swap in the real crate, drop in a Model with the same names. No code changes.**

| Name | Kind | Rule |
|---|---|---|
| Model `CrateModels.<CrateId>` | Model | Pivot at the **bottom centre**, front = −Z (LookVector), ≈ 3.4 studs wide (attribute `Size` overrides) |
| `Body` | BasePart (PrimaryPart) | Everything except the lid is welded / grouped under it |
| `Lid` | Model or BasePart | Pivot at its own centre. The show moves it on its own (blast-off) |
| `Seam` | BasePart (Neon) or a Beam | Recoloured to the climbing rarity during the charge |
| `RevealAt` | Attachment on Body's top | Where the gun rises from and the card hangs above |
| `Decor` | Folder (optional) | ParticleEmitters / lights the show enables (e.g. Cosmic stars) |
| Attributes | `Accent` (Color3), `Size` (number) | Landing-ink colour, footprint |

All parts are Anchored, Massless, CanCollide/CanQuery/CanTouch false, collision group `InkwaveVisual`.

---

## 8. Admin test path (shop comes later)

Two new commands. Each is one ModuleScript in `AdminService.Commands`, with `give.lua` as the model.

| Command | Aliases | Group / Order | Args | Does |
|---|---|---|---|---|
| `crate` | `givecrate` | Data / 437 | Players (`Guards.MaxTargets(1, 50)`), Choice `Street Paint · Neon Arcade · Cosmic Vault · all three`, Number 1–100 (presets 1, 5, 10, 25) | Adds crates to the profile, `RequestSave`, replies "Gave 10 × Cosmic Vault Crate to LiamBorn". In Studio it notes that the Studio store was written |
| `craterig` | `forcerarity` | Data / 438 | Choice tier (Common…Mythic), Number 1–10 | **Your own** next N rolls come out at that tier. Session-only, logged in `logs`. It exists to test every reveal; it never applies to anyone else |

Test flow (video `crates_admin.mp4`):
1. Press `\` and run `crate` → `me` → `Cosmic Vault` → `10`.
2. Open the crates panel → **OPEN ×10**.
3. For a Mythic: `craterig Mythic 1` first.

`stats` should also list the crate counts.

---

## 9. Before crates are ever sold (Roblox rules)

When crates are bought with Robux, or with Gems bought with Robux, they are **paid random items**:
- Show the odds of every tier and every item **before** the purchase. The VIEW screen already does this.
- Check `PolicyService:GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted`. Where it's true, hide or disable paid crates and offer fixed-content bundles instead.
- If coins can ever be bought, coin crates count as paid too. Simplest: keep coins earn-only and make Gems the premium currency.
- No trading until `IsPaidItemTradingAllowed` is checked.

Price ideas, to set when the shop is built: Street Paint 1,500 coins, Neon Arcade 3,000, Cosmic Vault 6,000 or Gems.

---

## 10. Build order

| Milestone | Contents | Specs / checks |
|---|---|---|
| **M1 Config + data** | `CrateConfig` (crates, odds, pools, dupe coins, pity), Mythic in `Rarity`, 36 catalog skins (Crate field, ShopKeys + auto-unlock exclusions), schema bump (`Crates`, `CratePity`, `CrateLog`) | Odds sum to 100; every pool skin exists; every tier with odds > 0 has a skin; ItemCatalog / BundleCatalog / Migrations goldens |
| **M2 Server** | `CrateRoll` (+ pity, rig), `CrateService:Open` (validate, busy lock, location rule, atomic grant, positions, broadcast, feed, late-join replay), `RequestOpenCrate` + validator, admin `crate` / `craterig` | 100k seeded rolls within tolerance; pity forces; a failed save spends nothing; Contracts 8→9, RemoteFuzz, NoClientDamage, admin Catalog |
| **M3 Show** | `CrateModels.Demo` placeholder + the 3 looks, `CrateShow` (timeline, layout, effect ladder, LOD, phase cleanup), `CrateController` | Edit-mode preview through a DevBridge `CratePreview` command; PreRender timing log |
| **M4 Opener UI** | `CratePanel` (counts, VIEW odds, OPEN ×1/×N), slam, edge burst, results strip, feed pill, lobby plate + K key | UIKit specs, CrossPlatform touch layout |
| **M5 Skin art** | `WeaponSkins` looks for all 36 (paint → pattern → material → painted), then `SkinFx` animated looks + skin VFX (Epic+ sparkle, Legendary trail, Mythic kill burst) | `SkinLook.spec` |
| **M6 Live checks** | Studio "Clients and Servers" test with **2 players**: player 2 sees player 1's drop and open; ×10; `craterig Mythic`; lobby pedestal; network ≤ 10 KB/s (BudgetLive) | Playtest notes |

---

## 11. Decisions for you

| # | Question | Recommendation |
|---|---|---|
| **D1** | Where can crates be opened? | **A:** your own spawn area in a round (others see) + your lobby pedestal (only you). A shared lobby plaza is a separate, bigger project |
| D2 | "Crate" or "Chest"? | **Crate** everywhere; the shop's NORMAL CHEST holder becomes CRATES |
| **D3** | Mythic tier? | **Add it** (gold, 6 stars, shared with Titles), with a small chance in all three crates (0.2 / 0.5 / 1 %) |
| D4 | Duplicates | **Coins** by tier (100 → 10,000); Ink Shards later if wanted |
| D5 | Pity | **Yes:** Epic+ every 10, Legendary+ every 60, per crate type |
| D6 | Rarity tease while charging | **Yes:** the seam glow climbs to the real tier on the last thump |
| D7 | ×10 timing | **All open together**, best one gets the slam; the results strip lists all |
| D8 | How to open in a match | **K** + "Crates [K]" hint, only in your spawn; lobby plate in the lobby |
| D9 | First content wave | All 3 crates with Common–Epic looks first; Legendary / Mythic animated looks in M5 |
| D10 | "VFX included" on skins | **Yes:** Epic+ sparkle, Legendary+ tinted shot trail, Mythic own kill burst |
| D11 | Admin commands | `crate` (+ `givecrate`) and `craterig` (+ `forcerarity`) |
| D12 | Schema version | The next free one after Titles (v8), or one combined migration if both ship together |

---

## 12. Risks and gotchas
- **Others only see crates in rounds.** That is the main limit of today's lobby (§2).
- `ShopKeys()` and `Ownership.isAutoUnlocked` would leak crate skins into the shop or give them away. Both need the `Crate` exclusion.
- `MaxInventoryItems = 200`: 36 skins + weapons + titles fit, but count them before adding more crates.
- Spec pins that change: ItemCatalog skins list, BundleCatalog tier count, UIKit Contracts `#names`, admin Catalog, Migrations goldens.
- Pattern and animated textures must be **our own art** (the 2026-10-09 IP review found re-uploaded pack textures once).
- Studio playtests write crates and skins to the Studio profile store (`InkwaveProfiles_Studio`), not live profiles.
- Code lives in Studio and InkSync/Rojo can overwrite Studio-only edits. Keep local copies + CHANGES.md under `reference/skin_crates/code/`.

---

## 13. Files here

| Path | What |
|---|---|
| `PLAN.md` | This plan |
| `media/crates_*.mp4` | Preview videos (1080p) |
| `page/` | Shareable page source + 720p copies |
| `preview/` | three.js renderer: `src/data.js` (crates, odds, pools), `crate.js` (placeholder models), `session.js` (timeline + layout), `fx.js`, `gun.js`, `skins.js`, `ui.js`, `scenes.js` |
| `tools/` | `record.mjs` (headless Chrome → frames), `render_all.sh`, `mp4` / `web720` encoders, `framegrab` / `sheet` for reference videos, `checksheet.sh` |
| `refs/` | Reference recording + contact sheets |

To re-render:
1. Start the server: `cd preview && python3 -m http.server 8863 --bind 127.0.0.1`.
2. Run `tools/render_all.sh [scene…]`. It takes about 1–3 min per video.

---

## 14. Koi Crate: its own opening (added 2026-10-12; approved and LIVE in WIP the same day — build/CHANGES.md)

You sent the model you want this crate to use (`koi/KoiCrate.rbxm`, from Downloads). This crate gets its own opening,
different from the other crates. Inspiration: the same reference clip (§0). **Nothing is built yet.** It waits for your
review of this section and the videos below.

**Videos** (`media/`). They use your real model: its meshes and texture were pulled from Studio, and they open on the
lobby plate, where crates open now.

| File | Shows |
|---|---|
| `crates_koi_anatomy.mp4` | How your model comes apart: Body, Lid and Latch, with the two hinges |
| `crates_koi_closeup.mp4` | The whole opening up close, with the step names along the bottom (Legendary) |
| `crates_koi_lobby.mp4` | What you see opening one in the lobby (Legendary) |
| `crates_koi_x5.mp4` | Five at once, with the results strip |

### 14.1 The model (read from the .rbxm)

| Part | Size (studs) | Where it sits (crate frame, front = latch side) | Pivot (already in the file) | Mesh |
|---|---|---|---|---|
| `Body` | 8.26 × 2.31 × 3.54 | Bottom of the crate | Bottom centre | `rbxassetid://109515799064889` |
| `Lid` | 8.18 × 1.00 × 3.43 | On top, with a lip that overlaps the body by about 0.4 | **Bottom edge at the back**: the hinge line | `rbxassetid://78835740148847` |
| `Latch` | 0.80 × 1.36 × 0.26 | Centre of the front face, across the lid/body seam | **Bottom edge**: a hasp that flips down | `rbxassetid://127009770155275` |

- All three parts share one texture, `rbxassetid://120227398629058`: a dark navy atlas with white panels, red lamps
  and painted koi.
- The meshes are authored at about 100 units and scaled down (ScaleFactor 0.083).
- The file has no PrimaryPart, and its parts are **unanchored with collisions on**. The import has to fix both (§14.5).
- The crate is long and low: 8.3 studs wide, about 2.4× the placeholder crates. The show scales it per opening:
  - 0.78 for one crate;
  - 0.62 for 2–3;
  - about 0.55 for 4–10, laid out on wider arcs.

**Why this opening:** the lid's and the latch's pivots already sit exactly on hinge lines. So the crate opens like a real
chest: the latch flips down, then the lid swings back on its rear hinge. No rigging is needed. Both are anchored parts
turned around their pivots every frame.

### 14.2 How it opens (one crate; seconds from StartAt)

| Step | Time | What happens | Different from the other crates |
|---|---|---|---|
| Marker | 0.00 | A red ring tightens on the landing spot | Red instead of the crate colour |
| Drop | 0.10–0.75 | The crate falls about 32 studs, heavier (0.65 s) and with **no tumble**. It turns a quarter turn so the latch ends up facing the opener. Red streak behind it | Others spin and tumble |
| Land | 0.75 | Squash and a short heavy hop. **The lid bounces up about 8° and slams shut, and the latch rattles.** Navy and red ink splat, plus **three ripple rings** (pearl, red, pearl), like a koi pond | Others bounce sideways |
| Charge | 1.35–3.35 | Builds over 2 s with 3 thumps. **On each thump the lid cracks open, 7° / 11° / 17°, and light leaks out of the gap.** The light climbs white, then up to Rare, then to the real rarity. The red lamps glow brighter | Others: the seam glows on a closed crate |
| Unlock | 3.35 | **The latch flips down about 110° on its bottom hinge** with a small bounce. Gold sparks and a flash; small camera kick for the opener | New step |
| Open | 3.55 | **The lid swings back on its rear hinge** to 117°, then settles at 106°. Burst, ring and beam in the rarity colour, plus sparkles and confetti by rarity (§5.4 ladder). **Two koi spirits** (one red, one pearl) leap out of the chest, circle up around the gun, then dart up and fade (1.9 s) | Others: the lid blasts off |
| Reveal | 3.67 | **The gun rises out of the open chest.** It starts lying along the chest's length, tilts up and spins once to face you. The card pops 0.3 s later | Others: rises straight up |
| Hold | to 7.2 (Legendary+: 8.2) | Beam, sparkles, the gun bobbing | Same |
| Collect | 7.2 | The gun flies into the opener. **The lid slams shut and the latch snaps back up** | Others: the lid is gone |
| Sink | 7.8–8.6 | **The crate sinks into the floor through three ripple rings** and pearl sparkles. Everything is gone by about 8.9 s | Others: melt into their splat |

A single Koi opening takes about 9 s (10 s for Legendary or better), roughly 1 s longer than the other crates.
OPEN ×N works the same way: every latch pops and every lid swings together, the best one gets the slam text, and the
results strip lists everything.

**From the reference clip:**
- **Kept:**
  - the crate drops in from above, right in front of you;
  - a quick, snappy open;
  - the card above the crate in the rarity colour.
- **Changed:**
  - a heavy landing with no tumble, because it's a long chest;
  - a hinged lid instead of flaps;
  - the clip's ~3.5 s of waiting becomes a 2 s charge with the lid chattering and light leaking.

### 14.3 What's inside (proposal, decision K1)

The **Koi Garden** collection, 12 new skins (placeholder looks until each gets its own model and VFX):

| Rarity | Skins |
|---|---|
| Common | Ink Pistol River Stone, Ink Shotgun Bamboo, Ink AK Rice Paper, Ink RPG Ink Wash |
| Uncommon | Ink Burst Rifle Cherry Blossom, Ink Sniper Tide, Ink Pistol Paper Lantern |
| Rare | Ink AK Tide Pool, Ink Shotgun Lotus |
| Epic | Ink Sniper Golden Carp |
| Legendary | Ink AK Koi Pond, Ink Burst Rifle Dragon Gate |

- Odds: 35 / 30 / 18 / 11 / 6 (Common to Legendary), the same as the Cosmic Vault.
- No Mythic, because it has no Mythic skin (your rule).
- Value: 5,000, so a duplicate refunds 2,500.

The bundle's Koi AK and Koi Pistol stay bundle-only, because premium skins must be sold by their bundle.

### 14.4 Roblox notes

- **Lamp glow:** Roblox has no emissive textures, so the texture's red lamps can't light up by themselves. Two parts carry the light leak:
  - a thin Neon **Seam** strip, just under the lid line, in the tier colour;
  - a **PointLight** inside the chest.

  The lamp pulse in the videos is optional. It would need small Neon dots placed on the texture's lamp spots.
- **Koi spirits:** for each fish, a small head part on a moving attachment pulls a tapering `Trail` (red, or pearl with red patches), plus a soft glow. That's 2 Trails per crate, the cheapest smooth option. Lite LOD skips them.
- **Budget:** the model is 3 MeshParts (about 10,900 triangles in all). The Koi extras add about 40 instances per crate; ×10 Full stays near 600.

### 14.5 Build plan (after your approval)

1. **Model:**
   - put your model at `ReplicatedStorage.CrateModels.KoiCrate`. You drag `KoiCrate.rbxm` in, or I rebuild it from the same mesh and texture ids (tested: they load in Studio);
   - set PrimaryPart = Body;
   - make every part Anchored, CanCollide / CanQuery / CanTouch off, Massless, collision group `InkwaveVisual`;
   - **keep the Lid and Latch pivots** (they are the hinges);
   - add a `Seam` strip, a `RevealAt` attachment and a `GlowLight`.
2. **Config:** a new `KoiCrate` entry in `CrateConfig` with `Style = "Koi"`, accent red, Value, Odds, the 12 skins, and their
   ItemCatalog entries and placeholder looks (as for the other 36).
3. **Timing:** `CrateMath.times(count, best, style)`. The Koi style is a fall of 0.65, a charge of 2.0, an unlock of 0.2,
   a hold of 3.6 / 4.6, a slam of 0.28 and a sink of 0.8. The server's busy lock uses the same function.
4. **Show:**
   - a new style module `Client.Crates.Styles.Koi`: lid and latch angles, hops, sink, ripples, latch sparks, koi spirits;
   - `CrateShow` picks the style from `CrateConfig.ById[id].Style`. The current animation becomes `Styles.Default`, unchanged;
   - layout scale per count, and wider arcs for the Koi crate.
5. **Admin:** `crate` and `opencrate` get "Koi Crate" in their crate lists (they read CrateConfig).
6. **Specs:**
   - the Koi config;
   - style timings;
   - pivots: lid angle 0 at rest and about 1.85 open, latch 0 and about −1.95;
   - every part anchored with collisions off;
   - the instance budget;
   - cleanup.
7. **Live check:** a lobby playtest of ×1 and ×5 Koi openings plus a Legendary via `craterig`, with the same capture
   recipe as before (AlwaysOnTop-free cards).

### 14.6 Decisions for you (Koi Crate)

| # | Question | Recommendation |
|---|---|---|
| K1 | What's inside? | The 12-skin **Koi Garden** collection above |
| K2 | Odds | 35 / 30 / 18 / 11 / 6 (like Cosmic Vault) |
| K3 | Value (duplicate refund = half) | 5,000 → 2,500 refund |
| K4 | Mythic? | None now (no Mythic skin). Add a "Spirit Koi" Mythic later if you want one |
| K5 | Koi spirits leaping out | Yes |
| K6 | Ending | The lid slams shut and the crate sinks into a ripple (the other crates melt) |
| K7 | Import | I rebuild the model from your mesh and texture ids (no file transfer needed) |
