# LoadoutSelect v2 — build record (2026-10-27)

**Request (user, 2026-10-27):** "Studio is open, go with the recommendations and make it live 1. make sure to import it
from figma first into studio 2. Make sure its scaled for all devices Mobile, Console, and PC", then mid-build "open
multiple chats/worktrees to speed this up". Plan: `../PLAN.md` (every ★ pick, D1-D15). Contract for the parallel
sessions: `CONTRACT.md`.

## Who built what

| Piece | Session | Record |
|---|---|---|
| Figma import `Drafts.EquipScreen_LoadoutSelectNewImport` (61 parts, 0.00 px at 11 sizes) + the card kit uploads | lead | `../../loadout_select_v2_figma_export/README.md` |
| Runtime template `Drafts.EquipScreen_V4` (`template_v4.lua`) | lead | below |
| Binder `EquipController.EquipViewV4` | lead | below |
| Dispatcher V4 detection + controller V4 rules (D7 timing, D13 Q / E) | ls2-flow | `flow/CHANGES.md` |
| `Tests.Equip.EquipViewV4.spec`, `EquipViewV3.spec` retarget | ls2-specs | `specs/CHANGES.md` |
| Swap, suites, playtest, records | lead | below |

## Template `Drafts.EquipScreen_V4` (Version "LoadoutSelectNew")

Built by `template_v4.lua` (10704 bytes, checksum 860195420) from a clone of the import: 48 GuiObjects, every anchor
0.5, the live EquipScreen's ScreenGui settings, the import's Scaler.

    Screen > Board (16:9) > Content (+ UIScale "Phone": x1.25 on phones, D12)
      Header { Bar, Label }        Slots { Slot1-4 { Base, Render } }        Stroke
      List (cards laid out at runtime)        Toast { Bar, Label }
      Templates (hidden) > Card { Body { Bottom, Pattern, Lightning, Shine }, Sel { WhiteFrame, Fill, Bottom, Pattern,
                                  Lightning, Shine }, Render, Title { Shadow, Text }, Lock { Shade, Padlock, Price { Coin, Amount } } }

The card art is white kit pictures recoloured by UIGradients, so one card serves every rarity (D3; the palettes are
`EquipViewV4.Looks`, read from the user's five cards).

## Binder `EquipController.EquipViewV4`

Same API as EquipViewV3 (CONTRACT "The view"). Pushed with `push_binder.json` (new: 44571 / 316526050), then
`push_binder2.json` (+ a background preload of the item pictures: **45107 / 3167029938**). Both "match, compiles".

Decisions as built (all ★):
- D1 one row of 4 slots; D2 the game's renders turned 25° (barrel up-right) on cards and in slots; D3 card colour =
  rarity; D4 no slime; D5 no key badges; D6 no hint / Back; D7 gone 0.3 s after the last pick (`:Picked` returns
  `now + 0.3`, `AutoDeployDelay = 0`); D8 one-item slots fill as the stroke passes; D9 locked cards kept (shade,
  padlock, coin price); D10 + D15 the Selected frame on the card you are on, else the slot's item; D11 x1.1 hover /
  x0.9 press; D12 phones x1.25; D13 Q / E step slots (controller, ls2-flow); D14 a new template beside today's.
- Motion: the screen appears 0.5 s after a join open (0.25 s after a death), the stroke pops x1.15 -> 1 in 0.12 s,
  pictures pop x0.85 -> 1 0.02 s apart, a filled slot's picture pops x1.15 -> 1, shakes are ±7 px for 0.32 s.

## Checks so far (lead)

- **Smoke test** (`smoke_v4.lua`, a ServerStorage clone driven like the controller): blank join hidden at 0, shown at
  0.6 s; stroke on Primary; cards AK / BURST RIFLE / SHOTGUN / SNIPER, Sniper locked "3,000"; a locked press toasts
  "Sniper is locked: buy it in the Weapons screen for 3,000 coins" with no pick; Incomplete toasts "Pick your primary
  first"; Burst Rifle fills slot 1 and the Pistol slot fills itself, stroke 1 -> 3 (Grenade / RPG) -> 4 (Tidal Slam /
  Ink Tempest); HoverTile(1) selects Tidal Slam; the last pick returns now + 0.3; a slot press calls OnSlot(1); phone
  x1.25; Close hides at once; Destroy leaves 0 runtime instances; a respawn open shows the loadout with the slot's item
  (Burst Rifle) selected, appearing 0.25 s after the open.
