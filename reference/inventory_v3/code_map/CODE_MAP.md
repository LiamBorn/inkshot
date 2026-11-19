# INVENTORY v3 (Inventory · Emotes board) — code map (read-only research, 2026-11-17)

Every element of the user's new Figma Inventory (InkShot page, board "Inventory · Emotes" `2170:225`, 1920 × 1080, and the
user's restyled copy in the "Teleporting" board `2194:274` / Group 551 `2194:449`; `reference/inventory_emotes_screen/NOTES.md`)
mapped to the live code of the WIP place. The frame's card names and texts (DEFAULT DANCE, RATDANCE, 6-7, "the classic")
are the reference game's placeholders. Nothing was edited and Studio was not touched: local mirrors only. Builds on
`reference/final_inventory_v2/source/CODEMAP.md` (11-11, written BEFORE the Pages build) and the Pages build records
`reference/final_inventory_v2/build/{lead,data,binder,import}/CHANGES.md` (11-11/12); changes since the 11-11 map are
marked **(since 11-11)**.

Status: ✅ live (exists and works today) · 🆕 small client work (the data / API exists, needs UI wiring) · 🔧 needs a new
system (catalog + profile field + remote + renderer). Citations are `SHORT:line`; short names → files in **Sources used**.

**Code state used:** the whole-place dump of **2026-11-14 02:36Z** (`reference/audit_cleanup/dead_code/dump/src/`, 1,905
sources named `s<checksum>_<bytes>.lua`, path → file in `dead_code/status_0236Z.tsv`, ScreenGui / module attributes in
`dump/extras.json`), plus the three later live copies on this screen's path: EmoteController (26,098 B / 437627022) and
EmoteWheel (14,049 / 1109528424) from `audit_cleanup/audit-lobby-ui/after_r7/` (pushed 11-14 04:4xZ, touch hit areas only),
and ShotVfxConfig (51,724 / 3802055315) from `own_textures/after/` (04:49Z, texture ids only). `audit_cleanup/lead/
compare_final2.txt` (11-14 ~05:01Z) has InventoryController 4190780433 and LobbyController 3045770531 live = the dump.
Nothing in `reference/` dated after 11-14 is Studio code (the 11-15..17 folders are Figma boards and plans); Studio after
11-14 was not read. The live Inventory (Look "Pages") is **WIP only, not published**.

---

## Facts that change the plan

1. **EMOTES exist only as a match wheel.** 6 fixed procedural emotes (Wave, Cheer, **Dance**, Point, Laugh, Salute; no
   animation ids), every player has all six, opened with B / hold d-pad down / touch EMOTE only while deployed in a live
   match (`EC:46-64`, `EC:218-233`). No ownership, no "equipped", no rarity, no pictures, no profile field, nothing in any
   catalog. → listing the six + a local preview is 🆕; owned / locked / EQUIP / UNEQUIP emotes are 🔧.
2. **EFFECTS: nothing a player can own or equip exists.** The death goo burst, the coin drop and the MVP show are one look
   for everyone; "Kill effects" exist only as "soon" buttons in retired screens and plan text. → the whole tab is 🔧.
3. **NAME TAG = Titles** (the 10-12 "name tags" feature was renamed Titles that day): 23 titles + Developer, owned in
   `OwnedCosmetics`, worn = `EquippedTitle`, EQUIP live through `RequestEquipTitle` **(since 11-11, live 11-12)**. Shown over
   heads in matches, in the TAB leaderboard rows and over lobby walkers.
4. **UNEQUIP is server-ready, client-blocked.** The servers take a title off with `TitleId = ""` and a skin with
   `SkinId = "Default"`, but today's Inventory sends neither: `Flow.equipPlan` refuses "" and an EQUIPPED button is a dark
   state that takes no press (`FL:784-786`, `ISP:4415-4417`). → 🆕 client only.
