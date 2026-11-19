# Missions build: ink splats (ms-ink)

2026-11-04 · WIP place · session ms-ink, "Missions build: ink splats" (lead: "Missions page design plan"). Contract:
`../CONTRACT.md` §5 (the `MissionsInk` API) and §0 (Studio rules). The user's ink rules for this menu:
`~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/ui-splat-left-side.md`.

The ink is PLAN.md §5a I1–I11 (+ §5d, D13, D15, D22–D27). It is built on `Client.UI.InkSplat` with FinalSettings' ink
rules (`Menus.Model.SettingsInk`). Its numbers are the preview engine's (`preview/missions.js`: `makeFx`, `selectable()`,
`landClaimSplat`, `clickInk` / `claimInk`, `ui.claim`, `MS.BC`, `MS.INK`), read from `MissionsMotion.T` wherever ms-screen
put them.

## Scripts

Both are new. No existing script was changed.

| Script | Checksum, bytes | Local copy |
|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions.MissionsInk` (ModuleScript) | **1875038709**, 72 952 (v2) | `MissionsInk.lua` (v1: `MissionsInk.v1.lua`, 563322063 / 72 797) |
| `ServerStorage.Tests.Lobby.MissionsInk.spec` (ModuleScript) | **2013400879**, 32 653 | `MissionsInk.spec.lua` |

Checksum = `(h*31+byte) mod 2^32` (`~/.claude/skills/roblox-ui-go-live/scripts/checksum.py`).

How they went in (HTTP to this Mac is blocked, CONTRACT §0):
- The module went in through `multi_edit`, as two halves joined by a marker:
  - part 1 was 37 922 B / 2264910313, checked in Studio before part 2 replaced the marker;
  - the whole was then checked against the local copy, and it compiles and loads through FreshRequire.
  - v2 was one exact-string `multi_edit` in `_restClaim` on top of v1 (checked v1's sum in Studio first; v2 checked after).
- The spec was created as `Tests.Lobby.MissionsInk_spec`, then renamed `MissionsInk.spec`, because execute_luau can't
  parent into Tests.

Read, not changed:
- `Client.UI.InkSplat`: 16 924 B / 477999377 (unchanged since FinalSettings).
- `Menus.Model.SettingsInk`: 37 441 / 1359466778.
- ms-screen's `PassController.Missions.MissionsMotion`: 22 549 / 1506176443.
- The stub binder `PassController.Missions`: 547 / 2444348152.

## API

`API.md` (sent to ms-screen with the checksum). The contract's signatures hold. The extras are optional arguments:
- `OpenFlash(panel, { Splats = { DailySplat, TabSplat } })`;
- `ClickSplat` opts `Centre / Drops / Hold / BurstSize`;
- `Dot(target, color, drops)`, where `drops` may be MissionsMotion's `{ Drops, Size }`;
- `Land(target, color, preset, opts)`, which takes `T.Claim.RingSplat` / `TagSplat` as opts;
- `Burst`, `Spray`, `SplatOf`, `IsBusy`.

## How it works, and the calls made

1. **Button splats (I3, D23 / D24 / D26)** are the Map Voting splat (`Templates.Splat`). Each one is a clone made on the button's first click and then kept: an ImageLabel child named `ClickSplat`, at the button's lowest child's ZIndex − 1.
   - So it sits behind all the button's art and rides its UIScale (press squash, hover +5 %), as in the preview, where it is the button's first child.
   - Spot and size come from the button's height, in scale units of the button: 1.43 × the height, 7.5 % of the height in, at mid-height, −9°. The "+" squares wear theirs centred, at 1.6 × the height.
   - It lands with the kit's Stamp at the ink's TimeScale (×1.6 → 0.96 → 1, a 6° turn-in) and is fully opaque at once (the preview has no fade-in).
   - It holds 0.35 s (real time, from the click) and dries ×0.85 + fade over 0.20 s Quad In (real time), as in `selectable()`.
   - A button whose own picture is its art (no GuiObject children) gets a `ClickSplatHolder` sibling instead, copying its layout at ZIndex − 1.
2. **Only CLAIM has a selection splat (D27).** `SelectSplat` works on a button named `ClaimBtn`, unless `SelectSplat = "Hover"` (the earlier look).
   - It uses the same splat element: 3 drops, it stays while selected, and dries in 0.20 s when let go.
   - `ClaimLand` lets it go, as the preview's `hover(false)` at the click does.
3. **CLAIM's drawn splat (I11, D22)** is the template's own `ClaimBtn.Splat`. MissionsInk never moves or resizes it.
   - It lands through a UIScale `InkLand` plus a turn, with 10 drops (8 thrown at the 0.6 knob).
   - `ClaimDry(claimBtn, #1B1B1B)` sets its timing from the landing, so the server's answer can come at any time:
     - the colour goes over 0.14 s Quad Out from land + 0.08;
     - the dry (×0.85 + fade, 0.30 s Quad In) starts at land + 0.30, but never sooner than 0.22 s after the call.
   - At rest it is hidden again (ImageTransparency 1), with its own colour and rotation, and no InkLand.
4. **The selected-tab splat (I2)** jumps 0.04 s after `TabSplat(splat, tab)` and lands itself (Stamp, 6 drops = 5 thrown).
   - The jump uses layout units when the tabs are its siblings (the template's SubTabs), so the new tab's pop (×1.08) can't skew it. Otherwise it moves through screen px.
   - On the tab it already marks, it lands again at once. That covers a click on the open tab and DAILY's splat on a DAILY click.
5. **Kit splats (I1 panel flash, I6 ring, I7 counter dot, I8 RESET dot, I9 tag stamp)** follow SettingsInk's rule: a holder in the target's parent at ZIndex − 1, in scale units, climbing out of auto-layouts and scrolling frames. They use the kit's 5 splat pictures.
   - I1 uses the Missions numbers: fitted 1.12 × 1.04, Panel preset, dark #1F9C3C then green 0.05 kit s later at ×0.97, hold 0.25 / fade 0.40 kit s, 0.02 s after M1's start.
   - A Dot on a TextLabel (I8: the card's title) sits behind the text's own TextBounds, because the preview's titles are fitted text. TextBounds includes UIScale; I measured that in Studio.
6. **Droplets** use the kit's pure curves, with the preview's numbers. They are pooled clones of `Templates.Drop` (or round Frames) in the layer (FlyLayer).
   - Counts: the knob throws round(n × 0.8); then the tier (High all, Medium 60 %, Low none); then the per-moment budget (≤ 10 High, ≤ 6 Medium, 0 Low).
   - `MaxLive = 64` droplets at once, the oldest recycled first. A spammed "+" can't pile up the ~4 s droplets.
7. **Its own clock.** Only `Step(dt)` moves time. A moment fired between Steps starts at the last Step's time and shows its start pose at once. `Step` returns at once when nothing moves. A selected CLAIM resting with its splat isn't "busy".
8. **Switches** are read live at every call: `MissionsMotion.Switches`, with `opts.Switches` on top.
   - `InkFx` false: button splats just show and dry; no droplets, no kit splats.
   - `CornerSplats` false, or `SelectSplat` "Hover": a click gives the 11-04 ink burst at the left end (the preview's `clickInk` fallback).
   - `ClickBurst` adds that burst on top.
   - `ClickSplatSide` "Center" centres the splat.
   - `ClaimSplat` "Rest" doesn't land the drawn splat on a click.
   - `ClaimSelectSplat` false turns D27 off.
9. **Pooling and cleanup.** Everything MissionsInk makes is non-Archivable, carries the attribute `MissionsInk = true`, and rests hidden at transparency 1 + Visible false, so a screen fade never records it.
   - `Close()` dries everything within `MissionsMotion.closeLength(10)` = 0.46 s.
   - `Clear()` puts the board back now; a pending tab move still happens, without its landing.
   - `Destroy()` removes every instance it made and restores the drawn CLAIM splats.

## Spec

`RunDetailed({ Filter = "Lobby/MissionsInk" })` through FreshRequire, run in `task.spawn` with the summary written to
`ServerStorage.DevTools` attribute `MsInkSpec`: **24 passed, 0 failed, 0 skipped** (62.9 s, first run).

Studio's log clock lagged real time by about 15 min after its MCP link dropped (18:05–18:33 EST), so that run's
`TESTS PASSED … [filter: Lobby/MissionsInk]` line reads 23:17:47Z.

v2 (after the real-template check): **24 passed, 0 failed, 0 skipped** (3.3 s, Studio id 5ba61b59).

What the spec covers (a code-built board with CONTRACT §2's names, in an unparented ScreenGui):
- **Set-up:** CONTRACT §5's colours and switches; the kit's TimeScale 4; the per-moment budget; MissionsMotion's numbers read through. Idle makes nothing, and the clock only moves with Step.
- **ClickSplat**, on a 400 × 103 bar:
  - it is the button's child under its art, the Map Voting image;
  - start pose ×1.6 turned 6° off −9°;
  - at rest it is 1.43 × 103 = 147.29 px, centred 7.725 px in at mid-height;
  - held to 0.34 s; at 0.45 s it is 0.25 into its 0.20 s Quad-In dry (×0.9625 on the landing curve); hidden at 0.551 s;
  - per-button colours (BACK red, RESET dark, SURE? red, DAILY green) on the splat and its droplets, 5 drops of 6;
  - one splat per button (pooled);
  - the "+" square: centred at 1.6 × its height, in a `ClickSplatHolder` copying its layout at ZIndex − 1;
  - `ClickSplatSide` "Center" and `ClickBurst`;
  - the Hover / CornerSplats-off looks burst at the left end (12 % in, 1.15 × 1.5 × the height, 6 of 7 drops);
  - `InkFx` off.
- **SelectSplat:**
  - CLAIM: under its Glow, 2 of 3 drops, stays while selected, no second landing, dries 0.20 s when let go;
  - BACK gets none, nor does a hidden CLAIM, nor any CLAIM with `ClaimSelectSplat` false;
  - in the Hover look BACK gets one.
- **ClaimLand / ClaimDry:**
  - the landing: InkLand ×1.6, 8 of 10 drops, the selection splat let go;
  - the colour is 0.75 of the way to #1B1B1B at the 0.14 s mid-point, and #1B1B1B by +0.25;
  - not drying at +0.29; v = 0.25 at +0.45;
  - put back at +0.61: hidden, green, −29.2°, no InkLand;
  - a late answer dries 0.22 s after the call; a refused claim dries green.
- **TabSplat:**
  - it stays put until +0.04, then moves by exactly RewardsBtn − ChallengesBtn (layout units) and lands (5 drops);
  - it rests at −9°, moves back on the next switch, and lands in place on the open tab;
  - DailySplat lands in place on DAILY.
- **OpenFlash:**
  - a 1.12 × 1.04 fit holder behind the panel;
  - dark #1F9C3C under green ×0.97, turned 0 / 180 only;
  - its 0.02 s wait, the green 0.2 s later, the two tab-splat landings at +0.12.
- **Land / Dot:**
  - the ring: 1.05 × 0.6 × 140 behind it in pink, 5 drops; the tag Stamp from ×1.6;
  - both gone after Hold + Fade;
  - the title Dot sits on its TextBounds (0.9 × 0.6), the counter Dot is 1.6 × 0.6 × 50;
  - a splat climbs out of a ScrollingFrame.
- **Droplets:**
  - per moment ≤ 10 on High, ≤ 6 on Medium, 0 on Low;
  - `MaxLive` 64, with Made also 64 (the oldest are reused);
  - the pools rest hidden at transparency 1 and are reused.
- **Close / Clear / Destroy:**
  - Close leaves nothing showing within `closeLength(10)` = 0.46 s;
  - Clear does a pending tab move without its landing;
  - Destroy leaves no instance with the `MissionsInk` attribute, and a destroyed ink does nothing.

## Visual check (Edit mode)

`preview_ink.lua`, pasted inline (HTTP blocked):
- It built a temporary non-Archivable `StarterGui._MissionsInkPreview` (DisplayOrder 10000) from plain frames in the Missions colours: a 400 × 103 DAILY, RESET, SURE?, BACK, the two "+" squares, the sub tabs, and four 128 × 46 CLAIM cards.
- A real MissionsInk was bound to it on its own clock and stepped. The viewport was 1249 × 640 (board ×0.593).
- The gui was deleted right after the captures (checked).

| Capture | What it shows |
|---|---|
| `captures/landed_0.75s.jpg` | Every moment at rest:<br>- each bar's splat peeks out of its LEFT end in its own colour (DAILY green, RESET dark, quiet on the panel; SURE? and BACK red), with its droplets;<br>- the "+" squares are centred gold / blue;<br>- the tab splat has jumped to REWARDS and landed;<br>- the CLAIM row: at rest, no splat; mouse-selected and pad-selected (ring), the green splat behind the left end; clicked, the drawn splat on top of the left end. |
| `captures/landing_0.30s.jpg` | The same moments 0.30 s in, still settling from ×1.6, droplets in flight |
| `captures/compare_stills.jpg` | The 0.75 s capture under the plan's `page/stills/click_colors.jpg` ("Now" panel) and `claim_selected.jpg` |

Against the stills, it matches: the spot, size, turn and colour language, and CLAIM's four states. The preview clicks
DAILY with `ClickSplat` only to show the green spot. In the real screen a DAILY click lands `DailySplat` again
(`TabSplat(DailySplat, DailyBtn)`, as the preview's `landSelDaily`), and ms-screen was told so.

## On the real template (later on 11-04, after ms-import's message)

ms-import built `Drafts.PassScreen_Missions` (tree: the shared notes folder's `ms-import_template_tree.txt`). I ran the
ink on a temporary non-Archivable copy (`StarterGui._MissionsInkTemplateCheck`, DisplayOrder 10000), then deleted it.
- The copy had Minimal hidden, Missions shown, `Fit` set to the viewport (×0.593), two `Templates.Card` clones in Centre, and RESET showing its SURE? state.
- The ink used the template's own `Templates.Splat` (Fit, white) and `Templates.Drop` (a 12 px ImageLabel dot), stepped to 0.75 s.
- **What the template has, all as MissionsInk expects:**
  - every button keeps its art in children: DailyBtn Glow 1 / Art 2 / Texture 3 / Label 4 / TimerPill 5;
  - ClaimBtn: Glow 1 / Art 2 / Label 3 / Claimed 4 / Splat 5;
  - the "+" PlusBtn: Holder 1 / Icon 2;
  - so each `ClickSplat` is the button's child at ZIndex 0, under its glow and art, and no `ClickSplatHolder` is needed;
  - `ClaimBtn.Splat` is hidden with `Visible = false` at transparency 0 (Crop, −29.2°);
  - the card's Title (Z 4) gets its I8 dot holder at Z 3, over the Face (Z 2).
- `captures/template_0.75s.jpg`:
  - I1's two lobes (dark, then green) peek out of the Reward Panel's slanted edge;
  - DAILY's splat lands in place;
  - the tab splat has jumped to REWARDS' left end;
  - SURE? and BACK splat red at their left ends;
  - the "+" squares wear small centred gold / blue rims;
  - the tag stamps;
  - the title dot sits on the title's text;
  - CLAIM selected wears the green splat behind its left end, and CLAIM clicked shows the drawn splat.
- **v2 (one exact-string edit in `_restClaim`):** after a claim dries, the drawn splat goes back to the template's own look: `Visible = false` with its transparency 0, its green, −29.2°, no InkLand. v1 left it hidden at transparency 1.
  - Checked on the copy: hidden at transparency 0, then #1B1B1B while drying, then Visible false at transparency 0, green, −29.2°.
  - A splat shown at rest (the "Rest" look) still stays dried.
  - The spec was re-run on v2 (below).

## Not done / owed

- **ms-screen's calls:** `OpenFlash(RewardPanel, { Splats = { DailySplat, TabSplat } })` for I1's tab landings; `TabSplat(DailySplat, DailyBtn)` on a DAILY click; per-button `Drops` (`API.md`).
- **The lead:** the full suite and the live playtests:
  - PC: click splats on every bar, the CLAIM hover splat, claim → CLAIMED dry, the tab switch;
  - phone emulation: taps show the click splat, there is no hover;
  - gamepad: CLAIM's focus splat on open (D12), A / B / X / LB / RB clicks;
  - a screen fade over live ink (the MissionsInk attribute is on everything it makes).
- `MaxLive = 64` is a safety cap of mine, not in the plan; it only shows when a button is spammed.
