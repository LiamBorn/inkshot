# FinalInventory pages build — lead record

User, 2026-11-11: "Build this plan within Studio under WIP place", then "Open up multiple chats/worktrees to speed up the
process". Plan `reference/final_inventory_v2/PLAN.md`; contract `../CONTRACT.md`. Lead session: "FinalInventory frame
design plan". Sessions: "Inventory pages: Figma import + template" (inv2-import), "Inventory pages: InventoryScreenPages
binder" (inv2-binder), "Inventory pages: data, title remote + actions" (inv2-data). Three, not more: the Mac's swap was
9.0 of 10 GB with two other builds (Shop v2, Update List) running six sessions in the same Studio.

Checksum = `(h * 31 + byte) mod 2^32`, bytes / checksum.

## Pushed by the lead (2026-11-11 ~22:50Z, Edit mode, `.studio_lock` held)

All under `StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController`. Before copies in `before/`
(taken from the 07:00 autosave and checked equal to Studio before the push), after copies = the files in this folder
(Studio re-checked equal after the push). All changes are additive: the 11-05 Final look reads nothing new.

| Script | Before | After | What |
|---|---|---|---|
| InventoryMotion | 17016 / 3793594840 | 28162 / 434867023 | `InventoryMotion.Pages`: T (M1, M2 + SelectPop, M16 Turn, RingTurn, Flick, SpringBack, Arrow, Count, Reflow, Arrive, Equip, Preview, Shine), Turn / Wheel / Swipe / ArrowLight / PagerAlpha / PopupRow, switches (Enabled, Wrap, PagerArrows, NewShine, CountOnAll, SelectPop, Contents = false, InkFx, Textures), C, Rarities, RarityColor, robloxBackOut, relPage, fade |
| InventoryLayout | 23527 / 2144883957 | 32596 / 1325914743 | `pages(mode, viewport)`, `pagesPopupRow(kind, amounts)`, `pageOf`, `pageCount`; Constants gain PageCardW/H, PagerW/H |
| InventoryPad | 27966 / 2683230419 | 33841 / 4003487640 | `Grid(cards, perRow, { OnEdge, Glide })` (edge frames PadEdgeLeft / PadEdgeRight), `Focus(obj, glide?)`, `Popup(buttons, { X, OnX })`, `_edge`, `_ensureEdges`; Inspect gains Paged / X / Ring.Glide |
| InventoryScreen (dispatcher) | 3312 / 1738450961 | 4156 / 1249213015 | `designOf`: Look "Pages" + a Pages frame + the InventoryScreenPages module → "Pages"; Look "Pages" without them → "Final" |