5. **No SKINS tab, but the live Inventory lists skins.** The Pages look (D2, the user's 11-11 pick "everything owned")
   lists up to 50 skins with INSPECT / EQUIP. The frame's tabs (ALL · CRATES · EFFECTS · EMOTES · NAME TAG) have no
   SKINS, and the Weapons screen already has its own skins view. Dropping skins from the Inventory (or keeping them in ALL
   only) reverses D2: state it with the date, keep it switchable (memory owner-picks-in-plans).
6. **Consumables have no tab** (2× XP Boost, 2× Coin Boost, Quest Reroll, with USE ×N and running boost timers): ALL only,
   or inside CRATES — a plan decision.
7. **Locked cards are new.** The Inventory has only ever listed owned things. Catalogs to draw locked cards from exist for
   crates (4), consumables (3), titles (24, but only 2 have an in-game source) and skins (50, with their source line);
   emotes have nothing to lock (all owned) and effects have nothing at all.
8. **The live screen hides the 3-D lobby.** The Pages frame has a full-screen opaque `Background` (#FF5C5C + pattern)
   over the world; the lobby camera holds still under a menu. An avatar dancing in the room needs a see-through centre,
   camera framing and a local `DisplayPuppet:SetEmote`; others would NOT see it (EmoteService refuses emotes outside a match).
9. **Scroll + tabs replace pages.** The live look (11-12) turns pages (5 × 3 = 15 on PC, wrap, ‹ › pager, Q / E + LB / RB,
   wheel one page per notch, swipe). The frame's 3-per-row scrolling grid with category tabs reverses the 11-11 pick
   (pages had themselves replaced the 11-04 row scroll). Q / E + LB / RB already reach the Inventory: today they turn
   pages, tomorrow they can switch tabs (`IRT:73-76`, `LC:2296-2297`, `ISP:5144-5149`).
10. **Crate odds must stay on screen.** CONTENTS (each skin's chance + owned) came back on the crate pop-up on 11-12 by the
    user's decision via the audit (D5: crates are sold for gems = paid random items), reversing the 11-11 removal
    (`IMo:422-425`). The new right panel needs a place for it.
11. **Live features the frame drops** (keep, place or retire each explicitly): coins + gems pills with "+" → Shop packs,
    BACK bottom-left (the frame's X top-right can call the same Back), the pager, INSPECT (skin try-out room) / PREVIEW
    (title), x1 / x5 / max amounts, the count splat on every card, the Legendary shine every 2 s, the one-time NEW shine +
    RequestMarkSeen, the optimistic EQUIP roll, the CONTENTS odds.
12. **Pins:** reuse `StarterGui.UI.InventoryScreen` with a new `Look` value (a new ScreenGui = 28 against the pin of 27,
    `CT:346`); a new c2s remote breaks the 19-validator pin (`CT:81`) and needs Types.Net + a RemoteFuzz template; any new
    top-level profile field (emote slots, effects) = schema v15 → v16 + a migration step (`PS:87-89`, `MIG:83`);
    LobbyController sits at 195 of Luau's 200 top-level locals.

---

## 1. CRATES tab

| Element | Live code | Default · range | Status |
|---|---|---|---|
| Crate kinds | `CC:111-194`: **StreetPaint** "Street Paint Crate" (Value 1,500, Rarity Common, Accent #C6FF3D / #FF4FA3) · **NeonArcade** (3,000, Uncommon, #2EF2FF / #FF38D1) · **CosmicVault** (6,000, Epic, #FFD166 / #8A5CFF) · **KoiCrate** "Koi Crate" (5,000, Legendary, #FF3B3B / #FFF3E2, Style "Koi" = the user's chest model). 12 skins each (4 C / 3 U / 2 R / 1 E / 2 L) | 4 kinds | ✅ |
| Picture | `Icon` per crate, uploaded art (`CC:58`, 115 / 135 / 155 / 177; Koi = rbxassetid://84947905280829, the user's) | — | ✅ |
| Rarity / card colour **(since 11-11)** | `CC:59` crate `Rarity` (audit 11-12) → card Face / Plate pair (`IM:1134-1168`). The Pages model keeps its own copy `IM:1433-1441` PagesRarity (same values today); the binder's fallback reads CrateConfig (`ISP:440-453`) | Common / Uncommon / Epic / Legendary | ✅ |
| Owned count | profile `Crates = { [CrateId] = count }` (v8, `PS:39-44, 258`) → view (`PS:2083`, known ids only) → `FL:354-404` readView | 0..999 each (`CC:69`) | ✅ |
| Sources | Missions track tier 12 Street Paint, 19 Koi (`MEC:85, 92`); Shop v2 gem offers NeonArcade 300 / CosmicVault 600 gems (= Value / 10, `SHC:225-228`; paid random items, PolicyService-gated, `SHC:46, 80`); admin `crate` (≤ 100 a call, `CC:70`) | — | ✅ |
| OPEN | pop-up amounts x1 / x5 (once 5 owned) / your max ≤ 10, never one you can't use (`IM:1259` finalAmounts; switch `IMo:223` HideUnusable) → `actions.Open(id, n)` → `IC:584` RequestOpen (refuses Busy / NotInLobby / NotEnough before sending) → **`RequestOpenCrate { CrateId, Count 1..10 }`** (`RM:116`, burst 2 at 0.67 / s; `RS:238`) → CrateService: lobby only, reasons Unknown / NotInLobby / BadCount / NotEnough / Busy / Error, Notify CrateResult (+ Balance) (`CS:24-35`) | ×1..×10 (`CC:68`) | ✅ (one big OPEN button = 🆕) |
| After OPEN | `IC:188` CrateHandoff "Auto" → "Frame" (`CrateController:1076` FrameAvailable): CrateOpenScreen (Menu −2 = DisplayOrder 38, `SP:110`) shows the cards over the blurred lobby; Done → the Inventory comes back without a wipe, the pop-up open on that crate, the count punched (`IC:61-70`; `ISP:4895` _startReturn, `4976` PunchCount). Duplicate refund = Value × 0.5: 750 / 1,500 / 3,000 / 2,500 coins (`CC:67`) | — | ✅ keep the return hook |
| Odds / CONTENTS **(since 11-11)** | `CC:116, 136, 156, 178` tier odds (52/27/13/6/2 · 45/28/15/8/4 · 35/30/18/11/6 · 35/30/18/11/6); `CC.finalOdds` one row per skin (`CC:23-28, 303`); pop-up rows from `IM:1306` finalTiers ("8.75% each · 1/4 owned"); **`IMo:425` Pages.Contents = true** (audit D5, 11-12: reverses the user's 11-11 removal on purpose); spec Audit/Lobby/CrateOdds | 5 tier rows | ✅ (🆕 placing it) |
| Card order | `IM:361-425` items(): crates NEW first (session-only, Flow tracker), then Value high → low (Cosmic 6,000, Koi 5,000, Neon 3,000, Street 1,500), then SortOrder; then consumables by Order | — | ✅ |
| Tab filter | precedents: the V1 look's tabs `IM:143` { All, Crate, Consumable } + `IM:427` visible(items, tab) + `ISV1:1497` SetTab; Lobby Minimal "Crates / Consumables" tabs on Q / E, LB / RB (`ISMin:52-57, 278`). The Pages binder's `SetTab` is a no-op (`ISP:5141`) | — | 🆕 |
| Consumables (no tab in the frame) | profile `Consumables` + `Boosts` (v10, `PS:54-60, 262-263`); `CnC:57-61` XpBoost / CoinBoost (×2 for 30 min a use, `CnC:50-51` cap 600 min, multiplier 2) and QuestReroll; all `Rarity = "Rare"` (Blue card); `Desc` sentences + short card lines (`IM:1215-1244`); uploaded icons | 0..999 each (`CnC:48`) | ✅ |
| USE | `actions.Use` → `IC:970` RequestUse (refuses skins / titles, `FL:775`) → **`RequestUseItem { ItemId, Slot? }`** (`RM:117`, burst 3 at 1 / s) → ConsumableService (`CnS:9-20`); ×N = 3 at once then 1.05 s apart (`ISP:133-134`); a boost's amounts stop at its 10 h cap; Quest Reroll x1 only (`IM:1246-1278`) | — | ✅ |
| Consumable sources | weekly quest slots 1 / 2 / 3 (`CnC:94`); Missions tiers 3, 5, 8, 14 (`MEC:76, 78, 81, 87`); Shop v2 Quest Reroll ×5 for 250 gems (`SHC:229`); admin `item` | — | ✅ |

## 2. EFFECTS tab — 🔧

| What exists | Live code | Ownable / equippable? |
|---|---|---|
| Death goo burst | `FXC:707-725` playDeathBurst → recipe "DeathBurst" (`FXC:711`) → `ShotVfx:GooBurst` (`SV:1902`) preset `GooBursts.Death` (`SVC:969-970`; the other presets are CrateOpen / CrateFirework, `SVC:1001, 1028`); killer's ink + a third in the victim's (`FXC:739`); the same for everyone | no |
| Coin drop | `FXController.CoinDrop` (`CD:1-27`): the killer's coins fountain, bounce, magnet in; FXConfig.CoinDrop | no |
| MVP / victory | MatchEndShow's MVP Victory emote and Top-3 clips (`MES:242, 645-648`); KidPoser Victory / Defeat (`KP:12, 40`) | no |
| "Kill effects" | "soon" buttons in retired screens only (`LES:70` "Kill effects", `WSV1:148`); plan text: the 10-12 Mythic skins' kill effects (`skin_crates/PLAN.md:169, 186, 203`, shipped as plain Legendary recolours `CC:129, 149, 169`) and "Kill effects and icons come later" (`weapons_redesign/PLAN.md:224`) | not built |
| Data | no effect field or entry in ProfileSchema, ItemCatalog, ShopCatalog, CrateConfig, BundleCatalog (0 matches); no Settings option | — |
| Placeholder cosmetics | `ICat:347-354` 8 old INKWAVE cosmetics (Hair / Hat / Eyes / Outfit, 3 start-owned) sit in OwnedCosmetics; no screen or renderer uses them. Not effects | leave out |

**A 🔧 EFFECTS system needs:** (1) a catalog (`EffectConfig`: Id, DisplayName, Rarity, Kind = Kill / Death / Win…, the look
= a `ShotVfxConfig.GooBursts` preset or an FX recipe, a preview); (2) ownership: an ItemCatalog cosmetic Slot "Effect" in
OwnedCosmetics like titles (excluded from `OWN:65-73` isAutoUnlocked, or price-0 effects become free) **and** the worn
one(s) in a new top-level field → schema v16 + a migration step; (3) `RequestEquipEffect` (Remotes c2s, RequestSchemas
validator → `CT:81` 19 → 20, Types.Net, RemoteFuzz template `RF:58`, a name the NoClientDamage rule allows) handled by a
service that publishes a Player / Combatant attribute like TitleId (`TCore:26-29`); (4) the renderer: `FXC:707`
playDeathBurst would read the KILLER's effect (today it only gets colours); (5) a source (crates, Shop, Missions).

## 3. EMOTES tab

| Element | Live code | Default · range | Status |
|---|---|---|---|
| The emotes | `EC:46-53` Wave 2.4 s · Cheer 2.2 · **Dance 4.8** · Point 1.8 · Laugh 2.6 · Salute 2.2, in wheel order (slot i = index i) | 6, fixed | ✅ |
| Animation | procedural poses, **no animation ids**: EmotePoser (`EP:3-13`; Dance `EP:76-77`: hips sway and twist, knees bounce, arms punch) as one more KidPoser layer (`KP:12, 40`) on every puppet: `CVC:1932` SetEmote → `PA:969-974` (restarts its clock); eases in 0.2 / out 0.25 s (`EC:72-73, 193-201`) | — | ✅ |
| "DEFAULT DANCE" | = our "Dance" (index 3); names are plain strings (`EC:19`) | — | ✅ (name 🆕) |
| The wheel | EmoteController + EmoteWheel: runtime ScreenGui "EmoteWheel", DisplayOrder 12, hub + 6 options on an ellipse, names only, no pictures (`EW:3-13`; `EC:82-122`); B (keyboard, `KB:291-296`), hold d-pad down, touch EMOTE; keys 1-6 at CAS **3120** (`EC:121`) | — | ✅ |
| When it plays | deployed, alive, kid form on the ground, phase Intro / Playing / FinalPhase, 1 s apart (`EC:62-68, 218-233`; `ECtl:8-11`); ends on move, fire, hit, death, squid… (`ECtl:27-31`). **Never in the lobby** | — | ✅ match only |
| Request | `RequestEmote { Index 0..6 }` (`RM:131`, burst 4 at 2 / s) → EmoteService (its validator is local, NOT in RequestSchemas: `ES:5-8, 51, 218-221`) → Player attributes Emote / EmoteAt (`EC:57-60`); every client plays it (`ECtl:21-23`) | — | ✅ |
| Owned / equipped | none: no profile field (ProfileSchema 0 matches), no ItemCatalog / Shop / Crate entry, every player has all six; RequestEmote's Index = position in `EC.Emotes` | — | 🔧 |
| Rarity / description / picture | none in EmoteConfig | — | 🆕 data fields (or 🔧 with a catalog) |
| Rollback switches | attribute `Enabled = true` on EmoteController and on EmoteService (extras.json) | — | ✅ |

- **Local preview of the selected emote (🆕):** `DisplayPuppet:SetEmote(kind)` exists (`CVC:157, 2079`; `DisplayOptions.Emote`
  `CVC:143`). The poser plays once per SetEmote (weight 0 after Duration), so a loop re-sets it. Client-only: other players
  would not see it.
- **An emote other players see in the lobby (🔧):** EmoteConfig.Phases / the Deployed rule (`EC:64`, `EC:221-226`) and
  EmoteCore refuse it; LobbyWalk walkers don't read Emote / EmoteAt.
- **Owned emotes + EQUIP (🔧):** catalog entries (Id, Name, Rarity, Description, a poser — or an AnimationId player, which
  does not exist: everything is procedural), ownership (OwnedCosmetics Slot "Emote" or a new field), the equipped wheel
  slots (new top-level field → v16 + step), `RequestEquipEmote` (pins above), and EmoteController / EmoteWheel / EmoteCore
  reading the slots instead of `EC.Emotes` order (RequestEmote's Index changes meaning; specs Hud/Emote, Foundation/Net,
  RemoteFuzz template `RF:313`). Note pad **B** is the lobby's Back (`IRT:35`): a lobby emote key can't be B on a pad.

## 4. NAME TAG tab (= Titles)

| Element | Live code | Default · range | Status |
|---|---|---|---|
| What it is | Titles: `TC:49-105` 23 titles (Set 1 Standard, Set 2 Showcase) + Developer (DevOnly). Rarities (`TC:24`): Common 1 · Rare 4 · Epic 6 · Legendary 8 · Mythic 4 · Developer 1 — **no Uncommon**. Placeholder coin prices by rarity, not sold yet (`TC:15-16, 38-46`). `TC:110` None = "" | 24 | ✅ |
| Owned | ItemCatalog cosmetics Slot "Title", Hidden (`ICat:313-327`) in `OwnedCosmetics` (cap 500, DataConfig MaxOwnedItems); never auto-unlocked (`OWN:65-73`); view → `FL:398` State.Titles (`FL:29-38`) | 0..23 (24 for developers) | ✅ |
| Worn | profile `EquippedTitle` (v7, "" = none, `PS:34-37, 257`) → view (`PS:2082`) → `FL:399`; published as Player / Combatant attribute TitleId (`TCore:26-29`) | "" | ✅ |
| EQUIP **(since 11-11)** | binder EQUIP (`ISP:4404-4436`) → `actions.Equip("Title", id)` → `IC:1093` RequestEquip → `FL:782-842` equipPlan → **`RequestEquipTitle { TitleId }`** (`RM:134`, burst 4 at 1 / s; `RS:166, 256`) → TitleService (`TS:26-27, 64, 169-172`) → `TCore:253-282` Equip, `404-416` EquipRequest → Notify EquipTitleResult (`IC:1130-1149`) | — | ✅ |
| UNEQUIP | server: `TitleId = ""` takes it off (`TCore:9, 13, 253-282`; `CT:152` accepts ""). Client: equipPlan refuses "" (`FL:784-786`), returns "Worn" for the worn one (`FL:819`), EQUIPPED takes no press (`ISP:4415-4417`) | — | 🆕 client |
| Developer caveat | a developer who takes the title off gets Developer back on the next load (`TCore:21-24`) | — | ✅ |
| Where shown | TitleController (`TCtl:7-11`): **over heads in matches** (OverheadTitles, BillboardGui sized in studs), **TAB leaderboard rows** (RowTitles), **over every lobby walker incl. your own** (LobbyTitle; a title replaces the plain lobby name tag, `LW:25-28`). Not on the lobby plate as a separate sign | — | ✅ |
| Card art | `TR:8, 30, 171` TitleRender Surface "Preview", live on the shown page; fonts warmed first (`ISP:3604` _warmTitles: 4 looks drew blank on first use) | — | ✅ |
| PREVIEW | client-only: the pop-up's ArtView shows the Overhead look ×1.3 for 3 s (`ISP:4384-4391`; `IMo:397-402`) | — | ✅ |
| Sources | Missions track tiers 10 Fresh Ink and 16 Tidal Wave (`MEC:83, 89`; already owned → coins); admin `title <id>` / `title none` | — | ✅ |
| NEW shine | "Title:<Id>" seen keys accepted (`PAS:19, 50, 152`) | — | ✅ |
| Card order | best rarity first (Developer 7 … Common 1, `IM:1450-1458`), then TitleConfig order (`IM:1574-1617`); titles carry no grant time | — | ✅ |

## 5. ALL tab

| What | Live code | Status |
|---|---|---|
| The Pages list (D2 / D3) | `IM:1495-1618` pagesCards: the stacks in items() order (§1) → skins newest first (AcquiredAt when every skin has one — the view carries none — else the copy's instance number "i<N>" = acquisition order, `IM:1523-1572`) → titles best rarity first (`IM:1574-1617`). Unknown ids skipped | ✅ |
| Card record | `IM:1415-1430` PageCard { Key "Crate:" / "Use:" / "Skin:" / "Title:" + id, Kind, Id, Count, Rarity (card), RarityText (keeps Mythic / Developer), Name, Subtitle ("Equipped" when worn), Equipped, New, SeenKey, Icon, ItemId, GunName, SkinId } | ✅ |
| NEW | stacks: session-only (count rose since join); skins / titles: key not in profile Seen; one-time CardShine then `actions.MarkNew` → RequestMarkSeen, 32 keys a request, 1.05 s apart (`IC:194, 1226`) | ✅ |
| Skins in the Inventory today | 50 possible (48 crate + 2 Robux Koi, one copy each, `ICat:192-212`); live ViewportFrames (`LobbyController.WeaponModels.icon`) only on the shown page (D23); pop-up INSPECT (try-out room: `IC:1151` → `LC:3527` OpenShowroom) + EQUIP (RequestWearSkin) | ✅ |
| Skins elsewhere | Weapons screen EDIT → "<GUN> SKINS" view (`WSF:2772`), worn with actions.WearSkin (`WSF:2563-2564`); lists owned **and locked** skins with their source line "KOI CRATE" / "TEST BUNDLE" (`WFM:430-466`) | ✅ |
| Size | today at most 4 crate stacks + 3 consumables + 50 skins + 23 titles = **80** (81 for a developer); + the 6 emotes = 86 (29 rows of 3) | — |
| Emotes / effects in ALL | not in any model | 🆕 (emotes) / 🔧 (effects) |

## 6. The action button (EQUIP / UNEQUIP / OPEN / USE)

| Card kind | Button today (Pages pop-up) | Remote / path | Status |
|---|---|---|---|
| Crate | x1 / x5 / max (+ CONTENTS) | `RequestOpenCrate` (§1) | ✅ |
| Consumable | Desc, then USE ×N | `RequestUseItem` (§1) | ✅ |
| Skin | INSPECT + EQUIP / EQUIPPED | EQUIP: `RequestWearSkin { ItemId = its gun, SkinId }` (`RM:110`, burst 4 at 1 / s; `RS:248`; `ISV:180-181` → `INV:975-1010`; `SKW:3-17` writes SkinByGun + every saved slot with that gun); answer Notify WearSkinResult | ✅ |
| Skin UNEQUIP | — | `SkinId = "Default"` "always fits" on the server (`SKW:3-10`, `RM:110`); client refuses (§4 row UNEQUIP) | 🆕 client |
| Title | PREVIEW + EQUIP / EQUIPPED | `RequestEquipTitle` (§4); UNEQUIP `TitleId = ""` | ✅ / 🆕 client |
| Emote | — | none | 🔧 |
| Effect | — | none | 🔧 |

EQUIP motion today (M19): optimistic — the label rolls EQUIP → EQUIPPED and the button darkens to #2E2E2E after 0.12 s
(`IMo:391-395, 435`), both cards' subtitles flip; EquipRefused rolls it back with a deny + notice (`ISP:4404-4472`,
`FL:835-866` texts); no answer in 8 s = the state decides (`ISP:135`). One press per card at a time (`IC:1107-1108`).

## 7. Item rarity per kind, and the five colours

| Kind | Field | Values today |
|---|---|---|
| Crate | `CC:59` Rarity **(since 11-11)** | StreetPaint Common · NeonArcade Uncommon · CosmicVault Epic · KoiCrate Legendary |
| Consumable | `CnC` Rarity **(since 11-11)** (`CnC:58-60`) | all three Rare |
| Skin | ItemCatalog.Skins Rarity (`ICat:192-212`, from `CC` for crate skins) | Common 16 · Uncommon 12 · Rare 8 · Epic 4 · Legendary 10 (no Mythic) |
| Title | `TC:24` | Common · Rare · Epic · Legendary · Mythic · Developer (Mythic + Developer drawn on the Legendary card, the text keeps the name: `IM:1465-1480`) |
| Weapon / ability | `ICat:165-175` RARITY (not listed in the Inventory) | AK C · Burst U · Shotgun R · Sniper E · Pistol C · Grenade C · RPG L · Tidal Slam R · Ink Tempest E |
| Emote / effect | none | — |

Colours (one set for every card in the game):
- **Card face / plate** (`IM:1134-1140` = `IMo:246-252` = WeaponsFinalModel.Colors): Common #E9E9E9 / #4D4D4D · Uncommon
  #01F511 / #44BE5A · Rare #0192F5 / #4467BE · Epic #BC01F5 / #7844BE · Legendary #F58F01 / #C58C3C. The Figma's gold
  "Legendary" selection outline #C58C3C = the Legendary plate.
- Name ink `IR:79-85` (Common (222,226,234), Uncommon (62,232,102), Rare (44,170,255), Epic (196,40,255), Legendary
  (255,176,0)); name gradients `IR:62-68`; skin stars `Rar:29-35` (Legendary coral (232,96,104)); `IM:163` MythicColor #FFC93D.
- Card art per rarity: template attributes `Body_<R>` / `Sel_<R>` on `Templates.Card` (`ISP:3172-3173`; import
  `tree.txt:110`); the Selected picture pops up on hover / focus (SelPose 0.85 → 1, 0.22 s Back Out, `IMo:346-352`).

## 8. Locked (not owned) items

| Kind | Where the full list comes from | Status |
|---|---|---|
| Today | the Inventory lists **owned only** (`IM:1495-1618` iterates the state's owned things; wells = empty slots, black 16 %, `IMo:440`, `ISP:2839-2865`) | — |
| Crates | `CrateConfig.List` (4); where to get them: Shop (Neon / Cosmic, gems), Missions (Street / Koi) | 🆕 |
| Consumables | `ConsumableConfig.List` (3); quests / Missions / Shop (Quest Reroll) | 🆕 |
| Skins | `ItemCatalog.Skins` (50) + crate / bundle; the Weapons model already builds locked skin rows with their source (`WFM:430-466`) | 🆕 (data ✅) |
| Titles | `TitleConfig.List` (24; hide Developer from non-developers, `TC:105`); only Fresh Ink and Tidal Wave have an in-game source, the other 21 would read "not available" | 🆕 |
| Emotes | nothing to lock: all six are everyone's | 🔧 (needs ownership) |
| Effects | nothing exists | 🔧 |
| Lock look precedents | Weapons cards `Item.Locked = not owned and not soon` (`WFM:232, 253`) with Card3's lock art (`WSF:1250-1251`); LoadoutStage greying + padlock drop (`LS:22-24`). The frame's own look: Tile 0.3, strip 0.6, black 72 % shade on top (NOTES.md "Locked") | ✅ precedents |

## 9. The avatar in the centre (the reference's emote preview)

| Option | Live code | Notes | Status |
|---|---|---|---|
| Your own lobby walker | `LW:8-14`: every lobby player is a CharacterVisualController **display puppet** walker on the shared plate (LobbyPlateConfig `Enabled = true`, `LPC:68-72`), Unarmed in the lobby (`LW:41-43`); `LW:1367` GetAvatar() → { Puppet … }; DisplayPuppet has `SetEmote` (`CVC:157, 2079`) | under a menu the Roblox camera holds still (`LW:58-59`); the Inventory keeps the avatar in the world (only the Shop / Weapons hide it, `LC:590-612`) but the Pages `Background` covers it (import `tree.txt:6-7`); others on the plate would see your walker but not a local emote; emote poses on an Unarmed puppet not checked | 🆕 (camera framing + transparent centre + local SetEmote) |
| ViewportFrame avatar | `CVC:136-152` DisplayOptions { CFrame, UserId, Emote, Unarmed, **Parent = a WorldModel works** } and `CVC:1277-1278` (puppets in a ViewportFrame's WorldModel step on their own root); precedent: the old code-built Locker menu (`LCK:5-6, 290, 579`, never opened in the live game, `UIM:91-92`) | stays inside the UI, no camera work; one more puppet to step | 🆕 |
| Weapon showroom room | `SRS:29` Scene.Origin = CFrame(0, 3000, 0), own lighting; `SRC:1-30` display puppet holding the gun, procedural Draw / Inspect / Reload; opened by `LC:3527` OpenShowroom (the Inventory's INSPECT); HUD GunPreviewScreen (Menu 4 = 44, `SP:101`) | takes the camera and the screen; built for guns | 🆕 (heavier) |
| Lobby pedestal | `LV:1-13`: LobbyView's pedestal shot (only without the plate) | fallback | ✅ (not the default) |
| LoadoutStage | `LS:1-24`: guns and the grenade in a ViewportFrame (WeaponPreview), abilities as icons | no avatar | — |
| "InspectRoom" | not found (searched every script path for Room / Inspect): INSPECT = the showroom above; the in-match V inspect is WeaponController.InspectGate / InspectThird | — | — |

## 10. Screen plumbing

| Element | Live code | Value | Status |
|---|---|---|---|
| ScreenGui | `StarterGui.UI.InventoryScreen`, attributes (extras.json): `Look = "Pages"`, `Version = "InventoryV2"` (stale), `PagesFigma = "1606:1144 FInalInventory (11-11 pages)"`, `FinalFigma`, `Figma = "797:159 Inventory"`, Design 1920 × 1080; frames Screen (V2) · Minimal · Final · **Pages** (`final_inventory_v2/source/CODEMAP.md` fact 1; lead CHANGES:95-96); its Scaler LocalScript is stripped at run time (status tsv) | — | ✅ |
| Dispatcher | `IS:43-64` designOf: Look "Pages" + a Pages frame + the InventoryScreenPages module → "Pages" (else "Final"); Look "Final" → Final; Minimal → Min; else V2 / V1. Rollback of Pages = `Look = "Final"` (`final_inventory_v2/build/lead/rollback.lua`). A new look = one more branch checked first | — | ✅ |
| Binder API | `ISP:16-28`: bind(gui, { Back, Open, Use, Seen, Equip, Inspect, Shop, MarkNew }) → SetState / PlayEntrance / Step / Reset / Destroy / GetDefault / Inspect / OpenCard / CloseCard / IsCardOpen / CardItem / HandleBack / SetTab (no-op) / CycleTab / Throw / PunchCount / Feedback / Refit / SetDevice / SetViewport / TurnPage / GoPage / Page / PageCount; actions `IC:1265-1294` | — | ✅ keep |
| DisplayOrder | Menu layer 40 (Exclusive, FreeCursor, Modal, `SP:75`) + Order 2 = **42**; Transition Pop; OpenSound UiOpen / CloseSound UiClose (`SP:85-86, 99`) | 42 | ✅ keep |
| Open wipe | `SP:99` OpenWipe = true; UiScreens.OpenWipe attributes Enabled true · Style "Full" · Speed 3 · Hold 0.1 (extras.json); plays because the Pages binder hides gui.Minimal (`ISP:9-12`, `USC:82, 543-544`); entrance at OnReveal (`USC:98-107`); spec UIKit.OpenWipe lists InventoryScreen (`OW:74`) | ~0.8 s click → open | ✅ |
| Open path | lobby hotbar INVENTORY (`HP:1655-1658`) → `actions.Open("Inventory")` → LobbyFlow `Inventory = "InventoryScreen"`, one level above the lobby (`LF:109, 325-327`; `IC:169`) | — | ✅ |
| Close / Back | binder BACK (`ISP:1354`) and pop-up X (`ISP:1362, 2021`) → `_back` M13 fold → actions.Back (`ISP:4584`) → `IC:1693` → LobbyController:Back. Keys: `LC:2253-2263` Back = UiBack sound, then `InventoryCall("CloseCard")` (crate frame, then pop-up), then `InventoryCall("HandleBack")`, then dispatch Back | Backspace / pad B | ✅ (X top-right = 🆕 wiring) |
| Lobby keys | ContextActionService "Inkwave.Lobby" at **3050** (`LC:137-138, 2337-2344`): Back Backspace / B, TabPrev Q / LB, TabNext E / RB, Skin R / Y, Settings K / Start (`IRT:33-40`); TabPrev / Next allowed on "Inventory" (`IRT:73-76`) → `LC:2296-2297` → `IC:1737-1743` → binder CycleTab = a page turn today (`ISP:5144-5149`). Others: bundle card 3060 (`LC:149`), settings Back 3100 (`LC:138`), InventoryPad X (INSPECT / CONTENTS) **3101** only while a pop-up shows (`IPad:9, 52`), the Pages wheel CAS High (`ISP:1440`), EmoteWheel 3120 (`EC:121`), InputController 3000 | — | ✅ |
| Contract pins | `CT:331-346` Keys.UiScreens = **27** screens (= the 27 non-draft ScreenGuis under StarterGui.UI); `CT:76-81` RequestSchemas validators = **19** (RequestEmote is not one: its validator is EmoteService's own); RemoteFuzz TEMPLATES (`RF:58`; Inventory ones `RF:285, 288, 291, 317`) | 27 / 19 | ✅ respect |
| LobbyController | **195** top-level `local` lines, one name each (its comments say 199 / 200 at `LC:249-250` and 194 / 200 at `LC:1663, 3147`); limit 200 ("Out of local registers") → new state in tables / module fields | 195 / 200 | ✅ respect |
| Profile schema | v15 (`PS:3`, `MIG:83`, audit 11-13); RULE: a new top-level field = a version bump + a migration step (`PS:87-89`) | v15 | ✅ respect |
| INVENTORY badge | computed (`FL:561`, `LC:3459-3480`) but LobbyScreen `Badges = false` (extras.json) | hidden | ✅ keep off |

## 11. Other building blocks for this screen

| Block | Live code | Notes |
|---|---|---|
| Sounds | `FX:112-125` UiHover, UiClick, UiConfirm, UiBack, UiError, UiDrip, UiOpen, UiClose, UiSplatIn, UiSplatClear, UiVoteTick, UiVoteLock; the binder wires every button through `UiFx.Button` (hover + click sounds by default, `ISP:1885-1934`) | ✅ |
| FitLine | `US:15, 32` UiScale.FitLine (one-line TextLabels with attribute FitLine re-fit to their box; UiScale.Attach does it live); `ISP:2367-2375` _fitLabels for previews | ✅ |
| InventoryMotion shape | `IMo:1-24`: `T` (the Final look's moments M1-M15), switches as module fields (InkFx, Textures, CornerSplats, ClickSplatSide "Left", SelectSplat "Click", PopFrom, HideUnusable, PopupDim, `IMo:216-224`), `C`, `Card` (5 pairs), helpers info / tween / ease / at / start / bump / lerp (`IMo:254-299`); `InventoryMotion.Pages` (`IMo:312-490`): `T` (Open, Hover, SelectPop, Turn, Arrow, Count, Reflow, Arrive, Equip, Preview, Shine), Turn / Wheel / Swipe / ArrowLight / PagerAlpha / PopupRow, switches Enabled · Wrap · PagerArrows · NewShine · CountOnAll · SelectPop · Contents · InkFx · Textures (`IMo:415-427`), `C` (Inspect #5AB2FF, Equip #49F365, Equipped #2E2E2E, EquippedText #49F365, `IMo:430-441`), RarityColor, robloxBackOut, relPage, fade | code switches, not gui attributes (Shop v2 uses gui attributes) |
| InventoryLayout modes | `IL:1-13, 272-282` mode(viewport, device) → **PC** 1920 × 1080 · **Wide** (> 16:9 + 0.01, edge pins) · **Console** (gamepad, board × 0.92) · **Tablet** (touch, short side ≥ 500 pt, canvas H 800, W ≥ 1067) · **Phone** (short side < 500, canvas 1097 × 507). `IL:617-680` pages(): PC 5 × 3 at K 1 (X0 439.4, Y0 148, steps 211.68 × 274.32), Tablet 5 × 2 at 0.9, Phone 5 × 1 at 0.95 (2-line names, no subtitles); `IL:774` pagesPopupRow. Row-scroll helpers from the Final look: clampScroll / scrollFor / bar (`IL:547-596`; used by `ISF:1747-1757, 2988-2999`, 6 px white 80 % bar) | ✅ (a 3-column scroll grid = 🆕 layout) |
| Ink / effects | InventoryInk (`IInk:1-30`: Press / Dot / Close on the InkSplat kit; a button's splat at its LEFT end, only on a click, in its own colour — the user's standing rule); InventoryFx (`IFx:381-711` Bump, Deny, Roll, CountUp, Gain, Spin, Soon) | ✅ |
| Shines | `CSh:1-15` CardShine: Legendary band 0.8 s pass every 2 s; a NEW card shines once (`IMo:405`, `ISP:5586-5597`) | ✅ |
| Gamepad | InventoryPad: reading-order NextSelection graph, the green focus ring, edge turns (`IPad`), pop-up X = INSPECT / PREVIEW | ✅ (rebuild for 3 columns) |
| Studio test data | `IC:51-56` DevBridge FakeData (+ Skins, SkinByGun, Titles, EquippedTitle, Seen, `FL:35-38`): fake-only things equip locally, no server writes | ✅ for previews |
| Specs to keep green | Tests.Inventory (19 modules: …Pages, PagesLead, ModelPages, Layout, Pad, Final…), Titles (12 + a Support helper), Crates (13), Audit/Lobby/CrateOdds, Hud/Emote, UIKit.Contracts / OpenWipe / UiScreens (unique DisplayOrders), Lobby.LobbyFlow (`LobbyFlow.spec:104`), QA RemoteFuzz | — |

## Sources used

Unless noted, files are in `reference/audit_cleanup/dead_code/dump/src/` (place snapshot **2026-11-14 02:36Z**; file =
`s<checksum>_<bytes>.lua`).

| Short | Module | File |
|---|---|---|
| EC / EP / KP / PA | Shared.Config.EmoteConfig / Characters.EmotePoser / .KidPoser / .PuppetAnimator | s2628413683_10396 / s1967981108_6527 / s1817689005_25336 / s1864422252_76942 |
| ECtl / EW | Client EmoteController / .EmoteWheel (live 11-14 04:4xZ) | `audit_cleanup/audit-lobby-ui/after_r7/StarterPlayer…EmoteController(.EmoteWheel).lua` (26,098 / 437627022; 14,049 / 1109528424) |
| ES | EmoteService | s2612329188_10566 |
| CVC / FXC / CD / SV | CharacterVisualController / FXController / FXController.CoinDrop / ProjectileRenderer.ShotVfx | s57079565_90334 / s3342032859_99782 / s912727646_28679 / s2886013098_88910 |
| SVC | Shared.Config.ShotVfxConfig (live 11-14 04:49Z) | `own_textures/after/ReplicatedStorage.Shared.Config.ShotVfxConfig.lua` (51,724 / 3802055315) |
| MES | UIController.MatchHud.MatchEndShow | s1888169900_72604 |
| TC / TS / TCore / TCtl / TR | TitleConfig / TitleService / .TitleCore / TitleController / Client.UI.Titles.TitleRender | s1838528262_4420 / s2216145772_10770 / s838423897_15356 / s3359938720_15810 / s4059064662_12536 |
| CC / CS / CnC / CnS | CrateConfig / CrateService / ConsumableConfig / ConsumableService | s2791116758_15361 / s2158420350_17878 / s3407865081_7373 / s1079489107_9428 |
| ICat / IR / Rar | ItemCatalog / ItemRarity / Rarity | s3298159306_24790 / s3791178021_6192 / s391595829_1497 |
| PS / MIG | DataService.ProfileSchema / .Migrations | s2726941604_87974 / s342142409_28635 |
| ISV / INV / OWN / PAS / SKW | InventoryService / .Inventory / .Ownership / .Passives / .SkinWear | s2732733958_16321 / s4272111688_46473 / s486157130_10429 / s344458292_9496 / s2801214525_5036 |
| RM / RS / KB | Networking.Remotes / .RequestSchemas / Input.KeyBinds | s1139142280_17365 / s2034445109_12642 / s48962823_30164 |
| IC / FL / IM / IMo / IL / IPad / IS | InventoryController / .Flow / .InventoryModel / .InventoryMotion / .InventoryLayout / .InventoryPad / .InventoryScreen | s4190780433_70364 / s1867194633_34790 / s3998252731_67389 / s74905198_28388 / s1325914743_32596 / s4003487640_33841 / s1249213015_4156 |
| ISP / ISF / ISV1 / ISMin | .InventoryScreenPages / .InventoryScreenFinal / .InventoryScreenV1 / .InventoryScreenMin | s1458893588_217952 / s1646174670_132254 / s393091925_86370 / s1141614002_71143 |
| IInk / IFx | .InventoryInk / .InventoryFx | s3941180375_43885 / s3793533977_38817 |
| LC / LF / IRT / HP | LobbyController / .LobbyFlow / .InputRouting / LobbyScreen.HudPolished | s3045770531_148224 / s1317661359_19401 / s1160459010_4416 / s2898045874_117133 |
| LW / LV / LPC | LobbyController.LobbyWalk / .LobbyView / Shared.Config.LobbyPlateConfig | s2738556818_59289 / s541001106_23060 / s4168517481_5543 |
| SRS / SRC / LS | Showroom.Scene / Showroom.Character / LobbyController.LoadoutStage | s3039378933_11845 / s3942743333_12392 / s1867253271_34951 |
| LCK / UIM | UIController.Menus.Screens.Locker / UIController.Menus | s1414720137_21768 / s1164436075_78402 |
| WFM / WSF | LobbyController.WeaponsFinalModel / Screens.WeaponsScreenFinal | s1272470093_23491 / s3738170033_154521 |
| LES / WSV1 | Screens.LoadoutEditScreen (retired 10-13) / Screens.WeaponShopScreenV1 (rollback look) | s3727950313_14581 / s3726054272_48194 |
| USC / SP / FX / US / CSh | UiScreens / .ScreenPolicy / Client.UI.UiFx / .UiScale / .CardShine | s3569715094_30785 / s2929453656_12632 / s1964745552_53977 / s2335908845_13929 / s3479491734_2023 |
| MEC / SHC | Shared.Config.MissionsConfig / ShopCatalog | s2136537396_7339 / s1543888602_38969 |
| CT / RF / OW | Tests.UIKit.Contracts.spec / QA.Integration.RemoteFuzz.spec / UIKit.OpenWipe.spec | s2367758726_25510 / s3750607423_26870 / s1215414067_12761 |
| CrateController | Client CrateController | s615736559_46426 |
| — | path → file; attributes | `dead_code/status_0236Z.tsv`; `dead_code/dump/extras.json` + `tree.json` |
| — | the Pages template (names, boxes) | `reference/final_inventory_v2/build/import/tree.txt` (Studio dump 11-12 00:1xZ) |
| — | build records | `final_inventory_v2/build/{lead,data,binder}/CHANGES.md` (11-11/12); `audit_cleanup/audit-lobby-ui/CHANGES.md` (D5 §126-149, round 7 §839-846); `audit_cleanup/lead/compare_final2.txt` (11-14) |
| — | earlier map / Figma notes | `final_inventory_v2/source/CODEMAP.md` (11-11); `inventory_emotes_screen/NOTES.md` (11-16); `weapon_loadout_plan/code_map/CODE_MAP.md` (11-17, format) |
