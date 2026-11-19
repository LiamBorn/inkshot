# Missions build — CONTRACT (lead: session "Missions page design plan", 2026-11-04)

The user (2026-11-04): "Look at the entire plan and implement it into Studio. 1. Make sure to import this frame from Figma
into Studio, make sure its scaled for all devices Mobile, Console, and PC. 2. Make sure all the features that are from the
plan are working with Studio. I might change some stuff after its implemented if needed." Then: "Open up multiple
chats/worktrees to speed up the process."

**The plan is the spec.** Read these before coding, and copy the plan's numbers, don't re-derive them:
- `reference/missions/PLAN.md`: §3 the Roblox look and tree, §4 element → system, §5 every tween (M1–M11), §5a ink
  (I1–I11), §5b effects (E1–E10), §5c/§5d textures and splats, §6 scaling and input, §8 decisions D1–D27.
  ALL ★ picks + the user's 11-04 calls (D22–D27) are the build.
- **The reference implementation:** `reference/missions/preview/missions.js` (+ `demos.js`, `missions.css`). Every
  motion, colour, splat and layout number in the videos comes from it: `MS.build`, `BOARD` (board px), `touchGeom`
  (phone / tablet), `BOARD.chipPos` / `chipPosReady`, `selectable()`, `ui.complete` (M11), `ui.claim`, `ui.resetGo`,
  `MS.BC` button colours. Port its behaviour into Roblox.
- **The look:** `reference/missions/videos/*.mp4` and `page/stills/*.jpg`. The page is
  https://claude.ai/artifact/EcG9VqqxCKZUcM5JGvz1BJ.
