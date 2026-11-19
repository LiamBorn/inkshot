# LoadoutSelect — BUILT + LIVE in WIP (2026-10-17)

**Request (user, 2026-10-17):** "Now make this plan live in WIP place owned by Night X Liam. 1. Open up multiple
chats/worktrees to speed up the process 2. Go with all your recommended picks 3. Import what I created from figma into
roblox". Plan: `../../PLAN.md` (every ★ pick; the user's own D13 no Random tile and their SPAWN button). Contract for
the parallel sessions: `../CONTRACT.md`.

## What is live

- `StarterGui.UI.EquipScreen` is the user's Figma **LoadoutSelect** (gui attribute `Version = "LoadoutSelect"`), bound by
  the new `EquipController.EquipViewV3` through the `EquipView` dispatcher. Same ScreenGui name, so Keys.UiScreens,
  ScreenPolicy (Popup, Order 7 → DisplayOrder 53) and the 21-screen counts are unchanged.
- The old Figma Equip v2 screen is parked as `StarterGui.UI.Drafts.EquipScreen_V2` (`Version = "EquipV2"`); the v1 temp
  frame stays `Drafts.EquipScreen_Temp`.
- The swap (`swap.lua`, 1917 / 33708004): "moved UI.EquipScreen -> Drafts.EquipScreen_V2; Drafts.EquipScreen_V3 ->
  UI.EquipScreen" (dry run `dry/swap.lua` first: ok).

## Who built what (records)

| Piece | Session | Record |
|---|---|---|
| Figma import `Drafts.EquipScreen_LoadoutSelectImport` (421 parts, checks 0.00 px at 11 sizes) | lead | `reference/loadout_select_figma_export/README.md` |
| Template `EquipScreen_V3` (now the live EquipScreen), `EquipViewV3`, dispatcher, EquipMotion LS section, `EquipViewV3.spec` | ls-binder | `../binder/CHANGES.md` |
| Controller + model rules (V3 draft, D4 auto-deploy, D11 auto-save, D13 no Random, D15 number keys, Q / E categories) | ls-flow | `../flow/CHANGES.md` |
| `ItemRarity` + ItemCatalog `Rarity` field + 3 readers + specs (D5, D6) | ls-rarity | `../rarity/CHANGES.md` |

## Code now in WIP (bytes / checksum, h = (h*31+byte) mod 2^32)

| Script | Was | Now |
|---|---|---|
| Controllers.EquipController | 39069 / 2608633030 | 49217 / 3698175285 |
| EquipController.EquipModel | 22595 / 460953035 | 26237 / 1492699735 |
| EquipController.EquipMotion | 6109 / 1786106525 | 16390 / 4026682280 |
| EquipController.EquipView (dispatcher) | 1860 / 3625805449 | 2741 / 3582773125 |
| EquipController.EquipViewV3 | — | 84776 / 1187683378 |
| EquipController.EquipViewV2 | 55639 / 3589925455 | 56275 / 765171399 (Tiers block only) |
| LobbyController.LoadoutModel | 36199 / 1743828195 | 37260 / 2839124231 |
| MatchHud.Screens.GameplayHUDNew | 79448 / 2862440136 | 79886 / 1314432439 |
| Shared.Config.ItemCatalog | 22475 / 3858489924 | 24253 / 229821537 |
| Shared.Config.ItemRarity | — | 6192 / 3791178021 |
| Tests.Equip.EquipViewV3.spec | — | 31801 / 2816809536 |
| Tests.Equip.EquipDraft.spec | 25742 / 1138265751 | 34797 / 1613167632 |
| Tests.Lobby.LoadoutModel.spec | 53817 / 3569812866 | 54873 / 2150835863 |
| Tests.Data.ItemRarity.spec | — | 10432 / 3395916459 |

## Tests

- Before the swap: `Equip` 119 / 0 / 0, `Data/ItemRarity` 12 / 0 / 0, `Lobby/LoadoutModel` 61 / 0 / 0.
- After the swap: `Equip` 119 / 0 / 0 (V3 binds the live template, V2 the parked one); `UIKit` 126 / 3 / 1 — the 3 are
  UiFx Button ×2 + UiFxOoze: the known tween-timing specs that fail while Studio isn't drawing (a 0.05 s NumberValue
  tween read 0 after 0.2 s); UiFx was not changed.
- Full suite (after the swap): **6022 passed, 7 failed, 93 skipped** (152.7 s). The 7 are the known set: Maps TestingMap
  validation + 6 tween-timing specs that fail while Studio isn't drawing (Lobby/LobbyDrips, Lobby/LobbySpawnShine ×2,
  UIKit/UiFx Button ×2, UIKit/UiFxOoze). Nothing new.

