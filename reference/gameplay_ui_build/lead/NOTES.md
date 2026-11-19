# Lead notes (FinalV5 build, 2026-11-18)
- Art: 13 pictures uploaded (art.json); import/ holds the exports (x1, x2), the generator prep_art.py and final/.
- Draft base: Drafts.GameplayHUDScreen_FinalV5 = clone of FinalV4 (1116 descendants), Version FinalV5, V5Note, 174 labels
  LuckiestGuy, Screen.KeyBar Hidden = true. ChangeHistory TryBeginRecording returned nil (no recording available).
- Spec edits (lead, exact single-match replace via ScriptEditorService):
  - Tests.Hud.GameplayShowcase.spec 30340 / 2497416874 -> 30738 / 70177866: template() also finds the parked
    Drafts.GameplayHUDScreen_FinalV4 (rollback stays tested after the swap).
  - Tests.Hud.FinalHud.spec 29729 / 2759651855 -> 29753 / 216394843: Version FinalV5 accepted.
- swap.lua / rollback.lua: inline (HTTP blocked).
- Baseline (before any helper push): Hud/ 740 passed, 0 failed, 3 skipped (54.5 s).
- Piece D (damage) DONE + verified by the lead in Studio: CombatTextScreen 102156 / 1293118163 -> 119355 / 934681085;
  Tests.Hud.FinalV5Damage.spec 27922 / 445612452 (new); CombatTextScreen template DamageNumbers AutoVideo = true (Look stays
  Pop). Video comes on automatically when the HUD next to it is Version FinalV5 (nothing to set at the swap; AutoVideo =
  false rolls back only the numbers). Specs: FinalV5Damage 11/0, HudScreens 37/0, Teardown 9/0, HudRedesignCallouts 8/0,
  DeathFlow 25/0, UIKit/UiScreens 16/0. Placement kept at the user's 11-07 shoulder spot (Pop.Place "AboveRight" = video's
  higher spot, offer). Note: someone else ran two playtests in this Studio during the build: check get_studio_state first.
