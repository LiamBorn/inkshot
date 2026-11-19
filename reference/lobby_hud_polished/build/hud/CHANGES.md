# LobbyHUDNewPolished — lhp-hud: the `HudPolished` binder (BUILT in WIP 2026-11-02, inert until the lead's swap)

The request (via the lead, `../CONTRACT.md` §3.1): write `LobbyScreen.HudPolished` (+ `Motion`) with HudNew's public
interface for the template `Drafts.LobbyScreen_Polished` (lhp-import): the tab bar and the lit splat's glide, SPAWN, the
party row, the currency at ×0.8, badges, scrim, notice line, device layouts (PLAN §8), the opening / quick pop / rest /
exit / focus step-back / touch, the gamepad graph (PLAN §3), one RenderStepped loop plus `Step(now)` and `Refit()`;
host `HudCorner` (lhp-corner); a spec. Every ★ of PLAN §10 and the 11-02 corrections apply.

## What is built

`StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.LobbyScreen.HudPolished` (ModuleScript)
and its child `Motion`. The lead's dispatcher branch (LobbyScreen 28331 / 2930867930) hands it any screen whose gui
`Version` is `"LobbyHUDNewPolished"`; nothing binds it until the swap makes `Drafts.LobbyScreen_Polished` the live
`UI.LobbyScreen`. LobbyController needs no change.

