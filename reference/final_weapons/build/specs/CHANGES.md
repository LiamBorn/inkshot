# FinalWeapons build: specs (wf-specs, 2026-11-04)

Four new specs in `ServerStorage.Tests.Lobby`, written against `../CONTRACT.md`, `../screen/API.md`, `../layout/API.md` and
`../range/API.md`. Each one skips cleanly until its module / template exists, so the lead's full suite never breaks on a
piece that hasn't landed. Local copies here are byte-identical to Studio (checksum `(h*31+byte) % 2^32` over `.Source`).

| Spec (Studio) | Local file | Bytes | Checksum | Covers |
|---|---|---|---|---|
| `Tests.Lobby.WeaponsFinalLayout.spec` | `WeaponsFinalLayout.spec.lua` | 21617 | 3555558892 | `Layout.mode` per viewport + input; `grid` (Desktop = the Figma slots, Phone / Tablet = touchGeom, View a Rect); `glyphs` (Console LB RB Y X B, none elsewhere); `apply` on a copy of the template, laid out by the engine in an off-viewport box: nothing that draws off screen at the importer's 11 sizes × 3 inputs (clipping respected; splats / shadows / glows / halftone Textures may bleed), Title hidden on Phone, Console ×0.92, Wide pins BACK + gems, TEST / BACK / cards ≥ 44 pt, tabs ≥ 33 pt + side buttons ≥ 42 pt as GuiButtons (UiFx gives them the 44 pt hit area on touch), phone text ≥ 14 pt (short stat labels written in, as the binder does), apply idempotent |
| `Tests.Lobby.WeaponsFinalModel.spec` | `WeaponsFinalModel.spec.lua` | 22258 | 3355244622 | tabs + labels; items per tab in order (owned first, then price; Ability = Tidal Slam, Ink Tempest, Soon1, Soon2; tabs 1-3 = today's `WeaponsMinModel.list`); item fields; rarities = ItemCatalog; the §5e plate / face colours, SOON, no Mythic; all 5 tiers pickable; Lvl = 1 + floor(kills / 5) max 50 (+ tiers at 3 / 11 / 31); gun rows vs today's `WeaponStats` (DPS, damage, head, RPM, range, mode); grenade rows; SOON dashes; D21 (ability COOLDOWN = SpecialConfig, KEY X, RPG sustained DPS = damage ÷ max(cooldown, interval) + COOLDOWN row); skins (14 for the AK, today's order, owned then locked rarest first, stars = Rarity.lua, worn one, sources KOI CRATE / TEST BUNDLE, none for grenade / abilities / SOON); side buttons; prices / need; passives (3, 10 / 50 / 150, the ones on); the plan's toasts; no Equip wording; no instances |
| `Tests.Lobby.WeaponsScreenFinal.spec` | `WeaponsScreenFinal.spec.lua` | 34800 | 2338678606 | the dispatcher's Final route (`isFinal`, binds Final + hides Minimal / Screen, rollback `Design = "Minimal"`, a broken Final frame falls back); the template's contract names, anchors, hidden BUY / Message / TEST splat, no Equip; `refs` roles; open (M1); PRIMARY cards in order with tints, Lvl tags, locks + prices; drawn Plate colours; tabs (CycleTab both ways, each tab's items, first card selected, RPG Legendary, SOON dark, Pistol Lvl 33); select (M5: one selected card that follows the pick, the grown 200 × 217 frame moves, `Select` opens the item's tab, SOON says on their way); side buttons (D12, hidden ones can't be pressed); BUY one press = one purchase through the controller's real `ShopModel.press` two-step, deny path, unlock + toast; TEST = `Preview(item, skin)` for locked guns, grenade, ability, a skin in SKINS; TEST splat only while selected; SKINS view (title roll, ALL GUNS, 14 looks, stars, wear = `WearSkin` once, never Equip, locked skin shows its source); PASSIVES (≤ 2 on, locked tier says 50, off sends the list without it); HandleBack PASSIVES → SKINS → false; BACK calls `Back` once; "+" Soon toasts; no idle motion; Destroy |
| `Tests.Lobby.TestRange.spec` | `TestRange.spec.lua` | 26151 | 136385188 | no remote / Net anywhere under `Showroom.Range` (code only, comments stripped); the API's parts exist; the switch (`TryOutScene`: Range default, Room rollback, junk = Range); dummies (12 / 25 / 35 strafing / 50, 200 HP = PlayerConfig, kid height, strafe maths, hit zones AK 34 / 60 / 27 + Sniper 120 / 210, splat at 0, no hits after, 2 s running total, blasts, reset); the meter (R9); the `TestRange` model (no scripts, ≥ 140 studs) + the `Range` frame in GunPreviewScreen (hidden, no "range" screen key); a session through a real Showroom (FreshRequire stubs: settings, sounds, both scenes, both inputs, `Shared.Networking.Net` = a call logger): range not room, item / kind / tier / colour, TRY BEFORE YOU BUY / YOURS, 3rd person default, grenade / ability / RPG, every key with no network call and the Workspace / Lighting untouched, one-press BUY via the lobby hook (owned: none), EXIT → ExitRequested once → close hands back, `Room` switch, bundles open the room; LobbyController's ExitRequested → closeRoom(true) |

Push method (CONTRACT rule 11, local HTTP blocked): `multi_edit` creates `Tests.Lobby.<Name>Spec` (plain name), the
checksum and a `loadstring` compile are checked in `execute_luau`, then it is renamed `<Name>.spec`. To change one: rename
it back to the plain name, exact-string `multi_edit`, verify, rename again.

## Runs (filtered, Edit mode)

- 2026-11-04 17:1x, wf-layout's module + wf-import's template in: `Lobby/WeaponsFinalLayout` **18 passed, 1 failed**.
  Failure, sent to wf-layout: on the plan's phone the card tags "Lvl: N" are 10 pt (×0.6 cards) and the "SECONDARY"
  tab label is 12 pt (width-limited in the 98-px tab). First run also flagged the open tab's halftone `Texture` (a
  right-aligned see-through picture wider than the tab on touch) and the template's long stat label: both were spec
  artifacts and are fixed in the spec (Texture counts as decor; short labels written in as the binder does).
- `Lobby/WeaponsScreenFinal` **7 passed, 0 failed, 1 skipped** (dispatcher route, rollback, fallback, template names /
  anchors / hidden states / no Equip; the binder part skips until `Screens.WeaponsScreenFinal` exists).
- `Lobby/WeaponsFinalModel`: skipped (module not in Studio yet).
- `Lobby/TestRange` **15 passed, 7 failed** with wf-range mid-build: every pure part passes (no-remote scan, dummies, hit
  zones, meter, model, HUD frame); the 7 failures are the Showroom routing (`Showroom.TryOutScene` / `tryOutScene()` not
  pushed yet, so a try-out still opens the room).

- 22:40 UTC, after the app restart (Studio id now `b278d768-3c21-4f96-8fee-002646e87c81`): all four specs still in
  Studio with the checksums above. Checked the model and screen specs against wf-screen's LOCAL code
  (`../screen/code/`, not pushed yet) and live data (LoadoutModel kinds / names, WeaponsMinModel passives 10 / 50 / 150,
  skin sources): the model spec lines up. Two screen-spec changes (31793 → 32928 bytes):
  - the "+" buttons show a "Soon!" bubble (Shop D11), not a toast: the test now looks for a visible "Soon!" label that
    goes again;
  - `HandleBack` at the guns view: the CONTRACT / API.md say `false`, wf-screen's code returns `true`, plays M12 and
    calls `actions.Back` once after the fold. The test accepts either (false + no Back, or true + exactly one Back) and
    still checks PASSIVES → SKINS come first; flagged to wf-screen and the lead (their call which the contract keeps).
- The lead (2026-11-04): one BUY press = one purchase through the real `ShopModel.press` (D8), the range's BUY too; the
  phone 14 pt rule stays (the plan wins), so the layout spec's text test stays as it is.
- The lead then fixed the Back contract to wf-screen's path (CONTRACT.md updated): at the guns view `HandleBack` → true,
  the M12 fold, exactly one `actions.Back` when folded, then `false` once closed (no second Back), and the screen comes
  back as it was if nothing hides it within 0.6 s. The spec now requires exactly that (also: B again during the fold adds
  nothing; PASSIVES / SKINS close first with no Back; the BACK button does the same fold + one Back). 32928 → 34416 bytes.
- wf-screen's `Step(dt)` clamps one call to 0.25 s (its API.md says `Step(5)` finishes the motion): the spec now moves
  the binder's clock with `advance(b, seconds)` in 0.05 s steps everywhere (as a frame loop does). Pushed through one
  `execute_luau` of exact-text replacements + `ScriptEditorService:UpdateSourceAsync`, written only after the computed
  source matched the local file's checksum (`multi_edit`'s `replace_all` drops a trailing space in `new_string`, so its
  batch was refused and nothing changed). Filtered run after: `Lobby/WeaponsScreenFinal` 7 passed, 0 failed, 1 skipped.

- `WeaponsFinalModel` pushed (21786 bytes): `Lobby/WeaponsFinalModel` **37 passed, 0 failed**.
- wf-range's Showroom routing pushed: first run 18 / 4. The four failures came from my scene stub lagging the range's
  newer Scene API (`Splat` / `ClearInk` / `InkCount`; frames `Wide` / `WideLook` for the arrival camera). The stub now
  has them (and answers nil to any later method). Each session test now ends with `finish(probe)`: it removes the
  `InkwaveProjectiles` folder (one ShotVfxAnchor) that `Client.Rendering.ProjectileRenderer` makes in the Workspace once
  per fresh loader, and fails on anything else the session leaves. Studio copy 24643 → 26151 bytes (same exact-text
  replace + checksum + `UpdateSourceAsync` route). Re-run: `Lobby/TestRange` **22 passed, 0 failed**, Workspace
  children 51 → 51 (my first run, before the sweep, had added 7 renderer folders).
- Reported to the lead + wf-range: the shared place's Workspace holds 43 `InkwaveProjectiles` folders and 2
  `InkTestRange` scenes (all Archivable, so a save keeps them) from FreshRequire runs and range previews; suggested
  ProjectileRenderer skip / non-Archivable its folder in Edit, Range.Scene make its clone non-Archivable, and one
  cleanup once nobody previews. Not deleted by me (they may belong to a peer's live preview).

- wf-layout's module v5 (50519 bytes, "phone text >= 14 pt wins" per the lead): the phone tabs are now 44 pt tall and wide
  enough for SECONDARY at 15.5 pt, the card tags keep >= 14 pt, the side buttons are 44 pt; so the phone grid starts
  under the taller tab row (y 139.2, was the plan's 126). Spec updated (22030 → 21617 bytes): the phone grid test checks
  card size, columns, row step, and that the cards start under the tab row and never above y 126; the two touch tests
  became one strict test, every phone touch button (TEST, BACK, cards, tabs, SKINS, PASSIVES, BUY) >= 44 pt as drawn and
  a GuiButton. Run: `Lobby/WeaponsFinalLayout` **18 passed, 0 failed** (text >= 14 pt now passes too).

- `Tests.Lobby.ShowroomTryOut.spec` (an existing spec, not mine; asked by wf-range and the lead): try-outs open the Test
  Range by default now, so its 4 grey-room try-out tests failed (20 / 4). Two exact-text edits, checksum-guarded,
  33224 / 2558059036 → 33800 / 1551952077:
  - right before each of its two `room:Open(` calls (inside `inRoom` and the "closes back" test) a line
    `Room:SetAttribute("TryOutScene", "Room") -- (2026-11-04) the grey room: the Test Range's rollback`;
  - at the top of its `return function(t)`: `local tryOutSceneBefore = Room:GetAttribute("TryOutScene")` and a
    `t.afterEach` that sets it back (+ a 2-line comment).
  Lesson: my first version set the attribute inside `roomWith()`, which that spec also calls while it is being collected
  (line ~352), so any run that collected it without running its tests left the live switch on "Room" (seen twice; I set
  it back to nil, the default = Range, both times). Now nothing happens at collection: a run that collects every Lobby spec
  but runs one other test leaves the attribute nil (checked). `Lobby/ShowroomTryOut` **24 passed, 0 failed**, attribute
  nil after. Revert = remove those two inserts.
- Binder complete (136563 / 1334656662): `Lobby/WeaponsScreenFinal` **44 passed, 1 failed**. The failure was my test's
  assumption: wf-screen keeps every card frame at the slot size and grows the parts inside it (Plate, Face, Edge …) from
  the rest box to the Selected box. The test now compares the plates (selected = 200 / 175 ≈ 1.14 × the others) and still
  checks that the grown one moves with a pick; 34416 → 34800 bytes. `> select (M5)` re-run: 4 passed, 0 failed.

- **Counted run** (2026-11-04 23:33–23:45 UTC, the final binder 136988 / 1083060348 with the lead's line-1055 compile fix
  and wf-screen's z-order fix; model 21786 / 1261511548, motion 36523 / 3448001353, layout 50519 / 2831656234), one
  background batch in Studio, results read from the Studio log (the MCP link kept dropping under the Mac's memory
  pressure):
  - `Lobby/WeaponsScreenFinal` **45 passed, 0 failed** (283 s)
  - `Lobby/WeaponsFinalModel` **37 passed, 0 failed**
  - `Lobby/WeaponsFinalLayout` **18 passed, 0 failed**
  - `Lobby/TestRange` **22 passed, 0 failed** (finished 23:48:58, 362 s; Studio had stalled under memory pressure)
  - `Lobby/ShowroomTryOut` **24 passed, 0 failed** (23:50:22)
  - **All green: my four specs 122 passed, 0 failed (45 + 37 + 18 + 22), plus the fixed ShowroomTryOut 24 / 0.** Reported
    to the lead. During the run the lead paused every Studio call (swap 10.4 of 11.3 GB; a Lighting incident to repair);
    the last two results were read from the Studio log, no Studio call made. Possible cause told to the lead: before my
    ShowroomTryOut fix, its 4 room tests opened the real range (that spec stubs only the room's Scene), which clones
    Workspace.InkTestRange and applies the hall's lighting.
  - Not yet run against the live template: the lead was swapping `Final` into `UI.WeaponsScreen` (Design = "Final");
    the specs pick the live `UI.WeaponsScreen.Final` first, so the lead's full suite after the swap covers it.

## Notes

- Timing: the binder runs on its own clock (`binder:Step`), so the screen spec needs no drawing; the layout spec's
  geometry checks probe that Studio lays GUI out (an Offset frame's AbsoluteSize) and skip if not. Verified 2026-11-04:
  Edit-mode GUI layout is live and `TextBounds` is in on-screen px (FredokaOne: one line = TextSize tall).
- The range session tests open and close inside one frame (no PlayerGui in Edit = no wipe, per range API.md); the
  `TryOutScene` attribute is restored after each test.
- Nothing here edits another session's module; failures go to the owner by SendMessage.
