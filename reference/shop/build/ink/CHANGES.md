# Shop build: ink effects (shop-ink) — CHANGES (2026-11-04)

Session "shop-ink" of the Shop build (lead: "Detailed Shop Plan with videos"; contract `../CONTRACT.md` §4.5). The user's ask
(2026-11-04): implement the approved Shop plan (`reference/shop/PLAN.md`, Figma FinalShop 1598:738) into the WIP place with every
planned animation, tween and effect working. This session wrote the shop's ink module and its spec; nothing is live yet (the lead
swaps the screen in).

## Pushed (WIP place, Studio `5ba61b59-…` since the 11-05 ~03:39 UTC restart; before: `b278d768-…`, `f675547e-…`)

| Script | Path | Bytes | Checksum (h*31+byte mod 2^32) | Local copy |
|---|---|---|---|---|
| ShopInk (ModuleScript) | `StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopFinal.ShopInk` | 63,572 | 2790280724 | `code/ShopInk.lua` (= Studio) |
| ShopInk.spec (ModuleScript) | `ServerStorage.Tests.Shop.ShopInk.spec` | 45,049 | 184071071 | OLD: `code/ShopInk.spec.lua` is 45,977 / 2348780902, not pushed (below) |

History: ShopInk first pushed at 61,797 / 1322243514 (multi_edit create), then 3 exact-string edits (Deny's shake made opt-in, below)
→ 62,180 / 4284204409; 11-05 03:58 UTC the template-pass fix, 16 exact-string edits in one atomic multi_edit
(`push/ShopInk.lua.edits.json`) → 63,572 / 2790280724, verified in Studio (bytes, checksum, `loadstring` compiles). The spec was created as `ShopInkSpec` with multi_edit and renamed to `ShopInk.spec` (a dotted name can't be
created by path). Both verified in Studio (bytes, checksum, `loadstring` compile, FreshRequire).

To edit the spec later: rename it to `ShopInkSpec`, multi_edit exact strings, rename back (script_read / multi_edit can't address a
dotted name).

## Spec run

`F.new():Require(TestRunner).RunDetailed({ Filter = "Shop/ShopInk" })` →
**TESTS PASSED: 35 passed, 0 failed, 1 skipped (4.8 s)**. The skipped case is "every call on shop-screen's StandIn (not pushed
yet)": it switches itself on when `ShopFinal.StandIn` exists (`StandIn.build()`), and uses a clone of
`StarterGui.UI.Drafts.WeaponShopScreen_Final` once shop-import's template exists (a spec never touches the template itself).

What the spec covers, on a code-built CONTRACT §3 board (800 × 450 in an unparented 800 × 600 ScreenGui, centred parts) with a
fake clock through `Step(dt)`:
- set-up: ShopMotion's colours, knob 0.6, TimeScale 4, left side; the FlyLayer is the droplet layer (or its own non-archivable
  layer, destroyed with the ink); CornerSplats applied at construction; idle does nothing; undrawn parts get no ink.
- Press (I3): the burst's centre 12 % of the height in from the LEFT end, 1.7 × the height, just under the button (ZIndex − 1),
  yellow, 6 of 7 droplets; the kit's burst at TimeScale 4 (×1 at 0.32 s, gone at 1.6 s); measured at rest through a squashed Pose;
  red on BACK; gold / blue from the middle of a "+" (2.2 × 0.6 of its side, 5 of 6); InkColor and the call's colour win;
  ClickSplatSide "Centre"; InkTimeScale 2 plays it twice as fast and leaves the shared kit at 4.
- budget: round(n × 0.8) at the 0.6 knob, then High all / Medium 60 % / Low none (I5: 8 + 3 / 5 + 2 / 0); at most 60 (High) /
  36 (Medium) live droplets and 24 splat pictures.
- Stamp / Dry (I14, D27): the price's own Splat shown at once, ×1.6 → ×0.96 at 0.32 s → rest at 0.72 s, on its authored Rotation
  (never reset) and Size; 2 of 3 droplets in its own yellow; Dry ×0.85 while fading, 0.20 s Quad In (OWNED 0.30 s); a Splat with
  its own UIScale is scaled through its Size and put back exactly; re-stamp mid-dry; SelectSplat / CornerSplats off → no stamp.
