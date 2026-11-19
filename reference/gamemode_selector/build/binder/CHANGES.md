# gs-binder — GamemodesController.GamemodesSelector (2026-11-13)

**Summary (kept current):** the binder is LIVE in WIP Studio (studio 46e3ce5c) since 22:29Z. It is three new ModuleScripts,
compiled in Studio (`loadstring`) and read back with matching checksums (table below; also `../CHECKSUMS.tsv`). The lead's
review fixes (#1-#8 + perf) went live at 23:02:57Z: 28 exact hunks (`push/patch_review.lua`), giving 78,496 / 1667361710.
Edit previews on gs-import's template (`Drafts.GamemodesScreen_Selector`, cloned into a non-Archivable
`StarterGui.GS_Preview`, removed after) ran 23:03-23:07Z. They match the stills, with one Edit-only bug found: the
party row's pitch. Its fix went LIVE at 23:12:35Z (`push/patch_party.lua`, 79,045 / 1049392008) and was re-checked in
Edit. gs-specs' four specs pass on 79,045: 188 passed, 0 failed, 0 skipped (23:13Z), including the backdrop-mode test
(Purple on a white base, Figma #251A4B at transparency 1, Dim black at 0.2). Nothing routes to the binder until the swap (the live gui's Version is still "InkShotGamemodes"). The close
question is answered with no UiScreens change; the lead put my three hunks live at 22:04Z (`HUNKS_FOR_LEAD.md`).

## What

| Script (new, mine) | Local copy (exact) | Bytes / checksum (local = live) |
|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesSelector` | `code/GamemodesSelector.lua` | 79,045 / 1049392008 (23:12:35Z, the party fix; before: 78,496 / 1667361710 at 23:02:57Z, 74,761 / 2010699967 at 22:29Z) |
| `...GamemodesSelector.SelectorKit` | `code/GamemodesSelector.SelectorKit.lua` | 9,260 / 3472769441 (22:29Z, unchanged) |
| `...GamemodesSelector.SelectorFly` | `code/GamemodesSelector.SelectorFly.lua` | 6,617 / 1729187022 (22:29Z, unchanged) |

(The first push sent the main module in two staged pieces, `push/main_1.lua` + `push/main_2.lua` (74,761 / 2010699967).
Later changes are exact-hunk patches that check the live checksum before and the result after, then compile:
`push/patch_review.lua`, `push/patch_party.lua`.)

- **Contract (CONTRACT §6):** `bind(gui, actions)`; `Design = "GamemodeSelector"`, `StayOpen = true`. Every method the
  live controller calls, read from its 46,469 / 2344598069 source and the lead's 47,807 / 3192859517 after-copy:
  `SetHeadshot`, `SetRotation`, `SetVersion`, `SetProfile` (quiet), `SetSearching` (fallback feed), `SetMatchmaking(state,
  serverNow, { Off, Refused })` (the search), `SetPreferred(card)`, `Reset`, `Prepare`, `PlayEntrance`, `Step(dt,
  serverNow)`, `GetDefault` (G7), `Press(name)`, `Key(name)` (Play / Cancel; Q / E / Up / Down pass), `HandleBack()`
  (new, for the lead's hunks), `Inspect`, `Destroy`. Extra: `SetDevice`, `Hover`, `Focus`, `SetParty(members,
  myUserId?)` (Edit previews), `Refit`. `Press(name, kind?)`: `Press("Backdrop", "Touch")` = false, no close (D3,
  gs-specs' ask). Gui attribute `PreviewSize` (Vector2, Edit previews only).
- **Motion:** one `GamemodesMotion.clock()` stepped from `Step`; every number comes from `Motion.T` (PLAN §5 / §5a / §5b):
  - M1a-M1l + E1 / E2 / E4 on `PlayEntrance` (from the wipe's reveal).
  - M2 / M5 / M9: the white-outline Selected pop (RobloxBack 0.22 s, fade 0.08 s, body out 0.08 s +0.04, card ×1.04;
    leave 0.10 s to 0.95).
  - M3: the press, with E6's left-end splat in the card's `InkColor` (InkSplat art 1 / 2 / 3).
  - M4: the pick, 0.12 s after the press.
  - M6a / M6b / M6c: the chips, growing from the right corner. E9: the ring, which steps aside under the Selected look.
  - M7: the close (cards drop right to left).
  - E7: the fly-in. A CanvasGroup copy in its own ScreenGui at the bar's DisplayOrder + 1; target = MatchingBar.layout
    + the bar card's box.
  - M8: the X press.
  - M10 / D12: the party row (PartyController.PartyRow, kept centred with Layout.rowX).
  - M11: the leader-only bubble (SoonBubble, no shake).
  - HoverStyle "Lift" = the first round's hover (rollback).
- **Devices:** `GamemodesLayout.detect` / `fit` run on bind, Prepare, the gui's AbsoluteSize, LastInputType changes,
  the ForceDevice / UiScale attributes and SettingsController's UiScale.
  - Phones hide the subtitles. The X shows on touch (switch CloseX).
  - Touch: press on touch-down, no hover.
  - Pad: native NextSelection graph (< > cards, v squares, ^ back to the card you left); focus = the Selected look;
    blank SelectionImageObject; first focus 0.45 s after the reveal, on GetDefault().
- **UiFx:** `UiFx.Button(btn, { HoverScale = 1, PressScale = 1, SelectionRing = false, Drips = false })` on the cards,
  the X, the "+" and PartyRow's PartyHit buttons (sounds stay). Our UIScale "Scale" goes before UiFx's UiFxScale
  (Roblox applies only the first).
- **UiScreens transitions:** the binder writes every animated value each frame while `Transitions.IsRunning(gui)` and
  once after (the D22 return's Pop In, the Pop out under a close), so what is drawn is the binder's.

## Review fixes (the lead's findings #1-#8 + perf), LIVE 23:02:57Z

28 hunks, `push/patch_review.lua`: live 74,761 / 2010699967 -> 78,496 / 1667361710.

- (#2) An `Activated` from a mouse or touch press is skipped (`pointerInput()`: running and the last input is a pointer).
  That press already ran on InputBegan, so pads, keys and `UiFx.Activate` are the only presses through Activated.
- Presses are debounced per card / square (`DEDUPE` 0.6 s; `Press()` itself is never debounced).
- (#7) Squares are known by their object, not their name, because PartyRow's `PartyMember<n>` names repeat after a leave
  and a join. `Inspect` / `Press` still take names (`squareNamed` prefers the visible list).
- (#3) A square that shows while the screen is up (the "+" back at 3 / 4) pops in rather than staying at the first pose.
- The close tail after Hidden steps the motion but skips the render and clock work once hidden. `actions.Back` is not
  called when a Reset is pending.
- Smaller fixes:
  - `applyRest` puts the backdrop blur back to 0.
  - The square splat sits under the squares (ZIndex zMin - 1).
  - Early returns once destroyed.
- Perf: `SWITCH_DEFAULTS` / `POINTERS` are module constants; `SetMatchmaking` no longer marks the screen dirty; the
  search clock caches its last second and chip.
- Backdrop "Purple": BackgroundColor3 is white, because the UIGradient's colours multiply it. The old base drew it about
  6× too dark. gs-import checked it within ~1/255.

## Edit previews, 23:03-23:07Z (`preview/preview.lua`; captures in `preview/captures/`)

The binder ran on a clone of `Drafts.GamemodesScreen_Selector` in `StarterGui.GS_Preview` (non-Archivable), bound with
FreshRequire and stepped by hand. Since the swap (23:14Z) that Draft is gone, because the lead moved it into
`UI.GamemodesScreen`. `preview.lua` and `push/verify_party.lua` now clone the Draft if it is there and otherwise
`UI.GamemodesScreen`, and they stop if that gui's Version is not "GamemodeSelector". The preview was destroyed after, `_G.GSB` was cleared, and nothing was left behind
(checked). The lock was released at 23:07:32Z.

| Moment | Capture | Against | Result |
|---|---|---|---|
| Rest after the open | `1_rest.jpg` | `rest.jpg` | match (the shine is mid-pass at 0.9 s, as planned) |
| Hover TDM | `2_hover_tdm.jpg` | `hover_tdm.jpg` | match (Selected 1.00, ×1.04) |
| SEARCHING 0:12 (TDM) | `3_searching.jpg` | `searching.jpg` | match ("SEARCHING 0:12", lime ring) |
| MATCH FOUND! | `4_found.jpg` | (no still) | "MATCH FOUND!" + ring; the label is tight against the chip's right edge (open point 2) |
| Party of 3 (you lead) | `5_party3_BUG_pitch.jpg`, then `5b_party3_fixed.jpg` | `party4.jpg` | **bug** at first: the heads were 3× too far apart (Edit only). After the fix it matches: adjacent squares, centred, crown on Me |
| Phone 1170×540 | `6_phone.jpg` | `phone.jpg` | match (no subtitles, X top-right); the cards fill ~89% of the width vs ~84% in the mock (open point 3) |
| Tablet 960×720 | `7_tablet.jpg` | `tablet.jpg` | match (subtitles on, cards 90% of the width in both); the X is cut off only because a 720-tall box is taller than Studio's ~639-pt viewport |
| TV (Console) | `8_tv.jpg`, `9_tv_focus_tdm.jpg` | `tv.jpg` | match once focused: Edit has no pad, so no first focus; `Focus("TeamDeathmatchCard")` gives the tilted white outline at ×1.04 |

### Party row fix (Edit only), LIVE 23:12:35Z: `push/patch_party.lua`, 78,496 / 1667361710 -> 79,045 / 1049392008

`rowHere` (the Edit-only row, used when there is no LocalPlayer, as in the previews and gs-specs' Edit tests) read the
pitch from InviteBtn's *current* X each call. Every SetParty moves the "+", so a second party of 3 tripled the pitch:
Invite ended at Me + 9 × 0.519. The binder now keeps the pitch and Me's rest from the bind, as PartyRow does
(`b.Pitch` / `b.MeRest`). The clones also lose UIScale / PartyHit / PartyCrown, as PartyRow's do, so Me's grow cannot
stick to a clone. The live path (PartyController.PartyRow) never had this bug.

Pushed in the lock window 23:12:05-23:12:59Z. Before pushing, I checked locally that the old text rebuilds exactly to the
live 78,496 / 1667361710. In Studio the patch checked the live checksum, applied three exact hunks, checked the result
checksum and compiled before setting Source; the read-back matches.

Re-checked in Edit with `push/verify_party.lua` on a fresh clone of the template. On every call, each X sits on the
bind pitch 0.5192 (108 / 208) from Me at 0.2404:
- a party of 3, three times in a row: 0.2404 / 0.7596 / 1.2788, "+" at 1.7981;
- a party of 4: the 4th head at 1.7981, "+" hidden;
- solo: "+" at 0.7596.

The member clones carry no UIScale. The capture `5b_party3_fixed.jpg` matches party4.jpg. The preview was then
destroyed, with nothing left behind.

## The close (CONTRACT §6 open question): answered, hunks LIVE 22:04Z (lead)

See `HUNKS_FOR_LEAD.md`.

- **B / Backspace:** LobbyController asks `GamemodesCall("HandleBack")`.
- **G5:** FoundHold asks `GamemodesController:HandleBack()`.
- Both reach `binder:HandleBack()`, which plays M7 / E7 and calls `actions.Back()` at `Close.LobbyBackAt` 0.18 s
  (`FlyLobbyBackAt` 0.12 s). The binder steps the tail after Hidden.
- The X and the backdrop click do the same in the binder. A backdrop click is a mouse click outside the content block;
  taps do nothing.
- **E7:** gui attribute `Leaving = true` at `Close.BarLandAt` 0.04 s. MatchmakingController's env skips such a gui, so
  the bar lands at once, undocked.
- Other hides (Party over Gamemodes, a trip) get UiScreens' Pop. A hide right at Found + 1.2 s that the controller did
  not ask for still plays the fly-in (fallback).
- If a Back does not hide the screen, it comes back after 0.5 s (no empty modal).

## Choices the plan did not spell out (all accepted by the lead, 2026-11-13 ~22:35Z; M11's 1.9 -> 1.35 s noted in the plan)

- A refused search (`Flags.Refused`, e.g. "Couldn't start the search") shows as a SoonBubble above the pressed card,
  with its shake. The Matching Bar is down under this screen (G6), so nothing else would say why.
- M11 uses SoonBubble's own timings (hold 1.35 s) with `Shake = false`, per the contract. PLAN M11 says hold 1.9 s
  (HudPolished's PLAY bubble). Not in a video.
- The pad's first focus goes to `GetDefault()` 0.45 s after the reveal, even if UiScreens selected something else under
  the wipe (G7 / D16).
- Member squares (PartyRow clones) get the Selected look and the press splat but no ×1.04 grow. PartyRow's PartyPop is
  their only UIScale, and a second one would not apply.

## Spec seams (gs-specs' asks, 22:20Z)

- **`bind(gui, actions, env?)`:** env { Party = () -> { Members, IsLeader, InParty, LeaderUserId }, UserId = () -> number,
  Soon = () -> { show(button, opts) }, OpenParty = () -> boolean } replaces PartyController, LocalPlayer, SoonBubble
  and PartyController:Open(). The controller passes none.
- **Edit party row:** with no LocalPlayer, the binder builds the row with PartyRow's rules (the same pitch, rest and
  clone strip since the party fix).
- **Backdrop:** `Press("Backdrop")` on a touch layout = a tap (nothing); `Press("Backdrop", "Touch" | "Mouse")`.
- **Click splat:** ImageLabel "ClickSplat" in Content.ClickInk; ImageColor3 = the card's InkColor; whole-px position /
  size (305 × 305 for a 210 px card).

## Open points: all settled (the lead, 23:12Z)

1. The party fix: LIVE (above).
2. MATCH FOUND! chip: at TextSize 16 the label fills its 116 px chip to the right edge (`4_found.jpg`). The lead asked
   gs-import to widen FoundChip (growing left) and check SearchChip.
   - The binder takes each chip's rest from the template Position, and the pop keeps the right edge
     (`+ (1 - AnchorPoint.X) × W × (1 - s)`).
   - So a widened chip must also move its centre left by half the added width: gs-import's rule (23:13Z) is right edge
     at card w - 12, centre y 23, AnchorPoint kept at 0.5 for gs-specs. Told gs-import and the lead.
   - If gs-import would rather change Size only, the binder can place chips by that rule instead (a small patch, not
     made).
   - Done by gs-import (23:13Z): FoundChip 116 -> 126, centre X = (card w - 12) - 63, Y 23 (it moved left by 5).
     SearchChip kept its 140 size and position. gs-import's read-only check at 23:18Z: the swapped UI.GamemodesScreen
     has the right edges at 381 / 382 / 381 = w - 12. No binder patch needed.
   - gs-import's other template points (Party Scale X, Base* off under Board, whole TextSize bases, Scale-sized ✕ bars)
     need nothing from the binder.
3. Phone fit: the cards fill ~89% of the preview width vs ~84% in `phone.jpg`. Kept: the lead's Layout fit uses the
   safe area, and bigger tap targets are fine. The lead notes it in the plan.

## Checks owed

- Live, after the swap and a playtest (the lead's): B / Backspace, pad B, the X on touch, a backdrop click, FoundHold with
  the fly-in, the pad's first focus on a real pad, the party row with real members (PartyController.PartyRow).