- **The frame:** Figma file `6bTQxv11dp3IMSu63qjgwm` ("Splatoon UI"), page InkShot, GROUP **FinalChallanges `1598:407`**
  (the user's spelling). The board is its `Base Color` rect, 1920 × 1080 at (−10757, 11342) (D21). Never edit the user's
  frame. Their hidden layers are template states: `Claimed (state)`, `Sure (state)`, the 7 extra ClaimButtons, and
  `Splat Bottom Right` in every ClaimButton.

## 0. Shared Studio rules (every session)

- **Studio:** WIP, `studio_id = 5bfbe2fc-ef4a-48c4-88ec-3846648332f5` since the second full Studio quit + reopen at
  06:26 EST on 11-05 (before: 5ba61b59-… from 22:25 EST 11-04, f675547e-…, b278d768-…, 01db3a33-…, 9645bafc-…; ids change on
  every reconnect: re-check with `list_roblox_studios` if a call says "not connected"). A fresh WIP load is already ~5.8 GB
  on this 8 GB Mac: keep calls small, and never run two heavy jobs (suite, playtest, big builder) at once.
  **Order after the 11-05 restart:** the Inventory live playtest (it holds `.playtest_lock`), then the Missions live
  playtest (the lead), then the Shop. Missions sessions: no Studio calls unless the lead asks. Load the tools with ToolSearch
  `select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__script_search,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__search_game_tree,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__screen_capture,mcp__Roblox_Studio__get_console_output,mcp__Roblox_Studio__upload_image,mcp__Roblox_Studio__list_roblox_studios`.
- **Read first:** the memory note `~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/wip-place-codebase.md`
  (tests, the MCP sandbox, FreshRequire, DevBridges, traps). Code-map memory notes:
  `final-settings-build.md` (the last menu built this way), `lobby-hud-polished-plan.md`, `quests-plan.md`,
  `quest-banner-live.md`, `lobby-minimal.md`.
- **HTTP to this Mac is BLOCKED right now** ("domain 127.0.0.1:<port> is not in the Assistant HTTP allowlist"). Probe
  once per push: `pcall(HttpService.GetAsync, HttpService, "http://127.0.0.1:8951/CONTRACT.md")`. If it works (the
  user may add the allowlist entry), use the lead's file server: `serve.py` on **127.0.0.1:8951**, root
  `reference/missions/build` (GET any file, `POST /save?dir=<your folder>&name=<file>`). If it doesn't:
  - create or replace YOUR OWN scripts with `multi_edit` (`old_string ""` = the whole content);
  - edit everyone else's scripts with `multi_edit`, exact strings only;
  - after every write, verify in execute_luau: `#Source` plus the sum `h = (h * 31 + byte) % 2^32`, against your local
    copy (`python3 ~/.claude/skills/roblox-ui-go-live/scripts/checksum.py <file>`);
  - big generated builders go inline into execute_luau, split into ≤ 40 KB pieces held in `_G.<yourname>` between
    calls (or a temporary non-Archivable ModuleScript you require), then `loadstring` the joined string;
  - pull live code with `script_read` (output over the cap is saved to a tool-results file as `N→line`: strip the
    prefixes for an exact copy and check it by checksum) or with execute_luau returning `string.sub(Source, a, b)` in
    ≤ 90 KB slices. execute_luau results over ~100 KB are cut off.
- **Never overwrite a script that changed under you.** Check its checksum before writing. Keep before / after copies
  plus checksums in your folder `reference/missions/build/<your session name>/`, and keep a `CHANGES.md` there.
- **Never start or stop a playtest.** The lead runs every playtest. Run only filtered specs (`Filter = "Missions"` or
  your own folder), never the full suite. A spec run that times out the call keeps running: read the
  `TESTS PASSED/FAILED` line from the newest `~/Library/Logs/Roblox/*Studio*_last.log`.
- **Locks** (shared with the Weapons and Shop builds):
  - Figma TEMP pages: `mkdir reference/admin_dashboard/build/.figma_lock` (it fails = someone holds it, wait). Write who /
    what into `.figma_lock/owner` and `rm -r` it once your TEMP page is deleted. Remove only YOUR TEMP page, by node id.
  - Playtests / full suites: `reference/admin_dashboard/build/.playtest_lock` (the lead only).
- **Other builds sharing this Studio (don't touch their files):**
  - **Weapons** (lead "Detailed Inventory plan with weapons"; sessions wf-import, wf-screen, wf-layout, wf-range,
    wf-specs): `UI.WeaponsScreen`, `Drafts.WeaponsScreen_Import`, `LobbyController.Screens.WeaponsScreen` + WeaponsScreenFinal
    / WeaponsFinalModel / WeaponsMotion, GunPreviewScreen's Range frame + the Test Range modules. Their contract is
    `reference/final_weapons/build/CONTRACT.md`.
  - **Shop** (lead "Detailed Shop Plan with videos"; systems session "Shop build: store systems (gems, packs, deals)"):
    `UI.WeaponShopScreen` (the Final shop), the Shop controller and its modules, StoreService, `LobbyController.shopFinal`
    / `WireShopBadge` / the Shop line of `soonRoute`, and the lobby HUD's "+" buttons (HudPolished).
  - **Inventory** (lead "Inventory detailed plan with animations"; sessions "Inventory build: …"): `UI.InventoryScreen`
    (the Final design), its Drafts, `InventoryController` and its modules (InventoryScreenFinal, InventoryInk, InventoryFx).
  - 19 peer sessions share this Studio: expect slow MCP calls; never Destroy or rename what you didn't create.
  - **Gems belong to the Shop's systems session:** a profile field `Gems` (additive at schema v12, no version bump),
    `ProfileView.Gems`, client `LobbyData.Gems`, and the pure helper `ServerScriptService.Server.Services.DataService.Gems`
    (`Gems.get(profile)`, `Gems.add(profile, amount) -> (ok, reason?)`, used INSIDE a `DataService:Update` mutator) plus
    `DataService:AddGems(player, amount)`. Missions grants gems only through `Gems.add`, inside its claim mutator. **PUSHED 2026-11-04 17:05 EST:** ProfileSchema
    71733 bytes / 1876010779, `DataService.Gems` 3162 / 3479034972 (`Gems.Max`, `get`, `check(profile, amount)`, `add`;
    reasons NotLoaded / BadAmount / NotEnough; a refusal leaves the profile untouched), DataService 18054 / 2906429992
    (`AddGems`). `ProfileAdapter LobbyData.Gems` comes in their next push. Re-check those sums before editing
    ProfileSchema. Their record and local copies: `reference/shop/build/systems/` (CHANGES.md, code/).
- **Hot shared scripts:** exact-string `multi_edit` only, and tell the lead before you push:
  - LobbyController (194/200 top-level locals: module fields only, no new top-level locals);
  - UiScreens, ScreenPolicy, InputRouting;
  - QuestController (+ QuestToast), HudPolished;
  - Networking.Remotes, RequestSchemas, Types.Net;
  - ProfileSchema / ProfileView / ProfileAdapter;
  - Tests.UIKit.Contracts.spec, Tests.QA.Integration.RemoteFuzz.spec, Tests.Damage.NoClientDamage.
- **Don't write memory.** The lead does. End your work with a short report to the lead (SendMessage `to: "Missions page design plan"`):
  what you pushed (paths + checksums), spec results, what's not done, and the live checks the lead owes.
- **No questions to the user.** The decisions are made (★ + D22–D27). If something is truly missing, ask the lead.

## 1. The shape of the build (the lead's calls)

- **Missions replaces PassScreen's design.** It keeps the ScreenGui name `PassScreen`, so Keys.UiScreens, ScreenPolicy
  (Menu layer, Order −1, Pop, `OpenWipe = true`) and the 25-screen counts stay as they are. The PASS tab already opens
  PassScreen (D1).
  - New template: `StarterGui.UI.Drafts.PassScreen_Missions`, gui attribute `Version = "Missions"`.
  - At the swap it becomes `StarterGui.UI.PassScreen`. Today's PassScreen (Version "QuestsPass" + its Minimal frame) is
    parked as `Drafts.PassScreen_QuestsPass` = the rollback.
- **The template keeps today's `Minimal` frame** (a copy, unchanged), because the SHOP tab still shows that coming-soon
  frame until the Shop build's Final shop is live (`LobbyController.soonRoute`).
  - Topic "Shop" → SoonMinimal on `Minimal` (as today).
  - Topic "Pass" → Missions on `Missions`, with `Minimal.Visible = false` BEFORE `UiScreens:Show`, so
    `UiScreens.showsMinimal` is false and the SPAWN wipe plays (E1). That's set in `soonRoute`, synchronously.
- **PassController** (live controller, edited by ms-screen) binds a new child module `PassController.Missions` when the
  gui has a `Missions` frame, alongside SoonMinimal. Shown / Hidden / Step / Press / Inspect / default selection go to
  whichever the gui's `Topic` names. `Inspect().Design = "Missions"`.
- **Data:** the server owns everything. `MissionsService` draws, counts, pays and resets. The client reads
  `ProfileView.Missions` through the new client `MissionsController`; the screen only shows it and sends requests.
- **Rewards wait for CLAIM (D3)** for the daily, special and track rows. The weekly quests keep paying at completion,
  as today (plan §2).

## 2. Template tree (binding names; ms-import builds it, ms-screen and ms-ink code against it)

All GuiObjects use AnchorPoint 0.5, 0.5 and Scale sizes (the user's standing rule). "Art" children are the imported
pictures; a part may hold more children than listed.

```
PassScreen (ScreenGui)  Version="Missions" DesignWidth=1920 DesignHeight=1080; IgnoreGuiInset=true; ScreenInsets=None;
│                       ResetOnSpawn=false; ZIndexBehavior=Sibling; Enabled=false
├ Minimal               today's coming-soon frame, copied unchanged (Shop topic)
└ Missions (Frame)      full screen
  ├ Background (Frame)  #FFC85C full screen (recolourable) > Pattern (ImageLabel: FinalChallanges' Pattern art)
  └ Board (Frame)       1920×1080 design, centred; UIScale "Fit" + UIAspectRatioConstraint 16:9 (MissionsLayout drives it)
    ├ SplatsBehind      SplatTL, SplatTR, SplatBR (ImageLabels, the green Map Voting splat; behind the list)
    ├ Left              the left column (pinned to the left edge on wide screens, D11)
    │  ├ RewardPanel    ImageLabel (the slanted panel art; reaches the screen's left / top / bottom)
    │  ├ SplatBL        ImageLabel ("Splats On Border", under the list's bottom-left)
    │  ├ Rail           Frame, ClipsDescendants (the Board Clip) > DailySplat (DAILY's selected-tab splat, at rest)
    │  ├ NextLabel      TextLabel "NEXT REWARD";  NextName TextLabel "KOI CRATE"
    │  ├ Ring           Frame > Glow, Track, ArcLeft > Half, ArcRight > Half (ImageLabel + UIGradient each: the
    │  │                usual two-half progress ring, #FF6A88 → #E8264E), Portrait (ImageLabel: the Koi Crate)
    │  ├ CountPill      > Label "18/19";  ClaimableTag > Art, Label "2 Rewards Claimable!"
    │  ├ DailyBtn       ImageButton > Art, Texture, Label "DAILY", TimerPill > Clock, Time
    │  ├ ResetBtn       ImageButton > Art, Label "RESET", Sure (hidden "SURE?"), TimerPill > Clock, Time
    │  └ BackBtn        ImageButton > Art, Label "BACK"
    ├ Centre
    │  ├ SubTabs        > RewardsBtn, ChallengesBtn (each ImageButton > ArtOn (green), ArtOff (dark), Texture, Label),
    │  │                  TabSplat (ImageLabel: the selected sub-tab splat, at the open tab's left end)
    │  └ List           Frame, ClipsDescendants > Challenges (ScrollingFrame), Rewards (ScrollingFrame)
    ├ Right             > Coins, Gems (each Frame > Icon, Holder, Amount, PlusBtn)
    ├ FlyLayer          Frame (reward icons in flight, droplets above everything)
    ├ FocusRing         Frame, hidden (gamepad: white 4 px UIStroke + green glow)
    └ Templates         Frame, Visible=false (the binder clones these)
       ├ SectionTag     > Art, Label ("SPECIAL CHALLENGES" / "DAILY CHALLENGES"; the Rewards list says "SEASON TRACK")
       ├ Card           > Shadow, Face (#282828, clipped top-right corner), Stripe (the green ready stripe), Title, Bar
       │                  (#151515) > Fill (UIGradient: green #AEFFBB→#49F365; Rewards tiers gold #FFDFA0→#FFC24A), Count,
       │                  Chips > Gem, Coin (each > Icon, Amount), ClaimBtn (ImageButton 128×46 > Art, Glow, Label "CLAIM",
       │                  Claimed (hidden "✓ CLAIMED"), Splat (hidden: the user's drawn CLAIM splat, I11))
       ├ Splat          ImageLabel: the white Map Voting splat (tinted by ImageColor3): click / selection splats
       ├ Drop           a round droplet
       └ FlyCoin, FlyGem
```

The card rows sit at the board's Y (§4 / `BOARD.slots`): Challenges = Special tag 199, R0 250, R1 340, Daily tag 452,
D0..D5 503 / 592 / 681 / 770 / 860 / 949. Chips use `BOARD.chipPos` (CLAIM hidden) and `chipPosReady` (CLAIM up).
The binder places cards from those numbers; the template's Card is one row.

## 3. Data: `ProfileView.Missions` (server → client; ms-systems owns the shape)

```lua
-- nil until MissionsService has drawn the player's first day
Missions = {
  Day = 20396,                -- UTC day index = floor(unix / 86400); DAILY / RESET reset at 00:00 UTC
  ResetsAt = 1762300800,      -- unix seconds of the next 00:00 UTC (both timers count to it)
  ResetUsed = false,          -- RESET used today (dimmed until ResetsAt; a 3rd press shows the E5 deny)
  Daily = {                   -- 6 rows, slot order, from QuestCatalog at Easy targets (D2)
    { Slot = 1, Id = "SplatEnemies", Title = "SPLAT 15 ENEMIES", Progress = 15, Target = 15,
      Coins = 250, Gems = 10, Done = true, Claimed = false },
    -- ... Slot 2..6
  },
  Special = {                 -- D5
    { Slot = 1, Id = "Daily3", Title = "COMPLETE 3 DAILY CHALLENGES", Progress = 0, Target = 3,
      Coins = 500, Gems = 0, Done = false, Claimed = false },              -- counts today's daily CLAIMS
    { Slot = 2, Id = "Weekly3", Title = "COMPLETE ALL 3 WEEKLY QUESTS", Progress = 1, Target = 3,
      Coins = 1000, Gems = 25, Done = false, Claimed = false },            -- the live weekly set; claimable once a week
  },
  Track = {                   -- D7: a 19-tier season track fed by claims
    Season = 1, Tier = 18, Tiers = 19, Xp = 140, TierXp = 200,           -- Tier = tiers reached; Xp toward the next
    Claimable = 2,            -- reached and not claimed
    Next = { Tier = 19, Title = "KOI CRATE", Kind = "Crate", ItemId = "KoiCrate", Amount = 1 },
    Rows = {                  -- all 19, tier order
      { Tier = 1, Title = "TIER 1 · 100 COINS", Kind = "Coins", Amount = 100, Reached = true, Claimed = true },
      -- ... Kind = "Coins" | "Gems" | "Item" (consumable / crate id) | "Title"
    },
  },
}
```

- Numbers to build (`Shared.Config.MissionsConfig`; the user may tune them later):
  - daily: 250 coins + 10 gems;
  - Special 1: 500 coins; Special 2: 1,000 coins + 25 gems;
  - XP: daily claim 50, special claim 100; TierXp 200; 19 tiers. Tier rewards come from the live catalog. Tiers 13–19
    follow the plan's stand-in (`missions.js` `D.track`): 300 coins, 2× coin boost, 15 gems, title INK MASTER, 500 coins,
    25 gems, KOI CRATE. Tiers 1–12 are your call from the same kinds.
- Sample data for fakes and previews = `missions.js` `MS.DATA` mapped into this shape (18/19, claimable 2, row 1 done).

## 4. Requests (c2s; owner `MissionsService`; ms-systems)

| Request | Payload | Answer (Notify) |
|---|---|---|
| `RequestClaimMission` | `{ Kind = "Daily" \| "Special" \| "Tier", Slot = int }` (Daily 1..6, Special 1..2, Tier 1..19) | `MissionClaimResult { Ok, Reason?, Kind, Slot, Coins, Gems, ItemId?, Amount? }` |
| `RequestMissionsReset` | `{ Day = int }` (the client's UTC day; MissionsController fills it, so a RESET sent before midnight and landing after is refused "Stale": ms-systems' call, 18:4x) | `MissionsResetResult { Ok, Reason?, Slots = { int } }` (the redrawn slots) |

Declare them in `Networking.Remotes` (c2s, burst / rate like RequestUseItem), add validators in `RequestSchemas` and
types in `Types.Net`. Add `Contracts.spec` entries (count 14 → 16) and `RemoteFuzz.spec` TEMPLATES. No result words in
the names (the NoClientDamage invariant).

**Announced by ms-systems 18:4x, NOT yet pushed (Studio timed out first; it will apply them on top of the Shop's
RequestSchemas 8277 / Types.Net 25187 / RemoteFuzz 24973, so the final sums will differ):** Remotes 15464 / 3635151554, RequestSchemas 8069 / 4194503366, Types.Net 25077 / 3015502455,
UIKit.Contracts.spec 20727 / 3339461220 (14 → 16), QA.Integration.RemoteFuzz.spec 25284 / 4072340219, QuestService 28506 / 3080298527
(`QuestService.Events`), QuestService.QuestTracker 27979 / 3204099614, MissionsController 14594 / 839180535, MissionsService 17782 /
3831125635 + MissionsCore 26630 / 2527589990.

## 5. Module APIs (binding)

**`Client.Controllers.MissionsController`** (ms-systems; loader conventions like QuestController, nothing yields in
Init / Start):
```
:GetView() -> MissionsView?                      ProfileView.Missions as last synced
.Changed : Signal(view)                          every new view table
:Claim(kind, slot) -> (sent: boolean, reason?)   fires RequestClaimMission
.ClaimResult : Signal(result)                    MissionClaimResult
:Reset() -> (sent, reason?)                      fires RequestMissionsReset
.ResetResult : Signal(result)
:ClaimableCount() -> number                      daily + special Done and not Claimed, + Track.Claimable (the PASS badge, D18)
:UseEnv(partial?) / :Stop() / :Inspect()         specs
.DevBridge (Studio)                              "State", "Fake" <view> (previews without the server), "Claim", "Reset"
```

**`PassController.Missions`**, the binder (ms-screen), required lazily by PassController:
```
Missions.bind(gui: ScreenGui, actions) -> binder
  actions = { Back = fn(), Claim = fn(kind, slot), Reset = fn(), Plus = fn("Coins" | "Gems"), Sound = fn(cue) }
binder:SetData(view: MissionsView?, coins: number, gems: number, serverNow: number)
binder:ClaimResult(result) / binder:ResetResult(result)   the CLAIM / RESET motions answer the server
binder:Shown() / :Hidden() / :Step(dt) / :Press(path) -> boolean / :GetDefault() -> GuiObject? / :Inspect() / :Destroy()
binder:SetDevice(kind?)                                   previews: "Phone" | "Tablet" | "Gamepad" | "Wide" | nil = real
```
Every motion runs off the binder's own clock in `Step(dt)` (deterministic specs), not off free-running tweens.

**`PassController.Missions.MissionsMotion`** (ms-screen; push it FIRST, ms-ink reads it): §5 as data,
`T.<Moment>.<Part> = { Time, Style, Dir, Delay, Stagger, From, To, Peak }`, as FinalSettings' SettingsMotion, plus:
```lua
MissionsMotion.Switches = { InkFx = true, InkSize = 0.6, InkTimeScale = 4, Textures = true, CornerSplats = true,
  ClickSplatSide = "Left", SelectSplat = "Click", ClickBurst = false, ClaimSplat = "OnClick", ClaimSelectSplat = true,
  ClaimReveal = "PopUp" }
MissionsMotion.Colors = { Green = #49F365, Red = #FF3D5E, Dark = #262626, Coin = #FCC604, Gem = #2E95FA,
  Claimed = #1B1B1B, Pink = #F3496E, CardHover = #343434 }
```

**`PassController.Missions.MissionsInk`** (ms-ink), built on `Client.UI.InkSplat` + FinalSettings' ink:
```
MissionsInk.new(layer: GuiObject, opts: { Splat = <Templates.Splat>, Drop = <Templates.Drop>, Size = 0.6, TimeScale = 4 }) -> ink
ink:ClickSplat(button, color, opts?) -> handle   lands at the left end (1.43 × height, 7.5 % in, −9°, behind the art),
                                                 6 drops, holds 0.35 s, dries 0.20 Quad In; opts.Centre for the "+" squares
ink:SelectSplat(button, on: boolean, color)      CLAIM only (D27): lands while selected (3 drops), dries when let go
ink:ClaimLand(claimBtn) / ink:ClaimDry(claimBtn, toColor)   I5 / I11: ClaimBtn.Splat lands with 10 drops, then
                                                 takes CLAIMED's #1B1B1B and dries (×0.85 + fade, 0.30 Quad In)
ink:TabSplat(splat, tab)                         I2: jumps to the tab 0.04 s after the switch and lands (6 drops)
ink:OpenFlash(panel)                             I1;  ink:Land(target, color, preset, opts)  I6 / I9
ink:Dot(target, color, drops)                    I7 / I8
ink:Close()                                      I10;  ink:Step(dt) / :Clear() / :Inspect() / :Destroy()
```
Droplet budget as the kit's: 10 High, 6 Medium, none Low.

## 6. Who owns what

| Session | Owns (creates) | Edits (exact strings) |
|---|---|---|
| **ms-import** "Missions build: Figma import + template" | `Drafts.MissionsScreen_Import`, `Drafts.PassScreen_Missions` (§2), uploads, `build/ms-import/` | the Figma TEMP page (lock) |
| **ms-systems** "Missions build: systems (daily, claim, track)" | `Shared.Config.MissionsConfig`, `Shared.Missions.*` (pure: day, draw, rules, track), `Server.Services.MissionsService`, `Client.Controllers.MissionsController`, `Tests.Missions.*` (server/model) | Remotes, RequestSchemas, Types.Net, ProfileSchema (field `Missions`, additive like Gems; AFTER the Shop's Gems lands: ask "Shop build: store systems"), ProfileView, the client profile path, QuestService / quest counting hooks, QuestToast (daily: "Claim it in Missions"), admin commands, Contracts / RemoteFuzz specs |
| **ms-screen** "Missions build: screen binder + motion" | `PassController.Missions` + `MissionsMotion` + `MissionsLayout`, `Tests.Lobby.Missions*` | PassController (the Missions branch), LobbyController (`soonRoute` Pass line, `WirePassBadge` like `WireShopBadge`), InputRouting (Q / E + LB / RB sub tabs, Back on PassScreen) |
| **ms-ink** "Missions build: ink splats" | `PassController.Missions.MissionsInk`, its spec | — |
| **lead** "Missions page design plan" | this contract, `swap.lua` / `rollback.lua`, the full suite, playtests, `build/CHANGES.md`, memory | — |

Order: ms-screen pushes MissionsMotion within ~30 min. ms-import messages ms-screen + ms-ink + the lead when
`Drafts.PassScreen_Missions` exists. ms-systems messages ms-screen when `MissionsController` is pushed. Until then, code
against these names with fakes (specs build a small fake tree; the sample view comes from `MS.DATA`).
