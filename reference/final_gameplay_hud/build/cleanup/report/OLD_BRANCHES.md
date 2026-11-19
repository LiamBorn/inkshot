# Old-design branches in the live match-HUD code (FinalV2)

2026-10-27. Read-only analysis of the local dump `build/cleanup/dump/live/src` (20:16). Nothing in the place was changed.

> **Read with CHANGES.md (2026-10-28):** this report was written against the dump taken BEFORE the cleanup. Since
> 00:58Z the parked templates, `ServerStorage.DevTools.HudV1Template` and `Hud/HudRedesignTop.spec` are gone and 18 specs
> were edited, so the spec line numbers below are the pre-cleanup ones and every "HudV1Template" spec path is gone (those
> specs now run on the live FinalV2 template). The module sizes and line numbers are unchanged: no live module was edited.

**Live template:** `StarterGui.UI.GameplayHUDScreen`, Design "Final", Layout "GameplayHUDNew", Version "FinalV2",
Redesign true. Crosshair: CrosshairStyle "New", GaugeStyle "Arc". KillFeed: FeedStyle "Strip", FeedAnchor "BottomLeft".
GunSlots: SlotStyle "Cards". Minimap: MapStyle "Round". CoinFeed: Style "XP". Announce: AbilityBanner false.
FinalV2 = the 10-23 live template (FinalV1, 1,043 descendants) + XPFeed (31) + those attribute changes.

**Old-only code** = code that runs only for another Design / Layout / Version / style value, or only for template parts
FinalV2 does not have. Sizes come from the dump. Old-only estimates add up the cited line ranges (comments inside them
included); treat them as ±10 %. "File:N" means a line in the dumped source.

**Effort:** S = under ~200 lines and a few spec edits. M = hundreds of lines, or a spec file to rewrite. L = thousands of
lines, many specs and template dependencies.

## Summary

| Module | Bytes (lines) | Old-only code (est.) | What selects it | Effort | Recommendation |
|---|---|---|---|---|---|
| MatchHud.lua | 152,025 (3,478) | ≈5 KB / 110 lines (3 %) | Layout "GameplayNew"; no Redesign; GameplayHUDNew without Design "Final"; V1 ability slots | S | Strip later, with GameplayNew + AbilityBar |
| Screens/GameplayNew.lua | 50,515 (1,412) | all of it | Layout = "GameplayNew" only | S | **Strip now** (never bound on FinalV2) |
| HudMotion.lua | 14,449 (402) | ≈4.4 KB / 127 lines (31 %): Shine, punch, intro keys of missing parts | only old parts use them | S | Keep; prune last |
| HudKeycaps.lua | 21,929 (563) | ≈1.3 KB / ~20 lines of cap rows | cap paths FinalV2 lacks | S | Keep |
| Screens/AbilityBar.lua | 26,748 (722) | all of it in effect (binds 0 slots) | Screen.Abilities.Ability1Btn-3Btn (V1) | S | **Strip** after the V1 template goes |
| Screens/InkWarning.lua + Models/InkWarningModel.lua | 6,273 (203) + 4,329 (126) | ~7 lines | — | — | Keep (live) |
| Models/KillBarModel.lua | 3,341 (114) | 0.6 KB / 19 lines | V1 / Trythis kill-bar cards | S | Keep |
| Models/FeedModel.lua | 14,274 (360) | 2 lines | pill feed defaults | — | Keep |
| Screens/GameplayScreen.lua | 228,640 (5,610) | ≈130 KB / ≈3,450 lines (≈57 % of the bytes) | missing V1 parts; CrosshairStyle "Classic"; MapStyle not "Round"; no Redesign; MotionStyle "Goo"; FeedStyle not "Strip" | L | Strip later, in stages |
| GameplayScreen/FeedLook.lua | 12,272 (326) | ≈5.6 KB / 163 lines (45 %) | pill feed (KillFeed.Kill1) | S | Strip with the pill feed |
| GameplayScreen/HitInk.lua | 28,501 (775) | 7 lines | no Redesign | — | Keep |
| GameplayScreen/StripFeed.lua | 85,296 (2,139) | ≈15 KB / ≈370 lines (17 %) | FeedAnchor not "BottomLeft" (Trythis top right) | M | Strip later |
| Screens/CrosshairRig.lua | 112,704 (2,878) | pill gauge ≈3.7 KB / 69 lines; per-class "Rig" drawing ≈11 KB / 280 lines is dead in matches but **live in the Settings preview** | GaugeStyle not "Arc"; CrosshairStyle not "New" | M | Keep Rig; strip the pill later |
| Shared/Config/CrosshairConfig.lua | 22,341 (365) | Gauge 20 lines; ~40 lines of Rig-only values | same as above | S | Keep (prune Gauge with the pill) |
| Screens/GameplayHUDNew.lua | 93,357 (2,569) | ≈36 KB / ≈1,000 lines (≈38 %) | no Design (HUDNew base); GunSlots without SlotStyle "Cards"; CoinFeed Line1/Line2 | M | Strip later |
| GameplayHUDNew/Trythis.lua | 68,414 (1,889) | ≈33 KB / ≈910 lines (48 %) | Design "Trythis" (full top bar); Final runs MapAndKeys | M | Strip later (keep map, keys, strokeText) |
| GameplayHUDNew/Cards.lua | 48,273 (1,253) | none | — | — | Keep |
| GameplayHUDNew/Final/Coins.lua | 87,389 (2,287) | ≈33 KB / ≈870 lines (38 %) | CoinFeed Style not "XP" (the orange "Goo" line) | M | Strip later, after the polish is signed off |
| Other Final children (Final, Announce, Goo, Roster, XPFeed) | 264,092 (7,023) | none (Announce lane B ≈10 KB is switched off, not old) | Announce AbilityBanner | — | Keep |
| Screens/HudCallouts.lua | 105,690 (2,458) | ≈26 KB / ≈630 lines (24 %), + ≈7 KB quest call-out | no Redesign; MotionStyle "Goo"; old countdown / Label call-out; pill (non-Final); kill banner without AnnounceStack | M | Strip later |
| Screens/CombatTextScreen.lua | 60,606 (1,699) | ≈44 KB / ≈1,250 lines (≈73 %): the "+5p" points feed | off on every Layout "GameplayHUDNew" | M | **Strip** (off since 10-16) |
| Screens/DamageArcs.lua | 25,507 (629) | ≈6 KB / 160 lines (24 %): the ink crescent | no IncomingShot.Indicator | S | **Strip** |
| Screens/EnemyBars.lua | 27,251 (715) | none | — | — | Keep |