- Open (I1): two splats fitted to the Featured art (1.07 × 1.06) behind it, dark at +0.02 s, green 0.05 kit s later at ×0.97,
  turned 0° / 180° only, no droplets; corner splats shown / hidden; the last visit cleared; every price Splat back at rest;
  RestSelected (I12) stamps at deals 0.12 + 0.035 i + 0.16, packs 0.24 + 0.035 i + 0.16, the Featured 0.36 (also inside one long step).
- Grant (I5): ×1.8 burst (2.07 h) + green Dot (1.4 h) at the left end; Dot (I8) ×0.9 under a name; Sticker (I9) pink Stamp behind
  the −30 % sticker, 4 of 5 droplets 0.16 s later.
- Point (I10): the header's green "InkPoint" (corner-splat art, 1.43 h, −9°, under its Shape) at 0.075 h + 4 px, 5 of 6 droplets,
  holds 2.2 s, dries 0.30 s, destroyed; a second Point re-lands and holds again.
- Gems (E6 + I6): 5 gems from 35 % down the item, 0.04 s apart, 0.52 s, ×1.35 mid-flight, above the straight line; onEach(i, 5)
  in order at 0.52 + 0.04 (i − 1); the blue dot behind the icon; pooled; with InkFx off they still fly (no dot); with an undrawn
  target onEach still runs on time; without Templates.Gem the icon is the picture; Close mid-flight runs the remaining onEach.
- Deny (E5): 2 of 3 grey droplets from the left end and the button never moves; `Deny(button, true)` shakes ±7 px of the board,
  3 swings, 0.25 s, back exactly (also when a layout moves it mid-shake).
- InkFx off: no splats / bursts / droplets; a clicked price's Splat shows still and dries; Point shows still; shake still shakes.
- Close (I11): everything dries within 0.40 s; the Step at the end clears what's left and the pools (no holders, droplets, gems,
  InkPoint or InkLand left; Splats at rest on their authored turn; buttons on their spots); Clear keeps the pools; Destroy drops
  them; a destroyed ink does nothing; the source has no `:Connect(`, threads, waits, RunService or TweenService:Create.

## API as built (CONTRACT §4.5)

`ShopInk.new(screen, ShopMotion, opts?)`: `screen` = the template's `Screen` frame or its ScreenGui. `opts` (all optional):
`Tier: () -> "Low" | "Medium" | "High"`, `Seed`, `Pixel: () -> number` (screen px per design px; default `Board.AbsoluteSize.Y /
DesignHeight`), `Gui` (where switches are read; default the ScreenGui). Switches are read live through `ShopMotion.switch(gui, name)`:
`InkFx`, `InkSize`, `InkTimeScale`, `CornerSplats`, `ClickSplatSide`, `SelectSplat`, `RestSelected`.

- `:Open()` I1, the corner splats, every price Splat at rest, I12 when RestSelected (it Clears first).
- `:Press(button, color?)` I3 (left end; "+" centred). `:Grant(button)` I5. `:Dot(gui, color?, drops?, size?)` I8.
- `:Stamp(buyBtn)` / `:Dry(buyBtn, seconds?)` I14 / D27 (default dry `T.Select.Dry`; OWNED: pass `T.Buy.OwnedDry.Time`).
- `:Gems(fromGui, toGui, count?, onEach?(i, n))` E6 + I6. `:Sticker(discount)` I9. `:Point(header)` I10.
- `:Deny(button, shake?)` E5: the grey flick; `shake = true` adds ShopInk's own ±7 px shake (ShopFinal shakes its prices itself).
- `:Close(seconds?)` I11 (default `T.Close.Total`, 0.40 s). `:Step(dt) -> busy` (own clock; call it last in the binder's Step).
- `:IsBusy()`, `:Inspect()` (Clock, InkFx, Size, TimeScale, Side, Tier, Splats, Holders, Drops, Pool, Stamps {key → Landing / Shown /
  Drying}, Points, Shakes, Gems, GemPool, Timers, Closing, Layer, Last {Kind, X, Y, Side, Left, Drops}, Calls, Busy), `:Clear()`,
  `:Destroy()`.

## Decisions made here (told to the lead; the lead confirmed the first two, 11-04)

1. **InkFx = false** turns off every ink call (I1, Press, Grant, Dot, Sticker, the flick, landings, droplets). Kept, because they are
   the design or carry data: the corner-splat switch, a clicked price's Splat shown still (the user's SelectedBuy look, D27), the
   Point header splat shown still, the E6 gem flight (it runs onEach) and the E5 shake. Lead, 11-04: "Keep it as built".
