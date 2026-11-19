# Weapons (Lobby Minimal) — BUILT, and swapped LIVE in WIP by the lead, 2026-10-30 (lm-weapons)

**Status (checked 2026-10-30):** the lead's swap moved the frame into `StarterGui.UI.WeaponsScreen.Minimal` (238
GuiObjects, `Version = "WeaponsMinimal"`), and `MinimalStyle.LobbyStyle` = "Minimal". The draft was built on the
current MinimalKit (51,133 / 4225262318: the fader fix + the "Quiet" Back), so nothing needed rebuilding.

The request (user, relayed by the lead, 2026-10-29): "After the plan is completely finished please look everything
over and implement all of the UI, make sure everything is scaled for Mobile, Console, and PC." Plan:
`../../screens/weapons/NOTES.md` (W1–W21, every ★). Contract: `../BUILD_CONTRACT.md`. **No Equip button anywhere**
(the user, 2026-10-29).

## What is built (nothing live yet: the lead's swap makes it live)

- **Template:** `StarterGui.UI.Drafts.LobbyMinimal.WeaponsScreen > Minimal`, built by `template_min.lua` with
  MinimalKit. 238 GuiObjects, every anchor 0.5 / 0.5 (asserted). Root attribute `Version = "WeaponsMinimal"`.
- **Shape:** `Minimal > Scrim + Canvas (Fit)` > `Shell` (Back, "Weapons", tabs Primary / Secondary / Utility / Abilities,
  coin + gem pills, key hints) + `Content` (`List`, `Details`) + `Toast` + `Focus` + `Templates` (Row, SkinCard).
- **Dispatcher** `LobbyController.Screens.WeaponsScreen`:
  - `MinimalStyle.isMinimal()` and a `Minimal` child → `WeaponsScreenMin`, which hides `Screen`;
  - otherwise V2 / V1 exactly as before, with `Minimal` hidden;
  - a minimal binder that fails to load or bind falls back to V2 / V1 (warned).
- **Binder** `Screens.WeaponsScreenMin`: V2's whole API, so LobbyController needs no edit:
  `Refresh, SetCurrency, PlayIntro, Step, CycleTab, HandleBack, GetDefault, GetSelection, Notice, SetInkColor,
  SetCategory, Select, Inspect, Destroy, .Preview, _press, _pick` (+ `_search`, `_focus`). `Layout(refs, mode)` is
  shared with the builder and re-run on every Fit mode change.
- **Model** `LobbyController.WeaponsMinModel` (pure): reuses LoadoutModel and WeaponsModel unchanged. It provides the
  list, statuses, counts, meta, stats (bars, ticks, deltas, caption), the skin worn per gun, passives, the action row
  per state, messages, and the desktop / phone layout boxes.
- **LoadoutStage** gets an opt-in `Calm` option (`patch_stage.py`). Calm means:
  - no idle bob / sway / roll;
  - a 0.15 s cross-fade on a swap;
  - no padlock drop and no unlock burst (the screen draws its own static lock badge).

  V2 never passes it, so it is unchanged (LoadoutStage spec 21 / 0).

