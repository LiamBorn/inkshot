# Shop build — shop-screen CHANGES (2026-11-04)

Session "Shop build: screen binder + motion" (lead: "Detailed Shop Plan with videos"; contract `../CONTRACT.md` §4.2).
Ask (via the lead, the user 2026-11-04): implement the approved Shop plan in the WIP place, scaled for mobile, console and
PC, with every planned animation, tween and effect working. This session owns the binder, the StandIn and the binder's
spec only. Nothing here is live: the lead swaps the template.

## Pushed (exact local copies in `code/`)

| Script | Bytes | Checksum | Note |
|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopFinal` | 110,052 | 133482867 | the binder. First push 108,491 / 3416558290 over the lead's 387-byte stub (3619217380) via 4 checksummed chunks in a non-Archivable StringValue + `UpdateSourceAsync`, children kept; the five follow-up edits below by `multi_edit` (~23:50 UTC) → 109,554 / 1972975774; 2026-11-05 ~12:46 UTC the event-time fix (7 edits, "Run 1 fixes" below) → 110,052 / 133482867, re-read in Studio, compiles (the spec loads it) |
| `…Screens.ShopFinal.StandIn` (new ModuleScript) | 17,714 | 1069185873 | CONTRACT §3 built in code: `StandIn.build()` / `.template()` / `.clone()`. 2026-11-05 ~12:39 UTC one edit on 344572151: `template()` prefers the live `StarterGui.UI.WeaponShopScreen` when its Version is "ShopFinal" (the lead's swap), else `Drafts.WeaponShopScreen_Final` |
| `ServerStorage.Tests.Shop.ShopFinal.spec` | 34,020 | 835785938 | 33 cases, **33 / 0** (2026-11-05 12:47 UTC). Made as `ShopFinalSpecSource` (7 edits on the old 32,455 / 2922072816 → 33,174 / 1198877866), renamed `ShopFinal.spec` by execute_luau; for the run-1 fixes renamed back, 6 edits, renamed again |

Every local copy in `code/` equals Studio (sums re-read after each push). Exact edit sets + the Studio texts they
were made on: `push/` (`make_edits.py` simulates each set byte for byte before it is sent).

## What the binder does

`ShopFinal.new(gui, ctx, actions)` (picked by the lead's dispatcher for `Version = "ShopFinal"`):
- **V1 API** LobbyController calls: `Gui`, `Preview` (nil), `Design` ("Final"), `Open(view)` (fills; `view.Data.Coins /
  .Gems` → the counters), `Refresh(view)`, `SelectTab / CycleTab / Select / SetInkColor` (no-ops: no tabs, D20),
  `CycleSkin() → false`, `GetSelection() → nil`, `Step(dt)`, `Notice(text, kind)` (the Toast, T.Toast),
  `GetDefault()` = the Featured price (D14), `Inspect()`, `Destroy()`.
- **Its own:** `PlayIntro()` (M1), `PlayClose(onDone)` (M9), `HandleBack() → boolean` (the lead's wiring: asks
  ShopController's `OnBack()` first — true = its Studio prompt closed — else M9 then `actions.Back()`; true while closing;
  false before any open), `SetShop(view)`, `SetCounters(coins, gems)`, `Purchase(key, phase, info?)`, `PointAtPacks()`,
  `SetDevice(device)`, `Refit()`, `SetActions(actions)`.
- **Controller:** `ShopController:Bind(binder)` as new's last step (pcall-require of `Controllers.ShopController`;
  `ctx.ShopController` overrides it, `false` = none). Actions `OnBuy / OnInspect / OnPlus / OnBack` (shop-controller's
  shapes). OnBuy is called AT the click (the controller owns the 0.12 s PromptDelay of its Studio stand-in); the
  controller answers `Purchase(key, "Prompt" | "Cancelled" | "Granted" | "Failed" | "Soon", info)`. Never fires remotes.
- **Layouts / ink:** `ShopLayout.new(screen, { Motion, Device, GetDevice, Viewport, TenFoot, OnTouchArea })` before the
  fader takes its rest values; every motion is an offset from `layout:Rest(part)` in `layout:Px()` units (design-px
  fallback where nothing is laid out, i.e. specs); `ShopInk.new(screen, ShopMotion, { Gui, Seed })`, `ink:Step(dt)` last
  in Step. No-op stand-ins when either module is missing or fails.
- **Motion** (every number from `ShopFinal.ShopMotion`, the lead's; nothing redefined):
  - M1 open from `PlayIntro` (+ T.Open.Start): Featured slide −70 + fade; FEATURED / LEGENDARY tag rise + pop; title,
    subtitle, includes, timer, old price rise + fade at their TextDelays; the 3,600 tag tips 0 → −OldPriceTilt (E13, Back
    Out) and its strike draws across from the left (E4, Size.X of its rest); the Featured price pops; the −30 % sticker pops
    + `ink:Sticker` at +0.44; headers slide, REFRESH IN fades; cards drop 35 ms apart (deals +0.12, packs +0.24), each
    face settles (−4, −4), item / tag / price pop; coins / gems drop; BACK slides; `ink:Open()` at the start; the pad
    ring from +0.36. Ends at INTRO_END (0.61 s after Start), then one exact write of every rest value.
  - No-wipe open (coming back from the Inspect room): PlayIntro finds UiScreens' Pop running → `Transitions.Cancel` +
    `SetVisibility(1)` (the lead OK'd, read-only use of UiScreens), and the background fades in with T.Open.Background.
  - M2 hover / pad focus (D25): face lift (−3, −3), item −6 px ×1.04, price ×1.06; owned cards don't lift; none on touch.
  - M3 press (D26): price / BACK / "+" squash 0.94 (0.06 s Quad In, 0.14 s Back Out), a card's face presses (+3, +3) and
    its item squashes; `ink:Press` from the left end (I3).
  - D7 click rule: Rotation 0 → −2.15 (cards) / −2 (Featured) Back Out, SelectedFace in (Textures switch),
    `ink:Stamp` (SelectSplat), label to 45 % (T.Buy.Dim); Cancelled/Failed/Soon → flat (Unturn 0.10), `ink:Dry` 0.20,
    undim (Undim, 0.15 + 0.15); Failed → its Text in the Toast; no answer for PromptTimeout → flat.
  - M4 Granted: `ink:Grant` + Confirm cue; +0.08: items → ✓ OWNED (OwnedFace + state label, 0.14), unturn 0.12,
    dry 0.30, item pop; packs → item pop, `ink:Gems(item, gem icon, 5, onEach)` (E6), each landing adds a fifth
    (CountStep), bumps icon / number, the first floats "+N"; a SetCounters gem total that arrives meanwhile is held
    until the last gem lands; the pack goes flat (it sells again). Refunded deals fly their refund too.
  - M5 SOON: the controller's "Soon" (or a SOON click with no controller): ±7 px decaying shake, 3 swings, 0.25 s
    (T.Soon) + `ink:Deny(btn, false)` (ShopInk's flick only) + the Error cue.
  - M6 timers: a new REFRESH IN / ENDS IN text rolls (old up and out, new from +26 px, T.Timer) in two runtime copies
    clipped by the label.
  - M7 new Day: each deal flips (Size.X 1 → 0 Quad In 0.09, the new content at the midpoint, 0 → 1 Back Out 0.16),
    60 ms apart, `ink:Dot(name, green, 3, 0.9)`, tag + item pops.
  - M8 `PointAtPacks()`: touch → `layout:ScrollTo("Packs", 0.52)` at +0.05; header pop + `ink:Point(header)` at
    +0.12 (touch +0.50); the pack prices bump 50 ms apart; during the open it waits for the open's end.
  - M9 close: cards fold bottom-first (Pack3 … Deal1, the Featured last, 20 ms apart), the screen fades and shrinks to
    0.985 (Board.Pose) from 0.18 s, the background 0.22 s, `ink:Close(0.40)`; `onDone` deferred once at 0.40 s
    (+ a 0.9 s real-time fallback so a screen that stops drawing still closes).
  - M12 pad: the PLAN §6 NextSelection graph (▶ Featured → Deal1, ◀ ▶ along rows, ▲ ▼ between rows, ◀ from a first
    card → Featured, ▲ from the deals → gem "+", "+" ◀ ▶, ▼ Featured → BACK); the focused card wears M2; the ring glides
    0.12 s (T.Focus) to the focused button (+8 px), gamepad only; Y inspects the focused Featured / deal (CAS 3101).
  - E7 counters: SetCounters count-up T.Counter (0.6 s Cubic Out), bump (IconBump / NumberBump), "+N" (T.Buy.Gain:
    the preview's fade-in sixth, fade-out last 40 %, −22 px Cubic Out rise).
- **D8 Inspect:** a runtime see-through `ArtHit` button in the Featured art and each deal's face → `OnInspect(key)`.
- **Touch:** a finger that travelled > 12 px (or scrolled the row) is not a tap: no buy, no inspect.
- **Fades:** a node fader (rest values taken at bind, written only when an alpha changes; ShopInk's parts and the
  price faces / labels are left to their owners), binder-owned looks for the price faces / labels / state labels, the
  rolling copies, "+N", the Toast and the ring.
- **Runtime parts** (LobbyRuntime): StateLabel per price (✓ OWNED / SOON, 0.72 × the price text), RollOld / RollNew,
  ArtHit ×4, ShopNoRing (the invisible selection image); Poses only where the template has none and the part is not a
  text. All destroyed in `Destroy()`.

## Smoke (Edit, FreshRequire, a ServerStorage clone of `Drafts.WeaponShopScreen_Final`, 23:14 UTC)

new OK with the real ShopLayout (Board) and ShopInk; PlayIntro → the closed pose at once; at +0.2 s the Featured at
0.996; at 1.0 s Shown, OldPrice −8, strike drawn; a click with no controller → selected, flat again after 0.12 s;
SetShop → texts + SOON dark; HandleBack → Closed at 0.40 s, `actions.Back()` once; Destroy → 0 runtime parts left.

## Follow-up edits (pushed ~23:50 UTC: five exact-string edits, 3416558290 → 1972975774)

1. `poseOf` makes no Pose on texts (shop-import README §2: texts are Pose-free because of the Scaler's BigText UIScale)
   and only moves `UiFxScale` behind a Pose (Roblox applies only an object's FIRST UIScale: checked in Studio).
2. Tag looks learned from `Screen.Templates.Tags` first, then the cards.
3. The ring's looks cover every part in it (the Glow band frame / its stroke), not only pictures.
4. `_inkCall` counts each ShopInk call in `Inspect().Calls["Ink<Method>"]` (the spec reads them; ShopInk's own log is capped).
5. `Inspect().Counters.<n>.Gain` = the "+N" while it floats (logical, not the label's Visible).

## Spec `Tests.Shop.ShopFinal.spec` (33 / 0, 2026-11-05 12:47 UTC)

`code/ShopFinal.spec.lua`: a clone of the template (the live `UI.WeaponShopScreen` with Version "ShopFinal", else the
draft, else the StandIn) in a non-Archivable ServerStorage folder, the real ShopLayout (viewport 1920 × 1080) + ShopInk
(Seed 7), a fake ShopController. 33 cases: binding + V1 API, SetShop at bind,
the dispatcher + StandIn, M1 values (closed pose, slide, tilt + strike, the card stagger / settle / item pop, the end at
rest), the no-wipe open, D7 / Prompt / Cancelled / Granted / owned / pack gems / SOON / Failed / one-at-a-time / timeout /
no controller, M2 / M3, M6 / M7 / M8, HandleBack → M9 → Back once, the BACK button, the pad graph + ring, E7, the Toast,
Destroy, the template untouched. Run: `Filter = "Shop/ShopFinal"` (default root), or as this session ran it,
`run_spec.lua`: `Roots = { Tests.Shop }`, `Filter = "ShopFinal"` (labels are then "ShopFinal > …"; the log line reads
`[filter: ShopFinal]`; the filter also matches one ShopMotion case, "Version = ShopFinal picks ShopFinal, anything else
V1", so the script counts only names starting with "ShopFinal"). TestRunner requires every spec module under its
roots even with a Filter, so the narrow root loads 7 modules instead of all of `Tests`.

**Run 1** (12:41 UTC, 2.1 s): 27 passed, 6 failed. **Run 2** (12:47 UTC, 1.6 s) after the fixes below: **ShopFinal 33
passed, 0 failed, 0 skipped**; all matched 34 / 0 (`TESTS PASSED: 34 passed, 0 failed, 0 skipped (1603 ms) [filter:
ShopFinal]`). No `ShopFinalSpec` folder left in ServerStorage; Studio at 5,172 MB.

### Run 1 fixes (2026-11-05)

Studio lays this ServerStorage clone out (against the Edit viewport: the Board drew at 1137.8 × 640 = 640 × 16 / 9),
not at the forced 1920 × 1080, so the binder's drawn-parent branch ran (offset = px × `layout:Px()` / the parent's drawn
size, Px = 1 for the forced viewport). That is the production path, so the binder is right; the spec assumed an
undrawn clone.
1. Spec: `perPx(b, part, axis, design)`: one design px in the parent's Scale the way the binder converts it (drawn
   parent: `b:_px()` / its drawn size; undrawn: 1 / its design size). Used by the Featured slide (−70), the deals'
   drop (−14) and the hover lift (−3) checks.
2. Spec: `b:_rest(part)` returns (Position, Size): the strike's draw and the daily flip's squash now compare with the
   rest **Size** (the spec had taken the Position as the width).
3. Binder (event time): the hover, pad-focus and device-driven anims (a price's hover, a card's lift, BACK / "+" hover,
   the ring's alpha and glide) started at the first Step AFTER the change: one frame late (the hover lift was 0.889
   at 0.12 s, the ring 0.979 at 0.13 s). `Step` now passes the clock from before its advance (`since`, the clock every
   change made between Steps happened at) to `_render(t, since)`, and those five `animTo` calls + `_ringAt` start
   there, as SetShop's flip, purchases and PointAtPacks already do. Renders from handlers (`_render(self._t)`) are
   unchanged (since = t).

## Studio connection

From ~23:19 UTC the MCP link dropped repeatedly (after the Claude app restart; then other builds' long spec runs and the
Mac running out of memory stalled Studio). The follow-up edits landed between drops. At ~00:00 UTC the lead paused the
Shop build until the Weapons / Inventory / Missions builds are done with Studio: no Studio calls from this session
until the lead says resume. No lock is held (`.studio_lock` / `.push_lock` not taken).

**2026-11-05, stopped again before any write.** ~11:17 UTC the lead said resume (studio_id 5ba61b59-…). 11:19 UTC took
`.studio_lock` and made ONE read-only call: ShopFinal 109,554 / 1972975774 (= local), StandIn 17,384 / 344572151 (old,
local is 1069185873), `Tests.Shop.ShopFinalSpecSource` 32,455 / 2922072816 (old draft), the template only at
`Drafts.WeaponShopScreen_Final` (`UI.WeaponShopScreen` has no Version attribute yet), DevTools has no ShopFinalSpec
attribute, no staged StringValues, Studio at 8,567 MB. Then the lead said HOLD (the user is ⌘Q-restarting Studio; the
Inventory and Missions playtests run first). No write made; lock released 11:19:47 UTC. Waiting for the lead's resume
and the new studio_id. Every Owed step below is still owed.

**2026-11-05, resumed and done.** ~12:37 UTC the lead said resume (studio_id 5bfbe2fc-…, Studio restarted 11:26 UTC,
Edit, nothing playing). Took `.studio_lock` 12:37:54 UTC. One read-only check: every sum survived the restart
(ShopFinal 109,554 / 1972975774, StandIn 17,384 / 344572151, ShopFinalSpecSource 32,455 / 2922072816, ShopMotion
15,855 / 26986576, ShopInk 63,572 / 2790280724, ShopLayout 63,283 / 929089069, dispatcher 2,928 / 2745223834,
LobbyController 129,958 / 3855641186; Studio 5,115 MB). Then: the StandIn edit, the 7 spec edits, the sum check +
rename (allowed), run 1, the fixes, run 2 (above). One call at a time throughout; no playtest, no full suite.
Lock released 12:48:52 UTC.

## Sibling notes taken in

- shop-ink: a card's `Name` child must be read with `FindFirstChild("Name")` (`card.Name` is the string): the binder
  already does (`NameLabel`, used for M7's `ink:Dot`).
- shop-ink (later): ShopInk in Studio is 63,572 / 2790280724, API unchanged; every call warns once and returns on a
  target that isn't a GuiObject; `Gems` with a bad target still runs onEach at each landing time; flying gems keep the
  template Gem's 15° tilt. Nothing to change in the binder.
- shop-layout (final): ShopLayout in Studio is 63,283 / 929089069 (Shop/ShopLayout 17 / 0 on the real template), API
  unchanged; it now keeps Roblox's top bar clear (phones: k = 449 / (H − bar − 1); gui attribute ClearTopbar = false
  restores the plan's layout). The binder reads `Px()` every render and `Rest(part)` at every write, nothing
  hard-coded: no change needed.
- shop-layout: the template's PlusBtns are see-through hit areas with an `Art` child, grown to 44 pt on touch; no
  TouchArea wiring needed: the binder's PlusBtn wiring covers it (its `OnTouchArea` hook stays as the fallback).

## Owed

Steps 1–4 of the resume list (prepared 2026-11-05 while held: Studio texts rebuilt from this session's own `multi_edit`
calls, exact edit sets in `push/`) were DONE 12:37–12:48 UTC (see "Studio connection" and the spec's run 1 / run 2).
Left for others:
- **A look on screen is the lead's playtest** (the swap, then a live open / hover / buy / close on PC, pad and touch).
  The binder has been stepped only in Edit mode, on a ServerStorage clone that Studio lays out but never draws.
- `Shop/ShopFinal` has not run with the default root (`Filter = "Shop/ShopFinal"`): same 33 cases, it only loads more
  modules. After the swap the spec binds the live `UI.WeaponShopScreen` (Version "ShopFinal") instead of the draft.

Known, not changed: `_commit` writes a Pose scale only when it moves more than 1e-4, so a pop can end on its last
written value (e.g. 1.00007) instead of exactly 1 (invisible). The spec's 1e-6 checks after M8 pass for its timings.

Desk-check while held (spec vs binder, ShopMotion, ShopInk, TestRunner, Transitions, the import's template): every
Inspect field and test hook the spec reads exists; M1's numbers (Start 0.05, card delays 0.12 / 0.24, stagger 0.035,
settle +0.04, item pop +0.08, tilt +0.28 / 0.22 s, strike +0.33 / 0.18 s, INTRO_END 0.61 without Start) match the
spec's waits; the gem flight runs at the controls' pace in ShopInk (first landing +0.60 s after the grant); the pad
graph's 15 moves follow `_linkGraph`; the SOON path calls Deny once; the real template's Header is a Frame with a
Pose and its cards are 258.4 px wide. It missed the two things run 1 found (the drawn clone, `_rest`'s second value).
