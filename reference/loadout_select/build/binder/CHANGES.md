# LoadoutSelect — ls-binder record (2026-10-17)

Session **ls-binder** of the 4-session build (`../CONTRACT.md`). Plan: `../../PLAN.md` (every ★ pick, D13 no Random
tile, the user's SPAWN button). Motion reference: `../../preview/src/ls.js`. Everything below is in the WIP place
(studio 9708c834…), **built and tested in Edit mode, not yet live**: the lead swaps the template in.

## What changed

| Script / instance | Before (bytes / checksum) | After (bytes / checksum) | What |
|---|---|---|---|
| `EquipController.EquipMotion` | 6109 / 1786106525 | **16390 / 4026682280** | add-only `EquipMotion.LS` section before `return` (lines 1-164 byte-identical): the M1-M16 numbers + pure curves `spring`, `stretch`, `drip`, `dripEnd`, `splat`, `melt`, `tag`, `shake`, `inCubic`, `toast`, `cell`, `rows`, `barAlpha`, `shine`, `sparkle` |
| `EquipController.EquipView` (dispatcher) | 1860 / 3625805449 | **2741 / 3582773125** | V3 when the gui's `Version == "LoadoutSelect"` (or it has `Screen.Board.Content.Slots.Abilities`); V2 / V1 exactly as before. New fields `VersionV3`, `DetectPathV3`, `RuntimeAttributeV3`; the V2 fields kept |
| `EquipController.EquipViewV3` | new | **84776 / 1187683378** | the binder |
| `Tests.Equip.EquipViewV3.spec` | new | **31801 / 2816809536** | 18 tests |
| `StarterGui.UI.Drafts.EquipScreen_V3` | new | 417 GuiObjects, 711 descendants, every anchor 0.5 | built by `template_v3.lua` (28027 / 2443483141) from a clone of the lead's import |

Untouched: the import `Drafts.EquipScreen_LoadoutSelectImport`, the live `StarterGui.UI.EquipScreen`, `EquipViewV1`,
`EquipViewV2`, the controller, `EquipModel`, `EquipSender`, every other spec. `after/` holds the live copies pulled back
(identical to `code/`); `before/` the pre-change EquipMotion / EquipView.

Files here: `code/` (pushed sources; `EquipMotion_LS_section.lua` is the added section on its own), `code/specs/`,
`template_v3.lua`, `template_tree.txt` (the built tree), `push*.json` / `push*.lua` (checksum-guarded pushes),
`smoke_v3.lua`, `preview_v3.lua` (Edit-mode stills, `local SCENE = "…"` prepended; `"close"` removes it),
`captures/`, `import/import_tree.txt` (the import as received).

## Template contract (`Drafts.EquipScreen_V3`, Version `LoadoutSelect`)

ScreenGui: `Version = "LoadoutSelect"`, `Figma`, `DesignWidth 1920`, `DesignHeight 1080`, `Note`, `TouchNote`;
`Enabled = false`, `ResetOnSpawn = false`, `IgnoreGuiInset = true`, `ScreenInsets = DeviceSafeInsets`, `ZIndexBehavior =
Sibling`, DisplayOrder 0, ClipToDeviceSafeArea / SafeAreaCompatibility as the live EquipScreen; the import's `Scaler`.

```
Screen > Board (16:9) > Content                 the D9 respawn fit scales Content about y 100 (the top of the pill)
  FxBack            z1   splats, drips, droplets (InkSplat layer "EquipInk")                       NEW
  Header            z2   Pill, Label "Map: …"                                                       user's
  Heading           z3   Weapons, Abilities (Frame {Shadow, Text}); centred on x 960 (C1)          user's
  Arrows            z3   Prev / Next (ImageButtons): Glyph (two rounded bars ‹ ›), Key {Label Q/E}, KeyLip   NEW (C6)
  Slots             z4   centred on x 960 (C1)
    Weapons, Abilities   (1x1 rows) Slot1-3 (ImageButtons): Base, Render, Badge {Key}, Names {Common…Legendary
                          each {Bar, Text {Shadow, Text}}; Epic / Legendary also Text.Shine; Legendary also
                          Sparkles {S1-S3}}, Soon {Label}. Weapons = the user's 3 slots; Abilities = their copy,
                          keys X / Z / none (D19), Soon on 2 and 3 (C5)
  Stroke            z6   the user's Slot1 Stroke (6 px white UIStroke, UICorner), one Content part, a slot's size
  List              z4   the user's Inventory box (centred on x 960); tiles are runtime "Tile_<itemId>"
  SpawnBtn          z5   the user's Spawn group: Face (lime gradient, r19), Label (z3 over the shine)  user's (C7)
  Hint              z5   runs + key caps, measured at 22 px; TouchHidden                            NEW (C7, D16)
  BackBtn           z5   Pill, Key {Label "Backspace"}, KeyLip, Label "Back"                       NEW (C8)
  Toast             z30  Label (hidden)                                                             NEW (M12, M15)
  PassTag           z31  Label (hidden; cloned per pass into FxFront)                               NEW (C10)
  FxFront           z40  flights, rings, the melting heading, pass tags                             NEW
  Templates (hidden)     Tile = the user's Tile1 + Edge (white 3 px), Check {Mark}, Lock (padlock), Price {Coin,
                          Amount}, Soon; Splat {Gloss} (InkSplat white splat art); Drip (rounded, UIGradient)
```
Changes to the user's parts: Slots / Heading / List / SpawnBtn x → 0.5 (C1, was 4.5 px right); the 5 tier frames of a
Names stack share the Common frame's spot (the hidden Epic sat 11 % higher); a 2.5 px dark outline on every Badge.Key
(numbers vanished over the white guns); SpawnBtn.Label z3. Phones (D20): `TouchPosition` / `TouchSize` on Header,
Heading, Arrows, Slots (x1.2), List (x1.2), SpawnBtn (x1.15), BackBtn (x1.25); Hint `TouchHidden`.

## How it behaves (the view's half of the plan)

- **Weapons, then Abilities** (D2 A): Weapons row = steps 1-3, Abilities row = step 4 + "Rain Cloud" / "Splash" SOON
  (view-only, the lobby's Soon1 / Soon2 art). The category shown is the one of `state.Step`.
- **List** (D13, D12, D15, C3): `EquipModel.dChoices(state, step)` minus any Random entry, 5 a row, each row centred;
  number keys 1-9 / 0 on the tiles; items not owned locked (dark picture, padlock, coin price) and keeping their rarity
  name; the item in the slot checked with a white edge. `OnPick` gets the controller's own index (`tile.Pick`), so a
  model that still lists Random never desyncs the keys.
- **Rarity** (D5, D6): `ItemRarity.of` when `ReplicatedStorage.Shared.Config.ItemRarity` loads (it does now: ls-rarity
  pushed it), else today's tiers. The template's own tier frames draw it; bar fitted to the text (HUD fitGlow), Rare
  breathes, Epic shine / 3 s, Legendary shine / 2 s + 3 sparkles; SOON names at 55 %.
- **Picks** (M4-M7, D3): flight 0.28 s on a 120 px arc → landing: punch x1.14, a splat in the item's rarity colour
  (D8), 7 droplets, 2 drips, a ring, a shine → single-choice slots pulse with "ONLY ONE OWNED", 0.16 s apart → the
  stroke springs on (k 420 / c 30, stretches up to x1.28) and the next list rises; the last weapon pulses the row and
  turns the category (M9: the heading melts with 3 white drips, "Abilities" stamps over a team-ink splash, rows slide,
  the stroke drops on Ability 1); the last ability passes Abilities 2-3 as "SOON" → **All set** (M10: stroke dries, list
  dims to 60 %, slots pulse, SPAWN punches x1.1 and shines).
- **`:Picked` returns the All-set time** when the pick leaves the state Ready (CONTRACT, agreed with ls-flow): pick +
  0.85 s for the last ability (0.06 + 0.28 flight, 0.14, two SOON passes 0.32, 0.05); the controller deploys 0.6 s after
  it (≈ 1.45 s, the mock-up's timing). A weapon pick that ends Ready (no ability choice) returns turn + 0.55.
- **Went / Category**: a slot in another row turns the category first; `:Category(state, cat)` shows a row with no
  stroke and no list. Arrows call `OnCategory(cat)`; without it (today's controller) they open the category's first
  choice slot (`OnSlot`) or show the row. Every pick / Went / Category / Open / Close bumps a flow counter so an older
  pick's pending glide or turn never overrides a newer action.
- **Join only**: SPAWN (`OnSpawn`), hint, Back (`OnBack`). **Respawn**: none of them; content ends at y ≈ 602 (one row),
  and a list with a 2nd row scales the content x0.86 above the killer card (D9).
- **Presses**: locked tile → shake + "Sniper is locked: buy it in the Weapons screen for 3,000 coins"; SOON slot → shake
  + "Ability 2 is coming soon"; arrow at the end → shake. Clicks count 0.2 s after the open; a list a pick left takes no
  more clicks.
- **Today's controller** (before ls-flow's V3 rules) can drive it: a v1 state draws owned tiles only (no Random) and
  `OnPick` gets the v1 index (spec-tested). `:Quick` (keys 1-4 there) redraws the slots; `:Save` / `:Saved` are no-ops.
- **Pictures** (D18): uploaded renders (Equip v2's), each sized so its content fills the mock-up's box (guns 122 % x 70 %
  tilted −18°, grenade 60 % x 80 %, abilities 80 % x 76 %): measured content AK 0.969 x 0.554, Burst 0.965 x 0.723,
  Shotgun 0.969 x 0.661, Sniper 0.961 x 0.489, Pistol 0.938 x 0.964, Grenade 0.461 x 0.964, RPG 0.965 x 0.554 of the
  image (`EquipViewV3.PictureSize`); a skinned gun uses WeaponModels 3D in the plain box.

## Checks

- **Specs** (`Filter = "Equip"`): **119 passed, 0 failed, 0 skipped** (EquipCore, EquipView, EquipDraft, EquipViewV2 and
  the new EquipViewV3: 18/18). The V3 spec covers: template contract + buttons + Version + no Save / cards; anchors and C1;
  phone attrs; dispatcher V3 / V2 / V1; open (tiles, locks, prices, keys, names, check, centring, rows, stroke); a pick
  (flight, splat colour = tier ink, drips, ring, pass tag, glide); the category turn (melt, heading, rows); the last
  ability (SOON passes, All-set time = 0.85 s exactly, dim); Went / Category; join vs respawn + every button through
  `UiFx.Activate` (calls `Spawn, Back, Category 2, Slot 3, Pick k`, toasts); a v1 state; the D9 fit (6 items → 0.86);
  phones; Close + Destroy (no runtime leftovers); ItemRarity tiers; EquipMotion curves.
- **Smoke test** (`smoke_v3.lua`, a clone in ServerStorage): the full join walk, readyIn 0.850, toasts, arrow call,
  0 leftovers.
- **Edit-mode stills** (`captures/`, Studio drawing): 01 open, 02 landing splat, 03 category turn (melt + splash), 04
  abilities (X / Z, SOON), 05 all set (SOON pass tags, dim, SPAWN punch), 06 locked toast, 07 respawn, 08 phone, 09
  stroke glide + pass tag, 10 hover; 00 = the first try (before the fixes below).
- **Fixed on the way**: `TextWrapped = false` set after `TextScaled = true` turned TextScaled off on every native label
  (8 px text); a view field `self.Category` hid the `:Category()` method ("attempt to call a number value": the known
  field-named-like-a-method trap; renamed `ShownCategory`); one picture box made the Pistol huge (renders have different
  margins → per-item sizes); tile button connections now live and die with their tile.

## For the lead

1. **Swap**: rename the live `EquipScreen` → `Drafts.EquipScreen_V2`, then `Drafts.EquipScreen_V3` → `UI.EquipScreen`
   (same name: Keys / ScreenPolicy / counts unchanged; the V2 spec finds its template in Drafts). Nothing else.
2. **ls-flow's controller** must treat `view.Design == "V3"` like V2 (draft mode) for locked tiles / auto-save / NoRandom;
   until then the screen still works on the v1 path (owned tiles only).
3. **Full suite** after the swap (UIKit counts, the V2 / V1 specs on parked templates).
4. **Playtest checks**: join (lobby SPAWN → blur 14, "Map: <name>", stroke on the first slot with a choice, picks land
   with rarity splats, a pass tag, the turn, Ability pick → All set → auto-deploy ≈ 1.45 s after the last pick; SPAWN /
   F any time; Back); a death (lands at +0.55 s above the killer card, no SPAWN / hint / Back, change a gun and an
   ability, RESPAWN NOW, the timer lock); Q / E and the arrows; number keys; a locked tile and a SOON slot (toasts); a
   gun on a skin (3D render in the slot); a phone size (< 500 px tall: bigger slots / tiles, no hint); a 4K window (text
   sizes: the Scaler is stripped by UiScreens); gamepad (selection lands on the first unlocked tile; the stroke and
   UiFx's ring look different); the Epic / Legendary shine and sparkles.
5. **Lessons for the go-live skill's gotchas** (not written by me): the TextWrapped / TextScaled order; per-item picture
   boxes for renders with different margins (measure the content bbox).

## Rollback

`rollback.lua` (lead) puts the v2 template back as `EquipScreen`: the dispatcher picks V2 by its Version; no code change.
The V3 code can stay (nothing requires it unless a LoadoutSelect template is bound).

## Not done / notes

- The landing splat uses InkSplat's white splat art tinted + a native gloss ellipse (no new slime art); drips are
  rounded frames with a shading gradient.
- The footer does not move with the list (SPAWN stays where the user drew it, y 842).
- The SOON abilities reuse the lobby's Soon1 / Soon2 pictures (91607049072825 / 77976707559129); the Rain Cloud picture
  resembles Ink Tempest's (MAP.md I.10).
- No gamepad focus ring of our own (UiFx's selection ring is used; it is thinner than the 6 px stroke).
- Studio verification only (Edit mode, a manual clock); live timing, sound cues and the controller's half are the lead's
  playtest.