| Pick | Built |
|---|---|
| W1 one page | slot tabs + list (left) + details (right); no Home / Select pages |
| W2 no Equip | rows: IN LOADOUT chip / Owned / 🔒 coin price / Soon; details chip + state line; note "You pick your loadout when you join a match." No GuiButton named or labelled Equip (spec) |
| W3 skins per gun | **client side built.** `actions.WearSkin(itemId, skinId)` when the controller provides it (server half pending, see Not done). Without it (today), the **W3 B fallback**: a skin on the gun in your loadout goes through the existing loadout save, `actions.Equip(sameGun, skin)` (the gun never changes, spec). Any other gun: "Pick the <gun> when you join a match to wear its skins" |
| W4 stats | 6 rows, bars + numbers vs your loadout's gun: caption, lime tick, "▲ 13 / ▼ 67" |
| W5 views | Stats · Skins · Passives switch in the details (K3) |
| W6 / W7 buy | two presses through the existing ShopModel path (Buy → "Confirm · 1,500" → "Buying…"); short of coins is said before the press ("You need 400 more coins", secondary look), and a press shakes (K9) and toasts without sending |
| W8 gems | "💎 Soon" (disabled look) → "Gems - coming soon" |
| W9 big gun | today's 3D LoadoutStage, `Calm = true`, WeaponPreview `Sway = 0`; drag to spin kept |
| W10 search | compact field in the list header, every tab, "/" focuses; hits from another tab name it; empty → 'Nothing matches "…"' + Clear search; hidden on phones |
| W11 abilities | owned by level, spec rows, "Lock after use 10 s", no view switch, no buttons; Soon slots |
| W12 passives | 3 rows (tier, name, effect · numbers, switch or "Unlocks at 50 kills · 38 / 50" + bar), 2 at a time (WeaponsModel.toggle → actions.SetPassives), refusals shake |
| W13 kills | meta line "38 kills" |
| W14 version line | not on this frame |
| W15 NEW | accent dot on the row (WeaponsModel.newKeys); `actions.MarkSeen` sent when a weapon shows |
| W16 open state | PlayIntro: Primary, the loadout's gun, Stats, no search, then K1 (Kit.open) |
| W17 order | LoadoutModel's (owned first, shop order) |
| W18 title | "Weapons" (hotbar label stays the lead's D1) |
| W19 try-out room | unchanged: Preview → `actions.Preview(id, worn skin)` |
| W20 phone | Kit phone mode (1097 × 507): two columns, rows 300 × 72, no search / count / note / chip / meta / deltas / caption, skins 5 across, passive rows 58 tall; narrower coin / gem pills (120 / 72) so the 4 tabs fit; every phone text ≥ 18 px |
| W21 toast | `Kit.toast(canvas, { Bottom = 40 })` (16 on phones) |

**Input:**
- **Mouse:** K4 hover, K5 press, K6 select.
- **Keyboard:** Q / E tabs (controller CycleTab), ↑ / ↓ rows, ← / → views, Enter = the main button, "/" search,
  Backspace steps back (HandleBack: search focus → query → details focus → close).
- **Gamepad:**
  - LB / RB tabs, B steps back, X = Preview, Y = next view;
  - D-pad links: search ↕ rows, row → the current view tab;
  - focus ring (K6) over the focused part; only one lime ring shows (the row drops to its hover fill while focus is in
    the details);
  - the hints switch to pad glyphs (Kit.onInputKind).
- **Touch:** every target ≥ 44 design px on phones.

## Code (checksum = (h*31+byte) % 2^32)

| Script | Bytes | Checksum | Was |
|---|---|---|---|
| `LobbyController.Screens.WeaponsScreen` (dispatcher) | 3,201 | 4019689787 | 1,430 / 616208801 (`before/WeaponsScreen.lua`) |
| `LobbyController.Screens.WeaponsScreenMin` | 64,328 | 4089551258 | new |
| `LobbyController.WeaponsMinModel` | 27,001 | 2955632480 | new |
| `LobbyController.LoadoutStage` (+ Calm) | 32,409 | 2982723002 | 31,355 / 1800108768 (`before/LoadoutStage.lua`) |
| `ServerStorage.Tests.Lobby.WeaponsMinModel.spec` | 11,604 | 2660342133 | new |
| `ServerStorage.Tests.Lobby.WeaponsScreenMin.spec` | 12,698 | 915136087 | new |

All pushes went through checksum-guarded `gen_push.py` manifests (`push.json`, `push2.json` ×3, `push_specs.json`).
Pulled sources are in `pull/` and `before/`. Unchanged and read only: LoadoutModel 37,260 / 2839124231, WeaponsModel
26,302 / 2756377520, LobbyController 118,363 / 1919279470 (its Weapons ctx + actions are unchanged).

## Specs (filtered runs, Edit)

- **`Lobby/WeaponsMinModel` 21 / 0.** List order + statuses; counts; search across tabs; stats deltas (Burst vs AK:
  range ▲ 13, DPS ▼ 67), ticks, captions (same gun, different kind, abilities 10 s). Also:
  - wornSkin precedence (SkinByGun > loadout slot > Default; unowned ignored), skins list, passives;
  - the action row per state (owned, locked, short, armed, pending, ability, soon), messages, layout boxes;
  - phone touch targets;
  - a property loop: **never an Equip role or text**, across every item × view × coin balance × phone.
- **`Lobby/WeaponsScreenMin` 19 / 0** (on a copy of the real draft):
  - dispatcher both ways (LobbyStyle switch, no Minimal frame); template anchors, no runtime marks, no "Equip" anywhere;
  - refs + Layout for both modes; the open state; compare + buy + short of coins + gem + preview;
  - WearSkin path (no Equip) and the B path (Equip only with the same gun); locked skin source;
  - passives on / locked; CycleTab wrap; abilities; search + Back order; Back button;
  - **nothing moves at rest** (every shown GuiObject still after 2 s); Destroy idempotent with no leftovers.
- **Existing:** `Lobby/WeaponsScreen` 45 / 0 (V2 + V1 + the new binder); `Lobby/LoadoutStage` 21 / 0;
  `LoadoutModel` 79 / 0.

## Previews, device check (Edit; Studio was not drawing, so `screen_capture` timed out)

- `preview_open.lua` binds a non-Archivable copy of the live ScreenGui holding the draft, with the example profile.
- `dump_states.lua` / `dump_layout.lua` record every visible part's box, colours, texts and pictures, per state and
  size, into `captures/layout_<state>_<w>x<h>.json`.
- `render_layout.py` redraws them with the kit's fonts and icons and the game renders (Roblox TextSize = line height ≈
  1.2 em, so the redraw uses 0.83 × TextSize).
