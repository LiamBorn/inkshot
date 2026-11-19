# Missions build: CHANGES (lead "Missions page design plan", 2026-11-04 → 11-05)

The user (2026-11-04): "Look at the entire plan and implement it into Studio 1. Make sure to import this frame from Figma into
Studio, make sure its scaled for all devices Mobile, Console, and PC 2. Make sure all the features that are from the plan are
working with Studio." Then: "Open up multiple chats/worktrees to speed up the process."

- Plan: `reference/missions/PLAN.md` (all ★ picks + the user's 11-04 calls D22–D27). Frame: Figma `6bTQxv11dp3IMSu63qjgwm`,
  page InkShot, GROUP FinalChallanges `1598:407` (unchanged).
- Contract for the four build sessions: `build/CONTRACT.md`. Their own records: `build/ms-import/`, `build/ms-systems/`,
  `build/ms-screen/`, `build/ms-ink/` (CHANGES.md each, local copies + before / after files).
- Studio: WIP (place 116196356143708, a Team Create / cloud-edit place: edits save as made). Studio id `5ba61b59-…` after
  the full Studio restart at ~22:25 EST on 11-04. HTTP from Studio to this Mac was blocked the whole build (MCP allowlist),
  so every push was `multi_edit` / `UpdateSourceAsync` with a checksum read-back (`(h*31+byte) % 2^32`).

## What is live in WIP now

Missions is PassScreen's new design: the PASS tab opens it. The ScreenGui keeps the name `PassScreen`, so Keys, ScreenPolicy
(Menu layer, OpenWipe) and the screen counts are unchanged. The SHOP tab still shows the coming-soon `Minimal` frame (a
copy inside the new gui) until the Shop build's Final shop goes live.

| Piece | Where | bytes / sum |
|---|---|---|
| Runtime template (122 nodes + Minimal copy; anchors 0.5; 1080p vs Figma worst 0.01 px; 11 sizes 0.00 px) | `StarterGui.UI.PassScreen` (Version "Missions"), from `Drafts.PassScreen_Missions` | — |
| Import draft (63 texts, 88 pictures) | `StarterGui.UI.Drafts.MissionsScreen_Import` | — |
| Rollback (today's design until 11-05) | `StarterGui.UI.Drafts.PassScreen_QuestsPass` (Version "QuestsPass") | — |
| Binder | `Client.Controllers.PassController.Missions` | 160208 / 993737534 (11-05 fixes; was 156780 / 3567615776) |
| Motion data (M1–M11, I, E timings, Switches, Colors) | `….PassController.Missions.MissionsMotion` | 22549 / 1506176443 |
| Layouts (PC, ultrawide pins, console 0.92, tablet, phone) | `….PassController.Missions.MissionsLayout` | 19335 / 1546234901 |
| Ink splats (I1–I11) | `….PassController.Missions.MissionsInk` | 72952 / 1875038709 |
| Controller edits (Missions bound next to SoonMinimal, Topic routing, CycleTab, HandleBack) | `Client.Controllers.PassController` | 47267 / 3912319894 |
| soonRoute Pass branch, Back / TabPrev hooks, PassCall, WirePassBadge (+ the Shop's shopFinal check; + the Inventory lead's `InventoryCall("HandleBack")` line in runAction "Back", 11-05 11:47Z) | `Client.Controllers.LobbyController` | 129958 / 3855641186 (was 129590 / 3203544509) |
| Q / E, LB / RB on Pass | `LobbyController.InputRouting` | 4416 / 1160459010 |
| Client data | `Client.Controllers.MissionsController` | 16067 / 2064279189 (11-05 banner change; was 14594 / 839180535) |
| Server systems (daily draw, counting, claim, reset, track, gems) | `Server.Services.MissionsService` + `MissionsCore` | 17782 / 3831125635, 26630 / 2527589990 |
| Pure rules | `Shared.Missions.*` (Day, Draw, Rules, Store, Track, View), `Shared.Config.MissionsConfig` | MissionsConfig 5636 / 2386452760 |
| Profile field `Missions` (additive at v12, like Gems) | `Server.Services.DataService.ProfileSchema` | 73790 / 2096706258 |
| Remotes `RequestClaimMission` / `RequestMissionsReset` (+ results) | Networking.Remotes, RequestSchemas, Types.Net | 15464 / 3635151554, 9690 / 2564921544, 27045 / 731171658 |
| Quest counting hook, banner "Claim it in Missions", DevBridge, admin `missions` | QuestTracker, QuestService, QuestToast, Bootstrap, AdminService.Commands.missions | 27979 / 3204099614, 28506 / 3080298527, 35064 / 225728625, 7553 / 545651548, 6580 / 2958186424 (11-05 xp fix; was 5967 / 2116763534) |
| Specs | Tests.Missions.* (3), Tests.Lobby.Missions* (3 + MissionsFake), Lobby/PassScreen.spec (fallback → Drafts.PassScreen_QuestsPass), UIKit/Contracts, QA RemoteFuzz | 11-05: MissionsScreen.spec 30191 / 727671253, MissionsService.spec 30997 / 834692189; the rest in the sessions' CHANGES |

All 30 scripts above were checked against these sums at 23:1x EST on 11-04 (30 / 30).

## Swap (23:1x EST, 11-04)

`lead/swap.lua` (dry run, then for real, one undo step): `UI.PassScreen` (QuestsPass) → `Drafts.PassScreen_QuestsPass`,
`Drafts.PassScreen_Missions` → `UI.PassScreen` (Enabled false, ResetOnSpawn false, DisplayOrder 0 copied over).

**Rollback:** paste `lead/rollback.lua` into execute_luau (Edit) to put the old screen back. To stop the systems too, set
`Shared.Config.MissionsConfig.Enabled = false`: then nothing is drawn, counted, paid or reset, and requests answer
"Disabled". The weekly quests always kept paying at completion.

## Specs

- Filtered, after the swap (Edit, 11-05 04:20 UTC): Missions 111 / 0, Lobby/Missions 56 / 0, Lobby/PassScreen 22 / 0,
  Lobby/SoonMinimal 9 / 0, UIKit/OpenWipe 9 / 0, UIKit/Contracts 10 / 0, Core/Contracts 10 / 0, Foundation/Net 34 / 0.
- Full suite (Edit, 11-05 04:22–04:29 UTC, under `.playtest_lock`, with both the Missions and the Inventory swaps live,
  screen locked): **7609 passed, 8 failed, 94 skipped** (381 s). None of the failures are from Missions (or Inventory / Shop):
  - InputCamera/KeyBindsRuntime "HudKeycaps press their caps…" and Maps/TidewaterPlaza "TestingMap validates without
    errors": both known before these builds (the Weapons lead's 11-04 suite had them too);
  - 6 draw-timed specs that fail only while the Mac's screen is locked (TweenService frozen, nothing draws):
    UIKit/UiFx ×2, UIKit/UiFxOoze ×1, Lobby/LobbyDrips ×1, Lobby/LobbySpawnShine ×2. Re-run them once it's unlocked.
- Draw-timed re-runs (the Inventory lead, Edit, screen unlocked, 11-05 11:19 UTC, still on the swollen 10 GB Studio):
  UIKit/UiFxOoze 10 / 0, Lobby/LobbyDrips 2 / 0, Lobby/LobbySpawnShine 4 / 0 (all pass now), Inventory 348 / 0, and
  UIKit/UiFx 25 / 1. That one is "Button (detached, reduced motion) > hides a button's drips at rest…" (UiFx.spec:313:
  drip.Visible still true after the 0.35 s fade), a timing check on a heavily swapped Studio. It gets re-run after the restart.
- On the restarted Studio (`5bfbe2fc-…`, 11-05 ~11:4x UTC, the Inventory lead): UIKit/UiFx 26 / 0, UIKit/UiFxOoze 10 / 0,
  Lobby/LobbyDrips 2 / 0, Lobby/LobbySpawnShine 4 / 0. **Every draw-timed spec passes**: the 6 failures were the locked screen.

## Live checks on the restarted Studio (11-05, 11:55–12:20 UTC, under `.playtest_lock`, screen unlocked + caffeinate)

All 30 scripts re-checked first: **30 / 30** (LobbyController's expected sum is now the Inventory lead's 129958 / 3855641186).
Swap state: UI.PassScreen Version Missions (Missions + Minimal), Drafts.PassScreen_QuestsPass Version QuestsPass,
MissionsConfig.Enabled = true. Captures: `lead/captures/` (edit_* = layout pictures, play_* = the playtest).

**Layout pictures (Edit, the binder on a clone of UI.PassScreen, 1249 × 640 viewport):** PC matches `rest_pc.jpg` (once
the fresh Studio had loaded the images: the first capture showed blanks for ~1 s); Console (x0.92, LB / RB / X / B glyphs,
the focus ring on the first CLAIM + its selection splat) matches; Wide pins the column and the counters (D11). **Phone and
Tablet are wrong** (bugs 1–3 below).

**Live playtest, PC (real mouse clicks / keys on a 1464 × 640 client = the Wide layout):**
1. The real PASS hotbar click opens Missions behind the SPAWN wipe (InkSplatterScreen 70 full cover, then the screen):
   Topic Pass, Minimal hidden. #FFC85C + pattern; the Reward Panel art reaches the left / top / bottom edges. ✓
2. The server's data: 6 dailies (Day 20762), 2 specials, DAILY and RESET timers 11H 56M (to 00:00 UTC), coins 147,600 /
   gems 0 = the profile. ✓
3. Server `Complete` slot 1: the "Quest Completed / Claim it in Missions" banner (250 coins), the bar fills, the chips slide,
   CLAIM pops (M11). ✓
4. Real CLAIM click: the green splat at its left end (I5), paid ONCE (+250 coins, +10 gems, +50 XP), CLAIMED dry, 10
   flights to the counters, count-up to 147,850 / 10, the ring 0 → 0.0132, special "Complete 3 daily" 1/3; a second claim
   → AlreadyClaimed; the PASS badge shows 1 while claimable and hides at 0. ✓
5. AddXp → tier 1: "1 Reward Claimable!" pops with its splat, ring / pill 1/19, NEXT REWARD moves on; **Q** → REWARDS (TabSplat,
   SEASON TRACK, 19 tiers, scrolls), real click on tier 1 CLAIM → +100 coins, the tag hides; **E** → CHALLENGES. ✓
6. RESET (real clicks): SURE? with its red splat at the bar's LEFT end, confirm → slots 2–6 redrawn with the flip ink, slot 1
   (claimed) kept, RESET dims; a used RESET click → UiError, nothing sent; server: second reset AlreadyUsed, old-day Stale. ✓
   **But the SURE? red bar art never shows** (bug 4).
7. Hover on DAILY: hover pose, NO ink; DAILY click re-lands its splat; "+" (coins) → "Soon!" + a coin-colour splat. ✓
8. **Backspace** (LobbyController runAction "Back", with the Inventory lead's new line in it) → M9 close in 0.34 s, the lobby
   back, camera Custom on the Humanoid, mouse free, the lobby counters updated. ✓
9. A RESET pressed while REWARDS shows parks the cards "Out" and flips the new ones in when CHALLENGES shows (or on reopen). ✓

**Gamepad (emulated: Studio's virtual input can't send pad buttons that the game reads, as with the number keys; the
binder's SetDevice "Gamepad" + the methods the pad bindings call):** Console layout x0.92, glyphs, default = the first
CLAIM (D12), Select → focus ring + the CLAIM selection splat, CycleTab (LB / RB), Press = A (claimed: +250 / +10), X twice =
RESET, HandleBack = B (M9 0.70 s). ✓

**Server checks (ms-systems' list):** boot clean (no errors in the log); live quest events count dailies through the real
QuestTracker hook (5 JumpPad events: 5/10 → 10/10); a 27 s idle bot duel did NOT count "Play 2 rounds", by design
(QuestConfig.MinRoundSeconds 120, the weekly quests' anti-farm rule); Daily3 3/3 → +500 coins +100 XP, again →
AlreadyClaimed; Weekly3 not done → NotDone; tiers 2–16 each paid as configured (gems, coins, XpBoost, QuestReroll,
CoinBoost ×2, FreshInk + TidalWave titles, StreetPaint crate), tier 16 again AlreadyClaimed, tier 17 NotDone — the live
profile read back: coins 149,850, gems 70, XpBoost 4, CoinBoost 5, QuestReroll 3, StreetPaint 1, both titles owned;
rollover (Clock past 00:00 UTC) with the screen open: 6 new dailies flip in, the unclaimed 10/10 forfeited, Daily3 back to
0/3, RESET usable (the timers read 1D 11H because the client keeps the real clock: dev-clock artefact); Clock 0 + admin
`newday` put today back. **QA/Integration/RemoteFuzz in the playtest: 5 / 0**, and nothing paid or reset by it.
Admin bar: `missions me complete 3` ✓, `set 4 5` ✓, `resetuse` ✓, `newday` ✓, **`xp 100` fails** (bug 5).

**Bugs found (fixes with the owning sessions, pushed after the playtest):**
1. ms-screen: the coins / gems counter icon + amount keep their bind-time Size; after a board ↔ touch relayout they blow up
   (Tablet after PC: Coins.Icon 194 × 639 px). A real phone binds in touch, so it shows only on a device / size switch.
2. ms-screen: the card chip icons squeeze on Phone / Tablet (10 × 22 px; no aspect lock, the chip box follows the card's
   aspect) and the amounts overflow their chips.
3. ms-screen (minor): on Phone / Tablet the RESET timer pill covers the "T" of RESET.
4. ms-screen: SURE?'s red bar (`ResetBtn.Sure.Art`, authored ImageTransparency 1) never fades in (the faders skip ≥ 0.999,
   the same trap as the tab art).
5. ms-systems: admin `missions me xp N` always fails ("Pick an amount of XP from 1 to 100000"): AdminService passes only
   the active args, so the amount lands in `slot`.

**For the user (not bugs, design calls):** the ring's portrait is always the Koi Crate picture (the plan's sample) while
NEXT REWARD names the next tier ("100 COINS") — **the user, 11-05: "Keep the Koi Crate"** (no change); and the Quest
Completed banner also shows over an open Missions screen (asked: hide it while Missions is open, or keep it).

**Fixed and re-checked (11-05, 12:2x–12:36 UTC):**
- ms-systems pushed Commands.missions **6580 / 2958186424** + MissionsService.spec **30997 / 834692189** (filters Missions
  114 / 0, Missions/MissionsService 21 / 0, Admin/Catalog 7 / 0); live: `missions me xp 100` → "Added 100 track XP to you:
  tier 16/19, 0 claimable". (bug 5 ✓)
- ms-screen pushed the binder **160208 / 993737534** + MissionsScreen.spec **30191 / 727671253** (filters MissionsScreen 27 / 0,
  MissionsRouting 9 / 0, MissionsInk 24 / 0). The lead's pictures (`lead/captures/fixed_*.jpg`): bound on PC then switched
  to Phone → counters normal (icon 47.6 px), chip icons round, RESET clear of its pill (bugs 1–3 ✓); Tablet → counters
  41 px, chip icons 17.5 × 17.5, matches rest_tablet (✓); PC SURE? → the red bar + the dark pill + the left-end splat
  (Sure.Art transparency 0) like picks_sure (bug 4 ✓).
- Note: `page/stills/rest_phone.jpg` is not a faithful phone picture: its demo builds the phone layout on the 1920 × 1080
  stage (`MS.build(S.stage, { mode: "phone", W: K.W, H: K.H })`), so the left column looks squeezed to the top. The live
  layout follows missions.js `touchGeom` (DAILY y 296, RESET 364, BACK 437 of 507) exactly.
- `.playtest_lock` released 12:36 UTC; caffeinate stopped; the Shop lead told "Missions done with Studio".

## Decisions the sessions took inside the plan's gaps (the user can change any)

- RESET sends `{ Day }`: a RESET from a screen left open past midnight is refused "Stale" instead of resetting the new day.
- Unclaimed daily challenges are forfeited at 00:00 UTC (6 new rows); track XP stays.
- Track tiers 13–19 are the plan's; tiers 1–12 are ms-systems' picks of the same kinds (coins, gems, XP / coin boosts,
  quest reroll, title Fresh Ink, Street Paint crate). Tier 16's "INK MASTER" title doesn't exist yet, so it grants the
  Tidal Wave title (an owned title pays 500 coins instead).
- The ring = (Tier + Xp / TierXp) / Tiers, so every claim moves it; the pill shows Tier / Tiers. REWARDS rows count in XP
  ("140/200").
- The "N Rewards Claimable!" tag hides at 0 and opens REWARDS when tapped. DAILY re-lands its splat and, from REWARDS,
  opens CHALLENGES.
- Switch values with no art or ink in the contract are not built: ClaimReveal "Dark" (falls back to PopUp), ClickBurst true.

## Owed

- DONE 11-05: the restart, the draw-timed specs, the layout pictures, the live playtest (PC, emulated gamepad, server
  checks) and RemoteFuzz (see "Live checks" above).
- DONE 11-05: the five bugs' fixes, their checksums, filters and live / picture checks (above).
- Not testable in Studio: real touch input on the Missions screen (the binder follows UserInputService, not
  InputController's DevHardware, so only SetDevice can show the phone layout) and real pad buttons (Studio's virtual
  input doesn't reach the game's pad bindings); both were checked through the same code paths. A real phone / pad
  session in a published test is the last word on those.
- ~~Open question: hide the Quest Completed banner while Missions is open?~~ The user, 11-05: **"Hide it"** — done (below).

## Banner hidden while Missions is open (the user, 11-05 "Hide it"; lead, 12:4x UTC)

The daily mission's "Quest Completed / Claim it in Missions" banner (MissionsController on Notify MissionComplete →
QuestController.QuestEvents → QuestToast) is skipped while the Missions screen shows (PlayerGui.PassScreen enabled, its
Missions frame visible, Topic not "Shop"): the CLAIM pop-up (M11) already says it; `Inspect().Stats.BannersHidden` counts
the skips. Completed still fires. Weekly quest banners are unchanged (their payout shows nowhere else). In a match the
screen is closed, so banners show as before.
- `Client.Controllers.MissionsController` 14594 / 839180535 → **16067 / 2064279189** (8 exact-string edits: env
  `MissionsOpen` + live `liveMissionsOpen`, stats `BannersHidden`, the Complete branch; `lead/banner/edits.json`).
- `Tests.Missions.MissionsController.spec` 10182 / 3076861993 → **11309 / 3128045840** (the fake env's `Open`, one new case:
  open → no banner + BannersHidden 1, closed → the banner).
- Local copies: `lead/banner/before|after/`; ms-systems' mirror (`ms-systems/code/`) updated to the same sums.
- Filter `Missions/MissionsController` **10 / 0** (Edit, in a gap the Shop lead gave, 12:4x UTC). Not seen live in Play
  (Studio belongs to the Shop build now); the spec drives both cases through the controller's env.