**Total:** ≈420 KB (≈32 %) of the ≈1.3 MB in the listed modules only runs for old designs on FinalV2. Another ≈30 KB is
dead in matches but live elsewhere or switched off: the per-class crosshair drawing (Settings preview), the quest
call-out (dead while QuestToast is bound) and Announce lane B (off since 10-22).

## Cross-cutting findings (read these before stripping)

1. **Hidden V1 template parts still feed live code.** Template cleanup must keep them, or the code must move first:
   - `Crosshair.InkTank.Fill`: GameplayScreen computes the ink share on it and only then feeds the rig
     (GameplayScreen.lua:3202-3289 → SetGauge :3283, SetGaugeAlpha :2996). No fill = the ink arc stops updating.
   - `Crosshair.Points.Label` and `Actions.ReloadKey.Keycap`: InkWarning copies them at bind (InkWarning.lua:55-59, :85).
     No label = no "NO INK" / "RELOAD" at all.
   - `ModeLabel` + its runtime goal line: GameplayHUDNew hides the label (GameplayHUDNew.lua:2403-2405), but
     MobileController still measures it to lay out the touch buttons (MobileController.lua:223-262).
2. **"Trythis" checks don't cover "Final".** GameplayScreen skips the V1 KeyBar motion only for Design "Trythis"
   (GameplayScreen.lua:4586, :4803). On FinalV2 the Trythis key-hint bar therefore still gets the V1 "KeyBar" landing
   (HudMotion intro at 0.86 s, and again at every respawn), on top of Trythis's own hint motion. Decide whether to keep
   that before removing the check.
3. **The Settings crosshair preview draws the old per-class crosshair.** CrosshairPreview builds a rig on a box without
   CrosshairStyle (CrosshairPreview.lua:131), so it shows Rifle / SMG / Sniper shapes while matches draw NewCrossHair for
   every gun. The "Rig" code can't go until the preview moves to "New".
4. **Per-frame Visible flip.** GameplayHUDNew.Step sets `Screen.CoinFeed.Visible = true` when the map is closed
   (GameplayHUDNew.lua:2392-2395); Final.Coins sets it back to false every frame on Style "XP" (Coins.lua:1877).
   Harmless on screen, but two property writes a frame. It goes away with the HUDNew coin-line strip.