- `preview_close.lua` removed the preview.
- Smoke test (`smoke.lua`): every flow driven through the binder, `Inspect()` per step, 0 runtime parts left.
- **Captures** (`captures/*.jpg`): `ak`, `burst`, `sniper` (short of coins), `skins`, `lockedskin`, `passives`,
  `abilities`, `soon`, `rpg`, `search`, `empty`, `gamepad` at 1920 × 1080. Phone at 844 × 390: `ak`, `sniper`,
  `skins`. Also `open_667x375` and `open_3840x2160`.
- **Device check, 11 sizes** (1920×1080, 2560×1440, 3840×2160, 1366×768, 1280×720, 1024×768, 1180×820, 932×430,
  844×390, 800×360, 667×375; the last four are phone mode):
  - nothing off the root;
  - no text under 13 design px;
  - no phone touch target under 44 design px;
  - no fixed-box text overflow (`textfit.py`; only auto-sized button labels differ by 2–4 px of metric rounding);
  - **0 overlaps** across all 26 state × size dumps (`overlap.py`: top bar parts, panels, detail sections, action row).
- **Found and fixed:**
  - phone tabs ran under the coin pill (narrower pills on phones);
  - the phone state line ran under Preview with three buttons (the line takes what the buttons leave; narrower phone
    buttons);
  - the gamepad ring stayed at desktop coordinates after a mode change (re-aimed);
  - "Clear search" didn't fit (200 px);
  - two lime rings at once with gamepad focus in the details.

## What the swap must do (lead)

1. Move `StarterGui.UI.Drafts.LobbyMinimal.WeaponsScreen.Minimal` into `StarterGui.UI.WeaponsScreen` (a child named
   `Minimal`, beside `Screen` and `Scaler`). Nothing else: the screen name, Keys, ScreenPolicy and the dispatcher's
   contract are unchanged. The `Scaler` only touches strokes / labels carrying its own attributes.
2. `MinimalStyle.LobbyStyle` = "Minimal" (the default). **Rollback:** "Current" (V2 binds, Minimal hidden), or move
   `Minimal` back to Drafts.
3. OpenWipe on WeaponsScreen: your D2 call (★ off for these frames).
4. Only if W3 A is approved: add `WearSkin = function(itemId, skinId) fire("RequestWearSkin", { ItemId = itemId,
   SkinId = skinId }) end` to the Weapons actions table (inside the table, no new top-level local), plus a
   `WearSkinResult` Notify → `weaponsUi.Binder:Notice(reason, "Error")` on a refusal.

## W3 server half: skins saved per gun (2026-10-30, option b, approved by the user via the lead)

**Option (b):** an ADDITIVE profile field with **no schema version bump and no migration** (still v12). A profile
saved before it simply has no `SkinByGun`: reconcile makes it `{}` **without logging a repair**, and validate accepts
it absent. **Reversible:** a rolled-back server drops the unknown field on load (`dropped SkinByGun`). The wear also
writes every saved loadout slot that holds the gun, so the skins people chose stay on their loadouts after a rollback.

