# LobbyHUDNewPolished: the top-right corner (`LobbyScreen.HudCorner`), BUILT in WIP (2026-11-02); live with the lead's swap

lhp-corner's part of the LobbyHUDNewPolished build (`../CONTRACT.md` §3.2 / §5.3; the plan is `../../PLAN.md`, every ★
chosen, with the user's corrections and the top bar section). The user asked to implement the LobbyHUD in Studio with
every frame imported, scaled for mobile / console / PC, with the plan's animations, tweens and effects. Nothing is live:
the lead swaps `Drafts.LobbyScreen_Polished` in, and `LobbyScreen.HudPolished` (lhp-hud) hosts this module.

## What it does

`StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.LobbyScreen.HudCorner` (ModuleScript,
a sibling of HudPolished, never requiring it) binds `Screen.Status`, `Screen.Players` and `Screen.TopBar` of the
template. Motion is ported from `../../preview/hud.js` (renderTopbar / tb*, renderStatus, renderPlayers) with its numbers.

| Plan | Built |
|---|---|
| T1 hover / select | grey circle 0.08 s in / 0.10 s out; the name pill drops 6 px + fades in (0.12 s Cubic Out), glides 0.10 s between buttons (0.09 s when its button moves), fades out 0.10 s off the bar; the list drops 24 px (0.16 s Cubic Out) and comes back 0.08 s after (0.18 s) |
| T2 open / T3 close | pill grows left 34 → 194 px (0.16 s Cubic Out), the gear slides one slot, the X pops after 0.04 s, then the other four 30 ms apart (×0.55 → 1, 0.14 s Back Out 1.7); close: buttons fade 0.08 s, pill shrinks 0.14 s Cubic InOut after 0.04 s |
| T4 press / Soon | 0.93 → 1.06 → 1 in 0.26 s; News / Daily Rewards / Codes / Playtime Rewards shake ±10° over 0.45 s and the pill reads "Soon!" for 1.35 s with a ×0.8 → 1.12 → 1 pop (no bubble: it would sit on the list) |
| T5 | the top bar lands (InkSplat Dot ×3) at +0.50 in the opening, pops at +0.09 in the quick pop, fades on deploy, dims to 30 % behind the Equip frame |
| D20 / D21 | the gear alone at rest in a 34 px dark circle ("See more"); names Settings, News, Daily Rewards, Codes, Playtime Rewards, "See less" on the X |
| D22 / D24 | Settings → `ctx.Actions.Settings()` (today's open wipe; no dependency on Settings internals); only X / pad B close the bar, it stays open through menus, the opening and a deploy |
| D23 | phone ×2.4, tablet ×1.22, buttons 51 design px apart (wider on phones under 390 pt so neighbours never overlap); touch: a tap shows the name pill 1.4 s |
| M13 / D9–D12 | region · pin · ping · FPS · version, a right-aligned row with gaps 14 / 10 / 22 / 11 design px (Version–FPS / FPS–ping / ping–pin / pin–region); #C9CBCF 55 %, FPS 75 %, no shadow; FPS green ≥ 50 / yellow 30–49 / red < 30, ping grey < 150 / yellow < 250 / red, same transparency; ping every 1 s, FPS averaged over 1 s; region = ReplicatedStorage attribute `ServerRegion` (D9's city lookup is not built: the hook only) else your country (`LocalizationService`, names from `LoadoutModel.Countries`); "Version " .. `game.PlaceVersion`; phones: ping + FPS only; gui `StatusStyle = "Solid"` = solid colours + a hard shadow |
| M12 / D7 / D8 | `Wins` Player attribute, most wins first, top 4 + you (your row replaces the 5th); join slides in 40 px (0.3 s), leave slides out 50 px (0.28 s), rows glide 0.38 s Cubic Out, wins stamp ×1.45 → 0.94 → 1 in lime fading back, your white bar glides 0.42 s Sine InOut (the dark bar under it fades), "PLAYERS [n / max]" punches ×1.15; ▶ slides header + rows off the right edge (0.08 apart, 0.42 s Cubic InOut; back Cubic Out), the arrow travels to the edge and turns into ◀; remembered for the session (`HudCorner.Session.ListOut`); phones start tucked; the pad's View button toggles it |
| M1 / M2 / M14 / M15 | status fades in +0.55 (0.4 s); players header then rows +0.60 → 0.96 (40 px slide + fade, your row pops ×0.9 → 1.04 → 1); quick pop ×0.15 → 1 (0.26 s Back Out 1.6) after 0.09; Equip step-back: the corner at 30 % (0.3 s in, 0.25 s back); deploy: players slide 80 px right + fade, status and top bar fade (hud.js) |
| Layout links | the status row's right end sits 14 status px left of the pill's left edge, on its centre line, and slides with it; while a name pill shows the list drops `((93 + 8) × kTopBar − 77 × kPlayers) / kPlayers`: 24 (PC, TV), 44.2 (phone), 46.2 (tablet) |
| §8 devices | each section scales about the screen's top-right corner (TV inside the safe area): PC ×1, TV ×1.12, tablet top bar ×1.22, phone status ×1.5 / players ×2 / top bar ×2.4; touch targets ≥ 44 pt (the top bar buttons are their hit boxes; the arrow gets an invisible `ArrowHit` button on touch) |
| UI SCALE (FinalSettings, 0.8–1.2) | taken from `LayoutInfo.Factor` (HudPolished folds it in: TV 1.12 × UiScale); a centre-pivot `SettingsUiScale` (DisplaySettingsController.UiScaler) on a section is neutralized until HudPolished removes it, so nothing is scaled twice and the links hold |

Gamepad: the open bar is linked right to left (◀ / ▶); A on the gear opens it and moves the selection to the X; pad B
closes it only while the selection is in the bar on the stepping lobby screen (anywhere else it passes on to that
screen's Back); X / B put the selection back on the gear. Up / down links are HudPolished's (`GetPad`).
The pad's View button (`Enum.KeyCode.ButtonSelect`, PLAN §3, the lead's follow-up) slides the list like the ▶ arrow: a
ContextActionService action `LobbyPlayersListView`, bound while the corner's gui is enabled (unbound when it turns off
and in `Destroy`), that sinks the press only while the lobby screen is the one showing (gui on, HudPolished stepping it,
no Equip frame, no deploy) and passes otherwise (the match's Map action, Roblox's own select toggle, other screens).
Both pad actions sit at priority 3055: above InputController's gameplay bindings (3000, its Map action takes
ButtonSelect) and the lobby's keys (3050), below LobbyController's bundle card (3060) and the menus (3100). No other
ButtonSelect use exists in LobbyController, InputRouting or UiScreens (grep, 11-02).