5. **Dead in every design:** GameplayScreen.ShowPoints (no caller anywhere since 10-10), the reload bar under the
   crosshair (always hidden since 10-12, GameplayScreen.lua:3316), HudCallouts.inkName (specs only), the quest
   call-out (HudCallouts.lua:1199-1208: nothing queues while QuestToast is bound).
6. **Rollbacks the old code still serves.** `build/polish/rollback.lua` swaps in Drafts.GameplayHUDScreen_FinalV1
   (CrosshairStyle "Rig", no CoinFeed Style). Live switches: CrosshairRig attribute NewStyle = false, Crosshair
   CrosshairStyle "Rig" / "Classic", GaugeStyle "Pill" on CrosshairRig, CoinFeed Style "Goo", CombatTextScreen
   attribute PointsFeedOnHudNew = true. Deleting Drafts ends the template rollbacks; the attribute switches keep
   working until the code is stripped.
7. **Specs.** Ten specs run V1 paths through `ServerStorage.DevTools.HudV1Template` (the parked V1 template):
   Hud/CrosshairRig, HudCues, HudOverlays, HudPolish, HudRedesignAim, HudRedesignCallouts, HudRedesignTop, HudScreens,
   Quests/QuestBurst, Quests/QuestToast. Those cases are mostly the ones that cover the old branches; they go with the
   code.
8. **Suggested order:** (1) GameplayNew + its MatchHud wiring; (2) AbilityBar; (3) DamageArcs crescent; (4) the points
   feed; (5) after the polish sign-off, the Goo coin line and the pill gauge; (6) GameplayHUDNew HUDNew base, Trythis top
   bar, StripFeed top right; (7) HudCallouts old looks; (8) GameplayScreen in stages; (9) HudMotion Shine / punch,
   HudKeycaps rows, KillBarModel bits last.

## 1. MatchHud.lua — 152,025 B, 3,478 lines

**Live on FinalV2:** almost all of it (binding, death flow, round end, vote, call-outs, motion cues). It binds
GameplayHUDNew (:907-922), turns the "+5p" feed off (:918-922, :987-991), skips "Splat Streak" banners and flag toasts on
Design "Final" (:2185-2191, :2301-2304), and runs HudMotion cues and HudKeycaps (Redesign: :868, :955-961, :2784-2842).

**Old-only (≈110 lines, ≈5 KB):**
- GameplayNew wiring: require :162; bind branch :923-930; `gameplayNewCooldowns` :765-783 (only that binder uses it);
  "GameplayNew" in the board-hook test :932. Keep `gameplayNewActions` (:697-763): `hudNewActions` builds on it (:791).
- AbilityBar wiring: :154, :292, :669-671, :950-952, :2123-2126, :3060-3082, :3398. (Destroy never destroys it.)
- Pre-Redesign path: `stepRedesign`'s not-Redesign branch :2788-2797; the nil motion at :868.
- BombEvent → GameplayScreen:OnGrenade (:1408-1411, :1520-1532): it only punches the V1 KeyBar "Grenade" key.
- Flag call-out for a GameplayHUDNew template without Design "Final" (:2305-2316, uses GameplayHUDNew.flagLine).
- Toast line and Lobby row (:2982, :2984-2987): on FinalV2 the call-out shows notifications (HasPrompt is true) and
  there is no Lobby row.

**To strip:** delete the lines above together with the modules they feed. Specs: Hud/HudCues.spec (motionCue "nothing
without Redesign", grenadeThrown), Hud/HudScreens.spec + Hud/HudRedesignCallouts.spec (AbilityBar),
Hud/HudRedesignCallouts.spec (TeamCallout). **Risk:** low.
**Recommendation:** strip later, in the same change as GameplayNew and AbilityBar.

## 2. Screens/GameplayNew.lua — 50,515 B, 1,412 lines

**Live on FinalV2:** nothing. MatchHud binds it only for Layout "GameplayNew" (MatchHud.lua:923-930); FinalV2 says
"GameplayHUDNew". Only the parked Drafts.GameplayHUDScreen_GameplayNew has that Layout, and Drafts never reach clients.
**Old-only:** the whole module. No other game code requires it.
**To strip:** delete the module and its MatchHud wiring (§1). Specs: Hud/GameplayNew.spec (whole file),
Hud/GameplayHUDNew.spec (:29 require; :661-672 "doesn't take the old template"), CrossPlatform/TouchLayout.spec
(:773-776), SuperJump/Map/MapHint.spec (:34, :263 use `GameplayNew.TouchSlots`; GameplayHUDNew.TouchSlots exists),
Hud/HudCues.spec (:480, :507), DevTools/HudV1Template (:17). HudKeycaps' GameplayNew cap rows go too (§4).
**Risk:** none for the live HUD.
**Recommendation:** strip now. Safest first step.

## 3. HudMotion.lua — 14,449 B, 402 lines

**Live:** the presence timeline (Intro / Reland / Pose / Pour / Since / Busy) driven by MatchHud and read by
GameplayHUDNew, Trythis (MapAndKeys), Final, Cards and GameplayScreen's aim area; the stamp / kick / press curves.
**Old-only (≈127 lines, ≈4.4 KB):**
- `HudMotion.Shine` (:300-399): only GameplayScreen's old shines (:2452 lead, :2459 feed rows, :4581 plate, :4670 map
  card) and AbilityBar use it.
