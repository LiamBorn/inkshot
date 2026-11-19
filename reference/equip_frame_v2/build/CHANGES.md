# Equip frame v2: LIVE in WIP (2026-10-14)

The request: "Lets make this live, Make sure to use the skill to import this UI from figma to Roblox Studio under the
WIP place owned by Night X Liam. Then look at the plan and make sure to implement this, be sure to replace the current
one with this one." This builds `../PLAN.md` with every decision on its recommendation (D1-D12 ★). Also from the user:
"Make sure to include this background in the saved loadouts", so the dark cards stay and C11 is reverted. Work was
split over helper agents A (model + sender), B (template + phone + swap scripts) and C (renders), plus this session
(server, binder, dispatcher, controller, specs, swap).

## What is live

`StarterGui.UI.EquipScreen` is now the Figma design (Figma 840:146 "EquipScreen v2 · Import", drawn from frames
835:146 / 836:149):
- imported with the figma-roblox-ui-import skill (`../../equip_v2_figma_export/README.md`);
- made the runtime template by `helperB/template_v2.lua`;
- gui attribute `Version = "EquipV2"`.

The previous temp template is parked as `StarterGui.UI.Drafts.EquipScreen_Temp` (`Design = "EquipV1"`). The screen
name, its ScreenPolicy rule (Popup, no OpenWipe) and the screen count (21) are unchanged.

| Decision | Built |
|---|---|
| D1 A: drawn in Figma | v2 frames + a states sheet in section 834:146; imported with the skill |
| D2 A: a pick changes this life only | picks change the SLOTS (`EquipModel.d*`). The highlighted card shows EDITED while they differ. SAVE LOADOUT (button, S, pad Y) writes the slots into that card (RequestSaveLoadout at once). At the lock the slots go to the server for the next spawn: new remote `RequestEquipLoadout`, `Inventory.EquipNextSpawn`, `GetSpawnLoadout`. Never saved unless you press Save. |
| D3 A: edits kept | `EquipController.sessionDraft`: the next life opens with the same slots and EDITED. Forgotten when the match leaves Playing / FinalPhase. The server's pending slots clear at the same moment (`InventoryService` ClearPending). |
| D4 A: price tiers | tile faces Common (starters) / Uncommon (Burst Rifle) / Rare (Shotgun, Tidal Slam) / Epic (Sniper, Tempest) / Legendary (RPG): `EquipViewV2.Tiers` |
| D5 A: short names | "AK", "Burst Rifle", "Shotgun", "Sniper", "Pistol", "Grenade", "RPG", "Tidal Slam", "Tempest", "Random" (the leading "Ink " dropped) |
| D6 A: not owned = locked + price | every non-hidden item of the category shows. Not owned = dimmed picture, padlock, coin price ("2,000"); a press gives a no-punch + error sound and never picks |
| D7 A: Random saved, server rolls | profile v11: `Loadouts[i].Random = { [slot] = true }`. The server rolls among the owned items at each spawn (`Arsenal.rolled`, one roll per spawn, `RollWindow` 2 s). The client never rolls in v2. |
| D8 A: ¼-speed entrances, full-speed feedback | EquipMotion curves (v1's), size-based (no second UIScale next to UiFx's) |
| D9 A: a card click only loads | no auto respawn; then Space / F / RESPAWN NOW as before |
| D10 A: 3D renders | uploaded Figma renders for default skins; a WeaponModels 3D render for a gun on a non-default skin |
| D11 A: badges 1-4 | from the Figma |
| D12 A: gold Spawn button | from the Figma |

Motion: everything from `EquipMotion`:
- **Entrance:** the pill, slots, cards, card ring, tiles and buttons splat in at ¼ speed.
- **Hover:** ×1.1 + lift + ring.
- **Press:** a press punch.
- **Pick:** the picture flies tile → slot, the slot lands (ink ring + droplets), and the ring and its tab slide on.
- **Row change:** old tiles dry, new ones splat in. The ONLY ONE OWNED tag appears under passed slots.
- **READY:** the ring leaves, tiles dim to 62 % and the slots punch.
- **Card load:** the card ring slides over, the card's 4 pictures deal into the slots, and each slot flips.
- **Save:** 4 pictures fly into the card, the ring flashes green, SAVED! stamps.
- **Edited:** the EDITED tag pops, and Save Loadout breathes while edited.
- **Shine:** one sweep per tile.
- **Phones:** below 500 px tall, the template's Touch* layouts (helper B).

