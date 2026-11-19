# WEAPONS (Weapon Loadout) — code map (read-only research, 2026-11-17)

Every element of the user's Figma **WEAPONS** screen (NewInkShot 2214:918 › GROUP "Teleporting" 2214:919; board history in
`reference/weapon_loadout_screen/NOTES.md`) mapped to the live InkShot code of the WIP place. Nothing was edited and Studio was
not touched: local mirrors only. It updates `reference/final_weapons/code_map/CODE_MAP.md` (correct on 2026-11-04); changes
since then are marked **(since 11-04)**. The Figma's names, numbers, stats and description are the reference game's
placeholders (NOTES.md "Placeholders").

Status: ✅ live (exists and works today) · 🆕 small client work (data exists, needs UI wiring) · 🔧 needs a new system (new
data, server or remote work). Citations are `SHORT:line`; short names → files in **Sources used** at the end.

**Code state used:** the whole-place dump of **2026-11-14 02:36Z** (all 1,987 scripts, checksum-named, path → file in
`status_0236Z.tsv`), plus the only two later scripts on this screen's path: EquipController + EquipViewV5 from
`audit-lobby-ui/after_r7/` (their checksums 3935595456 / 2056581855 are the LIVE ones in the final pass of ~05:10Z,
`audit_cleanup/lead/compare_final2.txt`), plus EquipViewV5's 11-14 card-texture accent edit (no local copy; 61,385 B).
Nothing in `reference/` dated after 11-14 is Studio code (11-15..17 folders are Figma boards). Not the live state:
`audit_cleanup/dead_code/test_dump/` (older copies, e.g. WeaponsScreenFinal 151,257 B vs live 154,521 B).

---

## 1. Loadout tabs "1 2 3 4"

| What | Live code | Default · range | Status |
|---|---|---|---|
| A saved set of 4 | `IC:464` LoadoutCount = 4; profile `Loadouts[1..4]` = { Primary, Secondary, Utility, Special, Skins = {[slot] = SkinId}, Random? } (`PS:14-15, 155-162, 248`); a new profile gets 4 × StarterLoadout AK / Pistol / Grenade / Tidal Slam (`IC:429-434`, `PS:408-424, 443-463`) | exactly 4 | ✅ |
| Which one is active | `PS:16, 249` SelectedLoadout (reconcile clamps, `PS:1264`); client `PA:56-57` Loadouts / Selected; player attribute LoadoutIndex (`ISV:32`) | 1 · 1..4 | ✅ |
| Switch | `RequestSelectLoadout { Index }` (`RS:205`; `RM:99` burst 5 at 2/s) → `ISV:159-162` → `INV:295, 390-400`, Notify LoadoutResult { Action "Select" }; also drops waiting Equip-frame slots (`INV:307-308, 1125`). Client `LC:911-938` selectLoadout (0.5 s spacing `LC:141`) = `actions.SelectLoadout` (`LC:2774`) | — | ✅ server + action · 🆕 tabs |
| Save | `RequestSaveLoadout { Index, Primary, Secondary, Utility, Special, Skins, Random }` (`RS:196-204`; `RM:98` burst 4 at 1/s) → `INV:261, 377-387` (`INVA:160` validateSlots: ids → slots → ownership → skins). Client `editLoadout` / `flushSaves` `LC:941-968` (SAVE_DELAY 0.35 s, OVERLAY_TIME 4 s, `LC:139-143`) | — | ✅ |

