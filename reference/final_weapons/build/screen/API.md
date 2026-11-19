# wf-screen API (FinalWeapons binder, model, motion) — for wf-specs, wf-layout and the lead

2026-11-04, wf-screen. Three new ModuleScripts under
`StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController`:
`Screens.WeaponsScreenFinal`, `WeaponsFinalModel`, `WeaponsMotion`. Data shapes below are what the specs may read;
anything not listed is private and may change.

Shapes follow wf-specs' guess of 2026-11-04 (argument order `(id, data, ctx, extra?)` everywhere in the model).

## WeaponsFinalModel (pure: plain tables in, plain tables out; no instances)

`ctx` = LobbyController's Weapons ctx (Catalog, Skins, Weapons, Stats, WeaponStats, Passives, Rarity, Crates, Bundles,
SpecialConfig). `data` = ProfileAdapter.LobbyData (Coins, Owned, Loadouts, Selected, Passives, Seen, WeaponKills,
SkinByGun). `loadout` = the selected loadout (optional everywhere; default `data.Loadouts[data.Selected]`).

| Field / function | Returns |
|---|---|
| `Tabs` | `{ "Primary", "Secondary", "Utility", "Ability" }` |
| `TabLabels` | `{ "PRIMARY", "SECONDARY", "UTILITY", "ABILITY" }` |
| `Rarities` | `{ "Common", "Uncommon", "Rare", "Epic", "Legendary" }` (no Mythic, D4) |
| `Colors` | `{ [rarity or "Soon"] = { Plate: Color3, Face: Color3 } }` — the frame's five (= ItemRarity tiers): Common 4D4D4D / E9E9E9, Uncommon 44BE5A / 01F511, Rare 4467BE / 0192F5, Epic 7844BE / BC01F5, Legendary C58C3C / F58F01; Soon 3A3A3A / 5B5B5B |
| `colors(rarity?)` | `(plate: Color3, face: Color3)`; unknown / nil → Common |
| `Stars` | `{ Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5 }` (Rarity.lua's) |
| `level(kills)` | `math.min(50, 1 + math.floor(kills / 5))` (D6); nil / negative kills → 1 |
| `levelText(kills)` | `"Lvl: N"` |
| `MaxLevel` | 50 |
| `tabOf(id, ctx)` | 1..4 or nil |
| `items(tab, data, ctx, loadout?)` | `{ Item }`, the tab's items: owned first, then price, then rarity (Common → Legendary), then today's order; Ability = TidalSlam, InkTempest, then Soon1, Soon2 |
| `item(id, data, ctx, loadout?)` | one `Item` |
| `stats(id, data, ctx)` | `{ StatRow } ×6` (see below; passives that are on change the numbers, as today's card) |
| `skins(id, data, ctx, loadout?)` | `{ Skin }` in today's order: Default, owned (rarest first), locked (rarest first); `{}` when the item has no skins (only Default, the grenade, abilities, SOON) |
| `wornSkin(id, data, ctx, loadout?)` | skin id (`"Default"` when none) — `WeaponsMinModel.wornSkin` |
| `passives(id, data, ctx)` | `{ Passive } ×3` or `{}` |
| `side(id, data, ctx, view?)` | `{ Buy: boolean, Skins: boolean, Passives: boolean }`; view `"Guns"` (default) or `"Skins"` (then only Skins = true, labelled ALL GUNS) |
| `kills(id, data)` | number |
| `price(id, ctx)` | number (0 = not for sale / starter) |
| `need(id, data, ctx)` | coins still missing for a locked item (0 = affordable) |
| `toast(kind, info?)` | `string` (see kinds below) |
| `sourceText(source)` | `"KOI CRATE"`, `"TEST BUNDLE"`, `""` — the locked skin card's line |
| `AbilityKey` | `"X"` (D21, KeyBinds) |
| `abilityCooldown(id, ctx)` | seconds from `SpecialConfig.Specials.<Id>.Cooldown` (20 / 16), nil for others |
| `DefaultSkin` | `"Default"` |

`Item = { Id, Name, Rarity ("Common".."Legendary", nil for SOON), Kind ("Gun" | "Utility" | "Ability" | "Soon"),
Owned, Locked (not owned, not SOON), Soon, Price, Kills, Lvl (number), LvlText ("Lvl: 40" / "SOON"), InLoadout }`

`StatRow = { Label ("DAMAGE PER SECOND"), Short ("DPS"), Value ("340" / "21×8" / "AUTO" / "0.95s" / "20s" / "–") }`

| Kind | Labels (Short) | Example values |
|---|---|---|
| Gun | DAMAGE PER SECOND (DPS) · DAMAGE · HEADSHOT DAMAGE (HEADSHOT) · FIRE RATE · RPM (RPM) · RANGE · STUDS (RANGE) · FIRE MODE (MODE) | AK 340 / 34 / 60 / 600 / 64 / AUTO; Shotgun 373.3 / 21×8 / 25×8 / 133 / 36 / PUMP |
| Gun with a cooldown (RPG, D21) | DPS = sustained (damage ÷ max(Cooldown, FireInterval)); row 4 = COOLDOWN (COOLDOWN) | 17.5 / 140 / 140 / 8s / 98 / ROCKET |
| Utility (grenade) | MAX DAMAGE (DAMAGE) · BLAST RADIUS (RADIUS) · INK COST (INK) · THROW SPEED (SPEED) · FUSE · TYPE | 140 / 12 / 50 / 72 / 0.95s / THROW |
| Ability | MAX DAMAGE or DAMAGE · AREA · STUDS (AREA) · LASTS · COOLDOWN · EFFECT · KEY | Tidal Slam 220 / 16 / INSTANT / 20s / SLAM / X; Ink Tempest 76/s / 13.6 / 6.5s / 16s / STORM / X |
| Soon | the Ability labels | "–" ×6 |

`Skin = { SkinId, Name, Rarity, Stars (1-5; nil for Default), Owned, Worn, Source = { Kind, Name }, SourceText }`

`Passive = { Id, Name, Text, Detail, Need (10 / 50 / 150), Have, Unlocked, On }`

Toast kinds: `"Bought" { Name }` → `"INK SNIPER IS YOURS · pick it in your loadout when you join a match"`;
`"Worn" { Name, SkinName }` → `"Ink AK now wears Koi Pond"`; `"Soon"` → `"Rain Cloud and Splash are on their way"`;
`"Poor" { Need }` → `"Not enough coins"` (the line under BUY); `"Source" { Source }` → `"Drops from the Koi Crate"`;
`"BuyFirst" { Name }`; `"PassiveOn" / "PassiveOff" { Name, Detail }`; `"PassiveLocked" { Name, Need }`; `"PassiveFull"`;
`"CoinsSoon"` → `"Buying coins - coming soon"`; `"GemsSoon"` → `"Gems - coming soon"`.

## WeaponsMotion (PLAN §5 as data + helpers; no connections, nothing runs by itself)

- `WeaponsMotion.T.<Moment>.<Part> = { Time, Style, Dir, Delay?, Stagger?, From?, To?, Peak? }` (seconds,
  Enum.EasingStyle / EasingDirection names). Moments: `Open` (M1), `Tab` (M2), `Hover` (M3), `Press` (M4), `Select` (M5),
  `Side` (M6), `Buy` (M7), `Passives` (M8), `Skins` (M9), `Scroll` (M10), `Test` (M11), `Close` (M12), `Focus` (M13),
  `Toast`, `Ink`.
- Switches (nil counts as on): `InkFx = true`, `Textures = true`, `CornerSplats = true`, `RaritySheen = true`,
  `TestSplat = "Select"` (or `"Rest"`), `ClickSplatSide = "Left"`, `SelectSplat = "Click"`.
- `WeaponsMotion.Ink = { Size = 0.6, TimeScale = InkSplat.TimeScale (4) }`.
- `WeaponsMotion.Card = { Rest = {...}, Sel = {...} }`: the card's inner boxes in card px (the preview's REST / SEL).
- `WeaponsMotion.C`: the design's colours (Tab 171513, Red FF3D5E, Ribbon EF4A6B, Panel 151515, Tag 232323, Name 3ADCD8,
  Green 49F365, Gold FCC604, Blue 2E95FA, White, Dark 151515, Grey 9A9A9A).