## Code (checksum = (h*31+byte) % 2^32)

### Client: `StarterPlayerScripts.Client.Controllers.EquipController` and children

| Module | Bytes | Checksum | What |
|---|---|---|---|
| `EquipController` | 39069 | 2608633030 | was 30788 / 708050544. Adds draft mode when `view.Design == "V2"`:<br>• `draftState` (All items, Prices, `repairSlots`);<br>• onPick / onQuick / onSave;<br>• the lock sends `Equip` + `Flush`;<br>• `sessionDraft`;<br>• refused save / equip resets;<br>• header "Map: <map>";<br>• S / pad Y = Save;<br>• DevBridge "Save";<br>• Inspect `Design` / `Draft` / `Edited` / `SessionDraft`.<br>V1 paths unchanged. |
| `EquipView` | 1860 | 3625805449 | NEW dispatcher: Version "EquipV2" or `Screen.Board.QuickLoadouts.CardRing` → V2, else V1 |
| `EquipViewV2` | 55639 | 3589925455 | NEW binder: same API as V1 plus `:Save`, `:Refused`, `:HoverTile`, `.Design`, `.ForcePhone` (specs) |
| `EquipViewV1` | 46320 | 4159698196 | the previous `EquipView`, renamed, source unchanged |
| `EquipModel` | 22595 | 460953035 | helper A. Was 9020 / 2715604612. Appended the draft section: `draft`, `dChoices`, `dCurrent`, `dPick`, `dEdited`, `dQuick`, `dSave`, `dSavePayload`, `dEquipPayload`, `dLock`, `dReset`, `dSession`, `copyDraftLoadout`. |
| `EquipSender` | 5881 | 1911824439 | helper A. Was 4160 / 3629143436. Adds `:Equip` (latest only) and `:SaveNow`; limit RequestEquipLoadout 4 / 1 per s; order select → equip → saves. |
| `LobbyController.ProfileAdapter` | 16465 | 2893615475 | `readLoadout` passes a card's Random flags |

### Server / shared

| Module | Bytes | Checksum | What |
|---|---|---|---|
| `Shared.Networking.Remotes` | 12334 | 3314370831 | + `RequestEquipLoadout` (c2s, InventoryService, burst 4, 1/s) |
| `Shared.Networking.RequestSchemas` | 5480 | 4161326851 | + `RequestEquipLoadout` validator; `RequestSaveLoadout` takes `Random` |
| `Shared.Types.Net` / `Types.Player` | 19034 / 7560 | 2180977728 / 281172956 | `EquipLoadoutRequest`; `Random?` on loadouts |
| `InventoryService.Arsenal` | 21928 | 4145338034 | `Random` parsed / compared / copied / repaired. New `Arsenal.rolled` rolls among owned items in arsenal order; it resets the skin when the item changes. |
| `InventoryService.Inventory` | 38370 | 3308081842 | pending slots + rolls:<br>• `EquipNextSpawn`, `ClearPending`, `HasPending`, `GetSpawnLoadout`, `HandleEquipLoadoutRequest`;<br>• `SaveLoadout` stores Random;<br>• `SelectLoadout` drops the pending slots only when the index CHANGES. The lobby's RequestDeploy re-selects the same card right after the join frame sent its slots. |
| `InventoryService` | 14468 | 4046697063 | registers RequestEquipLoadout; ClearPending when the match leaves Playing / FinalPhase; `GetSpawnLoadout` |
| `WeaponService` | 86753 | 2619043811 (as pushed) | `spawnSlots` uses `InventoryService.GetSpawnLoadout` in equipInitial + onCharacterSpawned. The Admin Dashboard session edited it afterwards (98348 / 1276536998 live at the swap). |
| `DataService.ProfileSchema` | 64858 | 1362823203 | `Random` on LoadoutData: reconcile keeps valid flags, validate allows a non-empty map of slot keys |
| `DataService.Migrations` | 24005 | 532564832 | CurrentVersion 11; `v10ToV11` |

### Specs