## API (CONTRACT §3.2, unchanged)

`HudCorner.new(screen, ctx: { Actions, Players? })`, `:Layout(info)`, `:Step(now, dt)`, `:PlayIntro(t0)`, `:QuickPop(t0)`,
`:PlayExit(t0)`, `:SetFocus(on, t)`, `:SetRoster(list)`, `:SetStats({ PingMs, Fps, Region, Version })`,
`:GetPad() -> { Gear, Buttons (6, X first), Arrow }`, `:Inspect()`, `:Destroy()`.
- `LayoutInfo` fields read: `Device`, `ViewSize` (= the Screen's AbsoluteSize: section positions are fractions of it),
  `Unit`, `Safe`, `Factor` (the UI scale included), `UiScale` (reported only). Extra fields are ignored.
- Clock: everything follows the `now` handed to Step / PlayIntro / …; events between steps use the latest one.
- `ctx.Players = false`: no Players / stats / input reads. Live (and running) it also binds pad B (CAS, only while the
  selection is in the open bar) and the View button (CAS, while its gui is enabled).
- Test hooks: `_hover(key?)`, `_press(key) -> "open" | "close" | "settings" | "soon" | nil`, `_toggle()`, `_key("ButtonB" |
  "ButtonSelect")`, `_backAction()` / `_viewAction() -> "Pass" | "Sink"` (the bound actions' own handlers). Pure: `HudCorner.shown`, `fpsLevel`, `pingLevel`, `pingText`,
  `fpsText`, `versionText`, `regionText`, `textWidth` (Roblox's measured advances for Montserrat ExtraBold / FredokaOne),
  `HudCorner.Motion.*`. `Inspect().Design = "Corner"`.

## The template (lhp-import's `Drafts.LobbyScreen_Polished`) and what the binder does to the live copy

Read from `../import/TREE.md` and the instances. On the bound copy (never the Drafts template), all put back by
`Destroy`: the five `Hover` circles shown by transparency (`HoverTransparency` 0.25; the template hides them); every
`Slot*.Bar` visible (the template hides the sample "you" row's) and each slot's `PlayerName` / `Wins` hidden (runtime
rows glide between slots); `CloseBtn`'s `UIPadding` detached and its own text hidden behind a runtime `Glyph` label (same
font, the padded 23.1 design px text height) over a runtime `Hover` circle (a child would cover the button's own text);
status labels right-aligned. Runtime parts (attribute `LobbyRuntime`, non-Archivable, all destroyed by `Destroy`):
`Players.Row_<key>` (PlayerName + Wins cloned from Slot1, ZIndex above every list part), `Players.ArrowHit`,
`CloseBtn.Glyph`, `CloseBtn.Hover`, an unparented blank `SelectionImageObject` (the select look is the hover look).
`ArrowHit` (touch layouts) is at least 44 pt square and never reaches past the screen's right edge (lhp-hud saw it 1 px
past at phone 844 × 390, UI scale 0.8, under HudPolished; alone it ended 4.7 px inside).
- Status: the template keeps Figma's current spot (1261–1680 × 37–63); the link replaces it. Texts are glyph-centred on
  the bar's line; widths are Roblox's own `TextBounds` once a label has drawn its text (small sizes round each glyph
  ~1 px wider), the measured advance table before that and in specs.
- 9-slice bars: `SliceScale = drawn height / SliceHeight` (88 rows, 92 your bar) every step, at any device / scale.
- Tip pointer (R46) leans: its apex is at 10.5 / 36 of its width (measured from `lobby_hud_polished_figma_export/final/R46.png`),
  so it is shifted 3.75 design px to point at the button; a `Pointer` attribute `ApexX` (0..1) would override it.
- Colours: rows from the Players attributes `RowText` / `YouText`.

## Code

| Script | Bytes | Checksum | What |
|---|---|---|---|
| `LobbyController.Screens.LobbyScreen.HudCorner` | 89013 | 1729457283 | NEW (was absent) |
| `ServerStorage.Tests.Lobby["LobbyHudCorner.spec"]` | 42491 | 249211524 | NEW (was absent) |

Local copies: `code/HudCorner.lua`, `code/specs/LobbyHudCorner.spec.lua`. Pushes (checksum-guarded both ways, gen_push):
`push.json` (create) → `push2`–`push7.json`, `push9.json` (the View binding, pad priority, arrow tap area), each expecting
the previous Studio sums (`tools/push8_superseded.json` was never run). Read, not changed: LobbyScreen
dispatcher, Hud, HudNew (+ Motions), SoonBubble, InkSplat, UiFx, MinimalKit, LoadoutModel, Transitions, UiScaler,
HudPolished (`pull/`, `before/`).

## Specs

`Lobby/LobbyHudCorner.spec`, 27 cases, on script-free copies of the live `LobbyScreen` once it carries Version
"LobbyHUDNewPolished", else `Drafts.LobbyScreen_Polished`, else a fake tree built from the contract's numbers; a fake
clock (60 fps steps), `Players = false`: the API and lifecycle (no leftovers, the template look restored), the pure
helpers, top 4 + you, wins stamp + your bar's glide, joins / leaves / glides / count, the ▶ slide + session memory +
phones tucked + the View button (Sink while the lobby shows; Pass with the gui off, behind the Equip frame, unstepped or deploying), status texts / thresholds / transparency / reflow (a 3-digit ping, exact gaps) / phone
compact / Solid, the top bar at rest / hover / open / names / glides / off the bar / Soon! / Settings / close / hidden
presses refused / stays open / pad B passes outside the bar / touch taps, both links at PC 16:9, 21:9, phone 844 × 390
and 667 × 375, tablet and TV, touch targets ≥ 44 pt, per-device factors + TV safe area, the UI scale (0.8 / 1.2 in
Factor, with and without a `SettingsUiScale` attached), the 9-slice scales, the opening / quick pop / focus / exit
timings, and the template contract (parts + anchors).

Results: before the template existed 24 / 0 on the fake tree; on the real template 26 / 0 (v7); after the lead's swap,
on the live `UI.LobbyScreen` (Version "LobbyHUDNewPolished") with the final push: **27 passed, 0 failed, 0 skipped**
(3.4 s). Once, to check the host, `LobbyHudPolished` 22 / 0 with this module in place.
The full suite is the lead's.

## Verified

- Rendered layout, Edit (Studio wasn't drawing: screen_capture unreachable): a non-Archivable copy in StarterGui at the
  viewport (1464 × 640), real AbsolutePosition / TextBounds against the module's own geometry: pill edge, status right
  end, centre line, gear box, rows, list drop all within 0.1 px; status gaps exact (8.3 / 5.9 / 13.0 / 6.5 px = 14 / 10 /
  22 / 11 design px × 0.593) after the TextBounds fix (the table alone left them ~1 px tight at that size).
- Real art: six states of the real template dumped (`dumps/*.json`, `tools/preview_template.lua`) and drawn with the
  uploaded pictures and Roblox's fonts (`tools/render_corner.py` → `captures/rest|hover|open|soon|tucked|ui12.png`,
  sheet `captures/corner_states.png`). At UI scale 1.2 the pill was exactly 1.2× wider and still 79 design px from the
  corner, the status row 14 px left of it.

## For the lead / lhp-hud

- HudPolished must leave `Screen.Status / Players / TopBar` (position, size, UIScales, transparency, motion) to the corner.
- `ViewSize` = the Screen's AbsoluteSize; the UI scale only through `Factor` (as HudPolished does now).
- The corner binds pad B / View itself when live; nothing to add in LobbyController.

## Not done / open

- No live playtest (the lead's): pad B / the View button / real hover and taps were exercised only through the hooks
  (the bound actions' own handlers);
  Montserrat ExtraBold's preload (`ContentProvider:PreloadAsync` on the status labels) is unverified live.
- D9's server city is not built (needs HTTP requests + a geo service); the `ServerRegion` attribute hook is ready.
- The header shows the place's real `Players.MaxPlayers` (60 in WIP today; the 10-12 audit owes 20).
- The tip pointer's apex correction is specific to R46; a re-exported pointer needs `ApexX` (or 0.5 if symmetric).