**Nothing on screen switches the 4 loadouts today.** The live Weapons binder never calls `actions.SelectLoadout` (only the
retired 10-13 V1 binder had loadout pips, `LC:71-74`), and GameLoadout has no quick loadouts ("V3 has no quick loadouts",
`EC:1076-1079`; V5 keys 1-4 open slots, `EC:78-80`). So a profile stays on the loadout it last selected (1 for every new
player; only pre-10-17 builds' pips / quick loadouts could change it).

## 2. Three thumbnails = the loadout's slots

| What | Live code | Status |
|---|---|---|
| Slots of a loadout | Primary / Secondary / Utility (`IC:79, 141, 463`) + `Special` = the ABILITY (key X, `KB:8-10`). The live Weapons tabs read them as PRIMARY / SECONDARY / UTILITY / ABILITY (`WFM:25-26`) | ✅ 4 slots |
| Utility rule | holds the Ink Grenade (a throwable, thrown with G from the ink tank) **or** the Ink RPG (a gun held in slot 3); `SubWeaponId` = a throwable utility or "" (`WSV:93`, `WSL:7-11, 170`): a loadout with the RPG has no grenade | ✅ |
| Melee (the Figma's bat) | not a slot: one fixed Quick Melee on F, 70 dmg, 2.6 studs, 0.9 s (`BC:208-214`, `KB:280`); the 11-14 line-up plan D2 ★A keeps it a move (`weapons_lineup/PLAN.md:374-378`) | 🔧 if melee becomes a slot |
| In-match hotbar | 3 gun cards GunSlots Slot1-3, keys 1 / 2 / 3, pad D-pad arrows (badge hidden on touch) (`GHC:9-27`); plus G (grenade / slot-3 cooldown card), X special, F melee, R reload, V inspect (`KB:8-10, 277-289`) | ✅ |

The Figma draws 3 thumbnails (rifle, pistol, bat); the game's loadout has 4 (Primary, Secondary, Utility, Ability) and the
3rd is Utility, not melee.

## 3. "PRIMARY" list (rows, check, padlocks)

| Slot | Id | Name (`IC:331-344`) | Rarity (`IC:165-175`) | Price, coins (`IC:147-155` = `BC:276-281`) | Owned from start |
|---|---|---|---|---|---|
| Primary | InkAK | Ink AK | Common | 0 (starter) | ✅ |
| Primary | InkBurstRifle | Ink Burst Rifle | Uncommon | 1,500 | — |
| Primary | InkShotgun | Ink Shotgun | Rare | 2,000 | — |
| Primary | InkSniper | Ink Sniper | Epic | 3,000 | — |
| Secondary | InkPistol | Ink Pistol | Common | 0 (starter) | ✅ |
| Utility | InkGrenade | Ink Grenade | Common | 0 (starter) | ✅ |
| Utility | InkRPG | Ink RPG | **Legendary** | 3,500 | — |
| Ability | TidalSlam / InkTempest | Tidal Slam / Ink Tempest | Rare / Epic | — (owned by level 1, never stored) | ✅ |
| Ability | Soon1 / Soon2 | "Rain Cloud" / "Splash" (`WM:32`, `WFM:546`) | dark SOON card | — | placeholders |

- Starters granted on first load: `IC:461` StarterItems; owning = a copy in `Inventory.Items` (`WM:95-108`). Hidden INKWAVE guns
  (SwellRoller, TidebucketSlosher, GyreSplatling) are never listed (`IC:215-219`).
- List order today: owned first, then price, then rarity, then shop order, SOON last (`WFM:263-296`); `Item.Locked` = not owned
  (`WFM:241-261`). The Figma puts a **Rocket Launcher in PRIMARY**: our RPG is a Utility (slot 3) item.
- Buying ✅: one press → `actions.Buy` twice (ShopModel's arm + send, `WSF:2910-2946`) → `LC:986-1019` (1 s spacing) →
  `RequestPurchaseItem { ItemId, SkinId? }` (`RS:215`; `RM:103` burst 3 at 1/s) → `ISV:163-169` → `INV:858`; refusals
  `INVA:72, 482-517` (UnknownItem, UnknownSkin, NotForSale, AlreadyOwned, ItemNotOwned, InsufficientFunds; + NotLoaded, Busy,
  PriceChanged, UpdateFailed); answer Notify PurchaseResult (`LC:1175-1195`, texts `LC:1142-1149`). Guns cost **coins only**
  (profile `Currency`, cap 1,000,000,000, `PGC:95`). **(since 11-04)** Gems exist (`PS:78-80, 266`, view `PA:71`) but buy
  only Shop offers; coin and gem packs are Robux products (`SHC:235-245`).
- Rarity colours ✅: `IR:79-85` Color (one ink per tier): Common (222,226,234), Uncommon (62,232,102), Rare (44,170,255), Epic
  (196,40,255), Legendary (255,176,0). `IR:62-68` name Gradient left/mid/right: Common FFFFFF/9C9C9C/E0E0E0, Uncommon
  70FF91/00BC2C/70FF91, Rare 6EFFF3/0095FF/6EFFF3, Epic FF00EE/9900FF/FF00EE, Legendary FFEA00/FF8000/FFEA00. Price fallback
  `IR:45-50`. Live card colours Plate / Face / Accent (`WFM:45-52`): Common 4d4d4d/e9e9e9/d1d1d1, Uncommon 44be5a/01f511/b1f1b5,
  Rare 4467be/0192f5/b1d7f1, Epic 7844be/bc01f5/e2b1f1, Legendary c58c3c/f58f01/f1d6b1, Soon 3a3a3a/5b5b5b/8c8c8c. Skins keep
  their own `Rar:30-34` (1-5 stars; Legendary coral (232,96,104)). No Mythic for items.
- Green check on the equipped row: data `Item.InLoadout` (owned and in the selected loadout, `WFM:259`) exists; the live screen
  never draws it. 🆕

## 4. Weapon info panel

| Element | Live code | Status |
|---|---|---|
| Name | `DisplayName` (`IC:331-344`; `WFM:199-201`); short "SNIPER" form `WFM:528-530` | ✅ |
| One-line description | `CAT:43-90` (six guns, 1-2 lines + Difficulty 1-5) and `CAT:97-104` (grenade), via `CAT:177-203` `Catalog.weapon(id).Description`. Read by the Test Range HUD (`RNG:992-999` → `RNGH:32, 456-464`), not by the Weapons screen. Abilities have none. Written against pre-11-03 numbers (`CAT:40-42`): Burst "five hits splat" (now 36 dmg → 6 hits) and Pistol "seven body" (now 35 → 6) are stale | 🆕 (texts: copy fix) |
| Level ring "0", "40 / 100" | **No weapon level or weapon XP.** Closest: all-time `WeaponKills[itemId]` (`PS:26, 255`; counted `MM:3236-3238`, specials included `MM:39`; added at match end `PR:19-20, 276-284`; client `PA:65`). Kills-derived "Lvl" = 1 + floor(kills / 5), max 50 (`WFM:29-30, 165-172`; computed, not drawn since the 11-08 frame). Passive mastery 10 / 50 / 150 kills (`BC:269-272`, `PC:47-48`) → `WM:281-302` "38 / 50 kills" / MAXED + fraction. Player Level 1..100, XP to next = 800 + 350 × L (`PGC:7, 52-55`) is not per weapon. The ring's "0" can't come from `Model.level` (starts at 1) | 🆕 (kills / mastery) · 🔧 (real weapon XP) |
| Stat rows | below | DAMAGE ✅ · RANGE ✅ · FIRE RATE ✅ · AMMO 🆕 · RELOAD TIME 🆕 |

**Ink tank + magazines both exist ✅** (wave H): shots spend rounds, not ink; a reload draws `InkPerRound` × missing rounds from
the tank (`WC:27-29`); tank `InkMax` 100 ink, refill 9 ink/s standing after 0.9 s, 42 ink/s swimming (`BC:30-33`); auto-reload
0.2 s after the last round, the gun in hand tops up 0.5 s after you stop firing (`BC:28-29`, `WC:157-162`); Reload = R (`KB:279`).

| Item (`BC` / `WC` lines) | DAMAGE (HP) | AMMO: magazine (rounds a full tank refills; ink / round) | RANGE (studs) | FIRE RATE (RPM) | RELOAD TIME (s) |
|---|---|---|---|---|---|
| Ink AK (`BC:40-58`, `WC:190-202`) | 34 (head 60) | 30 (100; 1) | 64 | 600 | 1.6 |
| Ink Burst Rifle (`BC:61-81`, `WC:504-517`) | 36 ×3-round burst (head 63) | 24 (80; 1.25) | 77 | 409 | 1.8 |
| Ink Shotgun (`BC:84-108`, `WC:443-458`) | 21 ×8 pellets (head 25 ×8; full to 13, ×0.4 at 36) | 6 (20; 5) | 36 | 133 | 2.2 |
| Ink Sniper (`BC:111-126`, `WC:378-390`) | 120 full charge, 30-75 tap (head 210) | 5 (16; 6) | 138 (tap 56) | 60 (0.65 charge + 0.35 bolt) | 2.4 |
| Ink Pistol (`BC:129-147`, `WC:245-258`) | 35 (head 61) | 12 (66; 1.5) | 59 | 400 | 1.1 |
| Ink RPG (`BC:150-164`, `WC:562-575`) | 140 direct + blast 80 → 25, r 10 (direct victim takes both, `ARCH:16-17, 63-67`) | 1 (4; 25) | 98 (`BCA:181-190`) | 43 — the live screen shows **COOLDOWN 8 s** instead (`WFM:361-375`) | 2.0 |
| Ink Grenade (`BC:167-176`) | 140 → 40, r 12 (full inside 2) | 50 ink a throw (2 per full tank) | throw speed 72 (no range) | cooldown 10 s | — (fuse 0.95 s) |

- Live screen rows (`WFM:58-83`, from `LM:180-185` via `WST`): DPS, DAMAGE, HEADSHOT, FIRE RATE · RPM, RANGE · STUDS, FIRE MODE
  (utility / ability rows differ). DPS today: AK 340, Burst 245.5, Shotgun 373.3, Sniper 120, Pistol 233.3, RPG 17.5 sustained.
- AMMO: `WST:13, 153-164` already builds "magazine | reserve" (e.g. "30 | 100"; grenade "2 / tank") for the old shop card;
  the Final screen doesn't show it. RELOAD TIME: `WC` `Magazine.ReloadTime` per gun; no row anywhere today.
- Passives change these (Quick Mag reload ×0.85, Deep Mag +6, Extended Clip +4, Fast Pump ×0.85, Hot Loader ×0.85…,
  `BC:224-268`); `WM.stats(id, ctx, passiveIds)` applies them if the plan wants modded values.
- Abilities: Tidal Slam 220 → 60 (kill radius 8, ring 16), cooldown 20 s; Ink Tempest 76 /s, r 13.6, 6.5 s, cooldown 16 s;
  spawn lock 5 s (`BC:179-205`); no ammo / range / reload.

## 5. EQUIPPED button + check

- **Today there is no Equip anywhere on the Weapons screen** (user 2026-10-29: "There is not going to be any Equip button; the
  loadout is picked when a player joins a match"; the bought toast still says "pick it in your loadout when you join a match",
  `WFM:544, 557-558`). The Figma's EQUIPPED reverses that pick: say so with the date and keep it behind a switch.
- What equipping means in code: a spawn equips the Equip frame's waiting slots if any (`RequestEquipLoadout`, memory only,
  cleared at match end / by a select, `INV:1122-1150`), else `Loadouts[SelectedLoadout]`, Random rolled, skins dressed
  (`INV:1157-1178`; `ISV:38-39` "the saved loadout is a preference").
- GameLoadout (`UI.EquipScreen` Version "GameLoadout", EquipViewV5, `EV5:1-33`), the picker at join / prematch / every respawn:
  every pick is also saved into the SELECTED loadout (`EC:14-16, 43-47, 67-70, 78`), the lock sends `RequestEquipLoadout`
  (`RS:207-214`; `RM:102`; `EC:36-37, 63-64`). It starts **blank at join and prematch** (`EC:806-809`; module attribute
  `BlankJoin = true` at 02:36Z) and **from the selected loadout after a death** (`EM:436, 490`; carried edits win). Lists
  owned items only (`EC:411-416`; gui `ShowLocked = false`).
- Wiring for a lobby EQUIP exists: `actions.Equip(itemId, skinId?)` = `LC:2754-2770` `edit` (a special → `LR:186` withSpecial,
  a gun → `LR:165` withItem into `data.Selected`) → editLoadout → RequestSaveLoadout. The live binder calls it only as a skin
  fallback (`WSF:2563-2566`). 🆕
- Consequence the plan must handle: an EQUIPPED pick in the lobby first shows in a match **after the first death**, because
  join / prematch open blank; `BlankJoin = false` (existing rollback attribute on EquipController) would pre-fill them.

## 6. Bottom buttons SKINS · CHARMS · WRAPS

- **SKINS ✅.** Worn per gun: profile `SkinByGun` (`PS:71-74, 265`) + each loadout slot's skin. `RequestWearSkin { ItemId,
  SkinId }` (`RS:248`; `RM:110` burst 4 at 1/s) → `ISV:180-183` → `INV:1004` → `SKW:12-17` apply (SkinByGun + every saved slot
  holding the gun), `SKW:16-17` dress at spawn. Client `actions.WearSkin` queued 1 / s, latest wins (`LC:2807-2819`, send
  `LC:2465`). Live screen: EDIT → skins view in the same grid (`WSF:3190-3202`, title "<GUN> SKINS" `WSF:2772`), order Default,
  owned rarest first, locked rarest first with where it drops (`WFM:431-466`), stars `WFM:55`.
- Skins per gun (50 = 48 crate `CC:110-194` + 2 Koi `IC:192-200`; Common / Uncommon / Rare / Epic / Legendary):
  AK 4/2/2/0/4 + Koi = 13 (14 looks with Default) · Pistol 4/3/1/1/0 + Koi = 10 (11) · Burst 1/3/0/1/2 = 7 (8) ·
  Shotgun 4/0/4/0/0 = 8 (9) · Sniper 1/3/0/2/2 = 8 (9) · RPG 2/1/1/0/0 = 4 (5) · Grenade 0 (Default only) · abilities none.
- **(since 11-04)** Skin sources: crates (duplicate refunds 50 %, `CC:67`); the Shop's daily deals (all 48 crate skins are
  Robux products, 3 a UTC day, `SHC:18-21, 247+`); the KOI SKIN BUNDLE (`BUN:53`, ProductId 3730873410 `BUN:60-61`).
- Looks are placeholders: two-colour recolours of the gun's `Ivory` / `Dark` MeshParts, optional SurfaceAppearance and a
  `Decor` folder of parts posed on the gun (`SKL:7-21`).
- **CHARMS 🔧** — no item kind, profile field, remote or renderer. Only a dead "CHARMS … soon" button in the retired
  WeaponShopScreenV1 (`WeaponShopScreenV1.lua:25, 147`). Closest hook: SkinLook's `Decor` parts.
- **WRAPS 🔧** — none ("camo" = only the skin "Pixel Camo"; "sticker" = only the Shop's −30 % sticker). A wrap is what a skin
  look already does (colour / material / texture on Ivory + Dark); wearing both needs a second per-gun field.

## 7. Close X · "WEAPONS" title · Server Status

- Close: live = BACK top-left (`BackBtn`, `WSF:379-382`) + Backspace / pad B (`IRT:35`) → `HandleBack` (`WSF:4289`) → M12 fold
  (`WSF:3013-3050`) → `actions.Back` → dispatch Back (`LC:2839-2841`). An X top-right is the same path on another button 🆕
  (precedent: Inventory's red X #F34949, `IVI:7-9`).
- Title: live text "CUSTOMIZATION", rolled in (`WSF:830, 2703, 2716, 3996`); phones drop it (`WFL:15-16`). "WEAPONS" 🆕.
- Server Status 🆕: the lobby's row (`HC:18-23`, Screen.Status) lives on the Lobby screen, which hides while a Menu screen shows
  (Menu layer is exclusive, `SP:75`). Reusable module `SST` (`SST:1-30`, `new({ Root, Motion?, Country?, Live? })` `SST:258`):
  region = ReplicatedStorage attribute `ServerRegion` (no server sets it → your country, LocalizationService `HC:2163`), ping =
  `GetNetworkPing` × 1000 every 1 s, FPS averaged over 1 s, "Version " .. `game.PlaceVersion` .. Root attribute `VersionSuffix`
  (" (BETA)"); grey #C9CBCF 55 %, FPS green #1FB24A 75 %; FPS ≥ 50 green / 30-49 yellow / < 30 red; ping < 150 grey / < 250
  yellow / red; phones ping + FPS only, ×1.5. (Newest copy: `audit-hud-ui/after/` 18,821 B, live; differs only in a Position
  offset at its L431-437.)

## 8. 3-D weapon in the centre

✅ `LS` LoadoutStage on the board's `Stage` (`WSF:351`), made `Calm`, Layout { Fit "Side", Heading −12°, Sway 0 }
(`WSF:1130-1133`): WeaponPreview in a ViewportFrame (drag / stick spin) for guns and the grenade, a 2-D icon for abilities
(`LS:9-24`); skin drawn by SkinLook. Shows the **worn** skin: SkinByGun, else the selected loadout's slot skin, else Default
(`WMM:344-357` via `WFM:443-445`; the picked skin in the skins view, `WSF:2185-2213`). The Figma's gun is a 3-D model in the
room behind the panels (NOTES "not UI"); the only client 3-D rooms today are the showroom (`Showroom.Scene` Origin
CFrame(0, 3000, 0)) and the Test Range hall.

## 9. Live features this frame does not draw (where they go is a plan decision)

| Feature (live since) | Code | Remote / data |
|---|---|---|
| FAVORITE: white + splat while on, hidden on locked guns, 3 s optimistic hold (11-08) | `WSF:2265, 3203-3218`; `WFM:533-536`; `LC:2821-2825` queued 1 / s | `RequestSetFavorite { ItemId, On }` `RS:251`, `RM:113`; `INV:1053, 1082`; profile Favorites (instance ids, `PS:18, 251`), max 50 `DC:147`. A flag only: no sort or filter |
| EDIT = skins view; a gun with only passives opens PASSIVES (11-08) | `WSF:3190-3202, 2750` | RequestWearSkin |
| PREVIEW → Test Range (11-04/08): client-only hall, walk, real numbers, dummies 12 / 25 / 50 + strafer at 35 (200 HP), G, X, 1-3, T reset, DPS meter; HUD shows name, rarity pill, WEAPON / UTILITY / ABILITY, description, FAVORITE, EDIT | `WSF:2972-3010` → `LC:2828-2838` → Showroom.tryOutBundle → `RNG:1-31` (`Showroom.TryOutScene = "Range"`); HUD `GunPreviewScreen.Range.Firing` (Menu 44) | none (range kills never count) |
| BUY = yellow tilted price splat with coin + price, locked only, one press, "Not enough coins" (11-10) | `WSF:1348, 1425, 2910-2946`; `WFM:508-524` | RequestPurchaseItem |
| PASSIVES pop-up: 3 per gun, 2 on, tiers at 10 / 50 / 150 kills | `WSF:2823, 2890`; `WFM:471-501` | `RequestSetPassives` `RS:226-229`, `RM:106`, `INV:920`; profile `PS:47-53, 260` |
| Rarity cards: sunburst / checker texture + corner accent, Epic sheen, Legendary shine (11-08/10) | `WFM:45-52, 159-163`; `WMo:220-224`; Client.UI.CardShine | — |
| Kills count, tabs + tab splats, coins / gems pills ("+" = Soon), NEW badges | `WSF:347-350, 318-330, 377-378, 1219-1220, 2398`; `LC:536, 628` SetCurrency | RequestMarkSeen |

## 10. Screen plumbing

- ScreenGui `StarterGui.UI.WeaponsScreen` = Menu 40 + Order 1 = **DisplayOrder 41**, Transition Pop, UiOpen / UiClose,
  **OpenWipe = true** (`SP:75, 84-85, 97`). Attributes at 02:36Z: `Design = "Final"`, `FinalV2 = true`, `FinalV3 = true`,
  `Version = "LoadoutV2"`, 1920 × 1080. FinalV3 is only the 11-10 swap script's guard (`final_weapons/build_v3/lead/swap.lua`),
  no code reads it.
- Dispatcher `WSD:83-106`: `Final` frame + Design == "Final" → WeaponsScreenFinal; else `Minimal` (MinimalStyle) → WeaponsScreenMin;
  else V2 / V1. Rollbacks: `Design = "Minimal"` (no code change); `build_v3/lead/rollback.lua` (the 11-08 frame); parked
  `Drafts.WeaponsScreen_FinalV1` (11-04) and `_FinalV2` (11-08). Binder API LobbyController relies on (`WSF:8-13`): new(gui,
  ctx, actions) → Refresh / PlayIntro / SetCategory / CycleTab / Select / GetSelection / SetCurrency / Step / Notice /
  SetInkColor / HandleBack / GetDefault / Inspect / Destroy, `.Preview`. ctx and actions: `LC:2741-2752, 2771-2842`.
- Open: lobby hotbar LOADOUT tab → `actions.Open("Loadouts")` (`HP:1649-1653`) → `LF:102-107` Loadouts = "WeaponsScreen";
  `UiScreens:Show` options Transition / Duration / Exclusive / Select / Sound / Wipe / OnPresent / **OnReveal** (`USC:98-106`);
  the lobby passes `OnReveal = PlayIntro` (`LC:641-648`). PlayIntro opens on PRIMARY with the loadout's Primary selected
  (`WSF:3985, 4002-4008`).
- Input: lobby keys via ContextActionService at **3050** (`LC:138, 2337-2344`; `IRT:33-40`: Back Backspace / B, TabPrev Q / LB,
  TabNext E / RB → `CycleTab` `LC:2294-2295`, Skin R / Y, Settings K / Start); bundle card 3060 (`LC:149`); GameLoadout
  "InkEquipFrame" and the settings panel's Back at **3100** (`EC:675-676`); InputController 3000. The Weapons binder itself
  uses UserInputService (pad X = EDIT, Y = PREVIEW, arrows = cards, `WSF:3422-3446`), GuiService.SelectedObject links
  (`WSF:3404-3418`) and console glyph spots LB / RB / Y / X / B (`WSF:3467-3473`).
- Touch / devices: `WFL:8-35` modes Desktop / Wide / Console (×0.92 title-safe) / Tablet / Phone (Unit = min(H / 507, W / 901)),
  edge pins, text ≥ 14 pt, buttons ≥ 44 pt, FitLine labels through Client.UI.UiScale.
- Ink: kit `Client.UI.InkSplat` = pure curves (land / dry / punch / burst / drops / drop), `layer`, `Spray.new(layer):Launch /
  Step / Clear`, Presets Splat / Panel / Stamp / Dot / Wipe, `TimeScale = 4` (`INK:1-26, 31, 38-44`). The Press / Dot / Close
  verbs are per-screen wrappers: Weapons `Motion.ink` Track / Land / Click / Dry / Spray / Close at Size 0.6 (`WMo:30-36, 229`);
  `IVI:23` Press, `:842` Dot, `:938` Close; `SHI:26` Press, Stamp, Dry, Dot, Deny, Gift.
- Sounds `FX:112-125`: UiHover, UiClick, UiConfirm, UiBack, UiError, UiDrip, UiOpen, UiClose, UiSplatIn, UiSplatClear,
  UiVoteTick, UiVoteLock (the Weapons binder plays UiConfirm / UiError itself).
- Effect switches: Weapons = module fields `WMo:220-224` InkFx, Textures, CornerSplats, RaritySheen, LegendaryShine (nil = on,
  `WMo:15-16`; code, not attributes). Shop v2 = `SHM:289-305` defaults overridden by a **gui attribute of the same name**
  (`ShopMotion.switch`, `SHM:396-404`: InkFx, InkSize 0.6, InkTimeScale 4, Textures, CornerSplats, ClickSplatSide "Left",
  SelectSplat…). The newest screens use the attribute pattern.

## Facts the plan must respect

1. EQUIPPED, the check and the 1-4 tabs reverse the user's 10-29 "no Equip button" pick; state it with the date, keep it switchable.
2. GameLoadout saves every pick into the selected loadout and opens blank at join / prematch (`BlankJoin = true`): a lobby
   choice only reaches the respawn frame unless that attribute changes.
3. Loadouts have 4 slots (Primary, Secondary, Utility, Ability); melee is a fixed F move; the RPG is Utility, not Primary.
4. Specials are owned by level (never bought or stored); guns cost coins only; gems never buy guns.
5. No weapon XP / level exists: the ring needs kills (Lvl = 1 + kills ÷ 5, or mastery 10 / 50 / 150) or a new 🔧 system.
6. AMMO and RELOAD TIME are real config numbers (magazines + ink tank); the user switched the match HUD's ammo count off on
   10-07 (memory owner-picks-in-plans), so this screen would be the only place they show.
7. Descriptions exist for the 7 arsenal items only; two are stale; abilities have none.
8. Charms and wraps do not exist (🔧: catalog, profile field, remote, renderer, spec counts).
9. Reuse `UI.WeaponsScreen` (DisplayOrder 41) with a new Design value: a new ScreenGui makes 28 registered screens (pinned 27 by
   `CT:346`); a new remote breaks the 19-validator pin (`CT:81`) and needs a RemoteFuzz template.
10. LobbyController has 195 top-level `local` lines (limit 200; its comments still say 194): new state goes in tables.
11. Keep the binder API and every live rule the frame drops (FAVORITE, EDIT, PREVIEW, BUY, PASSIVES) placed or explicitly retired.
12. Nothing here is published; the Weapons frame of 11-10 and GameLoadout of 11-08/14 are WIP-only.

## Sources used

Unless noted, files are in `reference/audit_cleanup/dead_code/dump/src/` (place snapshot **2026-11-14 02:36Z**; file = `s<checksum>_<bytes>.lua`).

| Short | Module | File / path | Date |
|---|---|---|---|
| IC / BC / BCA / WC | Shared.Config ItemCatalog / BalanceConfig / .Apply / WeaponConfig | s3298159306_24790 / s1070565920_11910 / s933277232_12636 / s3220521057_36297 | 11-14 02:36Z |
| IR / Rar / PC / PGC | ItemRarity / Rarity / PassiveConfig / ProgressionConfig | s3791178021_6192 / s391595829_1497 / s4224283783_7445 / s70132331_4975 | 11-14 02:36Z |
| CC / BUN / SHC | CrateConfig / BundleCatalog / ShopCatalog | s2791116758_15361 / s1444949806_4557 / s1543888602_38969 | 11-14 02:36Z |
| RS / RM / KB / SKL / WSL | RequestSchemas / Remotes / Input.KeyBinds / Weapons.SkinLook / Weapons.WeaponSlots | s2034445109_12642 / s1139142280_17365 / s48962823_30164 / s3168613807_10819 / s3250433720_8547 | 11-14 02:36Z |
| PS / DC | DataService.ProfileSchema / DataConfig | s2726941604_87974 / s2757981315_8990 | 11-14 02:36Z |
| ISV / INV / INVA / SKW | InventoryService / .Inventory / .Arsenal / .SkinWear | s2732733958_16321 / s4272111688_46473 / s3712205008_22164 / s2801214525_5036 | 11-14 02:36Z |
| WSV / ARCH / MM / PR | WeaponService / its Archetypes.Blaster / MatchService.MatchMachine / ProgressionService.Progression | s404289208_112041 / s3766831618_4975 / s1565827525_153298 / s2628811643_17020 | 11-14 02:36Z |
| LC / LF / IRT / PA / LR | LobbyController / LobbyFlow / InputRouting / ProfileAdapter / LoadoutRules | s3045770531_148224 / s1317661359_19401 / s1160459010_4416 / s1339792004_17802 / s3631138867_9644 | 11-14 02:36Z |
| WSD / WSF / WFM / WMo / WFL | Screens.WeaponsScreen / Screens.WeaponsScreenFinal / WeaponsFinalModel / WeaponsMotion / WeaponsFinalLayout | s2792608574_4594 / s3738170033_154521 / s1272470093_23491 / s866248651_39838 / s3647200382_52554 | 11-14 02:36Z |
| WM / WMM / LM / WST / LS | WeaponsModel / WeaponsMinModel / LoadoutModel / WeaponStats / LoadoutStage | s2756377520_26302 / s1589986178_27697 / s2839124231_37260 / s1223190851_7658 / s1867253271_34951 | 11-14 02:36Z |
| RNG / RNGH / HP / HC | Showroom.Range / .Range.Hud / LobbyScreen.HudPolished / .HudCorner | s206704828_57095 / s3293280454_33646 / s2898045874_117133 / s2084974259_95626 | 11-14 02:36Z |
| CAT / GHC / SST | UIController.Catalog / MatchHud GameplayHUDNew.Cards / .ServerStatus | s3542973649_12191 / s1570574898_58857 / s991531194_18617 (newer: `audit_cleanup/audit-hud-ui/after/…ServerStatus.lua`, 18,821 B) | 11-14 |
| USC / SP / INK / FX | UiScreens / .ScreenPolicy / Client.UI.InkSplat / Client.UI.UiFx | s3569715094_30785 / s2929453656_12632 / s477999377_16924 / s1964745552_53977 | 11-14 02:36Z |
| SHM / SHI / IVI / EM / CT | ShopPage.ShopMotion / .ShopInk / InventoryController.InventoryInk / EquipController.EquipModel / Tests.UIKit.Contracts.spec | s1104634749_24338 / s1626869771_73388 / s3941180375_43885 / s229263143_31192 / s2367758726_25510 | 11-14 02:36Z |
| EC / EV5 | EquipController / EquipViewV5 | `reference/audit_cleanup/audit-lobby-ui/after_r7/StarterPlayer…EquipController(.EquipViewV5).lua` (67,649 B / 60,813 B; live at ~05:10Z) | 11-13 21:27 local |
| — | path → file table; ScreenGui / module attributes | `audit_cleanup/dead_code/status_0236Z.tsv`; `audit_cleanup/dead_code/dump/extras.json` + `tree.json` | 11-14 02:36Z |
| — | later edits and records | `game_loadout/new_cards/CHANGES.md` (11-14); `final_weapons/build_v2/lead/CHANGES.md`, `build_v2/favorite/CHANGES.md` (11-08); `final_weapons/build_v3/lead/CHANGES.md` + `swap.lua` (11-10); `audit_cleanup/lead/CHANGES.md`, `compare_final2.txt` (11-14) | 11-08..14 |
| — | plans / Figma | `weapons_lineup/PLAN.md` (11-13, not built); `weapon_loadout_screen/NOTES.md` (11-16/17); previous map `final_weapons/code_map/CODE_MAP.md` (11-04) | 11-04..17 |