2. **Authored Rotation / Size**: each price Splat's Figma turn (−33.6 / −41.4 in Roblox) is its rest; ShopInk only adds the landing
   turn on top and writes the authored value back at rest. Size is untouched (an "InkLand" UIScale), or scaled and restored exactly
   when the Splat already wears a UIScale. Lead asked, confirmed.
3. **Deny's shake is opt-in** (`Deny(btn, true)`): shop-screen's interface note says the binder owns the ±7 px shake (it writes
   BuyBtn.Position from ShopLayout's Rest), and CONTRACT §4.5 lists Deny as the grey flick; two writers would double the shake.
4. **Droplet counts** as SettingsInk and the preview: n × (0.5 + 0.5 × InkSize), then the tier. So "10 / 6 / 0 by quality" applies
   to the knobbed count: I5's 10 throws 8 / 5 / 0. Plus a live cap (60 High / 36 Medium droplets, 24 pictures) against click spam.
5. **The stamp's 3 droplets are in the splat's own colour** (yellow). The preview's stayingSplat sprays its default green; the user's
   rule is splats in the button's own colour (memory: ui-splat-left-side).
6. **Real-time vs ink time**: landings, bursts, droplets and dots run at InkTimeScale (4); the dries (0.20 / 0.30 Quad In), the
   shake and the gems run at the controls' pace, as the preview does.
7. **Close** runs the remaining gems' onEach at once (so the counter ends right), clears timers and shakes, and the Step at the end
   purges everything including the pools. Open clears the last visit and rests every price Splat (a screen fade could have written
   a stamped one back).
8. The I10 header splat uses the corner splats' art (MapVotingScreen voter splat, `rbxassetid://104354803303416`, found in
   `MapVotingScreen.Screen.Templates.VoterSplat.Splat`) tinted green, as the preview's `.sh-splat`; fallback when there are no corners.

## Integration notes (sent to shop-screen and the lead)

- The binder builds `ShopInk.new(screen, ShopMotion)` once, calls `ink:Step(dt)` last in its Step, and never touches any price's
  `Splat` or the `FlyLayer` (shop-screen's note confirms). Call order per PLAN: `Open()` at M1's start; `Sticker(Price.Discount)` at
  `T.Open.StickerStamp`; click → `Press(buy)` + `Stamp(buy)`; cancel → `Dry(buy)`; granted → `Grant(buy)`, then at `T.Buy.After`
  items `Dry(buy, T.Buy.OwnedDry.Time)`, packs `Gems(card.Face.Item, Right.Gems.Icon, 5, onEach)` + `Dry(buy)`; M7 → `Dot(card.Name)`;
  "+" → `Press(plus)` then `Point(CurrencyPacks.Header)`; SOON → `Deny(buy)`; BACK → `Press(backBtn)`; M9 → `Close()`.
- Template (for shop-import, via the lead): `FlyLayer.ClipsDescendants` must stay false (gems fly to counters pinned outside the
  board on 21:9); every price `Splat` rests at ImageTransparency 1 with its Figma turn as Rotation.
- Touch layouts: if ShopLayout's touch canvas changes what a design px is on screen, pass `opts.Pixel` (droplet and gem sizes, the
  shake's 7 px, the header splat's 4 px pad).

## 2026-11-04 late → 11-05: the template pass (ShopInk PUSHED 11-05 03:58 UTC; the spec NOT yet, see Owed)

