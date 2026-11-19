# Top 3 plates screen (t3-screen) — READY for the swap in WIP (2026-10-21)

The request (user, 2026-10-21): "Studio is open, build this entire plan … Open up multiple chats/worktrees to speed this
up", for `../../PLAN.md` (every ★ pick D1–D23) under `../CONTRACT.md` ("Screen"). This session built the new plate
screen to the go-live point, steps 1–9 of `~/.claude/skills/roblox-ui-go-live`. **Not live yet: the lead swaps**
(`swap.lua`, not run) and flips `MatchEndConfig.LineupStyle`. Until then the live `StarterGui.UI.Top5PlayersScreen`
is the 10-09 top-5 template and the dispatcher binds it with V1, exactly as before.

## What is ready

`StarterGui.UI.Drafts.Top5PlayersScreen_Top3` (gui attribute **`Version = "Top3"`**, `Enabled = false`, the live
Top5PlayersScreen's ScreenGui settings) is the runtime template of the Figma frame Top3 (Splatoon UI › InkShot,
1217:883), built by `template_top3.lua` from t3-import's `Drafts.Top3Screen_Import` + clones of the live
`Screen.LobbyBtn` / `Screen.XpStrip` (same place, same look). `MatchHud.Screens.Top5PlayersScreen` is now a
dispatcher: `Version == "Top3"` → `Top3Screen` (NEW), anything else → `Top5PlayersScreenV1` (today's binder, renamed,
source unchanged). The lead's swap renames the template `UI.Top5PlayersScreen` and parks today's as
`Drafts.Top5PlayersScreen_Top5`; the registered-screen count (24) does not change.