Checks in Studio right after the push: every module compiles and requires; `Pages.robloxBackOut(0.545)` = TweenService
Back Out = 1.0978; `relPage` wraps (page 2 of 3 from page 0 = −1); `fade(415)` = 0.5; `pages()` for PC / Wide / Console /
Tablet (1024 × 768 → canvas 1067 × 800, 10 per page) / Phone (844 × 390 → 1097 × 507, 5 per page); `pagesPopupRow`:
crate x1 / x5 / x7 at Box x 167.5 / 266.5 / 365.5 (= board 823.5, the user's 11-11 Figma), boost Desc 105.5, skin INSPECT
113 / EQUIP 336; the old `geometry("PC", 7)` unchanged.

## Rollback of the lead's pushes

Put the `before/` copies back (whole-file `UpdateSourceAsync`, checksum-gated on the after values above). Not needed for
the live game: with `Look = "Final"` nothing reads the new code.

## Studio restart check (2026-11-12 ~00:10Z)

The place closed at 23:45Z (Team Create disconnect under memory pressure, swap ~11.5 of 12.3 GB) and Studio was restarted
(new studio_id 8d7e5f7d-daa4-4bd0-af28-cbbbd5dfb9f4). Re-checked in Studio: InventoryMotion 28162 / 434867023,
InventoryLayout 32596 / 1325914743, InventoryPad 33841 / 4003487640, InventoryScreen 4156 / 1249213015, the spec
InventoryPagesLead.spec 13850 / 3504070532 — all survived; inv2-data's Flow 34606 / 1342432354 and InventoryModel
64642 / 1487688645 match its report; the live screen still has Look = "Final".

## Template verified by the lead (2026-11-12 ~00:35Z, read-only)

`StarterGui.UI.Drafts.InventoryScreen_Pages` (inv2-import, "template ready" 00:22Z): Enabled = false; under `Pages` 197
descendants / 156 GuiObjects (198 / 157 counting Pages), 0 ImageLabels without an image, 0 anchors off 0.5; the 10
`Body_<Rarity>` / `Sel_<Rarity>` attributes on Templates.Card set; every §3 path the binder needs is present; the Empty state
has no Title (the user's 11-11 removal kept). `Drafts.InventoryScreen_PagesImport` exists (its 11-size checks: inv2-import's
README). Decision: the card's selected picture is renamed `SelectedArt` (name clash with GuiObject.Selected), done by
inv2-import in our next Studio window; the binder looks up either name meanwhile.

## inv2-data reported DONE (2026-11-12 00:36Z; to verify by checksum after the Update List playtest)

Record: `../data/CHANGES.md`. After bytes / checksum: IC.Flow 34606 / 1342432354; IC.InventoryModel 64642 / 1487688645;
IC (InventoryController) 69008 / 3103968657; Remotes 16633 / 784560256; RequestSchemas 10814 / 944792143; Types.Net 29001 /
3406420310; TitleService 10770 / 2216145772; TitleService.TitleCore 15356 / 838423897; InventoryService.Passives 9496 /
344458292 (accepts "Title:<Id>" seen keys); specs Inventory.InventoryModelPages 16733 / 1716503855 (new),
Titles.EquipTitleRemote 12247 / 3407281336 (new), Inventory.InventoryController 60536 / 1120322482, Data.Passives 14546 /
3883859474, UIKit.Contracts 25274 / 2000352646 (client-remote count 18; Shop v2 sets 19 on resume), QA.Integration.RemoteFuzz
26532 / 3977804726. Its filtered runs: Inventory 397/0/0, Titles 94/0/0, UIKit/Contracts 12/0/0, Core/Contracts 10/0/0,
Data/Passives 10/0/0, Data/WearSkin 12/0/0, RemoteFuzz 0/0/1 (playtest only).
API: actions Equip / Inspect / Shop / MarkNew; Feedback Equipped / EquipRefused / InspectRefused / ShopRefused; INSPECT's
return = PlayEntrance + binder:OpenCard(key) on the next show within 900 s (no LobbyController change);
`InventoryController:SetFakeData(table?)` (DevBridge FakeData) + `:GetActions()`; with FakeData on, EQUIP of a fake-only
thing is answered locally and MarkNew doesn't write the save.
Owed to the lead's playtest: EQUIP a real skin and a real title, INSPECT → close the room → pop-up back on that skin,
"+" → Shop packs, shine marks surviving a rejoin, RemoteFuzz in Play (TitleService registers the remote at server start).
Verified by the lead in Studio at ~00:55Z (after the Update List playtest): all 15 reported scripts / specs match their
after checksums exactly (0 mismatches).

## Independent review of InventoryScreenPages (2026-11-12 ~01:05Z, a read-only reviewer agent over binder/InventoryScreenPages.lua 199,618 B)

Findings sent to inv2-binder to fix before the swap: (1) gamepad edge / LB-RB turns leave Roblox's selection on the edge
frame or the old card (the next page's cards are still hidden when the pad focuses them) — A does nothing; (2) the strip
jumps a page under the crate pop-up on the return when a page was added while hidden (`_target` never normalised into
[0, n), rebase by the stale `_pagesShown`); (3) with exactly 2 pages a card crossing pages slides in from the LEFT across
the shown grid (M11 / M12); (4) a second finger freezes the strip off-centre; (5) cosmetic: some writes fight UiScreens'
fades, skin ViewportFrames don't fade; (6) plausible: the swipe band offset by the GUI inset on phones; (7) minor: a refilled
stack still leaves / a re-emptied one never leaves, the wheel not marked handled, per-card connections never pruned.
Checked fine: wheel gate, swipe math, CycleTab, retarget, fade 0 → hidden, crate amounts centred with no CONTENTS, boost
USE chain, `_amount` refuses skins / titles, EQUIP optimistic + rollback, PREVIEW, both PlayEntrance returns, ViewportFrame /
TitleRender lifecycle, helper APIs, frozen tables, SelectedArt lookup, Destroy restores the template.

## Verify, Edit preview and SWAP (2026-11-12 02:42–02:5xZ, our .studio_lock, Shop v2's lock free)

- inv2-binder's review-fix push verified: InventoryScreenPages 207445 / 2734295760, InventoryPagesStandIn 16997 / 2771588269,
  InventoryPages.spec 41987 / 4257706999.
- Edit preview (`preview_pages.lua`, the 80-thing profile, the real `Drafts.InventoryScreen_Pages`): captures in
  `../captures/` — 01 page 1 at rest ("1/6", crates → boosts → newest skins as live guns, count splat on every card, the new
  skins' one-time shine), 02 mid-turn (page 2 sliding in, page 1's last column fading at the left edge, the pink › splat,
  "2/6"), 03 the Masterpiece skin pop-up (live gun, "Legendary · Ink Sniper", INSPECT / EQUIP, the X, the ink in the card's
  colours, the card's Selected look held), 04 page 5's titles + the Shadow Aura pop-up ("Mythic · Title", PREVIEW / EQUIP;
  Tidal Wave "Equipped"). Issue sent to inv2-binder: the High Roller, Gold Rush, Royal Fireworks and Hexfire title cards
  showed no art in Edit (others did).
- `swap.lua` dry run OK, then the swap: the live `StarterGui.UI.InventoryScreen` now has `Pages` (156 GuiObjects) and
  `Look = "Pages"`; the dispatcher's `designOf` returns "Pages". **Rollback: `rollback.lua` (Look = "Final").**

## Filtered suites after the swap (2026-11-12 ~02:55Z) + one spec fixture fix

First run: Inventory 428 / 1 failed, UIKit 145 / 0 (1 skipped), Titles 94 / 0, Crates 165 / 0, Core/Contracts 10 / 0,
Data/WearSkin 12 / 0, Data/Passives 10 / 0, Lobby 1050 / 0 (1 skipped). The one failure: `Inventory/InventoryFinal > cards
(D2-D5) > a card in the Legendary colour has the band…` — caused by the swap, not the game: the Final spec's `source()` used
the LIVE Final frame only while Look == "Final"; with Look = "Pages" it fell back to `Drafts.InventoryScreen_Final`, whose card
template never got the 11-08 `LegendaryShine` (only the live Final has it). Fix (the Final frame stays live as the rollback
look, so the spec keeps testing it): `ServerStorage.Tests.Inventory["InventoryFinal.spec"]` 44983 / 4217961367 → 45178 /
4086783113 (one exact-string hunk in `source()`: `look == "Final" or look == "Pages"`); before copy `before/InventoryFinal.spec.lua`.
Re-run: **Inventory 429 / 0**.

## Title-font fix verified + LIVE PLAYTEST (2026-11-12 03:05–03:20Z, place-wide playtest lock)

inv2-binder's `_warmTitles` fix (the 4 blank Showcase titles = fonts loading on first use) verified before Play:
InventoryScreenPages 208978 / 2944393284, InventoryPages.spec 42428 / 365264485 (its runs: InventoryPages 33 / 0,
InventoryFinal 27 / 0).

Live playtest (Studio drawing at ~4 fps behind other windows; Wide mode 1464 × 640; captures `../captures/05`–`09`):
- PASS: the Inventory binds Design = "Pages"; the 80-thing FakeData profile → 1/6 pages; hover → SelectedArt pops (T 0,
  SelPose 1); › click → 2/6; E, E → 4/6; › › from 5 → 6 → 1 (wrap); the wheel over the BACKGROUND → next page.
- PASS (real profile, FakeData off: 3 crates, 3 boosts, 36 skins, 3 titles = 3 pages): Koi Crate pop-up x6 → x1 x5 x6
  centred, no CONTENTS; Open x1 → today's crate frame (Tide, duplicate +2,500) → Done → back on the Koi pop-up, x6 → x5,
  amounts x1 x5, coins 153,887 → 156,387 (M10); EQUIP Pixel Camo (AK) → "Equipped", Tide Pool back to "Ink AK skin",
  button EQUIPPED (RequestWearSkin); EQUIP title FreshInk → server TitleId = FreshInk (RequestEquipTitle end to end);
  INSPECT Tide Pool → GunPreviewScreen → Backspace → back on the Tide Pool pop-up; coin "+" → WeaponShopScreen (ShopFinal) at
  its packs. Console: no Inventory warnings; `[CrateService] opened 1 KoiCrate … +2500`, `[TitleService] title FreshInk`,
  then `title Developer`; Studio saves go to "InkwaveProfiles_Studio" (live profiles never touched).
- Test profile spent / restored: 1 Koi Crate (6 → 5), +2,500 coins (duplicate Tide); the AK's skin and the title were put
  back (Tide Pool, Developer).
- FAIL → fix sent to inv2-binder: the mouse WHEEL over a CARD doesn't turn pages (ContextActionService never gets the wheel
  over an Active GuiButton; the InputChanged fallback only ran when CAS binding failed). Fix: always turn from InputChanged
  (the 0.18 s gate stops doubles), keep CAS only to sink the camera zoom.
- Measured (review finding 6): with IgnoreGuiInset, InputObject.Position and AbsolutePosition share one space (606,101 vs the
  card's 607,101; GetMouseLocation 606,159 = +58) → `_inBand` is correct, no change.
- Edit previews after Play (`../captures/10`, `11`): phone (SetDevice Touch, 844 × 390) one row of 5, names bigger, no
  subtitles, pager ×0.78, "1/5"; tablet (1024 × 768) 5 × 2, "1/3".
- Not checkable through MCP: a real gamepad (the keyboard tool sends pad keys as keyboard) — owed to a live check.

## Wheel-over-card fix (2026-11-12 03:47–03:50Z, inv2-binder) — verified by the lead

IC.InventoryScreenPages 208978 / 2944393284 → **209491 / 500406419** (compiles); InventoryPages.spec → **43265 / 2153243924**
(+1 test: a notch through InputChanged turns while the CAS action is bound, the same notch through both paths turns once,
nothing turns under a pop-up or after Reset). Its runs: "Inventory/InventoryPages >" 34 / 0, Inventory/InventoryFinal 27 / 0.
Both wheel paths now call `_wheelInput(z)`; the 0.18 s gate keeps one notch = one turn; CAS stays bound only to sink the
camera zoom. Live re-check of the wheel over a card: owed to the user's own check (with the gamepad check).