| Spec | Bytes | Checksum | Change |
|---|---|---|---|
| `Tests.Equip.EquipViewV2.spec` | 23262 | 1054328068 | NEW, 12 tests: template contract / anchors / tier faces / phone attrs, dispatcher, open + locked prices, pick → EDITED, Save, card load + Random dice, pictures (skinned = 3D), respawn vs join layout, phone layout, close + Destroy |
| `Tests.Equip.EquipView.spec` | 20787 | 4043673910 | was 20276 / 3402045858. Now binds `EquipViewV1` to `Drafts.EquipScreen_Temp` (the rollback design). |
| `Tests.Equip.EquipDraft.spec` | 25742 | 1138265751 | NEW (helper A), 27 tests |
| `Tests.Data.EquipLoadout.spec` | 11654 | 2954252980 | NEW, 11 tests (incl. "re-selecting the selected loadout keeps the slots") |
| `Tests.Data.Fixtures.ProfileV11` | 623 | 888141879 | NEW golden profile |
| `Tests.Data.Migrations.spec` | 62153 | 3610527067 | v10 → v11 |
| `Tests.Data.ProfileSchema.spec` / `RecentMatches.spec` | 24353 / 11077 | 755554979 / 3730111961 | version 11 |
| `Tests.QA.Integration.RemoteFuzz.spec` | 22843 | 4058066956 | + RequestEquipLoadout template |
| `Tests.UIKit.Contracts.spec` | 16288 | 206787921 | + RequestEquipLoadout; 13 requests |

Local copies:
- `code/` (client, `code/server`, `code/client`, `code/specs`), `helperA/code/`, `helperB/`;
- the sources before the change are in `pull/` + `before/`.

Push scripts: `push_server.json`, `push_client.json`, `push_fix.json`, `push_specs.json` (gen_push, checksum-verified both ways).

## Template (`helperB/template_v2.lua`, 10422 / 2147955858)

A clone of `Drafts.EquipScreen_Import`:
- 220 GuiObjects, names and classes one-for-one;
- `Version = "EquipV2"`, `Note`, `TouchNote`;
- Touch* phone attributes on the 13 parts that move;
- `Choices.TouchSpacing = 184.6`;
- 0 anchors off 0.5, 0.5.

The phone probe (`helperB/phone_probe.lua`) PASSES on an iPhone SE 667×375: no overlaps, nothing reaches the death
card, hit areas ≥ 44 px via UiFx.

### Template contract (what EquipViewV2 reads)

- `Screen.Board`: Header.Label, Slot1-4 {Render, ItemName}, Outline, Tab.Label, SaveBtn {Label, Target.Number},
  SpawnBtn, BackBtn, SkipTag.Label.
- `Choices.Tile1.Render` (the dice box) and `Choices.Tile2` {Face, Render, ItemName, Dim, Lock, Price{Coin, Amount},
  Ring, Check}: the runtime tile.
- `QuickLoadouts.Loadout1-4` {Item1-4{Render, ItemName}, Edited, Saved}, `QuickLoadouts.CardRing`.
- `Looks.Tier{Common, Uncommon, Rare, Epic, Legendary}`.

The binder errors with "EquipScreen (V2): missing …" when a part is renamed.

## Tests

- Edit smoke test (`smoke_v2.lua`), every flow:
  - opens on PRIMARY with Random / AK / Burst Rifle / Shotgun 2,000 (locked) / Sniper 3,000 (locked);
  - Burst Rifle skips Secondary and Utility (one owned each) and marks card 1 EDITED;
  - Save writes card 1; card 3 loads the dice;
  - join shows Spawn + Back;
  - Destroy leaves 0 runtime parts.
  - It found that `self.Quick` (the cards frame) hid the `:Quick` method. Fixed as `self.QuickFrame`.
- Filters after the swap: Equip 86 / 0; Data 410 / 0 / 2 skipped.
- UIKit 126 / 3 and Lobby 329 / 3. The 6 failures are tween-timed specs (UiFx hover scale, UiFxOoze, LobbyDrips,
  LobbySpawnShine) that fail while the Studio viewport doesn't draw (screen_capture timed out at the same time).
  UIKit was 129 / 0 earlier the same day with Studio drawing.
- Full suite: 5519 passed / 8 failed / 92 skipped (208 s). The Admin Dashboard session's run minutes later: 5520 / 7
  / 92, "the known tween-timing specs + TestingMap validation".
  - The re-run after the playtest (binder 55639) gave **5522 passed / 7 failed / 92 skipped (126 s)**: LobbyDrips,
    LobbySpawnShine ×2, UiFx ×2 and UiFxOoze (tween timing, Studio not drawing), plus Maps/TidewaterPlaza "TestingMap
    validates" (known). The first run's 8th failure did not come back.