shop-import's template `StarterGui.UI.Drafts.WeaponShopScreen_Final` landed (FlyLayer unclipped, ZIndex 100; 7 price Splats at
ImageTransparency 1 on their Figma turns −41.39 / −33.57, no UIScale; headers Shape z1 / Label z2 / Pose; Templates.Gem Rotation 15).
shop-screen's `ShopFinal.StandIn` and the real 108 KB binder are in too.

The spec's template pass ran once (Studio log 23:04 UTC): **35 passed, 1 failed** (19.6 s while the Studio was loaded). The failure
was the SPEC: `ink:Dot(deals.Card1.Name)` passes the card's `.Name` property (the string "Card1"), not its "Name" TextLabel, and
ShopInk errored measuring a string (`ShopInk:301 attempt to perform arithmetic (div) on nil`). Fixed locally:
- spec: `deals.Card1:FindFirstChild("Name")`; the template pass steps 0.25 / 0.25 / Close / 0.2 / 0.25 instead of 60 × 1/60 (each
  step re-lays out the whole real tree, ~15 s in all, on a shared Studio); a new case: non-GuiObject targets are refused.
- ShopInk: every call refuses a target that isn't a GuiObject with one `warn` per call name, never an error (Gems still runs its
  onEach on time, with no gem drawn); flying gems keep their own Rotation (the template's Gem is tilted 15° like the icon; the
  icon fallback copies the icon's Rotation). 16 exact-string edits, mirrored in the local copy.

| Local copy | Bytes | Checksum | In Studio (11-05 03:58 UTC) |
|---|---|---|---|
| `code/ShopInk.lua` | 63,572 | 2790280724 | 63,572 / 2790280724 (pushed) |
| `code/ShopInk.spec.lua` | 45,977 | 2348780902 | 45,049 / 184071071 (old, still named `ShopInk.spec`) |

`push/*.edits.json` are the exact multi_edit lists (old → new, in order). Checked locally: undoing them in reverse on the local
copies gives back Studio's old versions byte for byte (62,180 / 4284204409 and 45,049 / 184071071), and every old_string matches
exactly once.

To push when Studio is back: check the Studio sums are still the old ones, then ShopInk by exact-string multi_edits (or the
StringValue-chunk + UpdateSourceAsync route of CONTRACT §2) and the spec by rename `ShopInk.spec` → `ShopInkSpec`, multi_edit, rename
back; verify both sums; run `Filter = "Shop/ShopInk"` in `task.spawn` writing an attribute on `ServerStorage.DevTools` (expect 36 + 1
template pass = 37, 0 failed, 0 skipped). Then message the lead the counts.

Environment, 23:07–23:30 UTC: the Mac (8 GB) had 8.9 of 10 GB swap in use with many Claude sessions open; Studio was paged out
(process state U, its log ~14 min behind), every session's specs ran 3–10× slower and the MCP link dropped. Told the lead.

## Owed

- **The spec push is blocked (11-05 03:57 UTC): Claude Code's auto-mode permission check refused the execute_luau that renames
  `ShopInk.spec` → `ShopInkSpec` (reason "Interfere With Workloads"; the shared Studio had the Missions build pushing too).** The
  rename is needed because multi_edit can't address a dotted name (`Tests.Shop["ShopInk.spec"]` → "className is required when
  creating a new script"; nothing was created, checked). Needs the user's OK (or an execute_luau permission rule). Then: take
  `../.studio_lock`, rename to `ShopInkSpec`, multi_edit `push/ShopInk.spec.lua.edits.json` (3 edits), rename back, verify
  45,977 / 2348780902, run `Filter = "Shop/ShopInk"` in `task.spawn` (attribute on `ServerStorage.DevTools`; expect 37 passed,
  0 failed, 0 skipped), release the lock, message the lead the counts.
  (Earlier: PAUSED by the user 11-04 ~23:45 UTC, resumed by the lead 11-05 ~03:50 UTC; the 23:39–23:42 lock pushed nothing. This
  time the lock was taken 03:56 and released 03:58 UTC.)
- The StandIn pass only runs when the template is missing (the template wins); the template is there now.
- A look on screen (the lead's playtest): the ink is untested against real art, real board scale and the binder's own fades.
- Nothing here is live; no memory written (the lead does).