## Live playtest (2 runs, Studio in the background)

Studio wasn't drawing (0 render fps), so every round trip was driven through the EquipController / RotationService
DevBridges and read from `Inspect()` and the combatant record. Mode CaptureTheFlag on Tidewater Plaza (run 1).

- **Bound at start:** `Design = "V3"`, Bound, Source v4, loadout 1 selected.
- **Join walk.** The join screen was opened as a preview, which never deploys. The lobby DevBridge `Action Deploy`
  returned false in the background because the lobby profile wasn't loaded.
  - It opens on Primary with the stroke on slot 1, listing AK / Burst Rifle / Shotgun / Sniper.
  - Key 2 picks the Burst Rifle. The landing splat and 2 drips came at 0.38 s.
  - Secondary passes with its tag, because the Pistol is the only one owned.
  - Utility lists Grenade / RPG. Key 2 picks the RPG, and the category turns to Abilities at 1.9 s (Tidal Slam /
    Ink Tempest).
  - Key 2 picks Ink Tempest. Ready, with the deploy due in **1.45 s**: the All-set beat (+0.85 s) plus 0.6 s (D4).
  - "All set" was seen at +1.06 s and the lock at +1.61 s (samples every ~0.26 s).
- **Auto-save (D11 / D13):** reopening showed the server's copy of loadout 1 as Burst Rifle / Pistol / RPG / Ink
  Tempest, with `Random = {}`.
- **Real deploy:** the RotationService DevBridge `Deploy` with loadout 1 spawned the player with Burst Rifle / Pistol /
  RPG / Ink Tempest.
- **Death 1:**
  - The screen opened in Respawn mode with SPAWN, the key hint and Back hidden, and the stroke on slot 1.
  - `Slot 3` moved the stroke to Utility.
  - `Key One` changed nothing because the session was hidden (see below). The player respawned with the same four.
- **Death 2:**
  - `Pick 1` on Utility chose the Grenade, and the category turned to Abilities (stroke on slot 4).
  - `Pick 1` chose Tidal Slam: Ready, with **no deploy scheduled** (respawn picks never auto-deploy).
  - Respawned with Burst Rifle / Pistol / **Grenade / Tidal Slam**, so respawn picks count.
- **Death 3:** `Session = Respawn, hidden`, with the keys unbound. A mistaken `Pick 1` on Primary (AK) was put back
  to the Burst Rifle with `Slot 1` + `Pick 2`.
- **Run 2, a timed death** (every change logged against the moment of death):

  | s after the death | What happened |
  |---|---|
  | 0.00 | dead; RespawnAt 10.0, RespawnReadyAt 5.0 |
  | 0.61 | the LoadoutSelect respawn session opens (OpenDelay 0.55) |
  | 8.63 | **locks**: RespawnAt − 1.4, the plan's 8.6 s |
  | 8.96 | closed |
  | 10.03 / 10.10 | respawn; alive with the saved Burst Rifle / Pistol / Grenade / Tidal Slam |

  Run 1's death 1 read the close at 11.0 s, but that respawn itself ran late (alive at 11.75 s). The clean timed
  death matches the plan.
- **Hidden respawn screen in a background Studio.** The death card (SplattedScreen) never shows while Studio isn't
  drawing. v2's unchanged hide rule ("hidden, not locked, while the death card is hidden") then keeps LoadoutSelect
  hidden with its keys unbound. That happened in deaths 1 and 3 and for all of run 2. It's the v2 rule, not a new one:
  in death 2 the screen wasn't hidden and its picks applied.
- **Logs:** no Equip / LoadoutSelect errors on Client or Server in either run. The only warnings were Roblox's own
  UIBlox ones and an anti-cheat flight flag on another combatant.
- **Studio test profile:** loadout 1 now holds Burst Rifle / Pistol / Grenade / Tidal Slam (it was Sniper / Pistol /
  Grenade / Ink Tempest). Two runs and four deaths' worth of autosaves and match XP.

## Not seen live / open

- The motion on screen. Studio wasn't drawing, so the looks are covered only by ls-binder's Edit-mode captures
  (`../binder/` captures) and the specs.
- Real key / mouse presses on the respawn screen, which was hidden in the background. Number keys were checked in the
  join walk and in the specs.
- The lobby's own SPAWN → join screen path. Here the screen was opened as a preview and the deploy came from the
  server DevBridge.
