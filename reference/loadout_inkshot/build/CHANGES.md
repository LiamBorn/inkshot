# InkShot Loadout — LIVE in WIP (2026-10-15)

The request: "Now Build this with your recommendations 1. Make sure to import this into studio 2. After its imported then
start to work on it 3. Make sure the anchor point is set to 0.5 & 0.5 4. Replace the current loadout with this one under
WIP place owned by Liam X Night", for `../PLAN.md` (D1–D18 all on their ★ recommendation), then "Open multiple
chats/worktrees to speed up everything" (three linked sessions: model, stage, try-out; contract `CONTRACT.md`).

## What is live

`StarterGui.UI.WeaponsScreen` (the hotbar **Weapons** screen) is now the InkShot Loadout, built from the Figma Build
copy **938:146 "InkShotLoadout · Build" → 938:147** (merging InkShotLoadout 880:601, InkShotLoadoutSelect 880:602 and
InkShotLoadoutLocked 921:2118; the user's groups untouched). Its gui attribute is `Version = "LoadoutV2"`. The
2026-10-13 temp frame is parked as `StarterGui.UI.Drafts.WeaponsScreen_Temp` (`Built = "reference/weapons_redesign/…
(2026-10-13, temporary frame)"`). Name and screen count unchanged. Every GuiObject is anchored 0.5, 0.5 (checked by the
import, the template builder and the spec).

| Decision | Built |
|---|---|
| D1 replace the temp WeaponsScreen | same name; dispatcher `Screens.WeaponsScreen` → `WeaponsScreenV2` (Version LoadoutV2) / `WeaponsScreenV1` (the temp frame) |
| D2 Shop stays | WeaponShopScreen untouched; guns are bought here |
| D3 / D4 gems + the + buttons | gem row shows the real 0; both + buttons say "coming soon" (`actions.Soon`) — Currency left alone until you say |
| D5 / D6 tile colours | Equip v2's price tiers on your tile art (Common grey · Uncommon green · Rare teal · Epic purple · Legendary gold) |
| D7 search | every weapon + ability; hits from another slot carry a slot chip (UTILITY…), "N found", "Nothing matches" |
| D8 abilities | Ability 1 = the Special (Tidal Slam / Ink Tempest); 2–3 show SOON (Rain Cloud / Splash) and say so when pressed |
| D9 passives | three badges (I / II / III) on the Select card for an owned gun; tap toggles (2 at a time) |
| D10 equipping | the EQUIP button (EQUIPPED greyed when it's already on) |
| D11 locked page | title kept, kills pill hidden, gun greyed with the padlock dropping on it |
| D12 buy confirm | two clicks via LobbyController's existing buy (first press arms SURE?) |
| D13 PREVIEW | the showroom with one item in try-out mode (try-out session: `Showroom.tryOutBundle`, `actions.Preview`) |
| D14 phones | **not built** — see Not done (the 16:9 Board scales down on phones) |
| D15 open wipe | kept; the dropdown starts as the wipe's hole opens (OnReveal → PlayIntro) |
| D16 big gun | the real 3D model (LoadoutStage: swap-in, spin, lock grey + padlock, unlock burst) |
| D17 version line | "v<place version> (BETA) • <country> • <ping>ms", live |
| D18 loadouts | edits the selected loadout; switching 1–4 stays on the Equip frame |

Motion (`WeaponsScreenV2.Motion`, all on `Step(dt)`): M1 opening "list dropdown" — title drops, kills pill unrolls,
coins slide in, the card unfolds and its six stat rows drop down one by one (0.30 s + 0.05 s each), picture and gun
rise in, ability tiles pop (0.36 s + 0.06), slot cards rise (0.40 s + 0.07), BACK slides in, version last. M2/M3 Home ↔
Select hand-off (pages slide, the gun grows/shrinks). M4 stat values count to the new item with ▲ / ▼. Tiles land 30 ms
apart, slide to close search gaps, pop back. Buttons pop when their set changes, the price button shakes when you're
short. Coins count up, kills count. Toasts pop and shrink away (2.9 s, up to 6). No slime anywhere.

## Code (LobbyController children; checksum = (h*31+byte) % 2^32)

| Module | Bytes | Checksum | What |
|---|---|---|---|
| `Screens.WeaponsScreen` | 1,430 | 616208801 | NEW dispatcher (`isV2`: gui Version == "LoadoutV2"; `Actions.Preview` added) |
| `Screens.WeaponsScreenV2` | 55,654 | 2999708456 | NEW binder, same API as V1 (Refresh, PlayIntro, SetCategory, CycleTab, Select, GetSelection, SetCurrency, Notice, SetInkColor, HandleBack, GetDefault, Step, Inspect, Destroy) + test hooks `_press(name)` / `_pick(key)` |
| `Screens.WeaponsScreenV1` | 70,544 | 1600911805 | the temp frame's binder, renamed, source unchanged |
| `LoadoutModel` | 36,199 | 1743828195 | NEW (model session): tiers, list / search, skins list, card rows ▲/▼, buttons, toasts, version |
| `LoadoutStage` | 31,355 | 1800108768 | NEW (stage session): the big gun + small pictures |
| `Showroom` | | 3105417433 | try-out session: `tryOutBundle`, try-out HUD state |
| `Screens.GunPreviewScreen` | | 2338744158 | try-out session: the try-out HUD |
| `LobbyController` | | 3538448186 | try-out session, 3 hunks: `actions.Preview`, openRoom try-out, Esc/Back → `Binder:HandleBack()` first |

Per-session records: `model/CHANGES.md`, `stage/CHANGES.md`, `tryout/CHANGES.md`. Lead copies: `lead/code/`, `lead/pull/`
+ `lead/before/` (as pulled). Pushes: `lead/push.json` (rename + new), `push2.json`, `push3.json` (fixes + specs), all
checksum-guarded both ways.

Fixed during the smoke test / preview (all in V2): search hits from another slot had no tile (every slot's items are
built as tiles now, search shows / hides them); a hidden button or tile could be pressed through the hooks (guarded);
the Default skin drew no picture (icons take nil for the default look); long crate names now drop " CRATE"; the kills
pill is hidden for abilities with no kills; toast colours were lost (`safe()` now passes every return value). Found in
the playtest: the screen reopened on the old list + search ("rpg"); a fresh open (PlayIntro) now starts on Home, Primary,
no search (coming back from PREVIEW doesn't replay the intro, so it keeps the list).

## Template (`lead/template_v2.lua`, 11,158 bytes, 1639543215)

`Drafts.WeaponsScreen_Import` (the Figma import, 335 descendants; record `../../loadout_inkshot_figma_export/README.md`)
→ `WeaponsScreen_V2` (345 descendants, anchors not 0.5,0.5: 0): Bg moved to the full screen; `Board.Templates` (hidden)
with the Tile prototype (Face / Icon / ItemName / Locked / Lock / Price / Selected ring / Equipped check / Chip / Sheen;
`Face_<Tier>` attributes), Toast and Passive badge; the list's sample tiles replaced by a ScrollingFrame `Scroll` + `Empty`;
the search bar gets a TextBox `Input`, `Count` and focus `Ring`; the card Picture keeps one face per tier as attributes;
icons emptied for runtime pictures; `Board.Toasts`. 2026-10-15 fix: the template's own text outlines are Contextual
(Border drew a box around the search count).

## Specs (ServerStorage.Tests.Lobby)

| Spec | Bytes | Checksum | Change |
|---|---|---|---|
| `WeaponsScreenV2.spec` | 29,070 | 552684915 | NEW, 17 tests (2 added by the resize): dispatcher, template contract (parts, anchors, text outlines), opening dropdown, Home, each card → its list, SOON slots, buttons by state, no dead buttons (every item of every slot), skins + bundle, search across slots, Back order, reopening, coins / + / purchase landing, Destroy |
| `WeaponsScreen.spec` | 43,054 | 343018008 | retargeted to `WeaponsScreenV1` + the parked temp frame (was 42,403 / 1868537407) |
| `LoadoutModel.spec` | 53,817 | 3569812866 | NEW (model session), 61 tests |
| `LoadoutStage.spec` | 26,848 | 2554640705 | NEW (stage session), 21 tests |
| `ShowroomTryOut.spec` | | 2558059036 | NEW (try-out session), 24 tests |

Results before the swap: Lobby/WeaponsScreen 23 / 0 (14 V2 + 9 V1), LoadoutModel 61 / 0, LoadoutStage 21 / 0,
ShowroomTryOut 24 / 0. After the swap: Lobby/WeaponsScreen 23 / 0, then 24 / 0 with the reopening test; Lobby 450 / 3;
UIKit 126 / 3; full suite **5,856 passed / 7 failed / 92 skipped** (121.8 s). The 7: the known TestingMap validation,
and 6 tween/drip/shine specs (Lobby/LobbyDrips, LobbySpawnShine ×2, UIKit/UiFx ×2, UiFxOoze) that fail while Studio
isn't drawing (0 frames/s at the time; the same suites passed earlier today with Studio in front). None touch this
screen.

## Verified

- Edit-mode smoke test (`lead/smoke.lua`, `lead/smoke2.lua`): every flow driven through the binder, `Inspect()` printed,
  clone destroyed, 0 runtime instances left.
- Edit-mode preview (`lead/preview_v2.lua`): `lead/captures/v2_home.jpg`, `v2_primary_list.jpg`, `v2_locked.jpg`,
  `v2_skins.jpg`, `v2_search.jpg`, `v2_abilities.jpg`, `v2_intro_0.35s.jpg` (the dropdown mid-way).
- Live lobby playtests (2026-10-15, 17:13 and 17:21, Studio test profile; playtest lock taken and released):

| Step | Result |
|---|---|
| Bind | `Weapons.Design = "V2"` from the live StarterGui.UI.WeaponsScreen |
| Open (DevBridge `Open {Screen = "Weapons"}`) | open wipe → Home: Ink Sniper card, kills 4, coins 131,927, gems 0, Ink Tempest + 2 SOON, three slot cards (`captures/live_home.jpg`) |
| Primary card → list | 4 tiles; Ink AK → EQUIP → **Primary = Ink AK at once**, toast "Equipped to PRIMARY", button EQUIPPED; saved (still Ink AK in the next playtest) |
| Search "rpg" on Primary | 1 found, the RPG tile with its UTILITY chip (`captures/live_search.jpg`); "slam" finds Tidal Slam |
| Esc (Action Back) | clears the search, stays on the list |
| PREVIEW (Ink Shotgun) | the try-out room: "PREVIEW · YOU OWN THIS", test fire / reload / inspect / view keys (`captures/live_preview_tryout.jpg`); its BACK returns to the list with the same item still selected (Ink Sniper, 2nd playtest) in 0.5 s, no wipe |
| Close + reopen | (after the fix) Home, Primary, search empty |
| Restore | Primary set back to Ink Sniper (EQUIP), PendingSaves 0 |
| Logs | Client: only Roblox UIBlox "FoundationProvider" warnings; Server: DataService Studio note + a bot Movement.Flight warning |

  Spent on the Studio test profile: **nothing** (it already owns every gun; the loadout ends as it started, Primary Ink
  Sniper). Buying is covered by the specs only (refused / short of coins / landing). The first playtest was stopped from
  outside while I was pressing the try-out room's BACK (all peer sessions were idle); the second one finished it.
- Studio was only drawing 0–12 frames/s during the playtests, so DevBridge reads right after a press can trail a frame.

## Resize to the RIVALS reference (2026-10-15, later the same day)

The request: "For within the loadout Frame how big the frames are (Look at image reference of how big it should be)",
with a RIVALS loadout screenshot (`../frames/size_ref/rivals_loadout_ref.webp`, a 2000 x 1252 game view, 16:10).
Measured at the 1920 board width (x 0.96): stats card ~298 x 617, ability tiles ~118, slot cards ~466 x 149 (gap 23),
gun ~960 px wide on its bench.

| Frame | Before | After | Note |
|---|---|---|---|
| Stats card | 299 x 626 | unchanged | already the reference size |
| Slot cards | 392 x 150, gap 26, x 346-1574 | **455 x 150**, gap 22, x 268-1677 | 2 % under the reference so the row clears BACK (x 37-252); faces re-exported from Figma at the new width |
| Ability tiles | 120, gap 12, y 756-876 | 120, **gap 20**, y 750-870 | centred over the row (x 972) |
| Big gun frame (Render) | 451 x 426 on the list, 368 x 347 on Home | **1000 x 500** on both, x 460-1460, y 248-748 | between the kills pill and the tiles; the preview frame is Active, so it covers no button |
| Gun framing | bounding sphere fitted to the frame's short side, -28 deg +-14 deg three-quarter view | **side fit** of the real part corners over the whole idle sway, centred; **-12 deg +-6 deg** near-side view | AK ~900 px, Sniper / RPG ~940, Shotgun ~750, Burst Rifle ~710, Pistol ~530 wide (was ~290 on Home, ~360 on the list) |

- Figma Build copy (938:147) updated to match: cards 941:156-158 455 x 150 (art re-centred), abilities 941:153-155,
  Render 938:304 1000 x 500. Card faces exported 2x from the Face groups 945:150-152, corners cleared, uploaded:
  Primary rbxassetid://131545297913399, Secondary 134029801328716, Utility 95672364348942 (`resize/Face*_clean.png`).
- Template: `resize/resize_apply.lua` (3,988 / 965626871) set 13 parts (positions / sizes / faces) with a guard on the
  starting values; `resize/render_500.lua` (820 / 1422074957) took the gun frame from the first 1000 x 420 try to
  1000 x 500. **Undo: `resize/resize_revert.lua` (3,949 / 2248881245)**, generated by `resize/gen_resize.py` from
  `resize/before.json`.
- `LobbyController.WeaponPreview` 9,552 / 491842148 -> **13,355 / 3539354117** (copy `lead/code/WeaponPreview.lua`,
  base `lead/before/WeaponPreview.lua`): opt-in Layout `Fit = "Side"` (`WeaponPreview.sideFrame(render, center,
  poses, fov, aspect, lift)` -> distance + pan) and `Heading` (rest heading). Without them every other screen (Shop,
  showroom, the parked editors) frames exactly as before. A drag that turns the gun outside the sway re-frames it while
  it lasts (never clipped), and the rest framing comes back with the idle.
- `Screens.WeaponsScreenV2`: `Layout = { Fit = "Side", Heading = -12 deg, Sway = 6 deg }`, one gun size on both pages.
- Specs: the V2 spec's 2 new tests (the sizes + no Active frame over a button; every item fits the frame through its
  sway, AK / Sniper / RPG >= 85 % of the width, Shotgun / Burst >= 65 %). Lobby/WeaponsScreen 26 / 0, Lobby 456 / 0,
  UIKit 129 / 0 (Studio drawing).
- Captures: `lead/captures/resized_home.jpg`, `resized_locked.jpg`, `resized_vs_reference.jpg` (reference / before /
  after).
- Not changed: the reference's right-hand column of 4 cosmetic tiles and its top tab bar have no counterpart in this
  design; the list page (search, tiles, buttons) keeps the Figma sizes.

## Rollback

`lead/rollback.lua` (2,172 bytes, 1832143223): UI.WeaponsScreen → Drafts.WeaponsScreen_V2, Drafts.WeaponsScreen_Temp →
UI.WeaponsScreen. The dispatcher then binds V1; no code edits. `lead/swap.lua` (2,173 bytes, 2565135981) redoes it.
Loader (Edit, with `serve.py 8896` on `lead/`):
```lua
local src = game:GetService("HttpService"):GetAsync("http://127.0.0.1:8896/rollback.lua?t=" .. os.clock(), true)
local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end
if #src ~= 2172 or h ~= 1832143223 then return "checksum mismatch " .. #src .. " " .. h end
return loadstring(src)()
```

## Not done / open

- **D14 / C16 phone layout** (list two rows high, the card as a slide-up sheet, slot cards 0.8×) is not built. On phones
  the whole 16:9 Board scales down (it fits and works, but tiles and stat text get small). Proposed as a follow-up.
- Currency purchase (the + buttons) stays "coming soon" until you give the word.
- Ability 2 / 3 are SOON placeholders (no abilities behind them).
- Keyboard ← / → / Enter / "/" and gamepad selection are wired but only checked by reading the code (no input simulation
  in specs).
