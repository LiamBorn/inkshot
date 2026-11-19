# Inventory build — contract (2026-10-13)

The user approved **every recommendation** in `reference/inventory/PLAN.md` (D1–D9) and asked to make it live.
The Inventory frame is a **temp frame** (the user will redesign the art later), so keep the binder/template seam clean.

Studio: WIP place, studio_id `a27e8ea9-90ae-4b1d-999c-7adee1ee2a46`. Read `~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/wip-place-codebase.md` first.

## Who does what
- **Coordinator (Inventory session)**: the client. `StarterGui.UI.InventoryScreen` template, `LobbyController.Screens.InventoryScreen` binder + `Motion`, ProfileAdapter fields, LobbyFlow/Hud wiring, Keys.UiScreens, ScreenPolicy, UIKit count specs, full suite, playtest.
- **Helper S (server)**: everything server-side below, plus its specs. Records in `reference/inventory/build/S/` (CHANGES.md, before/after copies of every script touched, checksums).

## HOLD: files owned by the Weapons-screen session until it hands over (2026-10-13)
Its server helper is mid-way through schema **v9** (Passives + Seen: ProfileSchema, Migrations, Fixtures.ProfileV9, Data specs, WeaponKills) and remotes **8 → 10** (RequestSetPassives, RequestMarkSeen in Remotes / RequestSchemas / Contracts.spec / RemoteFuzz). Ours stack on top: **schema v10**, **validators 10 → 12**.
Until the coordinator messages you "GO shared" (with the peer's checksums), you may only:
- create NEW modules (ConsumableConfig, ConsumableService + core, Tests.Inventory.*, the admin `item` command);
- edit crate-only scripts (CrateConfig, CrateService/CrateCore) and QuestService / Rewards / ProgressionService **if** you first grep that the Weapons session hasn't touched them today (header notes "2026-10-13 weapons screen");
- STAGE (write locally, don't apply) the exact multi_edit hunks for Remotes, Types.Net, RequestSchemas, ProfileSchema, Migrations (+fixture), Types.Player, Contracts.spec, RemoteFuzz, Data specs, in `build/S/staged/` with the anchor text each one matches.
New modules that need a not-yet-existing remote must not crash at boot: look the remote up lazily / guard on `Remotes.RequestOpenCrate ~= nil` until the hunk lands.

## Shared-file etiquette (other Claude sessions edit this Studio right now)
- Peers: "Weapon Plan UI redesign" (editing Keys.UiScreens, ScreenPolicy, LobbyController, InputRouting, UIKit/Lobby specs NOW) and "Guns & Ability equipping frame" (EquipController; MatchHud). **Do not touch those files.**
- Existing scripts: edit only with `multi_edit` exact strings. Before an edit, read the current text (never edit from memory); after, re-read the changed lines.
- Whole-file pushes only for scripts you created.
- Never start/stop a playtest. Run Filtered specs only (`RunDetailed({ Filter = "X" })`, in `task.spawn` writing to an attribute if long). Never the full suite.
- Don't write memory files.

## Server contract (Helper S)

### Remotes (Shared.Networking.Remotes, Types.Net, RequestSchemas)
```
RequestOpenCrate = c2s("OpenCrateRequest", "CrateService", 2, 0.67, "Inventory OPEN ×N: open Count (1-10) crates of CrateId on the lobby plate; validated by CrateService, answered on Notify CrateResult.")
RequestUseItem   = c2s("UseItemRequest", "ConsumableService", 3, 1, "Inventory USE: use one consumable (boost / quest reroll); answered on Notify UseItemResult.")
```
Types.Net: `OpenCrateRequest = { CrateId: string, Count: number }`, `UseItemRequest = { ItemId: string, Slot: number? }`.
RequestSchemas: `RequestOpenCrate = { CrateId = id(), Count = integer 1..10 }`, `RequestUseItem = { ItemId = id(), Slot = optional integer 1..3 }`.
Update the specs that pin remotes: `Tests.UIKit.Contracts.spec` (the c2s names count), RemoteFuzz TEMPLATES (one template each), NoClientDamage (names have no result words: fine), any NetValidators spec.

### Crates (CrateService)
- Handler for RequestOpenCrate → `CrateService:Open(player, crateId, count, { Lead = CrateConfig.MenuLead })`.
- New `CrateConfig.MenuLead = 1.6` (seconds): StartAt = server now + MenuLead for menu openings (admin `opencrate` keeps 0.35). Keep CrateConfig.spec green.
- Answer the opener with **Notify `CrateResult`** `{ Ok: boolean, Reason: string?, CrateId, Count, SessionId? , StartAt? , End? }` where Reason ∈ `Unknown | NotInLobby | BadCount | NotEnough | Busy | Error`, and End = StartAt + CrateMath.times(...).End (seconds, server clock = `workspace:GetServerTimeNow()` base) so the client knows when the show ends. The existing Notify `CrateShow` broadcast is unchanged.

### Consumables (new)
- `ReplicatedStorage.Shared.Config.ConsumableConfig`:
```
Items = {
  XpBoost     = { Name = "2× XP Boost",   Kind = "Boost", Boost = "Xp",    Minutes = 30, Order = 1, Desc = "Double XP from every match you play for 30 minutes. Using another adds 30 more minutes." },
  CoinBoost   = { Name = "2× Coin Boost", Kind = "Boost", Boost = "Coins", Minutes = 30, Order = 2, Desc = "Double coins from every match (and every splat bonus) for 30 minutes." },
  QuestReroll = { Name = "Quest Reroll",  Kind = "QuestReroll",                         Order = 3, Desc = "Swap one of this week's quests for a brand new one. Your progress on it resets." },
}
MaxOwned = 999, MaxBoostMinutes = 600 (stacking cap), Multiplier = 2,
QuestRewards = { [1] = "XpBoost", [2] = "CoinBoost", [3] = "QuestReroll" } -- the consumable each weekly quest slot also pays
```
- Schema **v10** (Migrations step 9 → 10, fixture + spec): `Consumables = {}` (`{ [ItemId] = count }`, 0..MaxOwned, only known ids kept), `Boosts = {}` (`{ Xp = unixUntil?, Coins = unixUntil? }`). ProfileSchema types/validate/reconcile; `toView` adds `Consumables` (clone) and `Boosts` (clone). Types.Player.
- `ServerScriptService.Server.Services.ConsumableService` (+ pure core child): `:Give(p, id, n)`, `:Count(p, id)`, `:Use(p, id, slot?)`, `:BoostActive(p, "Xp"|"Coins") -> boolean`, `:Multiplier(p, kind) -> number`.
  - Boost use: `until = max(now, until or 0) + Minutes*60`, capped at now + MaxBoostMinutes*60; count -1; one DataService:Update.
  - QuestReroll use: needs a slot 1..3 of an **unfinished** quest; calls a new QuestService reroll (draw a different quest for that slot, progress 0) in the same update if possible; Reason `NoSlot | QuestDone | NoQuests`.
  - Answer **Notify `UseItemResult`** `{ Ok, Reason?, ItemId, Until?, Slot? }`.
- Rewards: the match payout multiplies XP by `Multiplier(p, "Xp")` and coins by `Multiplier(p, "Coins")` (find where match XP/coins/kill coins are granted: ProgressionService / Rewards / KillRewards). Keep existing specs green; add a spec.
- Weekly quests: when a quest slot completes, also `Give(p, QuestRewards[slot], 1)` (D2: consumables come from quests first). Mention it in the quest toast payload if that is cheap (optional field `Item`).
- Admin command `item <players> <id|all> <1..100>` (alias `giveitem`, `consumable`) in AdminService.Commands, mirroring `crate`.

### Specs
New folder `ServerStorage.Tests.Inventory` (create scripts with multi_edit under a plain name, then rename to `X.spec`): `ConsumableService.spec`, `RequestOpenCrate.spec` (+ CrateResult reasons, MenuLead), `Migrations` v10 coverage in the existing Data specs. Run Filters `Inventory`, `Crates`, `Data`, `UIKit/Contracts`, `Security` (RemoteFuzz/NoClientDamage).

## Client contract (coordinator) — what the server must deliver
- `PlayerDataSync` view: `Crates`, `Consumables`, `Boosts` (unix until).
- `Notify CrateResult` (above), `Notify CrateShow` (unchanged), `Notify UseItemResult`.
- Remote names exactly `RequestOpenCrate`, `RequestUseItem`.

---------------------------------------------------------------------------------------------------------------------
# Client contract (added 2026-10-13: the user asked to "open other chats" → helpers C1 + C2 in parallel)

Everything client-side lives in the NEW controller `StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController`
(a stub exists; Bootstrap/Loader boots every ModuleScript in Controllers). **LobbyController is NOT touched by C1/C2** —
the coordinator adds the small hooks there when the Weapons session hands over (LobbyFlow "Inventory" screen id → UiScreens
shows `InventoryScreen`; Hud InventoryBtn → open; `LobbyController:Back()`; Hud badge).

Template (built by the coordinator, editable): `StarterGui.UI.Drafts.InventoryScreen` (moves to `StarterGui.UI.InventoryScreen`
when Keys.UiScreens gets it). Builder: `reference/inventory/build/C/template/build_template.lua` (re-run = rebuild; ask the
coordinator for template changes, don't hand-edit it). Part map (all under `InventoryScreen`):
```
Backdrop (full dim)            Screen.Stage (16:9 design 1920x1080, aspect-locked)
Screen.Stage.Heading (title)   Screen.Stage.Tabs.{AllBtn,CratesBtn,ConsumablesBtn}  (attr Tab = All|Crate|Consumable;
                                 Tabs attrs SelectedGradient / IdleGradient = ColorSequence for Face.UIGradient)
Screen.Stage.Currency.{Gems,Coins}.Counter.{Text,Shadow}   Screen.Stage.BackBtn   Screen.Stage.Footer.Text
Screen.Stage.Panel.{Rim,Body,Bubbles,Grid(ScrollingFrame, design 1644x652),Empty}
Screen.PopupDim (full)         Screen.PopupStage.Popup.Card (PopupStage = a second 16:9 stage above the dim) (design 920x684; UIScale "Pose"; Rim gradient = item colours)
  Card.CrateView.{Title,Sub,Showcase{Rays,Glow,Item,Sparkle1-3,Own.Title},Odds{Header,Row1-5{Pill.Text,Track.Fill,Pct.Text},
                  Refund.Line.Text},Buttons{ContentsBtn,Open1Btn,Open5Btn,Open10Btn (Face{Small,Big,Icon?},Lock,Need.Text)},Hint}
  Card.ContentsView.{Title,Sub,BackPill,List(ScrollingFrame design 848x470),Fineprint.Text}
  Card.ConsumableView.{Title,Sub,Showcase{...},What{Header,Desc.Text,Status{Fill,Label.Text}},UseBtn,Stamp}
  Card.CloseBtn (Settings')
Screen.Templates (Visible=false): Section{RuleL,RuleR,Label.Text,Badge.Count}, Tile(ImageButton DripStyle=Ooze:
  Hover, Drip1, Drip2, Body{Pose UIScale, Card{UIGradient,Rays,Halftone,Gloss}, RimLine, Icon, NameBand, ItemName.Text,
  Count.Title{Text,Shadow}, New, Timer.Text}), Well, TierRow{Chevron,Pill.Text,Info.Text,Stars.Text},
  SkinRow{Highlight,Well.Gun,SkinName.Text,Sub.Text,Pct.Text,Owned{Check,Line.Text}}
```
Text pairs "Text"/"Shadow": write with `UiFx.SetText(textLabel, s)` (also sets the Shadow copy).
UiScreens clones the ScreenGui into PlayerGui and runs `UiFx.BindAll` (every button gets hover 1.04 / press 0.95 via a
UIScale "UiFxScale", its "Hover" child as the hover layer, Drip1/Drip2 ooze with DripStyle "Ooze"). Never add a second
UIScale to a button; animate inner frames (the "Pose" UIScales).

## C1 — presentation: `InventoryController.InventoryScreen` (binder) + `InventoryController.InventoryModel` (pure) + `InventoryController.Motion` (pure)
```
InventoryScreen.bind(gui: ScreenGui, actions: Actions) -> Binder
Actions = { Back: () -> (), Open: (itemId: string, count: number) -> (), Use: (itemId: string, slot: number?) -> (),
            Seen: (itemId: string) -> () }
Binder:
  :SetState(state: State)        -- rebuilds the grid only when the item list / tab changes; counts / timers update in place
  :PlayEntrance(now: number?)    -- at the wipe's reveal (title Splat, tabs Dot 0.05 apart, panel from x0.94, tiles wave
                                 -- 0.14 + 0.035*(row+col), counts Stamp +0.16, NEW Dot +0.12) — preview/src/inventory.js
  :Step(dt: number)              -- every frame while shown (hover, bob, drips are UiFx's, NEW wobble/shine, pop-up, timers)
  :OpenCard(itemId) / :CloseCard() / :IsCardOpen() -> boolean / :CardItem() -> string?
  :Throw(itemId) -> number       -- OPEN accepted: crate squash + leap + card shake + dry; returns seconds until done
  :Feedback(kind, itemId, reason?) -- "OpenRefused" | "UseRefused" (shake + notice line), "Used" (ACTIVE!/REROLLED! stamp)
  :PunchCount(itemId)            -- the count stamp punch (after the show)
  :Reset()                       -- hidden: close the card, clear transient motion
  :GetDefault() -> GuiObject?    -- gamepad default selection
  :Inspect() -> { [string]: any }   :Destroy()
State = { Crates: {[id]: number}, Consumables: {[id]: number}, Boosts: { Xp: number?, Coins: number? } (unix until),
          Now: number (unix, os.time()), Coins: number, Gems: number, OwnedSkins: {[skinId]: boolean},
          New: {[itemId]: boolean}, Busy: boolean (an opening runs: every OPEN greyed) }
```
- Items: crates from `CrateConfig.List` (counts > 0; NEW first, then Value desc), consumables from
  `ReplicatedStorage.Shared.Config.ConsumableConfig` (made by helper S; **require it lazily with a fallback copy of the
  contract's table** so the client works before it exists). Looks (tile gradient top/bottom, rim) = preview's CRATE_LOOK /
  CONSUMABLE_LOOK in `reference/inventory/preview/src/inventory.js`.
- Crate icons: ViewportFrame with `Client.Crates.CrateModels.build(crateId, 3.4).Model` (3/4 view like the preview icons,
  slow turn in the pop-up). Consumable icons: `ConsumableConfig.Items[id].Icon` image id if present, else a fallback
  (XpBoost potion / coin / dice: coordinator will upload art and give ids). Contents gun icons:
  `Controllers.LobbyController.WeaponModels.icon(container, itemId, skinId)`.
- Contents rows: best tier first, per-skin % = tier % / skins in tier (format "8.75%", "10%", "3%"), OWNED + refund
  (`CrateConfig.refundOf`) when `OwnedSkins[skinId]`.
- OPEN ×N locked when count < N (grey `Tabs` IdleGradient-like grey, Lock, "NEED k MORE", shake on press, no action) and
  every OPEN locked while `Busy`. Quest Reroll's Use asks for a quest slot: v1 = slot of the first unfinished quest is
  chosen by the controller → Binder calls `actions.Use(id, nil)`; keep it simple.
- Motion = the preview's (PLAN.md §5) through `Client.UI.InkSplat` (TimeScale 4 entrances; feedback full speed; pop-up
  at 2×). Reduced motion is ignored game-wide (UiFx.IsReducedMotion() is false unless the rollback attribute is set).
- Specs (pure + an Edit-mode bind against a clone of the Drafts template): `ServerStorage.Tests.Inventory.InventoryModel.spec`,
  `InventoryScreen.spec`, `InventoryMotion.spec`.

## C2 — controller: `InventoryController` (replace the stub) 
- Init: `Net.Client.On("PlayerDataSync")` (view.Crates, view.Consumables, view.Boosts, view.Inventory.Coins, skins owned
  from view.Inventory.Items[].SkinId; tolerate missing fields), `Net.Client.On("Notify")`: Kind "CrateResult" (S), "UseItemResult"
  (S), "CrateShow" (Data.UserId == LocalPlayer.UserId → this opening's end = StartAt + CrateMath.times(#Items, best, CrateId).End,
  + 2 s when #Items ≥ 2 (results strip), + 0.5 otherwise; clock = workspace:GetServerTimeNow()).
- Start: `task.spawn` → `UiScreens:WaitFor("InventoryScreen", 60)` (exists only after the coordinator registers it; until then
  also accept a DevBridge "Mount" that clones `StarterGui.UI.Drafts.InventoryScreen` into PlayerGui for testing), bind
  `InventoryScreen.bind(gui, actions)`; `UiScreens.Shown` / `Hidden` → binder:PlayEntrance after the open wipe's hold
  (0.35 s) / binder:Reset; RenderStepped → binder:Step while shown.
- actions.Open(id, n): `Net.Client.Fire("RequestOpenCrate", { CrateId = id, Count = n })` (pcall; the remote may not exist
  yet → binder:Feedback("OpenRefused", id, "Unavailable")); hold the shown count for that crate (don't drop it when the
  sync arrives) until the return.
- CrateResult Ok → binder:Throw(id) → `UiScreens.OpenWipe`-style cover: require `Controllers.UiScreens.OpenWipe` and
  `OpenWipe.Open("InventoryScreen", onCovered = UiScreens:Hide("InventoryScreen", { Transition = "None" }))` — the flow
  still thinks the Inventory is the screen (LobbyController untouched). When this opening's end arrives (from CrateShow),
  `UiScreens:Show("InventoryScreen", { Wipe = true, OnReveal = function() binder:PlayEntrance(); binder:PunchCount(id) end })`
  and release the held count. Not OK → binder:Feedback("OpenRefused", id, Reason). Deployed meanwhile → no return.
- actions.Use(id, slot) → `Net.Client.Fire("RequestUseItem", { ItemId = id, Slot = slot })`; UseItemResult Ok → binder:Feedback("Used", id).
- actions.Back → `require(Controllers.LobbyController)` and call `LobbyController:Back()` **if it exists** (the coordinator adds it),
  else `UiScreens:Hide("InventoryScreen")`.
- New = items whose count rose since the join (session baseline), cleared by actions.Seen / opening the card.
- Public: `:Open()` (asks LobbyController:OpenScreen("Inventory") if it exists, else UiScreens:Show), `:GetBadge() -> number`
  (unopened crates + NEW consumables), `.BadgeChanged` Signal, `:GetState()`, `:Inspect()`; Studio DevBridge
  (BindableFunction child "DevBridge"): "State", "Mount", "Open", "Close", "Press" {Path}, "FakeData" {Crates, Consumables, Boosts}.
- Specs: `ServerStorage.Tests.Inventory.InventoryController.spec` (pure parts: show end maths, held counts, badge, NEW baseline).

## Both C1 and C2
- Same etiquette as S (top of this file): new modules only; multi_edit for existing scripts (none expected); never playtest,
  never full suite, **never viewport screen_capture** (the coordinator does previews: ask it via SendMessage to "main");
  Filtered specs `RunDetailed({ Filter = "Inventory" })`.
- Records: `reference/inventory/build/C1/` and `build/C2/` (CHANGES.md, local copies of every module, checksums).
- Push big sources the memory-file way (local http server on 8893 serves `/Users/liamsantos/Roblox Splatoon/reference`;
  `HttpService:GetAsync("http://127.0.0.1:8893/inventory/build/C1/code/X.lua")` then `ScriptEditorService:UpdateSourceAsync`
  or `.Source =` for a module you created).
- C1 and C2 talk directly when the interface needs a change (SendMessage to each other by the names the coordinator gives),
  and tell the coordinator.

## Consumable icon art (uploaded by the coordinator 2026-10-13; source PNGs in build/art/)
`ConsumableConfig.Items[id].Icon`: XpBoost = "rbxassetid://101572024976062", CoinBoost = "rbxassetid://76431255525009",
QuestReroll = "rbxassetid://135136708363230" (512x512, transparent, sticker outline already baked in). C1's fallback table uses the same ids.

## Template rename (2026-10-13): no child may be called `Name` (it shadows the Name property): Tile.Body.Name → Tile.Body.ItemName, SkinRow.Name → SkinRow.SkinName.

## Template change (2026-10-13, 2): the pop-up moved out of Stage: `Screen.PopupStage.Popup.Card` (PopupStage is 16:9 like Stage, ZIndex above Screen.PopupDim).
