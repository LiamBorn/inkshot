# LobbyHUDNew build: contract between the three sessions

2026-10-19. The user asked to "go with the recommendations and import and implement everything for the new LobbyHUD"
(plan: `reference/lobby_hud_new/PLAN.md`, all decisions D1–D13 take their ★), then "open up multiple chats to
speed this up". Three sessions share one Roblox Studio (WIP place, studio id `afe0ba5c-3fcc-4290-a1ee-de658b11b7c3`)
and this folder. A fourth, unrelated session ("Splatoon GameplayHUD animations and interactions") also works in that
Studio on the match HUD.

| Session | Builds | Owns (only these) |
|---|---|---|
| **Lead** (the session that started you) | The new lobby HUD itself; every shared file; the swap; the full suite; the playtest | everything not listed below |
| **Gamemodes** | D1: the InkShot **Gamemodes** screen (Figma 962:26) — import, runtime template, controller, spec | see §2 |
| **Pass** | D2: the **Pass** screen = this week's quests in the lobby — template, controller, spec | see §3 |

## 0. Studio rules (everyone)

- **Edit mode only.** Never start or stop a playtest. If Studio is in a playtest, wait; don't act in it (it may be
  the user's or a peer's).
- **Never run the full test suite.** Run only your own spec file through the TestRunner filter
  (`~/.claude/skills/roblox-ui-go-live/scripts/studio/run_tests.lua`). The lead runs the full suite at the end.
- **Scripts:** create / change only your own scripts. Push with the go-live skill's checksum-verified manifests
  (`gen_push.py`) or `multi_edit`, and confirm the Studio checksum afterwards (`checksum.py`).
- **Instances:** only your own `StarterGui.UI.Drafts.<YourScreen>_*` and your own preview clones (destroy them when
  done). Wrap every change in a ChangeHistory recording.