| Plan item | Built (Top3Screen; plate time p = l − (Top3.Land[r] + Top3.PlateDelay)) |
|---|---|
| F1 splat-on | InkSplat Splat at ×¼ (0.2 → 1.12 at p 0.36 → 1 by 0.92, 24° turn → 0, alpha in 0.16 s) on the Plate (boxed to the Goo picture = the pivot) |
| F2 droplets | Drop1–5 fly from under the plate's centre to their Figma spots, p 0.08 → 0.42 (out-cubic, stagger by x), scale 0.3 → 1.25 → 1; **no drips** (owner pick) |
| F3 place word | Stamp at ×½ from p 0.16 (1.6 → 0.96 → 1); white band shine p 0.62 → 1.12 (Shine label) |
| F4 name | slides from −22 px with a fade, p 0.26 → 0.56; word + 10 px + name centred on x 170, shrinks together to ≤ 300 px (E5) |
| F5 splatters | drops in from −12 px (back-out) at p 0.44, counts 0 → N over 0.85 s, punch 1.12 at 1.3; "1 Splatter" (D19) |
| F6 lifetime | drops in at 0.58, counts Lifetime − LifetimeAdd → Lifetime over 0.9 s from 0.7, gold "+LifetimeAdd" floats 24 px (0.72 → 1.72), punch 1.1 at 1.62; no "+N" for 0 added; a nil Lifetime (bot) folds the line away and "Using" moves up 41 px (D12) |
| F7 + R1–R5 | "Using " white + “gun” stamping at 0.84 in its tier's top-to-bottom look (ItemRarity light → middle stop; Common as drawn #FFF → #999); skin: "<Skin> <Gun>" in the skin's tier (D9, "Koi Ink AK" Legendary), Mythic → Legendary (R5); Rare: one shine + glow; Epic / Legendary: shine + 5 sparkles + glow, the shine again every 3 s (D10; the mock-up's exact rule, which gives two passes back to back first) |
| F8 | the 1st's soft gold glow behind (0.55 ± 0.25 at 0.38 Hz) from p 1.2 (`Top3.FirstGlow`, D23) |
| F9 | jelly squash ±1.1 % at 0.8 /s per plate out of phase, droplets bob ±1.2 px, from p 1.2 |
| F10 | a white band over a white silhouette of the goo every 4 s (0.9 s pass) once settled |
| F11 | InkSplat dry (×0.85 + fade, 0.35 s) at `Top3.ExitAt`, about the goo's centre |
| F12 | 3rd → 2nd → 1st from `Top3.Land` (0.65 / 1.35 / 2.05 plate times) |
| F13 / D17 | `Screen.Version`: static, from the reveal; its words = `LobbyController.LoadoutModel.version` once a second of l |
| D6 / M6 | `Render(l, reduced, xp?, feet?)`: plate r's anchor (the Goo's centre x, `Top3.FeetDown` under the group's top) on `feet[r]` (GUI px), else its rest spot; kept inside the Screen (safe area) |
| D4 / D15 / E2 | rest spots: 3 players the Figma spots (`SecondSide "Left"` swaps the 2nd's and 3rd's); 2 split round the centre (x 730 / 1190 of the 1920 frame, the 1st in front); 1 centred (x 960) |
| E10 | place groups sized by the screen's HEIGHT (UIAspectRatioConstraint ScaleWithParentSize / Height), spots in Scale (they move in on 4:3); below 500 px tall a `PhoneScale` 1.3 minimum |
| D7 / D3 | LOBBY + XP strip as V1 at `Top3.ButtonsAt` (hidden and inert before, onLobby after; XP counts over XpCount; LEVEL UP! pop) |
| rule 9 | low quality (`SavedQualityLevel ≤ 3`, read as MatchHud reads it, at Prepare): no gold glow, no sparkles |
| D16 | no YOU tag, no own-ink name |

Reduced motion (RoundEnd's flag; the game ignores Roblox's setting): fades only. `Inspect().Design == "Top3"`.

## Code (checksum = (h*31+byte) % 2^32)

| Script | Bytes | Checksum | What |
|---|---|---|---|
| `MatchHud.Screens.Top3Screen` | 62622 | 2104324496 | NEW, the V2 binder (`new(gui, onLobby?, options?)`, Prepare, GetCardPoints, Render(l, reduced, xp?, feet?), GetButtons, Reset, Inspect, Destroy; pure helpers plateAt, splattersText, lifetimeText, countAt, weaponOf, restAnchor, tierLook, xpText, levelAt) |
| `MatchHud.Screens.Top5PlayersScreen` | 2265 | 3315166568 | NEW dispatcher (was the binder, 32643 / 951645027); V1's statics stay reachable through it (`__index`) |
| `MatchHud.Screens.Top5PlayersScreenV1` | 32643 | 951645027 | today's binder, renamed, source unchanged |

Local copies: `code/` + `after/` (new), `pull/` + `before/` (as pulled, 2026-10-21 16:20; equal to the contract's
checksums). Unchanged and read: MatchHud main 130801 / 2282628231 (MatchHud binds `Screens.Top5PlayersScreen.new(gui,
onLobby)`), RoundEnd, MatchEndConfig 7112 / 3383386535 (Top3 block), Ui 5289 / 336578174, UiScale 13929 / 2335908845,
UiFx 53686 / 3393644005, InkSplat 16924 / 477999377, Format 1409 / 677415699, ItemRarity 6192 / 3791178021,
ItemCatalog 24253 / 229821537. No config key added.

Pushes (gen_push.py, every step `match, compiles`): `push_binder.json` (Top3Screen, new) then `push_live.json`
(rename → V1 expecting before/, dispatcher new, V1 spec expecting before/, V2 spec new).

## Template (`template_top3.lua`, 15595 / 3599647473; 268 descendants)

```
Top5PlayersScreen_Top3 (Version Top3, Figma "Splatoon UI › InkShot › Top3 (1217:883)", DesignWidth/Height 1920/1080)
  Scaler (the draft's; Enabled as the live one's)
  Screen
    Third (Z2) / Second (Z3) / First (Z4)   375 x 208 at the Figma spots; aspect ScaleWithParentSize / Height
      Body [Pose]
        Glow (glow_gold, Z0, hidden)
        Plate (the Goo's box 370 x 93 at (184, 55.5)) { Drop1..5 (behind), Goo, Glint [UIGradient band] }
        Splatters [Pose], Lifetime [Pose]   Frame { Shadow, Text }: TextScaled off, DesignTextSize 28.9
        Title [Fit] { PlaceWord [Pose] { Shadow, Text [metal UIGradient], Shine }, PlayerName { Shadow, Text } }
        Using [Fit] { Label, Weapon [Pose] { Glow [UIStroke], Shadow, Text [tier UIGradient], Shine } }
        Plus [Pose] (hidden), Sparkles { Spark1..5 { Rim } } (hidden)
    LobbyBtn (Z10), XpStrip (Z6)   clones of the live template's
    Version (Z1)
```
Every GuiObject at AnchorPoint 0.5, 0.5 (asserted); plate labels lose `FitLine` (UiScale would switch TextScaled back
on) and their strokes' `BaseThickness` becomes `DesignThickness` (the binder scales them with the plate); "Note"
attributes on every addition. Effect pictures (`make_art.py`, uploaded, ids in `art/uploads.json`): glint_mask
113201973018839 (white silhouette of the goo, its framing), glow_gold 95609995009065, sparkle 125986037441484,
sparkle_rim 130889212714376. The goo / droplets are t3-import's (85477866584058, …).

## Specs (ServerStorage.Tests.MatchEnd)

| Spec | Bytes | Checksum | Change |
|---|---|---|---|
| `Top3Screen.spec` | 32457 | 3571407849 | NEW, 32 cases: template parts + rules, settings + LOBBY / XP equal to the live, height sizing at the Figma spots, dispatcher both ways (+ V1 statics), hidden at bind, Prepare 0–5 entries, DisplayName fallback, texts (D19), guns / tiers / skins, tier gradients, the 3rd → 2nd → 1st order, F1–F11, bot fold, Rare / Epic shines + sparkles, low quality, reduced motion, purity, Reset, rest anchors 16:9 + duo / solo / SecondSide, feet riding, edge clamp, 4:3 + phone, long name, LOBBY, XP strip, version line, Destroy |
| `Top5PlayersScreen.spec` | 24552 | 2723312391 | was 23464 / 3413600047: requires `Top5PlayersScreenV1`; template = `Drafts.Top5PlayersScreen_Top5`, else the live screen while it carries the top-5 mark (Figma "… Top5Players (634:581)", no Version Top3) — the rollback stays tested before and after the swap |

Results: `MatchEnd/Top3Screen` 32 / 0; `MatchEnd/Top5PlayersScreen` 21 / 0 (V1 on the live template); `MatchEnd`
**266 / 0** after the push (185 / 0 before, the rest = my 32 + t3-stage's 19 + t3-spots' 30); `UIKit` 130 / 0 / 1
skipped (the template sits in Drafts). Smoke test (FreshRequire on a clone, l −1 … 7) clean. The full suite is the
lead's.

## Verified (Edit; Studio not drawing, so no screen_capture)
- Layout dumps of the real binder on a StarterGui clone (`dump_layout.lua`, `captures/layout_*.json`) redrawn with the
  game's pictures (`render_layout.py`): `captures/compare_figma.jpg` (Figma over the redraw, the frame's own words:
  the plates, title rows and lines sit where Figma draws them), `preview_reveal3.jpg` (l 1.62), `preview_mid.jpg`
  (l 2.3), `preview_settled.jpg` (l 4.2, LEVEL UP!), `preview_bot.jpg` (a bot + a long name + Legendary RPG),
  `preview_phone.jpg` (844 x 390).
