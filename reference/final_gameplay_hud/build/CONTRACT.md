# FinalGameplayHUD build: CONTRACT (2026-10-21)

The user asked: "Studio is open, build this entire plan. 1. Import from figma into Roblox Studio 2. Make sure everything is
under the WIP Place owned by Night X Liam. If there is anymore recommendations please do it", then "Open up multiple
chats/worktrees to speed this up".

- **Lead:** this session, "Splatoon GameplayHUD animations and interactions" [672ce6] (send it messages with SendMessage).
- **Spec:**
  - `reference/final_gameplay_hud/PLAN.md` (§2 goo kit and sizes, §3-§12 motion tables, §13 D1-D30 **all chosen**, §14 build
    outline, "Final look") and the page `page/index.html`;
  - the motion to port: `preview/src/final.js` (+ `src/kit.js`, `src/weapons.js`, `stage.css`), which every video was
    rendered from;
  - code facts: `code_map/MAP.md` (read from local copies on 10-21; re-check live before editing).

## Studio
- **Place:** WIP, studio_id `f25a5253-f018-42e7-afd6-ff40cae8f61e` (place 116196356143708, group 342089293 "NightKillerYT X
  LiamBorn" = the user's "Night X Liam"). Everything goes into this place.
- **Load tools:**
  `ToolSearch select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__screen_capture,mcp__Roblox_Studio__upload_image`.
- **Read first:** the memory note `~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/wip-place-codebase.md` (MCP
  limits, FreshRequire, the spec runner).
- **Peer sessions also use this Studio:** "Splatoon Top3 players UI" (match-end Top3 show), "Splatoon DeathScreen UI plan", and
  "HUDNew build: call-out, countdown + damage arc reskins". Do not edit their scripts.

### Shared-Studio rules (every session)
1. **Ownership:** edit only the scripts you own (table below). Need a change elsewhere? Message the owner.
2. **Editing existing scripts:** re-read the script just before editing it, and edit only with `multi_edit` exact strings.
   Never paste a whole file over a script you did not create.
3. **New scripts you create:** whole-file pushes are fine; verify them with a checksum (`(h*31+byte) % 2^32`).
4. **Playtests:** never start or stop one; the lead runs them. If Studio is in Play mode, wait. The lock dir
   `reference/admin_dashboard/build/.playtest_lock` (mkdir = take it; an `owner` file inside says who, what and until when)
   is held by whoever playtests.
5. **Specs:** run filtered specs only (`TestRunner.RunDetailed({ Filter = "<yours>" })` in a `task.spawn` that writes the
   summary to an attribute). Never run the full suite; the lead does.
6. **Records:** keep yours in `reference/final_gameplay_hud/build/<your piece>/`: `CHANGES.md` (what, why, checksums
   before/after), plus `before/` and `after/` copies of every script you touch.
7. **Memory:** don't write memory notes; the lead does.
8. **Reporting:** when you finish or get blocked, message the lead with your checksums and the live checks still owed.

## Names (fixed now so every piece binds the same tree)
- **Import (piece `import`):** `StarterGui.UI.Drafts.FinalGameplayHUDScreen_Import`. It is built from Figma 1059:1884 plus the
  page overlays `Group 492` 1189:497 / `Group 493` 1189:519 (Points splats) and `Announcement` 1213:823.
- **New template (lead):** `StarterGui.UI.Drafts.GameplayHUDScreen_Final`. It is cloned from the live `UI.GameplayHUDScreen`
  and keeps `Layout = "GameplayHUDNew"`; it sets `Design = "Final"` and `Version = "FinalV1"`. At the end the lead swaps it
  live; the Trythis template is parked as `Drafts.GameplayHUDScreen_TrythisCards`, with a rollback script.
- **Binder:** `…UIController.MatchHud.Screens.GameplayHUDNew` (lead only) binds a child module `Final` when Design == "Final",
  as it binds `Trythis`.
- **The lead's MatchHud hook:** one call `hud:OnEvent(name, payload, now)` for every bound event. GameplayHUDNew forwards it to
  `Final:OnEvent`, which hands Announce and Coins the events they need. Coins also keep the existing `OnReward(lines, now)`
  entry (MatchHud → GHN → Final → Coins).

### Template tree under `Screen` (Design = "Final"; 1920 × 1080 design px, AnchorPoint 0.5 everywhere)
Kept from today's template:
- `GunSlots` (cards), `Abilities`, `KeyBar`, `Player` (HP bar), `Crosshair`, `IncomingShot`, `EnemyHealthbar`,
  `EnemyInkBorder`, `Callout`, `KillBanner`, `ToastSlot`, `Actions`, `Version`, `ModeLabel` (hidden);
- `Countdown` (moved to the announcement spot by the lead: centre (960, 356.5), 140 × 140; D23);
- `Minimap` (the round map, moved to the top left as drawn);
- `KillFeed` (the strip feed; anchored bottom left by the feed piece, D1);
- `SpecialPrompt`: kept but never shown on Final (lane B replaces it); it stays for the rollback.
Removed: `Top` (the Trythis bar), `Leading`, `LeadingR` (D8), and the old `CoinFeed` (renamed `CoinFeedOld`, hidden, kept for
the rollback).
New:
- `Timer` (lead): `Panel` (9-slice slanted pill), `Gloss`, `Clock` (TextLabel), `Mode` (TextLabel), `ModeIcon`.
- `PointsL` / `PointsR` (lead): `Splat` (InkTint grey), `Gloss`, `Label` ("Points"), `Score`, `Drop1`-`Drop3`.
- `Top10` (roster piece, session final-roster): a hidden `CardTemplate` (`Splat` InkTint grey, `Gloss`, `Well` >
  `Avatar`, `Rank`, `Kills`, `Cross` ✕, `Ring`, `Hit`) that the module clones into `Card_<CombatantId>` at runtime, plus
  `Trophy` and `YouMark` (▼). The module builds missing parts at runtime from `build/import/assets.json` (card splat
  grey + gloss, trophy) so it can run before the template exists.
- `TagCounter` (lead): `Panel`, `Gloss`, `Icon`, `Kills`, `Streak`, `Shine`.
- `MapPlate` (lead): the "M MAP" plate (`Panel`, `Key` with `M`, `Label`).
- `Announce` (announce piece):
  - `LaneA` = the Figma Announcement plate: `Unit` (moves as one) > `Stretch` > `Plate` (`Body` 9-slice goo + `Drop1`-`Drop5`),
    and `Unit.Line` (RichText);
  - `LaneB` = the ability banner: `Unit` > `Plate` (`Body` + `Drop1`-`Drop5`), `Icon` (`Ring` + `Image`), `Name` (TextLabel +
    tier UIGradient), `Rest` (TextLabel " ready!"), `Key`.
  - The announce piece builds `Announce` itself at runtime if the template lacks it (from the goo-plate asset ids in
    `build/import/assets.json`), so it can run before the template exists.
- `CoinFeed` (coins piece): `Unit` (moves as one) > `Plate` (`Body` + `Drop1`-`Drop5`), `Coin`, `Amount`, `Reason`
  (RichText), `Smear`; plus `Bonus1`-`Bonus4` and `Hist1`-`Hist2` (`Coin`, `Amount`, `Reason`). Built at runtime too if missing.
- `Currency` (coins piece): `Panel` (9-slice), `Gloss`, `Coin`, `Amount`, `Shine`; and `FlyingCoins` (a holder for coin
  sprites).
Switches:
- `Screen:GetAttribute("GooFx")`: default true; false = the flat look, no sprays or drips (D26).
- `KillFeed:GetAttribute("FeedAnchor")`: "BottomLeft" on Final, nil = today's top right.
- `Screen:GetAttribute("PhoneLayout")`: default true = the D29 phone rules when the device is Touch.

## Ownership (one writer per script)
| Piece | Session | Owns (writes) | Done means |
|---|---|---|---|
| lead | this one | MatchHud (hook), GameplayHUDNew, new `GameplayHUDNew.Final` + `Final.Goo`, the template build and swap/rollback, MatchHud.Store + Shared.Types.Keys + MatchMachine (Streak attribute, overtime start), the full suite, playtests, the final CHANGES.md | Final live, suites green, playtested on TDM + CTF |
| import | final-import | the Figma import into Drafts, the art (InkTint splits, 9-slices, goo plate, droplets, coin, trophy, target icon), `build/import/assets.json` + README | `Drafts.FinalGameplayHUDScreen_Import` passes the skill's 11-size checks, assets.json lists every picture id |
| feed | final-feed | `GameplayScreen.StripFeed` (+ its spec `Hud/StripFeed`) | FeedAnchor "BottomLeft": rows left-aligned above the HP bar, newest at the bottom, mirrored wipe / exit, the Figma strip shape (10 px corners) + » arrow, team-ink names (you yellow), gold / red rows (D2-D5); today's top right unchanged without the attribute; touch = top right (D29) |
| coins | final-coins | new `GameplayHUDNew.Final.Coins` (+ spec `Hud/FinalCoins`) | M1-M7 + B1-B5 (PLAN §8-§9, with the 10-21 changes: no drips, calm pop with the line riding the plate, coloured splatted name), currency = `store.Profile.Currency` + this round's coins, coins fly to the pill, phone = main line only |
| roster | final-roster | new `GameplayHUDNew.Final.Roster` (+ spec `Hud/FinalRoster`) | R1-R9 (PLAN §5): one ranked row of the top 10 (both teams, splat cards in each player's team ink), you as the 10th with your real place when lower, the trophy on 1st jumping to a new 1st, yellow rank + ▼ for you (D7), order by kills (D6, KillBarModel.sort), pop-ins, kill sprays (Goo Fx), splatted grey / ✕ / droop, respawn pop + ring; phones = top 5 + you (D29); size ×0.85 toward (960, 176), its top 12 px under the Points splats (PLAN §2b) |
| announce | final-announce | new `GameplayHUDNew.Final.Announce` (+ spec `Hud/FinalAnnounce`), HudCallouts edits | lane A N1-N9 (the Figma plate, colours D30, queue rules, countdown sharing), lane B N8 (rarity colours, replaces the SpecialPrompt pill on Final), streaks for everyone from the record's `Streak` (fallback: MatchHud's KillFeats) |

## Goo kit API (lead writes `GameplayHUDNew.Final.Goo` first; coins and announce require it)
`local Goo = require(<GameplayHUDNew>.Final.Goo)`; pure functions of time unless noted. Ported from `preview/src/kit.js` +
`final.js`.
- Curves:
  - `Goo.land(t, preset, ts, sign) -> scale, rotDeg, alpha`, with `Goo.Presets.{Splat, Panel, Stamp, Dot, Wipe, PlatePop}`
    (PlatePop = { From 0.7, Peak 1.04, Hit 0.08, Settle 0.12, Turn 0 }, used with ts 2.2);
  - `Goo.dry(t, ts) -> scale, alpha` (shrink 15 %, fade; ends at 0.16 × ts);
  - `Goo.pop(t, dur, from, peak)`, `Goo.bump(t, dur, peak)`;
  - `Goo.jelly(t, amp, tau, hz) -> sx, sy`;
  - `Goo.wiggleCalm(t) -> sx, sy, rotDeg` (the calmed wiggle giggle: ×1.02 / ×0.96, 1.6° tilt, about 0.6 s; start it at
    land t − 0.18);
  - `Goo.outCubic`, `Goo.outBack`, `Goo.u01`.
- `Goo.plateMotion(at, xt) -> { sx, sy, rot, alpha }`: the calmed plate pop + wiggle + dry for a plate that appeared `at`
  seconds ago and started leaving `xt` seconds ago (xt ≤ 0 while holding).
- `Goo.dropNudge(i, at) -> scale, k`: droplet i flicks out from under the plate (k = how far still pulled in, 0..1;
  offset = (centre − drop) × k × 0.3).
- Colours (D30):
  - `Goo.Gold` = #FFDE36;
  - `Goo.teamInk(store, teamId) -> Color3` (the match palette's ink, with a lime / pink fallback);
  - `Goo.rich(text, color3?) -> string` (an escaped RichText `<font color>` span);
  - `Goo.Rarity[tier] -> { Gradient: ColorSequence, Ink: Color3 }` (the game's ItemRarity values).
- `Goo.enabled(screen) -> boolean` = the GooFx switch.
- Applying a plate's motion to a GuiObject `unit` (AnchorPoint 0.5): Size = base size × (sx, sy) and Rotation = rot. Alpha
  comes from `GroupTransparency` when `unit` is a CanvasGroup, else per part. Text sized by `TextScaled` rides along.

## Order
1. The lead writes this contract and starts the sessions, then writes `Final.Goo` (about 30 min; it messages "Goo ready").
2. import / feed / coins / announce start at once:
   - coins and announce read the code and plan, write their modules against these names (building missing parts at runtime),
     and require Goo once the lead says it's ready;
   - their specs build a fake Screen tree with these names.
3. The lead builds the template from the import as soon as import reports, wires `Final` into GameplayHUDNew + MatchHud, and
   messages each session when it can bind against the real template.
4. The lead runs the suites, swaps live, playtests TDM and CTF (holding the lock), fixes with each owner, and writes
   `build/CHANGES.md`.

## Lead's pulled checksums (2026-10-21, before any change; `bytes checksum`)
MatchHud 130801 2282628231 · GameplayHUDNew 89897 3116460032 · GameplayHUDNew.Trythis 67917 3424375660 ·
GameplayHUDNew.Cards 48273 2471435761 · MatchHud.Store 19664 61361296 · Models.KillFeats 4509 2407579280 ·
HudMotion 14449 3916907438 · Screens.HudCallouts 96860 2276932097 · GameplayScreen.StripFeed 55096 1068971436 ·
Shared.Types.Keys 19071 229143883 · MatchMachine 132203 3606091354 · Tests.Hud.GameplayHUDNew.spec 58106 1616508675 ·
Tests.Hud.HudCues.spec 34456 2709068288 · Tests.Hud.GameplayHUDCards.spec 66352 2294984709 ·
Tests.CrossPlatform.TouchLayout.spec 46010 579753081. Copies: `build/lead/before/`.

## Live now (lead, 2026-10-21 18:00; **19:08: the Final template is LIVE as UI.GameplayHUDScreen**, Trythis parked as
`Drafts.GameplayHUDScreen_TrythisCards`, rollback `build/lead/rollback.lua`)
- `GameplayHUDNew.Final`: 34807 bytes, checksum 3380070493 (source `build/lead/code/Final.lua`): Timer / PointsL / PointsR /
  TagCounter, the children Roster / Announce / Coins, the PointsL/R droplets painted with the splat's ink.
- `GameplayHUDNew.Final.Goo`: 21356 bytes, checksum 4041382628 (source `build/lead/code/Goo.lua`). Require it with
  `require(script.Parent.Goo)` from Final's children. Notes on the API above:
  - `Goo.plateMotion(at, xt)` returns a table `{ sx, sy, rot, alpha }`;
  - `Goo.applyUnit(unit, baseSize, motion)` applies it;
  - `Goo.rarity(tier)` (or `Goo.Rarity[tier]`) returns `{ Gradient, Ink }`;
  - `Goo.newFx(parent, designW, designH)` is the particle layer (`:Spray`, `:Drip`, `:Sparkle`, `:Ring`, `:Step(now)`,
    `:Clear`, `:Destroy`);
  - also `Goo.comma`, `Goo.ordinal`, `Goo.esc`, `Goo.rich`, `Goo.teamInk(store, teamId, myTeamId)` (= `store:TeamColor`),
    `Goo.Gold`, `Goo.Outline`, and `Goo.enabled(screen)` (GooFx).
- **The template exists:** `StarterGui.UI.Drafts.GameplayHUDScreen_Final` (built by `build/lead/template_final.lua`, art ids
  filled by `build/lead/fill_art.lua`; capture `build/lead/captures/template_lead_parts_edit.jpg`). Design = "Final",
  Version = "FinalV1", Enabled = false. Lead parts in screen design px:
  - `Timer` centre (959.64, 65.3), 230.69 x 110.59 (Glow, Panel, Time, RollOld, RollNew, Mode, ModeIcon);
  - `PointsL` centre (742.56, 82) / `PointsR` (1177.26, 82), 193.23 x 133.2 (Splat, Gloss, Label, Score, ScoreOld, Drop1-4 +
    Gloss); bottom edge y 148.6;
  - `TagCounter` centre (1767.2, 85.4), 241 x 73.1 (Panel, Gloss, Shine, Icon, Kills, KillsOld, Streak, StreakOld);
  - `Minimap` centre (145.4, 181.7), 232.3 x 256.7 (the circle centre (145.4, 169.6)); `Pill` = the M MAP plate, `Keycap` =
    the round M key, both under the circle;
  - `Countdown` (960, 356.5), 140 x 140; `CoinFeedOld` hidden; Top / Leading / LeadingR removed.
  - (18:20, `build/lead/template_sections.lua`) `KillFeed` bottom left at P(0.1203125, 0.8421096), DX/DY/DW/DH 41 / 857.48 /
    380 / 104, TouchPosition (0.9144568, 0.2217393), FeedAnchor = "BottomLeft" (the feed piece's numbers); `CoinFeed` and
    `Currency` copied from the import as drawn: the feed raised 60 px then x0.8 toward (961, 842) = centre (963.24, 753.20),
    230.40 x 176.64; the pill x0.85 toward (1887, 540) = centre (1774.12, 540.08), 225.25 x 44.88.
  - **Each piece bakes its own section into this draft** (authored parts, Archivable, no HudNewRuntime), touching only its
    subtree: roster `Top10`, announce `Announce`, coins the parts its module still builds (Bonus4, Currency.Shine, Smear,
    `FlyingCoins`). The lead does not rebuild
    the draft after that (a rebuild would drop the baked parts); fixes to the lead's parts are made in place.