- Gamepad, phone sizes and a 4K window live (specs and captures only).
- Follow-up from ls-rarity: `Tests.Hud.GameplayHUDNew.spec` pins today's tiers. Re-tiering one of those items in
  ItemCatalog's `RARITY` table fails it until the spec compares with `ItemRarity.of`.

## Rollback

Run `rollback.lua` (1918 / 2813782757) through serve.py: `UI.EquipScreen` → `Drafts.EquipScreen_V3`,
`Drafts.EquipScreen_V2` → `UI.EquipScreen`. The dispatcher then binds V2 and every V3 rule in the controller switches off
with it (they are gated on `view.Design == "V3"`). No code change. ItemRarity stays (it only reproduces today's tiers).

## Change 2026-10-18: the lobby's SPAWN only

**Request (user, with a screenshot of both buttons over the lobby):** "Right now there is 2 buttons to allow a user to
spawn in, please remove the 'Spawn' button I made in the plan, and just use the 'Spawn' button thats already in the
lobby".

- The lobby's SPAWN (and F) already deployed with the picks while the screen was open: LobbyController `deploy()` →
  `EquipController:Confirm()` → `lock("Spawn")`. So only the view changed, and the controller and lobby did not.
- `EquipViewV3`: the screen's own SPAWN shows at join only when the EquipScreen attribute `OwnSpawn` is true. Its
  All-set punch is skipped while it is hidden. Was 84776 / 1187683378, now **85266 / 1957686066**.
- Live template `StarterGui.UI.EquipScreen`:
  - `OwnSpawn = false` (the switch; `true` brings the button back with no code change);
  - `Screen.Board.Content.SpawnBtn` keeps a `Note` attribute saying it is on stand-by.
- `Tests.Equip.EquipViewV3.spec`: the join case now expects no own SPAWN and the calls "Back, Category 2, Slot 3,
  Pick k". A new case checks that `OwnSpawn = true` shows it and calls Spawn. Was 31801 / 2816809536, now
  **32479 / 3618255136**.
- Push: `../spawn_lobby/push.json` (dry run first; both "match, compiles"). Before copies are in `../spawn_lobby/before/`.
- Tests: `Equip` **120 / 0 / 0**, `UIKit` **129 / 0 / 1**. Studio was drawing, so the tween specs passed too.
- **On-screen playtest** (Studio in front this time; captures in `../spawn_lobby/captures/`):
  - The lobby F opens the screen with only the lobby's SPAWN under it (`01_join_lobby_spawn_only.jpg`).
  - A real key 2 picks the Burst Rifle; the Pistol slot passes and the stroke moves to Utility.
  - A real mouse click on the lobby's SPAWN deploys mid-pick with Burst Rifle / Pistol / Grenade / Tidal Slam.
  - After a death (admin `kill` through the AdminController DevBridge), the screen opens 0.76 s later, shown with its
    keys bound over the InkShot death card.
  - A real key 3 drops the Shotgun in with its blue splat, the Pistol slot shows "ONLY ONE OWNED", and the stroke glides
    on (`02_respawn_key3_live.jpg`). The Burst Rifle was put back with DevBridge `Slot 1` + `Pick 2`, and the player
    respawned with the four above.
  - The first, synthetic click by instance path didn't register; a click by screen coordinates did.
- **Seen on screen, not changed:**
  - The hint line ("Pick your weapons, then your abilities · 1-5 pick · F spawn now") sits on top of the lobby's bottom
    bar, over the Weapons / Inventory icons and the Inventory "!" badge.
  - Back touches the coin counter.
- Rollback of this change: set `OwnSpawn = true` on `StarterGui.UI.EquipScreen`.

## Change 2026-10-18: Q / E arrows hidden

**Request (user):** "Remove the Q & E buttons on the Loadout Selector".

- `EquipViewV3`: the `Arrows.Prev` / `Arrows.Next` buttons beside the heading are hidden unless the EquipScreen attribute
  `ShowArrows` is true. The live template has `ShowArrows = false`. The Q / E keys (and LB / RB) still switch category,
  and the screen still turns to Abilities by itself after the weapons. Was 85266 / 1957686066, now **85674 / 3546558450**.
- `Tests.Equip.EquipViewV3.spec`: the join case expects the arrows hidden and the calls "Back, Slot 3, Pick k". A new
  case checks that `ShowArrows = true` shows them and that Next calls Category 2. Now **33165 / 2166716095**.
- Push: `../arrows/push.json` ("match, compiles"). Tests: `Equip` **121 / 0 / 0**.
- On screen: F in the lobby opens the screen with no arrows (`../arrows/captures/01_no_arrows.jpg`), and a real E
  turned it to Abilities.
- Rollback: set `ShowArrows = true` on `StarterGui.UI.EquipScreen`.

## Change 2026-10-23: blank slots at join

**Request (user):** "For the Loadout Select when a player joins in a match it currently shows preset weapons &
Abilities to select from. It should all be blank/empty, a user should be able to select it".

**How it behaves now**
- **Which screens open empty:** the join screen (lobby SPAWN path) and the matchmaking prematch screen open with
  every slot empty. After a death, the screen still opens with the loadout in the slots, so a player can change one
  gun.
- **Picking:** each pick fills its slot.
  - A slot where the player owns only one item (today the Pistol) fills itself when the stroke passes it.
  - The stroke goes on to the next empty slot, wrapping back to Weapons if the ability was picked first.
  - "All set" and the join auto-deploy come only when nothing is empty.
- **SPAWN early:** SPAWN (the lobby's SPAWN / F, or pad X) with a slot still empty doesn't deploy. The stroke goes to
  that slot, it shakes, and a toast says "Pick your primary first" (or secondary / utility / ability).
- **Underneath:** an empty slot still holds the saved card's item. A forced lock with nothing picked therefore sends
  the saved loadout; that's the prematch timer, which locks just before the match starts. Picks are still auto-saved
  into the selected loadout (D11).

**Code**
- `EquipModel` 26237 / 1492699735 → **29923 / 1955915906**:
  - `Blank` draft input and state;
  - a BLANK section at the end: `dBlankStart`, `dSettleBlank`, `dFirstBlank`, `dIsBlank`, `dBlankKeys`;
  - `dPick` walks to the next empty slot;
  - `dCurrent` gives "" for an empty slot;
  - `dQuick` clears the blanks.
- `EquipController` 54210 / 1326630994 → **55436 / 2232824957**:
  - `draftState(blank)`;
  - `show` starts blank for Join / Prematch on V3, unless the module attribute `BlankJoin = false`;
  - `lock("Spawn")` refuses while a slot is empty;
  - `Inspect().Model.Blank`.
  - This controller had been changed by the matchmaking session since 10-17 (the Prematch mode); it was pulled first
    and the push was guarded on that version.
- `EquipViewV3` 85674 / 3546558450 → **87062 / 1043816478**:
  - `slotItem` / `slotSkin` give nothing for an empty slot;
  - `:Incomplete(state, step, now)` adds the shake and the toast;
  - `passSlot` redraws a one-item slot as it passes it. The first spec run caught the Pistol staying empty.
- Specs:
  - `EquipDraft.spec` 34797 / 1613167632 → **39150 / 1719416494**: 6 new cases in "EquipModel blank join".
  - `EquipViewV3.spec` 33165 / 3067899985 → **34720 / 3902908779**: 1 new case. The matchmaking session had changed
    the header text to "Spec Arena".
- Pull / before / code / edit scripts: `../blank_join/` (`edits.py`, `spec_edits.py`, `push.json`, `push_fix.json`).
  Every file was compile-checked in Studio before the push; every push answered "match, compiles".

**Tests:** `Equip` **135 / 0 / 0**, `Lobby` **578 / 0 / 1**.

**On-screen playtest** (Studio drawing; captures in `../blank_join/captures/`)
- **Lobby:** F now opens the Gamemodes screen. Its TDM card started matchmaking and the Studio trip.
- **Prematch:** the prematch screen opened with all four slots empty. The test match's Loading phase ended about a
  second later, so it locked as designed and the player spawned with the saved loadout (Burst Rifle / Pistol / RPG /
  Ink Tempest).
- **Join preview** (EquipController DevBridge, it never deploys):
  - All slots empty, no tile checked.
  - SPAWN (pad X) with nothing picked: no lock, toast "Pick your primary first" (`01_join_blank_spawn_refused.jpg`).
  - Real key 2 picked the Burst Rifle and the Pistol filled as passed. Key 2 picked the RPG, and the category turned to
    Abilities with the ability empty (`02_weapons_picked_ability_empty.jpg`).
  - Key 2 picked Ink Tempest: Ready, with the auto-deploy due about 1 s later.
- **Death** (admin `kill`): the respawn screen showed the loadout, not blanks (`03_respawn_loadout_kept.jpg`).
- **Logs:** no errors from this screen.

**Not changed, worth knowing:** in a matchmaking trip, the prematch screen can be open only a few seconds before the
match starts (here about 1 s). Anything left empty then takes the saved loadout.

**Rollback:** set `BlankJoin = false` on `StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController`.