- Found and fixed on the way: the Goo pivot (t3-import's corrected 55.5), the droplets' exact rest size, the 1st's
  glow strength (the mock-up's), the "+N" measured against the final lifetime words, the purity spec ignoring the live
  ping in the version line.

## Swap / rollback (prepared, NOT run — the lead swaps)
`swap.lua` 2137 / 831321801: `UI.Top5PlayersScreen` (Figma = "Splatoon UI › Gameplay HUD › Top5Players (634:581)") →
`Drafts.Top5PlayersScreen_Top5`; `Drafts.Top5PlayersScreen_Top3` (Version Top3) → `UI.Top5PlayersScreen` (Enabled /
ResetOnSpawn / DisplayOrder copied). `rollback.lua` 2138 / 4133421389 reverses it. Dry copies `dry/swap.lua` 2136 /
1235770560, `dry/rollback.lua` 2137 / 767326336. gen_swap.py's checksum-first loaders point at port 8963 (this
session's server, stopped at the end): serve `build/screen` on the lead's port and change only the port in the loader
(the checksum stays), or paste the file inline. Rollback needs no code change (the dispatcher binds V1).

## Not done / for the lead
- The swap, `LineupStyle = "Top3"` (together: V2 shows only `Top[1..3]` and gives 3 card points, so today's 5-puppet
  line-up path must not run on the new template), RoundEnd passing `show:FeetPoints()`, the full suite, the playtest.
- Live checks: the plates riding the landed players (feet), the glint / glow / sparkles drawn (Studio in front), the
  gamepad LOBBY selection (RoundEnd selects at Top5.ButtonsAt + 0.05 = the same 1.2 s), phone and 4:3, a bot in the top
  3, low quality (Settings ≤ 3).
- On a phone (≤ 500 px tall) the 1st's "Using" line covers the version line (cosmetic).