**How it behaves:**
- `RequestWearSkin { ItemId, SkinId }` (InventoryService; burst 4, 1 per second like a save) checks, in order:
  Malformed → UnknownItem (not a shown arsenal item: abilities, hidden or unknown ids) → NotOwned (the gun) →
  UnknownSkin → WrongSkin (another gun's) → SkinNotOwned. `"Default"` always fits and takes the worn skin off.
- On success it writes `SkinByGun[gun]` (only non-default skins are stored), the skin of **every saved loadout slot
  holding that gun**, and the Equip frame's waiting slots for this match. It fires LoadoutChanged only when the
  selected loadout changed, and the same skin again writes nothing.
- It always answers on Notify `WearSkinResult { ItemId, SkinId, Ok, Reason? }` (nothing while the profile isn't
  loaded). A refusal re-syncs; UnknownItem / UnknownSkin / WrongSkin are also reported (Low, category
  `Inventory.WearSkin`), like SetPassives.
- **Spawn:** `GetSpawnLoadout` dresses every slot showing "Default" in its gun's worn skin (SkinWear.dress, after the
  Random roll), so a gun picked at match join wears its skin. A skin chosen for that slot wins. A stored skin that
  isn't owned, or belongs to another gun, is ignored.
- The owner view carries `ProfileView.SkinByGun` (a copy), and the client `ProfileAdapter` reads it into
  `LobbyData.SkinByGun`, which is what `WeaponsScreenMin` shows as "Worn".

**Scripts (pushed only once Studio was in Edit with no playtest):**

| Script | Change |
|---|---|
| `ServerScriptService.Server.Services.DataService.ProfileSchema` | `SkinByGun` in KNOWN_FIELDS, `new()` (= {}), reconcile (structural, ≤ `MaxSkinGuns` = 64, no repair when absent), validate (absent OK), `toView` |
| `ServerScriptService.Server.Services.InventoryService` | validator + handler for RequestWearSkin; `:WearSkin(player, itemId, skinId)` |
| `…InventoryService.Inventory` | `WearSkin`, `HandleWearSkinRequest`, `WearNotify` / `WearCategory`; `GetSpawnLoadout` dresses |
| `…InventoryService.SkinWear` (**new**) | the pure rules: plan / same / apply / applyLoadout / worn / dress |
| `ReplicatedStorage.Shared.Networking.RequestSchemas` | `RequestWearSkin = Schema.table({ ItemId = id(), SkinId = id() })` |
| `ReplicatedStorage.Shared.Networking.Remotes` | `RequestWearSkin = c2s("WearSkinRequest", "InventoryService", 4, 1, …)` |
| `ReplicatedStorage.Shared.Types.Player` | `ProfileView.SkinByGun: { [string]: string }?` |
| `ReplicatedStorage.Shared.Types.Net` | `export type WearSkinRequest = { ItemId: string, SkinId: string }` |
| `StarterPlayer…LobbyController.ProfileAdapter` | `LobbyData.SkinByGun` (read from the view; "Default" dropped) |
| `ServerStorage.Tests.Data.WearSkin.spec` (**new**) | 12 cases (below) |

Code: `w3/code/`, sources before the change: `w3/before/`, manifest: `push_w3.json`. Bytes / checksums: see "W3 push
result" below.

### For the lead (you said you'd make these edits yourself)

1. **LobbyController** (inside the Weapons `actions` table, no new top-level local; LC is at the 200-local limit):
   `WearSkin = function(itemId, skinId) fire("RequestWearSkin", { ItemId = itemId, SkinId = skinId }) end`. On Notify
   `WearSkinResult` with `Ok == false`: `weaponsUi.Binder:Notice(<reason text>, "Error")`. The binder already drops
   its 5 s "Worn" overlay when the next PlayerDataSync agrees. Reasons a real client can hit: `SkinNotOwned`,
   `NotOwned`, `UpdateFailed`.
2. **Count / contract specs that change:**
   - `UIKit/Contracts.spec`: `RequestSchemas.Validators` goes **13 → 14** (`#names`), and `REQUESTS` needs
     `RequestWearSkin = { Owner = "InventoryService", Payload = "WearSkinRequest" }`. Without it, the
     "covers exactly" loop fails on `REQUESTS[name]`. Rate limit 4 / 1 fits its 1..12 / 0..10 bounds.
   - `QA/Integration/RemoteFuzz.spec` (live playtest only): `TEMPLATES` needs a `RequestWearSkin` entry, or the
     "every ClientToServer remote has a template" check lists it as missing. Suggested, with two independent invalid
     fields so no single mutation can wear anything:
     `RequestWearSkin = { Fields = { field("ItemId", "string", "QaNoSuchItem"), field("SkinId", "string", "QaNoSuchSkin") } },`
     The server refuses it as UnknownItem and reports it (Low, `Inventory.WearSkin`), like RequestSetPassives.
   - `Core/Contracts.spec` (count > 30, name ≤ 50 characters, description, rate limit): still passes.
     `ProfileSchema.spec`, `Migrations.spec`: unchanged. There is no migration and no repair, and golden v12 loads
     the same; I ran them (numbers below).
