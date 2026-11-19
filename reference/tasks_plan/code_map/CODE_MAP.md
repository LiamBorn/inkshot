# TASKS: code map of the live Missions page and the quests (read-only)

Written 2026-11-17 for the plan of the Figma **TASKS** board ("Tasks Screen" GROUP `2176:328`, InkShot page;
`reference/tasks_screen/NOTES.md`: another game's design, its names, numbers and reward art are placeholders). Every
element is mapped onto the LIVE code of the WIP place: the **Missions** page (`StarterGui.UI.PassScreen`, gui Version
"Missions", live in WIP since 2026-11-04 23:1x EST, playtest passed 11-05, **not published**), the weekly quests and the
Quest Reroll consumable. No Studio / MCP call was made; no file other than this one was written.
Status: ✅ live · 🆕 small client work (data / API exist, needs UI wiring) · 🔧 a new system (catalog, profile field,
remote, server rule). `KEY:line` → **Sources used** at the end.

**Code state.** The whole-place dump of 2026-11-14 02:36Z (`audit_cleanup/dead_code/dump/src/`, index
`status_0236Z.tsv`, attributes `dump/extras.json` + `tree.json`) plus ONE later live script: the Missions binder
`PassController.Missions` of audit round 7 (`audit_cleanup/audit-lobby-ui/after_r7/…PassController.Missions.lua`,
163,715 B / 1192103110, pushed 11-14 04:41Z; = its live sum in `audit_cleanup/lead/compare_final2.txt`, ~05:10Z). Its
only change vs the dump (163,260 / 203999892) is the `SafeInsets` switch (MS:8-10, 396-398), shipped OFF. Every other
script cited is LIVE = the dump (compare_final2; MissionsRules lives at `MissionsService.MissionsRules` 24782510 since
audit #37). Nothing in `reference/` after 11-14 touches these scripts (11-15..17 = Figma boards and plans; audit rounds
8-9 = bots, movement, match HUD). Studio after 11-14 was not read.

## Facts that change the plan

1. **TASKS = a new look for PassScreen.** The hotbar PASS tab and the lobby Missions Panel's VIEW ALL MISSIONS both open
   `PassScreen`, always on CHALLENGES. Routing is by frame NAME, not Version: PassController (binds), LobbyController
   .soonRoute (routes PASS) and MissionsController (hides the daily banner) all look for a frame called **`Missions`**.
2. **Today's page has NO weekly quest rows** (correction to the brief): CHALLENGES = 2 SPECIAL + 6 DAILY rows, REWARDS =
   the 19-tier season track. The 3 weekly quests show only as the special "COMPLETE ALL 3 WEEKLY QUESTS" (n/3), and on the
   lobby Missions Panel (WEEKLY), the in-match TAB board and the parked QuestsPass page. TASKS' weekly rows = 🆕.
3. **Dailies, specials and tiers pay ONLY on CLAIM** (D3). TASKS draws no CLAIM: dropping it means they never pay (an
   unclaimed daily is lost at 00:00 UTC; `AutoPayAtRollover` false). Keep a CLAIM (live: hidden until done, then pops up,
   M11) or change the payout rule (🔧 server). Weekly quests pay at completion: no claim, like the frame.
4. **One reset time for all dailies** (next 00:00 UTC). Per-row "8:22:47" can only repeat it; own timers per task = 🔧.
5. **SKIP TASK exists for weekly quests only:** the Quest Reroll consumable (`RequestUseItem { ItemId = "QuestReroll",
   Slot }`, unfinished quests, one reroll each). The only UI today (Inventory USE ×1) always swaps the FIRST unfinished
   quest: a per-quest SKIP = 🆕. A daily SKIP = 🔧 (today only "RESET all unfinished dailies, once a day").
6. **Rewards differ from the frame.** Daily = 250 coins + 10 gems (+50 season-track XP on claim, not in the row data).
   Weekly = 250 / 500 / 1,000 coins by tier + one consumable per slot; no gems, no XP (gems / XP tiles on weekly = 🔧). The
   frame has no coin tile: it would hide the biggest live reward.
7. **No "selected task" or detail view exists** (cards take hover / pad focus only): the right card = 🆕.

## 1. How the page is picked and opened

| Element | Live code | Default · range | Status |
|---|---|---|---|
| ScreenGui | `StarterGui.UI.PassScreen` = `Keys.UiScreens.PassScreen` (KEYS:293) = `LobbyFlow.ScreenNames.Pass` (LF:113) = `PassController.ScreenName` (PC:117). Gui attrs (extras): Version "Missions", Figma "1598:407 FinalChallanges", DesignWidth / Height 1920 / 1080, BuiltBy ms-import. Children: `Missions` (the page) + `Minimal` (the old coming-soon copy, SHOP fallback). IgnoreGuiInset, ScreenInsets None, ResetOnSpawn false (CON:115-116) | — | ✅ |
| "Dispatcher" | **none by Version**: `bind` (PC:832-925) → `bindMissions` when the gui has a `Missions` child (PC:711-766; lazy child module `PassController.Missions`, PC:233-237); + `SoonMinimal` when it has `Minimal` and MinimalStyle is on (PC:845-897); neither → the old QuestsPass panel path (PC:926-980). `topicOf`: gui Topic "Shop" → coming-soon, else Missions (PC:567-574). Version feeds only Inspect (PC:1518), the specs' finder (MF:213) and RB | — | ✅ (a Version branch = 🆕) |
| Binder API | `Missions.bind(gui, actions)` asserts `Missions`, `Missions.Board`, `Board.Templates.Card` (MS:395-404). actions `{ Back, Claim(kind, slot) → (sent, reason), Reset() → (sent, reason), Plus("Coins" or "Gems") → handled, Sound(cue), Revealed?, ServerNow?, Input? }` (MS:12-18; given at PC:731-760). Called by PassController: `SetData(view, coins, gems, serverNow)` PC:663, `ClaimResult` / `ResetResult` PC:700-707, `Shown` PC:1003, `Hidden` PC:1037, `Step(dt)` PC:1064, `GetDefault` PC:817, `CycleTab` PC:1353, `HandleBack` PC:1363, `Press` PC:1390, `Inspect` PC:1521, `Destroy` PC:791-795; also `SetTab / Hover / Select / SetDevice` (MS:21-24) | — | ✅ |
| Data feed | `wireMissions` hooks MissionsController `Changed`, `ClaimResult`, `ResetResult` (PC:678-708); `sendMissions` → `SetData(GetView(), coins, gems, ServerNow())` when any changed (PC:642-664), polled every 0.25 s while shown (PC:1063-1069) | 4 Hz | ✅ |
| PASS tab | HudPolished PASS → `openScreen("Pass")` (HP:1672-1676; `Has` false → "Soon!", HP:1634-1644, LC:2700-2707) → lobby `Open` → `soonRoute("Pass")` (LC:2682-2690): with a `Missions` frame it sets Topic "Pass", hides `Minimal`, shows `Missions` BEFORE UiScreens:Show so the wipe plays (LC:3372-3385) → LobbyFlow one level above the lobby (LF:325-328) | — | ✅ |
| Missions Panel VIEW ALL | lobby `Screen.Missions` (HudMissions, live 11-12) → `actions.Open("Pass")` (HM:12-14, 897-908): the same path. Every open starts on CHALLENGES at the top (`Shown` → `SetTab("Challenges", true)`, MS:2663-2671) | — | ✅ |
| Other ways in | `LobbyController:OpenScreen("Pass", { Wipe? })` (LC:3149-3159); `PassController:Open()` (PC:1367-1381); Studio `PassController.DevBridge` "Open", "Missions" { Method, Args } (PC:1249-1283). No key / pad shortcut (the pad reaches PASS and VIEW ALL through the lobby's selection graph, HM:23-24) | — | ✅ |
| Layer / order | ScreenPolicy `PassScreen = { Menu, Order −1 }` → **DisplayOrder 39** (SP:102-107); Menu = Exclusive, FreeCursor, Modal (SP:75); Pop In 0.24 / Out 0.16 s, UiOpen / UiClose (SP:107, 145) | 39 | ✅ |
| Open wipe | `OpenWipe = true` (SP:107); skipped while a visible `Minimal` shows (US:79-93, 543), hence soonRoute hides it first; OpenWipe attrs Enabled true · Style "Full" · Speed 3 · Hold 0.1 (extras). M1 starts 0.05 s after the reveal (MMo:70-73; `Revealed` = the wipe's phase Clearing / Done, PC:303-313) | ~0.8 s click → open | ✅ |
| Pad default | `GetDefault` = the first live CLAIM, else the first daily card, else BACK (MS:2197-2213, D12) → `LobbyController.Defaults["PassScreen"]` (PC:337-347, 814-830) → `Select` on a pad (LC:578-585, 633-637) | — | ✅ |
| Back / close | BACK (red, bottom-left): splat, then `_beginClose` 0.05 s later, this show only (MS:68, 2800-2811; audit meta#37, MBJ). Backspace / pad B: `runAction("Back")` → `PassCall("HandleBack")` (LC:2253, 2283-2286, 3556-3567) → PC:1358-1364 → M9: cards fold bottom-first, then fade ×0.985 (MS:2725-2747; MMo:176-177, 406-411) → at its end `actions.Back` (MS:3644-3647) → `LobbyController:Back` (PC:1333-1344). Esc never bound (IR:11) | — | ✅ (X top-right = 🆕) |
| While it is open | lobby HUD + Missions Panel hidden (exclusive Menu layer); the 3-D lobby and avatar stay (LC:605-613) under the page's opaque `Background` #FFC85C + Pattern (CON:119); the Matching Bar (Toast 54) still docks above (HideUnder = GamemodesScreen only, MMC:93); weekly Quest Completed banners (Toast 55) show, daily ones are skipped while `Missions` shows (MC:99-110, 191-216) | — | ✅ |

## 2. The data the TASKS rows need

| Element | Live code | Default · range | Status |
|---|---|---|---|
| Daily rows | `MissionsController:GetView()` (MC:340-342) = ProfileView.Missions (PS:2104; MV:129-159): `{ Day, ResetsAt, ResetUsed, Daily = { Slot, Id (QuestCatalog template), Title = UPPER(Text) (MV:142), Progress, Target, Coins, Gems, Done, Claimed }, Special, Track }`; `.Changed` on every sync (MC:156-167). Drawn on profile load and at 00:00 UTC while online (timer + 60 s safety tick, MSv:9-11). No raw sentence-case text in the view | 6 a UTC day (MCfg:38) | ✅ |
| Daily draw | QuestCatalog templates at Easy targets, no template twice, least-used categories first, yesterday's avoided, seeded per player + day (MDr:3-28); e.g. "Win {n} rounds" Easy 1 (QCat:231-233), "Splat {n} enemies" Easy 15 (QCat:71-77) | Tier "Easy" (MCfg:39) | ✅ |
| Daily reward | 250 coins + 10 gems each (MCfg:40), paid on CLAIM; + 50 season-track XP per claim (MCfg:64; MR:229, 283-284) — not in the row view (`MissionsConfig.Xp.Daily` is Shared, client-readable); no player-level XP | — | ✅ (XP tile 🆕) |
| Special rows | `view.Special`: Daily3 "COMPLETE 3 DAILY CHALLENGES" (today's daily CLAIMS; 500 coins), Weekly3 "COMPLETE ALL 3 WEEKLY QUESTS" (1,000 coins + 25 gems); +100 track XP each; once a day / once a quest week (MV:95-127; MCfg:58-61; MR:230-254) | 2 | ✅ |
| Weekly quests | `QuestController:GetQuests()` (QC:413) = ProfileView.Quests `{ Enabled, Week, ResetsAt, Slots = { Tier, Text, Target, Progress, Reward { Kind, Amount }, Done } }` (PS:1983-2003; TP:133-148). No Changed signal (callers poll: PC:294-301, HM:420-445); the view drops Template / Paid / Variant | 3 a week: Easy, Medium, Hard (QCfg:21-23) | ✅ |
| Weekly reward | 250 / 500 / 1,000 coins by tier, paid at completion (QCfg:25-29; RewardKinds = Coins only, QCfg:31) + slot i's consumable ×1: 1 XpBoost, 2 CoinBoost, 3 QuestReroll (CnC:94; QT:47-51; not in the view) | — | ✅ |
| Season track | `view.Track` `{ Season, Tier, Tiers, Xp, TierXp, Claimable, Next { Tier, Title, Kind, ItemId?, Amount }, Rows { Tier, Title, Name, Kind, ItemId?, Amount, Reached, Claimed } }` (MT:1-40); rewards coins, gems, boosts, Quest Reroll (tier 5), titles, crates (MCfg:69-94) | 19 tiers × 200 XP | ✅ |
| Daily timer | `view.ResetsAt` = `MissionsDay.resetsAt(Day)` = the next 00:00 UTC (MV:153; MD:30-40; DayOffsetHours 0, MCfg:35). The DAILY and RESET pills both count to it, `MissionsLayout.timeLeft` "19H 14M" / "05M 09S" (ML:389-401; MS:1785-1788, 3748-3807, M7 roll) | — | ✅ ("8:22:47" 🆕) |
| Weekly timer | `Quests.ResetsAt` = `QuestWeek.resetsAt(Week)` = Monday 00:00 UTC (PS:2000; QW:29-39; WeekAnchor 345600, QCfg:35-36); `QuestWeek.timeLeftText` "5D 08H 22M" (QW:43-55) | — | ✅ ("5 DAYS 8 HOURS", "128:22:46" 🆕) |
| Server time | no custom sync: `Workspace:GetServerTimeNow()` (MC:77-82; PC:282-287; QC:76-81); the binder asks `actions.ServerNow` each step (MS:2308-2317) | — | ✅ |
| Balances | `MissionsController:GetBalances()` = the sync's Currency / Gems (MC:408-410) → `env.Currency` (PC:356-372) → counters (MS:2319-2354) | — | ✅ |
| Claimable count | `ClaimableCount()` (MV:161-180) → hotbar PASS badge (LC:3591-3625), not drawn: LobbyScreen `Badges = false` (extras; HP:2330) | — | ✅ (hidden) |
| Previews | MissionsController.DevBridge "Fake" / "Real" / "Sample" (MC:241-275; sample 18/19, 2 claimable: MV:197-243); QuestController.DevBridge "Inject" (QC:17) | Studio | ✅ |

## 3. Actions

| Action | Live code | Default · range | Status |
|---|---|---|---|
| CLAIM | `_pressClaim` (UiConfirm + I11 ink) → `actions.Claim(kind, slot)` (MS:2856-2881) → `MissionsController:Claim` refuses BadSlot / NoView / AlreadyClaimed / NotDone / Pending (≤ 4 s) before sending (MC:344-373) → **`RequestClaimMission { Kind = Daily / Special / Tier, Slot }`** (RM:121, burst 8 at 4 / s; RS:144-146, 253; Daily 1..6, Special 1..2, Tier 1..19; Kind "Weekly" rejected, CT:232) → MissionsCore.Claim: ONE write = claimed mark + coins + Gems.add + track XP + a tier's item / crate / title (MCore:552-600; MR:213-299) → Notify **MissionClaimResult** `{ Ok, Reason?, Kind, Slot, Coins, Gems, Xp, ItemId?, Amount?, Duplicate? }` + Text (TN:505-520; MCfg:106-117) | idempotent | ✅ |
| CLAIM look | hidden until done, then pops up (M11; switch ClaimReveal "PopUp", MMo:207-219); on the answer CLAIMED + dim, reward icons fly to the counters (E6) and count up (E7) (MS:2894-2948); refusal = shake + UiError (MS:2883-2892) | — | ✅ |
| Done moment | Notify MissionComplete (TN:524-526; MCore:351, 413) → `.Completed` + the Quest Completed banner "Claim it in Missions" (QTo:39-40, 183), skipped while the page shows (MC:191-216) | — | ✅ |
| RESET = "Refresh" | 1st press arms SURE? for 2 s, 2nd sends (MS:2984-3041; MMo:134-138); used today = E5 deny shake (MS:3043-3052); pad X (MS:3490-3517) → `MissionsController:Reset()` refuses NoView / AlreadyUsed / NothingToReset / Pending (MC:375-402) → **`RequestMissionsReset { Day }`** (RM:122, burst 2 at 0.5 / s; RS:254) → MissionsCore.Reset (MCore:733-787): once a UTC day, every unfinished, unclaimed daily redrawn, never the same template (MR:301-330; MDr:8-10); "Stale" if Day ≠ today → Notify **MissionsResetResult** `{ Ok, Reason?, Slots }` (TN:521-523); the cards flip in (MS:2950-2981) | 1 a UTC day | ✅ |
| SKIP TASK (weekly) | **Quest Reroll**: `RequestUseItem { ItemId = "QuestReroll", Slot = 1..3 }` (RM:117, burst 3 at 1 / s; RS:242-245) → ConsumableService (CnS:157-160) → `_useReroll` (CCo:280-303) → `QuestService:RerollWith` (QS:666-673) → QuestTracker: unfinished slot only (not Paid, Progress < Target), a new quest of the same tier at progress 0, one reroll taken in the same write, server-random salt (QT:52-56, 669-724; QRS) → Notify **UseItemResult** `{ Ok, Reason?, ItemId, Slot }`; reasons NotEnough / QuestDone / NoQuests / NoSlot / Error (TN:496-499; CCo:19-23, 270-278) | 1 reroll | ✅ server |
| Reroll UI today | Inventory (Pages) USE on the Quest Reroll card, ×1 only (ISP:637-651) → `actions.Use(id, nil)` (ISP:4367) → `InventoryController:RequestUse` → `Flow.rerollSlot` = the FIRST unfinished quest (IC:970-1011; FL:653-665). `RequestUse(itemId, slot)` already takes a chosen slot (IC:995) | — | 🆕 per-quest SKIP |
| Rerolls owned / sold | `ProfileView.Consumables.QuestReroll` (PS:2087; 0..999, CnC:48); sources: weekly slot 3 (CnC:94), track tier 5 (MCfg:78), Shop v2 `QuestReroll5` = 5 for 250 gems, "Swaps a weekly quest" (SHC:229), admin `item` | — | ✅ (count / 0-left path on the card 🆕) |
| SKIP TASK (daily) | none per slot: only RESET-all once a day. `MissionsDraw.redraw(slots, indices, …)` already takes an index list (MDr:8-10) | — | 🔧 rule + payload or remote |
| Select a task | none: cards are Selectable for the pad and take a hover / focus look (#282828 → #343434), no click, no detail (MS:1208-1233, 2227-2290) | — | 🆕 |
| "+" coins / gems | `ShopController:OpenAtPacks(kind)` (PC:741-748), else the "Soon!" bubble (MS:2829-2844) | — | ✅ |
| Tabs | REWARDS / CHALLENGES by click, Q / E, LB / RB (IR:36-37, 73-76 → LC:2293-2299 → PC:1348-1354 → MS:3195-3210); DAILY opens CHALLENGES (MS:2814-2820); the claimable tag opens REWARDS (MS:2845-2850) | — | ✅ |

## 4. Gaps both ways (the plan must place or retire each one explicitly)

**What the TASKS frame shows that has no system today**

| Frame element | What exists | Status |
|---|---|---|
| Weekly rows on this page + the selected weekly card (frame: ONE) | data ✅ (`GetQuests`, 3 quests); the page lists none; "one" = a selection, or the Weekly3 special | 🆕 (count = decision) |
| Gems x60 / XP x100 on a weekly task | weekly pays coins + one slot consumable (QCfg:25-31; CnC:94) | 🔧 (RewardKinds + payout) or show coins / the item 🆕 |
| XP x50 on a daily row | season-track XP 50 per daily claim (MCfg:64), not in the row view; no player-level XP from any task | 🆕 track XP / 🔧 player XP |
| Gems x8 on a daily row | `row.Gems` = 10 (MCfg:40) | ✅ (value differs) |
| Per-row timers "8:22:47" | one shared `ResetsAt` (MV:153); the store keeps no per-slot expiry (MSt:7-15) | 🆕 repeat / 🔧 own timers |
| "H:MM:SS", "128:22:46", "5 DAYS 8 HOURS" | formats "19H 14M" / "5D 08H 22M" only (ML:389-401; QW:43-55) | 🆕 formatter |
| Detail card: big title "Win 15 Rounds" + task "Get 15 wins" | one text per task; dailies carry `Id` = template, the weekly view drops Template (PS:1983-2003); QuestCatalog has no name field | 🆕 reuse the text / 🔧 a Name per template |
| SKIP TASK | weekly = Quest Reroll (§3); daily = none | 🆕 / 🔧 |
| "Refresh" next to DAILY | RESET (once a UTC day, SURE?, D4) | 🆕 restyle (keep SURE?) |
| Sentence-case texts | daily `Title` is UPPER (MV:142); weekly `Text` is sentence case | 🆕 |
| Red X top-right | the Back path ✅ (today: BACK bottom-left) | 🆕 |
| Grey translucent panel + white square grid over the blurred lobby | the page is an opaque #FFC85C + Pattern; lobby blurs exist (PartyBlur, UpdateListBlur) | 🆕 |
| Banner stripes, grain, stopwatch, reward tiles | new art (NOTES "Textures") | 🆕 upload |

**What today's Missions page has that the TASKS frame does NOT show**

| Live feature | Code | Why it matters |
|---|---|---|
| CLAIM on daily / special / tier rows (M11, E6 / E7, I11 ink) | MS:2856-2948 | the ONLY way these pay (D3); drop it = 🔧 payout change |
| SPECIAL challenges Daily3 / Weekly3 | MV:95-127 | 500 / 1,000 coins, 25 gems, 100 XP; claim-only |
| REWARDS: 19-tier track, ring, "18/19" pill, NEXT REWARD + Koi Crate portrait (the user's 11-05 call), "N Rewards Claimable!" tag | MT; MS:2390-2453 | tiers pay only when claimed (crates, titles, boosts, Quest Reroll) |
| Coins + gems counters with "+" → Shop packs (D16) | MS:2334-2354, 2829-2844 | the page's only balance display |
| DAILY / RESET rail, REWARDS / CHALLENGES sub tabs, Q / E + LB / RB | MS:2814-2850; IR:73-76 | TASKS has no tabs (Q / E would do nothing) |
| Coin chip on every row (250 / 500 / 1K) | MS:2510-2529 | the frame shows gems + XP only |
| RESET's SURE?, dim until 00:00 UTC, E5 deny | MS:2984-3052 | keep a confirm on "Refresh" or say it goes |
| BACK bottom-left | MS:2800-2811 | the X can call the same Back |
| Ink: click splat at the LEFT end in the button's colour, CLAIM select splat (D22-D27), corner splats, textures | MMo:204-219; MissionsInk | the user's standing splat rules |
| PASS badge | LC:3591-3625 | already hidden (`Badges = false`) |

## 5. Device handling in the live binder

| Element | Live code | Default · range | Status |
|---|---|---|---|
| Detect | `MissionsLayout.device` (ML:210-231): SetDevice override wins; touch without a pad → Phone if the page is < 500 px tall, else Tablet; TenFoot → Console; else PC, or Wide past 16:9. Input = UserInputService / GuiService (MS:1327-1343), not InputController's DevHardware: Studio phone checks need SetDevice (CH:163-166) | PhoneHeight 500 | ✅ |
| PC / Wide | the 1920 × 1080 board, Fit = min(W / 1920, H / 1080); ultrawide pins the left column left, the counters right (D11) (ML:246-282) | — | ✅ |
| Console | board × SafeScale 0.92, no pins; glyphs LB / RB / X / B; focus ring E9 = white 4 px stroke + green glow (ML:29, 217-228; MS:37-38, 2064, 4333) | 0.92 | ✅ |
| Touch | own canvases: phone 1097 × 507 (DAILY / RESET / BACK in a left column at y 296 / 364 / 437), tablet 1067 × 800; invisible areas ≥ 44 pt; squash from touch-down (ML:30-32, 96-112, 249-263; MS:1167-1173) | TouchMin 44 | ✅ |
| Safe area | PassScreen ScreenInsets None (the only lobby screen on None, R7:62-66); ModuleScript attr `SafeInsets` (unset live, extras) makes bind set DeviceSafeInsets (MS:8-10, 396-398; TS) | off | ✅ switch |
| UI Scale setting | no `UiScaleSelf` on PassScreen (extras): UiScaler gives `Board` a SettingsUiScale that only shrinks (0.8-1; > 1 does nothing), backdrops left alone (USR:13-20, 71-79, 102-107, 239-244); the binder's own "Fit" UIScale (MS:628-634) | 0.8-1.2 | ✅ |
| Pad graph | cards + CLAIMs Selectable, tabs / "+" not (MS:1201-1217); NextSelection `_relink` (MS:2126-2196); ▶ from the left column returns to the last card (MS:2275-2281) | — | ✅ |
| Keys while shown | lobby CAS "Inkwave.Lobby" 3050: Back Backspace / B, TabPrev Q / LB, TabNext E / RB, Settings K / Start (LC:137-138, 2344; IR:33-40, 66-76); binder CAS "MissionsPadReset" pad X = RESET at 3101 (MS:64-65, 3490-3517) | — | ✅ |
| UiFx | buttons through `UiFx.Button` with hover / press scale 1, no ring, sound or drips; blank SelectionImageObject (MS:1150-1157) | — | ✅ |
| Specs pinning it | Lobby/MissionsScreen 27 (layouts PC / ultrawide / TV ×0.92 + glyphs / phone / tablet, pad graph, M1-M11; MSS), MissionsRouting 9 (MRt), MissionsInk 24, Audit/Lobby/MissionsBackJob 2 (MBJ), Audit/Lobby/TouchSafe 8 (Missions.bind ± SafeInsets; TS), Missions/* 114 (Rules, Service, Controller), Lobby/LobbyHudMissions 17, Lobby/PassScreen 22 (R7:18; CH:52-55, 133-136; HMC:73, 111). Last full suite 9,357 / 0 / 95 (11-14 ~05:10Z) | — | ✅ |

## 6. Pins and gotchas for a new look

- **Names other scripts look up:** ScreenGui `PassScreen`; frame **`Missions`** (PC:712, 991; LC:3376-3377, 3602;
  MC:108); `Minimal` (PC:845; LC:3379, 3392; US:82-93); gui attr `Topic` "Pass" / "Shop" (LC:3378, 3390; PC:568; MC:105).
  The binder's tree (MS:494-573; CON:114-149): `Missions { Background.Pattern, Board { SplatsBehind, Left { RewardPanel,
  SplatBL, Rail.DailySplat, NextLabel, NextName, Ring, CountPill, ClaimableTag, DailyBtn, ResetBtn, BackBtn }, Centre {
  SubTabs { RewardsBtn, ChallengesBtn, TabSplat }, List { Challenges, Rewards } }, Right { Coins, Gems }, FlyLayer,
  FocusRing, Templates { Card, SectionTag, Splat, Drop, FlyCoin, FlyGem } } }`; bind asserts only Missions / Board /
  Templates.Card (MS:399-404), the rest warn. Fixed lists: 2 special + 6 daily + 19 tiers (ML:86-89, 330-344; MS:67).
- **Cheapest route:** keep `PassScreen` + a root frame named `Missions` (soonRoute, the banner hide and bindMissions keep
  working), gui Version "Tasks", one PassController branch that picks a new child binder by Version (today's lookup is
  `script:FindFirstChild("Missions")`, PC:233-237) with the same actions / methods. Without a `Missions` frame the screen
  binds the QuestsPass path and stays inert (PC:926-953). No LobbyController edit needed.
- **Park today's look as `Drafts.PassScreen_Missions`:** MissionsFake.template picks that name first (MF:205-217), so
  MissionsScreen / Routing / BackJob / TouchSafe keep testing the real template (else they silently use a code-built
  fake). Keep `Drafts.PassScreen_QuestsPass` (PassScreen.spec's template, PSS:47-54) and `Drafts.MissionsScreen_Import`.
- **Rollback:** `missions/build/lead/rollback.lua` (RB) asserts UI.PassScreen Version == "Missions" and no
  Drafts.PassScreen_Missions, then restores QuestsPass: after a TASKS swap it refuses. TASKS needs its own swap /
  rollback (rollback = Drafts.PassScreen_Missions back), copying Enabled / ResetOnSpawn / DisplayOrder as RB does.
- **Switches:** `MissionsConfig.Enabled` (MCfg:31-32: false = nothing drawn, counted, paid or reset; requests "Disabled");
  `AutoPayAtRollover` false (MCfg:41-45); `PayTiersAtNewSeason` false (MCfg:46-50); `QuestConfig.Enabled` (QCfg:19);
  binder look switches are MissionsMotion module fields (MMo:204-219), not gui attrs; `SafeInsets` (MS:396).
- **LobbyController:** 195 top-level `local` lines (its comments say 194 / 200: LC:1663, 3147, 3554): module fields only.
- **Profile:** schema v15 (PS:3; MIG:83); `Missions` is additive at v12 (PS:81-93); RULE: a new top-level field = a version
  bump + a migration step (PS:87-89). Per-task timers or a daily skip fit INSIDE `Missions` (MissionsStore shape,
  validated: MSt:7-25), not a new top-level field.
- **Remotes:** 19 c2s validators pinned (CT:81); a new request (e.g. a daily skip) = Remotes + RequestSchemas + Types.Net
  + CT 19 → 20 + a RemoteFuzz template, no result words in its name. Reusing `RequestMissionsReset` with a Slot changes
  its validator (RS:254) and CT's accept / reject cases (CT:144-149, 229-238).
- **Screens:** 27 with unique DisplayOrders (USp:32-43; CT:341-346); OpenWipe.spec lists PassScreen (OWS:74). A new
  ScreenGui = 28 → fail.
- **Banner hide** (MC:99-110) needs PlayerGui.PassScreen enabled, Topic ≠ "Shop" and a visible `Missions`: rename it and
  daily banners pop over TASKS.
- **Template traps** (11-05 / 11-13 builds): hidden states must hold visible transparencies (faders skip ≥ 0.999: the
  SURE? bug, MS:584-595); `UiFx.BindAll` gives every GuiButton its own hover ×1.04: pictures must not be buttons
  (HMC:103-108); a Folder doesn't hide GUI children.
- **Owed / unconfirmed:** a real phone / pad session and a publish (CH:163-166). SHOP reaches PassScreen's `Minimal` only
  when `shopFinal()` is false (LC:3323-3332, LC:3368-3371); with Shop v2 live (Version "ShopPage") the copy looks unused,
  not verified in a running game.

## Sources used

Unless noted, `reference/audit_cleanup/dead_code/dump/src/` (dump of 2026-11-14 02:36Z; file `s<checksum>_<bytes>.lua`;
index `audit_cleanup/dead_code/status_0236Z.tsv`; template / module attributes `dump/extras.json` + `tree.json`).

| Key | Script | File |
|---|---|---|
| MS | Client.Controllers.PassController.Missions (live, round 7) | `audit_cleanup/audit-lobby-ui/after_r7/StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions.lua` (163,715 / 1192103110); pre-R7 s203999892_163260 |
| ML / MMo | PassController.Missions.MissionsLayout / .MissionsMotion | s1546234901_19335 / s1506176443_22549 |
| PC / MC | Controllers.PassController / .MissionsController | s1136556118_51311 / s2064279189_16067 |
| MV / MD / MT / MCfg | Shared.Missions.MissionsView / .MissionsDay / .MissionsTrack / Shared.Config.MissionsConfig | s452033345_8567 / s2233444994_1768 / s1653747632_8696 / s2136537396_7339 |
| MSv / MCore / MR / MDr / MSt | Server MissionsService / .MissionsCore / .MissionsRules / .MissionsDraw / .MissionsStore | s3831125635_17782 / s3560214518_39570 / s24782510_14732 / s3873546796_13784 / s3751680310_11805 |
| QC / QTo | Controllers.QuestController / .QuestToast | s2901691687_15060 / s225728625_35064 |
| QW / QCfg / QCat | Shared.Quests.QuestWeek / Config.QuestConfig / Config.QuestCatalog | s4251646784_2336 / s675480229_3715 / s863427565_9192 |
| QS / QT | Server QuestService / .QuestTracker | s2687453065_29869 / s2922133254_29030 |
| CCo / CnS / CnC | ConsumableService.ConsumableCore / ConsumableService / Shared.Config.ConsumableConfig | s2903801168_14783 / s1079489107_9428 / s3407865081_7373 |
| IC / FL / ISP | InventoryController / .Flow / .InventoryScreenPages | s4190780433_70364 / s1867194633_34790 / s1458893588_217952 |
| SHC | Shared.Config.ShopCatalog | s1543888602_38969 |
| PS / MIG / TP | DataService.ProfileSchema / .Migrations / Shared.Types.Player | s2726941604_87974 / s342142409_28635 / s3792432726_10676 |
| RM / RS / TN | Networking.Remotes / .RequestSchemas / Shared.Types.Net | s1139142280_17365 / s2034445109_12642 / s3480977071_33335 |
| LC / LF / IR | LobbyController / .LobbyFlow / .InputRouting | s3045770531_148224 / s1317661359_19401 / s1160459010_4416 |
| HP / HM | LobbyScreen.HudPolished / .HudMissions | s2898045874_117133 / s2585944890_43414 |
| SP / US / USR / KEYS / MMC | UiScreens.ScreenPolicy / UiScreens / DisplaySettingsController.UiScaler / Shared.Types.Keys / MatchmakingController | s2929453656_12632 / s3569715094_30785 / s44336519_11434 / s2950668167_20514 / s3272771336_46913 |
| MSS / MRt / MF / PSS / MBJ | Tests.Lobby.MissionsScreen.spec / .MissionsRouting.spec / .MissionsFake / .PassScreen.spec / Tests.Audit.Lobby.MissionsBackJob.spec | s727671253_30191 / s2012527624_9585 / s3987561062_12527 / s3339851049_21444 / s1558417643_3632 |
| TS | Tests.Audit.Lobby.TouchSafe.spec (round 7) | `audit_cleanup/audit-lobby-ui/specs/TouchSafe.spec.lua` (10,702 / 1212286809) |
| CT / USp / OWS / QRS | Tests.UIKit.Contracts.spec / .UiScreens.spec / .OpenWipe.spec / Tests.Audit.Server.QuestReroll.spec | s2367758726_25510 / s3053079892_18763 / s1215414067_12761 / s3163822833_2725 |
| RB / CON / CH | Missions rollback / build contract / build record | `missions/build/lead/rollback.lua`, `missions/build/CONTRACT.md`, `missions/build/CHANGES.md` |
| R7 / HMC | audit round 7 record / lobby Missions Panel record | `audit_cleanup/audit-lobby-ui/r7/CHANGES_R7.md`, `lobby_hud_polished/build/missions/CHANGES.md` |
| — | live sums ~05:10Z; the Figma board notes | `audit_cleanup/lead/compare_final2.txt`; `tasks_screen/NOTES.md` |