| PLAN | Built |
|---|---|
| D1 lit tab | LOADOUT at rest (gui `LitRest`; `"Last"` stays, `"All"` lights all five at rest). The light follows hover / pad focus (UiFx "Hot") and glides back 0.5 s after nothing on the bar is hot; a press lights its tab (touch: it jumps, M16) |
| D2 inks | the white Glow / Shadow / Holder tinted by position between the two nearest tabs with the template's `Light.Ink<Tab>` (fallback `HudPolished.LightTints`, TREE.md's table); `Holder.Gloss` never tinted. gui `LightInk = "Blue"`: always Loadout's |
| D3 badges | full strength on dim tabs (gui `BadgeDim = true`: 27 %); real counts only, "9+", "!" alert, the vote's seconds on Gamemodes |
| D4 labels | FredokaOne on all five (gui `LabelFont = "Figma"`: Luckiest Guy on SHOP / GAMEMODES / PASS); #E8F4FF lit, #6C6D73 dim |
| D15 glide | 0.26 s outBack 1.25, taffy ×1.3 wide / ×0.85 tall by travel (115 px = full), ±7 % 6 Hz settle (gui `Glide = false`: jumps) |
| Party | your headshot (rbxthumb AvatarHeadShot) + the "+": Soon! bubble + shake; 35 % brighter square on hover |
| Currency ×0.8 (D19) | gui `CurrencyScale` folded into the section factor, from the bottom-left corner |
| Status / players / top bar | `HudCorner` (lhp-corner), hosted (below) |
| D13 phone / D14 TV / tablet | PLAN §8 factors and 44 pt TouchHit frames (below) |
| SPAWN (unchanged behaviour) | as HudNew: `SpawnAction "Matchmaking"` opens Gamemodes (also between rounds), else Equip + deploy, queued between rounds; no key cap (gui `SpawnKeycap`) |
| D6 | no gear / admin / bundle squares; the binder creates no `LobbySettingsBtn` (so AdminDashboard's HudEntry adds no badge: `]` only) |

Motion (`HudPolished.Motion`, a number-for-number port of `preview/hud.js`; everything stepped by the binder's own clock,
no TweenService):
- **M1 opening** (`PlayIntro` on arrival / after a match, `Motion.openingEnd()` = 1.76 s): the bar rises 150 px (0.45 s
  outBack 1.3); tabs Splat-land ×4 Shop 0.10 → Inventory / Gamemodes 0.18 → Loadout / Pass 0.26 with a 56 px ring +
  5 drops in each tab's ink (ts 1.4); labels fade in 0.25 s after their icon (0.2 s); the lit splat Dot-lands ×3 at
  0.42 and its glow fades in 0.4 s; SPAWN Splat-lands at 0.42 (118 px lime ring + 8 drops); coins / gems slide 90 px in at
  0.50 / 0.58 and count up from 0 (0.6 s cubic) 0.2 s later; you / + squares Dot-land at 0.62 / 0.70; SPAWN's title
  stamps ×1.35 → 0.95 → 1 at 0.86; badges Dot-land from 1.10 (+0.06 each); the first SPAWN shine at 2.0.
- **M2 quick pop** (later `PlayIntro`s): ×0.15 → 1, 0.26 s outBack 1.6; bar 0, SPAWN 0.04, coins / squares 0.07.
- **M3 rest:** SPAWN breathes ±1.6 % / 2.2 s, its bubbles bob, a 0.8 s linear shine through `Body.ShineMask` every 2 s
  (a stepped UIGradient band, `SweepShine`); one badge nudges every 6 s (5 px hop, ±9°); a + tile shine every 8 s (gems
  4 s after coins).
- **M4 / M5 / M6 / M7 / M8 / M9 / M10** as PLAN §6: hover lift 24.5 px + 27 % → 100 % + label colour (0.16 s cubic);
  press 0.93 → 1.06 → 1 with a 64 px ring + 6 drops; SPAWN hover ×1.06 + 4 px up and the drips (×1.6 from the top in
  0.62 s, the drop falls 1100 px/s² behind the bar, snap ×0.78, wobble; 1.4 s cycle, the second drop half a cycle later;
  the cycle under way finishes); SPAWN press squash 1.1 × 0.86 + 4.2 Hz wobble + 128 px ring + 10 drops; SPAWNING with
  dots ×3/s at ×0.72; queued: ±3 % / 0.7 s breath, shine every 0.9 s; coins count up 0.6 s, the number punches ×1.1, the
  coin flips twice in 0.7 s, gold ring + 7 drops, "+N" rises 30 px right of the bar (1.3 s); gems punch ×1.22 + a
  four-point star twinkle (0.6 s); badges land / punch ×1.32 + stamp / dry.
- **M14 focus step-back** (while `actions.Focus()`): the bar sinks 170 px, the coins slide 70 px and shrink away, the
  squares shrink 25 % and go, the scrim halves, SPAWN pulses ×1.035 / 0.9 s; 0.3 s in, 0.25 s out (cubic).
- **M15 exit** (`PlayExit`): tabs drop 170 px edges first (Loadout + Pass, +0.05 Inventory + Gamemodes, +0.10 Shop;
  0.4 s inCubic), the bar follows (+0.12, 160 px), the coins slide 320 px out left (+0.05), the squares dry (+0.08),
  SPAWN dries last (+0.25, 0.32 s); `Motion.exitEnd()` = 0.57 s. `EnsureRest` replays the opening after it.
- Fades: the screen's own `Fade` (UiScreens.Transitions, 0.18 s) records and restores transparencies, so the binder
  writes transparencies only between transitions (`Transitions.IsRunning(gui)`, caches cleared after) and hides by scale
  (0.001) elsewhere (no CanvasGroups).

Devices (PLAN §8): `TV` = `GuiService:IsTenFootInterface()`; touch (`TouchEnabled and not KeyboardEnabled`, or gui
`ForceDevice = "Touch"`) under gui `PhoneHeight` (default 500) px = `Phone`, else `Tablet`; else `PC`; gui
`ForceDevice = "PC" | "TV" | "Tablet" | "Phone"` forces one. Each section is placed from its own edge in Scale of the
view (the bottom row from the bottom centre, the coins from the bottom-left corner) and sized by its UIScale (strokes
follow): Phone bottom ×1.5 / coins ×1.4 of ×0.8 (gui `PhoneLayout = "Scale"`: everything × gui `PhoneScale` 1.2), TV ×1.12
inside the 90 % title-safe area (gui `TvScale`, `TvSafe`). On touch screens every target under 44 pt gets an invisible
`TouchHit` (UiFx's own hit areas are off: `MinTouchSize = 0`) and the coins row moves up until the two + areas clear
(33 px on a 390 pt-tall view). The scrim scales its height with the bottom row.

**UI SCALE setting** (FinalSettings, 0.8–1.2; lead's request 11-02): k = gui `UiScale` (specs, previews), else
`SettingsController:GetValue("UiScale")` (only while the game runs; re-read every 0.5 s and on `Changed`). It is folded
into every section's factor, so sections grow / shrink from their own edges; k above 1 is capped where the coins would
meet the bottom row (12 px apart; iPhone SE 667 × 375 at 1.2 → 1.04). `LayoutInfo.Factor` = TV × k and
`LayoutInfo.UiScale` = k go to HudCorner. UiScaler's centre-pivot `SettingsUiScale` (it pins the bottom row at ×1 and
floats it up at 0.8) is removed from every `Screen` child (UiScaler releases such a part) and the clone carries
`UiScaleSelf = true`. Since 11-02 UiScaler itself skips a gui with `UiScaleSelf = true` (DisplaySettingsController.UiScaler
11434 / 44336519, lead-verified), so the removal is only a guard now. Playtest check:
`DisplaySettingsController.DevBridge:Invoke("State").SelfScaled` lists LobbyScreen.

HudCorner host (CONTRACT §3.2): `script.Parent.HudCorner` when present (or `options.CornerModule`; `options.Corner =
false` = none): `new(Screen, { Actions, Players = options.Players, Clock })`, `Layout(info)` before its first `Step` and
on every Device / ViewSize / Factor / Safe change, `Step(now, dt)` every frame, `PlayIntro(t0)`, `QuickPop(t0)`,
`PlayExit(t0)`, `SetFocus(on, t)`, `SetRoster`, `GetPad`, `Inspect` (nested as `Inspect().Corner`), `Destroy`; every
call pcall'd (warned once per method; `Inspect().CornerError`). The HUD runs without it.

Gamepad (PLAN §3; select look = hover look, no rings): SPAWN first (the Gamemodes tab while a vote shows); SPAWN ▼ Shop
(Gamemodes while voting), ▶ the +, ◀ coins +, ▲ the top bar's gear (`HudCorner:GetPad().Gear`, whose ▼ is SPAWN, as
every top-bar button's); the tabs ◀ ▶ along the bar, ▲ SPAWN, Loadout ◀ gems +; coins + ▼ gems +, ▶ SPAWN; gems + ▶
Loadout; the + ◀ SPAWN, ▼ Pass, ▲ the gear (MatchmakingController swaps in the Matching Bar's ✖ while a search can
cancel; the binder never overwrites that link).

Interface = HudNew's: `Gui, Spawn, Vote, CanQueue, Design`; `SetSpawn, SetVote, SetCurrency, SetHints` (stored: no gear
hint in this design), `Notice` (y 628), `SetBadge, SetAlert, SetOwned, SetRoster` (forwarded to HudCorner), `PlayIntro,
PlayExit, EnsureRest, GetDefault, Step, Inspect, Destroy`; plus `Refit(view?)`, `GetLayout()`, `GetCorner()`.
Options (specs / previews): `Clock`, `Corner`, `CornerModule`, `Players`.

## Code (checksum = (h*31+byte) % 2^32)

| Script | Bytes | Checksum | What |
|---|---|---|---|
| `LobbyScreen.HudPolished` | 93214 | 3043230796 | NEW binder (local copy `after/HudPolished.lua`) |
| `LobbyScreen.HudPolished.Motion` | 18805 | 451964712 | NEW pure motion maths (`after/HudPolished.Motion.lua`) |
| `ServerStorage.Tests.Lobby["LobbyHudPolished.spec"]` | 50567 | 3377864489 | NEW spec (`after/LobbyHudPolished.spec.lua`) |

Pushed with the go-live manifests `push1.json`, `push2.json` (create), `push3.json` (v2 + spec), `push4.json` (v3 + spec v2;
each checked the previous checksum, dry run first, "match, compiles"). Unchanged and only read: LobbyController
119322 / 2729015171, LobbyScreen (now the lead's 28331 / 2930867930), HudNew 70468 / 2225503965 (+ Motion 18189 /
2770181957), InkSplat, UiFx, SoonBubble, Common — the 11-02 copies are in `pull/` and `before/` (`pull/CHECKSUMS.txt`).

## Specs

`Lobby/LobbyHudPolished` on clones of `Drafts.LobbyScreen_Polished` (after the swap: `UI.LobbyScreen` while its Version is
"LobbyHUDNewPolished"; a stand-in tree with the CONTRACT paths if neither exists): **22 passed, 0 failed, 0 skipped
(3.8 s)**. Cases: the template contract (anchors, marks, switches, Scaler, every path, Ink<Tab> / Gloss / IconShadow,
section spots); the dispatcher; HudNew interface parity (against HudNew's own binder on its template); tab routing,
Soon!, the vote; the + buttons; SPAWN (deploy, SPAWNING dots, the queue, the SPAWN test, key cap); badges; the glide
(overshoot, ≤ ×1.3 stretch, the two-tab ink weights summing to 1, Shop's ink and IconShadow, back to LOADOUT after
0.5 s); Glide / LightInk / LitRest switches; layouts at 1920 × 1080, 2520 × 1080, 1024 × 768, 844 × 390, 667 × 375 and
TV (inside the screen / safe area, factors, every touch target ≥ 44 pt, the + areas clear, phone tabs ≈ 67 pt and SPAWN
≈ 135 pt wide); the UI Scale at 0.8 / 1.2 on 7 views (edges kept, the cap, Factor for HudCorner, UiScaler's UIScale
removed); a drawn check (AbsolutePosition = Refit's rects within 2 px at 844 × 390 and 1920 × 1080); the opening / quick
pop / exit timings on the fake clock; the focus step-back; coins / gems; SPAWN at rest (breath, shine, drips); the
HudCorner host (call order, a throwing corner, none); the gamepad graph; reduced motion; a clean Destroy.
The full suite is the lead's (not run here).
**After the lead's swap** (UI.LobbyScreen = Version "LobbyHUDNewPolished", LobbyHUDNew parked as
`Drafts.LobbyScreen_LobbyHUDNew`): re-run on the live screen with HudCorner 89013 / 1729457283 (lhp-corner's ArrowHit
clamp): **22 passed, 0 failed, 0 skipped (3.3 s)**; HudPolished unchanged (93214 / 3043230796).

## Verified

- Smoke test on the stand-in tree (`tools/smoke.lua`) and the spec on the real template.
- **Layout redraws** (Studio can't be captured from here): `tools/dump.lua` binds the real template at 8 cases (PC,
  21:9, tablet, two phones, TV, PC at UI scale 1.2, phone at 0.8), plays the opening to rest (+1.9 s) and POSTs every
  visible part's AbsolutePosition / size / art / text; `tools/render_dump.py` redraws them with the imported pictures
  (`captures/layouts/*.jpg`, `sheet.jpg`; magenta = TouchHit, yellow = TV safe area). No section off screen, no touch
  target under 44 pt. lhp-corner's HudCorner was present and bound in these.
- Lesson: a detached ScreenGui measures 800 × 600 in Edit (not 0 × 0), so a bound clone is laid out for that view; specs
  must take design rects from an untouched copy.

## Rollback

The lead's swap / rollback (template moves); no code change. Removing `HudPolished` also falls back (the dispatcher
checks `script:FindFirstChild("HudPolished")`).

## Not done / open (for the lead)

- **Bundle chest:** LobbyController's `buildLobbyEntry` (`LOBBY_ENTRY = true`) adds `Screen.LobbyBundleBtn` at
  (0.9308, 0.25) when there is no `LobbySettingsBtn`: over the players list whenever a new bundle is on sale. D6 says no
  bundle button (open): skip it for Version "LobbyHUDNewPolished".
- **SoonBubble side:** PLAN M9 / E7 put the gems + bubble to the right (the coins row is above it). The binder passes
  `{ Side = "Right" }`; SoonBubble ignores it today (only "above").
- ~~Players list on the pad's View button~~: done in HudCorner (lhp-corner binds the View button and pad B itself when
  live; confirmed 11-02, HudCorner 86431 / 3928950909, its spec 26 / 0 / 0, this spec 22 / 0 with it in place).
- **Not seen moving on screen:** the motion is checked by stepped specs and static redraws only; a live look (Studio in
  front) belongs to the lead's playtest.
- Skipped on purpose: "+20 % brighter" on the + tiles (pictures can't be brightened past their art without an overlay);
  UI sounds beyond UiFx's click / confirm (E12: the SFX plan's cues aren't in the game).
- On notched phones the unit is the safe-area height (DeviceSafeInsets), so sizes come out ~5 % under the plan's
  full-height pt numbers; touch targets are guaranteed by the TouchHit frames anyway.