- **Never touch:** any live screen in `StarterGui.UI` (do NOT move your screen into `StarterGui.UI`: the lead does that
  at the swap, together with `Keys` / `ScreenPolicy`, because UiScreens' boot check counts the screens), anything named
  `Drafts.LobbyScreen_*`, `LobbyController` and its children, `UiScreens` and its children, `QuestController` and its
  children, `Shared.Types.Keys`, `Client.UI.SoonBubble`, specs other than your own, and the match HUD peer's files
  (`StarterGui.UI.GameplayHUDScreen`, `Drafts.GameplayHUD*`, `MatchHud.Screens.GameplayHUDNew` and children,
  `ServerStorage.Tests.Hud`).
- **Local ports** (check `lsof -ti tcp:<port> -sTCP:LISTEN` first; refuse one that answers): lead 8951–8952,
  Gamemodes 8961–8964, Pass 8971–8974. Headless Chrome DevTools ports: Gamemodes 9981–9982, Pass 9983–9984.
- **Figma** (file `6bTQxv11dp3IMSu63qjgwm`, "Splatoon UI"): only the Gamemodes session writes to it (its TEMP import
  page), and deletes that page when done.
- Blocked, or need a change in a file you don't own? Message the lead session with SendMessage and keep going on
  something else meanwhile.

## 1. What the lead provides (code against these; they land during the build)

| Thing | Contract |
|---|---|
| Screen names | `"GamemodesScreen"` and `"PassScreen"` (ScreenGuis in `StarterGui.UI` after the swap). Read them as `(Keys.UiScreens :: any).GamemodesScreen or "GamemodesScreen"` (the InventoryController pattern), never assume the key exists. |
| Opening | LobbyFlow screen ids `"Gamemodes"` and `"Pass"`, one level above the lobby like the Inventory. The lobby HUD's buttons call `LobbyController:OpenScreen("Gamemodes" / "Pass")`; the flow shows your screen with `UiScreens:Show`. **Your controller never shows its own screen.** |
| ScreenPolicy | `GamemodesScreen` = Menu layer Order 5, `PassScreen` = Menu Order 6; both `Transition = "Pop"`, open / close sounds, `OpenWipe = true` (the lobby SPAWN splat wipe covers the switch, like the Inventory). Menu is exclusive: the lobby HUD fades out under you. |
| Back | `LobbyController:Back()` (exists). Backspace / pad B on your screen run the same through the lead's InputRouting. |
| Gamepad default | (added 2026-10-19) LobbyController's showScreen overwrites a screen's default selection each time it shows it (nil for screens it doesn't know), so register yours in its new table: `LobbyController.Defaults = LobbyController.Defaults or {}`, then `LobbyController.Defaults["GamemodesScreen" / "PassScreen"] = function(): GuiObject? return <your default> end` (it is called in a pcall when the screen shows). Don't call `UiScreens:SetDefaultSelection` yourself. |
| Join | `LobbyController:Spawn(): boolean` (new): back to the lobby screen, then presses its SPAWN exactly like a click (so the Equip frame opens first; between rounds the press queues as SPAWNING...). `true` = pressed. Call it through a lazy, pcall-guarded require of `script.Parent.LobbyController`, and fall back to `:Back()` if the method is missing. |
| "Soon!" | `Client.UI.SoonBubble` (`StarterPlayer.StarterPlayerScripts.Client.UI.SoonBubble`, new): `SoonBubble.show(button: GuiObject, options?) -> boolean` shakes the button ±10° for 0.45 s and lands a dark "Soon!" ink bubble above it that dries after 1.35 s (plan M12). Options `{ Text: string?, Shake: boolean? }`. Pure helpers `SoonBubble.pose(t)`, `SoonBubble.shake(t)`; `SoonBubble.Manual = true` stops its own RenderStepped loop and `SoonBubble.Step(now)` steps it (specs). Require it lazily with pcall until it exists. |
| Version line | Reuse `LobbyController.LoadoutModel.version(game.PlaceVersion, countryName, pingMs)` → `"v12544 (BETA) • United States • 31ms"` (pure; `LoadoutModel.Countries` maps ISO codes). Country = `LocalizationService:GetCountryRegionForPlayerAsync(player)` in a pcall, ping = `player:GetNetworkPing() * 1000` refreshed every 1 s while shown (`WeaponsScreenV2` lines ~1103-1111 and ~1405-1414 do exactly this). |
| Headshot | `"rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"` with the local player's UserId. |
| Colours / motion | Lobby ink lime `(178, 240, 44)`, ink dark `(10, 7, 18)`, hover yellow `(255, 226, 64)`. Motion kit `Client.UI.InkSplat` (TimeScale 4: everything at 1/4 speed, the user's 10-09 pick) and `Client.UI.UiFx` (`UiFx.Button(btn, { HoverScale = 1, PressScale = 1, SelectionRing = false })` when you draw your own hover). `UiFx.IsReducedMotion()` is false game-wide today (the user's pick). |

## 2. Gamemodes session (D1)

**Design:** Figma Splatoon UI › InkShot › group **Gamemodes** `962:26` (1920 × 1080). A render is at
`reference/gamemodes_figma_export/figma_group.png`. Two sections of mode cards (COMPETITIVE: 1v1, 2v2, 3v3, 4v4 and
the locked RANKED SEASON 1 "Unlocked at level 100"; the second section, whose header also reads "COMPETITIVE" in the
design but whose cards are tagged ARCADE: Gun Game, Team Deathmatch, Free For All), a party row (your slot + 3 "+"),
a red BACK button and the version line.

**Steps**
1. **Import** with `~/.claude/skills/figma-roblox-ui-import/SKILL.md` (read it, its references and gotchas) into
   `StarterGui.UI.Drafts.GamemodesScreen_Import`, export folder `reference/gamemodes_figma_export/`. Leave out the
   Roblox top-bar mock (top left) and the background picture (the 3D lobby shows behind; add a dim backdrop at
   runtime / in the template, never `Active`). Use `--board` (it is a composed menu). Every part separate and
   editable, buttons as ImageButtons, texts as TextLabels, anchors 0.5, 0.5 everywhere, checks at 11 sizes. Keep the
   design's texts as they are (flag the second "COMPETITIVE" header in your report; don't change it).
2. **Runtime template** `StarterGui.UI.Drafts.GamemodesScreen_V2` built by a script
   (`reference/gamemodes/build/template_v2.lua`, go-live skill step 3). Required parts (the lead's specs pin these):
   - every mode card an `ImageButton` named `<Mode>Card` with string attribute `ModeId`: `Duel1v1Card` (`"Duel"`),
     `Duo2v2Card` (`"Duo"`), `Trio3v3Card` (`"Trio"`), `Squad4v4Card` (`"Squad"`), `RankedCard` (`"Ranked"`),
     `GunGameCard` (`"GunGame"`), `TeamDeathmatchCard` (`"TeamDeathmatch"`), `FreeForAllCard` (`"FreeForAll"`);
   - `Screen.BackBtn` (GuiButton), `Screen.Version` (TextLabel), `Screen.Party.Me` (headshot ImageLabel inside the
     slot) and `Screen.Party.Invite1..3` (GuiButtons);
   - gui attributes `Version = "InkShotGamemodes"`, `Figma = "962:26 Gamemodes"`, `DesignWidth = 1920`,
     `DesignHeight = 1080`; ScreenGui `Enabled = false`, `IgnoreGuiInset = true`,
     `ScreenInsets = DeviceSafeInsets`, `ZIndexBehavior = Sibling`, `ResetOnSpawn = false` (as the other Figma
     screens); **keep the import's `Scaler` LocalScript** (every live screen has the same one, 4123 bytes, checksum
     4277262801: it keeps strokes / shadows / big text proportional); every GuiObject anchored 0.5, 0.5; no
     full-screen `Active` frame.
3. **Controller** `StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController` (ModuleScript; the
   client Loader boots every module in `Controllers`: `Name`, `Dependencies = { "UiScreens" }`, `Init`, `Start`,
   nothing yields in require / Init / Start). Model it on `InventoryController` (binding when UiScreens binds the
   screen, Shown / Hidden, the Studio DevBridge). It must stay inert, with no warnings, while `GamemodesScreen` does
   not exist (it won't until the swap).
   - **Join card = Team Deathmatch** (the rotation plays TDM and CTF today; the design has no CTF card). Pressing it →
     `LobbyController:Spawn()`. On it, a live strip from Net `RotationStateChanged` (type `Net.RotationState` in
     `ReplicatedStorage.Shared.Types.Net`; display names from the rotation / map / mode config): the current round
     ("Capture the Flag on Tidewater • 2:31"), "Next round soon" in Results / Voting / Loading (Join still works: it
     queues). Mark it `NOW PLAYING` / `JOIN` so it reads as the playable card.
   - **Every other card** → `SoonBubble.show(card)`. Hover / gamepad-select look on every card (lift + ×1.04, the
     lobby's hover yellow where there is a title).
   - `BackBtn` → `LobbyController:Back()`. Party `Me` = your headshot; `Invite1..3` → `SoonBubble.show`.
   - Version line as §1. Gamepad: `UiScreens:SetDefaultSelection("GamemodesScreen", <the Join card>)`.
   - An entrance when the screen is revealed (cards land with `InkSplat` Splat, staggered) and a reset when hidden.
4. **Spec** `ServerStorage.Tests.Lobby["GamemodesScreen.spec"]`: binds a clone of `Drafts.GamemodesScreen_V2` with the
   Studio-less paths (fake rotation payloads, fake LobbyController / SoonBubble) and checks: template contract (§2.2),
   Join calls `Spawn`, Soon cards call `SoonBubble`, Back calls `Back`, the live strip texts per phase, version line,
   entrance / reset. Run with the filter `GamemodesScreen` only.
5. **Record** `reference/gamemodes/build/CHANGES.md` (go-live `references/changes-template.md`): parts tree, asset
   ids, code + spec with bytes / checksums, spec results, captures (Edit-mode preview; Studio must be in front to
   draw), what is not done. Send the lead a short message when done (template path, controller checksum, spec result).

## 3. Pass session (D2)

**What:** until a Season Pass is designed, the lobby's **Pass** button opens **this week's quests**: the live Quests
panel (the Figma "Leaderbord&Quests" 668:146 quests half, filled by `QuestController.QuestPanel`), shown in the lobby.
Today that panel only appears on the Tab board in rounds.

**Steps**
1. **Template** `StarterGui.UI.Drafts.PassScreen_V2`, built by `reference/pass_quests/build/template_v2.lua` from a
   **clone** of `StarterGui.UI.LeaderboardQuestsScreen.Screen.Quests` (read it; don't change the original), centred and
   scaled up as the screen's main panel, plus: a heading ("PASS" and a small "This week's quests" line — keep it
   short; the panel already has its own title), `Screen.BackBtn` (GuiButton; the InkShot red BACK look — reuse the
   art from `Drafts.GamemodesScreen_Import` if it exists by then, else build it natively in that look),
   `Screen.Version` (TextLabel), a dim backdrop that is not `Active`. Gui attributes `Version = "QuestsPass"`,
   `DesignWidth = 1920`, `DesignHeight = 1080`; ScreenGui settings as in §2.2, including the standard `Scaler` LocalScript (copy it from
   any live screen); anchors 0.5, 0.5.
2. **Controller** `Client.Controllers.PassController` (same Loader rules as §2.3; inert until `PassScreen` exists).
   Bind `require(Controllers.QuestController.QuestPanel).bind(<the PassScreen's Quests frame>)`; feed it
   `panel:SetData(quests, serverNow)` from `QuestController:GetQuests()` (lazy, pcall-guarded require; re-send when the
   table identity changes) and `panel:Step(dt, serverNow, visible)` every frame while shown. **No changes to
   QuestController or QuestPanel** (they belong to the quests build); if you really need one, ask the lead.
   `BackBtn` → `LobbyController:Back()`. Version line as §1. Gamepad default = `BackBtn`. A short entrance (panel
   lands with `InkSplat` Panel) when revealed.
3. **Spec** `ServerStorage.Tests.Lobby["PassScreen.spec"]` (template contract, bind with fake quests, Back, version
   line, inert without a screen). Filter `PassScreen` only.
4. **Record** `reference/pass_quests/build/CHANGES.md`. Message the lead when done.

## 4. After both sessions report (lead)

The lead adds `Keys.UiScreens.GamemodesScreen` / `PassScreen`, the ScreenPolicy rules, the LobbyFlow ids, InputRouting
Back, `LobbyController:Spawn()`, moves `Drafts.GamemodesScreen_V2` → `StarterGui.UI.GamemodesScreen` and
`Drafts.PassScreen_V2` → `StarterGui.UI.PassScreen` in the same swap as the lobby HUD (UiScreens then binds 23
screens), updates `UiScreens.spec` / `Contracts.spec` / `OpenWipe.spec`, runs the full suite and the playtest.