- `punch` / `punchEnd` (:264-270): only HudCallouts' old countdown look (:659) and AbilityBar.
- Intro keys for parts FinalV2 lacks (:63-86): Goal, ScoreL/R, Card1-10, Feed, Key1-3, Map, MapPill, AbilityKey.
  Keep KeyBar, Reticle, Health, Weapons, Ability1-3, Mode, Timer (all read on FinalV2).
**Specs:** Hud/HudMotion.spec (:207 punch, :240 Shine), Hud/HudRedesignTop.spec.
**Recommendation:** keep; prune Shine / punch / dead keys after GameplayScreen, AbilityBar and HudCallouts are stripped.

## 4. HudKeycaps.lua — 21,929 B, 563 lines

**Live:** MatchHud makes one (Redesign, MatchHud.lua:955-961). On FinalV2 it sinks Minimap.Keycap and the Trythis hints
KeyBar.SettingsBtn / BoardBtn / GrenadeBtn / LobbyBtn. Trythis reads `HudKeycaps.keysFor` (Trythis.lua:1612-1642, passed
in at GameplayHUDNew.lua:88, :1272).
**Old-only (~20 lines):** cap rows whose paths FinalV2 lacks (:72-76, :78, :80-83, :85-86, :88-89) and the Emote / Slide /
Melee fallbacks (:101-104). Missing paths are skipped, so they cost nothing at run time.
**Specs:** Hud/HudCues.spec (:466 "finds every cap"), InputCamera/KeyBindsRuntime.spec.
**Recommendation:** keep; drop the rows when HudCues stops listing V1 caps.

## 5. Screens/AbilityBar.lua — 26,748 B, 722 lines