- **Edit-mode preview** (`preview_v4.lua`): `captures/01_join_blank_hover_burst.jpg`, `02_picking_utility_toast.jpg`,
  `03_after_death_selected_locked.jpg`, `04_after_death_phone_x125.jpg`. A first-time picture can arrive a beat late
  in a fresh Studio (the Grenade, Ink Tempest): fixed by the binder's preload.
- **Device check** (`device_probe_v4.lua`, the runtime screen with 4 cards and the toast at 11 sizes): nothing off
  screen at any size; phones (667×375, 734×372, 844×390) take x1.25: cards 54-56 px, slots 46-48 px (≥ 44 px taps);
  iPad 4:3 cards 67 px; console 720p 83 px; 1080p 125 px; 4K 250 px. Card titles are the design's small Fredoka 12:
  about 6 px tall on phones (colour and art carry the card there).
- **Swap dry run** (`dry/swap.lua` 1949 / 2013776424): "would move UI.EquipScreen -> Drafts.EquipScreen_V3;
  Drafts.EquipScreen_V4 -> UI.EquipScreen".

## The sessions (verified by the lead in Studio: every checksum below matched)

| Script | Was | Now | By |
|---|---|---|---|
| Controllers.EquipController | 55436 / 2232824957 | **58870 / 420663865** | ls2-flow |
| EquipController.EquipView (dispatcher) | 2741 / 3582773125 | **3717 / 1403906609** | ls2-flow |
| EquipController.EquipViewV4 | — | **45107 / 3167029938** | lead |
| Tests.Equip.EquipView.spec | 20787 / 4043673910 | **27227 / 1656166522** | ls2-flow |
| Tests.Equip.EquipControllerV4.spec | — | **6091 / 3053097245** | ls2-flow |
| Tests.Equip.EquipViewV4.spec | — | **55680 / 1537681448** (24 cases) | ls2-specs |
| Tests.Equip.EquipViewV3.spec | 34720 / 3902908779 | **35022 / 950985566** (retargeted) | ls2-specs |

- Controller: `drafting()` / `loadoutSelect()` include V4 (every V3 rule); D13 Q / E / LB / RB step the slots
  (`EquipController.slotStep`); D7 `autoDeployDelay()` takes the view's `AutoDeployDelay` (V4: 0) unless the module
  attribute is set (`EquipController.deployDelay`); `switchCategory` does nothing with V4. Details: `flow/CHANGES.md`.
- Dispatcher: Version "LoadoutSelectNew" (or `Screen.Board.Content.Templates.Card.Sel`) → V4; V3 / V2 / V1 unchanged.
- Specs: `specs/CHANGES.md` (the full case list).

## Swap (2026-10-27)

`swap.lua` (1950 / 2530776503; dry run `dry/swap.lua` first: ok): "moved UI.EquipScreen -> Drafts.EquipScreen_V3;
Drafts.EquipScreen_V4 -> UI.EquipScreen". The dispatcher names the live screen "V4" and the parked one "V3".

## Tests

- Before the swap: `Equip` **173 / 0 / 0** (baseline before any change: 135 / 0 / 0).
- After the swap: `Equip` **173 / 0 / 0** (the V4 spec on the live screen, the V3 spec on the parked one); `UIKit`
  128 / 3 / 1 and `Lobby` 575 / 3 / 1: the known real-time tween specs (UiFx Button ×2, UiFxOoze, LobbyDrips,
  LobbySpawnShine ×2) while Studio wasn't drawing (a 0.05 s NumberValue tween probe read 0).
- Full suite after the swap: **6780 passed, 4 failed, 94 skipped** (202.5 s): LobbyDrips, LobbySpawnShine ×2 and the
  TestingMap validation, the known set. Nothing in Equip, UIKit contracts or Hud.

## Live playtest (2026-10-27, Studio in front at first: 14 fps)

- Bound at start: EquipController `Design = "V4"`, view `Design = "V4"`.
- Join (DevBridge `Preview Join`): shown 0.57 s after the open (0.5 s by design), the stroke on Primary, four empty
  slots, cards AK / Burst Rifle / Shotgun / Sniper (`captures/05_live_join_blank.jpg`).