3. **Not wired (your call or LoadoutSelect's owner):** the join-time LoadoutSelect shows the skin from the loadout
   slot. A gun that is in **no** saved loadout is picked with "Default" on its card, but it **spawns** wearing its
   worn skin (server dress). If the card should show it too: `LoadoutRules.withItem` could take
   `data.SkinByGun[item]` when a gun lands in a slot (the plan's §8 step 6). Guns already in a loadout are fine,
   because the wear writes their slots.

### W3 push result (2026-10-30, Edit, after the lead's playtest ended)

Pulled first: all 8 existing scripts matched the base the edits were made on. Then a dry run (every check passed) and
`push_w3.lua` (each line "match, compiles"):

| Script | Was (bytes / sum) | Now (bytes / sum) |
|---|---|---|
| DataService.ProfileSchema | 66464 / 298384617 | 69760 / 1495467866 |
| Shared.Types.Player | 8430 / 1978004853 | 8874 / 223072098 |
| Shared.Types.Net | 22940 / 1652015908 | 23219 / 2721264628 |
| Shared.Networking.RequestSchemas | 6305 / 3550213110 | 6655 / 1558432703 |
| Shared.Networking.Remotes | 14101 / 3338441595 | 14526 / 3366987199 |
| InventoryService.SkinWear | new | 5036 / 2801214525 |
| InventoryService.Inventory | 38370 / 3308081842 | 41712 / 3623518911 |
| Services.InventoryService | 14468 / 4046697063 | 15818 / 890988467 |
| LobbyController.ProfileAdapter | 16465 / 2893615475 | 17346 / 391667261 |
| Tests.Data.WearSkin.spec | new | 17897 / 2967217694 |

**Specs (filtered, Edit):**
- `Data/WearSkin` **12 / 0**;
- `Weapons` **455 / 0** (11 skipped);
- `Data/` **359 / 0** (2 skipped; covers ProfileSchema, Migrations, Passives, Loadout, EquipLoadout, Inventory);
- `Lobby/LoadoutData` **13 / 0** (ProfileAdapter);
- `Core/Contracts` **10 / 0**;
- `UIKit/Contracts` **9 / 1**, the expected failure. Its "covers exactly" check stops at line 68 (`REQUESTS[name]` is
  nil for RequestWearSkin) until the lead adds the REQUESTS entry and the 13 → 14 count (see "For the lead").

**Rollback (code):** push `w3/before/*` back over the 8 changed scripts and delete `InventoryService.SkinWear` and
`Tests.Data.WearSkin.spec`. Profiles keep working: an old server drops `SkinByGun` on load, and the loadout slot skins
stay.

## Not done / open

- **W3: closed 2026-10-30.** The lead wired `actions.WearSkin` and the WearSkinResult notice (LobbyController 119322 /
  2729015171), took UIKit/Contracts to 14 requests (10/0), and added the RemoteFuzz template. Lead runs: WeaponsScreen
  45/0, Lobby/Loadout 95/0, Data/WearSkin 12/0. Live check: the Ink AK, in no loadout, wore Koi Pond and the server
  agreed. Record: `../lead/CHANGES.md`. **Still open (the user's call):** at match join, LoadoutSelect's card for a gun
  in no saved loadout reads "Default", although the gun spawns in its worn skin.
- **Live playtest:** the lead's (one playtest). Things to look at live:
  - the 3D gun staying still;
  - PREVIEW → back;
  - a real buy with the Studio profile;
  - pad focus moving with the D-pad (selection links only run live).
- **Real screenshots:** owed when Studio is in front (the captures here are redraws of the real layout dumps).
- **Kit notes for the lead:**
  - On phones the shell's four tabs + the default 180 / 108 px pills overlap. I narrow the pills myself; the kit could
    do it for everyone.
  - (resolved by the lead's fader fix in MinimalKit 51,133: bases are captured once) `Kit.reveal:Show()` after a
    `Hide()` used to re-capture the faded values.
