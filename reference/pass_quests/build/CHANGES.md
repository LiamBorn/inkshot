# Pass screen = this week's quests — built in Drafts, ready for the swap (2026-10-19)

The request: the user approved the LobbyHUDNew plan with every recommendation ("go with the recommendations and
import and implement everything for the new LobbyHUD", then "open up multiple chats to speed this up"). This is the
Pass session's part, decision **D2 ★** of `../../lobby_hud_new/PLAN.md`: until a Season Pass is designed, the lobby's
**Pass** button opens **this week's quests**. Contract: `../../lobby_hud_new/build/CONTRACT.md` §3 (and §0 / §1,
including the 2026-10-19 updates: the standard `Scaler` in the template, the `LobbyController.Defaults` gamepad
registry).

## What is built (not live yet)

| Piece | Where | State |
|---|---|---|
| Template | `StarterGui.UI.Drafts.PassScreen_V2`, built by `template_v2.lua`; gui attribute `Version = "QuestsPass"` | built, checked |
| Controller | `StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController` | pushed; **inert** until `PassScreen` is registered |
| Spec | `ServerStorage.Tests.Lobby["PassScreen.spec"]` | pushed; **22 passed, 0 failed, 0 skipped** |

It goes live at the lead's swap: the template moves to `StarterGui.UI.PassScreen` together with `Keys`,
`ScreenPolicy`, `LobbyFlow` and the lobby HUD (see "What the lead does at the swap"). Nothing in `StarterGui.UI`,
`LobbyController`, `UiScreens`, `QuestController`, `Keys` or `SoonBubble` was touched.

