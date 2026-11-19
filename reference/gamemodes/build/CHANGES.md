# InkShot Gamemodes screen — BUILT in WIP Drafts, not live yet (2026-10-19)

The request: the user's "go with the recommendations and import and implement everything for the new LobbyHUD" (plan
`reference/lobby_hud_new/PLAN.md`, all decisions on their ★), then "open up multiple chats to speed this up". This
record is the **Gamemodes session's** part: decision **D1 ★** — the lobby's Gamemodes button opens the user's InkShot
Gamemodes design (Figma 962:26); the modes the rotation plays today are playable (Team Deathmatch is the only card
for them; CTF has no card yet) and the rest say "Soon!". The contract between the sessions is
`reference/lobby_hud_new/build/CONTRACT.md` (§0 rules, §1 the lead's interfaces, §2 this task).

## What exists now

- **Template** `StarterGui.UI.Drafts.GamemodesScreen_V2` (gui attribute `Version = "InkShotGamemodes"`,
  `Figma = "962:26 Gamemodes"`), built by `template_v2.lua` from the checked Figma import
  `Drafts.GamemodesScreen_Import` (`reference/gamemodes_figma_export/README.md`). **Not in `StarterGui.UI` yet:** the
  lead moves it to `StarterGui.UI.GamemodesScreen` at the swap, with Keys / ScreenPolicy / LobbyFlow (CONTRACT §4).
- **Controller** `StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController` (+ children
  `GamemodesScreen` = the binder, `GamemodesModel` = pure rules). It boots with the client Loader and stays inert
  (no warnings, no frame step) until UiScreens binds a `GamemodesScreen`; checked in the user's own playtest on
  2026-10-19: `[Loader:Client] booted 33 unit(s) … GamemodesController …`, no Gamemodes line in the output.
- **Spec** `ServerStorage.Tests.Lobby["GamemodesScreen.spec"]`.

| Contract item (CONTRACT §2) | Built |
|---|---|
| Join card = Team Deathmatch | the card whose `Playable` attribute is true (only TDM); press → `LobbyController:Spawn()` (lazy, pcall-guarded require of `script.Parent.LobbyController`); `:Back()` when Spawn is missing or fails |
| Live strip on it | Net `RotationStateChanged` (Types/Net RotationState): Round → chip **NOW PLAYING**, "Capture the Flag on Tidewater • 2:31" (ModeCatalog name, short map name, countdown from `RoundEndsAt`, server time, rounded up); Results / Voting / Loading (or no state yet) → chip **NEXT ROUND**, "Next round soon"; the **JOIN** pill always (Join still works between rounds: SPAWN queues) |
| Every other card + Party Invite1-3 | `Client.UI.SoonBubble.show(button)` (lazy, pcall-guarded) |
| Hover / gamepad-select look | every card: lift 6 design px, ×1.04, title → the lobby's hover yellow (255, 226, 64); press dips ×0.97; UiFx's own scale off for the cards (`HoverScale = 1, PressScale = 1, SelectionRing = false`); BACK / invites keep UiFx's look |
| BackBtn | `LobbyController:Back()` (else the screen hides) |
| Party Me | your headshot `rbxthumb://type=AvatarHeadShot&id=<UserId>&w=150&h=150` |
| Version line | `LobbyController.LoadoutModel.version(game.PlaceVersion, country, ping)`; country from `LocalizationService:GetCountryRegionForPlayerAsync` (spawned, once), ping refreshed every 1 s while shown |
| Gamepad default | the Join card, registered in `LobbyController.Defaults["GamemodesScreen"]` (CONTRACT §1, 2026-10-19 row; no own `SetDefaultSelection` call) |
| Entrance / reset | on Shown every part waits in its first pose (hidden, under the open wipe's cover); when the wipe's hole opens (or 3 s at the latest) the headers stamp (InkSplat Stamp), the 8 cards land as ink splats in reading order (InkSplat Splat, 0.12 s apart at the kit's 1/4 speed), then the party row and BACK (Panel); 1.84 s in all. Hidden → everything at rest. Written to Size / Position / Rotation / Visible only (UiScreens' transitions own transparency); a card's Rotation only while it lands (SoonBubble shakes it later) |

## Template (`template_v2.lua`, 14,641 bytes, checksum 1705532297)

`Drafts.GamemodesScreen_V2` — Frame 75, ImageButton 12, ImageLabel 49, TextLabel 47; **anchors not 0.5, 0.5: 0**;
**full-screen Active frames: 0**. ScreenGui: `Enabled = false`, `IgnoreGuiInset`, `DeviceSafeInsets`, `Sibling`,
`ResetOnSpawn = false`; the import's `Scaler` kept (it is the live screens' copy: 4,123 bytes, 4277262801);
attributes `Version`, `Figma`, `FigmaNode`, `Built`, `DesignWidth` 1920, `DesignHeight` 1080.

```
GamemodesScreen_V2 (ScreenGui)
├ Scaler (LocalScript, the standard one)
└ Screen                      the 16:9 board (the import's Board flattened into it, its aspect lock moved here)
  ├ Backdrop                  the design's Dim (black 18 %), 2 x 2 boards, ZIndex 0, NOT Active
  ├ CompetitiveHeader {Icon{Art}, LineRight, LineLeft, Label{Shadow, Text}}       "COMPETITIVE"
  ├ ArcadeHeader {LineRight, LineLeft, Label{Shadow, Text}, Icon}                  "COMPETITIVE" (as designed)
  ├ Competitive {Duel1v1Card, Duo2v2Card, Trio3v3Card, Squad4v4Card, RankedCard}    ImageButtons
  ├ Arcade {GunGameCard, TeamDeathmatchCard, FreeForAllCard}                        ImageButtons
  │   TeamDeathmatchCard + NowPlaying{Label} (lime chip, the ARCADE chip's look), Live{Dot, Text, Join{Label}}
  │                        (dark ink pill at the bottom, lime edge), JoinGlow (lime 3 px inner outline)
  ├ BackBtn {Gloss, Label{Shadow, Text}}
  ├ Version                   TextLabel
  └ Party {MePlate, Me (ImageLabel: the headshot), Invite1{Plate, Plus}, Invite2, Invite3}
```

- Cards: string attribute `ModeId` (Duel, Duo, Trio, Squad, Ranked, GunGame, TeamDeathmatch, FreeForAll) and boolean
  `Playable` (true only on TeamDeathmatchCard). Making another card the Join card later = flip its `Playable`.
- Every picture is the import's (39 uploads, ids in `reference/gamemodes_figma_export/uploads.json`); the template
  adds no art (the Join card's marks are native frames).

## Code (Controllers; checksum = (h*31 + byte) % 2^32)

| Script | Bytes | Checksum | What |
|---|---|---|---|
| `GamemodesController` | 27,065 | 2201809237 | NEW controller (Loader unit `Dependencies = { "UiScreens" }`) |
| `GamemodesController.GamemodesScreen` | 16,277 | 1901927980 | NEW binder (first push 16,105 / 2453997449; then Inspect's title colour check got a tolerance) |
| `GamemodesController.GamemodesModel` | 8,003 | 2421720470 | NEW pure rules |

Pushed with `push.json` → `push.lua` (5,242 / 622243600): an inert placeholder unit (`code/placeholder.lua`, 345 /
2495713058) was created first, then one recording wrote both children and swapped in the real controller, so no
moment had a controller without its children. Then `push_fix1.json` → `push_fix1.lua` (4,742 / 2005815267). Every
line came back "match, compiles". No other script was touched. Local copies: `code/`.

## Spec (`ServerStorage.Tests.Lobby`)

| Spec | Bytes | Checksum | Change |
|---|---|---|---|
| `GamemodesScreen.spec` | 17,289 | 3144301207 | NEW |

Results: `GamemodesScreen` filter **18 passed, 0 failed, 0 skipped** (7.3 s), run alone in Edit mode (CONTRACT §0:
never the full suite; the lead runs it after the swap). The spec finds the live `StarterGui.UI.GamemodesScreen` by
its `Version` once it exists, else the draft, so it keeps working after the swap.

| Group | Tests |
|---|---|
| template (CONTRACT §2.2) | screen settings + marks + standard Scaler; 8 cards with ModeId, only TDM Playable; BackBtn / Version / Party.Me / Invite1-3 / the Join card's strip parts; anchors 0.5, 0.5 and no full-screen Active frame (Backdrop not Active) |
| GamemodesModel | countdown (rounded up, never negative, NaN-safe); map names (short / vote / prettified); strip per phase (Round with and without RoundEndsAt; Results / Voting / Loading; nil); version fallback |
| GamemodesController | inert without a screen (no binder, 0 warnings); bind + gamepad default (the TDM card); Join -> Spawn, without Spawn -> Back; a real `UiFx.Activate` click on the Join card -> Spawn; 7 cards + 3 invites -> SoonBubble, BACK -> Back; live strip + countdown + every phase on the labels; version line + headshot; entrance (prepared under the wipe, lands at the reveal, the last card still hidden at 0.25 s, all at rest after; hidden mid-entrance -> at rest); hover (x1.04, lifted, yellow, back); Stop leaves the clone at rest and the template untouched |

## Verified

- Edit-mode smoke test (FreshRequire, fake env, a clone of the template): Join → Spawn, 7 cards + 3 invites →
  SoonBubble, BACK → Back; strip "Capture the Flag on Tidewater • 2:31" / NOW PLAYING / JOIN, Voting → "Next round
  soon" / NEXT ROUND; version "v12544 (BETA) • United States • 31ms" (LoadoutModel); headshot url; default = the TDM
  card; entrance played once (1.84 s); hover ×1.04; 0 warnings.
- The user's playtest at 02:01 UTC booted the controller (33 client units) with no Gamemodes output.
- Edit-mode preview of the V2 template bound by the real binder (`preview_v2.lua` -> `preview_rest.lua` 2,906 /
  2697524874, `preview_hover.lua` 2,907 / 3320028866; 1132 x 640 viewport, 49 pictures, 0 failed): `captures/v2_rest.jpg`
  (the Join card's lime outline, NOW PLAYING chip, "● Capture the Flag on Tidewater • 2:31" + JOIN, the user's real
  headshot in the party slot), `captures/v2_hover_join.jpg` (the Join card hovered: lifted, x1.04, yellow title),
  `captures/compare_v2.jpg` (Figma render over the V2 preview). The preview copy was destroyed afterwards.

## For the lead (the swap)

- Move `Drafts.GamemodesScreen_V2` → `StarterGui.UI.GamemodesScreen` (the name UiScreens / the controller expect);
  keep `Version = "InkShotGamemodes"` (the spec finds the live screen by it, else the draft).
- `Screen` itself is the 16:9 board (aspect lock on Screen; `Screen.Backdrop` covers the rest). Layout specs that
  assume a Board child won't find one.
- The gamepad default needs `LobbyController.Defaults` (in the lead's LobbyController); the controller registers at
  bind.

## Not done / open

- Not live: no swap, no playtest of the screen itself (the lead does both). The Edit preview is the only visual check.
- **The second header reads "COMPETITIVE"** in the design although its cards are tagged ARCADE (kept as designed;
  the user may want "ARCADE").
- No CTF card in the design: CTF rounds still show on the TDM card's strip ("Capture the Flag on Tidewater").
- SoonBubble's ±10° shake also shakes the big cards (1v1 is 330 × 436): `SoonBubble.show(card, { Shake = false })`
  would keep them still if it looks too much.
- No phone scale-up: the 16:9 board already fills the screen's height on phones (a scale-up would push the rows off
  screen); card subtitles are small on a 390 px tall phone.
- 7 first uploads never loaded and were replaced (`reference/gamemodes_figma_export/uploads_stuck.json`).