- Piece A (hud) DONE + verified by the lead in Studio (all MATCH): GameplayHUDNew 69126/2611754077 -> 86173/93227947;
  Trythis 52460/188653275 -> 54267/2716350370; Final 36534/998270947 -> 37053/1007957819; ServerStatus 18821/3578945920 ->
  19493/1840552531; HudMotion 14449/3916907438 -> 15311/510546586; Final.Announce 118586/262679946 -> 120153/4270145074;
  Final.Coins 47136/3714271942 -> 47666/2388434862; Final.XPFeed 52696/1312951406 -> 53319/2106413516; new
  Tests.Hud.FinalV5Hud.spec 23586/1580436524. Draft: HealthBar, QuickPill, Player hidden, Timer.ClockRoll false, Screen
  DuelReland false. Specs: FinalV5Hud 12/0, GameplayHUDNew 11/0, FinalHud 6/0 (+ neighbours green on FinalV4).
  AT THE SWAP: retarget 3 Hud/GameplayHUDNew cases to the parked FinalV4 (HP bar 1042:600 Hp.Native/Width ~292-345;
  "template without Design" ~470-539; "Design = Trythis" 4 key hints ~547-660). Re-run FinalHud after the swap.
  Owed: a real Edit/live capture vs the board (the Mac's screen was locked: screen_capture timed out).
- Piece C (crosshair) DONE + verified by the lead in Studio (all MATCH): CrosshairRig 94142/751885590 -> 113345/3168007903;
  CrosshairConfig 21228/2892894915 -> 24592/3512692002 (AmmoBar table); InkWarning unchanged; new
  Tests.Hud.FinalV5Crosshair.spec 34718/1463850930. Draft Crosshair: ArcLook=Ticks, ArcAlways=true.
  Lead set AmmoBarLook = "Video" on the draft (the video's dark spent ticks + dark reload track; checked frames 2:02.95,
  2:05.6, 2:07.7 -> lead/video_arc_check.jpg); "Plan" = white 22 % (switch back).
  OWED: C1 hunk in GameplayScreen (MagSize / ReloadEndsAt / ServerNow into rigCall Step, line ~1193; crosshair/code/
  lead_hunks.json) AFTER piece E finishes (E edits GameplayScreen). S1 (CrosshairRig.spec hudCopy) + S2 (CrosshairNew.spec
  onTemplate) clear ArcLook at the swap. Post-swap failures C saw in a private simulation: Hud/HudPolish 2 (hit goo / ink
  drops, from E's HitGoo=false), Hud/HudRedesignAim 1 (line ~405 expects no HealthBar, from A) -> retarget to parked V4.
- Piece E (round) DONE + verified by the lead in Studio (all MATCH): new GameplayHUDNew.RoundEnd 25388/1569530526;
  HitInk 28501/1207056114 -> 32414/2818326021; StripFeed 62109/3442996267 -> 70014/408380361; HudCallouts
  60550/3733859118 -> 64404/4102118166; Final.Roster 67129/4175451668 -> 72321/2240123517; GameplayScreen (2 hunks)
  107111/632580712 -> 107630/2820394701; MatchHud untouched; new Tests.Hud.FinalV5Round.spec 34966/479828830.
  Draft: Screen.RoundEnd, Screen.HitFlash (z 40), Overlays.RoundFlash, EnemyInkBorder.HitGoo=false, KillFeed Enter=Slide
  Rows=4 YouStrips=false RowsScale=1 + moved to the board spot (PositionV4 = old). Notes: survivors get no SPAWN wipe
  between Duel rounds -> words hold until the next RoundStart (<= 14 s); MATCH POINT drops the "ROUND n" band row.
  AT THE SWAP: Hud/StripFeed (FredokaOne, (41, 961.48), touch Rows[5]: lines 387, 665-680, 709-720) and Hud/HudPolish
  (goo + hit drops: lines 369, 488) read the live template -> retarget to the parked FinalV4.
- C1 applied by the lead (multi_edit): GameplayScreen 107630/2820394701 -> 107953/2894237145 (MagSize, ReloadEndsAt,
  ServerNow into the rig's Step input); compiles; the hunk present once.
- Swap-time spec retargets, applied BEFORE the swap (no-ops while FinalV4 is live; they pin the specs to the parked FinalV4
  after the swap). Helper `v4Hud(folder)` inserted after each spec's top-level ScreenCloner line; every
  `folder:FindFirstChild("GameplayHUDScreen")` / `(SCREENS.GameplayHUDScreen)` lookup now goes through it. (A first gsub
  also rewrote the helper's own lookup, making it recursive; fixed at once, before anything ran.)
  - GameplayHUDNew.spec 35486/849927472 -> 36050/422225532
  - StripFeed.spec 49516/3225868264 -> 49987/2326518012
  - HudPolish.spec 34843/2055906318 -> 35407/1309900604
  - HudRedesignAim.spec 21713/2740450077 -> 22277/1201063327
  - S1 CrosshairRig.spec 73558/104128562 -> 73712/3720736117 (clears ArcLook on its copy)
  - S2 CrosshairNew.spec 41707/78469837 -> 42057/194413019 (clears ArcLook on its copy)

## 2026-11-18 ~20:30 EST — cards verified, swap-time spec fixes

- Helper B (cards) done. Studio check of all 32 build scripts: every one MATCH its recorded bytes / checksum
  (Cards 88808 / 2395734415, FinalV5Cards.spec 37103 / 3589818213). `MatchHud.RoundEnd` (40107 / 1583348558) is the
  older match-end module of the same name, not ours; ours is `GameplayHUDNew.RoundEnd` (25388 / 1569530526, MATCH).
- Pre-swap retarget run V5Specs1: GameplayHUDNew 11/0, StripFeed 18/0, HudPolish 12/0, HudRedesignAim 7/0,
  CrosshairRig 41/0, CrosshairNew 16/0.
- Swap-time spec fixes flagged by B (ScriptEditorService single-match replace, all APPLIED):
  - Hud/GameplayHUDCards.spec 89869 / 1190911034 → 90208 / 2545247567: `cardTemplate()` takes the live template only
    when its GunSlots CardLook is nil or "Classic" (was `~= "Frames"`, which would have taken FinalV5's "Showcase").
  - CrossPlatform/TouchLayout.spec 54493 / 1584677543 → 54785 / 2166274717 and SuperJump/Map/MapHint.spec
    17403 / 3762735213 → 17695 / 1436349667: `layoutCards()` returns early on CardLook "Showcase" (the Showcase binder
    never resizes the Slot buttons, so the template's boxes are the rest boxes).
- Screen locked at 20:27 EST (CGSSessionScreenIsLocked): Edit captures and live playtests wait for an unlock.

## 2026-11-18 ~20:30–20:50 EST — the swap and its fallout

- **Swapped** (swap.lua pasted inline inside a ChangeHistory recording): live = FinalV5 (Enabled false, as FinalV4 was),
  parked = Drafts.GameplayHUDScreen_FinalV4.
- **First post-swap run (V5Swap1):** Hud/ 793 / 13 / 3, CrossPlatform 91 / 1 / 1, SuperJump/Map 84 / 0, UIKit 142 / 3 / 1,
  Audit/Hud 76 / 1. UIKit's 3 (UiFx / UiFxOoze reduced-motion cases) are the known pre-existing ones (same 3 in
  ShopLead_UIKit). The other 14 were the swap's:
  - specs still testing what FinalV5 replaces on purpose: Audit/Hud/GPress (G hint; V5 hides the key row, D18),
    Hud/InspectPill ×9 (V key pill, D18), Hud/HudScreens (5 rows; V5 Rows = 4, D7), Hud/FinalHud (KillFeed at
    StripFeed.LeftFrame; V5 moved it, PositionV4 keeps the old spot), Hud/HudOverlays (InkWarning font Fredoka; V5 = LG, D29);
  - one real defect: CrossPlatform/TouchLayout "INSPECT x HealthBar" at 962×601.
- **Spec fixes** (single-match replace, compile-checked, all APPLIED):
  - Audit/Hud/GPress.spec 8508 / 3596262909 → 8991 / 3428720712: rig() takes the parked FinalV4 when live is FinalV5.
  - Hud/InspectPill.spec 33437 / 2461390207 → 33820 / 4046506823: liveHud() takes the parked FinalV4 when live is FinalV5.
  - Hud/HudScreens.spec 87152 / 604645113 → 87360 / 225331600: expects the KillFeed's Rows attribute (else 5).
  - Hud/FinalHud.spec 29753 / 216394843 → 30349 / 4116656802: LeftFrame compared with PositionV4 when present; the feed
    must also end above Screen.HealthBar where there is one.
  - Hud/HudOverlays.spec 18575 / 899804326 → 18763 / 2836752441: InkWarning font LuckiestGuy on FinalV5, Fredoka otherwise.
- **The real defect: the health bar's touch spot.** A probe (a temporary non-Archivable copy of TouchLayout.spec,
  destroyed after) measured all 21 viewports: piece A's TouchPosition (0.207, 0.335) put the bar over the touch SETTINGS
  button on EVERY phone and tablet (only INSPECT was checked by the spec, and only 962×601 failed). No single
  TouchPosition at the old size clears SETTINGS / INSPECT / the map card / EMOTE / BOARD / the stick / the HUD parts on
  all sizes. GameplayScreen's device layouts also take a `TouchSize`, so the bar now sits in the free band between
  Roblox's top bar (58 px) and the map card, left-aligned with the card:
  - `TouchPosition` (0.104, 0, 0.125, 29), `TouchSize` (0.181979, 0, 0.25, −64) (the AR constraint fits the bar in it);
  - landscape phones: 0.72–1.0 of its size, 3–4 px above the card (844×390: 108 × 34 at [34, 61]); tablets and
    portrait: full size, above the card; 0 overlaps with GAP 2 on all 21 sizes (python check on the probe data);
  - old value kept as `TouchPositionA`; Note updated.
  - TouchLayout.spec 54785 / 2166274717 → 55165 / 1844666468: the INSPECT case now checks SETTINGS against the
    designer HUD too.

## 2026-11-18 23:03–23:40 EST (04:03–04:40 UTC): the screen unlocked — Edit previews, live Duel, two fixes

- Edit previews run inline (HTTP to 127.0.0.1 is blocked): `hud/code/preview_hud.lua`, `cards/code/preview_cards.lua`
  (draft line pointed at the live FinalV5), `crosshair/code/preview_bar_live.lua` (FreshRequire instead of the removed
  C5Drafts holder), the round preview (inline, the live template). Captures in `captures/edit/`; every preview removed.
- Cards: the gun renders looked soft only because Studio's viewport is 1249 × 640; at 2× (a UIScale on a copy) they are
  crisp. Three gun boxes compared with the board at 2× → `GunPanel` (61.5, 46, −6) / `GunPanelSize` (132, 90) on the
  live template (G1). Hud/FinalV5 66/0, GameplayHUDCards 20/0, GameplayHUDNew 11/0 after it.
- Live Duel: started without the playtest lock (mistake; the Settings session asked at 04:19 UTC — took
  `admin_dashboard/build/.playtest_lock` then, released at 04:24, messaged them both times). First Duel lost 0–3 while the
  helpers were set up; second Duel with BotService frozen (temp Script `PT_LeadScript` + BindableFunction `PT_Lead`:
  Hit / Place / Freeze / List; removed, bots unfrozen). Captures in `captures/live/`.
- Found live, fixed in Edit (`lead/fix/make_fix.py`, pushes `lead/fix/push_*.lua`, all "(match)"):
  - F1 RoundEnd: MATCH POINT under the "ROUND n" stamp → waits PointDelay 2.2 s. 25388/1569530526 → 26473/2318926051.
  - F2 Announce: a band row cut by the round-end words dried 0.64 s under WON → goes at once, not re-queued.
    120153/4270145074 → 120593/227189812.
  - Specs: FinalV5Round 34966/479828830 → 35662/2622596343; FinalAnnounce 81407/3057624805 → 82800/1778486704 (+1 case).
  - Hud/FinalV5 66/0, Hud/FinalAnnounce 30/0.
- Video comparison sheet: `captures/live/video_vs_live.jpg` (body hit, hit on you, ROUND WON, MATCH POINT).