**On FinalV2:** it finds Screen.Abilities (GameplayHUDNew's AbilityX / G / Z) but looks for Ability1Btn-3Btn
(:537-541), so it binds **zero slots**. Its only effect is `Abilities.Visible = HUD shown and map closed` (:597-601),
which GameplayHUDNew already does (GameplayHUDNew.lua:2392-2395).
**Old-only:** the whole module in effect. Selected by the V1 parts Ability1Btn-3Btn; Redesign for the kit motion.
**To strip:** delete the module and its MatchHud lines (§1). Specs: Hud/HudRedesignCallouts.spec ("AbilityBar on the
kit", :384-621), Hud/HudScreens.spec (ability-slot cases). Lobby/WeaponsScreen.spec only names it in a comment (:407).
**Risk:** none seen. **Recommendation:** strip, right after the V1 template is deleted.

## 6. Screens/InkWarning.lua (6,273 B, 203) + Models/InkWarningModel.lua (4,329 B, 126)

**Live:** "NO INK" / "RELOAD" + key cap beside the crosshair. The model also triggers the ink arc's shake
(MatchHud.lua:3110-3113) and the gauge's low threshold (GameplayScreen.lua:185).
**Old-only:** the "Low" pulse (InkWarning.lua:153-159) can't show: Low has no text since 10-12
(InkWarningModel.lua:50-54).
**Risk:** see finding 1 (it copies Points.Label and Actions.ReloadKey). **Specs:** Hud/HudOverlays.spec,
Hud/HudPolish.spec. **Recommendation:** keep.

## 7. Models/KillBarModel.lua — 3,341 B, 114 lines

**Live:** rank / sort / before (Final.Roster.lua:1602, Final/Announce.lua:585).
**Old-only:** `rankText` and `signature` (:96-114): GameplayScreen's top-10 bar and the Trythis cards.
**Specs:** Hud/KillBarModel.spec, Hud/FinalRoster.spec. **Recommendation:** keep; drop the two functions with those cards.

## 8. Models/FeedModel.lua — 14,274 B, 360 lines

**Live:** the kill-feed queue, `describe`, `eventLine` (GameplayScreen.lua:925-926, :2584, :2638).
**Old-only:** the default 5 rows / 6 s (:88-89), used only by pill feeds. **Recommendation:** keep.

## 9. Screens/GameplayScreen.lua — 228,640 B, 5,610 lines

**Still runs on FinalV2 (V1-era code included):**
- strip kill-feed glue: FeedModel queue, OnElimination, OnFeedEvent, the strip branch of `_layoutFeed`
  (:893, :925-926, :1126-1133, :2582-2661, :2819-2822);
- crosshair-rig glue: the rig is built unless CrosshairStyle "Classic" (:1164-1175); Step, Render, SetPose, Shot, Hit,
  Refused;
- the hidden V1 InkTank (10-07): its fill is still computed and is the rig's gauge share and fade (finding 1);
- the hidden V1 reticle (bloom still computed, :3149-3165) and hidden ammo / reload-bar copies;
- EnemyInkBorder with the 10-11 landing and HitInk (:3089-3097, :4922-4972, :5249-5287); Overlays.LowHealthEdge and
  the scrims (:4556-4572, :4740-4755, :5041-5048);
- KeyBar visibility (:3927-3929) and the V1 "KeyBar" landing on the Trythis hints (finding 2); Actions kept hidden
  (:3925); touch positions (:1044-1056, :3880-3883); minimap mount and Minimap.Keycap text (:3415-3439, :3884-3897);
- ModeLabel text and its goal line (:1058-1075, :1444-1456): hidden, but MobileController measures them (finding 1).

**V1 parts that no longer run** (their template frames are gone): top bar, timer and scores (Top.TopBar); the top-10
kill bar (Top.Roster); the 10-11 redesign top (:1838-2576); the pill feed (KillFeed.Kill1 without "Strip"); Loadout
slots, special and HealthBar; Killstreak; WeaponPanel; the old key column (Controls) and KeyBar Grenade / Leaderboard
shortcuts; the card minimap (MapStyle not "Round"); the toast; ShowPoints; the reload bar.

**Old-only (≈3,450 lines, ≈130 KB, ≈57 % of the bytes):** measured ≈3,300 lines / ≈126 KB in functions, `new()` and Inspect, plus
≈150 lines of fields, types and header. Biggest blocks:
- top bar + kill bar + redesign top: ≈1,250 lines (:535-603, :704-783, :1458-2576);
- loadout / HP / special / killstreak / panel / key column / grenade key: ≈990 lines (:3351-3412, :3453-3806,
  :3816-3964, helpers :4170-4470, aim parts :4549-4623, :4722-4856, :4977-5038);
- `new()` blocks: ≈310 lines (:1076-1137, :1201-1434);
- pill feed: ≈370 lines (:785-886, :2663-2917, :5289-5305);
- classic crosshair / tank / bubbles / ammo / ShowPoints: ≈230 lines (:3002-3080, :3098-3165, :3290-3326, :3441-3451,
  :4524-4547, :4694-4712);
- card minimap: ≈90 lines (:4624-4672, :4858-4899).

**What selects it:** part presence (Top, Loadout, HealthBar, Controls, WeaponPanel, Killstreak, KillFeed.Kill1);
KillFeed FeedStyle; Crosshair CrosshairStyle "Classic"; Minimap MapStyle; ScreenGui Redesign, MotionStyle "Goo"
(:1018), AmmoCount, Design "Trythis", Layout.
**Keep (shared):** `remaining` (MatchHud, GameplayHUDNew, Final, HudCallouts), `slotWeapon` / `inkPerRound` (MatchHud),
`healthColor` + `HealthPulse` (EnemyBars), `mapKeyText` (StageMapScreen, MatchHud).
**Specs:** Hud/HudScreens.spec (V1, 43 cases), Hud/HudRedesignTop.spec (all old), Hud/HudRedesignAim.spec,
Hud/HudPolish.spec, Hud/CrosshairRig.spec ("Classic"), Hud/StripFeed.spec, CrossPlatform/TouchLayout.spec,
SuperJump/Map/MapHint.spec; Hud/HudText.spec tests the shared pure helpers (keep).
**Risk:** high: finding 1 (InkTank fill, Points.Label, Actions.ReloadKey, ModeLabel), finding 2 (KeyBar landing), and
the classic reticle is the fallback when the rig errors (`rigCall`, :2925-2943).
**Recommendation:** strip later, in stages. Start with parts whose template frames are already gone (top bar, kill bar,
pill feed, loadout, panel, key column, ShowPoints).

## 10. GameplayScreen/FeedLook.lua — 12,272 B, 326 lines

**Live:** `kindOf`, `iconColor`, `pop` and the Looks table (StripFeed.lua:472, :1425, :1668, :1842).
**Old-only (≈163 lines):** `nameColor`, `edgeOf`, `capture`, `apply`, `hold` (:155-160, :170-326): pill rows only
(GameplayScreen.lua:884, drawRow, :5289-5305). Selected by KillFeed.Kill1 rows; FeedColors attribute.
**Specs:** Hud/HudScreens.spec. **Recommendation:** strip with the pill feed.

## 11. GameplayScreen/HitInk.lua — 28,501 B, 775 lines

**Live** (hit goo, drops, breath). **Old-only:** `HitInk:Squeeze` (:599-605) and GameplayScreen `_hitSqueeze`
(:5240-5244), for the border without Redesign. **Recommendation:** keep.

## 12. GameplayScreen/StripFeed.lua — 85,296 B, 2,139 lines

**Live:** the bottom-left rows (FeedAnchor "BottomLeft").
**Old-only (≈370 lines, ≈15 KB):** the Trythis top-right rows: design constants (:87-120), `killLayout` /
`eventLayout` / `rowTop` (:382-409), `gunWidth` (:445-467), drawRow's right path (:1394-1483), stepRow's right path
(:1813-1992), the LeadInset spring (:2000-2020). Selected by FeedAnchor (:410-416).
**Specs:** Hud/StripFeed.spec (Trythis cases on Drafts templates), Hud/FinalHud.spec (keep its BottomLeft cases).
**Risk:** low; Rows / Life / Motion are shared with the left rows. **Recommendation:** strip later.

## 13. Screens/CrosshairRig.lua — 112,704 B, 2,878 lines (+ CrosshairConfig.lua 22,341 B, 365 lines)

**Live on FinalV2:** NewCrossHair (CrosshairStyle "New", :600-605, :2673-2674), the ink arc (GaugeStyle "Arc",
:591-596, :1950-1953), the Sim, settings and bubbles.
**Dead in matches, live elsewhere (≈280 lines, ≈11 KB):** the per-class "Rig" drawing: `stroke` / `dot` / `ring` /
`arc` / `drawStyle` / `drawTicks` (:1578-1790), Render's Rig branch (:2675-2701), its segments (:1406-1424), `newRing`
(:1015-1035). The Settings preview uses it (finding 3), and it is the NewStyle = false / CrosshairStyle "Rig" rollback.
**Old-only (≈69 lines, ≈3.7 KB):** the pill gauge (parts :1425-1433, drawGauge's pill path :1955-2001, pill bubbles
:2030-2042) and CrosshairConfig.Gauge (:117-136). "Classic" (no rig) lives in GameplayScreen (§9).
**Specs:** Hud/CrosshairRig.spec (Rig, Pill, Classic; HudV1Template), Hud/CrosshairSettings.spec (preview),
Hud/CrosshairNew.spec (NewStyle = false), Hud/HudPolish.spec and Hud/HudScreens.spec ("Classic").
**Recommendation:** keep Rig (move the preview to "New" first if it should go); strip the pill gauge later.

## 14. Screens/GameplayHUDNew.lua — 93,357 B, 2,569 lines

**On FinalV2:** Design "Final" sets trythis and final (:970-981). Trythis binds in MapAndKeys mode (:1262-1289), Final
binds (:1293-1316), Cards binds (SlotStyle "Cards", :1143-1146, :1318-1325). Live here: HP bar, abilities, the card-row
glue and name states (showName / fitGlow for Cards), the version line, map-open hiding, OnEvent / OnReward to Final.
**Old-only (≈1,000 lines, ≈36 KB):**
- HUDNew base top: clock, roster cards, Points splats, Leading (:283-330, :409-420, :835-906, :1352-1703);
- HUDNew coin lines (:152-154, :369-373, :1133-1141, OnReward's non-Final path :1724-1761, stepCoins :1764-1800);
- plate gun row (:269-281, :1142-1169, stepSlots' plate path :2005-2115);
- old KeyBar rows (bindKey :1232-1259, stepKeys :2314-2352) and the non-Trythis Step stages (:2428-2442);
- `flagLine` + FlagRest (:155-161, :375-392): only MatchHud's non-Final flag call-out uses them;
- the picture HP bar's Crop path (:332-346, :1097-1107, :1827-1832; pre-10-18).
**What selects it:** Design (none / "Trythis" / "Final"), GunSlots SlotStyle, part presence (Top.Score, AllyPoints,
Leading, CoinFeed.Line1, KeyBar rows, Player.Fill.Crop).
**Specs:** Hud/GameplayHUDNew.spec (Drafts _HUDNew / _TrythisCards), Hud/GameplayHUDCards.spec (plates on
_TrythisPlates), CrossPlatform/TouchLayout.spec, SuperJump/Map/MapHint.spec, Hud/HudCues.spec.
**Risk:** keep healthColor / fillColors, tierOf / itemName, slotWeapon, keyText and KEY_FALLBACK's Settings / Special /
SubWeapon / Ability2 rows. Finding 4 (CoinFeed Visible flip). **Recommendation:** strip later.

## 15. GameplayHUDNew/Trythis.lua — 68,414 B, 1,889 lines

**On FinalV2:** MapAndKeys (:729): only the round map (stepMap :1526-1609) and the key hints (binding :904-953,
stepKeys :1644-1787, `_press`, `Refused`) run; Step skips the rest (:1837-1840). `strokeText` (:218-230) is live
through Final (Final.lua:533-534).
**Old-only (≈910 lines, ≈33 KB):** the full Trythis top bar: pure helpers land / dry / share / leadSide / fillSpan /
clockSplit / rosterScale (:166-217, :242-251), Card / Badge records (:448-510), bindCard / bindBadge / placeBadge
(:625-724), top parts in new() (:740-778, :810-878), clock / scores / meter / cards / Leading! steps (:970-1525),
Reset bits (:1849-1865). Selected by Design "Trythis" (a Top.TimerPill) vs `ctx.MapAndKeys`.
**Specs:** Hud/GameplayHUDNew.spec, Hud/StripFeed.spec, Hud/HudCues.spec, Hud/HudRedesignCallouts.spec,
Hud/FinalAnnounce.spec, CrossPlatform/TouchLayout.spec, SuperJump/Map/MapHint.spec (Trythis templates);
Hud/FinalHud.spec covers MapAndKeys (keep).
**Risk:** low; map and keys share sweep / spring / pop / bump / shake / fade / fader / fadeTo. **Recommendation:** strip
later.

## 16. GameplayHUDNew/Cards.lua — 48,273 B, 1,253 lines

Live (SlotStyle "Cards"). No old-design branches; ShowTitles (off since 10-19) is a current switch. **Keep.**

## 17. GameplayHUDNew/Final/Coins.lua — 87,389 B, 2,287 lines

**On FinalV2:** CoinFeed Style "XP" (:1324-1335). Final.XPFeed shows the lines; Coins keeps the currency pill and the
flying coins, which leave the XP line's number (:1452-1464).
**Old-only (≈870 lines, ≈33 KB):** the orange "Goo" coin line: binding its parts (:843-959, most of bindFeed
:983-1087), drawing it (drawText / drawRow :1802-1871, stepFeed :1878-2041), its kit copies (:231-260), layout and words
(:353-402, :601-647, :756-767), the "Splatted <Name>!" names (:1360-1418, :1599-1639), the bonus / history bookkeeping
in `arrive` (part of :1478-1545), takeLooks for the line (:1226-1253), its constants (part of :91-147).
**What selects it:** Screen.CoinFeed Style ("XP" vs "Goo" / absent).
**Risk:** it is the 10-27 polish rollback (finding 6). XP still uses bindFeed's feed box as the coins' fallback origin
(:1462-1463, :1088): keep that calibration. Final.Goo stays (Announce uses it).
**Specs:** Hud/FinalCoins.spec (most of its 26 cases test the orange line), Hud/FinalXPFeed.spec.
**Template:** CoinFeed's Unit / Plate / Bonus1-4 / Hist1-2 (≈95 of its 100 descendants) and Screen.CoinFeedOld become
removable with it. **Recommendation:** strip later, after the polish is signed off (device captures still owed).

## 18. Other Final children

Final.lua (36,534 B, 992), Final/Announce (95,662 B, 2,377), Final/Goo (21,686 B, 649), Final/Roster (64,130 B, 1,787),
Final/XPFeed (46,080 B, 1,218): **no old-design branches.** Final uses Trythis.strokeText (Final.lua:47, :533).
Announce lane B (the ability banner, ≈250 lines: :546-583, :1520-1535, :1650-1710, :1966-2093) is off by default since
10-22 (AbilityBanner false). That is a switched-off Final feature, not an old design: a separate decision.

## 19. Screens/HudCallouts.lua — 105,690 B, 2,458 lines

**Live on FinalV2:** Redesign; the new countdown (Layout "GameplayHUDNew" gives the ring tint, :859-871, :1526-1576);
the new one-line call-out (Team + Rest, :925-983, :1919-1978) for time call-outs and every notification (Notify →
noteCallout on Design "Final", :2085-2093); the spot shared with Final.Announce (:1048-1086).
**Old-only (≈630 lines, ≈26 KB):**
- kill-banner drawing (:1261-1280, :1318-1384, :1428-1497): on FinalV2 every line goes to the announcement stack
  (handOff :1059-1068; Announce sets AnnounceStack at Announce.lua:1259). MotionStyle "Goo" lives here (:1436-1496);
- SpecialPrompt pill (:666-692, :778-814, :2094-2233): Final sends notifications to the call-out instead;
- old countdown looks (:657-665, :767-777, :1608-1627, :1632-1659);
- Label call-out, team word and slime blob (:452-499, :639-656, :956-982, :1714-1744 (returns at once on Final,
  :1721-1723), :1931-1937, :1951-1976, :2021-2057).
Also dead while QuestToast is bound (not a HUD design): the quest call-out (≈200 lines, :399-450, :1754-1905).
**What selects it:** Redesign, MotionStyle, Layout / Countdown RingTint, Callout Label vs Team + Rest, Design "Final",
the Screen's AnnounceStack attribute, QuestEvents.hasBanner.
**Call sites:** MatchHud.lua:2188 (Banner), :2307-2316 (TeamCallout), :2986 (HasPrompt), :3172-3201 (ShowCallout),
:3221-3237 (PreviewPolish).
**Specs:** Hud/HudPolish.spec, Hud/HudRedesignCallouts.spec (:175-383 kit looks, :622 Redesign gate, :927 Label
call-out, :946 inkName), Quests/QuestBurst.spec, Quests/QuestToast.spec; Hud/FinalAnnounce.spec (keep).
**Risk:** the kill banner is the fallback when Final.Announce does not bind; without it, no kill feats then.
**Recommendation:** strip later.

## 20. Screens/CombatTextScreen.lua — 60,606 B, 1,699 lines

**Live:** the damage numbers (OnHit and the numbers' step).
**Old-only (≈1,250 lines, ≈44 KB):** the "+5p" PointsFeed: its types, decoder, splat and Classic motions, binding
(:450-556), logic (:761-1582), Step / Reset / Inspect parts. MatchHud turns it off on every Layout "GameplayHUDNew"
template (MatchHud.lua:918-922, :987-991 → SetPointsFeedEnabled, :1367-1376); OnKill / OnAssist then return at once
(:1389-1392).
**What selects it:** SetPointsFeedEnabled; the module attribute PointsFeedOnHudNew = true (rollback); PointsFeed Motion
"Classic". **Call sites:** MatchHud.lua:2201-2203, :2212-2214.
**Specs:** Hud/HudScreens.spec (feed cases), Hud/HudRedesignCallouts.spec (:1107-1108).
**Template:** CombatTextScreen's PointsFeed frame can go (the screen stays for the numbers).
**Recommendation:** strip. It has been off on three HUD designs in a row (since 10-16).

## 21. Screens/DamageArcs.lua — 25,507 B, 629 lines

**Live:** the IncomingShot.Indicator arrow: tinted (NoTint false), jelly pop (JellyPop true, RingRadius 67.5).
**Old-only (≈160 lines, ≈6 KB):** the 10-04 ink crescent, drawn only without an Indicator: Geometry (:91-106),
pieces / boxOf / circle / buildSlot (:124-258), its gradient tint (:513-521); chosen at :391-396.
**Specs:** Hud/HudOverlays.spec (:159, :210 build arcs without an Indicator). **Recommendation:** strip (small, safe).

## 22. Screens/EnemyBars.lua — 27,251 B, 715 lines

Live. No Design / Layout / style branches, only missing-part fallbacks (a runtime ghost when Ghost is absent). Uses
GameplayScreen.healthColor / HealthPulse. **Keep.**

## Not covered

Preview.lua (DevBridge), MobileController (reads ModeLabel, finding 1) and MapController.MinimapView (its MapStyle card
path, MinimapView.lua:1430) were not reviewed for old branches. Behaviour was read from code and template attributes;
nothing was run in Studio.