- Helpers: `info(spec, delay?) -> TweenInfo`, `tween(obj, spec, goal, delay?) -> Tween` (TweenService, played),
  `ease(spec, alpha) -> number`, `at(spec, elapsed, index?) -> 0..1`, `bump(q) -> sin(pi q)`.
- `WeaponsMotion.clock() -> Clock`: the binder's own Step-driven animation clock (deterministic; runs while Studio
  isn't drawing): `clock:val(v) -> Value` (`:to(target, spec | seconds, delay?, style?, dir?)`, `:set(v)`, `.V`,
  `:rest()` = the value it is heading to), `clock:after(seconds, fn)`, `clock:each(fn)`, `clock:Step(dt)`,
  `clock:Busy() -> boolean`, `clock:Clear()`, `clock.T`.
- `WeaponsMotion.ink(layer, clock) -> Ink` (the game's `Client.UI.InkSplat` kit at Size 0.6): `:Land(splatImage, color?,
  drops?)`, `:Click(splatImage, color, drops, hold)` (I3: lands, holds, dries 0.20), `:Dry(splatImage, seconds?)`,
  `:Spray(guiObjectOrPoint, n, color, radius?)`, `:Close()`, `:Step()`, `:Count()`, `:Destroy()`.

## WeaponsScreenFinal (the binder)

`WeaponsScreenFinal.Design = "Final"`; `WeaponsScreenFinal.refs(final) -> { [string]: any }` (every template part by
role; keys below); `WeaponsScreenFinal.new(gui, ctx, actions) -> binder` (needs `gui.Final`; hides `gui.Minimal` and
`gui.Screen` while bound, shows them again on Destroy).

Binder API = `WeaponsScreenMin`'s: `:Refresh(view)`, `:PlayIntro()`, `:SetCategory(name)`, `:CycleTab(dir)`,
`:Select(itemId, skinId?)`, `:GetSelection() -> (itemId?, skinId?)`, `:SetCurrency(coins, gems?)`, `:Step(dt)`,
`:Notice(text, kind?)`, `:SetInkColor(color)`, `:HandleBack() -> boolean`, `:GetDefault() -> GuiObject?`,
`:Inspect()`, `:Destroy()`, fields `.Preview` (the centre WeaponPreview or nil), `.Design = "Final"`, `.Gui`.

- `HandleBack()`: PASSIVES open → closes it, true; SKINS view → back to the guns, true; otherwise it starts the M12 close
  (cards fold bottom-first, then everything fades) and returns **true**, and the binder calls `actions.Back()` itself when
  the fold ends (≈ 0.12 s + 0.02 s per card + 0.22 s; stepping 1 s of time finishes it). A close already running → true;
  after the close (State "Closed") → false. (So Backspace / B / BACK all play M12, PLAN §5.) BACK presses do the same.
- Every motion runs on the binder's own clock, advanced only by `binder:Step(dt)`. One call advances at most 0.25 s
  (a hitch never skips a motion), so specs step in small slices, e.g. 100 × `Step(0.05)` = 5 s finishes whatever is
  playing. (`WeaponsMotion.clock():Step(dt)` itself has no cap.)
- Buy is one press (D8): the binder calls `actions.Buy(entry)` twice in a row (ShopModel's Confirm then Pending), entry
  `{ ItemId, SkinId = "Default", Group = "ForSale", Owned = false, Price }`. Not enough coins: no call, the deny plays.

Test hooks:
- `binder:_press(name) -> boolean` — names: `"Back"`, `"Test"`, `"Skins"` (also ALL GUNS in the skins view),
  `"Passives"`, `"Buy"`, `"CoinsPlus"`, `"GemsPlus"`, `"Passive1"`..`"Passive3"`, tabs `"Primary"`, `"Secondary"`,
  `"Utility"`, `"Ability"` (also `"Tab1"`..`"Tab4"`). false = no such button or it is hidden right now.
- `binder:_pick(key) -> boolean` — the guns view: an item id of the open tab (a press on the card: select; on the
  selected owned gun with skins it opens SKINS, as the click does); the SKINS view: a skin id (wear it if owned, else
  show it with its source).
- `binder:_hover(name, on)` (`"Card:<id>"`, `"Test"`, `"Back"`, …) and `binder:_mode(mode?)` (force a layout mode:
  `"Desktop" | "Wide" | "Console" | "Tablet" | "Phone"`; nil = back to the real one).

`binder:Inspect()` →
```
{ Design = "Final", Mode, Tab ("Primary".."Ability"), View ("Guns" | "Skins"), Item, Skin (the selected skin in
  SKINS, else the item's worn skin), Title ("CUSTOMIZATION" / "INK AK SKINS"), Name ("INK AK"), Kills ("196"),
  Cards = { { Id, Name, Rarity, Plate: Color3, Face: Color3, Selected, Locked, Owned, Soon, Lvl ("Lvl: 40" | "SOON" |
    "DEFAULT" | ""), Stars (number?), Worn (skins view), Price ("2,000" | source text | "") } } in grid order,
  Side = { Buy, Skins, Passives } (shown now), SkinsLabel ("SKINS" | "ALL GUNS"), BuyText ("2,000"),
  PassivesOpen, Passives = { { Id, Name, On, Unlocked } },
  Stats = { { Label, Value } ×6 } (the values they head to), Message ("Not enough coins" while it shows, else ""),
  Toast (the toast's text while it shows, else ""), Coins ("3,620"), Gems ("0"), Focus (the ring's target name or
  nil), Glyphs (boolean), TestSplat (boolean), Open (the intro has played and no close since), State ("Shown" |
  "Opening" | "Closing" | "Closed"), Busy (motion still playing), Ink = { Droplets, Splats, Fade }, Scroll, ScrollMax,
  Selected (index), Layout (WeaponsFinalLayout found), Stage = LoadoutStage:Inspect() }
```

Card part boxes come from the template itself (Card2 = rest, Card1 = the Selected look at slot + (−11, 0), Card3's Lock),
so a re-import that moves a part inside a card needs no code change. Layout: the binder calls
`WeaponsFinalLayout.apply(final, mode)` on bind / resize / input change and uses the returned plan (`Canvas`, `Grid`,
`Boxes.Toast`, `Boxes.Passives`, `ShortLabels`) plus `tabSplat` / `testSplat` / `cornerSplatsOf` / `glyphs` /
`glyphSize`; without the module it falls back to the PC board numbers.

`refs(final)` keys: `Final, Background, Board, Title, Tabs, Tab = { [1..4] = { Button, Label, Texture?, Splat? } },
Grid, Fade?, SplatsBehind?, Splat = { TR?, BR?, BL? }, Cards = { Card1..Card4 }, ItemName, Kills, KillsPanel?,
KillsCaption?, KillsCount, Stage, Test, TestSplat?, TestTexture?, TestLabel, Side, Skins, SkinsLabel, Passives,
PassivesLabel, Buy, BuyCoin?, BuyLabel, Message, Stats, BorderSplat?, PanelLeft, PanelRight, Stat = { [1..6] = { Frame,
Ribbon, Label, Value } }, Coins = { Frame, Holder?, Icon?, Amount, Plus? }, Gems = { … }, Back, BackLabel`.

## Notes for the lead

- The binder never edits LobbyController. It calls `actions.Back()` itself after the M12 close motion (≈ 0.40 s) for
  BACK, Backspace and B (HandleBack returns true and starts the close).
- A purchase: the profile Refresh that shows the item owned plays the unlock (lock pops, 8 drops, side buttons swap);
  the controller's `Notice("<Name> unlocked! …", "Good")` becomes the plan's toast (Bought).