- A **real mouse hover** over Burst Rifle: the Selected frame at x1.1 (`06_live_join_mouse_hover.jpg`). A **real
  click** picked it: slot 1 Burst Rifle, the Pistol filled itself, the stroke on Utility with Grenade / RPG.
- **Q / E** (DevBridge `Key`): E 3 → 4, Q 4 → 3, Q 3 → 1 (the one-item Secondary passed), E 1 → 3.
- Real clicks on RPG and Ink Tempest: all four slots filled, Ready, and the screen gone at once (a preview never deploys).
- **Real lobby join** (LobbyScreen `SpawnAction = "Deploy"`, LobbyController `Action Deploy`): the join opened blank
  in 0.14 s (`07_live_lobby_join_opened.jpg`); the lobby's SPAWN again with nothing picked → toast "Pick your primary
  first", no deploy; picks by number keys; after the last pick **the screen was gone at 0.33 s and the player deployed
  at 1.21 s** (D7).
- **Deaths** (admin `kill`): the respawn screen opened 0.84 s after the death with the loadout in the slots and the
  slot's item selected (Burst Rifle). A respawn pick (key 1 on Primary) applied: the record came back with AK / Pistol /
  RPG / Tidal Slam. In the second and third deaths Studio had stopped drawing (captures timed out), so the death card
  never registered and the controller's existing hide rule kept the respawn screen hidden with its keys unbound (the
  same as V3 in a background Studio); E sent before the card showed was therefore ignored.
- Logs: no EquipController / EquipViewV4 errors on client or server. One test artifact: deploying inside an
  execute_luau call reset the camera type (known MCP behaviour).
- Studio test profile: loadout 1 now Burst Rifle / Pistol / RPG / Tidal Slam, then AK on Primary after the respawn
  pick; a few autosaves and match XP.

## After-death check on screen (2026-10-27, 23:25-23:29Z, user: "run the on-screen after-death check once Studio is free")

Studio in front and drawing (19 fps), the playtest lock taken after the GameplayHUD session released it and the
screen was unlocked.
- Joined through the lobby (number keys): deployed with Burst Rifle / Pistol / RPG / Ink Tempest.
- **Death 1:** the screen came up with its keys live **0.87 s after the death** (controller `Session.Hidden = false`),
  the loadout in the slots, the stroke on Primary, Burst Rifle selected; RespawnAt was +9.93 s. A real-handler **E**
  moved the stroke to Utility (Grenade / RPG, the RPG selected), **key 1** picked the Grenade at +8.30 s, and the
  player respawned with **Burst Rifle / Pistol / Grenade / Ink Tempest**.
- **Death 2:** `captures/08_live_after_death_over_death_card.jpg`: the screen over the DeathScreenFinal card
  ("Splatted!", SPAWN [SPACE] with its countdown, LOBBY [L]), header "Map: Testing Map" (the next round), the stroke on
  Utility, the Grenade card in the Selected frame, RPG beside it.
- Play was stopped at 23:28:45Z from outside this session before the second death's timing log came back, so the lock
  moment itself was not re-measured (the controller's rule is unchanged: RespawnAt − 1.4, 8.63 s on 10-17; the pick
  at +8.30 s, just before it, applied).
- **Seen, not changed:** a "● Splatted you" pill over the slot row. Traced the same day: it is the **admin command
  bar's result pill** (`AdminController.PanelView` feed: green / red dot, top-centre under the `\` bar), the answer to
  the admin `kill` used for the test death (`AdminService.Commands.kill`: `ctx.Ok("Splatted %s", ...)`). Only an admin
  who just ran a command sees it, for a few seconds; a normal death shows no such pill. Left as it is (admin tool).

## Not seen live / open
- A locked card live: the Studio profile owns every item; covered by the specs and the Edit preview (`01`, `03`).
- A phone and a gamepad on real devices: covered by the device check (11 sizes, x1.25 on phones) and the specs (pad
  SelectionGained / Lost, FirstSelectable).
- The prematch (matchmaking) open: unchanged controller path (blank slots), not run today.

## Rollback

Run `rollback.lua` (1951 / 725490068) through serve.py: `UI.EquipScreen` → `Drafts.EquipScreen_V4`,
`Drafts.EquipScreen_V3` → `UI.EquipScreen`. The dispatcher then binds V3, and every V4 rule in the controller switches
off with it (gated on `view.Design == "V4"`). No code change.