| Decision / contract item | Built |
|---|---|
| D2 ★ Pass opens this week's quests | The screen's main panel is a **clone** of `LeaderboardQuestsScreen.Screen.Quests` (the TAB board's quests half, Figma "Leaderbord&Quests" 668:146; the original is unchanged), centred and **×1.55** (300 × 472 → 465 × 732 design px). The quests build's own `QuestController.QuestPanel` (unchanged) fills it from `QuestController:GetQuests()`. |
| Heading | "PASS" (white Fredoka One, dark ink outline + hard shadow, FitLine) and a lime "This week's quests" line. The panel keeps its own "QUESTS!" title, "New quests every week" and the reset countdown. |
| `Screen.BackBtn` | The InkShot red BACK look of Figma Gamemodes 962:26 (180 × 68 at 94-274 × 952-1020; gradient (236, 80, 87) → (125, 7, 17) sampled from the render, rounded corners, white "BACK" with a dark red outline). Built **natively**: `Drafts.GamemodesScreen_Import` did not exist yet. Hover / Pressed layers for UiFx. → `LobbyController:Back()`. |
| `Screen.Version` | The lobby's version line, `LobbyController.LoadoutModel.version(game.PlaceVersion, country, ping)` → "v12544 (BETA) • United States • 31ms"; country asked once (`GetCountryRegionForPlayerAsync`, spawned), ping every 1 s while shown. Light grey (white, 50 % see-through): the design's black 38 % reads on the lobby sky, not on the dim. |
| Dim backdrop | `Screen.Backdrop`, ink dark (10, 7, 18) at 45 % see-through, **not Active** (the lobby's free mouse turns the camera through it). |
| Gamepad default = BACK | `LobbyController.Defaults["PassScreen"] = function() return BackBtn end`, registered when the screen binds (returns nil while BACK is hidden or nothing is bound). No `UiScreens:SetDefaultSelection` call. |
| Short entrance | When the screen comes into view (the open wipe's hole opens; at once without a wipe; at the latest 3 s after Shown) the panel lands with `InkSplat` **Panel** (×0.6 → 1.04 → 1, −4°), and the heading stamps with **Stamp** (×1.6 → 0.96 → 1) 0.32 s later. About 1.04 s at the kit's 1/4 speed. Runtime "Pose" UIScales + Rotation + Visible (before a part's start); no transparency is written (UiScreens' transitions restore them). Hidden mid-way = at rest at once. |
| Data timing | `panel:SetData(quests, serverNow)` at bind and whenever the view's **table changes** (every profile sync makes a new one); `panel:Step(dt, serverNow, visible)` every frame, with `visible` = shown **and** revealed, so a bar springs to new progress in view, not under the wipe's cover (the panel's own rule then pulses that row). |

## Code (checksum = (h*31+byte) % 2^32)

| Module | Bytes | Checksum | What |
|---|---|---|---|
| `Client.Controllers.PassController` | 30793 | 3412949528 | NEW (local copy `code/PassController.lua`) |

`Name = "PassController"`, `Dependencies = { "UiScreens" }`, `Init` / `Start` (nothing yields: the first bind is
deferred out of `Start`, because the Loader stops the whole client boot when a `Start` yields). Every other module is
a lazy, pcall-guarded require (QuestController, QuestPanel, LobbyController, LoadoutModel, OpenWipe), so the
controller can never stop the boot. Until `UiScreens` has `PassScreen` it binds nothing, steps nothing and warns
nothing; the frame step (Heartbeat) is connected only once a screen is bound.

Public: `:Back()`, `:Open()` (LobbyController:OpenScreen("Pass"); the Studio mount), `:Inspect()`; specs:
`:UseEnv`, `:Bind`, `:Unbind`, `:SetShown`, `:Step(dt, now?)`, `:Press("BackBtn")`, `:Stop()`; pure
`PassController.versionText(placeVersion, countryCode?, pingMs?)`.

**DevBridge** (Studio, running client): `PassController.DevBridge:Invoke(...)` with `"State"`, `"Mount"` (clones
`Drafts.PassScreen_V2` into PlayerGui while `PassScreen` isn't registered, scaled + UiFx-bound like UiScreens does),
`"Unmount"`, `"Open"`, `"Back"`, `"Press"` `{ Path = "Screen.BackBtn" }`, `"Entrance"` (replay). `Inspect()` has
Bound, Registered, Design, Shown, Entrance ("Waiting" / "Playing" / "Rest"), Parts, Version, Sends, Panel (QuestPanel's
own Inspect), DefaultRegistered, Stepping, Warnings, History.

Unchanged, read only (bytes / checksum at build time): `QuestController` 14527 / 1621885477, `QuestController.QuestPanel`
25028 / 4185004762, `LobbyController.LoadoutModel` 37260 / 2839124231, `Client.UI.InkSplat` 16924 / 477999377,
`UiScreens` 27824 / 1843097722. There is no `pull/` / `before/`: every file of this build is new.

## Template (`template_v2.lua`, 17929 bytes / 3308102663)

`StarterGui.UI.Drafts.PassScreen_V2` (design px at 1920 × 1080; every GuiObject in Scale, anchored 0.5, 0.5):

```
PassScreen_V2  ScreenGui  Enabled=false IgnoreGuiInset=true ScreenInsets=DeviceSafeInsets ZIndexBehavior=Sibling
               ResetOnSpawn=false; attrs Version="QuestsPass" DesignWidth=1920 DesignHeight=1080 Source Note
  Scaler       LocalScript, the standard one (4123 / 4277262801, copied from LeaderboardQuestsScreen)
  Screen       Frame, full screen, not Active
    Backdrop   full-screen dim, Z1, not Active
    Heading    600x140 @ (960,150), Z3, aspect 600:140, UIScale "Pose"
      Title      Frame { Shadow, Text } "PASS" (FitLine, outline 4.5)
      Subtitle   "This week's quests" (lime, FitLine, outline 2.5)
    Quests     465x732 @ (960,598), Z4, the board's aspect lock 0.6356, UIScale "Pose"
      Panel      the board's panel: Shine, Title "QUESTS!", Subtitle, Timer, Quest1..3 (Band, Progress.Bar.Fill/Count,
                 Description, Sunburst, Coin, Reward); every BaseThickness / BaseBlur / BaseOffset / BaseSpread x1.55
    BackBtn    ImageButton 180x68 @ (184,986), Z5, aspect 180:68 { UIGradient, UICorner, Hover, Pressed, Label }
    Version    TextLabel 960x24 @ (960,1055), Z3
```

67 GuiObjects / 147 instances; anchors off 0; offsets 0; Active frames 0; scripts: the standard Scaler only. The
builder refuses (and keeps the old copy) if any check fails; a rebuild renames the old copy `_old`, builds, checks,
then destroys it. It adopts `Drafts.GamemodesScreen_Import`'s BackBtn automatically when that import exists
(attribute `Art` on BackBtn says which: now `Native (Figma Gamemodes 962:26 look)`).

## Spec (`Tests.Lobby`)

| Spec | Bytes | Checksum | Change |
|---|---|---|---|
| `PassScreen.spec` | 20420 | 505005947 | NEW (local copy `code/specs/PassScreen.spec.lua`), 22 tests |

Covers: the template contract (settings, attributes, parts, anchors / Scale / no Active / only the standard Scaler,
the ×1.55 copy and the board's own Quests untouched, layout order); inert without a screen (no warnings, no step, no
yield, names); the quests (rows, Done check, re-send only on a new table, no quests = no rows, the countdown only in
view); BACK (press hook and UiFx activation → `LobbyController:Back()`, no lobby flow → hide, a hidden BACK refused,
`Open` → "Pass"); the version line and its 1 s ping refresh; the `LobbyController.Defaults` registration; the
entrance (waits for the reveal, lands, stamps, rest; the 3 s timeout; hidden mid-way). It reads
`StarterGui.UI.PassScreen` when its Version is "QuestsPass" (after the swap), else the draft, so it keeps working
after the swap.

Results: filter `PassScreen` **22 / 0 / 0** (3.4 s). No full suite (Edit-only session rule: the lead runs it).

## Verified

- **Smoke test before the push** (the served source in a sandboxed FreshRequire loader): `Start` with no screen →
  nothing bound, no step, 0 warnings; bound on a clone with fake quests → 3 rows ("1/3 · 250 Coins", "7/25 · 500
  Coins", "Done! · 1,000 Coins" + check), countdown "09M 58S / Till reset", version line, entrance to rest, BACK →
  the stand-in `LobbyController:Back()`, BACK registered as the gamepad default.
- **Push** (`push.json` → `push_dry.lua` 4900 / 1783331756, then `push.lua` 4901 / 839250051): both scripts "match,
  compiles"; the Studio sums above were re-read afterwards.
- **Edit-mode preview** (`preview_open.lua` 2886 / 4208768908, `preview_close.lua` 311 / 3531183097; the real
  UiScale + BigText on a non-Archivable StarterGui clone, the pushed controller with sample quests):
  - `captures/pass_preview_rest.jpg`: the screen at rest;
  - `captures/pass_preview_entrance_042s.jpg`: 0.42 s into the entrance (panel at its overshoot, heading stamping).
  Removed afterwards; no preview or spec folders left behind.
- Not verified here: a live playtest (the lead's, after the swap) and a phone / console capture (the layout is
  Scale + aspect locks only, the same scheme as the other Figma screens).

## What the lead does at the swap

1. Move `StarterGui.UI.Drafts.PassScreen_V2` → `StarterGui.UI.PassScreen` (rename; keep `Enabled = false`).
2. `Keys.UiScreens.PassScreen = "PassScreen"`; ScreenPolicy `PassScreen` = Menu, Order 6, `Transition = "Pop"`,
   open / close sounds, `OpenWipe = true`; LobbyFlow id `"Pass"` → `PassScreen`, one level above the lobby; the lobby
   HUD's Pass button → `LobbyController:OpenScreen("Pass")`; InputRouting Back (Backspace / pad B).
3. LobbyController's showScreen reads `LobbyController.Defaults["PassScreen"]` (PassController registers it when
   UiScreens binds the screen; it returns `Screen.BackBtn`).
4. The screen counts in `UiScreens.spec` / `Contracts.spec` / `OpenWipe.spec` (+1 with this screen).
5. Playtest: open Pass from the lobby → the wipe, then the panel lands at the reveal; the rows match QuestController's
   data (QuestController DevBridge `"State"` / `"Inject"`); BACK, Backspace and pad B return to the lobby; the
   version line's ping ticks. `PassController.DevBridge:Invoke("State")` shows `Design = "QuestsPass"`,
   `Bound = true`, `Warnings = 0`.

## Rollback

Before the swap there is nothing to roll back in the live game: PassController is inert without `PassScreen`.
After the swap: move `StarterGui.UI.PassScreen` back to `Drafts.PassScreen_V2` (and the lobby's Pass button back to
"Soon!"); PassController goes inert again. To remove everything: delete `Client.Controllers.PassController`,
`Tests.Lobby["PassScreen.spec"]` and the draft.

## Not done / open

- The live playtest (the lead's, after the swap).
- BACK art: native, because the Gamemodes import wasn't there. If the lead wants that import's own BackBtn picture,
  re-run `template_v2.lua` once `Drafts.GamemodesScreen_Import` exists: it adopts it.
- Seen, not mine to change (QuestPanel belongs to the quests build): "Done!" is white without an outline on the
  full lime bar (low contrast, same on the TAB board); QuestPanel's built check-mark outline (2.5) isn't scaled
  with the panel, so it reads a little thinner here.
- A real Season Pass is its own plan (design + PassService + rewards), plan D2.