## Verified

### Edit-mode visual check (helper C)

Studio's `screen_capture` timed out: the viewport didn't draw, and macOS screencapture has no permission. So helper C
dumped the real layout of a preview (AbsolutePosition / Size / images / texts) for 3 states and redrew it with the
Figma pictures (`captures/render_layout.py`). The renders:
- `captures/studio_v2_Respawn.png`, `studio_v2_Edited.png`, `studio_v2_Join.png`;
- `captures/compare_v2.jpg`: the renders next to Figma 835:146 / 836:149.

Every static part sits within 1.5 px of its Figma spot, the tiles are centred, and every text fits. Two findings were
fixed after the render (binder 53198 → 55639):
- Gun pictures in the slots / tiles were ~17 % small (card-shaped art under Fit). `EquipViewV2.CropInBig` now crops AK,
  Burst Rifle, Shotgun and RPG there.
- Save didn't brighten while EDITED. Its gradient now moves 30 % toward white.

The plan's other missing bits were added too: a −5° gun tilt on tile hover, and a white stripe across Save on a press.
After the fixes: `captures/studio_v2b_*.png` and `captures/compare_v2b.jpg`.

### Live playtest (2026-10-14, Studio in the background)

Viewport 1×1, 0 frames/s, 61 heartbeats/s, so the loading screen never finished and the lobby SPAWN stayed gated.
The join was therefore driven through EquipController DevBridge "Preview" Join plus RotationService DevBridge "Deploy"
(the same server deploy RequestDeploy runs).

The bind: `Design = V2`, `Bound = true`, header "Map: Testing Map".

Studio profile: card 1 = Sniper / Pistol / Grenade / Tempest; every primary owned.

| Step | Result |
|---|---|
| Join frame, picks Shotgun → RPG → Tidal Slam (no save) | Secondary skipped (Pistol only); card 1 EDITED. Lock sent `RequestEquipLoadout`. |
| Deploy with LoadoutIndex 1 (the lobby's re-select) | spawned with **Shotgun / Pistol / RPG / Tidal Slam** in 0.3 s; card 1 unchanged |
| Sea death 1 | frame opened **0.53 s** after the splat with the same unsaved slots + EDITED (D3 A). The timer lock sent them again; respawned with them. |
| Death 2: card 2 (Quick 2) | `RequestSelectLoadout`, no auto respawn (D9 A). Locked 1.30 s before RespawnAt, then `RequestEquipLoadout`; respawned with **AK / Pistol / Grenade / Tidal Slam**, LoadoutIndex 2. |
| Death 3: Primary → Random, Save Loadout | card 2 EDITED, Save bright 1. Save sent `RequestSaveLoadout`; card 2 shows the dice + SAVED!. Respawned with a server-rolled **Burst Rifle**. |
| Death 4 | card 2 reopened from the server's profile with Random (not EDITED). Restored: Primary → AK + Save, then card 1. Respawned with Sniper / Pistol / Grenade / Tempest, LoadoutIndex 1. |
| Logs | Client: none. Server: only the known TurfGridService "unsupported PaintSurface shape". |

Studio test profile: migrated to v11 (the Admin Dashboard session's run did it first). Card 2 was saved twice and is
back to AK / Pistol / Grenade / Tidal Slam; card 1 is selected again. Nothing was spent.

Not seen live: the motion itself (no frames drawn), the phone layout on a device, and the lobby SPAWN press path (it
needs the loading screen to finish). The SelectLoadout keep-pending rule is covered by Data.EquipLoadout.spec and the
deploy step above.

## Rollback

`rollback.lua` (1895 / 3447995603) moves `UI.EquipScreen` (v2) back to `Drafts.EquipScreen_V2` and
`Drafts.EquipScreen_Temp` back to `UI.EquipScreen`. The dispatcher then binds EquipViewV1, which also turns the
controller's v1 paths back on (auto-save picks, client Random roll); no code edits. `swap.lua` (1896 / 1958091555)
redoes it.
- The server additions stay and are harmless for v1: RequestEquipLoadout is unused, and profile v11 Random flags are
  ignored by v1 cards.
- To turn the frame off entirely: EquipController attribute `Enabled = false`.

## Not done / open

- The plan's hover tooltip with the full name / where to buy is not built (the frame shows short names only).
- No Mythic tier face (the Figma has five tiers).
- The Studio test profile is now v11 (migrated on the first join after this change).
