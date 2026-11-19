# FinalInventory pages build: binder record (inv2-binder)

Session "Inventory pages: InventoryScreenPages binder" (inv2-binder), 2026-11-11. Contract `../CONTRACT.md` §4.1 (API),
§3 (template names), §7 (done list). Plan `../../PLAN.md` (every ★ pick + the user's 11-11 rounds); motion reference
`../../preview/finalinventory.js`. The user: "Build this plan within Studio under WIP place".

Checksum = `(h * 31 + byte) mod 2^32` over the source bytes; written as bytes / checksum.

## What this session owns

All new scripts; nothing that existed before was edited by this session.

| Studio path | Local file | Status |
|---|---|---|
| `IC.InventoryPagesStandIn` (ModuleScript) | `InventoryPagesStandIn.lua` | in Studio 01:1xZ (11-12): 16997 / 2771588269 = local; compiles, builds 159 GuiObjects, all AnchorPoint 0.5 |
| `IC.InventoryScreenPages` (ModuleScript) | `InventoryScreenPages.lua` | in Studio 02:39Z (11-12, review fixes): 207445 / 2734295760 = local; compiles |
| `ServerStorage.Tests.Inventory.InventoryPages.spec` | `InventoryPages.spec.lua` | in Studio 02:39Z (11-12): 41987 / 4257706999 = local; 32 / 0 on the draft and on the stand-in |

`IC` = `StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController`. Read-only references: `src_ref/` (the
07:00 autosave copies, checked equal to Studio at 23:2xZ: InventoryScreenFinal 132254 / 1646174670, InventoryMotion 17016 /
3793594840, InventoryLayout 23527 / 2144883957, InventoryPad 27966 / 2683230419, InventoryModel 53694 / 2867579509, Flow
19439 / 2520541423, InventoryScreen 3312 / 1738450961, InventoryController 54397 / 285749488).

## InventoryScreenPages (the binder)

Started from a copy of `IC.InventoryScreenFinal` (kept: the clock-driven `Val`s, `capture` / `fade` transparency fading
with no CanvasGroups, the return from the crate frame (PlayEntrance + PunchCount -> M10 with the pop-up on that crate),
Busy / hold / USE chain (burst of 3 then 1.05 s apart), the transparency rule during UiScreens fades, Reset after the
fade-out, the catcher (tap outside), the plain LocalInk / LocalFx stand-ins, `InventoryRuntime` on runtime instances).
What changed (PLAN §3-§6):
- **Data:** `InventoryModel.pagesCards(state)` (inv2-data) with a local fallback of the same shape until it is pushed;
  cards are keyed `Crate:` / `Use:` / `Skin:` / `Title:`; the controller's plain ids ("KoiCrate") resolve to their keys
  in OpenCard / PunchCount / Feedback.
- **Rarity cards:** Body / Selected pictures from `Templates.Card` attributes `Body_<R>` / `Sel_<R>`; the count splat on
  every card (`Pages.CountOnAll`); the Selected picture pops up on hover / focus (SelPose 0.85 -> 1, `Pages.T.SelectPop`,
  TweenService Back Out = Roblox's 1.70158; leave = 0.10 fade + 0.95 shrink; `SelectPop = false` = the cross-fade); the
  card whose pop-up is open keeps it.
- **The strip:** cards sit in the Band at `rel(page) x Pitch + slot x` (canvas px; Band and Wells are re-placed to cover
  the canvas, no hard clip), `rel` wraps with 2+ pages, every card's / well's alpha = its authored transparency x the
  smoothstep fade of its centre x in `geo.Fade`; fade 0 = Visible false. Turns ease `_pos` (0.30 s Cubic Out) and retarget
  mid-slide; D14 page 1 on every open; a page-size change (device switch) keeps the first card shown.
- **Input:** CycleTab / TurnPage / GoPage, the wheel (`InputChanged` MouseWheel, live client only; one page per notch, 0.18 s
  gate, never under a pop-up), the swipe (1 : 1 after a 10 px slop, turns past 18 % of the pitch or a 600 px/s flick, else
  springs back 0.22 s; the tap a swipe ends with never opens a card), the ‹ › arrows (M3 + the I11 pink splat: Stamp,
  hold 0.35, Dry), a key / bumper / wheel / pad turn lights its arrow (0.08 up, 0.22 hold, 0.16 down).
- **Pager:** "page/pages" in LabelA, rolls into LabelB (0.18 Cubic Out; up for next, down for previous); the pill bumps +10 %
  when the page COUNT changes or a turn is refused; arrows hidden with one page, pop in (0.28 Back Out, 40 ms apart) when
  page 2 opens, shrink out (0.6 + fade, 0.16 Cubic In) at one page; every part keeps its authored 35 % at rest, an arrow
  lights to full + 6 % on hover.
- **Live art (D23):** skins = `LobbyController.WeaponModels.icon(ItemWide, ItemId, SkinId, -6)`, titles =
  `Client.UI.Titles.TitleRender` (Surface "Preview", em 31 card px under a UIScale of K x screen px), created only on the
  shown page (+ the pages in view while sliding), destroyed when they leave; a viewport fades with its card, a title draws
  while its card is at least half visible.
- **Pop-ups per kind:** Crate = amounts centred (`InventoryLayout.pagesPopupRow`), no CONTENTS (`Pages.Contents = false`;
  true brings back the 11-04 toggle and its list); Use = Desc then the amounts (Final's USE chain); Skin = rarity line +
  ArtView viewport + INSPECT / EQUIP (EQUIPPED dark, no press); Title = PREVIEW (client only: Overhead x1.3 for 3 s, again
  restarts, the button stays selected) + EQUIP. I1 ink in the card's rarity colours. Never a USE for a skin / title.
- **EQUIP (M19):** optimistic (the label rolls to EQUIPPED, darkens to #2E2E2E after 0.12 s, both cards' subtitles flip),
  then `actions.Equip(kind, id)`; a state tick before the answer keeps the optimistic look; `Feedback("Equipped")` lets
  the state take over once it agrees; `Feedback("EquipRefused", key, text)` rolls it back + deny + notice; no answer in
  8 s = the state decides. `Feedback("InspectRefused")` = deny + notice; `Feedback("ShopRefused", where)` = "Soon!".
- **Re-flow (M11 / M12 across pages):** a stack that runs out leaves and the rest move back a slot (`Pages.T.Reflow.Slide`,
  30 ms apart), a card crossing pages is re-expressed one pitch over so it slides in from the strip's edge; an empty last
  page closes (if you were on it the strip slides to the new last page); new cards pop in at their place, later ones
  slide (`Pages.T.Arrive`); the pager follows (M20) after 0.25 / 0.30 s, after a return at +0.40.
- **New things (M21):** a NEW card shines once (CardShine band in the template's Shine frame, 80 ms apart) the first time
  it is on the shown page with no pop-up and the strip at rest, then `actions.MarkNew({ SeenKey... })` once per key;
  opening a NEW skin's / title's pop-up marks it too. Legendary cards loop the band every 2 s (M22), each with its own
  phase.
- **"+" / SHOP:** `actions.Shop("Coins")` from the coin "+", `actions.Shop("Gems")` from the gem "+" and the empty state's
  SHOP (CONTRACT §9 22:5xZ); a missing action = "Soon!".
- **Gamepad:** `pad:Grid(shown page, Cols, { OnEdge, Glide = Pages.T.RingTurn.Time })` with 2+ pages (▶ / ◀ past a row's end
  turns and lands on the same row's first / last card of the new page); `pad:Popup(row, { Focus = x1 | EQUIP (INSPECT
  when worn), X = INSPECT / PREVIEW, OnX })`.
- **Showroom return (inv2-data):** `PlayEntrance()` then `OpenCard("Skin:<id>")` in one frame = the entrance comes back on
  that card's page with its pop-up at rest (as M10).
- **Layout:** `InventoryLayout.pages(mode, viewport)` (the lead) normalised (`normGeo`), with a local copy of the preview's
  BOARD / touchGeom as the fallback; on touch, names on up to two lines at `Text.Name` x 1.155 (UITextSizeConstraint) and
  no subtitles.

## Push log

- 23:32Z took `.studio_lock`; pushed `InventoryPagesStandIn` (16545 / 2567596635, checked: compiles, builds); created
  `ServerStorage.InvPagesStage` with part 3a (built in Studio from InventoryScreenFinal's lines 669-848 + one rename, 5182 /
  3026599184). 23:46:50Z the WIP Studio window was closed (normal exit) mid-push; lock released 23:47Z. Studio reopened
  (new studio_id 8d7e5f7d-…); the stand-in and the stage part survived. inv2-data took the lock at 23:48Z.
- 00:2xZ inv2-import's template is in (`Drafts.InventoryScreen_Pages`); a read-only check found every name `refs()` needs.
  Applied the contract's §9 00:3xZ round locally: the card's selected picture is looked up as `FindFirstChild("SelectedArt")
  or FindFirstChild("Selected")` (a child "Selected" collides with GuiObject.Selected; never dot-indexed); the StandIn names
  it SelectedArt and takes the measured boxes (Count 80 x 80 + Clip (0, 24), count splat 62.76 x 61.53, pager splats
  94.15 x 92.29 at (37.5, 34) with Prev +14 / Next -14, glyphs 64 x 40, text boxes 17.1 / 12.6 tall, ArtView SkinBox /
  TitleBox, Rarity (137.5, 245.9), Open1-3 at 167.5 / 266.5 / 365.5); the binder uses ArtView's SkinBox / TitleBox when
  present; the spec's template check accepts either name. Also from inv2-data: Feedback "InspectRefused", and
  PlayEntrance + OpenCard(key) in one frame = the return onto that card's page.
  Local now: InventoryScreenPages 199049 / 149951528 (stage parts in `stage/`), InventoryPagesStandIn 16997 / 2771588269,
  InventoryPages.spec 36688 / 1934994106. Waiting for the lead's push slot.
- 00:4xZ self-review fixes (local, before the push): (1) a card re-flowing across pages now starts from where it SHOWS
  (`rec.LastX`, written every frame) re-expressed against its new page with the page count as it is after the change;
  before, a page count that dropped (3 -> 2 while on page 1) wrapped page 2 to the left and a card coming from the old
  last page flashed across the page shown for its 0.22 s slide. (2) A page that closes keeps its wells only while the
  strip slides off it (you were on it); otherwise they go at once (they wrapped onto the page shown, doubling its wells for
  ~0.35 s). Binder now 199618 / 206292072 (stage p4 45924 / 599695568, p6 48414 / 2274757106; others unchanged).
- 00:54:44Z (11-12) took `.studio_lock` after inv2-import released it (the lead's "GO"); released 01:27:41Z.
  - `IC.InventoryScreenPages` created from `ServerStorage.InvPagesStage` (7 parts, each checksum-checked in Studio: p1 26423 /
    2889335564, p2 15647 / 837325457, p3a 5182 / 3026599184, p3b 26473 / 2328849145, p4 45924 / 599695568, p5 31555 /
    285473418, p6 48414 / 2274757106; p6 = parts/p6_api.lua + the 6 fix hunks) -> 199618 / 206292072, `loadstring`
    compiles; written with `ScriptEditorService:UpdateSourceAsync`, re-checked; stage parts removed.
  - `IC.InventoryPagesStandIn` replaced through a staged copy: 16545 / 2567596635 -> 16997 / 2771588269; builds 159
    GuiObjects (all AnchorPoint 0.5) with every name the binder needs.
  - `ServerStorage.Tests.Inventory["InventoryPages.spec"]` created through a staged copy (renamed + moved): 36688 /
    1934994106.
  - Filtered runs (TestRunner.RunDetailed; the filter is a substring of "<spec> > <describe> > <it>", so
    "Inventory/InventoryPages" alone also runs InventoryPagesLead; mine is "Inventory/InventoryPages >"):
    `Inventory/InventoryPages >` 28 / 0 on `Drafts.InventoryScreen_Pages` (first run 94 s cold, warm 7.4 s) and 28 / 0 on
    the stand-in (DevTools `InventoryPagesSource = "StandIn"`, cleared after); `Inventory/InventoryFinal` 27 / 0;
    `Inventory/InventoryPagesLead` 17 / 0. The run attributes on DevTools were removed; nothing left in ServerStorage.
  - Cost (Edit mode, warm, the 33-thing profile, draft = stand-in): Step 0.4-0.6 ms at rest and during the entrance; a
    page turn that builds the next page's live art averages 1.9 ms / Step over its 30 frames with single frames of
    4-9 ms while its viewports are made, later turns 0.4-0.8 ms.
  - Nothing swapped live: `StarterGui.UI.InventoryScreen` still has Look = "Final". No playtest was started.
- 02:1xZ (11-12) the lead's independent review of the 199,618 B binder (findings 1-7). Fixed locally: binder 207,445 /
  2734295760, spec 41,987 / 4257706999 (50 + 5 hunks against the pushed copies, kept in `stage/*.v1.lua`; a WIP restart
  at ~01:3xZ kept the pushed scripts, checked by checksum):
  1. A pad turn: the card the pad is handed (Grid's pick on LB / RB / Q / E, `_padEdge`'s want on ▶ / ◀) is held Visible
     (fully transparent; Fade 0, so a press on it is refused) for the turn and selected at once (`_padKeep` / `_padHold`),
     so Roblox's selection never stays on PadEdgeLeft / Right and never goes nil when the old card hides.
  2. `_target` is kept in [0, n) after every write (`_normTarget`, `_targetN`); `_rebaseStrip` no longer divides by the
     stale `_pagesShown`; `_startReturn` settles the strip under the current page count first (a wrap, then a page added
     while away, put the return on another page under its open pop-up).
  3. `_relOf` tie-break: with 2 pages the other page sits right of page 1 and left of page 2, so a card moving between
     them (M11 / M12) slides in from the band's edge instead of across the rows.
  4. `_touchBegan`: a second finger never takes the strip over (the strip stayed off-centre).
  5. SelectedArt, the shine band and skin viewports are written through a per-object cache (`_ownT`, like `fade()`); the
     looping shine is off while UiScreens fades the screen; skin viewports x `Transitions.GetVisibility(gui)` while a fade
     runs (it returns 0 when there is no fade state, so only then).
  6. Not changed: needs a drawn client (the lead checks the band's inset in the phone-emulator playtest).
  7. (a) `RunSeq`: a refilled stack cancels its pending leave, a second run-out leaves again, `_applyReset` re-arms it;
     (b) the wheel goes through ContextActionService (High priority, sunk while the screen shows, one action name per
     binder, bound in PlayEntrance, unbound in Reset / Destroy; the InputChanged path only if binding failed); (c) card
     connections live on the card and are dropped in `_killCard`.
  - Spec: +4 tests in "review fixes (2026-11-12)" (pad hold, wrap + return with a page added, two fingers, refill) and
    direction / connection asserts in 2 existing tests; each fails on the old code. `_touchPx` lets the specs drive the
    touch handlers with plain input tables (Edit has no drawn board). Not checkable in Edit: 5, 7b, the live selection.
  - Pushed 02:38:23Z-02:41:39Z (our `.studio_lock`, taken only with Shop v2's lock and the playtest lock free; WIP
    studio_id 0303b932-…): staged clones of the live binder / spec (checked 199618 / 206292072 and 36688 / 1934994106),
    the 50 + 5 hunks applied with multi_edit, checked 207445 / 2734295760 and 41987 / 4257706999, `loadstring` compiles,
    written with `UpdateSourceAsync`, re-checked, stage removed. Runs: `Inventory/InventoryPages >` 32 / 0 on the draft
    and 32 / 0 on the stand-in; `Inventory/InventoryFinal` 27 / 0; `Inventory/InventoryPagesLead` 17 / 0. Run
    attributes removed, no leftovers, live `InventoryScreen` still Look = "Final". The new tests are written to fail on
    the old code (by reasoning; they were not run against the old binder). Next-diff baseline: `stage/*.v2.lua`.
- 02:5xZ (11-12) the lead's Edit preview (80 things): on page 5, High Roller, Gold Rush, Royal Fireworks and Hexfire had
  no title art. Cause (code + read-only probes): TitleText lays a title out with `TextService:GetTextBoundsAsync` in a
  `task.spawn` unless the layout is cached, and that call yields the first time a font face is used in the session;
  `TitleRender.Step` keeps the Root hidden until `Name.Ready`. Those four use Oswald, TitilliumWeb, Merriweather and
  PermanentMarker (not loaded yet; the probes showed the first call yielding), and the eight that drew use faces already
  loaded. In an Edit preview the binder is stepped inside one script, so the measure only finishes after the script
  yields and the Root only shows on a later Step; live, they would show a blank moment on first view. Not Bounds / Fit
  (Set-2 looks with loaded fonts drew) and not Born timing. Fix (local, push after the lead releases the lock):
  `_warmTitles` on SetState measures each title once in the background with `TitleRender.Measure` (the same layout key
  as `TitleRender.new`) at sizes 31 and 40, one title a frame; binder 208978 / 2944393284 (3 hunks on v2), spec 42428 /
  365264485 (+1 wiring test). Hunks: scratchpad `push3/`.
  - Pushed 02:51:51Z-02:53:08Z (our lock, on the lead's GO; Shop v2 and playtest locks free): staged clones checked at
    207445 / 2734295760 and 41987 / 4257706999, 3 + 1 hunks, checked 208978 / 2944393284 and 42428 / 365264485, both
    compile, `UpdateSourceAsync`, re-checked, stage removed. Runs (the lead asked for these two only):
    `Inventory/InventoryPages >` 33 / 0 (on the LIVE Pages frame: UI.InventoryScreen is Look = "Pages" since the lead's
    swap at ~02:52Z); `Inventory/InventoryFinal` 27 / 0 (the lead's spec, 45178 / 4086783113). No leftovers. Next-diff
    baseline: `stage/*.v3.lua`.
- 03:0xZ (11-12) the lead's live playtest of 208,978 passed (SPAWN wipe on Look = Pages, SelectedArt pop, › / Q / E,
  wrap 5 -> 6 -> 1, a real Koi crate there and back onto its pop-up with the counts re-laid and the refund, EQUIP of a
  real skin and title, INSPECT -> GunPreviewScreen -> back onto the pop-up, coin "+" -> ShopFinal packs, no warnings;
  phone / tablet Edit previews right). Review finding 6 MEASURED by the lead, no change: with IgnoreGuiInset,
  InputObject.Position (606, 101) and the card's AbsolutePosition centre (607, 101) share one space (GetMouseLocation
  606, 159 = +58; Board.AbsolutePosition.Y = -58), so `_inBand` is right as it is.
  ONE BUG: the mouse wheel did nothing over a CARD (fine over the background): an Active button keeps the notch from the
  ContextActionService action, and the InputChanged path ran only when the action was not bound. Fix (local):
  `_wheelInput(z)` (destroyed / entered / shown checks, then `_wheel`) is called by BOTH the action and InputChanged,
  always; the 0.18 s gate keeps one notch one turn when both fire; the action stays bound only to sink the camera's zoom.
  Binder 209491 / 500406419 (3 hunks on v3), spec 43265 / 2153243924 (+1 test: the action bound, a notch through
  InputChanged turns, the same notch through the other path does not, none under a pop-up or after Reset). Hunks:
  scratchpad `push4/`.
  - Pushed 03:47:19Z-03:49:58Z (our lock, taken only with the playtest lock and Shop v2's lock free): staged clones
    checked at 208978 / 2944393284 and 42428 / 365264485, 3 + 1 hunks, checked 209491 / 500406419 and 43265 /
    2153243924, both compile, `UpdateSourceAsync`, re-checked, stage removed. Runs: `Inventory/InventoryPages >` 34 / 0
    (live Pages frame), `Inventory/InventoryFinal` 27 / 0. No leftovers. Next-diff baseline: `stage/*.v4.lua`. Owed
    to a live check: the wheel over a card in a real playtest, a real gamepad.
